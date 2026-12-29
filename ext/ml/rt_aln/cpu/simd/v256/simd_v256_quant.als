;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_quant.als -- v256 (AVX2 + FMA3 + F16C) quantized weight dequant and BF16 conversion
;;;
;;; Freestanding Typed Alien-S: no heap, no libc and no environment access. Build with
;;;   build/alien --alien-s --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_quant.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v256_quant.o
;;; Dispatch: every kernel takes its v256 ((cpu-has-avx2-fma) + (attrs avx2-fma)) path when the CPU has AVX2, FMA
;;; and F16C with YMM state saved, and the work is wide enough (at least 2 blocks, or 8 BF16 values). It does not look at
;;; the rounding mode or at FTZ/DAZ, and results do not depend on them: a finite dequant product is exact and never
;;; subnormal, and the BF16 forms use integer operations.
;;; The same entry point runs an exact scalar path for small shapes. The host must call v256_quant_init once before
;;; any kernel, passing off = 1 when ALIEN_NO_AVX2 is set to any non-empty value (1 or yes), else 0 (or 0 on bare metal):
;;; a nonzero off forces the scalar path. The kernel itself never reads the environment. Until then (cpu-has-avx2-fma) is 0.
;;; FP contract: finite-scale dequant is bit-exact and raises no FE_UNDERFLOW or FE_INEXACT; an infinite scale gives
;;; +-Inf on nonzero codes and NaN on zero codes (0 times Inf raises FE_INVALID), and a NaN scale gives NaN. BF16
;;; widening is exact and narrowing is round-to-nearest-even through integer bit manipulation, so conversions raise
;;; no FP flags on finite inputs.
;;;
;;; Layouts: GGML Q4_0 blocks are 18 bytes (f16 scale + 16 packed nibbles: byte i holds weight i in its low nibble and
;;; 16 + i in its high nibble, both biased by 8) and Q8_0 blocks are 34 bytes (f16 scale + 32 signed bytes), 32 values per
;;; block. Dequant writes nblocks * 32 f32. BF16 forms map n u16 to n f32 and n f32 to n u16.
;;;
;;; Contract: every entry point checks every argument first, even when a dimension is 0. It
;;; returns -1 before any write if a dimension is negative or above 2^30, a required pointer
;;; is NULL, or a destination shares a byte with its input.
;;; 0 means success. Empty work returns 0 and writes nothing.
;;; Pointers need no alignment.
;;;
;;; Numerics: for finite scales dequant computes code * scale in f32 on both paths. The product is exact when finite
;;; (at most 19 mantissa bits: 11 from f16 times at most 8 from the integer code), so finite-scale paths agree bit for
;;; bit; an infinite scale gives +-Inf on nonzero codes and NaN on zero codes on both paths (0 times Inf raises
;;; FE_INVALID), and a NaN scale gives NaN. Scales are strided f16 and
;;; widen with the portable scalar form, which is bit-identical to F16C.
;;; To use many threads, give each one a range of blocks of a dequant or a range
;;; of elements of a conversion; kernels share no state except the one-time probe
;;; word set by v256_quant_init.

;; Startup probe. The host calls this once, with a nonzero off when ALIEN_NO_AVX2 holds a non-empty value,
;; then the kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0. Returns the live flag, 1 when
;; AVX2 + FMA3 + F16C is active, else 0.
(def v256_quant_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (if (cpu-has-avx2-fma) 1 0)))

