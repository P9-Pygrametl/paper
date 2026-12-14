#show list: set par(justify: false)
#show list: set text(hyphenate: false)
#show "SlowlyChangingDimension": it => raw(it.text)

= Background
This section introduces @ETL workflows in general, presents `pygrametl`, outlines the challenges of parallelizing @ETL workloads in Python, and describes how `pygrametl` currently supports parallel execution via `multiprocessing` in CPython and `threading` in Jython.

== ETL Workflows <etlworkflows>
@ETL is the process of populating a data warehouse, which consolidates data from one or more data sources. An @ETL workflow consists of three stages, shown in @fig-etl-workflow.

#include "../figures/better-etl-workflow.typ"

*Extract:* Data is read from data sources and handed to the next stage. Extraction is mostly I/O-bound, as the time is spent waiting for the source to return data rather than computing.

*Transform:* The extracted data is cleaned, validated, and reshaped to conform to a common schema. Data may be filtered or joined, inconsistencies and duplicates resolved, and attributes such as surrogate keys or aggregates derived. Transformation is mostly CPU-bound, but becomes I/O-bound when looking up values in a dimension table.

*Load:* The transformed data is written to the data warehouse as facts. Facts are stored in a fact table that holds a measure and references to the dimension tables. Loading is mostly I/O-bound, since each fact results in a database insert or a bulk load, although maintaining caches and allocating surrogate keys adds CPU work.

== pygrametl
`pygrametl` is an open-source Python framework for programmatic @ETL development @Pygrametl2011. Unlike GUI-based @ETL tools such as Apache Hop @ApacheHop, `pygrametl` expresses @ETL workflows directly in Python, giving developers programmatic control and access to Python's ecosystem. Rows are represented uniformly as Python `dict` objects mapping attribute names to values. The abstractions are grouped by the three stages of an @ETL workflow described below:

*Extract:*
`SQLSource` reads rows from a database through a PEP 249 database connection @PEP249, and `CSVSource` reads them from a delimited file. `ConnectionWrapper` wraps a PEP 249 connection behind a uniform @RDBMS interface, translating `pyformat` SQL parameters into the target driver's native style and caching translated statements.

*Transform:*
Transformation happens in Python code, where each row is a `dict`, so the code can draw on the entire Python ecosystem. `Dimension` provides `lookup()`, `insert()`, and `ensure()` for a dimension table, where `ensure()` looks a member up by its natural key and inserts it if it does not exist. `CachedDimension` keeps lookups in memory to reduce database round trips, `SnowflakedDimension` spreads a dimension over several tables, and `SlowlyChangingDimension` automates Type 1 and Type 2 versioning. As missing members are inserted by `ensure()` and `scdensure()`, this stage also writes to the dimension tables.

*Load:*
`FactTable` models the insertion of a fact into the data warehouse, inserting rows that reference the dimension keys and supporting lookup. `BulkFactTable` buffers rows in a temporary file and loads them in batches through a bulk loader, which is faster than inserting one row at a time because it reduces database round trips. `BulkDimension` applies the same approach to dimension tables and keeps members in an in-memory cache so lookups also avoid database operations.


== Parallelism in pygrametl <parallelism>
To exploit the @ETL workflow structure on multi-core CPUs, workflows require both task and data parallelism. Task parallelism lets independent stages run in parallel, while data parallelism spreads the rows of a single stage across _worker(s)_, each a process, thread, or coroutine that executes tasks concurrently.

In `pygrametl`, parallelism has to be managed programmatically. The developer decides in Python code which stages run in separate workers, and the dependencies between those stages determine what can run in parallel. Python's standard implementation is CPython with the @GIL enabled, so that only one thread executes Python bytecode at a time. Blocking OS I/O and some native Python extensions release the @GIL, but CPU-bound Python work remains serialized within a process. `pygrametl.parallel` provides the following abstractions to coordinate a parallel @ETL workflow @Pygrametl2011:

