#import "../helpers/results-common.typ": *

#let table-spread = true // "mean ± std" in the table

// ---------- Summary table ----------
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

#let speedup-cell(group) = {
  let base = values-for(baseline, table-page, "wall_seconds")
  let v = values-for(group, table-page, "wall_seconds")
  if base.len() == 0 or v.len() == 0 {
    [-]
  } else {
    [#fmt(mean(base) / mean(v), d: 2)]
  }
}

#let summary-table() = {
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

#figure(
  summary-table(),
  placement: top,
  scope: "parent", // spans both columns
  caption: [
    Results at 100-webpage workload (mean ± sample standard deviation over 30 runs). Speedup is the ratio of mean execution times relative to sequential. CPU utilisation is relative to one core (100% = one fully used core).
  ],
) <tab:summary>
