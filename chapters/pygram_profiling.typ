== Initial Performance Analysis <initial-performance-analysis>

To identify potential opportunities for improving the performance of `pygrametl`, we conducted a performance analysis of the sequential @ETL workflow. The analysis aims to identify the phases contributing most to the overall execution time and distinguish between computation and waiting.

We developed a profiler to measure the time spent in different phases of the @ETL workflow. Wall-clock time is measured using `time.perf_counter()` and CPU time using `time.process_time()`. The difference between the two provides an estimate of the time spent waiting.

The profiler measures initialisation, extraction and merging, transformation, individual dimension operations, fact insertion, transaction commits and connection closure. Time not attributed to a measured phase is categorised as other. To avoid influencing the measurements of overall execution time, profiling is performed separately from the benchmark runs.

#include "../figures/phase-profile.typ"

As illustrated in @fig-phase-profile, operations associated with the page dimension constitute the largest proportion of the execution time, accounting for 66.73% of the profiled wall-clock time. Of the 359.10 seconds spent in this phase, 223.75 seconds are attributed to estimated waiting time. Across the complete workflow, approximately 56% of the execution time is spent on computation and 44% on waiting.

The profiling results suggest that the overall wall-clock time could be reduced by parallelising computational work and reducing time spent waiting for database operations. We investigate subinterpreters and free-threading as alternatives to multiprocessing in `pygrametl`. Additionally, we investigate asynchronous programming to overlap extraction with subsequent @ETL operations and PostgreSQL pipeline mode to reduce waiting time associated with database communication.
