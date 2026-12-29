;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_lora.als -- v256 (AVX2 + FMA3 + F16C) twin of simd_v512_lora.als
;;; Freestanding f32 training leaves for x86-64 ELF, built with --allow-fp-simd. Requires AVX2, FMA3 and F16C
;;; The public C ABI borrows contiguous arrays (row-major for matrices). Dimensions are in
;;; elements and at most 2^30. Epsilon must be positive and finite. Callers supply
;;; non-null pointers even for empty shapes and are responsible for the backing lengths.
;;; Outputs must not overlap an input or each other; read-only inputs may alias. Bad
;;; arguments return -1 before any write; valid empty calls return 0 without writing.
;;; Linux honors ALIEN_NO_AVX2=1 when the host calls v256_lora_init with nonzero off.
;;; The fallback uses baseline scalar FP; neither path allocates heap memory or calls libc.
;;; Host tensors forward, merge, unmerge and batched adapter scaling live in cpu/lora.aln
;;; in f64. This module supplies the matching freestanding SIMD leaves used by the
;;; training path: DoRA rescale, SwiGLU backward and RMSNorm backward.
;;;
;;; Dispatch reads (cpu-has-avx2-fma) after (cpu-features-init! off). The host calls
;;; v256_lora_init once with getenv("ALIEN_NO_AVX2") != NULL, then kernels dispatch on
;;; (cpu-has-avx2-fma). The wide path also needs F16C; the suite checks /proc/cpuinfo for
;;; avx2, fma and f16c independently so a zero probe on a wide host fails. On bare metal
;;; pass 0. Until then the word is 0 and every entry
;;; point runs scalar. Each object that reads the word needs its own init call. The
;;; word is one private 8-byte compiler-owned storage word in .bss, initially 0, written
;;; only by the startup probe inside v256_lora_init, read only by (cpu-has-avx2-fma)
;;; checks, and its address never leaves the module or the probe. The shipped file holds
;;; zero static-i64, zero static-u32 and zero atomics. The one hidden word above is
;;; the documented exception: it is compiler owned, not user state, and is not counted
;;; as a shipped static. --verify-ir and alien-ir-verify --strict-unpriv prove that
;;; only the probe writes it and that no 256-bit instruction runs unguarded.
;;;
;;; No masked loads or stores exist for v256, so every vector loop covers full 8
;;; element blocks and every tail runs as a scalar loop. A tail never reads past the
;;; last element or a guard page. Full blocks use v256-fmadd (rounded once). Scalar
;;; tails use scalar mul and add (rounded twice), so SwiGLU element splits must stay
;;; on multiples of 8 to stay bit identical for general inputs, and DoRA splits must
;;; stay on row boundaries with columns at any offset (the per-row scalar scale makes
;;; every column split bit identical, so no multiple of 8 is needed). Column splitting
;;; does not hold for RMSNorm: splits change row moments, so RMSNorm callers must split
;;; only by rows. Small integer inputs stay exact on both paths. Vector constants inside AVX2 loops are
;;; integer broadcasts: v256-set1-i32 followed by v256-cast-i256->f32 (for example 1.0
;;; is 0x3f800000, exponent mask is 0x7f800000, abs mask is 0x7fffffff and sign is
;;; 0x80000000). Data dependent splats use the same form from computed bits. A
;;; objdump -d scan of the -O2 object must show zero legacy movss, movq, movups or
;;; movaps SSE instructions inside any repeated AVX2 loop body. If one appears, the
;;; broadcast regressed. The scalar glue outside the loops (per row scale, tails,
;;; epilogues) still uses legacy SSE by design and is not part of that scan.
;;;
;;; Argument order is fixed: dimension checks, epsilon validity, then every declared
;;; range overlap and wraparound check, then the empty early return. No empty call
;;; skips a check. The overlap helper returns 1 for overlap, 0 for disjoint and -1
;;; for a span that wraps past 2^64. A span that ends exactly at 2^64 does not wrap.
;;; Entry points treat any nonzero overlap result as rejection and return -1.
;;;
;;; Numeric contract. DoRA requires norm >= 0 and computes scale = mag / (norm + eps)
;;; in f64. Rows whose f64 scale is NaN, nonzero but below FLT_MIN in magnitude (a
;;; subnormal or vanishing f32 scale included), or above FLT_MAX run a per-element f64
;;; slow row (((f64)x * mag) / (norm + eps)); the wide and scalar arms share that one
;;; check. An exactly zero scale (mag = 0) stays on the fast path, where f32 is exact.
;;; Other rows use one scalar f32 scale per row, splatted to 8 lanes. SwiGLU: dg =
;;; dout * u * deriv and du = dout * g * sig with deriv = sig + g * sig * (1 - sig),
;;; computed with FMA in full blocks and scalar f32 in tails. RMSNorm backward: dx
;;; and dw from row moments mean(x*x) + eps and mean(x * dy * w). The wide screen keeps
;;; every |x| and |dy*w| below 2^50 by integer biased exponent, so no later f32 sum
;;; can overflow or see Inf or NaN, and the same vector pass rejects a row where a
;;; nonzero dy and w give a zero or subnormal f32 dy*w. An overflowing f32 dy*w fails
;;; the upper bound. Screened rows therefore never carry a dy*w that f32 cannot hold,
;;; and ordinary rows pay for no extra scan. Fast rows use double word f32 sums on 8
;;; lanes. Rows with a partial 8 element block skip the fast leaf and take the exact
;;; path, so no vector work runs and is discarded. Small shapes with cols below 8 run
;;; scalar directly. Rows that fail the screen, exceed 2^20 columns, have non finite
;;; inputs, or fail the error bound recompute scale and projection in exact f64 scalar
;;; order (rms-row-exact), one row at a time, outside any vector hot loop. The scalar
;;; arm runs that same leaf for every row. That f64 repair covers non finite and
;;; cancellation rows; it is IEEE f64, not infinite precision. The exact pass itself
;;; flags a finite nonzero dy and w whose f32 product underflows or overflows, so no
;;; row is scanned twice for the check. Such rows run an f64 epilogue that keeps q, the
;;; inverse RMS and the projection factor in f64 and rounds each result once; narrowing
;;; the projection to f32 first would let it vanish while its correction still matters.
;;; Because both arms route those rows through the same exact leaf and epilogue, they
;;; agree bit for bit there. Both paths overwrite dw from zero and accumulate in row order.
;;;
;;; RMSNorm range. Only the range of dy*w picks the f64 epilogue. A row whose dy*w is
;;; normal runs the f32 epilogue, which has less headroom than the true result at both
;;; ends of the range. Per row, in exact arithmetic, let q = dy*w, Q = max|q|,
;;; D = max|dy| over the call, s = sqrt(cols), inv = 1/sqrt(mean(x*x) + eps),
;;; h = inv*x, proj = inv*mean(x*q) and A = inv*mean|x*q|, so dx = inv*(q - proj*h).
;;; For finite inputs, a valid eps, and the default IEEE-754 floating-point environment
;;; (round to nearest, ties to even; MXCSR FTZ and DAZ off), neither path raises
;;; FE_OVERFLOW, FE_INVALID or FE_DIVBYZERO when both of these hold:
;;;   (1) max(1, inv) * Q * (1 + s) / 2 <= (1 - 2^-20) * FLT_MAX in every row
;;;   (2) rows * D * s <= 2^127
;;; (1) is tight: as eps goes to 0, q - proj*h reaches -Q*(1 + s)/2 in a lane with
;;; x = s - 1 and dy*w = -Q when all others have x = 1 and dy*w = Q. inv never exceeds
;;; 1/sqrt(eps), so |dy| and |w| up to 2^40 with eps >= 2^-60 satisfy both for every
;;; finite x and every legal shape. Under (1) and (2) in round-to-nearest mode the error
;;; is at most
;;;   dx: 3e-5 * S + 2^-149 * (1 + inv * (1 + |h| + A)) with S = inv * (|q| + |h|*A)
;;;   dw: (rows * 2^-24 + 3e-6) * sum_rows|dy*h| + rows * 2^-149 * (1 + D)
;;; S adds magnitudes, so dx has no relative accuracy left where q and proj*h cancel.
;;; The 2^-149 terms are f32 underflow, and a large inv scales them up. Compared with S
;;; (and sum_rows|dy*h| for dw), they stay below 1e-9 * S (and dx is exactly 0 where
;;; S = 0) when every nonzero |x|, |dy| and |w| lies in [2^-12, 2^12] and eps <= 2^24.
;;; That box also satisfies (1) and (2) for every legal shape.
;;; Outside those limits, with dy*w still normal:
;;; - 1x8, x = 4, dy = w = 1.8e19 with dy[7] negated and eps = 1e-6 breaks (1). dx[7] is
;;;   -Inf with FE_OVERFLOW, while the true value is -1.4175e38.
;;; - 1x8, x = [2^-90, 2^-63, ...], dy = [2^-63, 0, ...], w = [2^-63, 1, ...] and
;;;   eps = 2^-126 has inv near 2^63. The projection vanishes in f32 and dx[1..7] is 0,
;;;   while the true value is -3.93e-29, far below the underflow term of the bound.
;;; A dy*w above FLT_MAX (dy = w = 1.9e19 is enough) breaks (1) too: the f64 epilogue
;;; still returns the finite dx and dw, but the f32 product that classifies the row has
;;; raised FE_OVERFLOW.
;;;
;;; FP exception, range, and error-bound contracts require the default IEEE-754 rounding
;;; mode (round to nearest, ties to even) with FTZ and DAZ off (default MXCSR: flush to
;;; zero and denormals are zero are clear). Subnormals stay subnormal and no code enables
;;; FTZ or DAZ. Epsilon validity needs only its integer bit pattern, so DAZ cannot
;;; hide a negative sign or finiteness. FE_UNDERFLOW and FE_INEXACT are never promised
;;; to stay clear. For finite inputs, FE_INVALID, FE_DIVBYZERO and FE_OVERFLOW stay
;;; clear in RMSNorm under (1) and (2); in SwiGLU while |dout*u| and |dout*g| are at
;;; most 2^127 and sig is the f32 sigmoid of g; and in DoRA while norm >= 0 and every
;;; true |out| is at most (1 - 2^-22) * FLT_MAX. Callers that leave those limits must
;;; keep FP traps off. DoRA slow rows raise FE_OVERFLOW only when a true result leaves
;;; f32, and FE_INVALID only for a signaling NaN, Inf times zero, Inf / Inf or 0 / 0.
;;; eps is never 0, so FE_DIVBYZERO needs norm = -eps with a finite nonzero mag, which
;;; breaks norm >= 0. Quiet NaNs propagate without raising. The suite arms feenableexcept for
;;; those three flags on live glibc and checks fetestexcept at the edges of the ranges
;;; above. Valgrind does not emulate the flags, so those checks are skipped there;
;;; its runs show 0 errors and 0 leaks in the parent, and the forked exact-end
;;; children write past their guard and die with the expected SIGSEGV. Lines are at most
;;; 120 columns.
;;;
;;; To use many threads, give each one a disjoint range of rows for DoRA and RMSNorm, or a disjoint
;;; range of elements on multiples of 8 for SwiGLU. Kernels share no state. Do not split RMSNorm by
;;; columns: each call zeroes and overwrites all of dw, so give each thread its own dw accumulator
;;; and reduce afterwards. Inputs need no alignment.

