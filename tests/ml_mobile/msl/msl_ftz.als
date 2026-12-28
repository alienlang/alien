;; Binary32 arithmetic policy for the verbatim MSL software-FTZ instantiation.
;; Configuration bits use pack-cfg in rt_msl_ftz_emu.aln.

;; Detect a nonzero binary32 subnormal without touching the FPU.
(def- subnormal ((u i64)) -> i64
  (let ((mag i64 (bit-and u 0x7fffffff)))
    (return (if (and (> mag 0) (< mag 0x00800000)) 1 0))))

;; Detect infinities and NaNs before running the exactness checks.
(def- nonfinite ((u i64)) -> i64
  (return (if (= (bit-and u 0x7f800000) 0x7f800000) 1 0)))

;; Apply arithmetic DAZ, preserving the sign only for the signed mode.
(def- daz ((cfg i64) (u i64)) -> i64
  (return (if (and (= (bit-and cfg 9) 8) (= (call-leaf subnormal u) 1))
            (if (= (bit-and cfg 384) 128) (bit-and u 0x80000000) 0)
            u)))

;; Apply the simulated loss on a Metal float copy or assignment.
(def msl_ftz_transport ((cfg i64) (u i64)) -> i64
  (return (if (and (!= (bit-and cfg 4) 0) (= (call-leaf subnormal u) 1)) 0 u)))

;; Count one trace event when any operand of an operation is subnormal.
(def- note-inputs ((cfg i64) (a i64) (b i64) (c i64) (events (ptr u64 mut))) -> i64
  (return (+ (ptr-load-u64 events 0)
             (if (and (!= (bit-and cfg 2) 0)
                      (or (= (call-leaf subnormal a) 1)
                          (= (call-leaf subnormal b) 1)
                          (= (call-leaf subnormal c) 1)))
               1 0))))

;; Compare an exact magnitude hi + lo against the selected tininess threshold.
(def- flush ((cfg i64) (bits i64) (hi f64) (lo f64)) -> i64
  (let* ((rule i64 (bit-and cfg 48))
         (limit f64 (if (= rule 0)
                  (bits->f64 0x3810000000000000)
                  (bits->f64 0x380ffffff0000000))))
    (return (if (or (= rule 0) (= rule 16))
              (if (or (= (f64-lt hi limit) 1) (and (= (f64-eq hi limit) 1) (= (f64-lt lo 0.0) 1))) 1 0)
              (call-leaf subnormal bits)))))

;; Apply FTZ and count exact tiny nonzero results, before rounding.
(def- finish ((cfg i64) (bits i64) (hi f64) (lo f64) (events (ptr u64 mut))) -> i64
  (if (and (= (f64-eq hi 0.0) 1) (= (f64-eq lo 0.0) 1))
    (return bits))
  (let* ((negative i64 (if (= (f64-ne hi 0.0) 1) (f64-lt hi 0.0) (f64-lt lo 0.0)))
         (mag f64 (f64-abs hi))
         (err f64 (if (= negative 1) (f64-neg lo) lo))
         (tiny f64 (bits->f64 0x3810000000000000)))
    (if (and (!= (bit-and cfg 2) 0)
               (or (= (f64-lt mag tiny) 1) (and (= (f64-eq mag tiny) 1) (= (f64-lt err 0.0) 1))))
      (ptr-put-u64! events 0 (+ (ptr-load-u64 events 0) 1)))
    (return (if (and (= (bit-and cfg 1) 0) (= (call-leaf flush cfg bits mag err) 1))
              (if (and (= negative 1) (= (bit-and cfg 1536) 512)) 0x80000000 0)
              bits))))

