;;; Freestanding AVX-512F+BW row quantization; build with --allow-fp-simd.
;;; Destination first. Every pointer must be non-null, including for n = 0;
;;; callers provide n elements (ceil(n/2) bytes for INT4). No alignment required.
;;; All dimensions are in [0, 2^30]. A wrapping endpoint is rejected before
;;; empty ranges are considered, and an output range must not overlap any
;;; other declared range; the read-only decode source and scale may overlap
;;; each other. Empty ranges otherwise overlap nothing, so empty calls may
;;; alias their operands.
;;; Quantizers reject nonfinite inputs before writing. Zero rows have scale +0;
;;; positive scales that underflow are floored to the least f32 subnormal.
;;; Codes use f32 division, saturation and rounding to nearest, ties to even.
;;; A decode scale is classified from its integer bits alone, so a signaling
;;; NaN scale can never signal: nonfinite and negative scales are rejected,
;;; while +0 and -0 are accepted; the result is a zero whose sign is the code
;;; sign times the scale sign.
;;; Q8_0 is 34 bytes per 32 values: little-endian f16 scale then signed bytes.
;;; Its codes use the original f32 scale; stored f16 can underflow or overflow.
;;; INT4 uses bias 8, even lane in low nibble, odd lane in high nibble, [-7,7].
;;; Floating-point scope: the numerical contract assumes the default IEEE-754
;;; environment, namely round to nearest with ties to even and FTZ and DAZ off,
;;; and callers that change the rounding mode or enable FTZ or DAZ must not
;;; expect bit-identical results. Floating-point exception flags are not part
;;; of the contract, so callers must not rely on sticky flags after a call;
;;; integer classification still keeps NaN, signaling NaN and Inf inputs out
;;; of every floating-point operation, while ordinary arithmetic on accepted
;;; values, such as a dequantized product that overflows to Inf, may set a
;;; flag or trap when the caller has enabled that trap.
;;; SIMD lacks lane-width conversions: bounded stack tiles bridge scalar packing.
;;; Small rows take the scalar path even with AVX-512, because a masked tile
;;; and its reductions have a fixed cost. The limits come from timings on an
;;; AMD EPYC 9D64: below 6 for INT4 decode, below 7 for INT8 decode, below 8 for
;;; row_absmax, below 9 for quantize_row_i8 and below 16 for INT4 packing. The
;;; first scan of Q8_0 is scalar below 64 elements, that is for one block.
;;; Dispatch respects ALIEN_NO_AVX512=1, and only that exact value disables
;;; AVX-512. No heap, libc or live vectors at calls.
;;; Wide-loop evidence is injected only into temporary test copies.

;; Report the actual guarded dispatch choice for callers and benchmark evidence.
(def v512_quant_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Return 1 for overlap or unsigned endpoint wrap, 0 for disjoint empty ranges.
(def v512_quant_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Scan raw absolute bits, returning the first NaN unchanged, including its sign.
(def- qc_abs_scalar ((x (ptr f32)) (off i64) (n i64)) -> f32
  (let ((i i64 0) (best i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 x (+ off i)))) (a i64 (bit-and u 2147483647)))
        (if (> a 2139095040) (return (bits->f32 u)))
        (if (> a best) (set! best a)))
      (set! i (+ i 1)))
    (return (bits->f32 best))))

