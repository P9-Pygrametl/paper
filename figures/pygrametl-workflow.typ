// ── Colours ───────────────────────────────────────────
#let c-dark = rgb("#17253a")
#let c-green = rgb("#5b7a75")
#let c-line = rgb("#3c4654")

// ── Components ────────────────────────────────────────
#let stage(title, subtitle, fill: c-dark) = block(
  width: 150pt,
  height: 30pt,
  radius: 2pt,
  fill: fill,
  align(center + horizon)[
    #text(fill: white, weight: "bold", size: 7.5pt, title)
    #linebreak()
    #text(fill: white, size: 6.5pt, subtitle)
  ],
)

// Vertical downward arrow (shaft + arrowhead)
#let arrow(x, y, length) = {
  place(
    top + left,
    dx: x,
    dy: y,
    line(
      start: (0pt, 0pt),
      end: (0pt, length),
      stroke: 0.7pt + c-line,
    ),
  )
  place(
    top + left,
    dx: x - 2.5pt,
    dy: y + length - 3.5pt,
    polygon(
      ..((0pt, 0pt), (2.5pt, 3.5pt), (5pt, 0pt)),
      fill: c-line,
      stroke: none,
    ),
  )
}

// ── Figure ────────────────────────────────────────────
#figure(
  align(center)[
    #block(width: 200pt, height: 214pt, [
      #place(top + left, dx: 25pt, dy: 0pt)[
        #stage("Data sources", "Databases, files, APIs", fill: c-green)
      ]
      #arrow(100pt, 30pt, 16pt)

      #place(top + left, dx: 25pt, dy: 46pt)[
        #stage("Extract", "SQLSource & CSVSource")
      ]
      #arrow(100pt, 76pt, 16pt)

      #place(top + left, dx: 25pt, dy: 92pt)[
        #stage("Transform", "Python code & Dimension")
      ]
      #arrow(100pt, 122pt, 16pt)

      #place(top + left, dx: 25pt, dy: 138pt)[
        #stage("Load", "FactTable")
      ]
      #arrow(100pt, 168pt, 16pt)

      #place(top + left, dx: 25pt, dy: 184pt)[
        #stage("Data warehouse", "", fill: c-green)
      ]
    ])
  ],
  kind: image,
  caption: [A `pygrametl` workflow is built from Python classes for each stage: sources for extraction, dimension objects for transformation, and fact tables for loading.],
) <fig-pygrametl-workflow>
