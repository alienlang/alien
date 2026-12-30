;;; ext/ml/rt_aln/cpu/simd/simd_v512_elem.als -- AVX-512F (f32x16) elementwise and fused RMSNorm kernels
;;;
;;; Freestanding Typed Alien-S: zero heap, zero libc (only a weak environment pointer for CPU dispatch). Build with:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_elem.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v512_elem.o
;;;
;;; Runtime dispatch: every public kernel validates all arguments first, then selects the (attrs avx512) f32x16
;;; implementation when (cpu-has-avx512) is true and falls back to scalar IEEE loops otherwise (including when
;;; ALIEN_NO_AVX512=1 is set on Linux/Android).
;;;
;;; Argument and memory contracts:
;;;   - All arguments (op, n/rows <= 2^30, non-null pointers, eps, clamp/slope, overlap) are validated BEFORE any
;;;     empty early return (n == 0 or rows == 0). Invalid calls return -1 without touching memory. The kernels
;;;     refuse every null pointer, empty work included, and every live span whose end reaches or passes 2^64.
;;;   - v512_elem_check_overlap performs unsigned u64 byte-range checks. It returns -1 for a negative length, a
;;;     live null span, or an end at or past 2^64 (that endpoint is unrepresentable), even against an empty span.
;;;     Empty spans may sit at null and never overlap. There is no local buffer, so every byte count is elements * 4.
;;;   - Elementwise dispatch is width-independent. Vector tails use k-masked loads/stores (mmask16 in i64), and
;;;     scalar f32 parameters are broadcast via f32->bits + v512-set1-i32 + v512-cast-i512->f32.
;;;
;;; FP scope: every value promise in this file assumes the default IEEE-754 environment, meaning round to
;;; nearest with ties to even and FTZ/DAZ off, and the kernels never alter that environment. Ordinary
;;; arithmetic on active operands (add/sub/mul/div, a selected leaky-ReLU product, the residual add, and a
;;; nonfinite, overflowing, or zero-denominator RMSNorm) follows IEEE-754 and may signal or trap. Parameter validation
;;; and the NaN scrubbing in binary min/max and the unary activations classify raw integer bits instead, and
;;; abs/neg only touch the sign bit, so a signaling NaN can't trap in any of those. Masked
;;; tails feed benign values to inactive lanes. Sigmoid keeps its subnormal tail until true f32 underflow on
;;; both arms, and tanh avoids cancellation near zero on both arms, but neither approximation is correctly
;;; rounded, and the AVX-512 and scalar arms may differ in the last bits. The set of floating-point exception
;;; flags is not part of the contract. Outside this scope, only argument validation and memory safety hold.

;; ---- Shared validation and bit/mask helpers ----

;; Returns 1 if [a_addr, a_addr+a_bytes) and [b_addr, b_addr+b_bytes) overlap, or 0 if they are disjoint or
;; either is empty. A negative length, a live null span, or an end at or past 2^64 returns -1.
(def v512_elem_check_overlap ((a_addr u64) (a_bytes i64) (b_addr u64) (b_bytes i64)) -> i64
  (if (or (< a_bytes 0) (< b_bytes 0) (and (> a_bytes 0) (= a_addr 0)) (and (> b_bytes 0) (= b_addr 0)))
    (return -1))
  (let ((a_end u64 (+ a_addr a_bytes))
        (b_end u64 (+ b_addr b_bytes)))
    (if (or (u< a_end a_addr) (u< b_end b_addr))
      (return -1))
    (if (or (= a_bytes 0) (= b_bytes 0))
      (return 0))
    (return (if (and (u< a_addr b_end) (u< b_addr a_end)) 1 0))))

;; Returns 1 when AVX-512 is active at runtime (honoring ALIEN_NO_AVX512=1), else 0.
(def v512_elem_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Allows exact in-place buffers or disjoint ranges, but rejects wraparound even for identical pointers.
(def- v512-ok-alias ((p i64) (q i64) (nbytes i64)) -> i64
  (let ((overlap i64 (call-leaf v512_elem_check_overlap p nbytes q nbytes)))
    (if (< overlap 0) (return 0))
    (return (if (or (= p q) (= overlap 0)) 1 0))))

;; Checks that two buffers of `a_bytes` and `b_bytes` are completely disjoint; returns 1 if valid, 0 if overlapping.
(def- v512-ok-disjoint ((p i64) (a_bytes i64) (q i64) (b_bytes i64)) -> i64
  (return (if (= (call-leaf v512_elem_check_overlap p a_bytes q b_bytes) 0) 1 0)))

;; Returns 1 if scalar f32 `x` is NaN, else 0.
(def- v512-f32-isnan ((x f32)) -> i64
  (return (if (> (bit-and (f32->bits x) 0x7fffffff) 0x7f800000) 1 0)))

;; Epsilon must be finite and nonnegative, with both zeros and subnormals accepted. Raw bits decide, so a
;; signaling NaN returns 0 instead of trapping, and no optimizer choice can speculate a float comparison.
(def- v512-eps-ok ((eps f64)) -> i64
  (let* ((eb i64 (f64->bits eps)) (abs i64 (bit-and eb 0x7fffffffffffffff)))
    (return (if (or (>= abs 0x7ff0000000000000) (and (< eb 0) (!= abs 0))) 0 1))))

;; Map f32 bits to increasing integer order, with -0 ordered before +0 and no float comparison anywhere.
(def- v512-f32-key ((bits i64)) -> i64
  (return (bit-xor bits (if (>= bits 0x80000000) 0xffffffff 0x80000000))))

;; Clamp bounds must be non-NaN and ordered, except that either order of the two zeros is fine because they
;; compare equal. Infinities and subnormals are fine, and a signaling bound never reaches a float compare.
(def- v512-clamp-bad ((lo i64) (hi i64)) -> i64
  (return (if (or (> (bit-and lo 0x7fffffff) 0x7f800000) (> (bit-and hi 0x7fffffff) 0x7f800000)
                  (and (> (call-leaf v512-f32-key lo) (call-leaf v512-f32-key hi))
                       (!= (bit-and (bit-or lo hi) 0x7fffffff) 0)))
            1 0)))

;; Scalar IEEE quiet NaN payload used consistently across AVX-512 and fallback paths.
(def- v512-scalar-qnan () -> f32
  (return (bits->f32 0x7fc00000)))

;; Scalar IEEE min with exact NaN propagation and -0.0 favored over +0.0.
(def- v512-scalar-min ((a f32) (b f32)) -> f32
  (if (or (= (call-leaf v512-f32-isnan a) 1) (= (call-leaf v512-f32-isnan b) 1))
    (return (call-leaf v512-scalar-qnan)))
  (if (= (f32-eq a b) 1)
    (return (bits->f32 (bit-or (f32->bits a) (f32->bits b)))))
  (return (if (= (f32-lt a b) 1) a b)))

;; Scalar IEEE max with exact NaN propagation and +0.0 favored over -0.0.
(def- v512-scalar-max ((a f32) (b f32)) -> f32
  (if (or (= (call-leaf v512-f32-isnan a) 1) (= (call-leaf v512-f32-isnan b) 1))
    (return (call-leaf v512-scalar-qnan)))
  (if (= (f32-eq a b) 1)
    (return (bits->f32 (bit-and (f32->bits a) (f32->bits b)))))
  (return (if (= (f32-gt a b) 1) a b)))

;; ---- Binary elementwise kernels (op: 0=add, 1=sub, 2=mul, 3=div, 4=min, 5=max) ----

;; AVX-512F f32x16 contiguous add: dst[i] = a[i] + b[i].
(def- v512-bin-add ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-add-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
      (v512-storeu-f32! dst (+ i 16) (v512-add-f32 (v512-loadu-f32 a (+ i 16)) (v512-loadu-f32 b (+ i 16))))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-add-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
        (set! i (+ i 16))))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k dst i (v512-add-f32 (v512-maskz-loadu-f32 k a i) (v512-maskz-loadu-f32 k b i)))))
    (return 0)))

