#import "@preview/cetz:0.3.4": canvas, draw
#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

== Benchmark Harness
To evaluate the effectiveness across the sequential, asynchronous, multiprocessing, free-threaded, pipelined, and Jython approaches introduced in @Methods, we collect the metrics listed in @tab:metrics. CPU time shows whether a speedup comes from using more cores or from doing less work, and CPU utilisation shows how effectively the cores are used.

Memory footprint is also important because the concurrency models differ sharply in memory overhead. Multiprocessing spawns separate operating system processes that duplicate memory pages as workers modify inherited objects. Jython executes inside a @JVM, which incurs a high baseline memory footprint from the virtual machine and its libraries, but its worker threads share a single address space and avoid duplicating data across processes. Free-threaded CPython threads likewise share a single address space within one process, avoiding both multi-process page duplication and @JVM startup overhead.

Because a run may consist of a launcher process that spawns a @JVM child process, a single multithreaded process, or a parent process with multiple worker processes, we aggregate both CPU time and memory across the entire process tree. @lst:process-tree-measurement shows how the harness queries `RUSAGE_CHILDREN` for cumulative descendant CPU time and polls `psutil` every 50 ms to sum @PSS across the active process tree. Because `time.sleep` runs after each traversal of `/proc`, the actual sampling period is 50 ms plus tree-traversal latency, which makes Peak @PSS a lower bound and may slightly skew wall time.

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 8pt)
      #line-num-start.update(73)
      ```python
      def tree_memory_bytes(root_pid):
          root = psutil.Process(root_pid)
          processes = [root] + root.children(recursive=True)
          total_pss = 0
          for process in processes:
              try:
                  info = process.memory_full_info()
                  total_pss += info.pss
              except PSUTIL_ERRORS:
                  pass
          return total_pss, ...
      ```

      #line-num-start.update(100)
      ```python
      def cpu_time():
          usage = resource.getrusage(resource.RUSAGE_CHILDREN)
          return usage.ru_utime + usage.ru_stime
      ```

      #line-num-start.update(105)
      ```python
      def run_child(command, environment):
          cpu_start = cpu_time()
          wall_start = time.perf_counter()
          peak_pss = None
          process = subprocess.Popen(command, env=environment, ...)
          while process.poll() is None:
              pss, _ = tree_memory_bytes(process.pid)
              if pss is not None:
                  peak_pss = max(peak_pss or 0, pss)
              time.sleep(POLL_INTERVAL)
          return Measurement(
              wall_seconds=time.perf_counter() - wall_start,
              cpu_seconds=cpu_time() - cpu_start,
              peak_pss_mb=peak_pss / (1024 * 1024) if peak_pss else None,
              ...
          )
      ```
      #line-num-start.update(1)
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Process-tree CPU time and Peak @PSS aggregation in `measure.py`.],
) <lst:process-tree-measurement>

We report Peak @PSS rather than Virtual Memory Size or @RSS as our memory metric. Virtual Memory Size includes reserved address space that is not backed by physical RAM, such as the maximum virtual heap a @JVM reserves at startup. @RSS measures committed physical pages, but it counts shared pages in full for each process that maps them and therefore overstates memory when multiple processes share libraries or read-only pages. @PSS instead divides each shared page equally among the processes mapping it while counting private pages in full. Summing @PSS across the process tree therefore captures actual resident physical RAM for both single-process @JVM runs and multi-process worker trees.

#place(
  bottom + center,
  scope: "parent",
  float: true,
  [
    #figure(
      {
        set par(justify: false)
        table(
          columns: (auto, 1fr),
          align: left + top,
          stroke: none,
          table.hline(),
          table.header[*Metric*][*Definition*],
          table.hline(),
          [Wall time], [Elapsed real time of the run, including interpreter startup and shutdown],
          [CPU time], [Processor time of the run, including all child processes],
          [Peak @PSS], [Maximum sampled sum of the @PSS over the process tree, polled roughly every 50 ms],
          [CPU utilisation],
          [CPU time divided by wall time, showing the average number of cores a run keeps busy where 100% equals one fully used core],
          table.hline(),
        )
      },
      caption: [Metrics reported for each run.],
    ) <tab:metrics>
  ],
)

Beyond the metrics in @tab:metrics, the harness must run each benchmark in an isolated subprocess, reset the warehouse before each run, and verify that the output matches the sequential benchmark. Process isolation prevents interpreter state, memory fragmentation, or lingering worker threads from leaking across runs and ensures that CPU time and Peak @PSS are attributed to a single execution.

