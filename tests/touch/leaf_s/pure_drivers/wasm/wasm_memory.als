;;; Linear memory for Wasm32 drivers. Scoped cases reuse the tail of the fixture heap.
(static-i64 taken 0)

;; The next n bytes, with a gap after them and aligned to 16.
(def probe_take ((n i64)) -> i64
  (let ((p i64 (static-get taken)))
    (if (= p 0) (set! p (bit-and (+ (wasm-heap-base) 15) -16)))
    (static-set! taken (bit-and (+ p (+ n 47)) -16))
    (return p)))

;; Pop the last block; non-tail releases are reclaimed with their enclosing run.
(def probe_drop ((p i64) (n i64)) -> i64
  (if (= (static-get taken) (bit-and (+ p (+ n 47)) -16)) (static-set! taken p))
  (return 0))

;; The first address behind linear memory.
(def probe_memory_end () -> i64 (return (shl (wasm-memory-size) 16)))
