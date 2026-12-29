;;; Portable four-lane FP4 kernels: baseline SSE2 on x86-64, NEON on AArch64.
;;; Build with --allow-fp-simd --verify-ir, without --allow-static-mut, plus
;;; --quoted-def v128-quant-fp4-x64 or --quoted-def v128-quant-fp4-a64 to select
;;; the address policy. No heap, libc, live vectors at calls, static-i64,
;;; static state or atomics. The host passes no token: SSE2 and NEON are
;;; architectural baselines, so the native build uses four-lane work whenever
;;; an export reaches a vector loop (tiny NVFP4 dequant and dot bodies stay
;;; scalar, as the threshold note below spells out);
;;; hosts honor ALIEN_NO_SIMD=1 with a scalar mirror built from this source by
;;; replacing only the vector call sites named below, without changing
;;; arithmetic or adding state. This module cannot remember off.
;;; Destination first. Every pointer must be non-null, including for n = 0.
;;; Callers provide n elements, n/2 packed bytes and n/B scale bytes,
;;; where B is 32 for MXFP4 and 16 for NVFP4. No alignment is required.
;;; n is in [0, 2^30]. An output byte range must not overlap
;;; any input range; read-only inputs may overlap each other.
;;; n must be a multiple of B. The single exported quantizer
;;; v128_mxfp4_quant_f32 rejects nonfinite inputs before writing.
;;; E2M1 values are 0, 0.5, 1, 1.5, 2, 3, 4, 6 and negatives.
;;; No NVFP4 quantizer is exported; NVFP4 kernels are dequantization and
;;; fused dot only (v128_nvfp4_dequant_f32, v128_nvfp4_dot_f32).
;;; Callers needing NVFP4 quantization must use another path; this module
;;; never promises an NVFP4 encoder.
;;; MXFP4 scales are powers of two 2^(code-127) with code in [0, 254].
;;; NVFP4 block scales are FP8 E4M3FN codes in [0, 126] times one positive
;;; finite tensor macro scale. Even lanes use the low nibble, odd lanes the
;;; high nibble.
;;; Fused dots widen every f32 E2M1 and activation lane to f64 before the
;;; multiply add and apply the block scale once in f64. For MXFP4 the vector
;;; path applies once per 32 elements (eight exact f64 product groups of four
;;; lanes, each group reduced in scalar f64) while the
;;; scalar path applies once per 16 elements (two 16 chunks each scaled
;;; separately, same error bound). For NVFP4 that is once per 16 elements in
;;; both paths. The wide path widens lanes to f64 pairs in vector registers
;;; and uses f64 FMA with scalar reduction; no f32 accumulation remains,
;;; so 1e38 lanes do not overflow to Inf, [1e8, -1e8, 1] stays exact, and
;;; the wide path matches the scalar f64 oracle for finite inputs within
;;; an honest bound (next sentences). For finite activations the exact dot
;;; error satisfies |got - exact| <= n * 2^-52 * S, where S =
;;; sum(|E2M1 * activation * block_scale|) over n elements, u = 2^-53 per
;;; rounding, and n * 2^-52 * S is the honest bound for this reduction
;;; depth. The 4 lane tree sums in different orders, so bit exact equality
;;; cannot be promised under cancellation: with n = 32 unit weights and
;;; lanes 2^100, -2^100, 1 the scalar sequential sum returns 1 while the
;;; tree sum returns 0, and both lie within the bound above because S is
;;; about 2^101. Callers must test against the bound, not against bit
;;; equality, for such cancellations. The numerical contract assumes DAZ
;;; and FTZ are off (MXCSR DAZ=0 FTZ=0, IEEE default): denormal inputs are
;;; processed per IEEE 754 without flushing, and callers that enable DAZ
;;; or FTZ must not expect bit-identical results.
;;; NaN scale contract (identical wide and scalar, even for n = 0):
;;; reserved scale codes (MX 255, NV 127..255), and any macro scale that
;;; is NaN, Inf, zero or negative are rejected with -1 before any write,
;;; using integer bit checks that raise no floating point flags (sign bit
;;; 0x80000000 set, bits == 0, or exponent 0xff via mask 0x7f800000), so
;;; DAZ and FTZ cannot change the decision and denormals never set
;;; FE_UNDERFLOW. Scales therefore never propagate a NaN; this CPU
;;; contract rejects instead of propagating, which is intentional.
;;; Activation contract for fused dots (not scales): dots first classify
;;; activations as pure vectors (four-lane integer max of absolute bits,
;;; or scalar bits, no nibble load) with integer bitops
;;; (abs bits > 0x7f800000 is NaN including signaling NaN,
;;; == 0x7f800000 is Inf), so the classification raises no FP flags
;;; itself. Only if an activation has exponent 255 or the dot result is
;;; non-finite does the exact scalar classifier run, checking BOTH the
;;; nibble and the NV block scale. Values are canonical f64: any NaN
;;; activation gives QNaN 0x7FF8000000000000; an Inf activation with an
;;; effective zero weight (nibble 0 or 8, or NV block scale code 0) gives
;;; QNaN; both +Inf and -Inf effective products (nonzero effective weight,
;;; product sign from weight, scale and activation) gives QNaN; only +Inf
;;; products gives +Inf 0x7FF0000000000000; only -Inf products gives
;;; -Inf 0xFFF0000000000000. All five propagation cases raise no
;;; FE_INVALID (and no other flag) in both wide and scalar paths, so
;;; feenableexcept (FE_INVALID) never traps here. A single Inf with a
;;; nonzero effective weight therefore gives Inf, not NaN; mixed NaN with
;;; +Inf and -Inf gives NaN with no trap. Finite activations skip the
;;; classifier and follow IEEE f64 (overflow only if the exact sum
;;; overflows f64).
;;; Vector E2M1 decode reads a 16 entry const LUT (64 bytes) in rodata.
;;; LUT entries are exact f32 bits in nibble order. MXFP4 and NVFP4 dequant
;;; share one fp4-decode32 helper, which decodes each 32 element tile from
;;; 16 packed byte loads and 32 LUT reads; eight four-lane loads and
;;; multiply stores then do 32 lanes of work in the caller. The scale
;;; leaves and that shared decode helper are scalar calls around the vector
;;; arithmetic. Dot groups widen four lanes to f64 pairs and use one-rounding f64
;;; FMA (exact for these 24 bit operands) before scalar reduction, so no f32
;;; product can overflow.
;;; Scalar fallbacks decode E2M1 with the branch tree fp4-e2m1 (not the
;;; rodata LUT); values are identical to LUT entries but no table load is
;;; used on scalar paths.
;;; SSE2 and NEON are architectural baselines, so dispatch is stateless:
;;; v128_fp4_init returns the host decision (1 only for off == 0, so init(2)
;;; and init(-1) both select scalar) and v128_fp4_has_simd reports baseline
;;; capability, never stored state. Hosts honor ALIEN_NO_SIMD=1 by compiling
;;; the scalar mirror, which replaces only these same-signature vector call
;;; sites: fp4-abs-vector by fp4-abs-scalar,
;;; fp4-dequant-mx-vector by fp4-dequant-mx-scalar,
;;; fp4-dequant-nv-vector by fp4-dequant-nv-scalar, fp4-has-nonfinite-vector
;;; by fp4-has-nonfinite-scalar, fp4-dot-vector-mx by fp4-dot-scalar-mx, and
;;; fp4-dot-vector-nv by fp4-dot-scalar-nv. This shipped .als has zero
;;; static-i64 and zero atomics; there is no mutable storage at all.
;;; NVFP4 dequant uses the scalar path at n = 16 even natively, and NVFP4
;;; dots below 32 use the scalar dot after the vector nonfinite scan, so tiny
;;; sizes never pay tile and prologue overhead. MXFP4 n is a multiple of 32,
;;; so nonzero MXFP4 sizes have no sub-tile case. The nonfinite scan always
;;; uses four lanes natively, including NVFP4 with n = 16. Large n uses
;;; four-lane dequant tiles and f64 dot groups.
;;; The quantizer keeps the genuine vector scans natively: a four-lane
;;; nonfinite pre-scan over the whole input, which refuses before any write,
;;; then a four-lane max-abs scan for each 32 element block. The mirror
;;; replaces both scans with their scalar bits twins. Vector zero constants
;;; use integer or f64 splats; runtime scale splats use v128-splat-f32.
;;; Portable v128 has no packed divide intrinsic, and staging four scalar
;;; divisions through a tile only to clamp them in a register measured slower
;;; than packing directly. Both arms therefore share fp4-encode-scalar, which
;;; divides, clamps to [-6, 6], and packs each nibble pair without a tile
;;; round trip. The scans supply the measured quant speedup while the shared
;;; encoder keeps both arms bitwise identical by construction. A zero peak
;;; uses scale one, so an all -0.0 block packs as 0x88 bytes. The scan loops
;;; run on full four-lane multiples with a scalar tail, while dequant and
;;; dot leaves handle a 16 element NVFP4 remainder with scalar block code.
;;; Neither form reads past a guard page.
;;; On AArch64, validation strips only the top address byte and bounds
;;; endpoints by 2^56; memory accesses keep the original tagged pointers and
;;; rely on hardware TBI. Differently tagged aliases of one range overlap (1),
;;; and an untagged null base reports overlap (fail closed); kernels still
;;; refuse null bases through the non-null pointer rule, including for n = 0.
;;; x86-64 keeps full unsigned 64-bit validation, including synthetic high
;;; spans. Untagged null is 0 and no validated AArch64 endpoint crosses 2^56.
;;; Performance note: four lanes of SSE2/NEON do less per instruction than the
;;; wider twins; unpinned scalar-over-vector ratios are reported per round in
;;; the commit message, never promised here.


