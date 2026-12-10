// Sequential ETL phase profile, 100 pages, 0 ms artificial source RTT.
// Values are percentages of total ETL wall-clock time
// excluding data generation and schema reset.

#let c-page = rgb("#17253a")
#let c-extract = rgb("#4c78a8")
#let c-fact = rgb("#5b7a75")
#let c-transform = rgb("#8f9aa8")
#let c-date = rgb("#b8a27a")
#let c-test = rgb("#7a8c5b")
#let c-other = rgb("#c7cdd6")

#let wall-data = (
  ("Page dimension", 85.07, c-page),
  ("Extraction and merge", 5.18, c-extract),
  ("Fact insertion", 5.21, c-fact),
  ("Transformation", 0.92, c-transform),
  ("Date dimension", 2.04, c-date),
  ("Test dimension", 1.56, c-test),
)

#let point-on-circle(origin, radius, angle) = (
  origin.at(0) + radius * calc.cos(angle),
  origin.at(1) + radius * calc.sin(angle),
)

#let sector(origin, radius, start, end, fill) = {
  let steps = 100
  let points = (
    (origin,)
      + range(steps + 1).map(i => {
        let angle = start + (end - start) * i / steps
        point-on-circle(origin, radius, angle)
      })
  )

  polygon(
    ..points,
    fill: fill,
    stroke: 0.4pt + white,
  )
}

#let pie-chart(data, size: 110pt) = {
  let radius = size / 2
  let origin = (radius, radius)
  let total = data.map(item => item.at(1)).sum()

  block(width: size, height: size)[
    #{
      let current = -90deg

      for item in data {
        let next = current + 360deg * item.at(1) / total

        place(
          top + left,
          sector(
            origin,
            radius,
            current,
            next,
            item.at(2),
          ),
        )

        current = next
      }
    }
  ]
}

#figure(
  block(width: 100%, inset: 3pt)[
    #set text(size: 7pt)
    #set par(justify: false)

    #grid(
      columns: (auto, 1fr),
      column-gutter: 10pt,
      align: horizon,

      pie-chart(wall-data),

      grid(
        columns: (7pt, 1fr, auto),
        column-gutter: 4pt,
        row-gutter: 4pt,
        align: (horizon, left + horizon, right + horizon),

        ..wall-data
          .map(item => (
            rect(
              width: 7pt,
              height: 7pt,
              fill: item.at(2),
              stroke: none,
            ),
            [#item.at(0)],
            [#item.at(1)%],
          ))
          .flatten(),
      ),
    )
  ],
  caption: [
    Distribution of total ETL wall-clock time across phases for 100 pages
    without artificial source latency. Data generation and schema reset are
    excluded. Initialisation, commit and connection closure are omitted due to
    negligible durations, while remaining unattributed time is included as other.
  ],
) <fig-phase-profile>
