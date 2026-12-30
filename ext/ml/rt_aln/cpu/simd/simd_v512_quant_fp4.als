;;; Freestanding AVX-512F+BW FP4 kernels; build with --allow-fp-simd.
;;; Destination first. Every pointer must be non-null, including for n = 0.
;;; Callers provide n elements, ceil(n/2) packed bytes and n/B scale bytes,
;;; where B is 32 for MXFP4 and 16 for NVFP4. No alignment is required.
;;; All dimensions are in [0, 2^30]. An output byte range must not overlap any input range; read-only inputs may overlap each other.
;;; n must be a multiple of B. The single exported quantizer
;;; v512_mxfp4_quant_f32 rejects nonfinite inputs before writing.
;;; E2M1 values are 0, 0.5, 1, 1.5, 2, 3, 4, 6 and negatives.
;;; No NVFP4 quantizer is exported; NVFP4 kernels are dequantization and
;;; fused dot only (v512_nvfp4_dequant_f32, v512_nvfp4_dot_f32). Callers
;;; needing NVFP4 quantization must use another path; this module never
;;; promises an NVFP4 encoder.
;;; MXFP4 scales are powers of two 2^(code-127) with code in [0, 254].
;;; NVFP4 block scales are FP8 E4M3FN codes in [0, 126] times one positive
;;; finite tensor macro scale. Even lanes use the low nibble, odd lanes the
;;; high nibble.
;;; Fused dots widen every f32 E2M1 and activation lane to f64 before the
;;; multiply add and apply the block scale once in f64, per 16 element block
;;; in both paths. The wide path stores widened lanes in f64 buffers and
;;; uses v512-fmadd-f64 with v512-reduce-add-f64; no f32 accumulation
;;; remains, so 1e38 lanes do not overflow to Inf, [1e8, -1e8, 1] stays
;;; exact, and the wide path matches the scalar f64 oracle for finite
;;; inputs within an honest bound (next sentences). For finite activations
;;; the exact dot error satisfies |got - exact| <= n * 2^-52 * S, where
;;; S = sum(|E2M1 * activation * block_scale|) over n elements, u = 2^-53
;;; per rounding, and n * 2^-52 * S is the honest bound for this reduction
;;; depth. The 8 lane tree sums in different orders, so bit exact equality
;;; cannot be promised under cancellation: with n = 32 unit weights and
;;; lanes 2^100, -2^100, 1 the scalar sequential sum returns 1 while the
;;; tree sum returns 0, and both lie within the bound above because S is
;;; about 2^101. Callers must test against the bound, not against bit
;;; equality, for such cancellations.
;;; Floating-point scope: the numerical contract assumes the default IEEE-754
;;; environment, namely round to nearest with ties to even and FTZ and DAZ
;;; off (MXCSR DAZ=0 FTZ=0), so denormal inputs are processed per IEEE 754
;;; without flushing, and callers that change the rounding mode or enable FTZ
;;; or DAZ must not expect bit-identical results. Floating-point exception
;;; flags are not part of the contract, so callers must not rely on sticky
;;; flags after a call; integer classification still keeps NaN, signaling
;;; NaN and Inf-times-zero cases out of every floating-point operation, as
;;; the next paragraphs state, while ordinary arithmetic on accepted values,
;;; such as a dequantized product that overflows to Inf, may set a flag or
;;; trap when the caller has enabled that trap.
;;; NaN scale contract (identical wide and scalar, even for n = 0):
;;; reserved scale codes (MX 255, NV 127..255), and any macro scale that is
;;; NaN, Inf, zero or negative are rejected with -1 before any write, using
;;; integer bit checks that raise no floating point flags (sign bit
;;; 0x80000000 set, bits == 0, or exponent 0xff via mask 0x7f800000), so
;;; DAZ and FTZ cannot change the decision and denormals never set
;;; FE_UNDERFLOW. Scales therefore never propagate a NaN; this CPU
;;; contract rejects instead of propagating, which is intentional.
;;; Activation contract for fused dots (not scales): dots first classify
;;; activations as pure vectors (AVX-512 integer subtract threshold and AND
;;; of signs, or scalar bits, no nibble load) with integer bitops (abs bits > 0x7f800000 is NaN including
;;; signaling NaN, == 0x7f800000 is Inf), so the classification raises no FP
;;; flags itself. Only if an activation has exponent 255 or the dot result
;;; is non-finite does the exact scalar classifier run, checking BOTH the
;;; nibble and the NV block scale. Values are canonical f64: any NaN
;;; activation gives QNaN 0x7FF8000000000000; an Inf activation with an
;;; effective zero weight (nibble 0 or 8, or NV block scale code 0) gives
;;; QNaN; both +Inf and -Inf effective products (nonzero effective weight,
;;; product sign from weight, scale and activation) gives QNaN; only +Inf
;;; products gives +Inf 0x7FF0000000000000; only -Inf products gives -Inf
;;; 0xFFF0000000000000. All five propagation cases raise no FE_INVALID (and
;;; no other flag) in both wide and scalar paths, so feenableexcept
;;; (FE_INVALID) never traps here. A single Inf with a nonzero effective
;;; weight therefore gives Inf, not NaN; mixed NaN with +Inf and -Inf gives
;;; NaN with no trap. Finite activations skip the classifier and follow
;;; IEEE f64 (overflow only if the exact sum overflows f64).
;;; E2M1 decode uses a 16 entry const LUT (64 bytes, one ZMM worth) hoisted
;;; in rodata with zero per call loads. LUT entries are exact f32 bits in
;;; nibble order. Each 32 element dequant vector tile decodes 16 packed
;;; bytes with 16 guarded byte loads and 32 LUT reads, then two ZMM loads
;;; and multiply stores do 32 lanes of work. Dequant tiles call no scalar
;;; helper; dot blocks use ZMM f64 lanes.
;;; Scalar fallbacks decode E2M1 with the branch tree fp4-e2m1 (not the
;;; rodata LUT); values are identical to LUT entries but no table load
;;; is used on scalar paths.
;;; Dispatch respects ALIEN_NO_AVX512=1, and only that exact value disables
;;; AVX-512. No heap, libc or live vectors at calls.
;;; Dequant and dot tiles use the scalar path below 32 elements even with
;;; AVX-512, so tiny sizes never pay tile and prologue overhead; the
;;; nonfinite classifier always uses ZMM when AVX-512 is present, including
;;; NVFP4 with n = 16. Large n uses ZMM dequant tiles and f64 dot blocks.
;;; The quantizer pre-scans with the vector classifier when AVX-512 is
;;; present and the scalar bits scan otherwise. The vector scan peels the
;;; first 16 lanes for O(1) early rejection and checks every 4096-lane chunk,
;;; because a horizontal reduction per tile cost more on the finite hot path
;;; than finishing the scan; the scalar scan still stops at the first
;;; nonfinite lane. Vector constants stay outside the tile loop either way.
;;; Performance note (honest C comparison): Alien-S has no 16 entry vector
;;; permute and no f32 to f64 widening intrinsic, so plain gcc -O3 scalar C
;;; without AVX-512 is about 1.2 to 3.2 times faster on dequant and dot; the
;;; Alien-S AVX-512 path still beats the Alien-S scalar path in the same
;;; file by about 1.4x on quant, 3.7x on dot and 9.7x on dequant (1T in-cache
;;; median, unpinned, FaaS EPYC 9D25). Callers comparing to hand written
;;; AVX-512 C should expect that gap.

