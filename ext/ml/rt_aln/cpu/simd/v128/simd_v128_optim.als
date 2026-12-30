;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_optim.als -- Portable 128-bit optimizer kernels in Typed Alien-S
;;;
;;; AdamW, RMSProp, SGD with momentum, Lion, gradient clipping and row reductions for baseline x86-64 (SSE2) and
;;; AArch64 (NEON). There is no heap, libc, import or mutable state. Build it for the module that matches --target:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_optim.als --quoted-def v128-optim-x64 \
;;;     --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v128_optim.o
;;; v128-optim-x64 is for x86-64-linux and x86-64-none, v128-optim-a64 for aarch64-linux and aarch64-none.
;;;
;;; Calling convention. The kernels mirror simd_v512_optim.als, with one more argument at the end:
;;;   - simd is a mode that the caller owns: v128_optim_init(0) gives 1, for vectors, and any other argument gives 0,
;;;     for scalar code. v128_optim_has_simd(mode) is 1 only for mode 1. A host maps ALIEN_NO_SIMD=1 to init(1).
;;;     Neither call reads the environment or stores anything, so callers with different modes never interfere.
;;;   - Every other export returns 0 on success, in both modes, or -1 before any write.
;;;   - Counts are f32 elements in [0, 2^30], and so are rows, cols and rows * cols. Pointers need no alignment.
;;;   - Spans must be non-null and pairwise disjoint. Empty calls still check pointers and hyperparameters.
;;;   - Rates and decays are finite and nonnegative, eps is positive, momentum is in [0, 1], betas are in [0, 1) and
;;;     bias corrections are in (0, 1]. -0 counts as 0. The checks compare bits, so a NaN or infinity raises no flag.
;;;     AdamW also rejects an lr / bc1 that overflows f32, and AdamW and Lion a decay factor that does.
;;;
;;; Addresses. x86-64 checks all 64 bits, and a span may not wrap. AArch64 ignores the top byte of an address (TBI), so
;;; every check there uses the low 56 bits: a tagged null is null, a span may end at 2^56 but not past it, and pointers
;;; with different tags to the same bytes overlap. Loads and stores always use the caller's pointer with its tag.
;;;
;;; Accuracy, for round-to-nearest with gradual underflow. No operation is contracted, so results other than NaN
;;; payloads are the same on both targets:
;;;   - SGD, Lion, scaling, row reductions and all moments give the same bits in both modes.
;;;   - In vector mode, the AdamW and RMSProp quotient x / (sqrt(v) * gain + eps) differs from the scalar one by less
;;;     than 8e-7 relative while it is normal. The last n mod 4 elements, and any group of 4 (from the start of the
;;;     call) with a NaN, |x| > 2^40 or v > 2^80, use the scalar quotient. So do calls below 32 elements, with eps
;;;     outside [2^-80, 2^40], or with bc2 below about 2^-60. Splitting a call at multiples of 4 into parts of at least
;;;     32 elements keeps every bit.
;;;   - The vector squared norm is within 1e-6 relative of the f64 sum. To clip, compute a factor from it and call
;;;     scale_inplace. Norms of several tensors can be added first.
;;;
;;; Exceptions. Finite inputs with finite, normal results raise neither INVALID nor DIVBYZERO. A norm block or a long
;;; row with values beyond about 1e18 can raise OVERFLOW in f32 before it is redone in f64.
;;;
;;; Short calls use scalar code where vectors would not pay: SGD, Lion and scaling below 4 elements, the norm below 16,
;;; AdamW and RMSProp below 32, row max and min below 24 columns, and row sums below 512 columns. On x86-64, call with
;;; clean upper vector halves. If AVX code left them dirty without vzeroupper, all SSE code slows down, by up to 4.5x on
;;; Zen 5.

;; Kernels for both address models. Always select them with one of the two complete modules below.
(def v128-optim-kernels ()
  '(
;; Turn a host's ALIEN_NO_SIMD policy into a caller-owned mode: 0 selects vectors, all else scalar.
(def v128_optim_init ((off i64)) -> i64 (return (if (= off 0) 1 0)))

;; Report the arm that a mode selects. Only 1 enables vectors.
(def v128_optim_has_simd ((simd i64)) -> i64 (return (if (= simd 1) 1 0)))

;; Accept two spans given by their room (see optim-room): not null, inside the address space, and
;; without a shared byte. Rooms fall as addresses rise, so their difference is the distance.
(def- optim-pair ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (u>= an a) (u>= bn b)) (return 0))
  (if (or (= an 0) (= bn 0)) (return 1))
  (return (if (if (u> a b) (u>= (- a b) an) (u>= (- b a) bn)) 1 0)))

;; Accept three such spans of n f32 elements each, pairwise disjoint.
(def- optim-spans ((a u64) (b u64) (c u64) (n i64)) -> i64
  (if (u> n 1073741824) (return 0))
  (let ((bytes i64 (* n 4)))
    (return (if (or (u>= bytes a) (u>= bytes b) (u>= bytes c) (u< (if (u< a b) (- b a) (- a b)) bytes)
                    (u< (if (u< a c) (- c a) (- a c)) bytes) (u< (if (u< b c) (- c b) (- b c)) bytes)) 0 1))))

;; Return 0 for four valid, disjoint f32 spans, or -1 for a bad n, a bad address or any overlap.
(def v128_optim_check_overlap ((p (ptr f32)) (g (ptr f32)) (m (ptr f32)) (v (ptr f32)) (n i64)) -> i64
  (let ((a u64 (call-leaf optim-room (ptr-addr p))) (b u64 (call-leaf optim-room (ptr-addr g)))
        (c u64 (call-leaf optim-room (ptr-addr m))) (d u64 (call-leaf optim-room (ptr-addr v))))
    (return (if (and (= (call-leaf optim-spans a b c n) 1) (= (call-leaf optim-spans a b d n) 1)
                     (= (call-leaf optim-pair c (* n 4) d (* n 4)) 1)) 0 -1))))

;; ---- AdamW and RMSProp ----

;; AdamW with a correctly rounded root and quotient for each element.
(def- optim-adam-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                         (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (gain f32) (eps f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((x f32 (load-f32 g i)) (a f32 (f32+ (f32* b1 (load-f32 m i)) (f32* c1 x)))
             (b f32 (f32+ (f32* b2 (load-f32 v i)) (f32* (f32* c2 x) x)))
             (den f32 (f32+ (f32* (f32-sqrt b) gain) eps)))
        (put-f32! m i a)
        (put-f32! v i b)
        (put-f32! p i (f32- (f32* decay (load-f32 p i)) (f32* step (f32/ a den)))))
      (set! i (+ i 1)))
    (return 0)))

;; Update both AdamW moments. The result is 0 only if all groups of 4 are inside the screen.
(def- optim-moments ((g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (start i64) (end i64)
                     (b1 f32) (b2 f32) (c1 f32) (c2 f32)) -> i64
  (let ((i i64 start) (bad i32x4 (v128-splat-i32 0))
        (b1v f32x4 (v128-splat-f32 b1)) (b2v f32x4 (v128-splat-f32 b2))
        (c1v f32x4 (v128-splat-f32 c1)) (c2v f32x4 (v128-splat-f32 c2))
        (flip i32x4 (v128-splat-i32 0x80000000)) (top i32x4 (v128-splat-i32 0x27000000))
        (cap i32x4 (v128-splat-i32 0xe7800000)))
    (while (<= (+ i 4) end)
      (let* ((x f32x4 (load-v128-f32 g i))
             (a f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 m i) b1v) (v128-f32x4-mul c1v x)))
             (b f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 v i) b2v)
                                      (v128-f32x4-mul (v128-f32x4-mul c2v x) x))))
        (put-v128-f32! m i a)
        (put-v128-f32! v i b)
        ;; Flip the top bit so that signed lane compares order the magnitudes as unsigned.
        (set! bad (v128-i32x4-add bad (v128-i32x4-gt (v128-i32x4-add b flip) cap)))
        (set! bad (v128-i32x4-add bad (v128-i32x4-gt (v128-i32x4-add (v128-i32x4-shl a 1) flip) top))))
      (set! i (+ i 4)))
    (while (< i end)
      (let* ((x f32 (load-f32 g i)) (a f32 (f32+ (f32* (load-f32 m i) b1) (f32* c1 x)))
             (b f32 (f32+ (f32* (load-f32 v i) b2) (f32* (f32* c2 x) x))))
        (put-f32! m i a)
        (put-f32! v i b))
      (set! i (+ i 1)))
    (return (v128-reduce-add-i32 bad))))

