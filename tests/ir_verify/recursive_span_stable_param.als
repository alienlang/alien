;;; The input read span keeps growing, but each call writes only byte seven of ctx.
(def recursive_entry ((dst (slice u8)) (n i64)) -> i64
  (local-buf ctx 8)
  (return (call-leaf grow_a dst ctx n 0)))

(def- grow_a ((dst (slice u8)) (ctx (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! ctx 7 (at dst 0))
  (if (<= n 0) (return 0))
  (slice-sub sub dst 8 8)
  (return (call-leaf grow_b sub ctx (- n 1) (+ depth 1))))

(def- grow_b ((dst (slice u8)) (ctx (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (if (<= n 0) (return 0))
  (return (call-leaf grow_a dst ctx (- n 1) (+ depth 1))))
