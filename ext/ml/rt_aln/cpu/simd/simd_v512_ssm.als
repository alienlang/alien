;;; ext/ml/rt_aln/cpu/simd/simd_v512_ssm.als -- AVX-512 selective state-space, depthwise causal Conv1D and gated RMSNorm kernels
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no heap and no libc. On x86-64-linux there is one undefined
;;; symbol, a weak environ for the CPU check (nm -u shows only that weak entry); on x86-64-none nm -u is empty.
;;; Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_ssm.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v512_ssm.o
;;;
;;; Dispatch: SSM takes its 16-lane f32x16 path for every D when (cpu-has-avx512) holds, with D < 16 running one
;;; masked block. Conv and RMSNorm take their wide paths when (cpu-has-avx512) holds and D >= 16. Without AVX-512
;;; or with ALIEN_NO_AVX512=1, SSM runs a scalar loop with exactly the same f32 fused steps, while Conv and RMSNorm
;;; run scalar f64 loops. Conv and RMSNorm also run those scalar loops below D = 16.
;;;
;;; Tensor layouts (row-major, channel dimension D innermost so one vector covers 16 channels):
;;;   - SSM: a[t,d,n] = a[((t * N + n) * D) + d] and bx like a; c[t,n] = c[t * N + n]; dskip[d] (NULL means zeros);
;;;     x[t,d] = x[t * D + d]; dst[t,d] = dst[t * D + d]. N is the state size.
;;;   - Conv: x[t,d] = x[t * D + d]; w[j,d] = w[j * D + d] (tap-major, K taps); bias[d] (NULL means zeros);
;;;     dst[t,d] = dst[t * D + d].
;;;   - RMSNorm: x[r,d], z[r,d] and dst[r,d] are rows * D elements; w[d] (NULL means ones).
;;;
;;; Math:
;;;   - SSM: h[d,n] starts at 0; h[d,n] = a[t,d,n] * h[d,n] + bx[t,d,n]; y[t,d] = sum_n c[t,n] * h[d,n] +
;;;     dskip[d] * x[t,d]. The scan loops over n outermost with one D vector of state per 16-channel block, and y
;;;     accumulates one n at a time, so any N works with no per-n storage.
;;;   - Conv: out[t,d] = bias[d] + sum_j w[j,d] * x[t-j,d], with x held at 0 for t-j < 0. use-silu 1 applies SiLU to
;;;     the result; use-silu 0 returns the linear convolution.
;;;   - RMSNorm: v = x * silu(z), y = v / sqrt(mean(v^2) + eps) * w (population mean, eps inside the root).
;;;
;;; Calling convention:
;;;   - Dimensions first, then args. Pointers need no alignment; D tails use masked accesses everywhere.
;;;   - A kernel checks every argument first, even when a dimension is 0. It returns -1 before any write if a
;;;     dimension is negative or above 2^30, a kernel width is outside [1, 8], a silu flag is not 0 or 1, eps is
;;;     unusable, a required pointer is NULL, element counts exceed 2^60, or the destination overlaps an input.
;;;     It returns 0 on success. Empty work returns 0 and touches no memory. rmsnorm also accepts dst == x exactly.
;;;   - eps must be finite and strictly positive and at most 1e300. eps above 1e300 is rejected because the output
;;;     scale 1 / sqrt(mean + eps) would leave 1e-150, and a larger eps adds no useful precision.
;;;     A row whose RMSNorm scale leaves [1e-12, 1e18] uses the f64 path for that row, so large inputs keep their
;;;     scale; a row that could produce |v| above 1e18, or whose min z is below -80, also uses the f64 path (see below).
;;;     So does a row whose nonzero silu(z) or nonzero v = x * silu(z) would be subnormal or zero in f32, since the
;;;     scale and weight can still lift that lane to an ordinary value and must get the chance to do so.
;;;     So does every row when a nonzero weight leaves [2^-20, 2^20] in magnitude, including a NaN or infinity
;;;     weight, because the wide path should never let a weight turn its scale into 0 or infinity. Large positive
;;;     gates otherwise stay on the wide path because silu(z) = z there with no subnormal quantization. A row
;;;     holding a quiet NaN in x or z becomes all NaN; a NaN weight makes only its own lane NaN. A row holding
;;;     +-inf in v (from x times a non-zero silu) becomes 0 in finite lanes with a finite weight, and NaN in the
;;;     inf lanes, because the mean is inf and the scale is 0 (inf * 0 is NaN).
;;;     z = -inf is finite, namely the least f32 subnormal, so it stays finite and never makes the row all NaN.
;;;   - Tail lanes come back from masked loads as 0 and final tail vectors pass a mask before store.
;;;   - Floating-point scope: callers are assumed to run in default IEEE-754 round-to-nearest-even mode with FTZ and
;;;     DAZ off (neither checked nor changed at runtime). Floating-point exception flags (FE_INVALID, FE_OVERFLOW,
;;;     FE_UNDERFLOW, FE_INEXACT) and traps are not part of the contract and may differ between wide and scalar arms
;;;     (including under non-default MXCSR modes such as DAZ or live FE_UNDERFLOW traps).
;;;
;;; Floating-point semantics:
;;;   - SSM has one precision policy for every D and every CPU. y starts at f32(dskip * x), or at 0 when dskip is
;;;     NULL. Then, in increasing n, each channel takes h = fma-f32(a, h, bx) for each t and y = fma-f32(c, h, y),
;;;     with h and y in f32 after every step. Full blocks, masked tails, D below 16 and the no-AVX-512 fallback
;;;     all run those steps in that order, so a non-NaN channel result is bit-identical for any D; a NaN result is a
;;;     NaN on both paths, and its sign and payload are not part of the contract. Typed Alien-S has no scalar f32
;;;     FMA, but the scalar step is an exact FMA rather than an f64 accumulation. Under default RNE with FTZ/DAZ off,
;;;     it keeps a quiet NaN addend from exposing a separate infinity-times-zero product, matching hardware FMA
;;;     results across every D and both paths. A product of two f32 values is
;;;     exact in f64, and it corrects the only sums that f64 could double-round, namely an f32 midpoint or
;;;     a sum in the f32 subnormal range, before it rounds once to f32. The error therefore grows with the scan
;;;     length, relative to the sum of the magnitudes, and a partial sum whose rounded f32 result overflows becomes infinite at
;;;     every D. In particular 1 + 2^-25 - 1 gives 0 at D = 1, 15, 16 and 17, and 2e38 * 2 followed by -2e38 * 2
;;;     gives +inf, because the first fused step has already left the f32 range. Both SSM loops are O(T * D * N)
;;;     with O(1) state, since y itself carries the running sum across n; no value of N rescans earlier t values.
;;;   - Conv does not make that promise. Its wide path rounds each tap in f32, while its scalar path sums in f64
;;;     and applies the f64 SiLU, so Conv's last bits (and a cancellation near the f32 range) can differ below
;;;     D = 16 or without AVX-512. RMSNorm likewise has a wide f32 row and an f64 row, chosen by the rules here.
;;;     RMSNorm first reduces only the exponent bits of x and z, before it does any arithmetic on the values.
;;;     That form has no NaN for a max reduction to hide behind: an x exponent of at least 187, or a z exponent of
;;;     255, sends the row to f64, and 255 covers every NaN and infinity alongside the large finite x values that
;;;     the x threshold catches. Only then does the kernel trust an ordinary max for the remaining bounds, so
;;;     [NaN, 1e38] with z = 10 never overflows f32 on the wide path. A row that could produce |v| above
;;;     1e18, or whose min z is below -80, also uses f64, and so does a row whose scale leaves [1e-12, 1e18].
;;;     The first pass also records the small end of the f32 values it formed. A nonzero z whose silu(z) is
;;;     subnormal or zero, and a lane with nonzero x and z whose v is subnormal or zero, both send the row to f64.
;;;     That check matters because rounding either value first can erase a lane that a large scale and weight
;;;     would have made ordinary, or one that should at least have landed on the subnormal output grid.
;;;     On a wide row the kernel forms v in f32, multiplies the f32 scale by w, and only then multiplies by v, so
;;;     v * scale never rounds (or falls onto the subnormal grid) before the weight can act. The weight rule above
;;;     keeps every nonzero scale * w product normal. A row outside the rule stays in f64 through w and rounds
;;;     the finished lane once.
;;;   - Cost note (RMSNorm f64 fallback): a single tiny-value lane sends the entire row to f64 (up to ~14.5x slower
;;;     at D = 4096), and the screening pass adds roughly 2-8% on ordinary rows.
;;;   - SSM uses its masked block for D from 1 to 15 as well (winning from D >= 2; at D = 1 the masked block runs
;;;     about 1.48x-1.76x slower than scalar across T = 64 to 1024, N = 16 and 1.04x-1.21x at N = 1). Conv and RMSNorm dispatch directly to scalar below D = 16.
;;;
;;; SiLU (silu(x) = x / (1 + e^-x)) uses the stable split silu(x) = (max(x,0) + min(x,0) * e) / (1 + e) with
;;; e = e^-|x| from a degree-6 minimax polynomial for |r| <= ln2 / 2, held as e * 2^64 until the last step so tiny
;;; results stay representable. x is clamped at -108, where silu is the least subnormal and not 0. The scalar f64
;;; path uses e^-|x| with the argument clamped to [-700, 700] and the same split. Both clamps are -108 for the
;;; final SiLU value; the 700 clamp only bounds the f64 exponent argument. silu(-inf) is the least subnormal on
;;; both paths (silu(+inf) is +inf, NaN stays NaN). For |x| up to 80 the wide f32 and scalar f64 exps agree within
;;; 1e-6 relative; for x below -80 the result is near the f32 subnormal grid and the wide result is quantized to
;;; 1-2 subnormal steps, which is up to about 50% relative (measured 27% on x = 1e38, z = -107.5, eps = 1e-20 in
;;; e^-|x| before rounding) but below 6e-45 absolute and negligible after RMSNorm scaling for z >= -108 (below -108, e.g. D = 17, x = 1e38, z = -1000, eps = 1e-20, the clamp leaves -1 instead of 0); rows with min z below
;;; -80 take the f64 path so the published RMSNorm output never carries that bound, while large positive gates
;;; stay wide with silu(z) = z.

