// listings.typ
#let line-num-start = state("line-num-start", 1)
#let line-num-step = state("line-num-step", 1)
#let line-num-enabled = state("line-num-enabled", true)

#let numbered-listings(body) = {
  show raw.where(block: true): it => context {
    if not line-num-enabled.get() { return it }
    let start = line-num-start.get()
    let step = line-num-step.get()

    grid(
      columns: (auto, 1fr),
      column-gutter: 0.8em,
      row-gutter: 0.45em,
      ..it
        .lines
        .map(line => {
          let n = start + line.number - 1
          let label = if line.text.trim() == "..." {
            []
          } else if calc.rem(n - start, step) == 0 {
            [#n]
          } else {
            []
          }
          (
            align(right, text(fill: luma(140), label)),
            if line.text == "" { sym.zws } else {
              let pos = line.text.position(regex("[^ ]"))
              let spaces = if pos == none { 0 } else { pos }
              if spaces == 0 {
                line.body
              } else {
                let wrap = measure("0" * spaces).width
                pad(left: wrap)[#sym.zws#h(-wrap)#line.body]
              }
            },
          )
        })
        .flatten()
    )
  }

  body
}
