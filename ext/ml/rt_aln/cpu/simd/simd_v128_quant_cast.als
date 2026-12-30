;;; Freestanding four-lane SSE2 / ARMv8 NEON-v2 row quantization.
;;; Build with --allow-fp-simd --verify-ir, without --allow-static-mut, and
;;; exactly one address selector:
;;;
;;;   --quoted-def v128-qcast-x64 for --target x86-64-linux and x86-64-none
;;;   --quoted-def v128-qcast-a64 for --target aarch64-linux and aarch64-none
;;;
;;; Typed Alien-S has no arch-id query, so the caller picks address validation
;;; at compile time and the selector must match --target. Omitting the
;;; selector fails closed, because the file then contains no leaves.
;;; Destination first; non-null pointers are required even for n=0. No alignment
;;; required. Dimensions are [0,2^30); all declared endpoints and overlaps are
;;; checked before any empty return or write. Decode src and scale may overlap.
;;; Codes match simd_v512_quant_cast: f32 division, saturation, nearest-even.
;;; INT4 is biased by 8, low nibble first, [-7,7], odd high nibble 8. Q8_0 is
;;; 34 bytes per 32 values: little-endian f16 scale, then signed INT8 codes.
;;; Codes use the original f32 scale, not its possibly overflowing f16 encoding.
;;; Integer-bit absmax preserves subnormals under DAZ/FTZ, returns the first
;;; NaN's raw sign/payload, and maps a -0-only row to +0. Quantizers reject all
;;; nonfinite inputs before writing. Scales that underflow are floored to 2^-149.
;;; Numerical parity assumes FE_TONEAREST and DAZ/FTZ off; absmax is independent
;;; of DAZ/FTZ. Portable v128 has no division, so four exact scalar divisions
;;; feed a SIMD clamp tile. No reciprocal, heap, libc, static state or atomics.
;;; SSE2 and NEON are architectural baselines on the supported targets. init(off)
;;; returns the host dispatch decision (off nonzero selects scalar); has_simd()
;;; reports baseline capability, not stored state. Hosts honor ALIEN_NO_SIMD=1
;;; by selecting scalar entry points. The Pure-Alien harness builds that scalar
;;; mirror from this source by replacing only the vector call sites, without
;;; changing arithmetic or adding state. This module cannot remember off.
;;;
;;; The exported pair checker is the only pointer validation in the file.
;;; Every kernel submits each operand's full byte span to qc_pair_bad, which
;;; reaches that checker, and that path tests null and both endpoints before
;;; it treats any range as empty. No second wrap helper remains to drift from
;;; the checker's rule. These exports take no capacities, so each span follows
;;; n alone: absmax's destination and every scale span four bytes even for
;;; n=0, while the row spans shrink to nothing.
;;;
;;; The x86-64 selector keeps the landed full 64-bit behavior unchanged. Null
;;; means the address itself is zero and the kernels refuse it, no range may
;;; reach 2^64, and different top bytes are different memory. Its exported
;;; overlap checker still treats an empty range as overlapping nothing, even
;;; at null, because only the kernels owe callers the null refusal.
;;;
;;; The AArch64 selector applies Top Byte Ignore (TBI), where the hardware
;;; ignores bits[63:56]. Android MTE and HWASan tags such as 0xb4 and 0xb5
;;; live in that byte, so validation untags every address copy with AND
;;; 0x00ffffffffffffff before the null, range and overlap tests below.
;;; Untagged zero counts as null and is refused even for empty work or an
;;; empty range. A span may end exactly at 2^56, but one byte past that limit
;;; is refused. The same low 56 bits under 0xb4 versus 0xb5, or 0xb4 versus
;;; untagged, are the same memory. Loads and stores keep the caller's original
;;; tagged pointer, because only the validation copies are untagged.
;;;
;;; A wrong selector is unsafe, not merely strict. The x64 definitions on
;;; AArch64 would accept a tagged null, treat differently tagged aliases as
;;; disjoint and then write codes or a scale over an unread input, and accept
;;; a span crossing 2^56 whose accesses wrap in the low 56 bits. The a64
;;; definitions on x86-64 would strip meaningful high bits, reject valid high
;;; ranges, and conflate distinct addresses. Only the test suite builds the
;;; a64 definitions for an x86-64 host, and only for checker cases plus
;;; synthetic refused or empty calls that never dereference a tagged pointer.
;;; Inner quoted forms start at column zero so the test fault mutator still works.

