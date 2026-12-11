// Multiprocessing ETL phase profile, 100 pages.
// Values are percentages of accumulated profiled process time.

#let c-extract = rgb("#4c78a8")
#let c-transform = rgb("#8f9aa8")
#let c-load = rgb("#17253a")
#let c-wait = rgb("#c7cdd6")

#let wall-data = (
  ("Extract", 1.24, c-extract),
  ("Transfom", 5.98, c-transform),
  ("Load", 24.97, c-load),
  ("Wait", 67.81, c-wait),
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
    Profiled time distribution across multiprocessing ETL phases.
  ],
) <fig-phase-profile-multiprocessing>
