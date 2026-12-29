;;; ext/ml/rt_aln/cpu/simd/simd_v256_conv.als -- AVX2+FMA3 convolution and normalization for the CPU runtime
;;;
;;; Freestanding 8-lane AVX2+FMA3 twin of simd_v512_conv.als (which is the landed 16-lane AVX-512
;;; twin). Conv1D, depthwise Conv2D, general Conv2D, im2col, GroupNorm and BatchNorm inference in
;;; freestanding Typed Alien-S for x86-64 ELF: no heap, no libc and no undefined symbols (nm -u is
;;; empty). Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v256_conv.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_conv.o
;;; The same source also builds for --target x86-64-none (freestanding bare metal).
;;;
;;; No --allow-static-mut is used and no --allow-extern-c is used. "Zero static-i64" means this
;;; shipped .als declares no statics, no mutable globals, no atomics and no threads. The only
;;; writable storage in the object is the single 8-byte compiler-owned CPU feature word that
;;; (cpu-has-avx2-fma) reads. The word starts at 0 (scalar path) until the host calls
;;; v256_conv_init once (on bare metal pass 0). Only the compiler's startup probe writes it
;;; (alien-ir-verify proves it), its address never leaves the probe leaf, and no shipped source
;;; declares it. That is why the module needs --out-obj but no static-mut permission.
;;;
;;; Dispatch: a kernel takes its 8-lane f32x8 path only when (cpu-has-avx2-fma) holds after
;;; (cpu-features-init! off). Check (v256_conv_has_avx2) before calling from C, or call
;;; v256_conv_init first: without it every call runs the scalar f64 path. The host passes
;;; 1 as off when ALIEN_NO_AVX2 holds a non-empty value other than "0" (such as "1" or
;;; "yes"), else 0, to keep the usual switch.
;;;
;;; Scope: all accuracy and path-agreement promises below assume the default IEEE-754 floating-point
;;; environment (round to nearest, ties to even; MXCSR FTZ and DAZ off). For convolutions they hold
;;; while no intermediate value or output of either path overflows binary32. For BatchNorm and
;;; GroupNorm they hold for each channel (using the group mean and variance for GroupNorm) while
;;; var + eps is finite and strictly above 0, s = max|x| + |mean| <= 2^127, and
;;; s * a + |beta| <= 2^127 where a = |gamma| / sqrt(var + eps). Near or beyond the binary32 range,
;;; the two paths may differ (FLT_MAX, infinity or NaN). The set of floating-point exception flags
;;; is not part of the contract. Outside this scope only argument validation and memory safety are
;;; promised.
;;;
;;; Vector work: every convolution adds 8 consecutive outputs of one row at a time with v256-fmadd
;;; (one rounding per tap) when all 8 outputs read only in-bounds input elements at stride 1 (for
;;; im2col and the norms, when 8 contiguous in-bounds elements are available). Tails (1..7) and any
;;; block that touches padding run the scalar f64 path per output (one rounding to f32). Conv1D runs
;;; the scalar path below width 64 and with stride or dilation above 1; depthwise Conv2D with column
;;; stride above 1 runs the scalar 8-at-a-time path on both dispatches (ties the fallback). Within
;;; the scope stated above, the AVX2 path stays within the documented scale-relative error bound
;;; (relative to |bias| + sum(|weight * input|) plus an absolute subnormal underflow floor of
;;; K * 2^-149 for convolutions, and |gamma| * max(|z|, rms) + |beta| plus 2^-149 for norms);
;;; because interior vector FMA rounds per tap while edge/tail f64 rounds once, cancelling sums can
;;; differ by many ULPs across widths and positions while remaining inside that scale-relative bound.
;;; Norm channels apply (x - c) * a + b with v256-fmadd on interior blocks and scalar f64 on tails;
;;; rows of 1..7 elements run straight scalar with no vector setup.
;;;
;;; Calling convention:
;;;   - Dimensions first, then the destination, then the sources. Tensors are dense and row-major,
;;;     channels before space. Pointers need no alignment.
;;;   - A kernel checks every argument first, even when a dimension is 0 (full declared-range
;;;     overlap and wraparound checks run before any empty early-return). It returns -1 before any
;;;     write if a dimension or padding is negative or above 2^30, a kernel size, stride, dilation
;;;     or group count is outside [1, 2^30], groups do not divide the channels, the kernel is
;;;     longer than the padded input, a tensor has more than 2^60 elements, a required pointer is
;;;     NULL, an operand runs past the end of the address space, or dst overlaps a source in a way
;;;     the kernel does not allow. It returns 0 on success. Empty work returns 0 and touches no
;;;     memory, except an empty input with padding, whose output is bias for finite weights (NaN if
;;;     any weight is infinite or NaN via 0 times that weight, or 0 without bias).
;;;   - The norms accept dst equal to x (exact same pointer). Any other overlap of dst with a source
;;;     is an error.
;;;   - No access leaves an operand: vector loads and stores run only when all bytes are inside the
;;;     operand; otherwise scalar loads and stores run element by element.
;;;
;;; Floating-point semantics:
;;;   - Padding is input that holds 0. A tap on padding still multiplies, so an infinite or NaN
;;;     weight there gives NaN (Inf * 0 gives NaN).
;;;   - Convolutions add the bias first and then the taps, in both paths. NaN and infinities follow
;;;     IEEE arithmetic. The AVX2 path adds in f32 with one rounding per tap (v256-fmadd), so the
;;;     error grows with the number of taps, relative to |bias| + sum(|weight * input|). The scalar
;;;     fallback adds in f64 and rounds once to f32. Within the scope stated above (no intermediate
;;;     value or output overflows binary32 on either path), both paths stay inside the documented
;;;     error bound. Near or beyond the binary32 range, the two paths may differ (FLT_MAX, infinity
;;;     or NaN).
;;;   - A GroupNorm group holding NaN or an infinity becomes all NaN (f64 repair: statistics are
;;;     computed in f64 and a non-finite mean or variance forces an all-NaN group, never a mix of
;;;     finite and NaN). Inputs near 3e38 are handled in f64: the sum is at most n * 3e38 < 2^1024
;;;     for any n up to 2^60 only in f64; squares use (x - mean) in f64 so they stay below 2^256
;;;     and never overflow f64. See v256c-stats.
;;;   - GroupNorm uses rounded f64 sums for statistics (two f64 passes: mean, then sum of squared
;;;     deviations; each sum rounds in f64, so "f64 statistics" means rounded sums, not infinite
;;;     precision). Within the scope stated above, large groups such as #(2 1 1024 1) (n=2, c=1,
;;;     l=1024, g=1) keep the documented error bound (error below 1e-5 * (|gamma| * max(|z|, rms) +
;;;     |beta|) + 2^-149). The vector path never stats in f32.
;;;   - No unused lanes exist: tails are scalar f64 (one rounding to f32). The set of floating-point
;;;     exception flags is not part of the contract. Outputs across widths and positions can differ
;;;     by many ULPs on cancelling sums (interior vector FMA versus edge or tail f64 single-round),
;;;     bounded relative to the operand magnitude scales above within the stated scope.
;;;   - Threading: kernels share no state. Split n, or output channels when groups are 1, on whole
;;;     rows or whole channels to run a call on several threads.

