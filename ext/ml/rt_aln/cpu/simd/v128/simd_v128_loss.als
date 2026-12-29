;;; Portable four-lane loss leaves (SSE2 on x86-64, NEON-v2 on AArch64).
;;; Build with --quoted-def v128-loss-x64 or --quoted-def v128-loss-a64 alongside
;;; --allow-fp-simd --verify-ir, without mutable static permission.
;;; Baseline SIMD is mandatory on both targets. init is a stateless compatibility
;;; no-op; has_simd reports baseline availability, not a process environment switch.
;;; The Pure-Alien harness implements ALIEN_NO_SIMD=1 with a scalar sibling object
;;; via one function-scoped source seam (loss-use-simd).
;;; Lengths count elements; dimensions are [0, 2^30]. Complete declared spans are
;;; checked for unsigned wrap and overlap before empty work. Invalid calls return
;;; -1 without writes. Callers must provide live memory for all declared spans.
;;; Exact output/input alias is legal; partial alias is not. Loss spans are disjoint.
;;; CE loss is unscaled per-row f64 NLL. MSE/Huber/KL losses are scaled f64 sums;
;;; gradients and log probabilities are f32. CE/log-softmax statistics use scalar
;;; f64 math to preserve small winning-target gradients and subnormal exponentials.
;;; Four-lane arithmetic implements affine stores, CE/KL scaling and screened
;;; MSE/Huber. Scalar tails never access padding. MSE/Huber gradients use the same
;;; per-element rounding whether alone, in-place or beside an extreme neighbour.
;;; Short MSE widths (n < 16) and short CE/log-softmax/KL widths (v < 8)
;;; dispatch directly to the tight scalar path. Huber uses vector blocks from
;;; n = 4, as its scalar clamp costs more. Large widths use four-lane vector stores with
;;; f64 accumulation via reduce-add for strong large-width speedup.
;;; On AArch64, validation ignores the top byte (untag 0x00ffffffffffffff) and
;;; bounds endpoints by 2^56; untagged null is 0 and invalid, a half-open endpoint
;;; may equal 2^56, and overlap across 0xb4/0xb5 and 0xb4/untagged is detected via
;;; low 56 bits. Memory accesses retain the original tagged pointers, and different
;;; tags are not exact aliases. x86-64 retains full unsigned 64-bit checks.
;;;
;;; HONEST ACCURACY AND FP CONTRACT (x86-64 round-to-nearest, default MXCSR):
;;; Typical finite results are within 1e-5 of an independent f64 oracle. This is
;;; not a uniform relative-error promise at extreme scales, f32 overflow or
;;; underflow, nondefault rounding, or FTZ/DAZ. No FP environment is changed here.
;;; Tiny MSE/Huber residuals are never deliberately flushed; their losses use
;;; scalar f64. NaN or +Inf logits and rows of only -Inf give NaN except ignored
;;; CE rows, which are not read; other -Inf logits get probability 0. CE/log-softmax
;;; keep f64 statistics. Log-softmax narrows each result once on the scalar path;
;;; the vector path narrows the log-sum and subtracts it in f32.
;;; When a result or a product with scale overflows f32, it becomes inf and raises
;;; FE_OVERFLOW (SIGFPE with overflow traps enabled, otherwise a sticky flag).
;;; Small losing terms may raise FE_UNDERFLOW or FE_INEXACT via subnormal f32
;;; values, so keep underflow traps off. Finite inputs
;;; raise no FE_INVALID or FE_DIVBYZERO; quiet NaN propagates without FE_INVALID
;;; while signalling NaN may raise FE_INVALID in max/sub/mul lanes (disclosed, not
;;; scrubbed). Scalar exp returns 0 for z <= -745 and +Inf for z >= 709. Scale is
;;; one f32 multiply (loss scaled in f64) and is accurate for abs(scale) <= 1e20;
;;; larger finite scales up to FLT_MAX are accepted but may lose relative accuracy.
;;; CE narrows exp(z) to f32 before scaling, so a losing gradient loses precision
;;; below z = -87 and is 0 below z = -104, also where a large scale would lift it.
;;;
;;; In vector code, shuffle 228 of a vector with itself is a lane-preserving
;;; float view, and byte-add with an all-zero vector is a byte view, not a
;;; float conversion. Use integer splats for bit patterns and ABI parameters.