;; ---- Arguments ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and counts are unsigned.
;; A range that runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v512_ssm_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX-512 paths, else 0.
(def v512_ssm_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Returns 1 if n is a valid dimension: 0 <= n <= 2^30.
(def- v5s-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Product of two element counts, or -1 if either one is negative or the product is above 2^60.
(def- v5s-mul ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return -1))
  (if (or (= a 0) (= b 0)) (return 0))
  (if (> a (/ 1152921504606846976 b)) (return -1))
  (return (* a b)))

;; Returns 1 if eps is usable: finite, strictly positive and at most 1e300, else 0. The NaN/Inf screen uses
;; integer bits only (exponent 0x7FF means NaN or Inf), so a signaling NaN never reaches an FP compare and
;; never raises FE_INVALID, even with traps armed. Only finite eps reaches the FP range checks.
(def- v5s-eps-ok ((eps f64)) -> i64
  (if (= (bit-and (f64->bits eps) 9218868437227405312) 9218868437227405312) (return 0))
  (if (= (f64-gt eps 0.0) 0) (return 0))
  (if (= (f64-le eps 1e300) 0) (return 0))
  (return 1))

;; Views an f32 buffer as 32-bit words, so that scalar moves cannot change NaN bits.
(def- v5s-words ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; Returns 1 if dst (dn elements) is apart from a source of sn elements. A source at address 0 is absent.
(def- v5s-apart ((d i64) (dn i64) (s i64) (sn i64)) -> i64
  (if (= s 0) (return 1))
  (return (- 1 (call-leaf v512_ssm_check_overlap d (* dn 4) s (* sn 4)))))

;; Returns 1 if n elements at d may be written while n elements at s are read: the same range or disjoint ones.
(def- v5s-inplace ((d i64) (s i64) (n i64)) -> i64
  (if (= d s) (return (if (or (= n 0) (u>= (+ d (- (* n 4) 1)) d)) 1 0)))
  (return (call-leaf v5s-apart d n s n)))

;; ---- Scalar helpers ----

;; Scalar f64 depthwise causal convolution, each result rounded once; use-silu 1 applies SiLU before rounding.
(def- v5s-conv-scalar ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32))
                        (bias (ptr f32))) -> i64
  (let ((ti i64 0))
    (while (< ti tt)
      (let ((d i64 0))
        (while (< d dd)
          (let ((acc f64 0.0) (j i64 0))
            (if (!= (ptr-addr bias) 0) (set! acc (f32->f64 (ptr-load-f32 bias d))))
            (while (< j kk)
              (if (>= (- ti j) 0)
                (set! acc (f64+ acc (f64* (f32->f64 (ptr-load-f32 w (+ (* j dd) d)))
                                           (f32->f64 (ptr-load-f32 x (+ (* (- ti j) dd) d)))))))
              (set! j (+ j 1)))
            (if (= use-silu 1) (set! acc (call-leaf v5s-silu-scalar acc)))
            (ptr-put-f32! dst (+ (* ti dd) d) (f64->f32 acc)))
          (set! d (+ d 1))))
      (set! ti (+ ti 1))))
  (return 0))