;; Shared kernels. The matching address group below supplies qc_pair_bad and
;; the exported checker, so this group is extracted only as part of
;; v128-qcast-x64 or v128-qcast-a64.
(def v128-qcast-common ()
  '(
;; Return the stateless host dispatch decision, with no private writable cache.
(def v128_quant_cast_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Both supported 64-bit architectures guarantee the SIMD baseline used here.
(def v128_quant_cast_has_simd () -> i64
  (return 1))

;; Raw magnitude order is exact IEEE order; preserve the first NaN unchanged.
(def- qc_abs_scalar ((x (ptr f32)) (off i64) (n i64)) -> f32
  (let ((i i64 0) (best i64 0))
    (while (< i n)
      (let* ((u i64 (f32->bits (ptr-load-f32 x (+ off i))))
             (a i64 (bit-and u 2147483647)))
        (if (> a 2139095040) (return (bits->f32 u)))
        (if (> a best) (set! best a)))
      (set! i (+ i 1)))
    (return (bits->f32 best))))

;; Integer SIMD max never executes FP arithmetic on subnormals or signaling NaNs.
;; Any NaN maximum triggers a raw scalar rescan to recover the first payload.
(def- qc_abs_vector ((x (ptr f32)) (off i64) (n i64)) -> f32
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
      (let ((u i64 (bit-and (f32->bits (ptr-load-f32 x (+ off i))) 2147483647)))
        (if (> u best) (set! best u)))
      (set! i (+ i 1)))
    (if (> best 2139095040) (return (call-leaf qc_abs_scalar x off n)))
    (return (bits->f32 best))))

;; Exact integer nearest-even conversion for a finite, saturated quotient.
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

;; Floor positive underflow using raw bits, not a DAZ-sensitive nonzero compare.
(def- qc_scale ((amax f32) (limit f32)) -> f32
  (let ((s f32 (f32/ amax limit)))
    (if (and (= (f32->bits s) 0) (not (= (f32->bits amax) 0))) (return (bits->f32 1)))
    (return s)))

;; A DAZ-zero scale must not reach division; ordinary arithmetic matches v512.
(def- qc_quot ((v f32) (s f32) (limit f32)) -> f32
  (if (= (f32-ne s 0.0) 0) (return 0.0))
  (return (f32-min limit (f32-max (f32- 0.0 limit) (f32/ v s)))))

