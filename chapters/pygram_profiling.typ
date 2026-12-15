== Initial Performance Analysis <initial-performance-analysis>

To identify potential opportunities for improving the performance of `pygrametl`, we conducted a performance analysis of the sequential and multiprocessing implementations of the @ETL workflow on a 100-webpage workload. The analysis aims to identify the stages contributing most to the execution time and how the distribution of time changes when introducing multiprocessing.

We developed a profiler to sample call stacks from the main process. For multiprocessing it also samples stacks from all worker and shared-connection processes. Sampled stacks are classified into extraction, transformation, and loading operations, and waiting time is estimated as sampled wall-clock time minus CPU time. Absolute wall-clock time, CPU time, and CPU utilization are measured in clean benchmark runs using the benchmark harness boundaries; sampled runs are used only to determine relative phase shares.

#include "../figures/phase-profile.typ"

As illustrated in @fig-phase-profile, waiting accounts for approximately 49.13% of the total sampled execution time in the sequential implementation. The remaining time consists of CPU time associated with extraction, transformation and loading, accounting for 3.88%, 5.00% and 41.97% of the total sampled execution time, respectively, while other or unclassified execution accounts for 0.02%.

When considering CPU time alone, operations associated with loading data into a @SCD account for approximately 63.37% of the total measured CPU time across the @ETL workflow. Examining the wall-clock time of these operations in isolation reveals that 44.26% is spent on CPU execution, while the remaining 55.74% is attributed to waiting.

Of the total wall-clock time spent loading data into a @SCD, 78.90% is associated with SQL execution, including both CPU execution and waiting. Most measured waiting across the @ETL workflow can be attributed to loading data into an @SCD, accounting for approximately 82.62% of the total measured waiting time.

For multiprocessing waiting accounts for 66.59% of the accumulated sampled process time, compared with 49.13% in the sequential implementation. When considering CPU time alone, loading remains the dominant phase, accounting for approximately 84.67% of the total measured CPU time, compared to 82.51% in the sequential implementation.

The proportion of total measured CPU time attributed to loading data into a @SCD decreases from 63.37% to 38.83%. This can partly be explained by the use of a shared connection wrapper, which executes database operations in a separate process. An additional observation in the multiprocessing implementation is that load worker coordination accounts for approximately 29.08% of the total measured CPU time and includes activities such as transferring data between processes and synchronizing their execution.

The profiling results highlight database waiting time and the computational cost of coordinating operations across processes as the main areas of interest for improving the performance of `pygrametl`. The relatively small proportion of time spent on extraction and transformation limits the potential performance gains from optimizing these stages alone. The following sections investigate three approaches to improving ETL performance. First, we examine free-threading and subinterpreters as alternatives to multiprocessing. Next, we consider asynchronous programming as a means of overlapping waiting periods with other @ETL operations. Finally, we investigate PostgreSQL pipeline mode and bulk @SCD loading as ways to reduce waiting time associated with database communication.