;; Shared leaves occur once; the selected address policy completes the module.
(def v128-quant-fp4-common ()
  '(
;; E2M1 to f32 bits in nibble order, including negative zero 0x80000000.
(const-table FP4_LUT (array u32 16)
    (0x00000000 0x3F000000 0x3F800000 0x3FC00000 0x40000000 0x40400000 0x40800000 0x40C00000 0x80000000 0xBF000000
    0xBF800000 0xBFC00000 0xC0000000 0xC0400000 0xC0800000 0xC0C00000))

;; Construct a caller-owned dispatch token. Any nonzero off selects scalar.
(def v128_fp4_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Both targets have baseline SIMD; only presence is reported, never state.
(def v128_fp4_has_simd () -> i64
  (return 1))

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

;; Integer four-lane max never executes FP arithmetic on subnormals or
;; signaling NaNs. A maximum at or above the Inf bits triggers a raw scalar
;; rescan, because the unsigned maximum has lost the sign and position of
;; the first nonfinite lane. The quantizer's earlier pre-scan means it never
;; reaches this rescan, but the helper keeps the scalar contract on its own.
(def- fp4-abs-vector ((x (ptr f32)) (off i64) (n i64)) -> f32
  (local-buf tile 16)
  (let ((i i64 0) (best i64 0))
    (let ((mx v128 (v128-splat-i32 0)))
      (while (<= (+ i 4) n)
        (set! mx (v128-i32x4-max mx
          (v128-i32x4-lshr (v128-i32x4-shl (load-v128-u8 x (+ off i)) 1) 1)))
        (set! i (+ i 4)))
      (put-v128! tile 0 mx))
    (let ((j i64 0))
      (while (< j 4)
        (let ((u i64 (load-u32 tile (* j 4))))
          (if (> u best) (set! best u)))
        (set! j (+ j 1))))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 x (+ off i))))
             (a i64 (bit-and u 2147483647)))
        (if (>= a 2139095040) (return (bits->f32 u)))
        (if (> a best) (set! best a)))
      (set! i (+ i 1)))
    (if (>= best 2139095040) (return (call-leaf fp4-abs-scalar x off n)))
    (return (bits->f32 best))))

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

