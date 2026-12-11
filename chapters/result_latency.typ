#import "@preview/lilaq:0.6.0" as lq
#import "../helpers/results-common.typ": *

#let latency-path = "../results/latency.csv"
#let latency-page = 5

#let raw-latency = csv(latency-path, row-type: dictionary)
#let latency-rows = raw-latency.filter(row => (
  row.valid == "1"
    and row.returncode == "0"
    and int(row.pages) == latency-page
    and row.source_rtt_ms != ""
    and row.warehouse_rtt_ms != ""
    and row.wall_seconds != ""
    and (
      (row.source_rtt_ms == "0" and row.warehouse_rtt_ms == "0") or (row.source_rtt_ms == "5" and row.warehouse_rtt_ms == "0") or (row.source_rtt_ms == "0" and row.warehouse_rtt_ms == "5")
    )
))

#let condition-of(row) = (int(row.source_rtt_ms), int(row.warehouse_rtt_ms))

#let latency-values(group, condition) = {
  latency-rows
    .filter(row => (
      row.implementation == group.at(0) and row.runtime == group.at(1) and condition-of(row) == condition
    ))
    .map(row => float(row.wall_seconds))
}

#let latency-mean(group, condition) = {
  let values = latency-values(group, condition)
  if values.len() == 0 { none } else { mean(values) }
}

// Preserve a sensible order: legacy modes first, then pipeline, then bulk.
#let latency-order = (
  ("cpygrametl1_db", "cpython-3.15"),
  ("cpygrametl1_db", "cpython-3.15t"),
  ("cpygrametl2_db", "cpython-3.15"),
  ("cpygrametl2_db", "cpython-3.15t"),
  ("cpygrametl1_async_db", "cpython-3.15"),
  ("cpygrametl1_async_db", "cpython-3.15t"),
  ("cpygrametl2_async_db", "cpython-3.15"),
  ("cpygrametl2_async_db", "cpython-3.15t"),
  ("jython1", "jython-2.7"),
  ("jython2", "jython-2.7"),
  ("pipeline sequential", "cpython-3.15"),
  ("pipeline multiprocessing", "cpython-3.15"),
  ("pipeline free-threading", "cpython-3.15t"),
  ("seq_bulk", "cpython-3.15"),
  ("parallel_bulk", "cpython-3.15"),
  ("parallel_bulk", "cpython-3.15t"),
)

#let latency-groups = {
  let groups = ()
  for row in latency-rows {
    let group = (row.implementation, row.runtime)
    if not groups.contains(group) { groups.push(group) }
  }
  let ordered = latency-order.filter(group => groups.contains(group))
  let extra = groups.filter(group => not ordered.contains(group))
  ordered + extra
}

#let chart-groups = latency-groups.filter(group => (
  latency-mean(group, (0, 0)) != none and latency-mean(group, (5, 0)) != none and latency-mean(group, (0, 5)) != none
))

#let latency-chart() = {
  if chart-groups.len() == 0 {
    return [Chart pending: no benchmark has all three latency conditions yet.]
  }

  let n = chart-groups.len()

  let points = chart-groups
    .enumerate()
    .map(((i, group)) => (
      y: n - i,
      name: label-of(group),
      base: latency-mean(group, (0, 0)),
      source: latency-mean(group, (5, 0)),
      warehouse: latency-mean(group, (0, 5)),
    ))

  lq.diagram(
    width: 100%,
    height: 11cm,
    xaxis: (
      scale: "log",
      ticks: (1, 10, 100, 1000),
      subticks: none,
      exponent: none,
    ),
    yaxis: (
      ticks: points.map(point => (point.y, point.name)),
      subticks: none,
    ),
    xlim: (0.8, 500),
    ylim: (0.5, n + 0.5),
    legend: none,
    xlabel: [Wall time (s, logarithmic scale)],
    ..points.map(point => lq.hlines(
      point.y,
      min: calc.min(point.base, point.warehouse),
      max: calc.max(point.base, point.warehouse),
      stroke: 0.5pt + luma(185),
      z-index: 1,
    )),
    ..points.map(point => lq.scatter(
      (point.base,),
      (point.y,),
      mark: "o",
      color: luma(110),
      size: 4pt,
    )),
    ..points.map(point => lq.scatter(
      (point.source,),
      (point.y,),
      mark: "s",
      color: rgb("#0072B2"),
      size: 5pt,
    )),
    ..points.map(point => lq.scatter(
      (point.warehouse,),
      (point.y,),
      mark: "d",
      color: rgb("#D55E00"),
      size: 5.5pt,
    )),
  )
}

#let latency-legend() = {
  show lq.selector(lq.legend): set text(size: 8pt)
  show: lq.set-grid(stroke: none)

  lq.diagram(
    width: 100%,
    height: 1.2cm,
    xaxis: none,
    yaxis: none,
    legend: (position: top + center),
    lq.plot(
      (),
      (),
      mark: "o",
      color: luma(110),
      label: [0 ms (proxied baseline)],
    ),
    lq.plot(
      (),
      (),
      mark: "s",
      color: rgb("#0072B2"),
      label: [+5 ms source RTT],
    ),
    lq.plot(
      (),
      (),
      mark: "d",
      color: rgb("#D55E00"),
      label: [+5 ms warehouse RTT],
    ),
  )
}

