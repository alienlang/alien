;;; Bounds-checked A8 quantizer for the Metal qualification probes in ampk_metal_s.als. They hold slices, and the C entry
;;; points in ampk_scalar_s.als take raw pointers. test_metal_emu.aln checks both against the same shader output.

;; Round a nonnegative finite scale to binary16, including ties at zero and the normal boundary.
(def- scale_half ((x i64)) -> i64
  (if (>= x 0x477ff000) (return 0x7c00))
  (if (< x 0x33000000) (return 0))
  (let ((v i64 (- x 0x38000000)) (shift i64 13))
    (if (< x 0x38800000)
      (progn (set! v (bit-or (bit-and x 0x7fffff) 0x800000)) (set! shift (- 126 (shr x 23)))))
    (let ((bias i64 (- (shl 1 (- shift 1)) 1)) (odd i64 (bit-and (shr v shift) 1)))
      (return (shr (+ v (+ bias odd)) shift)))))

;; Compare absolute encodings as integers, so signaling NaNs cannot reach a floating operation.
(def- scan_amax ((x (slice f32)) (i i64) (end i64)) -> i64
  (let ((peak i64 0) (other i64 0))
    (while (< i end)
      (let ((v i64 (bit-and (f32->bits (load-f32 x i)) 0x7fffffff))
            (u i64 (bit-and (f32->bits (load-f32 x (+ i 1))) 0x7fffffff)))
        (if (> v peak) (set! peak v))
        (if (> u other) (set! other u)))
      (set! i (+ i 2)))
    (return (if (> peak other) peak other))))

;; |x| <= peak: even rounding both division and multiply up gives <= 127*(1+2^-23)^2 < 127.5.
;; Adding 1.5 * 2^23 rounds to integers; its bits (0x4b400000) vanish modulo both 256 and 65536.
(def- quant_group32 ((x (slice f32)) (i i64) (inv f32) (dst (slice u8 mut)) (off i64)) -> i64
  (slice-sub block dst off 32)
  (let ((j i64 0) (sum i64 0))
    (while (< j 32)
      (let ((q i64 (f32->bits (f32+ (f32* (load-f32 x (+ i j)) inv) 12582912.0))))
        (put! block j (bit-and q 255))
        (set! sum (+ sum q)))
      (set! j (+ j 1)))
    (return (bit-and sum 65535))))

;; A8_32 has a half scale and one sum. A8_256 has a binary32 scale and eight sums.
(def ampk_scalar_quant ((x (slice f32)) (out (slice u8 mut)) (ne i64)) -> i64
  (let* ((wide i64 (if (= ne 256) 1 0)) (head i64 (if (= wide 1) 20 4))
         (bytes i64 (+ ne head)) (i i64 0) (base i64 0))
    (if (or (and (!= ne 32) (!= ne 256)) (!= (bit-and (len x) (- ne 1)) 0)) (return 1))
    (while (< i (len x))
      (let* ((peak i64 (call-leaf scan_amax x i (+ i ne))) (scale i64 0))
        (if (>= peak 0x7f800000) (return 5))
        (if (= wide 1)
          (progn
            (if (> peak 0x5f800000) (return 6))
            (if (>= peak 0x17800000) (set! scale (f32->bits (f32/ (bits->f32 peak) 127.0)))))
          (progn
            (set! scale (call-leaf scale_half (f32->bits (f32/ (bits->f32 peak) 127.0))))
            (if (= scale 0x7c00) (return 6))))
        (if (= scale 0)
          (slice-memset! out base 0 bytes)
          (let ((inv f32 (f32/ 127.0 (bits->f32 peak))) (g i64 0))
            (if (= wide 1) (put-u32! out base scale) (put-u16! out base scale))
            (while (< g ne)
              (let ((sum i64 (call-leaf quant_group32 x (+ i g) inv out (+ base (+ head g)))))
                (put-u16! out (+ base (+ (if (= wide 1) 4 2) (shr g 4))) sum))
              (set! g (+ g 32))))))
      (set! i (+ i ne))
      (set! base (+ base bytes)))
    (return 0)))
