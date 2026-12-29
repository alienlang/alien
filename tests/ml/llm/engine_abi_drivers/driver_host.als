;;; The part of ext/ml/hopper/h100_cu_driver.c that the DW and training engines use for their handle registry: the memory of
;;; the registry with its lock, and the switch for thread cancellation. The CUDA stand-ins of both engines link it.

(extern-leaf c_setcancelstate "pthread_setcancelstate" ((state i64) (old (slice u8 mut) :borrowed)) -> i64)

;; glibc's default mutex and condition variable are all zeros.
(static-buf registry-mutex 64 :align 8)
(static-buf registry-condition 48 :align 8)
;; The 8 KiB registry and a guard word right behind it, which shows a write past the 64th slot.
(static-buf registry 8200 :align 8)
(const-ptr-table addresses ((static-addr registry-mutex) (static-addr registry-condition) (static-addr registry)))
(static-i64 registry-ready 0 :atomic)

;; The state that pthread_setcancelstate replaced, and the lock around it: a leaf cannot lend it a stack slot. The call
;; neither blocks nor is a cancellation point.
(static-buf old-state 4 :align 4)
(static-i64 state-busy 0 :atomic)

;; Writes the guard on first access, and never again, so damage stays visible.
(def- init_registry () -> i64
  (if (= (static-atomic-cas! registry-ready 0 1 :seq-cst) 0)
    (progn
      (put-u64! registry 8192 0xcafebabe12345678)
      (static-atomic-store! registry-ready 2 :seq-cst))
    (while (!= (static-atomic-load registry-ready :seq-cst) 2) (progn)))
  (return 0))

(def h100_cu_reg_mu () -> i64 (return (table-ref addresses 0)))
(def h100_cu_reg_cv () -> i64 (return (table-ref addresses 1)))
(def h100_cu_reg_buf () -> i64
  (call-leaf init_registry)
  (return (table-ref addresses 2)))
;; The guard word, also before an engine asks for the registry.
(def registry_guard () -> i64
  (call-leaf init_registry)
  (return (load-u64 registry 8192)))
;; Sets the generation of slot 0, which is at byte 72.
(def registry_seed_generation ((generation i64)) -> i64
  (put-u32! registry 72 (bit-and generation 0xffffffff))
  (return 0))

;; Changes the cancellation state of this thread and returns the old one.
(def- swap_state ((state i64)) -> i64
  (while (!= (static-atomic-cas! state-busy 0 1 :seq-cst) 0) (progn))
  (call-leaf c_setcancelstate state old-state)
  (let ((old i64 (load-u32 old-state 0)))
    (static-atomic-store! state-busy 0 :seq-cst)
    (return old)))
;; PTHREAD_CANCEL_DISABLE is 1 on Linux, the only host of the stand-ins.
(def h100_cu_cancel_off () -> i32 (return (call-leaf swap_state 1)))
(def h100_cu_cancel_on ((old i32)) -> void (call-leaf swap_state old))
