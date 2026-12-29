;;; Portable four-lane ML kernels: SSE2 on x86-64, NEON on AArch64.
;;; No host dependencies or shared state. Pass the value returned by v128_ml_init
;;; as the final `simd` parameter where present. Pass off=1 for ALIEN_NO_SIMD=1.
;;; Baseline FP/SIMD must be enabled by the host (including on bare metal).
;;;
;;; Dimensions are signed, 0..2^30. All pointers are required, even for empty
;;; work. Spans must not wrap past 2^64 (ending exactly there is fine). Inputs
;;; may overlap one another. Output/input overlap is rejected except where noted.
;;; All checks precede stores and empty returns. No vector load crosses a span.
;;;
;;; Numeric contract assumes the default IEEE environment. Fast GEMM and
;;; SAXPY vector lanes fuse on NEON; SSE2 rounds separately. GEMM row splits
;;; preserve bits for fixed N, K, B and token. Column splits can differ on
;;; AArch64 because columns can move between fused lanes and unfused tails.
;;; SAXPY uses f64 when SIMD is disabled, for n < 4, and for the 1..3 tail
;;; elements. Alpha must be finite. RMSNorm and LayerNorm require finite
;;; eps >= 0 (negative zero is rejected).
;;; Fast dot and RMSNorm accumulate bounded f32 blocks into f64. Fast RMSNorm
;;; rounds its scale r to f32 in vector lanes and keeps it f64 in the tail.
;;; Extreme operands use f64 before final conversion, not a retry after FP
;;; overflow. An overflowing f32 result or invalid arithmetic (e.g., Inf * 0)
;;; can still raise the corresponding exception.
;;; The six scalar-only numerical exports are v128_silu_f32, v128_gelu_f32,
;;; v128_layernorm_f32, v128_softmax_f32 (f64 intermediates),
;;; v128_f32_to_f16_rne and v128_f16_to_f32 (integer bit conversions preserving
;;; NaN sign and representable payload while quieting).

