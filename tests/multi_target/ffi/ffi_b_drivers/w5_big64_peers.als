;;; tests/multi_target/ffi/ffi_b_drivers/w5_big64_peers.als -- Native 64-bit identity peers and boundary driver
;;; for Group 13 of a64_ffi2_cli_test.aln (i64/u64/c-ptr round-trip outside 61-bit fixnum range; --verify-ir).
;;; Calls into the library go through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf al_f4 "guard_al_f4" ((x i64)) -> i64)
(extern-leaf al_f5 "guard_al_f5" ((x u64)) -> u64)
(extern-leaf al_f6 "guard_al_f6" ((p c-ptr)) -> c-ptr)
(extern-leaf al_f7 "guard_al_f7" ((x i64)) -> i64)
(extern-leaf al_f8 "guard_al_f8" ((x u64)) -> u64)
(extern-leaf al_f9 "guard_al_f9" ((p c-ptr)) -> c-ptr)
(extern-leaf sut_last_error "sut_last_error" () -> c-ptr)

(def c_id_i64 ((x i64)) -> i64 (return x))
(def c_id_u64 ((x u64)) -> u64 (return x))
(def c_id_ptr ((p c-ptr)) -> c-ptr (return p))

(static-data Big64Is (array i64 10)
  (-0x8000000000000000 -0x7fffffffffffffff -0x1000000000000001 -0x1000000000000000
   -1 0 1 0x0fffffffffffffff 0x1000000000000000 0x7fffffffffffffff) :ro)

(static-data Big64Us (array u64 7)
  (0 1 0x0fffffffffffffff 0x1000000000000000 0x8000000000000000 0xfffffffffffffffe 0xffffffffffffffff) :ro)

(static-data Big64Ps (array u64 4)
  (0x1000 0xdead000012345678 0xffff800000001000 0xffffffffffffffff) :ro)

;; Run all 42 round-trip checks (10 i64 x2 + 7 u64 x2 + 4 c-ptr x2) + alien_last_error check; return fail count.
(def big64_run_all () -> i64
  (let ((fails i64 0) (i i64 0))
    (while (< i 10)
      (let ((v i64 (at Big64Is i)))
        (if (!= (call-leaf al_f4 v) v) (set! fails (+ fails 1)))
        (if (!= (call-leaf al_f7 v) v) (set! fails (+ fails 1))))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 7)
      (let ((u u64 (at Big64Us i)))
        (if (!= (call-leaf al_f5 u) u) (set! fails (+ fails 1)))
        (if (!= (call-leaf al_f8 u) u) (set! fails (+ fails 1))))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 4)
      (let ((p u64 (at Big64Ps i)))
        (if (!= (call-leaf al_f6 p) p) (set! fails (+ fails 1)))
        (if (!= (call-leaf al_f9 p) p) (set! fails (+ fails 1))))
      (set! i (+ i 1)))
    (let ((e u64 (call-leaf sut_last_error)))
      (if (!= e 0)
        (set! fails (+ fails 1))))
    (return fails)))
