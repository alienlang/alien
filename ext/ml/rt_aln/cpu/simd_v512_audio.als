;;; Freestanding x86-64 audio kernels. Build with --allow-fp-simd and --verify-ir.
;;; No allocation or libc calls. On Linux the compiler's CPU probe uses weak environ
;;; (if present) to honor ALIEN_NO_AVX512=1. The probe caches its first decision.
;;;
;;; Pointer capacities count elements (f32 samples or u32 band bounds). Non-null live
;;; spans are caller-owned; this module checks dimensions, capacities, address wrap,
;;; and write/read or write/write overlap before writing. Read-only spans may alias.
;;; Only the used portion of each span participates in overlap checks. Use round
;;; to nearest and gradual underflow (no DAZ/FTZ) for the arithmetic below.
;;; Windowing and overlap-add require 1 <= hop <= n_fft. Pass only complete frames
;;; (drop any partial last frame). Overlap-add clears its used output and scratch.
;;; Overlap-add adds each full product to the previous f32 sum before rounding
;;; (f64 intermediate on scalar, FMA on SIMD). A product outside f32 range can
;;; cancel as in f64, provided the updated f32 running sum stays finite. This
;;; is not an f64 running sum: contributions 3e38, 3e38, -6e38 overflow to
;;; +Inf at the second frame on both paths; the third cannot recover it.
;;; Return -1 for invalid arguments, 0 for empty work or scalar execution, and 1
;;; for AVX-512 execution. The two arithmetic orders are not generally bit-identical.

;; Returns 1 for intersecting half-open byte ranges, 0 for disjoint ranges,
;; or -1 for a nonempty null or wrapping range. Empty ranges never intersect.
(def v512_audio_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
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

;; Multiplies each frame by the window using two zero-masked tail operands.
(def- audio-window-wide ((out (ptr f32 mut)) (x (ptr f32)) (win (ptr f32)) (frames i64) (n i64) (hop i64)) -> i64
  (attrs avx512)
  (let ((f i64 0) (xo i64 0) (yo i64 0) (full i64 (bit-and n -16)) (k i64 (- (shl 1 (bit-and n 15)) 1)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i full)
          (v512-storeu-f32! out (+ yo i)
            (v512-mul-f32 (v512-loadu-f32 x (+ xo i)) (v512-loadu-f32 win i)))
          (set! i (+ i 16)))
        (if (!= k 0)
          (v512-mask-storeu-f32! k out (+ yo i)
            (v512-mul-f32 (v512-maskz-loadu-f32 k x (+ xo i)) (v512-maskz-loadu-f32 k win i)))))
      (set! xo (+ xo hop))
      (set! yo (+ yo n))
      (set! f (+ f 1)))
    (return 1)))

;; Writes frames consecutive n_fft-sample rows from an input with stride hop.
(def v512_apply_window_f32 ((out (ptr f32 mut)) (out_len i64) (x (ptr f32)) (x_len i64) (win (ptr f32)) (win_len i64)
                           (frames i64) (n_fft i64) (hop i64)) -> i64
  (if (or (u> frames 1073741824) (u> n_fft 1073741824) (< n_fft 1) (< hop 1) (> hop n_fft)) (return -1))
  (let ((nx i64 (call-leaf audio-samples frames n_fft hop)) (ny i64 (* frames n_fft)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr x) (shl nx 2)) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr win) (shl n_fft 2)) 0))
      (return -1)))
  (if (= frames 0) (return 0))
  (if (and (>= n_fft 16) (cpu-has-avx512)) (return (call-leaf audio-window-wide out x win frames n_fft hop)))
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

;; Forms the split-complex squared magnitude; inactive lanes contain (0, 0).
(def- audio-power-wide ((out (ptr f32 mut)) (re (ptr f32)) (im (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (let ((r f32x16 (v512-loadu-f32 re i)) (j f32x16 (v512-loadu-f32 im i)))
        (v512-storeu-f32! out i (v512-add-f32 (v512-mul-f32 r r) (v512-mul-f32 j j))))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1))
             (r f32x16 (v512-maskz-loadu-f32 k re i)) (j f32x16 (v512-maskz-loadu-f32 k im i)))
        (v512-mask-storeu-f32! k out i (v512-add-f32 (v512-mul-f32 r r) (v512-mul-f32 j j)))))
    (return 1)))