;; Returns the caller-owned dispatch token. Any nonzero off disables vector work.
(def v128_ml_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Both targets have baseline SIMD; only a token of 1 enables it.
(def v128_ml_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Last-byte arithmetic distinguishes an exact end from a wrapped span.
(def- ml-wraps ((a u64) (n u64)) -> i64
  (return (if (and (not (= n 0)) (u< (+ a (- n 1)) a)) 1 0)))

;; Unsigned half-open ranges: 1 if overlapping (or wrapping), 0 if either is empty.
(def v128_ml_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (= (call-leaf ml-wraps a an) 1) (= (call-leaf ml-wraps b bn) 1)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Every declared span has a non-null base, including a zero-byte span.
(def- ml-span-ok ((a u64) (n u64)) -> i64
  (return (if (and (not (= a 0)) (= (call-leaf ml-wraps a n) 0)) 1 0)))

;; Checks both spans independently, even if the other span is empty or aliases.
(def- ml-pair-ok ((d u64) (dn u64) (x u64) (xn u64) (inplace i64)) -> i64
  (if (or (= (call-leaf ml-span-ok d dn) 0) (= (call-leaf ml-span-ok x xn) 0)) (return 0))
  (if (and (= inplace 1) (= d x)) (return 1))
  (return (if (= (call-leaf v128_ml_check_overlap d dn x xn) 0) 1 0)))

;; Caps all extents so element and byte products fit in signed 64 bits.
(def- ml-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Rejects negative zero, negative subnormals and nonfinite eps by integer bits.
(def- ml-eps-ok ((eps f64)) -> i64
  (let ((bits i64 (f64->bits eps)))
    (return (if (and (>= bits 0) (< bits 0x7ff0000000000000)) 1 0))))

;; Fast operands are zero or have magnitude in [2^-40, 2^40]. Then products and
;; up to 2^30 terms cannot overflow f32; tiny/nonfinite inputs take the wide path.
(def- ml-fast-bits ((bits i64)) -> i64
  (let ((abs-bits i64 (bit-and bits 0x7fffffff)))
    (return (if (or (= abs-bits 0) (and (>= abs-bits 0x2b800000) (<= abs-bits 0x53800000))) 1 0))))

;; Integer-only operand screen. Unsigned subtraction checks the magnitude
;; interval in one comparison. Zero gets an exemption; each lane counts bad
;; entries within a bounded block, even for a GEMM operand larger than 2^30.
(def- ml-fast-span ((x (ptr f32)) (off i64) (n i64) (simd i64)) -> i64
  (let ((i i64 0))
    (if (and (= simd 1) (>= n 4))
      (let ((zero i32x4 (v128-splat-i32 0)) (lo i32x4 (v128-splat-i32 0x2b800000))
            (width i32x4 (v128-splat-i32 0x28000000)))
        (while (<= i (- n 4))
          (let ((bad i32x4 zero) (end i64 (if (< (+ i 256) n) (+ i 256) n)))
            (while (<= i (- end 4))
              (let* ((v v128 (load-v128-f32 x (+ off i)))
                     (ab i32x4 (v128-i32x4-lshr (v128-i32x4-shl v 1) 1))
                     (outside i32x4 (v128-u32x4-gt (v128-i32x4-sub ab lo) width))
                     (z i32x4 (v128-i32x4-eq ab zero)))
                (set! bad (v128-i32x4-add bad (v128-i32x4-sub outside z))))
              (set! i (+ i 4)))
            (if (not (= (v128-reduce-add-i32 bad) 0)) (return 0))))))
    (while (< i n)
      (if (= (call-leaf ml-fast-bits (f32->bits (ptr-load-f32 x (+ off i)))) 0) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Scalar column dot for the tile boundary and disabled SIMD. Wide mode never
;; forms an f32 product, so cancellation can recover a representable result.
(def- ml-gemm-cell ((a (ptr f32)) (b (ptr f32)) (ao i64) (col i64) (n i64) (k i64) (wide i64)) -> f32
  (let ((i i64 0))
    (if (= wide 1)
      (let ((sum f64 0.0))
        (while (< i k)
          (set! sum (f64+ sum (f64* (f32->f64 (ptr-load-f32 a (+ ao i))) (f32->f64 (ptr-load-f32 b (+ (* i n) col))))))
          (set! i (+ i 1)))
        (return (f64->f32 sum))))
    (let ((sum f32 0.0))
      (while (< i k)
        (set! sum (f32+ sum (f32* (ptr-load-f32 a (+ ao i)) (ptr-load-f32 b (+ (* i n) col)))))
        (set! i (+ i 1)))
      (return sum))))

;; Four output rows share each B vector. Each lane accumulates K in order.
(def- ml-gemm-tile ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (r i64) (col i64) (n i64) (k i64)) -> i64
  (let ((s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0))
        (s2 v128 (v128-splat-f32 0.0)) (s3 v128 (v128-splat-f32 0.0))
        (i i64 0) (ao i64 (* r k)))
    (while (< i k)
      (let ((v v128 (load-v128-f32 b (+ (* i n) col))) (j i64 (+ ao i)))
        (set! s0 (v128-fma-f32 s0 (v128-splat-f32 (ptr-load-f32 a j)) v))
        (set! s1 (v128-fma-f32 s1 (v128-splat-f32 (ptr-load-f32 a (+ j k))) v))
        (set! s2 (v128-fma-f32 s2 (v128-splat-f32 (ptr-load-f32 a (+ j (* 2 k)))) v))
        (set! s3 (v128-fma-f32 s3 (v128-splat-f32 (ptr-load-f32 a (+ j (* 3 k)))) v)))
      (set! i (+ i 1)))
    (let ((co i64 (+ (* r n) col)))
      (put-v128-f32! c co s0)
      (put-v128-f32! c (+ co n) s1)
      (put-v128-f32! c (+ co (* 2 n)) s2)
      (put-v128-f32! c (+ co (* 3 n)) s3))
    (return 0)))

;; Same per-column arithmetic for residual rows, preserving row-split parity.
(def- ml-gemm-row4 ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (r i64) (col i64) (n i64) (k i64)) -> i64
  (let ((s v128 (v128-splat-f32 0.0)) (i i64 0) (ao i64 (* r k)))
    (while (< i k)
      (set! s (v128-fma-f32 s (v128-splat-f32 (ptr-load-f32 a (+ ao i))) (load-v128-f32 b (+ (* i n) col))))
      (set! i (+ i 1)))
    (put-v128-f32! c (+ (* r n) col) s)
    (return 0)))

;; Compute the column suffix of one row, or the full row in wide mode.
(def- ml-gemm-tail ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (r i64) (col i64) (n i64) (k i64) (wide i64)) -> i64
  (let ((j i64 col) (ao i64 (* r k)) (co i64 (* r n)))
    (while (< j n)
      (ptr-put-f32! c (+ co j) (call-leaf ml-gemm-cell a b ao j n k wide))
      (set! j (+ j 1)))
    (return 0)))

;; Tile a contiguous run of screened rows. The last 1..3 rows use the same
;; vector operations as full tiles, with the same scalar column boundary.
(def- ml-gemm-run ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (lo i64) (hi i64) (n i64) (k i64) (simd i64)) -> i64
  (let ((r i64 lo) (col i64 0))
    (if (= simd 1)
      (while (<= col (- n 4))
        (set! r lo)
        (while (<= r (- hi 4))
          (call-leaf ml-gemm-tile a b c r col n k)
          (set! r (+ r 4)))
        (while (< r hi)
          (call-leaf ml-gemm-row4 a b c r col n k)
          (set! r (+ r 1)))
        (set! col (+ col 4))))
    (if (< col n)
      (progn
        (set! r lo)
        (while (< r hi)
          (call-leaf ml-gemm-tail a b c r col n k 0)
          (set! r (+ r 1)))))
    (return 0)))

;; Contiguous row-major C[M,N] = A[M,K] @ B[K,N]; K=0 writes +0.0.
(def v128_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (simd i64)) -> i64
  (if (or (= (call-leaf ml-dim-ok m) 0) (= (call-leaf ml-dim-ok n) 0) (= (call-leaf ml-dim-ok k) 0)) (return -1))
  (let ((cb i64 (* 4 (* m n))) (da u64 (ptr-addr c)))
    (if (or (= (call-leaf ml-pair-ok da cb (ptr-addr a) (* 4 (* m k)) 0) 0)
            (= (call-leaf ml-pair-ok da cb (ptr-addr b) (* 4 (* k n)) 0) 0)) (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (let ((r i64 0) (b-fast i64 (call-leaf ml-fast-span b 0 (* k n) simd)))
    (while (< r m)
      (let ((hi i64 r))
        (if (= b-fast 1)
          (while (and (< hi m) (= (call-leaf ml-fast-span a (* hi k) k simd) 1))
            (set! hi (+ hi 1))))
        (if (< r hi) (call-leaf ml-gemm-run a b c r hi n k simd))
        (if (< hi m) (call-leaf ml-gemm-tail a b c hi 0 n k 1))
        (set! r (+ hi 1))))
    (return 0)))

;; Sum four lanes into f64 without an intervening f32 narrowing.
(def- ml-dot-fast ((a (ptr f32)) (b (ptr f32)) (off i64) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0))
    (while (<= i (- n 4))
      (let ((s v128 (v128-splat-f32 0.0)) (end i64 (if (< (+ i 128) n) (+ i 128) n)))
        (while (<= i (- end 4))
          (set! s (v128-f32x4-add s (v128-f32x4-mul (load-v128-f32 a (+ off i)) (load-v128-f32 b (+ off i)))))
          (set! i (+ i 4)))
        (set! total (f64+ total (f32->f64 (v128-f32x4-extract s 0))))
        (set! total (f64+ total (f32->f64 (v128-f32x4-extract s 1))))
        (set! total (f64+ total (f32->f64 (v128-f32x4-extract s 2))))
        (set! total (f64+ total (f32->f64 (v128-f32x4-extract s 3))))))
    (while (< i n)
      (set! total (f64+ total (f64* (f32->f64 (ptr-load-f32 a (+ off i))) (f32->f64 (ptr-load-f32 b (+ off i))))))
      (set! i (+ i 1)))
    (return total)))

;; Wide dot with exact products for finite f32 operands.
(def- ml-dot-wide ((a (ptr f32)) (b (ptr f32)) (off i64) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0))
    (while (< i n)
      (set! total (f64+ total (f64* (f32->f64 (ptr-load-f32 a (+ off i))) (f32->f64 (ptr-load-f32 b (+ off i))))))
      (set! i (+ i 1)))
    (return total)))

;; Dot writes one f64, or leaves it untouched for n=0.
(def v128_dot_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (out (ptr f64 mut)) (simd i64)) -> i64
  (if (= (call-leaf ml-dim-ok n) 0) (return -1))
  (let ((da u64 (ptr-addr out)) (bytes i64 (* n 4)))
    (if (or (= (call-leaf ml-pair-ok da 8 (ptr-addr x) bytes 0) 0)
            (= (call-leaf ml-pair-ok da 8 (ptr-addr y) bytes 0) 0)) (return -1)))
  (if (= n 0) (return 0))
  (if (and (= simd 1) (>= n 4) (= (call-leaf ml-fast-span x 0 n simd) 1) (= (call-leaf ml-fast-span y 0 n simd) 1))
    (ptr-put-f64! out 0 (call-leaf ml-dot-fast x y 0 n))
    (ptr-put-f64! out 0 (call-leaf ml-dot-wide x y 0 n)))
  (return 0))

