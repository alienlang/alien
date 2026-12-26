;;; bench/touch/engine_leaf_s.als -- Zero-GC leaves of the C-engine bench drivers: the FNV-1a patch trace and the
;;; deterministic text-measure replies. The reply leaf runs inside the timed region, so it must not allocate.

;; Fold `bytes` into the 64-bit FNV-1a state held in acc[0..8).
(def bench_fnv1a ((acc (slice u8 mut)) (bytes (slice u8))) -> i64
  (let ((h i64 (load-u64 acc 0)) (i i64 0))
    (while (< i (len bytes))
      (set! h (* (bit-xor h (at bytes i)) 1099511628211))
      (set! i (+ i 1)))
    (put-u64! acc 0 h)
    (return 0)))

;; Return the request count of an AMMQ message, or -1 for a short header, a wrong magic or a count outside 1..512.
(def bench_ammq_count ((q (slice u8))) -> i64
  (if (or (< (len q) 24) (!= (load-u32 q 0) 1364020545)) (return -1))
  (let ((n i64 (load-u32 q 20)))
    (return (if (and (>= n 1) (<= n 512)) n -1))))

;; Append one 12-byte (id, w, h) reply per request after the 24-byte AMMR header in `out`. Returns the reply length,
;; or -1 when `out` is too short, a request overruns `q` or bytes trail. fixed = 0 measures width = bytes * font / 2 and
;; height = font * 5 / 4. fixed = 1 measures width = bytes * 128 and height = font, or 224 when font <= 0.
(def bench_measure_reply ((q (slice u8)) (out (slice u8 mut)) (n i64) (fixed i64)) -> i64
  (let ((pos i64 24) (o i64 24) (end i64 (+ 24 (* n 12))) (tl i64 0) (font i64 0) (w i64 0) (h i64 0))
    (if (< (len out) end) (return -1))
    (while (< o end)
      (if (or (< pos 24) (> pos (- (len q) 20))) (return -1))
      (set! tl (load-u16 q (+ pos 18)))
      (set! font (sar (shl (load-u32 q (+ pos 8)) 32) 32))
      (cond
        ((= fixed 0)
         (set! w (/ (* tl font) 2))
         (set! h (/ (* font 5) 4)))
        (t
          (set! w (* tl 128))
          (set! h (if (> font 0) font 224))))
      (put-u64! out o (bit-or (load-u32 q pos) (shl w 32)))
      (put-u32! out (+ o 8) (bit-and h 0xFFFFFFFF))
      (set! o (+ o 12))
      (set! pos (+ pos (+ 20 tl))))
    (return (if (= pos (len q)) o -1))))

;; Fill `out` with the low bytes of successive xorshift64 states. A zero `seed`, which would only yield zeros, selects a
;; fixed one.
(def bench_prand ((out (slice u8 mut)) (seed i64)) -> i64
  (let ((s i64 (if (= seed 0) 0xDEADBEEFCAFEBABE seed)) (i i64 0))
    (while (< i (len out))
      (set! s (bit-xor s (shl s 13)))
      (set! s (bit-xor s (shr s 7)))
      (set! s (bit-xor s (shl s 17)))
      (put! out i (bit-and s 255))
      (set! i (+ i 1)))
    (return 0)))
