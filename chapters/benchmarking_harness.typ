#import "@preview/cetz:0.3.4": canvas, draw
#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

== Benchmark Harness
To evaluate the effectiveness across the sequential, asynchronous, multiprocessing, free-threaded, pipelined, and Jython approaches introduced in @Methods, we collect the metrics listed in @tab:metrics. CPU time shows whether a speedup comes from using more cores or from doing less work, and CPU utilisation shows how effectively the cores are used.

Memory footprint is also important because the concurrency models differ in memory overhead. Multiprocessing spawns separate operating system processes that duplicate memory pages as workers modify inherited objects. Jython executes inside a @JVM, which incurs a high baseline memory footprint from the virtual machine and its libraries, but its workers share a single address space and avoid duplicating data across workers. Free-threaded CPython workers likewise share a single address space within one process, avoiding both multi-process page duplication and @JVM startup overhead.

Because a run may consist of a launcher process that spawns a @JVM child process, a single multithreaded process, or a parent process with multiple workers, we aggregate both CPU time and memory across the entire process tree. @lst:process-tree-measurement shows how the harness queries `RUSAGE_CHILDREN` for cumulative descendant CPU time and polls `psutil` every 50 ms to sum @PSS across the active process tree. Because `time.sleep` runs after each traversal of `/proc`, the actual sampling period is 50 ms plus tree-traversal latency, which makes Peak @PSS a lower bound and may slightly skew wall time.