;; y += alpha*x; y == x is allowed. Screen alpha before any FP operation.
(def v128_saxpy_f32 ((n i64) (y (ptr f32 mut)) (x (ptr f32)) (alpha f32) (simd i64)) -> i64
  (let ((bits i64 (f32->bits alpha)))
    (if (or (= (call-leaf ml-dim-ok n) 0) (>= (bit-and bits 0x7fffffff) 0x7f800000)) (return -1))
    (if (= (call-leaf ml-pair-ok (ptr-addr y) (* n 4) (ptr-addr x) (* n 4) 1) 0) (return -1))
    (let ((i i64 0))
      (if (and (= simd 1) (>= n 4) (= (call-leaf ml-fast-bits bits) 1)
               (= (call-leaf ml-fast-span x 0 n simd) 1) (= (call-leaf ml-fast-span y 0 n simd) 1))
        (let ((a v128 (v128-splat-f32 alpha)))
          (while (<= i (- n 4))
            (put-v128-f32! y i (v128-fma-f32 (load-v128-f32 y i) a (load-v128-f32 x i)))
            (set! i (+ i 4)))))
      (while (< i n)
        (ptr-put-f32! y i (f64->f32 (f64+ (f32->f64 (ptr-load-f32 y i))
                                          (f64* (f32->f64 alpha) (f32->f64 (ptr-load-f32 x i))))))
        (set! i (+ i 1)))
      (return 0))))

