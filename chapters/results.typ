= Results <sec:results>

#include "../figures/results-summary.typ"

@tab:summary shows the results at 100-webpage workload, with the sequential CPython baseline at 113.5 s as reference.

Without pipelining, parallel execution roughly halves the execution time. Multiprocessing provides a speedup of 2.24x, at the cost of about three times the memory, 311~MB peak PSS against 105 MB. Free-threading is faster still with a 2.57x speedup, and uses 122~MB less memory than multiprocessing, which is consistent with threads sharing memory instead of copying it. Free-threading only pays off with parallel execution: sequential code is about 10% slower on the free-threaded build. The parallel Jython benchmark provides a speedup of 2.28x, comparable to CPython multiprocessing, but peaks at 3.8~GB of memory and 325% CPU utilisation, against 167% for CPython multiprocessing, while sequential Jython achieves 1.79x.

Asynchronous extraction provides no meaningful gain over its synchronous counterparts. For sequential execution, the speedup shifts from 1.00x to 1.07x on standard CPython and from 0.91x to 0.98x on free-threaded CPython, which is small relative to the baseline's 14.1~s standard deviation. With multiprocessing and free-threading the speedups are virtually unchanged, from 2.24x and 2.57x to 2.24x and 2.59x, respectively.

The largest gains come from reducing database round trips. Pipeline mode speeds up the sequential benchmark by 3.16x, and combining it with multiprocessing and free-threading speeds up execution by 5.13x and 7.45x, respectively. The bulk-loading dimension reaches 3.37x sequentially, 5.57x with multiprocessing, and 7.33x with free-threading, so the free-threading bulk and pipeline variants are within 1.6% of each other. Each technique also beats its row-by-row counterpart, and the pipelined and bulk benchmarks are far more stable, with standard deviations of at most 0.3~s against 14.1~s for the baseline.

Across all three execution modes (sequential, multiprocessing, free-threading), pipelining multiplies performance by roughly two- to threefold: it increases the speedup of sequential execution from 1.00x to 3.16x, multiprocessing from 2.24x to 5.13x, and free-threading from 2.57x to 7.45x. This gain is consistent with the CPU idling less on database replies, pushing CPU utilisation from 40% to 88% for sequential execution, from 167% to 316% for multiprocessing, and from 184% to 431% for free-threading.

#include "../figures/results-chart.typ"

The headline speedups of the parallel benchmarks partly reflect higher multi-core utilisation rather than proportional per-core efficiency. @fig:time illustrates this trade-off across workloads for both wall-clock execution time and total CPU time. While execution time grows roughly linearly, the pipelined and bulk benchmarks maintain the top speedups across all tested workloads: pipeline free-threading 6.7 to 7.5x, free-threading bulk 6.5 to 7.3x, multiprocessing pipeline 4.8 to 5.1x, and multiprocessing bulk 5.3 to 5.6x. The total CPU time panel shows that every parallel benchmark requires more aggregate CPU time than the sequential baseline. Pipelined sequential execution and sequential bulk are the only benchmarks that substantially lower total CPU time, consistent with removing idle waiting without adding parallel coordination overhead.

#include "result_latency.typ"
#include "result_scaling.typ"

== sub vs mp
The experiments are conducted with up to eight workers, corresponding to the number of performance cores available on the benchmark machine. Each configuration is repeated ten times to assess performance and variability between runs. Worker initialisation costs are measured separately.

While the microbenchmarks indicate benefits in task distribution and memory consumption, subinterpreters introduce greater overhead when transferring dictionaries and initialising workers. As `pygrametl` represents rows as dictionaries, this communication overhead is particularly relevant when transferring rows between parallel @ETL operations. Unlike multiprocessing with `fork`, subinterpreters cannot inherit Python objects from the parent interpreter. Objects required by each worker would therefore need to be transferred or initialised within its interpreter. Supporting subinterpreters would also require adapting worker creation and communication between workers. Given the overhead associated with dictionary transfer and the changes required to support subinterpreters, we decided not to pursue a subinterpreter-based implementation of `pygrametl`.
