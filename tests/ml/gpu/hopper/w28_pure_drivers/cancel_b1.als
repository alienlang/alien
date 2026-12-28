;;; Thread body for the deferred-cancellation checks. A native thread runs it with cancellation pending,
;;; so the library under test must report its driver failure without being cancelled inside.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_self "pthread_self" () -> i64)
(extern-leaf c_cancel "pthread_cancel" ((thread i64)) -> i64)
(extern-leaf c_cancel_state "pthread_setcancelstate" ((state i64) (old i64)) -> i64)
(extern-leaf fake_depth "fake_b1_depth" () -> i64)
;; Leaves may not import alien_ names, so the build adds that prefix to these two.
(extern-leaf quant_tensor "h100_fp8_quant_tensor"
  ((x i64) (q i64) (bits i64) (amax i64) (scale i64) (inv i64) (n i64) (stream i64)) -> i64)
(extern-leaf wgmma_gemm "h100_fp8_wgmma_gemm"
  ((a i64) (b i64) (c i64) (sa i64) (sb i64) (m i64) (n i64) (k i64) (stream i64)) -> i64)

(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- ldi ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))
(def- sti ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- sx ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; Set the state and return the previous one, or -1 if the call failed or reported nothing.
(def- swap_state ((state i64) (cell i64)) -> i64
  (call-leaf sti cell -1)
  (let ((rc i64 (call-leaf sx (call-leaf c_cancel_state state cell))))
    (return (if (= rc 0) (call-leaf ldi cell) -1))))

;; Mode 0 fails a memset, 1 a tensor map and 2 a shared-memory opt-in. Returns 0, 1 for a wrong result,
;; 2 for an unbalanced context stack, or 3 if the call left cancellation in another state.
;; A new thread starts with cancellation enabled. Reading that state first gives the platform's number for
;; it, and the other of 0 and 1 is the disabled state.
(def- cancel_body ((mode i64)) -> i64
  (let* ((cell i64 (call-leaf c_malloc 4)) (enabled i64 (call-leaf swap_state 0 cell)) (rc i64 0) (after i64 0))
    (if (or (< enabled 0) (> enabled 1)) (return 3))
    (if (!= (call-leaf swap_state enabled cell) 0) (return 3))
    (if (!= (call-leaf sx (call-leaf c_cancel (call-leaf c_self))) 0) (return 3))
    (set! rc (call-leaf sx
               (if (= mode 0)
                 (call-leaf quant_tensor 0x10000 0x20000 0x30000 0x40000 0x50000 0x60000 1024 0x5555)
                 (call-leaf wgmma_gemm 0x10000 0x20000 0x30000 0x40000 0x50000 256 256 256 0x5555))))
    (set! after (call-leaf swap_state (- 1 enabled) cell))
    (call-leaf c_free cell)
    (if (!= after enabled) (return 3))
    (if (!= rc (if (= mode 2) 700 1)) (return 1))
    (return (if (= (call-leaf sx (call-leaf fake_depth)) 1) 0 2))))

(const-ptr-table bodies ((leaf-addr cancel_body)))

;; Address of the thread body, for pthread_create.
(def cancel_b1_entry () -> i64 (return (table-ref bodies 0)))
