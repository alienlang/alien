;;; ext/ml/rt_aln/cpu/simd/simd_v512_hash_rng.als -- AVX-512F ML PRNG, dropout and feature-hashing kernels in Typed Alien-S
;;;
;;; Counter-based Philox4x32-10 generation (Salmon et al. 2011, the PyTorch/CUDA
;;; constants), uniform [0, 1) floats, fused inverted dropout with a u8 keep mask,
;;; and MurmurHash3-fmix64 feature hashing to embedding buckets. Freestanding:
;;; no heap, no libc calls and no constant pool. Apart from the 32 B .bss
;;; CPUID/init cache (one-time probe result, see below) there is no mutable
;;; static and no atomic state, so --allow-fp-simd --verify-ir builds without
;;; mutable-statics allowance at -O1 and -O2. The Linux object carries one weak undefined
;;; environ for the CPU dispatch probe (ALIEN_NO_AVX512 override); the
;;; bare-metal object has zero undefined symbols. The 32 B .bss CPUID cache
;;; holds the one-time probe result. Build with --allow-fp-simd:
;;;   build/alien --alien-s --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --file ext/ml/rt_aln/cpu/simd/simd_v512_hash_rng.als --out-obj simd_v512_hash_rng.o
;;; or --target x86-64-none. Other targets reject the v512 leaves.
;;;
;;; Calling convention (destination first, then sources, then the count):
;;;   - Every buffer is a (pointer, element count) pair. Pointers must be nonnull,
;;;     even for n = 0 work, and every count is validated before the empty exits.
;;;   - n is in [0, 2^30] (1073741824). A declared length is in [0, 2^60] and
;;;     its byte span (length*4, or length*8 for u64 features) must not
;;;     overflow 2^63; a 2^60 u64 length whose span overflows is rejected
;;;     even with n = 0. A kernel returns -1 before any write when an
;;;     argument is invalid, 0 for scalar or empty work, and 1 for AVX-512
;;;     work. Empty work (n = 0) always returns 0, even on AVX-512 hosts; a
;;;     wide dispatch needs n >= 16.
;;;   - The output span must be disjoint from every other declared span,
;;;     including the unused declared tail past n, so no in-place aliasing is
;;;     legal. Dropout also refuses overlapping x and mask spans before any
;;;     write. The overlap check compares full declared byte spans and
;;;     refuses any span whose exclusive end reaches or passes 2^64, because
;;;     that endpoint has no u64 spelling; a nonempty span may end at
;;;     2^64 - 1, and an empty span at 2^64 - 1 is also legal. Refusals do
;;;     not write any output byte.
;;;   - Kernels touch exactly the n elements they were given; the wide loop
;;;     runs only on full 16-element blocks and the scalar tail touches one
;;;     element at a time. A null pointer (even for n = 0) or a short declared
;;;     length returns -1 before any write and never traps; empty work with
;;;     valid pointers returns 0.
;;;
;;; Dispatch takes no init call and no mode argument. The cached probe behind
;;; v512_hash_rng_has_avx512 checks CPUID and XGETBV once; on Linux, exactly
;;; ALIEN_NO_AVX512=1 disables the wide path, while every other value is
;;; ignored. Changing the variable after the first probe does not change the
;;; cached state. Counter and key arguments use only their low 32 bits.
;;;
;;; Determinism: within one call the output at element i depends only on i
;;; (through the counter block i / 4), the base counter, and the key, so the
;;; first m elements of an n-element call equal an m-element call with the
;;; same base counters (prefix-stable). The interface carries no offset, so a
;;; later chunk restarts from its own elements 0..m-1; it does not continue a
;;; previous call.
;;;
;;; PRNG Counter Layout (16 lanes per block on the wide path):
;;;   - The 16-lane AVX-512 block processes four consecutive Philox blocks, i.e.
;;;     16 u32 outputs per wide block (64 bytes). The scalar fallback emits the
;;;     same words in the same order.
;;;   - Block j (0-based) uses the 128-bit counter (c0, c1, c2, c3) plus j
;;;     with carry and the constant key (k0, k1), the standard PyTorch/CUDA/
;;;     Random123 counter stream. Each of the 10 rounds feeds back its outputs
;;;     and bumps only the key by W0 = 0x9E3779B9, W1 = 0xBB67AE85, with
;;;     M0 = 0xD2511F53, M1 = 0xCD9E8D57, matching lib/ml/gpu_mods/philox.aln.
;;;   - One 10-round block is four output words, in Philox order.
;;;
;;; Floating-point scope: results are defined under the default IEEE-754
;;; FE_TONEAREST (round to nearest even) mode with flush to zero (FTZ) and
;;; denormals are zero (DAZ) both off. Numerics are bit-exact between the
;;; AVX-512 and scalar paths in that scope. The integer, exact-convert and
;;; threshold steps below stay exact under any rounding mode, and the two
;;; paths also agree with each other in any rounding mode while FTZ and DAZ
;;; remain off; directed-mode results of inexact products are not the
;;; portable contract. Apart from the explicit promise below that finite
;;; inputs raise no FE_INVALID, FE_OVERFLOW or FE_DIVBYZERO, floating-point
;;; exception flags (inexact and underflow included, and invalid from a kept
;;; non-finite dropout input) are not part of the contract.
;;;   - Philox multiplies are integer multiply-high/low on i64 and wrap in u64.
;;;   - Uniform floats are (u >> 8) * 2^-24, so the range is exactly
;;;     [0, 1 - 2^-24] in steps of 2^-24 and the value 1 cannot occur. There
;;;     is no normal, Box-Muller, permutation, SplitMix or xxHash export in
;;;     this file, so no logarithm of a uniform value exists here. The
;;;     scalar path forms them in f64
;;;     and the wide path shifts (u >> 8) scalarly into its block buffer, then
;;;     ZMM-converts low23/2^24 plus bit23/2 (only 1.0, 2.0 and 4.0 floats);
;;;     both are exact with no rounding and no NaN, infinity or FE_INVALID.
;;;   - Dropout keeps x * inv when u01 < keep_p, else +0.0 (bits 0), with mask
;;;     1 or 0. The wide keep test compares nonnegative bit patterns as
;;;     integers, and the scalar compare is likewise exact; equality drops
;;;     in both. The wide path forms
;;;     blend as exact 0.0 or 1.0, so inv * blend is exactly 0 or inv. Both
;;;     paths normalize any zero product (including -0.0) to +0.0 with an
;;;     integer sign clear, never with a -0.0 + 0.0 float add, so the result
;;;     does not depend on the rounding mode; the scalar path computes
;;;     x * inv in f64 (exact for f32 operands) and narrows once with a range
;;;     check, so wide, tail and scalar agree bit for bit on every input. A
;;;     keep_p at or below 0, and any input whose |x| * |inv| could reach
;;;     f32 infinity, take the scalar path even on AVX-512 hosts, so the
;;;     wide multiply never overflows f32. The narrow converts only when
;;;     |v| < 0x1.ffffffp+127 (3.4028235677973366e+38, exact f64 bits
;;;     0x47effffff0000000), the FE_TONEAREST midpoint between FLT_MAX
;;;     (0x7f7fffff) and infinity, checked with an exact f64 compare, and
;;;     stores the infinity by its bits otherwise, so it never raises
;;;     FE_OVERFLOW under FE_TONEAREST. A subnormal inv_keep_p is routed to
;;;     the scalar path so flush to zero cannot diverge the wide f32 multiply
;;;     from the exact f64 product.
;;;   - On finite extremes (+-FLT_MAX, 1e-38, exact 0.0) neither path raises
;;;     FE_INVALID, FE_OVERFLOW or FE_DIVBYZERO. The wide loop reads and
;;;     writes full 16-element blocks only; the tail is scalar, so no masked
;;;     lanes exist and garbage past n cannot raise a flag or a fault.
;;;   - A keep_p at or below 0 (including -0.0) drops every element. A keep_p
;;;     at or above 1 keeps every element (u01 < 1 always). keep_p and
;;;     inv_keep_p are independent finite parameters, so the kernel checks
;;;     neither a unit interval nor a reciprocal relation; NaN and either
;;;     infinity return -1. A non-finite x takes the scalar path. A dropped
;;;     non-finite element becomes +0.0 without floating-point arithmetic on
;;;     it; a kept one follows the exact f64 product and narrow, so NaN stays
;;;     NaN, infinity times zero is NaN, and overflow beyond the midpoint
;;;     stores signed infinity.
;;;   - Feature hashing is fmix64(feature) modulo n_buckets, with the hash held
;;;     in u64. n_buckets must be in (0, 2^32] (2^32 allowed, above rejected
;;;     before any write) so the bucket always fits in a u32 and no store traps.
;;;
;;; Platform note (why the integer round is scalar on both paths): Typed Alien-S
;;; exposes no v512 32-bit multiply, shift, compare or divide (see
;;; src/comp/fs/xa_fs_s3_v512.aln). The Philox round and the Murmur finalizer
;;; are therefore integer-scalar on both paths, and the wide leaves use ZMM
;;; registers for the f32 conversion, the dropout scale/threshold, and the
;;; 64-byte block copies. The conversion and dropout lanes vectorize; the
;;; integer hash stays scalar by platform necessity. Bits are identical either
;;; way because the integer code is shared.

