;;; Portable four-lane f32 elementwise kernels and fused add + RMSNorm.
;;; Baseline SSE2 on x86-64 and NEON on AArch64; the host enables FP/SIMD.
;;; Build with --allow-fp-simd --verify-ir and exactly one address selector:
;;;
;;;   --quoted-def v128-elem-x64 for --target x86-64-linux and x86-64-none
;;;   --quoted-def v128-elem-a64 for --target aarch64-linux and aarch64-none
;;;
;;; Typed Alien-S has no arch-id query, so the caller picks address validation
;;; at compile time and the selector must match --target. Omitting the
;;; selector fails closed, because the file then contains no leaves. No
;;; environment access or writable dispatch state. The host passes the token
;;; from v128_elem_init to each kernel (use off=1 for ALIEN_NO_SIMD=1).
;;; Pointers designate accessible f32 spans; unaligned pointers work cleanly.
;;; Invalid lengths, nulls, wrapped endpoints and forbidden overlaps return -1
;;; before any access, even for empty work. Read-only inputs may overlap.
;;;
;;; The x86-64 selector keeps the full unsigned address checks. Null means
;;; the address itself is zero and the exported overlap checker refuses it
;;; even for an empty range, no range may wrap past 2^64, and different top
;;; bytes are different memory.
;;;
;;; The AArch64 selector applies Top Byte Ignore (TBI), where the hardware
;;; ignores bits[63:56]. Android MTE and HWASan tags such as 0xb4 and 0xb5
;;; live in that byte, so validation untags every address copy with AND
;;; 0x00ffffffffffffff before the null, endpoint and overlap tests below.
;;; Untagged zero counts as null and is refused even for empty work. A span
;;; or checked range may end exactly at 2^56, but one byte past that limit
;;; is refused. The same low 56 bits under 0xb4 versus 0xb5, or 0xb4 versus
;;; untagged, are the same memory for overlap and for the RMSNorm output
;;; distinctness check. Memory accesses keep the caller's original tagged
;;; pointer, because only the validation copies are untagged. Different
;;; tags are still not exact aliases: an in-place operand must use the
;;; identical tagged pointer, since a second tag for one allocation need
;;; not be the tag the hardware accepts for it.
;;;
;;; A wrong selector is unsafe, not merely strict. The x64 definitions on
;;; AArch64 would accept a tagged null, treat differently tagged aliases as
;;; disjoint and then overwrite an unread input, and accept a span crossing
;;; 2^56 whose accesses wrap in the low 56 bits. The a64 definitions on
;;; x86-64 would strip meaningful high bits, reject valid high ranges, and
;;; conflate distinct addresses. Only the test suite builds the a64
;;; definitions for an x86-64 host, and only so synthetic validation calls
;;; can run natively there.
;;;
;;; FP: ordinary arithmetic can raise IEEE exceptions on active operands.
;;; Abs/neg preserve payload bits, min/max/ReLU/clamp use integer lane ordering
;;; and canonicalize all NaNs, and leaky ReLU/sigmoid/tanh scrub NaNs before FP.
;;; A selected leaky product (including -Inf * 0), residual add, zero RMS with
;;; zero epsilon, nonfinite RMS input, or the final narrowing can raise flags.
;;; Inexact and underflow are not suppressed. Approximation tests assume nearest,
;;; ties-to-even and gradual underflow; sigmoid/tanh are not correctly rounded.
;;; Native tests check sigmoid/tanh against an f64 reference at <6e-7 absolute
;;; error on a dense grid, with separate relative and subnormal sigmoid-tail
;;; checks. RMS tests check normal finite outputs at 5e-6 relative (plus
;;; subnormal rounding slack). These are test thresholds, not universal ULP
;;; guarantees. SIMD bodies and scalar tails need not agree bitwise for the
;;; approximations or NaN arithmetic. NEON FMA rounds once, SSE2 twice.
;;;
;;; In vector code, shuffle 228 of a vector with itself is a lane-preserving
;;; float view, and byte-add with an all-zero vector is a byte view, not a
;;; float conversion. Use integer splats for bit patterns and ABI parameters.

