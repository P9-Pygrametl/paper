#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)

      ```python
      async def __aiter__(self):
          ...
          queue = asyncio.Queue(maxsize=self.prefetch)

          async def producer():
              ...
              while True:
                  data = await cursor.fetchmany(self.fetchsize)
                  if not data:
                      break
                  await queue.put(("data", data))
              ...

          producer_task = asyncio.create_task(producer())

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
  caption: [Prefetching and yielding rows in `AsyncSQLSource`.],
) <lst-async-usage>