;; 16-lane depthwise causal Conv1D inlined. One vector of output per t and channel block; each tap adds one weight vector
;; times one shifted input vector. Tail lanes are masked, so stale lanes can never multiply 0 by an infinity.
(def- v5s-conv-512 ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (bias (ptr f32))) -> i64 (attrs avx512)
  (let ((hb i64 (ptr-addr bias)) (ti i64 0))
    (while (< ti tt)
      (let ((i i64 0))
        (while (<= (+ i 16) dd)
          (let ((acc f32x16 (v512-setzero-f32)) (j i64 0))
            (if (!= hb 0) (set! acc (v512-loadu-f32 bias i)))
            (while (< j kk)
              (if (>= (- ti j) 0)
                (set! acc (v512-fmadd-f32 (v512-loadu-f32 w (+ (* j dd) i)) (v512-loadu-f32 x (+ (* (- ti j) dd) i)) acc)))
              (set! j (+ j 1)))
            (if (= use-silu 1)
              (let* ((zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0)) (lo f32x16 (v512-set1-f32 -108.0))
                     (sign i32x16 (v512-set1-i32 -2147483648)) (inv f32x16 (v512-set1-f32 1.44269504))
                     (magic f32x16 (v512-set1-f32 12582912.0)) (biasv f32x16 (v512-set1-f32 447.0))
                     (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
                     (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
                     (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
                     (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
                     (c2 f32x16 (v512-set1-f32 0.4999999403953552))
                     (z f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 acc) sign))))
                     (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z inv magic) magic))
                     (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi z)))
                     (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf biasv))))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
                       (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
                       (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
                       (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
                       (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero acc)) e))
                       (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero acc))))
                  (set! acc (v512-div-f32 num (v512-fmadd-f32 e down one))))))
            (v512-storeu-f32! dst (+ (* ti dd) i) acc))
          (set! i (+ i 16)))
        (if (< i dd)
          (let* ((k i64 (- (shl 1 (- dd i)) 1)) (acc f32x16 (v512-setzero-f32)) (j i64 0))
            (if (!= hb 0) (set! acc (v512-maskz-loadu-f32 k bias i)))
            (while (< j kk)
              (if (>= (- ti j) 0)
                (set! acc (v512-fmadd-f32 (v512-maskz-loadu-f32 k w (+ (* j dd) i)) (v512-maskz-loadu-f32 k x (+ (* (- ti j) dd) i)) acc)))
              (set! j (+ j 1)))
            (if (= use-silu 1)
              (let* ((zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0)) (lo f32x16 (v512-set1-f32 -108.0))
                     (sign i32x16 (v512-set1-i32 -2147483648)) (inv f32x16 (v512-set1-f32 1.44269504))
                     (magic f32x16 (v512-set1-f32 12582912.0)) (biasv f32x16 (v512-set1-f32 447.0))
                     (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
                     (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
                     (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
                     (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
                     (c2 f32x16 (v512-set1-f32 0.4999999403953552))
                     (z f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 acc) sign))))
                     (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z inv magic) magic))
                     (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi z)))
                     (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf biasv))))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (set! s (v512-add-i32 s s))
                (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
                       (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
                       (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
                       (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
                       (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero acc)) e))
                       (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero acc))))
                  (set! acc (v512-div-f32 num (v512-fmadd-f32 e down one))))))
            (v512-mask-storeu-f32! k dst (+ (* ti dd) i) (v512-maskz-mov-f32 k acc))))
        (set! ti (+ ti 1))))
  (return 0)))

;; v512_causal_conv1d_f32 runs the depthwise causal Conv1D; use-silu 1 passes the result
;; through SiLU, use-silu 0 returns the linear convolution. dst must be apart from every input; bias may be
;; NULL for zeros. D below 16 dispatches to the scalar path to avoid masked-vector costs.
(def v512_causal_conv1d_f32 ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32))
                             (w (ptr f32)) (bias (ptr f32))) -> i64
  (if (or (= (call-leaf v5s-dim-ok tt) 0)
        (= (call-leaf v5s-dim-ok dd) 0)
        (< kk 1)
        (> kk 8)
        (< use-silu 0)
        (> use-silu 1)
        (ptr-null? dst)
        (ptr-null? x)
        (ptr-null? w))
    (return -1))
  (let* ((td i64 (call-leaf v5s-mul tt dd)) (kd i64 (call-leaf v5s-mul kk dd)))
    (if (or (< td 0) (< kd 0)) (return -1))
    (if (or (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr x) td) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr w) kd) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr bias) dd) 0))
      (return -1))
    (if (= td 0) (return 0))
    (if (and (cpu-has-avx512) (>= dd 16)) (return (call-leaf v5s-conv-512 tt dd kk use-silu dst x w bias)))
    (return (call-leaf v5s-conv-scalar tt dd kk use-silu dst x w bias))))

