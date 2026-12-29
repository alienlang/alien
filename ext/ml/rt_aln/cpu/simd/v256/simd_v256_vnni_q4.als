;;; AVX2 + FMA3 GEMM and GEMV for GGML Q4_0 and Q8_0, with a scalar fallback.
;;;
;;; Freestanding x86-64 ELF, --allow-fp-simd. Initialize once per loaded object, before sharing it between threads:
;;; pass off=1 for any non-empty ALIEN_NO_AVX2, or 0 otherwise. The object cannot read the environment. Native dispatch
;;; requires AVX2 + FMA + F16C and OS-enabled YMM state. Without initialization the object starts in scalar mode.
;;;
;;; Each weight row has ceil(k/32) blocks. Each starts with a little-endian scale (binary16 or binary32), then 16 bytes
;;; for Q4_0 (low nibble at depth i, high nibble at 16+i, both biased by 8) or 32 signed bytes for Q8_0. GEMM activations
;;; are Q8_0; bits 0 and 1 of wide select binary32 for W and A, respectively. GEMV uses only bit 0, with dense f32 x/y.
;;; GEMM writes row-major C with ldc in elements. Blocks are present in full; values past k are ignored. No alignment.
;;;
;;; All buffers must be nonnull with nonnegative byte lengths and nonwrapping unsigned ends. The declared ranges of
;;; C/y and ws must be disjoint from each other and both inputs; input ranges may alias. Dimensions and ldc are at most
;;; 2^30. Bad arguments return -1 before any write, even for an empty product. k=0 writes zeros; m=0 or n=0 writes nothing.
;;; Workspace needs v256_vnni_ws_bytes() bytes per running call; it need not be initialized.
;;;
;;; Numerics assume round-to-nearest-even (RNE) with FTZ/DAZ off. GEMM uses an exact integer dot, then (dot * sa) * sw
;;; in f64 followed by an f64 sum in block order and a single f32 cast. No reassociation or fusion with the sum: both
;;; paths agree bitwise for non-NaNs. A zero dot skips both scales, including nonfinite scales. GEMV uses an ordered f64
;;; dot for tails, nonfinite scales, or if any x is outside the safe f32 exponent window. Otherwise each full block has
;;; four f32 FMAs per lane and a three-stage reduction, then f64 scaling and summation in block order. With these bounds
;;; f32 intermediate sums cannot overflow or underflow. Finite approximations near either output limit are recomputed
;;; in f64 before narrowing. The absolute error is at most 2^-20 times sum |x*w*scale| for finite normal results (plus
;;; half a binary32 subnormal step for gradual underflow); cancellation need not give small relative error. Nonfinite x
;;; is evaluated as given, including 0*Inf. Unused scales do not raise exceptions. Consumed sNaNs and invalid operations
;;; can trap; genuine output overflow can trap at the final cast. Inexact flags can differ.

;; Workspace for expanding one Q4_0 block. No alignment padding is needed.
(def v256_vnni_ws_bytes () -> i64
  (return 32))

;; Sets the compiler's per-object dispatch word. Call before concurrent use, not during it.
(def v256_vnni_q4_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Reports the selected ISA, independent of any individual shape's scalar tail.
(def v256_vnni_q4_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Mirror the v512 entry point for querying dispatch.
(def v256_vnni_active () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; A valid half-open range has a representable end, even when the other ranges are empty.
(def- range_ok ((p i64) (n i64)) -> i64
  (return (if (or (< n 0) (u< (+ p n) p)) 0 1)))

;; Tests overlap after both ends have been checked for wraparound.
(def- overlaps ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (return (if (and (!= pn 0) (!= qn 0) (u< p (+ q qn)) (u< q (+ p pn))) 1 0)))

;; Checks full declared byte ranges without dereferencing any pointer.
(def v256_vnni_q4_check_overlap ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64)
                                (ws (ptr u8)) (sl i64)) -> i64
  (let ((pa i64 (ptr-addr a)) (pw i64 (ptr-addr w)) (pc i64 (ptr-addr c)) (ps i64 (ptr-addr ws)))
    (if (or (= (call-leaf range_ok pa al) 0) (= (call-leaf range_ok pw wl) 0)
            (= (call-leaf range_ok pc cl) 0) (= (call-leaf range_ok ps sl) 0))
      (return -1))
    (return (if (or (= (call-leaf overlaps pc cl pa al) 1) (= (call-leaf overlaps pc cl pw wl) 1)
                    (= (call-leaf overlaps pc cl ps sl) 1) (= (call-leaf overlaps ps sl pa al) 1)
                    (= (call-leaf overlaps ps sl pw wl) 1)) -1 0))))

;; Mirror the v512 range-only API.
(def v256_vnni_check_overlap ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64)
                             (ws (ptr u8)) (sl i64)) -> i64
  (return (call-leaf v256_vnni_q4_check_overlap a al w wl c cl ws sl)))