;; Round in binary32, then classify the sum, difference or product in binary64.
(def msl_ftz_binop ((cfg i64) (a i64) (b i64) (op i64) (events (ptr u64 mut))) -> i64
  (ptr-put-u64! events 0 (call-leaf note-inputs cfg a b 0 events))
  (let* ((da i64 (call-leaf daz cfg a))
         (db i64 (call-leaf daz cfg b))
         (x f32 (bits->f32 da))
         (y f32 (bits->f32 db))
         (bits i64 (f32->bits (if (= op 0) (f32+ x y) (if (= op 1) (f32- x y) (f32* x y))))))
    (if (or (= (call-leaf nonfinite da) 1) (= (call-leaf nonfinite db) 1) (= (call-leaf nonfinite bits) 1))
      (return bits))
    (let* ((dx f64 (f32->f64 x))
           (dy f64 (f32->f64 y))
           (exact f64 (if (= op 0) (f64+ dx dy) (if (= op 1) (f64- dx dy) (f64* dx dy)))))
      (return (call-leaf finish cfg bits exact 0.0 events)))))

;; Feed the host fmaf operands after DAZ.
(def msl_ftz_fma_input ((cfg i64) (u i64)) -> f32
  (return (bits->f32 (call-leaf daz cfg u))))

;; Keep the host's correctly rounded fmaf result, using TwoSum to recover
;; the exact residual for tininess at either rounding boundary.
(def msl_ftz_fma_result ((cfg i64) (a i64) (b i64) (c i64) (bits i64) (events (ptr u64 mut))) -> i64
  (ptr-put-u64! events 0 (call-leaf note-inputs cfg a b c events))
  (let* ((da i64 (call-leaf daz cfg a))
         (db i64 (call-leaf daz cfg b))
         (dc i64 (call-leaf daz cfg c)))
    (if (or (!= (bit-and cfg 1) 0) (= (call-leaf nonfinite da) 1) (= (call-leaf nonfinite db) 1)
              (= (call-leaf nonfinite dc) 1) (= (call-leaf nonfinite bits) 1))
      (return bits))
    (let* ((p f64 (f64* (f32->f64 (bits->f32 da)) (f32->f64 (bits->f32 db))))
           (z f64 (f32->f64 (bits->f32 dc)))
           (sum f64 (f64+ p z))
           (v f64 (f64- sum p))
           (err f64 (f64+ (f64- p (f64- sum v)) (f64- z v))))
      (return (call-leaf finish cfg bits sum err events)))))

;; Record comparison inputs and apply signed compare-DAZ independently of arithmetic DAZ.
(def- msl_ftz_cmp_input ((cfg i64) (a i64) (b i64) (events (ptr u64 mut))) -> i64
  (ptr-put-u64! events 0 (call-leaf note-inputs cfg a b 0 events))
  (return (if (= (bit-and cfg 65) 64) 1 0)))

;; Convert a single comparison operand after compare-DAZ.
(def- msl_ftz_cmp_bits ((compare_daz i64) (u i64)) -> f32
  (return (bits->f32 (if (and (!= compare_daz 0) (= (call-leaf subnormal u) 1)) (bit-and u 0x80000000) u))))

;; Ordered IEEE comparisons after the configured comparison-only DAZ.
(def msl_ftz_compare ((cfg i64) (a i64) (b i64) (op i64) (events (ptr u64 mut))) -> i64
  (let* ((daz i64 (call-leaf msl_ftz_cmp_input cfg a b events))
         (x f32 (call-leaf msl_ftz_cmp_bits daz a))
         (y f32 (call-leaf msl_ftz_cmp_bits daz b)))
    (return
      (cond
        ((= op 3) (f32-lt x y))
        ((= op 4) (f32-lt y x))
        ((= op 5) (f32-le x y))
        ((= op 6) (f32-le y x))
        ((= op 7) (f32-eq x y))
        (t (f32-ne x y))))))

;; The three operations that the lowered shader calls on binary32 values. The policy is the lane record.
(def msl_transport ((policy (ptr u64)) (x f32)) -> f32
  (return (bits->f32 (call-leaf msl_ftz_transport (ptr-load-u64 policy 1) (f32->bits x)))))
