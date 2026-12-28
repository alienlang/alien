;;; Freestanding x86-64 policy optimization leaves. Build with --allow-fp-simd.
;;; Lengths count elements (bytes for the optional PPO mask). Required pointers
;;; are non-null even for empty work. Inputs may alias one another, but writes
;;; must not alias any accessed range. A rejected call returns -1 without writes.

;; Nonzero spans must not wrap the address space. The last byte may be UINT64_MAX.
(def- rl-wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Returns 1 for intersecting byte ranges, 0 for disjoint ranges, -1 for wrap.
(def v512_rl_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf rl-wraps a an) 0) (!= (call-leaf rl-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; The byte span of n f32 elements must be present, even when n is zero.
(def- rl-f32-span ((p u64) (len i64) (n i64)) -> i64
  (return (if (or (= p 0) (< len n) (!= (call-leaf rl-wraps p (* n 4)) 0)) -1 0)))

;; Shared range and alias checks for paired-input, paired-output token leaves.
(def- rl-token-spans ((n i64) (d u64) (dn i64) (g u64) (gn i64) (a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< n 0) (> n 1073741824) (< (call-leaf rl-f32-span d dn n) 0) (< (call-leaf rl-f32-span g gn n) 0)
        (< (call-leaf rl-f32-span a an n) 0) (< (call-leaf rl-f32-span b bn n) 0))
    (return -1))
  (let ((size i64 (* n 4)))
    (if (or (!= (call-leaf v512_rl_check_overlap d size g size) 0)
          (!= (call-leaf v512_rl_check_overlap d size a size) 0) (!= (call-leaf v512_rl_check_overlap d size b size) 0)
          (!= (call-leaf v512_rl_check_overlap g size a size) 0) (!= (call-leaf v512_rl_check_overlap g size b size) 0))
      (return -1)))
  (return 0))

;; Check PPO's optional nonzero-byte mask and required advantage span.
(def- rl-ppo-spans ((n i64) (loss u64) (grad u64) (adv u64) (an i64) (mask u64) (mn i64)) -> i64
  (let ((size i64 (* n 4)))
    (if (or (< (call-leaf rl-f32-span adv an n) 0)
          (!= (call-leaf v512_rl_check_overlap loss size adv size) 0)
          (!= (call-leaf v512_rl_check_overlap grad size adv size) 0))
      (return -1))
    (if (= mask 0) (return (if (= mn 0) 0 -1)))
    (if (or (< mn n) (!= (call-leaf rl-wraps mask n) 0)
          (!= (call-leaf v512_rl_check_overlap loss size mask n) 0)
          (!= (call-leaf v512_rl_check_overlap grad size mask n) 0))
      (return -1)))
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

;; Collect nonzero PPO mask bytes, taking the word path only for full vectors.
(def- rl-mask ((mask (ptr u8)) (i i64) (n i64)) -> i64
  (if (= n 16)
    (let-mv ((words (ptr u64)) (j i64)) (call-leaf rl-mask-words (ptr-addr mask) i)
      (return (bit-or (call-leaf rl-mask-eight (ptr-load-u64 words j))
                     (shl (call-leaf rl-mask-eight (ptr-load-u64 words (+ j 1))) 8)))))
  (let ((j i64 0) (bits i64 0))
    (while (< j n)
      (if (!= (ptr-load-u8 mask (+ i j)) 0) (set! bits (bit-or bits (shl 1 j))))
      (set! j (+ j 1)))
    (return bits)))

;; Same byte address with a word index. x86-64 permits unaligned word loads.
(def- rl-mask-words ((addr i64) (i i64)) -> (values (ptr u64) i64)
  (return (values addr (shr i 3))))

;; Shared 16-lane exp reduction, PPO clip and k3. Finite |x| <= 80 guarantees
;; a normal, finite exp. Outliers and ambiguous PPO clip decisions are retried
;; in f64, with no vector live across either fallback call. There is no 16-lane
;; f32->f64 conversion, so TwoDiff recovers the rounding error e of x = a - b:
;; x + e is the exact (f64) log-ratio, and e enters exp and k3 to first order.
(def- rl-tokens-wide ((n i64) (d (ptr f32 mut)) (g (ptr f32 mut)) (a (ptr f32)) (b (ptr f32))
                     (adv (ptr f32)) (mask (ptr u8)) (ppo i64) (param f32)) -> i64
  (attrs avx512)
  (let ((i i64 0) (hi i64 (f32->bits (f32+ 1.0 param))) (lo i64 (f32->bits (f32-max 0.0 (f32- 1.0 param))))
        (negp i64 (bit-xor (f32->bits param) 0x80000000)))
    (while (< i n)
      (let* ((count i64 (if (< (- n i) 16) (- n i) 16)) (tail i64 (- (shl 1 count) 1))
             (k i64 (if (and (= ppo 1) (not (ptr-null? mask))) (call-leaf rl-mask mask i count) tail)) (retry i64 0))
        (let* ((zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0))
               (ab i32x16 (v512-set1-i32 0x7fffffff)) (sign i32x16 (v512-set1-i32 0x80000000))
               (onebits i32x16 (v512-set1-i32 0x3f800000))
               (va f32x16 (v512-maskz-loadu-f32 k a i)) (vb f32x16 (v512-maskz-loadu-f32 k b i))
               ;; Integer magnitude checks precede ALL floating subtraction.
               ;; |operand| <= 2^125 leaves ample headroom for TwoDiff too.
               (sa i32x16 (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 va) ab) (v512-set1-i32 0x7e000001)))
               (sb i32x16 (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 vb) ab) (v512-set1-i32 0x7e000001)))
               (bounded f32x16 (v512-cast-i512->f32 (v512-or-i512 onebits (v512-and-i512 (v512-and-i512 sa sb) sign)))))
          (if (= (f32-gt (v512-reduce-max-f32 bounded) 0.0) 1)
            (set! retry 1)
            (let* ((x f32x16 (v512-sub-f32 va vb))
               (ax i32x16 (v512-and-i512 (v512-cast-f32->i512 x) ab))
               (sx i32x16 (v512-sub-i32 ax (v512-set1-i32 0x42a00001)))
               (w f32x16 (if (= ppo 1) (v512-maskz-loadu-f32 k adv i) zero))
               (sw i32x16 (v512-sub-i32 (v512-and-i512 (v512-cast-f32->i512 w) ab) (v512-set1-i32 0x7f800000)))
               (safe f32x16 (v512-cast-i512->f32 (v512-or-i512 onebits (v512-and-i512 (v512-and-i512 sx sw) sign)))))
          (if (= (f32-gt (v512-reduce-max-f32 safe) 0.0) 1)
            (set! retry 1)
            ;; Adding 383.5 and dropping the mantissa rounds x/log(2) into
            ;; q = 383 + k. Eight doublings put (127 + k) in the exponent
            ;; and the 256 offset in the sign bit, which we discard.
            (let* ((va f32x16 (v512-maskz-loadu-f32 k a i)) (vb f32x16 (v512-maskz-loadu-f32 k b i))
                   (bv f32x16 (v512-sub-f32 x va))
                   (e f32x16 (v512-sub-f32 (v512-sub-f32 va (v512-sub-f32 x bv)) (v512-add-f32 vb bv)))
                   (q i32x16 (v512-and-i512 (v512-cast-f32->i512
                                             (v512-fmadd-f32 x (v512-set1-f32 1.4426950408889634) (v512-set1-f32 383.5)))
                              (v512-set1-i32 -32768)))
                   (kf f32x16 (v512-sub-f32 (v512-cast-i512->f32 q) (v512-set1-f32 383.0)))
                   (r f32x16 (v512-fmadd-f32 kf (v512-set1-f32 0.00021219444005469)
                               (v512-fmadd-f32 kf (v512-set1-f32 -0.693359375) x)))
                   (p f32x16 (v512-fmadd-f32 r (v512-set1-f32 0.0001984126984) (v512-set1-f32 0.001388888889)))
                   (p f32x16 (v512-fmadd-f32 r p (v512-set1-f32 0.008333333333)))
                   (p f32x16 (v512-fmadd-f32 r p (v512-set1-f32 0.04166666667)))
                   (p f32x16 (v512-fmadd-f32 r p (v512-set1-f32 0.1666666667)))
                   (p f32x16 (v512-fmadd-f32 r p (v512-set1-f32 0.5)))
                   (rr f32x16 (v512-mul-f32 r r))
                   (q i32x16 (v512-add-i32 q q)) (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q)) (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q)) (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q)) (q i32x16 (v512-add-i32 q q))
                   (scale f32x16 (v512-cast-i512->f32 (v512-and-i512 q ab))))
              (if (= ppo 1)
                (let* ((ratio f32x16 (v512-mul-f32 scale (v512-fmadd-f32 rr p (v512-add-f32 one r))))
                       (ratio f32x16 (v512-fmadd-f32 ratio e ratio))
                       (high f32x16 (v512-cast-i512->f32 (v512-set1-i32 hi)))
                       (low f32x16 (v512-cast-i512->f32 (v512-set1-i32 lo)))
                       (hg f32x16 (v512-sub-f32 high ratio)) (lg f32x16 (v512-sub-f32 ratio low))
                       (habs f32x16 (v512-cast-i512->f32 (v512-and-i512 ab (v512-cast-f32->i512 hg))))
                       (labs f32x16 (v512-cast-i512->f32 (v512-and-i512 ab (v512-cast-f32->i512 lg))))
                       (tol f32x16 (v512-mul-f32 ratio (v512-set1-f32 0.000012)))
                       (near f32x16 (v512-sub-f32 tol (v512-min-f32 habs labs))))
                  (if (and (= (f32-eq param 0.0) 0) (= (f32-ge (v512-reduce-max-f32 near) 0.0) 1))
                    (set! retry 1)
                    ;; At eps=0, use the sign of -x rather than rounded exp(x)-1.
                    (let* ((clamp f32x16 (v512-min-f32 high (v512-max-f32 low ratio)))
                           (gap f32x16 (if (= (f32-eq param 0.0) 1) (v512-sub-f32 zero x) (v512-sub-f32 clamp ratio)))
                           (gb i32x16 (v512-cast-f32->i512 gap))
                           (ws i32x16 (v512-cast-f32->i512 w))
                           (z i32x16 (v512-sub-i32 (v512-and-i512 gb ab) (v512-set1-i32 1)))
                           (strict i32x16 (v512-and-i512 (v512-xor-i512 gb ws) (v512-xor-i512 z sign)))
                           (keep f32x16 (v512-max-f32 zero (v512-cast-i512->f32 (v512-or-i512 onebits (v512-and-i512 strict sign)))))
                           (unclip f32x16 (v512-mul-f32 keep ratio))
                           (chosen f32x16 (v512-fmadd-f32 (v512-sub-f32 one keep) clamp unclip))
                           (weight f32x16 (v512-sub-f32 zero w)))
                      (v512-mask-storeu-f32! tail d i (v512-maskz-mov-f32 k (v512-mul-f32 chosen weight)))
                      (v512-mask-storeu-f32! tail g i (v512-maskz-mov-f32 k (v512-mul-f32 unclip weight))))))
                (let* ((sm1 f32x16 (v512-sub-f32 scale one))
                       (rm1 f32x16 (v512-fmadd-f32 (v512-fmadd-f32 rr p r) scale sm1))
                       (k3 f32x16 (v512-fmadd-f32 rr (v512-mul-f32 p scale)
                                     (v512-fmadd-f32 r scale (v512-sub-f32 sm1 x))))
                       (k3 f32x16 (v512-fmadd-f32 rm1 e k3))
                       (rm1 f32x16 (v512-fmadd-f32 (v512-add-f32 rm1 one) e rm1))
                       (beta f32x16 (v512-cast-i512->f32 (v512-set1-i32 negp))))
                  (v512-mask-storeu-f32! tail d i k3)
                  (v512-mask-storeu-f32! tail g i (v512-mul-f32 beta rm1)))))))))
        (if (= retry 1) (call-leaf rl-tokens-scalar i (+ i count) d g a b adv mask ppo param))
        (set! i (+ i count)))))
  (return 0))

