;;; Freestanding 8-lane AVX2+FMA3 twin of simd_v512_audio.als.
;;; Build with --allow-fp-simd and --verify-ir. No allocation or libc calls.
;;; No static-i64 or atomics: the only writable word is the 8-byte compiler-owned
;;; CPU feature word set once by v256_audio_init via (cpu-features-init! off).
;;; The host calls v256_audio_init once with 1 when ALIEN_NO_AVX2 is non-empty
;;; (0 when unset, empty, or on bare metal), then kernels dispatch on (cpu-has-avx2-fma).
;;; Every kernel returns -1 before any write on invalid arguments, 0 for empty
;;; work or scalar execution, and 1 for AVX2 execution. The two arithmetic
;;; orders are not generally bit-identical.
;;;
;;; Pointer capacities count elements (f32 samples or u32 band bounds). Non-null
;;; live spans are caller-owned; this module checks dimensions, capacities,
;;; address wrap, and write/read or write/write overlap before writing.
;;; Read-only spans may alias. Only the used portion of each span participates
;;; in overlap checks. Assumes FTZ and DAZ off and rounding to nearest with
;;; gradual underflow. Windowing and overlap-add require 1 <= hop <= n_fft.
;;; Pass only complete frames (drop any partial last frame). Overlap-add clears
;;; its used output and scratch. All dimensions are capped at 2^30.
;;; Overlap-add adds each full product to the previous f32 sum before rounding
;;; (f64 intermediate on scalar, FMA on SIMD). A product outside f32 range can
;;; cancel as in f64, provided the updated f32 running sum stays finite. This
;;; is not an f64 running sum: contributions 3e38, 3e38, -6e38 overflow to
;;; +Inf at the second frame on both paths; the third cannot recover it.
;;; AVX2 tails are scalar (v256 has no masked loads). The mel scans of a band
;;; compare integer bits ((bits & 0x7fffffff) >= 0x57000000, so 2^47, infinities
;;; and NaN), and an sNaN never traps in them; integer masks use v256-set1-i32 and f32 bits are read via
;;; v256-cast-f32->i256 to avoid legacy SSE movss/movq transitions.
;;; Mel repair to f64 is summed in f64 and rounded once; for finite
;;; non-overflowing results its absolute error is bounded by K * 2^-24 times
;;; sum(|p * w|) plus K * 2^-150 underflow for K bins.
;;; Normalization is scalar f32/ in both paths (v256 has no vector divide);
;;; zero energy yields +0 by an integer-bit test, never a divide.