;; Apply p = decay * p - step * x / (sqrt(v) * gain + eps) to elements i to end with correctly rounded roots
;; and quotients. Here x is a + wd * p, or a itself for wd = 0.
(def- optim-apply-scalar ((p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64)
                          (step f32) (decay f32) (gain f32) (eps f32) (wd f32)) -> i64
  (while (< i end)
    (let ((old f32 (load-f32 p i)) (x f32 (load-f32 a i)) (den f32 (f32+ (f32* (f32-sqrt (load-f32 v i)) gain) eps)))
      (if (= (f32-gt wd 0.0) 1) (set! x (f32+ x (f32* wd old))))
      (put-f32! p i (f32- (f32* decay old) (f32* step (f32/ x den)))))
    (set! i (+ i 1)))
  (return 0))

;; Apply the same update to whole screened groups. Baseline v128 has no packed root or divide, so the root and
;; the reciprocal each start from an integer that negates (and for the root also halves) the exponent. A
;; quadratic in the residual brings the relative error below 4e-5, and one Newton step leaves only rounding
;; error, below 3 * 2^-24 each. The root's last step also multiplies by gain. Scaling v by 2^24 makes subnormal
;; moments normal, exactly. Up to 4 denominators wait on the stack, so that the two long dependency chains
;; overlap. The verifier wants constant stack offsets, hence the branches on j.
(def- optim-apply ((p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64)
                   (step f32) (decay f32) (gain f32) (eps f32) (wd f32)) -> i64
  (local-buf den 64)
  (let ((coupled i64 (f32-gt wd 0.0)) (scale f32x4 (v128-splat-f32 16777216.0)) (ym i32x4 (v128-splat-i32 0x5f300000))
        (k1 f32x4 (v128-splat-f32 -3.11107469)) (k0 f32x4 (v128-splat-f32 4.35115099))
        (g0 f32x4 (v128-splat-f32 (f32* gain 0.000163488964))) (g1 f32x4 (v128-splat-f32 (f32* gain 0.000010861291)))
        (ev f32x4 (v128-splat-f32 eps)) (rm i32x4 (v128-splat-i32 0x7ef33400)) (kr f32x4 (v128-splat-f32 3.0019192))
        (one f32x4 (v128-splat-f32 1.0)) (dv f32x4 (v128-splat-f32 decay)) (sv f32x4 (v128-splat-f32 step)))
    (while (< i end)
      (let ((j i64 0) (stop i64 (if (< (- end i) 16) end (+ i 16))) (k i64 i))
        (while (< k stop)
          (let* ((c f32x4 (v128-f32x4-mul (load-v128-f32 v k) scale))
                 (yi i32x4 (v128-i32x4-sub ym (v128-i32x4-lshr c 1)))
                 (y f32x4 (v128-shuffle-f32 yi yi 228))
                 (w f32x4 (v128-f32x4-mul (v128-f32x4-mul y c) y))
                 (h f32x4 (v128-f32x4-mul (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-add k1 w) w) k0) y))
                 (s f32x4 (v128-f32x4-mul c h))
                 (e f32x4 (v128-f32x4-sub g0 (v128-f32x4-mul (v128-f32x4-mul h s) g1)))
                 (d f32x4 (v128-f32x4-add (v128-f32x4-mul e s) ev)))
            (if (< j 2)
              (if (= j 0) (put-v128-f32! den 0 d) (put-v128-f32! den 16 d))
              (if (= j 2) (put-v128-f32! den 32 d) (put-v128-f32! den 48 d))))
          (set! j (+ j 1))
          (set! k (+ k 4)))
        (set! j 0)
        (while (< i stop)
          (let* ((d f32x4 (if (< j 2)
                            (if (= j 0) (load-v128-f32 den 0) (load-v128-f32 den 16))
                            (if (= j 2) (load-v128-f32 den 32) (load-v128-f32 den 48))))
                 (ri i32x4 (v128-i32x4-sub rm d))
                 (r f32x4 (v128-shuffle-f32 ri ri 228))
                 (z f32x4 (v128-f32x4-mul r d))
                 (r1 f32x4 (v128-f32x4-mul (v128-f32x4-sub kr (v128-f32x4-mul (v128-f32x4-sub kr z) z)) r))
                 (old f32x4 (load-v128-f32 p i)) (x f32x4 (load-v128-f32 a i)))
            (if (= coupled 1) (set! x (v128-f32x4-add x (v128-f32x4-mul (v128-splat-f32 wd) old))))
            (let* ((q f32x4 (v128-f32x4-mul x r1))
                   (q1 f32x4 (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one (v128-f32x4-mul r1 d)) q) q)))
              (put-v128-f32! p i (v128-f32x4-sub (v128-f32x4-mul old dv) (v128-f32x4-mul q1 sv)))))
          (set! j (+ j 1))
          (set! i (+ i 4)))))
    (return 0)))

;; Return 1 if all 4 elements from i are inside the screen: |x| <= 2^40 and 0 <= v <= 2^80.
(def- optim-screened ((p (ptr f32)) (a (ptr f32)) (v (ptr f32)) (i i64) (wd f32)) -> i64
  (let ((end i64 (+ i 4)) (ok i64 1))
    (while (< i end)
      (let ((x f32 (load-f32 a i)))
        (if (= (f32-gt wd 0.0) 1) (set! x (f32+ x (f32* wd (load-f32 p i)))))
        (if (or (> (bit-and (f32->bits x) 0x7fffffff) 0x53800000)
                (> (bit-and (f32->bits (load-f32 v i)) 0xffffffff) 0x67800000)) (set! ok 0)))
      (set! i (+ i 1)))
    (return ok)))

;; Apply one tile. ok says that all of its groups passed the screen. If not, runs of groups that did still use
;; vectors, and the others get the scalar root and quotient, with IEEE results for NaN and infinities.
(def- optim-apply-tile ((p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64) (ok i64)
                        (step f32) (decay f32) (gain f32) (eps f32) (wd f32)) -> i64
  (let ((full i64 (bit-and end -4)) (run i64 i))
    (if (= ok 0)
      (while (< i full)
        (if (= (call-leaf optim-screened p a v i wd) 0)
          (progn (if (< run i) (call-leaf optim-apply p a v run i step decay gain eps wd))
                 (set! run (+ i 4))
                 (call-leaf optim-apply-scalar p a v i run step decay gain eps wd)))
        (set! i (+ i 4))))
    (if (< run full) (call-leaf optim-apply p a v run full step decay gain eps wd))
    (return (if (< full end) (call-leaf optim-apply-scalar p a v full end step decay gain eps wd) 0))))

;; Pick the arm for a root-and-divide update. eps and gain bound the quotients that the screen admits.
(def- optim-wide ((n i64) (eps f32) (gain f32) (simd i64)) -> i64
  (return (if (and (= simd 1) (>= n 32) (= (f32-ge eps 8.271806125530277e-25) 1) (= (f32-le eps 1099511627776.0) 1)
                   (= (f32-le gain 1073741824.0) 1)) 1 0)))

