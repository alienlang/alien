;;; Freestanding binary32 math for AMPK and its Metal parity probes.

;; Binary32 natural log (hex-bit coefficients matching lib/ml_mobile/ref_speech.aln).
(def ampk_math_e10_log_f32 ((x f32)) -> f32
  (let ((ux i64 (f32->bits x)))
    (if (= (bit-and ux 0x7FFFFFFF) 0) (return (bits->f32 0xFF800000)))
    (if (or (!= (bit-and ux 0x80000000) 0) (> ux 0x7F800000)) (return (bits->f32 0x7FC00000)))
    (if (= ux 0x7F800000) (return x))
    (let ((e i64 (- (bit-and (shr ux 23) 0xFF) 127))
          (m i64 (bit-and ux 0x7FFFFF))
          (fexp i64 127))
      (if (= e -127)
        (let ((s i64 (- (clz m) 40)))
          (set! m (shl m s))
          (set! e (- -126 s)))
        (set! m (bit-or m 0x800000)))
      (if (>= m 0xB504F3) (progn (set! e (+ e 1)) (set! fexp 126)))
      (let* ((f f32 (bits->f32 (bit-or (shl fexp 23) (bit-and m 0x7FFFFF))))
             (one f32 (bits->f32 0x3F800000))
             (tv f32 (f32/ (f32- f one) (f32+ f one)))
             (t2 f32 (f32* tv tv))
             (ef f32 (i64->f32 e))
             (p1 f32 (f32+ (bits->f32 0x3E124925) (f32* t2 (bits->f32 0x3DE38E39))))
             (p2 f32 (f32+ (bits->f32 0x3E4CCCCD) (f32* t2 p1)))
             (p3 f32 (f32+ (bits->f32 0x3EAAAAAB) (f32* t2 p2)))
             (poly f32 (f32+ one (f32* t2 p3))))
        (return (f32+ (f32+ (f32* ef (bits->f32 0x3F317200))
                            (f32* (f32* (bits->f32 0x40000000) tv) poly))
                      (f32* ef (bits->f32 0x35BFBE8E))))))))

;; Binary32 base-10 log.
(def ampk_math_e10_log10_f32 ((x f32)) -> f32
  (let* ((r f32 (call-leaf ampk_math_e10_log_f32 x))
         (ur i64 (f32->bits r)))
    (if (!= (bit-and ur 0x7F800000) 0x7F800000)
      (return (f32* r (bits->f32 0x3EDE5BD9))))
    (return r)))

;; Exact 0-ULP IEEE-754 binary32 RNE sqrt (preserves -0.0f, canonical qNaN for negative/NaN).
(def ampk_math_e10_sqrt_f32 ((f f32)) -> f32
  (let ((x i64 (f32->bits f)))
    (if (or (= (bit-and x 0x7FFFFFFF) 0) (= x 0x7F800000)) (return f))
    (if (or (!= (bit-and x 0x80000000) 0) (> x 0x7F800000)) (return (bits->f32 0x7FC00000)))
    (return (f32-sqrt f))))

;; The exp cutoffs keep k within 64 steps of the normal exponent range.
(def- m_scale_pow2_f32 ((p f32) (k i64)) -> f32
  (let ((adjust i64 (if (< k -126) 64 -64)))
    (return (f32* (f32* p (bits->f32 (shl (- 127 adjust) 23)))
                  (bits->f32 (shl (+ (+ k adjust) 127) 23))))))

;; Binary32 Cody-Waite + degree-6 Horner exp (zero FMA, exact hex-bit coefficients).
(def ampk_math_e10_exp_f32 ((x f32)) -> f32
  (let ((ux i64 (f32->bits x)))
    (if (> (bit-and ux 0x7FFFFFFF) 0x7F800000) (return (bits->f32 0x7FC00000)))
    (if (= (f32-eq x (bits->f32 0)) 1) (return (bits->f32 0x3F800000)))
    (if (= (f32-le x (bits->f32 0xC2CFF1B4)) 1) (return (bits->f32 0)))
    (if (= (f32-ge x (bits->f32 0x42B17218)) 1) (return (bits->f32 0x7F800000)))
    (let* ((magic f32 (bits->f32 0x4B400000))
           ;; The biased sum has unit spacing, so its bit displacement is the rounded exponent.
           (biased f32 (f32+ (f32* x (bits->f32 0x3FB8AA3B)) magic))
           (kf f32 (f32- biased magic))
           (r f32 (f32- (f32- x (f32* kf (bits->f32 0x3F317200))) (f32* kf (bits->f32 0x35BFBE8E))))
           (p f32 (bits->f32 0x3AB60B61)) (k i64 (- (f32->bits biased) 0x4B400000)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3C088889)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3D2AAAAB)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3E2AAAAB)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3F000000)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3F800000)))
      (set! p (f32+ (f32* p r) (bits->f32 0x3F800000)))
      (if (u< (+ k 126) 254) (return (f32* p (bits->f32 (shl (+ k 127) 23)))))
      (return (call-leaf m_scale_pow2_f32 p k)))))

