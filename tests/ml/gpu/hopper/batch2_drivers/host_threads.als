;;; tests/ml/gpu/hopper/batch2_drivers/host_threads.als -- Thread bodies of the Hopper Batch 2 host ABI test.
;;;
;;; host_abi_driver.aln starts them with pthread_create. They run on foreign threads with cancellations pending, where Alien
;;; code with a runtime can't run. Each returns 0, or the number of the check that failed.

(extern-leaf c_self "pthread_self" () -> i64)
(extern-leaf c_cancel "pthread_cancel" ((thread i64)) -> i64)
(extern-leaf c_setcancelstate "pthread_setcancelstate" ((state i64) (old (slice u8 mut) :borrowed)) -> i64)
(extern-leaf set_ctx "fake_cu_set_ctx" ((cid i64)) -> i64)
(extern-leaf cur_depth "fake_cu_cur_depth" () -> i64)
(extern-leaf cur_ctx "fake_cu_cur_ctx_addr" () -> i64)
(extern-leaf w4_dequant "b2_w4_dequant" ((wq i64) (sc i64) (out i64) (n i64) (k i64) (st i64)) -> i64)
(extern-leaf combine "b2_combine"
  ((y i64) (smap i64) (w i64) (out i64) (n i64) (d i64) (k i64) (st i64)) -> i64)
(extern-leaf rmsnorm "b2_rmsnorm" ((x i64) (w i64) (y i64) (m i64) (d i64) (eps f32) (st i64)) -> i64)
(extern-leaf pool "b2_pool"
  ((h i64) (cu i64) (y i64) (b i64) (d i64) (tot i64) (mode i64) (eps f32) (st i64)) -> i64)

;; The cancellation state that pthread_setcancelstate returns. Only one cancelled_call runs at a time.
(static-buf old 4 :align 4)

;; A C int result.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; Whether this thread's stack holds only the context with ID cid.
(def- only_ctx ((cid i64)) -> i64
  (if (!= (call-leaf int32 (call-leaf cur_depth)) 1) (return 0))
  (return (if (= (call-leaf cur_ctx) (+ 0x10000 (* cid 16))) 1 0)))

;; First use of a module on context 400 + i: thread 0 loads it while 1 and 2 wait. Thread 2 has a stream of context 11.
(def- cold_worker ((i i64)) -> i64
  (let ((cid i64 (+ 400 i)) (rc i64 0))
    (call-leaf set_ctx cid)
    (set! rc (call-leaf w4_dequant 0x1000000 0x2000000 0x3000000 64 256 (if (= i 2) 0x5555 0)))
    (if (!= (call-leaf int32 rc) 0) (return 1))
    (if (= (call-leaf only_ctx cid) 0) (return 2))
    (return 0)))

;; One failing call per mode with a cancellation pending. The call must return its error rather than end the thread, and
;; leave cancellation enabled and, but for mode 4, the context stack as it was.
(def- cancelled_call ((mode i64)) -> i64
  (let ((cid i64 (+ 410 mode)) (rc i64 0))
    (call-leaf set_ctx cid)
    (call-leaf c_cancel (call-leaf c_self))
    (set! rc
      (cond
        ((= mode 0) (call-leaf combine 0x100000 0x200000 0x300000 0x400000 64 256 2 0x5555))
        ((= mode 2) (call-leaf rmsnorm 0x10000 0x20000 0x30000 8 256 (f32 0.000001) 0x5555))
        (else (call-leaf pool 0x1000000 0x2000000 0x3000000 600 128 1200 1 (f32 0.000001) 0x5555))))
    (put-u32! old 0 0xffffffff)
    (call-leaf c_setcancelstate 1 old)
    (if (!= (load-u32 old 0) 0) (return 3))
    (if (!= (call-leaf int32 rc) (if (= mode 2) -2 -10)) (return 1))
    (if (!= mode 4) (if (= (call-leaf only_ctx cid) 0) (return 2)))
    (return 0)))

;; Without a current context, calls use the primary context or the stream's and leave the stack empty.
(def- no_ctx_worker ((arg i64)) -> i64
  (call-leaf set_ctx 0)
  (if (!= (call-leaf int32 (call-leaf rmsnorm 0x10000 0x20000 0x30000 8 256 (f32 0.000001) 0)) 0) (return 1))
  (if (!= (call-leaf int32 (call-leaf cur_depth)) 0) (return 2))
  (if (!= (call-leaf int32 (call-leaf rmsnorm 0x10000 0x20000 0x30000 8 256 (f32 0.000001) 0x5555)) 0) (return 3))
  (if (!= (call-leaf int32 (call-leaf cur_depth)) 0) (return 4))
  (if (!= (call-leaf int32 (call-leaf rmsnorm 0x10000 0x20000 0x30000 8 256 (f32 0.000001) 0x6666)) 0) (return 5))
  (if (!= (call-leaf int32 (call-leaf cur_depth)) 0) (return 6))
  (return 0))

(const-ptr-table bodies ((leaf-addr cold_worker) (leaf-addr cancelled_call) (leaf-addr no_ctx_worker)))

;; Start routines for pthread_create, each taking an integer argument.
(def host_cold_worker () -> i64 (return (table-ref bodies 0)))
(def host_cancelled_call () -> i64 (return (table-ref bodies 1)))
(def host_no_ctx_worker () -> i64 (return (table-ref bodies 2)))
