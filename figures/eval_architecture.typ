#import "@preview/cetz:0.3.4": canvas, draw

#figure(
  canvas(length: 1cm, {
    import draw: *

    let navy = rgb("#17253a")
    let teal = rgb("#5b7a75")

    let card(x0, y0, x1, y1, head-h, head-fill, title, body) = {
      rect((x0, y1 - head-h), (x1, y1), fill: head-fill, stroke: 0.8pt + navy)
      rect((x0, y0), (x1, y1 - head-h), fill: white, stroke: 0.8pt + navy)
      content(
        ((x0 + x1) / 2, y1 - head-h / 2),
        text(
          fill: white,
          weight: "bold",
          size: 8pt,
          hyphenate: false,
          top-edge: "cap-height",
          bottom-edge: "baseline",
          title,
        ),
      )
      content(
        ((x0 + x1) / 2, (y0 + y1 - head-h) / 2),
        align(center, text(size: 8pt, hyphenate: false, top-edge: "cap-height", bottom-edge: "baseline", body)),
      )
    }

    let arrow-mark = (size: 0.15, fill: black)

    card(
      0,
      5.6,
      8,
      6.8,
      0.45,
      navy,
      [Benchmark harness],
      [Measures CPU time and peak @PSS],
    )

    rect((0, 2.1), (8, 4.9), stroke: (paint: teal, thickness: 0.9pt, dash: "dashed"))
    content((0.25, 4.3), anchor: "west", text(
      size: 8pt,
      weight: "bold",
      hyphenate: false,
    )[Measured process \ tree])

    rect((3.0, 3.65), (5.0, 4.2), fill: teal, stroke: 0.8pt + teal)
    content((4.0, 3.925), text(size: 8pt, fill: white, weight: "bold", hyphenate: false)[Root process])
    line((4.0, 3.65), (4.0, 3.3), stroke: 0.8pt)
    line((1.4, 3.3), (6.6, 3.3), stroke: 0.8pt)
    for x in (1.4, 4.0, 6.6) {
      line((x, 3.3), (x, 2.95), stroke: 0.8pt)
      rect((x - 1.0, 2.4), (x + 1.0, 2.95), fill: white, stroke: 0.8pt + teal)
      content((x, 2.675), text(size: 7.5pt, hyphenate: false)[Child process])
    }

    card(0, 0.3, 3.8, 1.5, 0.45, navy, [Source database], [Unmeasured PostgreSQL\ in Docker])
    card(4.2, 0.3, 8, 1.5, 0.45, navy, [Warehouse database], [Unmeasured PostgreSQL\ in Docker])

    // Benchmark harness -> Root process (spawns)
    line((4, 5.6), (4, 4.2), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((3.8, 5.25), anchor: "east", text(size: 7.5pt, hyphenate: false)[spawns])

    // Benchmark harness -> Measured process tree boundary (samples from)
    line((5.6, 5.6), (5.6, 4.9), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((5.8, 5.25), anchor: "west", text(size: 7.5pt, hyphenate: false)[samples from])

    // Source database -> Process tree (extract)
    line((1.9, 1.5), (1.9, 2.1), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((2.1, 1.8), anchor: "west", text(size: 7.5pt, hyphenate: false)[extract])

    // Process tree -> Warehouse (load)
    line((5.4, 2.1), (5.4, 1.5), mark: (end: ">", ..arrow-mark), stroke: 0.8pt)
    content((5.25, 1.8), anchor: "east", text(size: 7.5pt, hyphenate: false)[load])

    // Warehouse <-> Process tree (bidirectional queries/metadata)
    line(
      (6.4, 1.5),
      (6.4, 2.1),
      mark: (start: ">", end: ">", ..arrow-mark),
      stroke: (paint: black, thickness: 0.8pt, dash: "dotted"),
    )
    content((6.55, 1.8), anchor: "west", text(size: 7.5pt, hyphenate: false)[queries])
  }),
  caption: [Evaluation architecture. The harness measures the ETL process tree. The PostgreSQL containers run outside it and are not measured.],
) <fig:eval-architecture>
