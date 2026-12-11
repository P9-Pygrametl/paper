
#import "../figures/results-summary.typ": async-comparison-table, baseline-table, bulk-table, full-summary-table, parallel-table, pipeline-comparison-table
#import "../figures/results-chart.typ": async-chart-groups, bulk-chart-groups, parallel-chart-groups, pipeline-chart-groups, workload-figure
#import "result_scaling.typ": all-groups, scaling-figure
#import "../helpers/results-common.typ": group-name

= Results

We evaluate the performance of the different approaches using execution time, CPU utilisation, and memory consumption. We first establish the sequential CPython baseline, then examine parallel execution and asynchronous extraction. We also investigate subinterpreters, PostgreSQL pipeline mode, and bulk loading, as well as the effect of network latency on source and warehouse database access. Finally, we examine how the benchmarks scale across additional performance CPU cores.

== Baseline

The sequential CPython benchmark serves as the reference baseline for all speedup calculations. The full summary of all benchmarks can be found in @app:results-summary. At the 100-webpage workload, the baseline completes execution in 113.5 s on average, with a standard deviation of 14.1 s. It consumes 105 MB of peak PSS and achieves 40% CPU utilisation. The relatively low CPU utilisation indicates that the benchmark spends considerable time waiting rather than continuously executing Python code.

== Parallel Execution

We compare the performance of the sequential baseline with multiprocessing and free-threading in CPython, alongside the existing Jython benchmark. @fig:parallel-results compares execution time and total CPU time across workloads.

#workload-figure(
  parallel-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for the non-pipelined parallel benchmarks.],
  legend-columns: 3,
) <fig:parallel-results>

Multiprocessing reduces execution time to 50.8 s, providing a speedup of 2.24x. However, its peak memory consumption increases to 311 MB, approximately three times that of the sequential baseline.

Free-threading performs better, completing execution in 44.2 s with a speedup of 2.57x. Its peak PSS is 189 MB, 122 MB less than multiprocessing. This is consistent with threads sharing memory rather than maintaining separate worker processes. However, free-threading does not improve sequential execution. The sequential free-threaded benchmark takes 125.3 s, approximately 10% longer than standard CPython.

The Jython benchmark achieves a speedup of 1.79x in sequential execution and 2.28x in parallel execution. Its parallel performance is comparable to CPython multiprocessing, but comes at a substantially higher memory cost. Peak PSS reaches approximately 3.8 GB, compared with 311 MB for CPython multiprocessing. Jython also reaches 325% CPU utilisation, compared with 167% for CPython multiprocessing.

== Pipeline Mode

#workload-figure(
  pipeline-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for pipelined execution.],
  legend-columns: 3,
) <fig:pipeline-results>

Pipeline mode improves performance across all three execution models, achieving speedups of 3.16x sequentially, 5.13x with multiprocessing, and 7.45x with free-threading. These improvements coincide with increased CPU utilisation: 40% to 88%, 167% to 316%, and 184% to 431%, respectively, indicating that workers spend less time waiting for database responses and more time performing useful work. Execution also becomes considerably more stable, with standard deviations of at most 0.2 s compared with 14.1 s for the sequential baseline.

== Bulk Loading

Bulk loading provides an alternative to pipeline mode. It maintains the current version of each dimension member in memory, finalizes superseded versions, and inserts the results in batches using an explicit multi-row loader. Unlike pipeline mode, it does not depend on a vendor-specific protocol feature. Figure @fig:bulk-results compares execution time and total CPU time across workloads.

#workload-figure(
  bulk-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for bulk loading.],
  legend-columns: 3,
) <fig:bulk-results>

Bulk loading follows the same overall pattern as pipeline mode, improving performance across sequential, multiprocessing, and free-threading execution. Free-threading bulk achieves a speedup of 7.33x, close to the 7.45x achieved by pipeline free-threading. The results demonstrate that bulk loading provides comparable performance without relying on PostgreSQL pipeline mode. It also produces considerably more stable execution times, with standard deviations of at most 0.3 s.

== Asynchronous Extraction

We also evaluate asynchronous extraction in combination with multiprocessing and free-threading, including sequential execution on the free-threaded build. The results show little to no improvement over the corresponding synchronous implementations. The detailed workload comparisons and measurements are presented in Appendix @app:results-summary, in @fig:async-results and @tab:async.

For multiprocessing, asynchronous extraction changes execution time from 50.8 to 50.6 s, while free-threading changes from 44.2 to 43.8 s. Sequential execution on the free-threaded build improves from 125.3 to 115.3 s, changing the speedup from 0.91x to 0.98x. However, this difference is small relative to the standard deviations of 14.4 and 10.6 s, respectively.

The resource measurements also show no consistent advantage. Asynchronous multiprocessing increases peak PSS from 311 to 431 MB and CPU utilisation from 167% to 175%. In contrast, asynchronous free-threading reduces peak PSS from 189 to 139 MB and CPU utilisation from 184% to 156%. The sequential free-threaded variant shows only small differences, with peak PSS falling from 132 to 127 MB and CPU utilisation changing from 41% to 43%. Overall, asynchronous extraction does not provide a meaningful or consistent performance improvement for the evaluated workload.

== Source and Warehouse Latency

To investigate the effect of network latency, we add 5 ms of @RTT to either the source or warehouse connection using #link("https://github.com/Shopify/toxiproxy")[Toxiproxy]. We use the 5-page workload and split the added delay evenly between requests and responses. The 0 ms condition serves as a proxied baseline. The detailed results are presented in @fig:latency and @tab:latency in the appendix.