;; Single-pass mixed tile for AdamW: runs 4-lane SIMD on screened groups and inline scalar on
;; rejected groups and any tail, returning 1 iff every group passed. Driven by 4-tile hysteresis
;; in optim-adam-wide (strides 1..4 stay mixed; periodic bad tiles at stride 5 pay ~0.92x scalar).
(def- optim-adam-mixed ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (start i64) (end i64)
                        (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (gain f32) (eps f32)) -> i64
  (let ((i i64 start) (full i64 (bit-and end -4)) (all-ok i64 1)
        (b1v f32x4 (v128-splat-f32 b1)) (b2v f32x4 (v128-splat-f32 b2))
        (c1v f32x4 (v128-splat-f32 c1)) (c2v f32x4 (v128-splat-f32 c2))
        (flip i32x4 (v128-splat-i32 0x80000000)) (top i32x4 (v128-splat-i32 0x27000000))
        (cap i32x4 (v128-splat-i32 0xe7800000))
        (scale f32x4 (v128-splat-f32 16777216.0)) (ym i32x4 (v128-splat-i32 0x5f300000))
        (k1 f32x4 (v128-splat-f32 -3.11107469)) (k0 f32x4 (v128-splat-f32 4.35115099))
        (g0 f32x4 (v128-splat-f32 (f32* gain 0.000163488964))) (g1 f32x4 (v128-splat-f32 (f32* gain 0.000010861291)))
        (ev f32x4 (v128-splat-f32 eps)) (rm i32x4 (v128-splat-i32 0x7ef33400)) (kr f32x4 (v128-splat-f32 3.0019192))
        (one f32x4 (v128-splat-f32 1.0)) (dv f32x4 (v128-splat-f32 decay)) (sv f32x4 (v128-splat-f32 step)))
    (while (< i full)
      (let* ((x f32x4 (load-v128-f32 g i))
             (ma f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 m i) b1v) (v128-f32x4-mul c1v x)))
             (vb f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 v i) b2v)
                                      (v128-f32x4-mul (v128-f32x4-mul c2v x) x)))
             (bad i32x4 (v128-i32x4-add (v128-i32x4-gt (v128-i32x4-add vb flip) cap)
                                        (v128-i32x4-gt (v128-i32x4-add (v128-i32x4-shl ma 1) flip) top))))
        (put-v128-f32! m i ma)
        (put-v128-f32! v i vb)
        (if (= (v128-reduce-add-i32 bad) 0)
          (let* ((c f32x4 (v128-f32x4-mul vb scale))
                 (yi i32x4 (v128-i32x4-sub ym (v128-i32x4-lshr c 1)))
                 (y f32x4 (v128-shuffle-f32 yi yi 228))
                 (w f32x4 (v128-f32x4-mul (v128-f32x4-mul y c) y))
                 (h f32x4 (v128-f32x4-mul (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-add k1 w) w) k0) y))
                 (s f32x4 (v128-f32x4-mul c h))
                 (e f32x4 (v128-f32x4-sub g0 (v128-f32x4-mul (v128-f32x4-mul h s) g1)))
                 (d f32x4 (v128-f32x4-add (v128-f32x4-mul e s) ev))
                 (ri i32x4 (v128-i32x4-sub rm d))
                 (r f32x4 (v128-shuffle-f32 ri ri 228))
                 (z f32x4 (v128-f32x4-mul r d))
                 (r1 f32x4 (v128-f32x4-mul (v128-f32x4-sub kr (v128-f32x4-mul (v128-f32x4-sub kr z) z)) r))
                 (oldp f32x4 (load-v128-f32 p i))
                 (q f32x4 (v128-f32x4-mul ma r1))
                 (q1 f32x4 (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one (v128-f32x4-mul r1 d)) q) q)))
            (put-v128-f32! p i (v128-f32x4-sub (v128-f32x4-mul oldp dv) (v128-f32x4-mul q1 sv))))
          (let ((k i64 i) (stop i64 (+ i 4)))
            (set! all-ok 0)
            (while (< k stop)
              (let ((old f32 (load-f32 p k)) (ak f32 (load-f32 m k))
                    (den f32 (f32+ (f32* (f32-sqrt (load-f32 v k)) gain) eps)))
                (put-f32! p k (f32- (f32* decay old) (f32* step (f32/ ak den)))))
              (set! k (+ k 1))))))
      (set! i (+ i 4)))
    (while (< i end)
      (let* ((gr f32 (load-f32 g i)) (a f32 (f32+ (f32* (load-f32 m i) b1) (f32* c1 gr)))
             (b f32 (f32+ (f32* (load-f32 v i) b2) (f32* (f32* c2 gr) gr)))
             (den f32 (f32+ (f32* (f32-sqrt b) gain) eps)))
        (put-f32! m i a)
        (put-f32! v i b)
        (put-f32! p i (f32- (f32* decay (load-f32 p i)) (f32* step (f32/ a den)))))
      (set! i (+ i 1)))
    (return all-ok)))

(def- optim-adam-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                       (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (gain f32) (eps f32)) -> i64
  (let ((start i64 0) (amixed i64 0))
    (while (< start n)
      (let ((end i64 (if (< (- n start) 128) n (+ start 128))))
        (if (= amixed 0)
          (let ((ok i64 (if (= (call-leaf optim-moments g m v start end b1 b2 c1 c2) 0) 1 0)))
            (call-leaf optim-apply-tile p m v start end ok step decay gain eps 0.0)
            (if (= ok 0) (set! amixed 4)))
          (if (= (call-leaf optim-adam-mixed p g m v start end b1 b2 c1 c2 step decay gain eps) 1)
            (set! amixed (- amixed 1))
            (set! amixed 4)))
        (set! start end)))
    (return 0)))

;; AdamW: m' = b1 * m + (1 - b1) * g, v' = b2 * v + (1 - b2) * g^2 and
;; p' = (1 - lr * wd) * p - (lr / bc1) * m' / (sqrt(v' / bc2) + eps), with the caller's bias corrections.
;; Each complement and the decay factor are computed in f64 and rounded once.
(def v128_optim_adamw_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                                (lr f32) (b1 f64) (b2 f64) (eps f32) (wd f32) (bc1 f32) (bc2 f32) (simd i64)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits b1) 0x3ff0000000000000) (!= (f64->bits b1) 0x8000000000000000))
          (and (u>= (f64->bits b2) 0x3ff0000000000000) (!= (f64->bits b2) 0x8000000000000000))
          (u>= (- (f32->bits eps) 1) 0x7f7fffff) (u>= (- (f32->bits bc1) 1) 0x3f800000)
          (u>= (- (f32->bits bc2) 1) 0x3f800000)) (return -1))
  (if (!= (call-leaf v128_optim_check_overlap p g m v n) 0) (return -1))
  (let ((step f32 (f32/ lr bc1))
        (decay f32 (f64->f32 (f64- 1.0 (f64* (f32->f64 lr) (f32->f64 wd)))))
        (gain f32 (f64->f32 (f64/ 1.0 (f64-sqrt (f32->f64 bc2))))))
    (if (or (= (f32-gt step 3.4028234663852886e38) 1) (= (f32-lt decay -3.4028234663852886e38) 1)) (return -1))
    (if (= n 0) (return 0))
    (let ((a f32 (f64->f32 b1)) (b f32 (f64->f32 b2)) (c1 f32 (f64->f32 (f64- 1.0 b1)))
          (c2 f32 (f64->f32 (f64- 1.0 b2))))
      (if (= (call-leaf optim-wide n eps gain simd) 1)
        (return (call-leaf optim-adam-wide p g m v n a b c1 c2 step decay gain eps)))
      (return (call-leaf optim-adam-scalar p g m v n a b c1 c2 step decay gain eps)))))

