;;; Entry of a case program, linked as main. The uninitialized workspace holds only case fixtures and the verdict.
;;; The driver moves ABI operands to exact, independent heap spans before calling any leaf.
(extern-leaf cases "leaf_cases" ((m i64) (n i64) (base i64)) -> i64)
(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)

(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- bytes-at ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- put ((a i64) (c i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bytes-at a) (ptr-put-u8! p z c) (return (+ a 1))))
(def- text ((a i64) (s (slice u8))) -> i64
  (let ((i i64 0)) (while (< i (len s)) (set! a (call-leaf put a (at s i))) (set! i (+ i 1))) (return a)))
(def- decimal ((a i64) (v i64)) -> i64
  (let ((u i64 (if (< v 0) (neg v) v)) (d i64 1))
    (if (< v 0) (set! a (call-leaf put a 45)))
    (while (u>= (udiv u d) 10) (set! d (* d 10)))
    (while (> d 0) (set! a (call-leaf put a (+ 48 (urem (udiv u d) 10)))) (set! d (udiv d 10)))
    (return a)))

(def case_main ((argc i64) (argv i64)) -> i64
  (let* ((m i64 (call-leaf c_malloc 2097152)) (rc i64 (if (= m 0) 1 (call-leaf cases m 2097152 m))) (e i64 m) (got i64 0))
    (if (and (!= m 0) (!= rc 0))
      (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words (+ m 152))
        (set! got (ptr-load-u64 p z))
        (set! e (call-leaf decimal (call-leaf text (call-leaf decimal (call-leaf text m (bytes "UNIT FAIL ")) rc) (bytes " got ")) got))
        (call-leaf c_write 2 m (- (call-leaf put e 10) m))))
    (call-leaf c_free m)
    (return rc)))