;; Normalize, clamp and pack one MXFP4 block in scalar f32. Both arms use
;; this encoder, because v128 has no packed divide and a tile round trip
;; around scalar divisions measured slower than packing each pair directly.
(def- fp4-encode-scalar ((dst (ptr u8 mut)) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((lo i64 0) (hi i64 0))
        (if (= (f32-ne s 0.0) 1)
          (progn
            (set! lo (call-leaf fp4-norm-code (f32-min 6.0 (f32-max -6.0 (f32/ (ptr-load-f32 x (+ off i)) s)))))
                        (if (< (+ i 1) n) (set! hi (call-leaf fp4-norm-code (f32-min 6.0 (f32-max -6.0 (f32/
              (ptr-load-f32 x (+ off (+ i 1))) s))))))))
        (ptr-put-u8! dst (shr (+ off i) 1) (bit-or lo (shl hi 4))))
      (set! i (+ i 2)))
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

;; Decode 32 packed E2M1 nibbles into a caller-owned 128 byte tile, even
;; lanes from low nibbles and odd lanes from high nibbles. MXFP4 and NVFP4
;; dequant share this one copy; their vector scaling differs, decoding does not.
(def- fp4-decode32 ((tile (slice u8 mut)) (q (ptr u8)) (base i64)) -> i64
                (let* ((b0 i64 (ptr-load-u8 q base)) (b1 i64 (ptr-load-u8 q (+ base 1))) (b2 i64 (ptr-load-u8 q (+ base
          2))) (b3 i64 (ptr-load-u8 q (+ base 3))) (b4 i64 (ptr-load-u8 q (+ base 4))) (b5 i64 (ptr-load-u8 q (+ base
          5))) (b6 i64 (ptr-load-u8 q (+ base 6))) (b7 i64 (ptr-load-u8 q (+ base 7))) (b8 i64 (ptr-load-u8 q (+ base
          8))) (b9 i64 (ptr-load-u8 q (+ base 9))) (b10 i64 (ptr-load-u8 q (+ base 10))) (b11 i64 (ptr-load-u8 q (+ base
          11))) (b12 i64 (ptr-load-u8 q (+ base 12))) (b13 i64 (ptr-load-u8 q (+ base 13))) (b14 i64 (ptr-load-u8 q (+
          base 14))) (b15 i64 (ptr-load-u8 q (+ base 15))))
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
  (return 0))

;; MXFP4 vector dequant: shared 32 lane decode, then one scale splat.
;; A remainder below 32 cannot occur for valid MXFP4 n, but the leaf keeps
;; its scalar remainder so it stays correct for any block multiple it is given.
(def- fp4-dequant-mx-vector ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> i64
  (local-buf tile 128)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale f32 (call-leaf fp4-mx-scale-f32 (ptr-load-u8 s (shr (+ off i) 5))))
             (base i64 (shr (+ off i) 1)))
        (call-leaf fp4-decode32 tile q base)
        (let ((sv v128 (v128-splat-f32 scale)))
          (put-v128-f32! dst (+ off i) (v128-f32x4-mul (load-v128-f32 tile 0) sv))
          (put-v128-f32! dst (+ off (+ i 4)) (v128-f32x4-mul (load-v128-f32 tile 16) sv))
          (put-v128-f32! dst (+ off (+ i 8)) (v128-f32x4-mul (load-v128-f32 tile 32) sv))
          (put-v128-f32! dst (+ off (+ i 12)) (v128-f32x4-mul (load-v128-f32 tile 48) sv))
          (put-v128-f32! dst (+ off (+ i 16)) (v128-f32x4-mul (load-v128-f32 tile 64) sv))
          (put-v128-f32! dst (+ off (+ i 20)) (v128-f32x4-mul (load-v128-f32 tile 80) sv))
          (put-v128-f32! dst (+ off (+ i 24)) (v128-f32x4-mul (load-v128-f32 tile 96) sv))
          (put-v128-f32! dst (+ off (+ i 28)) (v128-f32x4-mul (load-v128-f32 tile 112) sv))))
      (set! i (+ i 32)))
    (if (< i n) (call-leaf fp4-dequant-mx-scalar dst q s (+ off i) (- n i)))
    (return 0)))