;; Shared leaves occur once; the selected address policy completes the module.
(def v128-loss-common ()
  '(
(def v128_loss_init ((off i64)) -> i64 (return 0))
;; Both supported architectures mandate the four-lane instructions used here.
(def v128_loss_has_simd () -> i64 (return 1))
;; One function-scoped source seam permits a stateless scalar test/benchmark sibling.
(def- loss-use-simd () -> i64 (return 1))

;; Unsigned byte spans: 1 for overlap, 0 for disjoint, -1 for invalid/wrapping spans.
;; Subtraction avoids signed ordering and overflowing end addresses.
(def- loss-fits ((r i64) (v i64) (len i64)) -> i64
  (return (if (and (>= r 0) (<= r 1073741824) (>= v 0) (<= v 1073741824)
                  (>= len 0) (<= len 2305843009213693951) (<= (* r v) len)) 1 0)))
;; Validate the declared f32 range before forming its byte length.
(def- loss-scale-valid ((scale f32)) -> i64
  (return (f32-le (f32-abs scale) 3.4028234663852886e38)))
;; Declared spans may share an exact base, never a partial intersection.
(def- loss-alias ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (let ((k i64 (call-leaf v128_loss_check_overlap a an b bn)))
    (return (if (and (>= k 0) (or (= k 0) (= a b))) 1 0))))

;; Odd series 2*atanh(u) = log((1+u)/(1-u)) for |u| <= 0.1716, error < 1e-13.
(def- loss-atanh2 ((u f64)) -> f64
  (let* ((u2 f64 (f64* u u)) (p f64 0.058823529411764705))
    (set! p (f64+ (f64* p u2) 0.06666666666666667))
    (set! p (f64+ (f64* p u2) 0.07692307692307693))
    (set! p (f64+ (f64* p u2) 0.09090909090909091))
    (set! p (f64+ (f64* p u2) 0.1111111111111111))
    (set! p (f64+ (f64* p u2) 0.14285714285714285))
    (set! p (f64+ (f64* p u2) 0.2))
    (set! p (f64+ (f64* p u2) 0.3333333333333333))
    (set! p (f64+ (f64* p u2) 1.0))
    (return (f64* (f64* 2.0 u) p))))

;; Freestanding log with normalized mantissa and an odd atanh series, error < 1e-13.
;; Handles NaN, infinities, zero, negatives and subnormals explicitly.
(def- loss-log ((x f64)) -> f64
  (if (not (= (f64-eq x x) 1)) (return x))
  (if (= (f64-lt x 0.0) 1) (return (bits->f64 0x7ff8000000000000)))
  (if (= (f64-eq x 0.0) 1) (return (bits->f64 0xfff0000000000000)))
  (if (= (f64-eq x (bits->f64 0x7ff0000000000000)) 1) (return x))
  (let ((b i64 (f64->bits x)) (e i64 0))
    (if (= (bit-and (shr b 52) 2047) 0)
      (progn (set! x (f64* x 18014398509481984.0)) (set! b (f64->bits x)) (set! e -54)))
    (set! e (+ e (- (bit-and (shr b 52) 2047) 1023)))
    (let ((m f64 (bits->f64 (bit-or (bit-and b 4503599627370495) 4607182418800017408))))
      (if (= (f64-gt m 1.4142135623730951) 1)
        (progn (set! m (f64* m 0.5)) (set! e (+ e 1))))
      (return (f64+ (f64* (i64->f64 e) 0.6931471805599453)
                    (call-leaf loss-atanh2 (f64/ (f64- m 1.0) (f64+ m 1.0))))))))

;; log(1 + r) for r >= 0, where forming 1 + r first would lose a small r.
(def- loss-log1p ((r f64)) -> f64
  (if (= (f64-lt r 0.41421356237309503) 1) (return (call-leaf loss-atanh2 (f64/ r (f64+ 2.0 r)))))
  (return (call-leaf loss-log (f64+ 1.0 r))))

;; Scalar exp for non-positive stable logit differences; degree-12 range reduction.
;; Intermediates stay f64; gradient storage can still underflow when narrowed to f32.
(def- loss-exp ((z f64)) -> f64
  (if (not (= (f64-eq z z) 1)) (return z))
  (if (= (f64-le z -745.0) 1) (return 0.0))
  (if (= (f64-ge z 709.0) 1) (return (bits->f64 0x7ff0000000000000)))
  (let* ((kf f64 (f64* z 1.4426950408889634))
         (k i64 (f64->i64 (if (= (f64-ge kf 0.0) 1) (f64+ kf 0.5) (f64- kf 0.5))))
         (r f64 (f64- (f64- z (f64* (i64->f64 k) 0.6931471803691238))
                      (f64* (i64->f64 k) 1.9082149292705877e-10)))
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
      (return (f64* (f64* p (bits->f64 (shl (+ k 2045) 52))) (bits->f64 4503599627370496))))
    (return (f64* p (bits->f64 (shl (+ k 1023) 52))))))

;; Scalar maximum, NaN if any value is NaN. The comparisons are quiet, and a NaN is never replaced, so the
;; exponential sum meets no Inf - Inf and no overflow after it.
(def- loss-max-scalar ((x (ptr f32)) (o i64) (n i64)) -> f32
  (let ((m f32 (load-f32 x o)) (i i64 1))
    (while (< i n)
      (let ((v f32 (load-f32 x (+ o i)))) (if (and (= (f32-ge m v) 0) (= (f32-eq m m) 1)) (set! m v)))
      (set! i (+ i 1)))
    (return m)))

;; Scalar stable exponential sum minus its top term, with optional f32 intermediate storage for CE.
(def- loss-exp-scalar ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (let ((i i64 0) (sum f64 0.0) (top1 i64 0))
    (while (< i n)
      (let ((e f64 (call-leaf loss-exp (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 top)))))
        (if (and (= top1 0) (= (f64-eq e 1.0) 1)) (set! top1 1) (set! sum (f64+ sum e)))
        (if (= store 1) (put-f32! d (+ o i) (f64->f32 e))))
      (set! i (+ i 1)))
    (return sum)))

