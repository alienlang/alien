;;; Typed Alien-S replacement for the export_c_jit_bool probe caller: three live `add1_c`
;;; calls through the real export trampoline of the standalone JIT-host object, all checked here.
;;; Freestanding (no runtime, no GC): links unchanged with the x86-64 and AArch64 objects.

(extern-leaf probe-add1 "guard_add1_c" ((x i64)) -> i64)

;; 42 when add1_c(41)==42, add1_c(-1)==0 and add1_c(0)==1, else 0.
(def c_probe_add1 () -> i64
  (if (and (= (call-leaf probe-add1 41) 42)
        (= (call-leaf probe-add1 -1) 0)
        (= (call-leaf probe-add1 0) 1))
    (return 42)
    (return 0)))
