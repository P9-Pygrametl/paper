= Related Work <relatedworks>

== Programmatic ETL <programmaticetl>

Thomsen and Pedersen introduced pygrametl as a code-based approach to developing ETL workflows for dimensional data warehouses, reporting shorter development and execution times compared with a GUI-based ETL tool @Thomsen2009pygrametl. Subsequent work extended pygrametl with support for task and data parallelism @Pygrametl2011, while later publications discussed its development and use as an open-source framework @Thomsen2018Programmatic @Jensen2021pygrametl.

Building on pygrametl, SimpleETL uses metadata to define data warehouse structures and ETL workflows, and relies on multiprocessing to execute dimension and fact processing in parallel @Andersen2018SimpleETL. Python ETL libraries provide different abstractions for expressing extraction, transformation, and loading operations. petl takes a table-oriented approach, providing operations for extracting, transforming, and loading tabular data @PetlDocs. dlt focuses on extracting data from different sources, normalising it, and loading it into various destinations @DltDocumentation.

ETL workflow optimisation considers how workflow activities are scheduled and executed to improve performance and resource usage. Karagiannis et al. investigated scheduling strategies with respect to execution time and memory consumption @Karagiannis2013Scheduling. Liu and Iftikhar explored workflow partitioning, combining pipelined parallelism, shared caches, and multithreading to improve execution performance @LiuIftikhar2015ETLOptimization.


== Embedded Analytical Databases and Query Engines <inprocessengines>
Embedded analytical databases run in the same process as the application, allowing it to interact directly with the database engine rather than communicating with a separate database process. MonetDBLite embeds the MonetDB database into analytical applications @RaasveldtMuhleisen2018MonetDBLite, while DuckDB is designed to execute analytical SQL queries within the application process @RaasveldtMuhleisen2019. Their subsequent work examines how embedded databases can support data-science applications, particularly workloads that combine analytical queries and ETL operations @RaasveldtMuhleisen2020.

Query engines execute data-processing operations such as filtering, joining, and aggregation. They can be part of a complete database system or provided as reusable components for integration into other systems. Velox provides reusable query-execution components that can be integrated into analytical systems @Pedreira2022Velox. Apache Arrow DataFusion is an embeddable query engine that supports SQL and DataFrame operations using Apache Arrow's columnar in-memory format, which organises data by column rather than by row @Lamb2024DataFusion.


== Parallel Execution in Python <related-parallelism>

Lion et al. found that the cost of serialising and transferring data between processes can outweigh the benefits of multiprocessing in workloads involving frequent data exchange @Lion2022. Zholdybay and Aituov compared multiprocessing, multithreading, and hybrid execution across different workloads, reporting increased memory consumption with multiprocessing alongside speedups for CPU-bound tasks @ZholdybayAituov2025.

Multithreading in Python has also been explored through different programming models and changes to the interpreter. OMP4Py brings OpenMP-style directives to Python, allowing developers to express parallel operations using OpenMP constructs @OMP4Py2026. An evaluation of free-threaded CPython showed that parallel speedups depend on workload characteristics and that synchronisation costs can limit performance when threads modify shared data @MontoyaSalazar2026.
