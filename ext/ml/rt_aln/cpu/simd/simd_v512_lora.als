;;; Freestanding f32 training leaves for x86-64 ELF, built with --allow-fp-simd.
;;; The public C ABI borrows contiguous arrays (row-major for matrices). Dimensions are in
;;; elements and at most 2^30. Epsilon must be positive and finite. Callers supply
;;; non-null pointers even for empty shapes and are responsible for the backing lengths.
;;; Outputs must not overlap an input or each other; read-only inputs may alias. Bad
;;; arguments return -1 before any write; valid empty calls return 0 without writing.
;;; Linux honors ALIEN_NO_AVX512=1 when this module first probes the CPU. The fallback uses
;;; baseline scalar FP; neither path allocates heap memory or calls libc.

;; Checks two unsigned half-open byte ranges: 1 for overlap, 0 for disjoint, -1 for wrap.
(def v512_lora_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (u< ae a) (u< be b)) (return -1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (and (u< a be) (u< b ae)) 1 0))))

;; Reports the exact CPU/OS dispatch predicate used by the three entry points.
(def v512_lora_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Tests that epsilon is positive and finite without raising on a NaN argument.
(def- valid-eps ((eps f32)) -> i64
  (let ((bits i64 (f32->bits eps)))
    (return (if (and (> bits 0) (< bits 0x7f800000)) 1 0))))

;; Rescales whole vectors, then masks the scale too: even Inf times a padded zero is invalid.
(def- dora-wide ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32))
  -> i64 (attrs avx512)
  (local-buf bits 4)
  (let ((r i64 0) (base i64 0) (full i64 (bit-and cols -16)) (k i64 (- (shl 1 (bit-and cols 15)) 1)))
    (while (< r rows)
      (put-u32! bits 0 (bit-and (f32->bits (f32/ (load-f32 mag r) (f32+ (load-f32 norm r) eps))) 0xffffffff))
      (let ((scale f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
            (i i64 base) (end i64 (+ base full)))
        (while (< i end)
          (v512-storeu-f32! out i (v512-mul-f32 scale (v512-loadu-f32 x i)))
          (set! i (+ i 16)))
        (if (!= k 0)
          (v512-mask-storeu-f32! k out i
            (v512-mul-f32 (v512-maskz-mov-f32 k scale) (v512-maskz-loadu-f32 k x i)))))
      (set! base (+ base cols))
      (set! r (+ r 1))))
  (return 0))

;; Baseline row rescale with the same f32 scale as the vector arm.
(def- dora-scalar ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32)) (eps f32))
  -> i64
  (let ((r i64 0) (i i64 0))
    (while (< r rows)
      (let ((scale f32 (f32/ (load-f32 mag r) (f32+ (load-f32 norm r) eps))) (end i64 (+ i cols)))
        (while (< i end)
          (put-f32! out i (f32* scale (load-f32 x i)))
          (set! i (+ i 1))))
      (set! r (+ r 1))))
  (return 0))

