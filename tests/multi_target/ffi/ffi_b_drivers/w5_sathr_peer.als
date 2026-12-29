;;; tests/multi_target/ffi/ffi_b_drivers/w5_sathr_peer.als -- Foreign-pthread standalone export-c caller for Group 9
;;; of a64_ffi2_cli_test.aln (al_sq must fail closed with 0 on a foreign OS pthread, then return x*x on main thread).
;;; Calls into the library go through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf pthread_create "pthread_create" ((th c-ptr) (attr c-ptr) (fn u64) (arg i64)) -> i64)
(extern-leaf pthread_join "pthread_join" ((th u64) (ret c-ptr)) -> i64)
(extern-leaf al_sq "guard_al_sq" ((x i64)) -> i64)

(static-buf g_thr_th 8 :align 8)
(static-buf g_thr_rv 8 :align 8)
(static-data g_thr_ptrs (array u64 2) ((static-addr g_thr_th) (static-addr g_thr_rv)) :ro)

;; Foreign OS pthread body invoking standalone export-c al_sq(a).
(def sa_foreign_th ((a i64)) -> i64
  (return (call-leaf al_sq a)))

(static-data SaThrFn (array u64 1) ((leaf-addr sa_foreign_th)) :ro)

;; Spawn foreign pthread calling al_sq(x), join it, and return 1000 + foreign_res + al_sq(x).
(def c_drive ((x i64)) -> i64
  (put-u64! g_thr_th 0 0)
  (put-u64! g_thr_rv 0 999)
  (let ((rc i64 (call-leaf pthread_create (at g_thr_ptrs 0) 0 (at SaThrFn 0) x)))
    (if (!= (bit-and rc 0xffffffff) 0) (return -1))
    (let ((jc i64 (call-leaf pthread_join (load-u64 g_thr_th 0) (at g_thr_ptrs 1))))
      (if (!= (bit-and jc 0xffffffff) 0) (return -2))
      (return (+ 1000 (+ (load-i64 g_thr_rv 0) (call-leaf al_sq x)))))))