;; Startup probe. The host calls this once, then kernels use (cpu-has-avx2-fma).
(def v256_audio_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Returns 1 when the kernels take their AVX2+FMA3 paths, else 0.
(def v256_audio_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Alias for the dispatch query; same word, same answer.
(def v256_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 for intersecting half-open byte ranges, 0 for disjoint ranges,
;; or -1 for a nonempty null or wrapping range. Empty ranges never intersect.
(def v256_audio_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (and (!= an 0) (or (= a 0) (u< ae a)))
          (and (!= bn 0) (or (= b 0) (u< be b))))
      (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Checks one raw ABI operand before access. The caller has bounded need by 2^60.
(def- audio-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (return (if (and (!= p 0) (>= cap need) (u<= cap 0x3fffffffffffffff)
                 (u>= (+ p (shl cap 2)) p)) 1 0)))

;; Computes the used sample span once the frame and hop dimensions are validated.
(def- audio-samples ((frames i64) (n i64) (hop i64)) -> i64
  (return (if (= frames 0) 0 (+ (* (- frames 1) hop) n))))

;; Multiplies each frame by the window; full 8-sample blocks are AVX2, tails scalar.
(def- audio-window-wide ((out (ptr f32 mut)) (x (ptr f32)) (win (ptr f32)) (frames i64) (n i64) (hop i64)) -> i64
  (attrs avx2-fma)
  (let ((f i64 0) (xo i64 0) (yo i64 0) (full i64 (bit-and n -8)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i full)
          (v256-storeu-f32 out (+ yo i)
            (v256-mul-f32 (v256-loadu-f32 x (+ xo i)) (v256-loadu-f32 win i)))
          (set! i (+ i 8)))
        (while (< i n)
          (ptr-put-f32! out (+ yo i) (f32* (ptr-load-f32 x (+ xo i)) (ptr-load-f32 win i)))
          (set! i (+ i 1))))
      (set! xo (+ xo hop))
      (set! yo (+ yo n))
      (set! f (+ f 1)))
    (return 1)))

;; Writes frames consecutive n_fft-sample rows from an input with stride hop.
(def v256_apply_window_f32 ((out (ptr f32 mut)) (out_len i64) (x (ptr f32)) (x_len i64) (win (ptr f32)) (win_len i64)
                           (frames i64) (n_fft i64) (hop i64)) -> i64
  (if (or (u> frames 1073741824) (u> n_fft 1073741824) (< n_fft 1) (< hop 1) (> hop n_fft)) (return -1))
  (let ((nx i64 (call-leaf audio-samples frames n_fft hop)) (ny i64 (* frames n_fft)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr x) (shl nx 2)) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr win) (shl n_fft 2)) 0))
      (return -1)))
  (if (= frames 0) (return 0))
  (if (and (>= n_fft 8) (cpu-has-avx2-fma)) (return (call-leaf audio-window-wide out x win frames n_fft hop)))
  (let ((f i64 0) (xo i64 0) (yo i64 0))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i n_fft)
          (ptr-put-f32! out (+ yo i) (f32* (ptr-load-f32 x (+ xo i)) (ptr-load-f32 win i)))
          (set! i (+ i 1))))
      (set! xo (+ xo hop))
      (set! yo (+ yo n_fft))
      (set! f (+ f 1)))
    (return 0)))

;; Forms the split-complex squared magnitude in 8-lane blocks with scalar tail.
(def- audio-power-wide ((out (ptr f32 mut)) (re (ptr f32)) (im (ptr f32)) (n i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 8) n)
      (let ((r f32x8 (v256-loadu-f32 re i)) (j f32x8 (v256-loadu-f32 im i)))
        (v256-storeu-f32 out i (v256-add-f32 (v256-mul-f32 r r) (v256-mul-f32 j j))))
      (set! i (+ i 8)))
    (while (< i n)
      (let ((r f32 (ptr-load-f32 re i)) (j f32 (ptr-load-f32 im i)))
        (ptr-put-f32! out i (f32+ (f32* r r) (f32* j j))))
      (set! i (+ i 1)))
    (return 1)))

;; Writes n powers from two planes of n bins (for a real FFT typically n_fft/2 + 1).
(def v256_power_spectrum_f32 ((out (ptr f32 mut)) (out_len i64) (re (ptr f32)) (re_len i64) (im (ptr f32)) (im_len i64)
                              (n i64)) -> i64
  (if (u> n 1073741824) (return -1))
  (let ((nb i64 (shl n 2)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len n) 0)
          (= (call-leaf audio-span-ok (ptr-addr re) re_len n) 0)
          (= (call-leaf audio-span-ok (ptr-addr im) im_len n) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) nb (ptr-addr re) nb) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) nb (ptr-addr im) nb) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (if (and (>= n 8) (cpu-has-avx2-fma)) (return (call-leaf audio-power-wide out re im n)))
  (let ((i i64 0))
    (while (< i n)
      (let ((r f32 (ptr-load-f32 re i)) (j f32 (ptr-load-f32 im i)))
        (ptr-put-f32! out i (f32+ (f32* r r) (f32* j j))))
      (set! i (+ i 1)))
    (return 0)))

;; Accumulates a band in bin order, narrowing only after cancellation in f64.
(def- audio-mel-dot64 ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> f32
  (let ((acc f64 0.0))
    (while (< i end)
      (set! acc (f64+ acc (f64* (f32->f64 (ptr-load-f32 p (+ po i))) (f32->f64 (ptr-load-f32 w (+ wo i))))))
      (set! i (+ i 1)))
    (return (f64->f32 acc))))

