#import "@preview/codly:2.0.0" as codly

#figure(
  [
    #[
      #show: codly.set_(offset: 40)
      ```python
      if sys.platform.startswith("java"):
        # Jython specific code ...
        from pygrametl.jythonmultiprocessing import ...
      else:
        _is_gil_enabled = getattr(sys, "_is_gil_enabled", lambda: True)
      ```
    ]

    #[
      #show: codly.set_(offset: 46)
      ```python
      if not _is_gil_enabled():
        from queue import Queue
        from threading import Thread as Process
      ```
    ]

    #[
      #show: codly.set_(offset: 50, unnumbered: (5,))
      ```python
          from pygrametl.nogil import JoinableQueue, Value
      else:
          import multiprocessing
          from multiprocessing import ...
          ...
      ```
    ]
  ],
  kind: "listing",
  supplement: [Listing],
  caption: [Execution backend selection in #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/parallel.py#L41")[pygrametl.parallel].],
) <lst-freethreading>
