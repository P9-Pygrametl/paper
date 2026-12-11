#import "../figures/results-summary.typ": (
  async-comparison-table, baseline-table, bulk-table, full-summary-table, parallel-table, pipeline-comparison-table,
)
#import "../figures/results-chart.typ": (
  async-chart-groups, bulk-chart-groups, parallel-chart-groups, pipeline-chart-groups, workload-figure,
)
#import "result_scaling.typ": (
  cpython-scaling-groups, jython-scaling-groups, pipeline-scaling-groups, scaling-figure, scaling-table,
)

= Results
We evaluate the performance of the different approaches using execution time, CPU utilisation, and memory consumption. We first establish the sequential CPython baseline, then examine parallel execution, asynchronous database access, subinterpreters, PostgreSQL pipeline mode, and bulk loading. We also investigate the effect of network latency on source and warehouse database access. Finally, we examine how the benchmarks scale across additional performance CPU cores.

== Baseline
The sequential CPython benchmark serves as the reference baseline for all speedup calculations. The full summary of all benchmarks can be found in @app:results-summary. At the 100-webpage workload, the baseline completes execution in 113.5 seconds on average, with a standard deviation of 14.1 seconds. It consumes 105 MB of peak PSS and achieves 40% CPU utilisation.

The relatively low CPU utilisation indicates that the benchmark spends considerable time waiting rather than continuously executing Python code. This motivates investigating both parallel execution and techniques for reducing database communication latency.

== Parallel Execution

We compared the performance of the sequential baseline with multiprocessing and free-threading in CPython, alongside the existing Jython benchmark. @fig:parallel-results compares execution time and total CPU time across workloads, while @tab:parallel summarises the results at 100 webpages.

#workload-figure(
  parallel-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for the non-pipelined parallel benchmarks.],
  legend-columns: 3,
) <fig:parallel-results>

#figure(
  parallel-table(),
  placement: top,
  scope: "parent",
  caption: [Non-pipelined parallel results at the 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is relative to sequential CPython.],
) <tab:parallel>

Multiprocessing reduces execution time to 50.8 seconds, providing a speedup of 2.24x. However, its peak memory consumption increases to 311 MB, approximately three times that of the sequential baseline.

Free-threading performs better, completing execution in 44.2 seconds with a speedup of 2.57x. Its peak PSS is 189 MB, 122 MB less than multiprocessing. This is consistent with threads sharing memory rather than maintaining separate worker processes.

However, free-threading does not improve sequential execution. The sequential free-threaded benchmark takes 125.3 seconds, approximately 10% longer than standard CPython.

The Jython benchmark achieves a speedup of 1.79x in sequential execution and 2.28x in parallel execution. Its parallel performance is comparable to CPython multiprocessing, but comes at a substantially higher memory cost. Peak PSS reaches approximately 3.8 GB, compared with 311 MB for CPython multiprocessing. Jython also reaches 325% CPU utilisation, compared with 167% for CPython multiprocessing.

== Async / Await
The results for the Async/Await variants show little to no improvement over the corresponding counterparts and can be seen in the Appendix with @tab:async and @fig:async-results. Multiprocessing changes from 50.8 to 50.6 seconds, while free-threading changes from 44.2 to 43.8 seconds. Sequential execution on the free-threaded build improves from 125.3 to 115.3 seconds, but this difference is small relative to the standard deviations of 14.4 and 10.6 seconds, respectively.

The resource measurements also show no consistent advantage. Although asynchronous free-threading reduces peak PSS from 189 to 139 MB, asynchronous multiprocessing increases it from 311 to 431 MB. Overall, asynchronous database access does not provide a meaningful or consistent performance improvement for the evaluated workload.

== Pipeline Mode

Unlike the asynchronous database-access variants, PostgreSQL pipeline mode provides substantial performance improvements across all three execution models. Figure @fig:pipeline-results shows execution time and total CPU time across workloads, while Table @tab:pipeline shows the pipelined variants at 100 webpages.

