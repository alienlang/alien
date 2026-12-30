;;; Driver for the ten mixed-call modules. Every expected result below is a literal precomputed
;;; constant, derived from the fixed assembly semantics and nothing the compiler under test
;;; computes: an expected value this compiler also evaluates could miscompile identically with
;;; the module and pass spuriously. Every callback and C call of the modules lands in fixed
;;; assembly, and every call into them that takes an argument starts in a fixed-assembly
;;; caller in ffi_callers, which places that call's literals and callback addresses itself
;;; before reaching the register guard. A guard alone would forward whatever this compiler
;;; placed, so a symmetric argument-register swap would go unseen.
;; Fixed-assembly callers, one per case. A loop case hands its stub the count alone, and the
;; stub reads it from the first integer register before loading the rest of that call.
(extern-c call-loop-offset ((n i64)) -> i64 "fwh_call_loop_offset")
(extern-c call-loop-offset-al ((n i64)) -> i64 "fwh_call_loop_offset_al")
(extern-c call-loop-many ((n i64)) -> i64 "fwh_call_loop_many")
(extern-c call-loop-many-al ((n i64)) -> i64 "fwh_call_loop_many_al")
(extern-c call-nine ((n i64)) -> i64 "fwh_call_nine")
(extern-c call-six ((n i64)) -> i64 "fwh_call_six")
(extern-c call-two () -> i64 "fwh_call_two")
(extern-c call-leaf-or-2 ((n i64)) -> i64 "fwh_call_leaf_or_2")
(extern-c call-leaf-or-neg9 ((n i64)) -> i64 "fwh_call_leaf_or_neg9")
(extern-c call-leaf-or-9 ((n i64)) -> i64 "fwh_call_leaf_or_9")
(extern-c call-padded ((n i64)) -> i64 "fwh_padded")
(extern-c call-variadic ((n i64)) -> i64 "fwh_call_variadic")
(extern-c call-dead () -> i64 "fwh_call_dead")
(extern-c call-void-int () -> i64 "fwh_call_void_int")
(extern-c call-void-loop ((n i64)) -> i64 "fwh_call_void_loop")
(extern-c g-st-leaf () -> i64 "guard_static_then_leaf")
(extern-c call-st-loop () -> i64 "fwh_call_st_loop")
(extern-c g-st-al () -> i64 "guard_static_over_aligned")
(extern-c call-st-cb () -> i64 "fwh_call_st_cb")
(extern-c g-st-dropped () -> i64 "guard_static_dropped")
(extern-c vsum-al-bound () -> i64 "fwh_vsum_al_bound")
(extern-c noted () -> i64 "fwh_noted_get")
(extern-c noted-reset () -> i64 "fwh_noted_reset")
(extern-c at-residue ((pad i64) (fn (c-fn ((x i64)) -> i64)) (arg i64)) -> i64 "fwh_at_residue")

;; Literal loop_offset results for n = 0..4 with (v0, v1) = (3, 4).
(def- want-loop-offset ((n i64)) -> i64
  (cond
    ((= n 0) (return 8))
    ((= n 1) (return 25))
    ((= n 2) (return 46))
    ((= n 3) (return 81))
    (t (return 120))))

;; Literal loop_offset results for n = 0..4 with (v0, v1) = (5, 6).
(def- want-loop-offset-al ((n i64)) -> i64
  (cond
    ((= n 0) (return 12))
    ((= n 1) (return 37))
    ((= n 2) (return 72))
    ((= n 3) (return 127))
    (t (return 192))))

;; Literal loop_many results for n = 0..4 with (v0..v4) = (1, 2, 3, 4, 5).
(def- want-loop-many ((n i64)) -> i64
  (cond
    ((= n 0) (return 105))
    ((= n 1) (return 974))
    ((= n 2) (return 1975))
    ((= n 3) (return 3300))
    (t (return 5213))))

;; Literal loop_many results for n = 0..4 with (v0..v4) = (6, 7, 8, 9, 10).
(def- want-loop-many-al ((n i64)) -> i64
  (cond
    ((= n 0) (return 130))
    ((= n 1) (return 1074))
    ((= n 2) (return 2255))
    ((= n 3) (return 3970))
    (t (return 5669))))

;; Literal nine_nine results for n = 0..4 with x = n, y = 9.
(def- want-nine ((n i64)) -> i64
  (cond
    ((= n 0) (return 5562))
    ((= n 1) (return 5589))
    ((= n 2) (return 5616))
    ((= n 3) (return 5643))
    (t (return 5670))))

;; Literal six_buffers results for n = 0..4 with x = n.
(def- want-six ((n i64)) -> i64
  (cond
    ((= n 0) (return 156))
    ((= n 1) (return 189))
    ((= n 2) (return 222))
    ((= n 3) (return 255))
    (t (return 288))))

