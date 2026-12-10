#import "../helpers/listings.typ": line-num-enabled, line-num-start, line-num-step, numbered-listings
#show: numbered-listings

#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)
      #line-num-start.update(41)

      ```python
      if sys.platform.startswith("java"):
          # Jython specific code ...
          from pygrametl.jythonmultiprocessing import ...
      else:
          _is_gil_enabled = getattr(sys, "_is_gil_enabled", lambda: True)
      ```

      #line-num-start.update(47)
      ```python
          if not _is_gil_enabled():
              from queue import Queue
              from threading import Thread as Process
      ```

      #line-num-start.update(51)
      ```python
              from pygrametl.nogil import JoinableQueue, Value
          else:
              import multiprocessing
              from multiprocessing import ...
              ...
      ```
    ],
  ),
  kind: "listing",
  supplement: [Listing],
  caption: [Execution backend selection in #link("https://github.com/P9-Pygrametl/pygrametl/blob/main/pygrametl/parallel.py#L41")[[pygrametl.parallel]].],
) <lst-freethreading>