We evaluated _pyperf_ @pyperf, _pytest-benchmark_ @pytest-benchmark, and _perftester_ @perftester against our harness requirements, but none satisfy all of them. _pytest-benchmark_ and _perftester_ measure Python callables, and _perftester_ documents that it does not support multiple threads or processes @perftester. _pyperf_'s command mode times an external program and reports its maximum @RSS @pyperf, but not @PSS or tree-wide CPU time. None of the tools resets the warehouse or checks that each run produces the same output, so using one would still have left the experiment-specific work as custom code.

We therefore built _run\_all_, a small Python package that executes each benchmark under test as a fresh subprocess inside the measurement boundary shown in @fig:eval-architecture. The PostgreSQL servers run in separate containers outside the measured process tree, so their CPU time and memory are not included in the measurements. As shown in @fig:harness, _run\_all_ generates the source data once for a given workload, resets the warehouse by dropping and recreating its schema before each run, collects the metrics in @tab:metrics across the subprocess tree, and stores the results in SQLite.

#figure(
  canvas(length: 1cm, {
    import draw: *

    // Host OS container
    rect((0, 0), (8.2, 4.9), stroke: 0.7pt + luma(100), radius: 3pt, name: "host")
    content((0.25, 4.6), anchor: "west", text(size: 7.5pt, weight: "bold")[Host OS: Ubuntu 26.04.1 LTS])

    // Benchmark Harness
    rect((0.35, 3.2), (7.85, 4.25), fill: luma(245), stroke: 0.6pt, radius: 2pt, name: "harness")
    content((4.1, 3.72), align(center, text(
      size: 7pt,
    )[*Benchmark Harness*\ `RUSAGE_CHILDREN` CPU time and 50 ms `psutil` @PSS sampling]))

    // Measured Process Tree boundary
    rect(
      (0.35, 0.3),
      (7.85, 2.55),
      stroke: (paint: rgb("#2b5c8f"), thickness: 0.8pt, dash: "dashed"),
      radius: 2pt,
      name: "tree",
    )
    content((0.55, 2.3), anchor: "west", text(size: 7pt, fill: rgb("#2b5c8f"), weight: "bold")[Measured Process Tree])

    // Single generic ETL workload block
    rect((0.65, 0.55), (7.55, 1.95), fill: white, stroke: 0.5pt, radius: 2pt, name: "etl")
    content((4.1, 1.25), align(center, text(
      size: 7pt,
    )[*@ETL Process Tree*\ Root interpreter process\ and any descendant processes]))

    // Unmeasured Docker container
    rect((0, -1.55), (8.2, -0.55), fill: luma(248), stroke: 0.7pt + luma(100), radius: 3pt, name: "docker")
    content((4.1, -1.05), align(center, text(
      size: 7pt,
    )[*Unmeasured Docker Container*\ PostgreSQL 18.6 database server]))

    // Arrows
    line("harness.south", "tree.north", mark: (end: ">", size: 4pt, fill: black), stroke: 0.6pt)
    content((4.3, 2.88), anchor: "west", text(size: 6.5pt, fill: luma(80))[Spawns and samples])

    line("tree.south", "docker.north", mark: (start: ">", end: ">", size: 4pt, fill: black), stroke: 0.6pt)
    content((4.3, -0.28), anchor: "west", text(size: 6.5pt, fill: luma(80))[Localhost TCP via `psycopg-c` or JDBC])
  }),
  caption: [Evaluation architecture showing the benchmark harness, the measured @ETL process tree, and the isolated PostgreSQL container.],
) <fig:eval-architecture>

#figure(
  canvas(length: 1cm, {
    import draw: *

    let node(y, name, body) = {
      rect((-2.6, y - 0.35), (1.6, y + 0.35), name: name, stroke: 0.6pt)
      content((-0.5, y), text(size: 9pt, body))
      content((2.7, y), "")
    }

    node(0, "gen", [Generate source data])
    node(-1.2, "reset", [Reset warehouse])
    node(-2.4, "run", [Run and measure subprocess])
    node(-3.6, "check", [Validate run])
    node(-4.8, "save", [Save result])
    node(-6.0, "oracle", [Compare with oracle])

    for (a, b) in (
      ("gen", "reset"),
      ("reset", "run"),
      ("run", "check"),
      ("check", "save"),
      ("save", "oracle"),
    ) {
      line(a + ".south", b + ".north", mark: (end: ">", size: 0.15), stroke: 0.6pt)
    }

    // Loop over repeats and benchmarks
    rect((-2.9, -5.25), (1.9, -0.75), stroke: (dash: "dashed", thickness: 0.5pt))
    content((-3.15, -3.0), angle: 90deg, text(size: 9pt)[for each repeat and benchmark])
  }),
  caption: [Benchmark procedure for a single workload. Steps inside the dashed box repeat for every benchmark and repeat.],
) <fig:harness>