;; Validate declared spans before calculating any shape-dependent byte count.
(def- buffers_ok ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64) (ws (ptr u8)) (sl i64)) -> i64
  (if (or (ptr-null? a) (ptr-null? w) (ptr-null? c) (ptr-null? ws) (< sl 32)) (return 0))
  (return (if (= (call-leaf v256_vnni_q4_check_overlap a al w wl c cl ws sl) 0) 1 0)))

;; Count whole and partial depth blocks after bounding k.
(def- block_count ((k i64)) -> i64
  (return (shr (+ k 31) 5)))

;; One weight block's footprint, including its scale.
(def- block_bytes ((q4 i64) (wide i64)) -> i64
  (return (+ (if (= q4 1) 18 34) (* wide 2))))

;; Reinterpret addresses as typed views; each index counts elements of that view.
(def- scale_views ((p i64)) -> (values (ptr u16) (ptr u32))
  (return (values p p)))
(def- words_at ((p i64)) -> (values (ptr u64 mut) i64)
  (return (values p 0)))
(def- floats_at ((p i64)) -> (values (ptr f32 mut) (ptr u32))
  (return (values p p)))

;; Read a scale without arithmetic on its FP representation.
(def- scale_bits ((p (ptr u8)) (o i64) (wide i64)) -> i64
  (let-mv ((hptr (ptr u16)) (fptr (ptr u32))) (call-leaf scale_views (+ (ptr-addr p) o))
    (if (= wide 1) (return (load-u32 fptr 0)))
    (let ((h i64 (load-u16 hptr 0)))
      ;; Preserve the signaling bit when lifting a nonfinite half; the ordinary half converter quiets NaNs.
      (if (= (bit-and h 0x7c00) 0x7c00)
        (return (bit-or (shl (bit-and h 0x8000) 16) (bit-or 0x7f800000 (shl (bit-and h 1023) 13)))))
      (return (f32->bits (f16-bits->f32 h))))))

;; Decode one depth; q4 bytes are split into low and high halves, not interleaved.
(def- weight_at ((p (ptr u8)) (o i64) (i i64) (q4 i64)) -> i64
  (if (= q4 1)
    (return (- (bit-and (shr (load-u8 p (+ o (bit-and i 15))) (if (< i 16) 0 4)) 15) 8)))
  (return (- (bit-xor (load-u8 p (+ o i)) 128) 128)))

;; Scalar integer dot of exactly n live depths, including a short or partial block.
(def- dot_int_scalar ((a (ptr u8)) (ao i64) (w (ptr u8)) (wo i64) (n i64) (q4 i64)) -> i64
  (let ((i i64 0) (dot i64 0))
    (while (< i n)
      (set! dot (+ dot (* (- (bit-xor (load-u8 a (+ ao i)) 128) 128) (call-leaf weight_at w wo i q4))))
      (set! i (+ i 1)))
    (return dot)))

;; Exact Q8_0 dot from signed bytes. Split a into unsigned low 7 bits minus its unsigned top bit.
;; Both pairwise sums fit i16 (the most negative is 2*128*(-128)), so VPMADDUBSW never saturates.
(def- dot_q8_wide ((a (ptr u8)) (ao i64) (w (ptr u8)) (wo i64)) -> i64
  (attrs avx2-fma)
  (let* ((x i32x8 (v256-loadu-i256 a ao)) (y i32x8 (v256-loadu-i256 w wo))
         (lo i32x8 (v256-and-i256 x (v256-set1-i32 0x7f7f7f7f))) (hi i32x8 (v256-xor-i256 x lo))
         (ones i32x8 (v256-set1-i32 0x00010001))
         (p i32x8 (v256-madd-i16->i32 (v256-maddubs-u8xi8->i16 lo y) ones))
         (q i32x8 (v256-madd-i16->i32 (v256-maddubs-u8xi8->i16 hi y) ones)))
    (return (v256-hsum-i32 (v256-sub-i32 p q)))))