#workload-figure(
  pipeline-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for pipelined execution.],
  legend-columns: 3,
) <fig:pipeline-results>

#figure(
  pipeline-comparison-table(),
  placement: top,
  scope: "parent",
  caption: [Pipelined execution at the 100-webpage workload. Times are mean ± sample standard deviation over 30 runs; speedup is relative to sequential CPython.],
) <tab:pipeline>

The sequential pipeline benchmark completes execution in 36.0 seconds, corresponding to a speedup of 3.16x over the sequential baseline. Combining pipelining with multiprocessing reduces execution time to 22.1 seconds, achieving a speedup of 5.13x. The combination with free-threading performs best, completing execution in 15.2 seconds with a speedup of 7.45x.

Pipelining also produces considerably more stable execution times. The standard deviations of the pipelined benchmarks are at most 0.2 seconds, compared with 14.1 seconds for the sequential baseline.

The improvements are accompanied by increased CPU utilisation. Sequential execution increases from 40% to 88%, multiprocessing from 167% to 316%, and free-threading from 184% to 431%. This is consistent with workers spending less time waiting for database responses and more time performing useful work.

The results demonstrate that pipelining is complementary to parallel execution. It improves all three execution models, with the combination of pipelining and free-threading providing the shortest execution time.

== Bulk Loading

Bulk loading provides an alternative to reducing database communication through pipeline mode. Instead of performing dimension lookups and inserts for each row individually, the implementation maintains the current version of each dimension member in memory, finalizes superseded versions, and inserts the results in bulk. Unlike pipeline mode, this approach uses an explicit multi-row loader and does not depend on a vendor-specific protocol feature.

Figure @fig:bulk-results compares mean execution time and total CPU time across workloads, while Table @tab:bulk summarises the results at 100 webpages.

#workload-figure(
  bulk-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for bulk loading.],
  legend-columns: 3,
) <fig:bulk-results>

#figure(
  bulk-table(),
  placement: top,
  scope: "parent",
  caption: [Bulk-loading results at the 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is relative to sequential CPython.],
) <tab:bulk>

Bulk loading improves performance across all three execution models. Sequential bulk loading achieves a speedup of 3.37x, while multiprocessing and free-threading achieve 5.57x and 7.33x, respectively. All three configurations outperform their corresponding row-by-row implementations.

The free-threading bulk implementation performs particularly well, achieving a speedup within 1.6% of pipeline free-threading. This indicates that bulk loading can achieve performance comparable to pipeline mode without relying on its database protocol functionality.

Both pipeline mode and bulk loading also produce considerably more stable execution times than the row-by-row baseline. Their standard deviations are at most 0.3 seconds, compared with 14.1 seconds for sequential CPython.

== Source and Warehouse Latency

To investigate the effect of network latency on database access, we introduce an additional 5 ms of RTT separately to the source and warehouse connections using Toxiproxy. The measurements use the 5-page workload, with the 0 ms condition serving as a proxied baseline. The detailed results are presented in Figure @fig:latency and Table @tab:latency in the appendix.

The results show that warehouse latency has a substantially greater effect than source latency. Adding 5 ms to the warehouse connection increases execution time to approximately 276–281 seconds for all row-by-row implementations, regardless of runtime or execution model. In contrast, pipeline mode and bulk loading remain between approximately 1.1 and 2.1 seconds under the same condition.

Adding 5 ms to the source connection has a considerably smaller effect. Execution times increase by approximately 0.2–4.5 seconds for the row-by-row implementations, while the changes for pipeline and bulk loading are only around 0.1–0.4 seconds. The source-side effect also varies between implementations, with the sequential configurations generally showing larger increases than the parallel configurations.

These results indicate that the main bottleneck is the repeated warehouse operations required for row-by-row dimension maintenance, rather than database communication in general. Pipeline mode reduces the number of serialized database round trips, while bulk loading replaces individual lookups and inserts with batched operations. Source-side latency is less consequential in the evaluated setup, where the configured fetch size already amortises source database communication.

