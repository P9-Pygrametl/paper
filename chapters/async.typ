
== Async/Await <async>

While multiprocessing, subinterpreters and free-threading enable parallel execution of Python bytecode across multiple CPU cores, asynchronous programming enables concurrency without necessarily executing operations in parallel. In Python, `async` is used to define coroutine functions, while `await` allows a coroutine to suspend its execution until an awaited operation can proceed. The `asyncio` module provides an event loop for scheduling and executing coroutines as tasks. A task represents a scheduled coroutine, allowing the event loop to execute other tasks while it is suspended. The `async` and `await` keywords are language features independent of `asyncio`, which provides one implementation of asynchronous scheduling @Python315AsyncioTasksDocs.

In `pygrametl`, `SQLSource` performs data extraction synchronously, meaning that the consumer must wait whenever additional data is retrieved from the database. During this time, the consumer cannot perform transformation or loading operations. By introducing asynchronous extraction, we aim to reduce this waiting time by prefetching data while previously retrieved rows are being processed.

To investigate the potential benefits of asynchronous programming in `pygrametl`, we implemented two new data sources: `AsyncCSVSource` and `AsyncSQLSource` and `AsyncMergeJoiningSource`. `AsyncCSVSource` extends the functionality of the existing `CSVSource` by providing asynchronous reading of CSV files, while `AsyncSQLSource` extends on the existing `SQLSource` by introducing asynchronous database connections and batch prefetching. Although prefetching could also be implemented using a separate thread, our investigation focuses on the application of `async` and `await` rather than a comparison of different prefetching approaches.

As illustrated in @fig-asyncsqlsource, a producer task retrieves batches of rows from the database and places them into a bounded `asyncio` queue, enabling asynchronous data exchange between the producer and consumer. While awaiting the database response, the producer yields control to the event loop. When the queue is empty or full, the consumer or producer, respectively, suspends its execution while waiting for data or available space, allowing other tasks to execute @Python315AsyncioQueueDocs. The configurable `prefetch` parameter controls the queue capacity, limiting the number of batches and their associated memory consumption. Asynchronous prefetching relies on the event loop being able to schedule the producer task. Synchronous transformation and loading operations may therefore limit the opportunities for prefetching by blocking the event loop.

#include "../figures/asyncsqlsource.typ"

@lst-async-usage shows how the producer is scheduled using `asyncio.create_task()` and how individual rows are yielded by the asynchronous iterator.

#include "../figures/async-usage.typ"

`MergeJoiningSource` in `pygrametl` performs an equijoin between two data sources sorted by their respective join keys. By exploiting the sorted order, rows can be matched without loading the complete datasets into memory. However, the introduction of asynchronous data sources requires adaptations to components that rely on synchronous iteration. We therefore implemented `AsyncMergeJoiningSource` to support the merging of asynchronous data sources.

#include "../figures/merge-implementation.typ"

As illustrated in @lst-merge-implementation and @lst-async-merge-implementation, the underlying merge-join approach is retained. The main difference is how rows are retrieved from the data sources. Instead of using `next()`, the asynchronous implementation uses `anext()`. Awaiting this operation allows execution to be suspended when additional rows are required, enabling other asynchronous tasks to execute. The asynchronous implementation also explicitly checks whether a source has been exhausted. When join keys repeat, matching rows from the second source are buffered to produce all corresponding combinations.

#include "../figures/async-merge-implementation.typ"

Two asynchronous data sources sorted by their respective join keys can then be combined using `AsyncMergeJoiningSource(src1, "id", src2, "id")`. Unlike the synchronous implementation, the resulting data source must be consumed using `async for` within an asynchronous context, requiring adaptations to the user's @ETL workflow.