;; ---- RMSProp ----

;; RMSProp with coupled weight decay and a correctly rounded root and quotient.
(def- optim-rms-scalar ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (n i64)
                        (lr f32) (b f32) (c f32) (eps f32) (wd f32)) -> i64
  (let ((i i64 0) (coupled i64 (f32-gt wd 0.0)))
    (while (< i n)
      (let* ((old f32 (load-f32 p i)) (x f32 (load-f32 g i)))
        (if (= coupled 1) (set! x (f32+ x (f32* wd old))))
        (let ((s f32 (f32+ (f32* b (load-f32 v i)) (f32* (f32* c x) x))))
          (put-f32! v i s)
          (put-f32! p i (f32- old (f32* lr (f32/ x (f32+ (f32-sqrt s) eps)))))))
      (set! i (+ i 1)))
    (return 0)))

;; Update the RMSProp second moment. The result is 0 only if all groups of 4 are inside the screen.
(def- optim-squares ((p (ptr f32)) (g (ptr f32)) (v (ptr f32 mut)) (start i64) (end i64)
                     (b f32) (c f32) (wd f32)) -> i64
  (let ((i i64 start) (bad i32x4 (v128-splat-i32 0)) (coupled i64 (f32-gt wd 0.0))
        (bv f32x4 (v128-splat-f32 b)) (cv f32x4 (v128-splat-f32 c)) (wv f32x4 (v128-splat-f32 wd))
        (flip i32x4 (v128-splat-i32 0x80000000)) (top i32x4 (v128-splat-i32 0x27000000))
        (cap i32x4 (v128-splat-i32 0xe7800000)))
    (while (<= (+ i 4) end)
      (let ((x f32x4 (load-v128-f32 g i)))
        (if (= coupled 1) (set! x (v128-f32x4-add x (v128-f32x4-mul (load-v128-f32 p i) wv))))
        (let ((s f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 v i) bv)
                                       (v128-f32x4-mul (v128-f32x4-mul cv x) x))))
          (put-v128-f32! v i s)
          (set! bad (v128-i32x4-add bad (v128-i32x4-gt (v128-i32x4-add s flip) cap)))
          (set! bad (v128-i32x4-add bad (v128-i32x4-gt (v128-i32x4-add (v128-i32x4-shl x 1) flip) top)))))
      (set! i (+ i 4)))
    (while (< i end)
      (let ((x f32 (load-f32 g i)))
        (if (= coupled 1) (set! x (f32+ x (f32* (load-f32 p i) wd))))
        (let ((s f32 (f32+ (f32* (load-f32 v i) b) (f32* (f32* c x) x))))
          (put-f32! v i s)))
      (set! i (+ i 1)))
    (return (v128-reduce-add-i32 bad))))

;; Single-pass mixed tile for RMSProp: runs 4-lane SIMD on screened groups and inline scalar on
;; rejected groups and any tail, returning 1 iff every group passed. Driven by 4-tile hysteresis
;; in optim-rms-wide (strides 1..4 stay mixed; periodic bad tiles at stride 5 pay ~0.85x scalar).
(def- optim-rms-mixed ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (start i64) (end i64)
                       (lr f32) (b f32) (c f32) (eps f32) (wd f32)) -> i64
  (let ((i i64 start) (full i64 (bit-and end -4)) (all-ok i64 1) (coupled i64 (f32-gt wd 0.0))
        (bv f32x4 (v128-splat-f32 b)) (cv f32x4 (v128-splat-f32 c)) (wv f32x4 (v128-splat-f32 wd))
        (flip i32x4 (v128-splat-i32 0x80000000)) (top i32x4 (v128-splat-i32 0x27000000))
        (cap i32x4 (v128-splat-i32 0xe7800000))
        (scale f32x4 (v128-splat-f32 16777216.0)) (ym i32x4 (v128-splat-i32 0x5f300000))
        (k1 f32x4 (v128-splat-f32 -3.11107469)) (k0 f32x4 (v128-splat-f32 4.35115099))
        (g0 f32x4 (v128-splat-f32 0.000163488964)) (g1 f32x4 (v128-splat-f32 0.000010861291))
        (ev f32x4 (v128-splat-f32 eps)) (rm i32x4 (v128-splat-i32 0x7ef33400)) (kr f32x4 (v128-splat-f32 3.0019192))
        (one f32x4 (v128-splat-f32 1.0)) (sv f32x4 (v128-splat-f32 lr)))
    (while (< i full)
      (let ((x f32x4 (load-v128-f32 g i)) (old f32x4 (load-v128-f32 p i)))
        (if (= coupled 1) (set! x (v128-f32x4-add x (v128-f32x4-mul old wv))))
        (let* ((sv2 f32x4 (v128-f32x4-add (v128-f32x4-mul (load-v128-f32 v i) bv)
                                        (v128-f32x4-mul (v128-f32x4-mul cv x) x)))
               (bad i32x4 (v128-i32x4-add (v128-i32x4-gt (v128-i32x4-add sv2 flip) cap)
                                          (v128-i32x4-gt (v128-i32x4-add (v128-i32x4-shl x 1) flip) top))))
          (put-v128-f32! v i sv2)
          (if (= (v128-reduce-add-i32 bad) 0)
            (let* ((cc f32x4 (v128-f32x4-mul sv2 scale))
                   (yi i32x4 (v128-i32x4-sub ym (v128-i32x4-lshr cc 1)))
                   (y f32x4 (v128-shuffle-f32 yi yi 228))
                   (w f32x4 (v128-f32x4-mul (v128-f32x4-mul y cc) y))
                   (h f32x4 (v128-f32x4-mul (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-add k1 w) w) k0) y))
                   (sr f32x4 (v128-f32x4-mul cc h))
                   (e f32x4 (v128-f32x4-sub g0 (v128-f32x4-mul (v128-f32x4-mul h sr) g1)))
                   (d f32x4 (v128-f32x4-add (v128-f32x4-mul e sr) ev))
                   (ri i32x4 (v128-i32x4-sub rm d))
                   (r f32x4 (v128-shuffle-f32 ri ri 228))
                   (z f32x4 (v128-f32x4-mul r d))
                   (r1 f32x4 (v128-f32x4-mul (v128-f32x4-sub kr (v128-f32x4-mul (v128-f32x4-sub kr z) z)) r))
                   (q f32x4 (v128-f32x4-mul x r1))
                   (q1 f32x4 (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one (v128-f32x4-mul r1 d)) q) q)))
              (put-v128-f32! p i (v128-f32x4-sub old (v128-f32x4-mul q1 sv))))
            (let ((k i64 i) (stop i64 (+ i 4)))
              (set! all-ok 0)
              (while (< k stop)
                (let ((oldk f32 (load-f32 p k)) (xk f32 (load-f32 g k))
                      (den f32 (f32+ (f32-sqrt (load-f32 v k)) eps)))
                  (if (= coupled 1) (set! xk (f32+ xk (f32* wd oldk))))
                  (put-f32! p k (f32- oldk (f32* lr (f32/ xk den)))))
                (set! k (+ k 1)))))))
      (set! i (+ i 4)))
    (while (< i end)
      (let ((oldk f32 (load-f32 p i)) (xk f32 (load-f32 g i)))
        (if (= coupled 1) (set! xk (f32+ xk (f32* wd oldk))))
        (let ((sk f32 (f32+ (f32* (load-f32 v i) b) (f32* (f32* c xk) xk))))
          (put-f32! v i sk)
          (put-f32! p i (f32- oldk (f32* lr (f32/ xk (f32+ (f32-sqrt sk) eps)))))))
      (set! i (+ i 1)))
    (return all-ok)))