;; ---- Arguments ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and counts are unsigned. A
;; range that runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v256_conv_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Startup probe. The host calls this once with getenv("ALIEN_NO_AVX2") != NULL, then the kernels
;; dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_conv_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Returns 1 when the kernels take their AVX2+FMA3 paths, else 0.
(def v256_conv_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if lo <= v <= 2^30.
(def- v256c-in ((v i64) (lo i64)) -> i64
  (return (if (and (>= v lo) (<= v 1073741824)) 1 0)))

;; Product of two element counts, or -1 if either one is negative or the product is above 2^60.
(def- v256c-mul ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return -1))
  (if (or (= a 0) (= b 0)) (return 0))
  (if (> a (/ 1152921504606846976 b)) (return -1))
  (return (* a b)))

;; Output length of a convolution over w elements with kernel k, stride s, padding p on both sides and dilation d.
;; Returns 0 for an empty input without padding, and -1 for a bad argument or a kernel longer than the padded input.
(def v256_conv_out_len ((w i64) (k i64) (s i64) (p i64) (d i64)) -> i64
  (if (or (= (call-leaf v256c-in w 0) 0) (= (call-leaf v256c-in k 1) 0) (= (call-leaf v256c-in s 1) 0)
        (= (call-leaf v256c-in p 0) 0) (= (call-leaf v256c-in d 1) 0))
    (return -1))
  (let ((room i64 (- (+ w (* p 2)) (+ (* d (- k 1)) 1))))
    (if (= (+ w p) 0) (return 0))
    (if (< room 0) (return -1))
    (return (+ (/ room s) 1))))

;; Returns 1 if n f32 values at address a end within the address space.
(def- v256c-fits ((a i64) (n i64)) -> i64
  (return (if (or (= n 0) (u>= (+ a (- (* n 4) 1)) a)) 1 0)))

;; Returns 1 if dst (dn elements) and a source of sn elements both end within the address space, even when the other
;; one is empty, and are apart. A source at address 0 is absent.
(def- v256c-apart ((d i64) (dn i64) (s i64) (sn i64)) -> i64
  (if (or (= (call-leaf v256c-fits d dn) 0) (= (call-leaf v256c-fits s sn) 0)) (return 0))
  (if (= s 0) (return 1))
  (return (- 1 (call-leaf v256_conv_check_overlap d (* dn 4) s (* sn 4)))))

;; Returns 1 if n elements at d may be written while n elements at s are read: the same range or disjoint ones.
(def- v256c-inplace ((d i64) (s i64) (n i64)) -> i64
  (if (= d s) (return (call-leaf v256c-fits d n)))
  (return (call-leaf v256c-apart d n s n)))

;; Returns 1 if eps is finite and not negative. NaN fails both tests.
(def- v256c-eps ((eps f64)) -> i64
  (return (if (and (= (f64-ge eps 0.0) 1) (= (f64-le eps 1.7976931348623157e308) 1)) 1 0)))

;; Element i of p in f64, or v if p is NULL.
(def- v256c-opt ((p (ptr f32)) (i i64) (v f64)) -> f64
  (if (ptr-null? p) (return v))
  (return (f32->f64 (load-f32 p i))))

;; ---- Scalar fallback ----
;; Pointers to an image and to the weights of a channel, from the byte addresses of both.
(def- v256c-image ((x i64) (k i64)) -> (values (ptr f32) (ptr f32))
  (return (values x k)))

;; Pointers to the same byte addresses as unsigned 32-bit words, for integer weight broadcasts.
(def- v256c-tile ((a i64) (b i64)) -> (values (ptr u32) (ptr u32))
  (return (values a b)))

;; Writes 8 outputs from o. Tap 0 of output 0 reads element q of x, the lines are ls elements apart, and every tap
;; must be inside its line.
(def- v256c-out8 ((d (ptr f32 mut)) (o i64) (v f64) (x (ptr f32)) (q i64) (ls i64) (k (ptr f32)) (nl i64) (nt i64)
                 (dil i64) (st i64)) -> i64
  (let ((a0 f64 v) (a1 f64 v) (a2 f64 v) (a3 f64 v) (a4 f64 v) (a5 f64 v) (a6 f64 v) (a7 f64 v) (p i64 0) (r i64 0)
        (s2 i64 (* st 2)) (s3 i64 (* st 3)) (total i64 (* nl nt)) (skip i64 (- ls (* nt dil))))
    (while (< p total)
      (let ((h f64 (f32->f64 (load-f32 k p))) (q4 i64 (+ q (* st 4))))
        (set! a0 (f64+ a0 (f64* h (f32->f64 (load-f32 x q)))))
        (set! a1 (f64+ a1 (f64* h (f32->f64 (load-f32 x (+ q st))))))
        (set! a2 (f64+ a2 (f64* h (f32->f64 (load-f32 x (+ q s2))))))
        (set! a3 (f64+ a3 (f64* h (f32->f64 (load-f32 x (+ q s3))))))
        (set! a4 (f64+ a4 (f64* h (f32->f64 (load-f32 x q4)))))
        (set! a5 (f64+ a5 (f64* h (f32->f64 (load-f32 x (+ q4 st))))))
        (set! a6 (f64+ a6 (f64* h (f32->f64 (load-f32 x (+ q4 s2))))))
        (set! a7 (f64+ a7 (f64* h (f32->f64 (load-f32 x (+ q4 s3)))))))
      (set! p (+ p 1))
      (set! r (+ r 1))
      (set! q (+ q dil))
      (if (= r nt)
        (progn
          (set! r 0)
          (set! q (+ q skip)))))
    (put-f32! d o (f64->f32 a0))
    (put-f32! d (+ o 1) (f64->f32 a1))
    (put-f32! d (+ o 2) (f64->f32 a2))
    (put-f32! d (+ o 3) (f64->f32 a3))
    (put-f32! d (+ o 4) (f64->f32 a4))
    (put-f32! d (+ o 5) (f64->f32 a5))
    (put-f32! d (+ o 6) (f64->f32 a6))
    (put-f32! d (+ o 7) (f64->f32 a7))
    (return 0)))

