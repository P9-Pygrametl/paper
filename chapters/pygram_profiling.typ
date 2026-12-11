== Initial Performance Analysis <initial-performance-analysis>

To identify potential opportunities for improving the performance of `pygrametl`, we conducted a performance analysis of the sequential and multiprocessing implementations of the @ETL workflow. The analysis aims to identify the phases contributing most to the execution time and how the distribution of time changes when introducing multiprocessing.

We developed a profiler to measure the time spent in different phases of the @ETL workflow. Wall-clock time is measured using `time.perf_counter_ns()` and thread CPU time using `time.thread_time_ns()`. For the multiprocessing implementation, CPU time is accumulated across the profiled processes, while overlapping wall-clock intervals are counted only once within each operation. Waiting time is derived from the difference between accumulated wall-clock time and accumulated CPU time.

The profiler distinguishes between extraction, transformation and loading, with each phase divided into individual operations. Extraction includes source data retrieval, while transformation includes source merging, domain parsing, server parsing and size conversion. Loading includes individual dimension operations, fact insertion, bulk loading and transaction commits. The profiler further distinguishes between dimension processing and the associated SQL operations. Data generation, schema reset and initialisation are excluded from the measurement window used for the profiling results.

#include "../figures/phase-profile.typ"

As illustrated in @fig-phase-profile, waiting accounts for approximately 72.23% of the total profiled execution time in the sequential implementation. The remaining time consists of CPU time associated with extraction, transformation and loading, accounting for 1.47%, 3.59% and 22.71% of the total profiled execution time, respectively.

When considering CPU time alone, operations associated with page dimension account for approximately 65.70% of the total measured CPU time across the @ETL workflow. Examining the wall-clock time of page dimension in isolation reveals that only 20.62% is spent on CPU execution, while the remaining 79.38% is attributed to waiting.

Of the total wall-clock time spent within page dimension, 92.84% is associated with SQL execution, including both CPU execution and waiting. Virtually all measured waiting within the page dimension occurs during these SQL operations. Furthermore, page dimension accounts for approximately 97.22% of the total measured waiting time across the @ETL workflow.

These measurements indicate that database communication associated with `scdensure()` when looking up, inserting or updating rows in the page dimension is a major contributor to the execution time of the sequential implementation.

#include "../figures/phase-profile-multiprocessing.typ"

As illustrated in @fig-phase-profile-multiprocessing, the introduction of multiprocessing changes the distribution of time across the @ETL phases. The proportion of accumulated profiled time attributed to waiting decreases from 72.23% to 67.81%. When considering CPU time alone, loading remains the dominant phase, accounting for approximately 77.59% of the total measured CPU time, compared to 81.77% in the sequential implementation. However, a more detailed examination of the loading phase reveals considerable differences in how CPU time is distributed.

The proportion of total measured CPU time attributed to page dimension operations decreases from 65.70% to 22.81%. This can partly be explained by the use of a shared connection wrapper, which executes database operations in a separate process. Consequently, SQL execution is measured separately from the dimension operations issuing the requests and accounts for approximately 18.08% of the total measured CPU time. Although dimension processing is parallelised, database operations issued through the shared connection wrapper are still executed sequentially.

An additional observation in the multiprocessing implementation is that load worker coordination accounts for approximately 23.95% of the total measured CPU time. This represents worker activity outside the explicitly profiled loading operations, such as transferring batches of rows between processes, resolving future results and synchronising the execution of dimension and fact table operations.

Coordination is not exclusive to the loading phase but is also present during extraction and transformation, where rows are processed in a separate process before being transferred to the main process. Together, source worker coordination and transformed row retrieval account for approximately 8.45% of the total measured CPU time.

The profiling results highlight two areas of particular interest for improving the performance of `pygrametl`. These are the time spent waiting for database operations and the computational cost associated with coordinating operations across processes. The following sections investigate free-threading and subinterpreters as alternatives to multiprocessing, asynchronous programming as a means of overlapping waiting periods with other @ETL operations, and PostgreSQL pipeline mode as a means of reducing waiting time associated with database communication.