;; AVX-512F f32x16 contiguous sub: dst[i] = a[i] - b[i].
(def- v512-bin-sub ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-sub-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
      (v512-storeu-f32! dst (+ i 16) (v512-sub-f32 (v512-loadu-f32 a (+ i 16)) (v512-loadu-f32 b (+ i 16))))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-sub-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
        (set! i (+ i 16))))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k dst i (v512-sub-f32 (v512-maskz-loadu-f32 k a i) (v512-maskz-loadu-f32 k b i)))))
    (return 0)))

;; AVX-512F f32x16 contiguous mul: dst[i] = a[i] * b[i].
(def- v512-bin-mul ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-mul-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
      (v512-storeu-f32! dst (+ i 16) (v512-mul-f32 (v512-loadu-f32 a (+ i 16)) (v512-loadu-f32 b (+ i 16))))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-mul-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
        (set! i (+ i 16))))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k dst i (v512-mul-f32 (v512-maskz-loadu-f32 k a i) (v512-maskz-loadu-f32 k b i)))))
    (return 0)))

;; AVX-512F f32x16 contiguous div: dst[i] = a[i] / b[i].
(def- v512-bin-div ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-div-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
      (v512-storeu-f32! dst (+ i 16) (v512-div-f32 (v512-loadu-f32 a (+ i 16)) (v512-loadu-f32 b (+ i 16))))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-div-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
        (set! i (+ i 16))))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1))
             (one f32x16 (v512-maskz-mov-f32 (bit-xor k 65535) (v512-set1-f32 1.0)))
             (divisor f32x16 (v512-cast-i512->f32
                               (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k b i))
                                             (v512-cast-f32->i512 one)))))
        (v512-mask-storeu-f32! k dst i (v512-div-f32 (v512-maskz-loadu-f32 k a i) divisor))))
    (return 0)))

;; AVX-512F min/max: scrub NaN lanes before MINPS/MAXPS, which signal even for qNaNs.
;; The sign of (infinity_bits - |x|_bits) is expanded via exact 2^23 addition; these operands are not NaNs.
(def- v512-bin-minmax ((op i64) (dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((abs_mask i32x16 (v512-set1-i32 0x7fffffff))
        (exp_max i32x16 (v512-set1-i32 0x7f800000))
        (sign_bit i32x16 (v512-set1-i32 0x80000000))
        (half_bits i32x16 (v512-set1-i32 0x3f000000))
        (qnan_bits i32x16 (v512-set1-i32 0x7fc00000))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i)) (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (va i32x16 (v512-cast-f32->i512 (if (= full 1) (v512-loadu-f32 a i) (v512-maskz-loadu-f32 k a i))))
             (vb i32x16 (v512-cast-f32->i512 (if (= full 1) (v512-loadu-f32 b i) (v512-maskz-loadu-f32 k b i))))
             (na i32x16 (v512-sub-i32 exp_max (v512-and-i512 va abs_mask)))
             (nb i32x16 (v512-sub-i32 exp_max (v512-and-i512 vb abs_mask)))
             (ns i32x16 (v512-or-i512 (v512-and-i512 (v512-or-i512 na nb) sign_bit) half_bits))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 (v512-set1-f32 0.5) (v512-cast-i512->f32 ns))
                                      (v512-set1-f32 8388608.0)))
             (nmask i32x16 (v512-sub-i32 (v512-setzero-i512) (v512-and-i512 (v512-cast-f32->i512 nf) (v512-set1-i32 1))))
             (keep i32x16 (v512-xor-i512 nmask (v512-set1-i32 -1)))
             (a0 f32x16 (v512-cast-i512->f32 (v512-and-i512 va keep)))
             (b0 f32x16 (v512-cast-i512->f32 (v512-and-i512 vb keep)))
             (r i32x16 (if (= op 4)
                         (v512-or-i512 (v512-cast-f32->i512 (v512-min-f32 a0 b0))
                                       (v512-cast-f32->i512 (v512-min-f32 b0 a0)))
                         (v512-and-i512 (v512-cast-f32->i512 (v512-max-f32 a0 b0))
                                        (v512-cast-f32->i512 (v512-max-f32 b0 a0)))))
             (out f32x16 (v512-cast-i512->f32 (v512-or-i512 r (v512-and-i512 qnan_bits nmask)))))
        (if (= full 1) (v512-storeu-f32! dst i out) (v512-mask-storeu-f32! k dst i out)))
      (set! i (+ i 16)))
    (return 0)))