;; f32 affine stores are used only when subtraction cannot overflow; tails are f64.
(def- loss-log-store-simd ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (ls f64)) -> i64
  (let ((vm f32x4 (v128-splat-f32 top)) (vl f32x4 (v128-splat-f32 (f64->f32 ls))) (i i64 0))
    (while (<= (+ i 4) n)
      (put-v128-f32! d (+ o i) (v128-f32x4-sub (v128-f32x4-sub (load-v128-f32 x (+ o i)) vm) vl))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! d (+ o i) (f64->f32 (f64- (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 top)) ls)))
      (set! i (+ i 1)))
    (return 0)))
;; Bit-only magnitude screen avoids exceptions on signalling NaNs and extreme values.
(def- loss-row-screen ((x (ptr f32)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (> (bit-and (f32->bits (load-f32 x (+ o i))) 2147483647) 1484783616) (return 0))
      (set! i (+ i 1)))
    (return 1)))
;; Row statistics precede writes, so exact in-place log-softmax is safe.
(def v128_log_softmax_f32 ((rows i64) (v i64) (dst (ptr f32 mut)) (dl i64) (x (ptr f32)) (xl i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x)
          (= (call-leaf loss-fits rows v dl) 0) (= (call-leaf loss-fits rows v xl) 0)
          (= (call-leaf loss-span32 (ptr-addr dst) dl) 0) (= (call-leaf loss-span32 (ptr-addr x) xl) 0)) (return -1))
  (if (= (call-leaf loss-alias (ptr-addr dst) (* dl 4) (ptr-addr x) (* xl 4)) 0) (return -1))
  (if (or (= rows 0) (= v 0)) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (let* ((o i64 (* r v)) (m f32 (call-leaf loss-max-scalar x o v))
             (sum f64 (call-leaf loss-exp-scalar x dst o v m 0)) (ls f64 (call-leaf loss-log1p sum)))
        (if (and (= (call-leaf loss-use-simd) 1) (>= v 8) (= (call-leaf loss-row-screen x o v) 1))
          (call-leaf loss-log-store-simd x dst o v m ls)
          (let ((i i64 0))
            (while (< i v)
              (put-f32! dst (+ o i) (f64->f32 (f64- (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 m)) ls)))
              (set! i (+ i 1))))))
      (set! r (+ r 1)))
    (return 0)))
