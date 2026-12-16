#import "figures/dict-transfer.typ": dict-transfer
#import "figures/tuning-sens.typ": tuning-selected-figure, tuning-sensitivity-figure
#import "figures/results-summary.typ": async-comparison-table, full-summary-table, summary-table
#import "figures/results-chart.typ": async-chart-groups, workload-figure
#import "@preview/codly:2.0.0" as codly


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
== Latency Results
#include "chapters/result_latency.typ"

== Async / Await results
#workload-figure(
  async-chart-groups,
  [Mean execution time (left) and mean total CPU time (right) by workload for synchronous and asynchronous database access.],
  legend-columns: 3,
  placement: none,
  scope: "column",
) <fig:async-results>

#figure(
  async-comparison-table(),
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

// Sequential CPython reference, pooled over all core counts (it does not scale).
#let seq-group = all-groups.filter(g => group-name(g) == "sequential" and not g.at(1).ends-with("t")).first()

#let seq-baseline = mean(
  (1, 2, 4, 8).map(c => values-for(seq-group, c, "wall_seconds")).flatten(),
)

#let vs-seq-of(group, cores) = {
  let value = mean(values-for(group, cores, "wall_seconds"))
  if value == none { none } else { seq-baseline / value }
}

#let vs-seq-cell(group, cores) = {
  let s = vs-seq-of(group, cores)
  if s == none { [-] } else { [#fmt(s, d: 2) ×] }
}

#let scaling-table() = {
  let body = all-groups
    .map(group => (
      [#group-name(group)],
      metric-cell(group, 1),
      metric-cell(group, 2),
      metric-cell(group, 4),
      metric-cell(group, 8),
      speedup-cell(group, 8),
      vs-seq-cell(group, 8),
    ))
    .flatten()

  set text(size: 10pt)
  table(
    columns: (1fr, auto, auto, auto, auto, auto, auto),
    stroke: none,
    align: (left, right, right, right, right, right, right),
    table.hline(),
    table.header[*Benchmark*][*1 core*][*2 cores*][*4 cores*][*8 cores*][*8/1*][*vs. seq.*],
    table.hline(),
    ..body,
    table.hline(),
  )
}

#figure(
  scaling-table(),
  caption: [
    Wall time at 100-webpage workload by available @P-core:pla (mean ± sample standard deviation over 10 runs). The 8/1 speedup is relative to the same benchmark on one @P-core, while vs. seq. is the speedup at eight @P-core:pla relative to sequential CPython.
  ],
) <tab:scaling>


== Tested Postgres config
#figure(
  block(breakable: false, width: 100%, inset: 5pt, align(left)[
    #show: codly.set_(number-enabled: false)
    ```conf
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
  caption: [Tested Postgres config],
)<lst:postgres-config>
