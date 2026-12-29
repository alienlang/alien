;;; Freestanding 8-lane policy optimization leaves, --allow-fp-simd --verify-ir.
;;; Call v256_rl_init once before concurrent use, passing 1 iff ALIEN_NO_AVX2
;;; has any non-empty value. Each object owns its compiler-generated probe word;
;;; no user mutable statics, atomics, libc, allocation or runtime dependencies.
;;; Native dispatch requires AVX2 + FMA + F16C and OS-enabled XMM/YMM state.
;;; Callers must use RNE with FTZ/DAZ off. No FP flags are cleared or hidden.
;;; Finite outputs target abs(error)/max(1,abs(reference)) < 1e-5, not correct
;;; rounding. Ordinary inexact/underflow and genuine invalid/overflow remain
;;; observable. Masked operands are never evaluated. Extreme finite operands
;;; retry in f64 before speculative f32 overflow; true nonfinite data may trap.
;;; Lengths count elements (bytes for PPO masks). Validate FULL declared spans,
;;; even on empty calls. Required pointers are non-null. Inputs may alias each
;;; other; outputs must not alias any declared span. Rejection writes nothing.

;; Nonzero spans must not wrap the address space. The last byte may be UINT64_MAX.
(def- rl-wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Returns 1 for intersecting byte ranges, 0 for disjoint ranges, -1 for wrap.
(def v256_rl_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf rl-wraps a an) 0) (!= (call-leaf rl-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Check element-to-byte overflow BEFORE multiplication, then the entire span.
(def- rl-f32-span ((p u64) (len i64) (n i64)) -> i64
  (if (or (= p 0) (< len 0) (< len n) (> len 4611686018427387903)) (return -1))
  (return (if (!= (call-leaf rl-wraps p (* len 4)) 0) -1 0)))

;; Shared range and alias checks for paired-input, paired-output token leaves.
(def- rl-token-spans ((n i64) (d u64) (dn i64) (g u64) (gn i64) (a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< n 0) (> n 1073741824) (< (call-leaf rl-f32-span d dn n) 0) (< (call-leaf rl-f32-span g gn n) 0)
        (< (call-leaf rl-f32-span a an n) 0) (< (call-leaf rl-f32-span b bn n) 0))
    (return -1))
  (if (or (!= (call-leaf v256_rl_check_overlap d (* dn 4) g (* gn 4)) 0)
        (!= (call-leaf v256_rl_check_overlap d (* dn 4) a (* an 4)) 0)
        (!= (call-leaf v256_rl_check_overlap d (* dn 4) b (* bn 4)) 0)
        (!= (call-leaf v256_rl_check_overlap g (* gn 4) a (* an 4)) 0)
        (!= (call-leaf v256_rl_check_overlap g (* gn 4) b (* bn 4)) 0))
    (return -1))
  (return 0))

;; Check PPO's optional nonzero-byte mask and required advantage span.
(def- rl-ppo-spans ((n i64) (loss u64) (dn i64) (grad u64) (gn i64)
                    (adv u64) (an i64) (mask u64) (mn i64)) -> i64
  (if (or (< (call-leaf rl-f32-span adv an n) 0)
        (!= (call-leaf v256_rl_check_overlap loss (* dn 4) adv (* an 4)) 0)
        (!= (call-leaf v256_rl_check_overlap grad (* gn 4) adv (* an 4)) 0))
    (return -1))
  (if (= mask 0) (return (if (= mn 0) 0 -1)))
  (if (or (< mn 0) (< mn n) (!= (call-leaf rl-wraps mask mn) 0)
        (!= (call-leaf v256_rl_check_overlap loss (* dn 4) mask mn) 0)
        (!= (call-leaf v256_rl_check_overlap grad (* gn 4) mask mn) 0))
    (return -1))
  (return 0))

;; exp(x)-1-x for |x| <= 0.5. Horner coefficients are 1/j! for j=2..12.
(def- rl-k3-small ((x f64)) -> f64
  (let* ((p f64 (f64+ (f64* x 2.08767569878681e-9) 2.505210838544172e-8))
         (p f64 (f64+ (f64* x p) 2.755731922398589e-7))
         (p f64 (f64+ (f64* x p) 2.7557319223985893e-6))
         (p f64 (f64+ (f64* x p) 2.48015873015873e-5))
         (p f64 (f64+ (f64* x p) 0.0001984126984126984))
         (p f64 (f64+ (f64* x p) 0.001388888888888889))
         (p f64 (f64+ (f64* x p) 0.008333333333333333))
         (p f64 (f64+ (f64* x p) 0.041666666666666664))
         (p f64 (f64+ (f64* x p) 0.16666666666666666))
         (p f64 (f64+ (f64* x p) 0.5)))
    (return (f64* (f64* x x) p))))

;; exp(x) in f64 for f32 inputs/outputs. Beyond +/-700 even multiplication by
;; the smallest/largest nonzero f32 cannot recover a finite nonzero f32 result.
(def- rl-exp ((x f64)) -> f64
  (cond ((= (f64-eq x x) 0) (return x))
    ((= (f64-gt x 700.0) 1) (return (bits->f64 0x7ff0000000000000)))
    ((= (f64-lt x -700.0) 1) (return 0.0)))
  (let* ((k i64 (f64->i64 (f64+ (f64* x 1.4426950408889634) (if (= (f64-lt x 0.0) 1) -0.5 0.5))))
         (kf f64 (i64->f64 k))
         (r f64 (f64- (f64- x (f64* kf 0.6931471803691238)) (f64* kf 0.00000000019082149292705877)))
         (p f64 (f64+ 1.0 (f64+ r (call-leaf rl-k3-small r)))))
    (return (f64* p (bits->f64 (shl (+ k 1023) 52))))))

;; Scalar fallback and exceptional-block path. The first input minus the
;; second is the log-ratio for either operation. PPO uses the unclipped
;; derivative at equality and ignores masked operands before loading them.
(def- rl-tokens-scalar ((lo i64) (end i64) (d (ptr f32 mut)) (g (ptr f32 mut))
                        (a (ptr f32)) (b (ptr f32)) (adv (ptr f32)) (mask (ptr u8)) (ppo i64) (param f32)) -> i64
  (let ((i i64 lo) (p f64 (f32->f64 param)))
    (while (< i end)
      (if (and (= ppo 1) (not (ptr-null? mask)) (= (ptr-load-u8 mask i) 0))
        (progn (put-f32! d i 0.0) (put-f32! g i 0.0))
        (let* ((x f64 (f64- (f32->f64 (load-f32 a i)) (f32->f64 (load-f32 b i))))
               (small i64 (if (= (f64-le (f64-abs x) 0.5) 1) 1 0))
               (k3 f64 (if (= small 1) (call-leaf rl-k3-small x) 0.0))
               (r f64 (if (= small 1) (f64+ 1.0 (f64+ x k3)) (call-leaf rl-exp x)))
               (rm1 f64 (if (= small 1) (f64+ x k3) (f64- r 1.0))))
          (if (= ppo 1)
            (let ((w f64 (f32->f64 (load-f32 adv i))))
              (cond
                ((= (f64-eq w 0.0) 1) (put-f32! d i 0.0) (put-f32! g i 0.0))
                ((and (= (f64-gt w 0.0) 1) (= (f64-gt rm1 p) 1))
                 (put-f32! d i (f64->f32 (f64-neg (f64* (f64+ 1.0 p) w)))) (put-f32! g i 0.0))
                ((and (= (f64-lt w 0.0) 1) (= (f64-lt rm1 (f64-neg p)) 1))
                 (put-f32! d i (f64->f32 (f64-neg (f64* (f64- 1.0 p) w)))) (put-f32! g i 0.0))
                (t
                 (let* ((ratio f64 (if (and (= (f64-eq r 0.0) 1) (= (f64-lt x -700.0) 1)
                                             (= (f64-gt x (bits->f64 0xfff0000000000000)) 1)
                                             (= (f64-gt (f64-abs w) 3.4028234663852886e38) 1)) 1.0 r))
                        (v f32 (f64->f32 (f64-neg (f64* ratio w)))))
                   (put-f32! d i v) (put-f32! g i v)))))
            (progn
              (put-f32! d i (f64->f32 (cond ((= small 1) k3) ((= (f64-gt x 700.0) 1) r) (else (f64- rm1 x)))))
              (put-f32! g i (if (= (f64-eq p 0.0) 1) 0.0 (f64->f32 (f64* (f64-neg p) rm1))))))))
      (set! i (+ i 1))))
  (return 0))

;; Pack eight nonzero-byte indicators into the low eight bits. Add 127 to
;; each low seven-bit field without carry, OR back the original high bits,
;; then multiply the separated high bits into their positions in the top byte.
(def- rl-mask-eight ((x i64)) -> i64
  (let ((flags i64 (bit-and 0x8080808080808080 (bit-or x (+ (bit-and x 0x7f7f7f7f7f7f7f7f) 0x7f7f7f7f7f7f7f7f)))))
    (return (shr (* flags 0x0002040810204081) 56))))

;; Only full 8-byte masks use a word load. Partial masks stay in scalar tails.
(def- rl-mask ((mask (ptr u8)) (i i64)) -> i64
  (let-mv ((words (ptr u64)) (j i64)) (call-leaf rl-mask-words (ptr-addr mask) i)
    (return (call-leaf rl-mask-eight (ptr-load-u64 words j)))))

;; Same byte address with a word index. x86-64 permits unaligned word loads.
(def- rl-mask-words ((addr i64) (i i64)) -> (values (ptr u64) i64)
  (return (values addr (shr i 3))))

;; Full 8-lane exp reduction, PPO clip and k3. Finite |x| <= 80 gives normal
;; finite exp. Masked blocks, outliers and ambiguous clip decisions retry in
;; f64 without live vectors across the call. TwoDiff recovers subtraction
;; error e, entering exp and k3 to first order. Scalar tails never overread.
(def- rl-tokens-wide ((n i64) (d (ptr f32 mut)) (g (ptr f32 mut)) (a (ptr f32)) (b (ptr f32))
                     (adv (ptr f32)) (mask (ptr u8)) (ppo i64) (param f32)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0) (hi i64 (f32->bits (f32+ 1.0 param))) (lo i64 (f32->bits (f32-max 0.0 (f32- 1.0 param))))
        (negp i64 (bit-xor (f32->bits param) 0x80000000)))
    (while (<= i (- n 8))
      (let* ((k i64 (if (and (= ppo 1) (not (ptr-null? mask))) (call-leaf rl-mask mask i) 255))
             (retry i64 (if (= k 255) 0 1)))
        (if (= retry 0)
        (let* ((zero f32x8 (v256-setzero-f32)) (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
               (ab i32x8 (v256-set1-i32 0x7fffffff)) (sign i32x8 (v256-set1-i32 0x80000000))
               (onebits i32x8 (v256-set1-i32 0x3f800000))
               (va f32x8 (v256-loadu-f32 a i)) (vb f32x8 (v256-loadu-f32 b i))
               ;; Integer magnitude checks precede ALL floating subtraction.
               ;; |operand| <= 2^125 leaves ample headroom for TwoDiff too.
               (sa i32x8 (v256-sub-i32 (v256-and-i256 (v256-cast-f32->i256 va) ab) (v256-set1-i32 0x7e000001)))
               (sb i32x8 (v256-sub-i32 (v256-and-i256 (v256-cast-f32->i256 vb) ab) (v256-set1-i32 0x7e000001)))
               (bounded f32x8 (v256-cast-i256->f32 (v256-or-i256 onebits (v256-and-i256 (v256-and-i256 sa sb) sign)))))
          (if (!= (v256-movemask-f32 bounded) 255)
            (set! retry 1)
            (let* ((x f32x8 (v256-sub-f32 va vb))
               (ax i32x8 (v256-and-i256 (v256-cast-f32->i256 x) ab))
               (sx i32x8 (v256-sub-i32 ax (v256-set1-i32 0x42a00001)))
               (w f32x8 (if (= ppo 1) (v256-loadu-f32 adv i) zero))
               (sw i32x8 (v256-sub-i32 (v256-and-i256 (v256-cast-f32->i256 w) ab) (v256-set1-i32 0x7f800000)))
               (safe f32x8 (v256-cast-i256->f32 (v256-or-i256 onebits (v256-and-i256 (v256-and-i256 sx sw) sign)))))
          (if (!= (v256-movemask-f32 safe) 255)
            (set! retry 1)
            ;; Adding 383.5 and dropping the mantissa rounds x/log(2) into
            ;; q = 383 + k. Eight doublings put (127 + k) in the exponent
            ;; and the 256 offset in the sign bit, which we discard.
            (let* ((va f32x8 (v256-loadu-f32 a i)) (vb f32x8 (v256-loadu-f32 b i))
                   (bv f32x8 (v256-sub-f32 x va))
                   (e f32x8 (v256-sub-f32 (v256-sub-f32 va (v256-sub-f32 x bv)) (v256-add-f32 vb bv)))
                   (q i32x8 (v256-and-i256 (v256-cast-f32->i256
                                             (v256-fmadd-f32 x (v256-cast-i256->f32 (v256-set1-i32 0x3fb8aa3b)) (v256-cast-i256->f32 (v256-set1-i32 0x43bfc000))))
                              (v256-set1-i32 -32768)))
                   (kf f32x8 (v256-sub-f32 (v256-cast-i256->f32 q) (v256-cast-i256->f32 (v256-set1-i32 0x43bf8000))))
                   (r f32x8 (v256-fmadd-f32 kf (v256-cast-i256->f32 (v256-set1-i32 0x395e8083))
                               (v256-fmadd-f32 kf (v256-cast-i256->f32 (v256-set1-i32 0xbf318000)) x)))
                   (p f32x8 (v256-fmadd-f32 r (v256-cast-i256->f32 (v256-set1-i32 0x39500d01)) (v256-cast-i256->f32 (v256-set1-i32 0x3ab60b61))))
                   (p f32x8 (v256-fmadd-f32 r p (v256-cast-i256->f32 (v256-set1-i32 0x3c088889))))
                   (p f32x8 (v256-fmadd-f32 r p (v256-cast-i256->f32 (v256-set1-i32 0x3d2aaaab))))
                   (p f32x8 (v256-fmadd-f32 r p (v256-cast-i256->f32 (v256-set1-i32 0x3e2aaaab))))
                   (p f32x8 (v256-fmadd-f32 r p (v256-cast-i256->f32 (v256-set1-i32 0x3f000000))))
                   (rr f32x8 (v256-mul-f32 r r))
                   (q i32x8 (v256-add-i32 q q)) (q i32x8 (v256-add-i32 q q))
                   (q i32x8 (v256-add-i32 q q)) (q i32x8 (v256-add-i32 q q))
                   (q i32x8 (v256-add-i32 q q)) (q i32x8 (v256-add-i32 q q))
                   (q i32x8 (v256-add-i32 q q)) (q i32x8 (v256-add-i32 q q))
                   (scale f32x8 (v256-cast-i256->f32 (v256-and-i256 q ab))))
              (if (= ppo 1)
                (let* ((ratio f32x8 (v256-mul-f32 scale (v256-fmadd-f32 rr p (v256-add-f32 one r))))
                       (ratio f32x8 (v256-fmadd-f32 ratio e ratio))
                       (high f32x8 (v256-cast-i256->f32 (v256-set1-i32 hi)))
                       (low f32x8 (v256-cast-i256->f32 (v256-set1-i32 lo)))
                       (hg f32x8 (v256-sub-f32 high ratio)) (lg f32x8 (v256-sub-f32 ratio low))
                       (habs f32x8 (v256-cast-i256->f32 (v256-and-i256 ab (v256-cast-f32->i256 hg))))
                       (labs f32x8 (v256-cast-i256->f32 (v256-and-i256 ab (v256-cast-f32->i256 lg))))
                       (tol f32x8 (v256-mul-f32 ratio (v256-cast-i256->f32 (v256-set1-i32 0x3749539c))))
                       (near f32x8 (v256-sub-f32 tol (v256-min-f32 habs labs))))
                  (if (and (= (f32-eq param 0.0) 0)
                        (or (!= (v256-movemask-f32 near) 255)
                          (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-set1-i32 1)
                                (v256-and-i256 ab (v256-cast-f32->i256 near)))) 0)))
                    (set! retry 1)
                    ;; At eps=0, use the sign of -x rather than rounded exp(x)-1.
                    (let* ((clamp f32x8 (v256-min-f32 high (v256-max-f32 low ratio)))
                           (gap f32x8 (if (= (f32-eq param 0.0) 1) (v256-sub-f32 zero x) (v256-sub-f32 clamp ratio)))
                           (gb i32x8 (v256-cast-f32->i256 gap))
                           (ws i32x8 (v256-cast-f32->i256 w))
                           (z i32x8 (v256-sub-i32 (v256-and-i256 gb ab) (v256-set1-i32 1)))
                           (strict i32x8 (v256-and-i256 (v256-xor-i256 gb ws) (v256-xor-i256 z sign)))
                           (keep f32x8 (v256-max-f32 zero (v256-cast-i256->f32 (v256-or-i256 onebits (v256-and-i256 strict sign)))))
                           (unclip f32x8 (v256-mul-f32 keep ratio))
                           (chosen f32x8 (v256-fmadd-f32 (v256-sub-f32 one keep) clamp unclip))
                           (weight f32x8 (v256-sub-f32 zero w)))
                      (v256-storeu-f32 d i (v256-mul-f32 chosen weight))
                      (v256-storeu-f32 g i (v256-mul-f32 unclip weight)))))
                (let* ((sm1 f32x8 (v256-sub-f32 scale one))
                       (rm1 f32x8 (v256-fmadd-f32 (v256-fmadd-f32 rr p r) scale sm1))
                       (k3 f32x8 (v256-fmadd-f32 rr (v256-mul-f32 p scale)
                                     (v256-fmadd-f32 r scale (v256-sub-f32 sm1 x))))
                       (k3 f32x8 (v256-fmadd-f32 rm1 e k3))
                       (rm1 f32x8 (v256-fmadd-f32 (v256-add-f32 rm1 one) e rm1))
                       (beta f32x8 (v256-cast-i256->f32 (v256-set1-i32 negp))))
                  (v256-storeu-f32 d i k3)
                  (v256-storeu-f32 g i (v256-mul-f32 beta rm1))))))))))
        (if (= retry 1) (call-leaf rl-tokens-scalar i (+ i 8) d g a b adv mask ppo param))
        (set! i (+ i 8))))
    ;; The backend emits vzeroupper before this scalar call and on returns.
    (if (< i n) (call-leaf rl-tokens-scalar i n d g a b adv mask ppo param)))
  (return 0))

