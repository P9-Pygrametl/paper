// ── Colors ───────────────────────────────────────────
#let c-dark = rgb("#17253a")
#let c-green = rgb("#17253a")
#let c-line = rgb("#3c4654")

// ── Components ────────────────────────────────────────
#let c-width = 172pt
#let c-height = 36pt

#let stage(title, subtitle, fill: c-dark) = block(
  width: c-width,
  height: c-height,
  radius: 2.5pt,
  fill: fill,
  align(center + horizon)[
    #set par(leading: 0.45em)
    #text(fill: white, weight: "bold", size: 11pt, title)
    #linebreak()
    #text(fill: white, size: 9.5pt, subtitle)
  ],
)

// Vertical downward arrow (shaft + arrowhead), centered in the gap
#let arrow = {
  let gap = 16pt
  let pad = 2pt
  let head = 5pt
  let shaft = gap - 2 * pad - head
  block(width: c-width, height: gap)[
    #place(center + top, dy: pad, dx: -2.5pt)[
      #line(
        start: (0pt, 0pt),
        end: (0pt, shaft),
        stroke: 0.9pt + c-line,
      )
    ]
    #place(center + top, dx: -2.5pt, dy: pad + shaft)[
      #polygon(
        ..((0pt, 0pt), (2.5pt, head), (5pt, 0pt)),
        fill: c-line,
        stroke: none,
      )
    ]
  ]
}

// ── Figure ────────────────────────────────────────────
#figure(
  align(center, stack(
    dir: ttb,
    spacing: 0pt,
    stage("Data sources", "Databases, files, APIs", fill: c-green),
    arrow,
    stage("Extract", "SQLSource & CSVSource"),
    arrow,
    stage("Transform", "Python code & Dimension"),
    arrow,
    stage("Load", "FactTable"),
    arrow,
    stage("Data warehouse", "", fill: c-green),
  )),
  kind: image,
  caption: [A `pygrametl` workflow is built from Python classes for each stage: sources for extraction, dimension objects for transformation, and fact tables for loading.],
) <fig-pygrametl-workflow>