;; Writes output o, whose tap 0 reads element q of its line. Taps on padding multiply by 0.
(def- v256c-out1 ((d (ptr f32 mut)) (o i64) (v f64) (x (ptr f32)) (y i64) (dy i64) (h i64) (w i64) (q i64)
                 (k (ptr f32)) (nl i64) (nt i64) (dil i64)) -> i64
  (let ((p i64 0))
    (while (> nl 0)
      (let ((r i64 0) (e i64 q) (on i64 (if (and (>= y 0) (< y h)) 1 0)))
        (while (< r nt)
          (let ((u f64 0.0))
            (if (and (= on 1) (>= e 0) (< e w)) (set! u (f32->f64 (load-f32 x (+ (* y w) e)))))
            (set! v (f64+ v (f64* u (f32->f64 (load-f32 k p))))))
          (set! p (+ p 1))
          (set! e (+ e dil))
          (set! r (+ r 1))))
      (set! y (+ y dy))
      (set! nl (- nl 1)))
    (put-f32! d o (f64->f32 v))
    (return 0)))

;; Writes the ow outputs from o, with bias v and pw elements of padding before each line.
(def- v256c-out-row ((d (ptr f32 mut)) (o i64) (ow i64) (v f64) (x (ptr f32)) (y i64) (dy i64) (h i64) (w i64)
                    (pw i64) (k (ptr f32)) (nl i64) (nt i64) (dil i64) (st i64)) -> i64
  (let ((j i64 0) (q i64 (- 0 pw)) (in i64 (if (and (>= y 0) (< (+ y (* (- nl 1) dy)) h)) 1 0))
        (last i64 (- w (+ (* st 7) (* (- nt 1) dil)))))
    (while (< j ow)
      (if (and (= in 1) (>= q 0) (< q last) (<= (+ j 8) ow))
        (progn
          (call-leaf v256c-out8 d (+ o j) v x (+ (* y w) q) (* dy w) k nl nt dil st)
          (set! j (+ j 8))
          (set! q (+ q (* st 8))))
        (progn
          (call-leaf v256c-out1 d (+ o j) v x y dy h w q k nl nt dil)
          (set! j (+ j 1))
          (set! q (+ q st)))))
    (return 0)))

;; ---- AVX2 convolution tiles ----
;; One row of 8 outputs whose taps all lie inside the input at stride 1. A is the accumulator,
;; xo is the input offset of output 0 tap 0, lines are xcs apart, the kernel is k with stride wcs.
;; nc is the count of input channels and nt the count of taps per channel; dil is the tap step.
(def- v256c-vec-row ((d (ptr f32 mut)) (o i64) (x (ptr f32)) (xo i64) (xcs i64) (k (ptr f32)) (wcs i64) (nc i64)
                    (nt i64) (dil i64)) -> i64 (attrs avx2-fma)
  (let-mv ((ku (ptr u32)) (kd (ptr u32))) (call-leaf v256c-tile (ptr-addr k) (ptr-addr d))
    (let* ((a f32x8 (v256-loadu-f32 d o)) (c i64 0) (l i64 xo) (p i64 0))
      (while (< c nc)
        (let ((r i64 0) (q i64 l))
          (while (< r nt)
            (let* ((h f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 ku p)))) (u f32x8 (v256-loadu-f32 x q)))
            (set! a (v256-fmadd-f32 h u a)))
          (set! p (+ p 1))
          (set! q (+ q dil))
          (set! r (+ r 1))))
      (set! l (+ l xcs))
      (set! c (+ c 1)))
    (v256-storeu-f32 d o a)
    (return 0))))

;; Stores v in n elements from o with AVX2 for full 8-blocks and scalar on the tail.
(def- v256c-vec-fill ((d (ptr f32 mut)) (o i64) (n i64) (v f32)) -> i64 (attrs avx2-fma)
  (let ((i i64 0) (h f32x8 (v256-set1-f32 v)))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 d (+ o i) h)
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! d (+ o i) v)
      (set! i (+ i 1)))
    (return 0)))

;; Fills cg output rows from o with their bias, or with 0. c0 is the first of these channels.
(def- v256c-bias ((d (ptr f32 mut)) (b (ptr f32)) (o i64) (c0 i64) (cg i64) (ow i64)) -> i64 (attrs avx2-fma)
  (let ((c i64 0))
    (while (< c cg)
      (let ((v f32 0.0))
        (if (not (ptr-null? b)) (set! v (load-f32 b (+ c0 c))))
        (call-leaf v256c-vec-fill d (+ o (* c ow)) ow v))
      (set! c (+ c 1)))
    (return 0)))

;; Returns 1 when 8 outputs starting at j of a row of ow read only inside the input: tap 0 of
;; output j is q, the last tap is q + span, and stride is 1.
(def- v256c-inside8 ((q i64) (span i64) (w i64) (j i64) (ow i64)) -> i64
  (return (if (and (>= q 0) (< (+ q (+ 7 span)) w) (<= (+ j 8) ow)) 1 0)))

;; ---- Conv1D ----
;; AVX2 path: one output row of ow values whose tap 0 reads element q of the input. Lines are xcs apart.
(def- v256c-conv1d-vec ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (o i64) (xo i64) (nc i64) (nt i64) (q i64)
                        (ow i64) (xcs i64) (wcs i64) (w i64) (dil i64)) -> i64 (attrs avx2-fma)
  (let ((j i64 0) (span i64 (* (- nt 1) dil)))
    (while (< j ow)
      (if (= (call-leaf v256c-inside8 (+ q j) span w j ow) 1)
        (progn
          (call-leaf v256c-vec-row d (+ o j) x (+ xo (+ q j)) xcs k wcs nc nt dil)
          (set! j (+ j 8)))
        (progn
          (call-leaf v256c-out1 d (+ o j) (f32->f64 (load-f32 d (+ o j))) x 0 1 nc w (+ q j) k nc nt dil)
          (set! j (+ j 1)))))
    (return 0)))

