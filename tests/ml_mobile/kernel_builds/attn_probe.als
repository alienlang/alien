;;; Typed Alien-S half of the attention stack measurement: it runs fa_worker of ampk_run.c on a painted stack and finds the
;;; lowest byte that the callback and everything below it wrote. No Alien runtime code runs between the paint and the scan.

(extern-leaf fa_worker ((ctx c-ptr) (tid i64) (begin i64) (end i64)) -> i32)

;; What fa_worker hands to its record_sp callback: its caller's stack pointer less AMPK_FA_STACK_BOUND.
(static-i64 reported 0)

;; void record_sp(void *pool, uint32_t tid, uintptr_t sp).
(def attn_record ((pool i64) (tid i64) (sp i64)) -> i64
  (static-set! reported sp)
  (return 0))

;; The last value that attn_record saw, and 0 for a callback that never reached it.
(def attn_reported () -> i64 (return (static-get reported)))

;; The address of attn_record, for ampk_model.record_sp.
(static-data recorder (array u64 1) ((leaf-addr attn_record)) :ro)
(def attn_recorder () -> u64 (return (table-ref recorder 0)))

;; Fill the 24 KiB below the caller with 0xa5.
(def- paint () -> i64
  (local-buf window 24576)
  (slice-memset! window 0 0xa5 24576)
  (return (at window 0)))

;; View an address as bytes.
(def- bytes_at ((addr i64)) -> (values (ptr u8) i64) (return (values addr 0)))

;; Bytes from `from` up to the first one that is no longer painted, at most n.
(def- painted ((from i64) (n i64)) -> i64
  (let-mv ((p (ptr u8)) (unused i64)) (call-leaf bytes_at from)
    (let ((i i64 0))
      (while (and (< i n) (= (ptr-load-u8 p i) 0xa5)) (set! i (+ i 1)))
      (return i))))

;; Paint, run rows [0, end) as worker 1 and scan the 24,000 bytes below this frame. The result is how far below this frame's stack
;; pointer the callback wrote. -1 - rc stands for a failed callback, -100 for one that did not report, -101 for a scan that
;; did not start on paint.
(def- measured ((ctx c-ptr) (end i64) (bound i64)) -> i64
  (static-set! reported 0)
  (call-leaf paint)
  (let ((rc i64 (call-leaf fa_worker ctx 1 0 end)))
    (if (!= rc 0) (return (- -1 rc)))
    (if (= (static-get reported) 0) (return -100))
    (let ((clean i64 (call-leaf painted (- (+ (static-get reported) bound) 24000) 24000)))
      (return (if (= clean 0) -101 (- 24000 clean))))))

;; measured on a stack that is 16 bytes lower, modulo the 32 to which ASan aligns its frame.
(def- lowered ((ctx c-ptr) (end i64) (bound i64)) -> i64
  (local-buf pad 16)
  (return (+ (call-leaf measured ctx end bound) (at pad 0))))

;; The depth for one of the two stack alignments.
(def attn_depth ((ctx c-ptr) (end i64) (bound i64) (shift i64)) -> i64
  (return (if (= shift 0) (call-leaf measured ctx end bound) (call-leaf lowered ctx end bound))))
