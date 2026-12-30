;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_ssm.als -- 8-lane AVX2 + FMA3 selective state-space scan, depthwise causal
;;; Conv1D and gated RMSNorm.
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no heap, no libc, no imports. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_ssm.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v256_ssm.o
;;;
;;; Dispatch: call v256_ssm_init(off) once before any kernel. A nonzero off keeps every kernel scalar; hosts pass 1
;;; when ALIEN_NO_AVX2 is set and not empty. D >= 8 takes the 8-lane path when v256_ssm_has_avx2 is 1. D < 8 is
;;; always scalar f64, so a channel's rounding can change between D = 7 and D = 8, and only there: for D >= 8 the
;;; last D mod 8 channels run the same fused steps in a vector that ends at the last channel, so an SSM or Conv
;;; channel has the same bits at every D >= 8.
;;;
;;; Contract:
;;;   - Every compute kernel returns 0 on success and -1, before any write, on invalid arguments. All arguments are
;;;     checked even for empty work, which then touches no memory.
;;;   - Dimensions lie in [0, 2^30], element counts are at most 2^60, K is in [1, 8] and use-silu is 0 or 1.
;;;   - dst, a, bx, c, x, z and the Conv w must not be NULL. dskip, bias and the RMSNorm w may be NULL.
;;;   - No range may wrap past 2^64. dst must not overlap an input, except that RMSNorm takes dst == x exactly.
;;;   - eps must be positive, finite and at most 1e300. Integer compares decide, so a signaling NaN never traps.
;;;
;;; Layouts (row-major, channel d innermost):
;;;   - SSM: a[t,n,d] and bx[t,n,d], c[t,n], dskip[d] (NULL: zeros), x[t,d], dst[t,d]. h starts at 0;
;;;     h[n,d] = a * h[n,d] + bx; dst[t,d] = dskip[d] * x[t,d] + sum_n c[t,n] * h[n,d].
;;;   - Conv: x[t,d], w[j,d] with K taps, bias[d] (NULL: zeros), dst[t,d] = bias[d] + sum_j w[j,d] * x[t-j,d] with
;;;     x = 0 before t = 0, then SiLU if use-silu is 1.
;;;   - RMSNorm: x, z and dst hold rows * D elements. v = x * silu(z); dst = v / sqrt(mean(v^2) + eps) * w[d]
;;;     (NULL w: ones). Accuracy is within 1.5e-6 relative on finite normal outputs (proven AVX2 budget: vector SiLU
;;;     <= 2.85e-7 + v mul 0.5u + TwoSum/f64 mean-square + rms/r <= 4.95e-7 + two final muls 1.0u < 9.6e-7 for all
;;;     D <= 2^30; scalar v2s-silu polynomial is <1e-11 relative for z >= -700); inputs whose exact result lies within
;;;     1.5e-6 relative of the f32 overflow cutoff (2^128 - 2^103) or subnormal cutoff (2^-150) may round across
;;;     +/-FLT_MAX/+/-Inf or +/-0/+/-2^-149. Any weight with |w[d]| outside {0} U [2^-104, 2^100] routes the call to
;;;     scalar f64 (~11-12x slower on wide rows with D >= 8); the weight screen adds ~5% on 1x8192 and <0.2% on 64x1024.
;;;
;;; Memory order: the SSM scans walk t outside and channels inside, in tiles of up to 64 (scalar) or 128 (vector)
;;; channels and two states, so they read whole cache lines at any D, powers of two included. A tile keeps its states in
;;; 1 KB of stack. No kernel needs more than 2 KB of stack.
;;;
;;; Numerics:
;;;   - Vector SSM and Conv round to f32 once per fused step, so a partial sum above the f32 range becomes infinite.
;;;     Scalar SSM and Conv add in f64 and round once per result, except that SSM also rounds dst to f32 after every
;;;     second state. Both paths scan each group of states once, so time is linear in T for every N.
;;;   - silu(x) = x / (1 + e^-x). silu(-inf) is -0.0, the limit from below, silu(-0.0) is -0.0, silu(+inf) is +inf and
;;;     NaN stays NaN.
;;;   - RMSNorm screens w once (nonzero |w| in [2^-104, 2^100], finite) and screens vector rows by integer bits before
;;;     any arithmetic. A row takes f32 arithmetic only if w fits, x and z are finite, max |x| * max(1, max z) <= 1e18,
;;;     eps is in [1e-36, 1e24], and a bound from the least nonzero |x| and |z| and the lowest z shows that silu(z),
;;;     x * silu(z) and that over the root of the mean are zero or normal f32 values; with |w| <= 2^100 and |v*r| <= sqrt(D),
;;;     the final product stays finite without overflow. Every other row is scalar f64.
;;;   - A NaN in v makes the whole row NaN. An infinite v gives NaN in its lane and 0 elsewhere.
;;;   - The last vector of a row overlaps the one before it. Its shared lanes load as zeros, or in Conv repeat the
;;;     same steps, so invalid, overflow and divide-by-zero flags come only from the data. The rounding mode must be to
;;;     nearest, with FTZ and DAZ off.

;; ---- Dispatch and argument checks ----

