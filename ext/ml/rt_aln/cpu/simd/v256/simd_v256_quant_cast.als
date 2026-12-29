;;; Freestanding AVX2+FMA3 row quantization; build with --allow-fp-simd.
;;; Destination first. Every pointer must be non-null, including for n = 0;
;;; callers provide n elements (ceil(n/2) bytes for INT4). No alignment
;;; required. All dimensions are in [0, 2^30]. Overlapping byte ranges are
;;; rejected, except decoders allow src/scale overlap. Quantizers reject
;;; nonfinite inputs before writing. Zero rows have scale +0; positive
;;; scales that underflow are floored to the least f32 subnormal.
;;; Codes use f32 division x / scale, saturation and rounding to nearest,
;;; ties to even. That is the exact documented contract: the scalar
;;; fallback and the scalar tail of every wide loop use the same f32
;;; division, so full 8-lane blocks and tails agree bit for bit and match
;;; simd_v512_quant_cast.als and its scalar fallback. No reciprocal is
;;; ever formed, so x / scale never overflows on 0 < scale <= 2^-128 and
;;; never raises FE_OVERFLOW under a live trap.
;;; This module is not bit-compatible with compat_tensor_quant.aln.
;;; QUANT_PACK_S there returns scale 1.0 for a zero row; this module
;;; returns +0.0. QD_QUANTIZE ggml_q8_0 there multiplies by the rounded
;;; f32 reciprocal of the scale and rounds halves away from zero, writes
;;; zero codes when the scale is positive and at most 2^-128, and refuses a
;;; block whose f16 scale is infinite. This module divides, rounds halves
;;; to even, keeps the codes, and stores the infinite f16 scale.
;;; Q8_0 codes use the same division contract from a raw stack tile.
;;; Q8_0 is 34 bytes per 32 values: little-endian f16 scale then signed
;;; bytes. Its codes use the original f32 scale; stored f16 can underflow
;;; or overflow. INT4 uses bias 8, even lane in low nibble, odd lane in
;;; high nibble, [-7,7].
;;; Division is exact scalar f32 division per lane (Typed Alien-S lacks a
;;; 256-bit divide yet), matching simd_v512_quant_cast bit for bit (not
;;; compat_tensor_quant), over full 8-lane blocks with a scalar tail, so no
;;; load or store ever leaves the declared span at either end. Short rows
;;; (n < 16) dispatch to the scalar path, except decoders which use the
;;; wide loop at n >= 8: the vector prologue costs more than it saves
;;; there. The threshold was measured as the break-even point for absmax,
;;; INT8 and INT4 (Q8_0's smallest input is 32 values).
;;; Dispatch respects ALIEN_NO_AVX2=1 through (cpu-has-avx2-fma); the
;;; caller must first call v256_quant_cast_init with off = 1 exactly when
;;; getenv("ALIEN_NO_AVX2") returns the string "1" (strcmp(v, "1") == 0),
;;; else off = 0. In particular ALIEN_NO_AVX2=0 keeps AVX2 and unset keeps
;;; AVX2; only the exact value "1" forces scalar. The probe runs
;;; (cpu-features-init! off) once and returns the cached
;;; (cpu-has-avx2-fma) result. The compiler owns one private flag word per
;;; object (the CPU feature cache): it starts at 0, only the init leaf
;;; writes it, and its address never leaves that leaf. No heap, libc or
;;; live vectors at calls.
;;; Accuracy: every floating-point result is deterministic under
;;; FE_TONEAREST with a standard non-DAZ/non-FTZ MXCSR (DAZ and FTZ both
;;; 0). Row absmax itself is computed with unsigned integer magnitude
;;; comparison ((bits & 0x7fffffff) as u32, which preserves exact IEEE-754
;;; order for non-negative floats), so it is 100% immune to DAZ/FTZ and
;;; returns FLT_TRUE_MIN identically on both paths even with DAZ on.
;;; Integer bit preflights keep signaling NaNs out of all floating point
;;; arithmetic, so no spurious FE_INVALID, FE_OVERFLOW or FE_DIVBYZERO is
;;; raised under live traps. Wide-loop evidence is injected only into
;;; temporary test copies.

;; Probe the CPU once at startup and report the live AVX2+FMA result.
(def v256_quant_cast_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Report the actual guarded dispatch choice for callers and benchmark evidence.
(def v256_quant_cast_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Return 1 for overlap or unsigned endpoint wrap, 0 for disjoint empty
;; ranges. Empty ranges (length 0) never overlap and never wrap, even with
;; a high-bit base such as 0x8000000000000000.
(def v256_quant_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Scan raw absolute bits, returning the first NaN unchanged, including its sign.
(def- qc_abs_scalar ((x (ptr f32)) (off i64) (n i64)) -> f32
  (let ((i i64 0) (best i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 x (+ off i))))
             (a i64 (bit-and u 2147483647)))
        (if (> a 2139095040) (return (bits->f32 u)))
        (if (> a best) (set! best a)))
      (set! i (+ i 1)))
    (return (bits->f32 best))))