;; Startup probe. The host calls this once with getenv("ALIEN_NO_AVX2") != NULL,
;; then the kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_lora_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Checks two unsigned half-open byte ranges: 1 for overlap, 0 for disjoint, -1 for wrap.
;; An empty range overlaps nothing. A range that ends exactly at 2^64 does not wrap.
;; This matches the v256_ml helper in shape but keeps -1 for wrap like v512_lora.
(def v256_lora_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return -1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Reports the exact CPU/OS dispatch predicate used by the three entry points.
(def v256_lora_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Tests that epsilon is positive and finite without raising on a NaN argument.
(def- valid-eps ((eps f32)) -> i64
  (let ((bits i64 (f32->bits eps)))
    (return (if (and (> bits 0) (< bits 0x7f800000)) 1 0))))

;; 1 when no f32 scale can carry the f64 scale sc64. A subnormal f32 scale keeps only
;; a few mantissa bits, so a check that a nonzero scale became zero is not enough:
;; anything nonzero below FLT_MIN (2^-126) in magnitude takes the f64 row, as does
;; anything above FLT_MAX or NaN. A scale of exactly 0 comes only from mag = 0 or an
;; infinite norm. f32 holds it exactly, sign included, so pruned rows stay fast. Both
;; arms call this, so they can never split on the boundary.
(def- dora-needs-f64 ((sc64 f64)) -> i64
  (return (if (or (= (f64-eq sc64 sc64) 0)
                  (= (f64-gt (f64-abs sc64) 3.4028234663852886e38) 1)
                  (and (= (f64-lt (f64-abs sc64) 1.1754943508222875e-38) 1) (= (f64-eq sc64 0.0) 0))) 1 0)))

;; One DoRA row in f64: out = ((f64)x * mf) / den per element. Runs when f32 cannot
;; hold the scale. Raises only the genuine flags of the true result.
(def- dora-row-f64 ((base i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mf f64) (den f64)) -> i64
  (let ((i i64 base) (end i64 (+ base cols)))
    (while (< i end)
      (put-f32! out i (f64->f32 (f64/ (f64* (f32->f64 (load-f32 x i)) mf) den)))
      (set! i (+ i 1))))
  (return 0))

;; Rescales whole vectors. Tails run scalar so no guard-page access can occur. The
;; scale is an f64 division per row; rows without a surviving f32 scale run f64.
;; The splat takes the f32 scale bits directly and the tail reuses the f32 value,
;; so no bit reload crosses the AVX region ahead of vzeroupper.
(def- dora-wide ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32))
  -> i64 (attrs avx2-fma)
  (let ((r i64 0) (base i64 0) (full i64 (bit-and cols -8)))
    (while (< r rows)
      (let* ((mf f64 (f32->f64 (load-f32 mag r)))
             (den f64 (f64+ (f32->f64 (load-f32 norm r)) (f32->f64 eps)))
             (sc64 f64 (f64/ mf den)))
        (if (= (call-leaf dora-needs-f64 sc64) 1)
          (call-leaf dora-row-f64 base cols out x mf den)
          (let ((s f32 (f64->f32 sc64)))
            (let ((scale f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits s))))
                  (i i64 base) (end i64 (+ base full)))
              (while (< i end)
                (v256-storeu-f32 out i (v256-mul-f32 scale (v256-loadu-f32 x i)))
                (set! i (+ i 8)))
              (while (< i (+ base cols))
                (put-f32! out i (f32* s (load-f32 x i)))
                (set! i (+ i 1)))))))
      (set! base (+ base cols))
      (set! r (+ r 1))))
  (return 0))

