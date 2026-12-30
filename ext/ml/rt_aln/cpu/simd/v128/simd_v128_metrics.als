;;; ML metrics kernels with portable four-lane v128 triplet loss.
;;; BCE, KL and focal evaluate f64 transcendentals in one scalar
;;; implementation in both modes, because that lane work dominates any
;;; four-lane saving. Triplet distances use genuine 4-lane v128 arithmetic
;;; where it wins, with the exact f64 row as the small-width and retry path.
;;;
;;; Build with --allow-fp-simd --verify-ir and exactly one address model:
;;; --quoted-def v128-metrics-x64 for x86-64, or --quoted-def
;;; v128-metrics-a64 for AArch64. The compiler can't check that choice
;;; against --target, so a wrong wrapper silently builds the other address
;;; model: the x86-64 model on AArch64 would accept tagged nulls and ends
;;; past 2^56, while the AArch64 model on x86-64 would reject legitimate
;;; high addresses. No allocation, feature word or libc is used.
;;;
;;; ABI: every kernel returns 0 on success and -1 on invalid input (no
;;; writes). v128_metrics_has_simd and v128_metrics_check_overlap stay
;;; predicates. Valid empty work leaves outputs alone. Dimensions are in
;;; [0, 2^30]. Read-only buffers may alias; each output must be disjoint
;;; from all other operands. The caller supplies live memory for every
;;; nonempty declared span. BCE and KL reduce to one f64, focal writes n
;;; f64s, triplet writes rows f64s, and BCE gradients are f32. Focal
;;; invalid targets yield a quiet NaN in that lane. The kernels assume
;;; round-to-nearest and gradual underflow.
;;;
;;; Address model: every address is untagged before validation. x86-64 keeps
;;; the full 64 bits; AArch64 clears the top byte (TBI), so a tagged null is
;;; still null and an untagged end must not pass 2^56, in the kernels and in
;;; v128_metrics_check_overlap alike. The original (possibly tagged)
;;; pointers are preserved for access, because only validation untags.
;;;
;;; KL and NaNs: quiet NaNs propagate as quiet NaNs and don't raise
;;; FE_INVALID. KL checks both log-probabilities: p > 0 or q > 0 yields a
;;; quiet NaN, and a NaN in either input propagates even when exp(p) is 0.
;;; Positive inputs aren't exponentiated, so they can't raise FE_OVERFLOW.
;;; A true signaling NaN still traps when the scalar code widens it.
;;;
;;; Triplet dispatch and accuracy: widths below 64 or above 1024 run the
;;; f64 row, so small and oversized widths never pay for vector setup. In
;;; range, an integer pre-scan with three independent peak accumulators
;;; routes any row with a NaN, an infinity or a magnitude past about 5e15 to
;;; that same f64 row before any vector floating-point work. Accepted blocks
;;; use three independent compensated (Kahan) 4-lane f32 accumulator sets,
;;; and the tail stays in f64. With rp and rn the wide distances, the explicit
;;; wide-versus-scalar bound is err = 2.5e-7 * (rp + rn) + 3e-16 * margin.
;;; Each squared sum carries at most seven f32 unit roundoffs, counting the
;;; rounded difference twice through its square, the square itself, two for
;;; compensated summation and two for merging the sets; the lanes merge in
;;; f64, the square root halves the count, and the coefficient keeps slack
;;; over it. A squared sum below 1e-25 retries in f64 unless the sum is zero
;;; and an integer bit scan proves that every vector-block operand pair is
;;; bit-identical (the f64 tail of a zero sum is already exact, while a
;;; signed-zero mismatch simply retries). Exact zero distances therefore stay
;;; on the wide path, but squares that underflowed or nearly did don't get
;;; mistaken for them.
;;;
;;; The remaining retry rule is relative, because an absolute cutoff would
;;; discard healthy large rows. A loss at or below -err is an exact zero. A
;;; loss in (-err, err] retries, since the hinge sign itself isn't settled,
;;; and so does a positive loss with err > 1e-5 + 1e-4 * loss, since
;;; cancellation between the distances has then left a loss that's too small
;;; for the bound. Every other returned wide row differs from the scalar row
;;; by at most err, and that err is at most 1e-5 + 1e-4 * (wide loss). Unit
;;; scale, 0 to 255 image scale and zero-distance rows don't retry merely
;;; because their distances are large.
;;;
;;; FE_UNDERFLOW: no kernel suppresses it or FE_INEXACT, and callers shouldn't
;;; read the clean FE_INVALID, FE_DIVBYZERO and FE_OVERFLOW behaviour as a
;;; promise about underflow. Scalar triplet rows don't raise FE_UNDERFLOW.
;;; Wide triplet doesn't raise it either when every rounded f32 difference in
;;; the vector blocks is zero or at least 2^-50 in magnitude. Each nonzero
;;; square is then at least 2^-100, each nonzero compensated intermediate is
;;; a normal multiple of 2^-123, and the tail stays in f64. Outside that
;;; region, a tiny inexact square, compensated update or residual may raise
;;; FE_UNDERFLOW even though a tiny squared sum still retries in f64 for the
;;; result; exact tiny powers may not raise it. A caller that enables an
;;; underflow trap must keep wide rows in the stated region. The scalar BCE,
;;; KL and focal code may raise FE_UNDERFLOW for a subnormal f64 exponential,
;;; logarithm, factor or result, and BCE may also raise it when the f32
;;; gradient is subnormal.
;;;
;;; That scalar row has an honest limit of its own. Plain f64 square sums can
;;; lose catastrophic cancellation when ||a-p||^2 and ||a-n||^2 are huge
;;; (about 2^120) and nearly equal. For example, differences [2^60, 2^31]
;;; against [2^60, 0] round both sums to 2^120, because 2^62 is far below
;;; one f64 ulp there, so the kernel returns the margin although the true
;;; distance gap is about 2. Callers who need that regime must rescale rows
;;; or use a wider accumulator than this module offers.

