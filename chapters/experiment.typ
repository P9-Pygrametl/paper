= Experimental Setup

This section describes the experimental environment and methodology used to evaluate the ETL approaches introduced in @Methods, including the benchmark harness and parameter-tuning procedure.

== Benchmark Harness
We define a _benchmark_ as a specific combination of an ETL approach, an execution runtime, and its configuration. Additionally, we evaluate a benchmark using a _workload_ consisting of four dataset sizes: 25, 50, 75, and 100 webpages, corresponding to 1.125, 2.25, 3.375, and 4.5 million fact rows, with 30 repetitions per workload. Execution order is randomized for each repetition to reduce systematic ordering effects. No warm-up runs are performed, as the evaluation aims to capture the cost of complete ETL executions.

#figure(
  {
    set par(justify: false)
    table(
      columns: (auto, auto),
      align: left + top,
      stroke: none,
      table.hline(),
      table.header[*Metric*][*Definition*],
      table.hline(),
      [Wall time], [Elapsed real time of the run],
      [CPU time], [Processor time of the run],
      [Peak @PSS], [Maximum sampled sum of the @PSS over the process tree],
      [CPU utilization],
      [CPU time divided by wall time],
      table.hline(),
    )
  },
  caption: [Metrics reported for each run.],
) <tab:metrics>
To evaluate the approaches introduced in @Methods, we collect the metrics listed in @tab:metrics. CPU time distinguishes speedups from parallel execution from reductions in computational work, while CPU utilization indicates how effectively the cores are used. Since a run may spawn multiple workers or a separate @JVM process, CPU time and memory are aggregated across the process tree: `RUSAGE_CHILDREN` provides cumulative descendant CPU time, and `psutil` samples the summed @PSS every 50 ms. CPU time and memory measurements include only the ETL process tree and exclude the resources consumed by the source and warehouse database servers.


We built _run\_all_, a small Python package that runs each benchmark in an isolated subprocess within the measurement boundary shown in @fig:eval-architecture. It generates source data once per workload, resets the warehouse by dropping and recreating its schema before each run, collects the metrics across the process tree, and stores the results in SQLite. Process isolation prevents interpreter state, memory fragmentation, and lingering workers from affecting subsequent runs.

#include "../figures/eval_architecture.typ"

After each run, the harness validates the resulting warehouse against the corresponding sequential benchmark, designated as the _oracle_, by comparing hashes of their contents. Matching hashes indicate that the execution approach produced the same warehouse data as the sequential implementation. This uncovered a concurrency bug in pygrametl's `SharedConnectionWrapperClient`: `commit()` could be enqueued before workers had flushed their remaining operations, causing trailing dimension inserts to be omitted and leaving orphaned fact rows. We fixed this by joining the workers before enqueuing the commit.

== Server Setup
#figure(
  {
    set par(justify: false)
    set text(size: 9.5pt)
    table(
      columns: (auto, 1fr),
      align: (left, left),
      stroke: none,

      table.hline(),
      table.header[*Component*][*Specification*],
      table.hline(stroke: 0.5pt),
      table.cell(colspan: 2)[_Hardware_],
      [CPU], [Intel Core Ultra 7 265KF],
      [Memory], [64 GB (2 x 32 GB) DDR5-6000],
      [Storage], [WD\_BLACK SN770 2 TB],
      [Motherboard], [TUF Gaming Z890-Plus WiFi],
      table.hline(stroke: 0.5pt),
      table.cell(colspan: 2)[_Software_],
      [OS], [Ubuntu 26.04.1 LTS,\ Linux 7.0.0-38-generic],
      [PostgreSQL], [18.6 (Docker, default configuration)],
      [Psycopg], [3.3.5 (psycopg-c)],
      table.hline(stroke: 0.4pt + luma(180)),
      table.cell(colspan: 2)[_Python Runtimes_],
      [CPython], [3.15.1 (default @GIL) and \ 3.15.1t (free-threaded), \ via uv @AstralUV (Clang 23.1.3)],
      [Jython], [2.7.3 on OpenJDK 1.8.0\_512 (PostgreSQL JDBC 42.7.10)],
      table.hline(),
    )
  },
  caption: [Hardware and software environment used for all benchmarks.],
) <tab:environment>

All benchmarks use the hardware and software listed in @tab:environment. The processor has 8 @P-core:pla and 12 @E-core:pla. Using `taskset`, we pin the @ETL process tree to the @P-core:pla and the PostgreSQL containers to the @E-core:pla to avoid competition for CPU cores and scheduling differences between core types. The source and warehouse databases run in separate PostgreSQL 18.6 Docker containers with the default configuration. Preliminary tests with a pgtune-generated data-warehouse configuration @pgtune showed negligible execution-time differences across sequential, parallel, and pipelined runs, so we retain the defaults. The tested configuration is provided in @lst:postgres-config. CPython benchmarks use the compiled psycopg-c implementation rather than the slower pure-Python implementation, which calls libpq through ctypes and adapts rows in Python.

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

The parameters investigated for throughput are listed in @tab:tuning. `batchsize` controls the number of rows or operations grouped into a batch, and `queuesize` controls the number of batches that can be queued by decoupled dimensions, fact tables, and `ProcessSource`; `bulksize` sets the number of fact rows accumulated before a `COPY`; and `fetchsize` sets the number of source rows retrieved per database round trip. Unlike the application-level parameters configured in code, `-Xmx` is passed as a command-line argument to the @JVM to set the maximum heap size for the Jython benchmarks.

Candidate values were selected from preliminary development runs to cover a broad range of configurations. Since optimal values depend on workload size, we tune each benchmark using the largest workload of 4.5 million fact rows and reuse the selected configurations for smaller workloads.

Exhaustive search across the 16 benchmarks would require 2,960 configurations. Instead, we use Coordinate Descent @wright2015coordinate, tuning one parameter at a time while holding the others fixed. Each pass visits a benchmark's parameters in randomized order; every candidate is evaluated three times, and the value with the lowest median wall time is retained. Passes stop when a pass makes no changes or after three passes, limiting the worst case to 1,236 runs. This approach finds a local optimum and does not jointly tune interacting parameters. Since configurations retained in earlier passes are re-evaluated during tuning, final selection considers only configurations measured at least four times and chooses the one with the lowest median wall time.