(def- optim-rms-wide ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (n i64)
                      (lr f32) (b f32) (c f32) (eps f32) (wd f32)) -> i64
  (let ((start i64 0) (rmixed i64 0))
    (while (< start n)
      (let ((end i64 (if (< (- n start) 128) n (+ start 128))))
        (if (= rmixed 0)
          (let ((ok i64 (if (= (call-leaf optim-squares p g v start end b c wd) 0) 1 0)))
            (call-leaf optim-apply-tile p g v start end ok lr 1.0 1.0 eps wd)
            (if (= ok 0) (set! rmixed 4)))
          (if (= (call-leaf optim-rms-mixed p g v start end lr b c eps wd) 1)
            (set! rmixed (- rmixed 1))
            (set! rmixed 4)))
        (set! start end)))
    (return 0)))

;; RMSProp without momentum or centering: d = g + wd * p, v' = alpha * v + (1 - alpha) * d^2 and
;; p' = p - lr * d / (sqrt(v') + eps). wd = 0 ignores the parameter in d even if it is not finite.
(def v128_optim_rmsprop_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (n i64)
                                  (lr f32) (alpha f64) (eps f32) (wd f32) (simd i64)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits alpha) 0x3ff0000000000000) (!= (f64->bits alpha) 0x8000000000000000))
          (u>= (- (f32->bits eps) 1) 0x7f7fffff)) (return -1))
  (if (= (call-leaf optim-spans (call-leaf optim-room (ptr-addr p)) (call-leaf optim-room (ptr-addr g))
                    (call-leaf optim-room (ptr-addr v)) n) 0) (return -1))
  (let ((b f32 (f64->f32 alpha)) (c f32 (f64->f32 (f64- 1.0 alpha))))
    (if (= (call-leaf optim-wide n eps 1.0 simd) 1)
      (return (call-leaf optim-rms-wide p g v n lr b c eps wd)))
    (return (call-leaf optim-rms-scalar p g v n lr b c eps wd))))

;; ---- SGD ----

;; SGD from element i to n. A zero wd or mu drops its term even if the operand is not finite.
(def- optim-sgd-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (i i64) (n i64)
                        (lr f32) (mu f32) (wd f32)) -> i64
  (while (< i n)
    (let* ((w f32 (load-f32 p i)) (x f32 (load-f32 g i))
           (d f32 (if (= (f32-eq wd 0.0) 1) x (f32+ x (f32* wd w))))
           (a f32 (if (= (f32-eq mu 0.0) 1) d (f32+ d (f32* mu (load-f32 m i))))))
      (put-f32! m i a)
      (put-f32! p i (f32- w (f32* lr a))))
    (set! i (+ i 1)))
  (return 0))

;; The same operations on 4 lanes, with a scalar tail.
(def- optim-sgd-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64) (lr f32) (mu f32) (wd f32)) -> i64
  (let ((i i64 0) (l f32x4 (v128-splat-f32 lr)) (u f32x4 (v128-splat-f32 mu)) (d f32x4 (v128-splat-f32 wd))
        (use-d i64 (f32-gt wd 0.0)) (use-u i64 (f32-gt mu 0.0)))
    (while (<= (+ i 4) n)
      (let ((w f32x4 (load-v128-f32 p i)) (a f32x4 (load-v128-f32 g i)))
        (if (= use-d 1) (set! a (v128-f32x4-add a (v128-f32x4-mul d w))))
        (if (= use-u 1) (set! a (v128-f32x4-add a (v128-f32x4-mul (load-v128-f32 m i) u))))
        (put-v128-f32! m i a)
        (put-v128-f32! p i (v128-f32x4-sub w (v128-f32x4-mul a l))))
      (set! i (+ i 4)))
    (return (call-leaf optim-sgd-scalar p g m i n lr mu wd))))

;; SGD with coupled weight decay: m' = mu * m + (g + wd * p) and p' = p - lr * m'.
(def v128_optim_sgd_momentum_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                                  (lr f32) (mu f32) (wd f32) (simd i64)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u> (f32->bits mu) 0x3f800000) (!= (f32->bits mu) 0x80000000))) (return -1))
  (if (= (call-leaf optim-spans (call-leaf optim-room (ptr-addr p)) (call-leaf optim-room (ptr-addr g))
                    (call-leaf optim-room (ptr-addr m)) n) 0) (return -1))
  (if (and (= simd 1) (>= n 4)) (return (call-leaf optim-sgd-wide p g m n lr mu wd)))
  (return (call-leaf optim-sgd-scalar p g m 0 n lr mu wd)))

;; ---- Lion ----

;; Lion from element i to n. Three clamps with exact scaling in between turn the interpolated
;; gradient into its sign: any nonzero f32 reaches 1 or -1, zero stays zero and NaN stays NaN.
(def- optim-lion-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (i i64) (n i64)
                         (lr f32) (b1 f32) (b2 f32) (c1 f32) (c2 f32) (decay f32)) -> i64
  (while (< i n)
    (let* ((x f32 (load-f32 g i)) (old f32 (load-f32 m i)) (u f32 (f32+ (f32* old b1) (f32* c1 x)))
           (s f32 (f32-max -1.0 (f32-min 1.0 u)))
           (s f32 (f32-max -1.0 (f32-min 1.0 (f32* s 1.2676506002282294e30))))
           (s f32 (f32-max -1.0 (f32-min 1.0 (f32* s 1.2676506002282294e30)))))
      (put-f32! m i (f32+ (f32* old b2) (f32* c2 x)))
      (put-f32! p i (f32- (f32* (load-f32 p i) decay) (f32* s lr))))
    (set! i (+ i 1)))
  (return 0))

;; The same operations on 4 lanes, with a scalar tail.
(def- optim-lion-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                       (lr f32) (b1 f32) (b2 f32) (c1 f32) (c2 f32) (decay f32)) -> i64
  (let ((i i64 0) (l f32x4 (v128-splat-f32 lr)) (d f32x4 (v128-splat-f32 decay))
        (b1v f32x4 (v128-splat-f32 b1)) (b2v f32x4 (v128-splat-f32 b2)) (c1v f32x4 (v128-splat-f32 c1))
        (c2v f32x4 (v128-splat-f32 c2))
        (lo f32x4 (v128-splat-f32 -1.0)) (hi f32x4 (v128-splat-f32 1.0))
        (big f32x4 (v128-splat-f32 1.2676506002282294e30)))
    (while (<= (+ i 4) n)
      (let* ((x f32x4 (load-v128-f32 g i)) (old f32x4 (load-v128-f32 m i))
             (u f32x4 (v128-f32x4-add (v128-f32x4-mul old b1v) (v128-f32x4-mul c1v x)))
             (s f32x4 (v128-f32x4-max lo (v128-f32x4-min hi u)))
             (s f32x4 (v128-f32x4-max lo (v128-f32x4-min hi (v128-f32x4-mul s big))))
             (s f32x4 (v128-f32x4-max lo (v128-f32x4-min hi (v128-f32x4-mul s big)))))
        (put-v128-f32! m i (v128-f32x4-add (v128-f32x4-mul old b2v) (v128-f32x4-mul c2v x)))
        (put-v128-f32! p i (v128-f32x4-sub (v128-f32x4-mul (load-v128-f32 p i) d) (v128-f32x4-mul s l))))
      (set! i (+ i 4)))
    (return (call-leaf optim-lion-scalar p g m i n lr b1 b2 c1 c2 decay))))

