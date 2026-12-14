
#import "../figures/results-summary.typ": async-comparison-table, baseline-table, bulk-table, full-summary-table, parallel-table, pipeline-comparison-table
#import "../figures/results-chart.typ": async-chart-groups, bulk-chart-groups, parallel-chart-groups, pipeline-chart-groups, workload-figure
#import "result_scaling.typ": all-groups, scaling-figure
#import "../helpers/results-common.typ": group-name

= Results <sec:results>

We evaluate the performance of the different approaches using execution time, CPU utilization, and memory consumption. We first establish the sequential CPython baseline, then examine parallel execution and asynchronous extraction. We also investigate subinterpreters, PostgreSQL pipeline mode, and bulk loading, as well as the effect of network latency on source and warehouse database access. Finally, we examine how the benchmarks scale across additional performance CPU cores.

== Baseline

The sequential CPython benchmark serves as the reference baseline for all speedup calculations. The full summary of all benchmarks can be found in @app:results-summary. At the 100-webpage workload, the baseline completes execution in 68.8 s on average, with a standard deviation of 0.3 s. It consumes 104 MB of peak PSS and achieves 50% CPU utilization. The relatively low CPU utilization indicates that the benchmark spends considerable time waiting rather than continuously executing Python code.

== Parallel Execution

We compare the performance of the sequential baseline with multiprocessing and free-threading in CPython, alongside the existing Jython benchmark. @fig:parallel-results compares execution time and total CPU time across workloads.

#workload-figure(
  parallel-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for the non-pipelined parallel benchmarks.],
  legend-columns: 3,
) <fig:parallel-results>

Multiprocessing takes 70.6 s, corresponding to a speedup of 0.98x, so it does not reduce execution time relative to the sequential baseline. Its peak memory consumption increases to 809 MB, approximately eight times that of the sequential baseline.

Free-threading performs better, completing execution in 49.8 s with a speedup of 1.38x. Its peak PSS is 313 MB, 495 MB less than multiprocessing. This is consistent with threads sharing memory rather than maintaining separate worker processes. However, free-threading does not improve sequential execution. The sequential free-threaded benchmark takes 73.4 s, approximately 7% longer than standard CPython.

The Jython benchmark achieves a speedup of 1.09x in sequential execution and 1.38x in parallel execution. Its parallel performance is comparable to CPython free-threading, but comes at a substantially higher memory cost. Peak PSS reaches approximately 2.7 GB, compared with 313 MB for free-threaded CPython. Jython also reaches 289% CPU utilization, compared with 140% for free-threaded CPython.

== Pipeline Mode

#workload-figure(
  pipeline-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for pipelined execution.],
  legend-columns: 3,
) <fig:pipeline-results>

Pipeline mode improves performance across all three execution models, achieving speedups of 1.89x sequentially, 3.41x with multiprocessing, and 4.07x with free-threading. These improvements coincide with increased CPU utilization: 50% to 85%, 168% to 321%, and 140% to 390%, respectively, indicating that workers spend less time waiting for database responses. Execution also becomes more stable, with standard deviations of at most 0.2 s compared with 0.3 s for the sequential baseline.

== Bulk Loading
Unlike pipeline mode, it does not depend on a vendor-specific protocol feature. @fig:bulk-results compares execution time and total CPU time across workloads.

#workload-figure(
  bulk-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for bulk loading.],
  legend-columns: 3,
) <fig:bulk-results>

Bulk loading follows the same overall pattern as pipeline mode, improving performance across sequential, multiprocessing, and free-threading execution. Free-threading bulk achieves a speedup of 4.27x, comparable to the 4.07x achieved by pipeline free-threading. The results demonstrate that bulk loading provides comparable performance without relying on PostgreSQL pipeline mode.

// Maybe note that memory is a bit higher and CPU util is smaller though faster

== Asynchronous Extraction

We also evaluate asynchronous extraction in combination with multiprocessing and free-threading, including sequential execution on the free-threaded build. The results show only small wall-time reductions of 1.7%-4.2% relative to the corresponding synchronous benchmarks. The detailed workload comparisons and measurements are presented in @app:results-summary, in @fig:async-results and @tab:async.

For multiprocessing, asynchronous extraction changes execution time from 70.6 to 67.6 s, while free-threading changes from 49.8 to 48.9 s. Sequential execution on the free-threaded build improves from 73.4 to 72.1 s, changing the speedup from 0.94x to 0.95x. These changes correspond to reductions of 4.2%, 1.7%, and 1.8%, respectively.

The resource measurements also show no consistent advantage. Asynchronous multiprocessing reduces peak PSS from 809 to 701 MB while CPU utilization remains nearly unchanged at 168% to 169%. In contrast, asynchronous free-threading increases peak PSS from 313 to 442 MB and reduces CPU utilization from 140% to 131%. The sequential free-threaded variant shows only small changes, with peak PSS rising from 130 to 138 MB and CPU utilization increasing from 53% to 56%. Overall, asynchronous extraction provides only small wall-time reductions without a consistent resource advantage for the evaluated workload.

