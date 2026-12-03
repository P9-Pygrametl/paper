#figure(
  block(
    width: 100%,
    inset: 5pt,
    stroke: 0.5pt + rgb("#3c4654"),
    align(left)[
      #set text(size: 7.5pt)

      ```python
      # Synchronous extraction
      source = SQLSource(connection, query,
                         fetchsize=5000)
      for row in source:
          process(row)

      # Asynchronous extraction
      source = AsyncSQLSource(connection, query,
                              fetchsize=5000,
                              prefetch=4)
      async for row in source:
          process(row)
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Synchronous and asynchronous data extraction.],
) <lst-async-usage>
