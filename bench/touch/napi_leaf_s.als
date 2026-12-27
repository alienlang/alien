;;; bench/touch/napi_leaf_s.als -- The error messages of the Node-API benchmark addon.
;;;
;;; am_napi_addon.c keeps the calls that the clock covers, because a call from ordinary Alien into Node or the C engine
;;; costs far more than the C call it would replace and the arm measures JavaScript, not our glue. Nothing here runs on a
;;; successful frame: the addon asks for a message only after it has already decided to throw.
;;;
;;; Every message is NUL-terminated inside `out` and truncated to fit it, as the C formatters this replaces did. An empty
;;; `out` gets nothing. Returns the length without the NUL.

;; Append as much of `src` to `out` at `p` as leaves room for the NUL; returns the new end.
(def- put_text ((out (slice u8 mut)) (p i64) (src (slice u8))) -> i64
  (let ((i i64 0))
    (while (and (< i (len src)) (< (+ p 1) (len out)))
      (put! out p (at src i))
      (set! p (+ p 1))
      (set! i (+ i 1)))
    (return p)))

;; Append one byte, unless only the NUL still fits.
(def- put_byte ((out (slice u8 mut)) (p i64) (b i64)) -> i64
  (if (< (+ p 1) (len out))
    (progn (put! out p b) (return (+ p 1)))
    (return p)))

;; Append `v` as an unsigned decimal. Truncation keeps the leading digits, as it did in C.
(def- put_u64 ((out (slice u8 mut)) (p i64) (v i64)) -> i64
  (let ((d i64 1))
    (while (u<= 10 (udiv v d)) (set! d (* d 10)))
    (while (!= d 0)
      (set! p (call-leaf put_byte out p (+ 48 (udiv v d))))
      (set! v (urem v d))
      (set! d (udiv d 10)))
    (return p)))

;; Append `v` as a signed decimal. The C version negated an int, so it had undefined behaviour for INT_MIN.
(def- put_i64 ((out (slice u8 mut)) (p i64) (v i64)) -> i64
  (if (< v 0)
    (return (call-leaf put_u64 out (call-leaf put_byte out p 45) (- 0 v)))
    (return (call-leaf put_u64 out p v))))

;; Terminate `out` at `p`, or leave an empty buffer alone.
(def- finish ((out (slice u8 mut)) (p i64)) -> i64
  (if (<= (len out) 0) (return 0))
  (put! out p 0)
  (return p))

;; "<fn>: wrong argc want=<want> got=<got>"
(def napi_argc_msg ((out (slice u8 mut)) (fn (slice u8)) (want i64) (got i64)) -> i64
  (let ((p i64 (call-leaf put_text out 0 fn)))
    (set! p (call-leaf put_text out p (bytes ": wrong argc want=")))
    (set! p (call-leaf put_u64 out p want))
    (set! p (call-leaf put_text out p (bytes " got=")))
    (return (call-leaf finish out (call-leaf put_u64 out p got)))))

;; "<arg> must be a Buffer"
(def napi_buffer_msg ((out (slice u8 mut)) (arg (slice u8))) -> i64
  (return (call-leaf finish out (call-leaf put_text out (call-leaf put_text out 0 arg) (bytes " must be a Buffer")))))

;; "am_ios_host_apply_patch failed rc=<rc>", plus " need_reset" when the host asked for a reset.
(def napi_apply_msg ((out (slice u8 mut)) (rc i64) (need_reset i64)) -> i64
  (let ((p i64 (call-leaf put_i64 out (call-leaf put_text out 0 (bytes "am_ios_host_apply_patch failed rc=")) rc)))
    (if (!= need_reset 0) (set! p (call-leaf put_text out p (bytes " need_reset"))))
    (return (call-leaf finish out p))))