;; Scalar fallback for v512_binary_f32.
(def- v512-bin-scalar ((op i64) (dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((va f32 (load-f32 a i))
            (vb f32 (load-f32 b i))
            (r f32 0.0))
        (cond
          ((= op 0) (set! r (f32+ va vb)))
          ((= op 1) (set! r (f32- va vb)))
          ((= op 2) (set! r (f32* va vb)))
          ((= op 3) (set! r (f32/ va vb)))
          ((= op 4) (set! r (call-leaf v512-scalar-min va vb)))
          (else (set! r (call-leaf v512-scalar-max va vb))))
        (put-f32! dst i r))
      (set! i (+ i 1)))
    (return 0)))

;; Contiguous f32 binary op (0=add, 1=sub, 2=mul, 3=div, 4=min, 5=max). Returns -1 on invalid args or partial overlap.
(def v512_binary_f32 ((op i64) (dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (if (or (< op 0) (> op 5) (< n 0) (> n 1073741824)
        (= (ptr-addr dst) 0) (= (ptr-addr a) 0) (= (ptr-addr b) 0))
    (return -1))
  (let ((nbytes i64 (* n 4)))
    (if (or (= (call-leaf v512-ok-alias (ptr-addr dst) (ptr-addr a) nbytes) 0)
          (= (call-leaf v512-ok-alias (ptr-addr dst) (ptr-addr b) nbytes) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512)
    (cond
      ((= op 0) (return (call-leaf v512-bin-add dst a b n)))
      ((= op 1) (return (call-leaf v512-bin-sub dst a b n)))
      ((= op 2) (return (call-leaf v512-bin-mul dst a b n)))
      ((= op 3) (return (call-leaf v512-bin-div dst a b n)))
      (else (return (call-leaf v512-bin-minmax op dst a b n)))))
  (return (call-leaf v512-bin-scalar op dst a b n)))

;; ---- Unary elementwise kernels (op: 0=abs, 1=neg, 2=relu, 3=leaky_relu, 4=clamp, 5=sigmoid, 6=tanh) ----

;; AVX-512F f32x16 abs: clears the sign bit in each lane (exact bit-for-bit).
(def- v512-un-abs ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((mask i32x16 (v512-set1-i32 0x7fffffff))
        (i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x i)) mask)))
      (v512-storeu-f32! dst (+ i 16)
        (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x (+ i 16))) mask)))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x i)) mask)))
        (set! i (+ i 16))))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k dst i
          (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x i)) mask)))))
    (return 0)))

;; AVX-512F f32x16 neg: flips the sign bit in each lane (exact bit-for-bit).
(def- v512-un-neg ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((mask i32x16 (v512-set1-i32 0x80000000))
        (i i64 0))
    (while (<= i (- n 32))
      (v512-storeu-f32! dst i (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 (v512-loadu-f32 x i)) mask)))
      (v512-storeu-f32! dst (+ i 16)
        (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 (v512-loadu-f32 x (+ i 16))) mask)))
      (set! i (+ i 32)))
    (if (<= i (- n 16))
      (progn
        (v512-storeu-f32! dst i (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 (v512-loadu-f32 x i)) mask)))
        (set! i (+ i 16))))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! k dst i
          (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x i)) mask)))))
    (return 0)))

;; AVX-512F f32x16 relu: x > 0 ? x : +0.0, with exact quiet NaN propagation.
(def- v512-un-relu ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((zero_f f32x16 (v512-setzero-f32))
        (abs_mask i32x16 (v512-set1-i32 0x7fffffff))
        (exp_max i32x16 (v512-set1-i32 0x7f800000))
        (sign_bit i32x16 (v512-set1-i32 0x80000000))
        (half_bits i32x16 (v512-set1-i32 0x3f000000))
        (qnan_bits i32x16 (v512-set1-i32 0x7fc00000))
        (one_i i32x16 (v512-set1-i32 1))
        (zero_i i32x16 (v512-setzero-i512))
        (half_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f000000)))
        (magic_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x4b000000)))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i))
             (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (vx f32x16 (if (= full 1) (v512-loadu-f32 x i) (v512-maskz-loadu-f32 k x i)))
             (nx i32x16 (v512-sub-i32 exp_max (v512-and-i512 (v512-cast-f32->i512 vx) abs_mask)))
             (ns i32x16 (v512-or-i512 (v512-and-i512 nx sign_bit) half_bits))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 half_f (v512-cast-i512->f32 ns)) magic_f))
             (nmask i32x16 (v512-sub-i32 zero_i (v512-and-i512 (v512-cast-f32->i512 nf) one_i)))
             (v0 f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vx)
                                                            (v512-xor-i512 nmask (v512-set1-i32 -1)))))
             (res i32x16 (v512-cast-f32->i512 (v512-max-f32 v0 zero_f)))
             (out f32x16 (v512-cast-i512->f32 (v512-or-i512 res (v512-and-i512 qnan_bits nmask)))))
        (if (= full 1)
          (v512-storeu-f32! dst i out)
          (v512-mask-storeu-f32! k dst i out)))
      (set! i (+ i 16)))
    (return 0)))

