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
      (row.source_rtt_ms == "0" and row.warehouse_rtt_ms == "0")
        or (row.source_rtt_ms == "5" and row.warehouse_rtt_ms == "0")
        or (row.source_rtt_ms == "0" and row.warehouse_rtt_ms == "5")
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