;; Test two half-open byte ranges: -1 when a range wraps, 1 when they share a
;; byte, else 0. An empty range overlaps nothing but still may not wrap.
(def v512_hash_rng_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- 0xffffffffffffffff a)) (u> bn (- 0xffffffffffffffff b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Report the cached CPUID and XGETBV probe, for dispatch checks by callers.
(def v512_hash_rng_has_avx512 () -> i64 (return (if (cpu-has-avx512) 1 0)))

;; Counts are bounded here so every later product of two counts and an element
;; size stays below 2^63.
(def- hr-count ((n i64)) -> i64 (return (if (or (< n 0) (> n 1073741824)) 0 1)))

;; A declared length that covers need elements. The 2^60 cap keeps its byte
;; length from wrapping; hr-apart then rejects a span whose end address wraps.
(def- hr-length ((length i64) (need i64)) -> i64
  (return (if (or (< length need) (> length 1152921504606846976)) 0 1)))

;; True when neither byte span wraps and they share no byte.
(def- hr-apart ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (if (= (call-leaf v512_hash_rng_check_overlap a an b bn) 0) 1 0)))

;; True when a byte span of length span starting at a does not wrap the address
;; space. The single-span kernels need this: a pointer just below 2^64 with a
;; small length is not caught by an overlap check, and writing to its wrapped
;; tail would crash.
(def- hr-win ((a u64) (span i64)) -> i64
  (return (if (u> span (- 0xffffffffffffffff a)) 0 1)))

;; True when v is a finite f32 (no NaN, no infinity).
(def- hr-finite ((v f32)) -> i64
  (return (if (= (bit-and (f32->bits v) 2139095040) 2139095040) 0 1)))

;; One 10-round Philox4x32-10 block in Philox order. Each round feeds back
;; (a0, a1, a2, a3) = (n0, n1, n2, n3) and bumps only the key by the Weyl
;; constants. Returns (values p01 p23) with p01 = a0 * 2^32 + a1 and
;; p23 = a2 * 2^32 + a3. Matches lib/ml/gpu_mods/philox.aln.
(def- hr-round ((c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> (values i64 i64)
  (let* ((a0 i64 (bit-and c0 4294967295)) (a1 i64 (bit-and c1 4294967295))
         (a2 i64 (bit-and c2 4294967295)) (a3 i64 (bit-and c3 4294967295))
         (b0 i64 (bit-and k0 4294967295)) (b1 i64 (bit-and k1 4294967295))
         (round i64 0))
    (while (< round 10)
      (let* ((p0 i64 (* 3528531795 a0)) (p1 i64 (* 3449720151 a2))
             (n0 i64 (bit-and (bit-xor (bit-xor (shr p1 32) a1) b0) 4294967295))
             (n1 i64 (bit-and p1 4294967295))
             (n2 i64 (bit-and (bit-xor (bit-xor (shr p0 32) a3) b1) 4294967295))
             (n3 i64 (bit-and p0 4294967295)))
        (set! a0 n0)
        (set! a1 n1)
        (set! a2 n2)
        (set! a3 n3)
        (set! b0 (bit-and (+ b0 2654435769) 4294967295))
        (set! b1 (bit-and (+ b1 3144134277) 4294967295)))
      (set! round (+ round 1)))
    (return (values (bit-or (shl a0 32) a1) (bit-or (shl a2 32) a3)))))

;; Philox block j (0-based) of the stream. Block j uses the 128-bit counter
;; (c0, c1, c2, c3) plus j with carry, keeping key (k0, k1) constant, the
;; standard PyTorch/CUDA/Random123 counter stream. Returns (values p01 p23).
(def- hr-block ((c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64) (j i64)) -> (values i64 i64)
  (let* ((lo i64 (bit-and j 4294967295)) (hi i64 (bit-and (shr j 32) 4294967295))
         (s0 i64 (+ (bit-and c0 4294967295) lo)) (carry1 i64 (shr s0 32)) (n0 i64 (bit-and s0 4294967295))
         (s1 i64 (+ (+ (bit-and c1 4294967295) hi) carry1)) (carry2 i64 (shr s1 32)) (n1 i64 (bit-and s1 4294967295))
         (s2 i64 (+ (bit-and c2 4294967295) carry2)) (carry3 i64 (shr s2 32)) (n2 i64 (bit-and s2 4294967295))
         (s3 i64 (+ (bit-and c3 4294967295) carry3)) (n3 i64 (bit-and s3 4294967295)))
    (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-round n0 n1 n2 n3 k0 k1)
      (return (values p01 p23)))))

;; Uniform [0, 1) f32 from one word: (u >> 8) * 2^-24, exact in both precisions.
(def- hr-uni ((u i64)) -> f32 (return (f64->f32 (f64/ (i64->f64 (shr u 8)) 16777216.0))))

;; Narrow an exact f64 product to f32 without raising overflow under
;; FE_TONEAREST: convert only when |v| < 0x1.ffffffp+127
;; (3.4028235677973366e+38, exact f64 bits 0x47effffff0000000), the midpoint
;; between FLT_MAX and infinity, else store the infinity by its bits. NaN
;; passes through.
(def- hr-narrow ((v f64)) -> f32
  (if (= (f64-lt (f64-abs v) 3.4028235677973366e+38) 1) (return (f64->f32 v)))
  (if (= (f64-ge v 0.0) 1) (return (bits->f32 0x7f800000)))
  (if (= (f64-le v 0.0) 1) (return (bits->f32 0xff800000)))
  (return (f64->f32 v)))



;; MurmurHash3 fmix64 finalizer, on the u64 bits as i64 arithmetic.
(def- hr-fmix ((h i64)) -> i64
  (let ((x i64 h))
    (set! x (bit-xor x (shr x 33)))
    (set! x (* x 0xff51afd7ed558ccd))
    (set! x (bit-xor x (shr x 33)))
    (set! x (* x 0xc4ceb9fe1a85ec53))
    (set! x (bit-xor x (shr x 33)))
    (return x)))

;; One bucket index, folding the feature and the bucket count. The caller
;; checked n_buckets is nonzero.
(def- hr-bucket ((f i64) (nb i64)) -> i64 (return (urem (call-leaf hr-fmix f) nb)))

;; Scalar Philox u32 fill, four words per counter block.
(def- hr-philox-scalar ((dst (ptr u32 mut)) (n i64) (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (put-u32! dst i (shr p01 32))
        (if (< (+ i 1) n) (put-u32! dst (+ i 1) (bit-and p01 4294967295)))
        (if (< (+ i 2) n) (put-u32! dst (+ i 2) (shr p23 32)))
        (if (< (+ i 3) n) (put-u32! dst (+ i 3) (bit-and p23 4294967295)))
        (set! i (+ i 4))))
    (return 0)))

;; Scalar uniform fill, through the exact f64 conversion.
(def- hr-uniform-scalar ((dst (ptr f32 mut)) (n i64) (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (put-f32! dst i (call-leaf hr-uni (shr p01 32)))
        (if (< (+ i 1) n) (put-f32! dst (+ i 1) (call-leaf hr-uni (bit-and p01 4294967295))))
        (if (< (+ i 2) n) (put-f32! dst (+ i 2) (call-leaf hr-uni (shr p23 32))))
        (if (< (+ i 3) n) (put-f32! dst (+ i 3) (call-leaf hr-uni (bit-and p23 4294967295))))
        (set! i (+ i 4))))
    (return 0)))