;; Sets this object's dispatch word from the CPU, or clears the vector path when off is nonzero. Returns 0.
(def v256_ssm_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Returns 1 when kernels with D >= 8 take the 8-lane path, else 0.
(def v256_ssm_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if a non-empty byte range runs past the last address.
(def- v2s-wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, 0 if not, and -1 if either range wraps.
(def v256_ssm_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf v2s-wraps a an) 0) (!= (call-leaf v2s-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Returns 1 if n is in [0, 2^30].
(def- v2s-dim-ok ((n i64)) -> i64
  (return (if (u<= n 1073741824) 1 0)))

;; Product of two non-negative counts, or -1 if either is negative or the product is above 2^60.
(def- v2s-mul ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return -1))
  (if (or (= a 0) (= b 0)) (return 0))
  (if (> a (/ 1152921504606846976 b)) (return -1))
  (return (* a b)))

;; Returns 1 if eps is in (0, 1e300]. Positive doubles order like their bits; NaN, infinity and negatives do not fit.
(def- v2s-eps-ok ((eps f64)) -> i64
  (let ((b i64 (f64->bits eps)))
    (return (if (and (> b 0) (<= b 0x7e37e43c8800759c)) 1 0))))

;; Returns 1 if dn elements at d are apart from sn elements at s. An absent source (s = 0) always is.
(def- v2s-apart ((d i64) (dn i64) (s i64) (sn i64)) -> i64
  (if (= s 0) (return 1))
  (return (if (= (call-leaf v256_ssm_check_overlap d (* dn 4) s (* sn 4)) 0) 1 0)))

;; Views an f32 buffer as words, so a broadcast needs no scalar FP load.
(def- v2s-words ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; ---- SiLU ----

;; silu(x) = x / (1 + e^-x) in f64. Every finite x below -700 gives silu(-700), about -6.9e-302: like the exact value
;; it is not 0 but vanishes in f32. -inf gives -0.0. With y = -x and k = round(y / ln2), e^y = 2^k * e^r for
;; |r| <= ln2 / 2, from a polynomial of degree 9 in r (< 1e-11 relative error for z >= -700).
(def- v2s-silu ((x f64)) -> f64
  (if (= (f64-lt x -700.0) 1) (return (if (= (f64-lt x -3.5e38) 1) -0.0 -6.9e-302)))
  (let* ((y f64 (if (= (f64-gt x 700.0) 1) -700.0 (f64-neg x)))
         (m f64 (f64+ (f64* y 1.4426950408889634) 6755399441055744.0)) (k f64 (f64- m 6755399441055744.0))
         (r f64 (f64- (f64- y (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (q f64 (f64* r r)) (h f64 (f64* q q))
         (a f64 (f64+ (f64+ 1.0 r) (f64* q (f64+ 0.5 (f64* r 0.16666666666666666)))))
         (b f64 (f64+ (f64+ 0.041666666666666664 (f64* r 0.008333333333333333))
                      (f64* q (f64+ 0.001388888888888889 (f64* r 0.0001984126984126984)))))
         (c f64 (f64+ 2.48015873015873e-5 (f64* r 2.7557319223985893e-6))))
    (return (f64/ x (f64+ 1.0 (f64* (bits->f64 (shl (+ (f64->bits m) 1023) 52))
                                    (f64+ a (f64* h (f64+ b (f64* h c))))))))))

;; Eight i32 lanes, 0x41414141 and up by 0x1010101. Comparing them with 0x40404040 + n * 0x1010101 clears the first n.
(const-bytes v2s-lanes "AAAABBBBCCCCDDDDEEEEFFFFGGGGHHHH")

;; Applies SiLU to elements [i, end) of dst in place, or, when gated is 1, stores x * silu(z) there and returns the sum
;; of its squares (gated = 1), summed with f32 TwoSum and f64 chunk reduction over 128 elements at a time
;; (gated = 2 skips the sum for rows with D <= 128). Needs end >= 8. If fewer than 8 elements remain, the last
;; vector ends at end, its lanes before those load as zeros and dst keeps their bits. The 18 constants live in k,
;; because with all of them in registers the polynomial itself would go through the stack.
(def- v2s-gate-256 ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (i i64) (end i64) (gated i64)) -> f64
  (attrs avx2-fma)
  (local-buf k 576)
  (v256-storeu-i256 k 0 (v256-set1-i32 0x3f800000))           ; 1
  (v256-storeu-i256 k 32 (v256-set1-i32 0xbf800000))          ; -1
  (v256-storeu-i256 k 64 (v256-set1-i32 0x4b400000))          ; 1.5 * 2^23
  (v256-storeu-i256 k 96 (v256-set1-i32 0xbfb8aa3b))          ; -1 / ln2
  (v256-storeu-i256 k 128 (v256-set1-i32 0x3f318000))         ; 0.693359375
  (v256-storeu-i256 k 160 (v256-set1-i32 0xb95e8083))         ; ln2 - 0.693359375
  (v256-storeu-i256 k 192 (v256-set1-i32 0x3ab511e8))         ; 0.001381454
  (v256-storeu-i256 k 224 (v256-set1-i32 0xbc091d10))         ; -0.0083687454
  (v256-storeu-i256 k 256 (v256-set1-i32 0x3d2aac79))         ; 0.041668389
  (v256-storeu-i256 k 288 (v256-set1-i32 0xbe2aaa49))         ; -0.16666521
  (v256-storeu-i256 k 320 (v256-set1-i32 0x3efffffe))         ; 0.49999994
  (v256-storeu-i256 k 352 (v256-set1-i32 0x9f800000))         ; -2^-64
  (v256-storeu-i256 k 384 (v256-set1-i32 0x3ef0f0f1))         ; 8 / 17
  (v256-storeu-i256 k 416 (v256-set1-i32 0x3fb4b4b5))         ; 24 / 17
  (v256-storeu-i256 k 448 (v256-set1-i32 0x7fffffff))         ; sign mask
  (v256-storeu-i256 k 480 (v256-set1-i32 0x42dc0000))         ; 110
  (v256-storeu-i256 k 512 (v256-set1-i32 191))                ; 127 + 64
  (v256-storeu-i256 k 544 (v256-set1-i32 0xff800001))         ; -inf, plus 1
  (local-buf sp 64)
  (let ((m i32x8 (v256-set1-i32 -1)) (total f64 0.0))
    (while (< i end)
      (let ((stop i64 (if (< (- end i) 128) end (+ i 128)))
            (sum f32x8 (v256-setzero-f32)) (comp f32x8 (v256-setzero-f32)))
        (while (< i stop)
          (if (> (+ i 8) end)
            (progn
              (set! m (v256-cmpgt-i32 (v256-loadu-i256 v2s-lanes 0)
                                      (v256-set1-i32 (+ 0x40404040 (* (- (+ i 8) end) 0x1010101)))))
              (set! i (- end 8))))
          (let* ((old f32x8 (v256-loadu-f32 dst i))
                 (inp i32x8 (v256-and-i256 m (v256-cast-f32->i256 (if (!= gated 0) (v256-loadu-f32 z i) old))))
                 ;; Lanes from -0.0 down to -inf. A NaN of either sign counts as positive, so num below keeps it.
                 (neg i32x8 (v256-cmpgt-i32 (v256-loadu-i256 k 544) inp))
                 ;; |inp| clamped at 110, where silu rounds to -0.0.
                 (cl f32x8 (v256-cast-i256->f32 (v256-min-i32 (v256-and-i256 inp (v256-loadu-i256 k 448))
                                                              (v256-loadu-i256 k 480))))
                 ;; e = e^-cl * 2^64: kf = round(-cl / ln2), r = cl + kf * ln2, and a degree-6 polynomial in -r.
                 (kb f32x8 (v256-fmadd-f32 cl (v256-loadu-f32 k 96) (v256-loadu-f32 k 64)))
                 (kf f32x8 (v256-sub-f32 kb (v256-loadu-f32 k 64)))
                 (r f32x8 (v256-fmadd-f32 kf (v256-loadu-f32 k 160) (v256-fmadd-f32 kf (v256-loadu-f32 k 128) cl)))
                 (p f32x8 (v256-fmadd-f32 (v256-loadu-f32 k 192) r (v256-loadu-f32 k 224)))
                 (p f32x8 (v256-fmadd-f32 (v256-fmadd-f32 p r (v256-loadu-f32 k 256)) r (v256-loadu-f32 k 288)))
                 (p f32x8 (v256-fmadd-f32 (v256-fmadd-f32 p r (v256-loadu-f32 k 320)) r (v256-loadu-f32 k 32)))
                 (p f32x8 (v256-fmadd-f32 p r (v256-loadu-f32 k 0)))
                 (e f32x8 (v256-mul-f32 p (v256-cast-i256->f32 (v256-slli-i32
                                            (v256-add-i32 (v256-cast-f32->i256 kb) (v256-loadu-i256 k 512)) 23))))
                 ;; Numerator: inp for lanes >= 0, -cl * e^-cl for the rest.
                 (num f32x8 (v256-mul-f32 (v256-mul-f32 (v256-and-f32 cl (v256-cast-i256->f32 neg)) e)
                                          (v256-loadu-f32 k 352)))
                 (num f32x8 (v256-cast-i256->f32 (v256-blendv-i8 inp (v256-cast-f32->i256 num) neg)))
                 ;; y = 1 / (1 + e^-cl) from a linear seed, one cubic and one Newton step; nd is the negated divisor.
                 (nd f32x8 (v256-fmadd-f32 e (v256-loadu-f32 k 352) (v256-loadu-f32 k 32)))
                 (y f32x8 (v256-fmadd-f32 nd (v256-loadu-f32 k 384) (v256-loadu-f32 k 416)))
                 (u f32x8 (v256-fmadd-f32 nd y (v256-loadu-f32 k 0)))
                 (y f32x8 (v256-fmadd-f32 y (v256-fmadd-f32 u u u) y))
                 (y f32x8 (v256-fmadd-f32 y (v256-fmadd-f32 nd y (v256-loadu-f32 k 0)) y))
                 (v f32x8 (v256-mul-f32 num y)))
            (if (!= gated 0)
              (set! v (v256-mul-f32 v (v256-and-f32 (v256-cast-i256->f32 m) (v256-loadu-f32 x i)))))
            (if (= gated 1)
              (let* ((sq f32x8 (v256-mul-f32 v v))
                       (ts f32x8 (v256-add-f32 sum sq))
                       (vs f32x8 (v256-sub-f32 ts sum)))
                  (set! comp (v256-add-f32 comp (v256-add-f32 (v256-sub-f32 sum (v256-sub-f32 ts vs))
                                                              (v256-sub-f32 sq vs))))
                  (set! sum ts)))
            (v256-storeu-i256 dst i (v256-blendv-i8 (v256-cast-f32->i256 old) (v256-cast-f32->i256 v) m)))
          (set! i (+ i 8)))
        (if (= gated 1)
          (progn
            (v256-storeu-f32 sp 0 sum)
            (v256-storeu-f32 sp 32 comp)
            (let ((q i64 0))
              (while (< q 32)
                (set! total (f64+ total (f64+ (f32->f64 (bits->f32 (load-u32 sp q)))
                                              (f32->f64 (bits->f32 (load-u32 sp (+ q 32)))))))
                (set! q (+ q 4))))))))
    (return total)))

;; ---- Selective scan ----

;; Prefetches channels [p, p + w) of ng = 1 or 2 rows of a and bx. The vector scan calls it one time step ahead when a
;; and bx exceed 16 MB together, because their next rows then come from memory and lie too far apart for hardware
;; prefetching.
(def- v2s-ssm-prefetch ((a (ptr f32)) (bx (ptr f32)) (p i64) (dd i64) (ng i64) (w i64)) -> i64
  (let ((end i64 (+ p w)))
    (while (< p end)
      (prefetch-read a p) (prefetch-read bx p)
      (if (> ng 1) (progn (prefetch-read a (+ p dd)) (prefetch-read bx (+ p dd))))
      (set! p (+ p 16))))
  (return 0))

;; Scalar f64 scan of ng <= 2 states from n0 over channels [o, o + w), w <= 64 and a multiple of 4. Each dst[t,d] is
;; rounded once. h keeps the states of each four channels side by side. --strict-unpriv takes FP loads from the stack
;; only at constant offsets, so d picks one of 16 loads.
(def- v2s-ssm-scalar-tile ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                           (dskip (ptr f32)) (x (ptr f32)) (n0 i64) (ng i64) (o i64) (w i64)) -> i64
  (local-buf h 1024)
  (let ((ti i64 0)
        (step i64 (* nn dd))
        (h0 f64 0.0)
        (h1 f64 0.0)
        (h2 f64 0.0)
        (h3 f64 0.0)
        (g0 f64 0.0)
        (g1 f64 0.0)
        (g2 f64 0.0)
        (g3 f64 0.0))
    (while (< ti tt)
      (let ((k i64 (+ (* ti nn) n0))
            (d i64 0)
            (c0 f64 0.0)
            (c1 f64 0.0))
        (if (> ng 0) (set! c0 (f32->f64 (ptr-load-f32 c k))))
        (if (> ng 1) (set! c1 (f32->f64 (ptr-load-f32 c (+ k 1)))))
        ;; The same prefetching as in v2s-ssm-prefetch, inline because a call here would cost more than it saves.
        (if (> (* tt step) 2097152)
          (let ((p i64 (+ (+ (* k dd) o) step)) (last i64 (+ (+ (+ (* k dd) o) step) w)))
            (while (< p last)
              (prefetch-read a p) (prefetch-read bx p)
              (if (> ng 1) (progn (prefetch-read a (+ p dd)) (prefetch-read bx (+ p dd))))
              (set! p (+ p 16)))))
        (while (< d w)
          (cond
            ((< d 4)
             (set! h0 (load-f64 h 0)) (set! h1 (load-f64 h 8)) (set! h2 (load-f64 h 16)) (set! h3 (load-f64 h 24))
             (set! g0 (load-f64 h 32)) (set! g1 (load-f64 h 40)) (set! g2 (load-f64 h 48)) (set! g3 (load-f64 h 56)))
            ((< d 8)
             (set! h0 (load-f64 h 64)) (set! h1 (load-f64 h 72)) (set! h2 (load-f64 h 80)) (set! h3 (load-f64 h 88))
             (set! g0 (load-f64 h 96)) (set! g1 (load-f64 h 104)) (set! g2 (load-f64 h 112)) (set! g3 (load-f64 h 120)))
            ((< d 12)
             (set! h0 (load-f64 h 128)) (set! h1 (load-f64 h 136)) (set! h2 (load-f64 h 144)) (set! h3 (load-f64 h 152))
             (set! g0 (load-f64 h 160)) (set! g1 (load-f64 h 168)) (set! g2 (load-f64 h 176)) (set! g3 (load-f64 h 184)))
            ((< d 16)
             (set! h0 (load-f64 h 192)) (set! h1 (load-f64 h 200)) (set! h2 (load-f64 h 208)) (set! h3 (load-f64 h 216))
             (set! g0 (load-f64 h 224)) (set! g1 (load-f64 h 232)) (set! g2 (load-f64 h 240)) (set! g3 (load-f64 h 248)))
            ((< d 20)
             (set! h0 (load-f64 h 256)) (set! h1 (load-f64 h 264)) (set! h2 (load-f64 h 272)) (set! h3 (load-f64 h 280))
             (set! g0 (load-f64 h 288)) (set! g1 (load-f64 h 296)) (set! g2 (load-f64 h 304)) (set! g3 (load-f64 h 312)))
            ((< d 24)
             (set! h0 (load-f64 h 320)) (set! h1 (load-f64 h 328)) (set! h2 (load-f64 h 336)) (set! h3 (load-f64 h 344))
             (set! g0 (load-f64 h 352)) (set! g1 (load-f64 h 360)) (set! g2 (load-f64 h 368)) (set! g3 (load-f64 h 376)))
            ((< d 28)
             (set! h0 (load-f64 h 384)) (set! h1 (load-f64 h 392)) (set! h2 (load-f64 h 400)) (set! h3 (load-f64 h 408))
             (set! g0 (load-f64 h 416)) (set! g1 (load-f64 h 424)) (set! g2 (load-f64 h 432)) (set! g3 (load-f64 h 440)))
            ((< d 32)
             (set! h0 (load-f64 h 448)) (set! h1 (load-f64 h 456)) (set! h2 (load-f64 h 464)) (set! h3 (load-f64 h 472))
             (set! g0 (load-f64 h 480)) (set! g1 (load-f64 h 488)) (set! g2 (load-f64 h 496)) (set! g3 (load-f64 h 504)))
            ((< d 36)
             (set! h0 (load-f64 h 512)) (set! h1 (load-f64 h 520)) (set! h2 (load-f64 h 528)) (set! h3 (load-f64 h 536))
             (set! g0 (load-f64 h 544)) (set! g1 (load-f64 h 552)) (set! g2 (load-f64 h 560)) (set! g3 (load-f64 h 568)))
            ((< d 40)
             (set! h0 (load-f64 h 576)) (set! h1 (load-f64 h 584)) (set! h2 (load-f64 h 592)) (set! h3 (load-f64 h 600))
             (set! g0 (load-f64 h 608)) (set! g1 (load-f64 h 616)) (set! g2 (load-f64 h 624)) (set! g3 (load-f64 h 632)))
            ((< d 44)
             (set! h0 (load-f64 h 640)) (set! h1 (load-f64 h 648)) (set! h2 (load-f64 h 656)) (set! h3 (load-f64 h 664))
             (set! g0 (load-f64 h 672)) (set! g1 (load-f64 h 680)) (set! g2 (load-f64 h 688)) (set! g3 (load-f64 h 696)))
            ((< d 48)
             (set! h0 (load-f64 h 704)) (set! h1 (load-f64 h 712)) (set! h2 (load-f64 h 720)) (set! h3 (load-f64 h 728))
             (set! g0 (load-f64 h 736)) (set! g1 (load-f64 h 744)) (set! g2 (load-f64 h 752)) (set! g3 (load-f64 h 760)))
            ((< d 52)
             (set! h0 (load-f64 h 768)) (set! h1 (load-f64 h 776)) (set! h2 (load-f64 h 784)) (set! h3 (load-f64 h 792))
             (set! g0 (load-f64 h 800)) (set! g1 (load-f64 h 808)) (set! g2 (load-f64 h 816)) (set! g3 (load-f64 h 824)))
            ((< d 56)
             (set! h0 (load-f64 h 832)) (set! h1 (load-f64 h 840)) (set! h2 (load-f64 h 848)) (set! h3 (load-f64 h 856))
             (set! g0 (load-f64 h 864)) (set! g1 (load-f64 h 872)) (set! g2 (load-f64 h 880)) (set! g3 (load-f64 h 888)))
            ((< d 60)
             (set! h0 (load-f64 h 896)) (set! h1 (load-f64 h 904)) (set! h2 (load-f64 h 912)) (set! h3 (load-f64 h 920))
             (set! g0 (load-f64 h 928)) (set! g1 (load-f64 h 936)) (set! g2 (load-f64 h 944)) (set! g3 (load-f64 h 952)))
            (t
             (set! h0 (load-f64 h 960)) (set! h1 (load-f64 h 968)) (set! h2 (load-f64 h 976)) (set! h3 (load-f64 h 984))
             (set! g0 (load-f64 h 992)) (set! g1 (load-f64 h 1000)) (set! g2 (load-f64 h 1008)) (set! g3 (load-f64 h 1016))))
          (let* ((e i64 (+ o d)) (q i64 (+ (* ti dd) e)) (j i64 (+ (* k dd) e)) (i i64 (+ j dd)) (hp i64 (* d 16))
                 (s0 f64 0.0) (s1 f64 0.0) (s2 f64 0.0) (s3 f64 0.0))
            (if (!= n0 0)
              (progn
                (set! s0 (f32->f64 (ptr-load-f32 dst q))) (set! s1 (f32->f64 (ptr-load-f32 dst (+ q 1))))
                (set! s2 (f32->f64 (ptr-load-f32 dst (+ q 2)))) (set! s3 (f32->f64 (ptr-load-f32 dst (+ q 3)))))
              (if (not (ptr-null? dskip))
                (progn
                  (set! s0 (f64* (f32->f64 (ptr-load-f32 dskip e)) (f32->f64 (ptr-load-f32 x q))))
                  (set! s1 (f64* (f32->f64 (ptr-load-f32 dskip (+ e 1))) (f32->f64 (ptr-load-f32 x (+ q 1)))))
                  (set! s2 (f64* (f32->f64 (ptr-load-f32 dskip (+ e 2))) (f32->f64 (ptr-load-f32 x (+ q 2)))))
                  (set! s3 (f64* (f32->f64 (ptr-load-f32 dskip (+ e 3))) (f32->f64 (ptr-load-f32 x (+ q 3))))))))
            (if (> ng 0)
              (progn
                (set! h0 (f64+ (f64* (f32->f64 (ptr-load-f32 a j)) h0) (f32->f64 (ptr-load-f32 bx j))))
                (set! h1 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ j 1))) h1) (f32->f64 (ptr-load-f32 bx (+ j 1)))))
                (set! h2 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ j 2))) h2) (f32->f64 (ptr-load-f32 bx (+ j 2)))))
                (set! h3 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ j 3))) h3) (f32->f64 (ptr-load-f32 bx (+ j 3)))))
                (put-u64! h hp (f64->bits h0)) (put-u64! h (+ hp 8) (f64->bits h1))
                (put-u64! h (+ hp 16) (f64->bits h2)) (put-u64! h (+ hp 24) (f64->bits h3))
                (set! s0 (f64+ s0 (f64* c0 h0))) (set! s1 (f64+ s1 (f64* c0 h1)))
                (set! s2 (f64+ s2 (f64* c0 h2))) (set! s3 (f64+ s3 (f64* c0 h3)))))
            (if (> ng 1)
              (progn
                (set! g0 (f64+ (f64* (f32->f64 (ptr-load-f32 a i)) g0) (f32->f64 (ptr-load-f32 bx i))))
                (set! g1 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ i 1))) g1) (f32->f64 (ptr-load-f32 bx (+ i 1)))))
                (set! g2 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ i 2))) g2) (f32->f64 (ptr-load-f32 bx (+ i 2)))))
                (set! g3 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ i 3))) g3) (f32->f64 (ptr-load-f32 bx (+ i 3)))))
                (put-u64! h (+ hp 32) (f64->bits g0)) (put-u64! h (+ hp 40) (f64->bits g1))
                (put-u64! h (+ hp 48) (f64->bits g2)) (put-u64! h (+ hp 56) (f64->bits g3))
                (set! s0 (f64+ s0 (f64* c1 g0))) (set! s1 (f64+ s1 (f64* c1 g1)))
                (set! s2 (f64+ s2 (f64* c1 g2))) (set! s3 (f64+ s3 (f64* c1 g3)))))
            (ptr-put-f32! dst q (f64->f32 s0)) (ptr-put-f32! dst (+ q 1) (f64->f32 s1))
            (ptr-put-f32! dst (+ q 2) (f64->f32 s2)) (ptr-put-f32! dst (+ q 3) (f64->f32 s3)))
          (set! d (+ d 4))))
      (set! ti (+ ti 1))))
  (return 0))

