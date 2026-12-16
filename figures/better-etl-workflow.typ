#let color = rgb("#17253a")
#let at(x, y, body) = place(top + left, dx: x, dy: y, body)

// Database cylinder: left x, centre y of the top ellipse, width, ellipse radius, ring spacing
#let database(x, y, w, ry, step) = {
  let s = stroke(paint: color, thickness: 7.5pt, cap: "round")
  let k = 0.5523 // Bézier constant for elliptical arcs
  let (rx, h) = (w / 2, 4 * step)
  at(x, y - ry, ellipse(width: w, height: 2 * ry, stroke: s))
  for i in range(1, 5) {
    let cy = y + i * step
    at(0pt, 0pt, curve(
      stroke: s,
      curve.move((x, cy)),
      curve.cubic((x, cy + k * ry), (x + rx - k * rx, cy + ry), (x + rx, cy + ry)),
      curve.cubic((x + rx + k * rx, cy + ry), (x + w, cy + k * ry), (x + w, cy)),
    ))
  }
  for px in (x, x + w) {
    at(0pt, 0pt, line(start: (px, y), end: (px, y + h), stroke: s))
  }
}

#let transform-shape(cx, cy) = {
  let s = stroke(paint: color, thickness: 6pt, join: "round", cap: "round")
  let p(r, a) = (cx + r * calc.cos(a), cy + r * calc.sin(a))
  let path(pts, closed: false) = at(0pt, 0pt, curve(stroke: s, curve.move(pts.first()), ..pts.slice(1).map(q => curve.line(q)), ..if closed { (curve.close(),) }))
  let ring(x, y, r) = at(x - r, y - r, circle(radius: r, stroke: s))
  // gear
  path(
    range(8)
      .map(i => {
        let a = i * 45deg
        (p(32pt, a - 15deg), p(43pt, a - 9deg), p(43pt, a + 9deg), p(32pt, a + 15deg))
      })
      .join(),
    closed: true,
  )
  ring(cx, cy, 16pt)
  // arrows: top-right, then bottom-left
  for turn in (0deg, 180deg) {
    path(range(25).map(i => p(70pt, turn + 252deg + i * 4.5deg)))
    let end = turn + 360deg
    let (x, y) = p(70pt, end)
    let wing(a) = (x + 14pt * calc.cos(end + a), y + 14pt * calc.sin(end + a))
    path((wing(-135deg), (x, y), wing(-45deg)))
  }
  // input circle
  let (x, y) = p(76pt, 214deg)
  ring(x, y, 22pt)
  // output triangle
  let (x, y) = p(76pt, 33deg)
  path(((x, y - 26pt), (x + 27pt, y + 20pt), (x - 27pt, y + 20pt)), closed: true)
}

// Double-headed arrow from point a to point b
#let arrow(a, b) = {
  let s = stroke(paint: black, thickness: 5.5pt, cap: "round", join: "round")
  let angle = calc.atan2((b.at(0) - a.at(0)).pt(), (b.at(1) - a.at(1)).pt())
  at(0pt, 0pt, line(start: a, end: b, stroke: s))
  for (tip, dir) in ((a, angle), (b, angle + 180deg)) {
    let wing(off) = (
      tip.at(0) + 17pt * calc.cos(dir + off),
      tip.at(1) + 17pt * calc.sin(dir + off),
    )
    at(0pt, 0pt, curve(
      stroke: s,
      curve.move(wing(40deg)),
      curve.line(tip),
      curve.line(wing(-40deg)),
    ))
  }
}

#let label-at(x, y, body) = at(x - 150pt, y - 15pt, box(width: 300pt, height: 30pt, align(center + horizon, body)))

// ── Figure ────────────────────────────────────────────
#figure(
  layout(avail => {
    let natural-width = 1030pt
    let natural-height = 720pt
    let factor = avail.width / natural-width * 100%
    block(width: avail.width, height: natural-height * factor, {
      place(top + left, scale(
        factor,
        reflow: false,
        origin: top + left,
        box(width: natural-width, height: natural-height, {
          set text(font: ("Open Sans", "Noto Sans", "DejaVu Sans"), size: 22pt, weight: "bold")

          // Data sources and target
          database(62pt, 75pt, 106pt, 22pt, 24.5pt)
          // Ellipsis for the omitted data sources between 1 and N
          for dy in (-34pt, 0pt, 34pt) {
            at(115pt - 6pt, 340pt + dy - 6pt, circle(radius: 6pt, fill: color))
          }
          database(62pt, 507pt, 106pt, 22pt, 24.5pt)
          database(857pt, 291pt, 106pt, 22pt, 24.5pt)

          // Transformation shape
          transform-shape(495pt, 340pt)

          // Arrows
          arrow((203pt, 145pt), (362.77pt, 247.77pt))
          arrow((203pt, 340pt), (362.77pt, 340pt))
          arrow((203pt, 535pt), (362.77pt, 432.23pt))
          arrow((637pt, 340pt), (827pt, 340pt))

          // Labels
          label-at(115pt, 219pt)[Data Source 1]
          label-at(115pt, 651pt)[Data Source N]
          label-at(280pt, 295pt)[Extract]
          label-at(498pt, 440pt)[Transform]
          label-at(732pt, 295pt)[Load]
          label-at(910pt, 435pt)[Data Warehouse]
        }),
      ))
    })
  }),
  kind: image,
  caption: [Architectural overview of an @ETL workflow],
) <fig-etl-workflow>