;; ---- Gated RMSNorm ----

;; e^x for x in [-700, 700], or NaN: x = k ln2 + r with |r| <= ln2 / 2 and a degree-11 polynomial in r.
(def- v5s-exp ((x f64)) -> f64
  (let* ((m f64 (f64+ (f64* x 1.4426950408889634) 6755399441055744.0)) (k f64 (f64- m 6755399441055744.0))
         (r f64 (f64- (f64- x (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (q f64 (f64* r r)) (h f64 (f64* q q))
         (a f64 (f64+ (f64+ 1.0 r) (f64* q (f64+ 0.5 (f64* r 0.16666666666666666)))))
         (b f64 (f64+ (f64+ 0.041666666666666664 (f64* r 0.008333333333333333))
                      (f64* q (f64+ 0.001388888888888889 (f64* r 0.0001984126984126984)))))
         (c f64 (f64+ (f64+ 2.48015873015873e-5 (f64* r 2.7557319223985893e-6))
                      (f64* q (f64+ 2.755731922398589e-7 (f64* r 2.505210838544172e-8))))))
    (return (f64* (bits->f64 (shl (+ (f64->bits m) 1023) 52)) (f64+ a (f64* h (f64+ b (f64* h c))))))))

;; silu(x) = x / (1 + e^-x) in f64, stable: with a = |x| clamped to 700 and e = e^-a, positive x gives x / (1 + e)
;; and negative x gives x * e / (1 + e). NaN in stays NaN. -inf gives the least f32 subnormal, matching the vector
;; clamp at -108.
(def- v5s-silu-scalar ((x f64)) -> f64
  (if (and (= (f64-ge x -108.0) 0) (= (f64-le x -108.0) 1)) (return -1.401298464324817e-45))
  (let* ((a f64 (f64-min 700.0 (f64-abs x))) (e f64 (call-leaf v5s-exp (f64-neg a))) (den f64 (f64+ 1.0 e)))
    (if (= (f64-ge x 0.0) 1) (return (f64/ x den)))
    (return (f64/ (f64* x e) den))))

;; ---- SSM ----

;; Corrects an f64 sum s = p + c that could double-round on the way to f32, and returns the sum to convert. A
;; TwoSum gives the exact residual, since p is an exact f32 product and c came from f32. The correction rounds to
;; odd: an inexact sum with an even last f64 bit moves one f64 step toward the true sum, which leaves the later
;; round-to-nearest f32 conversion on the right side of every midpoint. That covers the overflow midpoint too.
;; The caller only sends nonzero sums here, so s itself is never zero.
(def- v5s-fma-fix ((p f64) (c64 f64) (s f64)) -> f64
  (let* ((bb f64 (f64- s p)) (err f64 (f64+ (f64- p (f64- s bb)) (f64- c64 bb)))
         (sbits i64 (f64->bits s)) (mag i64 (bit-and sbits 9223372036854775807)))
    (if (or (= (f64-eq err 0.0) 1) (= (bit-and mag 1) 1)) (return s))
    (return (bits->f64 (bit-or (bit-and sbits 0x8000000000000000)
                               (+ mag (if (= (f64-gt s 0.0) (f64-gt err 0.0)) 1 -1)))))))

;; Returns 1 when two f32 factors are an infinity and a zero, in either order. The check reads raw bits only, so
;; it can't trap. The scalar fused step only calls it when the addend is a quiet NaN, which is the one case where
;; a separate f64 product would raise FE_INVALID and replace that NaN, while a hardware fused step would do
;; neither. Every other product, including one holding a signaling NaN, runs as written and keeps its own flags.
(def- v5s-inf-zero ((a f32) (b f32)) -> i64
  (let ((am i64 (bit-and (f32->bits a) 2147483647)) (bm i64 (bit-and (f32->bits b) 2147483647)))
    (return (if (or (and (= am 2139095040) (= bm 0)) (and (= am 0) (= bm 2139095040))) 1 0))))

;; Seeds dst with f32(dskip * x), or with zeros when dskip is NULL. The scalar scan then carries its running
;; sum in dst across state groups.
(def- v5s-ssm-seed ((tt i64) (dd i64) (dst (ptr f32 mut)) (dskip (ptr f32)) (x (ptr f32))) -> i64
  (let ((ti i64 0))
    (while (< ti tt)
      (let ((d i64 0))
        (while (< d dd)
          (ptr-put-f32! dst (+ (* ti dd) d)
            (if (!= (ptr-addr dskip) 0) (f32* (ptr-load-f32 dskip d) (ptr-load-f32 x (+ (* ti dd) d))) 0.0))
          (set! d (+ d 1))))
      (set! ti (+ ti 1))))
  (return 0))

;; Scalar SSM with the wide path's arithmetic. dst first holds f32(dskip * x). The scan then takes n 8 at a time,
;; keeping 8 f32 state values for the current channel while dst carries the f32 running sum across those groups,
;; so any N runs in O(T * D * N) time with O(1) extra state and nothing rescans earlier t values. Grouping n changes
;; no arithmetic: each state still scans t in order, and each y still meets its n terms in increasing order. It does
;; keep the a and bx slice of a group in cache and gives the processor 8 independent state chains. The steps stay
;; in the loop rather than in a helper, because Typed Alien-S does not inline a leaf and a call per state step
;; would cost more than the arithmetic.
;; Typed Alien-S has no scalar f32 FMA, so each step is an exact one. A product of two f32 values needs at most 48
;; significand bits and is exact in f64. Its f64 sum can only double-round when that sum sits on an f32 midpoint.
;; A normal midpoint has 2^28 in its low 29 bits, while a subnormal one is nonzero, below 2^-126 and clear there;
;; the test also catches some harmless sums with those patterns. Those sums go through v5s-fma-fix, and the common
;; case stays a product, an add and one f32 rounding. Each step also reads the addend bits first. A quiet NaN
;; addend is rare enough that the branch stays predictable, and it's the only case that pays for v5s-inf-zero.
(def- v5s-ssm-scalar ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                       (dskip (ptr f32)) (x (ptr f32))) -> i64
  (call-leaf v5s-ssm-seed tt dd dst dskip x)
  (let ((nb i64 0) (stride i64 (* nn dd)))
    (while (< nb nn)
      (let ((d i64 0))
        (while (< d dd)
          (let ((h0 f32 0.0) (h1 f32 0.0) (h2 f32 0.0) (h3 f32 0.0)
                (h4 f32 0.0) (h5 f32 0.0) (h6 f32 0.0) (h7 f32 0.0)
                (j i64 (+ (* nb dd) d)) (co i64 d) (ci i64 nb) (ti i64 0))
            (while (< ti tt)
              (let ((y f32 (ptr-load-f32 dst co)))
                (let* ((av f32 (ptr-load-f32 a j)) (bv f32 (ptr-load-f32 bx j))
                       (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                       (= (call-leaf v5s-inf-zero av h0) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h0))))
                       (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                       (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                       (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                   (call-leaf v5s-fma-fix hp hc hs0) hs0))
                       (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c ci))
                       (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                       (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                       (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                       (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                       (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                   (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                  (set! h0 hn) (set! y (f64->f32 ys)))
                (if (< (+ nb 1) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j dd))) (bv f32 (ptr-load-f32 bx (+ j dd)))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h1) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h1))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 1)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h1 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 2) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 2 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 2 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h2) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h2))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 2)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h2 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 3) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 3 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 3 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h3) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h3))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 3)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h3 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 4) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 4 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 4 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h4) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h4))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 4)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h4 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 5) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 5 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 5 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h5) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h5))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 5)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h5 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 6) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 6 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 6 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h6) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h6))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 6)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h6 hn) (set! y (f64->f32 ys))))
                (if (< (+ nb 7) nn)
                  (let* ((av f32 (ptr-load-f32 a (+ j (* 7 dd)))) (bv f32 (ptr-load-f32 bx (+ j (* 7 dd))))
                         (hp f64 (if (and (>= (bit-and (f32->bits bv) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero av h7) 1)) 0.0 (f64* (f32->f64 av) (f32->f64 h7))))
                         (hc f64 (f32->f64 bv)) (hs0 f64 (f64+ hp hc))
                         (hmag i64 (bit-and (f64->bits hs0) 9223372036854775807)) (hlow i64 (bit-and hmag 536870911))
                         (hs f64 (if (or (= hlow 268435456) (and (< hmag 4039728865751334912) (!= hmag 0) (= hlow 0)))
                                     (call-leaf v5s-fma-fix hp hc hs0) hs0))
                         (hn f32 (f64->f32 hs)) (cv f32 (ptr-load-f32 c (+ ci 7)))
                         (yp f64 (if (and (>= (bit-and (f32->bits y) 2147483647) 2143289344)
                                         (= (call-leaf v5s-inf-zero cv hn) 1)) 0.0 (f64* (f32->f64 cv) (f32->f64 hn))))
                         (yc f64 (f32->f64 y)) (ys0 f64 (f64+ yp yc))
                         (ymag i64 (bit-and (f64->bits ys0) 9223372036854775807)) (ylow i64 (bit-and ymag 536870911))
                         (ys f64 (if (or (= ylow 268435456) (and (< ymag 4039728865751334912) (!= ymag 0) (= ylow 0)))
                                     (call-leaf v5s-fma-fix yp yc ys0) ys0)))
                    (set! h7 hn) (set! y (f64->f32 ys))))
                (ptr-put-f32! dst co y))
              (set! j (+ j stride))
              (set! co (+ co dd))
              (set! ci (+ ci nn))
              (set! ti (+ ti 1))))
          (set! d (+ d 1))))
      (set! nb (+ nb 8))))
  (return 0))