;; Shared leaves occur once; the selected address policy completes the module.
(def v128-elem-common ()
  '(
;; Construct a caller-owned dispatch token. Any nonzero off selects scalar.
(def v128_elem_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Only the enabled token selects the baseline SIMD implementation.
(def v128_elem_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Validated spans go through the selected policy's exported checker, so the
;; untagging, null and endpoint rules exist once and no kernel can drift
;; from them. Spans reach here only after elem-span-ok, so the checker can
;; answer just 0 or 1; empty spans never overlap.
(def- elem-overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (call-leaf v128_elem_check_overlap a an b bn)))

;; Only identical pointers are permitted as an exact writable/read-only
;; alias. The same low bits under another tag reach the overlap check.
(def- elem-partial ((a u64) (b u64) (bytes i64)) -> i64
  (return (if (= a b) 0 (call-leaf elem-overlap a bytes b bytes))))

;; NaN classification uses only integer operations, including for sNaNs.
(def- elem-nan ((bits i64)) -> i64
  (return (if (> (bit-and bits 0x7fffffff) 0x7f800000) 1 0)))

;; Map IEEE bits to increasing integer order, with -0 ordered before +0.
(def- elem-key ((bits i64)) -> i64
  (return (bit-xor bits (if (>= bits 0x80000000) 0xffffffff 0x80000000))))

;; Ignore NaN payload/sign and otherwise select by exact integer ordering.
(def- elem-minmax ((op i64) (a i64) (b i64)) -> i64
  (if (or (= (call-leaf elem-nan a) 1) (= (call-leaf elem-nan b) 1)) (return 0x7fc00000))
  (let ((ka i64 (call-leaf elem-key a)) (kb i64 (call-leaf elem-key b)))
    (return (if (if (= op 4) (< ka kb) (> ka kb)) a b))))

;; Full blocks only, with the tail index returned to the caller.
(def- elem-add ((d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= i (- n 4))
      (put-v128-f32! d i (v128-f32x4-add (load-v128-f32 a i) (load-v128-f32 b i)))
      (set! i (+ i 4)))
    (return i)))

;; Full blocks only; each iteration reads both inputs before writing the alias.
(def- elem-sub ((d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= i (- n 4))
      (put-v128-f32! d i (v128-f32x4-sub (load-v128-f32 a i) (load-v128-f32 b i)))
      (set! i (+ i 4)))
    (return i)))

;; Full blocks only; no padded lanes take part in the arithmetic.
(def- elem-mul ((d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= i (- n 4))
      (put-v128-f32! d i (v128-f32x4-mul (load-v128-f32 a i) (load-v128-f32 b i)))
      (set! i (+ i 4)))
    (return i)))