#let latency-cell(group, condition) = {
  let values = latency-values(group, condition)
  if values.len() == 0 {
    [-]
  } else {
    let average = mean(values)
    let spread = std(values)
    let digits = if values.len() < 2 {
      if average < 10 { 2 } else { 1 }
    } else if spread < 0.01 {
      3
    } else if average < 10 or spread < 0.1 {
      2
    } else {
      1
    }
    if values.len() < 2 {
      [#fmt(average, d: digits)]
    } else {
      [#fmt(average, d: digits) ± #fmt(spread, d: digits)]
    }
  }
}

#let latency-table() = {
  let body = latency-groups
    .map(group => (
      [#group-name(group)],
      [#runtime-name(group.at(1))],
      latency-cell(group, (0, 0)),
      latency-cell(group, (5, 0)),
      latency-cell(group, (0, 5)),
    ))
    .flatten()

  set par(justify: false)

  table(
    columns: (1fr, auto, auto, auto, auto),
    stroke: none,
    align: (left, left, right, right, right),
    table.hline(),
    table.header[*Benchmark*][*Runtime*][*0 ms*][*+5 ms source*][*+5 ms warehouse*],
    table.hline(),
    ..body,
    table.hline(),
  )
}

== Source and Warehouse Latency

#figure(
  layout(size => stack(
    dir: ttb,
    spacing: 0.4em,
    latency-chart(),
    latency-legend(),
  )),
  placement: top,
  scope: "parent",
  caption: [
    Wall time at the 5-page workload when 5 ms RTT is added to the source or the warehouse, compared with the proxied 0 ms baseline. Means over up to 100 valid runs for the pipeline and bulk modes and up to 5 valid runs for the remaining benchmarks; note the logarithmic scale.
  ],
) <fig:latency>

#figure(
  latency-table(),
  placement: top,
  scope: "parent",
  caption: [
    Wall time at the 5-page workload by network condition (mean ± sample standard deviation). The 0 ms condition is the proxied baseline. Pipeline and bulk modes are measured over up to 100 valid runs and the remaining benchmarks over up to 5 valid runs.
  ],
) <tab:latency>

To attribute the measured waiting time to extraction or loading, we add 5 ms of @RTT to one database connection at a time with #link("https://github.com/Shopify/toxiproxy")[Toxiproxy], a TCP proxy for simulating network conditions, and rerun the 5-page workload with the benchmark configurations. The delay is split evenly between the request and response directions, and the 0 ms condition is a proxied baseline, so all comparisons are made within the proxied setup. @fig:latency visualises the change, and @tab:latency gives the absolute means and standard deviations.

The warehouse dominates. With 5 ms added to the warehouse, every benchmark that maintains the page dimension row by row converges to roughly 276-281 s, whether it uses sequential execution, multiprocessing, free-threading, or Jython, while the pipeline and bulk modes remain between about 1.1 and 1.4 s. The added time is consistent with roughly 50k serialized round trips, about twice the 24,321 page rows. Each new page member requires a lookup that misses the cache followed by an insert, and every implementation executes these two statements one at a time on a shared warehouse connection. Concurrency changes who waits, not how many waits there are. Pipelining reduces the same chain to roughly 20-40 round trips.

A different remedy removes the chain instead of hiding it. The bulk loading approach introduced in @bulk keeps the current version of each member in memory, finalizes superseded versions, and inserts them in bulk. At 5 ms warehouse RTT, pipeline free-threading and free-threading bulk finish in about 1.1--1.2 s, the multiprocessing pipeline and bulk modes in about 1.4 s, and the sequential pipeline and bulk modes in about 2.0--2.1 s. The free-threading pipeline and bulk modes use about 270--300% CPU, the multiprocessing pipeline and bulk modes about 210--260%, and the row-by-row modes 2--10%; the sequential pipeline and bulk modes stay below one core. The wall-time difference is therefore caused by waiting for warehouse responses, rather than by differences in computational work. The sequential bulk mode uses an explicit multi-row loader and does not depend on a vendor-specific protocol feature. The dominant cost is therefore row-by-row SCD maintenance rather than database round trips in general.

Source latency is much less consequential. The sequential row-by-row builds pay about 4 s and their asynchronous counterparts 1.6--2.0 s. The multiprocessing row-by-row modes pay 0.2--0.8 s, the free-threaded row-by-row modes 1.0--1.7 s, and the pipelined and bulk modes at most about 0.4 s. These changes are small relative to the warehouse condition.

These results explain the local measurements: pipelining targets the binding warehouse bottleneck, and the bulk loader confirms that the same cost can be removed without pipeline mode, whereas asynchronous extraction targets the source, which the fetch size already amortises in the local setup. Concurrency alone does not reduce serialised warehouse waits.