;; Lion with decoupled weight decay: p' = (1 - lr * wd) * p - lr * sign(b1 * m + (1 - b1) * g) and
;; then m' = b2 * m + (1 - b2) * g. The sign of zero is zero.
(def v128_optim_lion_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                               (lr f32) (b1 f64) (b2 f64) (wd f32) (simd i64)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits b1) 0x3ff0000000000000) (!= (f64->bits b1) 0x8000000000000000))
          (and (u>= (f64->bits b2) 0x3ff0000000000000) (!= (f64->bits b2) 0x8000000000000000))) (return -1))
  (if (= (call-leaf optim-spans (call-leaf optim-room (ptr-addr p)) (call-leaf optim-room (ptr-addr g))
                    (call-leaf optim-room (ptr-addr m)) n) 0) (return -1))
  (let ((decay f32 (f64->f32 (f64- 1.0 (f64* (f32->f64 lr) (f32->f64 wd)))))
        (a f32 (f64->f32 b1)) (b f32 (f64->f32 b2)) (c1 f32 (f64->f32 (f64- 1.0 b1))) (c2 f32 (f64->f32 (f64- 1.0 b2))))
    (if (= (f32-lt decay -3.4028234663852886e38) 1) (return -1))
    (if (and (= simd 1) (>= n 4)) (return (call-leaf optim-lion-wide p g m n lr a b c1 c2 decay)))
    (return (call-leaf optim-lion-scalar p g m 0 n lr a b c1 c2 decay))))

;; ---- Gradient clipping ----

;; Sum of squares in f64, where the square of an f32 is exact and cannot overflow.
(def- optim-square-scalar ((x (ptr f32)) (i i64) (end i64)) -> f64
  (let ((acc f64 0.0))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! acc (f64+ acc (f64* v v))))
      (set! i (+ i 1)))
    (return acc)))

;; Return 0 only if whole groups from i to end hold nothing but zeros of either sign. OR collects the magnitude bits,
;; and saturation keeps a nonzero lane nonzero in 16 bits, so two 32-bit lanes answer for all four.
(def- optim-nonzero ((x (ptr f32)) (i i64) (end i64)) -> i64
  (let ((seen u8x16 (v128-splat-u8 0)))
    (while (<= (+ i 16) end)
      (set! seen (v128-u8x16-or
                   (v128-u8x16-or seen (v128-u8x16-or (load-v128-u8 x i) (load-v128-u8 x (+ i 4))))
                   (v128-u8x16-or (load-v128-u8 x (+ i 8)) (load-v128-u8 x (+ i 12)))))
      (set! i (+ i 16)))
    (while (< i end)
      (set! seen (v128-u8x16-or seen (load-v128-u8 x i)))
      (set! i (+ i 4)))
    (let* ((bits i32x4 (v128-i32x4-shl seen 1)) (half i16x8 (v128-pack-i32->i16 bits bits)))
      (return (bit-or (v128-extract-i32 half 0) (v128-extract-i32 half 1))))))

;; Squares of at most 128 values go through 4 f32 accumulators before they join an f64 sum. A square then sees
;; at most 15 roundings, so blocks in range are within 9e-7 relative. Blocks that may have lost squares to
;; underflow or overflow are redone in f64, except for blocks of zeros. Zero blocks at the start take only the
;; OR pass, which is faster than the squares, so an all-zero input is read once.
(def- optim-square-wide ((x (ptr f32)) (n i64)) -> f64
  (let ((i i64 0) (full i64 (bit-and n -4)) (sum f64 0.0) (bad-run i64 0) (zero f32x4 (v128-splat-f32 0.0)))
    (while (and (< i full) (= (f32-eq (load-f32 x i) 0.0) 1)
                (= (call-leaf optim-nonzero x i (if (< (- full i) 128) full (+ i 128))) 0))
      (set! i (if (< (- full i) 128) full (+ i 128))))
    (while (< i full)
      (let ((start i64 i) (end i64 (if (< (- full i) 128) full (+ i 128)))
            (a f32x4 zero) (b f32x4 zero) (c f32x4 zero) (d f32x4 zero))
        (while (<= (+ i 16) end)
          (let ((u f32x4 (load-v128-f32 x i)) (v f32x4 (load-v128-f32 x (+ i 4)))
                (w f32x4 (load-v128-f32 x (+ i 8))) (y f32x4 (load-v128-f32 x (+ i 12))))
            (set! a (v128-f32x4-add a (v128-f32x4-mul u u)))
            (set! b (v128-f32x4-add b (v128-f32x4-mul v v)))
            (set! c (v128-f32x4-add c (v128-f32x4-mul w w)))
            (set! d (v128-f32x4-add d (v128-f32x4-mul y y))))
          (set! i (+ i 16)))
        (while (< i end)
          (let ((u f32x4 (load-v128-f32 x i)))
            (set! a (v128-f32x4-add a (v128-f32x4-mul u u))))
          (set! i (+ i 4)))
        (let ((s f32 (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add a b) (v128-f32x4-add c d)))))
          (cond
            ((and (= (f32-ge s 1.0e-30) 1) (= (f32-le s 3.4028234663852886e38) 1))
             (set! bad-run 0)
             (set! sum (f64+ sum (f32->f64 s))))
            ((or (= (f32-ne s 0.0) 1) (!= (call-leaf optim-nonzero x start end) 0))
             (set! bad-run (+ bad-run 1))
             (if (>= bad-run 2)
               (return (f64+ sum (call-leaf optim-square-scalar x start n))))
             (set! sum (f64+ sum (call-leaf optim-square-scalar x start end))))
            (else (set! bad-run 0))))))
    (return (f64+ sum (call-leaf optim-square-scalar x full n)))))

;; Write the squared L2 norm to a disjoint f64 cell. Empty input writes +0.
(def v128_optim_l2_norm_sq_f32 ((x (ptr f32)) (n i64) (out (ptr f64 mut)) (simd i64)) -> i64
  (if (or (u> n 1073741824)
          (= (call-leaf optim-pair (call-leaf optim-room (ptr-addr x)) (* n 4)
                        (call-leaf optim-room (ptr-addr out)) 8) 0))
    (return -1))
  (put-f64! out 0 (if (and (= simd 1) (>= n 16))
                    (call-leaf optim-square-wide x n) (call-leaf optim-square-scalar x 0 n)))
  (return 0))

;; Multiply elements i to n by s.
(def- optim-scale-scalar ((x (ptr f32 mut)) (i i64) (n i64) (s f32)) -> i64
  (while (< i n)
    (put-f32! x i (f32* (load-f32 x i) s))
    (set! i (+ i 1)))
  (return 0))

;; The same product on 4 lanes, with a scalar tail.
(def- optim-scale-wide ((x (ptr f32 mut)) (n i64) (s f32)) -> i64
  (let ((i i64 0) (a f32x4 (v128-splat-f32 s)))
    (while (<= (+ i 8) n)
      (put-v128-f32! x i (v128-f32x4-mul (load-v128-f32 x i) a))
      (put-v128-f32! x (+ i 4) (v128-f32x4-mul (load-v128-f32 x (+ i 4)) a))
      (set! i (+ i 8)))
    (if (<= (+ i 4) n)
      (progn (put-v128-f32! x i (v128-f32x4-mul (load-v128-f32 x i) a)) (set! i (+ i 4))))
    (return (call-leaf optim-scale-scalar x i n s))))

;; Apply a finite nonnegative clip factor in place. A factor of 0 still turns infinities into NaN.
(def v128_optim_scale_inplace_f32 ((x (ptr f32 mut)) (n i64) (s f32) (simd i64)) -> i64
  (if (or (u> n 1073741824) (and (u> (f32->bits s) 0x7f7fffff) (!= (f32->bits s) 0x80000000))
          (u>= (* n 4) (call-leaf optim-room (ptr-addr x))))
    (return -1))
  (if (and (= simd 1) (>= n 4)) (return (call-leaf optim-scale-wide x n s)))
  (return (call-leaf optim-scale-scalar x 0 n s)))

;; ---- Row reductions ----

