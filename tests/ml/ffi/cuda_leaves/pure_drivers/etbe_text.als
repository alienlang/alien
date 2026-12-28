;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_text.als -- Text forms of the ETBE trace: a running digest that also prints what it
;;; takes in when one case is traced.

;; Take one byte into the trace, only print it when a case is traced, and write out what was printed (etbe_trace.als).
(extern-leaf lg_c "etbe_trace_byte" ((c i64)) -> i64)
(extern-leaf show "etbe_trace_show" ((c i64)) -> i64)
(extern-leaf flush_out "etbe_trace_flush" () -> i64)
;; Take in the C string at s, and a literal. The IR verifier wants a literal copied before anything else is called.
(def- lg_z ((s i64)) -> i64
  (let ((c i64 (call-leaf ld8 s)))
    (while (!= c 0) (call-leaf lg_c c) (set! s (+ s 1)) (set! c (call-leaf ld8 s)))
    (return 0)))
(def- lg_s ((s (slice u8))) -> i64
  (if (>= (len s) (countof G word)) (return (call-leaf c_exit 1)))
  (return (call-leaf lg_z (call-leaf put_cstr (call-leaf gat (offsetof G word)) s))))
;; Unsigned decimal, from the highest power of ten down.
(def- lg_u ((v i64)) -> i64
  (let ((p i64 1))
    (while (u<= p (udiv v 10)) (set! p (* p 10)))
    (while (!= p 0)
      (call-leaf lg_c (+ 48 (urem (udiv v p) 10)))
      (set! p (udiv p 10)))
    (return 0)))
;; A C int or unsigned in decimal, and a comma in front of an unsigned.
(def- lg_d ((v i64)) -> i64
  (let ((x i64 (call-leaf c_int v)))
    (if (< x 0) (progn (call-leaf lg_c 45) (set! x (- 0 x))))
    (return (call-leaf lg_u x))))
(def- lg_cu ((v i64)) -> i64 (call-leaf lg_c 44) (return (call-leaf lg_u v)))
;; Hexadecimal without leading zeros.
(def- lg_x ((v i64)) -> i64
  (let ((i i64 0) (d i64 0))
    (while (and (< i 60) (!= (shr v (+ i 4)) 0)) (set! i (+ i 4)))
    (while (>= i 0)
      (set! d (bit-and (shr v i) 15))
      (call-leaf lg_c (+ d (if (< d 10) 48 87)))
      (set! i (- i 4)))
    (return 0)))
;; A pointer as glibc prints it.
(def- lg_p ((v i64)) -> i64
  (if (= v 0) (return (call-leaf lg_s (bytes "(nil)"))))
  (call-leaf lg_s (bytes "0x"))
  (return (call-leaf lg_x v)))

;; Digest of n bytes.
(def- digest ((p i64) (n i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (i i64 0))
    (if (<= n 0) (return h))
    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8 p)
      (while (< i n) (set! h (* (bit-xor h (ptr-load-u8 b i)) 1099511628211)) (set! i (+ i 1)))
      (return h))))