;; Baseline row rescale with the same f64 scale and slow row as the vector arm.
(def- dora-scalar ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32))
  -> i64
  (let ((r i64 0) (i i64 0))
    (while (< r rows)
      (let* ((mf f64 (f32->f64 (load-f32 mag r)))
             (den f64 (f64+ (f32->f64 (load-f32 norm r)) (f32->f64 eps)))
             (sc64 f64 (f64/ mf den)))
        (if (= (call-leaf dora-needs-f64 sc64) 1)
          (progn (call-leaf dora-row-f64 i cols out x mf den) (set! i (+ i cols)))
          (let ((s f32 (f64->f32 sc64)) (end i64 (+ i cols)))
            (while (< i end)
              (put-f32! out i (f32* s (load-f32 x i)))
              (set! i (+ i 1))))))
      (set! r (+ r 1))))
  (return 0))

;; out[r,c] = x[r,c] * (mag[r] / (norm[r] + eps)). Learned mag may be negative.
(def v256_dora_rescale_f32 ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32))
                            (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? out) (ptr-null? x) (ptr-null? mag) (ptr-null? norm)
          (= (call-leaf valid-eps eps) 0))
    (return -1))
  (let ((span u64 (* (* rows cols) 4)) (row-span u64 (* rows 4)) (o u64 (ptr-addr out))
        (ma u64 (ptr-addr mag)) (na u64 (ptr-addr norm)))
    (if (or (!= (call-leaf v256_lora_check_overlap o span (ptr-addr x) span) 0)
            (!= (call-leaf v256_lora_check_overlap o span ma row-span) 0)
            (!= (call-leaf v256_lora_check_overlap o span na row-span) 0))
      (return -1))
    (if (!= rows 0)
      (if (u< (+ ma (- row-span 1)) ma) (return -1)))
    (if (!= rows 0)
      (if (u< (+ na (- row-span 1)) na) (return -1))))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (< cols 8) (return (call-leaf dora-scalar rows cols out x mag norm eps)))
  (if (cpu-has-avx2-fma) (return (call-leaf dora-wide rows cols out x mag norm eps)))
  (return (call-leaf dora-scalar rows cols out x mag norm eps)))

