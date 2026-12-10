#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

== Pipeline Mode <pipeline_mode>

When SQL statements are executed synchronously, the client transmits a query and blocks on the network until the database executes it and returns a response. PostgreSQL's wire protocol supports a pipeline mode that decouples statement submission from result retrieval @PostgreSQLPipelineDocs. Within a pipeline, the client sends a continuous stream of statements without waiting for acknowledgements. The database still executes these statements sequentially in FIFO order, while the client reads the accumulated responses only when it issues a synchronisation barrier, as shown in @fig:pipeline. Unlike `pygrametl`'s standard `ConnectionWrapper`, which works with any PEP 249 database driver, pipeline mode relies on PostgreSQL's wire protocol and psycopg 3 @psycopg3, restricting this optimisation to PostgreSQL targets.

#include "../figures/pipeline-timeline.typ"

In an @ETL workflow, extraction and loading have different communication patterns. Data extractors such as `SQLSource` execute a single `SELECT` query and retrieve rows in large batches, leaving no independent statements to pipeline. On the target warehouse side, however, dimension and fact tables issue many small, independent `INSERT` and `UPDATE` statements whose return values are not needed. A dimension lookup served from an in-memory cache avoids querying the warehouse altogether, whereas a cache miss issues a `SELECT` and blocks immediately for the result. Pipeline mode therefore targets the warehouse connection and performs best when dimension caches have sufficient capacity for the working set, paired with prefilling when loading against existing dimension tables, so that warehouse traffic consists primarily of non-blocking writes.

We implemented `PipelinedConnectionWrapper` as a subclass of `ConnectionWrapper`. On initialisation, the wrapper enters a psycopg pipeline context and registers itself as the default target connection so existing `pygrametl` table abstractions use it without code changes. Rather than waiting for a server reply, `execute()` and `executemany()` queue statements in the active pipeline and increment `_pending`, as shown in @lst:execute. Once `_pending` reaches `sync_threshold`, `_sync()` flushes the pipeline to bound client and server buffer memory. Methods that immediately consume query results, such as `fetchonetuple()` and `fetchmanytuples()`, always synchronise before reading. In contrast, `fetchalltuples()` and `resultnames()`, which pygrametl also calls after writes to inspect cursor metadata, synchronise only when `_expects_rows` is true. The helper `_returns_rows()` determines this by assuming a statement returns rows unless it lacks a `RETURNING` clause and starts with a data-modifying or session keyword. Because any unfamiliar query or diagnostic statement defaults to true, a statement misclassified by `_returns_rows()` only triggers an extra `_sync()` rather than affecting correctness.

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 8.5pt)
      #show regex("\b(RETURNING|INSERT|UPDATE|DELETE|MERGE|SET)\b"): set text(fill: rgb("#298e0d"))
      #line-num-start.update(1373)

      ```python
      @staticmethod
      def _returns_rows(stmt):
        s = stmt.lstrip().upper()
        return "RETURNING" in s or not s.startswith(
          ("INSERT", "UPDATE", "DELETE", "MERGE", "SET")
        )
      ```

      #line-num-start.update(1393)
      ```python
      def execute(self, stmt, arguments=None, namemapping=None, translate=True):
        self._ensure_pipeline()
        super().execute(stmt, arguments, namemapping, translate)
        self._expects_rows = self._returns_rows(stmt)
        self._pending += 1
        if self._pending >= self._sync_threshold:
          self._sync()
      ```

      #line-num-start.update(1413)
      ```python
      def fetchonetuple(self):
        self._sync()
        return super().fetchonetuple()
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Statement queueing, row-return heuristic, and result synchronisation. Excerpt from #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/__init__.py#L1373-L1417")[[PipelinePipelinedConnectionWrapper]].],
) <lst:execute>

The pipelined wrapper must also coordinate with bulk loading. PostgreSQL's `COPY` command switches the connection into a dedicated streaming subprotocol and cannot run inside an active pipeline @PostgreSQLPipelineDocs. Bulk loaders obtain a raw cursor through `cursor()` to call `copy()`, so the wrapper overrides this method, as shown in @lst:cursor: `suspend_pipeline()` flushes pending writes and exits the pipeline context before the cursor is returned. This hooks into the existing bulk-loading path without modifying the loaders. Pipeline mode is re-entered lazily by `_ensure_pipeline()` on the next `execute()` or `executemany()`, so the cost is one synchronisation per bulk load. `commit()` also synchronises before delegating to `ConnectionWrapper.commit()`, so that all queued statements have executed, and any errors have surfaced, before the transaction is committed. In parallel workflows, `shareconnectionwrapper` runs the wrapper in a single dedicated worker, so wrapping `PipelinedConnectionWrapper` with it lets decoupled dimension and fact workers submit their statements into one shared pipeline.

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 8.5pt)
      #line-num-start.update(1387)

      ```python
      def cursor(self):
        self.suspend_pipeline() # flush, pipeline mode
        return super().cursor() # COPY allowed now
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Leaving pipeline mode in `cursor()` so that COPY can run. Excerpt from #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/__init__.py#L1385-L1389")[[PipelinePipelinedConnectionWrapper]].],
) <lst:cursor>