;; 0x7f7fffff - abs_bits has its sign bit set exactly for Inf/NaN.
;; A separate integer preflight keeps signaling NaNs out of all FP arithmetic.
(def- qc_abs_vector ((x (ptr f32)) (off i64) (n i64)) -> f32
  (attrs avx512)
  (let ((i i64 0) (special f32 0.0) (best f32 0.0))
    (let ((bad i32x16 (v512-setzero-i512))
          (mag-mask i32x16 (v512-set1-i32 2147483647))
          (ceiling i32x16 (v512-set1-i32 2139095039)))
      (while (<= (+ i 16) n)
        (let* ((v f32x16 (v512-loadu-f32 x (+ off i)))
               (mag i32x16 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))
          (set! bad (v512-or-i512 bad (v512-sub-i32 ceiling mag))))
        (set! i (+ i 16)))
      (if (< i n)
        (let* ((v f32x16 (v512-maskz-loadu-f32 (- (shl 1 (- n i)) 1) x (+ off i)))
               (mag i32x16 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))
          (set! bad (v512-or-i512 bad (v512-sub-i32 ceiling mag)))))
      ;; Safe +1 for a special lane, -1 otherwise; reduce only once per row.
      (set! special (v512-reduce-max-f32
        (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216)
          (v512-xor-i512 (v512-and-i512 bad (v512-set1-i32 2147483648))
                         (v512-set1-i32 2147483648)))))))
    (if (= (f32-gt special 0.0) 1) (return (call-leaf qc_abs_scalar x off n)))
    (set! i 0)
    (let ((mx f32x16 (v512-setzero-f32)) (mag-mask i32x16 (v512-set1-i32 2147483647)))
      (while (<= (+ i 16) n)
        (let ((v f32x16 (v512-loadu-f32 x (+ off i))))
          (set! mx (v512-max-f32 mx
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))))
        (set! i (+ i 16)))
      (if (< i n)
        (let ((v f32x16 (v512-maskz-loadu-f32 (- (shl 1 (- n i)) 1) x (+ off i))))
          (set! mx (v512-max-f32 mx
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask))))))
      (set! best (v512-reduce-max-f32 mx)))
    (return best)))

(def- qc_abs_vector_long ((x (ptr f32)) (off i64) (n i64)) -> f32
  (attrs avx512)
  ;; Long rows (>= 4096): peel the first 16-lane tile and check between 4096-lane chunks so sNaN rows exit early
  ;; (Inf still delegates to qc_abs_scalar across the whole row to preserve NaN precedence).
  (let ((i i64 0) (special f32 0.0) (best f32 0.0))
    (let ((bad i32x16 (v512-setzero-i512))
          (mag-mask i32x16 (v512-set1-i32 2147483647))
          (ceiling i32x16 (v512-set1-i32 2139095039)))
      (let* ((v f32x16 (v512-loadu-f32 x off))
             (mag i32x16 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))
        (set! bad (v512-sub-i32 ceiling mag))
        (set! i 16)
        (if (= (f32-gt (v512-reduce-max-f32
                         (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216)
                           (v512-xor-i512 (v512-and-i512 bad (v512-set1-i32 2147483648))
                                          (v512-set1-i32 2147483648))))) 0.0) 1)
          (return (call-leaf qc_abs_scalar x off n))))
      (while (<= (+ i 16) n)
        (let ((chunk i64 (if (< (+ i 4096) n) (+ i 4096) n)))
          (while (<= (+ i 16) chunk)
            (let* ((v f32x16 (v512-loadu-f32 x (+ off i)))
                   (mag i32x16 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))
              (set! bad (v512-or-i512 bad (v512-sub-i32 ceiling mag))))
            (set! i (+ i 16)))
          (if (< i n)
            (if (= (f32-gt (v512-reduce-max-f32
                             (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216)
                               (v512-xor-i512 (v512-and-i512 bad (v512-set1-i32 2147483648))
                                              (v512-set1-i32 2147483648))))) 0.0) 1)
              (return (call-leaf qc_abs_scalar x off n))))))
      (if (< i n)
        (let* ((v f32x16 (v512-maskz-loadu-f32 (- (shl 1 (- n i)) 1) x (+ off i)))
               (mag i32x16 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask)))
          (set! bad (v512-or-i512 bad (v512-sub-i32 ceiling mag)))))
      (set! special (v512-reduce-max-f32
        (v512-cast-i512->f32 (v512-or-i512 (v512-set1-i32 1065353216)
          (v512-xor-i512 (v512-and-i512 bad (v512-set1-i32 2147483648))
                         (v512-set1-i32 2147483648)))))))
    (if (= (f32-gt special 0.0) 1) (return (call-leaf qc_abs_scalar x off n)))
    (set! i 0)
    (let ((mx0 f32x16 (v512-setzero-f32)) (mx1 f32x16 (v512-setzero-f32))
          (mag-mask i32x16 (v512-set1-i32 2147483647)))
      (while (<= (+ i 32) n)
        (let ((v0 f32x16 (v512-loadu-f32 x (+ off i)))
              (v1 f32x16 (v512-loadu-f32 x (+ (+ off i) 16))))
          (set! mx0 (v512-max-f32 mx0
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v0) mag-mask))))
          (set! mx1 (v512-max-f32 mx1
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v1) mag-mask)))))
        (set! i (+ i 32)))
      (set! mx0 (v512-max-f32 mx0 mx1))
      (if (<= (+ i 16) n)
        (let ((v f32x16 (v512-loadu-f32 x (+ off i))))
          (set! mx0 (v512-max-f32 mx0
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask))))
          (set! i (+ i 16))))
      (if (< i n)
        (let ((v f32x16 (v512-maskz-loadu-f32 (- (shl 1 (- n i)) 1) x (+ off i))))
          (set! mx0 (v512-max-f32 mx0
            (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) mag-mask))))))
      (set! best (v512-reduce-max-f32 mx0)))
    (return best)))

