;;; Freestanding four-lane SSE2 / AArch64 NEON-v2 training leaves.
;;; Build with --allow-fp-simd --verify-ir, without mutable static storage.
;;; Contiguous borrowed f32 arrays, row-major matrices, dimensions in [0, 2^30].
;;; Callers provide non-null live backing spans even for empty shapes. Outputs
;;; must be disjoint from every input and each other; read-only inputs may alias.
;;; Invalid arguments return -1 before writing; valid calls return 0. Empty
;;; shapes preserve outputs, but every declared nonempty span is checked first.
;;; Baseline SIMD needs no CPU probe. init is stateless and ignores off; a host
;;; honoring ALIEN_NO_SIMD=1 selects a scalar sibling with has_simd returning 0.
;;; Under round-to-nearest with gradual underflow, finite training operands of
;;; magnitude <= 1e6, saved sig in [0,1], norm >= 0 and 1e-6 <= eps <= 1e6
;;; raise no INVALID, DIVBYZERO or OVERFLOW. This is not an all-finite guarantee:
;;; extreme intermediates may raise flags, and signaling NaNs may trap.
;;; RMSNorm sums row moments in IEEE f64, not in arbitrary precision, and does
;;; not bound the relative error of a cancelled dx.
;;; RMSNorm cannot be split by columns. Row-parallel callers supply per-thread
;;; dw and reduce those buffers afterward; each call overwrites its own dw.

;; Baseline SSE2 and NEON have no mutable feature word or initialization race.
(def v128_lora_init ((off i64)) -> i64 (return 0))

;; Describes this object, not a process-wide environment variable.
(def v128_lora_has_simd () -> i64 (return 1))

;; Unsigned half-open byte ranges; reject either endpoint wrapping, even when
;; the other range is empty. An endpoint of 2^64 is not representable.
(def v128_lora_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (u< ae a) (u< be b)) (return -1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (and (u< a be) (u< b ae)) 1 0))))

;; Bit inspection rejects even signaling NaN epsilon without an FP comparison.
(def- valid-eps ((eps f32)) -> i64
  (let ((bits i64 (f32->bits eps)))
    (return (if (and (> bits 0) (< bits 0x7f800000)) 1 0))))

;; Scale full vectors within each row, then only the real scalar tail lanes.
(def- dora-wide ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32)) -> i64
  (let ((r i64 0) (base i64 0) (full i64 (bit-and cols -4)))
    (while (< r rows)
      (let* ((s f32 (f32/ (load-f32 mag r) (f32+ (load-f32 norm r) eps)))
             (scale f32x4 (v128-splat-f32 s)) (i i64 base) (end i64 (+ base full)))
        (while (< i end)
          (put-v128-f32! out i (v128-f32x4-mul scale (load-v128-f32 x i)))
          (set! i (+ i 4)))
        (while (< i (+ base cols))
          (put-f32! out i (f32* s (load-f32 x i)))
          (set! i (+ i 1))))
      (set! base (+ base cols)) (set! r (+ r 1))))
  (return 0))

;; The small-column and forced-scalar arm uses exactly the same f32 scale.
(def- dora-scalar ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32)) -> i64
  (let ((r i64 0) (i i64 0))
    (while (< r rows)
      (let ((scale f32 (f32/ (load-f32 mag r) (f32+ (load-f32 norm r) eps))) (end i64 (+ i cols)))
        (while (< i end)
          (put-f32! out i (f32* scale (load-f32 x i)))
          (set! i (+ i 1))))
      (set! r (+ r 1))))
  (return 0))