;; PPO/GRPO unreduced negative clipped surrogate and its logp gradient.
;; Nonzero mask bytes enable tokens; NULL/0 enables all. Clip epsilon must
;; be finite and nonnegative. Zero advantage yields zero loss and gradient.
(def v512_ppo_clip_loss_grad_f32 ((n i64) (d (ptr f32 mut)) (dn i64) (g (ptr f32 mut)) (gn i64)
                                (a (ptr f32)) (an i64) (b (ptr f32)) (bn i64) (w (ptr f32)) (wn i64)
                                (mask (ptr u8)) (mn i64) (eps f32)) -> i64
  (if (or (= (f32-ge eps 0.0) 0) (= (f32-le eps 3.4028234663852886e38) 0)
        (< (call-leaf rl-token-spans n (ptr-addr d) dn (ptr-addr g) gn (ptr-addr a) an (ptr-addr b) bn) 0)
        (< (call-leaf rl-ppo-spans n (ptr-addr d) (ptr-addr g) (ptr-addr w) wn (ptr-addr mask) mn) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf rl-tokens-wide n d g a b w mask 1 eps)))
  (return (call-leaf rl-tokens-scalar 0 n d g a b w mask 1 eps)))

;; KL shares the loop ABI with PPO but does not consume a mask.
(def- rl-no-mask () -> (values (ptr u8) i64) (return (values 0 0)))

