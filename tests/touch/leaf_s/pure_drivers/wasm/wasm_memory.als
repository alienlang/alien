;;; Linear memory for the Wasm32 drivers: blocks from the end of the static data on, never freed.
(static-i64 taken 0)

;; The next n bytes, with a gap after them and aligned to 16.
(def probe_take ((n i64)) -> i64
  (let ((p i64 (static-get taken)))
    (if (= p 0) (set! p (bit-and (+ (wasm-heap-base) 15) -16)))
    (static-set! taken (bit-and (+ p (+ n 47)) -16))
    (return p)))
