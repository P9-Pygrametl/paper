#import "@preview/codly:2.0.0" as codly

#figure(
  [
    #[
      #show: codly.set_(offset: 187)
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
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [
    Excerpt from
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/asyncdatasources.py#L188-L199")[AsyncMergeJoiningSource].
  ],
) <lst-async-merge-implementation>