;; PPO/GRPO unreduced negative clipped surrogate and its logp gradient.
;; Nonzero mask bytes enable tokens; NULL/0 enables all. Clip epsilon must
;; be finite and nonnegative. Zero advantage yields zero loss and gradient.
(def v256_ppo_clip_loss_grad_f32 ((n i64) (d (ptr f32 mut)) (dn i64) (g (ptr f32 mut)) (gn i64)
                                (a (ptr f32)) (an i64) (b (ptr f32)) (bn i64) (w (ptr f32)) (wn i64)
                                (mask (ptr u8)) (mn i64) (eps f32)) -> i64
  (if (or (= (f32-ge eps 0.0) 0) (= (f32-le eps 3.4028234663852886e38) 0)
        (< (call-leaf rl-token-spans n (ptr-addr d) dn (ptr-addr g) gn (ptr-addr a) an (ptr-addr b) bn) 0)
        (< (call-leaf rl-ppo-spans n (ptr-addr d) dn (ptr-addr g) gn (ptr-addr w) wn (ptr-addr mask) mn) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 8) (cpu-has-avx2-fma)) (return (call-leaf rl-tokens-wide n d g a b w mask 1 eps)))
  (return (call-leaf rl-tokens-scalar 0 n d g a b w mask 1 eps)))