;; The same scan for channel d alone, with both states in registers.
(def- v2s-ssm-scalar-one ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                          (dskip (ptr f32)) (x (ptr f32)) (n0 i64) (ng i64) (d i64)) -> i64
  (let ((ti i64 0) (h0 f64 0.0) (h1 f64 0.0))
    (while (< ti tt)
      (let* ((q i64 (+ (* ti dd) d)) (k i64 (+ (* ti nn) n0)) (j i64 (+ (* k dd) d)) (s f64 0.0))
        (if (!= n0 0)
          (set! s (f32->f64 (ptr-load-f32 dst q)))
          (if (not (ptr-null? dskip))
            (set! s (f64* (f32->f64 (ptr-load-f32 dskip d)) (f32->f64 (ptr-load-f32 x q))))))
        (if (> ng 0)
          (progn
            (set! h0 (f64+ (f64* (f32->f64 (ptr-load-f32 a j)) h0) (f32->f64 (ptr-load-f32 bx j))))
            (set! s (f64+ s (f64* (f32->f64 (ptr-load-f32 c k)) h0)))))
        (if (> ng 1)
          (progn
            (set! h1 (f64+ (f64* (f32->f64 (ptr-load-f32 a (+ j dd))) h1) (f32->f64 (ptr-load-f32 bx (+ j dd)))))
            (set! s (f64+ s (f64* (f32->f64 (ptr-load-f32 c (+ k 1))) h1)))))
        (ptr-put-f32! dst q (f64->f32 s)))
      (set! ti (+ ti 1))))
  (return 0))