;; AVX-512F f32x16 leaky_relu: x >= 0 ? x : slope * x, with quiet NaN propagation.
;; Selects the rounded product only for negative-sign lanes, avoiding infinity * zero in the unused arm.
(def- v512-un-leaky-relu ((dst (ptr f32 mut)) (x (ptr f32)) (n i64) (slope_bits i64)) -> i64
  (attrs avx512)
  (let ((vslope f32x16 (v512-cast-i512->f32 (v512-set1-i32 slope_bits)))
        (abs_mask i32x16 (v512-set1-i32 0x7fffffff))
        (exp_max i32x16 (v512-set1-i32 0x7f800000))
        (sign_bit i32x16 (v512-set1-i32 0x80000000))
        (half_bits i32x16 (v512-set1-i32 0x3f000000))
        (qnan_bits i32x16 (v512-set1-i32 0x7fc00000))
        (one_i i32x16 (v512-set1-i32 1))
        (zero_i i32x16 (v512-setzero-i512))
        (half_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f000000)))
        (magic_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x4b000000)))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i))
             (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (vx f32x16 (if (= full 1) (v512-loadu-f32 x i) (v512-maskz-loadu-f32 k x i)))
             (sx i32x16 (v512-or-i512 (v512-and-i512 (v512-cast-f32->i512 vx) sign_bit) half_bits))
             (sf f32x16 (v512-add-f32 (v512-sub-f32 half_f (v512-cast-i512->f32 sx)) magic_f))
             (sm i32x16 (v512-sub-i32 zero_i (v512-and-i512 (v512-cast-f32->i512 sf) one_i)))
             (xi i32x16 (v512-cast-f32->i512 vx))
             (nx i32x16 (v512-sub-i32 exp_max (v512-and-i512 (v512-cast-f32->i512 vx) abs_mask)))
             (ns i32x16 (v512-or-i512 (v512-and-i512 nx sign_bit) half_bits))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 half_f (v512-cast-i512->f32 ns)) magic_f))
             (nmask i32x16 (v512-sub-i32 zero_i (v512-and-i512 (v512-cast-f32->i512 nf) one_i)))
             (keep i32x16 (v512-xor-i512 nmask (v512-set1-i32 -1)))
             (neg f32x16 (v512-cast-i512->f32 (v512-and-i512 xi (v512-and-i512 sm keep))))
             (scaled i32x16 (v512-cast-f32->i512 (v512-mul-f32 neg vslope)))
             (res i32x16 (v512-xor-i512 xi (v512-and-i512 (v512-xor-i512 xi scaled) sm)))
             (out f32x16 (v512-cast-i512->f32 (v512-xor-i512 res (v512-and-i512 (v512-xor-i512 res qnan_bits) nmask)))))
        (if (= full 1)
          (v512-storeu-f32! dst i out)
          (v512-mask-storeu-f32! k dst i out)))
      (set! i (+ i 16)))
    (return 0)))

;; AVX-512F f32x16 clamp: min(max(x, lo), hi), with exact quiet NaN propagation.
(def- v512-un-clamp ((dst (ptr f32 mut)) (x (ptr f32)) (n i64) (lo_bits i64) (hi_bits i64)) -> i64
  (attrs avx512)
  (let ((vlo f32x16 (v512-cast-i512->f32 (v512-set1-i32 lo_bits)))
        (vhi f32x16 (v512-cast-i512->f32 (v512-set1-i32 hi_bits)))
        (abs_mask i32x16 (v512-set1-i32 0x7fffffff))
        (exp_max i32x16 (v512-set1-i32 0x7f800000))
        (sign_bit i32x16 (v512-set1-i32 0x80000000))
        (half_bits i32x16 (v512-set1-i32 0x3f000000))
        (qnan_bits i32x16 (v512-set1-i32 0x7fc00000))
        (one_i i32x16 (v512-set1-i32 1))
        (zero_i i32x16 (v512-setzero-i512))
        (half_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f000000)))
        (magic_f f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x4b000000)))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i))
             (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (vx f32x16 (if (= full 1) (v512-loadu-f32 x i) (v512-maskz-loadu-f32 k x i)))
             (nx i32x16 (v512-sub-i32 exp_max (v512-and-i512 (v512-cast-f32->i512 vx) abs_mask)))
             (ns i32x16 (v512-or-i512 (v512-and-i512 nx sign_bit) half_bits))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 half_f (v512-cast-i512->f32 ns)) magic_f))
             (nmask i32x16 (v512-sub-i32 zero_i (v512-and-i512 (v512-cast-f32->i512 nf) one_i)))
             (v0 f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 vx)
                                                            (v512-xor-i512 nmask (v512-set1-i32 -1)))))
             (mx f32x16 (v512-cast-i512->f32
                          (v512-and-i512 (v512-cast-f32->i512 (v512-max-f32 v0 vlo))
                                         (v512-cast-f32->i512 (v512-max-f32 vlo v0)))))
             (res i32x16 (v512-or-i512 (v512-cast-f32->i512 (v512-min-f32 mx vhi))
                                      (v512-cast-f32->i512 (v512-min-f32 vhi mx))))
             (out f32x16 (v512-cast-i512->f32 (v512-xor-i512 res (v512-and-i512 (v512-xor-i512 res qnan_bits) nmask)))))
        (if (= full 1)
          (v512-storeu-f32! dst i out)
          (v512-mask-storeu-f32! k dst i out)))
      (set! i (+ i 16)))
    (return 0)))

