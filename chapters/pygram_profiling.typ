== Initial Performance Analysis <initial-performance-analysis>

To identify potential opportunities for improving the performance of `pygrametl`, we conducted a performance analysis of the sequential and multiprocessing implementations of the @ETL workflow. The analysis aims to identify the phases contributing most to the execution time and how the distribution of time changes when introducing multiprocessing.

We developed a profiler to measure the time spent in different phases of the @ETL workflow. Wall-clock time is measured using `time.perf_counter()` and process CPU time using `time.process_time()`. A separate thread monitors CPU utilisation and memory consumption using `psutil`.

The profiler measures initialisation, extraction and merging, transformation, individual dimension operations, fact insertion, transaction commits and connection closure. Data generation and schema reset are also measured but are excluded when calculating the distribution of execution time.

#include "../figures/phase-profile.typ"

As illustrated in @fig-phase-profile, operations associated with the page dimension account for approximately 85% of the measured execution time in the sequential implementation. Of the 128.28 seconds spent in this phase, 48.12 seconds are measured as CPU time. The remaining time is largely attributed to waiting for database queries issued by `scdensure()` when looking up, inserting or updating rows in the page dimension.

#include "../figures/phase-profile-multiprocessing.typ"

With multiprocessing, the distribution of execution time changes considerably, as illustrated in @fig-phase-profile-multiprocessing. The proportion of time attributed to page dimension operations decreases to approximately 12%, while fact insertion accounts for approximately 64%. However, fact insertion requires the dimension keys associated with each row. As `scdensure()` is executed in a separate process, fact insertion may need to wait for its result before proceeding. Consequently, some of the waiting time associated with page dimension operations is now attributed to fact insertion.

The profiling results indicate that a substantial proportion of the execution time is spent waiting for database operations, particularly those performed by `scdensure()`. This motivates the investigation of PostgreSQL pipeline mode to reduce waiting time associated with database communication. We also investigate asynchronous programming to overlap data extraction with subsequent @ETL operations. While multiprocessing allows several @ETL operations to execute in parallel, communication between processes introduces additional overhead. We therefore investigate subinterpreters and free-threading as alternatives to multiprocessing in `pygrametl`.