;; Exact Q4_0 dot. Expand both nibbles in depth order, then subtract the unsigned nibble bias per pair.
(def- dot_q4_wide ((a (ptr u8)) (ao i64) (w (ptr u8)) (wo i64) (ws (ptr u8 mut))) -> i64
  (attrs avx2-fma)
  (let-mv ((src (ptr u64 mut)) (_src i64)) (call-leaf words_at (+ (ptr-addr w) wo))
    (let-mv ((dst (ptr u64 mut)) (_dst i64)) (call-leaf words_at (ptr-addr ws))
      (let ((p i64 (load-u64 src 0)) (q i64 (load-u64 src 1)) (mask i64 0x0f0f0f0f0f0f0f0f))
        (put-u64! dst 0 (bit-and p mask))
        (put-u64! dst 1 (bit-and q mask))
        (put-u64! dst 2 (bit-and (shr p 4) mask))
        (put-u64! dst 3 (bit-and (shr q 4) mask)))))
  (let* ((x i32x8 (v256-loadu-i256 a ao)) (y i32x8 (v256-loadu-i256 ws 0))
         (ones i32x8 (v256-set1-i32 0x00010001))
         (p i32x8 (v256-madd-i16->i32 (v256-maddubs-u8xi8->i16 y x) ones))
         (q i32x8 (v256-madd-i16->i32 (v256-maddubs-u8xi8->i16 (v256-set1-i32 0x08080808) x) ones)))
    (return (v256-hsum-i32 (v256-sub-i32 p q)))))

;; GEMM dispatches only full blocks; the native leaf clears YMM state before returning to scalar code.
(def- dot_int ((a (ptr u8)) (ao i64) (w (ptr u8)) (wo i64) (n i64) (q4 i64) (ws (ptr u8 mut))) -> i64
  (if (and (= n 32) (cpu-has-avx2-fma))
    (if (= q4 1) (return (call-leaf dot_q4_wide a ao w wo ws)) (return (call-leaf dot_q8_wide a ao w wo))))
  (return (call-leaf dot_int_scalar a ao w wo n q4)))

;; Accumulate one GEMM cell in block order. Never convert a scale of an unused block.
(def- gemm_cell ((a (ptr u8)) (ao i64) (w (ptr u8)) (wo i64) (k i64) (q4 i64) (wide i64) (ws (ptr u8 mut))) -> f64
  (let* ((aw i64 (shr wide 1)) (ww i64 (bit-and wide 1)) (as i64 (+ 2 (* aw 2))) (wsb i64 (+ 2 (* ww 2)))
         (ab i64 (+ as 32)) (wb i64 (+ wsb (if (= q4 1) 16 32)))
         (i i64 0) (ai i64 ao) (wi i64 wo) (sum f64 0.0))
    (while (< i k)
      (let* ((left i64 (- k i)) (n i64 (if (< left 32) left 32))
             (d i64 (call-leaf dot_int a (+ ai as) w (+ wi wsb) n q4 ws)))
        (if (!= d 0)
          (let ((sa f64 (f32->f64 (bits->f32 (call-leaf scale_bits a ai aw))))
                (sw f64 (f32->f64 (bits->f32 (call-leaf scale_bits w wi ww)))))
            (set! sum (f64+ sum (f64* (f64* (i64->f64 d) sa) sw))))))
      (set! ai (+ ai ab)) (set! wi (+ wi wb)) (set! i (+ i 32)))
    (return sum)))

;; A safe window for f32 dot steps: |x| is zero or in [2^-100, 2^113). Even 32 products of -128 fit; sums are
;; integer multiples of 2^-123. Check x once, by bits, without consuming any FP exceptions.
(def- safe_x ((x (ptr u32)) (k i64)) -> i64
  (let ((i i64 0))
    (while (< i k)
      (let ((mag i64 (bit-and (load-u32 x i) 0x7fffffff)))
        (if (and (!= mag 0) (or (< mag 0x0d800000) (>= mag 0x78000000))) (return 0)))
      (set! i (+ i 1))))
  (return 1))