;; Scalar IEEE nearest-even conversion for a finite, already saturated value.
(def- qc_rne ((u i64)) -> i64
  (let* ((a i64 (bit-and u 2147483647))
         (e i64 (- (bit-and (shr a 23) 255) 127)) (q i64 0))
    (if (< e -1) (return 0))
    (if (= e -1)
      (set! q (if (> a 1056964608) 1 0))
      (let* ((shift i64 (- 23 e)) (sig i64 (bit-or 8388608 (bit-and a 8388607)))
             (rem i64 (bit-and sig (- (shl 1 shift) 1))) (half i64 (shl 1 (- shift 1))))
        (set! q (shr sig shift))
        (if (or (> rem half) (and (= rem half) (= (bit-and q 1) 1))) (set! q (+ q 1)))))
    (return (if (= (bit-and u 2147483648) 0) q (- 0 q)))))

;; Compute a positive row scale without losing an entire subnormal row to zero.
(def- qc_scale ((amax f32) (limit f32)) -> f32
  (let ((s f32 (f32/ amax limit)))
    (if (and (= (f32-eq s 0.0) 1) (= (f32-ne amax 0.0) 1)) (return (bits->f32 1)))
    (return s)))

;; Scalar codes, used also as the forced fallback and for INT4 packing.
(def- qc_encode_scalar ((dst (ptr u8 mut)) (doff i64) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v f32 0.0))
        (if (= (f32-ne s 0.0) 1)
          (set! v (f32-min 127.0 (f32-max -127.0 (f32/ (ptr-load-f32 x (+ off i)) s)))))
        (ptr-put-u8! dst (+ doff i) (bit-and (call-leaf qc_rne (f32->bits v)) 255)))
      (set! i (+ i 1)))
    (return 0)))

;; A call-free SIMD leaf writes its dead saturated tile to caller-owned storage.
(def- qc_quant_tile ((tile (slice u8 mut)) (x (ptr f32)) (off i64) (take i64) (sb i64)) -> i64
  (attrs avx512)
  (let ((v f32x16 (v512-setzero-f32)))
    (if (not (= sb 0))
      (set! v (v512-min-f32 (v512-cast-i512->f32 (v512-set1-i32 1123942400))
                 (v512-max-f32 (v512-cast-i512->f32 (v512-set1-i32 3271426048))
                   (v512-div-f32 (v512-maskz-loadu-f32 (- (shl 1 take) 1) x off)
                     (v512-cast-i512->f32 (v512-set1-i32 sb)))))))
    (v512-storeu-f32! tile 0 v))
  (return 0))

