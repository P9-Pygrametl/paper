#import "../helpers/results-common.typ": *

// Show mean ± sample standard deviation in the main-results tables.
#let table-spread = true

#let metric-cell(group, metric, d: 1) = {
  let v = values-for(group, table-page, metric)
  if v.len() == 0 {
    [-]
  } else if table-spread {
    [#fmt(mean(v), d: d) ± #fmt(std(v), d: d)]
  } else {
    [#fmt(mean(v), d: d)]
  }
}

// Speedup is consistently relative to the sequential CPython baseline.
#let speedup-cell(group) = {
  let base = values-for(baseline, table-page, "wall_seconds")
  let v = values-for(group, table-page, "wall_seconds")
  if base.len() == 0 or v.len() == 0 {
    [-]
  } else {
    [#fmt(mean(base) / mean(v), d: 2)]
  }
}

#let full-summary-table() = {
  let body = groups
    .map(group => (
      [#group-name(group)],
      [#runtime-name(group.at(1))],
      metric-cell(group, "wall_seconds"),
      speedup-cell(group),
      metric-cell(group, "peak_pss_mb", d: 0),
      metric-cell(group, "cpu_percent", d: 0),
    ))
    .flatten()

  set text(size: 10pt)
  set par(justify: false)
  table(
    columns: (1fr, auto, auto, auto, auto, auto),
    stroke: none,
    align: (x, y) => if y == 0 {
      (left + horizon, left + horizon, center, center, center, center).at(x)
    } else {
      (left, left, right, right, right, right).at(x)
    },
    table.hline(),
    table.header[*Benchmark*][*Runtime*][*Time\ (s)*][*Speedup\ (x)*][*Peak PSS\ (MB)*][*CPU util.\ (%)*],
    table.hline(),
    ..body,
    table.hline(),
  )
}

// General summary table. Pass only the groups relevant to a subsection.
#let summary-table(selected-groups: groups) = {
  let body = selected-groups
    .map(group => (
      [#group-name(group)],
      [#runtime-name(group.at(1))],
      metric-cell(group, "wall_seconds"),
      speedup-cell(group),
      metric-cell(group, "peak_pss_mb", d: 0),
      metric-cell(group, "cpu_percent", d: 0),
    ))
    .flatten()

  set text(size: 10pt)
  set par(justify: false)
  table(
    columns: (1fr, auto, auto, auto, auto, auto),
    stroke: none,
    align: (x, y) => if y == 0 {
      (left + horizon, left + horizon, center, center, center, center).at(x)
    } else {
      (left, left, right, right, right, right).at(x)
    },
    table.hline(),
    table.header[
      *Benchmark*
    ][
      *Runtime*
    ][
      *Time\ (s)*
    ][
      *Speedup\ (x)*
    ][
      *Peak PSS\ (MB)*
    ][
      *CPU util.\ (%)*
    ],
    table.hline(),
    ..body,
    table.hline(),
  )
}

#let baseline-table() = summary-table(selected-groups: (baseline,))

#let parallel-groups = groups-named((
  "sequential free-threading",
  "multiprocessing",
  "free-threading",
  "free-threading",
  "jython sequential",
  "jython multiprocessing",
))

#let parallel-table() = summary-table(selected-groups: parallel-groups)

#let bulk-groups = groups-named((
  "sequential bulk",
  "multiprocessing bulk",
  "free-threading bulk",
))

#let bulk-table() = summary-table(selected-groups: bulk-groups)

#let async-groups = (
  "sequential async",
  "multiprocessing async",
  "free-threading async",
  "sequential free-threading async",
).map(group-named)

#let async-comparison-table() = summary-table(selected-groups: async-groups)

#let pipeline-groups = (
  "pipeline sequential",
  "pipeline multiprocessing",
  "pipeline free-threading",
).map(group-named)

#let pipeline-comparison-table() = summary-table(selected-groups: pipeline-groups)

// #let pipeline-comparison-table() = {
//   let pairs = (
//     ("Sequential", "sequential", "pipeline sequential"),
//     ("Multiprocessing", "multiprocessing", "pipeline multiprocessing"),
//     ("Free-threading", "free-threading", "pipeline free-threading"),
//   )

//   let body = pairs
//     .map(pair => {
//       let conventional = group-named(pair.at(1))
//       let pipelined = group-named(pair.at(2))
//       (
//         [#pair.at(0)],
//         metric-cell(conventional, "wall_seconds"),
//         metric-cell(pipelined, "wall_seconds"),
//         speedup-cell(conventional),
//         speedup-cell(pipelined),
//       )
//     })
//     .flatten()

//   set text(size: 10pt)
//   set par(justify: false)
//   table(
//     columns: (1fr, auto, auto, auto, auto),
//     stroke: none,
//     align: (left, right, right, right, right),
//     table.hline(),
//     table.header[
//       *Benchmark*
//     ][
//       *Without pipeline\ (s)*
//     ][
//       *With pipeline\ (s)*
//     ][
//       *Without pipeline\ (x)*
//     ][
//       *With pipeline\ (x)*
//     ],
//     table.hline(),
//     ..body,
//     table.hline(),
//   )
// }

// Keep the complete benchmark table available for the appendix.
#let full-summary-table() = summary-table(selected-groups: groups)
