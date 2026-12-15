== Subinterpreters <subinterpreters>

CPython supports multiple isolated interpreters within a single process. The main interpreter is created when the Python runtime is initialized, while additional interpreters, referred to as subinterpreters, can be created during execution. Both are represented internally by the same `PyInterpreterState` structure, which maintains interpreter-specific state such as imported modules, built-in objects and garbage collection state @CPythonInterpreterState.

Python 3.14 introduced the `concurrent.interpreters` module through PEP 734, providing a Python-level interface for creating isolated interpreters with their own @GIL and facilitating communication between them @pep734.

As illustrated in @fig-execution-models, subinterpreters operate in isolated interpreters within a single process, multiprocessing uses a separate process for each worker, and free-threading uses threads within a shared interpreter. Certain immutable objects, such as strings and integers, can be transferred without serialization, while `memoryview` allows the underlying buffer to be shared between interpreters. Mutable objects such as dictionaries cannot be shared directly between interpreters. Instead, serializable dictionaries can be transferred through cross-interpreter queues using `pickle`, resulting in independent copies in the receiving interpreters @pep734.

#include "../figures/execution-models.typ"

Integrating subinterpreters into `pygrametl` would require changes to its existing parallel architecture. Before undertaking these changes, we developed five standalone microbenchmarks to investigate whether subinterpreters are a suitable alternative to multiprocessing. The experiments were selected to reflect operations relevant to `pygrametl`'s parallel execution, allowing their performance characteristics to be evaluated independently of a complete @ETL workflow:

+ *Data transport:* Transfer of different data types and payload sizes through queues and pipes. Although `pygrametl` currently represents rows as dictionaries, this experiment provides a broader understanding of communication overhead, which may be relevant if alternative row representations are introduced in the future.
+ *Task distribution:* Distribution of computational tasks among workers and collection of their results. This experiment investigates the overhead associated with distributing work across parallel workers, as occurs when using the `splitpoint` decorator in `pygrametl` to execute function calls in parallel.
+ *Dictionary transport:* Transfer of dictionaries with varying numbers of attributes to investigate the communication overhead associated with transferring rows between workers, as `pygrametl` represents rows as dictionaries.
+ *CPU scalability:* Parallel execution of CPU-bound row transformations to compare how effectively subinterpreters and multiprocessing utilize additional CPU cores.
+ *Initialization:* Creation and termination costs of processes and subinterpreters to investigate the overhead associated with establishing parallel workers in an @ETL workflow.