;; Scalar dropout element: keep x * inv in one f64 rounding, else +0.0.
;; Any zero product (including -0.0) normalizes to +0.0, as the wide path
;; does with +0.0, so wide, tail and scalar agree bit for bit.
(def- hr-dropone ((x f32) (u f32) (keep f32) (inv f32)) -> f32
  (if (= (f32-lt u keep) 1)
    (let ((r f32 (call-leaf hr-narrow (f64* (f32->f64 x) (f32->f64 inv)))))
      (if (= (bit-and (f32->bits r) 2147483647) 0) (return 0.0) (return r)))
    (return 0.0)))

;; Scalar dropout fill: uniform, scale and mask in one pass, four at a time.
(def- hr-dropout-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (mask (ptr u8 mut)) (n i64) (keep f32) (inv f32)
                          (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (let ((u0 f32 (call-leaf hr-uni (shr p01 32))) (u1 f32 (call-leaf hr-uni (bit-and p01 4294967295)))
              (u2 f32 (call-leaf hr-uni (shr p23 32))) (u3 f32 (call-leaf hr-uni (bit-and p23 4294967295))))
          (put-f32! dst i (call-leaf hr-dropone (ptr-load-f32 x i) u0 keep inv))
          (put-u8! mask i (if (= (f32-lt u0 keep) 1) 1 0))
          (if (< (+ i 1) n)
            (progn (put-f32! dst (+ i 1) (call-leaf hr-dropone (ptr-load-f32 x (+ i 1)) u1 keep inv))
                   (put-u8! mask (+ i 1) (if (= (f32-lt u1 keep) 1) 1 0))))
          (if (< (+ i 2) n)
            (progn (put-f32! dst (+ i 2) (call-leaf hr-dropone (ptr-load-f32 x (+ i 2)) u2 keep inv))
                   (put-u8! mask (+ i 2) (if (= (f32-lt u2 keep) 1) 1 0))))
          (if (< (+ i 3) n)
            (progn (put-f32! dst (+ i 3) (call-leaf hr-dropone (ptr-load-f32 x (+ i 3)) u3 keep inv))
                   (put-u8! mask (+ i 3) (if (= (f32-lt u3 keep) 1) 1 0))))))
      (set! i (+ i 4))))
  (return 0))