;; KL shares the loop ABI with PPO but does not consume a mask.
(def- rl-no-mask () -> (values (ptr u8) i64) (return (values 0 0)))

;; Unweighted k3 = exp(ref-logp)-1-(ref-logp) and the logp gradient of
;; beta*k3. Beta must be finite and nonnegative; zero beta zeroes the gradient.
(def v256_kl_k3_penalty_f32 ((n i64) (d (ptr f32 mut)) (dn i64) (g (ptr f32 mut)) (gn i64)
                            (logp (ptr f32)) (ln i64) (ref (ptr f32)) (rn i64) (beta f32)) -> i64
  (if (or (= (f32-ge beta 0.0) 0) (= (f32-le beta 3.4028234663852886e38) 0)
        (< (call-leaf rl-token-spans n (ptr-addr d) dn (ptr-addr g) gn (ptr-addr logp) ln (ptr-addr ref) rn) 0))
    (return -1))
  (if (= n 0) (return 0))
  (let-mv ((mask (ptr u8)) (unused i64)) (call-leaf rl-no-mask)
    (if (and (>= n 8) (cpu-has-avx2-fma)) (return (call-leaf rl-tokens-wide n d g ref logp ref mask 0 beta)))
    (return (call-leaf rl-tokens-scalar 0 n d g ref logp ref mask 0 beta))))

