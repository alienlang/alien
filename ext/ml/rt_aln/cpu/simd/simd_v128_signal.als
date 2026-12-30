;;; Freestanding f32 DSP for x86-64 SSE2 and AArch64 AdvSIMD (including bare metal
;;; with FP/SIMD enabled). Build with --allow-fp-simd --verify-ir and exactly one
;;; target-matched --quoted-def selector: v128-sig-x64 for x86-64-linux and
;;; x86-64-none, or v128-sig-a64 for aarch64-linux and aarch64-none. Typed
;;; Alien-S has no architecture query, so the selector supplies the address
;;; policy. Omitting it fails closed, because this file defines no unquoted leaves.
;;;
;;; The selector must match the target in production. A wrong selector still
;;; compiles, and it misvalidates memory: v128-sig-x64 on AArch64 treats a tag
;;; as address bits, so tagged null can look non-null and differently tagged
;;; aliases of one buffer can look disjoint and then corrupt each other. The
;;; reverse mismatch does not describe x86-64 memory either, and it exists in
;;; the tests only to exercise AArch64 validation and untagged arithmetic.
;;; On AArch64, validation untags (bit-and addr 0x00ffffffffffffff) before the
;;; null, endpoint and overlap checks. Tagged null is refused even for empty
;;; work, an endpoint may equal 2^56 but may not exceed it, and the same low
;;; 56 bits are one buffer whatever the tag. Loads and stores keep the caller's
;;; original tagged pointers; only the validation copies lose the top byte.
;;; x86-64 keeps the original full 64-bit checks, byte for byte.
;;;
;;; Pass the mode from v128_signal_init as the last argument to each kernel. Hosted
;;; callers can pass disable=1 for ALIEN_NO_SIMD=1; this leaf never reads the environment.
;;; Dimensions are in [0, 2^30]. Spans are implicit; callers supply live, possibly
;;; unaligned memory. Nulls, wrapped ranges, and overlap involving writes return -1
;;; without writing. Read-only spans can alias. Valid empty work returns 0 without writes.
;;; Use the default IEEE FP mode (nearest-even, gradual underflow). Dot products and
;;; biquads round each operation to f32. Pre-emphasis is single-rounded.

;; Dispatch leaves precede the address policy, as they did before TBI.
(def v128-sig-head ()
  '(
;; Both supported architectures provide baseline 128-bit SIMD.
(def v128_signal_has_simd () -> i64
  (return 1))

;; Returns a caller-owned policy value; there is no global initialization or cache.
(def v128_signal_init ((disable i64)) -> i64
  (return (if (= disable 0) (call-leaf v128_signal_has_simd) 0)))
))

;; Original full 64-bit address validation for x86-64, in its original
;; position before the kernels so the x86-64 object does not grow.
(def v128-sig-x64-addr ()
  '(
;; Tests the inclusive last byte, allowing a span to end exactly at UINT64_MAX.
(def- signal-wraps ((base u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u> (- bytes 1) (bit-not base))) 1 0)))

;; Checks a word span before converting its length to bytes. The last f32 can start
;; at UINT64_MAX - 3, and a zero-length span has no last word.
(def- signal-words-wrap ((base u64) (words u64)) -> i64
  (return (if (and (!= words 0)
                   (or (u> base 0xfffffffffffffffc)
                       (u> (- words 1) (shr (- 0xfffffffffffffffc base) 2)))) 1 0)))

;; Compares already-validated spans by unsigned distance, without endpoint addition.
(def- signal-intersects ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (return (if (and (!= an 0) (!= bn 0)
                   (if (u<= a b) (u< (- b a) an) (u< (- a b) bn))) 1 0)))
))

;; AArch64 top-byte-ignore address validation, in the same position.
(def v128-sig-a64-addr ()
  '(
;; A null base is invalid at any length, including zero. Subtraction from 2^56
;; accepts an endpoint of exactly 2^56 and refuses 2^56 + 1 without overflow.
(def- signal-wraps ((base u64) (bytes u64)) -> i64
  (let ((x u64 (bit-and base 0x00ffffffffffffff)))
    (return (if (or (= x 0) (u> bytes (- 0x0100000000000000 x))) 1 0))))

;; Every kernel checks every operand here, so this also catches tagged null on
;; empty spans that ptr-null? cannot see. Word counts stay unshifted until the
;; comparison, which keeps the exact and one-byte-past endpoints distinct.
(def- signal-words-wrap ((base u64) (words u64)) -> i64
  (let ((x u64 (bit-and base 0x00ffffffffffffff)))
    (return (if (or (= x 0) (u> words (shr (- 0x0100000000000000 x) 2))) 1 0))))

;; Compares already-validated spans by their low 56 bits, so 0xb4 against 0xb5
;; and 0xb4 against untagged aliases intersect exactly like untagged ones.
(def- signal-intersects ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((x u64 (bit-and a 0x00ffffffffffffff)) (y u64 (bit-and b 0x00ffffffffffffff)))
    (return (if (and (!= an 0) (!= bn 0)
                     (if (u<= x y) (u< (- y x) an) (u< (- x y) bn))) 1 0))))
))

