;;; tests/ml/ffi/w58_pure_drivers/native.als
;;; What the drivers in this directory need from Typed Alien-S: a thread body, where no Alien function may run, and loops with
;;; wrapping 64-bit arithmetic over many bytes.
;;;
;;; Build: --alien-s --allow-static-mut --allow-extern-leaf usleep:1 --verify-ir.

(extern-leaf pause_us "usleep" ((us i64)) -> i64)

;; Address p as a pointer to bytes.
(def- at-byte ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))

;; A pthread body that sets the C bool at flag after 20 ms.
(def w58_late_fault ((flag i64)) -> i64
  (call-leaf pause_us 20000)
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf at-byte flag)
    (ptr-put-u8! q z 1)
    (return 0)))

;; Reference for the checkpoint digest: h after the 8-byte words of p and then its last bytes.
(def w58_digest ((h i64) (p (slice u8))) -> i64
  (let ((v i64 h) (i i64 0))
    (while (<= (+ i 8) (len p))
      (set! v (* (bit-xor v (load-u64 p i)) 0x9e3779b185ebca87))
      (set! v (bit-xor v (shr v 33)))
      (set! i (+ i 8)))
    (while (< i (len p))
      (set! v (* (bit-xor v (at p i)) 1099511628211))
      (set! i (+ i 1)))
    (return v)))

;; Reference for the bucket of the first n bytes of name in the checkpoint index: a salted FNV-1a hash, mixed, modulo 2^15.
(def- bucket ((salt i64) (name (slice u8 mut)) (n i64)) -> i64
  (let ((h i64 (bit-xor 0xcbf29ce484222325 salt)) (i i64 0))
    (while (and (< i n) (< i (len name)))
      (set! h (* (bit-xor h (at name i)) 1099511628211))
      (set! i (+ i 1)))
    (set! h (* (bit-xor h (shr h 30)) 0xbf58476d1ce4e5b9))
    (return (bit-and (bit-xor h (shr h 27)) 32767))))

;; Writes the digits of k and a NUL behind the first n bytes of name. Returns the new length, or 0 without room.
(def- with-number ((name (slice u8 mut)) (n i64) (k i64)) -> i64
  (let ((size i64 1) (rest i64 k) (i i64 0))
    (while (>= rest 10)
      (set! rest (udiv rest 10))
      (set! size (+ size 1)))
    (set! i (+ n size))
    (if (or (< n 0) (>= i (len name))) (return 0))
    (put! name i 0)
    (set! rest k)
    (while (> i n)
      (set! i (- i 1))
      (if (< i (len name)) (put! name i (+ 48 (urem rest 10))))
      (set! rest (udiv rest 10)))
    (return (+ n size))))

;; Finds the first number from k on that, written behind the first n bytes of name, gives a name in bucket 42 under salt. With
;; another salt2, the name must be in bucket 7 under salt2 and outside buckets 42 to 73 under salt. Returns it, or -1 for none
;; below limit.
(def w58_colliding ((name (slice u8 mut)) (n i64) (k i64) (limit i64) (salt i64) (salt2 i64)) -> i64
  (let ((i i64 k))
    (while (< i limit)
      (let* ((m i64 (call-leaf with-number name n i)) (b i64 (call-leaf bucket salt name m)))
        (if (= salt salt2)
          (if (= b 42) (return i))
          (if (and (or (< b 42) (>= b 74)) (= (call-leaf bucket salt2 name m) 7)) (return i))))
      (set! i (+ i 1)))
    (return -1)))

;; Fills p with bytes that have no short period.
(def w58_fill ((p (slice u8 mut))) -> i64
  (let ((i i64 0) (x i64 0))
    (while (< i (len p))
      (set! x (+ x 0x9e3779b97f4a7c15))
      (put! p i (shr x 56))
      (set! i (+ i 1)))
    (return 0)))