;; RMSNorm's f64 epilogue also handles a zero row without division.
(def- ml-rms-wide ((d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (o i64) (n i64) (eps f64)) -> i64
  (let ((ss f64 (call-leaf ml-dot-wide x x o n)) (i i64 0))
    (if (= (f64-eq ss 0.0) 1)
      (while (< i n)
        (ptr-put-f32! d (+ o i) 0.0)
        (set! i (+ i 1)))
      (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ ss (i64->f64 n)) eps)))))
        (while (< i n)
          (ptr-put-f32! d (+ o i) (f64->f32 (f64* (f64* (f32->f64 (ptr-load-f32 x (+ o i))) r)
                                                   (f32->f64 (ptr-load-f32 w i)))))
          (set! i (+ i 1)))))
    (return 0)))

;; Fast epilogue stays in the f32 exponent range given screened x and w
;; and r in [2^-30, 2^30]. For extreme eps/scales recompute in f64.
(def- ml-rms-fast ((d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (o i64) (n i64) (eps f64)) -> i64
  (let ((ss f64 (call-leaf ml-dot-fast x x o n)))
    (if (= (f64-eq ss 0.0) 1) (return (call-leaf ml-rms-wide d x w o n eps)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ ss (i64->f64 n)) eps)))) (i i64 0))
      (if (or (= (f64-ge r 9.313225746154785e-10) 0) (= (f64-le r 1073741824.0) 0))
        (return (call-leaf ml-rms-wide d x w o n eps)))
      (let ((v v128 (v128-splat-f32 (f64->f32 r))))
        (while (<= i (- n 4))
          (let ((j i64 (+ o i)))
            (put-v128-f32! d j (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 x j) v) (load-v128-f32 w i))))
          (set! i (+ i 4))))
      (while (< i n)
        (ptr-put-f32! d (+ o i) (f64->f32 (f64* (f64* (f32->f64 (ptr-load-f32 x (+ o i))) r)
                                                 (f32->f64 (ptr-load-f32 w i)))))
        (set! i (+ i 1)))
      (return 0))))

