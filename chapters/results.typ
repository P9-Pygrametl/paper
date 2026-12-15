
#import "../figures/results-summary.typ": (
  async-comparison-table, baseline-table, bulk-table, full-summary-table, parallel-table, pipeline-comparison-table,
)
#import "../figures/results-chart.typ": (
  async-chart-groups, bulk-chart-groups, parallel-chart-groups, pipeline-chart-groups, workload-figure,
)
#import "result_scaling.typ": all-groups, scaling-figure
#import "../helpers/results-common.typ": group-name

= Results <sec:results>

We evaluate the performance of the approaches introduced in @Methods using execution time, CPU utilization, and memory consumption. We first establish the sequential CPython baseline, then examine parallel execution and asynchronous extraction. We also investigate subinterpreters, PostgreSQL pipeline mode, and bulk loading, as well as the effect of network latency on source and warehouse database access. Finally, we examine how the benchmarks scale across additional CPU cores.

Across all implementations, execution time and total CPU time scale roughly linearly from 25 to 100 webpages, showing that per-page processing dominates fixed startup costs. Unless noted otherwise, our numerical comparisons therefore focus on the 100-webpage workload.

All benchmarks run on a processor with 8 @P-core:pla and 12 @E-core:pla. Using `taskset`, we pin the @ETL process tree to the @P-core:pla and the PostgreSQL containers to the @E-core:pla to prevent database contention and scheduling differences between core types.

== Baseline

The sequential CPython benchmark serves as the reference baseline for all speedup calculations. The full summary of all benchmarks can be found in @tab:summary. At the 100-webpage workload, the baseline completes execution in 68.8 s on average, with a standard deviation of 0.3 s. It runs with a peak @PSS of 104 MB and achieves 50% CPU utilization. The relatively low CPU utilization indicates that the benchmark spends considerable time waiting rather than saturating the CPU with @ETL processing or database operations.

#figure(
  full-summary-table(),
  placement: top,
  scope: "parent",
  caption: [Summary of all implementations at the 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is relative to sequential CPython.],
) <tab:summary>

== Parallel Execution

We compare the performance of the sequential baseline with multiprocessing and free-threading in CPython, alongside the existing Jython benchmark. @fig:parallel-results compares execution time and total CPU time across workloads.

#workload-figure(
  parallel-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for the non-pipelined parallel benchmarks.],
  legend-columns: 3,
) <fig:parallel-results>

Multiprocessing takes 70.6 s, corresponding to a speedup of 0.98x, so it does not reduce execution time relative to the sequential baseline. Its peak @PSS increases to 809 MB, approximately eight times that of the sequential baseline. The difference is largely present already at 25 webpages, where multiprocessing uses 728 MB against 56 MB for the baseline. It is therefore more consistent with a fixed per-worker cost than with the duplication of data-dependent state described in @multiprocessing.

Free-threading performs better, completing execution in 49.7 s with a speedup of 1.38x. Its peak @PSS is 313 MB, 495 MB less than multiprocessing, consistent with workers sharing one interpreter and address space instead of each process carrying its own overhead. However, free-threading does not improve sequential execution. The sequential free-threaded benchmark takes 73.4 s, approximately 7% longer than standard CPython.

The Jython benchmark achieves a speedup of 1.09x sequentially and 1.38x in parallel. Its parallel performance matches CPython free-threading at 100 webpages but is lower at smaller workloads, consistent with fixed @JVM startup costs accounting for a larger share of execution time. It also uses substantially more memory, with a peak @PSS of approximately 2.7 GB in the parallel variant, about nine times the 313 MB of free-threaded CPython. Its CPU utilization reaches 289%, compared with 140% for free-threaded CPython.

== Pipeline Mode & Bulk Loading

