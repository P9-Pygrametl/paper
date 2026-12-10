#figure(
  block(
    width: 100%,
    inset: 5pt,
    align(left)[
      #set text(size: 7.5pt)

      #let numbers = (
        41,
        42,
        43,
        44,
        45,
        none,
        none,
        46,
        47,
        48,
        49,
        50,
        51,
        none,
        52,
        53,
        54,
        55,
      )

      #show raw.line: it => [
        #box(width: 14pt, align(right)[
          #text(fill: rgb("#808080"), size: 6.5pt)[
            #numbers.at(it.number - 1)
          ]
        ])
        #h(5pt)
        #it.body
      ]

      ```python
      if sys.platform.startswith("java"):
          # Jython specific code ...
          from pygrametl.jythonmultiprocessing import ...
      else:
          _is_gil_enabled = getattr(
              sys, "_is_gil_enabled", lambda: True
          )

          if not _is_gil_enabled():
              from queue import Queue
              from threading import Thread as Process

              from pygrametl.nogil import (
                  JoinableQueue, Value)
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