;; Computes both SwiGLU gradients from one load of each operand. Tails run scalar.
(def- swiglu-wide ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32))
                   (sig (ptr f32))) -> i64 (attrs avx2-fma)
  (let ((i i64 0) (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000))))
    (while (<= (+ i 8) n)
      (let* ((d f32x8 (v256-loadu-f32 dout i)) (v f32x8 (v256-loadu-f32 g i)) (s f32x8 (v256-loadu-f32 sig i))
             (deriv f32x8 (v256-fmadd-f32 (v256-mul-f32 v s) (v256-sub-f32 one s) s)))
        (v256-storeu-f32 dg i (v256-mul-f32 (v256-mul-f32 d (v256-loadu-f32 u i)) deriv))
        (v256-storeu-f32 du i (v256-mul-f32 (v256-mul-f32 d v) s)))
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((d f32 (load-f32 dout i)) (v f32 (load-f32 g i)) (s f32 (load-f32 sig i)))
        (put-f32! dg i (f32* (f32* d (load-f32 u i)) (f32+ s (f32* (f32* v s) (f32- 1.0 s)))))
        (put-f32! du i (f32* (f32* d v) s)))
      (set! i (+ i 1))))
  (return 0))

;; Baseline fused backward loop; s is the saved forward sigmoid(g).
(def- swiglu-scalar ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32))
                     (sig (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((d f32 (load-f32 dout i)) (v f32 (load-f32 g i)) (s f32 (load-f32 sig i)))
        (put-f32! dg i (f32* (f32* d (load-f32 u i)) (f32+ s (f32* (f32* v s) (f32- 1.0 s)))))
        (put-f32! du i (f32* (f32* d v) s)))
      (set! i (+ i 1))))
  (return 0))