;; 0x7f7fffff - abs_bits has its sign bit set exactly for Inf/NaN.
;; A separate integer preflight keeps signaling NaNs out of all FP arithmetic.
;; The max itself is integer unsigned magnitude (v256-max-i32 on masked
;; bits, which equal unsigned order because the sign bit is cleared), so
;; denormals never flush under DAZ/FTZ.
(def- qc_abs_vector ((x (ptr f32)) (off i64) (n i64)) -> f32
  (attrs avx2-fma)
  (local-buf tile 32)
  (let ((i i64 0))
    (let ((bad i32x8 (v256-setzero-i256))
          (mask i32x8 (v256-set1-i32 2147483647))
          (ceiling i32x8 (v256-set1-i32 2139095039)))
      (while (<= (+ i 8) n)
        (let* ((v f32x8 (v256-loadu-f32 x (+ off i)))
               (mag i32x8 (v256-and-i256 (v256-cast-f32->i256 v) mask)))
          (set! bad (v256-or-i256 bad (v256-sub-i32 ceiling mag))))
        (set! i (+ i 8)))
      (if (not (= (v256-movemask-f32 (v256-cast-i256->f32 bad)) 0))
        (return (call-leaf qc_abs_scalar x off n))))
    (let ((j i64 0))
      (while (< (+ i j) n)
        (if (> (bit-and (f32->bits (ptr-load-f32 x (+ off (+ i j))))
                       2147483647)
               2139095040)
          (return (call-leaf qc_abs_scalar x off n)))
        (set! j (+ j 1))))
    (set! i 0)
    (let ((mx i32x8 (v256-setzero-i256))
          (mask i32x8 (v256-set1-i32 2147483647)))
      (while (<= (+ i 8) n)
        (let ((v f32x8 (v256-loadu-f32 x (+ off i))))
          (set! mx (v256-max-i32 mx (v256-and-i256 (v256-cast-f32->i256 v) mask))))
        (set! i (+ i 8)))
      (v256-storeu-f32 tile 0 (v256-cast-i256->f32 mx)))
    (let ((best i64 0) (j i64 0))
      (while (< j 8)
        (let ((u i64 (load-u32 tile (* j 4))))
          (if (> u best) (set! best u)))
        (set! j (+ j 1)))
      (while (< i n)
        (let ((u i64 (bit-and (f32->bits (ptr-load-f32 x (+ off i))) 2147483647)))
          (if (> u best) (set! best u)))
        (set! i (+ i 1)))
      (return (bits->f32 best)))))

;; Scalar IEEE nearest-even conversion for a finite, already saturated value.
(def- qc_rne ((u i64)) -> i64
  (let* ((a i64 (bit-and u 2147483647))
         (e i64 (- (bit-and (shr a 23) 255) 127)) (q i64 0))
    (if (< e -1) (return 0))
    (if (= e -1)
      (set! q (if (> a 1056964608) 1 0))
      (let* ((shift i64 (- 23 e))
             (sig i64 (bit-or 8388608 (bit-and a 8388607)))
             (rem i64 (bit-and sig (- (shl 1 shift) 1)))
             (half i64 (shl 1 (- shift 1))))
        (set! q (shr sig shift))
        (if (or (> rem half) (and (= rem half) (= (bit-and q 1) 1)))
          (set! q (+ q 1)))))
    (return (if (= (bit-and u 2147483648) 0) q (- 0 q)))))