;; Row-major RMSNorm; dst==x, or dst==w for exactly one row, is legal.
(def v128_rmsnorm_f32 ((rows i64) (n i64) (d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (eps f64) (simd i64)) -> i64
  (if (or (= (call-leaf ml-dim-ok rows) 0) (= (call-leaf ml-dim-ok n) 0)
          (> (* rows n) 1073741824) (= (call-leaf ml-eps-ok eps) 0)) (return -1))
  (let ((da u64 (ptr-addr d)) (bytes i64 (* 4 (* rows n))))
    (if (or (= (call-leaf ml-pair-ok da bytes (ptr-addr x) bytes 1) 0)
            (= (call-leaf ml-pair-ok da bytes (ptr-addr w) (* n 4) (if (= rows 1) 1 0)) 0)) (return -1)))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((r i64 0) (fast i64 (if (and (= simd 1) (>= n 4)) (call-leaf ml-fast-span w 0 n simd) 0)))
    (while (< r rows)
      (let ((o i64 (* r n)))
        (if (and (= fast 1) (= (call-leaf ml-fast-span x o n simd) 1))
          (call-leaf ml-rms-fast d x w o n eps)
          (call-leaf ml-rms-wide d x w o n eps)))
      (set! r (+ r 1)))
    (return 0)))

;; Half narrowing with bitwise RNE and payload preservation, unlike canonicalizing SIMD FP16.
(def v128_f32_to_f16_rne ((n i64) (d (ptr u16 mut)) (x (ptr f32))) -> i64
  (if (= (call-leaf ml-dim-ok n) 0) (return -1))
  (if (= (call-leaf ml-pair-ok (ptr-addr d) (* n 2) (ptr-addr x) (* n 4) 0) 0) (return -1))
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! d i (f32->f16-bits (ptr-load-f32 x i)))
      (set! i (+ i 1)))
    (return 0)))

;; Half widening is exact; a signaling payload is quieted without FP arithmetic.
(def v128_f16_to_f32 ((n i64) (d (ptr f32 mut)) (x (ptr u16))) -> i64
  (if (= (call-leaf ml-dim-ok n) 0) (return -1))
  (if (= (call-leaf ml-pair-ok (ptr-addr d) (* n 4) (ptr-addr x) (* n 2) 0) 0) (return -1))
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! d i (f16-bits->f32 (ptr-load-u16 x i)))
      (set! i (+ i 1)))
    (return 0)))

;; ReLU vectorizes screened inputs. Bitwise repair maps negative and signed
;; zero to +0, copies positives and quiets NaNs without comparing them as floats.
(def v128_relu_f32 ((n i64) (d (ptr f32 mut)) (x (ptr f32)) (simd i64)) -> i64
  (if (= (call-leaf ml-dim-ok n) 0) (return -1))
  (if (= (call-leaf ml-pair-ok (ptr-addr d) (* n 4) (ptr-addr x) (* n 4) 1) 0) (return -1))
  (let ((i i64 0))
    (if (and (= simd 1) (>= n 4) (= (call-leaf ml-fast-span x 0 n simd) 1))
      (let ((zero v128 (v128-splat-f32 0.0)))
        (while (<= i (- n 4))
          (put-v128-f32! d i (v128-f32x4-max (load-v128-f32 x i) zero))
          (set! i (+ i 4)))))
    (while (< i n)
      (let* ((bits i64 (f32->bits (ptr-load-f32 x i)))
             (abs-bits i64 (bit-and bits 0x7fffffff)))
        (ptr-put-f32! d
          i
          (bits->f32
            (cond
              ((> abs-bits 0x7f800000) (bit-or bits 0x00400000))
              ((= bits abs-bits) bits)
              (t 0)))))
      (set! i (+ i 1)))
    (return 0)))

