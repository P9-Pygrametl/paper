// Sequential and multiprocessing ETL phase profiles, 100 pages.
// Values are percentages of sampled execution time.

#let c-extract = rgb("#4c78a8")
#let c-extract-wait = rgb("#a9c0df")
#let c-transform = rgb("#8f9aa8")
#let c-transform-wait = rgb("#d5dae1")
#let c-load = rgb("#17253a")
#let c-load-wait = rgb("#7f8da1")
#let c-other = rgb("#b8a27a")
#let c-other-wait = rgb("#ddd3be")

// (label, color, sequential %, multiprocessing %)
#let categories = (
  ("Extract CPU", c-extract, 3.88, 0.91),
  ("Extract wait", c-extract-wait, 3.68, 0.50),
  ("Transform CPU", c-transform, 5.00, 4.11),
  ("Transform wait", c-transform-wait, 0.00, 14.28),
  ("Load CPU", c-load, 41.97, 28.29),
  ("Load wait", c-load-wait, 45.43, 51.12),
)

#let stacked-bar(value-index) = {
  let segments = categories.map(cat => (cat.at(value-index), cat.at(1))).filter(segment => segment.at(0) > 0)

  grid(
    columns: segments.map(segment => (segment.at(0) * 1fr)),
    column-gutter: 0pt,
    row-gutter: 0pt,
    ..segments.map(segment => rect(
      width: 100%,
      height: 15pt,
      fill: segment.at(1),
      stroke: none,
    )),
  )
}

#let bar-row(label, value-index) = (
  align(right + horizon)[
    #text(weight: "medium")[#label]
  ],
  block(
    width: 100%,
    inset: 0pt,
    stroke: 0.5pt + luma(150),
    clip: true,
  )[#stacked-bar(value-index)],
)

#let axis-scale = layout(size => {
  let labels = ("0%", "25%", "50%", "75%", "100%")
  let w = size.width
  box(width: 100%, height: 12pt)[
    #place(
      top + left,
      dx: 0pt,
      dy: 0pt,
      line(length: w, stroke: 0.5pt + luma(140)),
    )
    #for (i, label) in labels.enumerate() {
      let frac = i / (labels.len() - 1)
      let content = text(size: 6pt, fill: luma(90))[#label]
      let label-width = measure(content).width
      let x = if i == 0 {
        0pt
      } else if i == labels.len() - 1 {
        w - label-width
      } else {
        frac * w - label-width / 2
      }
      place(top + left, dx: x, dy: 2.5pt, content)
    }
  ]
})

#let legend = table(
  columns: (auto, 1fr, auto, auto),
  align: (left, left, right, right),
  stroke: none,
  column-gutter: 6pt,
  row-gutter: 1pt,
  table.header([], [*Segment*], [*Sequential*], [*Multiprocessing*]),
  ..categories
    .map(cat => (
      rect(
        width: 7pt,
        height: 7pt,
        fill: cat.at(1),
        stroke: none,
      ),
      [#cat.at(0)],
      [#cat.at(2)%],
      [#cat.at(3)%],
    ))
    .flatten(),
)

#figure(
  kind: image,
  block(width: 100%, inset: 3pt)[
    #set text(size: 7.5pt)
    #set par(justify: false)

    #grid(
      columns: (auto, 1fr),
      column-gutter: 8pt,
      row-gutter: 7pt,
      align: (right + horizon, left + horizon),
      ..bar-row([Sequential], 2),
      ..bar-row([Multiprocessing], 3),
      [],
      axis-scale,
    )

    #v(4pt)
    #legend
  ],
  caption: [
    Distribution of sampled execution time across ETL phases
  ],
) <fig-phase-profile>
