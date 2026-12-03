#figure(
  block(
    width: 100%,
    inset: 5pt,
    stroke: 0.5pt + rgb("#3c4654"),
    align(left)[
      #set text(size: 7.5pt)

      ```python
      @staticmethod
      def _returns_rows(stmt):
          s = stmt.lstrip().upper()
          return (s.startswith(("SELECT", "WITH"))
                  or "RETURNING" in s)
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Heuristic for identifying SQL statements expected to return rows.],
) <lst-returns-rows>