;; Scalar murmur buckets.
(def- hr-murmur-scalar ((feats (ptr u64)) (dst (ptr u32 mut)) (n i64) (nb i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-u32! dst i (call-leaf hr-bucket (ptr-load-u64 feats i) nb))
      (set! i (+ i 1))))
  (return 0))

;; ---- Wide (AVX-512) leaves ----

;; One 16-lane AVX-512 block of the PRNG: four Philox blocks, generated scalar
;; into a stack buffer, moved through a ZMM copy, then stored per word. The
;; integer round is shared with the scalar path by construction.
(def- hr-philox-wide ((dst (ptr u32 mut)) (n i64) (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64 (attrs avx512)
  (local-buf buf 64)
  (let ((i i64 0))
    (while (<= i (- n 16))
      (let ((bj i64 0))
        (while (< bj 4)
          (let-mv ((p01 i64) (p23 i64))
            (call-leaf hr-block c0 c1 c2 c3 k0 k1 (+ (shr i 2) bj))
            (put-u32! buf (* bj 16) (shr p01 32))
            (put-u32! buf (+ (* bj 16) 4) (bit-and p01 4294967295))
            (put-u32! buf (+ (* bj 16) 8) (shr p23 32))
            (put-u32! buf (+ (* bj 16) 12) (bit-and p23 4294967295)))
          (set! bj (+ bj 1))))
      (v512-storeu-i512! dst i (v512-loadu-i512 buf 0))
      (set! i (+ i 16)))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (put-u32! dst i (shr p01 32))
        (if (< (+ i 1) n) (put-u32! dst (+ i 1) (bit-and p01 4294967295)))
        (if (< (+ i 2) n) (put-u32! dst (+ i 2) (shr p23 32)))
        (if (< (+ i 3) n) (put-u32! dst (+ i 3) (bit-and p23 4294967295))))
      (set! i (+ i 4)))
    (return 1)))