;; out[r,c] = x[r,c] * (mag[r] / (norm[r] + eps)). Learned mag may be negative.
(def v512_dora_rescale_f32 ((rows i64) (cols i64) (out (ptr f32 mut)) (x (ptr f32)) (mag (ptr f32)) (norm (ptr f32))
                            (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? out) (ptr-null? x) (ptr-null? mag) (ptr-null? norm)
          (= (call-leaf valid-eps eps) 0))
    (return -1))
  (let ((span u64 (* (* rows cols) 4)) (row-span u64 (* rows 4)) (o u64 (ptr-addr out)))
    (if (or (!= (call-leaf v512_lora_check_overlap o span (ptr-addr x) span) 0)
            (!= (call-leaf v512_lora_check_overlap o span (ptr-addr mag) row-span) 0)
            (!= (call-leaf v512_lora_check_overlap o span (ptr-addr norm) row-span) 0))
      (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (cpu-has-avx512) (return (call-leaf dora-wide rows cols out x mag norm eps)))
  (return (call-leaf dora-scalar rows cols out x mag norm eps)))

;; Computes both SwiGLU gradients from one load of each operand. The four mask-zero
;; inputs make every inactive intermediate finite, including (1 - sig).
(def- swiglu-wide ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32))
                   (sig (ptr f32))) -> i64 (attrs avx512)
  (let ((i i64 0) (one f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000))))
    (while (<= (+ i 16) n)
      (let* ((d f32x16 (v512-loadu-f32 dout i)) (v f32x16 (v512-loadu-f32 g i)) (s f32x16 (v512-loadu-f32 sig i))
             (deriv f32x16 (v512-fmadd-f32 (v512-mul-f32 v s) (v512-sub-f32 one s) s)))
        (v512-storeu-f32! dg i (v512-mul-f32 (v512-mul-f32 d (v512-loadu-f32 u i)) deriv))
        (v512-storeu-f32! du i (v512-mul-f32 (v512-mul-f32 d v) s)))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1)) (d f32x16 (v512-maskz-loadu-f32 k dout i))
             (v f32x16 (v512-maskz-loadu-f32 k g i)) (s f32x16 (v512-maskz-loadu-f32 k sig i))
             (deriv f32x16 (v512-fmadd-f32 (v512-mul-f32 v s) (v512-sub-f32 one s) s)))
        (v512-mask-storeu-f32! k dg i (v512-mul-f32 (v512-mul-f32 d (v512-maskz-loadu-f32 k u i)) deriv))
        (v512-mask-storeu-f32! k du i (v512-mul-f32 (v512-mul-f32 d v) s)))))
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
(def v512_swiglu_bwd_f32 ((n i64) (dg (ptr f32 mut)) (du (ptr f32 mut)) (dout (ptr f32)) (g (ptr f32)) (u (ptr f32))
                         (sig (ptr f32))) -> i64
  (if (or (u> n 1073741824) (ptr-null? dg) (ptr-null? du) (ptr-null? dout) (ptr-null? g) (ptr-null? u) (ptr-null? sig))
    (return -1))
  (let ((b u64 (* n 4)) (a u64 (ptr-addr dg)) (c u64 (ptr-addr du)))
    (if (or (!= (call-leaf v512_lora_check_overlap a b c b) 0)
            (!= (call-leaf v512_lora_check_overlap a b (ptr-addr dout) b) 0)
            (!= (call-leaf v512_lora_check_overlap a b (ptr-addr g) b) 0)
            (!= (call-leaf v512_lora_check_overlap a b (ptr-addr u) b) 0)
            (!= (call-leaf v512_lora_check_overlap a b (ptr-addr sig) b) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr dout) b) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr g) b) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr u) b) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr sig) b) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf swiglu-wide n dg du dout g u sig)))
  (return (call-leaf swiglu-scalar n dg du dout g u sig)))

;; Baseline two-pass RMSNorm backward. The two row totals are widened and dw is
;; accumulated in row order, starting from zero rather than the incoming buffer.
(def- rms-scalar ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                  (w (ptr f32)) (eps f32)) -> i64
  (let ((j i64 0) (r i64 0) (base i64 0) (n f64 (i64->f64 cols)))
    (while (< j cols)
      (put-f32! dw j 0.0)
      (set! j (+ j 1)))
    (while (< r rows)
      (let ((sq f64 0.0) (dot f64 0.0))
        (set! j 0)
        (while (< j cols)
          (let* ((i i64 (+ base j)) (v f64 (f32->f64 (load-f32 x i)))
                 (q f64 (f64* (f32->f64 (load-f32 dy i)) (f32->f64 (load-f32 w j)))))
            (set! sq (f64+ sq (f64* v v)))
            (set! dot (f64+ dot (f64* v q))))
          (set! j (+ j 1)))
        (let* ((scale f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sq n) (f32->f64 eps)))))
               (inv f32 (f64->f32 scale)) (proj f32 (f64->f32 (f64* (f64/ dot n) scale))))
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