;; Fused gradients for y = u * g * sigmoid(g), given dout and the saved f32 sigmoid.
(def v256_swiglu_bwd_f32 ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32))
                         (sig (ptr f32))) -> i64
  (if (or (u> n 1073741824) (ptr-null? dg) (ptr-null? du) (ptr-null? dout) (ptr-null? g) (ptr-null? u) (ptr-null? sig))
    (return -1))
  (let ((b u64 (* n 4)) (a u64 (ptr-addr dg)) (c u64 (ptr-addr du)))
    (if (or (!= (call-leaf v256_lora_check_overlap a b c b) 0)
            (!= (call-leaf v256_lora_check_overlap a b (ptr-addr dout) b) 0)
            (!= (call-leaf v256_lora_check_overlap a b (ptr-addr g) b) 0)
            (!= (call-leaf v256_lora_check_overlap a b (ptr-addr u) b) 0)
            (!= (call-leaf v256_lora_check_overlap a b (ptr-addr sig) b) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr dout) b) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr g) b) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr u) b) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr sig) b) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma) (return (call-leaf swiglu-wide n dg du dout g u sig)))
  (return (call-leaf swiglu-scalar n dg du dout g u sig)))

;; Exact-repair epilogue for rows whose dy*w leaves the normal f32 range. The caller
;; passes the inverse RMS and the projection factor (mean(x*dy*w) times the inverse
;; RMS, so dx carries dot(dy*w, x) * inv_rms^3 / d as its correction) in f64, never
;; narrowed first: the projection can sit far below FLT_MIN while the correction it
;; makes is as large as q itself. q and h stay in f64 too and each result rounds once
;; to f32. dw still accumulates in f32 row order. Bit-identical on both arms.
(def- rms-epilogue-f64 ((cols i64) (base i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                        (w (ptr f32)) (inv f64) (proj f64)) -> i64
  (let ((j i64 0))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (dyv f64 (f32->f64 (load-f32 dy i)))
             (q f64 (f64* dyv (f32->f64 (load-f32 w j))))
             (h f64 (f64* inv (f32->f64 (load-f32 x i)))))
        (put-f32! dx i (f64->f32 (f64* inv (f64- q (f64* proj h)))))
        (put-f32! dw j (f32+ (load-f32 dw j) (f64->f32 (f64* dyv h)))))
      (set! j (+ j 1))))
  (return 0))

;; Recomputes difficult row moments in scalar order, outside the vector hot loop.
;; Accumulates in standard IEEE f64, not infinite precision: extreme dynamic range
;; at or above 2^53 can lose small terms in f64 (for example [2^60, 1, -2^60, 0, ...]
;; loses the 1), so the repair covers non finite and moderate cancellation rows only.
;; The same pass classifies dy*w in f32, so a finite nonzero dy and w whose product
;; underflows to zero or a subnormal (biased exponent 0) or overflows (255) is caught
;; without scanning the row again. A NaN or Inf operand does not flag the row by
;; itself, so it propagates through the f32 epilogue as it would on the wide arm. Factors land in out:
;; f32 scale and projection bits at 0 and 4 for the f32 epilogue, then the f64 scale
;; and projection at 8 and 16. Returns 1 when the row needs the f64 epilogue.
(def- rms-row-exact ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))
                     (eps f32) (out (slice u8 mut) :borrowed)) -> i64
  (let ((j i64 0) (sq f64 0.0) (dot f64 0.0) (bad i64 0) (n f64 (i64->f64 cols)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (d f32 (load-f32 dy i)) (ww f32 (load-f32 w j))
             (v f64 (f32->f64 (load-f32 x i))) (q f64 (f64* (f32->f64 d) (f32->f64 ww)))
             (qe i64 (bit-and (shr (f32->bits (f32* d ww)) 23) 255))
             (db i64 (bit-and (f32->bits d) 0x7fffffff)) (wb i64 (bit-and (f32->bits ww) 0x7fffffff)))
        (if (and (or (= qe 0) (= qe 255)) (> db 0) (< db 0x7f800000) (> wb 0) (< wb 0x7f800000))
          (set! bad 1))
        (set! sq (f64+ sq (f64* v v)))
        (set! dot (f64+ dot (f64* v q))))
      (set! j (+ j 1)))
    (let* ((scale f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sq n) (f32->f64 eps)))))
           (proj f64 (f64* (f64/ dot n) scale)))
      (put-u32! out 0 (bit-and (f32->bits (f64->f32 scale)) 0xffffffff))
      (put-u32! out 4 (bit-and (f32->bits (f64->f32 proj)) 0xffffffff))
      (put-f64! out 8 scale)
      (put-f64! out 16 proj)
      (return bad))))

;; Baseline two-pass RMSNorm backward. Every row takes its moments and its dy*w
;; classification from rms-row-exact, the leaf the wide arm repairs with, so the two
;; arms route extreme rows identically. dw accumulates in row order, starting from
;; zero rather than the incoming buffer.
(def- rms-scalar ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                  (w (ptr f32)) (eps f32)) -> i64
  (local-buf bits 24)
  (let ((j i64 0) (r i64 0) (base i64 0))
    (while (< j cols)
      (put-f32! dw j 0.0)
      (set! j (+ j 1)))
    (while (< r rows)
      (if (= (call-leaf rms-row-exact cols base dy x w eps bits) 1)
        (call-leaf rms-epilogue-f64 cols base dx dw dy x w (load-f64 bits 8) (load-f64 bits 16))
        (let ((inv f32 (bits->f32 (load-u32 bits 0))) (proj f32 (bits->f32 (load-u32 bits 4))))
          (set! j 0)
          (while (< j cols)
            (let* ((i i64 (+ base j)) (d f32 (load-f32 dy i)) (q f32 (f32* d (load-f32 w j)))
                   (h f32 (f32* inv (load-f32 x i))))
              (put-f32! dx i (f32* inv (f32- q (f32* proj h))))
              (put-f32! dw j (f32+ (load-f32 dw j) (f32* d h))))
            (set! j (+ j 1)))))
      (set! base (+ base cols))
      (set! r (+ r 1))))
  (return 0))