;; AVX-512F f32x16 sigmoid: 1 / (1 + exp(-x)) via exp(-|x|) with degree-7 Taylor polynomial for exp(r) - 1 on
;; [-ln2/2, ln2/2]. The exponent field carries an extra 32, and the 1 in numerator and denominator becomes
;; 2^32 to match, so the division itself produces the subnormal tail with the same instruction sequence (division can be slower on subnormal outputs). The old form built a
;; zero 2^k once k reached -127, which flushed every result below about -87.7.
;; Clipping |x| at 104 only discards tails that already round to zero, since exp(-104) is under half of 2^-149.
(def- v512-un-sigmoid ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((big_f f32x16 (v512-set1-f32 4294967296.0))
        (magic_f f32x16 (v512-set1-f32 12582912.0))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i))
             (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (vx f32x16 (if (= full 1) (v512-loadu-f32 x i) (v512-maskz-loadu-f32 k x i)))
             (xi i32x16 (v512-cast-f32->i512 vx))
             (ax i32x16 (v512-and-i512 xi (v512-set1-i32 0x7fffffff)))
             (nx i32x16 (v512-sub-i32 (v512-set1-i32 0x7f800000) ax))
             (ns i32x16 (v512-or-i512 (v512-and-i512 nx (v512-set1-i32 0x80000000)) (v512-set1-i32 0x3f000000)))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 (v512-set1-f32 0.5) (v512-cast-i512->f32 ns)) (v512-set1-f32 8388608.0)))
             (nm i32x16 (v512-sub-i32 (v512-setzero-i512) (v512-and-i512 (v512-cast-f32->i512 nf) (v512-set1-i32 1))))
             (ax0 i32x16 (v512-and-i512 ax (v512-xor-i512 nm (v512-set1-i32 -1))))
             (neg_x f32x16 (v512-cast-i512->f32 (v512-or-i512 ax0 (v512-set1-i32 0x80000000))))
             (z f32x16 (v512-max-f32 (v512-set1-f32 -104.0) neg_x))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z (v512-set1-f32 1.4426950408889634) magic_f) magic_f))
             (r f32x16 (v512-sub-f32 (v512-sub-f32 z (v512-mul-f32 kf (v512-set1-f32 0.693359375)))
                                     (v512-mul-f32 kf (v512-set1-f32 -0.00021219444005469058))))
             (p f32x16 (v512-fmadd-f32 r (v512-set1-f32 0.000198412698) (v512-set1-f32 0.00138888889)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.00833333333)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.0416666667)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.166666667)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.5)))
             (p f32x16 (v512-fmadd-f32 p (v512-mul-f32 r r) r))
             (m i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-add-f32 (v512-add-f32 kf (v512-set1-f32 159.0)) magic_f))
                                      (v512-set1-i32 255)))
             (sh i64 0))
        (while (< sh 23)
          (set! m (v512-add-i32 m m))
          (set! sh (+ sh 1)))
        (let* ((pow2k f32x16 (v512-cast-i512->f32 m))
               (e f32x16 (v512-fmadd-f32 p pow2k pow2k))
               (sbits i32x16 (v512-or-i512 (v512-and-i512 (v512-cast-f32->i512 vx) (v512-set1-i32 0x80000000))
                                           (v512-set1-i32 0x3f000000)))
               (flag i32x16 (v512-and-i512
                              (v512-cast-f32->i512
                                (v512-add-f32 (v512-sub-f32 (v512-set1-f32 0.5) (v512-cast-i512->f32 sbits))
                                              (v512-set1-f32 8388608.0)))
                              (v512-set1-i32 1)))
               (negm i32x16 (v512-sub-i32 (v512-setzero-i512) flag))
               (ei i32x16 (v512-cast-f32->i512 e))
               (bigi i32x16 (v512-cast-f32->i512 big_f))
               (num f32x16 (v512-cast-i512->f32 (v512-xor-i512 bigi (v512-and-i512 (v512-xor-i512 bigi ei) negm))))
               (rout i32x16 (v512-cast-f32->i512 (v512-div-f32 num (v512-add-f32 big_f e))))
               (out f32x16 (v512-cast-i512->f32
                            (v512-xor-i512 rout (v512-and-i512 (v512-xor-i512 rout (v512-set1-i32 0x7fc00000)) nm)))))
          (if (= full 1)
            (v512-storeu-f32! dst i out)
            (v512-mask-storeu-f32! k dst i out))))
      (set! i (+ i 16)))
    (return 0)))

;; AVX-512F f32x16 tanh: sign(x) * ((1 - pow2k) - pow2k * p) / (1 + exp(-2*|x|)), cancellation-free near 0.
(def- v512-un-tanh ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((one_f f32x16 (v512-set1-f32 1.0))
        (magic_f f32x16 (v512-set1-f32 12582912.0))
        (i i64 0))
    (while (< i n)
      (let* ((rem i64 (- n i))
             (full i64 (if (>= rem 16) 1 0))
             (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
             (vx f32x16 (if (= full 1) (v512-loadu-f32 x i) (v512-maskz-loadu-f32 k x i)))
             (xi i32x16 (v512-cast-f32->i512 vx))
             (ax i32x16 (v512-and-i512 xi (v512-set1-i32 0x7fffffff)))
             (nx i32x16 (v512-sub-i32 (v512-set1-i32 0x7f800000) ax))
             (ns i32x16 (v512-or-i512 (v512-and-i512 nx (v512-set1-i32 0x80000000)) (v512-set1-i32 0x3f000000)))
             (nf f32x16 (v512-add-f32 (v512-sub-f32 (v512-set1-f32 0.5) (v512-cast-i512->f32 ns)) (v512-set1-f32 8388608.0)))
             (nm i32x16 (v512-sub-i32 (v512-setzero-i512) (v512-and-i512 (v512-cast-f32->i512 nf) (v512-set1-i32 1))))
             (ax0 i32x16 (v512-and-i512 ax (v512-xor-i512 nm (v512-set1-i32 -1))))
             (z f32x16 (v512-mul-f32 (v512-set1-f32 -2.0)
                                     (v512-min-f32 (v512-set1-f32 44.0) (v512-cast-i512->f32 ax0))))
             (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z (v512-set1-f32 1.4426950408889634) magic_f) magic_f))
             (r f32x16 (v512-sub-f32 (v512-sub-f32 z (v512-mul-f32 kf (v512-set1-f32 0.693359375)))
                                     (v512-mul-f32 kf (v512-set1-f32 -0.00021219444005469058))))
             (p f32x16 (v512-fmadd-f32 r (v512-set1-f32 0.000198412698) (v512-set1-f32 0.00138888889)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.00833333333)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.0416666667)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.166666667)))
             (p f32x16 (v512-fmadd-f32 p r (v512-set1-f32 0.5)))
             (p f32x16 (v512-fmadd-f32 p (v512-mul-f32 r r) r))
             (m i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-add-f32 (v512-add-f32 kf (v512-set1-f32 127.0)) magic_f))
                                      (v512-set1-i32 255)))
             (sh i64 0))
        (while (< sh 23)
          (set! m (v512-add-i32 m m))
          (set! sh (+ sh 1)))
        (let* ((pow2k f32x16 (v512-cast-i512->f32 m))
               (e f32x16 (v512-fmadd-f32 p pow2k pow2k))
               (num f32x16 (v512-sub-f32 (v512-sub-f32 one_f pow2k) (v512-mul-f32 pow2k p)))
               (mag f32x16 (v512-div-f32 num (v512-add-f32 one_f e)))
               (sgn i32x16 (v512-and-i512 (v512-cast-f32->i512 vx) (v512-set1-i32 0x80000000)))
               (rout i32x16 (v512-or-i512 (v512-cast-f32->i512 mag) sgn))
               (out f32x16 (v512-cast-i512->f32
                            (v512-xor-i512 rout (v512-and-i512 (v512-xor-i512 rout (v512-set1-i32 0x7fc00000)) nm)))))
          (if (= full 1)
            (v512-storeu-f32! dst i out)
            (v512-mask-storeu-f32! k dst i out))))
      (set! i (+ i 16)))
    (return 0)))

