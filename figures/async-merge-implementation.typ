#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)

      #show raw.line: it => [
        #box(width: 14pt, align(right)[
          #text(fill: rgb("#808080"), size: 6.5pt)[
            #(it.number + 187)
          ]
        ])
        #h(5pt)
        #it.body
      ]

      ```python
      if keyval1 == keyval2:
          for part in rows2:
              resrow = row1.copy()
              resrow.update(part)
              yield resrow

          row1 = await anext(iter1, None)

          if row1 is None:
              break

          keyval1 = row1[self.__key1]
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [
    Excerpt from
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/asyncdatasources.py#L188-L199")[[AsyncMergeJoiningSource]].
  ],
) <lst-async-merge-implementation>