;; Scalar fallback also handles all short tails without touching absent lanes.
(def- qc_encode_scalar ((dst (ptr u8 mut)) (doff i64) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! dst (+ doff i)
        (bit-and (call-leaf qc_rne (f32->bits (call-leaf qc_quot (ptr-load-f32 x (+ off i)) s 127.0))) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Four exact divisions feed a call-free SIMD clamp, with no live vector at calls.
(def- qc_quant_tile ((tile (slice u8 mut)) (x (ptr f32)) (off i64) (sb i64)) -> i64
  (let ((s f32 (bits->f32 sb)))
    (if (= (f32-ne s 0.0) 0)
      (put-v128! tile 0 (v128-splat-i32 0))
      (progn
        (put-f32! tile 0 (f32/ (ptr-load-f32 x off) s))
        (put-f32! tile 4 (f32/ (ptr-load-f32 x (+ off 1)) s))
        (put-f32! tile 8 (f32/ (ptr-load-f32 x (+ off 2)) s))
        (put-f32! tile 12 (f32/ (ptr-load-f32 x (+ off 3)) s))
        (put-v128! tile 0 (v128-f32x4-min (v128-splat-f32 127.0)
          (v128-f32x4-max (v128-splat-f32 -127.0) (load-v128-f32 tile 0)))))))
  (return 0))

;; Constant tile offsets preserve stack provenance through the verifier.
(def- qc_pack_tile ((tile (slice u8)) (dst (ptr u8 mut)) (off i64)) -> i64
  (ptr-put-u8! dst off (bit-and (call-leaf qc_rne (load-u32 tile 0)) 255))
  (ptr-put-u8! dst (+ off 1) (bit-and (call-leaf qc_rne (load-u32 tile 4)) 255))
  (ptr-put-u8! dst (+ off 2) (bit-and (call-leaf qc_rne (load-u32 tile 8)) 255))
  (ptr-put-u8! dst (+ off 3) (bit-and (call-leaf qc_rne (load-u32 tile 12)) 255))
  (return 0))

;; Process full four-lane tiles, then the exact scalar remainder.
(def- qc_encode_vector ((dst (ptr u8 mut)) (doff i64) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (local-buf tile 16)
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (call-leaf qc_quant_tile tile x (+ off i) (f32->bits s))
      (call-leaf qc_pack_tile tile dst (+ doff i))
      (set! i (+ i 4)))
    (if (< i n) (call-leaf qc_encode_scalar dst (+ doff i) x (+ off i) (- n i) s))
    (return 0)))

;; Clamp after rounding to prevent a subnormal quotient of -8 escaping INT4.
(def- qc_put4_pair ((dst (ptr u8 mut)) (off i64) (lo i64) (hi i64)) -> i64
  (let ((a i64 (call-leaf qc_rne lo)) (b i64 (call-leaf qc_rne hi)))
    (set! a (cond ((> a 7) 7) ((< a -7) -7) (t a)))
    (set! b (cond ((> b 7) 7) ((< b -7) -7) (t b)))
    (ptr-put-u8! dst off (bit-or (+ 8 a) (shl (+ 8 b) 4))))
  (return 0))

;; Scalar INT4 packing shares division semantics and emits canonical odd padding.
(def- qc_encode4_scalar ((dst (ptr u8 mut)) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (let ((i i64 off))
    (while (< i n)
      (let ((lo i64 0) (hi i64 0))
        (set! lo (f32->bits (call-leaf qc_quot (ptr-load-f32 x i) s 7.0)))
        (if (< (+ i 1) n) (set! hi (f32->bits (call-leaf qc_quot (ptr-load-f32 x (+ i 1)) s 7.0))))
        (call-leaf qc_put4_pair dst (shr i 1) lo hi))
      (set! i (+ i 2)))
    (return 0)))

;; Reuse the saturated four-lane tile, clamping rounded codes again to seven.
(def- qc_encode4_vector ((dst (ptr u8 mut)) (x (ptr f32)) (off i64) (n i64) (s f32)) -> i64
  (local-buf tile 16)
  (let ((i i64 off))
    (while (<= (+ i 4) n)
      (call-leaf qc_quant_tile tile x i (f32->bits s))
      (call-leaf qc_put4_pair dst (shr i 1) (load-u32 tile 0) (load-u32 tile 4))
      (call-leaf qc_put4_pair dst (+ (shr i 1) 1) (load-u32 tile 8) (load-u32 tile 12))
      (set! i (+ i 4)))
    (if (< i n) (call-leaf qc_encode4_scalar dst x i n s))
    (return 0)))

;; Convert every external INT8 or biased INT4 pattern, including -128 and -8.
(def- qc_code ((src (ptr u8)) (i i64) (i4 i64)) -> f32
  (let ((q i64 0))
    (if (= i4 1)
      (let ((b i64 (ptr-load-u8 src (shr i 1))))
        (set! q (- (bit-and (shr b (* (bit-and i 1) 4)) 15) 8)))
      (let ((b i64 (ptr-load-u8 src i))) (set! q (if (> b 127) (- b 256) b))))
    (return (i64->f32 q))))

;; Scalar decoding preserves signed-zero products for a -0 scale.
(def- qc_decode_scalar ((dst (ptr f32 mut)) (src (ptr u8)) (n i64) (s f32) (i4 i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (f32* (call-leaf qc_code src i i4) s))
      (set! i (+ i 1)))
    (return 0)))

;; Stage exact small integers before a four-lane multiply; tails stay scalar.
(def- qc_decode_vector ((dst (ptr f32 mut)) (src (ptr u8)) (n i64) (s f32) (i4 i64)) -> i64
  (local-buf tile 16)
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (put-f32! tile 0 (call-leaf qc_code src i i4))
      (put-f32! tile 4 (call-leaf qc_code src (+ i 1) i4))
      (put-f32! tile 8 (call-leaf qc_code src (+ i 2) i4))
      (put-f32! tile 12 (call-leaf qc_code src (+ i 3) i4))
      (put-v128-f32! dst i (v128-f32x4-mul (load-v128-f32 tile 0) (v128-splat-f32 s)))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst i (f32* (call-leaf qc_code src i i4) s))
      (set! i (+ i 1)))
    (return 0)))