;; Signed lane ordering is the scalar key with its top bit toggled. Swapping
;; the comparison for min/max selects the correct sign on either zero tie.
(def- elem-minmax4 ((op i64) (d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let* ((i i64 0) (z v128 (v128-splat-u8 0)) (inf i32x4 (v128-splat-i32 0x7f800000))
         (qn v128 (v128-i8x16-add z (v128-splat-i32 0x7fc00000))))
    (while (<= i (- n 4))
      (let* ((x v128 (load-v128-u8 a i)) (y v128 (load-v128-u8 b i))
             (ax i32x4 (v128-i32x4-lshr (v128-i32x4-shl x 1) 1))
             (ay i32x4 (v128-i32x4-lshr (v128-i32x4-shl y 1) 1))
             (nx v128 (v128-i8x16-add z (v128-i32x4-gt ax inf)))
             (ny v128 (v128-i8x16-add z (v128-i32x4-gt ay inf)))
             (nm v128 (v128-u8x16-or nx ny))
             (sx v128 (v128-i8x16-add z (v128-i32x4-lshr (v128-i32x4-ashr x 31) 1)))
             (sy v128 (v128-i8x16-add z (v128-i32x4-lshr (v128-i32x4-ashr y 31) 1)))
             (kx v128 (v128-u8x16-xor x sx)) (ky v128 (v128-u8x16-xor y sy))
             (pick v128 (v128-i8x16-add z (if (= op 4) (v128-i32x4-lt kx ky) (v128-i32x4-gt kx ky))))
             (out v128 (v128-u8x16-xor y (v128-u8x16-and pick (v128-u8x16-xor x y)))))
        (put-v128-u8! d i (v128-u8x16-xor out (v128-u8x16-and nm (v128-u8x16-xor out qn)))))
      (set! i (+ i 4)))
    (return i)))

;; Finish the remainder, or the full span in scalar mode. Division stays exact:
;; the portable v128 surface has no packed divide (do not approximate IEEE div).
(def- elem-bin-tail ((op i64) (d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (start i64) (n i64)) -> i64
  (let ((i i64 start))
    (while (< i n)
      (let* ((x f32 (load-f32 a i)) (y f32 (load-f32 b i))
             (out f32 (cond ((= op 0) (f32+ x y)) ((= op 1) (f32- x y))
                            ((= op 2) (f32* x y)) ((= op 3) (f32/ x y))
                            (else (bits->f32 (call-leaf elem-minmax op (f32->bits x) (f32->bits y)))))))
        (put-f32! d i out))
      (set! i (+ i 1)))
    (return 0)))

;; Binary op IDs: 0 add, 1 sub, 2 mul, 3 div, 4 min, 5 max.
(def v128_binary_f32 ((op i64) (dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64) (simd i64)) -> i64
  (if (or (< op 0) (> op 5) (< n 0) (> n 1073741824)) (return -1))
  (let ((d u64 (ptr-addr dst)) (x u64 (ptr-addr a)) (y u64 (ptr-addr b)))
    (if (or (= (call-leaf elem-span-ok d n) 0) (= (call-leaf elem-span-ok x n) 0)
            (= (call-leaf elem-span-ok y n) 0)) (return -1))
    (let ((bytes i64 (* n 4)))
      (if (or (= (call-leaf elem-partial d x bytes) 1) (= (call-leaf elem-partial d y bytes) 1)) (return -1))))
  (if (= n 0) (return 0))
  (let ((i i64 0))
    (if (and (= simd 1) (>= n 4))
      (cond ((= op 0) (set! i (call-leaf elem-add dst a b n)))
            ((= op 1) (set! i (call-leaf elem-sub dst a b n)))
            ((= op 2) (set! i (call-leaf elem-mul dst a b n)))
            ((>= op 4) (set! i (call-leaf elem-minmax4 op dst a b n)))))
    (if (= i n) (return 0))
    (return (call-leaf elem-bin-tail op dst a b i n))))

;; Abs/neg are bit transforms, including on signaling NaNs.
(def- elem-sign4 ((op i64) (d (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (mask v128 (v128-i8x16-add (v128-splat-u8 0) (v128-splat-i32 (if (= op 0) 0x7fffffff 0x80000000)))))
    (while (<= i (- n 4))
      (let ((v v128 (load-v128-u8 x i)))
        (put-v128-u8! d i (if (= op 0) (v128-u8x16-and v mask) (v128-u8x16-xor v mask))))
      (set! i (+ i 4)))
    (return i)))

;; ReLU clears negative lanes (including -0) but restores a canonical NaN.
(def- elem-relu4 ((d (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (let* ((i i64 0) (z v128 (v128-splat-u8 0)) (inf i32x4 (v128-splat-i32 0x7f800000))
         (qn v128 (v128-i8x16-add z (v128-splat-i32 0x7fc00000))))
    (while (<= i (- n 4))
      (let* ((v v128 (load-v128-u8 x i)) (ab i32x4 (v128-i32x4-lshr (v128-i32x4-shl v 1) 1))
             (valid v128 (v128-i8x16-add z (v128-i32x4-gt v z))) (nm v128 (v128-i8x16-add z (v128-i32x4-gt ab inf)))
             (out v128 (v128-u8x16-and v valid)))
        (put-v128-u8! d i (v128-u8x16-xor out (v128-u8x16-and nm (v128-u8x16-xor out qn)))))
      (set! i (+ i 4)))
    (return i)))

;; Only negative lanes take the product arm, including -0 with its sign.
;; Nonnegative/NaN lanes multiply an innocuous zero, not the original input.
(def- elem-leaky4 ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (slope_bits i64)) -> i64
  (let* ((i i64 0) (z v128 (v128-splat-u8 0)) (inf i32x4 (v128-splat-i32 0x7f800000))
         (qn v128 (v128-i8x16-add z (v128-splat-i32 0x7fc00000))))
    (while (<= i (- n 4))
      (let* ((v v128 (load-v128-u8 x i)) (ab i32x4 (v128-i32x4-lshr (v128-i32x4-shl v 1) 1))
             (neg v128 (v128-i8x16-add z (v128-i32x4-ashr v 31))) (nm v128 (v128-i8x16-add z (v128-i32x4-gt ab inf)))
             (active v128 (v128-u8x16-xor neg (v128-u8x16-and neg nm)))
             (arg v128 (v128-u8x16-and v active)) (sb i32x4 (v128-splat-i32 slope_bits))
             (scaled v128 (v128-i8x16-add z (v128-f32x4-mul (v128-shuffle-f32 arg arg 228) (v128-shuffle-f32 sb sb 228))))
             (out v128 (v128-u8x16-xor v (v128-u8x16-and neg (v128-u8x16-xor v scaled)))))
        (put-v128-u8! d i (v128-u8x16-xor out (v128-u8x16-and nm (v128-u8x16-xor out qn)))))
      (set! i (+ i 4)))
    (return i)))

;; Clamp in integer key space; ordered bit comparisons also handle subnormals.
(def- elem-clamp4 ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (lo i64) (hi i64) (lk i64) (hk i64)) -> i64
  (let* ((i i64 0) (z v128 (v128-splat-u8 0)) (inf i32x4 (v128-splat-i32 0x7f800000))
         (qn v128 (v128-i8x16-add z (v128-splat-i32 0x7fc00000))))
    (while (<= i (- n 4))
      (let* ((v v128 (load-v128-u8 x i)) (vl v128 (v128-i8x16-add z (v128-splat-i32 lo)))
             (vh v128 (v128-i8x16-add z (v128-splat-i32 hi))) (kl i32x4 (v128-splat-i32 lk))
             (key v128 (v128-u8x16-xor v (v128-i8x16-add z (v128-i32x4-lshr (v128-i32x4-ashr v 31) 1))))
             (below v128 (v128-i8x16-add z (v128-i32x4-lt key kl)))
             (mid v128 (v128-u8x16-xor v (v128-u8x16-and below (v128-u8x16-xor v vl))))
             (midkey i32x4 (v128-i32x4-max key kl))
             (above v128 (v128-i8x16-add z (v128-i32x4-gt midkey (v128-splat-i32 hk))))
             (out v128 (v128-u8x16-xor mid (v128-u8x16-and above (v128-u8x16-xor mid vh))))
             (nm v128 (v128-i8x16-add z (v128-i32x4-gt (v128-i32x4-lshr (v128-i32x4-shl v 1) 1) inf))))
        (put-v128-u8! d i (v128-u8x16-xor out (v128-u8x16-and nm (v128-u8x16-xor out qn)))))
      (set! i (+ i 4)))
    (return i)))

;; Cody-Waite reduction with degree-7 expm1 polynomial. Scale by 2^(k+24)
;; before multiplying by 2^-24, so deep negative sigmoid tails can round to
;; f32 subnormals rather than discarding them when constructing the exponent.
;; Tanh forms 1-exp(z) without cancellation near zero and restores input sign.
;; The positive denominator in [1,2] admits a linear reciprocal seed and three
;; Newton refinements; the tests check absolute error, not a uniform ULP bound.
(def- elem-trans4 ((op i64) (d (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (let* ((i i64 0) (one v128 (v128-splat-f32 1.0)) (zero v128 (v128-splat-u8 0))
         (abs v128 (v128-i8x16-add zero (v128-splat-i32 0x7fffffff))) (inf i32x4 (v128-splat-i32 0x7f800000))
         (sign v128 (v128-i8x16-add zero (v128-splat-i32 0x80000000)))
         (qn v128 (v128-i8x16-add zero (v128-splat-i32 0x7fc00000)))
         (clip v128 (v128-splat-f32 (if (= op 5) 104.0 12.0)))
         (s v128 (v128-splat-f32 (if (= op 5) -1.0 -2.0)))
         (log2e v128 (v128-splat-f32 1.4426950408889634))
         (lnhi v128 (v128-splat-f32 -0.693359375)) (lnlo v128 (v128-splat-f32 0.00021219444005469058))
         (c6 v128 (v128-splat-f32 0.00138888889)) (c7 v128 (v128-splat-f32 0.000198412698))
         (c5 v128 (v128-splat-f32 0.00833333333)) (c4 v128 (v128-splat-f32 0.0416666667))
         (c3 v128 (v128-splat-f32 0.166666667)) (half v128 (v128-splat-f32 0.5))
         (bias i32x4 (v128-splat-i32 151)) (down v128 (v128-splat-f32 5.960464477539063e-8))
         (seed v128 (v128-splat-f32 1.411764705882353)) (step v128 (v128-splat-f32 -0.47058823529411764))
         (two v128 (v128-splat-f32 2.0)) (threshold i32x4 (v128-splat-i32 0x39800000)))
    (while (<= i (- n 4))
      (let* ((v v128 (load-v128-u8 x i)) (ab v128 (v128-u8x16-and v abs))
             (nm v128 (v128-i8x16-add zero (v128-i32x4-gt ab inf))) (ab0 v128 (v128-u8x16-xor ab (v128-u8x16-and ab nm)))
             (z v128 (v128-f32x4-mul s (v128-f32x4-min (v128-shuffle-f32 ab0 ab0 228) clip)))
             (k i32x4 (v128-f32x4->i32x4 (v128-f32x4-mul z log2e)))
             (kf v128 (v128-i32x4->f32x4 k))
             (r0 v128 (v128-fma-f32 z kf lnhi)) (r v128 (v128-fma-f32 r0 kf lnlo))
             (p v128 (v128-fma-f32 c6 r c7))
             (p v128 (v128-fma-f32 c5 p r)) (p v128 (v128-fma-f32 c4 p r))
             (p v128 (v128-fma-f32 c3 p r)) (p v128 (v128-fma-f32 half p r))
             (p v128 (v128-fma-f32 r p (v128-f32x4-mul r r)))
             (powbits i32x4 (v128-i32x4-shl (v128-i32x4-add k bias) 23))
             (pow24 v128 (v128-shuffle-f32 powbits powbits 228))
             (e v128 (v128-f32x4-mul (v128-fma-f32 pow24 pow24 p) down))
             (den v128 (v128-f32x4-add one e))
             (inv v128 (v128-fma-f32 seed den step))
             (inv v128 (v128-f32x4-mul inv (v128-f32x4-sub two (v128-f32x4-mul den inv))))
             (inv v128 (v128-f32x4-mul inv (v128-f32x4-sub two (v128-f32x4-mul den inv))))
             (inv v128 (v128-f32x4-mul inv (v128-f32x4-sub two (v128-f32x4-mul den inv))))
             (out v128 zero))
        (if (= op 5)
          (let* ((neg v128 (v128-i8x16-add zero (v128-i32x4-lt v zero)))
                 (ob v128 (v128-i8x16-add zero one)) (eb v128 (v128-i8x16-add zero e))
                 (num v128 (v128-u8x16-xor ob (v128-u8x16-and neg (v128-u8x16-xor ob eb)))))
            (set! out (v128-i8x16-add zero (v128-f32x4-mul inv (v128-shuffle-f32 num num 228)))))
          (let* ((pow v128 (v128-f32x4-mul pow24 down))
                 (num v128 (v128-f32x4-sub (v128-f32x4-sub one pow) (v128-f32x4-mul pow p)))
                 (mag v128 (v128-i8x16-add zero (v128-f32x4-mul inv num)))
                 (tiny v128 (v128-i8x16-add zero (v128-i32x4-lt ab threshold))))
            (set! out (v128-u8x16-or (v128-u8x16-and v sign)
                        (v128-u8x16-xor mag (v128-u8x16-and tiny (v128-u8x16-xor mag ab)))))))
        (put-v128-u8! d i (v128-u8x16-xor out (v128-u8x16-and nm (v128-u8x16-xor out qn)))))
      (set! i (+ i 4)))
    (return i)))

;; Scalar reduction uses double precision and a cancellation-free tanh formula.
(def- elem-trans ((op i64) (bits i64)) -> f32
  (let* ((ab i64 (bit-and bits 0x7fffffff)) (sgn i64 (bit-and bits 0x80000000))
         (ax f64 (f32->f64 (bits->f32 ab))))
    (if (and (= op 6) (< ab 0x39800000)) (return (bits->f32 bits)))
    (if (and (= op 5) (>= ab 0x42d00000)) (return (if (= sgn 0) 1.0 0.0)))
    (if (and (= op 6) (>= ab 0x41400000)) (return (if (= sgn 0) 1.0 -1.0)))
    (let* ((z f64 (f64* ax (if (= op 5) -1.0 -2.0)))
           (k i64 (f64->i64 (f64- (f64* z 1.4426950408889634) 0.5)))
           (r f64 (f64- z (f64* (i64->f64 k) 0.6931471805599453)))
           (p f64 (f64+ 0.001388888888888889 (f64* r 0.0001984126984126984)))
           (p f64 (f64+ 0.008333333333333333 (f64* p r)))
           (p f64 (f64+ 0.041666666666666664 (f64* p r)))
           (p f64 (f64+ 0.16666666666666666 (f64* p r)))
           (p f64 (f64+ 0.5 (f64* p r)))
           (p f64 (f64+ r (f64* p (f64* r r))))
           (pow f64 (bits->f64 (shl (+ k 1023) 52)))
           (e f64 (f64* pow (f64+ 1.0 p))) (den f64 (f64+ 1.0 e)))
      (if (= op 5) (return (f64->f32 (f64/ (if (= sgn 0) 1.0 e) den))))
      (let ((mag f32 (f64->f32 (f64/ (f64- (f64- 1.0 pow) (f64* pow p)) den))))
        (return (bits->f32 (bit-or (f32->bits mag) sgn)))))))

;; Finish the short tail or all elements on the scalar arm.
(def- elem-un-tail ((op i64) (d (ptr f32 mut)) (x (ptr f32)) (start i64) (n i64) (p0 f32) (p1 f32)) -> i64
  (let ((i i64 start) (lo i64 (f32->bits p0)) (hi i64 (f32->bits p1)))
    (while (< i n)
      (let* ((v f32 (load-f32 x i)) (bits i64 (f32->bits v))
             (out f32 (cond ((= op 0) (bits->f32 (bit-and bits 0x7fffffff)))
                            ((= op 1) (bits->f32 (bit-xor bits 0x80000000)))
                            ((= (call-leaf elem-nan bits) 1) (bits->f32 0x7fc00000))
                            ((= op 2) (if (>= bits 0x80000000) 0.0 v))
                            ((= op 3) (if (>= bits 0x80000000) (f32* v p0) v))
                            ((= op 4) (bits->f32 (call-leaf elem-minmax 4 (call-leaf elem-minmax 5 bits lo) hi)))
                            (else (call-leaf elem-trans op bits)))))
        (put-f32! d i out))
      (set! i (+ i 1)))
    (return 0)))

;; Unary op IDs: 0 abs, 1 neg, 2 ReLU, 3 leaky ReLU, 4 clamp, 5 sigmoid, 6 tanh.
;; Clamp accepts either order of signed zero bounds, which compare equal.
(def v128_unary_f32 ((op i64) (dst (ptr f32 mut)) (x (ptr f32)) (n i64) (p0 f32) (p1 f32) (simd i64)) -> i64
  (if (or (< op 0) (> op 6) (< n 0) (> n 1073741824)) (return -1))
  (let* ((a u64 (ptr-addr dst)) (b u64 (ptr-addr x)) (lo i64 (f32->bits p0)) (hi i64 (f32->bits p1))
         (lk i64 (call-leaf elem-key lo)) (hk i64 (call-leaf elem-key hi)) (i i64 0))
    (if (and (= op 3) (>= (bit-and lo 0x7fffffff) 0x7f800000)) (return -1))
    (if (and (= op 4) (or (= (call-leaf elem-nan lo) 1) (= (call-leaf elem-nan hi) 1)
                           (and (> lk hk) (!= (bit-and (bit-or lo hi) 0x7fffffff) 0)))) (return -1))
    (if (or (= (call-leaf elem-span-ok a n) 0) (= (call-leaf elem-span-ok b n) 0)) (return -1))
    (if (= (call-leaf elem-partial a b (* n 4)) 1) (return -1))
    (if (= n 0) (return 0))
    (if (and (= simd 1) (>= n 4))
      (cond ((<= op 1) (set! i (call-leaf elem-sign4 op dst x n)))
            ((= op 2) (set! i (call-leaf elem-relu4 dst x n)))
            ((= op 3) (set! i (call-leaf elem-leaky4 dst x n lo)))
            ((= op 4) (set! i (call-leaf elem-clamp4 dst x n lo hi (bit-xor lk 0x80000000) (bit-xor hk 0x80000000))))
            (else (set! i (call-leaf elem-trans4 op dst x n)))))
    (if (= i n) (return 0))
    (return (call-leaf elem-un-tail op dst x i n p0 p1))))

;; f64 reduction never squares a finite f32 sum in f32. This path also handles
;; all nonfinite values using ordinary IEEE arithmetic, not a NaN payload rule.
(def- elem-rms-slow ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                     (o i64) (n i64) (eps f64)) -> i64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((at i64 (+ o i)) (v f64 (f32->f64 (f32+ (load-f32 x at) (load-f32 res at)))))
        (set! sum (f64+ sum (f64* v v))))
      (set! i (+ i 1)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps)))))
      (set! i 0)
      (while (< i n)
        (let* ((at i64 (+ o i)) (v f32 (f32+ (load-f32 x at) (load-f32 res at)))
               (out f32 (f64->f32 (f64* (f64* (f32->f64 v) r) (f32->f64 (load-f32 w i))))))
          (put-f32! h at v)
          (put-f32! y at out))
        (set! i (+ i 1))))
    (return 0)))