;; Returns 1 when the f32 fast leaf can certify the row: every |x| and |dy*w| is below
;; 2^50, and no nonzero dy and w lose their product to a zero or subnormal f32. The
;; exponent maxima see Inf, NaN and an overflowing dy*w as large, so the upper bound
;; covers overflow and no later sum can overflow or see a non finite value. The lower
;; check rides in the same vector pass as integer compares on lanes the screen already
;; loaded: an ordinary row pays for no extra scan, and a row with one underflowing
;; lane goes to rms-row-exact even when the rest of the row would certify easily. A
;; zero or subnormal product also proves both operands finite, so the compares only
;; have to rule out a zero operand. cols must be a multiple of 8, as rms-wide ensures,
;; so there is no tail.
(def- rms-row-screen ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))) -> i64 (attrs avx2-fma)
  (local-buf padx 32)
  (local-buf padq 32)
  (local-buf padb 32)
  (let ((j i64 0)
        (mx i32x8 (v256-setzero-i256)) (mq i32x8 (v256-setzero-i256)) (bad i32x8 (v256-setzero-i256))
        (zero i32x8 (v256-setzero-i256)) (one i32x8 (v256-set1-i32 1))
        (mask i32x8 (v256-set1-i32 0x7f800000)) (absmask i32x8 (v256-set1-i32 0x7fffffff)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (d f32x8 (v256-loadu-f32 dy i)) (g f32x8 (v256-loadu-f32 w j))
             (ex i32x8 (v256-srli-i32 (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 x i)) mask) 23))
             (eq i32x8 (v256-srli-i32 (v256-and-i256 (v256-cast-f32->i256 (v256-mul-f32 d g)) mask) 23))
             (ad i32x8 (v256-and-i256 (v256-cast-f32->i256 d) absmask))
             (aw i32x8 (v256-and-i256 (v256-cast-f32->i256 g) absmask)))
        (set! mx (v256-max-i32 mx ex))
        (set! mq (v256-max-i32 mq eq))
        (set! bad (v256-or-i256 bad (v256-and-i256 (v256-cmpgt-i32 one eq)
          (v256-cmpgt-i32 (v256-min-i32 ad aw) zero)))))
      (set! j (+ j 8)))
    (v256-storeu-i256 padx 0 mx)
    (v256-storeu-i256 padq 0 mq)
    (v256-storeu-i256 padb 0 bad)
    (let ((top i64 0))
      (let* ((a0 i64 (load-u32 padx 0)) (a1 i64 (load-u32 padx 4)) (a2 i64 (load-u32 padx 8))
             (a3 i64 (load-u32 padx 12)) (a4 i64 (load-u32 padx 16)) (a5 i64 (load-u32 padx 20))
             (a6 i64 (load-u32 padx 24)) (a7 i64 (load-u32 padx 28))
             (b0 i64 (load-u32 padq 0)) (b1 i64 (load-u32 padq 4)) (b2 i64 (load-u32 padq 8))
             (b3 i64 (load-u32 padq 12)) (b4 i64 (load-u32 padq 16)) (b5 i64 (load-u32 padq 20))
             (b6 i64 (load-u32 padq 24)) (b7 i64 (load-u32 padq 28))
             (c i64 (bit-or (bit-or (bit-or (load-u32 padb 0) (load-u32 padb 4))
                              (bit-or (load-u32 padb 8) (load-u32 padb 12)))
                      (bit-or (bit-or (load-u32 padb 16) (load-u32 padb 20))
                              (bit-or (load-u32 padb 24) (load-u32 padb 28))))))
        (if (!= c 0) (return 0))
        (if (> a0 top) (set! top a0))
        (if (> a1 top) (set! top a1))
        (if (> a2 top) (set! top a2))
        (if (> a3 top) (set! top a3))
        (if (> a4 top) (set! top a4))
        (if (> a5 top) (set! top a5))
        (if (> a6 top) (set! top a6))
        (if (> a7 top) (set! top a7))
        (if (> b0 top) (set! top b0))
        (if (> b1 top) (set! top b1))
        (if (> b2 top) (set! top b2))
        (if (> b3 top) (set! top b3))
        (if (> b4 top) (set! top b4))
        (if (> b5 top) (set! top b5))
        (if (> b6 top) (set! top b6))
        (if (> b7 top) (set! top b7)))
      (return (if (<= top 176) 1 0)))))

