#import "@preview/abbr:0.3.1"
#show: abbr.show-rule
#abbr.config(style: it => it)
#include "abbr.typ"

#import "lib.typ": project

#import "@preview/codly:2.0.0" as codly

#show raw.where(block: true): set text(size: 7.5pt)
#show raw.where(block: true): codly.new
#show: codly.lang-set_(display-name: false)
#show codly.selector(): set text(size: 7.5pt)
#show: codly.theme("one-light", accent: rgb("8250df"), stroke: none)

#set page(paper: "a4", margin: (x: 2cm, y: 2.5cm), numbering: "1")
#set text(font: "New Computer Modern", size: 11pt)

#set par(justify: true, leading: 0.62em)

#show raw: set text(hyphenate: true)

#counter(page).update(1)

#set par(justify: false)
#align(center)[
  #text(15pt, weight: "bold")[
    Can Modern Python Make pygrametl Faster?
  ]
  #v(1.4em)

  #let person((name, user)) = align(center)[
    #text(11pt)[#name] \
    #text(8.5pt, fill: luma(90))[#user\@student.aau.dk]
  ]

  #let people = (
    ("Daniel Rantzau Bech", "dbech22"),
    ("Tobias Lundholm Bjerregaard", "tbjerr22"),
    ("Anders Mariegaard", "amarie20"),
    ("Andreas Mertz", "amertz22"),
    ("Simon Melgaard Skelkjær", "sskelk21"),
  )

  #align(center)[
    #block(width: 95%)[
      #grid(
        columns: (1fr,) * 6,
        column-gutter: 1em,
        row-gutter: 0.8em,
        ..people.slice(0, 3).map(p => grid.cell(colspan: 2, person(p))),
        grid.cell(colspan: 1, []),
        ..people.slice(3).map(p => grid.cell(colspan: 2, person(p))),
      )
    ]
  ]

  #text(10pt)[
    *Department of Computer Science, Aalborg University* \
    Aalborg, Denmark · Group cs-26-dt-9-04
  ]

  #text(9pt)[#link("https://github.com/P9-Pygrametl")[github.com/P9-Pygrametl]]
  #v(1.2em)
]
#set par(justify: true)

#set heading(numbering: "1.")

#columns(2)[
  #include "chapters/abstract.typ"
  #include "chapters/intro.typ"
  #include "chapters/relatedworks.typ"
  #include "chapters/background.typ"
  = Approaches to Performance Optimization <Methods>
  This section presents five approaches to improve the performance of `pygrametl`. We begin by studying the original sequential and parallel `pygrametl` implementations presented by Thomsen and Pedersen @Pygrametl2011, which we adapted to CPython from Jython and modified to extract data from a source database rather than CSV files. We use them as a basis for identifying opportunities for performance improvements. We investigate subinterpreters, free-threading and asynchronous programming to determine how modern Python features could improve @ETL workflows. PostgreSQL pipeline mode was identified during the migration from psycopg 2 to psycopg 3. Finally, we present a bulk-loading @SCD, which maintains the dimension from in-memory state and writes buffered versions in bulk rather than performing individual database lookups and writes.
  #include "chapters/pygram_profiling.typ"
  #include "chapters/freethreading.typ"
  #include "chapters/subvsmp.typ"
  #include "chapters/async.typ"
  #include "chapters/pipeline_mode.typ"
  #include "chapters/bulk.typ"
  #include "chapters/experiment.typ"
  #include "chapters/results.typ"
  #include "chapters/discussion.typ"
  #include "chapters/conclusion.typ"
  #include "chapters/futurework.typ"

  #bibliography("works.bib")
]

#pagebreak()

#counter(heading).update(0)
#set heading(
  numbering: (..nums) => {
    let n = nums.pos()
    if n.len() == 1 {
      numbering("A", n.at(0))
    } else {
      let parts = n.enumerate().map(((i, v)) => numbering(if i == 0 { "A" } else { "1" }, v)).join(".")
      parts + "."
    }
  },
  supplement: [Appendix],
)
#show heading: it => {
  if it.numbering == none { return it }
  context {
    let num = (it.numbering)(..counter(heading).get())
    set heading(numbering: none)
    // The replacement heading would otherwise inherit and re-apply the
    // original heading's font scaling, so reset to the document base size.
    set text(size: 11pt)
    if it.level == 1 {
      heading(level: it.level, [Appendix #num: #it.body])
    } else {
      heading(level: it.level, [#num #it.body])
    }
  }
}

#counter(figure.where(kind: image)).update(0)
#counter(figure.where(kind: table)).update(0)
#set figure(numbering: n => "A." + str(n))

#include "appendix.typ"

