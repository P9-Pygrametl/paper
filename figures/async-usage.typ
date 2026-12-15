#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)
      #line-num-start.update(241)

      ```python
      async def __aiter__(self):
          ...
      ```

      #line-num-start.update(249)
      ```python
          try:
              ...
      ```

      #line-num-start.update(286)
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

      #line-num-start.update(314)
      ```python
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
    #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/asyncdatasources.py#L241-L315")[AsyncSQLSource].
    Ellipses indicate omitted code.
  ],
) <lst-async-usage>