;; Writes n powers from two planes of n bins (for a real FFT typically n_fft/2 + 1).
(def v512_power_spectrum_f32 ((out (ptr f32 mut)) (out_len i64) (re (ptr f32)) (re_len i64) (im (ptr f32)) (im_len i64)
                              (n i64)) -> i64
  (if (u> n 1073741824) (return -1))
  (let ((nb i64 (shl n 2)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len n) 0)
          (= (call-leaf audio-span-ok (ptr-addr re) re_len n) 0)
          (= (call-leaf audio-span-ok (ptr-addr im) im_len n) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) nb (ptr-addr re) nb) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) nb (ptr-addr im) nb) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512)) (return (call-leaf audio-power-wide out re im n)))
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
(def- audio-mel-needs-f64 ((x (ptr f32)) (i i64) (end i64)) -> i64
  (attrs avx512)
  (let ((mag i32x16 (v512-set1-i32 0x7fffffff)) (limit i32x16 (v512-set1-i32 0x56ffffff))
        (seen i32x16 (v512-setzero-i512)))
    (while (<= (+ i 16) end)
      (let ((bits i32x16 (v512-cast-f32->i512 (v512-loadu-f32 x i))))
        (set! seen (v512-or-i512 seen (v512-sub-i32 limit (v512-and-i512 bits mag)))))
      (set! i (+ i 16)))
    (if (< i end)
      (let* ((k i64 (- (shl 1 (- end i)) 1))
             (bits i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x i))))
        (set! seen (v512-or-i512 seen (v512-sub-i32 limit (v512-and-i512 bits mag))))))
    ;; Encode the integer predicates as +1 (unsafe) or -1 for horizontal max.
    ;; No input, including an sNaN, is ever used in FP arithmetic by this scan.
    (let ((mark i32x16 (v512-xor-i512 (v512-and-i512 seen (v512-set1-i32 0x80000000)) (v512-set1-i32 0xbf800000))))
      (return (if (= (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32 mark))) 0x3f800000) 1 0)))))

;; Checks active weights of vector-sized bands once, independent of frame count.
(def- audio-mel-weights-need-f64 ((w (ptr f32)) (lo (ptr u32)) (hi (ptr u32)) (bins i64) (bands i64)) -> i64
  (attrs avx512)
  (let ((m i64 0) (wo i64 0))
    (while (< m bands)
      (let ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)))
        (if (and (>= (- end start) 16) (= (call-leaf audio-mel-needs-f64 w (+ wo start) (+ wo end)) 1))
          (return 1)))
      (set! wo (+ wo bins))
      (set! m (+ m 1)))
    (return 0)))

;; Accumulates only a vector-sized active band whose products and sums fit f32.
(def- audio-mel-dot32-wide ((p (ptr f32)) (w (ptr f32)) (po i64) (wo i64) (i i64) (end i64)) -> f32
  (attrs avx512)
  (let ((acc f32x16 (v512-setzero-f32)))
    (while (<= (+ i 16) end)
      (set! acc (v512-fmadd-f32 (v512-loadu-f32 p (+ po i)) (v512-loadu-f32 w (+ wo i)) acc))
      (set! i (+ i 16)))
    (if (< i end)
      (let ((k i64 (- (shl 1 (- end i)) 1)))
        (set! acc (v512-fmadd-f32 (v512-maskz-loadu-f32 k p (+ po i))
                                 (v512-maskz-loadu-f32 k w (+ wo i)) acc))))
    (return (v512-reduce-add-f32 acc))))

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