;; Shifted exponential expdiff(a, b) = (a == b) ? 1.0f : ((!finite(a-b) || a-b <= -103.972076f) ? 0.0f : exp(a-b)).
(def ampk_math_e10_expdiff_f32 ((a f32) (b f32)) -> f32
  (if (= (f32-eq a b) 1) (return (bits->f32 0x3F800000)))
  (let* ((d f32 (f32- a b))
         (ud i64 (f32->bits d)))
    (if (or (= (bit-and ud 0x7F800000) 0x7F800000) (= (f32-le d (bits->f32 0xC2CFF1B4)) 1))
      (return (bits->f32 0)))
    (return (call-leaf ampk_math_e10_exp_f32 d))))

;; Binary32 sigmoid.
(def- ampk_math_e10_sigmoid_f32 ((x f32)) -> f32
  (let ((ux i64 (f32->bits x)))
    (if (> (bit-and ux 0x7FFFFFFF) 0x7F800000) (return (bits->f32 0x7FC00000)))
    (let* ((e f32 (call-leaf ampk_math_e10_exp_f32 (bits->f32 (bit-or ux 0x80000000))))
           (one f32 (bits->f32 0x3F800000))
           (num f32 (if (= (f32-ge x (bits->f32 0)) 1) one e)))
      (return (f32/ num (f32+ one e))))))

;; Binary32 SiLU.
(def ampk_math_e10_silu_f32 ((x f32)) -> f32
  (return (f32* x (call-leaf ampk_math_e10_sigmoid_f32 x))))

;; Binary32 tanh.
(def- ampk_math_e10_tanh_f32 ((x f32)) -> f32
  (let* ((ux i64 (f32->bits x))
         (au i64 (bit-and ux 0x7FFFFFFF)))
    (if (> au 0x7F800000) (return (bits->f32 0x7FC00000)))
    (let ((ax f32 (bits->f32 au))
          (neg-p i64 (bit-and ux 0x80000000)))
      (if (= (f32-ge ax (bits->f32 0x41102CB4)) 1)
        (return (bits->f32 (if (!= neg-p 0) 0xBF800000 0x3F800000))))
      (if (= (f32-eq ax (bits->f32 0)) 1) (return x))
      (let* ((one f32 (bits->f32 0x3F800000))
             (e2 f32 (call-leaf ampk_math_e10_exp_f32 (f32* (bits->f32 0xC0000000) ax)))
             (r f32 (f32/ (f32- one e2) (f32+ one e2))))
        (return (if (!= neg-p 0) (f32-neg r) r))))))

;; Binary32 Abramowitz-Stegun erf.
(def- ampk_math_e10_erf_f32 ((x f32)) -> f32
  (let* ((ux i64 (f32->bits x))
         (au i64 (bit-and ux 0x7FFFFFFF)))
    (if (> au 0x7F800000) (return (bits->f32 0x7FC00000)))
    (let ((ax f32 (bits->f32 au))
          (neg-p i64 (bit-and ux 0x80000000)))
      (if (= (f32-ge ax (bits->f32 0x40800000)) 1)
        (return (bits->f32 (if (!= neg-p 0) 0xBF800000 0x3F800000))))
      (let* ((one f32 (bits->f32 0x3F800000))
             (tv f32 (f32/ one (f32+ one (f32* (bits->f32 0x3EA7BA05) ax))))
             (p f32 (f32+ (f32* (bits->f32 0x3F87DC22) tv) (bits->f32 0xBFBA00E3))))
        (set! p (f32+ (f32* p tv) (bits->f32 0x3FB5F0E3)))
        (set! p (f32+ (f32* p tv) (bits->f32 0xBE91A98E)))
        (set! p (f32+ (f32* p tv) (bits->f32 0x3E827906)))
        (let* ((ex f32 (call-leaf ampk_math_e10_exp_f32 (f32-neg (f32* ax ax))))
               (y f32 (f32- one (f32* (f32* p tv) ex))))
          (return (if (!= neg-p 0) (f32-neg y) y)))))))