;; Zero ignored rows without reading logits; scaling has exact four-lane accesses.
(def- loss-scale-simd ((d (ptr f32 mut)) (o i64) (n i64) (scale f32) (clear i64)) -> i64
  (let ((vs f32x4 (v128-splat-f32 scale)) (i i64 0))
    (while (<= (+ i 4) n)
      (if (= clear 1) (put-v128-f32! d (+ o i) (v128-splat-f32 0.0))
        (put-v128-f32! d (+ o i) (v128-f32x4-mul (load-v128-f32 d (+ o i)) vs)))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! d (+ o i) (if (= clear 1) 0.0 (f32* (load-f32 d (+ o i)) scale)))
      (set! i (+ i 1)))
    (return 0)))

;; Fused per-row CE NLL and gradient (softmax - one_hot) * scale. Ignored rows are
;; zeroed without reading logits. Every target is validated before the first write.
(def v128_cross_entropy_fwd_bwd_f32 ((rows i64) (v i64) (x (ptr f32)) (xl i64) (targets (ptr i64)) (tl i64)
                                    (ignore_index i64) (scale f32) (grad (ptr f32 mut)) (gl i64)
                                    (loss (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? targets) (ptr-null? grad) (ptr-null? loss)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v xl) 0) (= (call-leaf loss-fits rows v gl) 0)
          (< tl 0) (> tl 1152921504606846975) (< ll 0) (> ll 1152921504606846975) (< tl rows) (< ll rows)) (return -1))
  (if (or (= (call-leaf loss-span32 (ptr-addr x) xl) 0)
          (= (call-leaf loss-span32 (ptr-addr grad) gl) 0)
          (= (call-leaf loss-span64 (ptr-addr targets) tl) 0)
          (= (call-leaf loss-span64 (ptr-addr loss) ll) 0)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr grad) (* gl 4) (ptr-addr x) (* xl 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr x) (* xl 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr grad) (* gl 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr targets) (* tl 8)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr grad) (* gl 4) (ptr-addr targets) (* tl 8)) 0)) (return -1))
  (let ((r i64 0))
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)))
        (if (and (!= idx ignore_index) (or (< idx 0) (>= idx v))) (return -1)))
      (set! r (+ r 1)))
    (set! r 0)
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)) (o i64 (* r v)))
        (if (= idx ignore_index)
          (progn
            (if (and (= (call-leaf loss-use-simd) 1) (>= v 8)) (call-leaf loss-scale-simd grad o v 0.0 1)
              (let ((i i64 0))
                (while (< i v) (put-f32! grad (+ o i) 0.0) (set! i (+ i 1)))))
            (put-f64! loss r 0.0))
          (let ((xt f64 (f32->f64 (load-f32 x (+ o idx)))) (m f32 0.0) (sum f64 0.0))
            (set! m (call-leaf loss-max-scalar x o v))
            (set! sum (call-leaf loss-exp-scalar x grad o v m 1))
            (let* ((diff f64 (f64- xt (f32->f64 m))) (ls f64 (call-leaf loss-log1p sum))
                   (all f64 (f64+ 1.0 sum)) (sf f64 (f32->f64 scale))
                   (gt f64 (f64/ (f64- (f64- (call-leaf loss-exp diff) 1.0) sum) all)))
              (if (and (= (call-leaf loss-use-simd) 1) (>= v 8))
                (call-leaf loss-scale-simd grad o v (f64->f32 (f64/ sf all)) 0)
                (let ((i i64 0))
                  (while (< i v)
                    (put-f32! grad (+ o i) (f64->f32 (f64* (f32->f64 (load-f32 grad (+ o i))) (f64/ sf all))))
                    (set! i (+ i 1)))))
              (put-f32! grad (+ o idx) (f64->f32 (f64* gt sf)))
              (put-f64! loss r (f64- ls diff))))))
      (set! r (+ r 1)))
    (return 0)))

