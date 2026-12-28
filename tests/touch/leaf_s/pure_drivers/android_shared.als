;;; A live scalar caller for hidden-symbol and PLT auditing.
(extern-leaf am_and_s_scalar ((op i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64)

;; Shared linkage must resolve directly to the hidden leaf in this same object group.
(def use_leaf ((a i64)) -> i64
  (return (call-leaf am_and_s_scalar 2 a 1 0 0 0 0 0)))
