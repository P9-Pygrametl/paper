= Discussion

== Addressing the Bottlenecks
Our results confirm the distinction drawn in Section 1 between reducing database wait time and adding parallel compute. Wire-level pipelining eliminates round-trip idle time, reaching 3.16x sequentially and 7.45x with free-threading, while reducing aggregate CPU time. Free-threading resolves `pygrametl`'s historical runtime trade-off: it achieves shared-memory parallel throughput without multiprocessing's serialization and copy-on-write memory overhead, Jython's multi-gigabyte JVM footprint, or a `fork` dependency. By contrast, subinterpreters retain dictionary serialization overhead without `fork`'s copy-on-write inheritance, and single-threaded asynchronous extraction offers little benefit when extraction is a minor share of runtime and downstream operations block the event loop. Together, these findings establish which mechanisms merit integration into `pygrametl` and which legacy or exploratory paths can be retired or deferred.

== Recommendations for `pygrametl`
Our evaluation shows that wire-level pipelining and free-threaded execution deliver the largest throughput and efficiency gains while Jython and asynchronous extraction fail to improve on CPython baselines, pointing to three concrete changes for `pygrametl`:

- *Deprecate Jython:* Jython matches multiprocessing throughput at 2.28x versus 2.24x while using 9x to 38x more memory and pinning the codebase to Python 2.7. Dropping Jython removes Python 2 compatibility shims, legacy string handling, and dual-runtime maintenance.
- *Prefer threads when the @GIL is off:* Upstream our `sys._is_gil_enabled()` check so `pygrametl` uses threads on free-threaded builds and multiprocessing otherwise.
- *Add `PipelinedConnectionWrapper`:* Offer wire-level pipelining as an opt-in wrapper for PostgreSQL and `psycopg` 3, cutting wall and CPU time with no workflow changes.

== Usability
The evaluated techniques carry adoption trade-offs. Pipelining requires only a one-line wrapper swap, though deferred synchronization surfaces database errors at the next `_sync()` boundary rather than at the offending statement. Free-threading keeps the decoupled producer-consumer API while removing the POSIX `fork` dependency and enabling parallel execution on Windows, provided shared caches and wrappers remain thread-safe. Conversely, `asyncio` requires wide reaching `async` and `await` refactoring.

== Parameter Tuning
Tuning spreads reach 43% to 75% on sequential baselines, 10% to 27% on parallel runs, and 9% with pipelining, suggesting that pygrametl should revisit its default fetchsize and bulksize settings. However, our tuning results are exploratory rather than globally optimal, and `bulksize` hit its 500k upper bound in 10 of 13 benchmarks. More broadly, we held many framework and system parameters fixed, such as worker counts, `PipelinedConnectionWrapper`'s `sync_threshold`, `CachedDimension`'s `cachesize` and `prefill` options, because expanding the search space would extend benchmark suite execution from days to weeks or months.

== Limitations
Several constraints bound these conclusions. All benchmarks ran on a single workstation against local PostgreSQL Docker containers using one synthetic star schema, excluding database server resources from process-tree totals. Unpinned scheduling across hybrid performance and efficiency cores yielded a 113.5 s sequential baseline compared to 68.5 s when pinned to one performance core, and our pipelining results assume unbounded prefilled caches. In addition, async execution was implemented only for extraction, free-threaded deployment depends on third-party C extensions declaring @GIL\-free support, and stress testing uncovered a commit-ordering race in `SharedConnectionWrapperClient`, which we patched for our runs.