;; Shift and compensate the widened mean so even a constant group with large
;; offset has an exact center. Nonfinite input poisons only its own group.
(def- rl-group-mean ((x (ptr f32)) (start i64) (end i64)) -> f64
  (let ((i i64 start) (origin f64 (f32->f64 (load-f32 x start))) (sum f64 0.0) (err f64 0.0))
    (while (< i end)
      (let* ((v f64 (f32->f64 (load-f32 x i))) (y f64 (f64- (f64- v origin) err)) (next f64 (f64+ sum y)))
        (if (= (bit-and (f64->bits v) 0x7ff0000000000000) 0x7ff0000000000000)
          (return (bits->f64 0x7ff8000000000000)))
        (set! err (f64- (f64- next sum) y))
        (set! sum next))
      (set! i (+ i 1)))
    (return (f64+ origin (f64/ sum (i64->f64 (- end start)))))))

;; Widened variance and normalization cover extreme ranges without f32
;; overflow, and preserve tiny standard deviations with subnormal epsilon.
(def- rl-group-scalar ((d (ptr f32 mut)) (x (ptr f32)) (start i64) (end i64) (mean f64) (eps f32)) -> i64
  (let ((i i64 start) (ss f64 0.0))
    (while (< i end)
      (let ((v f64 (f64- (f32->f64 (load-f32 x i)) mean))) (set! ss (f64+ ss (f64* v v))))
      (set! i (+ i 1)))
    (let ((den f64 (f64+ (f64-sqrt (f64/ ss (i64->f64 (- end start)))) (f32->f64 eps))))
      (set! i start)
      (while (< i end)
        (put-f32! d i (f64->f32 (f64/ (f64- (f32->f64 (load-f32 x i)) mean) den)))
        (set! i (+ i 1)))))
  (return 0))