;; exp(z), z <= 0. Range reduction keeps |r| <= ln(2)/2 for the degree-13
;; Taylor polynomial. The cutoff is below the useful f32 range even for SiLU.
(def- ml-exp-neg ((z f64)) -> f64
  (if (= (f64-le z -112.0) 1) (return 0.0))
  (let* ((k i64 (f64->i64 (f64- 0.5 (f64* z 1.4426950408889634))))
         (kf f64 (i64->f64 k))
         (r f64 (f64+ (f64+ z (f64* kf 0.6931471803691238)) (f64* kf 1.9082149292705877e-10)))
         (p f64 1.0) (j i64 13))
    (while (> j 0)
      (set! p (f64+ 1.0 (f64* (f64/ r (i64->f64 j)) p)))
      (set! j (- j 1)))
    (return (f64* p (bits->f64 (shl (- 1023 k) 52))))))

;; Stable sigmoid branches avoid overflow and preserve negative zero. GELU
;; uses the standard tanh approximation written as a sigmoid of twice its argument.
(def- ml-activation ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (gelu i64)) -> i64
  (if (= (call-leaf ml-dim-ok n) 0) (return -1))
  (if (= (call-leaf ml-pair-ok (ptr-addr d) (* n 4) (ptr-addr x) (* n 4) 1) 0) (return -1))
  (let ((i i64 0))
    (while (< i n)
      (let* ((v f32 (ptr-load-f32 x i)) (bits i64 (f32->bits v)) (ab i64 (bit-and bits 0x7fffffff)))
        (cond
          ((> ab 0x7f800000) (ptr-put-f32! d i (bits->f32 (bit-or bits 0x00400000))))
          ((= bits 0xff800000) (ptr-put-f32! d i (bits->f32 0x80000000)))
          ((= bits 0x7f800000) (ptr-put-f32! d i v))
          (else
            (let* ((q f64 (f32->f64 v)) (a f64 (f64-abs q))
                   (z f64 (if (= gelu 1) (f64* 1.5957691216057308 (f64* a (f64+ 1.0 (f64* 0.044715 (f64* a a))))) a))
                   (e f64 (call-leaf ml-exp-neg (f64-neg z)))
                   (p f64 (if (= ab bits) 1.0 e)))
              (ptr-put-f32! d i (f64->f32 (f64/ (f64* q p) (f64+ 1.0 e))))))))
      (set! i (+ i 1)))
    (return 0)))

;; Contiguous SiLU; dst==x is legal.
(def v128_silu_f32 ((n i64) (d (ptr f32 mut)) (x (ptr f32))) -> i64
  (return (call-leaf ml-activation d x n 0)))

;; Contiguous tanh-approximate GELU; dst==x is legal.
(def v128_gelu_f32 ((n i64) (d (ptr f32 mut)) (x (ptr f32))) -> i64
  (return (call-leaf ml-activation d x n 1)))

;; Two-pass centered variance avoids cancellation of E[x^2] - E[x]^2.
(def- ml-layer-row ((d (ptr f32 mut)) (x (ptr f32)) (g (ptr f32)) (b (ptr f32)) (o i64) (n i64) (eps f64)) -> i64
  (let ((i i64 0) (sum f64 0.0) (ss f64 0.0) (count f64 (i64->f64 n)))
    (while (< i n)
      (set! sum (f64+ sum (f32->f64 (ptr-load-f32 x (+ o i)))))
      (set! i (+ i 1)))
    (let ((mean f64 (f64/ sum count)))
      (set! i 0)
      (while (< i n)
        (let ((z f64 (f64- (f32->f64 (ptr-load-f32 x (+ o i))) mean)))
          (set! ss (f64+ ss (f64* z z))))
        (set! i (+ i 1)))
      (let* ((den f64 (f64+ (f64/ ss count) eps))
             (r f64 (if (= (f64-eq den 0.0) 1) 0.0 (f64/ 1.0 (f64-sqrt den)))))
        (set! i 0)
        (while (< i n)
          (let ((z f64 (f64* (f64- (f32->f64 (ptr-load-f32 x (+ o i))) mean) r)))
            (ptr-put-f32! d (+ o i) (f64->f32 (f64+ (f64* z (f32->f64 (ptr-load-f32 g i))) (f32->f64 (ptr-load-f32 b i))))))
          (set! i (+ i 1)))))
    (return 0)))