;; NVFP4 vector form; the exact E2M1 times E4M3 product is scaled once by macro.
(def- fp4-dequant-nv-vector ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> i64
  (local-buf tile 128)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale0 f32 (call-leaf fp4-e4m3-f32 (ptr-load-u8 s (shr (+ off i) 4))))
             (scale1 f32 (call-leaf fp4-e4m3-f32 (ptr-load-u8 s (shr (+ off (+ i 16)) 4))))
             (base i64 (shr (+ off i) 1)))
        (call-leaf fp4-decode32 tile q base)
        (let ((sm v128 (v128-splat-f32 macro)) (s0 v128 (v128-splat-f32 scale0)) (s1 v128 (v128-splat-f32 scale1)))
          (put-v128-f32! dst (+ off i)
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 0) s0) sm))
          (put-v128-f32! dst (+ off (+ i 4))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 16) s0) sm))
          (put-v128-f32! dst (+ off (+ i 8))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 32) s0) sm))
          (put-v128-f32! dst (+ off (+ i 12))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 48) s0) sm))
          (put-v128-f32! dst (+ off (+ i 16))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 64) s1) sm))
          (put-v128-f32! dst (+ off (+ i 20))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 80) s1) sm))
          (put-v128-f32! dst (+ off (+ i 24))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 96) s1) sm))
          (put-v128-f32! dst (+ off (+ i 28))
            (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 tile 112) s1) sm))))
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
;; Integer four-lane max of absolute bits, no nibble load and no FP flags.
;; Any nonfinite maximum returns 1; callers run the exact scalar classifier.
(def- fp4-has-nonfinite-vector ((act (ptr f32)) (off i64) (n i64)) -> i64
  (local-buf tile 16)
  (let ((i i64 0))
    (let ((mx v128 (v128-splat-i32 0)))
      (while (<= (+ i 4) n)
        (set! mx (v128-i32x4-max mx
          (v128-i32x4-lshr (v128-i32x4-shl (load-v128-u8 act (+ off i)) 1) 1)))
        (set! i (+ i 4)))
      (put-v128! tile 0 mx))
    (let ((j i64 0))
      (while (< j 4)
        (if (>= (load-u32 tile (* j 4)) 2139095040) (return 1))
        (set! j (+ j 1))))
    (while (< i n)
      (if (>= (bit-and (f32->bits (ptr-load-f32 act (+ off i))) 2147483647) 2139095040) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; True when the f64 result bits are non-finite (Inf or NaN).
(def- fp4-f64-nonfinite-p ((r f64)) -> i64
  (return (if (>= (bit-and (f64->bits r) 9223372036854775807) 9218868437227405312) 1 0)))

;; Exact MXFP4 special-value classifier; 0 means finite, 1 NaN, 2 +Inf, 3 -Inf.
(def- fp4-classify-mx ((act (ptr f32)) (q (ptr u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0) (has-pos i64 0) (has-neg i64 0))
    (while (< i n)
            (let* ((u i64 (f32->bits (ptr-load-f32 act (+ off i)))) (a i64 (bit-and u 2147483647)) (code i64 (call-leaf
        fp4-nibble q (+ off i))))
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
            (let* ((u i64 (f32->bits (ptr-load-f32 act (+ off i)))) (a i64 (bit-and u 2147483647)) (code i64 (call-leaf
        fp4-nibble q (+ off i))) (scode i64 (ptr-load-u8 s (shr (+ off i) 4))))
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

;; Four lanes of exact f64 products, reduced to one scalar. Each lane is
;; widened before the multiply, and one FMA rounding per lane is exact for
;; these 24 bit operands, so no f32 product can overflow.
(def- fp4-dot4 ((act (ptr f32)) (q (ptr u8)) (aoff i64) (e i64)) -> f64
  (local-buf tile 16)
  (local-buf fbuf 32)
  (let* ((b0 i64 (ptr-load-u8 q (shr (+ aoff e) 1))) (b1 i64 (ptr-load-u8 q (+ (shr (+ aoff e) 1) 1))))
    (put-f32! tile 0 (bits->f32 (table-ref FP4_LUT (bit-and b0 15))))
    (put-f32! tile 4 (bits->f32 (table-ref FP4_LUT (shr b0 4))))
    (put-f32! tile 8 (bits->f32 (table-ref FP4_LUT (bit-and b1 15))))
    (put-f32! tile 12 (bits->f32 (table-ref FP4_LUT (shr b1 4))))
    (let* ((wv v128 (load-v128-f32 tile 0)) (av v128 (load-v128-f32 act (+ aoff e))) (z v128 (v128-splat-f64 0.0))
           (w01 v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (v128-extract-f32 wv 0))) (v128-splat-f64 (f32->f64 (v128-extract-f32 wv 1)))))
           (a01 v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (v128-extract-f32 av 0))) (v128-splat-f64 (f32->f64 (v128-extract-f32 av 1)))))
           (w23 v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (v128-extract-f32 wv 2))) (v128-splat-f64 (f32->f64 (v128-extract-f32 wv 3)))))
           (a23 v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (v128-extract-f32 av 2))) (v128-splat-f64 (f32->f64 (v128-extract-f32 av 3))))))
      (put-v128! fbuf 0 (v128-fma-f64 z w01 a01))
      (put-v128! fbuf 16 (v128-fma-f64 z w23 a23))))
  (return (f64+ (f64+ (load-f64 fbuf 0) (load-f64 fbuf 8)) (f64+ (load-f64 fbuf 16) (load-f64 fbuf 24)))))