;; Shared exports and kernels. They validate copies of the addresses, then
;; load and store through the caller's original pointers.
(def v128-sig-kernels ()
  '(
;; Returns 1 for intersecting byte ranges or either invalid range: a wrapped
;; range, or (under TBI) an untagged null or a range ending above 2^56.
(def v128_signal_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf signal-wraps a an) 1) (= (call-leaf signal-wraps b bn) 1)) (return 1))
  (return (call-leaf signal-intersects a an b bn)))

;; Computes each remaining dot in tap order, beginning at output index start.
(def- signal-dot-scalar ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64)
                         (first i64) (step i64) (start i64)) -> i64
  (let ((i i64 start))
    (while (< i m)
      (let ((sum f32 0.0) (j i64 0) (pos i64 (+ i first)))
        (while (< j k)
          (set! sum (f32+ sum (f32* (bits->f32 (load-u32 h j)) (load-f32 x pos))))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (put-f32! out i sum))
      (set! i (+ i 1))))
  (return 0))

;; Runs four independent dots per full block, without loads or FP work in inactive lanes.
(def- signal-dot-wide ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64)
                       (first i64) (step i64)) -> i64
  (let ((i i64 0) (full i64 (bit-and m -4)) (zero v128 (v128-splat-f32 0.0)))
    (while (< i full)
      (let ((sum v128 zero) (j i64 0) (pos i64 (+ i first)))
        (while (< j k)
          (let ((w v128 (v128-splat-f32 (bits->f32 (load-u32 h j)))))
            (set! sum (v128-f32x4-add sum (v128-f32x4-mul w (load-v128-f32 x pos)))))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (put-v128-f32! out i sum))
      (set! i (+ i 4)))
    (if (< i m) (return (call-leaf signal-dot-scalar out x h m k first step i))))
  (return 0))

;; Checks all declared spans, even when k=0 gives no outputs.
(def- signal-dot ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64) (step i64) (mode i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? h) (u> n 1073741824) (u> k n)) (return -1))
  (let ((m i64 (if (= k 0) 0 (+ (- n k) 1))) (o u64 (ptr-addr out)) (in u64 (ptr-addr x)) (taps u64 (ptr-addr h)))
    (if (or (= (call-leaf signal-words-wrap o m) 1) (= (call-leaf signal-words-wrap in n) 1)
            (= (call-leaf signal-words-wrap taps k) 1)) (return -1))
    (if (or (= (call-leaf signal-intersects o (* 4 m) in (* 4 n)) 1)
            (= (call-leaf signal-intersects o (* 4 m) taps (* 4 k)) 1)) (return -1))
    (if (= m 0) (return 0))
    (let ((first i64 (if (< step 0) (- k 1) 0)))
      (if (and (>= m 8) (= mode 1)) (return (call-leaf signal-dot-wide out x h m k first step)))
      (return (call-leaf signal-dot-scalar out x h m k first step 0)))))

;; out[t] = sum h[j] * x[t + k - 1 - j]. h holds k raw f32 words.
(def v128_fir_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64) (mode i64)) -> i64
  (return (call-leaf signal-dot out x h n k -1 mode)))

;; out[t] = sum h[j] * x[t + j]. h holds k raw f32 words.
(def v128_xcorr_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64) (mode i64)) -> i64
  (return (call-leaf signal-dot out x h n k 1 mode)))

