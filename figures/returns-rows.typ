#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)
      #line-num-start.update(1373)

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