;; Screen once for all rows. Finite |w| <= 2^32 keeps weight scaling far from
;; overflow: |h * inv_rms| <= sqrt(n) in exact arithmetic for nonnegative eps.
(def- elem-rms-weight-ok ((w (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (top i32x4 (v128-splat-i32 0x4f800000)))
    (while (<= i (- n 4))
      (let ((bad i32x4 (v128-i32x4-gt (v128-i32x4-lshr (v128-i32x4-shl (load-v128-u8 w i) 1) 1) top)))
        (if (!= (v128-reduce-add-i32 bad) 0) (return 0)))
      (set! i (+ i 4)))
    (while (< i n)
      (if (> (bit-and (f32->bits (load-f32 w i)) 0x7fffffff) 0x4f800000) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; In each <=128-element block only magnitudes in [2^-50, 2^50], plus zero,
;; enter f32 FMA. A bad lane requests the f64 path before any output store.
;; At most 32 squares accumulate per lane, with block sums combined in f64.
;; The scalar remainder always squares in f64. A negative result means retry.
(def- elem-rms-sum ((x (ptr f32)) (res (ptr f32)) (o i64) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0)
        (zero v128 (v128-splat-u8 0)) (lo i32x4 (v128-splat-i32 0x26800000))
        (width i32x4 (v128-splat-i32 0x32000000)))
    (while (<= i (- n 4))
      (let ((sum v128 (v128-splat-f32 0.0)) (bad v128 (v128-splat-u8 0)) (end i64 (if (< (+ i 128) n) (+ i 128) n)))
        (while (<= i (- end 4))
          (let* ((at i64 (+ o i)) (v v128 (v128-f32x4-add (load-v128-f32 x at) (load-v128-f32 res at)))
                 (vb v128 (v128-i8x16-add zero v)) (ab i32x4 (v128-i32x4-lshr (v128-i32x4-shl v 1) 1))
                 (out v128 (v128-i8x16-add zero (v128-u32x4-gt (v128-i32x4-sub ab lo) width)))
                 (nonzero v128 (v128-i8x16-add zero (v128-i32x4-gt ab zero))) (reject v128 (v128-u8x16-and out nonzero))
                 (safe v128 (v128-u8x16-xor vb (v128-u8x16-and reject vb)))
                 (sf v128 (v128-shuffle-f32 safe safe 228)))
            (set! bad (v128-u8x16-or bad reject))
            (set! sum (v128-fma-f32 sum sf sf)))
          (set! i (+ i 4)))
        (if (!= (v128-reduce-add-i32 bad) 0) (return -1.0))
        (set! total (f64+ total (f32->f64 (v128-reduce-add-f32 sum))))))
    (while (< i n)
      (let* ((at i64 (+ o i)) (v f32 (f32+ (load-f32 x at) (load-f32 res at)))
             (ab i64 (bit-and (f32->bits v) 0x7fffffff)) (vf f64 0.0))
        (if (and (!= ab 0) (or (< ab 0x26800000) (> ab 0x58800000))) (return -1.0))
        (set! vf (f32->f64 v))
        (set! total (f64+ total (f64* vf vf))))
      (set! i (+ i 1)))
    (return total)))

;; Write both results together. The scale interval and screened h ensure the
;; first nonzero f32 product is normal: |h| >= 2^-50 and scale >= 2^-64.
(def- elem-rms-write4 ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                       (o i64) (n i64) (scale_bits i64)) -> i64
  (let ((i i64 0) (scale f32 (bits->f32 scale_bits)))
    (while (<= i (- n 4))
      (let* ((at i64 (+ o i)) (v v128 (v128-f32x4-add (load-v128-f32 x at) (load-v128-f32 res at)))
             (sb i32x4 (v128-splat-i32 scale_bits))
             (out v128 (v128-f32x4-mul (v128-f32x4-mul v (v128-shuffle-f32 sb sb 228)) (load-v128-f32 w i))))
        (put-v128-f32! h at v)
        (put-v128-f32! y at out))
      (set! i (+ i 4)))
    (while (< i n)
      (let* ((at i64 (+ o i)) (v f32 (f32+ (load-f32 x at) (load-f32 res at)))
             (out f32 (f32* (f32* v scale) (load-f32 w i))))
        (put-f32! h at v)
        (put-f32! y at out))
      (set! i (+ i 1)))
    (return 0)))

;; Restrict the denominator to [2^-128, 2^128], so the reciprocal scale
;; is in [2^-64, 2^64]. Outside the interval, use the f64 output path.
(def- elem-rms-row ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                    (o i64) (n i64) (eps f64)) -> i64
  (let ((sum f64 (call-leaf elem-rms-sum x res o n)))
    (if (= (f64-ge sum 0.0) 1)
      (let ((den f64 (f64+ (f64/ sum (i64->f64 n)) eps)))
        (if (and (= (f64-ge den 2.938735877055719e-39) 1) (= (f64-le den 3.402823669209385e38) 1))
          (return (call-leaf elem-rms-write4 h y x res w o n
                              (f32->bits (f64->f32 (f64/ 1.0 (f64-sqrt den))))))))))
  (return (call-leaf elem-rms-slow h y x res w o n eps)))

;; Fused h = x + residual; y = h * inv_rms(h, eps) * weight. h/y must be
;; distinct and disjoint; either can exactly alias x or residual. y can alias
;; weight only for one row. Even with zero rows, weight declares n elements.
(def v128_fused_add_rmsnorm_f32
  ((rows i64) (n i64) (h (ptr f32 mut)) (y (ptr f32 mut))
   (x (ptr f32)) (residual (ptr f32)) (weight (ptr f32)) (eps f64) (simd i64)) -> i64
  (if (or (< rows 0) (< n 0) (> rows 1073741824) (> n 1073741824)) (return -1))
  (let* ((total i64 (* rows n)) (eb i64 (f64->bits eps)) (abs i64 (bit-and eb 0x7fffffffffffffff))
         (ha u64 (ptr-addr h)) (ya u64 (ptr-addr y)) (xa u64 (ptr-addr x))
         (ra u64 (ptr-addr residual)) (wa u64 (ptr-addr weight)))
    (if (or (> total 1073741824) (>= abs 0x7ff0000000000000) (and (< eb 0) (!= abs 0))
            (= (call-leaf elem-span-ok ha total) 0) (= (call-leaf elem-span-ok ya total) 0)
            (= (call-leaf elem-span-ok xa total) 0) (= (call-leaf elem-span-ok ra total) 0)
            (= (call-leaf elem-span-ok wa n) 0)) (return -1))
    (let ((bytes i64 (* total 4)) (wb i64 (* n 4)))
      (if (or (= (call-leaf elem-same ha ya) 1) (= (call-leaf elem-overlap ha bytes ya bytes) 1)
              (= (call-leaf elem-partial ha xa bytes) 1) (= (call-leaf elem-partial ha ra bytes) 1)
              (= (call-leaf elem-partial ya xa bytes) 1) (= (call-leaf elem-partial ya ra bytes) 1)
              (= (call-leaf elem-overlap ha bytes wa wb) 1)
              (and (or (!= rows 1) (!= ya wa)) (= (call-leaf elem-overlap ya bytes wa wb) 1))) (return -1))))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((row i64 0) (wide i64 0))
    ;; Four to fifteen elements lose to the f64 scalar path in native timing.
    (if (and (= simd 1) (>= n 16)) (set! wide (call-leaf elem-rms-weight-ok weight n)))
    (while (< row rows)
      (if (= wide 1)
        (call-leaf elem-rms-row h y x residual weight (* row n) n eps)
        (call-leaf elem-rms-slow h y x residual weight (* row n) n eps))
      (set! row (+ row 1)))
    (return 0)))
  ))