(def v128-metrics-common-src ()
  '(
(def v128_metrics_init ((off i64)) -> i64 (return 0))

(def v128_metrics_has_simd () -> i64 (return 1))

(def- metrics-intersect ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

(def v128_metrics_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((x u64 (call-leaf metrics-untag a)) (y u64 (call-leaf metrics-untag b)))
    (if (or (= (call-leaf metrics-byte-span-fits x an) 0)
            (= (call-leaf metrics-byte-span-fits y bn) 0))
      (return -1))
    (return (call-leaf metrics-intersect x an y bn))))

(def- metrics-nonnegative-finite ((x f32)) -> i64
  (let ((b i64 (bit-and (f32->bits x) 0xffffffff)))
    (return (if (or (= b 0x80000000) (u< b 0x7f800000)) 1 0))))

(def- metrics-exp-neg ((x f64)) -> f64
  (if (> (bit-and (f64->bits x) 0x7fffffffffffffff) 0x7ff0000000000000) (return x))
  (if (= (f64-lt x -746.0) 1) (return 0.0))
  (let* ((k i64 (f64->i64 (f64- (f64* x 1.4426950408889634) 0.5)))
         (kd f64 (i64->f64 k))
         (r f64 (f64- (f64- x (f64* kd 0.6931471803691238)) (f64* kd 1.9082149292705877e-10)))
         (p f64 2.08767569878681e-9))
    (set! p (f64+ (f64* p r) 2.505210838544172e-8))
    (set! p (f64+ (f64* p r) 2.7557319223985893e-7))
    (set! p (f64+ (f64* p r) 2.755731922398589e-6))
    (set! p (f64+ (f64* p r) 2.48015873015873e-5))
    (set! p (f64+ (f64* p r) 0.0001984126984126984))
    (set! p (f64+ (f64* p r) 0.001388888888888889))
    (set! p (f64+ (f64* p r) 0.008333333333333333))
    (set! p (f64+ (f64* p r) 0.041666666666666664))
    (set! p (f64+ (f64* p r) 0.16666666666666666))
    (set! p (f64+ (f64* p r) 0.5))
    (set! p (f64+ (f64* p r) 1.0))
    (set! p (f64+ (f64* p r) 1.0))
    (if (< k -1022)
      (return (f64* (f64* p (bits->f64 (shl (+ k 2045) 52))) 2.2250738585072014e-308)))
    (return (f64* p (bits->f64 (shl (+ k 1023) 52))))))

(def- metrics-log1p ((x f64)) -> f64
  (if (= (f64-lt (f64-abs x) 1e-8) 1) (return (f64* x (f64- 1.0 (f64* 0.5 x)))))
  (let* ((u f64 (f64/ x (f64+ 2.0 x))) (v f64 (f64* u u)) (p f64 0.034482758620689655))
    (set! p (f64+ (f64* p v) 0.037037037037037035))
    (set! p (f64+ (f64* p v) 0.04))
    (set! p (f64+ (f64* p v) 0.043478260869565216))
    (set! p (f64+ (f64* p v) 0.047619047619047616))
    (set! p (f64+ (f64* p v) 0.05263157894736842))
    (set! p (f64+ (f64* p v) 0.058823529411764705))
    (set! p (f64+ (f64* p v) 0.06666666666666667))
    (set! p (f64+ (f64* p v) 0.07692307692307693))
    (set! p (f64+ (f64* p v) 0.09090909090909091))
    (set! p (f64+ (f64* p v) 0.1111111111111111))
    (set! p (f64+ (f64* p v) 0.14285714285714285))
    (set! p (f64+ (f64* p v) 0.2))
    (set! p (f64+ (f64* p v) 0.3333333333333333))
    (return (f64* (f64+ u u) (f64+ 1.0 (f64* p v))))))

(def- metrics-log ((x f64)) -> f64
  (let* ((bits i64 (f64->bits x))
         (k i64 (- (shr bits 52) 1023))
         (m f64 (bits->f64 (bit-or (bit-and bits 0x000fffffffffffff) 0x3ff0000000000000))))
    (return (f64+ (f64* (i64->f64 k) 0.6931471805599453) (call-leaf metrics-log1p (f64- m 1.0))))))

(def- metrics-bce-value ((az f64) (cost f64) (soft f64)) -> f64
  (return (f64+ (if (= (f64-eq cost 0.0) 1) 0.0 (f64* az cost)) soft)))

(def- metrics-bce-lane ((g (ptr f32 mut)) (i i64) (z f64) (y f64) (e f64) (scale f64)) -> f64
  (if (or (> (bit-and (f64->bits z) 0x7fffffffffffffff) 0x7ff0000000000000)
          (> (bit-and (f64->bits y) 0x7fffffffffffffff) 0x7ff0000000000000))
    (progn (ptr-put-f32! g i (bits->f32 0x7fc00000)) (return (bits->f64 0x7ff8000000000000))))
  (let* ((pos i64 (f64-ge z 0.0)) (cost f64 (if (= pos 1) (f64- 1.0 y) y))
         (small f64 (f64/ e (f64+ 1.0 e)))
         (grad f64 (if (= pos 1) (f64- cost small) (f64- small cost))))
    (ptr-put-f32! g i (f64->f32 (f64* grad scale)))
    (return (call-leaf metrics-bce-value (f64-abs z) cost (call-leaf metrics-log1p e)))))

(def- metrics-hinge ((ap f64) (an f64) (margin f64)) -> f64
  (let ((loss f64 (f64+ (f64- (f64-sqrt ap) (f64-sqrt an)) margin)))
    (return (if (= (f64-lt loss 0.0) 1) 0.0 loss))))
  ))