;; Validate every declared elementwise span and output intersection before work.
(def- loss-check-element ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                          (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? p) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (< n 0) (> n 1073741824) (< pl n) (< ql n) (< gl n) (< ll 1)
          (= (call-leaf loss-span32 (ptr-addr p) pl) 0) (= (call-leaf loss-span32 (ptr-addr q) ql) 0)
          (= (call-leaf loss-span32 (ptr-addr g) gl) 0) (= (call-leaf loss-span64 (ptr-addr l) ll) 0)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr p) (* pl 4)) 0)
          (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr p) (* pl 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr g) (* gl 4)) 0)) (return -1))
  (return 0))
;; Scan ALL residuals: a small nonzero lane must not lose its square beside a big one.
(def- loss-element-scalar ((o i64) (n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                           (delta f32) (scale f32) (huber i64)) -> f64
  (let ((i i64 0)
        (sum f64 0.0)
        (df f64 (f32->f64 delta))
        (sf f64 (f32->f64 scale)))
    (while (< i n)
      (let* ((pi f32 (load-f32 p (+ o i))) (qi f32 (load-f32 q (+ o i)))
             (d f64 (f64- (f32->f64 pi) (f32->f64 qi)))
             (li f64 (f64* d d))
             (gi f64 (f64* 2.0 d)))
        (if (= huber 1)
          (cond
            ((not (= (f64-eq d d) 1)) (progn (set! li d) (set! gi d)))
            ((= (f64-le (f64-abs d) df) 1)
             (progn (set! li (f64* 0.5 li)) (set! gi d)))
            (t
             (progn (set! li (f64* df (f64- (f64-abs d) (f64* 0.5 df))))
                    (set! gi (if (= (f64-lt d 0.0) 1) (f64-neg df) df))))))
        (set! sum (f64+ sum li))
        (if (and (= (f32-le (f32-abs pi) 1125899906842624.0) 1)
                 (= (f32-le (f32-abs qi) 1125899906842624.0) 1))
          (let* ((diff f32 (f32- pi qi))
                 (gf f32 (if (= huber 1) (f32-min delta (f32-max (f32-neg delta) diff)) (f32+ diff diff))))
            (put-f32! g (+ o i) (f32* gf scale)))
          (put-f32! g (+ o i) (f64->f32 (f64* gi sf)))))
      (set! i (+ i 1)))
    (return sum)))

;; Chunk-local screens keep extreme neighbours from changing gradient rounding.
(def- loss-element-wide ((n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                         (delta f32) (scale f32) (huber i64)) -> f64
  (let ((i i64 0) (sum f64 0.0)
        (zero v128 (v128-splat-u8 0))
        (th-mag i32x4 (v128-splat-i32 1484783616))
        (th-tiny i32x4 (v128-splat-i32 746586112))
        (vd f32x4 (v128-splat-f32 delta)) (vs f32x4 (v128-splat-f32 scale))
        (vn f32x4 (v128-splat-f32 (f32-neg delta))))
    (while (<= (+ i 4) n)
      (let* ((pv v128 (load-v128-u8 p i)) (qv v128 (load-v128-u8 q i))
             (pa i32x4 (v128-i32x4-lshr (v128-i32x4-shl pv 1) 1))
             (qa i32x4 (v128-i32x4-lshr (v128-i32x4-shl qv 1) 1))
             (badm v128 (v128-u8x16-or (v128-i8x16-add zero (v128-i32x4-gt pa th-mag))
                                       (v128-i8x16-add zero (v128-i32x4-gt qa th-mag)))))
        (if (!= (v128-reduce-add-i32 badm) 0)
          (set! sum (f64+ sum (call-leaf loss-element-scalar i 4 p q g delta scale huber)))
          (let* ((pf f32x4 (v128-shuffle-f32 pv pv 228))
                 (qf f32x4 (v128-shuffle-f32 qv qv 228))
                 (d f32x4 (v128-f32x4-sub pf qf))
                 (db v128 (v128-i8x16-add zero d))
                 (ad i32x4 (v128-i32x4-lshr (v128-i32x4-shl db 1) 1))
                 (nz v128 (v128-i8x16-add zero (v128-i32x4-gt ad (v128-splat-i32 0))))
                 (lt v128 (v128-i8x16-add zero (v128-i32x4-lt ad th-tiny)))
                 (tiny v128 (v128-u8x16-and nz lt)))
            (if (!= (v128-reduce-add-i32 tiny) 0)
              (set! sum (f64+ sum (call-leaf loss-element-scalar i 4 p q g delta scale huber)))
              (let* ((li f32x4 (v128-f32x4-mul d d)) (gi f32x4 (v128-f32x4-add d d)))
                (if (= huber 1)
                  (let* ((ad2 f32x4 (v128-f32x4-max d (v128-f32x4-sub (v128-splat-f32 0.0) d)))
                         (a f32x4 (v128-f32x4-min vd ad2))
                         (b f32x4 (v128-f32x4-max (v128-splat-f32 0.0) (v128-f32x4-sub ad2 vd))))
                    (set! li (v128-f32x4-add (v128-f32x4-mul vd b)
                                 (v128-f32x4-mul (v128-splat-f32 0.5) (v128-f32x4-mul a a))))
                    (set! gi (v128-f32x4-min vd (v128-f32x4-max vn d)))))
                (set! sum (f64+ sum (f32->f64 (v128-reduce-add-f32 li))))
                (put-v128-f32! g i (v128-f32x4-mul gi vs)))))))
      (set! i (+ i 4)))
    (return (f64+ sum (call-leaf loss-element-scalar i (- n i) p q g delta scale huber)))))

(def- loss-kl-grad-simd ((q (ptr f32)) (g (ptr f32 mut)) (o i64) (n i64) (scale f32)) -> i64
  (let ((vs f32x4 (v128-splat-f32 (f32-neg scale))) (i i64 0))
    (while (<= (+ i 4) n)
      (put-v128-f32! g (+ o i) (v128-f32x4-mul (load-v128-f32 q (+ o i)) vs))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
      (set! i (+ i 1)))
    (return 0)))

;; MSE sum loss * scale and gradient 2*(pred-target)*scale, in a single pass.
(def v128_mse_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                             (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (= (call-leaf loss-use-simd) 1) (>= n 16))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g 1.0 scale 0) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g 1.0 scale 0) (f32->f64 scale))))
  (return 0))