;; Recomputes difficult row moments in scalar order, outside the vector hot loop.
;; Returns the rms-scalar factors packed as scale bits (low half) and projection bits (high).
(def- rms-row-exact ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))
                     (eps f32)) -> i64
  (let ((j i64 0) (sq f64 0.0) (dot f64 0.0) (n f64 (i64->f64 cols)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (v f64 (f32->f64 (load-f32 x i)))
             (q f64 (f64* (f32->f64 (load-f32 dy i)) (f32->f64 (load-f32 w j)))))
        (set! sq (f64+ sq (f64* v v)))
        (set! dot (f64+ dot (f64* v q))))
      (set! j (+ j 1)))
    (let ((scale f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sq n) (f32->f64 eps))))))
      (return (bit-or (bit-and (f32->bits (f64->f32 scale)) 0xffffffff)
                      (shl (f32->bits (f64->f32 (f64* (f64/ dot n) scale))) 32))))))

;; Returns 1 when every |x| and |dy*w| in the row is below 2^50. Exponent-only maxima see
;; Inf and NaN as large without raising a flag, so no later sum can overflow or see one.
(def- rms-row-screen ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))) -> i64 (attrs avx512)
  (let ((j i64 0) (full i64 (bit-and cols -16)) (k i64 (- (shl 1 (bit-and cols 15)) 1))
        (top f32x16 (v512-setzero-f32)) (expmask v512 (v512-set1-i32 0x7f800000)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (m i64 (if (< j full) 65535 k))
             (q f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 m dy i) (v512-maskz-loadu-f32 m w j))))
        (set! top (v512-max-f32 top (v512-cast-i512->f32
          (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 m x i)) expmask))))
        (set! top (v512-max-f32 top (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 q) expmask)))))
      (set! j (+ j 16)))
    (return (f32-lt (v512-reduce-max-f32 top) 1125899906842624.0))))

