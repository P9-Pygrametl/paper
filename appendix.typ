#import "figures/dict-transfer.typ": dict-transfer
#import "figures/tuning-sens.typ": tuning-selected-figure, tuning-sensitivity-figure
#import "figures/results-summary.typ": async-comparison-table, full-summary-table, summary-table
#import "figures/results-chart.typ": async-chart-groups, workload-figure

= Dictionary Transfer
#figure(
  dict-transfer,
  caption: [Dictionary transfer throughput across different row sizes.],
) <fig:dict-transfer>

= Tuning Sensitivity
#tuning-sensitivity-figure()

= Selected Configurations
#tuning-selected-figure()

= Results <app:results-summary>
#figure(
  full-summary-table(),
  placement: top,
  scope: "parent",
  caption: [Summary of all implementations at the 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is relative to sequential CPython.],
) <tab:summary>

== Latency Results
#include "chapters/result_latency.typ"

== Async / Await results
#workload-figure(
  async-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for synchronous and asynchronous database access.],
  legend-columns: 3,
) <fig:async-results>

#figure(
  async-comparison-table(),
  placement: top,
  scope: "parent",
  caption: [Synchronous and asynchronous database-access benchmarks at the 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is relative to sequential CPython.],
) <tab:async>

= Scaling Results <app:cpu-scaling>
#import "helpers/results-common.typ": *

#let scaling-path = "results/scaling.csv"
#let page-size = 100

#let raw-data = csv(scaling-path, row-type: dictionary)

#let rows = raw-data.filter(row => (
  row.valid == "1" and row.returncode == "0" and int(row.pages) == page-size
))

#let all-groups = {
  let result = ()
  for row in rows {
    let group = (row.implementation, row.runtime)
    if not result.contains(group) { result.push(group) }
  }
  result.sorted(key: group => (group-name(group), runtime-name(group.at(1))))
}

#let values-for(group, cores, metric) = {
  rows
    .filter(row => (
      row.implementation == group.at(0) and row.runtime == group.at(1) and int(row.cores) == cores and row.at(metric) != ""
    ))
    .map(row => float(row.at(metric)))
}

#let mean(values) = {
  if values.len() == 0 { return none }
  values.sum() / values.len()
}

#let std(values) = {
  if values.len() == 0 { return none }
  let m = mean(values)
  calc.sqrt(
    values.map(x => calc.pow(x - m, 2)).sum() / calc.max(values.len() - 1, 1),
  )
}

#let fmt(value, d: 1) = {
  if value == none { return [–] }
  str(calc.round(value, digits: d))
}

#let metric-cell(group, cores) = {
  let v = values-for(group, cores, "wall_seconds")
  if v.len() == 0 {
    [-]
  } else {
    [#fmt(mean(v)) ± #fmt(std(v))]
  }
}

#let speedup-of(group, cores) = {
  let base = mean(values-for(group, 1, "wall_seconds"))
  let value = mean(values-for(group, cores, "wall_seconds"))
  if base == none or value == none { none } else { base / value }
}

#let speedup-cell(group, cores) = {
  let speedup = speedup-of(group, cores)
  if speedup == none {
    [-]
  } else {
    [#fmt(speedup, d: 2) ×]
  }
}