;; Huber sum loss * scale and clamped gradient, requiring finite positive delta. A
;; delta below 2^-50 uses exact f64, as delta * residual could vanish in f32.
(def v128_huber_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                               (delta f32) (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (not (= (f32-gt delta 0.0) 1)) (not (= (f32-le delta 3.4028234663852886e38) 1))
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (= (call-leaf loss-use-simd) 1) (> n 1) (= (f32-ge delta 8.881784197001252e-16) 1) (= (f32-le delta 1125899906842624.0) 1))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g delta scale 1) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g delta scale 1) (f32->f64 scale))))
  (return 0))

;; KL forward statistics are scalar f64; only its gradient uses four-lane stores.
;; KL(Q||P) = sum q*(log(q)-log_p), with zero probabilities contributing zero.
;; Gradient w.r.t. log_p is -q*scale. Negative Q yields NaN; Q is not normalized.
(def v128_kl_div_fwd_bwd_f32 ((rows i64) (v i64) (logp (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                              (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? logp) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v pl) 0) (= (call-leaf loss-fits rows v ql) 0)
          (= (call-leaf loss-fits rows v gl) 0) (< ll 0) (> ll 1152921504606846975) (< ll rows)) (return -1))
  (if (or (= (call-leaf loss-span32 (ptr-addr logp) pl) 0)
          (= (call-leaf loss-span32 (ptr-addr q) ql) 0)
          (= (call-leaf loss-span32 (ptr-addr g) gl) 0)
          (= (call-leaf loss-span64 (ptr-addr l) ll) 0)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr logp) (* pl 4)) 0)
          (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr logp) (* pl 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v128_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr g) (* gl 4)) 0)) (return -1))
  (let ((r i64 0))
    (while (< r rows)
      (let ((i i64 0) (o i64 (* r v)) (sum f64 0.0))
        (while (< i v)
          (let ((qi f64 (f32->f64 (load-f32 q (+ o i)))))
            (if (not (= (f64-eq qi 0.0) 1))
              (set! sum (f64+ sum (f64* qi (f64- (call-leaf loss-log qi) (f32->f64 (load-f32 logp (+ o i)))))))))
          (set! i (+ i 1)))
        (if (and (= (call-leaf loss-use-simd) 1) (>= v 8)) (call-leaf loss-kl-grad-simd q g o v scale)
          (progn (set! i 0)
            (while (< i v)
              (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
              (set! i (+ i 1)))))
        (put-f64! l r (f64* sum (f32->f64 scale))))
      (set! r (+ r 1)))
    (return 0)))
  ))

