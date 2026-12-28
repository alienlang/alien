;;; A stand-in for libcublasLt.so.12 whose own dependency is missing at run time.
(extern-leaf missing "missing_dep_sym" () -> i64)
(def use_dep () -> i64 (return (call-leaf missing)))