;; 16-lane SSM. Per n and per 16-channel block, h starts at zero and one vector of state scans t. y is read and
;; written per (t, n) block, and the product c * h passes a tail mask so a tail lane can never turn 0 into 0 * inf.
;; D below 16 skips the full blocks and runs one masked block, which is the same code a D = 17 tail takes.
(def- v5s-ssm-512 ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                    (dskip (ptr f32)) (x (ptr f32))) -> i64 (attrs avx512)
  (let-mv ((cw (ptr u32)) (cw1 i64)) (call-leaf v5s-words c)
  (let ((hw i64 (ptr-addr dskip)) (ti i64 0))
    (while (< ti tt)
      (let ((i i64 0))
        (while (<= (+ i 16) dd)
          (if (= hw 0)
            (v512-storeu-f32! dst (+ (* ti dd) i) (v512-setzero-f32))
            (v512-storeu-f32! dst (+ (* ti dd) i)
              (v512-mul-f32 (v512-loadu-f32 dskip i) (v512-loadu-f32 x (+ (* ti dd) i)))))
          (set! i (+ i 16)))
        (if (< i dd)
          (let ((k i64 (- (shl 1 (- dd i)) 1)))
            (if (= hw 0)
              (v512-mask-storeu-f32! k dst (+ (* ti dd) i) (v512-setzero-f32))
              (v512-mask-storeu-f32! k dst (+ (* ti dd) i)
                (v512-maskz-mov-f32 k (v512-mul-f32 (v512-maskz-loadu-f32 k dskip i)
                                          (v512-maskz-loadu-f32 k x (+ (* ti dd) i))))))))
        (set! ti (+ ti 1)))))
  (let ((n i64 0))
    (while (< n nn)
      (let ((i i64 0))
        (while (<= (+ i 16) dd)
          (let ((h f32x16 (v512-setzero-f32)) (ti i64 0))
            (while (< ti tt)
              (let* ((j i64 (+ (* (+ (* ti nn) n) dd) i))
                     (av f32x16 (v512-loadu-f32 a j)) (bv f32x16 (v512-loadu-f32 bx j))
                     (cv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 cw (+ (* ti nn) n)))))
                     (co i64 (+ (* ti dd) i)) (y f32x16 (v512-loadu-f32 dst co)))
                (set! h (v512-fmadd-f32 av h bv))
                (v512-storeu-f32! dst co (v512-fmadd-f32 cv h y)))
              (set! ti (+ ti 1))))
          (set! i (+ i 16)))
        (if (< i dd)
          (let* ((k i64 (- (shl 1 (- dd i)) 1)) (h f32x16 (v512-setzero-f32)) (ti i64 0))
            (while (< ti tt)
              (let* ((j i64 (+ (* (+ (* ti nn) n) dd) i))
                     (av f32x16 (v512-maskz-loadu-f32 k a j)) (bv f32x16 (v512-maskz-loadu-f32 k bx j))
                     (cv f32x16 (v512-maskz-mov-f32 k (v512-cast-i512->f32 (v512-set1-i32 (load-u32 cw (+ (* ti nn) n))))))
                     (co i64 (+ (* ti dd) i)) (y f32x16 (v512-maskz-loadu-f32 k dst co))
                     (h2 f32x16 (v512-fmadd-f32 av h bv)))
                (set! h h2)
                (v512-mask-storeu-f32! k dst co (v512-maskz-mov-f32 k (v512-fmadd-f32 cv h2 y))))
              (set! ti (+ ti 1))))
          (set! i dd))
        (set! n (+ n 1))))
  (return 0))))

