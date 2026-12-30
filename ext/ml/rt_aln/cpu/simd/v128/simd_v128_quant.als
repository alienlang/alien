;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_quant.als -- portable 4-lane Q4_0/Q8_0 dequant and BF16 conversion
;;;
;;; Freestanding Typed Alien-S: no heap, no libc, no environment access and no mutable state. This is
;;; the 4-lane twin of simd_v256_quant.als, using only baseline v128 operations (SSE2 on x86-64 and
;;; NEON on AArch64, with no AVX2, AVX-512 or optional extension). Build it with --allow-fp-simd and
;;; --verify-ir plus the --quoted-def target selector that matches --target:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_quant.als --quoted-def v128-quant-x64 \
;;;     --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v128_quant.o
;;; Use v128-quant-x64 for x86-64-linux and x86-64-none, and v128-quant-a64 for aarch64-linux and
;;; aarch64-none. The compiler can't check that pairing, and that's the wrong-selector hazard: the
;;; x64 policy on AArch64 with top-byte ignore would accept tagged nulls, miss differently tagged
;;; aliases and allow spans past 2^56, while the a64 policy on x86-64 strips the top byte of
;;; legitimate high addresses and can therefore alias distinct ranges or refuse live spans. Omitting
;;; the selector fails closed because no quoted definition is selected.
;;;
;;; Exports and dispatch: v128_quant_init, v128_dequant_check_overlap, v128_quant_has_simd (the
;;; baseline counterpart of the v256 module's AVX2/F16C probe), v128_dequant_q4_0_f32,
;;; v128_dequant_q8_0_f32, v128_quant_bf16_to_f32 and v128_quant_f32_to_bf16_rne keep the v256
;;; argument order and types. Every compute entry point returns exactly 0 on success or -1 on error,
;;; never 1; init, has-simd and check-overlap remain predicates, as they are in the v256 module.
;;; SSE2 and NEON are architectural baselines, so dispatch needs no CPU probe and this module keeps
;;; no state. v128_quant_init(off) returns the host decision (1 only when off is 0, so 1, 2 and -1
;;; all select scalar), and a host honoring ALIEN_NO_SIMD=1 compiles the scalar mirror by replacing
;;; only q4-deq-vector, q8-deq-vector, q-bf16-wide-vector and q-bf16-narrow-vector at their call
;;; sites with the same-signature scalar leaves. Validation and arithmetic don't change in that
;;; mirror. Measured crossovers set the native thresholds: dequant wins from a single block and
;;; BF16 widening from eight values, while narrowing needs 32 values before every residue beats the
;;; scalar leaf, so smaller BF16 work runs that same scalar leaf on both arms and can't regress.
;;;
;;; Contract: each compute entry point checks every argument before an empty return or any write. A
;;; dimension must lie in [0, 2^30], both pointers must be non-null even for empty work, neither
;;; declared byte span may wrap its address model, and the destination must not share a byte with
;;; the input on nonempty work. Empty work returns 0 and writes nothing, and pointers need no
;;; alignment. On AArch64, validation untags every address with (bit-and addr 0x00ffffffffffffff)
;;; before the null check, before the endpoint check (untagged + length <= 2^56, so an exact 2^56
;;; end passes and 2^56 + 1 fails), and before the overlap check (so 0xb4 against 0xb5 and 0xb4
;;; against untagged aliases are both caught). Accesses keep the caller's original tagged pointers
;;; and rely on hardware top-byte ignore. On x86-64, null is exactly 0 and full 64-bit half-open
;;; spans may end at 2^64 but may not wrap. The exported overlap predicate returns 1 for an invalid
;;; span or a real intersection and 0 for disjoint valid spans, including empty ones whose bases
;;; are non-null under the selected policy.
;;;
;;; Layouts: GGML Q4_0 blocks are 18 bytes (a little-endian f16 scale, then 16 packed bytes whose
;;; byte i holds weight i in its low nibble and weight 16 + i in its high nibble, both biased by 8),
;;; and Q8_0 blocks are 34 bytes (an f16 scale and 32 signed bytes), so each block dequantizes to
;;; 32 f32 values. The BF16 forms map n u16 values to n f32 values and n f32 values to n u16 values.
;;; Callers can split blocks or elements across threads freely, because the kernels share no state.
;;;
;;; Scope: the floating-point contract assumes the default IEEE-754 environment, meaning
;;; round-to-nearest with ties to even and flush-to-zero and denormals-are-zero both off
;;; (FTZ=0 and DAZ=0 where the target has those controls), and the kernels never change FP state.
;;; Within that scope the vector and scalar paths agree bit for bit on every result that isn't a
;;; NaN, and both produce a NaN exactly where the other does, although hardware may choose different
;;; NaN payload bits on different targets. A finite f16 scale widens exactly and the code product
;;; is exact too (at most 18 significand bits, normal or zero), so finite dequant raises no
;;; FE_UNDERFLOW or FE_INEXACT, signed zeros keep their sign, and the full code ranges [-8, 7] and
;;; [-128, 127] pass through without saturation or clamping. An infinite scale gives signed
;;; infinities for nonzero codes and NaN for zero codes, with FE_INVALID coming only from those
;;; genuine 0 times Inf lanes, and a NaN scale gives NaNs. BF16 widening is the exact integer shift
;;; of each pattern, subnormals and signed zeros included, while narrowing uses integer
;;; round-to-nearest-even, preserves a NaN's sign and top payload bits with the quiet bit set, keeps
;;; infinities, and follows the rounding threshold into infinity rather than clamping to a finite
;;; maximum. Neither conversion executes FP arithmetic, so neither raises an FP flag.

;; Shared arithmetic leaves; the selected address policy below completes the module.
(def v128-quant-common ()
  '(
;; Return the host dispatch decision without storing it. Any nonzero off selects the scalar mirror.
(def v128_quant_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Both supported 64-bit targets guarantee the baseline this module uses.
(def v128_quant_has_simd () -> i64
  (return 1))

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
;; Branchless sign extension keeps the scalar leaf free of data-dependent branches.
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

;; Vector Q4_0 block: one 16-byte load splits into low and high nibbles, and integer widening,
;; bias removal, conversion and multiplication all stay in four-lane registers. No code is staged
;; through memory, and the load covers exactly the block's data bytes.
(def- q4-deq-vector-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (let* ((scale f32 (f16-bits->f32 (bit-or (load-u8 src off) (shl (load-u8 src (+ off 1)) 8))))
         (packed v128 (ptr-load-v128 src (+ off 2)))
         (mask v128 (v128-splat-u8 15))
         (lo v128 (v128-u8x16-and packed mask))
         (hi v128 (v128-u8x16-and (v128-i8x16-add (v128-i16x8-lshr packed 4) (v128-splat-u8 0)) mask))
         (lo0 v128 (v128-widen-lo-u8->i16 lo)) (lo1 v128 (v128-widen-hi-u8->i16 lo))
         (hi0 v128 (v128-widen-lo-u8->i16 hi)) (hi1 v128 (v128-widen-hi-u8->i16 hi))
         (bias v128 (v128-splat-i32 8)) (vs v128 (v128-splat-f32 scale)))
    (ptr-put-v128! dst boff (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-lo-i16->i32 lo0) bias)) vs))
    (ptr-put-v128! dst (+ boff 4) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-hi-i16->i32 lo0) bias)) vs))
    (ptr-put-v128! dst (+ boff 8) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-lo-i16->i32 lo1) bias)) vs))
    (ptr-put-v128! dst (+ boff 12) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-hi-i16->i32 lo1) bias)) vs))
    (ptr-put-v128! dst (+ boff 16) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-lo-i16->i32 hi0) bias)) vs))
    (ptr-put-v128! dst (+ boff 20) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-hi-i16->i32 hi0) bias)) vs))
    (ptr-put-v128! dst (+ boff 24) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-lo-i16->i32 hi1) bias)) vs))
    (ptr-put-v128! dst (+ boff 28) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-widen-hi-i16->i32 hi1) bias)) vs))
    (return 0)))