;; Compute a positive row scale without losing an entire subnormal row to zero.
(def- qc_scale ((amax f32) (limit f32)) -> f32
  (let ((s f32 (f32/ amax limit)))
    (if (and (= (f32-eq s 0.0) 1) (= (f32-ne amax 0.0) 1))
      (return (bits->f32 1)))
    (return s)))

;; Saturated quotient of one lane under the documented division contract.
(def- qc_quot ((v f32) (s f32) (limit f32)) -> f32
  (if (= (f32-ne s 0.0) 0) (return 0.0))
  (return (f32-min limit (f32-max (f32- 0.0 limit) (f32/ v s)))))

;; Scalar codes, used also as the forced fallback and for the wide tail.
(def- qc_encode_scalar ((dst (ptr u8 mut)) (doff i64) (x (ptr f32))
                        (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! dst (+ doff i)
        (bit-and (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x (+ off i)) s 127.0)))
                 255))
      (set! i (+ i 1)))
    (return 0)))

;; Shared 8-lane divide tile for a nonzero scale; Typed Alien-S lacks a
;; 256-bit divide yet, so each lane does exact scalar f32 division.
;; Constant offsets keep stack provenance provable. The scale-zero check
;; lives in callers, once per block on the AVX2 path only.
(def- qc_tile8_nz ((tile (slice u8 mut)) (x (ptr f32)) (off i64) (s f32)) -> i64
  (put-f32! tile 0 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x off) s))))
  (put-f32! tile 4 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 1)) s))))
  (put-f32! tile 8 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 2)) s))))
  (put-f32! tile 12 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 3)) s))))
  (put-f32! tile 16 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 4)) s))))
  (put-f32! tile 20 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 5)) s))))
  (put-f32! tile 24 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 6)) s))))
  (put-f32! tile 28 (f32-min 127.0 (f32-max (f32- 0.0 127.0) (f32/ (ptr-load-f32 x (+ off 7)) s))))
  (return 0))

;; A call-free leaf writes its saturated tile to caller-owned storage.
;; The scale-zero check runs once per 8-lane tile, not once per lane.
(def- qc_quant_tile ((tile (slice u8 mut)) (x (ptr f32)) (off i64) (sb i64)) -> i64
  (let ((s f32 (bits->f32 sb)))
    (if (= (f32-ne s 0.0) 0)
      (progn (put-f32! tile 0 0.0) (put-f32! tile 4 0.0) (put-f32! tile 8 0.0) (put-f32! tile 12 0.0)
        (put-f32! tile 16 0.0) (put-f32! tile 20 0.0) (put-f32! tile 24 0.0) (put-f32! tile 28 0.0))
      (call-leaf qc_tile8_nz tile x off s)))
  (return 0))

;; Pack a dead vector tile; constant offsets keep stack provenance provable.
(def- qc_pack_tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64) (n i64)) -> i64
  (if (> n 0) (ptr-put-u8! dst off (bit-and (call-leaf qc_rne (load-u32 tile 0)) 255)))
  (if (> n 1) (ptr-put-u8! dst (+ off 1) (bit-and (call-leaf qc_rne (load-u32 tile 4)) 255)))
  (if (> n 2) (ptr-put-u8! dst (+ off 2) (bit-and (call-leaf qc_rne (load-u32 tile 8)) 255)))
  (if (> n 3) (ptr-put-u8! dst (+ off 3) (bit-and (call-leaf qc_rne (load-u32 tile 12)) 255)))
  (if (> n 4) (ptr-put-u8! dst (+ off 4) (bit-and (call-leaf qc_rne (load-u32 tile 16)) 255)))
  (if (> n 5) (ptr-put-u8! dst (+ off 5) (bit-and (call-leaf qc_rne (load-u32 tile 20)) 255)))
  (if (> n 6) (ptr-put-u8! dst (+ off 6) (bit-and (call-leaf qc_rne (load-u32 tile 24)) 255)))
  (if (> n 7) (ptr-put-u8! dst (+ off 7) (bit-and (call-leaf qc_rne (load-u32 tile 28)) 255)))
  (return 0))

