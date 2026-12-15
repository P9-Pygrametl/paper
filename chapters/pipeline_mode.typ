#import "@preview/codly:2.0.0" as codly

== Pipeline Mode <pipeline_mode>

In synchronous execution, each SQL statement blocks on the network until the database executes it and returns a response. PostgreSQL's wire protocol supports a pipeline mode that decouples statement submission from result retrieval @PostgreSQLPipelineDocs.

#include "../figures/pipeline-timeline.typ"

The client streams statements sequentially without waiting for replies, the database executes them in order, and the client defers reading responses until a synchronization boundary, as shown in @fig:pipeline. At synchronization, the client flushes buffered statements, sends a `Sync` message, and blocks until all pending responses arrive.

Data warehouse loading issues many small `INSERT` and `UPDATE` statements without needing immediate replies, making it well suited for pipeline mode. However, a pipeline must synchronize before reading a result, such as after a `SELECT` or `RETURNING` clause, and synchronizes periodically after `sync_threshold` writes to bound buffer growth and surface errors at predictable intervals. Because each cache miss issues a `SELECT` that forces a synchronization, pipeline mode performs best when dimension caches are prefilled and large enough to hold the working set.

#figure(
  [
    ```diff-py
    @@ -78,1 +60,1 @@
    -    connection = ConnectionWrapper(pgconn)
    +    connection = PipelinedConnectionWrapper(pgconn)
    ```
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [Use of `PipelinedConnectionWrapper`. Excerpt from
    #link("https://github.com/P9-Pygrametl/Workflow/blob/main/pipelined/pipelined_sequential.py#L60")[[pipelined_sequential.py]].],
) <lst:pipeline-diff>

We implemented `PipelinedConnectionWrapper` as a `ConnectionWrapper` subclass for PostgreSQL using psycopg 3 @psycopg3. It enters a pipeline context on initialization and registers itself as the default target connection so existing `pygrametl` table abstractions use it without code changes, as shown in @lst:pipeline-diff.

#figure(
  [
    #set block(spacing: 2em)
    #show regex("\b(RETURNING|INSERT|UPDATE|DELETE|MERGE|SET)\b"): set text(fill: rgb("#298e0d"))

    #[
      #show: codly.set_(offset: 1372)
      ```python
      @staticmethod
      def _returns_rows(stmt):
        s = stmt.lstrip().upper()
        return "RETURNING" in s or not s.startswith(
          ("INSERT", "UPDATE", "DELETE", "MERGE", "SET")
        )
      ```
    ]

    #[
      #show: codly.set_(offset: 1392)
      ```python
      def execute(self, stmt, arguments=None, namemapping=None, translate=True):
        self._ensure_pipeline()
        super().execute(stmt, arguments, namemapping, translate)
        self._expects_rows = self._returns_rows(stmt)
        self._pending += 1
        if self._pending >= self._sync_threshold:
          self._sync()
      ```
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [Statement queueing and row-return heuristic. Excerpt from #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/__init__.py#L1373-L1415")[`PipelinedConnectionWrapper`].],
) <lst:execute>

Rather than waiting for server replies, `execute()` and `executemany()` queue statements and flush once pending writes reach `sync_threshold`, as shown in @lst:execute. Methods that read query results, such as `fetchonetuple()` and `fetchmanytuples()`, always synchronize first. Because `pygrametl` also calls `fetchalltuples()` and `resultnames()` after writes to inspect cursor metadata, those methods synchronize only when `_returns_rows()` indicates rows may be returned. The heuristic excludes only write commands without `RETURNING`; unfamiliar statements default to true, so any misclassification merely triggers an extra synchronization rather than affecting correctness.

#figure(
  [
    #[
      #show: codly.set_(offset: 1386)
      ```python
      def cursor(self):
        self.suspend_pipeline()
        return super().cursor()
      ```
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [Leaving pipeline mode in `cursor()` so that `COPY` can run. Excerpt from #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/__init__.py#L1385-L1389")[`PipelinedConnectionWrapper`].],
) <lst:cursor>

PostgreSQL's `COPY` command uses a dedicated streaming subprotocol that cannot run inside an active pipeline @PostgreSQLPipelineDocs. Bulk loaders stream rows with `copy()`. `PipelinedConnectionWrapper` overrides `cursor()` to call `suspend_pipeline()`, as shown in @lst:cursor, flushing pending writes and exiting pipeline mode before returning the cursor. Subsequent statements re-enter pipeline mode lazily via `_ensure_pipeline()`, limiting bulk-load overhead to one synchronization without modifying existing bulk loaders. Similarly, `commit()` synchronizes before delegating to `ConnectionWrapper.commit()` so queued errors surface before transaction commit. In parallel workflows, wrapping `PipelinedConnectionWrapper` with `shareconnectionwrapper` runs a single shared pipeline in a dedicated worker, letting decoupled dimension and fact workers submit statements concurrently.