;; Scalar depth dot uses f64 throughout, including for exceptional inputs and the last partial block.
(def- dot_vec_scalar ((x (ptr f32)) (xo i64) (w (ptr u8)) (wo i64) (n i64) (q4 i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x (+ xo i)))) (weight i64 (call-leaf weight_at w wo i q4)))
        (set! sum (f64+ sum (f64* v (i64->f64 weight)))))
      (set! i (+ i 1)))
    (return sum)))

;; Stage 32 exact binary16s encoding 1024+unsigned byte before entering the YMM region. Then F16C can expand them
;; exactly. Splat the bias as integer bits and cast: this backend copies register bits with VMOVQ/VBROADCASTSS,
;; not a scalar FP load or instruction that can signal. Keep legacy SSE out of the subsequent YMM region.
(def- dot_vec_wide ((x (ptr f32)) (xo i64) (w (ptr u64)) (q4 i64)) -> f32
  (attrs avx2-fma)
  (local-buf packed 64)
  (let ((i i64 0) (exp v128 (v128-splat-u8 0x64)))
    (while (< i 4)
      (let* ((o i64 (if (= q4 1) (bit-and i 1) i)) (v i64 (load-u64 w o))
             (u i64 (if (= q4 1) (bit-and (shr v (if (< i 2) 0 4)) 0x0f0f0f0f0f0f0f0f)
                                 (bit-xor v 0x8080808080808080))))
        (put-v128! packed (* i 16) (v128-unpacklo-u8 (v128-splat-i64 u) exp)))
      (set! i (+ i 1))))
  (let ((i i64 0) (sum f32x8 (v256-setzero-f32))
        (bias f32x8 (v256-cast-i256->f32 (v256-set1-i32 (if (= q4 1) 0x44810000 0x44900000)))))
    (while (< i 2)
      (let* ((h i32x8 (v256-loadu-i256 packed (* i 32))) (o i64 (+ xo (* i 16)))
             (lo f32x8 (v256-sub-f32 (v256-cvtph-f32 (v256-extracti128-i256 h 0)) bias))
             (hi f32x8 (v256-sub-f32 (v256-cvtph-f32 (v256-extracti128-i256 h 1)) bias)))
        (set! sum (v256-fmadd-f32 lo (v256-loadu-f32 x o) sum))
        (set! sum (v256-fmadd-f32 hi (v256-loadu-f32 x (+ o 8)) sum)))
      (set! i (+ i 1)))
    (return (v256-hsum-f32 sum))))

;; Only use a rounded block dot under a finite scale; exact zero matters for Inf and NaN scales.
(def- dot_vec ((x (ptr f32)) (xo i64) (w (ptr u8)) (wo i64) (n i64) (q4 i64) (use_wide i64) (bits i64)) -> f64
  (if (and (= use_wide 1) (= n 32) (!= (bit-and bits 0x7f800000) 0x7f800000) (cpu-has-avx2-fma))
    (let-mv ((p (ptr u64 mut)) (_p i64)) (call-leaf words_at (+ (ptr-addr w) wo))
      (return (f32->f64 (call-leaf dot_vec_wide x xo p q4)))))
  (return (call-leaf dot_vec_scalar x xo w wo n q4)))

;; Accumulate a row in f64 and ignore the scale of any zero dot.
(def- gemv_cell ((x (ptr f32)) (w (ptr u8)) (wo i64) (k i64) (q4 i64) (wide i64) (use_wide i64)) -> f64
  (let* ((sb i64 (+ 2 (* wide 2))) (wb i64 (+ sb (if (= q4 1) 16 32)))
         (i i64 0) (wi i64 wo) (sum f64 0.0))
    (while (< i k)
      (let* ((left i64 (- k i)) (n i64 (if (< left 32) left 32))
             (bits i64 (call-leaf scale_bits w wi wide))
             (d f64 (call-leaf dot_vec x i w (+ wi sb) n q4 use_wide bits)))
        (if (= (f64-ne d 0.0) 1)
          (set! sum (f64+ sum (f64* d (f32->f64 (bits->f32 bits)))))))
      (set! wi (+ wi wb)) (set! i (+ i 32)))
    (return sum)))