;; Row moments of a screened row. dot is a double-word f32 sum (TwoProduct and TwoSum), so signed
;; rows stay here. Returns the packed factors when the error bound holds, else 0. Like the
;; screen, it needs cols to be a multiple of 8.
(def- rms-row-fast ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))
                    (eps f32)) -> i64 (attrs avx2-fma)
  (local-buf lane 32)
  (let ((j i64 0) (full i64 (bit-and cols -8))
        (vsq f32x8 (v256-setzero-f32)) (sqc f32x8 (v256-setzero-f32))
        (hi f32x8 (v256-setzero-f32)) (lo f32x8 (v256-setzero-f32)) (vabs f32x8 (v256-setzero-f32))
        (absmask i32x8 (v256-set1-i32 0x7fffffff)) (sign i32x8 (v256-set1-i32 0x80000000)))
    (while (< j full)
      (let* ((i i64 (+ base j))
             (v f32x8 (v256-loadu-f32 x i)) (d f32x8 (v256-loadu-f32 dy i))
             (g f32x8 (v256-loadu-f32 w j)) (q f32x8 (v256-mul-f32 d g))
             (nq f32x8 (v256-cast-i256->f32 (v256-xor-i256 (v256-cast-f32->i256 q) sign)))
             (qe f32x8 (v256-fmadd-f32 d g nq)) (p f32x8 (v256-mul-f32 q v))
             (np f32x8 (v256-cast-i256->f32 (v256-xor-i256 (v256-cast-f32->i256 p) sign)))
             (r f32x8 (v256-fmadd-f32 qe v (v256-fmadd-f32 q v np)))
             (top f32x8 (v256-add-f32 hi p)) (z f32x8 (v256-sub-f32 top hi)))
        (set! lo (v256-add-f32 lo (v256-add-f32 r
          (v256-add-f32 (v256-sub-f32 hi (v256-sub-f32 top z)) (v256-sub-f32 p z)))))
        (set! hi top)
        (set! vabs (v256-add-f32 vabs (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 p) absmask))))
        (let* ((y f32x8 (v256-sub-f32 (v256-mul-f32 v v) sqc)) (u f32x8 (v256-add-f32 vsq y)))
          (set! sqc (v256-sub-f32 (v256-sub-f32 u vsq) y))
          (set! vsq u)))
      (set! j (+ j 8)))
    (let* ((sum f32x8 (v256-add-f32 hi lo)) (sq f32 (v256-hsum-f32 vsq)) (dot f32 (v256-hsum-f32 sum))
           (lanes f32 (v256-hsum-f32
                        (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 sum) absmask))))
           (adot f32 (v256-hsum-f32 vabs)) (tails f32 (v256-hsum-f32 lo)))
      ;; Spill the high words and finish every lane sum while the YMM state is still
      ;; live. Nothing 256-bit survives this store, so the compiler puts vzeroupper
      ;; ahead of the scalar moves below instead of after them.
      (v256-storeu-f32 lane 0 hi)
      (let* ((n f32 (i64->f32 cols)) (c f32 (f32* (f32+ (f32* n 0.125) 5.0) 1.1920928955078125e-7))
             (tail f64 (f32->f64 tails)))
      ;; With u = 2^-24 and m 8-lane steps the f32 lane tree loses at most 8u*sum|lane|. When that is
      ;; too much for a signed row, add the 8 high words in f64 instead of rescanning the row.
      (if (= (f32-le (f32* lanes 4.76837158203125e-7) (f32* (f32-abs dot) 5.0e-6)) 0)
          (let ((a f64 (f64+ (f64+ (f32->f64 (load-f32 lane 0)) (f32->f64 (load-f32 lane 4)))
                         (f64+ (f32->f64 (load-f32 lane 8)) (f32->f64 (load-f32 lane 12)))))
                (b f64 (f64+ (f64+ (f32->f64 (load-f32 lane 16)) (f32->f64 (load-f32 lane 20)))
                         (f64+ (f32->f64 (load-f32 lane 24)) (f32->f64 (load-f32 lane 28))))))
            (set! dot (f64->f32 (f64+ (f64+ a b) tail)))))
      ;; The double-word sum loses at most (m+5)^2 u^2*sum|term| with m = n/8 8-lane steps.
      ;; Underflow adds under 2^-78, hence the 2^-60 floor. This bound certifies the row
      ;; moments and error relative to the size of the terms |dx_term| only; it does not
      ;; cover catastrophic cancellation in the final dx subtraction (for example 1x8 with
      ;; x = w = 1, dy = 2^40 and eps = 2^-23 cancels in f32 after certified moments).
      (if (or (= (f32-ge sq 7.703719777548943e-34) 0) (= (f32-ge (f32-abs dot) 8.673617379884035e-19) 0)
              (= (f32-le (f32* (f32* c c) adot) (f32* (f32-abs dot) 5.0e-6)) 0))
        (return 0))
      (let ((scale f32 (f32/ 1.0 (f32-sqrt (f32+ (f32/ sq n) eps)))))
        (return (bit-or (bit-and (f32->bits scale) 0xffffffff) (shl (f32->bits (f32* (f32/ dot n) scale)) 32))))))))

