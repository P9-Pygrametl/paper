#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

== Bulk Loading <bulk>

The existing `SlowlyChangingDimension` maintains a slowly changing dimension one member at a time: `scdensure()` performs a lookup and then inserts or updates the new version. On a remote warehouse, each statement waits for a reply, so the cost grows with the number of members. For a large dimension, these serialized lookups and inserts can dominate the loading phase even when the source data is read in large batches.

`BulkSlowlyChangingDimension` removes the database lookup from this decision. It keeps the current version of every member in memory, compares incoming rows against that state, buffers new versions, and writes them in bulk when the buffer fills or `endload()` is called. Superseded versions are closed with buffered updates at the same point. Version decisions therefore remain local, and the warehouse only receives the resulting inserts and updates. The class requires `prefill=True` and `cachesize=-1` so that the in-memory state is complete when loading starts, and `endload()` is idempotent.

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 8.5pt)
      #line-num-start.update(1)

      ```python
      def copy_loader(name, atts, fieldsep, rowsep, nullval, filehandle):
        ...

      page_dim = BulkSlowlyChangingDimension(
        name="page",
        key="pageid",
        attributes=["url", "size", "validfrom", "validto", "version"],
        lookupatts=["url"],
        versionatt="version",
        fromatt="validfrom",
        toatt="validto",
        srcdateatt="lastmoddate",
        cachesize=-1,
        prefill=True,
        bulkloader=copy_loader,
        bulksize=1000,
      )

      for row in rows:
        row["pageid"] = page_dim.scdensure(row)

      page_dim.endload()
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Loading a slowly changing dimension with a custom bulk loader.],
) <lst:bulk-usage>

The class follows the same bulk-loading model as `BulkFactTable` and `BulkDimension`: rows are written to a temporary file and passed to a `bulkloader` with the same interface, `bulksize`, separator, and null conventions. As with those tables, `endload()` flushes the final buffer, and `pygrametl.commit()` calls it for all registered tables.

The `bulkloader` argument is optional. When it is omitted, `pygrametl` uses a DB-API `executemany` loader that writes the temporary file in batches of 1000 rows. A custom loader can instead use PostgreSQL's `COPY` command or multi-row `INSERT` statements, as shown in @lst:bulk-usage. The `bulksize` argument controls how many rows are passed to the loader at a time.

The class also supports Type 1 attributes through `type1atts`, using the same format as `SlowlyChangingDimension`.

`CachedBulkSlowlyChangingDimension` is the bounded-cache variant: it requires `cachesize > 0` and `prefill=True`, and flushes buffered versions and updates before a database read when the cache is full. This bounds memory at the cost of additional flushes when the working set does not fit in the cache.
