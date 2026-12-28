;;; The trace hash that the golden digest pins, and a CUDA driver that copies at once and hashes the copied bytes.
;;;
;;; C calls the awq_* functions directly, so they and the state they share with the Alien side live here. cuMemAlloc and
;;; cuMemFree need the C library and are Alien functions in awq_cases.aln.

(static-i64 hash 1469598103934665603)
(static-i64 calls 0)
(static-i64 failing 0)

;; A typed pointer to the byte at an address that C handed over.
(def- bytes_at ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
;; Loads the little-endian 32-bit word at address a, which need not be aligned.
(def- peek32 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bytes_at a)
    (return (+ (bit-or (bit-or (ptr-load-u8 p 0) (shl (ptr-load-u8 p 1) 8)) (bit-or (shl (ptr-load-u8 p 2) 16) (shl (ptr-load-u8 p 3) 24))) z))))
;; Copies n bytes between blocks that do not overlap, one at a time because neither address need be aligned.
(def- copy_bytes ((dst i64) (src i64) (n i64)) -> i64
  (let-mv ((to (ptr u8 mut)) (y i64)) (call-leaf bytes_at dst)
    (let-mv ((from (ptr u8 mut)) (z i64)) (call-leaf bytes_at src)
      (let ((i i64 0))
        (while (< i n) (ptr-put-u8! to i (ptr-load-u8 from i)) (set! i (+ i 1))))))
  (return 0))

;; The hash so far.
(def trace_hash () -> i64 (return (static-get hash)))
;; Adds one word to the trace.
(def trace_mix ((v i64)) -> i64
  (let ((h i64 (* (bit-xor (static-get hash) v) 1099511628211)))
    (static-set! hash (bit-xor h (shr h 29)))
    (return 0)))
;; Adds a byte count and the bytes to the trace.
(def trace_bytes ((p (ptr u8)) (n i64)) -> i64
  (call-leaf trace_mix n)
  (let ((i i64 0)) (while (< i n) (call-leaf trace_mix (ptr-load-u8 p i)) (set! i (+ i 1))))
  (return 0))

;; Restarts the call numbers. The call numbered fail then fails, or none when it is 0.
(def awq_plan ((fail i64)) -> i64
  (static-set! calls 0)
  (static-set! failing fail)
  (return 0))
;; Numbers a driver call and traces the number. Returns rc for the call that has to fail.
(def awq_admit ((rc i64)) -> i64
  (let ((k i64 (+ (static-get calls) 1)))
    (static-set! calls k)
    (call-leaf trace_mix k)
    (return (if (= k (static-get failing)) rc 0))))
;; cuMemcpyHtoDAsync.
(def awq_h2d ((dst i64) (src (ptr u8)) (n i64) (stream i64)) -> i64
  (call-leaf trace_mix (+ 1 (bit-and stream 0)))
  (call-leaf trace_mix n)
  (let ((rc i64 (call-leaf awq_admit 700)))
    (call-leaf trace_bytes src n)
    (if (!= rc 0) (return rc))
    (return (call-leaf copy_bytes dst (ptr-addr src) n))))
;; cuStreamSynchronize.
(def awq_join ((stream i64)) -> i64
  (call-leaf trace_mix (+ 2 (bit-and stream 0)))
  (return (call-leaf awq_admit 701)))
;; cuLaunchKernel. Its fourth to sixth arguments are 32-bit sizes.
(def awq_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (args (ptr u64)) (extra i64)) -> i64
  (call-leaf trace_mix 3)
  (call-leaf trace_mix f)
  (call-leaf trace_mix (bit-and gx 4294967295))
  (let ((rc i64 (call-leaf awq_admit 702)))
    (call-leaf trace_mix (bit-and bx 4294967295))
    (call-leaf trace_mix (call-leaf peek32 (ptr-load-u64 args 3)))
    (call-leaf trace_mix (call-leaf peek32 (ptr-load-u64 args 4)))
    (call-leaf trace_mix (call-leaf peek32 (ptr-load-u64 args 5)))
    (return rc)))
