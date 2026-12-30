;;; Each member contributes a larger write span to the same recursive component.
(def exercise ((n i64)) -> i64
  (local-buf dst 24)
  (return (call-leaf ring_a dst n 0)))

(def- ring_a ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 3 1)
  (if (<= n 0) (return 0))
  (return (call-leaf ring_b dst (- n 1) (+ depth 1))))

(def- ring_b ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 7 2)
  (if (<= n 0) (return 0))
  (return (call-leaf ring_c dst (- n 1) (+ depth 1))))

(def- ring_c ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 11 3)
  (if (<= n 0) (return 0))
  (return (call-leaf ring_d dst (- n 1) (+ depth 1))))

(def- ring_d ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 15 4)
  (if (<= n 0) (return 0))
  (return (call-leaf ring_e dst (- n 1) (+ depth 1))))

(def- ring_e ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 23 5)
  (if (<= n 0) (return 0))
  (return (call-leaf ring_a dst (- n 1) (+ depth 1))))