(def msl_binary ((policy (ptr u64 mut)) (x f32) (y f32) (op i64)) -> f32
  (return (bits->f32 (call-leaf msl_ftz_binop (ptr-load-u64 policy 1) (f32->bits x) (f32->bits y) op policy))))
(def msl_compare ((policy (ptr u64 mut)) (x f32) (y f32) (op i64)) -> i64
  (return (call-leaf msl_ftz_compare (ptr-load-u64 policy 1) (f32->bits x) (f32->bits y) op policy)))

;; Apply transport at each typed accumulator or matrix-element copy.
(def- copied ((cfg i64) (x f32)) -> f32
  (return (bits->f32 (call-leaf msl_ftz_transport cfg (f32->bits x)))))

;; Use host binary32 in the strict and hardware MXCSR suites.
(def- arithmetic ((cfg i64) (x f32) (y f32) (op i64) (events (ptr u64 mut))) -> f32
  (return (if (= cfg 513)
            (if (= op 0) (f32+ x y) (f32* x y))
            (bits->f32 (call-leaf msl_ftz_binop cfg (f32->bits x) (f32->bits y) op events)))))

;; Reduce a single 32-lane SIMD group with the same balanced binary32 tree.
(def msl_tg_sum ((src (ptr f32)) (work (ptr f32 mut)) (cfg i64) (events (ptr u64 mut))) -> f32
  (let ((i i64 0))
    (while (< i 32)
      (ptr-put-f32! work i (call-leaf copied cfg (ptr-load-f32 src i)))
      (set! i (+ i 1)))
    (let ((step i64 16))
      (while (> step 0)
        (set! i 0)
        (while (< i step)
          (let* ((x f32 (ptr-load-f32 work i))
                 (y f32 (ptr-load-f32 work (+ i step)))
                 (z f32 (call-leaf arithmetic cfg x y 0 events)))
            (ptr-put-f32! work i (call-leaf copied cfg z)))
          (set! i (+ i 1)))
        (set! step (shr step 1))))
    (return (ptr-load-f32 work 0))))

;; Broadcast a value to an 8x8 SIMD-group tile.
(def msl_tg_fill ((dst (ptr f32 mut)) (value f32) (cfg i64)) -> i64
  (let ((i i64 0) (v f32 (call-leaf copied cfg value)))
    (while (< i 64)
      (ptr-put-f32! dst i v)
      (set! i (+ i 1))))
  (return 0))

;; Copy an 8x8 tile between dense or strided buffers.
(def msl_tg_copy ((dst (ptr f32 mut)) (ds i64) (src (ptr f32)) (ss i64) (cfg i64)) -> i64
  (let ((i i64 0))
    (while (< i 64)
      (let* ((r i64 (shr i 3))
             (c i64 (bit-and i 7)))
        (ptr-put-f32! dst (+ (* r ds) c) (call-leaf copied cfg (ptr-load-f32 src (+ (* r ss) c)))))
      (set! i (+ i 1))))
  (return 0))

;; Accumulate an 8x8 tile without contraction. Stage results for aliased inputs.
(def msl_tg_mma ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (c (ptr f32))
                (work (ptr f32 mut)) (cfg i64) (events (ptr u64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 64)
      (let* ((row i64 (bit-and i 56))
             (col i64 (bit-and i 7))
             (acc f32 (call-leaf copied cfg (ptr-load-f32 c i)))
             (k i64 0))
        (while (< k 8)
          (let* ((x f32 (call-leaf copied cfg (ptr-load-f32 a (+ row k))))
                 (y f32 (call-leaf copied cfg (ptr-load-f32 b (+ (* k 8) col))))
                 (p f32 (call-leaf arithmetic cfg x y 2 events)))
            (set! acc (call-leaf copied cfg (call-leaf arithmetic cfg acc p 0 events))))
          (set! k (+ k 1)))
        (ptr-put-f32! work i acc))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 64)
      (ptr-put-f32! dst i (ptr-load-f32 work i))
      (set! i (+ i 1))))
  (return 0))