;; Pack a dead vector tile; constant offsets keep stack provenance provable.
;; The current verifier cannot bound dynamically indexed frames with pointer spills.
(def- qc_pack_tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64) (n i64)) -> i64
  (if (> n 0) (ptr-put-u8! dst off (bit-and (call-leaf qc_rne (load-u32 tile 0)) 255)))
  (if (> n 1) (ptr-put-u8! dst (+ off 1) (bit-and (call-leaf qc_rne (load-u32 tile 4)) 255)))
  (if (> n 2) (ptr-put-u8! dst (+ off 2) (bit-and (call-leaf qc_rne (load-u32 tile 8)) 255)))
  (if (> n 3) (ptr-put-u8! dst (+ off 3) (bit-and (call-leaf qc_rne (load-u32 tile 12)) 255)))
  (if (> n 4) (ptr-put-u8! dst (+ off 4) (bit-and (call-leaf qc_rne (load-u32 tile 16)) 255)))
  (if (> n 5) (ptr-put-u8! dst (+ off 5) (bit-and (call-leaf qc_rne (load-u32 tile 20)) 255)))
  (if (> n 6) (ptr-put-u8! dst (+ off 6) (bit-and (call-leaf qc_rne (load-u32 tile 24)) 255)))
  (if (> n 7) (ptr-put-u8! dst (+ off 7) (bit-and (call-leaf qc_rne (load-u32 tile 28)) 255)))
  (if (> n 8) (ptr-put-u8! dst (+ off 8) (bit-and (call-leaf qc_rne (load-u32 tile 32)) 255)))
  (if (> n 9) (ptr-put-u8! dst (+ off 9) (bit-and (call-leaf qc_rne (load-u32 tile 36)) 255)))
  (if (> n 10) (ptr-put-u8! dst (+ off 10) (bit-and (call-leaf qc_rne (load-u32 tile 40)) 255)))
  (if (> n 11) (ptr-put-u8! dst (+ off 11) (bit-and (call-leaf qc_rne (load-u32 tile 44)) 255)))
  (if (> n 12) (ptr-put-u8! dst (+ off 12) (bit-and (call-leaf qc_rne (load-u32 tile 48)) 255)))
  (if (> n 13) (ptr-put-u8! dst (+ off 13) (bit-and (call-leaf qc_rne (load-u32 tile 52)) 255)))
  (if (> n 14) (ptr-put-u8! dst (+ off 14) (bit-and (call-leaf qc_rne (load-u32 tile 56)) 255)))
  (if (> n 15) (ptr-put-u8! dst (+ off 15) (bit-and (call-leaf qc_rne (load-u32 tile 60)) 255)))
  (return 0))