;; Scalar f64 exp(-|x|) helper for fallback sigmoid/tanh (range reduction + degree-8 Taylor). The -104 cut
;; matches the vector arm: below it the f32 sigmoid tail rounds to zero and tanh has already saturated to 1.
;; Cutting at -88 here used to drop roughly sixteen units of representable subnormal sigmoid tail.
(def- v512-scalar-exp-neg ((z f64)) -> f64
  (if (= (f64-lt z -104.0) 1) (return 0.0))
  (let* ((kf f64 (f64- (f64+ (f64* z 1.4426950408889634) 6755399441055744.0) 6755399441055744.0))
         (ki i64 (f64->i64 kf))
         (r f64 (f64- z (f64* kf 0.6931471805599453)))
         (p f64 (f64+ 0.0001984126984126984 (f64* r 0.000024801587301587302)))
         (p f64 (f64+ 0.001388888888888889 (f64* p r)))
         (p f64 (f64+ 0.008333333333333333 (f64* p r)))
         (p f64 (f64+ 0.041666666666666664 (f64* p r)))
         (p f64 (f64+ 0.16666666666666666 (f64* p r)))
         (p f64 (f64+ 0.5 (f64* p r)))
         (er f64 (f64+ 1.0 (f64+ r (f64* p (f64* r r)))))
         (sc f64 (bits->f64 (shl (+ 1023 ki) 52))))
    (return (f64* er sc))))

;; Scalar fallback for v512_unary_f32.
(def- v512-un-scalar ((op i64) (dst (ptr f32 mut)) (x (ptr f32)) (n i64) (p0 f32) (p1 f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((vx f32 (load-f32 x i))
            (r f32 0.0))
        (cond
          ((= op 0) (set! r (bits->f32 (bit-and (f32->bits vx) 0x7fffffff))))
          ((= op 1) (set! r (bits->f32 (bit-xor (f32->bits vx) 0x80000000))))
          ((= op 2)
           (if (= (call-leaf v512-f32-isnan vx) 1)
             (set! r (call-leaf v512-scalar-qnan))
             (set! r (if (= (f32-gt vx 0.0) 1) vx 0.0))))
          ((= op 3)
           (if (= (call-leaf v512-f32-isnan vx) 1)
             (set! r (call-leaf v512-scalar-qnan))
             (set! r (if (!= (bit-and (f32->bits vx) 0x80000000) 0) (f32* vx p0) vx))))
          ((= op 4)
           (if (= (call-leaf v512-f32-isnan vx) 1)
             (set! r (call-leaf v512-scalar-qnan))
             (let ((t1 f32 (call-leaf v512-scalar-max vx p0)))
               (set! r (call-leaf v512-scalar-min t1 p1)))))
          ((= op 5)
           (cond
             ((= (call-leaf v512-f32-isnan vx) 1)
              (set! r (call-leaf v512-scalar-qnan)))
             ((= (f32-gt vx 88.0) 1) (set! r 1.0))
             (t
              (let* ((neg i64 (f32-lt vx 0.0))
                     (ax f64 (f32->f64 (bits->f32 (bit-and (f32->bits vx) 0x7fffffff))))
                     (e f64 (call-leaf v512-scalar-exp-neg (f64- 0.0 ax))))
                (set! r (f64->f32 (f64/ (if (= neg 1) e 1.0) (f64+ 1.0 e))))))))
          (else
           (if (= (call-leaf v512-f32-isnan vx) 1)
             (set! r (call-leaf v512-scalar-qnan))
             (let* ((ax f64 (f32->f64 (bits->f32 (bit-and (f32->bits vx) 0x7fffffff))))
                    (sgn i64 (bit-and (f32->bits vx) 0x80000000)))
               (cond
                 ((= (f64-lt ax 1.0e-4) 1)
                  (set! r (bits->f32 (bit-or (f32->bits (f64->f32 (f64- ax (f64/ (f64* ax (f64* ax ax)) 3.0)))) sgn))))
                 ((= (f64-gt ax 44.0) 1)
                  (set! r (bits->f32 (bit-or 0x3f800000 sgn))))
                 (else
                  (let* ((e f64 (call-leaf v512-scalar-exp-neg (f64* -2.0 ax)))
                         (m f64 (f64/ (f64- 1.0 e) (f64+ 1.0 e))))
                    (set! r (bits->f32 (bit-or (f32->bits (f64->f32 m)) sgn))))))))))
        (put-f32! dst i r))
      (set! i (+ i 1)))
    (return 0)))

;; Contiguous f32 unary op (0=abs, 1=neg, 2=relu, 3=leaky_relu, 4=clamp, 5=sigmoid, 6=tanh).
;; Validates all arguments including slope/clamp bounds before any empty early return.
(def v512_unary_f32 ((op i64) (dst (ptr f32 mut)) (x (ptr f32)) (n i64) (p0 f32) (p1 f32)) -> i64
  (if (or (< op 0) (> op 6) (< n 0) (> n 1073741824)
        (= (ptr-addr dst) 0) (= (ptr-addr x) 0))
    (return -1))
  (if (and (= op 3) (>= (bit-and (f32->bits p0) 0x7fffffff) 0x7f800000))
    (return -1))
  (if (and (= op 4) (= (call-leaf v512-clamp-bad (f32->bits p0) (f32->bits p1)) 1))
    (return -1))
  (if (= (call-leaf v512-ok-alias (ptr-addr dst) (ptr-addr x) (* n 4)) 0)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512)
    (cond
      ((= op 0) (return (call-leaf v512-un-abs dst x n)))
      ((= op 1) (return (call-leaf v512-un-neg dst x n)))
      ((= op 2) (return (call-leaf v512-un-relu dst x n)))
      ((= op 3) (return (call-leaf v512-un-leaky-relu dst x n (f32->bits p0))))
      ((= op 4) (return (call-leaf v512-un-clamp dst x n (f32->bits p0) (f32->bits p1))))
      ((= op 5) (return (call-leaf v512-un-sigmoid dst x n)))
      (else (return (call-leaf v512-un-tanh dst x n)))))
  (return (call-leaf v512-un-scalar op dst x n p0 p1)))

;; ---- Fused residual add + RMSNorm kernel ----