#figure(
  placement: auto,
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 8pt)
      #line-num-start.update(73)
      ```python
      def tree_memory_bytes(root_pid):
      ```

      #line-num-start.update(80)
      ```python
          root = psutil.Process(root_pid)
          processes = [root] + root.children(
              recursive=True
          )
      ```

      #line-num-start.update(85)
      ```python
          total_pss = 0
          for process in processes:
              try:
                  info = process.memory_full_info()
                  total_pss += info.pss
              except PSUTIL_ERRORS:
                  pass
      ```

      #line-num-start.update(97)
      ```python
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
  caption: [Process-tree CPU time and Peak @PSS aggregation. Simplified excerpt from #link("https://github.com/P9-Pygrametl/Workflow/blob/main/run_all/measure.py#L73-L148")[[measure.py]].],
) <lst:process-tree-measurement>

We report Peak @PSS rather than Virtual Memory Size or @RSS as our memory metric. Virtual Memory Size includes reserved address space that is not backed by physical RAM, such as the maximum virtual heap a @JVM reserves at startup. @RSS measures resident physical pages, but it counts shared pages in full for each process that maps them and therefore overstates memory when multiple processes share libraries or read-only pages. @PSS instead divides each shared page equally among the processes mapping it while counting private pages in full. Summing @PSS across the process tree therefore captures actual resident physical RAM for both single-process @JVM runs and multi-process worker trees.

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
          [CPU time divided by wall time],
          table.hline(),
        )
      },
      caption: [Metrics reported for each run.],
    ) <tab:metrics>
  ],
)

Beyond the metrics in @tab:metrics, the harness must run each benchmark in an isolated subprocess, reset the warehouse before each run, and verify that the output matches the sequential benchmark. Process isolation prevents interpreter state, memory fragmentation, or lingering workers from leaking across runs and ensures that CPU time and Peak @PSS are attributed to a single execution.

We evaluated _pyperf_ @pyperf, _pytest-benchmark_ @pytest-benchmark, and _perftester_ @perftester against our harness requirements, but none satisfy all of them. _pytest-benchmark_ and _perftester_ measure Python callables, and _perftester_ documents that it does not support multiple threads or processes @perftester. _pyperf_'s command mode times an external program and reports its maximum @RSS @pyperf, but not @PSS or tree-wide CPU time. None of the tools resets the warehouse or checks that each run produces the same output, so using one would still have left the experiment-specific work as custom code.

We therefore built _run\_all_, a small Python package that executes each benchmark under test as a fresh subprocess inside the measurement boundary shown in @fig:eval-architecture. The PostgreSQL servers run in separate containers outside the measured process tree, so their CPU time and memory are not included in the measurements. As shown in @fig:harness, _run\_all_ generates the source data once for a given workload, resets the warehouse by dropping and recreating its schema before each run, collects the metrics in @tab:metrics across the subprocess tree, and stores the results in SQLite.

#figure(
  placement: auto,
  canvas(length: 1cm, {
    import draw: *

    let navy = rgb("#17253a")
    let teal = rgb("#5b7a75")

    // A card with a coloured header strip, like the star-schema tables
    // A card with a coloured header strip, like the star-schema tables
    let card(x0, y0, x1, y1, head-h, head-fill, title, body) = {
      rect((x0, y1 - head-h), (x1, y1), fill: head-fill, stroke: 0.8pt + navy)
      rect((x0, y0), (x1, y1 - head-h), fill: white, stroke: 0.8pt + navy)
      content(
        ((x0 + x1) / 2, y1 - head-h / 2),
        text(
          fill: white,
          weight: "bold",
          size: 8pt,
          hyphenate: false,
          top-edge: "cap-height",
          bottom-edge: "baseline",
          title,
        ),
      )
      content(
        ((x0 + x1) / 2, (y0 + y1 - head-h) / 2),
        align(center, text(size: 8pt, hyphenate: false, top-edge: "cap-height", bottom-edge: "baseline", body)),
      )
    }

    let arrow-mark = (size: 0.15, fill: black)

    // Harness
    card(
      0,
      5.5,
      8,
      6.7,
      0.45,
      navy,
      [Benchmark harness],
      [Measures CPU time and peak @PSS],
    )

    // Measured region
    rect((0, 2.1), (8, 4.9), stroke: (paint: teal, thickness: 0.9pt, dash: "dashed"))
    content((0.25, 4.65), anchor: "west", text(
      size: 8pt,
      weight: "bold",
      hyphenate: false,
    )[Measured process tree])

    // Mini process tree: root with children
    rect((3.0, 3.65), (5.0, 4.2), fill: teal, stroke: 0.8pt + teal)
    content((4.0, 3.925), text(size: 8pt, fill: white, weight: "bold", hyphenate: false)[Root process])
    line((4.0, 3.65), (4.0, 3.3), stroke: 0.8pt)
    line((1.4, 3.3), (6.6, 3.3), stroke: 0.8pt)
    for x in (1.4, 4.0, 6.6) {
      line((x, 3.3), (x, 2.95), stroke: 0.8pt)
      rect((x - 1.0, 2.4), (x + 1.0, 2.95), fill: white, stroke: 0.8pt + teal)
      content((x, 2.675), text(size: 7.5pt, hyphenate: false)[Child process])
    }

    // Database containers, outside the measured region
    card(0, 0.3, 3.8, 1.5, 0.45, navy, [Source database], [Unmeasured PostgreSQL\ in Docker])
    card(4.2, 0.3, 8, 1.5, 0.45, navy, [Warehouse database], [Unmeasured PostgreSQL\ in Docker])

    // Arrows and labels
    line((4, 5.5), (4, 4.9), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((4.25, 5.2), anchor: "west", text(size: 7.5pt, hyphenate: false)[spawns and samples])

    // Source database to process tree (extract)
    line((1.9, 1.5), (1.9, 2.1), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((2.15, 1.8), anchor: "west", text(size: 7.5pt, hyphenate: false)[extract])

    // Process tree to warehouse (load)
    line((6.1, 2.1), (6.1, 1.5), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((6.35, 1.8), anchor: "west", text(size: 7.5pt, hyphenate: false)[load])
  }),
  caption: [Evaluation architecture. The harness measures the ETL process tree. The PostgreSQL containers run outside it and are not measured.],
) <fig:eval-architecture>

#figure(
  placement: auto,
  canvas(length: 1cm, {
    import draw: *

    let c-fact = rgb("#17253a")
    let c-border = rgb("#17253a")
    let measured-step = rgb("#5b7a75")
    let c-dim = rgb("#3c4654")

    // Loop steps are filled navy, steps outside the loop are outlined,
    // and the measured step is accented with the teal from the badges.
    let step(y, name, body, kind: "loop") = {
      let (fill, line-col, txt-col) = if kind == "outer" {
        (c-fact, c-fact, white)
      } else if kind == "measure" {
        (measured-step, measured-step, white)
      } else {
        (white, c-border, c-fact)
      }
      rect(
        (-2.4, y - 0.35),
        (2.4, y + 0.35),
        name: name,
        fill: fill,
        stroke: 0.8pt + line-col,
      )
      content((0, y), text(fill: txt-col, weight: "bold", size: 8pt, hyphenate: false, body))
    }

    step(0, "gen", [Generate source data], kind: "outer")
    step(-1.2, "reset", [Reset warehouse])
    step(-2.4, "run", [Run and measure subprocess], kind: "measure")
    step(-3.6, "check", [Validate run])
    step(-4.8, "save", [Save result])
    step(-6.0, "oracle", [Compare with oracle], kind: "outer")

    for (a, b) in (
      ("gen", "reset"),
      ("reset", "run"),
      ("run", "check"),
      ("check", "save"),
      ("save", "oracle"),
    ) {
      line(
        a + ".south",
        b + ".north",
        mark: (end: ">", fill: c-dim, size: 0.15),
        stroke: 0.8pt + c-dim,
      )
    }

    // Loop over repeats and benchmarks
    rect((-2.7, -5.25), (2.7, -0.75), stroke: (dash: "dashed", thickness: 0.6pt, paint: c-dim))
    content(
      (-2.95, -3.0),
      angle: 90deg,
      text(size: 8pt, fill: c-dim)[for each repeat and benchmark],
    )
  }),
  caption: [Benchmark procedure for a single workload. Steps inside the dashed box repeat for every benchmark and repeat.],
) <fig:harness>

After each run, the harness validates the warehouse and stores a fingerprint of its content with the result. The structural check requires exit code zero, a non-empty fact table, and no fact rows that reference a missing dimension row. Once all runs at a given workload have finished, a deep check compares the fingerprint of the warehouse with that of a reference run of the original sequential benchmark designated as the _oracle_. Surrogate keys depend on insertion order, so parallel runs cannot be compared row by row. Instead, one SQL query returns the row count and the sum of 64-bit hashes of every dimension row without its surrogate key and of every fact row joined to its dimensions on business keys. Since a sum does not depend on row order, neither does the fingerprint. A run whose fingerprint differs from the oracle is marked invalid.

This validation uncovered a concurrency bug in pygrametl's `SharedConnectionWrapperClient`: `commit()` enqueued the commit command before waiting for workers to finish flushing their remaining operations, allowing trailing dimension inserts to be omitted from the committed transaction and leaving orphaned fact rows. We fixed this by joining the workers prior to enqueuing the commit and took all reported measurements with the patched code.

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

Testing all combinations is infeasible: across the 16 benchmarks, exhaustive search spans 2,960 configurations. We therefore use Coordinate Descent @wright2015coordinate, tuning one parameter at a time while holding the others fixed. A pass visits all exposed parameters of a benchmark in randomized order; for each parameter, every candidate value is run twice following @fig:harness to mitigate single-run jitter, and the value with the lowest median wall time is retained. Passes repeat until a pass makes no changes or a cap of three passes is reached, which bounds worst-case cost to 1,236 runs and suffices given the two to five discrete parameters per benchmark. The trade-off is that Coordinate Descent finds a local optimum and does not jointly tune interacting parameters such as `batchsize` and `queuesize`. Because an incumbent configuration is re-evaluated as subsequent parameters are tuned, final selection considers only configurations measured at least four times and selects the one with the lowest median wall time.

@tab:tuning-sensitivity gives the tuning sensitivity and @tab:tuning-selected gives the configurations selected by the tuning procedure. Across the sequential and sequential async benchmarks, the per-benchmark spread between the best and worst tested configuration ranges from 43% to 75%. The eight parallel CPython benchmarks range from 10% to 27%, the two Jython benchmarks are 6% and 12%, and pipeline sequential and sequential bulk are both 9%.
