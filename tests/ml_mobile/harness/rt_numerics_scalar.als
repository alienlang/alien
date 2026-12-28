;;; tests/ml_mobile/harness/rt_numerics_scalar.als -- Bit-exact scalar binary16 conversion and
;;; comparison leaves for the KHV1 harness, holding the retired ampk_f32_to_f16, ampk_fmin and
;;; ampk_relu bodies from ext/ml_mobile/include/ampk_numerics.h. Every word crosses as its binary32
;;; bits in an i64, so this file takes no pointers and never compares a pointer as signed.

;; Binary32 bits to IEEE binary16 bits with round-to-nearest-even, canonical 0x7E00 for every NaN and
;; a preserved sign on underflow to zero, matching the retired C body branch for branch.
(def hx_f32_to_f16 ((x_bits i64)) -> i64
  (let* ((x i64 (bit-and x_bits 0xffffffff))
         (ax i64 (bit-and x 0x7fffffff))
         (sign i64 (bit-and (shr x 16) 0x8000)))
    (cond
      ((> ax 0x7f800000) (return 0x7e00))
      ((or (= ax 0x7f800000) (>= ax 0x477ff000)) (return (bit-or sign 0x7c00)))
      ((>= ax 0x38800000)
       (let* ((mant i64 (bit-and ax 0x7fffff))
              (h i64 (bit-or (shl (+ (- (shr ax 23) 127) 15) 10) (shr mant 13)))
              (rem i64 (bit-and mant 0x1fff)))
         (if (or (> rem 0x1000) (and (= rem 0x1000) (= (bit-and h 1) 1)))
           (set! h (+ h 1)))
         (return (bit-or sign h))))
      ((< ax 0x33000000) (return sign))
      (t
       (let* ((shift i64 (- 126 (shr ax 23)))
              (mant i64 (bit-or (bit-and ax 0x7fffff) 0x800000))
              (h i64 (shr mant shift))
              (rem i64 (bit-and mant (- (shl 1 shift) 1)))
              (half i64 (shl 1 (- shift 1))))
         (if (or (> rem half) (and (= rem half) (= (bit-and h 1) 1)))
           (set! h (+ h 1)))
         (return (bit-or sign h)))))))

;; Contract fmin on binary32 bits: the strictly smaller operand, else -0.0 when the first is zero,
;; else the first. Input words are returned unchanged, so every NaN payload and zero sign is exact.
(def hx_fmin ((a_bits i64) (b_bits i64)) -> i64
  (let* ((a f32 (bits->f32 (bit-and a_bits 0xffffffff)))
         (b f32 (bits->f32 (bit-and b_bits 0xffffffff)))
         (a_out i64 (bit-and a_bits 0xffffffff))
         (b_out i64 (bit-and b_bits 0xffffffff)))
    (cond
      ((= (f32-lt a b) 1) (return a_out))
      ((= (f32-lt b a) 1) (return b_out))
      ((or (= a_out 0) (= a_out 0x80000000)) (return 0x80000000))
      (t (return a_out)))))

;; Contract ReLU on binary32 bits: the input when it exceeds +0.0, else +0.0. NaN and zero both
;; map to +0.0, and a positive input word is returned unchanged.
(def hx_relu ((x_bits i64)) -> i64
  (let* ((x f32 (bits->f32 (bit-and x_bits 0xffffffff)))
         (x_out i64 (bit-and x_bits 0xffffffff)))
    (if (= (f32-gt x (bits->f32 0)) 1) (return x_out))
    (return 0)))