#let scaling-table() = {
  let body = all-groups
    .map(group => (
      [#group-name(group)],
      [#runtime-name(group.at(1))],
      metric-cell(group, 1),
      metric-cell(group, 2),
      metric-cell(group, 4),
      metric-cell(group, 8),
      speedup-cell(group, 8),
    ))
    .flatten()

  set text(size: 10pt)
  table(
    columns: (1fr, auto, auto, auto, auto, auto, auto),
    stroke: none,
    align: (left, left, right, right, right, right, right),
    table.hline(),
    table.header[*Benchmark*][*Runtime*][*1 core*][*2 cores*][*4 cores*][*8 cores*][*8/1*],
    table.hline(),
    ..body,
    table.hline(),
  )
}

== CPU-Core Scaling
To measure how the benchmarks use additional CPU cores, we pin the entire @ETL process tree to physical @P-core:pla with `taskset` and PostgreSQL pinned to @E-core:pla. The database therefore does not compete with the @ETL workers for @P-core:pla. @tab:scaling gives speedup at a workload of 100 for 1, 2, 4, and 8 @P-core:pla, relative to each benchmark's own one-core measurement, together with absolute means and standard deviations. A one-core run is the same benchmark restricted to one @P-core, and each benchmark uses its tuned configuration.

The parallel pipeline benchmarks gain most of their speed by four cores. Pipeline multiprocessing reaches 3.08x at four cores and 3.17x at eight, while free-threading reaches 2.77x and 3.24x. The last four cores add little, and neither benchmark fills all eight P-cores.

The multiprocessing benchmarks peak at four cores. Multiprocessing reaches 1.96x at four cores but falls to 1.31x at eight, while the async benchmark peaks at 2.08x and falls to 1.83x. At eight cores, the workers use less than two cores of CPU, so they are waiting rather than saturating the @P-core:pla. The 3.15t benchmarks keep improving through eight cores.

Jython sequential sees almost all of its speedup at two cores 1.91x, with very little additional gain up to eight cores 2.00x. Its CPU utilization rises above one core and its memory footprint grows to several gigabytes, so the process is not limited to one core. This is likely because the @JVM, garbage collector, and @JDBC connection wrapper use background threads, and the benchmark pins the process tree rather than a single thread. We did not isolate their contribution. Jython multiprocessing reaches 3.53x at eight cores, the largest relative gain, but uses roughly 9 to 38x the memory of every CPython benchmark.

#figure(
  scaling-table(),
  placement: top,
  scope: "parent",
  caption: [
    Wall time at 100-webpage workload by available @P-core:pla (mean ± sample standard deviation over 10 runs). Speedup is relative to the same benchmark on one @P-core.
  ],
) <tab:scaling>


== Tested Postgres config
#figure(
  block(breakable: false, width: 100%, inset: 5pt, align(left)[
    ```conf
    # WARNING (may prevent startup)
    # wal_compression = lz4 requires PostgreSQL compiled
    # with --with-lz4. Check build support:
    # SELECT enumvals FROM pg_settings WHERE name = 'wal_compression';
    #
    # io_method = io_uring requires PostgreSQL compiled
    # with --with-liburing, and io_uring allowed by the kernel
    # (kernel.io_uring_disabled sysctl) and by containers
    # (Docker default seccomp profile blocks it). Check build support:
    # SELECT enumvals FROM pg_settings WHERE name = 'io_method';
    #
    # NOTE
    # shared_buffers is large: reserve Linux huge pages
    # (vm.nr_hugepages) to reduce memory used by page tables
    # of each connection. Required number of huge pages
    # (with these settings, while the server is stopped):
    # postgres -D $PGDATA -C shared_memory_size_in_huge_pages

    # DB Version: 18
    # OS Type: Linux
    # DB Type: Web application
    # Total Memory (RAM): 64 GB
    # CPUs num: 20
    # Connections num: 20
    # Data Storage: NVMe storage
    # Total Data Size: 1x - 3x RAM

    max_connections = 20                 # restart required
    shared_buffers = 16GB                # restart required
    effective_cache_size = 48GB
    maintenance_work_mem = 4GB
    wal_buffers = 16MB                   # restart required
    random_page_cost = 1.1
    effective_io_concurrency = 1000
    maintenance_io_concurrency = 1000
    work_mem = 409MB
    jit = off
    wal_compression = lz4
    autovacuum_max_workers = 4
    autovacuum_work_mem = 1GB
    autovacuum_vacuum_cost_limit = 267
    io_method = worker                 
    min_wal_size = 1GB
    max_wal_size = 4GB                   # needs free disk space
    max_worker_processes = 20            # restart required
    max_parallel_workers_per_gather = 4
    max_parallel_workers = 20
    max_parallel_maintenance_workers = 4

    listen_addresses = '*'
    ```
  ]),
)<lst:postgres-config>
