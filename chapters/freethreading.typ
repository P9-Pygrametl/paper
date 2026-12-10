== Free Threading <freethreading>

PEP 703 proposes making the @GIL optional in CPython @PEP703, allowing multiple threads to execute Python bytecode in parallel within the same process. Support for free-threading is determined at compile time through the `--disable-gil` configuration option. However, a free-threaded build allows the @GIL to be enabled or disabled at runtime using the `-X gil` command-line option or the `PYTHON_GIL` environment variable @Python315FreeThreadingDocs.

As free-threading is a relatively recent addition to CPython, its adoption across the Python ecosystem is still ongoing. As of November 2026, approximately 227 of the 360 most-downloaded PyPI packages containing extensions provide free-threaded wheels. This corresponds to 63% of the tracked packages, while 33% do not yet provide compatible wheels @FreeThreadedWheels. Although `pygrametl` itself has no mandatory third-party dependencies, individual @ETL workflows may rely on external libraries, such as database drivers. Importing a C extension that does not explicitly declare support for free-threading automatically re-enables the @GIL and issues a warning, unless the @GIL has been explicitly disabled through `-X gil=0` or `PYTHON_GIL=0` @Python315FreeThreadingDocs.

As described in Section @jython, `pygrametl` already supports thread-based parallelism through Jython. Rather than redesigning the existing parallel architecture, we extend this approach to CPython using Python's `threading` module @Python315ThreadingDocs.

To support free-threading in CPython, we extended `pygrametl.parallel` to select between multiprocessing and multithreading based on the state of the @GIL, as shown in @lst-freethreading. When the @GIL is disabled, `Thread` is imported as `Process`, allowing the existing worker creation logic to be retained. To maintain compatibility with the existing implementation, we introduced the `pygrametl.nogil` module, which provides thread-based alternatives to `JoinableQueue` and `Value`.

#include "../figures/freethreading.typ"

By using threads, workers operate within a shared address space, removing the need to serialise data when transferring it between workers and avoiding memory duplication associated with copy-on-write. Furthermore, the thread-based implementation removes the dependency on `fork`, making it possible to support platforms such as Windows.