;; Find the largest exponent field, ignoring signs and mantissas. Inf and NaN both map to Inf.
(def- v512-rms-weight-exp ((w (ptr f32)) (n i64)) -> f32
  (attrs avx512)
  (let ((exp_mask i32x16 (v512-set1-i32 0x7f800000))
        (m f32x16 (v512-setzero-f32))
        (i i64 0))
    (while (<= i (- n 16))
      (let ((v f32x16 (v512-loadu-f32 w i)))
        (set! m (v512-max-f32 m (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) exp_mask)))))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1)) (v f32x16 (v512-maskz-loadu-f32 k w i)))
        (set! m (v512-max-f32 m (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) exp_mask))))))
    (return (v512-reduce-max-f32 m))))

;; Clear exponent bit 0 so MINPS never sees a NaN, cap at 2^55, then restore the bit.
;; A capped lane forces a retry at 2^110, and 1024 squares sum to at most 2^122.
(def- v512-rms-add-sumsq ((x (ptr f32)) (res (ptr f32)) (o i64) (n i64)) -> f64
  (attrs avx512)
  (let ((limit f32x16 (v512-set1-f32 36028797018963968.0))
        (exp_bit i32x16 (v512-set1-i32 0x00800000))
        (merged i32x16 (v512-setzero-i512))
        (total f64 0.0)
        (i i64 0))
    (while (< i n)
      (let ((s f32x16 (v512-setzero-f32))
            (stop i64 (+ i 1024)))
        (while (and (< i n) (< i stop))
          (let* ((idx i64 (+ o i))
                 (rem i64 (- n i))
                 (full i64 (if (>= rem 16) 1 0))
                 (k i64 (if (= full 1) 65535 (- (shl 1 rem) 1)))
                 (vh f32x16 (if (= full 1)
                              (v512-add-f32 (v512-loadu-f32 x idx) (v512-loadu-f32 res idx))
                              (v512-add-f32 (v512-maskz-loadu-f32 k x idx) (v512-maskz-loadu-f32 k res idx))))
                 (hb i32x16 (v512-cast-f32->i512 vh))
                 (proxy f32x16 (v512-cast-i512->f32 (v512-and-i512 hb (v512-set1-i32 0x7f7fffff))))
                 (capped i32x16 (v512-cast-f32->i512 (v512-min-f32 proxy limit)))
                 (safe f32x16 (v512-cast-i512->f32 (v512-or-i512 capped (v512-and-i512 hb exp_bit)))))
            (set! merged (v512-or-i512 merged hb))
            (set! s (v512-fmadd-f32 safe safe s)))
          (set! i (+ i 16)))
        (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 s))))))
    ;; A rounded-to-zero sum from nonzero inputs cannot use the zero-row shortcut.
    ;; The remaining magnitudes are small. Adding one exponent unit makes the comparison independent
    ;; of denormal handling; either sign of exact zero maps to the smallest normal f32.
    (if (= (f64-eq total 0.0) 1)
      (let ((test f32x16 (v512-cast-i512->f32 (v512-add-i32 exp_bit
                            (v512-and-i512 merged (v512-set1-i32 0x7fffffff))))))
        (if (= (f32->bits (v512-reduce-max-f32 test)) 0x00800000)
          (return (bits->f64 0x8000000000000000)))))
    (return total)))

;; One fused output traversal: writes h and y together without rereading h. big = inv_rms * 2^64.
(def- v512-rms-scale-w ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                       (o i64) (n i64) (big_bits i64) (down_bits i64)) -> i64
  (attrs avx512)
  (let ((vbig f32x16 (v512-cast-i512->f32 (v512-set1-i32 big_bits)))
        (vdown f32x16 (v512-cast-i512->f32 (v512-set1-i32 down_bits)))
        (i i64 0))
    (while (<= i (- n 16))
      (let* ((idx i64 (+ o i))
             (vh f32x16 (v512-add-f32 (v512-loadu-f32 x idx) (v512-loadu-f32 res idx)))
             (vy f32x16 (v512-mul-f32 (v512-mul-f32 (v512-mul-f32 vh vbig) (v512-loadu-f32 w i)) vdown)))
        (v512-storeu-f32! h idx vh)
        (v512-storeu-f32! y idx vy))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1))
             (idx i64 (+ o i))
             (vh f32x16 (v512-add-f32 (v512-maskz-loadu-f32 k x idx) (v512-maskz-loadu-f32 k res idx)))
             (vy f32x16 (v512-mul-f32 (v512-mul-f32 (v512-mul-f32 vh vbig) (v512-maskz-loadu-f32 k w i)) vdown)))
        (v512-mask-storeu-f32! k h idx vh)
        (v512-mask-storeu-f32! k y idx vy)))
    (return 0)))

;; Extreme-scale and scalar fallback: f64 reduction followed by the same single h+y output traversal.
(def- v512-rms-scale-w-slow ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                            (o i64) (n i64) (eps f64)) -> i64
  (let ((sum f64 0.0)
        (i i64 0))
    (while (< i n)
      (let ((v f64 (f32->f64 (f32+ (load-f32 x (+ o i)) (load-f32 res (+ o i))))))
        (set! sum (f64+ sum (f64* v v))))
      (set! i (+ i 1)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps))))
          (j i64 0))
      (while (< j n)
        (let* ((idx i64 (+ o j))
               (v f32 (f32+ (load-f32 x idx) (load-f32 res idx)))
               (out f32 (f64->f32 (f64* (f64* (f32->f64 v) r) (f32->f64 (load-f32 w j))))))
          (put-f32! h idx v)
          (put-f32! y idx out))
        (set! j (+ j 1))))
    (return 0)))