;; Runs a checked Conv1D: ci input and co = g*cg output channels. cgin = ci/g is input channels per group.
(def- v256c-conv1d ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (g i64) (ci i64) (cg i64)
                    (kw i64) (p i64) (ow i64) (w i64) (dil i64) (st i64)) -> i64 (attrs avx2-fma)
  (if (or (!= st 1) (!= dil 1) (< w 64))
    (return (call-leaf v256c-conv1d-64 d x k b n g ci cg kw p ow w dil st)))
  (let ((i i64 0) (total i64 (* n g)))
    (while (< i total)
      (let* ((c0 i64 (* (mod i g) cg)) (o i64 (* (* i cg) ow)) (c i64 0))
        (call-leaf v256c-bias d b o c0 cg ow)
        (if (and (= st 1) (>= w 64))
          (while (< c cg)
            (let ((oc i64 (+ c0 c)))
              (let-mv ((xp (ptr f32)) (kp (ptr f32)))
                  (call-leaf v256c-image (+ (ptr-addr x) (* (* (* i ci) w) 4)) (+ (ptr-addr k) (* (* oc (* ci kw)) 4)))
                (call-leaf v256c-conv1d-vec d xp kp (+ o (* c ow)) 0 ci kw (- 0 p) ow w 0 w dil))
              (set! c (+ c 1)))))
          (while (< c cg)
            (let ((oc i64 (+ c0 c)))
              (let-mv ((xp (ptr f32)) (kp (ptr f32)))
                  (call-leaf v256c-image (+ (ptr-addr x) (* (* (* i ci) w) 4)) (+ (ptr-addr k) (* (* oc (* ci kw)) 4)))
                (call-leaf v256c-out-row d (+ o (* c ow)) ow (f32->f64 (load-f32 d (+ o (* c ow)))) xp 0 1 ci w p
                           kp ci kw dil st))
              (set! c (+ c 1)))))
      (set! i (+ i 1)))
    (return 0)))

;; v256c-conv1d without AVX2. ci is input channels per group (ci_total / g), cg is output channels per group.
(def- v256c-conv1d-64 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (g i64) (ci i64) (cg i64)
                       (kw i64) (p i64) (ow i64) (w i64) (dil i64) (st i64)) -> i64
  (let ((i i64 0) (co i64 (* g cg)) (total i64 (* n (* g cg))))
    (while (< i total)
      (let ((c i64 (mod i co)))
        (let-mv ((xp (ptr f32)) (kp (ptr f32)))
            (call-leaf v256c-image (+ (ptr-addr x) (* (* (* (/ i cg) ci) w) 4)) (+ (ptr-addr k) (* (* c (* ci kw)) 4)))
          (call-leaf v256c-out-row d (* i ow) ow (call-leaf v256c-opt b c 0.0) xp 0 1 ci w p kp ci kw dil st)))
      (set! i (+ i 1)))
    (return 0)))

