;;; tests/ml_mobile/kernel_builds/attn_probe.als -- hx_attn_depth of rt_attn_stack.aln, which
;;; measures the stack of the full attention callback of the runtime core. The ampk_run_par here
;;; stands in for the pool: it fills the stack below itself, runs the callback as a pool worker
;;; would and finds the lowest byte that changed. attn_stack.aln compiles this behind the struct
;;; layouts of ampk_model and EncOp, without --verify-ir, because the filled window's address leaves
;;; its function.

(extern-c full-attn ((m (ptr u8)) (c (ptr u8)) (rows i64)) -> i64 "ampk_full_attn")
(extern-c address-of ((p (ptr u8))) -> i64 "ampk_run_task")

;; The model, its META words, one encoder operator and four operands of 16 rows of at most 4 heads
;; of 256 floats.
(static-buf model 3792 :align 16)
(static-buf meta 512 :align 16)
(static-buf enc 336 :align 16)
(static-buf operands 262144 :align 16)
(static-i64 reported 0)
(static-i64 depth 0)

;; 1 for a caller's stack pointer at a multiple of 32 and 2 for one that is 16 off, from the last report.
(def hx_attn_alignment () -> i32
  (return (if (= (bit-and (static-get reported) 31) 0) 1 2)))

;; The record_sp of the pool: keep the lowest address that the callback says it may reach.
(def- record ((pool i64) (tid i64) (sp i64)) -> i64 (static-set! reported sp) (return 0))
(static-data record-hook (array u64 1) ((leaf-addr record)) :ro)

;; Fill a window of the stack and return its address.
(def- paint () -> i64
  (local-buf window 24576)
  (let ((i i64 0))
    (while (< i 24576)
      (put! window i 0xa5)
      (set! i (+ i 1))))
  (return (address-of window)))

;; The lowest address of the window that no longer holds the fill.
(def- lowest ((base i64)) -> i64
  (let ((window (slice u8) (slice-from-addr base 24576)))
    (let ((i i64 0))
      (while (and (< i 24576) (= (at window i) 0xa5))
        (set! i (+ i 1)))
      (return (+ base i)))))

;; Run every item on this thread as worker 1. depth is how far below this frame the callback wrote,
;; and a write below the address that it reported fails the call, as does a scan that did not start on paint.
(def ampk_run_par ((m i64) (total i64)
                   (fn (c-fn ((ctx i64) (tid u32) (begin u32) (end u32)) -> i32)) (ctx i64)
                   (dyn i64)) -> i32
  (local-buf mark 16)
  (let* ((top i64 (address-of mark))
         (base i64 (call-fn-ptr (leaf-addr paint)))
         (rc i64 (call-fn-ptr fn ctx 1 0 total))
         (low i64 (call-leaf lowest base)))
    (static-set! depth (- top low))
    (return
      (cond
        ((!= rc 0) 1)
        ((= low base) 1)
        ((u> (static-get reported) low) 1)
        (t 0)))))

;; Attend `rows` query rows over `keys` keys of operands whose heads have head-dim floats, as 4
;; heads and 2 KV heads.
(def- run ((rows i64) (head-dim i64) (keys i64)) -> i64
  (let ((data i64 (address-of operands)) (i i64 0))
    (put-u32! meta 52 4)
    (put-u32! meta 56 2)
    (put-u32! meta 60 head-dim)
    (put-u32! meta 88 keys)
    (field-put! RunPrefix meta model (offsetof RunModel pi) (address-of meta))
    (field-put! RunModel pool model 0 (address-of model))
    (put-u64! model (offsetof RunModel record_sp) (table-ref record-hook 0))
    (while (< i 4)
      (put-u64! enc (* 32 i) (+ data (* 65536 i)))
      (put-u64! enc (+ (* 32 i) 8) 65536)
      (put-u64! enc (+ (* 32 i) 16) (* 16 head-dim))
      (put-u64! enc (+ (* 32 i) 24) 16)
      (set! i (+ i 1)))
    (field-put! EncOp f0 enc 0 0x3f800000)
    (field-put! EncOp model enc 0 (address-of model))
    (static-set! reported 0)
    (if (or (!= (full-attn model enc rows) 0) (= (static-get reported) 0)) (return -1))
    (return (static-get depth))))

;; The same from one frame further down. That frame is 112 bytes on x86-64 and AArch64, so sp has
;; the other alignment to 32.
(def- shifted ((rows i64) (head-dim i64) (keys i64)) -> i64
  (local-buf pad 16)
  (put! pad 0 0)
  (return (+ (call-fn-ptr (leaf-addr run) rows head-dim keys) (at pad 0))))

;; The depth in bytes, or -1 when the call fails. A nonzero shift runs from one frame further down.
(def hx_attn_depth ((rows u32) (head-dim u32) (keys u32) (shift u32)) -> i32
  (return (call-fn-ptr (if (= shift 0) (leaf-addr run) (leaf-addr shifted)) rows head-dim keys)))
