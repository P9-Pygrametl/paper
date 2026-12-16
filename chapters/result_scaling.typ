#import "@preview/lilaq:0.6.0" as lq
#import "../helpers/results-common.typ": *

#let scaling-path = "../results/scaling.csv"
#let page-size = 100
#let core-counts = (1, 2, 4, 8)

#let raw-data = csv(scaling-path, row-type: dictionary)

#let rows = raw-data.filter(row => (
  row.valid == "1" and row.returncode == "0" and int(row.pages) == page-size
))

#let impl-colors = (
  cpygrametl1_db: rgb("#0072B2"),
  cpygrametl1_async_db: rgb("#009E73"),
  cpygrametl2_db: rgb("#E31A1C"),
  cpygrametl2_async_db: rgb("#CC79A7"),
  jython1: rgb("#000000"),
  jython2: rgb("#7F7F7F"),
  "pipeline free-threading": rgb("#6A3D9A"),
  "pipeline multiprocessing": rgb("#E69F00"),
  "pipeline sequential": rgb("#8C510A"),
  seq_bulk: rgb("#17A589"),
  parallel_bulk: rgb("#C2185B"),
)

#let impl-markers = (
  cpygrametl1_db: "o",
  cpygrametl1_async_db: "s",
  cpygrametl2_db: "^",
  cpygrametl2_async_db: "d",
  jython1: "+",
  jython2: "x",
  "pipeline free-threading": "p5",
  "pipeline multiprocessing": "v",
  "pipeline sequential": "s5",
  seq_bulk: "p6",
  parallel_bulk: ">",
)

#let group-markers = (
  "cpygrametl2_db/cpython-3.15t": "x",
  "cpygrametl1_db/cpython-3.15t": "s5",
  "cpygrametl1_async_db/cpython-3.15t": "v",
)

#let key-of(group) = group.at(0) + "/" + group.at(1)

#let marker-of(group) = group-markers.at(
  key-of(group),
  default: impl-markers.at(group.at(0), default: "o"),
)

#let color-of(group) = {
  let base = impl-colors.at(group.at(0), default: luma(120))
  if (group.at(0).starts-with("cpygrametl") or group.at(0) == "parallel_bulk") and group.at(1).ends-with("t") {
    base.lighten(45%)
  } else {
    base
  }
}

#let all-groups = {
  let result = ()
  for row in rows {
    let group = (row.implementation, row.runtime)
    if not result.contains(group) {
      result.push(group)
    }
  }
  result.sorted(key: group => (group-name(group), runtime-name(group.at(1))))
}

#let groups-named(names) = all-groups.filter(group => names.contains(group-name(group)))

#let cpython-scaling-groups = groups-named((
  "sequential",
  "multiprocessing",
  "multiprocessing async",
  "free-threading",
  "free-threading async",
))

#let pipeline-scaling-groups = groups-named((
  "pipeline sequential",
  "pipeline multiprocessing",
  "pipeline free-threading",
))

#let jython-scaling-groups = groups-named((
  "jython sequential",
  "jython multiprocessing",
))

#let values-for-core(group, cores, metric) = {
  rows
    .filter(row => (
      row.implementation == group.at(0)
        and row.runtime == group.at(1)
        and int(row.cores) == cores
        and row.at(metric) != ""
    ))
    .map(row => float(row.at(metric)))
}

#let mean-of(values) = {
  if values.len() == 0 {
    return none
  }
  values.sum() / values.len()
}

#let std-of(values) = {
  if values.len() == 0 {
    return none
  }
  let m = mean-of(values)
  calc.sqrt(
    values.map(x => calc.pow(x - m, 2)).sum() / calc.max(values.len() - 1, 1),
  )
}

#let fmt-scaling(value, d: 1) = {
  if value == none {
    return [–]
  }
  str(calc.round(value, digits: d))
}

#let metric-cell(group, cores) = {
  let v = values-for-core(group, cores, "wall_seconds")
  if v.len() == 0 {
    [-]
  } else {
    [#fmt-scaling(mean-of(v)) ± #fmt-scaling(std-of(v))]
  }
}

#let speedup-of(group, cores) = {
  let base = mean-of(values-for-core(group, 1, "wall_seconds"))
  let value = mean-of(values-for-core(group, cores, "wall_seconds"))
  if base == none or value == none {
    none
  } else {
    base / value
  }
}

#let speedup-cell(group, cores) = {
  let speedup = speedup-of(group, cores)
  if speedup == none {
    [-]
  } else {
    [#fmt-scaling(speedup, d: 2) ×]
  }
}

// Complete absolute wall-time table for the appendix.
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
  set par(justify: false)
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

#let scaling-chart(selected-groups) = {
  let plots = selected-groups.map(group => {
    let points = core-counts.map(c => (c, speedup-of(group, c))).filter(point => point.at(1) != none)
    lq.plot(
      points.map(point => point.at(0)),
      points.map(point => point.at(1)),
      mark: marker-of(group),
      color: color-of(group),
    )
  })

  lq.diagram(
    xlabel: [Available P-cores],
    ylabel: [Speedup (x)],
    legend: none,
    width: 100%,
    height: 7cm,
    xaxis: (ticks: core-counts, subticks: none),
    yaxis: (ticks: (1, 1.5, 2, 2.5, 3, 3.5, 4), subticks: none),
    ..plots,
  )
}

#let scaling-legend(selected-groups, columns: 3) = {
  let plots = selected-groups.map(group => lq.plot(
    (),
    (),
    mark: marker-of(group),
    color: color-of(group),
    label: group-name(group),
  ))

  show lq.selector(lq.legend): set grid(columns: (auto,) * columns, column-gutter: 1.2em)
  show lq.selector(lq.legend): set text(size: 8pt)
  show: lq.set-grid(stroke: none)

  lq.diagram(
    width: 100%,
    height: 1.7cm,
    xaxis: none,
    yaxis: none,
    legend: (position: top + center),
    ..plots,
  )
}

// Scaling figure used by the Results section.
#let scaling-figure(selected-groups, caption, legend-columns: 3) = figure(
  layout(size => stack(
    dir: ttb,
    spacing: 0.6em,
    scaling-chart(selected-groups),
    scaling-legend(selected-groups, columns: legend-columns),
  )),
  placement: top,
  scope: "parent",
  caption: caption,
)