;; 1D cross-correlation, as in deep-learning frameworks: dst[n][o] = bias[o] + sum over c of x[n][c] * k[o][c].
;;   x    n x ci x w
;;   k    co x (ci / g) x kw
;;   dst  n x co x v256_conv_out_len(w, kw, s, p, dil)
;;   bias co elements, or NULL for none
;; Split n, or the output channels when g = 1, to run a call on several threads.
(def v256_conv1d_f32 ((n i64) (ci i64) (co i64) (w i64) (kw i64) (s i64) (p i64) (dil i64) (g i64) (dst (ptr f32 mut))
                      (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (let ((ow i64 (call-leaf v256_conv_out_len w kw s p dil)))
    (if (or (< ow 0) (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in ci 0) 0) (= (call-leaf v256c-in co 0) 0)
          (= (call-leaf v256c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (ptr-null? k))
      (return -1))
    (if (or (!= (mod ci g) 0) (!= (mod co g) 0)) (return -1))
    (let* ((cg i64 (/ ci g)) (dn i64 (call-leaf v256c-mul (call-leaf v256c-mul n co) ow))
           (xn i64 (call-leaf v256c-mul (call-leaf v256c-mul n ci) w))
           (wn i64 (call-leaf v256c-mul (call-leaf v256c-mul co cg) kw)))
      (if (or (< dn 0) (< xn 0) (< wn 0)) (return -1))
      (if (or (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr k) wn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr bias) co) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (if (cpu-has-avx2-fma) (return (call-leaf v256c-conv1d dst x k bias n g cg (/ co g) kw p ow w dil s)))
      (return (call-leaf v256c-conv1d-64 dst x k bias n g cg (/ co g) kw p ow w dil s)))))





;; ---- Depthwise Conv2D ----
;; AVX2 row of 8 outputs whose taps all lie inside the image at sw = 1.
(def- v256c-dw-row-vec ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (o i64) (xo i64) (kh i64) (kw i64) (q i64)
                       (ow i64) (xcs i64) (w i64) (dw i64) (yr i64) (dh i64) (h i64)) -> i64 (attrs avx2-fma)
  (let ((j i64 0) (span i64 (* (- kw 1) dw)))
    (while (< j ow)
      (if (= (call-leaf v256c-inside8 (+ q j) span w j ow) 1)
        (progn
          (call-leaf v256c-vec-row d (+ o j) x (+ xo (+ q j)) xcs k 0 kh kw dw)
          (set! j (+ j 8)))
        (progn
          (call-leaf v256c-out1 d (+ o j) (f32->f64 (load-f32 d (+ o j))) x yr dh h w (+ q j) k kh kw dw)
          (set! j (+ j 1)))))
    (return 0)))

;; Checks bit i of the result when image row y + i*dh exists is not needed; instead the vec row
;; checks the full kernel height vertically before vectorizing. Returns 1 when rows [y, y+(kh-1)*dh]
;; all lie inside [0, h).
(def- v256c-rows-inside ((y i64) (h i64) (kh i64) (dh i64)) -> i64
  (return (if (and (>= y 0) (< (+ y (* (- kh 1) dh)) h)) 1 0)))

;; Runs a checked depthwise Conv2D on nc images of one channel on the AVX2 path.
(def- v256c-dw ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (nc i64) (c i64) (h i64) (w i64) (kh i64)
                (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64) (dw i64)) -> i64 (attrs avx2-fma)
  (let ((oh i64 (call-leaf v256_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v256_conv_out_len w kw sw pw dw))
        (i i64 0))
    (while (< i nc)
      (let ((y i64 0) (j i64 (mod i c)))
        (while (< y oh)
          (let* ((o i64 (* (+ (* i oh) y) ow)) (y0 i64 (* y sh)) (yr i64 (- y0 ph)))
            (call-leaf v256c-bias d b o j 1 ow)
            (let-mv ((xp (ptr f32)) (kp (ptr f32)))
                (call-leaf v256c-image (+ (ptr-addr x) (* (* i (* h w)) 4)) (+ (ptr-addr k) (* (* j (* kh kw)) 4)))
              (if (and (= sw 1) (= (call-leaf v256c-rows-inside yr h kh dh) 1))
                (call-leaf v256c-dw-row-vec d xp kp o (* yr w) kh kw (- 0 pw) ow (* dh w) w dw yr dh h)
                (let ((jj i64 0) (q i64 (- 0 pw)))
                  (while (< jj ow)
                    (call-leaf v256c-out1 d (+ o jj) (f32->f64 (load-f32 d (+ o jj))) xp yr dh h w (+ q (* jj sw))
                               kp kh kw dw)
                    (set! jj (+ jj 1))))))
          (set! y (+ y 1))))
      (set! i (+ i 1))))
    (return 0)))

;; v256c-dw without AVX2.
(def- v256c-dw-64 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (nc i64) (c i64) (h i64) (w i64) (kh i64)
                   (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64) (dw i64)) -> i64
  (let ((oh i64 (call-leaf v256_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v256_conv_out_len w kw sw pw dw))
        (i i64 0))
    (while (< i nc)
      (let ((y i64 0) (j i64 (mod i c)))
        (while (< y oh)
          (let-mv ((xp (ptr f32)) (kp (ptr f32)))
              (call-leaf v256c-image (+ (ptr-addr x) (* (* (* i h) w) 4)) (+ (ptr-addr k) (* (* j (* kh kw)) 4)))
            (call-leaf v256c-out-row d (* (+ (* i oh) y) ow) ow (call-leaf v256c-opt b j 0.0) xp (- (* y sh) ph)
                       dh h w pw kp kh kw dw sw))
          (set! y (+ y 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Depthwise 2D cross-correlation with one kernel per channel:
;; dst[n][c][y][x] = bias[c] + sum of x[n][c][y*sh-ph+i*dh][x*sw-pw+j*dw] * k[c][i][j] over kernel rows/cols.
;;   x    n x c x h x w
;;   k    c x kh x kw
;;   dst  n x c x v256_conv_out_len(h, kh, sh, ph, dh) x v256_conv_out_len(w, kw, sw, pw, dw)
;;   bias c elements, or NULL for none
;; Split n, or the channels when n = 1, to run a call on several threads.
(def v256_dwconv2d_f32 ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64)
                        (dw i64) (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (let ((oh i64 (call-leaf v256_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v256_conv_out_len w kw sw pw dw)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in c 0) 0) (ptr-null? dst)
          (ptr-null? x)
          (ptr-null? k))
      (return -1))
    (let* ((nc i64 (call-leaf v256c-mul n c))
           (dn i64 (call-leaf v256c-mul (call-leaf v256c-mul nc oh) ow))
           (xn i64 (call-leaf v256c-mul (call-leaf v256c-mul nc h) w))
           (wn i64 (call-leaf v256c-mul (call-leaf v256c-mul c kh) kw)))
      (if (or (< dn 0) (< xn 0) (< wn 0)) (return -1))
      (if (or (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr k) wn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr bias) c) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (if (cpu-has-avx2-fma)
        (if (= sw 1)
          (return (call-leaf v256c-dw dst x k bias nc c h w kh kw sh sw ph pw dh dw))
          (return (call-leaf v256c-dw-64 dst x k bias nc c h w kh kw sh sw ph pw dh dw))))
      (return (call-leaf v256c-dw-64 dst x k bias nc c h w kh kw sh sw ph pw dh dw)))))

;; ---- General Conv2D ----
;; Scalar f64 value of one Conv2D output: dst at o is bias v plus the sum over its input channels
;; and kernel taps. x is the base of the image, k the base of the output channel, and q is the
;; output column. iy is the image row under kernel row 0; gx is the group input channel start.
(def- v256c-conv2d-out1 ((d (ptr f32 mut)) (o i64) (v f64) (x (ptr f32)) (ci i64) (h i64) (w i64) (k (ptr f32))
                         (kh i64) (kw i64) (iy i64) (q i64) (cg i64) (gx i64)) -> i64
  (let ((ci2 i64 0) (ks i64 (* kh kw)))
    (while (< ci2 cg)
      (let* ((cig i64 (+ gx ci2)) (kf i64 (* ci2 ks)))
        (let ((kr i64 0))
          (while (< kr kh)
            (let ((iy2 i64 (+ iy (* kr 1))) (ix2 i64 q) (tt i64 0))
              (while (< tt kw)
                (let ((u f64 0.0))
                  (if (and (>= iy2 0) (< iy2 h) (>= ix2 0) (< ix2 w))
                      (set! u (f32->f64 (load-f32 x (+ (+ (* (* cig h) w) (* iy2 w)) ix2)))))
                  (set! v (f64+ v (f64* u (f32->f64 (load-f32 k (+ (+ kf (* kr kw)) tt)))))))
                (set! ix2 (+ ix2 1))
                (set! tt (+ tt 1))))
            (set! kr (+ kr 1))))
      (set! ci2 (+ ci2 1))))
    (put-f32! d o (f64->f32 v))
    (return 0)))

;; One 8-block of Conv2D on the AVX2 path at sw = 1. The block is interior: every tap of every
;; output reads inside the image, so all vector loads are in bounds.
(def- v256c-conv2d-vec-block ((d (ptr f32 mut)) (o i64) (x (ptr f32)) (k (ptr f32)) (ci i64) (h i64)
                              (w i64) (kh i64) (kw i64) (iy i64) (ej i64) (cg i64) (gx i64)
                              ) -> i64 (attrs avx2-fma)
  (let-mv ((ku (ptr u32)) (kd (ptr u32))) (call-leaf v256c-tile (ptr-addr k) (ptr-addr d))
    (let* ((a f32x8 (v256-loadu-f32 d o)) (ci2 i64 0) (ks i64 (* kh kw)))
    (while (< ci2 cg)
      (let ((cig i64 (+ gx ci2)) (kr i64 0) (kf i64 (* ci2 ks)))
        (while (< kr kh)
          (let* ((iy2 i64 (+ iy (* kr 1))) (row i64 (+ (* (* cig h) w) (* iy2 w))) (ix2 i64 ej) (tt i64 0))
            (while (< tt kw)
              (let* ((h f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 ku (+ (+ kf (* kr kw)) tt)))))
                     (u f32x8 (v256-loadu-f32 x (+ row ix2))))
                (set! a (v256-fmadd-f32 h u a)))
              (set! ix2 (+ ix2 1))
              (set! tt (+ tt 1))))
          (set! kr (+ kr 1))))
      (set! ci2 (+ ci2 1)))
    (v256-storeu-f32 d o a)
    (return 0))))

;; Rows [y, y + (kh-1)*dh] all inside [0, h) and cols [e, e+7]+[0,(kw-1)*dw] inside [0, w).
(def- v256c-conv2d-inside ((y i64) (h i64) (kh i64) (e i64) (w i64) (kw i64)) -> i64
  (return (if (and (>= y 0) (< (+ y (* (- kh 1) 1)) h) (>= e 0) (< (+ e 7) w)
                   (< (+ e (* (- kw 1) 1)) (- w 7))) 1 0)))


;; One output row of ow values on the AVX2 path (sw = 1 in the caller, with padding pw).
(def- v256c-conv2d-row-vec ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (o2 i64) (ci i64) (h i64) (w i64) (kh i64)
                            (kw i64) (iy i64) (ow i64) (cg i64) (gx i64) (pw i64)) -> i64 (attrs avx2-fma)
  (let ((j i64 0))
    (while (< j ow)
      (let ((ej i64 (- (* j 1) pw)))
        (if (and (= (call-leaf v256c-conv2d-inside iy h kh ej w kw) 1) (<= (+ j 8) ow))
          (progn
            (call-leaf v256c-conv2d-vec-block d (+ o2 j) x k ci h w kh kw iy ej cg gx)
            (set! j (+ j 8)))
          (progn
            (call-leaf v256c-conv2d-out1 d (+ o2 j) (f32->f64 (load-f32 d (+ o2 j))) x ci h w k kh kw iy ej cg gx)
            (set! j (+ j 1))))))
    (return 0)))

;; Runs a checked general Conv2D on the AVX2 path.
(def- v256c-conv2d-vec ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (ci i64) (co i64) (h i64)
                        (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (g i64)) -> i64 (attrs avx2-fma)
  (let* ((nn i64 0) (cg i64 (/ ci g)) (cg2 i64 (/ co g)) (oh i64 (call-leaf v256_conv_out_len h kh sh ph 1))
         (ow i64 (call-leaf v256_conv_out_len w kw sw pw 1)) (chan i64 (* oh ow)))
    (while (< nn n)
      (let ((oc i64 0))
        (while (< oc co)
          (let* ((gi i64 (/ oc cg2)) (gx i64 (* gi cg)))
            (call-leaf v256c-bias d b (* (+ (* nn co) oc) chan) oc 1 chan)
            (let-mv ((xp0 (ptr f32)) (kp0 (ptr f32)))
                (call-leaf v256c-image (+ (ptr-addr x) (* (* nn (* ci (* h w))) 4))
                                   (+ (ptr-addr k) (* (* oc (* cg (* kh kw))) 4)))
              (let ((r i64 0))
                (while (< r oh)
                  (let* ((o2 i64 (+ (* (+ (* nn co) oc) chan) (* r ow))) (iy i64 (- (* r sh) ph)))
                    (if (= sw 1)
                      (call-leaf v256c-conv2d-row-vec d xp0 kp0 o2 ci h w kh kw iy ow cg gx pw)
                      (let ((j i64 0))
                        (while (< j ow)
                          (call-leaf v256c-conv2d-out1 d (+ o2 j) (f32->f64 (load-f32 d (+ o2 j))) xp0 ci h w kp0 kh kw
                                     iy (- (* j sw) pw) cg gx)
                          (set! j (+ j 1))))))
                  (set! r (+ r 1))))))
          (set! oc (+ oc 1))))
      (set! nn (+ nn 1)))
    (return 0)))

;; v256c-conv2d-vec without AVX2.
(def- v256c-conv2d-64 ((d (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (b (ptr f32)) (n i64) (ci i64) (co i64) (h i64)
                       (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (g i64)) -> i64
  (let* ((nn i64 0) (cg i64 (/ ci g)) (cg2 i64 (/ co g)) (oh i64 (call-leaf v256_conv_out_len h kh sh ph 1))
         (ow i64 (call-leaf v256_conv_out_len w kw sw pw 1)))
    (while (< nn n)
      (let ((oc i64 0))
        (while (< oc co)
          (let* ((gi i64 (/ oc cg2)) (gx i64 (* gi cg)))
            (let-mv ((xp0 (ptr f32)) (kp0 (ptr f32)))
                (call-leaf v256c-image (+ (ptr-addr x) (* (* nn (* ci (* h w))) 4))
                                   (+ (ptr-addr k) (* (* oc (* cg (* kh kw))) 4)))
              (let ((r i64 0))
                (while (< r oh)
                  (let ((o2 i64 (+ (* (+ (* nn co) oc) (* oh ow)) (* r ow))) (iy i64 (- (* r sh) ph)) (j i64 0))
                    (while (< j ow)
                      (call-leaf v256c-conv2d-out1 d (+ o2 j) (call-leaf v256c-opt b oc 0.0) xp0 ci h w kp0 kh kw iy
                                 (- (* j sw) pw) cg gx)
                      (set! j (+ j 1))))
                  (set! r (+ r 1))))))
          (set! oc (+ oc 1))))
      (set! nn (+ nn 1)))
    (return 0)))

;; General 2D cross-correlation with groups and unit dilation (dh=dw=1, fixed for the 16-word limit):
;; dst[n][o][y][x] = bias[o] + sum over group taps of x[n][ci][y*sh-ph+kh][x*sw-pw+kw] * k[o][ci][kh][kw].
;;   x    n x ci x h x w
;;   k    co x (ci/g) x kh x kw
;;   dst  n x co x v256_conv_out_len(h, kh, sh, ph, 1) x v256_conv_out_len(w, kw, sw, pw, 1)
;;   bias co elements, or NULL for none
;; Split n, or the output channels when g = 1, to run a call on several threads.
(def v256_conv2d_f32 ((n i64) (ci i64) (co i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                      (g i64) (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (let ((oh i64 (call-leaf v256_conv_out_len h kh sh ph 1)) (ow i64 (call-leaf v256_conv_out_len w kw sw pw 1)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in ci 0) 0)
          (= (call-leaf v256c-in co 0) 0)
          (= (call-leaf v256c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (ptr-null? k))
      (return -1))
    (if (or (!= (mod ci g) 0) (!= (mod co g) 0)) (return -1))
    (let* ((cg i64 (/ ci g)) (dn i64 (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul n co) oh) ow))
           (xn i64 (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul n ci) h) w))
           (wn i64 (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul co cg) kh) kw)))
      (if (or (< dn 0) (< xn 0) (< wn 0)) (return -1))
      (if (or (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr k) wn) 0)
            (= (call-leaf v256c-apart (ptr-addr dst) dn (ptr-addr bias) co) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (if (cpu-has-avx2-fma) (return (call-leaf v256c-conv2d-vec dst x k bias n ci co h w kh kw sh sw ph pw g)))
      (return (call-leaf v256c-conv2d-64 dst x k bias n ci co h w kh kw sh sw ph pw g)))))


;; ---- im2col ----
;; im2col expands each kh x kw patch (with stride, padding and dilation) into a row of
;; c*kh*kw values: dst[n][oh][ow][c][kh][kw] = x[n][c][oy*sh-ph+kh*dh][ox*sw-pw+kw*dw] or 0 on padding.
;;   x    n x c x h x w
;;   dst  n x oh x ow x (c x kh x kw), where oh/ow use v256_conv_out_len
;; No bias. Pointers need no alignment. dst must not overlap x.
(def- v256c-im2col-64 ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64)
                       (sw i64) (ph i64) (pw i64) (dh i64) (dw i64) (oh i64) (ow i64)) -> i64
  (let* ((row i64 (call-leaf v256c-mul (call-leaf v256c-mul c kh) kw))
         (dn i64 (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul n oh) ow) row))
         (i i64 0))
    (if (< dn 0) (return -1))
    (while (< i dn)
      (let* ((tt i64 (mod i kw)) (q i64 (/ i kw)) (kr i64 (mod q kh)) (q2 i64 (/ q kh)) (ci2 i64 (mod q2 c))
             (q3 i64 (/ q2 c)) (ox i64 (mod q3 ow)) (q4 i64 (/ q3 ow)) (oy i64 (mod q4 oh)) (nn i64 (/ q4 oh))
             (iy i64 (+ (- (* oy sh) ph) (* kr dh))) (ix i64 (+ (- (* ox sw) pw) (* tt dw))) (u f32 0.0))
        (if (and (>= iy 0) (< iy h) (>= ix 0) (< ix w))
            (set! u (load-f32 x (+ (* (* (* (+ (* nn c) ci2) h) w) 1) (+ (* iy w) ix)))))
        (put-f32! d i u)
        (set! i (+ i 1))))
    (return 0)))