(def v128-metrics-bce-src ()
  '(
(def- metrics-bce-scalar ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (n i64) (scale f64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (set! sum (f64+ sum (call-leaf metrics-bce-lane g i v (f32->f64 (ptr-load-f32 y i)) e scale))))
      (set! i (+ i 1)))
    (return sum)))

(def v128_bce_with_logits_fwd_bwd_f32 ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (out (ptr f64 mut))
                                      (n i64) (mean i64) (scale f32)) -> i64
  (let ((za u64 (call-leaf metrics-untag (ptr-addr z))) (ya u64 (call-leaf metrics-untag (ptr-addr y)))
        (ga u64 (call-leaf metrics-untag (ptr-addr g))) (oa u64 (call-leaf metrics-untag (ptr-addr out))))
    (if (or (= za 0) (= ya 0) (= ga 0) (= oa 0)
            (< n 0) (> n 1073741824) (< mean 0) (> mean 1)
            (>= (bit-and (f32->bits scale) 0x7fffffff) 0x7f800000))
      (return -1))
    (if (or (= (call-leaf metrics-span-fits za n 2) 0) (= (call-leaf metrics-span-fits ya n 2) 0)
            (= (call-leaf metrics-span-fits ga n 2) 0) (= (call-leaf metrics-span-fits oa 1 3) 0))
      (return -1))
    (let ((bytes i64 (* n 4)))
      (if (or (= (call-leaf metrics-intersect ga bytes za bytes) 1)
              (= (call-leaf metrics-intersect ga bytes ya bytes) 1)
              (= (call-leaf metrics-intersect oa 8 za bytes) 1)
              (= (call-leaf metrics-intersect oa 8 ya bytes) 1)
              (= (call-leaf metrics-intersect oa 8 ga bytes) 1))
        (return -1))))
  (if (= n 0) (return 0))
  (ptr-put-f64! out 0 (f64/ (call-leaf metrics-bce-scalar z y g n (f32->f64 scale))
                             (if (= mean 1) (i64->f64 n) 1.0)))
  (return 0))
  ))