;; Left-to-right f64 sum of one row, rounded once to f32. Any NaN becomes the canonical one.
(def- optim-row-sum-from ((x (ptr f32)) (i i64) (end i64) (s f64)) -> f32
  (while (< i end)
    (set! s (f64+ s (f32->f64 (load-f32 x i))))
    (set! i (+ i 1)))
  (return (if (= (f64-eq s s) 1) (f64->f32 s) (bits->f32 0x7fc00000))))

(def- optim-row-sum ((x (ptr f32)) (i i64) (end i64)) -> f32
  (let ((a f64 0.0))
    (while (< i end)
      (set! a (f64+ a (f32->f64 (load-f32 x i))))
      (set! i (+ i 1)))
    (return (if (= (f64-eq a a) 1) (f64->f32 a) (bits->f32 0x7fc00000)))))

;; Largest square of v over whole groups. NaN may be lost here, but it always reaches the row's sum.
(def- optim-peak-square ((x (ptr f32)) (i i64) (end i64)) -> f32
  (let ((peak f32x4 (v128-splat-f32 0.0)))
    (while (< i end)
      (let ((v f32x4 (load-v128-f32 x i)))
        (set! peak (v128-f32x4-max peak (v128-f32x4-mul v v))))
      (set! i (+ i 4)))
    (return (v128-reduce-max-f32 peak))))

;; Largest power of two not above the root of a square. Rounded squares keep their order and even
;; powers of two are exact, so this is also the binade of the value that was squared.
(def- optim-binade ((sq f32)) -> f64
  (return (bits->f64 (bit-and (f64->bits (f64-sqrt (f32->f64 sq))) 0x7ff0000000000000))))

;; The scalar sum, computed 4 lanes at a time and returned only if it provably rounds to the same f32.
;;
;; Let U be the unit below, a power of two, and let every |v| <= 4U. The biases 768U and 768U * 2^-17 round v to a
;; multiple h of 2^-14 U and the rest to a multiple m of 2^-31 U, with a last residual |r| <= 2^-32 U. All these
;; subtractions are exact. In a block of 128 values, |h| sums to at most 2^24 of its steps and so does |m|, so both
;; f32 sums are exact, and h + m is exact in f64. The f32 sum of r passes at most 34 additions, an error below
;; 4.3 * n * u * U for n columns and u = 2^-53. Let P be the largest |sum| after any block and R = 128 * max|v| + U.
;; Each block adds two f64 roundings and each of the last 3 values adds one. For n >= 512 they total less than
;; 0.06 * n * u * (P + R). The scalar sum's prefixes are within P + R too, so its own error is below
;; 1.01 * n * u * (P + R). All this is less than err = 2 * n * u * (P + 128 * max|v| + 4U), which leaves room for
;; rounding err itself. At most 2^26 columns keep the error of any prefix below U, as R assumes.
;;
;; If every |v| >= 2^-25 U, then every value and residual is a multiple of q = 2^-23 * binade(min|v|), all f32 sums of
;; residuals are exact, and P + R <= 2^52 * q makes both f64 sums exact. Then err is 0, which also settles ties.
;; While a prefix stays exact, we checkpoint (exact-end, exact-sum) every 4096 elements so a late-cancellation
;; or scale-jump fallback resumes via optim-row-sum-from without replaying the certified prefix. At 4096 elements, if no
;; prefix stayed exact, peak > 0, and |sum| <= 4096 * 2^-52 * span (early cancellation), exit early to scalar.
;; Rows with a zero or tiny value in the first 4096 columns that fail final certification with a larger residual
;; or a late scale jump take a full double pass (~0.64x-0.68x scalar) so ordinary rows pay no per-lane zero mask.
;; U comes from the first block, with room for 4 times its largest value.
;;
;; A row of zeros has err > 0 and cannot pass the last comparison. The same pass collects the OR of all magnitude bits
;; in seen, so such a row returns +0 without a second pass. Nonzero values whose squares and sum are all 0 still get
;; the scalar loop.
(def- optim-row-sum-wide ((x (ptr f32)) (start i64) (end i64)) -> (values f32 i64)
  (let ((first f32 (call-leaf optim-peak-square x start (+ start 128))))
    (if (or (= (f32-le first 1.0e30) 0)
            (and (= (f32-eq first 0.0) 1) (!= (call-leaf optim-nonzero x start (+ start 128)) 0)))
      (return (values (call-leaf optim-row-sum x start end) 0)))
    (let* ((unit f64 (f64-max 8.673617379884035e-19 (f64* 2.0 (call-leaf optim-binade first))))
           (i i64 start) (full i64 (+ start (bit-and (- end start) -4))) (sum f64 0.0) (reach f64 0.0)
           (exact i64 1) (exact-end i64 start) (exact-sum f64 0.0)
           (cap f64 (f64* 16.0 (f64* unit unit)))
           (zero f32x4 (v128-splat-f32 0.0))
           (peak f32x4 zero) (least f32x4 (v128-splat-f32 1.0e30))
           (seen u8x16 (v128-splat-u8 0))
           (grid f32x4 (v128-splat-f32 (f64->f32 (f64* 768.0 unit))))
           (fine f32x4 (v128-splat-f32 (f64->f32 (f64* 0.005859375 unit)))))
      (while (< i full)
        (let ((stop i64 (if (< (- full i) 128) full (+ i 128))) (hi f32x4 zero) (mid f32x4 zero) (lo f32x4 zero))
          (while (< i stop)
            (let* ((v f32x4 (load-v128-f32 x i))
                   (h f32x4 (v128-f32x4-sub (v128-f32x4-add v grid) grid))
                   (r f32x4 (v128-f32x4-sub v h))
                   (m f32x4 (v128-f32x4-sub (v128-f32x4-add r fine) fine))
                   (sq f32x4 (v128-f32x4-mul v v)))
              (set! hi (v128-f32x4-add hi h))
              (set! mid (v128-f32x4-add mid m))
              (set! lo (v128-f32x4-add lo (v128-f32x4-sub r m)))
              (set! peak (v128-f32x4-max peak sq))
              (set! least (v128-f32x4-min least sq))
              (set! seen (v128-u8x16-or seen (load-v128-u8 x i))))
            (set! i (+ i 4)))
          (set! sum (f64+ sum (f64+ (f64+ (f32->f64 (v128-reduce-add-f32 hi)) (f32->f64 (v128-reduce-add-f32 mid)))
                                    (f32->f64 (v128-reduce-add-f32 lo)))))
          (set! reach (f64-max reach (f64-abs sum)))
          (let ((ptop f64 (f32->f64 (v128-reduce-max-f32 peak))))
            (if (= (f64-le ptop cap) 0)
              (return (values (call-leaf optim-row-sum-from x exact-end end exact-sum) 0)))
            (if (and (= (bit-and (- i start) 4095) 0) (= exact 1) (= (f64-gt ptop 0.0) 1))
              (let* ((lmin f64 (f32->f64 (v128-reduce-min-f32 least)))
                     (span f64 (f64+ reach (f64+ (f64* 128.0 (f64-sqrt ptop)) (f64* unit 4.0))))
                     (lroot f64 (f64-sqrt lmin)))
                (if (and (= (f64-ge lroot (f64* unit 2.98023223876953125e-8)) 1)
                         (= (f64-le span (f64* 268435456.0 lroot)) 1))
                  (progn (set! exact-end i) (set! exact-sum sum))
                  (progn
                    (set! exact 0)
                    (if (and (= (- i start) 4096) (= (f64-le (f64-abs sum) (f64* 9.094947017729282e-13 span)) 1))
                      (return (values (call-leaf optim-row-sum-from x start end 0.0) 0))))))))))
      (while (< i end)
        (let* ((s f32 (load-f32 x i)) (sq f32 (f32* s s)))
          (set! peak (v128-f32x4-max peak (v128-splat-f32 sq)))
          (set! least (v128-f32x4-min least (v128-splat-f32 sq)))
          (set! sum (f64+ sum (f32->f64 s)))
          (set! reach (f64-max reach (f64-abs sum))))
        (set! i (+ i 1)))
      (let* ((top f32 (v128-reduce-max-f32 peak)) (bits i32x4 (v128-i32x4-shl seen 1))
             (half i16x8 (v128-pack-i32->i16 bits bits)))
        (if (and (= (f64-le (f32->f64 top) cap) 1) (= (f64-eq sum sum) 1))
          (let* ((binade f64 (bits->f64 (bit-and (f64->bits (f64-sqrt (f32->f64 (v128-reduce-min-f32 least)))) 0x7ff0000000000000)))
                 (span f64 (f64+ reach (f64+ (f64* 128.0 (f64-sqrt (f32->f64 top))) (f64* 4.0 unit))))
                 (err f64 (if (and (= (f32-gt top 0.0) 1)
                                   (= (f64-ge binade (f64* 2.98023223876953125e-8 unit)) 1)
                                   (= (f64-le span (f64* binade 536870912.0)) 1))
                            0.0
                            (f64* (f64* (i64->f64 (- end start)) 2.220446049250313e-16) span)))
                 (below f32 (f64->f32 (f64- sum err))) (above f32 (f64->f32 (f64+ sum err))))
            (if (= (f32->bits below) (f32->bits above)) (return (values below 1)))
            (if (and (= (f32-eq top 0.0) 1) (= (f64-eq sum 0.0) 1) (= (v128-extract-i32 half 0) 0) (= (v128-extract-i32 half 1) 0))
              (return (values 0.0 1))))))
      (return (values (call-leaf optim-row-sum-from x exact-end end exact-sum) 0)))))
