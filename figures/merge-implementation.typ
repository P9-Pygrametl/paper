#import "@preview/codly:2.0.0" as codly

#figure(
  [
    #[
      #show: codly.set_(offset: 366)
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
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [
    Excerpt from
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/datasources.py#L367-L374")[MergeJoiningSource].
  ],
) <lst-merge-implementation>