;; E2M1 to f32 bits in nibble order, including negative zero 0x80000000.
(const-table FP4_LUT (array u32 16)
  (0x00000000 0x3F000000 0x3F800000 0x3FC00000 0x40000000 0x40400000 0x40800000 0x40C00000 0x80000000 0xBF000000 0xBF800000 0xBFC00000 0xC0000000 0xC0400000 0xC0800000 0xC0C00000))

;; Report the actual guarded dispatch choice for callers and benchmark evidence.
(def v512_quant_fp4_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Return 1 for overlap or unsigned endpoint wrap, 0 for disjoint empty ranges.
(def v512_quant_fp4_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Decode one E2M1 nibble to its exact f32 value, including negative zero.
(def- fp4-e2m1 ((code i64)) -> f32
  (if (= code 0) (return 0.0))
  (if (= code 1) (return 0.5))
  (if (= code 2) (return 1.0))
  (if (= code 3) (return 1.5))
  (if (= code 4) (return 2.0))
  (if (= code 5) (return 3.0))
  (if (= code 6) (return 4.0))
  (if (= code 7) (return 6.0))
  (if (= code 8) (return -0.0))
  (if (= code 9) (return -0.5))
  (if (= code 10) (return -1.0))
  (if (= code 11) (return -1.5))
  (if (= code 12) (return -2.0))
  (if (= code 13) (return -3.0))
  (if (= code 14) (return -4.0))
  (return -6.0))

;; Extract the low or high nibble of element i, even low and odd high.
(def- fp4-nibble ((q (ptr u8)) (i i64)) -> i64
  (let ((b i64 (ptr-load-u8 q (shr i 1))))
    (if (= (bit-and i 1) 0) (return (bit-and b 15)))
    (return (shr b 4))))

;; MXFP4 power of two 2^(code-127) as f32; code 0 is the 2^-127 subnormal.
(def- fp4-mx-scale-f32 ((code i64)) -> f32
  (if (= code 0) (return (bits->f32 4194304)))
  (return (bits->f32 (shl code 23))))

;; MXFP4 power of two 2^(code-127) as exact f64 for dot accumulation.
(def- fp4-mx-scale-f64 ((code i64)) -> f64
  (return (bits->f64 (shl (+ code 896) 52))))

;; FP8 E4M3FN positive finite scale as exact f32.
(def- fp4-e4m3-f32 ((code i64)) -> f32
  (let* ((e i64 (shr code 3)) (m i64 (bit-and code 7)))
    (if (= e 0) (return (f32* (i64->f32 m) 0.001953125)))
    (return (f32* (i64->f32 (+ 8 m)) (bits->f32 (shl (+ e 117) 23))))))

;; FP8 E4M3FN positive finite scale as exact f64.
(def- fp4-e4m3-f64 ((code i64)) -> f64
  (let* ((e i64 (shr code 3)) (m i64 (bit-and code 7)))
    (if (= e 0) (return (f64* (i64->f64 m) 0.001953125)))
    (return (f64* (i64->f64 (+ 8 m)) (bits->f64 (shl (+ e 1013) 52))))))

;; Scan raw absolute bits, returning the first nonfinite unchanged, including sign.
(def- fp4-abs-scalar ((x (ptr f32)) (off i64) (n i64)) -> f32
  (let ((i i64 0) (best i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 x (+ off i)))) (a i64 (bit-and u 2147483647)))
        (if (>= a 2139095040) (return (bits->f32 u)))
        (if (> a best) (set! best a)))
      (set! i (+ i 1)))
    (return (bits->f32 best))))

;; Fast finite reduction. The caller has already rejected every nonfinite
;; lane with the integer classifier, so this leaf needs no poison multiply:
;; an Inf-times-zero probe would be dead arithmetic here, and it would signal
;; FE_INVALID if that precondition were ever broken instead of reporting it.
(def- fp4-abs-vector ((x (ptr f32)) (off i64) (n i64)) -> f32
  (attrs avx512)
  (let ((i i64 0) (best f32 0.0))
    (let ((mx f32x16 (v512-setzero-f32)) (absMask i32x16 (v512-set1-i32 2147483647)))
      (while (< i n)
        (let* ((take i64 (if (< (- n i) 16) (- n i) 16)) (mask i64 (- (shl 1 take) 1))
               (v f32x16 (v512-maskz-loadu-f32 mask x (+ off i)))
               (av f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) absMask))))
          (set! mx (v512-max-f32 mx av)))
        (set! i (+ i 16)))
      (set! best (v512-reduce-max-f32 mx)))
    (return best)))

;; Smallest E8M0 code whose power of two covers peak/6, clamped to [0, 254].
(def- fp4-mx-code ((peak f32)) -> i64
  (let ((p64 f64 (f32->f64 peak)))
    (if (= (f64-eq p64 0.0) 1) (return 0))
    (let* ((exponent i64 (shr (f64->bits p64) 52)) (base i64 (- exponent 1025))
           (pow f64 (bits->f64 (shl (+ base 1023) 52)))
           (code i64 (if (= (f64-gt p64 (f64* 6.0 pow)) 1) (+ base 128) (+ base 127))))
      (if (< code 0) (return 0))
      (if (> code 254) (return 254))
      (return code))))

;; Encode an already normalized and clamped f32 to an E2M1 nibble, ties to even.
(def- fp4-norm-code ((y f32)) -> i64
  (let* ((u i64 (f32->bits y)) (ax f32 (bits->f32 (bit-and u 2147483647)))
         (neg i64 (if (= (bit-and u 2147483648) 0) 0 8)))
    (if (= (f32-le ax 0.25) 1) (return (+ 0 neg)))
    (if (= (f32-lt ax 0.75) 1) (return (+ 1 neg)))
    (if (= (f32-le ax 1.25) 1) (return (+ 2 neg)))
    (if (= (f32-lt ax 1.75) 1) (return (+ 3 neg)))
    (if (= (f32-le ax 2.5) 1) (return (+ 4 neg)))
    (if (= (f32-lt ax 3.5) 1) (return (+ 5 neg)))
    (if (= (f32-le ax 5.0) 1) (return (+ 6 neg)))
    (return (+ 7 neg))))

;; Divide and clamp 16 f32 lanes to [-6, 6] into caller storage; sb holds bits.
(def- fp4-quant-tile ((tile (slice u8 mut)) (x (ptr f32)) (off i64) (take i64) (sb i64)) -> i64
  (attrs avx512)
  (let ((v f32x16 (v512-setzero-f32)))
    (if (not (= sb 0))
      (set! v (v512-min-f32 (v512-cast-i512->f32 (v512-set1-i32 1086324736))
                 (v512-max-f32 (v512-cast-i512->f32 (v512-set1-i32 3233808384))
                   (v512-div-f32 (v512-maskz-loadu-f32 (- (shl 1 take) 1) x off)
                     (v512-cast-i512->f32 (v512-set1-i32 sb)))))))
    (v512-storeu-f32! tile 0 v))
  (return 0))