;; Advances time-major frames. Each frame handles only full vector blocks, then the
;; same scalar recurrence used when full=0. State is rounded to f32 in both paths.
(def- signal-bank ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                   (frames i64) (channels i64) (full i64)) -> i64
  (let* ((b0 f32 (bits->f32 (load-u32 h 0))) (b1 f32 (bits->f32 (load-u32 h 1))) (b2 f32 (bits->f32 (load-u32 h 2)))
         (a1 f32 (bits->f32 (load-u32 h 3))) (a2 f32 (bits->f32 (load-u32 h 4)))
         (vb0 v128 (v128-splat-f32 b0)) (vb1 v128 (v128-splat-f32 b1)) (vb2 v128 (v128-splat-f32 b2))
         (va1 v128 (v128-splat-f32 a1)) (va2 v128 (v128-splat-f32 a2)) (base i64 0) (end i64 (* frames channels)))
    (while (< base end)
      (let ((c i64 0))
        (while (< c full)
          (let* ((i i64 (+ base c)) (v v128 (load-v128-f32 x i))
                 (y v128 (v128-f32x4-add (v128-f32x4-mul vb0 v) (load-v128-f32 z1 c))))
            (put-v128-f32! out i y)
            (put-v128-f32! z1 c (v128-f32x4-add (v128-f32x4-sub (v128-f32x4-mul vb1 v) (v128-f32x4-mul va1 y))
                                               (load-v128-f32 z2 c)))
            (put-v128-f32! z2 c (v128-f32x4-sub (v128-f32x4-mul vb2 v) (v128-f32x4-mul va2 y))))
          (set! c (+ c 4)))
        (while (< c channels)
          (let* ((i i64 (+ base c)) (v f32 (load-f32 x i)) (y f32 (f32+ (f32* b0 v) (load-f32 z1 c))))
            (put-f32! out i y)
            (put-f32! z1 c (f32+ (f32- (f32* b1 v) (f32* a1 y)) (load-f32 z2 c)))
            (put-f32! z2 c (f32- (f32* b2 v) (f32* a2 y))))
          (set! c (+ c 1))))
      (set! base (+ base channels))))
  (return 0))

;; Direct-form II transposed biquad. h holds b0,b1,b2,a1,a2, normalized by a0.
;; z1 and z2 hold persistent per-channel state, even when frames=0.
(def v128_biquad_bank_f32 ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                          (frames i64) (channels i64) (mode i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? z1) (ptr-null? z2) (ptr-null? h)
          (u> frames 1073741824) (u> channels 1073741824)) (return -1))
  ;; The per-axis checks bound the product to 2^60 words before any byte scaling.
  (let ((n u64 (* frames channels)) (o u64 (ptr-addr out)) (in u64 (ptr-addr x))
        (s1 u64 (ptr-addr z1)) (s2 u64 (ptr-addr z2)) (coeff u64 (ptr-addr h)))
    (if (or (= (call-leaf signal-words-wrap o n) 1) (= (call-leaf signal-words-wrap in n) 1)
            (= (call-leaf signal-words-wrap s1 channels) 1) (= (call-leaf signal-words-wrap s2 channels) 1)
            (= (call-leaf signal-words-wrap coeff 5) 1)) (return -1))
    (let ((bytes u64 (* 4 n)) (state u64 (* 4 channels)))
      (if (or (= (call-leaf signal-intersects o bytes in bytes) 1)
              (= (call-leaf signal-intersects o bytes coeff 20) 1)
              (= (call-leaf signal-intersects s1 state s2 state) 1)
              (= (call-leaf signal-intersects s1 state o bytes) 1)
              (= (call-leaf signal-intersects s2 state o bytes) 1)
              (= (call-leaf signal-intersects s1 state in bytes) 1)
              (= (call-leaf signal-intersects s2 state in bytes) 1)
              (= (call-leaf signal-intersects s1 state coeff 20) 1)
              (= (call-leaf signal-intersects s2 state coeff 20) 1))
        (return -1)))
    (if (= n 0) (return 0)))
  (let ((full i64 (if (and (>= channels 8) (= mode 1)) (bit-and channels -4) 0)))
    (return (call-leaf signal-bank out x z1 z2 h frames channels full))))

;; The f32 product is exact in f64. At an f32 midpoint, FastTwoSum finds the lost
;; bits under nearest-even; nudging one f64 ULP toward the exact sum breaks a false
;; tie. In directed rounding modes the nudge cannot cross either f32 endpoint.
(def- signal-pre-fused ((neg f64) (last f32) (v f32)) -> f32
  (let* ((a f64 (f64* neg (f32->f64 last))) (b f64 (f32->f64 v)) (sum f64 (f64+ a b))
         (bits i64 (f64->bits sum)) (exp i64 (- (bit-and (shr bits 52) 2047) 1023)))
    ;; The half-ULP is fraction bit 28 for normals or 2^-150 for subnormals.
    (if (and (= (bit-and bits 0x0fffffff) 0) (>= exp -150) (<= exp 127))
      (let ((half i64 (shl 1 (if (< exp -126) (+ 52 (- -150 exp)) 28))))
        (if (= (bit-and bits (- (* 2 half) 1)) half)
          (let* ((a-first i64 (f64-ge (f64-abs a) (f64-abs b)))
                 (large f64 (if (= a-first 1) a b)) (small f64 (if (= a-first 1) b a))
                 (err f64 (f64- small (f64- sum large))))
            (if (= (f64-ne err 0.0) 1)
              (let* ((sum-neg i64 (shr bits 63)) (err-neg i64 (f64-lt err 0.0))
                     (step i64 (if (= sum-neg err-neg) 1 -1)))
                (return (f64->f32 (bits->f64 (+ bits step))))))))))
    (return (f64->f32 sum))))

