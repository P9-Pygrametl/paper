
== Asynchronous ETL <async>

While multiprocessing and free-threading aim to improve @ETL performance through parallel execution, asynchronous programming allows operations that would otherwise be performed sequentially to overlap. In Python, the `async` and `await` keywords and the `asyncio` module support cooperative scheduling, where an event loop can execute other tasks while a task is suspended awaiting an operation @Python315AsyncioTasksDocs.

In `pygrametl`, the existing `SQLSource` performs data extraction synchronously, meaning that the consuming task must wait whenever additional data is retrieved from the database. During this time, the consuming task cannot perform any transformation or loading operations. By introducing asynchronous extraction, we aim to reduce this waiting time by prefetching data while previously retrieved rows are being processed.

To support asynchronous extraction in `pygrametl`, we implemented two new data sources: `AsyncSQLSource` and `AsyncMergeJoiningSource`. `AsyncSQLSource` extends the functionality of the existing `SQLSource` by introducing asynchronous database connections and batch prefetching. As illustrated in @fig-asyncsqlsource, a producer task retrieves batches of rows from the database and places them into a bounded `asyncio` queue, enabling asynchronous data exchange between the producer and consumer. While awaiting the database response, the producer yields control to the event loop. When the queue is empty or full, the consumer or producer, respectively, suspends its execution while waiting for data or available space, allowing other tasks to execute @Python315AsyncioQueueDocs. The configurable `prefetch` parameter controls the queue capacity, limiting the number of batches and their associated memory consumption.

#include "../figures/asyncsqlsource.typ"

As illustrated in @lst-async-usage, a separate producer task retrieves batches asynchronously, while the consumer retrieves these batches from the queue and yields individual rows.

#include "../figures/async-usage.typ"

The existing `MergeJoiningSource` in `pygrametl` performs an equijoin between two data sources sorted by their respective join keys. By exploiting the sorted order, rows can be matched without loading either complete dataset into memory. However, the implementation relies on synchronous iteration and therefore cannot directly consume asynchronous data sources. To address this limitation, we implemented `AsyncMergeJoiningSource`, which retains the existing merge-join approach but advances through both sources asynchronously. As illustrated in @lst-async-merge-implementation, rows are retrieved using `anext()`, the asynchronous equivalent of `next()`. Awaiting this operation allows execution to be suspended when additional rows are required, enabling other asynchronous tasks to execute. When join keys repeat, matching rows from the second source are buffered to produce all corresponding combinations.

#include "../figures/async-merge-implementation.typ"

Two asynchronous data sources sorted by their respective join keys can then be combined using `AsyncMergeJoiningSource(src1, "id", src2, "id")` and consumed using `async for`, as demonstrated for `AsyncSQLSource` in @lst-async-usage.
