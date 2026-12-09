#import "@preview/cetz:0.3.4": canvas, draw
== Benchmark Harness
To evaluate the effectiveness of each approach, we capture both execution timing and resource consumption across the metrics listed in @tab:metrics. CPU time shows whether a speedup comes from using more cores or from doing less work, and CPU utilisation shows how effectively the cores are used.

Memory footprint is also important because the concurrency models differ sharply in overhead: multiprocessing duplicates pages as workers modify inherited objects, Jython carries the footprint of a @JVM, and threads share a single address space. Because a run may consist of a single @JVM process or a parent process with multiple workers, both CPU time and memory must be aggregated across the entire process tree. We use Peak @PSS as our memory metric.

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
          [CPU time divided by wall time. CPU utilisation shows the average number of cores a run keeps busy (100% = one fully used core)],
          table.hline(),
        )
      },
      caption: [Metrics reported for each run.],
    ) <tab:metrics>
  ],
)

Beyond the metrics in @tab:metrics, the harness must run each benchmark in an isolated subprocess, reset the warehouse before each run, and verify that the output matches the sequential benchmark. Process isolation prevents interpreter state, memory fragmentation, or lingering worker threads from leaking across runs, and ensures that CPU time and Peak @PSS are attributed to a single execution.

We evaluated _pyperf_ @pyperf, _pytest-benchmark_ @pytest-benchmark, and _perftester_ @perftester against these requirements, but none satisfy all of them. _pytest-benchmark_ and _perftester_ measure Python callables, and _perftester_ documents that it does not support multiple threads or processes @perftester. _pyperf_'s command mode times an external program and reports its maximum @RSS @pyperf, but not @PSS or tree-wide CPU time. None of the tools resets the warehouse or checks that each run produces the same output, so using one would still have left the experiment-specific work as custom code.

We therefore built _run\_all_, a small Python package that orchestrates each benchmark run as shown in @fig:harness. For a given workload, it generates the source data once, resets the warehouse by dropping and recreating its schema before each run, and executes the benchmark under test as a fresh subprocess. During execution, it collects the metrics in @tab:metrics across the subprocess tree and stores them in SQLite. The PostgreSQL servers run in separate containers outside this tree, so their CPU time and memory are not included in the measurements.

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

After each run, the warehouse is validated, and a fingerprint of its content is stored with the result. The structural check requires exit code zero, a non-empty fact table and no fact rows that reference a missing dimension row. Once all runs at a given workload have finished, a deep check compares the fingerprint of the warehouse with that of a reference run of the original sequential benchmark, the _oracle_. Surrogate keys depend on insertion order, so parallel runs cannot be compared row by row. Instead, one SQL query returns the row count and the sum of 64-bit hashes of every dimension row without its surrogate key and of every fact row joined to its dimensions on business keys. Since a sum does not depend on row order, neither does the fingerprint. A run whose fingerprint differs from the oracle is marked invalid.

This validation uncovered a concurrency bug in pygrametl's `SharedConnectionWrapperClient`: `commit()` enqueued the commit command before waiting for worker processes to finish flushing their remaining operations, allowing trailing dimension inserts to be omitted from the committed transaction and leaving orphaned fact rows. We fixed this by joining the worker processes prior to enqueuing the commit, and took all reported measurements with the patched code.

== Parameter Tuning
#figure(
  table(
    columns: (auto, auto),
    align: (left, left),
    stroke: none,
    table.hline(),
    table.header[*Parameter*][*Values*],
    table.hline(),
    [`batchsize`], [250, 500, 1000, 2500],
    [`queuesize`], [10, 50, 100, 200],
    [`bulksize`], [50k, 100k, 250k, 500k],
    [`fetchsize`], [1k, 5k, 20k, 100k],
    table.hline(stroke: 0.3pt),
    [`-Xmx`], [4g, 6g, 8g],
    table.hline(),
  ),
  caption: [Tuning values.],
) <tab:tuning>

@tab:tuning shows the parameters investigated for throughput. The `batchsize` and `queuesize` parameters control how many rows the decoupled dimension, fact table, and `ProcessSource` keep buffered in memory. `bulksize` controls how many fact rows accumulate before a `COPY`, while `fetchsize` controls how many source rows are retrieved per database round trip. Unlike these application-level parameters configured in code, `-Xmx` is passed as a command-line argument to the @JVM to set the maximum heap size for the Jython benchmarks.

The candidate values in @tab:tuning were chosen based on preliminary runs during development and to evaluate a broad range of configurations. Because optimal values depend on workload size, we tune at 4.5 million fact rows, the largest workload, and use the selected configuration for the smaller workloads.

Testing all combinations is infeasible: across the 13 benchmarks, exhaustive search spans 2,432 configurations (4,864 runs at two repetitions). We therefore use Coordinate Descent @wright2015coordinate, tuning one parameter at a time while holding the others fixed. A pass visits all exposed parameters of a benchmark in randomized order; for each parameter, every candidate value is run twice following @fig:harness to mitigate single-run jitter, and the value with the lowest median wall time is retained. Passes repeat until a pass makes no changes or a cap of three passes is reached, which bounds worst-case cost to 996 runs and suffices given the two to five discrete parameters per benchmark. The trade-off is that Coordinate Descent finds a local optimum and does not jointly tune interacting parameters such as `batchsize` and `queuesize`. Because an incumbent configuration is re-evaluated as subsequent parameters are tuned, final selection considers only configurations measured at least four times and selects the one with the lowest median wall time.

@tab:tuning-sensitivity gives the tuning sensitivity and @tab:tuning-selected gives the configurations selected by the tuning procedure. Across the sequential and sequential async benchmarks, the per-benchmark spread between the best and worst tested configuration ranges from 43% to 75%. The six parallel CPython benchmarks range from 10% to 27%, the two Jython benchmarks are 6% and 12%, and pipeline sequential is 9%.