== Subinterpreters vs. Multiprocessing

We also investigated whether subinterpreters could provide an alternative to multiprocessing without requiring separate operating system processes. The microbenchmarks indicate benefits in task distribution and memory consumption. However, subinterpreters introduce greater overhead when transferring dictionaries and initialising workers.

This is particularly relevant to pygrametl, where rows are represented as dictionaries and must be transferred between parallel ETL operations. Unlike multiprocessing with `fork`, subinterpreters cannot inherit Python objects from the parent interpreter. Objects required by each worker must therefore be transferred or initialised within its interpreter.

The dictionary-transfer microbenchmark in the appendix shows that multiprocessing queues achieve higher throughput than subinterpreters across the tested dictionary sizes. Supporting subinterpreters would additionally require adapting worker creation and communication between workers. Given the overhead associated with dictionary transfer and the benchmark changes required, we decided not to pursue a subinterpreter-based benchmark of pygrametl.

== CPU-Core Scaling

To investigate how the benchmarks use additional CPU cores, we pin the entire ETL process tree to physical @P-core:pla using `taskset` and PostgreSQL to @E-core:pla. The database therefore does not compete with the ETL workers for @P-core:pla. The scaling measurements compare each benchmark against its own one-core execution time, and all benchmarks use their individually tuned configurations. Appendix @app:cpu-scaling presents the combined scaling figure and complete wall-time table across all benchmarks.

=== CPython Parallelism

The multiprocessing benchmarks benefit most from increasing the number of cores up to four. Multiprocessing reaches 1.96x speedup at four cores, but falls to 1.31x at eight. The asynchronous variant follows a similar trend, reaching 2.08x at four cores and declining to 1.83x at eight. At eight cores, the multiprocessing workers use less than two cores of CPU, indicating that they spend considerable time waiting rather than saturating the available @P-core:pla.

The free-threaded configurations continue to improve through eight cores. Unlike standard multiprocessing, they do not exhibit the same decline at the highest core count. This may be related to their shared-memory execution model, which avoids inter-process communication when transferring rows between workers. However, the present measurements do not isolate communication overhead from other factors affecting scalability.

=== Pipelined Execution

The pipelined benchmarks gain most of their speedup by four cores. Pipeline multiprocessing reaches 3.08x at four cores and 3.17x at eight, while pipeline free-threading reaches 2.77x and 3.24x, respectively. The additional four cores therefore provide comparatively little benefit to the pipelined benchmarks. Neither benchmark fully utilises all eight @P-core:pla.

=== Jython

Jython sequential achieves almost all its scaling at two cores, increasing to approximately 1.91x, with only a small improvement to 2.00x at eight cores. Its CPU utilisation exceeds one core, and its memory footprint reaches several gigabytes. This suggests that the measured process tree is not limited to a single execution thread. One possible explanation is background activity from the JVM, garbage collector, and JDBC connection wrapper, although their individual contributions were not isolated.

Jython multiprocessing achieves the highest eight-core speedup at 3.53x. However, this comes with a substantially higher memory footprint than the CPython benchmarks.

== Overall Comparison

The results demonstrate that the investigated approaches address different performance limitations in pygrametl. Parallel execution improves CPU utilisation, with free-threading providing a better balance between execution time and memory consumption than multiprocessing. Asynchronous database access provides little additional benefit, while subinterpreters introduce communication and initialisation overhead that makes them less attractive for dictionary-based ETL operations.

The largest performance improvements come from reducing database round trips through pipeline mode. It improves sequential execution by 3.16x and increases the speedups of multiprocessing and free-threading to 5.13x and 7.45x, respectively.

However, the parallel benchmarks also require more aggregate CPU time than the sequential baseline. Pipelined sequential execution is the exception: it substantially reduces both execution time and total CPU time by avoiding unnecessary waiting without introducing parallel coordination overhead.

Overall, the combination of PostgreSQL pipeline mode and CPython free-threading provides the best performance for the evaluated workload.