;; Validate full declared ranges before empty output or integer-bit reduction.
(def v128_row_absmax_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (< n 0) (>= n 1073741824)) (return -1))
  (if (= (call-leaf qc_pair_bad (ptr-addr dst) 4 (ptr-addr x) (* n 4)) 1) (return -1))
  (ptr-put-f32! dst 0 (call-leaf qc_abs_vector x 0 n))
  (return 0))

;; Preflight all three ranges and nonfinite input before any scale or code write.
(def v128_quantize_row_i8 ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (< n 0) (>= n 1073741824)) (return -1))
  (if (or (= (call-leaf qc_pair_bad (ptr-addr dst) n (ptr-addr x) (* n 4)) 1)
          (= (call-leaf qc_pair_bad (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
          (= (call-leaf qc_pair_bad (ptr-addr scale) 4 (ptr-addr dst) n) 1)) (return -1))
  (let* ((a f32 (call-leaf qc_abs_vector x 0 n)) (s f32 0.0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 127.0))
    (call-leaf qc_encode_vector dst 0 x 0 n s)
    (ptr-put-f32! scale 0 s)
    (return 0)))

;; Decode validates full output, input and scale spans; read-only alias is legal.
(def- qc_decode ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64) (i4 i64)) -> i64
  (if (or (< n 0) (>= n 1073741824)) (return -1))
  (let ((bytes i64 (if (= i4 1) (shr (+ n 1) 1) n)))
    (if (or (= (call-leaf qc_pair_bad (ptr-addr dst) (* n 4) (ptr-addr src) bytes) 1)
            (= (call-leaf qc_pair_bad (ptr-addr dst) (* n 4) (ptr-addr scale) 4) 1)) (return -1)))
  (let* ((s f32 (ptr-load-f32 scale 0)) (u i64 (f32->bits s)) (a i64 (bit-and u 2147483647)))
    (if (or (>= a 2139095040) (and (not (= a 0)) (not (= (bit-and u 2147483648) 0)))) (return -1))
    (if (= n 0) (return 0))
    (return (call-leaf qc_decode_vector dst src n s i4))))

;; Expand signed bytes with the caller's finite nonnegative (or -0) scale.
(def v128_dequantize_row_i8 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 0)))

;; Expand adjacent nibbles, reading exactly ceil(n/2) bytes.
(def v128_dequant_i4_sym_f32 ((dst (ptr f32 mut)) (src (ptr u8)) (scale (ptr f32)) (n i64)) -> i64
  (return (call-leaf qc_decode dst src scale n 1)))

;; Nonnegative finite f32 to f16 with exact nearest-even and overflow threshold.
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