;; Scalar Q4_0 dequant of nblocks blocks.
(def- q4-deq-scalar ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q4-deq-scalar-block dst (* b 32) src (* b 18))
      (set! b (+ b 1)))
    (return 0)))

;; Vector Q4_0 dequant of nblocks blocks.
(def- q4-deq-vector ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q4-deq-vector-block dst (* b 32) src (* b 18))
      (set! b (+ b 1)))
    (return 0)))

;; dst[0..nblocks * 32) = dequantized Q4_0 of src[0..nblocks * 18). Returns -1 before any write on bad arguments.
(def v128_dequant_q4_0_f32 ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (if (or (< nblocks 0) (> nblocks 1073741824)
          (= (call-leaf q-null (ptr-addr dst)) 1) (= (call-leaf q-null (ptr-addr src)) 1))
    (return -1))
  (if (not (= (call-leaf v128_dequant_check_overlap (ptr-addr dst) (* (* nblocks 32) 4) (ptr-addr src) (* nblocks 18)) 0))
    (return -1))
  (if (= nblocks 0) (return 0))
  (return (call-leaf q4-deq-vector nblocks dst src)))

;; Scalar Q8_0 dequant of one block: 32 codes times scale at src + off to dst + boff.
(def- q8-deq-scalar-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (let* ((scale f32 (f16-bits->f32 (call-leaf q-scale-bits src off))) (j i64 0))
    (while (< j 32)
      (ptr-put-f32! dst (+ boff j) (f32* (i64->f32 (call-leaf q8-code src off j)) scale))
      (set! j (+ j 1)))
    (return 0)))