;; Scalar f64 scan: pairs of states, each scanned once over t for tiles of up to 64 channels, then for the last D mod 4.
(def- v2s-ssm-scalar ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                      (dskip (ptr f32)) (x (ptr f32))) -> i64
  (let ((n0 i64 0) (e i64 (bit-and dd -4)))
    (while (or (= n0 0) (< n0 nn))
      (let ((ng i64 (if (< (- nn n0) 2) (- nn n0) 2)) (o i64 0))
        (while (< o e)
          (call-leaf v2s-ssm-scalar-tile tt dd nn dst a bx c dskip x n0 ng o (if (< (- e o) 64) (- e o) 64))
          (set! o (+ o 64)))
        (set! o e)
        (while (< o dd)
          (call-leaf v2s-ssm-scalar-one tt dd nn dst a bx c dskip x n0 ng o)
          (set! o (+ o 1))))
      (set! n0 (+ n0 2))))
  (return 0))

;; Stores dskip * x, or zeros for a NULL dskip, in channels [o, o + w) of the dst row whose channel o is element q.
(def- v2s-ssm-start ((dst (ptr f32 mut)) (dskip (ptr f32)) (x (ptr f32)) (q i64) (o i64) (w i64)) -> i64 (attrs avx2-fma)
  (let ((d i64 0) (y f32x8 (v256-setzero-f32)))
    (while (< d w)
      (if (not (ptr-null? dskip)) (set! y (v256-mul-f32 (v256-loadu-f32 dskip (+ o d)) (v256-loadu-f32 x (+ q d)))))
      (v256-storeu-f32 dst (+ q d) y)
      (set! d (+ d 8))))
  (return 0))

;; 8-lane scan of ng = 1 or 2 states from n0 over channels [o, o + w), w = 64 or 128. The states stay in h, at constant
;; offsets as --strict-unpriv requires for vector loads from the stack, so the 16 vectors of a row are written out. j is
;; the row of the first state and i that of the second, or 0 without one.
(def- v2s-ssm-wide ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (cw (ptr u32))
                    (dskip (ptr f32)) (x (ptr f32)) (n0 i64) (ng i64) (o i64) (w i64)) -> i64 (attrs avx2-fma)
  (local-buf h 1024)
  (let ((ti i64 0))
    (while (< ti tt)
      (if (= n0 0) (call-leaf v2s-ssm-start dst dskip x (+ (* ti dd) o) o w))
      (if (> (* (* tt nn) dd) 2097152)
        (call-leaf v2s-ssm-prefetch a bx (+ (* (+ (* (+ ti 1) nn) n0) dd) o) dd ng w))
      (let* ((q i64 (+ (* ti dd) o)) (k i64 (+ (* ti nn) n0)) (j i64 (+ (* k dd) o)) (i i64 (if (= ng 2) (+ j dd) 0))
             (c0 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw k)))) (c1 f32x8 (v256-setzero-f32)))
        (if (!= i 0) (set! c1 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 1))))))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a j) (v256-loadu-f32 h 0) (v256-loadu-f32 bx j)))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst q))))
          (v256-storeu-f32 h 0 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a i) (v256-loadu-f32 h 32) (v256-loadu-f32 bx i)))
              (v256-storeu-f32 h 32 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst q y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 8)) (v256-loadu-f32 h 64) (v256-loadu-f32 bx (+ j 8))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 8)))))
          (v256-storeu-f32 h 64 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 8)) (v256-loadu-f32 h 96) (v256-loadu-f32 bx (+ i 8))))
              (v256-storeu-f32 h 96 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 8) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 16)) (v256-loadu-f32 h 128) (v256-loadu-f32 bx (+ j 16))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 16)))))
          (v256-storeu-f32 h 128 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 16)) (v256-loadu-f32 h 160) (v256-loadu-f32 bx (+ i 16))))
              (v256-storeu-f32 h 160 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 16) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 24)) (v256-loadu-f32 h 192) (v256-loadu-f32 bx (+ j 24))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 24)))))
          (v256-storeu-f32 h 192 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 24)) (v256-loadu-f32 h 224) (v256-loadu-f32 bx (+ i 24))))
              (v256-storeu-f32 h 224 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 24) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 32)) (v256-loadu-f32 h 256) (v256-loadu-f32 bx (+ j 32))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 32)))))
          (v256-storeu-f32 h 256 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 32)) (v256-loadu-f32 h 288) (v256-loadu-f32 bx (+ i 32))))
              (v256-storeu-f32 h 288 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 32) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 40)) (v256-loadu-f32 h 320) (v256-loadu-f32 bx (+ j 40))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 40)))))
          (v256-storeu-f32 h 320 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 40)) (v256-loadu-f32 h 352) (v256-loadu-f32 bx (+ i 40))))
              (v256-storeu-f32 h 352 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 40) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 48)) (v256-loadu-f32 h 384) (v256-loadu-f32 bx (+ j 48))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 48)))))
          (v256-storeu-f32 h 384 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 48)) (v256-loadu-f32 h 416) (v256-loadu-f32 bx (+ i 48))))
              (v256-storeu-f32 h 416 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 48) y))
        (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 56)) (v256-loadu-f32 h 448) (v256-loadu-f32 bx (+ j 56))))
               (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 56)))))
          (v256-storeu-f32 h 448 u)
          (if (!= i 0)
            (progn
              (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 56)) (v256-loadu-f32 h 480) (v256-loadu-f32 bx (+ i 56))))
              (v256-storeu-f32 h 480 u) (set! y (v256-fmadd-f32 c1 u y))))
          (v256-storeu-f32 dst (+ q 56) y))
        (if (= w 128)
          (progn
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 64)) (v256-loadu-f32 h 512) (v256-loadu-f32 bx (+ j 64))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 64)))))
              (v256-storeu-f32 h 512 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 64)) (v256-loadu-f32 h 544) (v256-loadu-f32 bx (+ i 64))))
                  (v256-storeu-f32 h 544 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 64) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 72)) (v256-loadu-f32 h 576) (v256-loadu-f32 bx (+ j 72))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 72)))))
              (v256-storeu-f32 h 576 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 72)) (v256-loadu-f32 h 608) (v256-loadu-f32 bx (+ i 72))))
                  (v256-storeu-f32 h 608 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 72) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 80)) (v256-loadu-f32 h 640) (v256-loadu-f32 bx (+ j 80))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 80)))))
              (v256-storeu-f32 h 640 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 80)) (v256-loadu-f32 h 672) (v256-loadu-f32 bx (+ i 80))))
                  (v256-storeu-f32 h 672 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 80) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 88)) (v256-loadu-f32 h 704) (v256-loadu-f32 bx (+ j 88))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 88)))))
              (v256-storeu-f32 h 704 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 88)) (v256-loadu-f32 h 736) (v256-loadu-f32 bx (+ i 88))))
                  (v256-storeu-f32 h 736 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 88) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 96)) (v256-loadu-f32 h 768) (v256-loadu-f32 bx (+ j 96))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 96)))))
              (v256-storeu-f32 h 768 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 96)) (v256-loadu-f32 h 800) (v256-loadu-f32 bx (+ i 96))))
                  (v256-storeu-f32 h 800 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 96) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 104)) (v256-loadu-f32 h 832) (v256-loadu-f32 bx (+ j 104))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 104)))))
              (v256-storeu-f32 h 832 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 104)) (v256-loadu-f32 h 864) (v256-loadu-f32 bx (+ i 104))))
                  (v256-storeu-f32 h 864 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 104) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 112)) (v256-loadu-f32 h 896) (v256-loadu-f32 bx (+ j 112))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 112)))))
              (v256-storeu-f32 h 896 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 112)) (v256-loadu-f32 h 928) (v256-loadu-f32 bx (+ i 112))))
                  (v256-storeu-f32 h 928 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 112) y))
            (let* ((u f32x8 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 120)) (v256-loadu-f32 h 960) (v256-loadu-f32 bx (+ j 120))))
                   (y f32x8 (v256-fmadd-f32 c0 u (v256-loadu-f32 dst (+ q 120)))))
              (v256-storeu-f32 h 960 u)
              (if (!= i 0)
                (progn
                  (set! u (v256-fmadd-f32 (v256-loadu-f32 a (+ i 120)) (v256-loadu-f32 h 992) (v256-loadu-f32 bx (+ i 120))))
                  (v256-storeu-f32 h 992 u) (set! y (v256-fmadd-f32 c1 u y))))
              (v256-storeu-f32 dst (+ q 120) y)))))
      (set! ti (+ ti 1))))
  (return 0))

