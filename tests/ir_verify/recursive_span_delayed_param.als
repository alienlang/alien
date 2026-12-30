;;; f0 can reach f2 directly or through f1. The external slice advances by
;;; eight bytes; the same 24-byte stack context is passed along every edge.
(def entry ((dst (slice u8 mut)) (n i64)) -> i64
  (local-buf ctx 24)
  (return (call-leaf f0 dst ctx n 0)))

(def- f0 ((dst (slice u8 mut)) (ctx (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (if (<= n 0) (return 0))
  (if (= n 5) (progn
    (slice-sub short dst 8 8)
    (return (call-leaf f1 short ctx (- n 1) (+ depth 1)))))
  (slice-sub next dst 8 8)
  (return (call-leaf f2 next ctx (- n 1) (+ depth 1))))

(def- f1 ((dst (slice u8 mut)) (ctx (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! ctx 7 1)
  (put! dst 0 1)
  (if (<= n 0) (return 0))
  (return (call-leaf f2 dst ctx (- n 1) (+ depth 1))))

(def- f2 ((dst (slice u8 mut)) (ctx (slice u8 mut)) (n i64) (depth i64)) -> i64
  (attrs (max-depth 8))
  (put! ctx 3 1)
  (put! dst 0 1)
  (if (<= n 0) (return 0))
  (return (call-leaf f0 dst ctx (- n 1) (+ depth 1))))