;; Binary32 GELU (variant 0=erf, 1=tanh, 2=quick sigmoid).
(def ampk_math_e10_gelu_f32 ((x f32) (variant i64)) -> f32
  (let ((one f32 (bits->f32 0x3F800000))
        (half f32 (bits->f32 0x3F000000)))
    (if (= variant 1)
      (let* ((x3 f32 (f32* (f32* x x) x))
             (arg f32 (f32* (bits->f32 0x3F4C422A) (f32+ x (f32* (bits->f32 0x3D372713) x3))))
             (th f32 (call-leaf ampk_math_e10_tanh_f32 arg)))
        (return (f32* (f32* half x) (f32+ one th)))))
    (if (= variant 2)
      (return (f32* x (call-leaf ampk_math_e10_sigmoid_f32 (f32* (bits->f32 0x3FD9DB23) x)))))
    (let ((ef f32 (call-leaf ampk_math_e10_erf_f32 (f32* x (bits->f32 0x3F3504F3)))))
      (return (f32* (f32* half x) (f32+ one ef))))))

;; SiLU (has_up=0) / SwiGLU (has_up!=0) row with non-finite rejection (returns 0=OK or 5=NONFINITE).
(def ampk_math_e10_silu_swiglu_row_f32 ((gate (slice f32)) (up (slice f32))
                                        (dst (slice f32 mut)) (has_up i64)) -> i64
  (if (or (> (len dst) 268435456) (> (len gate) 268435456) (> (len up) 268435456)) (return 1))
  (let ((n i64 (len dst)) (j i64 0))
    (if (or (< (len gate) n) (and (!= has_up 0) (< (len up) n))) (return 1))
    (while (and (< j (len dst)) (< j (len gate)))
      (let ((g f32 (load-f32 gate j)))
        (if (= (bit-and (f32->bits g) 0x7F800000) 0x7F800000) (return 5))
        (if (and (!= has_up 0) (< j (len up)))
          (let ((u f32 (load-f32 up j)))
            (if (= (bit-and (f32->bits u) 0x7F800000) 0x7F800000) (return 5))
            (put-f32! dst j (f32* (call-leaf ampk_math_e10_silu_f32 g) u)))
          (put-f32! dst j (call-leaf ampk_math_e10_silu_f32 g))))
      (set! j (+ j 1)))
    (return 0)))

;; The target folds this layout size to the native word width.
(struct-layout MathWord (p c-ptr))
(def- math_ints ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- math_floats ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

;; Raise every result of a Tile to its floor and take log10, when the floor is positive. An unordered comparison
;; keeps the result, so a NaN stays a NaN instead of becoming the floor. The Tile header of ampk_ops_speech_s.als holds
;; the rows, outputs and floor, and its output pointers follow the inputs.
(def ampk_math_e10_log10_tile ((head (ptr u32 mut))) -> i64
  (let ((tile i64 (ptr-addr head)))
    (let ((rows i64 (ptr-load-u32 head 9)) (outs i64 (ptr-load-u32 head 10)) (floor f32 (bits->f32 (ptr-load-u32 head 12)))
          (at i64 (+ tile (+ 56 (* 34 (sizeof MathWord))))) (r i64 0))
      (if (= (f32-gt floor (bits->f32 0)) 0) (return 0))
      (while (< r rows)
        (let-mv ((slot (ptr u32 mut)) (_s i64)) (call-leaf math_ints (+ at (* r (sizeof MathWord))))
          (let ((addr i64 (if (= (sizeof MathWord) 8)
                            (bit-or (ptr-load-u32 slot 0) (shl (ptr-load-u32 slot 1) 32)) (ptr-load-u32 slot 0))) (i i64 0))
            (let-mv ((y (ptr f32 mut)) (_y i64)) (call-leaf math_floats addr)
              (while (< i outs)
                (let ((v f32 (load-f32 y i)))
                  (put-f32! y i (call-leaf ampk_math_e10_log10_f32 (if (= (f32-gt floor v) 1) floor v))))
                (set! i (+ i 1))))))
        (set! r (+ r 1)))
      (return 0))))