;; Uses the sign of (2^47_bits - 1) - (bits & 0x7fffffff) as an integer >= test.
;; Below 2^47 per operand, up to 2^30 products below 2^94 cannot overflow f32.
;; Integer broadcasts only; no input, including an sNaN, is in FP arithmetic here.
(def- audio-mel-needs-f64 ((x (ptr f32)) (i i64) (end i64)) -> i64
  (attrs avx2-fma)
  (local-buf pad 32)
  (let ((mag i32x8 (v256-set1-i32 0x7fffffff)) (limit i32x8 (v256-set1-i32 0x56ffffff))
        (seen i32x8 (v256-setzero-i256)) (j i64 i))
    (while (<= (+ j 8) end)
      (let ((bits i32x8 (v256-cast-f32->i256 (v256-loadu-f32 x j))))
        (set! seen (v256-or-i256 seen (v256-sub-i32 limit (v256-and-i256 bits mag)))))
      (set! j (+ j 8)))
    ;; OR the four 64-bit words of the stored sign mask for one horizontal test.
    (let ((sign i32x8 (v256-and-i256 seen (v256-set1-i32 0x80000000)))
          (unsafe i64 0))
      (v256-storeu-i256 pad 0 sign)
      (let ((w0 i64 (load-u64 pad 0)) (w1 i64 (load-u64 pad 8))
            (w2 i64 (load-u64 pad 16)) (w3 i64 (load-u64 pad 24)))
        (if (!= (bit-or (bit-or w0 w1) (bit-or w2 w3)) 0) (set! unsafe 1)))
      ;; Scalar tail uses integer bits only, so an sNaN lane cannot trap here.
      (while (< j end)
        (if (> (bit-and (f32->bits (ptr-load-f32 x j)) 0x7fffffff) 0x56ffffff) (set! unsafe 1))
        (set! j (+ j 1)))
      (return unsafe))))

;; Wide-band f64 checks run per band inside audio-mel-wide, so an extreme value
;; in an unused gap never slows down or changes any other band.

;; Accumulates only a vector-sized active band whose products and sums fit f32.
(def- audio-mel-dot32-wide ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> f32
  (attrs avx2-fma)
  (let ((acc f32x8 (v256-setzero-f32)))
    (while (<= (+ i 8) end)
      (set! acc (v256-fmadd-f32 (v256-loadu-f32 p (+ po i)) (v256-loadu-f32 w (+ wo i)) acc))
      (set! i (+ i 8)))
    (let ((r f32 (v256-hsum-f32 acc)))
      (while (< i end)
        (set! r (f32+ r (f32* (ptr-load-f32 p (+ po i)) (ptr-load-f32 w (+ wo i)))))
        (set! i (+ i 1)))
      (return r))))

;; Projects a frame with narrow bands or full f64 accumulation in bin order.
(def- audio-mel-scalar-frame ((out (ptr f32 mut)) (p (ptr f32)) (w (ptr f32)) (lo (ptr u32)) (hi (ptr u32))
                              (bins i64) (bands i64) (po i64) (y i64)) -> i64
  (let ((m i64 0) (wo i64 0))
    (while (< m bands)
      (ptr-put-f32! out (+ y m)
        (call-leaf audio-mel-dot64 p w po wo (ptr-load-u32 lo m) (ptr-load-u32 hi m)))
      (set! wo (+ wo bins))
      (set! m (+ m 1)))
    (return 0)))