;; Divide and saturate 16 f32 lanes, then pack the dead vector tile as signed bytes.
(def- qc_encode_vector ((dst (ptr u8 mut)) (doff i64) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (attrs avx512)
  (local-buf tile 64)
  (let ((i i64 0))
    (while (< i n)
      (let* ((take i64 (if (< (- n i) 16) (- n i) 16)))
        (call-leaf qc_quant_tile tile x (+ off i) take (f32->bits s))
        (call-leaf qc_pack_tile tile dst (+ doff i) take))
      (set! i (+ i 16)))
    (return 0)))

;; Subnormal scales can overshoot seven; clamp each code before combining nibbles.
(def- qc_put4_pair ((dst (ptr u8 mut)) (off i64) (lo i64) (hi i64)) -> i64
  (let ((a i64 (call-leaf qc_rne lo))
        (b i64 (call-leaf qc_rne hi)))
    (set! a
      (cond
        ((> a 7) 7)
        ((< a -7) -7)
        (t a)))
    (set! b
      (cond
        ((> b 7) 7)
        ((< b -7) -7)
        (t b)))
    (ptr-put-u8! dst off (bit-or (+ 8 a) (shl (+ 8 b) 4))))
  (return 0))

;; Constant offsets preserve stack provenance; an absent odd lane encodes zero.
(def- qc_pack4_tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64) (n i64)) -> i64
  (if (> n 0) (call-leaf qc_put4_pair dst off (load-u32 tile 0) (if (> n 1) (load-u32 tile 4) 0)))
  (if (> n 2) (call-leaf qc_put4_pair dst (+ off 1) (load-u32 tile 8) (if (> n 3) (load-u32 tile 12) 0)))
  (if (> n 4) (call-leaf qc_put4_pair dst (+ off 2) (load-u32 tile 16) (if (> n 5) (load-u32 tile 20) 0)))
  (if (> n 6) (call-leaf qc_put4_pair dst (+ off 3) (load-u32 tile 24) (if (> n 7) (load-u32 tile 28) 0)))
  (if (> n 8) (call-leaf qc_put4_pair dst (+ off 4) (load-u32 tile 32) (if (> n 9) (load-u32 tile 36) 0)))
  (if (> n 10) (call-leaf qc_put4_pair dst (+ off 5) (load-u32 tile 40) (if (> n 11) (load-u32 tile 44) 0)))
  (if (> n 12) (call-leaf qc_put4_pair dst (+ off 6) (load-u32 tile 48) (if (> n 13) (load-u32 tile 52) 0)))
  (if (> n 14) (call-leaf qc_put4_pair dst (+ off 7) (load-u32 tile 56) (if (> n 15) (load-u32 tile 60) 0)))
  (return 0))

;; Shared division is bounded by 127; the INT4 packer clamps each code to seven.
(def- qc_encode4_vector ((dst (ptr u8 mut)) (x (ptr f32)) (n i64) (s f32)) -> i64
  (attrs avx512)
  (local-buf tile 64)
  (let ((i i64 0))
    (while (< i n)
      (let ((take i64 (if (< (- n i) 16) (- n i) 16)))
        (call-leaf qc_quant_tile tile x i take (f32->bits s))
        (call-leaf qc_pack4_tile tile dst (shr i 1) take))
      (set! i (+ i 16)))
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
;; shared bias and multiply sixteen lanes. Constant offsets preserve provenance.
(def- qc_decode_vector ((dst (ptr f32 mut)) (src (ptr u8)) (n i64) (s f32) (i4 i64)) -> i64
  (attrs avx512)
  (local-buf tile 64)
  (local-buf sb 4)
  (let ((i i64 0))
    (put-f32! sb 0 s)
    (while (< i n)
      (let ((take i64 (if (< (- n i) 16) (- n i) 16)))
        (if (> take 0) (put-f32! tile 0 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (shr i 1)) 15) (bit-xor (ptr-load-u8 src i) 128))))))
        (if (> take 1) (put-f32! tile 4 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (shr i 1)) 4) (bit-xor (ptr-load-u8 src (+ i 1)) 128))))))
        (if (> take 2) (put-f32! tile 8 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 1)) 15) (bit-xor (ptr-load-u8 src (+ i 2)) 128))))))
        (if (> take 3) (put-f32! tile 12 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 1)) 4) (bit-xor (ptr-load-u8 src (+ i 3)) 128))))))
        (if (> take 4) (put-f32! tile 16 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 2)) 15) (bit-xor (ptr-load-u8 src (+ i 4)) 128))))))
        (if (> take 5) (put-f32! tile 20 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 2)) 4) (bit-xor (ptr-load-u8 src (+ i 5)) 128))))))
        (if (> take 6) (put-f32! tile 24 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 3)) 15) (bit-xor (ptr-load-u8 src (+ i 6)) 128))))))
        (if (> take 7) (put-f32! tile 28 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 3)) 4) (bit-xor (ptr-load-u8 src (+ i 7)) 128))))))
        (if (> take 8) (put-f32! tile 32 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 4)) 15) (bit-xor (ptr-load-u8 src (+ i 8)) 128))))))
        (if (> take 9) (put-f32! tile 36 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 4)) 4) (bit-xor (ptr-load-u8 src (+ i 9)) 128))))))
        (if (> take 10) (put-f32! tile 40 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 5)) 15) (bit-xor (ptr-load-u8 src (+ i 10)) 128))))))
        (if (> take 11) (put-f32! tile 44 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 5)) 4) (bit-xor (ptr-load-u8 src (+ i 11)) 128))))))
        (if (> take 12) (put-f32! tile 48 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 6)) 15) (bit-xor (ptr-load-u8 src (+ i 12)) 128))))))
        (if (> take 13) (put-f32! tile 52 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 6)) 4) (bit-xor (ptr-load-u8 src (+ i 13)) 128))))))
        (if (> take 14) (put-f32! tile 56 (bits->f32 (bit-or 1258291200 (if (= i4 1) (bit-and (ptr-load-u8 src (+ (shr i 1) 7)) 15) (bit-xor (ptr-load-u8 src (+ i 14)) 128))))))
        (if (> take 15) (put-f32! tile 60 (bits->f32 (bit-or 1258291200 (if (= i4 1) (shr (ptr-load-u8 src (+ (shr i 1) 7)) 4) (bit-xor (ptr-load-u8 src (+ i 15)) 128))))))
        (let ((v f32x16 (v512-mul-f32
                          (v512-maskz-mov-f32 (- (shl 1 take) 1)
                            (v512-sub-f32 (v512-maskz-loadu-f32 (- (shl 1 take) 1) tile 0)
                              (v512-cast-i512->f32 (v512-set1-i32 (if (= i4 1) 1258291208 1258291328)))))
                          (v512-cast-i512->f32 (v512-set1-i32 (load-u32 sb 0))))))
          (v512-mask-storeu-f32! (- (shl 1 take) 1) dst i v)))
      (set! i (+ i 16)))
    (return 0)))