;; 8-lane scan of ng <= 4 states from n0 over channels [o, o + 16). The states stay in registers.
(def- v2s-ssm-tile ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (cw (ptr u32))
                    (dskip (ptr f32)) (x (ptr f32)) (n0 i64) (ng i64) (o i64)) -> i64 (attrs avx2-fma)
  (let ((ti i64 0) (g0 f32x8 (v256-setzero-f32)) (h0 f32x8 (v256-setzero-f32))
        (g1 f32x8 (v256-setzero-f32)) (h1 f32x8 (v256-setzero-f32)) (g2 f32x8 (v256-setzero-f32))
        (h2 f32x8 (v256-setzero-f32)) (g3 f32x8 (v256-setzero-f32)) (h3 f32x8 (v256-setzero-f32)))
    (while (< ti tt)
      (let* ((q i64 (+ (* ti dd) o)) (k i64 (+ (* ti nn) n0)) (j i64 (+ (* k dd) o))
             (y f32x8 (v256-setzero-f32)) (yy f32x8 (v256-setzero-f32)))
        (if (!= n0 0)
          (progn (set! y (v256-loadu-f32 dst q)) (set! yy (v256-loadu-f32 dst (+ q 8))))
          (if (not (ptr-null? dskip))
            (progn
              (set! y (v256-mul-f32 (v256-loadu-f32 dskip o) (v256-loadu-f32 x q)))
              (set! yy (v256-mul-f32 (v256-loadu-f32 dskip (+ o 8)) (v256-loadu-f32 x (+ q 8)))))))
        (if (> ng 0)
          (let ((cv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw k)))))
            (set! g0 (v256-fmadd-f32 (v256-loadu-f32 a j) g0 (v256-loadu-f32 bx j)))
            (set! h0 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 8)) h0 (v256-loadu-f32 bx (+ j 8))))
            (set! y (v256-fmadd-f32 cv g0 y)) (set! yy (v256-fmadd-f32 cv h0 yy))))
        (set! j (+ j dd))
        (if (> ng 1)
          (let ((cv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 1))))))
            (set! g1 (v256-fmadd-f32 (v256-loadu-f32 a j) g1 (v256-loadu-f32 bx j)))
            (set! h1 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 8)) h1 (v256-loadu-f32 bx (+ j 8))))
            (set! y (v256-fmadd-f32 cv g1 y)) (set! yy (v256-fmadd-f32 cv h1 yy))))
        (set! j (+ j dd))
        (if (> ng 2)
          (let ((cv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 2))))))
            (set! g2 (v256-fmadd-f32 (v256-loadu-f32 a j) g2 (v256-loadu-f32 bx j)))
            (set! h2 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 8)) h2 (v256-loadu-f32 bx (+ j 8))))
            (set! y (v256-fmadd-f32 cv g2 y)) (set! yy (v256-fmadd-f32 cv h2 yy))))
        (set! j (+ j dd))
        (if (> ng 3)
          (let ((cv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 3))))))
            (set! g3 (v256-fmadd-f32 (v256-loadu-f32 a j) g3 (v256-loadu-f32 bx j)))
            (set! h3 (v256-fmadd-f32 (v256-loadu-f32 a (+ j 8)) h3 (v256-loadu-f32 bx (+ j 8))))
            (set! y (v256-fmadd-f32 cv g3 y)) (set! yy (v256-fmadd-f32 cv h3 yy))))
        (v256-storeu-f32 dst q y) (v256-storeu-f32 dst (+ q 8) yy))
      (set! ti (+ ti 1))))
  (return 0))

;; The same scan for channels [live, o + 8), in the vector at o. Lanes below live load as zeros, so they raise no
;; flags, and dst keeps their bits. dst itself loads unmasked: a value there meets only zeros in those lanes.
(def- v2s-ssm-tail ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (cw (ptr u32))
                    (dskip (ptr f32)) (x (ptr f32)) (n0 i64) (ng i64) (o i64) (live i64)) -> i64 (attrs avx2-fma)
  (let ((ti i64 0) (m f32x8 (v256-cast-i256->f32
                              (v256-cmpgt-i32 (v256-loadu-i256 v2s-lanes 0)
                                              (v256-set1-i32 (+ 0x40404040 (* (- live o) 0x1010101))))))
        (h0 f32x8 (v256-setzero-f32)) (h1 f32x8 (v256-setzero-f32)) (h2 f32x8 (v256-setzero-f32))
        (h3 f32x8 (v256-setzero-f32)))
    (while (< ti tt)
      (let* ((q i64 (+ (* ti dd) o)) (k i64 (+ (* ti nn) n0)) (j i64 (+ (* k dd) o)) (y f32x8 (v256-setzero-f32)))
        (if (!= n0 0)
          (set! y (v256-loadu-f32 dst q))
          (if (not (ptr-null? dskip))
            (set! y (v256-mul-f32 (v256-and-f32 m (v256-loadu-f32 dskip o)) (v256-and-f32 m (v256-loadu-f32 x q))))))
        (if (> ng 0)
          (progn
            (set! h0 (v256-fmadd-f32 (v256-and-f32 m (v256-loadu-f32 a j)) h0 (v256-and-f32 m (v256-loadu-f32 bx j))))
            (set! y (v256-fmadd-f32 (v256-and-f32 m (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw k)))) h0 y))))
        (set! j (+ j dd))
        (if (> ng 1)
          (progn
            (set! h1 (v256-fmadd-f32 (v256-and-f32 m (v256-loadu-f32 a j)) h1 (v256-and-f32 m (v256-loadu-f32 bx j))))
            (set! y (v256-fmadd-f32 (v256-and-f32 m (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 1)))))
                                    h1 y))))
        (set! j (+ j dd))
        (if (> ng 2)
          (progn
            (set! h2 (v256-fmadd-f32 (v256-and-f32 m (v256-loadu-f32 a j)) h2 (v256-and-f32 m (v256-loadu-f32 bx j))))
            (set! y (v256-fmadd-f32 (v256-and-f32 m (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 2)))))
                                    h2 y))))
        (set! j (+ j dd))
        (if (> ng 3)
          (progn
            (set! h3 (v256-fmadd-f32 (v256-and-f32 m (v256-loadu-f32 a j)) h3 (v256-and-f32 m (v256-loadu-f32 bx j))))
            (set! y (v256-fmadd-f32 (v256-and-f32 m (v256-cast-i256->f32 (v256-set1-i32 (load-u32 cw (+ k 3)))))
                                    h3 y))))
        (v256-storeu-i256 dst q (v256-blendv-i8 (v256-loadu-i256 dst q) (v256-cast-f32->i256 y)
                                                (v256-cast-f32->i256 m))))
      (set! ti (+ ti 1))))
  (return 0))

;; 8-lane scan. From D = 64 and T * D = 2048 up, all whole multiples of 64 channels run in wide tiles, two states at a
;; time. The rest runs in groups of 4 states, and inside each group in blocks of 16 channels, then of at most 8.
(def- v2s-ssm-256 ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                   (dskip (ptr f32)) (x (ptr f32))) -> i64 (attrs avx2-fma)
  (let-mv ((cw (ptr u32)) (u i64)) (call-leaf v2s-words c)
    (let ((n0 i64 0) (o i64 0) (e i64 (if (and (> nn 0) (>= (* tt dd) 2048)) (bit-and dd -64) 0)))
      (while (and (> e 0) (< n0 nn))
        (set! o 0)
        (while (< o e)
          (call-leaf v2s-ssm-wide tt dd nn dst a bx cw dskip x n0 (if (< (- nn n0) 2) 1 2) o
            (if (< (- e o) 128) 64 128))
          (set! o (+ o 128)))
        (set! n0 (+ n0 2)))
      (set! n0 0)
      (while (or (= n0 0) (< n0 nn))
        (let ((ng i64 (if (< (- nn n0) 4) (- nn n0) 4)))
          (set! o e)
          (while (<= (+ o 16) dd)
            (call-leaf v2s-ssm-tile tt dd nn dst a bx cw dskip x n0 ng o)
            (set! o (+ o 16)))
          (while (< o dd)
            (call-leaf v2s-ssm-tail tt dd nn dst a bx cw dskip x n0 ng (if (> (+ o 8) dd) (- dd 8) o) o)
            (set! o (+ o 8))))
        (set! n0 (+ n0 4)))))
  (return 0))

