;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_signal.als -- v256 (AVX2 + FMA3) signal kernels
;;;
;;; Freestanding Typed Alien-S: no heap, no libc. CPU dispatch reads the
;;; (cpu-has-avx2-fma) flag word set once by v256_signal_init from CPUID/XGETBV
;;; (AVX2, FMA3 with YMM state). Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_signal.als
;;;     --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v256_signal.o
;;; The host must call v256_signal_init once with the ALIEN_NO_AVX2 switch before any
;;; kernel: pass 1 exactly when the variable is set to a non-empty value other than
;;; "0", and 0 when it is unset, empty or "0". Until then (cpu-has-avx2-fma) is 0
;;; and kernels run scalar only. On bare metal pass 0. This module carries ZERO
;;; static-i64, ZERO atomics and no --allow-static-mut; its only writable state is
;;; the 8-byte compiler-owned CPU feature word behind (cpu-has-avx2-fma), written by
;;; (cpu-features-init! off), which is counted as compiler-owned rather than
;;; library-owned storage.
;;;
;;; All spans are implicit in the dimensions; callers must provide live, possibly
;;; unaligned memory. Returns 0 on success or -1 without writes on invalid
;;; dimensions, null pointers, wrapped spans, or overlap involving a writable span.
;;; Read-only spans may alias. Dimensions are in [0, 2^30]. Every entry point
;;; checks every argument first, even when a dimension is 0: the full declared-range
;;; overlap and wraparound checks run before any empty early-return, so an empty
;;; call with a wrapping or overlapping span is still rejected before any write.
;;; Valid empty work writes nothing. Coefficients accept all IEEE f32 values.
;;;
;;; Routing and rounding are exact, per kernel. The dot products run the scalar
;;; loop, which rounds every product and every sum separately, whenever there are
;;; fewer than 8 outputs, so a short call is bit-identical on both arms; at 8 or
;;; more outputs the wide arm computes every output with AVX2 fused multiply-adds
;;; in tap order, covering a remainder with one final block that starts at m - 8
;;; and rewrites some outputs with the same values, so no output ever runs an
;;; emulated fused step. The biquad runs the scalar loop below 8 channels; at 8 or
;;; more, channels below the largest multiple of 8 fuse only y in vector lanes
;;; while their state updates keep separate vector multiplies, subtractions and
;;; additions, and the leftover channels use the same scalar arithmetic the fallback
;;; arm uses, so a leftover channel rounds every product separately exactly as the
;;; fallback does. Pre-emphasis uses single-rounding f32 multiply-add on both arms,
;;; including at chunk boundaries; the scalar path reaches it by exact f64
;;; arithmetic with one f64 ULP repair at f32 midpoints. A fused dot or biquad lane
;;; can therefore differ from the fallback at each step, and under cancellation
;;; the relative difference between arms can be arbitrarily large (for example
;;; +0.0 on one arm vs -2^-26 on the other); differences also carry through later
;;; biquad frames. No tolerance beyond that per-step rounding difference is promised.
;;; Vector constants inside AVX2 loops use integer broadcasts (v256-set1-i32 plus
;;; v256-cast-i256->f32) to avoid legacy SSE scalar transfers and their AVX2
;;; transition stalls, and the wide biquad finishes its vector pass before calling
;;; the scalar loop for the leftover channels, so no vector stays live across the
;;; scalar code and the compiler emits vzeroupper between the passes.
;;;
;;; Floating-point scope: callers are assumed to run in default IEEE-754
;;; round-to-nearest-even mode with FTZ and DAZ off (not verified at runtime).
;;; Floating-point exception flags (FE_INVALID, FE_OVERFLOW, FE_UNDERFLOW,
;;; FE_INEXACT) are not part of the contract and may differ between wide and scalar
;;; arms (for example alpha = +Inf over x = [1, 0, qNaN, ...], n = 9). There are no
;;; inactive vector lanes: every vector block covers only live outputs or channels.
;;; Intermediate f32 sums in FIR and biquad may overflow to infinity even when the
;;; exact result is finite (for example h=[1,2] with x=[-FLT_MAX,FLT_MAX], b0=2 with
;;; v=FLT_MAX and z1=-FLT_MAX, or h=[1,1,1] with x=[3e38,3e38,-3e38]).
;;;
;;; Entry points: v256_fir_valid_f32 and v256_xcorr_valid_f32 (valid FIR and
;;; correlation against raw f32 tap words), v256_biquad_bank_f32 (Direct-Form II
;;; transposed biquad bank over [frames][channels] with persistent z1/z2 and five
;;; shared a0-normalized coefficients), v256_preemphasis_f32
;;; (out[t] = x[t] - alpha * last), plus v256_signal_check_overlap,
;;; v256_signal_init and v256_signal_has_avx2. The host calls v256_signal_init
;;; once, then any kernel; kernels share no state and may run on many threads with
;;; disjoint output ranges.