;; Checks each wide band right before its dot, so only that band falls back to f64.
(def- audio-mel-wide ((out (ptr f32 mut)) (p (ptr f32)) (w (ptr f32)) (lo (ptr u32)) (hi (ptr u32))
                       (frames i64) (bins i64) (bands i64)) -> i64
  (attrs avx2-fma)
  (let ((f i64 0)
        (po i64 0)
        (y i64 0))
    (while (< f frames)
      (let ((m i64 0)
            (wo i64 0))
        (while (< m bands)
          (let ((start i64 (ptr-load-u32 lo m))
                (end i64 (ptr-load-u32 hi m)))
            (ptr-put-f32! out
              (+ y m)
              (cond
                ((< (- end start) 24)
                 (call-leaf audio-mel-dot64 p w po wo start end))
                ((or (= (call-leaf audio-mel-needs-f64 p (+ po start) (+ po end)) 1)
                     (= (call-leaf audio-mel-needs-f64 w (+ wo start) (+ wo end)) 1))
                 (call-leaf audio-mel-dot64 p w po wo start end))
                (t (call-leaf audio-mel-dot32-wide p w po wo start end)))))
          (set! wo (+ wo bins))
          (set! m (+ m 1))))
      (set! po (+ po bins))
      (set! y (+ y bands))
      (set! f (+ f 1)))
    (return 1)))

;; Projects frames x bins to frames x bands. The dense bands x bins weight matrix
;; uses half-open u32 bounds lo[m], hi[m]. Only active bins enter dot products;
;; the SIMD path inspects only bins inside wide bands, not inactive values.
(def v256_mel_filterbank_f32 ((out (ptr f32 mut)) (out_len i64) (p (ptr f32)) (p_len i64) (w (ptr f32)) (w_len i64)
                              (lo (ptr u32)) (lo_len i64) (hi (ptr u32)) (hi_len i64)
                              (frames i64) (bins i64) (bands i64)) -> i64
  (if (or (u> frames 1073741824) (u> bins 1073741824) (< bins 1) (u> bands 1073741824)) (return -1))
  (let ((np i64 (* frames bins)) (ny i64 (* frames bands)) (nw i64 (* bands bins)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr p) p_len np) 0)
          (= (call-leaf audio-span-ok (ptr-addr w) w_len nw) 0)
          (= (call-leaf audio-span-ok (ptr-addr lo) lo_len bands) 0)
          (= (call-leaf audio-span-ok (ptr-addr hi) hi_len bands) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr p) (shl np 2)) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr w) (shl nw 2)) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr lo) (shl bands 2)) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr hi) (shl bands 2)) 0))
      (return -1)))
  (let ((m i64 0) (has-wide i64 0))
    (while (< m bands)
      (let ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)))
        (if (or (> start end) (> end bins)) (return -1))
        (if (>= (- end start) 24) (set! has-wide 1)))
      (set! m (+ m 1)))
    (if (or (= frames 0) (= bands 0)) (return 0))
    (if (and (= has-wide 1) (cpu-has-avx2-fma))
      (return (call-leaf audio-mel-wide out p w lo hi frames bins bands))))
  (let ((f i64 0) (po i64 0) (y i64 0))
    (while (< f frames)
      (call-leaf audio-mel-scalar-frame out p w lo hi bins bands po y)
      (set! po (+ po bins))
      (set! y (+ y bands))
      (set! f (+ f 1)))
    (return 0)))

;; Zero energy yields +0, including when a nonzero window's square underflows.
(def- audio-normalize ((out (ptr f32 mut)) (energy (ptr f32)) (i i64) (end i64)) -> i64
  (while (< i end)
    (let ((e f32 (ptr-load-f32 energy i)))
      (ptr-put-f32! out i (if (= (bit-and (f32->bits e) 0x7fffffff) 0) 0.0 (f32/ (ptr-load-f32 out i) e))))
    (set! i (+ i 1)))
  (return 0))

