== Subinterpreters <subinterpreters>

CPython supports multiple isolated interpreters within a single process. The main interpreter is created when the Python runtime is initialised, while additional interpreters, referred to as subinterpreters, can be created during execution. Both are represented internally by the same `PyInterpreterState` structure, which maintains interpreter-specific state such as imported modules, built-in objects and garbage collection state @CPythonInterpreterState.

Prior to Python 3.12, subinterpreters shared the @GIL with the main interpreter. PEP 684 introduced support for a per-interpreter @GIL, allowing Python bytecode to execute in parallel across interpreters running in separate threads @PEP684. Python 3.14 introduced the `concurrent.interpreters` module through PEP 734, providing a Python-level interface for creating isolated interpreters with their own @GIL and facilitating communication between them @pep734.

As illustrated in @fig-execution-models, subinterpreters run within a single process, unlike multiprocessing, where each worker runs in a separate process. This motivates investigating how subinterpreters compare to multiprocessing in terms of worker initialisation, communication overhead and memory consumption. However, unlike free-threading, workers operate within isolated interpreters. Certain immutable objects, such as strings and integers, can be transferred without serialisation, while `memoryview` allows the underlying buffer to be shared between interpreters. Other objects, including dictionaries, are transferred through serialisation @pep734.

#include "../figures/execution-models.typ"

Integrating subinterpreters into `pygrametl` would require changes to its existing parallel architecture. Before undertaking these changes, we developed five standalone microbenchmarks to investigate whether subinterpreters are a suitable alternative to multiprocessing. The experiments were selected to reflect operations relevant to `pygrametl`'s parallel execution, allowing their performance characteristics to be evaluated independently of a complete @ETL workflow:

+ *Data transport:* Transfer of different data types and payload sizes through queues and pipes. Although `pygrametl` currently represents rows as dictionaries, this experiment provides a broader understanding of communication overhead, which may be relevant if alternative row representations are introduced in the future.
+ *Task distribution:* Distribution of computational tasks among workers and collection of their results. This experiment investigates the overhead associated with distributing work across parallel workers, as occurs when using a `SplitPoint` in `pygrametl` to distribute rows between parallel @ETL flows.
+ *Dictionary transport:* Transfer of dictionaries with varying numbers of attributes to investigate the communication overhead associated with transferring rows between workers, as `pygrametl` represents rows as dictionaries.
+ *CPU scalability:* Parallel execution of CPU-bound row transformations to investigate how effectively subinterpreters utilise additional CPU cores when performing transformations.
+ *Initialisation:* Creation and termination costs of processes and subinterpreters to investigate the overhead associated with establishing parallel workers in an @ETL workflow.