;; Startup probe. The host calls this once with 1 exactly when ALIEN_NO_AVX2 is set
;; to a non-empty value other than "0", then the kernels dispatch on
;; (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_signal_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Tests the inclusive last byte, without requiring a representable one-past-end address.
(def- signal-wraps ((base u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u> (- bytes 1) (bit-not base))) 1 0)))

;; Returns 1 for intersecting byte ranges or a wrapped nonempty range, 0 otherwise.
(def v256_signal_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf signal-wraps a an) 1) (= (call-leaf signal-wraps b bn) 1)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Computes a valid sliding dot product, starting at tap offset first and stepping by step.
(def- signal-dot-scalar ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64) (first i64) (step i64)) -> i64
  (let ((t0 i64 0))
    (while (< t0 m)
      (let ((sum f32 0.0) (j i64 0) (pos i64 (+ t0 first)))
        (while (< j k)
          (set! sum (f32+ sum (f32* (bits->f32 (load-u32 h j)) (load-f32 x pos))))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (put-f32! out t0 sum))
      (set! t0 (+ t0 1))))
  (return 0))

;; Computes 8 adjacent outputs per tap broadcast, for m >= 8 only. The blocks
;; advance by 8 and the last one shifts back to m - 8 when m is not a multiple of
;; 8, so it rewrites the overlap with identical fused values instead of leaving a
;; scalar tail. Every load and store stays inside the declared spans in either tap
;; direction, and the output span cannot overlap the inputs, so rewriting an
;; output cannot disturb a sample or tap that a later block still reads.
(def- signal-dot-wide ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64) (first i64) (step i64)) -> i64
  (attrs avx2-fma)
  (let ((t0 i64 0) (last i64 (- m 8)))
    (while (<= t0 last)
      (let ((sum f32x8 (v256-setzero-f32)) (j i64 0) (pos i64 (+ t0 first)))
        (while (< j k)
          (let ((w f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h j)))))
            (set! sum (v256-fmadd-f32 w (v256-loadu-f32 x pos) sum)))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (v256-storeu-f32 out t0 sum))
      (if (= t0 last) (set! t0 m) (set! t0 (if (> (+ t0 8) last) last (+ t0 8))))))
  (return 0))

;; Checks spans before choosing a backend. There are n - k + 1 outputs for k > 0, none for k = 0.
(def- signal-dot ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64) (step i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? h) (u> n 1073741824) (u> k n)) (return -1))
  (let ((m i64 (if (= k 0) 0 (+ (- n k) 1))))
    (if (or (= (call-leaf v256_signal_check_overlap (ptr-addr out) (* 4 m) (ptr-addr x) (* 4 n)) 1)
            (= (call-leaf v256_signal_check_overlap (ptr-addr out) (* 4 m) (ptr-addr h) (* 4 k)) 1))
      (return -1))
    (if (= k 0) (return 0))
    (let ((first i64 (if (< step 0) (- k 1) 0)))
      ;; Fewer than 8 outputs cannot fill one vector block, so they run the scalar
      ;; arm's own loop rather than a slower emulated fused step per element.
      (if (and (cpu-has-avx2-fma) (>= m 8)) (return (call-leaf signal-dot-wide out x h m k first step)))
      (return (call-leaf signal-dot-scalar out x h m k first step)))))

;; out[t] = sum h[j] * x[t + k - 1 - j] over k taps. h holds k raw f32 words.
(def v256_fir_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64)) -> i64
  (return (call-leaf signal-dot out x h n k -1)))

;; out[t] = sum h[j] * x[t + j] over k taps. h holds k raw f32 words.
(def v256_xcorr_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64)) -> i64
  (return (call-leaf signal-dot out x h n k 1)))

;; Advances one channel c in frame order, keeping its state in registers and
;; using the same scalar arithmetic as the frame-outer fallback loop.
(def- signal-biquad-scalar-1ch ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                                (frames i64) (channels i64) (c i64)) -> i64
  (let ((b0 f32 (bits->f32 (load-u32 h 0))) (b1 f32 (bits->f32 (load-u32 h 1)))
        (b2 f32 (bits->f32 (load-u32 h 2))) (a1 f32 (bits->f32 (load-u32 h 3)))
        (a2 f32 (bits->f32 (load-u32 h 4))) (s1 f32 (load-f32 z1 c)) (s2 f32 (load-f32 z2 c))
        (i i64 c) (end i64 (* frames channels)))
    (while (< i end)
      (let* ((v f32 (load-f32 x i)) (y f32 (f32+ (f32* b0 v) s1)))
        (put-f32! out i y)
        (set! s1 (f32+ (f32- (f32* b1 v) (f32* a1 y)) s2))
        (set! s2 (f32- (f32* b2 v) (f32* a2 y))))
      (set! i (+ i channels)))
    (put-f32! z1 c s1)
    (put-f32! z2 c s2))
  (return 0))