;; Vector MXFP4 fused dot, widened to f64 and scaling each 32 block once in f64.
(def- fp4-dot-vector-mx ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (off i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (<= (+ i 32) n)
      (let* ((scale f64 (call-leaf fp4-mx-scale-f64 (ptr-load-u8 s (shr (+ off i) 5)))) (part f64 0.0) (j i64 0))
        (while (< j 32)
          (set! part (f64+ part (call-leaf fp4-dot4 act q (+ off i) j)))
          (set! j (+ j 4)))
        (set! total (f64+ total (f64* part scale))))
      (set! i (+ i 32)))
    (if (< i n) (set! total (f64+ total (call-leaf fp4-dot-scalar-mx act q s (+ off i) (- n i)))))
    (return total)))

;; Vector NVFP4 fused dot: two 16 lane halves per 32 elements, each widened
;; to f64 and scaled once in f64, with a scalar tail for the remainder.
(def- fp4-dot-vector-nv ((act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (macro f32) (off i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0) (macro64 f64 (f32->f64 macro)))
    (while (<= (+ i 32) n)
      (let* ((scale0 f64 (f64* (call-leaf fp4-e4m3-f64 (ptr-load-u8 s (shr (+ off i) 4))) macro64))
             (scale1 f64 (f64* (call-leaf fp4-e4m3-f64 (ptr-load-u8 s (shr (+ off (+ i 16)) 4))) macro64))
             (part0 f64 0.0) (part1 f64 0.0) (j i64 0))
        (while (< j 16)
          (set! part0 (f64+ part0 (call-leaf fp4-dot4 act q (+ off i) j)))
          (set! part1 (f64+ part1 (call-leaf fp4-dot4 act q (+ off (+ i 16)) j)))
          (set! j (+ j 4)))
        (set! total (f64+ total (f64* part0 scale0)))
        (set! total (f64+ total (f64* part1 scale1))))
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
(def v128_mxfp4_dequant_f32 ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? q) (ptr-null? s) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (or (= (call-leaf v128_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr s) (shr n 5)) 1)) (return -1))
  (if (= (call-leaf fp4-check-mx-scales s (shr n 5)) -1) (return -1))
  (if (= n 0) (return 0))
  (if (< n 32) (return (call-leaf fp4-dequant-mx-scalar dst q s 0 n)))
  (return (call-leaf fp4-dequant-mx-vector dst q s 0 n)))