;; One im2col row of kw values from (iy, ix) with dword step dw. dst starts at o.
(def- v256c-im2col-row-vec ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (xrow i64) (kw i64) (dw i64) (w i64)
                            (ix i64)) -> i64 (attrs avx2-fma)
  (let ((j i64 0))
    (while (< j kw)
      (if (and (= dw 1) (>= ix 0) (<= (+ ix kw) w) (<= (+ j 8) kw))
        (progn
          (let* ((v f32x8 (v256-loadu-f32 x (+ xrow (+ ix j)))))
            (v256-storeu-f32 d (+ o j) v))
          (set! j (+ j 8)))
        (progn
          (put-f32! d (+ o j) (load-f32 x (+ xrow (+ ix j))))
          (set! j (+ j 1)))))
    (return 0)))

;; AVX2 im2col: interior rows copy with v256, padding rows fill 0.
(def- v256c-im2col-vec ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64)
                        (sw i64) (ph i64) (pw i64) (dh i64) (dw i64) (oh i64) (ow i64)) -> i64 (attrs avx2-fma)
  (let ((row i64 (call-leaf v256c-mul (call-leaf v256c-mul c kh) kw)))
    (if (< row 0) (return -1))
    (let ((nn i64 0))
    (while (< nn n)
      (let ((oy i64 0))
        (while (< oy oh)
          (let ((ox i64 0))
            (while (< ox ow)
              (let* ((idx i64 (+ (* (+ (* nn oh) oy) ow) ox))
                     (base i64 (call-leaf v256c-mul idx row)) (ci2 i64 0))
                (if (< base 0) (return -1))
                (while (< ci2 c)
                  (let ((kr i64 0))
                    (while (< kr kh)
                      (let* ((iy i64 (+ (- (* oy sh) ph) (* kr dh))) (ix i64 (- (* ox sw) pw))
                             (o i64 (+ (+ base (* (* ci2 kh) kw)) (* kr kw)))
                             (xrow i64 (+ (* (* (+ (* nn c) ci2) h) w) (* iy w))))
                        (if (and (>= iy 0) (< iy h) (= dw 1) (>= ix 0) (<= (+ ix kw) w))
                          (call-leaf v256c-im2col-row-vec d x o xrow kw dw w ix)
                          (let ((tt i64 0))
                            (while (< tt kw)
                              (let ((u f32 0.0))
                                (if (and (>= iy 0) (< iy h) (>= (+ ix (* tt dw)) 0) (< (+ ix (* tt dw)) w))
                                    (set! u (load-f32 x (+ xrow (+ ix (* tt dw))))))
                              (put-f32! d (+ o tt) u)
                              (set! tt (+ tt 1))))))
                      (set! kr (+ kr 1))))
                  (set! ci2 (+ ci2 1)))))
            (set! ox (+ ox 1))))
        (set! oy (+ oy 1))))
      (set! nn (+ nn 1)))
    (return 0))))