(def v128-metrics-kl-src ()
  '(
(def- metrics-kl-lane ((p f64) (q (ptr f32)) (i i64) (e f64)) -> f64
  (let ((qv f64 (f32->f64 (ptr-load-f32 q i))))
    (if (or (> (bit-and (f64->bits p) 0x7fffffffffffffff) 0x7ff0000000000000)
            (> (bit-and (f64->bits qv) 0x7fffffffffffffff) 0x7ff0000000000000)
            (= (f64-gt p 0.0) 1) (= (f64-gt qv 0.0) 1))
      (return (bits->f64 0x7ff8000000000000)))
    (if (= (f64-eq e 0.0) 1) (return 0.0))
    (return (f64* e (f64- p qv)))))

(def- metrics-kl-scalar ((p (ptr f32)) (q (ptr f32)) (n i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 p i)))
             (e f64 (call-leaf metrics-exp-neg (if (< (f64->bits v) 0) v 0.0))))
        (set! sum (f64+ sum (call-leaf metrics-kl-lane v q i e))))
      (set! i (+ i 1)))
    (return sum)))

(def v128_kl_div_log_probs_f32 ((p (ptr f32)) (q (ptr f32)) (out (ptr f64 mut)) (n i64)) -> i64
  (let ((pa u64 (call-leaf metrics-untag (ptr-addr p))) (qa u64 (call-leaf metrics-untag (ptr-addr q)))
        (oa u64 (call-leaf metrics-untag (ptr-addr out))))
    (if (or (= pa 0) (= qa 0) (= oa 0) (< n 0) (> n 1073741824)) (return -1))
    (if (or (= (call-leaf metrics-span-fits pa n 2) 0)
            (= (call-leaf metrics-span-fits qa n 2) 0)
            (= (call-leaf metrics-span-fits oa 1 3) 0))
      (return -1))
    (if (or (= (call-leaf metrics-intersect oa 8 pa (* n 4)) 1)
            (= (call-leaf metrics-intersect oa 8 qa (* n 4)) 1))
      (return -1)))
  (if (= n 0) (return 0))
  (ptr-put-f64! out 0 (call-leaf metrics-kl-scalar p q n))
  (return 0))
  ))

(def v128-metrics-focal-src ()
  '(
(def- metrics-focal-logerr ((az f64) (cost f64) (correct f64) (e f64) (soft f64)) -> f64
  (if (= (f64-eq cost 0.0) 1) (return (f64-neg (f64+ az soft))))
  (if (= (f64-eq correct 0.0) 1) (return (f64-neg soft)))
  (if (= (f64-le correct 0.5) 1)
    (let* ((small f64 (f64/ e (f64+ 1.0 e)))
           (pt f64 (f64+ correct (f64* (f64- cost correct) small))))
      (return (call-leaf metrics-log1p (f64-neg pt)))))
  (return (f64- (call-leaf metrics-log (f64+ cost (f64* correct e))) soft)))

(def- metrics-focal-lane ((z f64) (y f64) (e f64) (alpha f64) (gamma f64)) -> f64
  (if (and (!= (f64->bits y) 0x8000000000000000) (u> (f64->bits y) 0x3ff0000000000000))
    (return (bits->f64 0x7ff8000000000000)))
  (if (> (bit-and (f64->bits z) 0x7fffffffffffffff) 0x7ff0000000000000) (return z))
  (let* ((az f64 (f64-abs z)) (neg f64 (f64- 1.0 y)) (pos i64 (f64-ge z 0.0))
         (cost f64 (if (= pos 1) neg y)) (correct f64 (if (= pos 1) y neg))
         (weight f64 (f64+ (f64* alpha y) (f64* (f64- 1.0 alpha) neg))))
    (if (= (f64-eq weight 0.0) 1) (return 0.0))
    (if (= (f64->bits az) 0x7ff0000000000000)
      (return (if (= (f64-eq cost 0.0) 1) 0.0 (f64* weight az))))
    (let* ((soft f64 (call-leaf metrics-log1p e))
           (scaled f64 (f64* weight (f64+ (f64* az cost) soft))))
      (if (= (f64-eq gamma 0.0) 1) (return scaled))
      (let ((power f64 (f64* gamma (call-leaf metrics-focal-logerr az cost correct e soft))))
        (if (= (f64-lt power -700.0) 1)
          (return (f64* (f64* scaled (bits->f64 0x1ff0000000000000))
                        (call-leaf metrics-exp-neg (f64+ power 354.891356446692)))))
        (return (f64* scaled (call-leaf metrics-exp-neg power)))))))

(def- metrics-focal-scalar ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f64) (gamma f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (ptr-put-f64! out i (call-leaf metrics-focal-lane v (f32->f64 (ptr-load-f32 y i)) e alpha gamma)))
      (set! i (+ i 1)))
    (return 0)))