;; Vector Q8_0 block: two 16-byte loads sign-extend through integer widening, then eight four-lane
;; conversions and multiplications write the block. The loads cover exactly the 32 data bytes.
(def- q8-deq-vector-block ((dst (ptr f32 mut)) (boff i64) (src (ptr u8)) (off i64)) -> i64
  (let* ((scale f32 (f16-bits->f32 (bit-or (load-u8 src off) (shl (load-u8 src (+ off 1)) 8))))
         (p0 v128 (ptr-load-v128 src (+ off 2))) (p1 v128 (ptr-load-v128 src (+ off 18)))
         (a v128 (v128-widen-lo-i8->i16 p0)) (b v128 (v128-widen-hi-i8->i16 p0))
         (c v128 (v128-widen-lo-i8->i16 p1)) (d v128 (v128-widen-hi-i8->i16 p1))
         (vs v128 (v128-splat-f32 scale)))
    (ptr-put-v128! dst boff (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 a)) vs))
    (ptr-put-v128! dst (+ boff 4) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 a)) vs))
    (ptr-put-v128! dst (+ boff 8) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 b)) vs))
    (ptr-put-v128! dst (+ boff 12) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 b)) vs))
    (ptr-put-v128! dst (+ boff 16) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 c)) vs))
    (ptr-put-v128! dst (+ boff 20) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 c)) vs))
    (ptr-put-v128! dst (+ boff 24) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 d)) vs))
    (ptr-put-v128! dst (+ boff 28) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 d)) vs))
    (return 0)))

;; Scalar Q8_0 dequant of nblocks blocks.
(def- q8-deq-scalar ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q8-deq-scalar-block dst (* b 32) src (* b 34))
      (set! b (+ b 1)))
    (return 0)))

;; Vector Q8_0 dequant of nblocks blocks.
(def- q8-deq-vector ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (let ((b i64 0))
    (while (< b nblocks)
      (call-leaf q8-deq-vector-block dst (* b 32) src (* b 34))
      (set! b (+ b 1)))
    (return 0)))

;; dst[0..nblocks * 32) = dequantized Q8_0 of src[0..nblocks * 34). Returns -1 before any write on bad arguments.
(def v128_dequant_q8_0_f32 ((nblocks i64) (dst (ptr f32 mut)) (src (ptr u8))) -> i64
  (if (or (< nblocks 0) (> nblocks 1073741824)
          (= (call-leaf q-null (ptr-addr dst)) 1) (= (call-leaf q-null (ptr-addr src)) 1))
    (return -1))
  (if (not (= (call-leaf v128_dequant_check_overlap (ptr-addr dst) (* (* nblocks 32) 4) (ptr-addr src) (* nblocks 34)) 0))
    (return -1))
  (if (= nblocks 0) (return 0))
  (return (call-leaf q8-deq-vector nblocks dst src)))

;; ---- BF16 conversions ----