;; Retains a single-vector row in registers, so ordinary scales write h and y without rereading input or output.
;; Extreme scales use the f64 fallback with all vectors dead before the call, and no earlier output writes.
(def- v512-rms-register-row ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                             (o i64) (n i64) (eps f64)) -> i64
  (attrs avx512)
  (let* ((k i64 (- (shl 1 n) 1))
         (vw f32x16 (v512-maskz-loadu-f32 k w 0))
         (we i32x16 (v512-and-i512 (v512-cast-f32->i512 vw) (v512-set1-i32 0x7f800000)))
         (top i64 (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32 we))))
         (vh f32x16 (v512-add-f32 (v512-maskz-loadu-f32 k x o) (v512-maskz-loadu-f32 k res o)))
         (hb i32x16 (v512-cast-f32->i512 vh))
         (proxy f32x16 (v512-cast-i512->f32 (v512-and-i512 hb (v512-set1-i32 0x7f7fffff))))
         (capped i32x16 (v512-cast-f32->i512 (v512-min-f32 proxy (v512-set1-f32 36028797018963968.0))))
         (safe f32x16 (v512-cast-i512->f32 (v512-or-i512 capped (v512-and-i512 hb (v512-set1-i32 0x00800000)))))
         (sum f64 (f32->f64 (v512-reduce-add-f32 (v512-mul-f32 safe safe)))))
    (if (and (< top 0x53800000) (= (f64-ge sum 1.0e-24) 1) (= (f64-lt sum 1.298074214633707e33) 1))
      (let* ((mean f64 (if (= n 16) (f64* sum 0.0625) (f64/ sum (i64->f64 n))))
             (r f64 (f64/ 1.0 (f64-sqrt (f64+ mean eps)))))
        (if (= (f64-ge r 1.0e-30) 1)
          (let* ((vr f32x16 (v512-cast-i512->f32
                             (v512-set1-i32 (f32->bits (f64->f32 (f64* r 18446744073709551616.0))))))
                 (vy f32x16 (v512-mul-f32 (v512-mul-f32 (v512-mul-f32 vh vr) vw)
                                          (v512-set1-f32 5.421010862427522e-20))))
            (v512-mask-storeu-f32! k h o vh)
            (v512-mask-storeu-f32! k y o vy)
            (return 0)))))
    ;; For exact zero, positive epsilon and finite weights, h * w gives the correct signs.
    (if (and (= (f64-eq sum 0.0) 1) (= (f64-gt eps 0.0) 1) (< top 0x7f800000))
      (let ((test f32x16 (v512-cast-i512->f32 (v512-add-i32 (v512-set1-i32 0x00800000)
                            (v512-and-i512 hb (v512-set1-i32 0x7fffffff))))))
        (if (= (f32->bits (v512-reduce-max-f32 test)) 0x00800000)
          (let ((vy f32x16 (v512-mul-f32 vh vw)))
            (v512-mask-storeu-f32! k h o vh)
            (v512-mask-storeu-f32! k y o vy)
            (return 0)))))
    (return (call-leaf v512-rms-scale-w-slow h y x res w o n eps))))

;; The sum floor bounds r * 2^64 below 2^120 for n <= 2^30. With weights below 2^40,
;; the intermediate |h * r * w| * 2^64 is bounded by roughly sqrt(n) * 2^104 < 2^120.
(def- v512-rms-reduced-row ((h (ptr f32 mut)) (y (ptr f32 mut)) (x (ptr f32)) (res (ptr f32)) (w (ptr f32))
                            (o i64) (n i64) (eps f64) (top i64)) -> i64
  (attrs avx512)
  (let ((sum f64 (call-leaf v512-rms-add-sumsq x res o n)))
    (if (and (= (f64->bits sum) 0x8000000000000000) (= (f64-gt eps 0.0) 1) (< top 0x7f800000))
      (return (call-leaf v512-rms-scale-w h y x res w o n 0x3f800000 0x3f800000)))
    (if (and (< top 0x53800000) (= (f64-ge sum 1.0e-24) 1) (= (f64-lt sum 1.298074214633707e33) 1))
      (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps)))))
        (if (= (f64-ge r 1.0e-30) 1)
          (return (call-leaf v512-rms-scale-w h y x res w o n
                             (f32->bits (f64->f32 (f64* r 18446744073709551616.0))) 0x1f800000))))))
  (return (call-leaf v512-rms-scale-w-slow h y x res w o n eps)))

;; Fused h = x + residual and y = RMSNorm(h, weight, eps), writing both outputs in one traversal.
;; Use scalar below 10 lanes. Rows of 10 to 16 retain h in registers; wider rows use a fused SIMD reduction.
(def v512_fused_add_rmsnorm_f32
  ((rows i64) (n i64) (h (ptr f32 mut)) (y (ptr f32 mut))
   (x (ptr f32)) (residual (ptr f32)) (weight (ptr f32)) (eps f64)) -> i64
  (if (or (< rows 0) (< n 0) (> rows 1073741824) (> n 1073741824)
        (= (ptr-addr h) 0) (= (ptr-addr y) 0) (= (ptr-addr x) 0)
        (= (ptr-addr residual) 0) (= (ptr-addr weight) 0)
        (> (* rows n) 1073741824)
        (= (call-leaf v512-eps-ok eps) 0))
    (return -1))
  (let* ((total i64 (* rows n))
         (bytes i64 (* total 4))
         (wbytes i64 (* n 4))
         (ha i64 (ptr-addr h))
         (ya i64 (ptr-addr y))
         (xa i64 (ptr-addr x))
         (ra i64 (ptr-addr residual))
         (wa i64 (ptr-addr weight)))
    (if (or (= (call-leaf v512-ok-alias ha xa bytes) 0)
          (= (call-leaf v512-ok-alias ha ra bytes) 0)
          (= (call-leaf v512-ok-alias ya xa bytes) 0)
          (= (call-leaf v512-ok-alias ya ra bytes) 0)
          (= ha ya)
          (= (call-leaf v512-ok-disjoint ya bytes ha bytes) 0)
          (= (call-leaf v512-ok-disjoint ha bytes wa wbytes) 0)
          (and (> rows 1) (= (call-leaf v512-ok-disjoint ya bytes wa wbytes) 0))
          (and (<= rows 1) (= (call-leaf v512-ok-alias ya wa bytes) 0)))
      (return -1)))
  (if (or (= rows 0) (= n 0)) (return 0))
  (if (and (>= n 10) (cpu-has-avx512))
    (let ((top i64 (if (> n 16) (f32->bits (call-leaf v512-rms-weight-exp weight n)) 0))
          (row i64 0))
      (while (< row rows)
        (let ((o i64 (* row n)))
          (if (<= n 16)
            (call-leaf v512-rms-register-row h y x residual weight o n eps)
            (call-leaf v512-rms-reduced-row h y x residual weight o n eps top)))
        (set! row (+ row 1)))
      (return 0)))
  (let ((row i64 0))
    (while (< row rows)
      (call-leaf v512-rms-scale-w-slow h y x residual weight (* row n) n eps)
      (set! row (+ row 1)))
    (return 0)))