;; Accumulate bounded deviations in 8-lane blocks. Integer checks precede
;; subtract/square, so even exceptional inputs cannot overflow speculatively.
(def- rl-group-ss-wide ((x (ptr f32)) (start i64) (end i64) (hi i64) (lo i64)) -> f64
  (attrs avx2-fma)
  (let ((i i64 start) (ss f64 0.0))
    (while (<= i (- end 8))
      (let ((stop i64 (if (< (- end i) 256) (- end (bit-and (- end i) 7)) (+ i 256)))
            (sum f32x8 (v256-setzero-f32))
            (h f32x8 (v256-cast-i256->f32 (v256-set1-i32 hi)))
            (l f32x8 (v256-cast-i256->f32 (v256-set1-i32 lo)))
            (ab i32x8 (v256-set1-i32 0x7fffffff)))
        (while (< i stop)
          (let* ((v f32x8 (v256-loadu-f32 x i))
                 (bad i32x8 (v256-cmpgt-i32 (v256-and-i256 ab (v256-cast-f32->i256 v)) (v256-set1-i32 0x5bb1a2bc))))
            (if (!= (v256-movemask-i8 bad) 0) (return -1.0))
            (let ((z f32x8 (v256-sub-f32 (v256-sub-f32 v h) l)))
              (set! sum (v256-fmadd-f32 z z sum))))
          (set! i (+ i 8)))
        (set! ss (f64+ ss (f32->f64 (v256-hsum-f32 sum))))))
    ;; No vector is live across scalar tail work; vzeroupper is automatic.
    (let ((h f64 (f32->f64 (bits->f32 hi))) (l f64 (f32->f64 (bits->f32 lo))))
      (while (< i end)
        (let ((z f64 (f64- (f64- (f32->f64 (load-f32 x i)) h) l)))
          (set! ss (f64+ ss (f64* z z))))
        (set! i (+ i 1))))
    (return ss)))