;; out[r,c] = x[r,c] * mag[r] / (norm[r] + eps); learned mag may be negative.
(def v128_dora_rescale_f32 ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? out) (ptr-null? x) (ptr-null? mag) (ptr-null? norm)
          (= (call-leaf valid-eps eps) 0)) (return -1))
  (let ((span u64 (* (* rows cols) 4)) (row-span u64 (* rows 4)) (o u64 (ptr-addr out)))
    (if (or (!= (call-leaf v128_lora_check_overlap o span (ptr-addr x) span) 0)
            (!= (call-leaf v128_lora_check_overlap o span (ptr-addr mag) row-span) 0)
            (!= (call-leaf v128_lora_check_overlap o span (ptr-addr norm) row-span) 0)) (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (and (>= cols 4) (!= (call-leaf v128_lora_has_simd) 0))
    (return (call-leaf dora-wide rows cols out x mag norm eps)))
  (return (call-leaf dora-scalar rows cols out x mag norm eps)))

;; Explicit multiply/add avoids SSE2 versus NEON fused-rounding differences.
(def- swiglu-wide ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32)) (sig (ptr f32))) -> i64
  (let ((i i64 0) (one f32x4 (v128-splat-f32 1.0)))
    (while (<= (+ i 4) n)
      (let* ((d f32x4 (load-v128-f32 dout i)) (v f32x4 (load-v128-f32 g i)) (s f32x4 (load-v128-f32 sig i))
             (deriv f32x4 (v128-f32x4-add s (v128-f32x4-mul (v128-f32x4-mul v s) (v128-f32x4-sub one s)))))
        (put-v128-f32! dg i (v128-f32x4-mul (v128-f32x4-mul d (load-v128-f32 u i)) deriv))
        (put-v128-f32! du i (v128-f32x4-mul (v128-f32x4-mul d v) s)))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((d f32 (load-f32 dout i)) (v f32 (load-f32 g i)) (s f32 (load-f32 sig i)))
        (put-f32! dg i (f32* (f32* d (load-f32 u i)) (f32+ s (f32* (f32* v s) (f32- 1.0 s)))))
        (put-f32! du i (f32* (f32* d v) s)))
      (set! i (+ i 1))))
  (return 0))

;; Saved sigmoid is read, not recomputed from g, in both gradients.
(def- swiglu-scalar ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32)) (sig (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((d f32 (load-f32 dout i)) (v f32 (load-f32 g i)) (s f32 (load-f32 sig i)))
        (put-f32! dg i (f32* (f32* d (load-f32 u i)) (f32+ s (f32* (f32* v s) (f32- 1.0 s)))))
        (put-f32! du i (f32* (f32* d v) s)))
      (set! i (+ i 1))))
  (return 0))

;; Fused backward for y = u * g * sigmoid(g), with two disjoint outputs.
(def v128_swiglu_bwd_f32 ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32)) (sig (ptr f32))) -> i64
  (if (or (u> n 1073741824) (ptr-null? dg) (ptr-null? du) (ptr-null? dout) (ptr-null? g) (ptr-null? u) (ptr-null? sig)) (return -1))
  (let ((b u64 (* n 4)) (a u64 (ptr-addr dg)) (c u64 (ptr-addr du)))
    (if (or (!= (call-leaf v128_lora_check_overlap a b c b) 0)
            (!= (call-leaf v128_lora_check_overlap a b (ptr-addr dout) b) 0)
            (!= (call-leaf v128_lora_check_overlap a b (ptr-addr g) b) 0)
            (!= (call-leaf v128_lora_check_overlap a b (ptr-addr u) b) 0)
            (!= (call-leaf v128_lora_check_overlap a b (ptr-addr sig) b) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr dout) b) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr g) b) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr u) b) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr sig) b) 0)) (return -1)))
  (if (= n 0) (return 0))
  (if (and (>= n 4) (!= (call-leaf v128_lora_has_simd) 0)) (return (call-leaf swiglu-wide n dg du dout g u sig)))
  (return (call-leaf swiglu-scalar n dg du dout g u sig)))

;; Scalar-order IEEE f64 moments. Pack the narrowed inverse and projection.
(def- rms-row-exact ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32)) (eps f32)) -> i64
  (let ((j i64 0) (sq f64 0.0) (dot f64 0.0) (n f64 (i64->f64 cols)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (v f64 (f32->f64 (load-f32 x i)))
             (q f64 (f64* (f32->f64 (load-f32 dy i)) (f32->f64 (load-f32 w j)))))
        (set! sq (f64+ sq (f64* v v))) (set! dot (f64+ dot (f64* v q))))
      (set! j (+ j 1)))
    (let ((scale f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sq n) (f32->f64 eps))))))
      (return (bit-or (bit-and (f32->bits (f64->f32 scale)) 0xffffffff)
                     (shl (f32->bits (f64->f32 (f64* (f64/ dot n) scale))) 32))))))