;; Row moments of a screened row. dot is a double-word f32 sum (TwoProduct and TwoSum), so signed
;; rows stay here. Returns the packed factors when the error bound holds, else 0.
(def- rms-row-fast ((cols i64) (base i64) (dy (ptr f32)) (x (ptr f32)) (w (ptr f32))
                    (eps f32)) -> i64 (attrs avx512)
  (local-buf lane 64)
  (let ((j i64 0) (full i64 (bit-and cols -16)) (k i64 (- (shl 1 (bit-and cols 15)) 1))
        (vsq f32x16 (v512-setzero-f32)) (sqc f32x16 (v512-setzero-f32))
        (hi f32x16 (v512-setzero-f32)) (lo f32x16 (v512-setzero-f32)) (vabs f32x16 (v512-setzero-f32))
        (absmask v512 (v512-set1-i32 0x7fffffff)) (sign v512 (v512-set1-i32 0x80000000)))
    (while (< j cols)
      (let* ((i i64 (+ base j)) (m i64 (if (< j full) 65535 k))
             (v f32x16 (v512-maskz-loadu-f32 m x i)) (d f32x16 (v512-maskz-loadu-f32 m dy i))
             (g f32x16 (v512-maskz-loadu-f32 m w j)) (q f32x16 (v512-mul-f32 d g))
             (nq f32x16 (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 q) sign)))
             (qe f32x16 (v512-fmadd-f32 d g nq)) (p f32x16 (v512-mul-f32 q v))
             (np f32x16 (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 p) sign)))
             (r f32x16 (v512-fmadd-f32 qe v (v512-fmadd-f32 q v np)))
             (top f32x16 (v512-add-f32 hi p)) (z f32x16 (v512-sub-f32 top hi)))
        (set! lo (v512-add-f32 lo (v512-add-f32 r
          (v512-add-f32 (v512-sub-f32 hi (v512-sub-f32 top z)) (v512-sub-f32 p z)))))
        (set! hi top)
        (set! vabs (v512-add-f32 vabs (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 p) absmask))))
        (let* ((y f32x16 (v512-sub-f32 (v512-mul-f32 v v) sqc)) (u f32x16 (v512-add-f32 vsq y)))
          (set! sqc (v512-sub-f32 (v512-sub-f32 u vsq) y))
          (set! vsq u)))
      (set! j (+ j 16)))
    (let* ((sum f32x16 (v512-add-f32 hi lo)) (sq f32 (v512-reduce-add-f32 vsq)) (dot f32 (v512-reduce-add-f32 sum))
           (lanes f32 (v512-reduce-add-f32
                        (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 sum) absmask))))
           (adot f32 (v512-reduce-add-f32 vabs)) (n f32 (i64->f32 cols))
           (c f32 (f32* (f32+ (f32* n 0.0625) 5.0) 1.1920928955078125e-7)))
      ;; With u = 2^-24 and m lane steps the f32 lane tree loses at most 8u*sum|lane|. When that is
      ;; too much for a signed row, add the 16 high words in f64 instead of rescanning the row.
      (if (= (f32-le (f32* lanes 4.76837158203125e-7) (f32* (f32-abs dot) 5.0e-6)) 0)
        (let ((tail f64 (f32->f64 (v512-reduce-add-f32 lo))))
          (v512-storeu-f32! lane 0 hi)
          (let ((a f64 (f64+ (f64+ (f32->f64 (load-f32 lane 0)) (f32->f64 (load-f32 lane 4)))
                         (f64+ (f32->f64 (load-f32 lane 8)) (f32->f64 (load-f32 lane 12)))))
                (b f64 (f64+ (f64+ (f32->f64 (load-f32 lane 16)) (f32->f64 (load-f32 lane 20)))
                         (f64+ (f32->f64 (load-f32 lane 24)) (f32->f64 (load-f32 lane 28)))))
                (e f64 (f64+ (f64+ (f32->f64 (load-f32 lane 32)) (f32->f64 (load-f32 lane 36)))
                         (f64+ (f32->f64 (load-f32 lane 40)) (f32->f64 (load-f32 lane 44)))))
                (h f64 (f64+ (f64+ (f32->f64 (load-f32 lane 48)) (f32->f64 (load-f32 lane 52)))
                         (f64+ (f32->f64 (load-f32 lane 56)) (f32->f64 (load-f32 lane 60))))))
            (set! dot (f64->f32 (f64+ (f64+ (f64+ a b) (f64+ e h)) tail))))))
      ;; The double-word sum loses at most 4(m+4)^2 u^2*sum|term|. Underflow adds under 2^-78,
      ;; hence the 2^-60 floor.
      (if (or (= (f32-ge sq 7.703719777548943e-34) 0) (= (f32-ge (f32-abs dot) 8.673617379884035e-19) 0)
              (= (f32-le (f32* (f32* c c) adot) (f32* (f32-abs dot) 5.0e-6)) 0))
        (return 0))
      (let ((scale f32 (f32/ 1.0 (f32-sqrt (f32+ (f32/ sq n) eps)))))
        (return (bit-or (bit-and (f32->bits scale) 0xffffffff) (shl (f32->bits (f32* (f32/ dot n) scale)) 32)))))))