;; Full-vector output followed by a split-mean scalar tail, never adjacent rows.
(def- rl-group-out-wide ((d (ptr f32 mut)) (x (ptr f32)) (start i64) (end i64) (hi i64) (lo i64) (scale i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 start))
    (let ((h f32x8 (v256-cast-i256->f32 (v256-set1-i32 hi)))
          (l f32x8 (v256-cast-i256->f32 (v256-set1-i32 lo)))
          (s f32x8 (v256-cast-i256->f32 (v256-set1-i32 scale))))
      (while (<= i (- end 8))
        (let* ((v f32x8 (v256-loadu-f32 x i)) (z f32x8 (v256-sub-f32 (v256-sub-f32 v h) l)))
          (v256-storeu-f32 d i (v256-mul-f32 z s)))
        (set! i (+ i 8))))
    (let ((h f32 (bits->f32 hi)) (l f32 (bits->f32 lo)) (s f32 (bits->f32 scale)))
      (while (< i end)
        (put-f32! d i (f32* (f32- (f32- (load-f32 x i) h) l) s))
        (set! i (+ i 1)))))
  (return 0))

;; Attempt the vector variance and output only within their safe range.
(def- rl-group-wide ((d (ptr f32 mut)) (x (ptr f32)) (start i64) (end i64) (mean f64) (eps f32)) -> i64
  (attrs avx2-fma)
  (if (= (f64-le (f64-abs mean) 1.0e17) 1)
    (let* ((h f32 (f64->f32 mean)) (hi i64 (f32->bits h)) (lo i64 (f32->bits (f64->f32 (f64- mean (f32->f64 h)))))
           (ss f64 (call-leaf rl-group-ss-wide x start end hi lo))
           (var f64 (f64/ ss (i64->f64 (- end start)))))
      (if (= (f64-ge var 1.0e-34) 1)
        (let ((s f64 (f64/ 1.0 (f64+ (f64-sqrt var) (f32->f64 eps)))))
          (return (call-leaf rl-group-out-wide d x start end hi lo (f32->bits (f64->f32 s))))))))
  (return (call-leaf rl-group-scalar d x start end mean eps)))