;; Shares the weight scan across frames and the power scan across bands.
(def- audio-mel-wide ((out (ptr f32 mut)) (p (ptr f32)) (w (ptr f32)) (lo (ptr u32)) (hi (ptr u32))
                       (frames i64) (bins i64) (bands i64)) -> i64
  (attrs avx512)
  (let ((f i64 0) (po i64 0) (y i64 0) (weights64 i64 (call-leaf audio-mel-weights-need-f64 w lo hi bins bands)))
    (while (< f frames)
      (if (or (= weights64 1) (= (call-leaf audio-mel-needs-f64 p po (+ po bins)) 1))
        (call-leaf audio-mel-scalar-frame out p w lo hi bins bands po y)
        (let ((m i64 0) (wo i64 0))
          (while (< m bands)
            (let ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)))
              (ptr-put-f32! out (+ y m)
                (if (< (- end start) 16)
                  (call-leaf audio-mel-dot64 p w po wo start end)
                  (call-leaf audio-mel-dot32-wide p w po wo start end))))
            (set! wo (+ wo bins))
            (set! m (+ m 1)))))
      (set! po (+ po bins))
      (set! y (+ y bands))
      (set! f (+ f 1)))
    (return 1)))

;; Projects frames x bins to frames x bands. The dense bands x bins weight matrix
;; uses half-open u32 bounds lo[m], hi[m]. Only active bins enter dot products;
;; the SIMD path may inspect all power bits without evaluating inactive values.
(def v512_mel_filterbank_f32 ((out (ptr f32 mut)) (out_len i64) (p (ptr f32)) (p_len i64) (w (ptr f32)) (w_len i64)
                              (lo (ptr u32)) (lo_len i64) (hi (ptr u32)) (hi_len i64)
                              (frames i64) (bins i64) (bands i64)) -> i64
  (if (or (u> frames 1073741824) (u> bins 1073741824) (< bins 1) (u> bands 1073741824)) (return -1))
  (let ((np i64 (* frames bins)) (ny i64 (* frames bands)) (nw i64 (* bands bins)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr p) p_len np) 0)
          (= (call-leaf audio-span-ok (ptr-addr w) w_len nw) 0)
          (= (call-leaf audio-span-ok (ptr-addr lo) lo_len bands) 0)
          (= (call-leaf audio-span-ok (ptr-addr hi) hi_len bands) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr p) (shl np 2)) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr w) (shl nw 2)) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr lo) (shl bands 2)) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) (shl ny 2) (ptr-addr hi) (shl bands 2)) 0))
      (return -1)))
  (let ((m i64 0) (has-wide i64 0))
    (while (< m bands)
      (let ((start i64 (ptr-load-u32 lo m)) (end i64 (ptr-load-u32 hi m)))
        (if (or (> start end) (> end bins)) (return -1))
        (if (>= (- end start) 16) (set! has-wide 1)))
      (set! m (+ m 1)))
    (if (or (= frames 0) (= bands 0)) (return 0))
    (if (and (= has-wide 1) (cpu-has-avx512)) (return (call-leaf audio-mel-wide out p w lo hi frames bins bands))))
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