;; Extreme of one row (op 1 max, 2 min). Any NaN gives the canonical NaN. On a tie of signed zeros,
;; max prefers +0 and min prefers -0, wherever they are.
(def- optim-row-extreme ((x (ptr f32)) (i i64) (end i64) (op i64)) -> f32
  (let ((a f32 (bits->f32 (if (= op 1) 0xff800000 0x7f800000))))
    (while (< i end)
      (let ((v f32 (load-f32 x i)))
        (if (= (f32-eq v v) 0) (return (bits->f32 0x7fc00000)))
        (cond
          ;; Equal values share their bits unless they are zeros of both signs.
          ((= (f32-eq a v) 1)
           (set! a (bits->f32 (if (= op 1) (bit-and (f32->bits a) (f32->bits v))
                                (bit-or (f32->bits a) (f32->bits v))))))
          ((= op 1) (set! a (f32-max a v)))
          (else (set! a (f32-min a v)))))
      (set! i (+ i 1)))
    (return a)))

;; The same extreme in groups of 8 values. max(inf, v) is inf unless v is NaN, so a running sum of it finds every
;; NaN. An extreme of zero says that no element is beyond it, so the count of sign bits decides its sign.
(def- optim-row-extreme-wide ((x (ptr f32)) (start i64) (end i64) (op i64)) -> f32
  (let ((i i64 start) (full i64 (- end 8)) (inf f32x4 (v128-splat-f32 (bits->f32 0x7f800000)))
        (watch f32x4 (v128-splat-f32 0.0))
        (a f32x4 (load-v128-f32 x start)) (b f32x4 (load-v128-f32 x (- end 4))))
    (while (< i end)
      ;; The last group overlaps the previous one instead of reading past the row.
      (if (> i full) (set! i full))
      (let ((u f32x4 (load-v128-f32 x i)) (v f32x4 (load-v128-f32 x (+ i 4))))
        (set! watch (v128-f32x4-add watch (v128-f32x4-add (v128-f32x4-max inf u) (v128-f32x4-max inf v))))
        (if (= op 1)
          (progn (set! a (v128-f32x4-max a u)) (set! b (v128-f32x4-max b v)))
          (progn (set! a (v128-f32x4-min a u)) (set! b (v128-f32x4-min b v)))))
      (set! i (+ i 8)))
    (let ((check f32 (v128-reduce-add-f32 watch))
          (r f32 (if (= op 1) (v128-reduce-max-f32 (v128-f32x4-max a b)) (v128-reduce-min-f32 (v128-f32x4-min a b)))))
      (if (= (f32-eq check check) 0) (return (bits->f32 0x7fc00000)))
      (if (= (f32-eq r 0.0) 1) (return (call-leaf optim-zero-sign x start end op)))
      (return r))))

;; Sign of an extreme that is zero: max is -0 only if every sign bit is set, min is -0 if any is.
(def- optim-zero-sign ((x (ptr f32)) (start i64) (end i64) (op i64)) -> f32
  (let ((i i64 start) (signs i32x4 (v128-splat-i32 0)) (count i64 0))
    (while (<= (+ i 4) end)
      (set! signs (v128-i32x4-sub signs (v128-i32x4-ashr (load-v128-f32 x i) 31)))
      (set! i (+ i 4)))
    (while (< i end)
      (set! count (+ count (bit-and (shr (f32->bits (load-f32 x i)) 31) 1)))
      (set! i (+ i 1)))
    (set! count (+ count (v128-reduce-add-i32 signs)))
    (return (bits->f32 (if (if (= op 1) (= count (- end start)) (> count 0)) 0x80000000 0)))))

;; Reduce each of rows contiguous rows of cols f32 values to one f32: op 0 sum, 1 max, 2 min.
;; Zero columns give a sum of +0 and leave the output of max and min unchanged.
(def v128_optim_reduce_rows_f32 ((x (ptr f32)) (out (ptr f32 mut)) (rows i64) (cols i64) (op i64) (simd i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> op 2)) (return -1))
  (let ((n i64 (* rows cols)))
    (if (or (> n 1073741824)
            (= (call-leaf optim-pair (call-leaf optim-room (ptr-addr x)) (* n 4)
                          (call-leaf optim-room (ptr-addr out)) (* rows 4)) 0)) (return -1)))
  (if (and (= cols 0) (!= op 0)) (return 0))
  (let ((row i64 0) (start i64 0) (bad-run i64 0)
        (wide i64 (if (and (= simd 1) (>= cols 24) (or (!= op 0) (and (>= cols 512) (<= cols 67108864)))) 1 0)))
    (while (< row rows)
      (let ((end i64 (+ start cols)))
        (if (and (= op 0) (= wide 1))
          (let-mv ((res f32) (used i64)) (call-leaf optim-row-sum-wide x start end)
            (put-f32! out row res)
            (if (= used 1)
              (set! bad-run 0)
              (progn
                (set! bad-run (+ bad-run 1))
                (if (>= bad-run 2) (set! wide 0)))))
          (put-f32! out row
            (if (= op 0)
              (call-leaf optim-row-sum x start end)
              (if (= wide 1) (call-leaf optim-row-extreme-wide x start end op)
                (call-leaf optim-row-extreme x start end op)))))
        (set! start end))
      (set! row (+ row 1)))
    (return 0)))
))

;; The room of an address is one more than the number of bytes from it to the end of the address
;; space, or 0 for null. x86-64 uses all 64 bits, and a span may not wrap.
(def v128-optim-x64-room ()
  '((def- optim-room ((p u64)) -> u64 (return (- 0 p)))))

;; AArch64 ignores the top byte of an address (TBI), so only the low 56 bits count.
(def v128-optim-a64-room ()
  '((def- optim-room ((p u64)) -> u64
      (let ((a u64 (bit-and p 0x00ffffffffffffff)))
        (return (if (= a 0) 0 (- 0x0100000000000001 a)))))))

;; Complete module for x86-64-linux and x86-64-none.
(def v128-optim-x64 () (append (v128-optim-kernels) (v128-optim-x64-room)))

;; Complete module for aarch64-linux and aarch64-none.
(def v128-optim-a64 () (append (v128-optim-kernels) (v128-optim-a64-room)))