Pipeline mode and bulk loading both improve performance across the sequential, multiprocessing, and free-threading benchmarks, as shown in @fig:pipeline-results. Pipeline mode achieves speedups of 1.89x sequentially, 3.41x with multiprocessing, and 4.07x with free-threading, while bulk loading achieves 1.91x, 3.79x, and 4.27x. Both target the warehouse round trips identified in the initial performance analysis, which is why their results are so close.

#workload-figure(
  pipeline-chart-groups + bulk-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for pipelined and bulk-loaded execution.],
  legend-columns: 3,
) <fig:pipeline-results>

Pipeline mode and bulk loading both improve performance significantly across the sequential, multiprocessing, and free-threading benchmarks, as shown in @fig:pipeline-results. Pipeline mode achieves speedups of 1.89x sequentially, 3.41x with multiprocessing, and 4.07x with free-threading, while bulk loading achieves 1.91x, 3.79x, and 4.27x. Both target the warehouse round trips identified in the initial performance analysis, which is why their results are so close.
These improvements coincide with increased CPU utilization. Pipeline mode raises it from 50% to 85% sequentially, from 168% to 321% with multiprocessing, and from 140% to 390% with free-threading, and bulk loading raises it to 75%, 317%, and 375%. This indicates that workers spend less time waiting for database responses. Because bulk loading does not depend on a vendor-specific protocol feature, it provides comparable performance without relying on PostgreSQL pipeline mode.

Memory consumption changes in different directions. Sequential and free-threading use more memory than their baselines, whereas multiprocessing falls from 809 MB without pipelining or bulk loading to 169 MB with pipeline mode and 283 MB with bulk loading. Compared with pipeline mode, bulk loading is slightly faster and uses less CPU time despite its lower CPU utilization, but it uses more memory in all three cases, consistent with `BulkSlowlyChangingDimension` keeping the current version of every member in memory, as explained in @bulk.

== Asynchronous Extraction

We also evaluate asynchronous extraction in combination with multiprocessing and free-threading, and in sequential execution on both builds. The results show only small wall-time reductions of 1.1%-4.2% relative to the corresponding synchronous benchmarks. The detailed workload comparisons and measurements are presented in @fig:async-results and @tab:async in @app:results-summary.

For multiprocessing, asynchronous extraction changes execution time from 70.6 to 67.6 s, while free-threading changes from 49.7 to 48.9 s. Sequential execution improves from 68.8 to 68.0 s on standard CPython and from 73.4 to 72.1 s on the free-threaded build, changing the speedup from 1.00x to 1.01x and from 0.94x to 0.95x. Relative to the sequential baseline, asynchronous multiprocessing reaches a speedup of 1.02x. Asynchronous free-threading reaches 1.41x, but synchronous free-threading alone reaches 1.38x, showing that asynchronous extraction contributes almost nothing to the speedup.

The resource measurements also show no consistent advantage. Asynchronous multiprocessing reduces peak @PSS from 809 to 701 MB while CPU utilization remains nearly unchanged at 168% to 169%. In contrast, asynchronous free-threading increases peak @PSS from 313 to 442 MB and reduces CPU utilization from 140% to 131%. The sequential free-threaded variant shows only small changes, with peak @PSS rising from 130 to 138 MB and CPU utilization increasing from 53% to 56%. Overall, asynchronous extraction provides only small wall-time reductions without a consistent resource advantage for the evaluated workload.

== Source and Warehouse Latency

To investigate the effect of network latency, we added 5 ms of @RTT to either the source or warehouse connection using Toxiproxy @toxiproxy. Toxiproxy is a TCP proxy that sits between a client and a server and can inject network conditions, such as latency, into the connection. We split the added delay evenly between requests and responses, and use the 5-webpage workload. The 0 ms condition serves as a proxied baseline, so the overhead of the proxy itself is not attributed to the added latency. The detailed results are presented in @fig:latency and @tab:latency in the appendix.