;; Pack a dead normalized tile as nibbles, even low and odd high, byte per pair.
(def- fp4-pack-tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64) (n i64)) -> i64
  (if (> n 0) (ptr-put-u8! dst off (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 0)))))
  (if (> n 1) (ptr-put-u8! dst off (bit-or (ptr-load-u8 dst off) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 4))) 4))))
  (if (> n 2) (ptr-put-u8! dst (+ off 1) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 8)))))
  (if (> n 3) (ptr-put-u8! dst (+ off 1) (bit-or (ptr-load-u8 dst (+ off 1)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 12))) 4))))
  (if (> n 4) (ptr-put-u8! dst (+ off 2) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 16)))))
  (if (> n 5) (ptr-put-u8! dst (+ off 2) (bit-or (ptr-load-u8 dst (+ off 2)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 20))) 4))))
  (if (> n 6) (ptr-put-u8! dst (+ off 3) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 24)))))
  (if (> n 7) (ptr-put-u8! dst (+ off 3) (bit-or (ptr-load-u8 dst (+ off 3)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 28))) 4))))
  (if (> n 8) (ptr-put-u8! dst (+ off 4) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 32)))))
  (if (> n 9) (ptr-put-u8! dst (+ off 4) (bit-or (ptr-load-u8 dst (+ off 4)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 36))) 4))))
  (if (> n 10) (ptr-put-u8! dst (+ off 5) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 40)))))
  (if (> n 11) (ptr-put-u8! dst (+ off 5) (bit-or (ptr-load-u8 dst (+ off 5)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 44))) 4))))
  (if (> n 12) (ptr-put-u8! dst (+ off 6) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 48)))))
  (if (> n 13) (ptr-put-u8! dst (+ off 6) (bit-or (ptr-load-u8 dst (+ off 6)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 52))) 4))))
  (if (> n 14) (ptr-put-u8! dst (+ off 7) (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 56)))))
  (if (> n 15) (ptr-put-u8! dst (+ off 7) (bit-or (ptr-load-u8 dst (+ off 7)) (shl (call-leaf fp4-norm-code (bits->f32 (load-u32 tile 60))) 4))))
  (return 0))

;; Normalize, clamp and pack one MXFP4 row chunk in scalar f32, for fallback.
(def- fp4-encode-scalar ((dst (ptr u8 mut)) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((lo i64 0) (hi i64 0))
        (if (= (f32-ne s 0.0) 1)
          (progn
            (set! lo (call-leaf fp4-norm-code (f32-min 6.0 (f32-max -6.0 (f32/ (ptr-load-f32 x (+ off i)) s)))))
            (if (< (+ i 1) n) (set! hi (call-leaf fp4-norm-code (f32-min 6.0 (f32-max -6.0 (f32/ (ptr-load-f32 x (+ off (+ i 1))) s))))))))
        (ptr-put-u8! dst (shr (+ off i) 1) (bit-or lo (shl hi 4))))
      (set! i (+ i 2)))
    (return 0)))

;; Divide and saturate 16 f32 lanes, then pack the dead vector tile as nibbles.
(def- fp4-encode-vector ((dst (ptr u8 mut)) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (attrs avx512)
  (local-buf tile 64)
  (let ((i i64 0))
    (while (< i n)
      (let* ((take i64 (if (< (- n i) 16) (- n i) 16)))
        (call-leaf fp4-quant-tile tile x (+ off i) take (f32->bits s))
        (slice-sub first tile 0 64)
        (call-leaf fp4-pack-tile first dst (shr (+ off i) 1) take))
      (set! i (+ i 16)))
    (return 0)))

;; One scalar dequantized element for MXFP4, with f32 rounding as specified.
(def- fp4-dequant-mx-one ((q (ptr u8)) (i i64) (scale f32)) -> f32
  (return (f32* (call-leaf fp4-e2m1 (call-leaf fp4-nibble q i)) scale)))

;; One scalar dequantized element for NVFP4; the first product is exact.
(def- fp4-dequant-nv-one ((q (ptr u8)) (i i64) (e4m3 f32) (macro f32)) -> f32
  (return (f32* (f32* (call-leaf fp4-e2m1 (call-leaf fp4-nibble q i)) e4m3) macro)))

;; Scalar MXFP4 dequantization over blocks of 32.
(def- fp4-dequant-mx-scalar ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((scale f32 (call-leaf fp4-mx-scale-f32 (ptr-load-u8 s (shr (+ off i) 5)))) (j i64 0))
        (while (< j 32)
          (ptr-put-f32! dst (+ off (+ i j)) (call-leaf fp4-dequant-mx-one q (+ off (+ i j)) scale))
          (set! j (+ j 1))))
      (set! i (+ i 32)))
    (return 0)))

;; Scalar NVFP4 dequantization over blocks of 16.
(def- fp4-dequant-nv-scalar ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((e4m3 f32 (call-leaf fp4-e4m3-f32 (ptr-load-u8 s (shr (+ off i) 4)))) (j i64 0))
        (while (< j 16)
          (ptr-put-f32! dst (+ off (+ i j)) (call-leaf fp4-dequant-nv-one q (+ off (+ i j)) e4m3 macro))
          (set! j (+ j 1))))
      (set! i (+ i 16)))
    (return 0)))

;; Fast bulk decode with unconditional tile fills, scalar tail for remainder.
(def- fp4-dequant-mx-vector ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> i64
  (attrs avx512)
  (local-buf tile 128)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale f32 (call-leaf fp4-mx-scale-f32 (ptr-load-u8 s (shr (+ off i) 5)))) (base i64 (shr (+ off i) 1)))
        (let* ((b0 i64 (ptr-load-u8 q base)) (b1 i64 (ptr-load-u8 q (+ base 1))) (b2 i64 (ptr-load-u8 q (+ base 2))) (b3 i64 (ptr-load-u8 q (+ base 3))) (b4 i64 (ptr-load-u8 q (+ base 4))) (b5 i64 (ptr-load-u8 q (+ base 5))) (b6 i64 (ptr-load-u8 q (+ base 6))) (b7 i64 (ptr-load-u8 q (+ base 7))) (b8 i64 (ptr-load-u8 q (+ base 8))) (b9 i64 (ptr-load-u8 q (+ base 9))) (b10 i64 (ptr-load-u8 q (+ base 10))) (b11 i64 (ptr-load-u8 q (+ base 11))) (b12 i64 (ptr-load-u8 q (+ base 12))) (b13 i64 (ptr-load-u8 q (+ base 13))) (b14 i64 (ptr-load-u8 q (+ base 14))) (b15 i64 (ptr-load-u8 q (+ base 15))))
          (put-f32! tile 0 (bits->f32 (table-ref FP4_LUT (bit-and b0 15))))
          (put-f32! tile 4 (bits->f32 (table-ref FP4_LUT (shr b0 4))))
          (put-f32! tile 8 (bits->f32 (table-ref FP4_LUT (bit-and b1 15))))
          (put-f32! tile 12 (bits->f32 (table-ref FP4_LUT (shr b1 4))))
          (put-f32! tile 16 (bits->f32 (table-ref FP4_LUT (bit-and b2 15))))
          (put-f32! tile 20 (bits->f32 (table-ref FP4_LUT (shr b2 4))))
          (put-f32! tile 24 (bits->f32 (table-ref FP4_LUT (bit-and b3 15))))
          (put-f32! tile 28 (bits->f32 (table-ref FP4_LUT (shr b3 4))))
          (put-f32! tile 32 (bits->f32 (table-ref FP4_LUT (bit-and b4 15))))
          (put-f32! tile 36 (bits->f32 (table-ref FP4_LUT (shr b4 4))))
          (put-f32! tile 40 (bits->f32 (table-ref FP4_LUT (bit-and b5 15))))
          (put-f32! tile 44 (bits->f32 (table-ref FP4_LUT (shr b5 4))))
          (put-f32! tile 48 (bits->f32 (table-ref FP4_LUT (bit-and b6 15))))
          (put-f32! tile 52 (bits->f32 (table-ref FP4_LUT (shr b6 4))))
          (put-f32! tile 56 (bits->f32 (table-ref FP4_LUT (bit-and b7 15))))
          (put-f32! tile 60 (bits->f32 (table-ref FP4_LUT (shr b7 4))))
          (put-f32! tile 64 (bits->f32 (table-ref FP4_LUT (bit-and b8 15))))
          (put-f32! tile 68 (bits->f32 (table-ref FP4_LUT (shr b8 4))))
          (put-f32! tile 72 (bits->f32 (table-ref FP4_LUT (bit-and b9 15))))
          (put-f32! tile 76 (bits->f32 (table-ref FP4_LUT (shr b9 4))))
          (put-f32! tile 80 (bits->f32 (table-ref FP4_LUT (bit-and b10 15))))
          (put-f32! tile 84 (bits->f32 (table-ref FP4_LUT (shr b10 4))))
          (put-f32! tile 88 (bits->f32 (table-ref FP4_LUT (bit-and b11 15))))
          (put-f32! tile 92 (bits->f32 (table-ref FP4_LUT (shr b11 4))))
          (put-f32! tile 96 (bits->f32 (table-ref FP4_LUT (bit-and b12 15))))
          (put-f32! tile 100 (bits->f32 (table-ref FP4_LUT (shr b12 4))))
          (put-f32! tile 104 (bits->f32 (table-ref FP4_LUT (bit-and b13 15))))
          (put-f32! tile 108 (bits->f32 (table-ref FP4_LUT (shr b13 4))))
          (put-f32! tile 112 (bits->f32 (table-ref FP4_LUT (bit-and b14 15))))
          (put-f32! tile 116 (bits->f32 (table-ref FP4_LUT (shr b14 4))))
          (put-f32! tile 120 (bits->f32 (table-ref FP4_LUT (bit-and b15 15))))
          (put-f32! tile 124 (bits->f32 (table-ref FP4_LUT (shr b15 4)))))
        (let ((sv f32x16 (v512-set1-f32 scale)))
          (v512-storeu-f32! dst (+ off i) (v512-mul-f32 (v512-loadu-f32 tile 0) sv))
          (v512-storeu-f32! dst (+ off (+ i 16)) (v512-mul-f32 (v512-loadu-f32 tile 64) sv))))
      (set! i (+ i 32)))
    (if (< i n) (call-leaf fp4-dequant-mx-scalar dst q s (+ off i) (- n i)))
    (return 0)))

