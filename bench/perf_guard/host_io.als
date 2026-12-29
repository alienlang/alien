;;; bench/perf_guard/host_io.als -- Text output shared by the perf-guard host drivers, in Typed Alien-S.
;;; lib/algorithms_mods/bench.aln (build-als-host) compiles it in front of each driver's own source.

(extern-leaf c_write "write" ((fd i64) (buf (slice u8) :borrowed)) -> i64)

;; The one output line, static because no leaf may hand a stack buffer to another object. Only the main thread prints.
(static-buf line 256)

;; Copies text into the line at pos and returns the position after it.
(def- put_text ((pos i64) (text (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len text))
      (put! line (+ pos i) (at text i))
      (set! i (+ i 1)))
    (return (+ pos i))))

;; Appends the signed decimal form of v at pos and returns the position after it.
(def- put_dec ((pos i64) (v i64)) -> i64
  (let ((w i64 pos) (x i64 v) (scale i64 1))
    (if (< v 0)
      (progn (put! line w 45) (set! w (+ w 1)) (set! x (- 0 v))))
    (while (>= (udiv x scale) 10) (set! scale (* scale 10)))
    (while (> scale 0)
      (put! line w (+ 48 (urem (udiv x scale) 10)))
      (set! w (+ w 1))
      (set! scale (udiv scale 10)))
    (return w)))

;; Appends "<label><v>", the shape of every measured field.
(def- put_field ((pos i64) (label (slice u8)) (v i64)) -> i64
  (return (call-leaf put_dec (call-leaf put_text pos label) v)))

;; Writes the first n bytes of the line to fd in one call. Returns 0, or 1 when any of them did not go out.
(def- emit ((fd i64) (n i64)) -> i64
  (slice-sub out line 0 n)
  (return (if (= (call-leaf c_write fd out) n) 0 1)))