;; Clears work buffers and accumulates windowed frames plus squared-window energy.
;; Full 8-sample blocks are AVX2 FMA; tails are scalar. Normalize stays scalar
;; because v256 has no vector divide, and the integer-bit zero test is exact.
(def- audio-ola-wide ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                       (frames i64) (n i64) (hop i64) (samples i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0) (zero f32x8 (v256-setzero-f32)))
    (while (<= (+ i 8) samples)
      (v256-storeu-f32 out i zero)
      (v256-storeu-f32 energy i zero)
      (set! i (+ i 8)))
    (while (< i samples)
      (ptr-put-f32! out i 0.0)
      (ptr-put-f32! energy i 0.0)
      (set! i (+ i 1))))
  (let ((f i64 0) (xo i64 0) (yo i64 0) (full i64 (bit-and n -8)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i full)
          (let ((v f32x8 (v256-loadu-f32 win i)) (j i64 (+ yo i)))
            (v256-storeu-f32 out j (v256-fmadd-f32 (v256-loadu-f32 x (+ xo i)) v (v256-loadu-f32 out j)))
            (v256-storeu-f32 energy j (v256-fmadd-f32 v v (v256-loadu-f32 energy j))))
          (set! i (+ i 8)))
        (while (< i n)
          (let ((v f64 (f32->f64 (ptr-load-f32 win i))) (j i64 (+ yo i)))
            (ptr-put-f32! out j (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo i))) v)
                                                   (f32->f64 (ptr-load-f32 out j)))))
            (ptr-put-f32! energy j (f64->f32 (f64+ (f64* v v) (f32->f64 (ptr-load-f32 energy j))))))
          (set! i (+ i 1))))
      (set! xo (+ xo n))
      (set! yo (+ yo hop))
      (set! f (+ f 1))))
  (call-leaf audio-normalize out energy 0 samples)
  (return 1))

;; Synthesizes (frames - 1) * hop + n_fft samples from consecutive inverse FFT
;; frames. out and caller scratch energy are overwritten, never read as inputs.
(def v256_overlap_add_f32 ((out (ptr f32 mut)) (out_len i64) (energy (ptr f32 mut)) (e_len i64)
                           (x (ptr f32)) (x_len i64) (win (ptr f32)) (win_len i64)
                           (frames i64) (n_fft i64) (hop i64)) -> i64
  (if (or (u> frames 1073741824) (u> n_fft 1073741824) (< n_fft 1) (< hop 1) (> hop n_fft)) (return -1))
  (let* ((ny i64 (call-leaf audio-samples frames n_fft hop)) (nx i64 (* frames n_fft)) (yb i64 (shl ny 2))
         (xb i64 (shl nx 2)) (wb i64 (shl n_fft 2)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr energy) e_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) yb (ptr-addr energy) yb) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) yb (ptr-addr x) xb) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr out) yb (ptr-addr win) wb) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr energy) yb (ptr-addr x) xb) 0)
          (!= (call-leaf v256_audio_check_overlap (ptr-addr energy) yb (ptr-addr win) wb) 0))
      (return -1))
    (if (= frames 0) (return 0))
    (if (and (>= n_fft 8) (cpu-has-avx2-fma)) (return (call-leaf audio-ola-wide out energy x win frames n_fft hop ny)))
    (let ((i i64 0))
      (while (< i ny)
        (ptr-put-f32! out i 0.0)
        (ptr-put-f32! energy i 0.0)
        (set! i (+ i 1))))
    (let ((f i64 0) (xo i64 0) (yo i64 0))
      (while (< f frames)
        (let ((i i64 0))
          (while (< i n_fft)
            ;; Like FMA, add before narrowing: a product can overflow f32 even
            ;; when the updated accumulator is representable after cancellation.
            (let ((v f64 (f32->f64 (ptr-load-f32 win i))) (j i64 (+ yo i)))
              (ptr-put-f32! out j (f64->f32 (f64+ (f64* (f32->f64 (ptr-load-f32 x (+ xo i))) v)
                                                   (f32->f64 (ptr-load-f32 out j)))))
              (ptr-put-f32! energy j (f64->f32 (f64+ (f64* v v) (f32->f64 (ptr-load-f32 energy j))))))
            (set! i (+ i 1))))
        (set! xo (+ xo n_fft))
        (set! yo (+ yo hop))
        (set! f (+ f 1))))
    (return (call-leaf audio-normalize out energy 0 ny))))