== Source and Warehouse Latency

To investigate the effect of network latency, we add 5 ms of @RTT to either the source or warehouse connection using #link("https://github.com/Shopify/toxiproxy")[Toxiproxy]. We use the 5-page workload and split the added delay evenly between requests and responses. The 0 ms condition serves as a proxied baseline. The detailed results are presented in @fig:latency and @tab:latency in the appendix.

Warehouse latency has a substantially greater effect than source latency. When adding 5 ms, the execution time for pipeline mode and bulk loading is between 1.1 and 2.1 s, while the other benchmarks increase to approximately 276-281 s. This difference stems from the roughly 50,000 serialized warehouse round trips required for dimension lookups and inserts across 24,321 page rows. Pipeline mode reduces these to approximately 20-40 round trips, while bulk loading replaces individual operations with batched ones.

The CPU measurements support this explanation: without pipeline mode and bulk loading, benchmarks use only 2-10% CPU under added warehouse latency, indicating that they spend most of their time waiting. Parallel pipeline and bulk benchmarks reach approximately 206-303% CPU utilization, while their sequential variants remain below one core.
// Have not double checked these numbers

Source latency has a considerably smaller effect. Adding 5 ms increases execution time by approximately 4.0-4.5 s for synchronous sequential execution and 1.6-2.1 s for sequential asynchronous extraction. For the remaining parallel benchmarks the increases are 0.2-1.7 s, and at most 0.4 s for pipeline and bulk loading. This suggests that source communication is already largely amortized by the configured fetch size. Overall, the results identify serialized warehouse operations, rather than source extraction, as the dominant latency bottleneck.

== CPU-Core Scaling <subsec:core-scaling>
#let filtered-groups = all-groups.filter(group => {
  let name = group-name(group)
  name == "jython sequential" or not name.contains("sequential")
})

#scaling-figure(
  filtered-groups,
  [Speedup at 100-webpage workload by available @P-core:pla, relative to the same benchmark on one @P-core. Values derive from means over 10 runs; the table gives absolute wall times.],
  legend-columns: 8,
) <fig:scaling>

To investigate how the benchmarks use additional CPU cores, we pin the entire ETL process tree to physical @P-core:pla using `taskset` and PostgreSQL to @E-core:pla. The database therefore does not compete with the ETL workers for @P-core:pla. The scaling measurements compare each benchmark against its own one-core execution time, and all benchmarks use their individually tuned configurations.

@fig:scaling shows the resulting speedup, but it should be noted the sequential CPython benchmarks are omitted because their execution times remain unchanged as more cores become available. @app:cpu-scaling presents the complete wall-time table across all benchmarks.

Multiprocessing peaks at four cores, reaching 1.96x speedup before falling to 1.31x at eight. Asynchronous multiprocessing follows a similar trend, reaching 2.08x and 1.83x, respectively. At eight cores, the workers use less than two cores' worth of CPU, indicating considerable waiting. Free-threading continues to improve through eight cores, unlike multiprocessing, potentially benefiting from shared memory and reduced inter-process communication.

Pipeline multiprocessing reaches 3.08x speedup at four cores and 3.17x at eight, while pipeline free-threading reaches 2.77x and 3.24x, respectively. Additional cores provide limited benefit.

At eight cores, multiprocessing bulk reaches 3.14x speedup and free-threading bulk 3.38x, close to the 3.17x and 3.24x of their pipelined counterparts.

Jython sequential reaches 1.90x speedup at two cores, with little improvement at eight (2.00x). Jython multiprocessing scales to 3.53x, the highest result, but has a substantially larger memory footprint than CPython.

== Subinterpreters vs. Multiprocessing

We also investigated whether subinterpreters could provide an alternative to multiprocessing without requiring separate operating system processes. The microbenchmarks indicate benefits in task distribution and memory consumption. However, subinterpreters introduce greater overhead when transferring dictionaries and initializing workers.

This is particularly relevant to pygrametl, where rows are represented as dictionaries and must be transferred between parallel ETL operations. Unlike multiprocessing with `fork`, subinterpreters cannot inherit Python objects from the parent interpreter. Objects required by each worker must therefore be transferred or initialized within its interpreter.

The dictionary-transfer microbenchmark in the appendix @fig:dict-transfer shows that multiprocessing queues achieve higher throughput than subinterpreters across the tested dictionary sizes. Supporting subinterpreters would additionally require adapting worker creation and communication between workers. Given the overhead associated with dictionary transfer and the implementation changes required, we decided not to pursue a subinterpreter-based implementation of pygrametl.