;; Wide uniform fill: one exact ZMM conversion per 16 words, scalar tail. Buf
;; holds (u >> 8) (24 bits) scaled as low23/2^24 plus bit23/2; only 1.0, 2.0
;; and 4.0 floats appear, so no NaN or infinity can raise FE_INVALID.
(def- hr-uniform-wide ((dst (ptr f32 mut)) (n i64) (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64 (attrs avx512)
  (local-buf buf 64)
  (let ((i i64 0))
    (while (<= i (- n 16))
      (let ((bj i64 0))
        (while (< bj 4)
          (let-mv ((p01 i64) (p23 i64))
            (call-leaf hr-block c0 c1 c2 c3 k0 k1 (+ (shr i 2) bj))
            (put-u32! buf (* bj 16) (shr (shr p01 32) 8))
            (put-u32! buf (+ (* bj 16) 4) (shr (bit-and p01 4294967295) 8))
            (put-u32! buf (+ (* bj 16) 8) (shr (shr p23 32) 8))
            (put-u32! buf (+ (* bj 16) 12) (shr (bit-and p23 4294967295) 8)))
          (set! bj (+ bj 1))))
      (let* ((iv i32x16 (v512-loadu-i512 buf 0))
             (m i32x16 (v512-and-i512 iv (v512-set1-i32 8388607)))
             (tv i32x16 (v512-or-i512 m (v512-set1-i32 1065353216)))
             (fu f32x16 (v512-cast-i512->f32 tv))
             (m01 f32x16 (v512-mul-f32 (v512-sub-f32 fu (v512-set1-f32 1.0)) (v512-set1-f32 0.5)))
             (hu i32x16 (v512-and-i512 iv (v512-set1-i32 8388608)))
             (bf i32x16 (v512-or-i512 hu (v512-set1-i32 1073741824)))
             (ff f32x16 (v512-cast-i512->f32 bf))
             (h01 f32x16 (v512-mul-f32 (v512-sub-f32 ff (v512-set1-f32 2.0)) (v512-set1-f32 0.25)))
             (raw f32x16 (v512-add-f32 m01 h01))
             (upb i32x16 (v512-cast-f32->i512 raw))
             (uab i32x16 (v512-and-i512 upb (v512-set1-i32 2147483647)))
             (unb i32x16 (v512-sub-i32 (v512-sub-i32 uab uab) uab))
             (usg i32x16 (v512-and-i512 (v512-and-i512 unb (v512-set1-i32 -2147483648)) upb))
             (u01 f32x16 (v512-cast-i512->f32 (v512-or-i512 uab usg))))
        (v512-storeu-f32! dst i u01))
      (set! i (+ i 16)))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (put-f32! dst i (call-leaf hr-uni (shr p01 32)))
        (if (< (+ i 1) n) (put-f32! dst (+ i 1) (call-leaf hr-uni (bit-and p01 4294967295))))
        (if (< (+ i 2) n) (put-f32! dst (+ i 2) (call-leaf hr-uni (shr p23 32))))
        (if (< (+ i 3) n) (put-f32! dst (+ i 3) (call-leaf hr-uni (bit-and p23 4294967295)))))
      (set! i (+ i 4)))
    (return 1)))