;; Selective state-space scan: h[d,n] = a[t,d,n] * h[d,n] + bx[t,d,n] over t, starting from 0, and y[t,d] =
;; sum_n c[t,n] * h[d,n] + dskip[d] * x[t,d]. dst must be apart from every input.
(def v512_ssm_scan_f32 ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                        (dskip (ptr f32)) (x (ptr f32))) -> i64
  (if (or (= (call-leaf v5s-dim-ok tt) 0) (= (call-leaf v5s-dim-ok dd) 0) (= (call-leaf v5s-dim-ok nn) 0)
          (ptr-null? dst) (ptr-null? a) (ptr-null? bx) (ptr-null? c) (ptr-null? x))
    (return -1))
  (let* ((td i64 (call-leaf v5s-mul tt dd)) (tn i64 (call-leaf v5s-mul tt nn)) (tdn i64 (call-leaf v5s-mul td nn)))
    (if (or (< td 0) (< tn 0) (< tdn 0)) (return -1))
    (if (or (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr a) tdn) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr bx) tdn) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr c) tn) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr dskip) dd) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) td (ptr-addr x) td) 0))
      (return -1))
    (if (= td 0) (return 0))
    (if (cpu-has-avx512) (return (call-leaf v5s-ssm-512 tt dd nn dst a bx c dskip x)))
    (return (call-leaf v5s-ssm-scalar tt dd nn dst a bx c dskip x))))

;; Returns 1 when the weights may take the wide row: w is NULL, or every nonzero weight has a magnitude in
;; [2^-20, 2^20]. The scan reads raw words once per call, so a signaling NaN weight cannot trap here and a NaN,
;; an infinity, a subnormal or merely a huge weight all send the rows to f64. With a wide scale in [1e-12, 1e18],
;; those bounds keep every nonzero scale * w product a normal f32.
(def- v5s-rms-w-safe ((w (ptr f32)) (dd i64)) -> i64
  (if (= (ptr-addr w) 0) (return 1))
  (let-mv ((ww (ptr u32)) (ww1 i64)) (call-leaf v5s-words w)
    (let ((i i64 0) (safe i64 1))
      (while (< i dd)
        (let ((b i64 (bit-and (load-u32 ww i) 2147483647)))
          (if (and (!= b 0) (or (< b 897581056) (> b 1233125376))) (set! safe 0)))
        (set! i (+ i 1)))
      (return safe))))

;; One row in scalar f64. x * silu(z) * scale * w stays in f64 through the weight, so only the finished lane rounds.
(def- v5s-rms-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32)) (o i64) (dd i64) (eps f64)) -> i64
  (let ((s f64 0.0) (i i64 0) (fn f64 (i64->f64 dd)))
    (while (< i dd)
      (let ((v f64 (f64* (f32->f64 (ptr-load-f32 x (+ o i)))
                         (call-leaf v5s-silu-scalar (f32->f64 (ptr-load-f32 z (+ o i)))))))
        (set! s (f64+ s (f64* v v))))
      (set! i (+ i 1)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ s fn) eps)))))
      (set! i 0)
      (while (< i dd)
        (let ((v f64 (f64* (f64* (f32->f64 (ptr-load-f32 x (+ o i)))
                                (call-leaf v5s-silu-scalar (f32->f64 (ptr-load-f32 z (+ o i))))) r)))
          (if (!= (ptr-addr w) 0) (set! v (f64* v (f32->f64 (ptr-load-f32 w i)))))
          (ptr-put-f32! dst (+ o i) (f64->f32 v)))
        (set! i (+ i 1))))
    (return 0)))