;; Full 64-bit address validation for x86-64 targets.
(def v128-elem-x64-policy ()
  '(
;; Check full unsigned half-open ranges. Null is invalid even when its range
;; is empty, matching every kernel, and the endpoint 2^64 is unrepresentable,
;; so a range that reaches it has wrapped.
(def v128_elem_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (= a 0) (= b 0) (< an 0) (< bn 0)) (return -1))
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (u< ae a) (u< be b)) (return -1))
    (return (if (and (> an 0) (> bn 0) (u< a be) (u< b ae)) 1 0))))
;; Check a bounded nonnegative count in elements, before byte multiplication.
(def- elem-span-ok ((a u64) (n i64)) -> i64
  (return (if (and (!= a 0) (u<= n (shr (bit-xor a -1) 2))) 1 0)))
;; Compare full 64-bit addresses for distinctness even when a span is empty.
(def- elem-same ((a u64) (b u64)) -> i64
  (return (if (= a b) 1 0)))
  ))

;; Top Byte Ignore address validation for AArch64 targets. These helpers
;; untag only their own address copies; kernel accesses keep the caller's
;; original tagged pointers.
(def v128-elem-a64-policy ()
  '(
;; Untag both bases before any test, because the hardware ignores the top
;; byte. Untagged zero is null even for an empty range, and comparing each
;; length with the room below 2^56 allows an end exactly there while
;; refusing one byte more, without forming a wrapping end address.
(def v128_elem_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< an 0) (< bn 0)) (return -1))
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= ua 0) (= ub 0) (u> an (- 0x0100000000000000 ua))
            (u> bn (- 0x0100000000000000 ub))) (return -1))
    (return (if (and (> an 0) (> bn 0) (u< ua (+ ub bn)) (u< ub (+ ua an))) 1 0))))
;; Untag the declared base before the null test, so a tagged null fails even
;; when the work is empty. Shifting the room below 2^56 down to elements
;; allows a span ending exactly there and refuses one byte past it, before
;; any byte multiplication could overflow.
(def- elem-span-ok ((a u64) (n i64)) -> i64
  (let ((up u64 (bit-and a 0x00ffffffffffffff)))
    (return (if (and (!= up 0) (u<= n (shr (- 0x0100000000000000 up) 2))) 1 0))))
;; Compare low 56-bit addresses so distinct tags on one base fail the
;; RMSNorm output distinctness check even for empty work.
(def- elem-same ((a u64) (b u64)) -> i64
  (return (if (= (bit-and a 0x00ffffffffffffff) (bit-and b 0x00ffffffffffffff)) 1 0)))
  ))

;; Select the x86-64 address policy alongside the shared arithmetic leaves.
(def v128-elem-x64 () (append (v128-elem-common) (v128-elem-x64-policy)))
;; Select the AArch64 address policy alongside the same arithmetic leaves.
(def v128-elem-a64 () (append (v128-elem-common) (v128-elem-a64-policy)))
