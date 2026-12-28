;;; Concurrent owners for the quarantine probe (tests/ml/llm/w33_pure_drivers/quar_probe.aln). Sixteen threads on four
;;; devices push, drain and release at the same time while every cuMemFree fails.

(extern-leaf t_create "pthread_create" ((thread i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((thread i64) (result i64)) -> i64)
(extern-leaf cu_retain "cuDevicePrimaryCtxRetain" ((ctx i64) (dev i64)) -> i64)
(extern-leaf cu_set_current "cuCtxSetCurrent" ((ctx i64)) -> i64)
(extern-leaf q_reserve "qp_reserve" ((scr i64) (dev i64)) -> i64)
(extern-leaf q_alloc "qp_alloc" ((scr i64) (dev i64) (size i64)) -> i64)
(extern-leaf q_free "qp_free" ((scr i64) (dev i64) (p i64) (size i64)) -> i64)
(extern-leaf q_drain "qp_drain" ((scr i64) (dev i64)) -> i64)
(extern-leaf q_release "qp_release" ((scr i64) (dev i64)) -> i64)
(extern-leaf q_rel_dev "qp_rel_dev" ((scr i64) (dev i64)) -> i64)

;; The last failure that any thread saw, or 0.
(static-i64 bad 0 :atomic)

;; One 64-byte scratch block per thread, then a context cell and a thread handle per thread.
(static-buf scratch 1024 :align 16)
(static-buf contexts 128 :align 16)
(static-buf handles 128 :align 16)
(const-ptr-table blocks ((static-addr scratch) (static-addr contexts) (static-addr handles)))

;; One owner. The argument is the thread index, and threads with the same index modulo 4 share a device.
(def- owner ((me i64)) -> i64
  (let ((scr i64 (+ (table-ref blocks 0) (* me 64))) (dev i64 (+ 80 (bit-and me 3))) (i i64 0) (p i64 0))
    (if (!= (call-leaf q_reserve scr dev) 0)
      (progn (static-atomic-store! bad 1) (return 0)))
    (if (!= (bit-and (call-leaf cu_retain (+ (table-ref blocks 1) (* me 8)) dev) 0xffffffff) 0) (static-atomic-store! bad 9))
    (if (!= (bit-and (call-leaf cu_set_current (load-u64 contexts (* me 8))) 0xffffffff) 0) (static-atomic-store! bad 10))
    (while (< i 250)
      (set! p (call-leaf q_alloc scr dev 256))
      (if (= p 0) (progn (static-atomic-store! bad 2) (break)))
      (if (!= (call-leaf q_free scr dev p 256) 1) (static-atomic-store! bad 3))
      (if (= (bit-and i 15) 15)
        (if (= (call-leaf q_drain scr dev) 0) (static-atomic-store! bad 4)))
      (set! i (+ i 1)))
    (call-leaf cu_set_current 0)
    (if (!= (call-leaf q_release scr dev) 0) (static-atomic-store! bad 5))
    (if (!= (call-leaf q_rel_dev scr dev) 0) (static-atomic-store! bad 6))
    (return 0)))
(const-ptr-table bodies ((leaf-addr owner)))

;; Run every owner to completion. Returns the last failure, 7 if a thread did not start or 8 if one did not join.
(def quar_race_owners () -> i64
  (let ((n i64 0) (rc i64 0))
    (static-atomic-store! bad 0)
    (while (< n 16)
      (set! rc (call-leaf t_create (+ (table-ref blocks 2) (* n 8)) 0 (table-ref bodies 0) n))
      (if (!= (bit-and rc 0xffffffff) 0) (return 7))
      (set! n (+ n 1)))
    (set! n 0)
    (while (< n 16)
      (set! rc (call-leaf t_join (load-u64 handles (* n 8)) 0))
      (if (!= (bit-and rc 0xffffffff) 0) (return 8))
      (set! n (+ n 1)))
    (return (static-atomic-load bad))))