;; Divides full blocks, substituting 0/1 in zero-energy lanes. The sign of
;; -abs-bits selects +/-nextafter(1); 1_bits - max_bits then yields 0 or -1.
(def- audio-normalize-wide ((out (ptr f32 mut)) (energy (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (one i32x16 (v512-set1-i32 0x3f800000)) (ones i32x16 (v512-set1-i32 0xffffffff))
        (sign-bit i32x16 (v512-set1-i32 0x80000000)) (next-one i32x16 (v512-set1-i32 0x3f800001)))
    (while (<= (+ i 16) n)
      (let* ((e i32x16 (v512-cast-f32->i512 (v512-loadu-f32 energy i)))
             (abs-bits i32x16 (v512-and-i512 e (v512-set1-i32 0x7fffffff)))
             (sign i32x16 (v512-and-i512 (v512-sub-i32 (v512-setzero-i512) abs-bits) sign-bit))
             (mark f32x16 (v512-cast-i512->f32 (v512-or-i512 sign next-one)))
             (max-bits i32x16 (v512-cast-f32->i512 (v512-max-f32 mark (v512-cast-i512->f32 one))))
             (zero-mask i32x16 (v512-sub-i32 one max-bits))
             (keep i32x16 (v512-xor-i512 zero-mask ones))
             (num i32x16 (v512-cast-f32->i512 (v512-loadu-f32 out i)))
             (num-safe i32x16 (v512-and-i512 num keep))
             (den-safe i32x16 (v512-or-i512 (v512-and-i512 e keep) (v512-and-i512 one zero-mask))))
        (v512-storeu-f32! out i (v512-div-f32 (v512-cast-i512->f32 num-safe) (v512-cast-i512->f32 den-safe))))
      (set! i (+ i 16)))
    (return (call-leaf audio-normalize out energy i n))))

;; Clears work buffers, accumulates windowed frames and squared-window energy,
;; then normalizes. Zero-masked lanes of every FP tail operand remain neutral.
(def- audio-ola-wide ((out (ptr f32 mut)) (energy (ptr f32 mut)) (x (ptr f32)) (win (ptr f32))
                       (frames i64) (n i64) (hop i64) (samples i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (zero f32x16 (v512-setzero-f32)))
    (while (<= (+ i 16) samples)
      (v512-storeu-f32! out i zero)
      (v512-storeu-f32! energy i zero)
      (set! i (+ i 16)))
    (if (< i samples)
      (let ((k i64 (- (shl 1 (- samples i)) 1)))
        (v512-mask-storeu-f32! k out i zero)
        (v512-mask-storeu-f32! k energy i zero))))
  (let ((f i64 0) (xo i64 0) (yo i64 0) (full i64 (bit-and n -16)) (k i64 (- (shl 1 (bit-and n 15)) 1)))
    (while (< f frames)
      (let ((i i64 0))
        (while (< i full)
          (let ((v f32x16 (v512-loadu-f32 win i)) (j i64 (+ yo i)))
            (v512-storeu-f32! out j (v512-fmadd-f32 (v512-loadu-f32 x (+ xo i)) v (v512-loadu-f32 out j)))
            (v512-storeu-f32! energy j (v512-fmadd-f32 v v (v512-loadu-f32 energy j))))
          (set! i (+ i 16)))
        (if (!= k 0)
          (let ((v f32x16 (v512-maskz-loadu-f32 k win i)) (j i64 (+ yo i)))
            (v512-mask-storeu-f32! k out j
              (v512-fmadd-f32 (v512-maskz-loadu-f32 k x (+ xo i)) v (v512-maskz-loadu-f32 k out j)))
            (v512-mask-storeu-f32! k energy j (v512-fmadd-f32 v v (v512-maskz-loadu-f32 k energy j))))))
      (set! xo (+ xo n))
      (set! yo (+ yo hop))
      (set! f (+ f 1))))
  (call-leaf audio-normalize-wide out energy samples)
  (return 1))

;; Synthesizes (frames - 1) * hop + n_fft samples from consecutive inverse FFT
;; frames. out and caller scratch energy are overwritten, never read as inputs.
(def v512_overlap_add_f32 ((out (ptr f32 mut)) (out_len i64) (energy (ptr f32 mut)) (e_len i64) (x (ptr f32)) (x_len i64)
                           (win (ptr f32)) (win_len i64) (frames i64) (n_fft i64) (hop i64)) -> i64
  (if (or (u> frames 1073741824) (u> n_fft 1073741824) (< n_fft 1) (< hop 1) (> hop n_fft)) (return -1))
  (let* ((ny i64 (call-leaf audio-samples frames n_fft hop)) (nx i64 (* frames n_fft)) (yb i64 (shl ny 2))
         (xb i64 (shl nx 2)) (wb i64 (shl n_fft 2)))
    (if (or (= (call-leaf audio-span-ok (ptr-addr out) out_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr energy) e_len ny) 0)
          (= (call-leaf audio-span-ok (ptr-addr x) x_len nx) 0)
          (= (call-leaf audio-span-ok (ptr-addr win) win_len n_fft) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) yb (ptr-addr energy) yb) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) yb (ptr-addr x) xb) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr out) yb (ptr-addr win) wb) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr energy) yb (ptr-addr x) xb) 0)
          (!= (call-leaf v512_audio_check_overlap (ptr-addr energy) yb (ptr-addr win) wb) 0))
      (return -1))
    (if (= frames 0) (return 0))
    (if (and (>= n_fft 16) (cpu-has-avx512)) (return (call-leaf audio-ola-wide out energy x win frames n_fft hop ny)))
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