;; im2col of stride/padding/dilation patches: dst[n][oh][ow][c][kh][kw] as documented above.
(def v256_im2col_f32 ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (dh i64)
                      (dw i64) (dst (ptr f32 mut)) (x (ptr f32))) -> i64
  (let ((oh i64 (call-leaf v256_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v256_conv_out_len w kw sw pw dw)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in c 0) 0) (ptr-null? dst)
          (ptr-null? x))
      (return -1))
    (let* ((xn i64 (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul n c) h) w))
           (dn i64 (call-leaf v256c-mul
                      (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul (call-leaf v256c-mul n oh) ow) c)
                        kh)
                      kw)))
      (if (or (< xn 0) (< dn 0)) (return -1))
      (if (or (> dn 2305843009213693951) (> xn 2305843009213693951)) (return -1))
      (if (or (= (call-leaf v256c-fits (ptr-addr dst) dn) 0) (= (call-leaf v256c-fits (ptr-addr x) xn) 0)) (return -1))
      (if (= (call-leaf v256_conv_check_overlap (ptr-addr dst) (* dn 4) (ptr-addr x) (* xn 4)) 1) (return -1))
      (if (= dn 0) (return 0))
      (if (cpu-has-avx2-fma) (return (call-leaf v256c-im2col-vec dst x n c h w kh kw sh sw ph pw dh dw oh ow)))
      (return (call-leaf v256c-im2col-64 dst x n c h w kh kw sh sw ph pw dh dw oh ow)))))

;; ---- GroupNorm and BatchNorm ----
;; Returns 1 if x is finite (not NaN or infinity), else 0.
(def- v256c-isfinite ((x f64)) -> i64
  (return (if (< (bit-and (f64->bits x) 9223372036854775807) 9218868437227405312) 1 0)))

;; Mean and population variance of m elements from o, in f64. Exact two-pass f64 stats.
(def- v256c-stats ((x (ptr f32)) (o i64) (m i64)) -> (values f64 f64)
  (let ((s f64 0.0) (q f64 0.0) (i i64 0) (fm f64 (i64->f64 m)))
    (while (< i m)
      (set! s (f64+ s (f32->f64 (load-f32 x (+ o i)))))
      (set! i (+ i 1)))
    (set! s (f64/ s fm))
    (set! i 0)
    (while (< i m)
      (let ((d f64 (f64- (f32->f64 (load-f32 x (+ o i))) s)))
        (set! q (f64+ q (f64* d d))))
      (set! i (+ i 1)))
    (return (values s (f64/ q fm)))))