;; Validate shape and disjoint output, then write +0 for empty input or exact absmax.
(def v512_row_absmax_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (if (= (call-leaf v512_quant_check_overlap (ptr-addr dst) 4 (ptr-addr x) (* n 4)) 1) (return -1))
  (if (= n 0) (progn (ptr-put-f32! dst 0 0.0) (return 0)))
  (ptr-put-f32! dst 0 (if (and (cpu-has-avx512) (>= n 8)) (if (>= n 4096) (call-leaf qc_abs_vector_long x 0 n) (call-leaf qc_abs_vector x 0 n)) (call-leaf qc_abs_scalar x 0 n)))
  (return 0))

;; Validate all three pairwise ranges before scanning or touching an empty row.
(def v512_quantize_row_i8 ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? scale) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (if (or (= (call-leaf v512_quant_check_overlap (ptr-addr dst) n (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v512_quant_check_overlap (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
          (= (call-leaf v512_quant_check_overlap (ptr-addr scale) 4 (ptr-addr dst) n) 1)) (return -1))
  (if (= n 0) (progn (ptr-put-f32! scale 0 0.0) (return 0)))
  (let* ((a f32 (if (and (cpu-has-avx512) (>= n 9)) (if (>= n 4096) (call-leaf qc_abs_vector_long x 0 n) (call-leaf qc_abs_vector x 0 n)) (call-leaf qc_abs_scalar x 0 n)))
         (s f32 0.0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 127.0))
    (if (and (cpu-has-avx512) (>= n 9)) (call-leaf qc_encode_vector dst 0 x 0 n s) (call-leaf qc_encode_scalar dst 0 x 0 n s))
    (ptr-put-f32! scale 0 s)
    (return 0)))

;; Shared public dequantizer validation; scale must be finite and nonnegative.
(def- qc_decode ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64) (i4 i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? src) (ptr-null? scale) (< n 0) (> n 1073741824)) (return -1))
  (let ((bytes i64 (if (= i4 1) (shr (+ n 1) 1) n)))
    (if (or (= (call-leaf v512_quant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) bytes) 1)
            (= (call-leaf v512_quant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr scale) 4) 1)) (return -1)))
  ;; Bits alone decide: a signaling NaN never reaches a floating-point
  ;; comparison, and -0 (sign set, magnitude zero) stays an accepted scale.
  (let* ((s f32 (ptr-load-f32 scale 0)) (u i64 (f32->bits s))
         (a i64 (bit-and u 2147483647)))
    (if (or (>= a 2139095040) (and (not (= a 0)) (not (= (bit-and u 2147483648) 0)))) (return -1))
    (if (= n 0) (return 0))
    (if (and (cpu-has-avx512) (>= n (if (= i4 1) 6 7))) (return (call-leaf qc_decode_vector dst src n s i4)))
    (return (call-leaf qc_decode_scalar dst src n s i4))))