;; Expand NVFP4 nibbles with one E4M3 scale per 16 elements and one macro scale.
(def v128_nvfp4_dequant_f32 ((dst (ptr f32 mut)) (q (ptr u8)) (s (ptr u8)) (macro (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? q) (ptr-null? s) (ptr-null? macro) (< n 0) (> n 1073741824) (not (= (bit-and n
  15) 0))) (return -1))
  (if (or (= (call-leaf v128_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr s) (shr n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr dst) (* n 4) (ptr-addr macro) 4) 1)) (return -1))
  (if (= (call-leaf fp4-dot-valid-macro macro) -1) (return -1))
  (if (= (call-leaf fp4-check-nv-scales s (shr n 4)) -1) (return -1))
  (if (= n 0) (return 0))
  (let ((m f32 (ptr-load-f32 macro 0)))
    (if (< n 32) (return (call-leaf fp4-dequant-nv-scalar dst q s m 0 n)))
    (return (call-leaf fp4-dequant-nv-vector dst q s m 0 n))))

;; Fused MXFP4 dequantize and dot over n elements, with result in out.
(def v128_mxfp4_dot_f32 ((out (ptr f64 mut)) (act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (n i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? act) (ptr-null? q) (ptr-null? s) (< n 0) (> n 1073741824) (not (= (bit-and n 31)
  0))) (return -1))
  (if (or (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr act) (* n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr s) (shr n 5)) 1)) (return -1))
  (if (= (call-leaf fp4-check-mx-scales s (shr n 5)) -1) (return -1))
  (if (= n 0) (progn (ptr-put-f64! out 0 0.0) (return 0)))
  (let ((has i64 (call-leaf fp4-has-nonfinite-vector act 0 n)))
    (if (= has 1) (progn (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result (call-leaf fp4-classify-mx act q 0 n)))
      (return 0))))
  (let ((r f64 (if (< n 32) (call-leaf fp4-dot-scalar-mx act q s 0 n) (call-leaf
    fp4-dot-vector-mx act q s 0 n))))
  (if (= (call-leaf fp4-f64-nonfinite-p r) 1)
    (let ((cls i64 (call-leaf fp4-classify-mx act q 0 n)))
      (if (not (= cls 0)) (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result cls)) (ptr-put-f64! out 0 r)))
    (ptr-put-f64! out 0 r)))
  (return 0))