;; dst = (x - c) * a + b for m elements from o on the AVX2 path. Vector blocks use f32 sub plus
;; v256-fmadd; the 1..7 tail runs in f64 and rounds once to f32. Accuracy promises apply within the
;; scope stated in the file overview.
(def- v256c-affine ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (m i64) (c f32) (a f32) (b f32)) -> i64 (attrs avx2-fma)
  (let ((vc f32x8 (v256-set1-f32 c)) (va f32x8 (v256-set1-f32 a)) (vb f32x8 (v256-set1-f32 b)) (i i64 0))
    (while (<= (+ i 8) m)
      (let* ((j i64 (+ o i)) (u f32x8 (v256-loadu-f32 x j)))
        (v256-storeu-f32 d j (v256-fmadd-f32 (v256-sub-f32 u vc) va vb)))
      (set! i (+ i 8)))
    (while (< i m)
      (put-f32! d (+ o i)
        (f64->f32
          (f64+ (f64* (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 c)) (f32->f64 a)) (f32->f64 b))))
      (set! i (+ i 1)))
    (return 0)))

;; Normalizes one channel of m elements from o: dst = (x - mu) * r * g + b. The center is split into
;; c = f32(mu) and the remainder off, so (x - c) is exact on nearby values and the shift is b - off*a.
;; Rows of 1..7 elements run straight scalar with no vector setup.
(def- v256c-channel ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (m i64) (mu f64) (r f64) (g f64) (b f64)) -> i64
  (let* ((a f64 (f64* r g)) (aa f64 (f64-abs a)) (i i64 0) (c f32 (f64->f32 mu))
         (off f64 (if (= (call-leaf v256c-isfinite mu) 1) (f64- mu (f32->f64 c)) 0.0))
         (s f64 (if (= (call-leaf v256c-isfinite a) 1) (f64- b (f64* off a)) b)))
    (if (cpu-has-avx2-fma)
      (if (>= m 8)
        (if (and (= (f64-le aa 1e38) 1) (or (= (f64-ge aa 1e-37) 1) (= (f64-eq a 0.0) 1))
                 (= (f64-le (f64-abs (f32->f64 c)) 1e30) 1) (= (f64-le (f64-abs s) 1e38) 1))
          (return (call-leaf v256c-affine d x o m c (f64->f32 a) (f64->f32 s))))))
    (while (< i m)
      (put-f32! d (+ o i) (f64->f32 (f64+ (f64* (f64- (f32->f64 (load-f32 x (+ o i))) mu) a) b)))
      (set! i (+ i 1)))
    (return 0)))

;; Fills n elements from o with a quiet NaN f32.
(def- v256c-fill-nan ((d (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0) (v f32 (bits->f32 2143289344)))
    (while (< i n)
      (put-f32! d (+ o i) v)
      (set! i (+ i 1)))
    (return 0)))

;; GroupNorm over g groups of c/g channels with l elements each: dst = (x-mean)/sqrt(var+eps)*gamma+beta.
;; Mean and population variance cover a whole group of one image; g = c gives InstanceNorm. x and dst are n x c x l.
;; gamma and beta have c elements, or are NULL for ones and zeros. eps must be finite and not negative. A group holding
;; NaN or an infinity becomes all NaN (f64 repair).
(def v256_groupnorm_f32 ((n i64) (c i64) (l i64) (g i64) (dst (ptr f32 mut)) (x (ptr f32)) (gamma (ptr f32))
                         (beta (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in c 0) 0) (= (call-leaf v256c-in l 0) 0)
        (= (call-leaf v256c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (= (call-leaf v256c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v256c-mul (call-leaf v256c-mul n c) l)) (d i64 (ptr-addr dst)))
    (if (or (!= (mod c g) 0) (< total 0)) (return -1))
    (if (or (= (call-leaf v256c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v256c-apart d total (ptr-addr gamma) c) 0)
          (= (call-leaf v256c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (let* ((cg i64 (/ c g)) (m i64 (* cg l)) (i i64 0) (groups i64 (* n g)))
      (while (< i groups)
        (let-mv ((mu f64) (va f64)) (call-leaf v256c-stats x (* i m) m)
          (if (or (= (call-leaf v256c-isfinite mu) 0) (= (call-leaf v256c-isfinite va) 0))
            (call-leaf v256c-fill-nan dst (* i m) m)
            (let* ((r f64 (f64/ 1.0 (f64-sqrt (f64+ va eps)))) (c0 i64 (* (mod i g) cg)) (j i64 0))
              (while (< j cg)
                (call-leaf v256c-channel dst x (+ (* i m) (* j l)) l mu r (call-leaf v256c-opt gamma (+ c0 j) 1.0)
                           (call-leaf v256c-opt beta (+ c0 j) 0.0))
                (set! j (+ j 1))))))
        (set! i (+ i 1)))
      (return 0))))

;; BatchNorm inference with running statistics: dst = (x - mean) / sqrt(var + eps) * gamma + beta per channel. x and dst
;; are n x c x l, and mean, var, gamma and beta have c elements; gamma and beta may be NULL for ones and zeros. eps must
;; be finite and not negative. A channel with var + eps below 0 becomes NaN.
(def v256_batchnorm_f32 ((n i64) (c i64) (l i64) (dst (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (var (ptr f32))
                         (gamma (ptr f32)) (beta (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf v256c-in n 0) 0) (= (call-leaf v256c-in c 0) 0) (= (call-leaf v256c-in l 0) 0) (ptr-null? dst)
        (ptr-null? x) (ptr-null? mean) (ptr-null? var) (= (call-leaf v256c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v256c-mul (call-leaf v256c-mul n c) l)) (d i64 (ptr-addr dst)) (i i64 0))
    (if (< total 0) (return -1))
    (if (or (= (call-leaf v256c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v256c-apart d total (ptr-addr mean) c) 0) (= (call-leaf v256c-apart d total (ptr-addr var) c) 0)
          (= (call-leaf v256c-apart d total (ptr-addr gamma) c) 0)
          (= (call-leaf v256c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (while (< i (* n c))
      (let* ((j i64 (mod i c)) (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f32->f64 (load-f32 var j)) eps)))))
        (call-leaf v256c-channel dst x (* i l) l (f32->f64 (load-f32 mean j)) r (call-leaf v256c-opt gamma j 1.0)
                   (call-leaf v256c-opt beta j 0.0)))
      (set! i (+ i 1)))
    (return 0)))
