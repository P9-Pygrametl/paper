#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)

      #let numbers = (
        56,
        none,
        101,
        102,
        103,
        104,
        105,
        106,
        none,
        107,
        108,
        109,
        110,
        111,
        112,
        113,
        114,
        115,
        116,
        117,
        118,
        none,
        119,
        120,
        121,
        none,
        129,
        130,
        none,
      )

      #show raw.line: it => [
        #box(width: 14pt, align(right)[
          #text(fill: rgb("#808080"), size: 6.5pt)[
            #numbers.at(it.number - 1)
          ]
        ])
        #h(5pt)
        #it.body
      ]

      ```python
      async def __aiter__(self):
          ...
          queue = asyncio.Queue(maxsize=self.prefetch)

          async def producer():
              try:
                  while True:
                      data = await cursor.fetchmany(
                          self.fetchsize)

                      if not data:
                          break

                      await queue.put(("data", data))

              except Exception as error:
                  await queue.put(("error", error))
              else:
                  await queue.put(("done", None))

          producer_task = asyncio.create_task(
              producer())

          while True:
              message, value = await queue.get()
              ...
              for row in convert_batch(value):
                  yield row
          ...
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [
    Prefetching and yielding rows in
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/asyncdatasources.py#L56-L130")[[AsyncSQLSource]].
    Ellipses indicate omitted code.
  ],
) <lst-async-usage>