;; BF16 to F32 in 32-value main steps, then eight at a time. A remainder reruns the overlapping
;; final group of eight, which is safe because the spans are disjoint and every access is bounded.
(def- q-bf16-wide-vector ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (let-mv ((srcb (ptr u8)) (u0 i64)) (call-leaf q-as-bytes src)
    (let ((i i64 0))
      (while (<= i (- n 32))
        (let ((v v128 (ptr-load-v128 srcb (* (+ i 0) 2))))
          (ptr-put-v128! dst (+ i 0) (v128-bf16x4->f32x4 v))
          (ptr-put-v128! dst (+ i 4) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
        (let ((v v128 (ptr-load-v128 srcb (* (+ i 8) 2))))
          (ptr-put-v128! dst (+ i 8) (v128-bf16x4->f32x4 v))
          (ptr-put-v128! dst (+ i 12) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
        (let ((v v128 (ptr-load-v128 srcb (* (+ i 16) 2))))
          (ptr-put-v128! dst (+ i 16) (v128-bf16x4->f32x4 v))
          (ptr-put-v128! dst (+ i 20) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
        (let ((v v128 (ptr-load-v128 srcb (* (+ i 24) 2))))
          (ptr-put-v128! dst (+ i 24) (v128-bf16x4->f32x4 v))
          (ptr-put-v128! dst (+ i 28) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
        (set! i (+ i 32)))
      (while (< i n)
        (if (> i (- n 8)) (set! i (- n 8)))
        (let ((v v128 (ptr-load-v128 srcb (* i 2))))
          (ptr-put-v128! dst i (v128-bf16x4->f32x4 v))
          (ptr-put-v128! dst (+ i 4) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
        (set! i (+ i 8)))
      (return 0))))

;; BF16 to F32 with the portable integer scalar form for n elements.
(def- q-bf16-wide-scalar ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (bf16-bits->f32 (ptr-load-u16 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; F32 to BF16 in 32-value main steps, then eight at a time with the same bounded final group.
(def- q-bf16-narrow-vector ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (let-mv ((dstb (ptr u8 mut)) (u0 i64)) (call-leaf q-as-bytes-mut dst)
    (let ((i i64 0))
      (while (<= i (- n 32))
        (ptr-put-v128! dstb (* (+ i 0) 2)
          (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 0)))
            (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 4)))))
        (ptr-put-v128! dstb (* (+ i 8) 2)
          (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 8)))
            (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 12)))))
        (ptr-put-v128! dstb (* (+ i 16) 2)
          (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 16)))
            (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 20)))))
        (ptr-put-v128! dstb (* (+ i 24) 2)
          (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 24)))
            (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 28)))))
        (set! i (+ i 32)))
      (while (< i n)
        (if (> i (- n 8)) (set! i (- n 8)))
        (ptr-put-v128! dstb (* i 2)
          (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src i))
            (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 4)))))
        (set! i (+ i 8)))
      (return 0))))

;; F32 to BF16 with the portable integer scalar form for n elements.
(def- q-bf16-narrow-scalar ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! dst i (f32->bf16-bits (ptr-load-f32 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; dst[0..n) = exact f32 of src[0..n), with n bf16 values in and n f32 values out. Returns -1 on bad arguments.
(def v128_quant_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (< n 0) (> n 1073741824)
          (= (call-leaf q-null (ptr-addr dst)) 1) (= (call-leaf q-null (ptr-addr src)) 1))
    (return -1))
  (if (not (= (call-leaf v128_dequant_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (>= n 8) (return (call-leaf q-bf16-wide-vector n dst src)))
  (return (call-leaf q-bf16-wide-scalar n dst src)))

;; dst[0..n) = round-to-nearest-even bf16 of src[0..n), with n f32 values in and n bf16 values out.
;; Returns -1 on bad arguments.
(def v128_quant_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (< n 0) (> n 1073741824)
          (= (call-leaf q-null (ptr-addr dst)) 1) (= (call-leaf q-null (ptr-addr src)) 1))
    (return -1))
  (if (not (= (call-leaf v128_dequant_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (>= n 32) (return (call-leaf q-bf16-narrow-vector n dst src)))
  (return (call-leaf q-bf16-narrow-scalar n dst src)))
  ))

;; x86-64 address policy: full unsigned 64-bit spans, with null at exactly zero.
(def v128-quant-x64-policy ()
  '(
;; Null is exactly address zero on x86-64.
(def- q-null ((a u64)) -> i64
  (return (if (= a 0) 1 0)))

;; Returns 1 if a span wraps past 2^64 or the spans share a byte, else 0. Subtraction forms the
;; comparisons, so a span may end exactly at 2^64 even though that endpoint has no u64 spelling.
(def v128_dequant_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (not (= an 0)) (u> (- an 1) (bit-not a)))
          (and (not (= bn 0)) (u> (- bn 1) (bit-not b)))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))
  ))

;; AArch64 address policy: strip the top byte for validation, never for memory access.
(def v128-quant-a64-policy ()
  '(
;; Untagged null is null, however the top byte is tagged.
(def- q-null ((a u64)) -> i64
  (return (if (= (bit-and a 0x00ffffffffffffff) 0) 1 0)))

;; Untag before null, endpoint and overlap checks. An exact 2^56 endpoint passes, one byte past it
;; fails, and differently tagged aliases overlap by their low 56 bits.
(def v128_dequant_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((x u64 (bit-and a 0x00ffffffffffffff)) (y u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= x 0) (= y 0)) (return 1))
    (if (or (u> an (- 72057594037927936 x)) (u> bn (- 72057594037927936 y))) (return 1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (if (u<= x y) (return (if (u< (- y x) an) 1 0)))
    (return (if (u< (- x y) bn) 1 0))))
  ))

;; Select the x86-64 address policy alongside the shared arithmetic leaves.
(def v128-quant-x64 () (append (v128-quant-common) (v128-quant-x64-policy)))
;; Select the AArch64 address policy alongside the same arithmetic leaves.
(def v128-quant-a64 () (append (v128-quant-common) (v128-quant-a64-policy)))