;; Literal leaf_or_callback results for n = 0..4 with v = 2, y = 42.0.
(def- want-leaf-2 ((n i64)) -> i64
  (cond
    ((= n 0) (return 0))
    ((= n 1) (return 2))
    ((= n 2) (return 7))
    ((= n 3) (return 15))
    (t (return 36))))

;; Literal leaf_or_callback results for n = 0..4 with v = -9, y = 42.0.
(def- want-leaf-neg9 ((n i64)) -> i64
  (cond
    ((= n 0) (return 0))
    ((= n 1) (return 21))
    ((= n 2) (return 42))
    ((= n 3) (return 63))
    (t (return 84))))

;; Literal leaf_or_callback results for n = 0..4 with v = 9, y = 42.0.
(def- want-leaf-9 ((n i64)) -> i64
  (cond
    ((= n 0) (return 0))
    ((= n 1) (return 9))
    ((= n 2) (return 21))
    ((= n 3) (return 36))
    (t (return 54))))

;; Literal padded_callbacks results for n = 0..4.
(def- want-padded ((n i64)) -> i64
  (cond
    ((= n 0) (return 1233))
    ((= n 1) (return 1249))
    ((= n 2) (return 1265))
    ((= n 3) (return 1281))
    (t (return 1297))))

;; Literal variadic_and_leaf results for n = 0..4 with x = n, y = 7.
(def- want-variadic ((n i64)) -> i64
  (cond
    ((= n 0) (return 571))
    ((= n 1) (return 599))
    ((= n 2) (return 627))
    ((= n 3) (return 655))
    (t (return 683))))

;; Literal void_int_loop results for n = 0..11 with k = 9.
(def- want-vi-loop ((n i64)) -> i64
  (cond
    ((= n 0) (return 0))
    ((= n 1) (return 223))
    ((= n 2) (return 1028))
    ((= n 3) (return 3571))
    ((= n 4) (return 11328))
    ((= n 5) (return 34727))
    ((= n 6) (return 105052))
    ((= n 7) (return 316155))
    ((= n 8) (return 949592))
    ((= n 9) (return 2849791))
    ((= n 10) (return 8550508))
    (t (return 25652787))))

;; One stack position of the loop cases; the answer names the first case that differed.
(def- residue-body ((_x i64)) -> i64
  (let ((n i64 0))
    (while (< n 5)
      (if (!= (call-loop-offset n) (call-leaf want-loop-offset n)) (return 1))
      (if (!= (call-loop-offset-al n) (call-leaf want-loop-offset-al n)) (return 2))
      (if (!= (call-loop-many n) (call-leaf want-loop-many n)) (return 3))
      (if (!= (call-loop-many-al n) (call-leaf want-loop-many-al n)) (return 4))
      (if (!= (call-nine n) (call-leaf want-nine n)) (return 5))
      (if (!= (call-six n) (call-leaf want-six n)) (return 6))
      (if (or (!= (call-leaf-or-2 n) (call-leaf want-leaf-2 n))
            (!= (call-leaf-or-neg9 n) (call-leaf want-leaf-neg9 n))
            (!= (call-leaf-or-9 n) (call-leaf want-leaf-9 n)))
        (return 8))
      (if (!= (call-padded n) (call-leaf want-padded n)) (return 11))
      (if (!= (call-variadic n) (call-leaf want-variadic n)) (return 9))
      (noted-reset)
      (if (or (!= (call-dead) 300) (!= (noted) 1)) (return 10))
      (set! n (+ n 1))))
  (if (!= (call-two) 2191) (return 7))
  (return 0))

;; The address cases, which need no particular stack position.
(def- address-tests () -> i64
  (if (!= (call-void-int) 149) (return 20))
  (let ((n i64 0))
    (while (< n 12)
      (if (!= (call-void-loop n) (call-leaf want-vi-loop n)) (return 21))
      (set! n (+ n 1))))
  (if (or (!= (g-st-leaf) 83) (!= (g-st-al) 83)) (return 22))
  (if (!= (call-st-loop) 122) (return 23))
  (if (or (!= (call-st-cb) 81) (!= (g-st-dropped) 7)) (return 24))
  (if (!= (vsum-al-bound) 0) (return 25))
  (return 0))

;; Four stack positions for the loops, then the address cases.
(def run_tests () -> i64
  (let ((r i64 0) (e i64 0))
    (while (< r 4)
      (set! e (at-residue (* r 16) (leaf-addr residue-body) 0))
      (if (!= e 0) (return e))
      (set! r (+ r 1))))
  (return (call-leaf address-tests)))