;; Whole-row sum of (x * silu(z))^2 in 16 lanes, one vector per block, in f64 across blocks. Returns -1 when the
;; caller should take the scalar f64 row. Each block first reduces only the exponent bits of x and z, a form with
;; no NaN in it, and sends an x exponent of at least 187 or a z exponent of 255 to f64. A NaN lane therefore
;; cannot hide a large finite neighbour from the ordinary max checks that follow, and a huge x never reaches an
;; f32 multiply. The remaining checks cover a possible |v| above 1e18 and min z below -80. Once a block forms
;; silu(z) and v, one bit check covers the small end too: a nonzero lane whose silu or v isn't a normal f32 sends
;; the whole row to f64, so no lane rounds onto the subnormal grid before the scale and weight can act. Blocks
;; only OR their bad-lane sign bits into one vector, and the row reduces that vector once at the end, so the
;; screen adds no reduction to the block loop. The final check turns each lane into +1 when it's fine and -1 when
;; it isn't, because a sign bit alone would let two bad lanes cancel in a wrapping integer sum. Masked tail
;; lanes hold x = z = 0 and always count as fine.
(def- v5s-rms-pass1 ((x (ptr f32)) (z (ptr f32)) (o i64) (dd i64)) -> f64 (attrs avx512)
  (let ((total f64 0.0) (i i64 0) (bad i32x16 (v512-setzero-i512)))
    (while (<= (+ i 16) dd)
      (let* ((zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0)) (lo f32x16 (v512-set1-f32 -108.0))
             (sign i32x16 (v512-set1-i32 -2147483648)) (inv f32x16 (v512-set1-f32 1.44269504))
             (magic f32x16 (v512-set1-f32 12582912.0)) (bias f32x16 (v512-set1-f32 447.0))
             (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
             (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
             (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
             (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
             (c2 f32x16 (v512-set1-f32 0.4999999403953552))
             (xv f32x16 (v512-loadu-f32 x (+ o i))) (zv f32x16 (v512-loadu-f32 z (+ o i)))
             (xe i64 (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 xv) (v512-set1-i32 2139095040))))))
             (ze i64 (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 zv) (v512-set1-i32 2139095040)))))))
        (if (or (>= xe 1568669696) (>= ze 2139095040)) (return -1.0))
        (let* ((mxb f32 (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 xv) (v512-set1-i32 2147483647)))))
             (px f32 (v512-reduce-max-f32 zv))
             (nx f32 (v512-reduce-max-f32 (v512-sub-f32 (v512-setzero-f32) zv)))
             (zz f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 zv) sign))))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 zz inv magic) magic))
             (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi zz)))
             (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias))))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (if (= (f64-gt (f32->f64 mxb) 1e18) 1) (return -1.0))
        (if (= (f64-gt (f32->f64 nx) 80.0) 1) (return -1.0))
        (if (= (f64-gt (f64* (f32->f64 mxb) (f64-max 1.0 (f32->f64 px))) 1e18) 1) (return -1.0))
        (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero zv)) e))
               (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero zv)))
               (sl f32x16 (v512-div-f32 num (v512-fmadd-f32 e down one)))
               (v f32x16 (v512-mul-f32 xv sl))
               (am i32x16 (v512-set1-i32 2147483647))
               (zm i32x16 (v512-and-i512 (v512-cast-f32->i512 zv) am))
               (xm i32x16 (v512-and-i512 (v512-cast-f32->i512 xv) am))
               (zn i32x16 (v512-or-i512 zm (v512-sub-i32 (v512-setzero-i512) zm)))
               (xn i32x16 (v512-or-i512 xm (v512-sub-i32 (v512-setzero-i512) xm)))
               (th i32x16 (v512-set1-i32 8388608))
               (bd i32x16 (v512-and-i512 sign (v512-or-i512
                            (v512-and-i512 zn (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 sl) am) th))
                            (v512-and-i512 (v512-and-i512 zn xn)
                              (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 v) am) th))))))
          (set! bad (v512-or-i512 bad bd))
          (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 (v512-fmadd-f32 v v (v512-setzero-f32)))))))
        (set! i (+ i 16)))))
    (if (< i dd)
      (let* ((k i64 (- (shl 1 (- dd i)) 1)) (zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0))
             (lo f32x16 (v512-set1-f32 -108.0)) (sign i32x16 (v512-set1-i32 -2147483648))
             (inv f32x16 (v512-set1-f32 1.44269504)) (magic f32x16 (v512-set1-f32 12582912.0))
             (bias f32x16 (v512-set1-f32 447.0)) (hi f32x16 (v512-set1-f32 -0.693359375))
             (lw f32x16 (v512-set1-f32 0.000212194440)) (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
             (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
             (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
             (c2 f32x16 (v512-set1-f32 0.4999999403953552))
             (xv f32x16 (v512-maskz-loadu-f32 k x (+ o i))) (zv f32x16 (v512-maskz-loadu-f32 k z (+ o i)))
             (xe i64 (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 xv) (v512-set1-i32 2139095040))))))
             (ze i64 (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 zv) (v512-set1-i32 2139095040)))))))
        (if (or (>= xe 1568669696) (>= ze 2139095040)) (return -1.0))
        (let* ((mxb f32 (v512-reduce-max-f32 (v512-cast-i512->f32
                   (v512-and-i512 (v512-cast-f32->i512 xv) (v512-set1-i32 2147483647)))))
             (px f32 (v512-reduce-max-f32 zv))
             (nx f32 (v512-reduce-max-f32 (v512-sub-f32 (v512-setzero-f32) zv)))
             (zz f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 zv) sign))))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 zz inv magic) magic))
             (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi zz)))
             (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias))))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (if (= (f64-gt (f32->f64 mxb) 1e18) 1) (return -1.0))
        (if (= (f64-gt (f32->f64 nx) 80.0) 1) (return -1.0))
        (if (= (f64-gt (f64* (f32->f64 mxb) (f64-max 1.0 (f32->f64 px))) 1e18) 1) (return -1.0))
        (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero zv)) e))
               (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero zv)))
               (sl f32x16 (v512-div-f32 num (v512-fmadd-f32 e down one)))
               (v f32x16 (v512-maskz-mov-f32 k (v512-mul-f32 xv sl)))
               (am i32x16 (v512-set1-i32 2147483647))
               (zm i32x16 (v512-and-i512 (v512-cast-f32->i512 zv) am))
               (xm i32x16 (v512-and-i512 (v512-cast-f32->i512 xv) am))
               (zn i32x16 (v512-or-i512 zm (v512-sub-i32 (v512-setzero-i512) zm)))
               (xn i32x16 (v512-or-i512 xm (v512-sub-i32 (v512-setzero-i512) xm)))
               (th i32x16 (v512-set1-i32 8388608))
               (bd i32x16 (v512-and-i512 sign (v512-or-i512
                            (v512-and-i512 zn (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 sl) am) th))
                            (v512-and-i512 (v512-and-i512 zn xn)
                              (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 v) am) th))))))
          (set! bad (v512-or-i512 bad bd))
          (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 (v512-fmadd-f32 v v zero)))))))))
    (if (= (f64-lt (f32->f64 (v512-reduce-add-f32
            (v512-cast-i512->f32 (v512-or-i512 bad (v512-set1-i32 1065353216))))) 16.0) 1) (return -1.0))
    (return total)))