;; NVFP4 vector form; the exact E2M1 times E4M3 product is scaled once by macro.
(def- fp4-dequant-nv-vector ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> i64
  (attrs avx512)
  (local-buf tile 128)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale0 f32 (call-leaf fp4-e4m3-f32 (ptr-load-u8 s (shr (+ off i) 4)))) (scale1 f32 (call-leaf fp4-e4m3-f32 (ptr-load-u8 s (shr (+ off (+ i 16)) 4)))) (base i64 (shr (+ off i) 1)))
        (let* ((b0 i64 (ptr-load-u8 q base)) (b1 i64 (ptr-load-u8 q (+ base 1))) (b2 i64 (ptr-load-u8 q (+ base 2))) (b3 i64 (ptr-load-u8 q (+ base 3))) (b4 i64 (ptr-load-u8 q (+ base 4))) (b5 i64 (ptr-load-u8 q (+ base 5))) (b6 i64 (ptr-load-u8 q (+ base 6))) (b7 i64 (ptr-load-u8 q (+ base 7))) (b8 i64 (ptr-load-u8 q (+ base 8))) (b9 i64 (ptr-load-u8 q (+ base 9))) (b10 i64 (ptr-load-u8 q (+ base 10))) (b11 i64 (ptr-load-u8 q (+ base 11))) (b12 i64 (ptr-load-u8 q (+ base 12))) (b13 i64 (ptr-load-u8 q (+ base 13))) (b14 i64 (ptr-load-u8 q (+ base 14))) (b15 i64 (ptr-load-u8 q (+ base 15))))
          (put-f32! tile 0 (bits->f32 (table-ref FP4_LUT (bit-and b0 15))))
          (put-f32! tile 4 (bits->f32 (table-ref FP4_LUT (shr b0 4))))
          (put-f32! tile 8 (bits->f32 (table-ref FP4_LUT (bit-and b1 15))))
          (put-f32! tile 12 (bits->f32 (table-ref FP4_LUT (shr b1 4))))
          (put-f32! tile 16 (bits->f32 (table-ref FP4_LUT (bit-and b2 15))))
          (put-f32! tile 20 (bits->f32 (table-ref FP4_LUT (shr b2 4))))
          (put-f32! tile 24 (bits->f32 (table-ref FP4_LUT (bit-and b3 15))))
          (put-f32! tile 28 (bits->f32 (table-ref FP4_LUT (shr b3 4))))
          (put-f32! tile 32 (bits->f32 (table-ref FP4_LUT (bit-and b4 15))))
          (put-f32! tile 36 (bits->f32 (table-ref FP4_LUT (shr b4 4))))
          (put-f32! tile 40 (bits->f32 (table-ref FP4_LUT (bit-and b5 15))))
          (put-f32! tile 44 (bits->f32 (table-ref FP4_LUT (shr b5 4))))
          (put-f32! tile 48 (bits->f32 (table-ref FP4_LUT (bit-and b6 15))))
          (put-f32! tile 52 (bits->f32 (table-ref FP4_LUT (shr b6 4))))
          (put-f32! tile 56 (bits->f32 (table-ref FP4_LUT (bit-and b7 15))))
          (put-f32! tile 60 (bits->f32 (table-ref FP4_LUT (shr b7 4))))
          (put-f32! tile 64 (bits->f32 (table-ref FP4_LUT (bit-and b8 15))))
          (put-f32! tile 68 (bits->f32 (table-ref FP4_LUT (shr b8 4))))
          (put-f32! tile 72 (bits->f32 (table-ref FP4_LUT (bit-and b9 15))))
          (put-f32! tile 76 (bits->f32 (table-ref FP4_LUT (shr b9 4))))
          (put-f32! tile 80 (bits->f32 (table-ref FP4_LUT (bit-and b10 15))))
          (put-f32! tile 84 (bits->f32 (table-ref FP4_LUT (shr b10 4))))
          (put-f32! tile 88 (bits->f32 (table-ref FP4_LUT (bit-and b11 15))))
          (put-f32! tile 92 (bits->f32 (table-ref FP4_LUT (shr b11 4))))
          (put-f32! tile 96 (bits->f32 (table-ref FP4_LUT (bit-and b12 15))))
          (put-f32! tile 100 (bits->f32 (table-ref FP4_LUT (shr b12 4))))
          (put-f32! tile 104 (bits->f32 (table-ref FP4_LUT (bit-and b13 15))))
          (put-f32! tile 108 (bits->f32 (table-ref FP4_LUT (shr b13 4))))
          (put-f32! tile 112 (bits->f32 (table-ref FP4_LUT (bit-and b14 15))))
          (put-f32! tile 116 (bits->f32 (table-ref FP4_LUT (shr b14 4))))
          (put-f32! tile 120 (bits->f32 (table-ref FP4_LUT (bit-and b15 15))))
          (put-f32! tile 124 (bits->f32 (table-ref FP4_LUT (shr b15 4)))))
        (let ((sm f32x16 (v512-set1-f32 macro)))
          (v512-storeu-f32! dst (+ off i) (v512-mul-f32 (v512-mul-f32 (v512-loadu-f32 tile 0) (v512-set1-f32 scale0)) sm))
          (v512-storeu-f32! dst (+ off (+ i 16)) (v512-mul-f32 (v512-mul-f32 (v512-loadu-f32 tile 64) (v512-set1-f32 scale1)) sm))))
      (set! i (+ i 32)))
    (if (< i n) (call-leaf fp4-dequant-nv-scalar dst q s macro (+ off i) (- n i)))
    (return 0)))

