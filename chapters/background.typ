#show list: set par(justify: false)
#show list: set text(hyphenate: false)
#show "SlowlyChangingDimension": it => raw(it.text)

= Background

This section introduces @ETL workflows in general, presents `pygrametl`, outlines the challenges of parallelizing @ETL workloads in Python, and describes how `pygrametl` currently supports parallel execution via `multiprocessing` in CPython and multithreading in Jython.

== ETL Workflows <etlworkflows>
@ETL is the process of populating a data warehouse, which consolidates data from one or more data sources so that the data can be analysed together rather than per system. An @ETL workflow consists of three stages (extract, transform, and load), shown in @fig-etl-workflow and described below @jensen2010multidimensional.

#include "../figures/etl-workflow.typ"

*Extract:* Data is read from the data sources, which are typically relational databases, files, or APIs, and handed to the next stage as rows. Extraction is mostly I/O-bound, as the time is spent waiting for the source to return data rather than computing.

*Transform:* Each row is cleaned, validated, and reshaped to conform to a common schema. Rows may be filtered or joined, inconsistencies and duplicates resolved, and attributes such as surrogate keys or aggregates derived. Transformation is mostly CPU-bound, but becomes I/O-bound when a stage has to look up a value in a dimension table or a remote cache. A dimension table holds the descriptive attributes that give context to facts.

*Load:* The transformed rows are written to the data warehouse as fact rows. A fact row is a measurement or event being analysed, stored in a fact table that references the dimension tables. Loading is mostly I/O-bound, since each fact row results in a database insert or a bulk load, although maintaining caches and allocating surrogate keys adds CPU work.

== pygrametl
`pygrametl` is an open-source Python framework for programmatic @ETL development @Pygrametl2011. Unlike GUI-based @ETL tools such as Apache Hop @ApacheHop, `pygrametl` expresses @ETL workflows directly in Python, giving developers programmatic control and access to Python's ecosystem. Rows are represented uniformly as Python `dict` objects mapping attribute names to values. The abstractions are grouped by the three stages of an @ETL workflow, shown in @fig-pygrametl-workflow and described below.

#include "../figures/pygrametl-workflow.typ"

*Extract:* 
`SQLSource` reads rows from a database through a PEP 249 database connection, and `CSVSource` reads them from a delimited file. `ConnectionWrapper` wraps a PEP 249 connection behind a uniform @RDBMS interface, translating `pyformat` SQL parameters into the target driver's native style and caching translated statements. All database access in `pygrametl` goes through it. Both `SQLSource` and `CSVSource` are standard Python iterables that yield row dictionaries, and they can be used by other objects that filter, join, or transform rows on the fly.

*Transform:* 
Transformation happens in Python code, that transform rows as they are read from a source, and in the dimension objects, which map the attribute values of a source row to members of a dimension table. Because a row is a `dict`, transformations are ordinary Python code and can draw on the entire Python ecosystem. `Dimension` provides `lookup()`, `insert()`, and `ensure()` for a dimension table without caching, where `ensure()` looks a member up by its natural key and inserts it if it does not exist. `CachedDimension` keeps lookups in memory to reduce database round trips, `SnowflakedDimension` spreads a dimension over several tables, and @SCD automates Type 1 and Type 2 versioning. As missing members are inserted by `ensure()` and `scdensure()`, this stage also writes to the dimension tables.

*Load:* 
`FactTable` models the insertion of fact rows into the data warehouse, inserting rows that reference the dimension keys and supporting lookup. `BatchFactTable` buffers inserts into batches, and `BulkFactTable` loads rows from a temporary file through a bulk loader.


== Parallelism in Python <parallelism>
To exploit the @ETL workflow structure on multi-core CPUs, workflows require both task and data parallelism. Task parallelism lets independent stages run in parallel, while data parallelism spreads the rows of a single stage across multiple workers @Pygrametl2011, which is either a process, thread, or coroutine that executes tasks concurrently. GUI-based @ETL tools such as Apache Hop configure a workflow visually as a pipeline of connected transforms, one per extract, transform, or load operation, and start every transform in its own thread by default, with the option to increase the number of copies of a transform so that its rows are spread over several threads @ApacheHop.