;; Vector backward pass. A row whose moments cannot be certified in f32 (a dy*w outside
;; the normal f32 range, extreme range, strong cancellation or more than 2^20 columns)
;; takes them from the scalar f64 leaf instead, which flags the dy*w range in its own
;; pass. Flagged rows run the f64 epilogue with f64 factors; the scalar tail factors
;; are read after the vector loop, keeping legacy moves out of the AVX region ahead of
;; vzeroupper.
(def- rms-wide ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                (w (ptr f32)) (eps f32)) -> i64
  (attrs avx2-fma)
  (local-buf bits 24)
  (let ((full i64 (bit-and cols -8))
        (j i64 0)
        (r i64 0)
        (base i64 0))
    (while (< j full)
      (v256-storeu-f32 dw j (v256-setzero-f32))
      (set! j (+ j 8)))
    (while (< j cols)
      (put-f32! dw j 0.0)
      (set! j (+ j 1)))
    (while (< r rows)
      (let ((pair i64 0) (f64row i64 0))
        (if (and (<= cols 1048576) (= (bit-and cols 7) 0))
          (if (!= (call-leaf rms-row-screen cols base dy x w) 0)
            (set! pair (call-leaf rms-row-fast cols base dy x w eps))))
        (if (= pair 0)
          (set! f64row (call-leaf rms-row-exact cols base dy x w eps bits))
          (progn (put-u32! bits 0 (bit-and pair 0xffffffff))
                 (put-u32! bits 4 (bit-and (shr pair 32) 0xffffffff))))
        (if (= f64row 1)
          (call-leaf rms-epilogue-f64 cols base dx dw dy x w (load-f64 bits 8) (load-f64 bits 16))
          (let ((inv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 bits 0))))
                (proj f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 bits 4)))))
            (set! j 0)
            (while (< j full)
              (let* ((i i64 (+ base j)) (v f32x8 (v256-loadu-f32 x i)) (d f32x8 (v256-loadu-f32 dy i))
                     (q f32x8 (v256-mul-f32 d (v256-loadu-f32 w j))) (h f32x8 (v256-mul-f32 inv v)))
                (v256-storeu-f32 dx i (v256-mul-f32 inv (v256-sub-f32 q (v256-mul-f32 proj h))))
                (v256-storeu-f32 dw j (v256-fmadd-f32 d h (v256-loadu-f32 dw j))))
              (set! j (+ j 8)))
            (let ((inv-s f32 (bits->f32 (load-u32 bits 0)))
                  (proj-s f32 (bits->f32 (load-u32 bits 4))))
              (while (< j cols)
                (let* ((i i64 (+ base j)) (d f32 (load-f32 dy i)) (q f32 (f32* d (load-f32 w j)))
                       (h f32 (f32* inv-s (load-f32 x i))))
                  (put-f32! dx i (f32* inv-s (f32- q (f32* proj-s h))))
                  (put-f32! dw j (f32+ (load-f32 dw j) (f32* d h))))
                (set! j (+ j 1)))))))
      (set! base (+ base cols))
      (set! r (+ r 1))))
  (return 0))

;; With m = mean(x*x) + eps and q = dy*w, dx = (q - x*mean(x*q)/m)/sqrt(m).
;; Overwrites dw with sum_rows(dy*x/sqrt(m)); f32 intermediates obey IEEE range limits.
(def v256_rmsnorm_bwd_f32 ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                          (w (ptr f32)) (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? dx) (ptr-null? dw) (ptr-null? dy) (ptr-null? x)
          (ptr-null? w) (= (call-leaf valid-eps eps) 0))
    (return -1))
  (let ((span u64 (* (* rows cols) 4)) (b u64 (* cols 4)) (a u64 (ptr-addr dx)) (c u64 (ptr-addr dw)))
    (if (or (!= (call-leaf v256_lora_check_overlap a span c b) 0)
            (!= (call-leaf v256_lora_check_overlap a span (ptr-addr dy) span) 0)
            (!= (call-leaf v256_lora_check_overlap a span (ptr-addr x) span) 0)
            (!= (call-leaf v256_lora_check_overlap a span (ptr-addr w) b) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr dy) span) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr x) span) 0)
            (!= (call-leaf v256_lora_check_overlap c b (ptr-addr w) b) 0))
      (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (< cols 8) (return (call-leaf rms-scalar rows cols dx dw dy x w eps)))
  (if (cpu-has-avx2-fma) (return (call-leaf rms-wide rows cols dx dw dy x w eps)))
  (return (call-leaf rms-scalar rows cols dx dw dy x w eps)))
