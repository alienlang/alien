;;; A shared library that exports a function with the name of a Metal leaf, which the export audit must refuse.

(def c1_audit_entry ((x i64)) -> i64 (return x))
(def mtl_as_fake_leak ((x i64)) -> i64 (return x))