;; Fused NVFP4 dequantize and dot over n elements, with result in out.
(def v128_nvfp4_dot_f32 ((out (ptr f64 mut)) (act (ptr f32)) (q (ptr u8)) (s (ptr u8)) (macro (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? act) (ptr-null? q) (ptr-null? s) (ptr-null? macro) (< n 0) (> n 1073741824) (not
  (= (bit-and n 15) 0))) (return -1))
  (if (or (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr act) (* n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr q) (shr n 1)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr s) (shr n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr out) 8 (ptr-addr macro) 4) 1)) (return -1))
  (if (= (call-leaf fp4-dot-valid-macro macro) -1) (return -1))
  (if (= (call-leaf fp4-check-nv-scales s (shr n 4)) -1) (return -1))
  (if (= n 0) (progn (ptr-put-f64! out 0 0.0) (return 0)))
  (let ((has i64 (call-leaf fp4-has-nonfinite-vector act 0 n)))
    (if (= has 1) (progn (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result (call-leaf fp4-classify-nv act q s 0
      n))) (return 0))))
  (let ((m f32 (ptr-load-f32 macro 0)))
    (let ((r f64 (if (< n 32) (call-leaf fp4-dot-scalar-nv act q s m 0 n) (call-leaf
      fp4-dot-vector-nv act q s m 0 n))))
      (if (= (call-leaf fp4-f64-nonfinite-p r) 1)
        (let ((cls i64 (call-leaf fp4-classify-nv act q s 0 n)))
          (if (not (= cls 0)) (ptr-put-f64! out 0 (call-leaf fp4-nonfinite-result cls)) (ptr-put-f64! out 0 r)))
        (ptr-put-f64! out 0 r))))
  (return 0))

