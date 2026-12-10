#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)

      #show raw.line: it => [
        #box(width: 14pt, align(right)[
          #text(fill: rgb("#808080"), size: 6.5pt)[
            #(it.number + 366)
          ]
        ])
        #h(5pt)
        #it.body
      ]

      ```python
      if keyval1 == keyval2:
          # Output rows
          for part in rows2:
              resrow = row1.copy()
              resrow.update(part)
              yield resrow
          row1 = next(iter1)
          keyval1 = row1[self.__key1]
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [
    Excerpt from
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/datasources.py#L367-L374")[[MergeJoiningSource]].
  ],
) <lst-merge-implementation>