;; Selective state-space scan. Returns 0, or -1 before any write if an argument is invalid.
(def v256_ssm_scan_f32 ((tt i64) (dd i64) (nn i64) (dst (ptr f32 mut)) (a (ptr f32)) (bx (ptr f32)) (c (ptr f32))
                        (dskip (ptr f32)) (x (ptr f32))) -> i64
  (if (or (= (call-leaf v2s-dim-ok tt) 0) (= (call-leaf v2s-dim-ok dd) 0) (= (call-leaf v2s-dim-ok nn) 0)
          (ptr-null? dst) (ptr-null? a) (ptr-null? bx) (ptr-null? c) (ptr-null? x))
    (return -1))
  (let* ((td i64 (* tt dd)) (tdn i64 (call-leaf v2s-mul td nn)))
    (if (or (< tdn 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr a) tdn) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr bx) tdn) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr c) (* tt nn)) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr dskip) dd) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr x) td) 0))
      (return -1))
    (if (= td 0) (return 0))
    (if (and (cpu-has-avx2-fma) (>= dd 8)) (return (call-leaf v2s-ssm-256 tt dd nn dst a bx c dskip x)))
    (return (call-leaf v2s-ssm-scalar tt dd nn dst a bx c dskip x))))

;; ---- Depthwise causal Conv1D ----

;; Scalar f64 convolution, each result rounded once after the optional SiLU.
(def- v2s-conv-scalar ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32))
                       (bias (ptr f32))) -> i64
  (let ((ti i64 0))
    (while (< ti tt)
      (let ((d i64 0) (taps i64 (if (< ti kk) (+ ti 1) kk)))
        (while (< d dd)
          (let ((s f64 0.0) (j i64 0))
            (if (not (ptr-null? bias)) (set! s (f32->f64 (ptr-load-f32 bias d))))
            (while (< j taps)
              (set! s (f64+ s (f64* (f32->f64 (ptr-load-f32 w (+ (* j dd) d)))
                                    (f32->f64 (ptr-load-f32 x (+ (* (- ti j) dd) d))))))
              (set! j (+ j 1)))
            (if (= use-silu 1) (set! s (call-leaf v2s-silu s)))
            (ptr-put-f32! dst (+ (* ti dd) d) (f64->f32 s)))
          (set! d (+ d 1))))
      (set! ti (+ ti 1))))
  (return 0))

;; One linear 8-lane output row at time t. The last block ends at channel D and recomputes any lanes it shares.
(def- v2s-conv-row ((ti i64) (dd i64) (taps i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (bias (ptr f32)))
    -> i64 (attrs avx2-fma)
  (let ((o i64 0) (row i64 (* ti dd)))
    (while (<= (+ o 32) dd)
      (let ((y0 f32x8 (v256-setzero-f32)) (y1 f32x8 (v256-setzero-f32)) (y2 f32x8 (v256-setzero-f32))
            (y3 f32x8 (v256-setzero-f32)) (j i64 0) (wp i64 o) (xp i64 (+ row o)))
        (if (not (ptr-null? bias))
          (progn
            (set! y0 (v256-loadu-f32 bias o)) (set! y1 (v256-loadu-f32 bias (+ o 8)))
            (set! y2 (v256-loadu-f32 bias (+ o 16))) (set! y3 (v256-loadu-f32 bias (+ o 24)))))
        (while (< j taps)
          (set! y0 (v256-fmadd-f32 (v256-loadu-f32 w wp) (v256-loadu-f32 x xp) y0))
          (set! y1 (v256-fmadd-f32 (v256-loadu-f32 w (+ wp 8)) (v256-loadu-f32 x (+ xp 8)) y1))
          (set! y2 (v256-fmadd-f32 (v256-loadu-f32 w (+ wp 16)) (v256-loadu-f32 x (+ xp 16)) y2))
          (set! y3 (v256-fmadd-f32 (v256-loadu-f32 w (+ wp 24)) (v256-loadu-f32 x (+ xp 24)) y3))
          (set! wp (+ wp dd))
          (set! xp (- xp dd))
          (set! j (+ j 1)))
        (v256-storeu-f32 dst (+ row o) y0) (v256-storeu-f32 dst (+ row (+ o 8)) y1)
        (v256-storeu-f32 dst (+ row (+ o 16)) y2) (v256-storeu-f32 dst (+ row (+ o 24)) y3))
      (set! o (+ o 32)))
    (while (< o dd)
      (if (> (+ o 8) dd) (set! o (- dd 8)))
      (let ((y f32x8 (v256-setzero-f32)) (j i64 0) (wp i64 o) (xp i64 (+ row o)))
        (if (not (ptr-null? bias)) (set! y (v256-loadu-f32 bias o)))
        (while (< j taps)
          (set! y (v256-fmadd-f32 (v256-loadu-f32 w wp) (v256-loadu-f32 x xp) y))
          (set! wp (+ wp dd))
          (set! xp (- xp dd))
          (set! j (+ j 1)))
        (v256-storeu-f32 dst (+ row o) y))
      (set! o (+ o 8))))
  (return 0))

;; 8-lane convolution: rows are computed linearly, then passed through SiLU about 1024 elements at a time.
(def- v2s-conv-256 ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32))
                    (bias (ptr f32))) -> i64 (attrs avx2-fma)
  (let ((ti i64 0) (from i64 0))
    (while (< ti tt)
      (call-leaf v2s-conv-row ti dd (if (< ti kk) (+ ti 1) kk) dst x w bias)
      (set! ti (+ ti 1))
      (let ((end i64 (* ti dd)))
        (if (and (= use-silu 1) (or (>= (- end from) 1024) (= ti tt)))
          (progn (call-leaf v2s-gate-256 dst x x from end 0) (set! from end))))))
  (return 0))

;; Depthwise causal Conv1D. Returns 0, or -1 before any write if an argument is invalid.
(def v256_causal_conv1d_f32 ((tt i64) (dd i64) (kk i64) (use-silu i64) (dst (ptr f32 mut)) (x (ptr f32))
                             (w (ptr f32)) (bias (ptr f32))) -> i64
  (if (or (= (call-leaf v2s-dim-ok tt) 0) (= (call-leaf v2s-dim-ok dd) 0) (< kk 1) (> kk 8) (u> use-silu 1)
          (ptr-null? dst) (ptr-null? x) (ptr-null? w))
    (return -1))
  (let ((td i64 (* tt dd)))
    (if (or (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr x) td) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr w) (* kk dd)) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) td (ptr-addr bias) dd) 0))
      (return -1))
    (if (= td 0) (return 0))
    (if (and (cpu-has-avx2-fma) (>= dd 8)) (return (call-leaf v2s-conv-256 tt dd kk use-silu dst x w bias)))
    (return (call-leaf v2s-conv-scalar tt dd kk use-silu dst x w bias))))

;; ---- Gated RMSNorm ----

;; The exponent n of a power of two with 2^n / 8 <= |silu(z)| < 2^n, found without an exponential. It is 0 if z is NaN
;; or infinite, and any small n will do for z = 0.
(def- v2s-silu-exponent ((z f64)) -> i64
  (if (= (bit-and (shr (f64->bits z) 52) 2047) 2047) (return 0))
  (let ((c f64 (f64-max z -700.0)))
    (return (+ (- (bit-and (shr (f64->bits c) 52) 2047) 1022)
               (f64->i64 (f64* (f64-min c 0.0) 1.4426950408889634))))))

;; Scaled reciprocal RMS for scalar rows whose v^2 would underflow into f64 subnormals (< 2^-1022).
;; Caller guarantees 0 < vmax < 1e-140 and eps <= 1e-100, so eps * 2^1000 <= 1.1e201 never overflows.
(def- v2s-rms-scaled-r ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (o i64) (dd i64) (stop i64) (eps f64)) -> f64
  (let ((s2 f64 0.0) (sc f64 (bits->f64 0x5f30000000000000)) (sc2 f64 (bits->f64 0x7e70000000000000)) (k i64 0))
    (while (< k dd)
      (let ((vs f64 (if (< k stop)
                      (f64* (f32->f64 (ptr-load-f32 dst (+ o k)))
                            (bits->f64 (shl (+ 1523 (call-leaf v2s-silu-exponent (f32->f64 (ptr-load-f32 z (+ o k))))) 52)))
                      (f64* (f64* (f32->f64 (ptr-load-f32 x (+ o k)))
                                  (call-leaf v2s-silu (f32->f64 (ptr-load-f32 z (+ o k))))) sc))))
        (set! s2 (f64+ s2 (f64* vs vs))))
      (set! k (+ k 1)))
    (return (f64/ 1.0 (f64-sqrt (f64+ (f64/ s2 (i64->f64 dd)) (f64* eps sc2)))))))