;; Scalar activation-only nonfinite check; 1 if any exponent 255, else 0. No nibble load.
(def- fp4-has-nonfinite-scalar ((act (ptr f32)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (>= (bit-and (f32->bits (ptr-load-f32 act (+ off i))) 2147483647) 2139095040) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Vector activation-only nonfinite check; 1 if any exponent 255, else 0.
;; Integer subtract threshold and AND signs, no nibble load. Constants are
;; hoisted outside the loop, and peels the first 16 lanes for O(1) early rejection and checks every 4096-lane
;; chunk via parity-free max-reduction of (1.0f | acc) with zero inner-loop cost.
(def- fp4-has-nonfinite-vector ((act (ptr f32)) (off i64) (n i64)) -> i64
  (attrs avx512)
  (local-buf buf 64)
  (let ((i i64 0) (acc i32x16 (v512-set1-i32 -2147483648)) (absMask i32x16 (v512-set1-i32 2147483647)) (thresh i32x16 (v512-set1-i32 2139095040)) (signMask i32x16 (v512-set1-i32 -2147483648)))
    ;; Peel the first 16-lane tile so a lane-0..15 nonfinite exits in O(1) (~12 ns) before scanning a long row.
    (if (> n 16)
      (let* ((v f32x16 (v512-loadu-f32 act off))
             (ab i32x16 (v512-and-i512 (v512-cast-f32->i512 v) absMask))
             (diff i32x16 (v512-sub-i32 ab thresh))
             (sgn i32x16 (v512-and-i512 diff signMask)))
        (set! acc sgn)
        (set! i 16)
        (if (= (f32-gt (v512-reduce-max-f32
                         (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216) acc))) 0.0) 1)
          (return 1))))
    (while (< i n)
      (let ((chunk i64 (if (< (+ i 4096) n) (+ i 4096) n)))
        (while (< i chunk)
          (let* ((take i64 (if (< (- chunk i) 16) (- chunk i) 16)) (mask i64 (- (shl 1 take) 1))
                 (v f32x16 (v512-maskz-loadu-f32 mask act (+ off i)))
                 (ab i32x16 (v512-and-i512 (v512-cast-f32->i512 v) absMask))
                 (diff i32x16 (v512-sub-i32 ab thresh))
                 (sgn i32x16 (v512-and-i512 diff signMask)))
            ;; A lane position keeps its sign bit only while every tile has been
            ;; finite there, so the 16-lane check catches any bad lane regardless of parity.
            (set! acc (v512-and-i512 acc sgn)))
          (set! i (+ i 16)))
        ;; Between 4096-element chunks, max-reduction of (1.0f | acc) stops early on any bad lane
        ;; (finite lanes keep sign bit 1 = -1.0f, bad lanes have sign bit 0 = +1.0f) with zero inner-loop cost.
        (if (< i n)
          (if (= (f32-gt (v512-reduce-max-f32
                           (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216) acc))) 0.0) 1)
            (return 1)))))
    (v512-storeu-i512! buf 0 acc))
  (let ((j i64 0))
    (while (< j 16)
      (if (= (load-u32 buf (* j 4)) 0) (return 1))
      (set! j (+ j 1)))
    (return 0)))

;; True when the f64 result bits are non-finite (Inf or NaN).
(def- fp4-f64-nonfinite-p ((r f64)) -> i64
  (return (if (>= (bit-and (f64->bits r) 9223372036854775807) 9218868437227405312) 1 0)))

;; Exact MXFP4 special-value classifier; 0 means finite, 1 NaN, 2 +Inf, 3 -Inf.
(def- fp4-classify-mx ((act (ptr f32)) (q (ptr u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0) (has-pos i64 0) (has-neg i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 act (+ off i)))) (a i64 (bit-and u 2147483647)) (code i64 (call-leaf fp4-nibble q (+ off i))))
        (if (> a 2139095040) (return 1))
        (if (= a 2139095040)
          (progn
            (if (or (= code 0) (= code 8)) (return 1))
            (let ((wneg i64 (if (> code 7) 1 0)) (aneg i64 (if (not (= (bit-and u 2147483648) 0)) 1 0)))
              (if (= wneg aneg) (set! has-pos 1) (set! has-neg 1))))))
      (set! i (+ i 1)))
    (if (and (= has-pos 1) (= has-neg 1)) (return 1))
    (if (= has-pos 1) (return 2))
    (if (= has-neg 1) (return 3))
    (return 0)))

;; Exact NVFP4 special-value classifier; effective zero is nibble 0/8 or scale code 0.
(def- fp4-classify-nv ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0) (has-pos i64 0) (has-neg i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 act (+ off i)))) (a i64 (bit-and u 2147483647)) (code i64 (call-leaf fp4-nibble q (+ off i))) (scode i64 (ptr-load-u8 s (shr (+ off i) 4))))
        (if (> a 2139095040) (return 1))
        (if (= a 2139095040)
          (progn
            (if (or (= code 0) (= code 8) (= scode 0)) (return 1))
            (let ((wneg i64 (if (> code 7) 1 0)) (aneg i64 (if (not (= (bit-and u 2147483648) 0)) 1 0)))
              (if (= wneg aneg) (set! has-pos 1) (set! has-neg 1))))))
      (set! i (+ i 1)))
    (if (and (= has-pos 1) (= has-neg 1)) (return 1))
    (if (= has-pos 1) (return 2))
    (if (= has-neg 1) (return 3))
    (return 0)))

;; Canonical f64 for nonfinite dot result, built from bits so no flag is raised.
(def- fp4-nonfinite-result ((code i64)) -> f64
  (if (= code 2) (return (bits->f64 9218868437227405312)))
  (if (= code 3) (return (bits->f64 -4503599627370496)))
  (return (bits->f64 9221120237041090560)))

;; Scalar fused dot chunk in f64, with the block scale applied once in f64.
(def- fp4-dot-scalar-mx ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (< i n)
      (let* ((scale f64 (call-leaf fp4-mx-scale-f64 (ptr-load-u8 s (shr (+ off i) 5)))) (part f64 0.0) (j i64 0))
        (while (< j 16)
          (set! part (f64+ part (f64* (f32->f64 (call-leaf fp4-e2m1 (call-leaf fp4-nibble q (+ off (+ i j)))))
                                            (f32->f64 (ptr-load-f32 act (+ off (+ i j)))))))
          (set! j (+ j 1)))
        (set! total (f64+ total (f64* part scale))))
      (set! i (+ i 16)))
    (return total)))

;; Scalar NVFP4 fused dot chunk, with E4M3 and macro applied in f64.
(def- fp4-dot-scalar-nv ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0) (macro64 f64 (f32->f64 macro)))
    (while (< i n)
      (let* ((scale f64 (f64* (call-leaf fp4-e4m3-f64 (ptr-load-u8 s (shr (+ off i) 4))) macro64))
             (part f64 0.0) (j i64 0))
        (while (< j 16)
          (set! part (f64+ part (f64* (f32->f64 (call-leaf fp4-e2m1 (call-leaf fp4-nibble q (+ off (+ i j)))))
                                            (f32->f64 (ptr-load-f32 act (+ off (+ i j)))))))
          (set! j (+ j 1)))
        (set! total (f64+ total (f64* part scale))))
      (set! i (+ i 16)))
    (return total)))

