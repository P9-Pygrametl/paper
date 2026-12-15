#import "@preview/codly:2.0.0" as codly

#figure(
  [
    #set block(spacing: 0em)
    #[
      #show: codly.set_(offset: 240, unnumbered: (2,))
      ```python
      async def __aiter__(self):
        ...
      ```
    ]


    #[
      #show: codly.set_(offset: 248, unnumbered: (2,))
      ```python
        try:
          ...
      ```
    ]

    #[
      #show: codly.set_(offset: 285, unnumbered: (22,))
      ```python
          queue = asyncio.Queue(maxsize=self.prefetch)

          async def producer():
            try:
              while True:
                data = await cursor.fetchmany(self.fetchsize)

                if not data:
                  break

                await queue.put(("data", data))

            except Exception as error:
              await queue.put(("error", error))
            else:
              await queue.put(("done", None))

          producer_task = asyncio.create_task(producer())

          while True:
            message, value = await queue.get()
            ...
      ```
    ]

    #[
      #show: codly.set_(offset: 313, unnumbered: (3,))
      ```python
            for row in convert_batch(value):
              yield row
        ...
      ```
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [
    Prefetching and yielding rows in
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/asyncdatasources.py#L241-L315")[AsyncSQLSource].
    Ellipses indicate omitted code.
  ],
) <lst-async-usage>