;; Rows [o, end) in scalar f64, with one SiLU per element. The first pass stores v / 2^n in dst for the n above:
;; its magnitude is in [|x| / 8, |x|), so it is a normal f32 for every v, and the second pass multiplies by 2^n again.
;; From the first nonzero |x| below 2^-122 on, dst keeps x and the second pass computes v anew.
(def- v2s-rms-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32)) (o i64) (end i64) (dd i64)
                         (eps f64)) -> i64
  (while (< o end)
    (let ((s f64 0.0) (r f64 0.0) (vmax f64 0.0) (sc f64 1.0) (sc-exp i64 0) (i i64 0) (stop i64 dd))
      (while (< i dd)
        (let* ((xi f32 (ptr-load-f32 x (+ o i))) (ax i64 (bit-and (f32->bits xi) 0x7fffffff))
               (zi f64 (f32->f64 (ptr-load-f32 z (+ o i))))
               (sz f64 (call-leaf v2s-silu zi))
               (v f64 (f64* (f32->f64 xi) sz))
               (av f64 (f64-abs v))
               (aw i64 (if (ptr-null? w) 0 (bit-and (f32->bits (ptr-load-f32 w i)) 0x7fffffff)))
               ;; Avoid f32-caching from the first huge finite weight (>= 2^100) or +/-Inf weight on so both
               ;; out-of-place and in-place calls keep identical f64 precision.
               (wcare i64 (if (and (>= aw 0x71800000) (<= aw 0x7f800000)) 1 0))
               (uf i64 (if (and (= (f64-eq v 0.0) 1) (!= ax 0) (!= (f64-eq sz 0.0) 1)) 1 0)))
          (if (= (f64-gt av vmax) 1) (set! vmax av))
          (set! s (f64+ s (f64* v v)))
          (if (and (= stop dd) (u< (- ax 1) 0x27fffff)) (set! stop i))
          (if (and (= stop dd) (or (= uf 1) (= wcare 1))) (set! stop i))
          (if (= stop dd)
            (ptr-put-f32! dst (+ o i)
              (f64->f32 (f64* v (bits->f64 (shl (- 1023 (call-leaf v2s-silu-exponent zi)) 52)))))))
        (set! i (+ i 1)))
      ;; Preserve f64 precision when v^2 would underflow into f64 subnormals (< 2^-1022).
      (if (and (= (f64-gt vmax 0.0) 1) (= (f64-lt vmax 1.0e-140) 1) (= (f64-le eps 1.0e-100) 1))
        (progn
          (set! sc (bits->f64 0x5f30000000000000))
          (set! sc-exp 500)
          (set! r (call-leaf v2s-rms-scaled-r dst x z o dd stop eps)))
        (set! r (f64/ 1.0 (f64-sqrt (f64+ (f64/ s (i64->f64 dd)) eps)))))
      (let ((r-pos-fin i64 (if (and (= (f64-gt r 0.0) 1) (= (f64-eq (f64- r r) 0.0) 1)) 1 0)))
        (set! i 0)
        (while (< i dd)
          (let* ((zi f64 (f32->f64 (ptr-load-f32 z (+ o i))))
                 (has-w i64 (if (ptr-null? w) 0 1))
                 (wi f32 (if (= has-w 1) (ptr-load-f32 w i) 1.0))
                 (aw i64 (bit-and (f32->bits wi) 0x7fffffff))
                 (v f64 0.0)
                 (done i64 0))
            (if (and (= has-w 1) (= aw 0x7f800000) (= r-pos-fin 1))
              (let* ((xi f32 (ptr-load-f32 x (+ o i))) (ax i64 (bit-and (f32->bits xi) 0x7fffffff))
                     (sz f64 (call-leaf v2s-silu zi)))
                (if (and (!= ax 0) (< ax 0x7f800000) (!= (f64-eq sz 0.0) 1) (= (f64-eq (f64- sz sz) 0.0) 1))
                  (let ((sgn i64 (bit-xor (bit-xor (bit-and (f32->bits xi) 0x80000000)
                                                   (if (= (f64-lt sz 0.0) 1) 0x80000000 0))
                                          (bit-and (f32->bits wi) 0x80000000))))
                    (ptr-put-f32! dst (+ o i) (bits->f32 (bit-or 0x7f800000 sgn)))
                    (set! done 1)))))
            (if (= done 0)
              (progn
                (if (< i stop)
                  (progn
                    (set! v (f64* (f64* (f32->f64 (ptr-load-f32 dst (+ o i)))
                                        (bits->f64 (shl (+ 1023 (+ (call-leaf v2s-silu-exponent zi) sc-exp)) 52))) r))
                    (if (= has-w 1) (set! v (f64* v (f32->f64 (ptr-load-f32 w i))))))
                  (let* ((xf f64 (f32->f64 (ptr-load-f32 x (+ o i))))
                         (sz f64 (call-leaf v2s-silu zi))
                         (p f64 (f64* xf sz)))
                    (if (and (= (f64-eq p 0.0) 1) (!= (f64-eq xf 0.0) 1) (!= (f64-eq sz 0.0) 1))
                      (let ((u f64 (f64* (f64* (f64* xf (f64* sz 1.3407807929942597e154)) sc) r)))
                        (if (= has-w 1) (set! u (f64* u (f32->f64 wi))))
                        (set! v (f64* u 7.458340731200207e-155)))
                      (progn
                        (set! v (f64* (f64* p sc) r))
                        (if (= has-w 1) (set! v (f64* v (f32->f64 wi))))))))
                (ptr-put-f32! dst (+ o i) (f64->f32 v)))))
          (set! i (+ i 1)))))
    (set! o (+ o dd)))
  (return 0))

;; The range part of v2s-rms-fits, for finite rows: max |x|, max(0, max z), max(0, max -z) and the least nonzero |x|
;; and |z|, with z >= -88. |silu(z)| is at least low = min(|z| / 8, 2^-(k + 1)) with 2^k >= e^-z for the lowest z,
;; because m / (1 + e^m) rises until m = 1.28 and falls after it. The scale is at least 1 / sqrt(big^2 + eps), and
;; 1.38e-76 = 2^-252.
(def- v2s-rms-range ((ax f32) (zp f32) (zn f32) (lx f32) (lz f32) (eps f64)) -> i64
  (let* ((big f64 (f64* (f32->f64 ax) (f64-max 1.0 (f32->f64 zp))))
         (k i64 (+ (f64->i64 (f64* (f32->f64 zn) 1.4426950408889634)) 1))
         (low f64 (f64-min (f64* 0.125 (f32->f64 lz)) (bits->f64 (shl (- 1022 k) 52))))
         (low f64 (f64* low (f64-min 1.0 (f32->f64 lx)))))
    (return (if (and (= (f64-le big 1e18) 1)
                     (= (f64-ge (f64* low low)
                                (f64* 1.3817869688151111e-76 (f64-max 1.0 (f64+ (f64* big big) eps)))) 1))
              1 0))))

;; Returns 1 if elements [o, end) can use f32 arithmetic, else 0, from integer operations on their bits: every x and z
;; is finite, z >= -88, max |x| * max(1, max z) <= 1e18, and no nonzero silu(z), x * silu(z) or normalized value is
;; below 2^-126. Five maxima decide: |x|, z above 0, |z| below 0, and 2^31 minus the bits of |x| and |z|, which is
;; greatest at the least nonzero value and least at 0. With |x| in [2^-30, 2^20], z in [-32, 128] and |z| >= 2^-47,
;; zeros aside, every row fits for every eps, so most rows need no more than one test of all five.
(def- v2s-rms-fits ((x (ptr f32)) (z (ptr f32)) (o i64) (end i64) (eps f64)) -> i64 (attrs avx2-fma)
  (let ((i i64 o) (ax i32x8 (v256-setzero-i256)) (zp i32x8 (v256-setzero-i256)) (zn i32x8 (v256-setzero-i256))
        (sx i32x8 (v256-set1-i32 0x1000000)) (sz i32x8 (v256-set1-i32 0x1000000))
        (sign i32x8 (v256-set1-i32 0x80000000)))
    (while (< i end)
      (if (> (+ i 8) end) (set! i (- end 8)))
      (let ((xa i32x8 (v256-andnot-i256 sign (v256-loadu-i256 x i))) (zb i32x8 (v256-loadu-i256 z i)))
        (set! ax (v256-max-i32 ax xa)) (set! sx (v256-max-i32 sx (v256-sub-i32 sign xa)))
        (set! zp (v256-max-i32 zp zb)) (set! zn (v256-max-i32 zn (v256-xor-i256 zb sign)))
        (set! sz (v256-max-i32 sz (v256-sub-i32 sign (v256-andnot-i256 sign zb)))))
      (set! i (+ i 8)))
    (if (= (v256-movemask-i8
             (v256-or-i256 (v256-cmpgt-i32 ax (v256-set1-i32 0x49800000))
               (v256-or-i256 (v256-or-i256 (v256-cmpgt-i32 zp (v256-set1-i32 0x43000000))
                                           (v256-cmpgt-i32 zn (v256-set1-i32 0x42000000)))
                             (v256-or-i256 (v256-cmpgt-i32 sx (v256-set1-i32 0x4f800000))
                                           (v256-cmpgt-i32 sz (v256-set1-i32 0x58000000)))))) 0)
      (return 1))
    (local-buf pad 160)
    (v256-storeu-i256 pad 0 ax) (v256-storeu-i256 pad 32 zp) (v256-storeu-i256 pad 64 zn)
    (v256-storeu-i256 pad 96 sx) (v256-storeu-i256 pad 128 sz)
    (let ((p i64 0) (mx i64 0) (mz i64 0) (nz i64 0) (lx i64 0) (lz i64 0))
      (while (< p 32)
        (if (> (load-u32 pad p) mx) (set! mx (load-u32 pad p)))
        (if (> (load-u32 pad (+ p 32)) mz) (set! mz (load-u32 pad (+ p 32))))
        (if (> (load-u32 pad (+ p 64)) nz) (set! nz (load-u32 pad (+ p 64))))
        (if (> (load-u32 pad (+ p 96)) lx) (set! lx (load-u32 pad (+ p 96))))
        (if (> (load-u32 pad (+ p 128)) lz) (set! lz (load-u32 pad (+ p 128))))
        (set! p (+ p 4)))
      (if (or (>= mx 0x7f800000) (>= mz 0x7f800000) (> nz 0x42b00000)) (return 0))
      (return (call-leaf v2s-rms-range (bits->f32 mx) (bits->f32 mz) (bits->f32 nz) (bits->f32 (- 0x80000000 lx))
                (bits->f32 (- 0x80000000 lz)) eps)))))