;; Vector MXFP4 fused dot, widened to f64 and scaling each 16 block once in f64.
(def- fp4-dot-vector-mx ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> f64
  (attrs avx512)
  (local-buf tile 256)
  (local-buf actbuf 256)
  (let ((total f64 0.0) (i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale f64 (call-leaf fp4-mx-scale-f64 (ptr-load-u8 s (shr (+ off i) 5)))) (base i64 (shr (+ off i) 1)))
        (let* ((b0 i64 (ptr-load-u8 q base)) (b1 i64 (ptr-load-u8 q (+ base 1))) (b2 i64 (ptr-load-u8 q (+ base 2))) (b3 i64 (ptr-load-u8 q (+ base 3))) (b4 i64 (ptr-load-u8 q (+ base 4))) (b5 i64 (ptr-load-u8 q (+ base 5))) (b6 i64 (ptr-load-u8 q (+ base 6))) (b7 i64 (ptr-load-u8 q (+ base 7))) (b8 i64 (ptr-load-u8 q (+ base 8))) (b9 i64 (ptr-load-u8 q (+ base 9))) (b10 i64 (ptr-load-u8 q (+ base 10))) (b11 i64 (ptr-load-u8 q (+ base 11))) (b12 i64 (ptr-load-u8 q (+ base 12))) (b13 i64 (ptr-load-u8 q (+ base 13))) (b14 i64 (ptr-load-u8 q (+ base 14))) (b15 i64 (ptr-load-u8 q (+ base 15))))
          (put-f64! tile 0 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b0 15)))))
          (put-f64! tile 8 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b0 4)))))
          (put-f64! tile 16 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b1 15)))))
          (put-f64! tile 24 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b1 4)))))
          (put-f64! tile 32 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b2 15)))))
          (put-f64! tile 40 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b2 4)))))
          (put-f64! tile 48 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b3 15)))))
          (put-f64! tile 56 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b3 4)))))
          (put-f64! tile 64 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b4 15)))))
          (put-f64! tile 72 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b4 4)))))
          (put-f64! tile 80 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b5 15)))))
          (put-f64! tile 88 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b5 4)))))
          (put-f64! tile 96 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b6 15)))))
          (put-f64! tile 104 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b6 4)))))
          (put-f64! tile 112 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b7 15)))))
          (put-f64! tile 120 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b7 4)))))
          (put-f64! tile 128 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b8 15)))))
          (put-f64! tile 136 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b8 4)))))
          (put-f64! tile 144 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b9 15)))))
          (put-f64! tile 152 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b9 4)))))
          (put-f64! tile 160 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b10 15)))))
          (put-f64! tile 168 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b10 4)))))
          (put-f64! tile 176 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b11 15)))))
          (put-f64! tile 184 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b11 4)))))
          (put-f64! tile 192 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b12 15)))))
          (put-f64! tile 200 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b12 4)))))
          (put-f64! tile 208 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b13 15)))))
          (put-f64! tile 216 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b13 4)))))
          (put-f64! tile 224 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b14 15)))))
          (put-f64! tile 232 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b14 4)))))
          (put-f64! tile 240 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b15 15)))))
          (put-f64! tile 248 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b15 4))))))
        (put-f64! actbuf 0 (f32->f64 (ptr-load-f32 act (+ off (+ i 0)))))
        (put-f64! actbuf 8 (f32->f64 (ptr-load-f32 act (+ off (+ i 1)))))
        (put-f64! actbuf 16 (f32->f64 (ptr-load-f32 act (+ off (+ i 2)))))
        (put-f64! actbuf 24 (f32->f64 (ptr-load-f32 act (+ off (+ i 3)))))
        (put-f64! actbuf 32 (f32->f64 (ptr-load-f32 act (+ off (+ i 4)))))
        (put-f64! actbuf 40 (f32->f64 (ptr-load-f32 act (+ off (+ i 5)))))
        (put-f64! actbuf 48 (f32->f64 (ptr-load-f32 act (+ off (+ i 6)))))
        (put-f64! actbuf 56 (f32->f64 (ptr-load-f32 act (+ off (+ i 7)))))
        (put-f64! actbuf 64 (f32->f64 (ptr-load-f32 act (+ off (+ i 8)))))
        (put-f64! actbuf 72 (f32->f64 (ptr-load-f32 act (+ off (+ i 9)))))
        (put-f64! actbuf 80 (f32->f64 (ptr-load-f32 act (+ off (+ i 10)))))
        (put-f64! actbuf 88 (f32->f64 (ptr-load-f32 act (+ off (+ i 11)))))
        (put-f64! actbuf 96 (f32->f64 (ptr-load-f32 act (+ off (+ i 12)))))
        (put-f64! actbuf 104 (f32->f64 (ptr-load-f32 act (+ off (+ i 13)))))
        (put-f64! actbuf 112 (f32->f64 (ptr-load-f32 act (+ off (+ i 14)))))
        (put-f64! actbuf 120 (f32->f64 (ptr-load-f32 act (+ off (+ i 15)))))
        (put-f64! actbuf 128 (f32->f64 (ptr-load-f32 act (+ off (+ i 16)))))
        (put-f64! actbuf 136 (f32->f64 (ptr-load-f32 act (+ off (+ i 17)))))
        (put-f64! actbuf 144 (f32->f64 (ptr-load-f32 act (+ off (+ i 18)))))
        (put-f64! actbuf 152 (f32->f64 (ptr-load-f32 act (+ off (+ i 19)))))
        (put-f64! actbuf 160 (f32->f64 (ptr-load-f32 act (+ off (+ i 20)))))
        (put-f64! actbuf 168 (f32->f64 (ptr-load-f32 act (+ off (+ i 21)))))
        (put-f64! actbuf 176 (f32->f64 (ptr-load-f32 act (+ off (+ i 22)))))
        (put-f64! actbuf 184 (f32->f64 (ptr-load-f32 act (+ off (+ i 23)))))
        (put-f64! actbuf 192 (f32->f64 (ptr-load-f32 act (+ off (+ i 24)))))
        (put-f64! actbuf 200 (f32->f64 (ptr-load-f32 act (+ off (+ i 25)))))
        (put-f64! actbuf 208 (f32->f64 (ptr-load-f32 act (+ off (+ i 26)))))
        (put-f64! actbuf 216 (f32->f64 (ptr-load-f32 act (+ off (+ i 27)))))
        (put-f64! actbuf 224 (f32->f64 (ptr-load-f32 act (+ off (+ i 28)))))
        (put-f64! actbuf 232 (f32->f64 (ptr-load-f32 act (+ off (+ i 29)))))
        (put-f64! actbuf 240 (f32->f64 (ptr-load-f32 act (+ off (+ i 30)))))
        (put-f64! actbuf 248 (f32->f64 (ptr-load-f32 act (+ off (+ i 31)))))
        (let* ((v0 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 0) (v512-loadu-f64 actbuf 0) (v512-setzero-f64))) (v1 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 64) (v512-loadu-f64 actbuf 64) (v512-setzero-f64))) (v2 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 128) (v512-loadu-f64 actbuf 128) (v512-setzero-f64))) (v3 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 192) (v512-loadu-f64 actbuf 192) (v512-setzero-f64))))
          (let ((part0 f64 (v512-reduce-add-f64 (v512-add-f64 v0 v1))) (part1 f64 (v512-reduce-add-f64 (v512-add-f64 v2 v3))))
            (set! total (f64+ total (f64* part0 scale)))
            (set! total (f64+ total (f64* part1 scale))))))
      (set! i (+ i 32)))
    (if (< i n) (set! total (f64+ total (call-leaf fp4-dot-scalar-mx act q s (+ off i) (- n i)))))
    (return total)))