;; Frame-outer scalar loop for full channel range [0, channels) (same instructions as
;; main's v512 fallback for 2 or more channels; timing varies about 10% with code alignment).
(def- signal-biquad-scalar-0 ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                              (frames i64) (channels i64)) -> i64
  (let ((b0 f32 (bits->f32 (load-u32 h 0))) (b1 f32 (bits->f32 (load-u32 h 1)))
        (b2 f32 (bits->f32 (load-u32 h 2))) (a1 f32 (bits->f32 (load-u32 h 3)))
        (a2 f32 (bits->f32 (load-u32 h 4))) (base i64 0) (end i64 (* frames channels)))
    (while (< base end)
      (let ((c i64 0))
        (while (< c channels)
          (let* ((i i64 (+ base c)) (v f32 (load-f32 x i)) (y f32 (f32+ (f32* b0 v) (load-f32 z1 c))))
            (put-f32! out i y)
            (put-f32! z1 c (f32+ (f32- (f32* b1 v) (f32* a1 y)) (load-f32 z2 c)))
            (put-f32! z2 c (f32- (f32* b2 v) (f32* a2 y))))
          (set! c (+ c 1))))
      (set! base (+ base channels))))
  (return 0))

;; Advances channels [first, channels) of each independent filter. A single remaining channel keeps z1/z2
;; in registers across all frames; two or more channels advance frame-outer for cross-channel ILP and
;; sequential cache access (with a dedicated 7-arg leaf when first == 0).
(def- signal-biquad-scalar ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                           (frames i64) (channels i64) (first i64)) -> i64
  (if (= (- channels first) 1)
    (return (call-leaf signal-biquad-scalar-1ch out x z1 z2 h frames channels first)))
  (if (= first 0)
    (return (call-leaf signal-biquad-scalar-0 out x z1 z2 h frames channels)))
  (let ((b0 f32 (bits->f32 (load-u32 h 0))) (b1 f32 (bits->f32 (load-u32 h 1)))
        (b2 f32 (bits->f32 (load-u32 h 2))) (a1 f32 (bits->f32 (load-u32 h 3)))
        (a2 f32 (bits->f32 (load-u32 h 4))) (base i64 0) (end i64 (* frames channels)))
    (while (< base end)
      (let ((c i64 first))
        (while (< c channels)
          (let* ((i i64 (+ base c)) (v f32 (load-f32 x i)) (y f32 (f32+ (f32* b0 v) (load-f32 z1 c))))
            (put-f32! out i y)
            (put-f32! z1 c (f32+ (f32- (f32* b1 v) (f32* a1 y)) (load-f32 z2 c)))
            (put-f32! z2 c (f32- (f32* b2 v) (f32* a2 y))))
          (set! c (+ c 1))))
      (set! base (+ base channels))))
  (return 0))

;; Advances packed channel blocks in frame order, then advances the leftover
;; channels with the same scalar arithmetic in a second pass over the same rows. The
;; vector constants die with the first pass so the compiler emits vzeroupper before
;; the scalar code.
(def- signal-biquad-wide ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                         (frames i64) (channels i64)) -> i64
  (attrs avx2-fma)
  (let ((full i64 (bit-and channels -8))
        (base i64 0) (end i64 (* frames channels)))
    (let ((b0 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h 0))))
          (b1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h 1))))
          (b2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h 2))))
          (a1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h 3))))
          (a2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 h 4)))))
      (while (< base end)
        (let ((c i64 0))
          (while (< c full)
            (let* ((i i64 (+ base c)) (v f32x8 (v256-loadu-f32 x i))
                   (y f32x8 (v256-fmadd-f32 b0 v (v256-loadu-f32 z1 c))))
              (v256-storeu-f32 out i y)
              (let ((s1v f32x8 (v256-sub-f32 (v256-mul-f32 b1 v) (v256-mul-f32 a1 y)))
                    (s2v f32x8 (v256-sub-f32 (v256-mul-f32 b2 v) (v256-mul-f32 a2 y))))
                (v256-storeu-f32 z1 c (v256-add-f32 s1v (v256-loadu-f32 z2 c)))
                (v256-storeu-f32 z2 c s2v)))
            (set! c (+ c 8))))
        (set! base (+ base channels))))
    (if (< full channels) (return (call-leaf signal-biquad-scalar out x z1 z2 h frames channels full))))
  (return 0))