;; Stores (x * silu(z)) * (r * w) for one row, so the scaled value never rounds before the weight acts. The caller
;; only sends this pass rows whose nonzero r * w products are normal and whose silu and v values are normal or
;; exact zeros. A NULL w counts as ones, and tail lanes pass a mask before store.
(def- v5s-rms-pass2 ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32)) (o i64) (dd i64) (rw f32)) -> i64 (attrs avx512)
  (let ((i i64 0) (hw i64 (ptr-addr w)))
    (while (<= (+ i 16) dd)
      (let* ((zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0)) (lo f32x16 (v512-set1-f32 -108.0))
             (sign i32x16 (v512-set1-i32 -2147483648)) (inv f32x16 (v512-set1-f32 1.44269504))
             (magic f32x16 (v512-set1-f32 12582912.0)) (bias f32x16 (v512-set1-f32 447.0))
             (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
             (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
             (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
             (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
             (c2 f32x16 (v512-set1-f32 0.4999999403953552))
             (rv f32x16 (v512-set1-f32 rw)) (wv f32x16 (v512-set1-f32 1.0))
             (xv f32x16 (v512-loadu-f32 x (+ o i))) (zv f32x16 (v512-loadu-f32 z (+ o i)))
             (zz f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 zv) sign))))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 zz inv magic) magic))
             (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi zz)))
             (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias))))
        (if (!= hw 0) (set! wv (v512-loadu-f32 w i)))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero zv)) e))
               (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero zv)))
               (sl f32x16 (v512-div-f32 num (v512-fmadd-f32 e down one)))
               (v f32x16 (v512-mul-f32 xv sl)))
          (v512-storeu-f32! dst (+ o i) (v512-mul-f32 v (v512-mul-f32 rv wv))))
        (set! i (+ i 16))))
    (if (< i dd)
      (let* ((k i64 (- (shl 1 (- dd i)) 1)) (zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0))
             (lo f32x16 (v512-set1-f32 -108.0)) (sign i32x16 (v512-set1-i32 -2147483648))
             (inv f32x16 (v512-set1-f32 1.44269504)) (magic f32x16 (v512-set1-f32 12582912.0))
             (bias f32x16 (v512-set1-f32 447.0)) (hi f32x16 (v512-set1-f32 -0.693359375))
             (lw f32x16 (v512-set1-f32 0.000212194440)) (down f32x16 (v512-set1-f32 -5.421010862427522e-20))
             (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
             (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
             (c2 f32x16 (v512-set1-f32 0.4999999403953552))
             (rv f32x16 (v512-set1-f32 rw)) (wv f32x16 (v512-set1-f32 1.0))
             (xv f32x16 (v512-maskz-loadu-f32 k x (+ o i))) (zv f32x16 (v512-maskz-loadu-f32 k z (+ o i)))
             (zz f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 zv) sign))))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 zz inv magic) magic))
             (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi zz)))
             (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias))))
        (if (!= hw 0) (set! wv (v512-maskz-loadu-f32 k w i)))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (set! s (v512-add-i32 s s))
        (let* ((p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (neg f32x16 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero zv)) e))
               (num f32x16 (v512-fmadd-f32 neg down (v512-max-f32 zero zv)))
               (sl f32x16 (v512-div-f32 num (v512-fmadd-f32 e down one)))
               (v f32x16 (v512-mul-f32 xv sl)))
          (v512-mask-storeu-f32! k dst (+ o i) (v512-maskz-mov-f32 k (v512-mul-f32 v (v512-mul-f32 rv wv)))))))
    (return 0)))

;; Gated RMSNorm over `rows` contiguous rows of D elements: v = x * silu(z), y = v / sqrt(mean(v^2) + eps) * w.
;; dst may equal x exactly; z and w must not overlap dst. A row holding a quiet NaN becomes all NaN. A row with
;; an +-inf v becomes 0 in the finite lanes and NaN only in the inf lanes. z = -inf stays finite (least subnormal).
(def v512_gated_rmsnorm_f32 ((rows i64) (dd i64) (dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32))
                             (eps f64)) -> i64
  (if (or (= (call-leaf v5s-dim-ok rows) 0) (= (call-leaf v5s-dim-ok dd) 0) (ptr-null? dst)
          (ptr-null? x) (ptr-null? z) (= (call-leaf v5s-eps-ok eps) 0))
    (return -1))
  (let* ((total i64 (call-leaf v5s-mul rows dd)) (row i64 0))
    (if (< total 0) (return -1))
    (if (or (= (call-leaf v5s-inplace (ptr-addr dst) (ptr-addr x) total) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) total (ptr-addr z) total) 0)
            (= (call-leaf v5s-apart (ptr-addr dst) total (ptr-addr w) dd) 0))
      (return -1))
    (if (= total 0) (return 0))
    (let ((fn f64 (i64->f64 dd))
          (wsafe i64 (if (and (cpu-has-avx512) (>= dd 16)) (call-leaf v5s-rms-w-safe w dd) 0)))
      (while (< row rows)
        (let ((o i64 (* row dd)) (done i64 0))
          (if (and (cpu-has-avx512) (>= dd 16) (= wsafe 1))
            (let* ((sq f64 (call-leaf v5s-rms-pass1 x z o dd)))
              (if (= (f64-ge sq 0.0) 1)
                (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sq fn) eps)))))
                  (if (and (= (f64-ge r 1e-12) 1) (= (f64-le r 1e18) 1))
                    (progn
                      (call-leaf v5s-rms-pass2 dst x z w o dd (f64->f32 r))
                      (set! done 1)))))))
          (if (= done 0) (call-leaf v5s-rms-scalar dst x z w o dd eps)))
        (set! row (+ row 1))))
    (return 0)))