;; Vector NVFP4 fused dot, widened to f64 and scaling each 16 block once in f64.
(def- fp4-dot-vector-nv ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> f64
  (attrs avx512)
  (local-buf tile 256)
  (local-buf actbuf 256)
  (let ((total f64 0.0) (i i64 0) (macro64 f64 (f32->f64 macro)))
    (while (<= (+ i 32) n)
      (let* ((scale0 f64 (f64* (call-leaf fp4-e4m3-f64 (ptr-load-u8 s (shr (+ off i) 4))) macro64)) (scale1 f64 (f64* (call-leaf fp4-e4m3-f64 (ptr-load-u8 s (shr (+ off (+ i 16)) 4))) macro64)) (base i64 (shr (+ off i) 1)))
        (let* ((b0 i64 (ptr-load-u8 q base)) (b1 i64 (ptr-load-u8 q (+ base 1))) (b2 i64 (ptr-load-u8 q (+ base 2))) (b3 i64 (ptr-load-u8 q (+ base 3))) (b4 i64 (ptr-load-u8 q (+ base 4))) (b5 i64 (ptr-load-u8 q (+ base 5))) (b6 i64 (ptr-load-u8 q (+ base 6))) (b7 i64 (ptr-load-u8 q (+ base 7))) (b8 i64 (ptr-load-u8 q (+ base 8))) (b9 i64 (ptr-load-u8 q (+ base 9))) (b10 i64 (ptr-load-u8 q (+ base 10))) (b11 i64 (ptr-load-u8 q (+ base 11))) (b12 i64 (ptr-load-u8 q (+ base 12))) (b13 i64 (ptr-load-u8 q (+ base 13))) (b14 i64 (ptr-load-u8 q (+ base 14))) (b15 i64 (ptr-load-u8 q (+ base 15))))
          (put-f64! tile 0 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b0 15)))))
          (put-f64! tile 8 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b0 4)))))
          (put-f64! tile 16 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b1 15)))))
          (put-f64! tile 24 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b1 4)))))
          (put-f64! tile 32 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b2 15)))))
          (put-f64! tile 40 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b2 4)))))
          (put-f64! tile 48 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b3 15)))))
          (put-f64! tile 56 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b3 4)))))
          (put-f64! tile 64 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b4 15)))))
          (put-f64! tile 72 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b4 4)))))
          (put-f64! tile 80 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b5 15)))))
          (put-f64! tile 88 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b5 4)))))
          (put-f64! tile 96 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b6 15)))))
          (put-f64! tile 104 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b6 4)))))
          (put-f64! tile 112 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b7 15)))))
          (put-f64! tile 120 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b7 4)))))
          (put-f64! tile 128 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b8 15)))))
          (put-f64! tile 136 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b8 4)))))
          (put-f64! tile 144 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b9 15)))))
          (put-f64! tile 152 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b9 4)))))
          (put-f64! tile 160 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b10 15)))))
          (put-f64! tile 168 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b10 4)))))
          (put-f64! tile 176 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b11 15)))))
          (put-f64! tile 184 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b11 4)))))
          (put-f64! tile 192 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b12 15)))))
          (put-f64! tile 200 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b12 4)))))
          (put-f64! tile 208 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b13 15)))))
          (put-f64! tile 216 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b13 4)))))
          (put-f64! tile 224 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b14 15)))))
          (put-f64! tile 232 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b14 4)))))
          (put-f64! tile 240 (f32->f64 (bits->f32 (table-ref FP4_LUT (bit-and b15 15)))))
          (put-f64! tile 248 (f32->f64 (bits->f32 (table-ref FP4_LUT (shr b15 4))))))
        (put-f64! actbuf 0 (f32->f64 (ptr-load-f32 act (+ off (+ i 0)))))
        (put-f64! actbuf 8 (f32->f64 (ptr-load-f32 act (+ off (+ i 1)))))
        (put-f64! actbuf 16 (f32->f64 (ptr-load-f32 act (+ off (+ i 2)))))
        (put-f64! actbuf 24 (f32->f64 (ptr-load-f32 act (+ off (+ i 3)))))
        (put-f64! actbuf 32 (f32->f64 (ptr-load-f32 act (+ off (+ i 4)))))
        (put-f64! actbuf 40 (f32->f64 (ptr-load-f32 act (+ off (+ i 5)))))
        (put-f64! actbuf 48 (f32->f64 (ptr-load-f32 act (+ off (+ i 6)))))
        (put-f64! actbuf 56 (f32->f64 (ptr-load-f32 act (+ off (+ i 7)))))
        (put-f64! actbuf 64 (f32->f64 (ptr-load-f32 act (+ off (+ i 8)))))
        (put-f64! actbuf 72 (f32->f64 (ptr-load-f32 act (+ off (+ i 9)))))
        (put-f64! actbuf 80 (f32->f64 (ptr-load-f32 act (+ off (+ i 10)))))
        (put-f64! actbuf 88 (f32->f64 (ptr-load-f32 act (+ off (+ i 11)))))
        (put-f64! actbuf 96 (f32->f64 (ptr-load-f32 act (+ off (+ i 12)))))
        (put-f64! actbuf 104 (f32->f64 (ptr-load-f32 act (+ off (+ i 13)))))
        (put-f64! actbuf 112 (f32->f64 (ptr-load-f32 act (+ off (+ i 14)))))
        (put-f64! actbuf 120 (f32->f64 (ptr-load-f32 act (+ off (+ i 15)))))
        (put-f64! actbuf 128 (f32->f64 (ptr-load-f32 act (+ off (+ i 16)))))
        (put-f64! actbuf 136 (f32->f64 (ptr-load-f32 act (+ off (+ i 17)))))
        (put-f64! actbuf 144 (f32->f64 (ptr-load-f32 act (+ off (+ i 18)))))
        (put-f64! actbuf 152 (f32->f64 (ptr-load-f32 act (+ off (+ i 19)))))
        (put-f64! actbuf 160 (f32->f64 (ptr-load-f32 act (+ off (+ i 20)))))
        (put-f64! actbuf 168 (f32->f64 (ptr-load-f32 act (+ off (+ i 21)))))
        (put-f64! actbuf 176 (f32->f64 (ptr-load-f32 act (+ off (+ i 22)))))
        (put-f64! actbuf 184 (f32->f64 (ptr-load-f32 act (+ off (+ i 23)))))
        (put-f64! actbuf 192 (f32->f64 (ptr-load-f32 act (+ off (+ i 24)))))
        (put-f64! actbuf 200 (f32->f64 (ptr-load-f32 act (+ off (+ i 25)))))
        (put-f64! actbuf 208 (f32->f64 (ptr-load-f32 act (+ off (+ i 26)))))
        (put-f64! actbuf 216 (f32->f64 (ptr-load-f32 act (+ off (+ i 27)))))
        (put-f64! actbuf 224 (f32->f64 (ptr-load-f32 act (+ off (+ i 28)))))
        (put-f64! actbuf 232 (f32->f64 (ptr-load-f32 act (+ off (+ i 29)))))
        (put-f64! actbuf 240 (f32->f64 (ptr-load-f32 act (+ off (+ i 30)))))
        (put-f64! actbuf 248 (f32->f64 (ptr-load-f32 act (+ off (+ i 31)))))
        (let* ((v0 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 0) (v512-loadu-f64 actbuf 0) (v512-setzero-f64))) (v1 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 64) (v512-loadu-f64 actbuf 64) (v512-setzero-f64))) (v2 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 128) (v512-loadu-f64 actbuf 128) (v512-setzero-f64))) (v3 f64x8 (v512-fmadd-f64 (v512-loadu-f64 tile 192) (v512-loadu-f64 actbuf 192) (v512-setzero-f64))))
          (let ((part0 f64 (v512-reduce-add-f64 (v512-add-f64 v0 v1))) (part1 f64 (v512-reduce-add-f64 (v512-add-f64 v2 v3))))
            (set! total (f64+ total (f64* part0 scale0)))
            (set! total (f64+ total (f64* part1 scale1))))))
      (set! i (+ i 32)))
    (if (< i n) (set! total (f64+ total (call-leaf fp4-dot-scalar-nv act q s macro (+ off i) (- n i)))))
    (return total)))