;; Pack MXFP4 nibbles with one E8M0 scale per 32 elements, ties to even.
(def v128_mxfp4_quant_f32 ((q (ptr u8 mut)) (s (ptr u8 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? q) (ptr-null? s) (ptr-null? x) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (or (= (call-leaf v128_fp4_check_overlap (ptr-addr q) (shr n 1) (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr s) (shr n 5) (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v128_fp4_check_overlap (ptr-addr s) (shr n 5) (ptr-addr q) (shr n 1)) 1)) (return -1))
  (if (= n 0) (return 0))
  ;; Vector classifier pre-scan natively, scalar bits scan in the mirror;
  ;; a nonfinite peak is reported through the scalar rescan without FP flags.
  (if (= (call-leaf fp4-has-nonfinite-vector x 0 n) 1) (return -1))
  (let ((i i64 0))
    (while (< i n)
      ;; One zero check per block; all-zero blocks encode with scale one so
      ;; zeros under DAZ still give nibble 0 or 8 without 0 divided by a
      ;; subnormal scale (which would give 0xf plus FE_INVALID).
      (let* ((peak f32 (call-leaf fp4-abs-vector x i 32))
             (code i64 (call-leaf fp4-mx-code peak))
             (scale f32 (if (= (f32->bits peak) 0) 1.0 (call-leaf fp4-mx-scale-f32 code))))
        (ptr-put-u8! s (shr i 5) code)
        (call-leaf fp4-encode-scalar q x i 32 scale))
      (set! i (+ i 32)))
    (return 0)))
  ))

;; x86-64 retains unsigned 64-bit validation, including synthetic high spans.
(def v128-quant-fp4-x64-policy ()
  '(
;; Return 1 for overlap or unsigned endpoint wrap, 0 for disjoint empty ranges.
(def v128_fp4_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))
  ))

;; AArch64 strips only the top byte for validation, never for memory access.
;; An untagged null base reports overlap (fail closed); endpoints stay in 2^56.
(def v128-quant-fp4-a64-policy ()
  '(
;; Strip tags before null, endpoint and overlap checks. A half-open endpoint
;; may equal 2^56, but neither range may cross into its tag byte.
(def v128_fp4_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((x u64 (bit-and a 0x00ffffffffffffff)) (y u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= x 0) (= y 0)) (return 1))
    (if (or (u> an (- 72057594037927936 x)) (u> bn (- 72057594037927936 y))) (return 1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (and (u< x (+ y bn)) (u< y (+ x an))) 1 0))))
  ))

;; Select the x86-64 address policy alongside the shared arithmetic leaves.
(def v128-quant-fp4-x64 () (append (v128-quant-fp4-common) (v128-quant-fp4-x64-policy)))
;; Select the AArch64 address policy alongside the same arithmetic leaves.
(def v128-quant-fp4-a64 () (append (v128-quant-fp4-common) (v128-quant-fp4-a64-policy)))
