= Experimental Setup
== Star Schema Diagram
#include "../figures/StarSchema.typ"
Following the earlier evaluation of pygrametl's parallel Jython implementation @Pygrametl2011 @Liu2011ETLMR, we use the star schema shown in @fig-star-schema and the data generator from @Thomsen2011Exaprogs as a common workload for comparing the methods in this paper.

== General Setup
#figure(
  {
    set par(justify: false)
    set text(size: 9.5pt)
    table(
      columns: (auto, 1fr),
      align: (left, left),
      stroke: none,

      table.hline(),
      table.header[*Component*][*Specification*],
      table.hline(stroke: 0.5pt),
      table.cell(colspan: 2)[_Hardware_],
      [CPU], [Intel Core Ultra 7 265KF],
      [Memory], [64 GB (2 x 32 GB) DDR5-6000],
      [Storage], [WD\_BLACK SN770 2 TB],
      [Motherboard], [TUF Gaming Z890-Plus WiFi],
      table.hline(stroke: 0.5pt),
      table.cell(colspan: 2)[_Software_],
      [OS], [Ubuntu 26.04.1 LTS, Linux 7.0.0-38-generic],
      [CPython], [3.15.1 (@GIL and `3.15t` builds), both built with Clang 23.1.3],
      [Jython], [2.7.3 on OpenJDK 1.8.0\_512, PostgreSQL @JDBC driver 42.7.10],
      [PostgreSQL], [18.6 (Docker, default configuration)],
      [Python packages], [psycopg 3.3.5 (with psycopg-c 3.3.5)],
      table.hline(),
    )
  },
  caption: [Hardware and software environment used for all benchmarks.],
) <tab:environment>

The source and warehouse databases ran in separate PostgreSQL 18.6 Docker containers on the benchmark machine. We generated the test data with the data generator from @Thomsen2011Exaprogs, which scales the workload by the number of emulated webpages. We tested 25, 50, 75, and 100 webpages (corresponding to 1.125, 2.25, 3.375, and 4.5 million fact rows), referred to hereafter as _workloads_.

We define a _benchmark_ as a specific combination of an ETL workflow, a runtime, and environment variables. Each benchmark was run 30 times with the execution order freshly shuffled on each repetition and with no warm-up.