;; Row-major LayerNorm with per-column gamma and beta. Exact in-place x is legal;
;; exact gamma or beta aliases are permitted only when there is one row.
(def v128_layernorm_f32 ((rows i64) (n i64) (d (ptr f32 mut)) (x (ptr f32)) (g (ptr f32)) (b (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf ml-dim-ok rows) 0) (= (call-leaf ml-dim-ok n) 0)
          (> (* rows n) 1073741824) (= (call-leaf ml-eps-ok eps) 0)) (return -1))
  (let ((da u64 (ptr-addr d)) (bytes i64 (* 4 (* rows n))) (wbytes i64 (* 4 n))
        (one i64 (if (= rows 1) 1 0)))
    (if (or (= (call-leaf ml-pair-ok da bytes (ptr-addr x) bytes 1) 0)
            (= (call-leaf ml-pair-ok da bytes (ptr-addr g) wbytes one) 0)
            (= (call-leaf ml-pair-ok da bytes (ptr-addr b) wbytes one) 0)) (return -1)))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (call-leaf ml-layer-row d x g b (* r n) n eps)
      (set! r (+ r 1)))
    (return 0)))

;; Softmax row: NaN poisons the row, +Inf winners split probability, and an
;; all -Inf row is uniform. Handle those cases by bits, prior to any Inf-Inf.
(def- ml-softmax-row ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (n i64)) -> i64
  (let ((i i64 0)
        (top f64 (bits->f64 0xfff0000000000000))
        (infs i64 0)
        (nan i64 0)
        (finite i64 0))
    (while (< i n)
      (let* ((v f32 (ptr-load-f32 x (+ o i))) (bits i64 (f32->bits v)) (ab i64 (bit-and bits 0x7fffffff)))
        (cond
          ((> ab 0x7f800000) (set! nan 1))
          ((= bits 0x7f800000) (set! infs (+ infs 1)))
          ((< ab 0x7f800000) (set! finite 1) (set! top (f64-max (f32->f64 v) top)))))
      (set! i (+ i 1)))
    (set! i 0)
    (if (or (= nan 1) (> infs 0) (= finite 0))
      (let ((p f32 (f64->f32 (f64/ 1.0 (i64->f64 (if (> infs 0) infs n))))))
        (while (< i n)
          (ptr-put-f32! d
            (+ o i)
            (cond
              ((= nan 1) (bits->f32 0x7fc00000))
              ((or (= infs 0) (= (f32->bits (ptr-load-f32 x (+ o i))) 0x7f800000))
               p)
              (t 0.0)))
          (set! i (+ i 1)))
        (return 0)))
    (let ((sum f64 0.0))
      (while (< i n)
        (set! sum (f64+ sum (call-leaf ml-exp-neg (f64- (f32->f64 (ptr-load-f32 x (+ o i))) top))))
        (set! i (+ i 1)))
      (set! i 0)
      (while (< i n)
        (let ((p f64 (call-leaf ml-exp-neg (f64- (f32->f64 (ptr-load-f32 x (+ o i))) top))))
          (ptr-put-f32! d (+ o i) (f64->f32 (f64/ p sum))))
        (set! i (+ i 1)))
      (return 0))))

;; Max-shifted row-major softmax. Dst==x is legal, including multiple rows.
(def v128_softmax_f32 ((rows i64) (n i64) (d (ptr f32 mut)) (x (ptr f32))) -> i64
  (if (or (= (call-leaf ml-dim-ok rows) 0) (= (call-leaf ml-dim-ok n) 0) (> (* rows n) 1073741824)) (return -1))
  (let ((bytes i64 (* 4 (* rows n))))
    (if (= (call-leaf ml-pair-ok (ptr-addr d) bytes (ptr-addr x) bytes 1) 0) (return -1)))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (call-leaf ml-softmax-row d x (* r n) n)
      (set! r (+ r 1)))
    (return 0)))