;; Scalar prefix, fallback and tail share the same exact rounding and history rule.
(def- signal-pre-scalar ((out (ptr f32 mut)) (x (ptr f32)) (i i64) (end i64) (neg f64) (prev f32)) -> i64
  (let ((j i64 i) (last f32 prev))
    (while (< j end)
      (let ((v f32 (load-f32 x j)))
        (put-f32! out j (call-leaf signal-pre-fused neg last v))
        (set! last v))
      (set! j (+ j 1))))
  (return 0))

;; SSE2 cannot fuse f32 operations. Scale power-of-two coefficients in SIMD only
;; when all products are exact; classify history by bits, never by speculative FP.
;; For other scales or exceptional blocks the scalar FMA preserves single rounding.
(def- signal-pre-wide ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (neg f32) (prev f32) (shift i64)) -> i64
  (let* ((i i64 1) (d f64 (f32->f64 neg)) (scale v128 (v128-splat-f32 neg))
         (lo v128 (v128-splat-i32 (if (< shift 0) (- (shl (- 1 shift) 23) 1) 0x007fffff)))
         (hi v128 (v128-splat-i32 (if (> shift 0) (shl (- 255 shift) 23) 0x7f800000))))
    (put-f32! out 0 (call-leaf signal-pre-fused d prev (load-f32 x 0)))
    (while (<= i (- n 4))
      (let ((last v128 (load-v128-f32 x (- i 1))) (exact i64 1))
        (if (!= shift 0)
          (let* ((abs v128 (v128-i32x4-lshr (v128-i32x4-shl last 1) 1))
                 (above v128 (v128-i32x4-add (v128-i32x4-gt abs lo) (v128-i32x4-eq abs (v128-splat-i32 0))))
                 (valid v128 (v128-i32x4-add above (v128-i32x4-gt hi abs))))
            (set! exact (if (= (v128-reduce-add-i32 valid) -8) 1 0))))
        (if (= exact 1)
          (put-v128-f32! out i (v128-fma-f32 (load-v128-f32 x i) scale last))
          (call-leaf signal-pre-scalar out x i (+ i 4) d (load-f32 x (- i 1)))))
      (set! i (+ i 4)))
    (if (< i n) (return (call-leaf signal-pre-scalar out x i n d (load-f32 x (- i 1))))))
  (return 0))

;; out[t] = fma(-alpha, last, x[t]); last is prev at t=0 and x[t-1] otherwise.
(def v128_preemphasis_f32 ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32) (mode i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (u> n 1073741824)) (return -1))
  (let ((o u64 (ptr-addr out)) (in u64 (ptr-addr x)))
    (if (or (= (call-leaf signal-words-wrap o n) 1) (= (call-leaf signal-words-wrap in n) 1)) (return -1))
    (if (= (call-leaf signal-intersects o (* 4 n) in (* 4 n)) 1) (return -1)))
  (if (= n 0) (return 0))
  (let* ((word i64 (f32->bits alpha)) (neg f32 (bits->f32 (bit-xor word 0x80000000)))
         (exp i64 (bit-and (shr word 23) 255)))
    (if (and (>= n 9) (= (bit-and word 0x007fffff) 0) (> exp 0) (< exp 255) (= mode 1))
      (return (call-leaf signal-pre-wide out x n neg prev (- exp 127))))
    (return (call-leaf signal-pre-scalar out x 0 n (f32->f64 neg) prev))))
))

;; Full x86-64 module: dispatch, 64-bit validation, then the kernels.
(def v128-sig-x64 () (append (v128-sig-head) (v128-sig-x64-addr) (v128-sig-kernels)))

;; Full AArch64 module: dispatch, TBI validation, then the same kernels.
(def v128-sig-a64 () (append (v128-sig-head) (v128-sig-a64-addr) (v128-sig-kernels)))
