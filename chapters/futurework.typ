= Future Work

Future work could investigate the evaluated approaches across a broader range of @ETL workflows, including different star schemas, more computationally expensive transformations, and different database management systems. This would provide a better understanding of how workload characteristics influence the effectiveness of the individual approaches.

As asynchronous execution was limited to extraction and merge joining in this study, extending asynchronous support to warehouse loading could be investigated. Given that warehouse communication was identified as the primary source of waiting in the evaluated workflow, asynchronous loading may provide greater opportunities for overlapping waiting periods with other @ETL operations.

Further investigation into bulk @SCD loading could examine the trade-off between memory consumption and execution time, particularly when the dimension exceeds the available memory. Evaluating `CachedBulkSlowlyChangingDimension` under such conditions would provide insight into the effectiveness of bounded caching.

Finally, future work could investigate alternative parameter tuning strategies that account for interactions between configuration parameters. This could improve the selection of configurations and provide a better understanding of how the optimal parameters depend on the workload and execution approach.
