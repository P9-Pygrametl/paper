#figure(
  block(
    width: 100%,
    inset: 5pt,
    stroke: 0.5pt + rgb("#3c4654"),
    align(left)[
      #set text(size: 7.5pt)

      ```python
      if key1 == key2:
          # Combine and yield matching rows
          for row2 in matching_rows:
              result = row1.copy()
              result.update(row2)
              yield result

          # Asynchronously retrieve the next row
          row1 = await anext(iter1, None)
          if row1 is None:
              break
          key1 = row1[join_key1]
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Adapted excerpt from `AsyncMergeJoiningSource`.],
) <lst-async-merge-implementation>