(def v128_focal_loss_with_logits_f32 ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f32)
                                      (gamma f32)) -> i64
  (let ((za u64 (call-leaf metrics-untag (ptr-addr z))) (ya u64 (call-leaf metrics-untag (ptr-addr y)))
        (oa u64 (call-leaf metrics-untag (ptr-addr out))))
    (if (or (= za 0) (= ya 0) (= oa 0) (< n 0) (> n 1073741824)
            (= (call-leaf metrics-nonnegative-finite alpha) 0)
            (> (bit-and (f32->bits alpha) 0x7fffffff) 0x3f800000)
            (= (call-leaf metrics-nonnegative-finite gamma) 0))
      (return -1))
    (if (or (= (call-leaf metrics-span-fits za n 2) 0)
            (= (call-leaf metrics-span-fits ya n 2) 0)
            (= (call-leaf metrics-span-fits oa n 3) 0))
      (return -1))
    (if (or (= (call-leaf metrics-intersect oa (* n 8) za (* n 4)) 1)
            (= (call-leaf metrics-intersect oa (* n 8) ya (* n 4)) 1))
      (return -1)))
  (if (= n 0) (return 0))
  (return (call-leaf metrics-focal-scalar z y out n (f32->f64 alpha) (f32->f64 gamma))))
  ))

(def v128-metrics-triplet-src ()
  '(
(def- metrics-triplet-row64 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64) (margin f64)) -> f64
  (let ((i i64 start) (ap f64 0.0) (an f64 0.0))
    (while (< i end)
      (let* ((x f64 (f32->f64 (ptr-load-f32 a i)))
             (dp f64 (f64- x (f32->f64 (ptr-load-f32 p i))))
             (dn f64 (f64- x (f32->f64 (ptr-load-f32 n i)))))
        (set! ap (f64+ ap (f64* dp dp)))
        (set! an (f64+ an (f64* dn dn))))
      (set! i (+ i 1)))
    (return (call-leaf metrics-hinge ap an margin))))

(def- metrics-triplet-scalar ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                              (d i64) (margin f64)) -> i64
  (let ((row i64 0))
    (while (< row rows)
      (let ((start i64 (* row d)))
        (ptr-put-f64! out row (call-leaf metrics-triplet-row64 a p n start (+ start d) margin)))
      (set! row (+ row 1)))
    (return 0)))

(def- metrics-triplet-same ((a (ptr f32)) (b (ptr f32)) (start i64) (end i64)) -> i64
  (let ((i i64 start) (zb v128 (v128-splat-u8 0)) (acc v128 (v128-splat-u8 0)))
    (while (< i end)
      (set! acc (v128-u8x16-or acc (v128-u8x16-xor (v128-i8x16-add zb (ptr-load-v128 a i)) (v128-i8x16-add zb (ptr-load-v128 b i)))))
      (set! i (+ i 4)))
    (return (if (and (= (v128-extract-i32 acc 0) 0) (= (v128-extract-i32 acc 1) 0)
                     (= (v128-extract-i32 acc 2) 0) (= (v128-extract-i32 acc 3) 0)) 1 0))))