;; ---- Range test and feature query ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts
;; are unsigned. A range that runs past the end of the address space counts as overlapping;
;; an empty range overlaps nothing.
(def v256_dequant_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX2 + FMA3 + F16C paths, else 0.
(def v256_quant_has_avx2_f16c () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- q-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Views a halfword operand as bytes, the element type byte v128 loads accept.
(def- q-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; Writable counterpart of q-as-bytes.
(def- q-as-bytes-mut ((h (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr h) 0)))

;; ---- Block decoding ----

;; f16 scale bits at byte offset off of p, little-endian.
(def- q-scale-bits ((p (ptr u8)) (off i64)) -> i64
  (return (bit-or (load-u8 p off) (shl (load-u8 p (+ off 1)) 8))))

;; Q4_0 code at j in [0, 32) of the block whose bytes start at off (scale at off, data at off + 2).
(def- q4-code ((p (ptr u8)) (off i64) (j i64)) -> i64
  (let* ((ij i64 (if (< j 16) j (- j 16)))
         (byte i64 (load-u8 p (+ (+ off 2) ij)))
         (nib i64 (if (< j 16) (bit-and byte 15) (shr byte 4))))
    (return (- nib 8))))

;; Q8_0 code at j in [0, 32) of the block whose bytes start at off (data at off + 2).
;; Branchless sign extension: b - 256 * floor(b / 128), with no data-dependent branch.
(def- q8-code ((p (ptr u8)) (off i64) (j i64)) -> i64
  (let ((byte i64 (load-u8 p (+ (+ off 2) j))))
    (return (- byte (shl (shr byte 7) 8)))))

;; ---- Dequant ----

;; Scalar Q4_0 dequant of one block: 32 codes times scale at src + off to dst + boff.
(def- q4-deq-scalar-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (let* ((scale f32 (f16-bits->f32 (call-leaf q-scale-bits src off))) (j i64 0))
    (while (< j 32)
      (ptr-put-f32! dst (+ boff j) (f32* (i64->f32 (call-leaf q4-code src off j)) scale))
      (set! j (+ j 1)))
    (return 0)))

;; Vector Q4_0 dequant of one block: codes in place, scale broadcast, AVX2 mul and store.
(def- q4-deq-fast-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (attrs avx2-fma)
  (let* ((scale f32 (f16-bits->f32 (bit-or (load-u8 src off) (shl (load-u8 src (+ off 1)) 8))))
         (j i64 0) (c i64 0))
    (while (< j 32)
      (let ((byte i64 (load-u8 src (+ (+ off 2) (if (< j 16) j (- j 16))))))
        (ptr-put-f32! dst (+ boff j) (i64->f32 (- (if (< j 16) (bit-and byte 15) (shr byte 4)) 8))))
      (set! j (+ j 1)))
    (let ((vs f32x8 (v256-set1-f32 scale)))
      (while (< c 4)
        (v256-storeu-f32 dst (+ boff (* c 8)) (v256-mul-f32 (v256-loadu-f32 dst (+ boff (* c 8))) vs))
        (set! c (+ c 1))))
    (return 0)))

;; Scalar Q4_0 dequant of nblocks blocks.
(def- q4-deq-scalar ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q4-deq-scalar-block dst (* b 32) src (* b 18))
      (set! b (+ b 1)))
    (return 0)))

;; Vector Q4_0 dequant of nblocks blocks.
(def- q4-deq-fast ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (attrs avx2-fma)
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q4-deq-fast-block dst (* b 32) src (* b 18))
      (set! b (+ b 1)))
    (return 0)))

;; dst[0..nblocks * 32) = dequantized Q4_0 of src[0..nblocks * 18). Returns -1 before any write on bad arguments.
(def v256_dequant_q4_0_f32 ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (if (or (= (call-leaf q-dim-ok nblocks) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_dequant_check_overlap (ptr-addr dst) (* (* nblocks 32) 4) (ptr-addr src) (* nblocks 18)) 1)
    (return -1))
  (if (= nblocks 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= nblocks 2))
    (return (call-leaf q4-deq-fast nblocks dst src)))
  (return (call-leaf q4-deq-scalar nblocks dst src)))

;; Scalar Q8_0 dequant of one block: 32 codes times scale at src + off to dst + boff.
(def- q8-deq-scalar-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (let* ((scale f32 (f16-bits->f32 (call-leaf q-scale-bits src off))) (j i64 0))
    (while (< j 32)
      (ptr-put-f32! dst (+ boff j) (f32* (i64->f32 (call-leaf q8-code src off j)) scale))
      (set! j (+ j 1)))
    (return 0)))