;; Expand signed INT8 codes with one finite, nonnegative row scale.
(def v512_dequantize_row_i8 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 0)))

;; Expand adjacent biased INT4 nibbles, touching exactly ceil(n/2) source bytes.
(def v512_dequant_i4_sym_f32 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 1)))

;; Pure binary32-to-binary16 nearest-even conversion for a nonnegative finite scale.
(def- qc_half ((s f32)) -> i64
  (let* ((u i64 (f32->bits s)) (exp i64 (shr u 23)) (frac i64 (bit-and u 8388607))
         (sig i64 (bit-or frac 8388608)) (shift i64 13) (base i64 0))
    (if (= exp 0) (return 0))
    (if (> exp 142) (return 31744))
    (if (< exp 102) (return 0))
    (if (< exp 113) (set! shift (- 126 exp)) (set! base (shl (- exp 112) 10)))
    (let* ((v i64 (shr (if (< exp 113) sig frac) shift))
           (rem i64 (bit-and sig (- (shl 1 shift) 1))) (half i64 (shl 1 (- shift 1))))
      (if (or (> rem half) (and (= rem half) (= (bit-and v 1) 1))) (set! v (+ v 1)))
      (return (+ base v)))))

;; A finite Q8_0 block uses exactly two source loads; vectors die after tile stores.
(def- qc_q8_tile ((tile (slice u8 mut)) (x (ptr f32)) (off i64)) -> f32
  (attrs avx512)
  (local-buf sb 4)
  (let* ((v0 f32x16 (v512-loadu-f32 x off)) (v1 f32x16 (v512-loadu-f32 x (+ off 16)))
         (mask i32x16 (v512-set1-i32 2147483647))
         (a0 f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v0) mask)))
         (a1 f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v1) mask)))
         (a f32 (v512-reduce-max-f32 (v512-max-f32 a0 a1)))
         (s f32 (f32/ a 127.0)))
    (if (and (= (f32-eq s 0.0) 1) (= (f32-ne a 0.0) 1)) (set! s (bits->f32 1)))
    (put-f32! sb 0 s)
    (if (= (f32-ne s 0.0) 1)
      (let ((d f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 sb 0))))
            (hi f32x16 (v512-cast-i512->f32 (v512-set1-i32 1123942400)))
            (lo f32x16 (v512-cast-i512->f32 (v512-set1-i32 3271426048))))
        (set! v0 (v512-min-f32 hi (v512-max-f32 lo (v512-div-f32 v0 d))))
        (set! v1 (v512-min-f32 hi (v512-max-f32 lo (v512-div-f32 v1 d)))))
      (progn (set! v0 (v512-setzero-f32)) (set! v1 (v512-setzero-f32))))
    (v512-storeu-f32! tile 0 v0)
    (v512-storeu-f32! tile 64 v1)
    (return s)))