Warehouse latency has a substantially greater effect than source latency. When adding 5 ms, the execution time for pipeline mode and bulk loading is between 1.1 and 2.1 s, while the other benchmarks increase to approximately 276-281 s. This difference stems from the roughly 50,000 serialized warehouse round trips required for dimension lookups and inserts across 24,321 page rows. Pipeline mode reduces these to approximately 20-40 round trips, while bulk loading replaces individual operations with batched ones.

The CPU measurements support this explanation: without pipeline mode and bulk loading, benchmarks use only 2-10% CPU under warehouse latency, indicating that they spend most of their time waiting. Parallel pipeline and bulk benchmarks reach approximately 206-303% CPU utilization, while their sequential variants remain below one core.

Source latency has a considerably smaller effect. Adding 5 ms increases execution time by approximately 4.0-4.5 s for synchronous sequential execution and 1.6-2.1 s for sequential asynchronous extraction. For the remaining benchmarks the increases are 0.2-1.7 s, and at most 0.4 s for pipeline and bulk loading. This suggests that source communication is already largely amortized by the configured fetch size. Overall, the results identify serialized warehouse operations, rather than source extraction, as the dominant latency bottleneck.

== CPU-Core Scaling <subsec:core-scaling>
#let filtered-groups = all-groups.filter(group => {
  let name = group-name(group)
  name == "jython sequential" or not name.contains("sequential")
})

To investigate how the benchmarks use additional CPU cores, we vary the number of @P-core:pla available to the @ETL process tree from one to eight. The scaling measurements compare each benchmark against its own one-core execution time, and all benchmarks use their individually tuned configurations.

#scaling-figure(
  filtered-groups,
  [Speedup at 100-webpage workload by available @P-core:pla, relative to the same benchmark on one @P-core. Values derive from means over 10 runs; @tab:scaling gives the absolute wall times.],
  legend-columns: 8,
) <fig:scaling>

@fig:scaling shows the resulting speedup, but it should be noted the sequential CPython benchmarks are omitted because their execution times remain unchanged as more cores become available. @tab:scaling presents the complete wall-time table across all benchmarks.

Multiprocessing peaks at four cores, reaching 1.96x speedup before falling to 1.31x at eight. Asynchronous multiprocessing follows a similar trend, reaching 2.08x and 1.83x, respectively. At eight cores, the workers use less than two cores' worth of CPU, indicating considerable waiting. Free-threading continues to improve through eight cores, unlike multiprocessing, potentially benefiting from shared memory and reduced inter-process communication.

Pipeline multiprocessing reaches 3.08x speedup at four cores and 3.17x at eight, while free-threading pipeline reaches 2.77x and 3.24x, respectively. Additional cores provide limited benefit.

At eight cores, multiprocessing bulk reaches 3.14x speedup and free-threading bulk 3.38x, close to the 3.17x and 3.24x of their pipelined counterparts.

Jython sequential reaches 1.90x speedup at two cores, with little improvement at eight, where it reaches 2.00x. Jython multiprocessing scales to 3.53x, the highest result, but has a substantially larger memory footprint than CPython.

== Subinterpreters vs. Multiprocessing

As outlined in @subinterpreters, we also investigated whether subinterpreters could provide an alternative to multiprocessing without requiring separate operating system processes. The microbenchmarks indicate benefits in task distribution and memory consumption. However, subinterpreters introduce greater overhead when transferring dictionaries and initializing workers.

This is particularly relevant to `pygrametl`, where rows are represented as dictionaries and must be transferred between parallel @ETL operations. Unlike multiprocessing with `fork`, subinterpreters cannot inherit Python objects from the parent interpreter. Objects required by each worker must therefore be transferred or initialized within its interpreter.

The dictionary-transfer microbenchmark in the appendix @fig:dict-transfer shows that multiprocessing queues achieve higher throughput than subinterpreters across the tested dictionary sizes. Supporting subinterpreters would additionally require adapting worker creation and communication between workers. Given the overhead associated with dictionary transfer and the implementation changes required, we decided not to pursue a subinterpreter-based implementation of `pygrametl`.

