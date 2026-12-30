;;; Each trip adds eight to the recursive write span. Its summary cannot retain
;;; a finite bound, but the unrelated eight-byte stack buffer still fits its writer.
(def recursive_entry ((dst (slice u8 mut)) (n i64)) -> i64
  (return (call-leaf grow_a dst n 0)))

(def- grow_a ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! dst 0 1)
  (if (<= n 0) (return 0))
  (slice-sub sub dst 8 8)
  (return (call-leaf grow_b sub (- n 1) (+ depth 1))))

(def- grow_b ((dst (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (if (<= n 0) (return 0))
  (return (call-leaf grow_a dst (- n 1) (+ depth 1))))

(def independent_entry () -> i64
  (local-buf dst 8)
  (return (call-leaf write_byte dst)))

(def- write_byte ((dst (slice u8 mut))) -> i64
  (put! dst 7 1)
  (return (at dst 7)))
