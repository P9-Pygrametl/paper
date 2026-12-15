= Conclusion

In this paper, we investigated how modern Python features and alternative approaches to database communication can improve the performance of `pygrametl`. Our initial performance analysis identified @SCD loading as the primary bottleneck, accounting for 82.62% of the total measured waiting time in the sequential @ETL workflow.

PostgreSQL pipeline mode and bulk @SCD loading provided the largest performance improvements by reducing the number of warehouse round trips. At the 100-webpage workload, these approaches achieved speedups of 1.89x and 1.91x in sequential execution and 4.07x and 4.27x when combined with free-threading, respectively. Both approaches also substantially reduced the impact of additional warehouse latency.

Free-threading proved to be a promising alternative to the existing multiprocessing implementation in `pygrametl`, achieving lower execution times and memory consumption in the evaluated parallel workflows without pipeline mode or bulk loading. Furthermore, it achieved comparable execution times to Jython while consuming considerably less memory and removing the dependency on `fork` from the CPython parallel implementation.

Asynchronous extraction provided only minor reductions in execution time, consistent with extraction accounting for a relatively small proportion of the sampled execution time. Although subinterpreters demonstrated benefits in selected microbenchmarks, the overhead associated with dictionary transfer and interpreter initialization led us not to pursue their integration into `pygrametl`.

Overall, our findings show that modern Python features can improve the performance of `pygrametl`, although their effectiveness depends on the characteristics of the @ETL workload. For the workload we evaluated, reducing database communication yields greater performance gains than introducing parallel execution alone. The greatest gains come from combining reduced database communication and parallel execution with free-threading. We therefore recommend integrating free-threading, PostgreSQL pipeline mode, and bulk @SCD loading into `pygrametl`.