;; Pack a fused dead SIMD tile without retaining any vectors across scalar calls.
(def- qc_q8_vector ((dst (ptr u8 mut)) (b i64) (x (ptr f32)) (off i64)) -> i64
  (attrs avx512)
  (local-buf tile 128)
  (let* ((s f32 (call-leaf qc_q8_tile tile x off)) (h i64 (call-leaf qc_half s)))
    (ptr-put-u8! dst b (bit-and h 255))
    (ptr-put-u8! dst (+ b 1) (shr h 8))
    (slice-sub first tile 0 64)
    (slice-sub second tile 64 64)
    (call-leaf qc_pack_tile first dst (+ b 2) 16)
    (call-leaf qc_pack_tile second dst (+ b 18) 16)
    (return 0)))

;; Preflight every block for nonfinite values, then pack f16 scales and 32 codes.
(def v512_pack_q8_0_blocks ((dst (ptr u8 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (< n 0) (> n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (= (call-leaf v512_quant_check_overlap (ptr-addr dst) (* (shr n 5) 34) (ptr-addr x) (* n 4)) 1) (return -1))
  (if (= n 0) (return 0))
  ;; The integer vector preflight wins once a second block exists; a single
  ;; block keeps the scalar scan, whose cost the reductions would not repay.
  (let ((a f32 0.0))
    (if (and (cpu-has-avx512) (>= n 64))
      (set! a (if (>= n 4096) (call-leaf qc_abs_vector_long x 0 n) (call-leaf qc_abs_vector x 0 n)))
      (set! a (call-leaf qc_abs_scalar x 0 n)))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1)))
  (let ((i i64 0) (b i64 0))
    (while (< i n)
      (if (cpu-has-avx512)
        (call-leaf qc_q8_vector dst b x i)
        (let* ((a f32 (call-leaf qc_abs_scalar x i 32))
               (s f32 (call-leaf qc_scale a 127.0)) (h i64 (call-leaf qc_half s)))
          (ptr-put-u8! dst b (bit-and h 255))
          (ptr-put-u8! dst (+ b 1) (shr h 8))
          (call-leaf qc_encode_scalar dst (+ b 2) x i 32 s)))
      (set! i (+ i 32))
      (set! b (+ b 34)))
    (return 0)))

;; Symmetric INT4 packer with a row scale and canonical zero high tail nibble (8).
(def v512_pack_i4_sym ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? scale) (ptr-null? x) (< n 0) (> n 1073741824)) (return -1))
  (let ((bytes i64 (shr (+ n 1) 1)))
    (if (or (= (call-leaf v512_quant_check_overlap (ptr-addr dst) bytes (ptr-addr x) (* n 4)) 1)
            (= (call-leaf v512_quant_check_overlap (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
            (= (call-leaf v512_quant_check_overlap (ptr-addr scale) 4 (ptr-addr dst) bytes) 1)) (return -1)))
  (if (= n 0) (progn (ptr-put-f32! scale 0 0.0) (return 0)))
  (let* ((a f32 (if (and (cpu-has-avx512) (>= n 16)) (if (>= n 4096) (call-leaf qc_abs_vector_long x 0 n) (call-leaf qc_abs_vector x 0 n)) (call-leaf qc_abs_scalar x 0 n)))
         (s f32 0.0) (i i64 0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 7.0))
    (if (and (cpu-has-avx512) (>= n 16))
      (progn (call-leaf qc_encode4_vector dst x n s) (ptr-put-f32! scale 0 s) (return 0)))
    (while (< i n)
      (let ((lo i64 8) (hi i64 8))
        (if (= (f32-ne s 0.0) 1)
          (progn
            (set! lo (+ 8 (call-leaf qc_rne (f32->bits (f32-min 7.0 (f32-max -7.0 (f32/ (ptr-load-f32 x i) s)))))))
            (if (< (+ i 1) n)
              (set! hi (+ 8 (call-leaf qc_rne (f32->bits (f32-min 7.0 (f32-max -7.0 (f32/ (ptr-load-f32 x (+ i 1)) s))))))))))
        (ptr-put-u8! dst (shr i 1) (bit-or lo (shl hi 4))))
      (set! i (+ i 2)))
    (ptr-put-f32! scale 0 s)
    (return 0)))