;; Direct-form II transposed biquad for contiguous frames x[frames][channels]. h holds the five
;; shared, a0-normalized f32 words b0,b1,b2,a1,a2. z1 and z2 are persistent channel arrays.
(def v256_biquad_bank_f32 ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                          (frames i64) (channels i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? z1) (ptr-null? z2) (ptr-null? h)
          (u> frames 1073741824) (u> channels 1073741824))
    (return -1))
  (let ((bytes i64 (* 4 (* frames channels))) (state i64 (* 4 channels))
        (o i64 (ptr-addr out)) (in i64 (ptr-addr x)) (s1 i64 (ptr-addr z1))
        (s2 i64 (ptr-addr z2)) (coeff i64 (ptr-addr h)))
    (if (or (= (call-leaf v256_signal_check_overlap o bytes in bytes) 1)
            (= (call-leaf v256_signal_check_overlap o bytes coeff 20) 1)
            (= (call-leaf v256_signal_check_overlap s1 state s2 state) 1)
            (= (call-leaf v256_signal_check_overlap s1 state o bytes) 1)
            (= (call-leaf v256_signal_check_overlap s2 state o bytes) 1)
            (= (call-leaf v256_signal_check_overlap s1 state in bytes) 1)
            (= (call-leaf v256_signal_check_overlap s2 state in bytes) 1)
            (= (call-leaf v256_signal_check_overlap s1 state coeff 20) 1)
            (= (call-leaf v256_signal_check_overlap s2 state coeff 20) 1))
      (return -1)))
  (if (or (= frames 0) (= channels 0)) (return 0))
  ;; Below eight channels no vector block fits, so run the scalar kernel.
  (if (< channels 8) (return (call-leaf signal-biquad-scalar out x z1 z2 h frames channels 0)))
  (if (cpu-has-avx2-fma) (return (call-leaf signal-biquad-wide out x z1 z2 h frames channels)))
  (return (call-leaf signal-biquad-scalar out x z1 z2 h frames channels 0)))

;; The product of two f32s is exact in f64. At an f32 midpoint, FastTwoSum finds the
;; lost addend bits under nearest-even; one f64 ULP toward the exact sum breaks a false tie.
;; In directed rounding modes, nudging a midpoint cannot cross an f32 endpoint.
(def- signal-pre-fused ((neg f64) (last f32) (v f32)) -> f32
  (let* ((a f64 (f64* neg (f32->f64 last))) (b f64 (f32->f64 v)) (sum f64 (f64+ a b))
         (bits i64 (f64->bits sum)) (exp i64 (- (bit-and (shr bits 52) 2047) 1023)))
    ;; The half-ULP is fraction bit 28 (52 - 24) for normals, or 2^-150 for subnormals.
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

;; Takes the previous sample from a scalar carry for the initial sample and from x thereafter.
(def- signal-pre-scalar ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (let ((i i64 0) (last f32 prev) (neg f64 (f32->f64 (bits->f32 (bit-xor (f32->bits alpha) 0x80000000)))))
    (while (< i n)
      (let ((v f32 (load-f32 x i)))
        (put-f32! out i (call-leaf signal-pre-fused neg last v))
        (set! last v))
      (set! i (+ i 1))))
  (return 0))

;; Runs the initial sample by exact scalar FMA, then 8-lane FMA blocks, then scalar tails.
(def- signal-pre-wide ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (attrs avx2-fma)
  (let ((neg-v f32x8 (v256-cast-i256->f32 (v256-set1-i32 (bit-xor (f32->bits alpha) 0x80000000))))
        (neg-s f64 (f32->f64 (bits->f32 (bit-xor (f32->bits alpha) 0x80000000)))))
    (put-f32! out 0 (call-leaf signal-pre-fused neg-s prev (load-f32 x 0)))
    (let ((i i64 1))
      (while (<= i (- n 8))
        (v256-storeu-f32 out i (v256-fmadd-f32 neg-v (v256-loadu-f32 x (- i 1)) (v256-loadu-f32 x i)))
        (set! i (+ i 8)))
      (while (< i n)
        (put-f32! out i (call-leaf signal-pre-fused neg-s (load-f32 x (- i 1)) (load-f32 x i)))
        (set! i (+ i 1)))))
  (return 0))

;; out[t] = x[t] - alpha * last, where last is prev at t=0 and x[t-1] otherwise.
(def v256_preemphasis_f32 ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (u> n 1073741824)) (return -1))
  (let ((bytes i64 (* 4 n)))
    (if (= (call-leaf v256_signal_check_overlap (ptr-addr out) bytes (ptr-addr x) bytes) 1) (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma) (return (call-leaf signal-pre-wide out x n alpha prev)))
  (return (call-leaf signal-pre-scalar out x n alpha prev)))

;; Reports the cached CPU and OS feature decision used by all dispatchers.
(def v256_signal_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))