;; Scalar factors and scalar pass two for cols < 4 or a scalar sibling.
(def- rms-scalar ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32)) (eps f32)) -> i64
  (let ((j i64 0) (r i64 0) (base i64 0))
    (while (< j cols) (put-f32! dw j 0.0) (set! j (+ j 1)))
    (while (< r rows)
      (let* ((pair i64 (call-leaf rms-row-exact cols base dy x w eps))
             (inv f32 (bits->f32 (bit-and pair 0xffffffff))) (proj f32 (bits->f32 (shr pair 32))))
        (set! j 0)
        (while (< j cols)
          (let* ((i i64 (+ base j)) (d f32 (load-f32 dy i)) (q f32 (f32* d (load-f32 w j))) (h f32 (f32* inv (load-f32 x i))))
            (put-f32! dx i (f32* inv (f32- q (f32* proj h))))
            (put-f32! dw j (f32+ (load-f32 dw j) (f32* d h))))
          (set! j (+ j 1))))
      (set! base (+ base cols)) (set! r (+ r 1))))
  (return 0))

;; Moments stay in scalar f64: x * dy * w usually cancels, and then f32 sums
;; can't be certified. Pass two takes four columns at a time.
(def- rms-wide ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32)) (eps f32)) -> i64
  (let ((full i64 (bit-and cols -4)) (j i64 0) (r i64 0) (base i64 0))
    (while (< j full) (put-v128-f32! dw j (v128-splat-f32 0.0)) (set! j (+ j 4)))
    (while (< j cols) (put-f32! dw j 0.0) (set! j (+ j 1)))
    (while (< r rows)
      (let ((pair i64 (call-leaf rms-row-exact cols base dy x w eps)))
        (let* ((iv f32 (bits->f32 (bit-and pair 0xffffffff))) (pv f32 (bits->f32 (shr pair 32)))
               (inv f32x4 (v128-splat-f32 iv)) (proj f32x4 (v128-splat-f32 pv)))
          (set! j 0)
          (while (< j full)
            (let* ((i i64 (+ base j)) (v f32x4 (load-v128-f32 x i)) (d f32x4 (load-v128-f32 dy i))
                   (q f32x4 (v128-f32x4-mul d (load-v128-f32 w j))) (h f32x4 (v128-f32x4-mul inv v)))
              (put-v128-f32! dx i (v128-f32x4-mul inv (v128-f32x4-sub q (v128-f32x4-mul proj h))))
              (put-v128-f32! dw j (v128-f32x4-add (load-v128-f32 dw j) (v128-f32x4-mul d h))))
            (set! j (+ j 4)))
          (while (< j cols)
            (let* ((i i64 (+ base j)) (d f32 (load-f32 dy i)) (h f32 (f32* iv (load-f32 x i))))
              (put-f32! dx i (f32* iv (f32- (f32* d (load-f32 w j)) (f32* pv h))))
              (put-f32! dw j (f32+ (load-f32 dw j) (f32* d h))))
            (set! j (+ j 1)))))
      (set! base (+ base cols)) (set! r (+ r 1))))
  (return 0))

;; With m = mean(x*x) + eps, q = dy*w: dx = (q-x*mean(x*q)/m)/sqrt(m).
;; dw is sum_rows(dy*x/sqrt(m)), accumulated in row order from zero.
(def v128_rmsnorm_bwd_f32 ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32)) (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? dx) (ptr-null? dw) (ptr-null? dy) (ptr-null? x)
          (ptr-null? w) (= (call-leaf valid-eps eps) 0)) (return -1))
  (let ((span u64 (* (* rows cols) 4)) (b u64 (* cols 4)) (a u64 (ptr-addr dx)) (c u64 (ptr-addr dw)))
    (if (or (!= (call-leaf v128_lora_check_overlap a span c b) 0)
            (!= (call-leaf v128_lora_check_overlap a span (ptr-addr dy) span) 0)
            (!= (call-leaf v128_lora_check_overlap a span (ptr-addr x) span) 0)
            (!= (call-leaf v128_lora_check_overlap a span (ptr-addr w) b) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr dy) span) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr x) span) 0)
            (!= (call-leaf v128_lora_check_overlap c b (ptr-addr w) b) 0)) (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (and (>= cols 4) (!= (call-leaf v128_lora_has_simd) 0)) (return (call-leaf rms-wide rows cols dx dw dy x w eps)))
  (return (call-leaf rms-scalar rows cols dx dw dy x w eps)))