;; Mask helper is inlined in the routine: the blend vector is staged through
;; the output span (which the scalar loop then separates from the final values),
;; so no integer-to-float conversion crosses a call or a frame load. The keep
;; test compares bit patterns as integers (exact under any rounding mode),
;; and any zero product is normalized with an integer sign clear.
(def- hr-dropout-wide ((dst (ptr f32 mut)) (x (ptr f32)) (mask (ptr u8 mut)) (n i64) (keep f32) (inv f32)
                        (c0 i64) (c1 i64) (c2 i64) (c3 i64) (k0 i64) (k1 i64)) -> i64 (attrs avx512)
  (local-buf buf 64)
  (let ((i i64 0))
    (while (<= i (- n 16))
      (let ((bj i64 0))
        (while (< bj 4)
          (let-mv ((p01 i64) (p23 i64))
            (call-leaf hr-block c0 c1 c2 c3 k0 k1 (+ (shr i 2) bj))
            (put-u32! buf (* bj 16) (shr (shr p01 32) 8))
            (put-u32! buf (+ (* bj 16) 4) (shr (bit-and p01 4294967295) 8))
            (put-u32! buf (+ (* bj 16) 8) (shr (shr p23 32) 8))
            (put-u32! buf (+ (* bj 16) 12) (shr (bit-and p23 4294967295) 8)))
          (set! bj (+ bj 1))))
      (let* ((iv i32x16 (v512-loadu-i512 buf 0))
             (mm i32x16 (v512-and-i512 iv (v512-set1-i32 8388607)))
             (tt i32x16 (v512-or-i512 mm (v512-set1-i32 1065353216)))
             (fu f32x16 (v512-cast-i512->f32 tt))
             (m01 f32x16 (v512-mul-f32 (v512-sub-f32 fu (v512-set1-f32 1.0)) (v512-set1-f32 0.5)))
             (hu i32x16 (v512-and-i512 iv (v512-set1-i32 8388608)))
             (bf i32x16 (v512-or-i512 hu (v512-set1-i32 1073741824)))
             (ff f32x16 (v512-cast-i512->f32 bf))
             (h01 f32x16 (v512-mul-f32 (v512-sub-f32 ff (v512-set1-f32 2.0)) (v512-set1-f32 0.25)))
             (raw f32x16 (v512-add-f32 m01 h01))
             (upb i32x16 (v512-cast-f32->i512 raw))
             (uab i32x16 (v512-and-i512 upb (v512-set1-i32 2147483647)))
             (unb i32x16 (v512-sub-i32 (v512-sub-i32 uab uab) uab))
             (usg i32x16 (v512-and-i512 (v512-and-i512 unb (v512-set1-i32 -2147483648)) upb))
             (uv f32x16 (v512-cast-i512->f32 (v512-or-i512 uab usg)))
             (kb i32x16 (v512-set1-i32 (f32->bits keep)))
             (ib i32x16 (v512-cast-f32->i512 uv))
             (di i32x16 (v512-sub-i32 ib kb))
             (signm i32x16 (v512-set1-i32 -2147483648))
             (sign i32x16 (v512-and-i512 di signm))
             (vv i32x16 sign)
             (w i32x16 (v512-xor-i512 vv signm))
             (fv f32x16 (v512-cast-i512->f32 (v512-or-i512 w (v512-set1-i32 1065353216))))
             (blend f32x16 (v512-mul-f32 (v512-add-f32 fv (v512-set1-f32 1.0)) (v512-set1-f32 0.5)))
             (scale f32x16 (v512-mul-f32 (v512-set1-f32 inv) blend))
             (prod f32x16 (v512-mul-f32 (v512-loadu-f32 x i) scale))
             (pb i32x16 (v512-cast-f32->i512 prod))
             (ab i32x16 (v512-and-i512 pb (v512-set1-i32 2147483647)))
             (nb i32x16 (v512-sub-i32 (v512-sub-i32 ab ab) ab))
             (sg i32x16 (v512-and-i512 (v512-and-i512 nb (v512-set1-i32 -2147483648)) pb))
             (out f32x16 (v512-cast-i512->f32 (v512-or-i512 ab sg))))
        (v512-storeu-f32! dst i blend)
        (let ((q i64 0))
          (while (< q 16)
            (put-u8! mask (+ i q) (if (= (f32-gt (ptr-load-f32 dst (+ i q)) 0.5) 1) 1 0))
            (set! q (+ q 1))))
        (v512-storeu-f32! dst i out))
      (set! i (+ i 16)))
    (while (< i n)
      (let-mv ((p01 i64) (p23 i64)) (call-leaf hr-block c0 c1 c2 c3 k0 k1 (shr i 2))
        (let ((u0 f32 (call-leaf hr-uni (shr p01 32))) (u1 f32 (call-leaf hr-uni (bit-and p01 4294967295)))
              (u2 f32 (call-leaf hr-uni (shr p23 32))) (u3 f32 (call-leaf hr-uni (bit-and p23 4294967295))))
          (put-f32! dst i (call-leaf hr-dropone (ptr-load-f32 x i) u0 keep inv))
          (put-u8! mask i (if (= (f32-lt u0 keep) 1) 1 0))
          (if (< (+ i 1) n)
            (progn (put-f32! dst (+ i 1) (call-leaf hr-dropone (ptr-load-f32 x (+ i 1)) u1 keep inv))
                   (put-u8! mask (+ i 1) (if (= (f32-lt u1 keep) 1) 1 0))))
          (if (< (+ i 2) n)
            (progn (put-f32! dst (+ i 2) (call-leaf hr-dropone (ptr-load-f32 x (+ i 2)) u2 keep inv))
                   (put-u8! mask (+ i 2) (if (= (f32-lt u2 keep) 1) 1 0))))
          (if (< (+ i 3) n)
            (progn (put-f32! dst (+ i 3) (call-leaf hr-dropone (ptr-load-f32 x (+ i 3)) u3 keep inv))
                   (put-u8! mask (+ i 3) (if (= (f32-lt u3 keep) 1) 1 0))))))
      (set! i (+ i 4)))
    (return 1)))