;; At either end of the f32 range, retry a finite approximation before (not after) narrowing. In particular,
;; cancellation error in a native dot cannot cause a spurious FE_OVERFLOW on the cast of a finite scalar result.
(def- gemv_result ((x (ptr f32)) (w (ptr u8)) (wo i64) (k i64) (q4 i64) (wide i64) (use_wide i64)) -> f32
  (let* ((sum f64 (call-leaf gemv_cell x w wo k q4 wide use_wide))
         (mag i64 (bit-and (f64->bits sum) 0x7fffffffffffffff)))
    ;; 2^-80, 2^127, and infinity respectively, as f64 bits.
    (if (and (= use_wide 1) (or (< mag 0x3af0000000000000)
                               (and (>= mag 0x47e0000000000000) (< mag 0x7ff0000000000000))))
      (set! sum (call-leaf gemv_cell x w wo k q4 wide 0)))
    (return (f64->f32 sum))))

;; Validate all lengths and dimensions up front. k=0 executes neither a load from input nor any SIMD dispatch.
(def- run_gemm ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64)
                (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> k 1073741824) (u> ldc 1073741824) (u> wide 3) (< ldc n)
          (= (call-leaf buffers_ok a al w wl c cl ws sl) 0))
    (return -1))
  ;; Each input row is at most 36 * 2^25 bytes, and C is at most 4 * 2^60 bytes.
  (let* ((nb i64 (call-leaf block_count k)) (ar i64 (* nb (call-leaf block_bytes 0 (shr wide 1))))
         (wr i64 (* nb (call-leaf block_bytes q4 (bit-and wide 1))))
         (cn i64 (if (or (= m 0) (= n 0)) 0 (* 4 (+ (* (- m 1) ldc) n)))) (i i64 0))
    (if (or (> (* m ar) al) (> (* n wr) wl) (> cn cl)) (return -1))
    (if (= cn 0) (return 0))
    (let-mv ((out (ptr f32 mut)) (_bits (ptr u32))) (call-leaf floats_at (ptr-addr c))
      (while (< i m)
        (let ((j i64 0))
          (while (< j n)
            (put-f32! out (+ (* i ldc) j) (if (= k 0) 0.0 (f64->f32 (call-leaf gemm_cell a (* i ar) w (* j wr) k q4 wide ws))))
            (set! j (+ j 1))))
        (set! i (+ i 1)))))
  (return 0))

;; Validate and run GEMV, routing short depths straight to the scalar block dot.
(def- run_gemv ((n i64) (k i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64) (x (ptr u8)) (xl i64)
                (y (ptr u8 mut)) (yl i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (u> n 1073741824) (u> k 1073741824) (u> wide 1) (= (call-leaf buffers_ok x xl w wl y yl ws sl) 0))
    (return -1))
  (let ((wr i64 (* (call-leaf block_count k) (call-leaf block_bytes q4 wide))) (j i64 0) (use_wide i64 0))
    (if (or (> (* k 4) xl) (> (* n wr) wl) (> (* n 4) yl)) (return -1))
    (if (= n 0) (return 0))
    (let-mv ((xf (ptr f32 mut)) (xb (ptr u32))) (call-leaf floats_at (ptr-addr x))
      (let-mv ((out (ptr f32 mut)) (_bits (ptr u32))) (call-leaf floats_at (ptr-addr y))
        (if (and (>= k 32) (cpu-has-avx2-fma)) (set! use_wide (call-leaf safe_x xb k)))
        (while (< j n)
          (put-f32! out j (if (= k 0) 0.0 (call-leaf gemv_result xf w (* j wr) k q4 wide use_wide)))
          (set! j (+ j 1))))))
  (return 0))

;; C[m,n] = A[m,k] * W[n,k]^T, with Q8_0 activations and Q4_0 weights.
(def v256_q4_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                        (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemm m n k a al w wl 1 wide c cl ldc ws sl)))

;; C[m,n] = A[m,k] * W[n,k]^T, with Q8_0 activations and Q8_0 weights.
(def v256_q8_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                        (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemm m n k a al w wl 0 wide c cl ldc ws sl)))

;; y[n] = W[n,k] * x[k], with Q4_0 weights and f32 x.
(def v256_q4_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64)
                        (y (ptr u8 mut)) (yl i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 1 wide x xl y yl ws sl)))

;; y[n] = W[n,k] * x[k], with Q8_0 weights and f32 x.
(def v256_q8_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64)
                        (y (ptr u8 mut)) (yl i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 0 wide x xl y yl ws sl)))
