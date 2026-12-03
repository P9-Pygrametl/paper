#show list: set par(justify: false)
#show list: set text(hyphenate: false)
#show "SlowlyChangingDimension": it => raw(it.text)

= Background
This section introduces `pygrametl`, outlines the challenges of parallelizing @ETL workloads in Python, and describes how `pygrametl` currently supports parallel execution via `multiprocessing` in CPython and multithreading in Jython.

== Pygrametl
`pygrametl` is an open-source Python framework for programmatic @ETL development @Pygrametl2011. Unlike GUI-based @ETL tools such as Apache Hop @ApacheHop, `pygrametl` expresses @ETL workflows directly in Python, giving developers programmatic control and access to Python's ecosystem. Rows are represented uniformly as Python `dict` objects mapping attribute names to values, so pipeline stages are not coupled to a fixed schema.

`pygrametl` organizes its abstractions in three layers:

- *Database Connectivity:* `ConnectionWrapper` wraps PEP 249 database connections behind a uniform @RDBMS interface, translating `pyformat` SQL parameters into the target driver's native style and caching translated statements.
- *Data Extraction:* Data extractors such as `SQLSource` and `CSVSource` are standard Python iterables that yield row dictionaries and can be chained with components that filter, join, or transform rows on the fly.
- *Dimensions:* `Dimension` provides lookup, insert, and ensure for a dimension table without caching. `CachedDimension` keeps lookups in memory to reduce database round trips, `SnowflakedDimension` spreads a dimension over several tables, and @SCD automates Type 1 and Type 2 versioning.
- *Fact Tables:* `FactTable` models the fact side of a star schema, inserting rows that reference dimension keys and supporting lookup. `BatchFactTable` buffers inserts into batches, and `BulkFactTable` loads rows from a temporary file through a bulk loader.

== Parallelism in Python <parallelism>
ETL pipelines combine I/O-bound database and file operations with CPU-bound row transformations and cache lookups, requiring both task and data parallelism to use multi-core CPUs @Pygrametl2011. GUI-based tools such as Apache Hopmake this comparatively easy, as transforms can be configured and connected visually, while its native engine executes them in parallel, each in a separate thread, and passes rows between them  @ApacheHop. 

In `pygrametl`, parallelism instead has to be managed programmatically, with the operators and their dependencies determining which operations can run in parallel, meaning that the developer decides in Python code which stages run as workers and how rows are passed between them. Python's standard implementation is CPython, which implements the @GIL so that only one thread executes Python bytecode at a time. Blocking OS I/O and some native Python extensions release the @GIL, but CPU-bound Python work remains serialized within a process. `pygrametl.parallel` provides these abstractions to coordinate a parallel @ETL execution @Pygrametl2011:

- *Shared Database Connectivity:* `shareconnectionwrapper` spawns a ConnectionWrapper in a dedicated worker, so workers share one transactionally safe connection.
- *Parallel Data Extraction:* `ProcessSource` reads and transforms source rows in a separate worker over a bounded queue.
- *Decoupled Dimensions:* `DecoupledDimension` runs all operations on a Dimension in a dedicated worker, batches calls to amortize @IPC overhead, and returns `FutureResult` placeholders instead of waiting for results. Surrogate keys can come from a shared `getsharedsequencefactory`, which hands out blocks of unique keys.
- *Decoupled Fact Tables:* `DecoupledFactTable` works the same way as `DecoupledDimension`, running all operations on a `FactTable` in a dedicated worker and batching calls to amortize @IPC overhead. Before executing a call, it replaces `FutureResult` placeholders with the keys returned by the decoupled dimensions it consumes.
- *Partitioned Dimensions:* `DimensionPartitioner` selects a Dimension part with a configurable function, by default hashing the row's lookup attributes. The parts can run as decoupled workers.

=== Multiprocessing <multiprocessing>
`pygrametl.parallel` implements the abstractions above with `multiprocessing`, using processes to bypass the @GIL while keeping sequential @ETL logic largely unchanged @Pygrametl2011. Its parallel execution mechanisms rely on `fork` as processes inherit the caller's table objects and caches, so these do not have to be serialized or reconstructed. A new process is a copy of the caller, including its address space and open file descriptors, with memory pages shared copy-on-write until either process writes to them. Because processes do not share mutable memory, row dictionaries and surrogate keys must be serialized and sent over @IPC queues. The `spawn` alternative would instead require pickling the objects, including database connections and potentially large caches. `fork` also avoids re-importing modules in the new process, but it is unavailable on Windows. On macOS, `fork` is considered unsafe because system libraries can start threads, leaving the forked process with locks in an inconsistent state @PythonMultiprocessingDocs. Consequently, `pygrametl.parallel` is restricted to platforms where `fork` is available and safe, while the rest of `pygrametl.parallel` remains unsafe on macOS and unavailable on Windows.

=== Jython <jython>
`pygrametl` also supports multithreading through Jython, which runs the same abstractions on the @JVM without a @GIL, so threads share row dictionaries and dimension caches directly in memory @Pygrametl2011. A compatibility layer, `jythonmultiprocessing`, implements `Process`, `Queue`, and `JoinableQueue` with threads and in-memory queues, so the same code runs unchanged. `JDBCConnectionWrapper` adapts @JDBC drivers to the `ConnectionWrapper` interface, disables auto-commit, caches prepared statements, and translates pyformat parameters to JDBC placeholders.

Although threads share memory, stages still require synchronization and an ordered exchange of rows, which calls for a queue-like structure regardless of the backend. Keeping the same queue interface lets both backends run the same coordination code, so Jython avoids serialization without a separate implementation.

Jython is based on Python 2.7, whereas current `pygrametl` development targets Python 3, but still upkeeps the Python 2 compatibility for Jython Support. Jython therefore cannot use modern Python 3 features, and large batch sizes on the @JVM risk promoting short-lived row objects into the tenured heap and triggering expensive garbage collection pauses.

== Rethinking Parallelism in Pygrametl

The current design of using `multiprocessing` was a reasonable way to bypass the @GIL, which prevents threads from running Python bytecode in parallel. As modern CPython now supports free-threading and subinterpreters, which can execute bytecode in parallel across threads or interpreters, the use of multiprocessing is becoming less reasonable. Bypassing the @GIL no longer requires the serialization, cache duplication, and `fork` dependency that multiprocessing introduces. Jython once provided the shared-memory alternative, but it remains on Python 2.7 and cannot use current Python 3 libraries. These limitations make it worthwhile to re-evaluate the parallel implementation instead of continuing with `multiprocessing` and Jython.