;; Wide murmur buckets: 16 scalar hashes through one ZMM copy per block.
(def- hr-murmur-wide ((feats (ptr u64)) (dst (ptr u32 mut)) (n i64) (nb i64)) -> i64 (attrs avx512)
  (local-buf buf 64)
  (let ((i i64 0))
    (while (<= i (- n 16))
      (put-u32! buf 0 (call-leaf hr-bucket (ptr-load-u64 feats i) nb))
      (put-u32! buf 4 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 1)) nb))
      (put-u32! buf 8 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 2)) nb))
      (put-u32! buf 12 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 3)) nb))
      (put-u32! buf 16 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 4)) nb))
      (put-u32! buf 20 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 5)) nb))
      (put-u32! buf 24 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 6)) nb))
      (put-u32! buf 28 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 7)) nb))
      (put-u32! buf 32 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 8)) nb))
      (put-u32! buf 36 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 9)) nb))
      (put-u32! buf 40 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 10)) nb))
      (put-u32! buf 44 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 11)) nb))
      (put-u32! buf 48 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 12)) nb))
      (put-u32! buf 52 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 13)) nb))
      (put-u32! buf 56 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 14)) nb))
      (put-u32! buf 60 (call-leaf hr-bucket (ptr-load-u64 feats (+ i 15)) nb))
      (v512-storeu-i512! dst i (v512-loadu-i512 buf 0))
      (set! i (+ i 16)))
    (while (< i n)
      (put-u32! dst i (call-leaf hr-bucket (ptr-load-u64 feats i) nb))
      (set! i (+ i 1)))
    (return 1)))

;; Biggest |x| of n values, and 1 when any of them is non-finite. The max
;; is tracked in integer abs-bit order (exact for finite non-negative
;; floats) and converted once at the end.
(def- hr-xscan ((x (ptr f32)) (n i64)) -> (values f64 i64)
  (let ((mb i64 0) (bad i64 0) (i i64 0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 x i)))
        (if (= (bit-and (f32->bits v) 2139095040) 2139095040) (set! bad 1)
          (let ((b i64 (bit-and (f32->bits v) 2147483647)))
            (set! mb (if (> b mb) b mb)))))
      (set! i (+ i 1)))
    (return (values (f32->f64 (bits->f32 mb)) bad))))

;; True when the wide dropout multiply cannot overflow f32, so the AVX path is
;; allowed. Otherwise the scalar f64 narrow must run. A subnormal inv is also
;; routed to the scalar path: checked once here outside the wide loop, it keeps
;; x * inv exact in f64 when flush to zero would flush the wide f32 multiply to
;; zero. The check is (inv_bits & 0x7f800000) == 0 and (inv_bits & 0x007fffff)
;; != 0; for example x = 0x4f000000 and inv = 0x00400000 give 0x0f800000 on both
;; paths even with flush to zero on.
(def- hr-widesafe ((x (ptr f32)) (n i64) (inv f32)) -> i64
  (if (and (= (bit-and (f32->bits inv) 2139095040) 0)
           (not (= (bit-and (f32->bits inv) 8388607) 0))) (return 0))
  (let-mv ((m f64) (bad i64)) (call-leaf hr-xscan x n)
    (return (if (and (= bad 0) (= (f64-le (f64* m (f32->f64 (f32-abs inv))) 3.3e38) 1)) 1 0))))

;; ---- Public entries ----

