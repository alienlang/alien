;;; Positive transitive summary coverage: immutable input and a disjoint mutable output.
(const-bytes payload "abc")
(static-buf scratch 8 :mut)

(def- read_byte ((s (slice u8))) -> i64
  (return (at s 0)))

(def- read_call ((s (slice u8))) -> i64
  (return (+ 1 (call-leaf read_byte s))))

(def- read_tail ((s (slice u8))) -> i64
  (return (call-leaf read_call s)))

(def- write_byte ((dst (slice u8 mut)) (v i64)) -> i64
  (put! dst 0 v)
  (return (at dst 0)))

(def- write_tail ((dst (slice u8 mut)) (v i64)) -> i64
  (return (call-leaf write_byte dst v)))

(def exercise () -> i64
  (return (+ (call-leaf read_tail payload) (call-leaf write_tail scratch 7))))