;; Divide and saturate 8 f32 lanes, then pack the dead vector tile as signed bytes.
(def- qc_encode_vector ((dst (ptr u8 mut)) (doff i64) (x (ptr f32))
                        (off i64) (n i64) (s f32)) -> i64
  (local-buf tile 32)
  (let ((i i64 0) (sb i64 (f32->bits s)))
    (while (<= (+ i 8) n)
      (call-leaf qc_quant_tile tile x (+ off i) sb)
      (call-leaf qc_pack_tile tile dst (+ doff i) 8)
      (set! i (+ i 8)))
    (if (< i n) (call-leaf qc_encode_scalar dst (+ doff i) x (+ off i) (- n i) s))
    (return 0)))

;; Subnormal scales can overshoot seven; clamp each code before combining nibbles.
(def- qc_put4_pair ((dst (ptr u8 mut)) (off i64) (lo i64) (hi i64)) -> i64
  (let ((a i64 (call-leaf qc_rne lo)) (b i64 (call-leaf qc_rne hi)))
    (set! a (cond ((> a 7) 7) ((< a -7) -7) (t a)))
    (set! b (cond ((> b 7) 7) ((< b -7) -7) (t b)))
    (ptr-put-u8! dst off (bit-or (+ 8 a) (shl (+ 8 b) 4))))
  (return 0))

;; Constant offsets preserve stack provenance; an absent odd lane encodes zero.
(def- qc_pack4_tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64) (n i64)) -> i64
  (if (> n 0) (call-leaf qc_put4_pair dst off (load-u32 tile 0) (if (> n 1) (load-u32 tile 4) 0)))
  (if (> n 2) (call-leaf qc_put4_pair dst (+ off 1) (load-u32 tile 8) (if (> n 3) (load-u32 tile 12) 0)))
  (if (> n 4) (call-leaf qc_put4_pair dst (+ off 2) (load-u32 tile 16) (if (> n 5) (load-u32 tile 20) 0)))
  (if (> n 6) (call-leaf qc_put4_pair dst (+ off 3) (load-u32 tile 24) (if (> n 7) (load-u32 tile 28) 0)))
  (return 0))

;; Shared division is bounded by 127; the INT4 packer clamps each code to seven.
(def- qc_encode4_vector ((dst (ptr u8 mut)) (x (ptr f32)) (n i64) (s f32)) -> i64
  (local-buf tile 32)
  (let ((i i64 0) (sb i64 (f32->bits s)))
    (while (<= (+ i 8) n)
      (call-leaf qc_quant_tile tile x i sb)
      (call-leaf qc_pack4_tile tile dst (shr i 1) 8)
      (set! i (+ i 8)))
    (while (< i n)
      (let ((lo i64 8) (hi i64 8))
        (set! lo (+ 8 (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x i) s 7.0)))))
        (if (< (+ i 1) n)
          (set! hi (+ 8 (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x (+ i 1)) s 7.0))))))
        (ptr-put-u8! dst (shr i 1) (bit-or lo (shl hi 4))))
      (set! i (+ i 2)))
    (return 0)))

;; Decode one signed byte or biased nibble as an exactly representable f32.
(def- qc_code ((src (ptr u8)) (i i64) (i4 i64)) -> f32
  (let ((q i64 0))
    (if (= i4 1)
      (let ((b i64 (ptr-load-u8 src (shr i 1))))
        (set! q (- (bit-and (shr b (* (bit-and i 1) 4)) 15) 8)))
      (let ((b i64 (ptr-load-u8 src i))) (set! q (if (> b 127) (- b 256) b))))
    (return (i64->f32 q))))

;; Scalar dequantization, including signed -128 and all sixteen nibble patterns.
(def- qc_decode_scalar ((dst (ptr f32 mut)) (src (ptr u8)) (n i64) (s f32) (i4 i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (f32* (call-leaf qc_code src i i4) s))
      (set! i (+ i 1)))
    (return 0)))