;; Normalize rows of rewards using population std and (std + eps). Epsilon
;; must be finite and positive. Both dimensions and their product are <= 2^30.
;; Rows shorter than 16 go directly to the same widened scalar implementation: with one
;; block plus a tail the vector path is about 10% slower than scalar.
(def v256_group_adv_norm_f32 ((groups i64) (width i64) (d (ptr f32 mut)) (dn i64) (x (ptr f32)) (xn i64) (eps f32)) -> i64
  (if (or (< groups 0) (> groups 1073741824) (< width 0) (> width 1073741824)
        (= (f32-gt eps 0.0) 0) (= (f32-le eps 3.4028234663852886e38) 0))
    (return -1))
  (let ((n i64 (* groups width)))
    (if (or (> n 1073741824) (< (call-leaf rl-f32-span (ptr-addr d) dn n) 0) (< (call-leaf rl-f32-span (ptr-addr x) xn n) 0)
          (!= (call-leaf v256_rl_check_overlap (ptr-addr d) (* dn 4) (ptr-addr x) (* xn 4)) 0))
      (return -1))
    (if (= n 0) (return 0))
    (let ((start i64 0))
      (while (< start n)
        (let* ((end i64 (+ start width)) (mean f64 (call-leaf rl-group-mean x start end)))
          (if (and (>= width 16) (cpu-has-avx2-fma))
            (call-leaf rl-group-wide d x start end mean eps)
            (call-leaf rl-group-scalar d x start end mean eps))
          (set! start end)))))
  (return 0))

;; Initialize once before threads; off != 0 disables native AVX2 for this object.
(def v256_rl_init ((off i64)) -> i64 (cpu-features-init! off) (return 0))

;; Reports the initialized AVX2 + FMA + F16C and OS-state predicate.
(def v256_rl_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))

;; Preserve the landed active-query ABI alongside the explicit AVX2 query.
(def v256_rl_active () -> i64 (return (call-leaf v256_rl_has_avx2)))