In `pygrametl`, parallelism instead has to be managed programmatically. The developer decides in Python code which stages run in separate workers, and the dependencies between those stages determine what can run in parallel. Python's standard implementation is CPython, which implements the @GIL so that only one thread executes Python bytecode at a time. Blocking OS I/O and some native Python extensions release the @GIL, but CPU-bound Python work remains serialized within a process. `pygrametl.parallel` provides the following abstractions to coordinate a parallel @ETL workflow @Pygrametl2011:

- *Shared Database Connectivity:* `shareconnectionwrapper` spawns a `ConnectionWrapper` in a dedicated worker, so workers share one transactionally safe connection.
- *Parallel Data Extraction:* `ProcessSource` iterates a source, including any transformations composed into it, in a separate worker over a bounded queue.
- *Decoupled Dimensions:* `DecoupledDimension` runs all operations on a `Dimension` in a dedicated worker, sends calls to that worker in batches rather than one at a time, and returns `FutureResult` placeholders instead of waiting for results. Surrogate keys can come from a shared `getsharedsequencefactory`, which hands out blocks of unique keys.
- *Decoupled Fact Tables:* `DecoupledFactTable` works the same way as `DecoupledDimension`, running all operations on a `FactTable` in a dedicated worker and sending calls to it in batches. Before executing a call, it replaces `FutureResult` placeholders with the keys returned by the decoupled dimensions it consumes.
- *Partitioned Dimensions:* `DimensionPartitioner` distributes the rows of a dimension across several parts, each represented by a `Dimension` object. Calls to `lookup()`, `insert()`, `ensure()`, and `scdensure()` are forwarded to the part selected by a configurable function. By default, this function hashes the row's lookup attributes, ensuring that rows with the same lookup attributes always reach the same part. If the parts are `DecoupledDimension` objects, each runs in its own worker, allowing several workers to serve the same dimension in parallel.

=== Multiprocessing <multiprocessing>
`pygrametl.parallel` implements the abstractions above with `multiprocessing`, using processes to bypass the @GIL while keeping sequential @ETL logic largely unchanged @Pygrametl2011. Its parallel execution uses `fork`, which means that processes inherit the caller's table objects and caches, so these do not have to be serialized or reconstructed. A new process is a copy of the caller, including its address space and open file descriptors, with memory pages shared copy-on-write until either process writes to them. Because processes do not share mutable memory, row dictionaries and surrogate keys must be serialized and sent to the worker process over queues. `fork` also avoids re-importing modules in the new process.  `pygrametl.parallel` does not check the platform and sets `fork` as the `multiprocessing` start method when it is imported. However, `fork` is unavailable on Windows, so importing the module fails. On macOS, `fork` is considered unsafe because system libraries can start threads, potentially causing subprocesses to crash @PythonMultiprocessingDocs, meaning developers use it at their own risk.

=== Jython <jython>
`pygrametl` also supports multithreading through Jython, which runs the same abstractions on the @JVM without a @GIL. A compatibility layer, `jythonmultiprocessing`, implements `Process`, `Queue`, and `JoinableQueue` with threads and in-memory queues, so the same code runs unchanged. `JDBCConnectionWrapper` adapts @JDBC drivers to the `ConnectionWrapper` interface, disables auto-commit, caches prepared statements, and translates pyformat parameters to @JDBC placeholders.

Although threads share memory, stages still require synchronization and an ordered exchange of rows, which calls for a queue-like structure regardless of the backend.

Jython is based on Python 2.7, whereas current `pygrametl` development targets Python 3, but still upkeeps the Python 2 compatibility for Jython support. Jython therefore cannot use modern Python 3 features, and large batch sizes on the @JVM risk promoting short-lived row objects into the tenured heap and triggering expensive garbage collection pauses @Jacobsen2014Parallelism.

== Rethinking Parallelism in pygrametl
The current `multiprocessing` design works around the @GIL at the cost of serialization overhead, duplicated caches, and a dependency on `fork`. CPython now supports free-threading and subinterpreters, both of which run Python bytecode in parallel without these costs. Jython can still be used for shared-memory parallelism, as its threads run without a @GIL, but it comes with significant trade-offs. It remains on Python 2.7 and therefore lacks modern Python 3 features and libraries. The limitations of Jython, along with the overheads and platform dependencies of `multiprocessing`, motivate investigating alternative approaches to parallelism in `pygrametl`.