(def- metrics-triplet-row32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64) (margin f64)) -> i64
  (let ((i i64 start) (last i64 (- end 3)) (zb v128 (v128-splat-u8 0))
        (absmask v128 (v128-i8x16-add (v128-splat-u8 0) (v128-splat-i32 0x7fff0000)))
        (peak i16x8 (v128-splat-i16 0)) (peak1 i16x8 (v128-splat-i16 0)) (peak2 i16x8 (v128-splat-i16 0)) (limit i64 0x598d0000))
    (while (< i (- last 8))
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 a i)) absmask)))
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 p i)) absmask)))
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 n i)) absmask)))
      (set! peak1 (v128-i16x8-max peak1 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 a (+ i 4))) absmask)))
      (set! peak1 (v128-i16x8-max peak1 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 p (+ i 4))) absmask)))
      (set! peak1 (v128-i16x8-max peak1 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 n (+ i 4))) absmask)))
      (set! peak2 (v128-i16x8-max peak2 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 a (+ i 8))) absmask)))
      (set! peak2 (v128-i16x8-max peak2 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 p (+ i 8))) absmask)))
      (set! peak2 (v128-i16x8-max peak2 (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 n (+ i 8))) absmask)))
      (set! i (+ i 12)))
    (while (< i last)
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 a i)) absmask)))
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 p i)) absmask)))
      (set! peak (v128-i16x8-max peak (v128-u8x16-and (v128-i8x16-add zb (ptr-load-v128 n i)) absmask)))
      (set! i (+ i 4)))
    (set! peak (v128-i16x8-max peak (v128-i16x8-max peak1 peak2)))
    (if (or (> (v128-extract-i32 peak 0) limit) (> (v128-extract-i32 peak 1) limit)
            (> (v128-extract-i32 peak 2) limit) (> (v128-extract-i32 peak 3) limit))
      (return -1))
    (let ((j i64 start) (last12 i64 (- end 11))
          (ap0 f32x4 (v128-splat-f32 0.0)) (an0 f32x4 (v128-splat-f32 0.0))
          (cp0 f32x4 (v128-splat-f32 0.0)) (cn0 f32x4 (v128-splat-f32 0.0))
          (ap1 f32x4 (v128-splat-f32 0.0)) (an1 f32x4 (v128-splat-f32 0.0))
          (cp1 f32x4 (v128-splat-f32 0.0)) (cn1 f32x4 (v128-splat-f32 0.0))
          (ap2 f32x4 (v128-splat-f32 0.0)) (an2 f32x4 (v128-splat-f32 0.0))
          (cp2 f32x4 (v128-splat-f32 0.0)) (cn2 f32x4 (v128-splat-f32 0.0)))
      (while (< j last12)
      (let* ((x0 f32x4 (ptr-load-v128 a j))
             (dp0 f32x4 (v128-f32x4-sub x0 (ptr-load-v128 p j)))
             (dn0 f32x4 (v128-f32x4-sub x0 (ptr-load-v128 n j)))
             (yp0 f32x4 (v128-f32x4-sub (v128-f32x4-mul dp0 dp0) cp0))
             (tp0 f32x4 (v128-f32x4-add ap0 yp0)))
        (set! cp0 (v128-f32x4-sub (v128-f32x4-sub tp0 ap0) yp0))
        (set! ap0 tp0)
        (let* ((yn0 f32x4 (v128-f32x4-sub (v128-f32x4-mul dn0 dn0) cn0))
               (tn0 f32x4 (v128-f32x4-add an0 yn0)))
          (set! cn0 (v128-f32x4-sub (v128-f32x4-sub tn0 an0) yn0))
          (set! an0 tn0)))
      (let* ((x1 f32x4 (ptr-load-v128 a (+ j 4)))
             (dp1 f32x4 (v128-f32x4-sub x1 (ptr-load-v128 p (+ j 4))))
             (dn1 f32x4 (v128-f32x4-sub x1 (ptr-load-v128 n (+ j 4))))
             (yp1 f32x4 (v128-f32x4-sub (v128-f32x4-mul dp1 dp1) cp1))
             (tp1 f32x4 (v128-f32x4-add ap1 yp1)))
        (set! cp1 (v128-f32x4-sub (v128-f32x4-sub tp1 ap1) yp1))
        (set! ap1 tp1)
        (let* ((yn1 f32x4 (v128-f32x4-sub (v128-f32x4-mul dn1 dn1) cn1))
               (tn1 f32x4 (v128-f32x4-add an1 yn1)))
          (set! cn1 (v128-f32x4-sub (v128-f32x4-sub tn1 an1) yn1))
          (set! an1 tn1)))
      (let* ((x2 f32x4 (ptr-load-v128 a (+ j 8)))
             (dp2 f32x4 (v128-f32x4-sub x2 (ptr-load-v128 p (+ j 8))))
             (dn2 f32x4 (v128-f32x4-sub x2 (ptr-load-v128 n (+ j 8))))
             (yp2 f32x4 (v128-f32x4-sub (v128-f32x4-mul dp2 dp2) cp2))
             (tp2 f32x4 (v128-f32x4-add ap2 yp2)))
        (set! cp2 (v128-f32x4-sub (v128-f32x4-sub tp2 ap2) yp2))
        (set! ap2 tp2)
        (let* ((yn2 f32x4 (v128-f32x4-sub (v128-f32x4-mul dn2 dn2) cn2))
               (tn2 f32x4 (v128-f32x4-add an2 yn2)))
          (set! cn2 (v128-f32x4-sub (v128-f32x4-sub tn2 an2) yn2))
          (set! an2 tn2)))
        (set! j (+ j 12)))
      (while (< j last)
        (let* ((xt f32x4 (ptr-load-v128 a j))
               (dpt f32x4 (v128-f32x4-sub xt (ptr-load-v128 p j)))
               (dnt f32x4 (v128-f32x4-sub xt (ptr-load-v128 n j)))
               (ypt f32x4 (v128-f32x4-sub (v128-f32x4-mul dpt dpt) cp0))
               (tpt f32x4 (v128-f32x4-add ap0 ypt)))
          (set! cp0 (v128-f32x4-sub (v128-f32x4-sub tpt ap0) ypt))
          (set! ap0 tpt)
          (let* ((ynt f32x4 (v128-f32x4-sub (v128-f32x4-mul dnt dnt) cn0))
                 (tnt f32x4 (v128-f32x4-add an0 ynt)))
            (set! cn0 (v128-f32x4-sub (v128-f32x4-sub tnt an0) ynt))
            (set! an0 tnt)))
        (set! j (+ j 4)))
      (let* ((vend i64 j) (ap f32x4 (v128-f32x4-add (v128-f32x4-add ap0 ap1) ap2)) (an f32x4 (v128-f32x4-add (v128-f32x4-add an0 an1) an2))
             (ps f64 (f64- (f64+ (f64+ (f32->f64 (v128-extract-f32 ap 0)) (f32->f64 (v128-extract-f32 ap 1)))
                                 (f64+ (f32->f64 (v128-extract-f32 ap 2)) (f32->f64 (v128-extract-f32 ap 3))))
                           (f32->f64 (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add cp0 cp1) cp2)))))
             (ns f64 (f64- (f64+ (f64+ (f32->f64 (v128-extract-f32 an 0)) (f32->f64 (v128-extract-f32 an 1)))
                                 (f64+ (f32->f64 (v128-extract-f32 an 2)) (f32->f64 (v128-extract-f32 an 3))))
                           (f32->f64 (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add cn0 cn1) cn2))))))
        (while (< j end)
          (let* ((x f64 (f32->f64 (ptr-load-f32 a j)))
                 (dp f64 (f64- x (f32->f64 (ptr-load-f32 p j))))
                 (dn f64 (f64- x (f32->f64 (ptr-load-f32 n j)))))
            (if (or (>= (f64->bits (f64-abs dp)) (f64->bits 1e16))
                    (>= (f64->bits (f64-abs dn)) (f64->bits 1e16))) (return -1))
            (set! ps (f64+ ps (f64* dp dp)))
            (set! ns (f64+ ns (f64* dn dn))))
          (set! j (+ j 1)))
        (if (or (and (= (f64-lt ps 1e-25) 1) (or (= (f64-gt ps 0.0) 1) (= (call-leaf metrics-triplet-same a p start vend) 0)))
                (and (= (f64-lt ns 1e-25) 1) (or (= (f64-gt ns 0.0) 1) (= (call-leaf metrics-triplet-same a n start vend) 0))))
          (return -1))
        (let* ((rp f64 (f64-sqrt ps)) (rn f64 (f64-sqrt ns))
               (loss f64 (f64+ (f64- rp rn) margin))
               (err f64 (f64+ (f64* 2.5e-7 (f64+ rp rn)) (f64* 3e-16 margin))))
          (if (= (f64-le loss (f64-neg err)) 1) (return 0))
          (if (or (= (f64-le loss err) 1) (= (f64-gt err (f64+ 1e-5 (f64* 0.0001 loss))) 1)) (return -1))
          (return (f64->bits loss)))))))