;; dst[o + i] *= r * w[i] for one row, in the order (dst * r) * w. The last vector works as in v2s-gate-256.
(def- v2s-rms-scale ((dst (ptr f32 mut)) (w (ptr f32)) (o i64) (dd i64) (r i64)) -> i64 (attrs avx2-fma)
  (let ((i i64 0) (rv f32x8 (v256-cast-i256->f32 (v256-set1-i32 r))) (m i32x8 (v256-set1-i32 -1)))
    (while (< i dd)
      (if (> (+ i 8) dd)
        (progn
          (set! m (v256-cmpgt-i32 (v256-loadu-i256 v2s-lanes 0)
                                  (v256-set1-i32 (+ 0x40404040 (* (- (+ i 8) dd) 0x1010101)))))
          (set! i (- dd 8))))
      (let* ((old i32x8 (v256-loadu-i256 dst (+ o i)))
             (v f32x8 (v256-mul-f32 (v256-cast-i256->f32 (v256-and-i256 m old)) rv)))
        (if (not (ptr-null? w))
          (set! v (v256-mul-f32 v (v256-cast-i256->f32 (v256-loadu-i256 w i)))))
        (v256-storeu-i256 dst (+ o i) (v256-blendv-i8 old (v256-cast-f32->i256 v) m)))
      (set! i (+ i 8))))
  (return 0))

;; Compensated sum of squares of dst[o, o + dd) for 8 <= dd <= 128, reduced to f64 across all 8 lanes.
(def- v2s-rms-squares ((dst (ptr f32 mut)) (o i64) (dd i64)) -> f64 (attrs avx2-fma)
  (local-buf sp 64)
  (let ((i i64 o) (end i64 (+ o dd)) (sum f32x8 (v256-setzero-f32)) (comp f32x8 (v256-setzero-f32)))
    (while (<= (+ i 8) end)
      (let* ((v f32x8 (v256-loadu-f32 dst i)) (sq f32x8 (v256-mul-f32 v v))
             (ts f32x8 (v256-add-f32 sum sq)) (vs f32x8 (v256-sub-f32 ts sum)))
        (set! comp (v256-add-f32 comp (v256-add-f32 (v256-sub-f32 sum (v256-sub-f32 ts vs)) (v256-sub-f32 sq vs))))
        (set! sum ts))
      (set! i (+ i 8)))
    (if (< i end)
      (let* ((v f32x8 (v256-and-f32 (v256-loadu-f32 dst (- end 8))
                        (v256-cast-i256->f32 (v256-cmpgt-i32 (v256-loadu-i256 v2s-lanes 0)
                                               (v256-set1-i32 (+ 0x40404040 (* (- (+ i 8) end) 0x1010101)))))))
             (sq f32x8 (v256-mul-f32 v v)) (ts f32x8 (v256-add-f32 sum sq)) (vs f32x8 (v256-sub-f32 ts sum)))
        (set! comp (v256-add-f32 comp (v256-add-f32 (v256-sub-f32 sum (v256-sub-f32 ts vs)) (v256-sub-f32 sq vs))))
        (set! sum ts)))
    (v256-storeu-f32 sp 0 sum)
    (v256-storeu-f32 sp 32 comp)
    (let ((total f64 0.0) (q i64 0))
      (while (< q 32)
        (set! total (f64+ total (f64+ (f32->f64 (bits->f32 (load-u32 sp q)))
                                      (f32->f64 (bits->f32 (load-u32 sp (+ q 32)))))))
        (set! q (+ q 4)))
      (return total))))

;; Screened rows [o, end): one row, or several when dd is at most 128. Stores v = x * silu(z) for all of them in one
;; pass, then scales each row. With v at most 1e18 a sum over 128 squares stays below 1.3e38, and eps in [1e-36, 1e24]
;; keeps the scale in [1e-18, 1e18].
(def- v2s-rms-rows ((dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32)) (o i64) (end i64) (dd i64) (eps f64))
    -> i64 (attrs avx2-fma)
  (let ((s f64 (call-leaf v2s-gate-256 dst x z o end (if (<= dd 128) 2 1))))
    (while (< o end)
      (if (<= dd 128) (set! s (call-leaf v2s-rms-squares dst o dd)))
      (call-leaf v2s-rms-scale dst w o dd
        (f32->bits (f64->f32 (f64/ 1.0 (f64-sqrt (f64+ (f64/ s (i64->f64 dd)) eps))))))
      (set! o (+ o dd))))
  (return 0))

;; Screen optional weight vector w[0..dd) once per call (dd >= 8): returns 1 iff w is null or every entry is finite with
;; |w[i]| in {0} U [2^-104 (0x0b800000), 2^100 (0x71800000)]. Prevents false f32 overflow and premature intermediate
;; underflow in (v*r)*w (a genuinely tiny final product may still round subnormal or to zero within the 1.5e-6 contract).
;; Uses a flat BCE-hoistable 32-element loop with two accumulators and one movemask at exit.
(def- v2s-rms-w-fits ((w (ptr f32)) (dd i64)) -> i64 (attrs avx2-fma)
  (if (ptr-null? w) (return 1))
  (let ((i i64 0) (bad0 i32x8 (v256-setzero-i256)) (bad1 i32x8 (v256-setzero-i256))
        (sign i32x8 (v256-set1-i32 0x80000000))
        (hi i32x8 (v256-set1-i32 0x71800000)) (lo i32x8 (v256-set1-i32 0x74800000)))
    (while (<= (+ i 32) dd)
      (let* ((w0 i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w i)))
             (w1 i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w (+ i 8))))
             (w2 i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w (+ i 16))))
             (w3 i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w (+ i 24)))))
        (set! bad0 (v256-or-i256 bad0 (v256-or-i256 (v256-cmpgt-i32 w0 hi) (v256-cmpgt-i32 (v256-sub-i32 sign w0) lo))))
        (set! bad1 (v256-or-i256 bad1 (v256-or-i256 (v256-cmpgt-i32 w1 hi) (v256-cmpgt-i32 (v256-sub-i32 sign w1) lo))))
        (set! bad0 (v256-or-i256 bad0 (v256-or-i256 (v256-cmpgt-i32 w2 hi) (v256-cmpgt-i32 (v256-sub-i32 sign w2) lo))))
        (set! bad1 (v256-or-i256 bad1 (v256-or-i256 (v256-cmpgt-i32 w3 hi) (v256-cmpgt-i32 (v256-sub-i32 sign w3) lo)))))
      (set! i (+ i 32)))
    (set! bad0 (v256-or-i256 bad0 bad1))
    (while (<= (+ i 8) dd)
      (let* ((wa i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w i)))
             (too-big i32x8 (v256-cmpgt-i32 wa hi))
             (too-small i32x8 (v256-cmpgt-i32 (v256-sub-i32 sign wa) lo)))
        (set! bad0 (v256-or-i256 bad0 (v256-or-i256 too-big too-small))))
      (set! i (+ i 8)))
    (if (< i dd)
      (let* ((wa i32x8 (v256-andnot-i256 sign (v256-loadu-i256 w (- dd 8))))
             (too-big i32x8 (v256-cmpgt-i32 wa hi))
             (too-small i32x8 (v256-cmpgt-i32 (v256-sub-i32 sign wa) lo)))
        (set! bad0 (v256-or-i256 bad0 (v256-or-i256 too-big too-small)))))
    (return (if (= (v256-movemask-i8 bad0) 0) 1 0))))

;; Gated RMSNorm over rows of D elements. Returns 0, or -1 before any write if an argument is invalid.
(def v256_gated_rmsnorm_f32 ((rows i64) (dd i64) (dst (ptr f32 mut)) (x (ptr f32)) (z (ptr f32)) (w (ptr f32))
                             (eps f64)) -> i64
  (if (or (= (call-leaf v2s-dim-ok rows) 0) (= (call-leaf v2s-dim-ok dd) 0) (ptr-null? dst) (ptr-null? x)
          (ptr-null? z) (= (call-leaf v2s-eps-ok eps) 0))
    (return -1))
  (let ((total i64 (* rows dd))
        (o i64 0))
    ;; dst == x is allowed. The check against z still refuses it if the range wraps.
    (if (or (and (!= (ptr-addr dst) (ptr-addr x)) (= (call-leaf v2s-apart (ptr-addr dst) total (ptr-addr x) total) 0))
            (= (call-leaf v2s-apart (ptr-addr dst) total (ptr-addr z) total) 0)
            (= (call-leaf v2s-apart (ptr-addr dst) total (ptr-addr w) dd) 0))
      (return -1))
    (if (= total 0) (return 0))
    (if (or (not (cpu-has-avx2-fma)) (< dd 8) (= (f64-ge eps 1e-36) 0) (= (f64-le eps 1e24) 0)
            (= (call-leaf v2s-rms-w-fits w dd) 0))
      (return (call-leaf v2s-rms-scalar dst x z w o total dd eps)))

    ;; Short rows are screened and computed about 1024 elements at a time. The rows of a block that fails go one by one.
    (let ((most i64 (if (<= dd 128) (* (/ 1024 dd) dd) dd))
          (slow i64 0))
      (while (< o total)
        (let ((e i64 (+ o (if (< o slow) dd most))))
          (if (> e total) (set! e total))
          (cond
            ((= (call-leaf v2s-rms-fits x z o e eps) 1) (call-leaf v2s-rms-rows dst x z w o e dd eps) (set! o e))
            ((= (- e o) dd) (call-leaf v2s-rms-scalar dst x z w o e dd eps) (set! o e))
            (t (set! slow e)))))))
  (return 0))