;; Unweighted k3 = exp(ref-logp)-1-(ref-logp) and the logp gradient of
;; beta*k3. Beta must be finite and nonnegative; zero beta zeroes the gradient.
(def v512_kl_k3_penalty_f32 ((n i64) (d (ptr f32 mut)) (dn i64) (g (ptr f32 mut)) (gn i64)
                            (logp (ptr f32)) (ln i64) (ref (ptr f32)) (rn i64) (beta f32)) -> i64
  (if (or (= (f32-ge beta 0.0) 0) (= (f32-le beta 3.4028234663852886e38) 0)
        (< (call-leaf rl-token-spans n (ptr-addr d) dn (ptr-addr g) gn (ptr-addr logp) ln (ptr-addr ref) rn) 0))
    (return -1))
  (if (= n 0) (return 0))
  (let-mv ((mask (ptr u8)) (unused i64)) (call-leaf rl-no-mask)
    (if (cpu-has-avx512) (return (call-leaf rl-tokens-wide n d g ref logp ref mask 0 beta)))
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

;; Sum squared centered deviations in 16 lanes in short blocks. Reject an
;; unsafe magnitude before subtracting or squaring. Negative return requests
;; widened statistics and normalization for that group.
(def- rl-group-ss-wide ((x (ptr f32)) (start i64) (end i64) (hi i64) (lo i64)) -> f64
  (attrs avx512)
  (let ((i i64 start) (ss f64 0.0) (h f32x16 (v512-cast-i512->f32 (v512-set1-i32 hi)))
        (l f32x16 (v512-cast-i512->f32 (v512-set1-i32 lo))) (ab i32x16 (v512-set1-i32 0x7fffffff)))
    (while (< i end)
      (let ((stop i64 (if (< (- end i) 256) end (+ i 256))) (sum f32x16 (v512-setzero-f32))
            (mx f32x16 (v512-setzero-f32)) (hi f32x16 (v512-set1-f32 1.0e17)) (lo f32x16 (v512-set1-f32 -1.0e17)))
        (while (< i stop)
          (let* ((k i64 (if (< (- stop i) 16) (- (shl 1 (- stop i)) 1) 65535))
                 (v f32x16 (v512-maskz-loadu-f32 k x i))
                 (av f32x16 (v512-cast-i512->f32 (v512-and-i512 ab (v512-cast-f32->i512 v))))
                 (bounded f32x16 (v512-min-f32 hi (v512-max-f32 lo v)))
                 (z f32x16 (v512-maskz-mov-f32 k (v512-sub-f32 (v512-sub-f32 bounded h) l))))
            (set! mx (v512-max-f32 mx av))
            (set! sum (v512-fmadd-f32 z z sum)))
          (set! i (+ i 16)))
        (if (= (f32-gt (v512-reduce-max-f32 mx) 1.0e17) 1) (return -1.0))
        (set! ss (f64+ ss (f32->f64 (v512-reduce-add-f32 sum))))))
    (return ss)))

;; Center with a split mean, then scale. Masked loads/stores do not touch
;; adjacent groups. The unused lanes multiply finite values only.
(def- rl-group-out-wide ((d (ptr f32 mut)) (x (ptr f32)) (start i64) (end i64) (hi i64) (lo i64) (scale i64)) -> i64
  (attrs avx512)
  (let ((i i64 start) (h f32x16 (v512-cast-i512->f32 (v512-set1-i32 hi)))
        (l f32x16 (v512-cast-i512->f32 (v512-set1-i32 lo))) (s f32x16 (v512-cast-i512->f32 (v512-set1-i32 scale))))
    (while (< i end)
      (let* ((k i64 (if (< (- end i) 16) (- (shl 1 (- end i)) 1) 65535))
             (v f32x16 (v512-maskz-loadu-f32 k x i))
             (z f32x16 (v512-maskz-mov-f32 k (v512-sub-f32 (v512-sub-f32 v h) l))))
        (v512-mask-storeu-f32! k d i (v512-mul-f32 z s)))
      (set! i (+ i 16))))
  (return 0))

;; Attempt the vector variance and output only within their safe range.
(def- rl-group-wide ((d (ptr f32 mut)) (x (ptr f32)) (start i64) (end i64) (mean f64) (eps f32)) -> i64
  (attrs avx512)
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
;; Narrow rows avoid masked-vector setup and use widened scalar statistics.
(def v512_group_adv_norm_f32 ((groups i64) (width i64) (d (ptr f32 mut)) (dn i64) (x (ptr f32)) (xn i64) (eps f32)) -> i64
  (if (or (< groups 0) (> groups 1073741824) (< width 0) (> width 1073741824)
        (= (f32-gt eps 0.0) 0) (= (f32-le eps 3.4028234663852886e38) 0))
    (return -1))
  (let* ((n i64 (* groups width)) (size i64 (* n 4)))
    (if (or (> n 1073741824) (< (call-leaf rl-f32-span (ptr-addr d) dn n) 0) (< (call-leaf rl-f32-span (ptr-addr x) xn n) 0)
          (!= (call-leaf v512_rl_check_overlap (ptr-addr d) size (ptr-addr x) size) 0))
      (return -1))
    (if (= n 0) (return 0))
    (let ((start i64 0))
      (while (< start n)
        (let* ((end i64 (+ start width)) (mean f64 (call-leaf rl-group-mean x start end)))
          (if (and (>= width 16) (cpu-has-avx512))
            (call-leaf rl-group-wide d x start end mean eps)
            (call-leaf rl-group-scalar d x start end mean eps))
          (set! start end)))))
  (return 0))

;; Reports the CPU and environment predicate used by all public dispatchers.
(def v512_rl_active () -> i64 (return (if (cpu-has-avx512) 1 0)))