;; Vector backward pass. A row whose moments cannot be certified in f32 (extreme range, strong
;; cancellation or more than 2^20 columns) takes them from the scalar f64 leaf instead.
(def- rms-wide ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                (w (ptr f32)) (eps f32)) -> i64
  (attrs avx512)
  (local-buf bits 8)
  (let ((full i64 (bit-and cols -16))
        (k i64 (- (shl 1 (bit-and cols 15)) 1))
        (j i64 0)
        (r i64 0)
        (base i64 0))
    (while (< j full)
      (v512-storeu-f32! dw j (v512-setzero-f32))
      (set! j (+ j 16)))
    (if (!= k 0) (v512-mask-storeu-f32! k dw j (v512-setzero-f32)))
    (while (< r rows)
      (let ((pair i64 0))
        (if (<= cols 1048576)
          (if (!= (call-leaf rms-row-screen cols base dy x w) 0)
            (set! pair (call-leaf rms-row-fast cols base dy x w eps))))
        (if (= pair 0) (set! pair (call-leaf rms-row-exact cols base dy x w eps)))
        (put-u32! bits 0 (bit-and pair 0xffffffff))
        (put-u32! bits 4 (shr pair 32))
        (let ((inv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
              (proj f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 4)))))
          (set! j 0)
          (while (< j full)
            (let* ((i i64 (+ base j)) (v f32x16 (v512-loadu-f32 x i)) (d f32x16 (v512-loadu-f32 dy i))
                   (q f32x16 (v512-mul-f32 d (v512-loadu-f32 w j))) (h f32x16 (v512-mul-f32 inv v)))
              (v512-storeu-f32! dx i (v512-mul-f32 inv (v512-sub-f32 q (v512-mul-f32 proj h))))
              (v512-storeu-f32! dw j (v512-fmadd-f32 d h (v512-loadu-f32 dw j))))
            (set! j (+ j 16)))
          (if (!= k 0)
            (let* ((i i64 (+ base j)) (v f32x16 (v512-maskz-loadu-f32 k x i))
                   (d f32x16 (v512-maskz-loadu-f32 k dy i)) (q f32x16 (v512-mul-f32 d (v512-maskz-loadu-f32 k w j)))
                   (ri f32x16 (v512-maskz-mov-f32 k inv)) (rp f32x16 (v512-maskz-mov-f32 k proj))
                   (h f32x16 (v512-mul-f32 ri v)))
              (v512-mask-storeu-f32! k dx i (v512-mul-f32 ri (v512-sub-f32 q (v512-mul-f32 rp h))))
              (v512-mask-storeu-f32! k dw j (v512-fmadd-f32 d h (v512-maskz-loadu-f32 k dw j)))))))
      (set! base (+ base cols))
      (set! r (+ r 1))))
  (return 0))

;; With m = mean(x*x) + eps and q = dy*w, dx = (q - x*mean(x*q)/m)/sqrt(m).
;; Overwrites dw with sum_rows(dy*x/sqrt(m)); f32 intermediates obey IEEE range limits.
(def v512_rmsnorm_bwd_f32 ((rows i64) (cols i64) (dx (ptr f32 mut)) (dw (ptr f32 mut)) (dy (ptr f32)) (x (ptr f32))
                          (w (ptr f32)) (eps f32)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (ptr-null? dx) (ptr-null? dw) (ptr-null? dy) (ptr-null? x)
          (ptr-null? w) (= (call-leaf valid-eps eps) 0))
    (return -1))
  (let ((span u64 (* (* rows cols) 4)) (b u64 (* cols 4)) (a u64 (ptr-addr dx)) (c u64 (ptr-addr dw)))
    (if (or (!= (call-leaf v512_lora_check_overlap a span c b) 0)
            (!= (call-leaf v512_lora_check_overlap a span (ptr-addr dy) span) 0)
            (!= (call-leaf v512_lora_check_overlap a span (ptr-addr x) span) 0)
            (!= (call-leaf v512_lora_check_overlap a span (ptr-addr w) b) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr dy) span) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr x) span) 0)
            (!= (call-leaf v512_lora_check_overlap c b (ptr-addr w) b) 0))
      (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (if (cpu-has-avx512) (return (call-leaf rms-wide rows cols dx dw dy x w eps)))
  (return (call-leaf rms-scalar rows cols dx dw dy x w eps)))