(def- metrics-triplet-wide ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                            (d i64) (margin f64)) -> i64
  (let ((row i64 0))
    (while (< row rows)
      (let* ((start i64 (* row d)) (end i64 (+ start d))
             (bits i64 (call-leaf metrics-triplet-row32 a p n start end margin)))
        (if (= bits -1)
          (ptr-put-f64! out row (call-leaf metrics-triplet-row64 a p n start end margin))
          (ptr-put-f64! out row (bits->f64 bits))))
      (set! row (+ row 1)))
    (return 0)))

(def v128_triplet_margin_loss_f32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut))
                                   (rows i64) (d i64) (margin f32)) -> i64
  (let ((aa u64 (call-leaf metrics-untag (ptr-addr a))) (pa u64 (call-leaf metrics-untag (ptr-addr p)))
        (na u64 (call-leaf metrics-untag (ptr-addr n))) (oa u64 (call-leaf metrics-untag (ptr-addr out))))
    (if (or (= aa 0) (= pa 0) (= na 0) (= oa 0)
            (< rows 0) (> rows 1073741824) (< d 0) (> d 1073741824)
            (= (call-leaf metrics-nonnegative-finite margin) 0))
      (return -1))
    (let* ((count i64 (* rows d)))
      (if (or (= (call-leaf metrics-span-fits aa count 2) 0) (= (call-leaf metrics-span-fits pa count 2) 0)
              (= (call-leaf metrics-span-fits na count 2) 0) (= (call-leaf metrics-span-fits oa rows 3) 0))
        (return -1))
      (let ((bytes u64 (* count 4)) (ob u64 (* rows 8)))
        (if (or (= (call-leaf metrics-intersect oa ob aa bytes) 1)
                (= (call-leaf metrics-intersect oa ob pa bytes) 1)
                (= (call-leaf metrics-intersect oa ob na bytes) 1))
          (return -1)))))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (>= d 64) (<= d 1024) (= (call-leaf v128_metrics_has_simd) 1))
    (return (call-leaf metrics-triplet-wide a p n out rows d (f32->f64 margin))))
  (return (call-leaf metrics-triplet-scalar a p n out rows d (f32->f64 margin))))
  ))