;; Embed small code integers in an exact finite f32 mantissa, then remove the
;; shared bias and multiply eight lanes. Constant offsets preserve provenance.
(def- qc_decode_vector ((dst (ptr f32 mut)) (src (ptr u8)) (n i64) (s f32) (i4 i64)) -> i64
  (attrs avx2-fma)
  (local-buf tile 32)
  (local-buf sb 4)
  (let ((i i64 0))
    (put-f32! sb 0 s)
    (while (<= (+ i 8) n)
      (put-f32! tile 0
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (bit-and (ptr-load-u8 src (shr i 1)) 15)
              (bit-xor (ptr-load-u8 src i) 128)))))
      (put-f32! tile 4
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (shr (ptr-load-u8 src (shr i 1)) 4)
              (bit-xor (ptr-load-u8 src (+ i 1)) 128)))))
      (put-f32! tile 8
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 1)) 15)
              (bit-xor (ptr-load-u8 src (+ i 2)) 128)))))
      (put-f32! tile 12
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 1)) 4)
              (bit-xor (ptr-load-u8 src (+ i 3)) 128)))))
      (put-f32! tile 16
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 2)) 15)
              (bit-xor (ptr-load-u8 src (+ i 4)) 128)))))
      (put-f32! tile 20
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 2)) 4)
              (bit-xor (ptr-load-u8 src (+ i 5)) 128)))))
      (put-f32! tile 24
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 3)) 15)
              (bit-xor (ptr-load-u8 src (+ i 6)) 128)))))
      (put-f32! tile 28
        (bits->f32 (bit-or 1258291200
          (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 3)) 4)
              (bit-xor (ptr-load-u8 src (+ i 7)) 128)))))
      (let ((v f32x8 (v256-mul-f32
            (v256-sub-f32 (v256-loadu-f32 tile 0)
              (v256-cast-i256->f32 (v256-set1-i32 (if (= i4 1) 1258291208 1258291328))))
            (v256-cast-i256->f32 (v256-set1-i32 (load-u32 sb 0))))))
        (v256-storeu-f32 dst i v))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! dst i (f32* (call-leaf qc_code src i i4) s))
      (set! i (+ i 1)))
    (return 0)))

;; Validate shape and disjoint output, then write +0 for empty input or exact absmax.
;; Short rows go scalar; the vector prologue loses there.
(def v256_row_absmax_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (if (= (call-leaf v256_quant_check_overlap (ptr-addr dst) 4 (ptr-addr x) (* n 4)) 1) (return -1))
  (if (= n 0) (progn (ptr-put-f32! dst 0 0.0) (return 0)))
  (ptr-put-f32! dst 0
    (if (and (cpu-has-avx2-fma) (>= n 16)) (call-leaf qc_abs_vector x 0 n)
        (call-leaf qc_abs_scalar x 0 n)))
  (return 0))

;; Validate all three pairwise ranges before scanning or touching an empty row.
;; Short rows go scalar for the same break-even reason as absmax.
(def v256_quantize_row_i8 ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? scale) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (if (or (= (call-leaf v256_quant_check_overlap (ptr-addr dst) n (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v256_quant_check_overlap (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v256_quant_check_overlap (ptr-addr scale) 4 (ptr-addr dst) n) 1))
    (return -1))
  (if (= n 0) (progn (ptr-put-f32! scale 0 0.0) (return 0)))
  (let* ((a f32 (if (and (cpu-has-avx2-fma) (>= n 16)) (call-leaf qc_abs_vector x 0 n)
                    (call-leaf qc_abs_scalar x 0 n)))
         (s f32 0.0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 127.0))
    (if (and (cpu-has-avx2-fma) (>= n 16)) (call-leaf qc_encode_vector dst 0 x 0 n s)
        (call-leaf qc_encode_scalar dst 0 x 0 n s))
    (ptr-put-f32! scale 0 s)
    (return 0)))

;; Shared public dequantizer validation; scale must be finite and nonnegative.
;; -0.0 compares equal to 0.0 and is accepted; any negative nonzero (even the
;; least subnormal) is rejected. The check is a raw f32 < 0.0 test.
(def- qc_decode ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64) (i4 i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? src) (ptr-null? scale) (< n 0) (> n 1073741824)) (return -1))
  (let ((bytes i64 (if (= i4 1) (shr (+ n 1) 1) n)))
    (if (or (= (call-leaf v256_quant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) bytes) 1)
            (= (call-leaf v256_quant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr scale) 4) 1))
      (return -1)))
  (let ((s f32 (ptr-load-f32 scale 0)))
    (if (or (>= (bit-and (f32->bits s) 2147483647) 2139095040) (= (f32-lt s 0.0) 1)) (return -1))
    (if (= n 0) (return 0))
    (if (cpu-has-avx2-fma) (return (call-leaf qc_decode_vector dst src n s i4)))
    (return (call-leaf qc_decode_scalar dst src n s i4))))

