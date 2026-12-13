== Initial Performance Analysis <initial-performance-analysis>

To identify potential opportunities for improving the performance of `pygrametl`, we conducted a performance analysis of the sequential and multiprocessing implementations of the @ETL workflow. The analysis aims to identify the phases contributing most to the execution time and how the distribution of time changes when introducing multiprocessing.

We developed a profiler to measure the time spent in different phases of the @ETL workflow. Wall-clock time is measured using `time.perf_counter_ns()` and thread CPU time using `time.thread_time_ns()`. For the multiprocessing implementation, CPU time is accumulated across the profiled processes, while overlapping wall-clock intervals are counted only once within each operation. Waiting time is derived from the difference between accumulated wall-clock time and accumulated CPU time. The profiler distinguishes between extraction, transformation and loading, with each phase divided into individual operations.

#include "../figures/phase-profile.typ"

As illustrated in @fig-phase-profile, waiting accounts for approximately 72.23% of the total profiled execution time in the sequential implementation. The remaining time consists of CPU time associated with extraction, transformation and loading, accounting for 1.47%, 3.59% and 22.71% of the total profiled execution time, respectively.

When considering CPU time alone, operations associated with loading data into an @SCD account for approximately 65.70% of the total measured CPU time across the @ETL workflow. Examining the wall-clock time of these operations in isolation reveals that only 20.62% is spent on CPU execution, while the remaining 79.38% is attributed to waiting.

Of the total wall-clock time spent loading data into an @SCD, 92.84% is associated with SQL execution, including both CPU execution and waiting. Virtually all measured waiting across the @ETL workflow can be attributed to loading data into an @SCD, accounting for approximately 97.22% of the total measured waiting time.

#include "../figures/phase-profile-multiprocessing.typ"

As illustrated in @fig-phase-profile-multiprocessing, the proportion of accumulated profiled time attributed to waiting decreases from 72.23% to 67.73%. When considering CPU time alone, loading remains the dominant phase, accounting for approximately 77.64% of the total measured CPU time, compared to 81.77% in the sequential implementation.

The proportion of total measured CPU time attributed to loading data into an @SCD decreases from 65.70% to 23.04%. This can partly be explained by the use of a shared connection wrapper, which executes database operations in a separate process. An additional observation in the multiprocessing implementation is that load worker coordination accounts for approximately 23.75% of the total measured CPU time and includes activities such as transferring data between processes and synchronizing their execution.

The profiling results highlight database waiting time and the computational cost of coordinating operations across processes as the main areas of interest for improving the performance of `pygrametl`. The relatively small proportion of time spent on extraction and transformation limits the potential performance gains from optimizing these phases alone. The following sections investigate free-threading and subinterpreters as alternatives to multiprocessing, asynchronous programming as a means of overlapping waiting periods with other @ETL operations, and PostgreSQL pipeline mode as a means of reducing waiting time associated with database communication.