(def v128-metrics-addr-x64 ()
  '(
(def- metrics-untag ((a u64)) -> u64 (return a))

(def- metrics-span-fits ((base u64) (count i64) (shift i64)) -> i64
  (return (if (u<= count (shr (- 0 base) shift)) 1 0)))

(def- metrics-byte-span-fits ((base u64) (n u64)) -> i64
  (return (if (or (= n 0) (u<= (- n 1) (bit-not base))) 1 0)))
  ))

(def v128-metrics-addr-a64 ()
  '(
(def- metrics-untag ((a u64)) -> u64 (return (bit-and a 0x00ffffffffffffff)))

(def- metrics-span-fits ((base u64) (count i64) (shift i64)) -> i64
  (let ((b u64 (call-leaf metrics-untag base)))
    (if (u> b 0x0100000000000000) (return 0))
    (return (if (u<= count (shr (- 0x0100000000000000 b) shift)) 1 0))))

(def- metrics-byte-span-fits ((base u64) (n u64)) -> i64
  (let ((b u64 (call-leaf metrics-untag base)))
    (if (u> b 0x0100000000000000) (return 0))
    (return (if (u<= n (- 0x0100000000000000 b)) 1 0))))
  ))

;; One wrapper per target, so a caller can't mix core groups with the wrong
;; helpers by leaving a group out of a longer --quoted-def list.
(def v128-metrics-x64 ()
  (append (v128-metrics-common-src) (v128-metrics-bce-src) (v128-metrics-kl-src)
          (v128-metrics-focal-src) (v128-metrics-triplet-src) (v128-metrics-addr-x64)))

;; The AArch64 wrapper is also the TBI validation model, even when a test
;; deliberately builds it for x86-64 without dereferencing tagged addresses.
(def v128-metrics-a64 ()
  (append (v128-metrics-common-src) (v128-metrics-bce-src) (v128-metrics-kl-src)
          (v128-metrics-focal-src) (v128-metrics-triplet-src) (v128-metrics-addr-a64)))