After each run, the harness validates the warehouse and stores a fingerprint of its content with the result. The structural check requires exit code zero, a non-empty fact table, and no fact rows that reference a missing dimension row. Once all runs at a given workload have finished, a deep check compares the fingerprint of the warehouse with that of a reference run of the original sequential benchmark designated as the _oracle_. Surrogate keys depend on insertion order, so parallel runs cannot be compared row by row. Instead, one SQL query returns the row count and the sum of 64-bit hashes of every dimension row without its surrogate key and of every fact row joined to its dimensions on business keys. Since a sum does not depend on row order, neither does the fingerprint. A run whose fingerprint differs from the oracle is marked invalid.

This validation uncovered a concurrency bug in pygrametl's `SharedConnectionWrapperClient`: `commit()` enqueued the commit command before waiting for worker processes to finish flushing their remaining operations, allowing trailing dimension inserts to be omitted from the committed transaction and leaving orphaned fact rows. We fixed this by joining the worker processes prior to enqueuing the commit and took all reported measurements with the patched code.

== Parameter Tuning
#figure(
  table(
    columns: (auto, auto),
    align: (left, left),
    stroke: none,
    table.hline(),
    table.header[*Parameter*][*Levels*],
    table.hline(),
    [`batchsize`], [250, 500, 1000, 2500],
    [`queuesize`], [10, 50, 100, 200],
    [`bulksize`], [50k, 100k, 250k, 500k],
    [`fetchsize`], [1k, 5k, 20k, 100k],
    [`@JVM heap`], [4g, 6g, 8g],
    table.hline(),
  ),
  caption: [Tuning levels.],
) <tab:tuning>

@tab:tuning shows the parameters tuned for throughput. The `batchsize` and `queuesize` parameters control how many rows the decoupled dimension, fact table and the `ProcessSource` keep in flight, `bulksize` controls how many fact rows accumulate before a `COPY`, and `fetchsize` controls how many source rows are retrieved per database round trip. The Jython benchmarks additionally take a @JVM heap size.

These parameters depend on workload size. A `bulksize` larger than the fact table cannot be distinguished from a smaller one that fits in a single load, and the `queuesize` and `batchsize` parameters determine how many rows remain in flight. We therefore tune at 100 webpages (4.5 million fact rows), the largest workload, and use the selected configuration for the smaller workloads.

Testing all combinations is not feasible within a practical timeframe: depending on which parameters each of the 13 benchmarks exposes, the full Cartesian product spans 2,432 configurations, or 4,864 timed runs at two repetitions. Because each trial resets the warehouse and processes 4.5 million rows, small increases in repetitions or passes multiply total tuning time rapidly. We therefore use coordinate descent, tuning one parameter at a time while holding the others fixed. A pass visits the parameters in shuffled order, runs each level twice to guard against single-run jitter without making the search prohibitive, and keeps the level with the lowest median wall time before moving on. Each trial follows the harness procedure (@fig:harness), with a fresh subprocess and a reset warehouse. Passes repeat until one changes no parameter or a cap of three passes is reached, which bounds worst-case tuning cost to 996 runs and prevents cycling on noisy ties. The trade-off is that coordinate descent finds a local optimum and does not jointly tune interacting parameters such as `batchsize` and `queuesize`, though revisiting parameters across passes partly compensates. Because the current best configuration is re-evaluated as subsequent parameters are swept, final selection considers only configurations measured at least four times (filtering out lucky two-run outliers) and picks the one with the lowest median wall time.

Configuration choice is benchmark-dependent. Across the sequential and sequential async benchmarks, the per-benchmark spread between the best and worst tested configuration ranges from 43% to 75%, with a median of 55%. The six decoupled CPython benchmarks range from 10% to 27% (median 19%), the two Jython benchmarks range from 6% to 12% (median 9%), and pipeline sequential is 9%. These values are exploratory: each configuration was measured twice per sweep, not in a controlled paired experiment. The per-benchmark values are given in @tab:tuning-sensitivity and the configurations selected by the tuning procedure are given in @tab:tuning-selected.
