= Discussion

== Addressing the Bottlenecks
Our results in @sec:results confirm the distinction drawn in @Introduction between reducing database wait time and adding parallel execution. Our initial performance analysis in @initial-performance-analysis showed that @SCD loading accounted for 97.22% of total measured waiting time in the sequential workflow, and that introducing multiprocessing only reduced the overall waiting from 72.23% to 67.73%.

Wire-level pipelining and bulk @SCD loading target this bottleneck by removing most warehouse round trips. At the 100-page workload, they achieve 3.16x-3.37x speedup sequentially and 7.33x-7.45x speedup with free-threading. Their sequential variants are the only configurations that lower total CPU time, whereas parallel execution trades higher aggregate CPU time for lower wall time.

At the 5-page workload, the Toxiproxy experiment confirms this bottleneck: with 5 ms of added warehouse @RTT, pipelining and bulk loading finish in 1.07-2.09 s, whereas all remaining benchmarks slow to 276-281 s. Because the remaining benchmarks execute individual dimension lookups and inserts over a single shared warehouse connection, concurrency changes who waits and not how many waits there are.

By contrast, extraction and extract waiting together accounted for only 2.34% of sequential profiled time, and `fetchsize` already amortizes source round trips, which likely explains why single-threaded asynchronous extraction gave no measurable gain.

For CPU parallelism, free-threading avoids multiprocessing's serialization and copy-on-write memory overhead, in which load worker coordination and inter-process data transfer consumed 23.75% of total measured CPU time in our profile. Free-threading eliminates this transfer cost, removes the dependency on `fork` and avoids Jython's memory usage and Python 2.7 constraint. The core-scaling benchmarks in @subsec:core-scaling show `multiprocessing` and `multiprocessing async` peak at four cores and degrade at eight cores, whereas pipelining and bulk loading continue improving through eight cores.

== Usability
The evaluated techniques carry distinct adoption trade-offs. Pipelining requires only a one-line wrapper swap with no schema or workflow changes, though it restricts the target to PostgreSQL with psycopg 3 and surfaces database errors at the next `_sync()` boundary rather than at the offending statement. `BulkSlowlyChangingDimension` works with any database through its default DB-API loader. It only requires changing the dimension class and keeps the current version of every member in memory alongside buffered rows, raising peak memory to 553 MB with free-threading compared with 228 MB for pipelining, where `CachedDimension` stores only lookup keys and surrogate identifiers.

Free-threading preserves `pygrametl.parallel` while removing the POSIX `fork` dependency and enabling parallel execution on Windows, provided that shared caches and wrappers remain thread-safe. It is also less sensitive to batch and queue sizing than multiprocessing. In contrast, async/await requires wide-reaching refactoring.

Tuning spreads reach 43% to 75% on sequential baselines, 10% to 27% on parallel runs, and 9% on `pipeline sequential` and `sequential bulk`, as shown in @tab:tuning-sensitivity. Within the parallel CPython runs, free-threading exhibits lower configuration sensitivity than multiprocessing across all four benchmarks, with spreads of 10% to 17% compared with 21% to 27%.

== Recommendations for pygrametl
Our evaluation shows that reducing warehouse round trips and enabling shared-memory parallelism on CPython deliver the largest gains, while Jython offers no advantage over CPython's parallel options at the 100-page workload. This points to five concrete changes for `pygrametl`:

- *Add `PipelinedConnectionWrapper`:* Offer wire-level pipelining as an opt-in wrapper for PostgreSQL and psycopg 3. It needs no workflow changes and cuts both wall time and CPU time in sequential workflows.
- *Include `BulkSlowlyChangingDimension` and `CachedBulkSlowlyChangingDimension`:* Upstream the bulk-loading @SCD classes so workflows targeting databases without pipeline mode can still eliminate most per-row @SCD round trips.
- *Prefer threads when the GIL is off:* Upstream our `sys._is_gil_enabled()` check so that `pygrametl` uses threads on free-threaded builds and multiprocessing otherwise, pairing thread parallelism with pipelining or bulk loading when warehouse latency is non-negligible.
- *Upstream the commit-ordering fix:* `SharedConnectionWrapperClient.commit()` could enqueue the commit before worker processes flushed their operations, leaving orphaned facts; joining workers first fixes this for all parallel workflows sharing a connection.
- *Deprecate Jython:* Jython reaches 2.28x against 2.24x for multiprocessing and 2.57x for free-threading while using 9x to 38x more memory and pinning the codebase to Python 2.7. Dropping it removes Python 2 compatibility shims, legacy string handling, and dual-runtime maintenance.

== Limitations
All benchmarks ran on a single workstation against local PostgreSQL Docker containers using one synthetic star schema, and database server resources are excluded from process-tree totals.

// Potentially something about core-pinned sequential benchmark and core scaling

In addition, the latency experiment adds a single 5 ms delay with Toxiproxy to one connection at a time and uses the 5-webpage workload only, with at most five valid runs for the remaining benchmarks against up to 100 for the pipeline and bulk benchmarks. Finally, asynchronous execution was implemented only for extraction and merge joining rather than warehouse loading.