Warehouse latency has a substantially greater effect than source latency. Adding 5 ms increases execution time to approximately 276-281 s for row-by-row implementations, whereas pipeline mode and bulk loading remain between 1.1 and 2.1 s. This difference stems from the roughly 50,000 serialized warehouse round trips required for dimension lookups and inserts across 24,321 page rows. Pipeline mode reduces these to approximately 20-40 round trips, while bulk loading replaces individual operations with batched ones.

The CPU measurements support this explanation: row-by-row implementations use only 2-10% CPU under added warehouse latency, indicating that they spend most of their time waiting. Parallel pipeline and bulk implementations reach approximately 210-300% CPU utilisation, while their sequential variants remain below one core.

Source latency has a considerably smaller effect. Adding 5 ms increases execution time by approximately 4.0-4.5 s for synchronous sequential execution and 1.6-2.1 s for asynchronous extraction. The increases are only 0.2-1.7 s for the parallel row-by-row implementations and at most 0.4 s for pipeline and bulk loading. This suggests that source communication is already largely amortised by the configured fetch size. Overall, the results identify serialized warehouse operations, rather than source extraction, as the dominant latency bottleneck.

== CPU-Core Scaling
#let filtered-groups = all-groups.filter(group => {
  let name = group-name(group)
  name == "jython sequential" or not name.contains("sequential")
})

#scaling-figure(
  filtered-groups,
  [Speedup at 100-webpage workload by available @P-core:pla, relative to the same benchmark on one @P-core. Values derive from means over 10 runs; the table gives absolute wall times.],
  legend-columns: 8,
) <fig:scaling>

To investigate how the benchmarks use additional CPU cores, we pin the entire ETL process tree to physical @P-core:pla using `taskset` and PostgreSQL to @E-core:pla. The database therefore does not compete with the ETL workers for @P-core:pla. The scaling measurements compare each benchmark against its own one-core execution time, and all benchmarks use their individually tuned configurations. Figure @fig:scaling shows the resulting speedup, and Appendix @app:cpu-scaling presents the complete wall-time table across all benchmarks.

Multiprocessing peaks at four cores, reaching 1.96x speedup before falling to 1.31x at eight. Asynchronous multiprocessing follows a similar trend, reaching 2.08x and 1.83x, respectively. At eight cores, the workers use less than two cores' worth of CPU, indicating considerable waiting. Free-threading continues to improve through eight cores, unlike multiprocessing, potentially benefiting from shared memory and reduced inter-process communication.

Pipeline multiprocessing reaches 3.08x speedup at four cores and 3.17x at eight, while pipeline free-threading reaches 2.77x and 3.24x, respectively. Additional cores provide limited benefit.

At eight cores, multiprocessing bulk reaches 3.20x speedup and free-threading bulk 3.33x, slightly exceeding their pipelined counterparts.

Jython sequential reaches 1.91x speedup at two cores, with little improvement at eight (2.00x). Jython multiprocessing scales to 3.53x, the highest result, but has a substantially larger memory footprint than CPython.

== Subinterpreters vs. Multiprocessing

We also investigated whether subinterpreters could provide an alternative to multiprocessing without requiring separate operating system processes. The microbenchmarks indicate benefits in task distribution and memory consumption. However, subinterpreters introduce greater overhead when transferring dictionaries and initialising workers.

This is particularly relevant to pygrametl, where rows are represented as dictionaries and must be transferred between parallel ETL operations. Unlike multiprocessing with `fork`, subinterpreters cannot inherit Python objects from the parent interpreter. Objects required by each worker must therefore be transferred or initialised within its interpreter.

The dictionary-transfer microbenchmark in the appendix @fig:dict-transfer shows that multiprocessing queues achieve higher throughput than subinterpreters across the tested dictionary sizes. Supporting subinterpreters would additionally require adapting worker creation and communication between workers. Given the overhead associated with dictionary transfer and the implementation changes required, we decided not to pursue a subinterpreter-based implementation of pygrametl.

== Overall Comparison

The results demonstrate that the investigated approaches address different performance limitations in pygrametl. Parallel execution improves CPU utilisation, with free-threading providing a better balance between execution time and memory consumption than multiprocessing. Asynchronous extraction provides little additional benefit, while subinterpreters introduce communication and initialisation overhead that makes them less attractive for dictionary-based ETL operations.

The largest performance improvements come from reducing the cost of warehouse operations through PostgreSQL pipeline mode and bulk loading. Pipeline mode achieves speedups of 3.16x, 5.13x, and 7.45x for sequential, multiprocessing, and free-threading execution, respectively. Bulk loading achieves 3.37x, 5.57x, and 7.33x for the same execution models. The two approaches therefore perform similarly, with pipeline free-threading providing the best result and free-threading bulk loading coming within 1.6% of its speedup.

The latency experiment further demonstrates why these approaches are effective. Row-by-row implementations are highly sensitive to warehouse latency, whereas pipeline mode and bulk loading remain largely unaffected. Source latency has a considerably smaller impact in the evaluated setup, where the configured fetch size already amortises source database communication.

However, the parallel benchmarks generally require more aggregate CPU time than the sequential baseline. Sequential pipeline execution and sequential bulk loading are exceptions: both substantially reduce execution time and total CPU time by avoiding repeated database operations without introducing parallel coordination overhead.

Overall, the combination of PostgreSQL pipeline mode and CPython free-threading provides the best performance for the evaluated workload, while bulk loading offers a comparable alternative without relying on pipeline mode.