;; Preflight the entire Q8_0 input before writing even the first block.
(def v128_pack_q8_0_blocks ((dst (ptr u8 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (< n 0) (>= n 1073741824) (not (= (bit-and n 31) 0))) (return -1))
  (if (= (call-leaf qc_pair_bad (ptr-addr dst) (* (shr n 5) 34) (ptr-addr x) (* n 4)) 1) (return -1))
  (if (= n 0) (return 0))
  (let ((a f32 (call-leaf qc_abs_vector x 0 n)))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1)))
  (let ((i i64 0) (b i64 0))
    (while (< i n)
      (let* ((a f32 (call-leaf qc_abs_vector x i 32))
             (s f32 (call-leaf qc_scale a 127.0)) (h i64 (call-leaf qc_half s)))
        (ptr-put-u8! dst b (bit-and h 255))
        (ptr-put-u8! dst (+ b 1) (shr h 8))
        (call-leaf qc_encode_vector dst (+ b 2) x i 32 s))
      (set! i (+ i 32))
      (set! b (+ b 34)))
    (return 0)))

;; Pack symmetric INT4 after full-range and integer nonfinite preflights.
(def v128_pack_i4_sym ((dst (ptr u8 mut)) (scale (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (if (or (< n 0) (>= n 1073741824)) (return -1))
  (let ((bytes i64 (shr (+ n 1) 1)))
    (if (or (= (call-leaf qc_pair_bad (ptr-addr dst) bytes (ptr-addr x) (* n 4)) 1)
            (= (call-leaf qc_pair_bad (ptr-addr scale) 4 (ptr-addr x) (* n 4)) 1)
            (= (call-leaf qc_pair_bad (ptr-addr scale) 4 (ptr-addr dst) bytes) 1)) (return -1)))
  (let* ((a f32 (call-leaf qc_abs_vector x 0 n)) (s f32 0.0))
    (if (>= (bit-and (f32->bits a) 2147483647) 2139095040) (return -1))
    (set! s (call-leaf qc_scale a 7.0))
    (call-leaf qc_encode4_vector dst x 0 n s)
    (ptr-put-f32! scale 0 s)
    (return 0)))
))

;; Full 64-bit address validation for x86-64 targets, unchanged in behavior
;; from the landed definitions.
(def v128-qcast-x64-addr ()
  '(
;; Reject either unsigned endpoint wrap before treating any range as empty.
(def v128_quant_cast_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Kernels refuse a null operand on either side, even for empty work, although
;; the exported checker above keeps its landed empty-at-null answer.
(def- qc_pair_bad ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= a 0) (= b 0)) (return 1))
  (return (call-leaf v128_quant_cast_check_overlap a an b bn)))
))

;; Top Byte Ignore address validation for AArch64 targets.
(def v128-qcast-a64-addr ()
  '(
;; Untag both bases before any test, because the hardware ignores the top byte.
;; Untagged zero is null even for an empty range, and comparing each length
;; with the room below 2^56 allows an end exactly there while refusing one
;; byte more, without ever forming a wrapping end address.
(def v128_quant_cast_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= ua 0) (= ub 0)
            (u> an (- 0x0100000000000000 ua))
            (u> bn (- 0x0100000000000000 ub))) (return 1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (and (u< ua (+ ub bn)) (u< ub (+ ua an))) 1 0))))

;; The checker already refuses an untagged null, so the kernels need no second
;; null rule that could drift from it.
(def- qc_pair_bad ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (return (call-leaf v128_quant_cast_check_overlap a an b bn)))
))

;; Full x86-64 module: shared kernels plus 64-bit address validation.
(def v128-qcast-x64 () (append (v128-qcast-common) (v128-qcast-x64-addr)))

;; Full AArch64 module: the same kernels plus Top Byte Ignore validation.
(def v128-qcast-a64 () (append (v128-qcast-common) (v128-qcast-a64-addr)))