;; Expand signed INT8 codes with one finite, nonnegative row scale.
(def v256_dequantize_row_i8 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 0)))

;; Expand adjacent biased INT4 nibbles, touching exactly ceil(n/2) source bytes.
(def v256_dequant_i4_sym_f32 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 1)))

;; Pure binary32-to-binary16 nearest-even conversion for a nonnegative finite scale.
(def- qc_half ((s f32)) -> i64
  (let* ((u i64 (f32->bits s)) (exp i64 (shr u 23))
         (frac i64 (bit-and u 8388607)) (sig i64 (bit-or frac 8388608))
         (shift i64 13) (base i64 0))
    (if (= exp 0) (return 0))
    (if (> exp 142) (return 31744))
    (if (< exp 102) (return 0))
    (if (< exp 113) (set! shift (- 126 exp)) (set! base (shl (- exp 112) 10)))
    (let* ((v i64 (shr (if (< exp 113) sig frac) shift))
           (rem i64 (bit-and sig (- (shl 1 shift) 1)))
           (half i64 (shl 1 (- shift 1))))
      (if (or (> rem half) (and (= rem half) (= (bit-and v 1) 1))) (set! v (+ v 1)))
      (return (+ base v)))))

;; Pack one Q8_0 block through the shared 8-lane tile path. The scale-zero
;; check runs once per 32-element block; the nonzero path reuses the shared
;; divide tile four times and the shared pack tile four times.
(def- qc_q8_vector ((dst (ptr u8 mut)) (b i64) (x (ptr f32)) (off i64) (s f32)) -> i64
  (local-buf q0 32)
  (local-buf q1 32)
  (local-buf q2 32)
  (local-buf q3 32)
  (let ((h i64 (call-leaf qc_half s)))
    (ptr-put-u8! dst b (bit-and h 255))
    (ptr-put-u8! dst (+ b 1) (shr h 8))
    (if (= (f32-ne s 0.0) 0)
      (progn (ptr-put-u8! dst (+ b 2) 0) (ptr-put-u8! dst (+ b 3) 0)
        (ptr-put-u8! dst (+ b 4) 0) (ptr-put-u8! dst (+ b 5) 0)
        (ptr-put-u8! dst (+ b 6) 0) (ptr-put-u8! dst (+ b 7) 0)
        (ptr-put-u8! dst (+ b 8) 0) (ptr-put-u8! dst (+ b 9) 0)
        (ptr-put-u8! dst (+ b 10) 0) (ptr-put-u8! dst (+ b 11) 0)
        (ptr-put-u8! dst (+ b 12) 0) (ptr-put-u8! dst (+ b 13) 0)
        (ptr-put-u8! dst (+ b 14) 0) (ptr-put-u8! dst (+ b 15) 0)
        (ptr-put-u8! dst (+ b 16) 0) (ptr-put-u8! dst (+ b 17) 0)
        (ptr-put-u8! dst (+ b 18) 0) (ptr-put-u8! dst (+ b 19) 0)
        (ptr-put-u8! dst (+ b 20) 0) (ptr-put-u8! dst (+ b 21) 0)
        (ptr-put-u8! dst (+ b 22) 0) (ptr-put-u8! dst (+ b 23) 0)
        (ptr-put-u8! dst (+ b 24) 0) (ptr-put-u8! dst (+ b 25) 0)
        (ptr-put-u8! dst (+ b 26) 0) (ptr-put-u8! dst (+ b 27) 0)
        (ptr-put-u8! dst (+ b 28) 0) (ptr-put-u8! dst (+ b 29) 0)
        (ptr-put-u8! dst (+ b 30) 0) (ptr-put-u8! dst (+ b 31) 0)
        (ptr-put-u8! dst (+ b 32) 0) (ptr-put-u8! dst (+ b 33) 0))
      (progn (call-leaf qc_tile8_nz q0 x off s)
        (call-leaf qc_tile8_nz q1 x (+ off 8) s)
        (call-leaf qc_tile8_nz q2 x (+ off 16) s)
        (call-leaf qc_tile8_nz q3 x (+ off 24) s)
        (call-leaf qc_pack_tile q0 dst (+ b 2) 8)
        (call-leaf qc_pack_tile q1 dst (+ b 10) 8)
        (call-leaf qc_pack_tile q2 dst (+ b 18) 8)
        (call-leaf qc_pack_tile q3 dst (+ b 26) 8)))
    (return 0)))

