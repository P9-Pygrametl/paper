= Experimental Setup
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
      [OS], [Ubuntu 26.04.1 LTS,\ Linux 7.0.0-38-generic],
      [PostgreSQL], [18.6 (Docker, default configuration)],
      [Psycopg], [3.3.5 (psycopg-c)],
      table.hline(stroke: 0.4pt + luma(180)),
      table.cell(colspan: 2)[_Python Runtimes_],
      [CPython], [3.15.1 (default @GIL) and \ `3.15.1t` (free-threaded), \ via uv @AstralUV (Clang 23.1.3)],
      [Jython], [2.7.3 on OpenJDK 1.8.0\_512 (PostgreSQL JDBC 42.7.10)],
      table.hline(),
    )
  },
  caption: [Hardware and software environment used for all benchmarks.],
) <tab:environment>

All benchmarks run on the hardware and software stack listed in @tab:environment, with the source and warehouse databases in separate PostgreSQL 18.6 Docker containers using the default configuration. Preliminary tests with a data-warehouse configuration generated via pgtune @pgtune show negligible differences in execution time across sequential, parallel, and pipelined runs, suggesting that server-side configuration is not the limiting factor; keeping the default settings therefore avoids arbitrary tuning bias while preserving reproducibility. For psycopg connections, the CPython benchmarks use its compiled psycopg-c backend rather than the pure-Python ctypes implementation, avoiding foreign-function and row-adaptation overhead. Importing psycopg-c does not re-enable the @GIL on the free-threaded build, so the 3.15t benchmarks run with the @GIL disabled throughout.

We define a _benchmark_ as a specific combination of an @ETL workflow, a Python runtime, and environment variables. Each benchmark runs 30 times with the execution order freshly shuffled on each repetition and with no warm-up. Whereas preliminary tests used 10 repetitions, wall-clock execution times exhibit noticeable run-to-run variance and occasional outliers caused by operating system scheduling and container I/O jitter. Running 30 repetitions per benchmark reduces sensitivity to isolated outliers and provides a stronger statistical basis for estimating mean execution times and standard deviation.