;; Generate n u32 words from counter (c0, c1, c2, c3) and key (k0, k1).
(def v512_philox4x32_10_u32 ((dst (ptr u32 mut)) (dstlen i64) (n i64) (c0 u64) (c1 u64) (c2 u64) (c3 u64)
                              (k0 u64) (k1 u64)) -> i64
  (if (or (ptr-null? dst) (= (call-leaf hr-count n) 0) (= (call-leaf hr-length dstlen n) 0)
          (< (* dstlen 4) 0)
          (= (call-leaf hr-win (ptr-addr dst) (* dstlen 4)) 0)) (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512))
    (return (call-leaf hr-philox-wide dst n c0 c1 c2 c3 k0 k1)))
  (return (call-leaf hr-philox-scalar dst n c0 c1 c2 c3 k0 k1)))

;; Generate n uniform [0, 1) f32 words from counter and key.
(def v512_philox_uniform_f32 ((dst (ptr f32 mut)) (dstlen i64) (n i64) (c0 u64) (c1 u64) (c2 u64) (c3 u64)
                               (k0 u64) (k1 u64)) -> i64
  (if (or (ptr-null? dst) (= (call-leaf hr-count n) 0) (= (call-leaf hr-length dstlen n) 0)
          (< (* dstlen 4) 0)
          (= (call-leaf hr-win (ptr-addr dst) (* dstlen 4)) 0)) (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512))
    (return (call-leaf hr-uniform-wide dst n c0 c1 c2 c3 k0 k1)))
  (return (call-leaf hr-uniform-scalar dst n c0 c1 c2 c3 k0 k1)))

;; Dropout: out[i] = x[i] * inv_keep_p when u01[i] < keep_p, else +0.0, with the
;; same decision in mask[i]. keep_p and inv_keep_p must be finite.
(def v512_philox_dropout_f32 ((dst (ptr f32 mut)) (dstlen i64) (x (ptr f32)) (xlen i64) (mask (ptr u8 mut))
                               (masklen i64) (n i64) (keep f32) (inv f32) (c0 u64) (c1 u64) (c2 u64)
                               (c3 u64) (k0 u64) (k1 u64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (ptr-null? mask) (= (call-leaf hr-count n) 0)
          (= (call-leaf hr-length dstlen n) 0) (= (call-leaf hr-length xlen n) 0)
          (= (call-leaf hr-length masklen n) 0) (= (call-leaf hr-finite keep) 0)
          (= (call-leaf hr-finite inv) 0) (< (* dstlen 4) 0) (< (* xlen 4) 0)
          (= (call-leaf hr-win (ptr-addr dst) (* dstlen 4)) 0)
          (= (call-leaf hr-win (ptr-addr x) (* xlen 4)) 0) (= (call-leaf hr-win (ptr-addr mask) masklen) 0)) (return -1))
  (let ((da u64 (ptr-addr dst)) (xa u64 (ptr-addr x)) (ma u64 (ptr-addr mask)))
    (if (or (= (call-leaf hr-apart da (* dstlen 4) xa (* xlen 4)) 0)
            (= (call-leaf hr-apart da (* dstlen 4) ma masklen) 0)
            (= (call-leaf hr-apart xa (* xlen 4) ma masklen) 0)) (return -1)))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512) (= (f32-le keep 0.0) 0)
           (= (call-leaf hr-widesafe x n inv) 1))
    (return (call-leaf hr-dropout-wide dst x mask n keep inv c0 c1 c2 c3 k0 k1)))
  (return (call-leaf hr-dropout-scalar dst x mask n keep inv c0 c1 c2 c3 k0 k1)))

;; Bucket n u64 feature IDs into [0, n_buckets) with MurmurHash3 fmix64.
;; n_buckets must be in (0, 2^32], else -1 before any write so no u32 store traps.
(def v512_murmur3_hash_u64_to_bucket ((dst (ptr u32 mut)) (dstlen i64) (feats (ptr u64)) (featlen i64)
                                       (n i64) (nb u64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? feats) (= (call-leaf hr-count n) 0)
          (= (call-leaf hr-length dstlen n) 0) (= (call-leaf hr-length featlen n) 0) (= nb 0) (u> nb 4294967296)
          (< (* featlen 8) 0) (< (* dstlen 4) 0)
          (= (call-leaf hr-win (ptr-addr dst) (* dstlen 4)) 0) (= (call-leaf hr-win (ptr-addr feats) (* featlen 8)) 0)) (return -1))
  (let ((da u64 (ptr-addr dst)) (fa u64 (ptr-addr feats)))
    (if (= (call-leaf hr-apart da (* dstlen 4) fa (* featlen 8)) 0) (return -1)))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512))
    (return (call-leaf hr-murmur-wide feats dst n nb)))
  (return (call-leaf hr-murmur-scalar feats dst n nb)))