;; x86-64 retains unsigned 64-bit validation, including synthetic high spans.
(def v128-loss-x64-policy ()
  '(
(def v128_loss_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< an 0) (< bn 0)) (return -1))
  (if (or (and (> an 0) (= a 0)) (and (> bn 0) (= b 0))
          (u> an (bit-not a)) (u> bn (bit-not b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return
    (cond
      ((u<= a b) (if (u< (- b a) an) 1 0))
      ((u< (- a b) bn) 1)
      (t 0))))
(def- loss-span32 ((a u64) (len i64)) -> i64
  (if (or (< len 0) (> len 2305843009213693951)) (return 0))
  (if (or (and (> len 0) (= a 0)) (u> len (shr (bit-not a) 2))) (return 0))
  (return 1))
(def- loss-span64 ((a u64) (len i64)) -> i64
  (if (or (< len 0) (> len 1152921504606846975)) (return 0))
  (if (or (and (> len 0) (= a 0)) (u> len (shr (bit-not a) 3))) (return 0))
  (return 1))
  ))

;; AArch64 strips only the top byte for validation, never for memory access.
(def v128-loss-a64-policy ()
  '(
(def v128_loss_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< an 0) (< bn 0)) (return -1))
  (let ((x u64 (bit-and a 0x00ffffffffffffff)) (y u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= x 0) (= y 0) (u> an (- 72057594037927936 x))
            (u> bn (- 72057594037927936 y))) (return -1))
    (return (if (and (> an 0) (> bn 0) (u< x (+ y bn)) (u< y (+ x an))) 1 0))))
(def- loss-span32 ((a u64) (len i64)) -> i64
  (if (or (< len 0) (> len 2305843009213693951)) (return 0))
  (let ((x u64 (bit-and a 0x00ffffffffffffff)))
    (if (or (= x 0) (u> len (shr (- 72057594037927936 x) 2))) (return 0))
    (return 1)))
(def- loss-span64 ((a u64) (len i64)) -> i64
  (if (or (< len 0) (> len 1152921504606846975)) (return 0))
  (let ((x u64 (bit-and a 0x00ffffffffffffff)))
    (if (or (= x 0) (u> len (shr (- 72057594037927936 x) 3))) (return 0))
    (return 1)))
  ))

;; Select the x86-64 address policy alongside the shared arithmetic leaves.
(def v128-loss-x64 () (append (v128-loss-common) (v128-loss-x64-policy)))
;; Select the AArch64 address policy alongside the same arithmetic leaves.
(def v128-loss-a64 () (append (v128-loss-common) (v128-loss-a64-policy)))