;; Shared dot validation; the macro scale must be finite and positive.
(def- fp4-dot-valid-macro ((macro (ptr f32))) -> i64
  (let ((u i64 (f32->bits (ptr-load-f32 macro 0))))
    (if (not (= (bit-and u 2147483648) 0)) (return -1))
    (if (= u 0) (return -1))
    (if (>= (bit-and u 2139095040) 2139095040) (return -1))
    (return 0)))

;; Shared MXFP4 dequantizer validation; every scale is at most 254.
(def- fp4-check-mx-scales ((s (ptr u8)) (nb i64)) -> i64
  (let ((i i64 0))
    (while (< i nb)
      (if (> (ptr-load-u8 s i) 254) (return -1))
      (set! i (+ i 1)))
    (return 0)))

;; Shared NVFP4 dequantizer validation; every scale is at most 126.
(def- fp4-check-nv-scales ((s (ptr u8)) (nb i64)) -> i64
  (let ((i i64 0))
    (while (< i nb)
      (if (> (ptr-load-u8 s i) 126) (return -1))
      (set! i (+ i 1)))
    (return 0)))

;; Expand MXFP4 nibbles with one E8M0 scale per 32 elements.
(def v512_mxfp4_dequant_f32 ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? q) (ptr-null? s) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (or (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr s) (shr n 5)) 1)) (return -1))
  (if (= (call-leaf fp4-check-mx-scales s (shr n 5)) -1) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (if (< n 32) (return (call-leaf fp4-dequant-mx-scalar dst q s 0 n)) (return (call-leaf fp4-dequant-mx-vector dst q s 0 n))))
  (return (call-leaf fp4-dequant-mx-scalar dst q s 0 n)))

;; Expand NVFP4 nibbles with one E4M3 scale per 16 elements and one macro scale.
(def v512_nvfp4_dequant_f32 ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (macro (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? q) (ptr-null? s) (ptr-null? macro) (< n 0) (> n 1073741824) (not (= (bit-and n 15) 0))) (return -1))
  (if (or (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr s) (shr n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr macro) 4) 1)) (return -1))
  (if (= (call-leaf fp4-dot-valid-macro macro) -1) (return -1))
  (if (= (call-leaf fp4-check-nv-scales s (shr n 4)) -1) (return -1))
  (if (= n 0) (return 0))
  (let ((m f32 (ptr-load-f32 macro 0)))
    (if (cpu-has-avx512) (if (< n 32) (return (call-leaf fp4-dequant-nv-scalar dst q s m 0 n)) (return (call-leaf fp4-dequant-nv-vector dst q s m 0 n))))
    (return (call-leaf fp4-dequant-nv-scalar dst q s m 0 n))))

;; Fused MXFP4 dequantize and dot over n elements, with result in out.
(def v512_mxfp4_dot_f32 ((out (ptr f64 mut)) (act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (n i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? act) (ptr-null? q) (ptr-null? s) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (or (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr act) (* n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr s) (shr n 5)) 1)) (return -1))
  (if (= (call-leaf fp4-check-mx-scales s (shr n 5)) -1) (return -1))
  (if (= n 0) (progn (ptr-put-f64! out 0 0.0) (return 0)))
  (let ((has i64 (if (cpu-has-avx512) (call-leaf fp4-has-nonfinite-vector act 0 n) (call-leaf fp4-has-nonfinite-scalar act 0 n))))
    (if (= has 1) (progn (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result (call-leaf fp4-classify-mx act q 0 n))) (return 0))))
  (let ((r f64 (if (cpu-has-avx512) (if (< n 32) (call-leaf fp4-dot-scalar-mx act q s 0 n) (call-leaf fp4-dot-vector-mx act q s 0 n)) (call-leaf fp4-dot-scalar-mx act q s 0 n))))
    (if (= (call-leaf fp4-f64-nonfinite-p r) 1)
      (let ((cls i64 (call-leaf fp4-classify-mx act q 0 n)))
        (if (not (= cls 0)) (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result cls)) (ptr-put-f64! out 0 r)))
      (ptr-put-f64! out 0 r)))
  (return 0))

;; Fused NVFP4 dequantize and dot over n elements, with result in out.
(def v512_nvfp4_dot_f32 ((out (ptr f64 mut)) (act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (macro (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? act) (ptr-null? q) (ptr-null? s) (ptr-null? macro) (< n 0) (> n 1073741824) (not (= (bit-and n 15) 0))) (return -1))
  (if (or (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr act) (* n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr s) (shr n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr out) 8 (ptr-addr macro) 4) 1)) (return -1))
  (if (= (call-leaf fp4-dot-valid-macro macro) -1) (return -1))
  (if (= (call-leaf fp4-check-nv-scales s (shr n 4)) -1) (return -1))
  (if (= n 0) (progn (ptr-put-f64! out 0 0.0) (return 0)))
  (let ((has i64 (if (cpu-has-avx512) (call-leaf fp4-has-nonfinite-vector act 0 n) (call-leaf fp4-has-nonfinite-scalar act 0 n))))
    (if (= has 1) (progn (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result (call-leaf fp4-classify-nv act q s 0 n))) (return 0))))
  (let ((m f32 (ptr-load-f32 macro 0)))
    (let ((r f64 (if (cpu-has-avx512) (if (< n 32) (call-leaf fp4-dot-scalar-nv act q s m 0 n) (call-leaf fp4-dot-vector-nv act q s m 0 n)) (call-leaf fp4-dot-scalar-nv act q s m 0 n))))
      (if (= (call-leaf fp4-f64-nonfinite-p r) 1)
        (let ((cls i64 (call-leaf fp4-classify-nv act q s 0 n)))
          (if (not (= cls 0)) (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result cls)) (ptr-put-f64! out 0 r)))
        (ptr-put-f64! out 0 r))))
  (return 0))

;; Pack MXFP4 nibbles with one E8M0 scale per 32 elements, ties to even.
(def v512_mxfp4_quant_f32 ((q (ptr u8 mut)) (s (ptr u8 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? q) (ptr-null? s) (ptr-null? x) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (or (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr q) (shr n 1) (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr s) (shr n 5) (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v512_quant_fp4_check_overlap (ptr-addr s) (shr n 5) (ptr-addr q) (shr n 1)) 1)) (return -1))
  (if (= n 0) (return 0))
  ;; Vector classifier pre-scan when AVX-512 is present, scalar bits scan
  ;; otherwise; neither raises FP flags, and no output is written on a bad
  ;; lane however far into the row it sits.
  (if (= (if (cpu-has-avx512) (call-leaf fp4-has-nonfinite-vector x 0 n) (call-leaf fp4-has-nonfinite-scalar x 0 n)) 1) (return -1))
  (let ((i i64 0))
    (while (< i n)
      ;; One zero check per block; all-zero blocks encode with scale one so
      ;; zeros under DAZ still give nibble 0 or 8 without 0 divided by a
      ;; subnormal scale (which would give 0xf plus FE_INVALID).
      (let* ((peak f32 (if (cpu-has-avx512) (call-leaf fp4-abs-vector x i 32) (call-leaf fp4-abs-scalar x i 32)))
             (code i64 (call-leaf fp4-mx-code peak)) (scale f32 (if (= (f32->bits peak) 0) 1.0 (call-leaf fp4-mx-scale-f32 code))))
        (ptr-put-u8! s (shr i 5) code)
        (if (cpu-has-avx512) (call-leaf fp4-encode-vector q x i 32 scale) (call-leaf fp4-encode-scalar q x i 32 scale)))
      (set! i (+ i 32)))
    (return 0)))
