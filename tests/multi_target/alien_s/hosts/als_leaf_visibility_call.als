;;; Typed Alien-S trampoline for als_leaf_visibility_test.aln's dso lane.
;;; The host finds `pub_add` with `dlsym` and must not call that raw
;;; pointer itself, so it passes the pointer to `call_dlsym` through
;;; `guard_call_dlsym`: the callee-saved guard covers the whole call, and
;;; the direct `guard_pub_add` call beside it checks the export's own
;;; register contract. No C is compiled.
(def call_dlsym ((g (c-fn ((a i64) (b i64)) -> i64)) (a i64) (b i64)) -> i64
  (return (call-fn-ptr g a b)))