;; Vector Q8_0 dequant of one block: codes in place, scale broadcast, AVX2 mul and store.
;; The byte sign extension is branchless, as in q8-code, so no weight byte can mispredict.
(def- q8-deq-fast-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (attrs avx2-fma)
  (let* ((scale f32 (f16-bits->f32 (bit-or (load-u8 src off) (shl (load-u8 src (+ off 1)) 8))))
         (j i64 0) (c i64 0))
    (while (< j 32)
      (let ((byte i64 (load-u8 src (+ (+ off 2) j))))
        (ptr-put-f32! dst (+ boff j) (i64->f32 (- byte (shl (shr byte 7) 8)))))
      (set! j (+ j 1)))
    (let ((vs f32x8 (v256-set1-f32 scale)))
      (while (< c 4)
        (v256-storeu-f32 dst (+ boff (* c 8)) (v256-mul-f32 (v256-loadu-f32 dst (+ boff (* c 8))) vs))
        (set! c (+ c 1))))
    (return 0)))

;; Scalar Q8_0 dequant of nblocks blocks.
(def- q8-deq-scalar ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q8-deq-scalar-block dst (* b 32) src (* b 34))
      (set! b (+ b 1)))
    (return 0)))

;; Vector Q8_0 dequant of nblocks blocks.
(def- q8-deq-fast ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (attrs avx2-fma)
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q8-deq-fast-block dst (* b 32) src (* b 34))
      (set! b (+ b 1)))
    (return 0)))

;; dst[0..nblocks * 32) = dequantized Q8_0 of src[0..nblocks * 34). Returns -1 before any write on bad arguments.
(def v256_dequant_q8_0_f32 ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (if (or (= (call-leaf q-dim-ok nblocks) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_dequant_check_overlap (ptr-addr dst) (* (* nblocks 32) 4) (ptr-addr src) (* nblocks 34)) 1)
    (return -1))
  (if (= nblocks 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= nblocks 2))
    (return (call-leaf q8-deq-fast nblocks dst src)))
  (return (call-leaf q8-deq-scalar nblocks dst src)))

;; ---- BF16 conversions ----

;; BF16 to F32 with 8 conversions per step, then a scalar tail.
(def- q-bf16-wide-fast ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (attrs avx2-fma)
  (let-mv ((srcb (ptr u8)) (u0 i64)) (call-leaf q-as-bytes src)
    (let ((i i64 0))
      (while (<= i (- n 8))
        (v256-storeu-f32 dst i (v256-bf16x8->f32x8 (ptr-load-v128 srcb (* i 2))))
        (set! i (+ i 8)))
      (while (< i n)
        (ptr-put-f32! dst i (bf16-bits->f32 (ptr-load-u16 src i)))
        (set! i (+ i 1)))
      (return 0))))

;; BF16 to F32 with the portable integer scalar form for n elements.
(def- q-bf16-wide-scalar ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (bf16-bits->f32 (ptr-load-u16 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; F32 to BF16 with 8 conversions per step, then a scalar tail.
(def- q-bf16-narrow-fast ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (attrs avx2-fma)
  (let-mv ((dstb (ptr u8 mut)) (u0 i64)) (call-leaf q-as-bytes-mut dst)
    (let ((i i64 0))
      (while (<= i (- n 8))
        (ptr-put-v128! dstb (* i 2) (v256-f32x8->bf16x8 (v256-loadu-f32 src i)))
        (set! i (+ i 8)))
      (while (< i n)
        (ptr-put-u16! dst i (f32->bf16-bits (ptr-load-f32 src i)))
        (set! i (+ i 1)))
      (return 0))))

;; F32 to BF16 with the portable integer scalar form for n elements.
(def- q-bf16-narrow-scalar ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! dst i (f32->bf16-bits (ptr-load-f32 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; dst[0..n) = exact f32 of src[0..n), with n bf16 values in and n f32 values out. Returns -1 on bad arguments.
(def v256_quant_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (= (call-leaf q-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_dequant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 8))
    (return (call-leaf q-bf16-wide-fast n dst src)))
  (return (call-leaf q-bf16-wide-scalar n dst src)))

;; dst[0..n) = round-to-nearest-even bf16 of src[0..n), with n f32 values in and n bf16 values out.
;; Returns -1 on bad arguments.
(def v256_quant_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf q-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_dequant_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 8))
    (return (call-leaf q-bf16-narrow-fast n dst src)))
  (return (call-leaf q-bf16-narrow-scalar n dst src)))