;; Preflight every block for nonfinite values, then pack f16 scales and 32 codes.
;; The vector tile reads exactly 32 floats per block, so a block that ends
;; exactly at a guard page faults on neither its start nor its end.
(def v256_pack_q8_0_blocks ((dst (ptr u8 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (= (call-leaf v256_quant_check_overlap (ptr-addr dst) (* (shr n 5) 34) (ptr-addr x) (* n 4)) 1) (return -1))
  (if (= n 0) (return 0))
  (let ((a f32 (call-leaf qc_abs_scalar x 0 n)))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1)))
  (let ((i i64 0) (b i64 0))
    (while (< i n)
      (let* ((a f32 (call-leaf qc_abs_scalar x i 32)) (s f32 (call-leaf qc_scale a 127.0)))
        (if (cpu-has-avx2-fma)
          (call-leaf qc_q8_vector dst b x i s)
          (let ((h i64 (call-leaf qc_half s)))
            (ptr-put-u8! dst b (bit-and h 255))
            (ptr-put-u8! dst (+ b 1) (shr h 8))
            (call-leaf qc_encode_scalar dst (+ b 2) x i 32 s))))
      (set! i (+ i 32))
      (set! b (+ b 34)))
    (return 0)))

;; Symmetric INT4 packer with a row scale and canonical zero high tail nibble (8).
;; Short rows go scalar at the same break-even threshold as INT8.
(def v256_pack_i4_sym ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? scale) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (let ((bytes i64 (shr (+ n 1) 1)))
    (if (or (= (call-leaf v256_quant_check_overlap (ptr-addr dst) bytes (ptr-addr x) (* n 4)) 1)
            (= (call-leaf v256_quant_check_overlap (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
            (= (call-leaf v256_quant_check_overlap (ptr-addr scale) 4 (ptr-addr dst) bytes) 1))
      (return -1)))
  (if (= n 0) (progn (ptr-put-f32! scale 0 0.0) (return 0)))
  (let* ((a f32 (if (and (cpu-has-avx2-fma) (>= n 16)) (call-leaf qc_abs_vector x 0 n)
                    (call-leaf qc_abs_scalar x 0 n)))
         (s f32 0.0) (i i64 0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 7.0))
    (if (and (cpu-has-avx2-fma) (>= n 16))
      (progn (call-leaf qc_encode4_vector dst x n s) (ptr-put-f32! scale 0 s) (return 0)))
    (while (< i n)
      (let ((lo i64 8) (hi i64 8))
        (set! lo (+ 8 (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x i) s 7.0)))))
        (if (< (+ i 1) n)
          (set! hi (+ 8 (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x (+ i 1)) s 7.0))))))
        (ptr-put-u8! dst (shr i 1) (bit-or lo (shl hi 4))))
      (set! i (+ i 2)))
    (ptr-put-f32! scale 0 s)
    (return 0)))