- *Shared Database Connectivity:* `shareconnectionwrapper` spawns a `ConnectionWrapper` in a dedicated worker, so workers share one transactionally safe connection.
- *Parallel Data Extraction:* `ProcessSource` iterates a source, including any transformations composed into it, in a separate worker over a bounded queue.
- *Decoupled Dimensions:* `DecoupledDimension` runs all operations on a `Dimension` in a dedicated worker, sends calls to that worker in batches rather than one at a time, and returns a `FutureResult` placeholder to allow for the main thread to proceed without waiting for results. Surrogate keys can come from a shared `getsharedsequencefactory`, which hands out blocks of unique keys.
- *Decoupled Fact Tables:* `DecoupledFactTable` works the same way as `DecoupledDimension`, running all operations on a `FactTable` in a dedicated worker and sending calls to it in batches. Before executing a call, it replaces `FutureResult` placeholders with the keys returned by the decoupled dimensions it consumes.
- *Partitioned Dimensions:* `DimensionPartitioner` distributes the rows of a dimension across several parts, each represented by a `Dimension` object. If the parts are `DecoupledDimension` objects, each runs in its own worker, allowing several workers to serve the same dimension in parallel.

=== Multiprocessing <multiprocessing>
`pygrametl.parallel` implements the abstractions above with `multiprocessing`, using processes to bypass the @GIL while keeping sequential @ETL logic largely unchanged @Pygrametl2011. The parallel module relies on `fork` , which means processes inherit the caller's table objects and caches. A new process is a copy of the caller, including its address space and open file descriptors, with memory pages shared copy-on-write until either process writes to them. Because processes do not by default share mutable memory, row dictionaries and surrogate keys must be serialized and sent to the worker process over queues. `fork` also avoids re-importing modules in the new process.  `pygrametl.parallel` does not check the platform and sets `fork` as the `multiprocessing` start method when it is imported. 

However, `fork` is unavailable on Windows, so importing the module fails. On macOS, `fork` is considered unsafe because system libraries can start threads, potentially causing subprocesses to crash @PythonMultiprocessingDocs, meaning developers use it at their own risk.

=== Jython <jython>
`pygrametl` also supports multithreading through Jython, which runs the same abstractions on the @JVM without a @GIL. A compatibility layer, `jythonmultiprocessing`, implements `Process`, `Queue`, and `JoinableQueue` with threads and in-memory queues, so the same code runs unchanged. `JDBCConnectionWrapper` adapts @JDBC drivers to the `ConnectionWrapper` interface, disables auto-commit, caches prepared statements, and translates pyformat parameters to @JDBC placeholders.

Although threads share memory, stages still require synchronization and an ordered exchange of rows, which calls for a queue-like structure regardless of the backend.

Jython is based on Python 2.7, whereas current `pygrametl` development targets Python 3, but still maintains Python 2 compatibility for Jython support. Jython therefore cannot use modern Python 3 features.

== Rethinking Parallelism in pygrametl
We base our @ETL workflows in this paper on the star schema shown in @fig-star-schema and its accompanying synthetic data generator @Thomsen2011Exaprogs, following prior pygrametl studies @Pygrametl2011 @Liu2011ETLMR.

#include "../figures/StarSchema.typ"

The schema models a web-testing data warehouse whose fact table, `testresults`, records the number of errors observed per test, webpage, and date. The @ETL workflows extracts raw test logs, resolves surrogate keys across the three dimensions, including Type 2 slowly changing dimension versioning on `pagedim`, and loads the resulting fact rows.

When parallelized with multiprocessing, dimension objects and the fact table can run in separate workers, but row dictionaries and surrogate keys exchanged between them must be serialized over queues. Workers inherit tables and caches through `fork`, but processes do not share mutable memory. 

CPython now supports free-threading, which runs Python bytecode in parallel without the serialization overhead or duplicated caches of multiprocessing, and subinterpreters, which run Python code in isolated interpreters but still require explicit data transfer between them. The limitations of Jython, along with the overheads and platform dependencies of `multiprocessing`, motivate the investigation of alternative approaches to parallelism in `pygrametl`.