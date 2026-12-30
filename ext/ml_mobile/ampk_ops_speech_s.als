;;; ext/ml_mobile/ampk_ops_speech_s.als -- AMPK speech and VAD op executor: PLAN decoding, view resolution, work
;;; splitting and the FP/SIMD row kernels for STFT_POWER, MEL_LOG, CONV1D, CROSS_KV, LSTM and the VAD row ops.
;;; Results are bit-exact on x86-64, AArch64 and WebAssembly (IEEE-754 binary32, no fused multiply-add).
;;;
;;; A leaf cannot call C or take the address of another leaf, so the bridge in ampk_run.c drives these:
;;;   ampk_speech_next  decodes an op, executes simple row ops, and selects how the bridge handles remaining items;
;;;   ampk_speech_task  runs items [pos, end) and returns the next item. It stops early to hand a Tile of row pointers
;;;                     to the shared GEMM or KV store kernel.
;;; Every status is an AMPK_ERR_* code: 1 bad argument, 4 unsupported, 5 non-finite, 8 missing role.
;;; Offsets into the arena and the weights count f32 elements and are checked against the slice that they index.

;; One decoded op. Must match ampk_speech_op in ampk_run.c. `mode` is 1 for serial items, 2 for the pool and 3 for
;; an encoder op that C runs, or 4 for a serial single-row convolution. The bridge treats 4 like 1.
;; `phase` is 1 while MEL_LOG still needs its second pass, and decoding an op clears it. kv is the byte offset of
;; ENCODER_KV in the arena, or -1 without one. kv_size is the length of that role in bytes.
(struct-layout Op
  (op u32) (flags u32) (mode u32) (phase u32) (items u32) (floor u32) (kv u64) (kv_size u64)
  (i0 u32) (i1 u32) (i2 u32) (i3 u32) (i4 u32) (i5 u32)
  (fft u32) (mel u32) (heads u32) (dim u32) (fmt u32) (operands u32))

;; First element and row step of an operand. Six follow each Op.
(struct-layout View (off u64) (step u64))

;; A request to the C kernels. Must match ampk_tile in ampk_run.c. C fills in the four base addresses. kind 1
;; is a GEMM of `rows` inputs against `outs` weight rows, and kind 2 stores `rows` KV rows in format `outs`.
(struct-layout Tile
  (arena u64) (weights u64) (scratch u64) (work u64)
  (kind u32) (rows u32) (outs u32) (dim u32) (floor u32) (pad u32))

;; The weight, bias, 32 input and 32 output pointers after each Tile, in that order.
(struct-layout SpeechPtrSlot (at c-ptr))

;; Exact binary32 first-quadrant cos(2*pi*k/400) for k = 0..99 (100 u32s).
(const-table QCOS400 (array u32 100)
  (0x3F800000 0x3F7FF7EA 0x3F7FDFA9 0x3F7FB73F 0x3F7F7EAE 0x3F7F35F9 0x3F7EDD26 0x3F7E743A 0x3F7DFB3B 0x3F7D7231
   0x3F7CD925 0x3F7C3020 0x3F7B772D 0x3F7AAE59 0x3F79D5AE 0x3F78ED3C 0x3F77F511 0x3F76ED3C 0x3F75D5CF 0x3F74AEDA
   0x3F737871 0x3F7232A6 0x3F70DD90 0x3F6F7943 0x3F6E05D5 0x3F6C835E 0x3F6AF1F8 0x3F6951BA 0x3F67A2BF 0x3F65E523
   0x3F641901 0x3F623E77 0x3F6055A2 0x3F5E5EA3 0x3F5C5997 0x3F5A46A0 0x3F5825E0 0x3F55F779 0x3F53BB8D 0x3F517243
   0x3F4F1BBD 0x3F4CB822 0x3F4A4799 0x3F47CA4A 0x3F45405B 0x3F42A9F7 0x3F400747 0x3F3D5877 0x3F3A9DB0 0x3F37D720
   0x3F3504F3 0x3F322757 0x3F2F3E7B 0x3F2C4A8C 0x3F294BBC 0x3F26423A 0x3F232E38 0x3F200FE7 0x3F1CE77A 0x3F19B524
   0x3F167918 0x3F13338B 0x3F0FE4B2 0x3F0C8CC2 0x3F092BF2 0x3F05C277 0x3F02508A 0x3EFDACC2 0x3EF6A86B 0x3EEF947F
   0x3EE87171 0x3EE13FB5 0x3ED9FFBE 0x3ED2B203 0x3ECB56F8 0x3EC3EF15 0x3EBC7AD2 0x3EB4FAA8 0x3EAD6F0F 0x3EA5D881
   0x3E9E377A 0x3E968C74 0x3E8ED7EC 0x3E871A5E 0x3E7EA890 0x3E6F0C4D 0x3E5F60F1 0x3E4FA779 0x3E3FE0E3 0x3E300E2F
   0x3E20305B 0x3E10486A 0x3E00575B 0x3DE0BC62 0x3DC0BBDC 0x3DA0AF2A 0x3D809851 0x3D40F2B2 0x3D00A891 0x3C80ACA2))

;; Degree-6 binary32 coefficients for the exponential polynomial.
(const-table SP_EXP_C (array u32 7)
  (0x3AB60B61 0x3C088889 0x3D2AAAAB 0x3E2AAAAB 0x3F000000 0x3F800000 0x3F800000))

;; Evaluate the AMPK exponential for non-positive inputs with binary32 rounding at every step.
(def- sp_exp ((x f32)) -> f32
  (if (= (f32-eq x (bits->f32 0)) 1) (return (bits->f32 0x3F800000)))
  (if (= (f32-le x (bits->f32 0xC2CFF1B4)) 1) (return (bits->f32 0)))
  (let* ((magic f32 (bits->f32 0x4B400000))
         (biased f32 (f32+ (f32* x (bits->f32 0x3FB8AA3B)) magic))
         (kf f32 (f32- biased magic))
         (r f32 (f32- (f32- x (f32* kf (bits->f32 0x3F317200))) (f32* kf (bits->f32 0x35BFBE8E))))
         (p f32 (bits->f32 (at SP_EXP_C 0))) (k i64 (- (f32->bits biased) 0x4B400000)) (ci i64 1))
    (while (u< ci 7)
      (set! p (f32+ (f32* p r) (bits->f32 (at SP_EXP_C ci))))
      (set! ci (+ ci 1)))
    (while (< k -126)
      (set! k (+ k 64)) (set! p (f32* p (bits->f32 (shl 63 23)))))
    (return (f32* p (bits->f32 (shl (+ 127 k) 23))))))

;; Apply sigmoid or tanh in place with AMPK binary32 rounding and signed-zero handling.
(def- sp_act_row ((dst (slice f32 mut)) (off i64) (cnt i64) (is_tanh i64)) -> i64
  (if (or (u> (len dst) 1073741824) (<= cnt 0) (< off 0) (> off (- (len dst) cnt))) (return 1))
  (let ((end i64 (+ off cnt)) (i i64 off) (one f32 (bits->f32 0x3F800000))
        (scale f32 (bits->f32 (if (= is_tanh 0) 0xBF800000 0xC0000000))))
    (while (< i end)
      (let* ((x f32 (load-f32 dst i)) (u i64 (f32->bits x)) (mag i64 (bit-and u 0x7fffffff))
             (neg i64 (shr u 31)))
        (if (and (!= is_tanh 0) (>= mag 0x41102CB4))
          (put-f32! dst i (bits->f32 (bit-or (bit-and u 0x80000000) 0x3f800000)))
          (if (or (= is_tanh 0) (!= mag 0))
            (let* ((e f32 (call-leaf sp_exp (f32* scale (bits->f32 mag))))
                   (num f32 (if (= is_tanh 0) (if (= neg 0) one e) (f32- one e)))
                   (q f32 (f32/ num (f32+ one e))))
              (put-f32! dst i (if (and (!= is_tanh 0) (!= neg 0)) (f32-neg q) q))))))
      (set! i (+ i 1))))
  (return 0))

;; Check that x[o..o+n) is finite.
(def ampk_speech_e10_check_finite ((x (slice f32)) (o i64) (n i64)) -> i64
  (if (or (< (len x) 0) (u> n (len x)) (u> o (- (len x) n))) (return 1))
  (let ((i i64 o) (end i64 (+ o n)))
    (while (< i end)
      (if (= (bit-and (f32->bits (load-f32 x i)) 0x7F800000) 0x7F800000) (return 5))
      (set! i (+ i 1)))
    (return 0)))

;; Check both spans before copying a row. Use mode 0 to check finiteness, mode 1 for checked RELU, or mode 2 to copy raw bits.
(def- sp_copy ((a (slice f32 mut)) (src i64) (dst i64) (n i64) (mode i64)) -> i64
  (if (or (< (len a) 0) (u> n (len a)) (u> src (- (len a) n)) (u> dst (- (len a) n))) (return 1))
  (let ((i i64 0) (z f32 (bits->f32 0))
        (vlow v128 (v128-splat-f32 0.0))
        (bad v128 (v128-splat-f32 (bits->f32 0))))
    (while (<= i (- n 4))
      (let ((v v128 (load-v128-f32 a (+ src i))))
        (if (!= mode 2) (set! bad (v128-f32x4-add bad (v128-f32x4-sub v v))))
        (put-v128-f32! a (+ dst i) (if (= mode 1) (v128-f32x4-max v vlow) v)))
      (set! i (+ i 4)))
    (let ((bs f32 (f32+ (f32+ (v128-f32x4-extract bad 0) (v128-f32x4-extract bad 1))
                        (f32+ (v128-f32x4-extract bad 2) (v128-f32x4-extract bad 3)))))
      (if (= (f32-eq bs z) 0) (return 5)))
    (while (< i n)
      (let ((v f32 (load-f32 a (+ src i))))
        (if (and (!= mode 2) (= (bit-and (f32->bits v) 0x7F800000) 0x7F800000)) (return 5))
        (put-f32! a (+ dst i) (if (and (= mode 1) (= (f32-gt v z) 0)) z v)))
      (set! i (+ i 1)))
    (return 0)))

;; Ops 12 and 13: RELU (is_sig == 0) or SIGMOID of a[src..src+n) into a[dst..dst+n), rejecting non-finite input.
(def ampk_speech_e10_unary ((a (slice f32 mut)) (src i64) (dst i64) (n i64) (is_sig i64)) -> i64
  (let ((rc i64 (call-leaf sp_copy a src dst n (if (= is_sig 0) 1 0))))
    (if (or (!= rc 0) (= is_sig 0) (= n 0)) (return rc))
    (return (call-leaf sp_act_row a dst n 0))))

;; Op 16: REFLECT_PAD of a[src..src+n) into a[dst..dst+pad_l+n+pad_r). zero_r pads the right with zeros instead.
(def ampk_speech_e10_reflect_pad ((a (slice f32 mut)) (src i64) (n i64) (dst i64) (pad_l i64) (pad_r i64)
                                  (zero_r i64)) -> i64
  (if (or (< pad_l 0) (< pad_r 0) (< dst 0) (< n 0) (> n (len a)) (> pad_l (len a)) (> pad_r (len a))
          (> dst (- (len a) (+ (+ pad_l n) pad_r)))
          (and (> pad_l 0) (<= n pad_l)) (and (= zero_r 0) (> pad_r 0) (<= n pad_r)))
    (return 1))
  (let ((rc i64 (call-leaf sp_copy a src (+ dst pad_l) n 0)) (i i64 0))
    (if (!= rc 0) (return rc))
    (while (< i (+ pad_l pad_r))
      (let ((left i64 (if (< i pad_l) 1 0)))
        (put-f32! a (+ dst (+ i (if (= left 1) 0 n)))
          (if (and (= left 0) (!= zero_r 0)) 0.0
            (load-f32 a (+ src (+ (- pad_l i) (if (= left 1) 0 (- n 2))))))))
      (set! i (+ i 1)))
    (return 0)))

;; Op 26: MAGNITUDE. a[dst+j] = sqrt(re^2 + im^2) for the n interleaved (re, im) pairs at src.
(def ampk_speech_e10_magnitude ((a (slice f32 mut)) (src i64) (dst i64) (n i64)) -> i64
  (if (or (< (len a) 0) (u> n (shr (len a) 1)) (u> src (- (len a) (* 2 n))) (u> dst (- (len a) n)))
    (return 1))
  (let ((j i64 0))
    (while (< j n)
      (let* ((re f32 (load-f32 a (+ src (* 2 j)))) (im f32 (load-f32 a (+ src (+ (* 2 j) 1))))
             (sq f32 (f32+ (f32* re re) (f32* im im))))
        (if (= (bit-and (f32->bits sq) 0x7F800000) 0x7F800000) (return 5))
        (put-f32! a (+ dst j) (f32-sqrt sq)))
      (set! j (+ j 1)))
    (return 0)))

;; Fill built-in 400-pt FFT twiddle table tw[0..400)=re, tw[400..800)=im from QCOS400.
(def ampk_speech_e10_fill_twiddles400 ((tw (slice f32 mut))) -> i64
  (if (or (< (len tw) 800) (u> (len tw) 268435456)) (return 1))
  (put-f32! tw 0 (bits->f32 0x3F800000)) (put-f32! tw 100 (bits->f32 0))
  (put-f32! tw 200 (bits->f32 0xBF800000)) (put-f32! tw 300 (bits->f32 0))
  (let ((k i64 1))
    (while (< k 100)
      (let* ((c f32 (bits->f32 (at QCOS400 k))) (nc f32 (f32-neg c))
             (a1 i64 (- 200 k)) (a2 i64 (+ 200 k)) (a3 i64 (- 400 k)))
        (if (and (>= a1 0) (< a1 (len tw)) (>= a2 0) (< a2 (len tw)) (>= a3 0) (< a3 (len tw)))
          (progn (put-f32! tw k c) (put-f32! tw a1 nc) (put-f32! tw a2 nc) (put-f32! tw a3 c))))
      (set! k (+ k 1))))
  (let ((k i64 0))
    (while (< k 400)
      (let ((src i64 (bit-and (if (< k 300) (+ k 100) (- k 300)) 511)) (dst i64 (bit-and (+ 400 k) 1023)))
        (if (and (< src (len tw)) (< dst (len tw))) (put-f32! tw dst (load-f32 tw src))))
      (set! k (+ k 1))))
  (return 0))

;; The larger of two binary32 values for the C bridge, whose speech worker is its only production
;; caller, with the contract of the retired header helper. Only a strictly larger second operand
;; wins, so a NaN first operand comes back unchanged and a negative zero stays negative against
;; anything smaller. A zero first operand with nothing smaller or larger than it (the other zero,
;; or a NaN) comes back positive.
(def ampk_fmax ((a f32) (b f32)) -> f32
  (return
    (cond
      ((= (f32-gt b a) 1) b)
      ((and (= (f32-eq a (bits->f32 0)) 1) (= (f32-lt b a) 0)) (bits->f32 0))
      (t a))))

;; MEL_LOG maximum in the order of sequential ampk_fmax, including negative zero and unordered comparisons.
(def ampk_speech_e10_mel_max ((a (slice f32)) (o i64) (n i64) (cur f32)) -> f32
  (if (or (< (len a) 0) (u> n (len a)) (u> o (- (len a) n))) (return cur))
  (let ((i i64 o) (end i64 (+ o n)))
    (while (< i end)
      (let ((x f32 (load-f32 a i)))
        (if (= (f32->bits cur) 0x80000000)
          (let ((mag i64 (bit-and (f32->bits x) 0x7fffffff)))
            (if (or (= mag 0) (u> mag 0x7f800000)) (set! cur (bits->f32 0)))))
        (set! cur (f32-max x cur)))
      (set! i (+ i 1))))
  (return cur))

;; MEL_LOG second pass, including the finite-result check after clamping and normalization.
(def ampk_speech_e10_mel_scale ((a (slice f32 mut)) (o i64) (n i64) (floor_v f32)) -> i64
  (if (or (< (len a) 0) (u> n (len a)) (u> o (- (len a) n))) (return 1))
  (let ((i i64 o) (end i64 (+ o n)))
    (while (< i end)
      (let ((v f32 (f32* (f32+ (f32-max floor_v (load-f32 a i)) 4.0) 0.25)))
        (if (= (bit-and (f32->bits v) 0x7f800000) 0x7f800000) (return 5))
        (put-f32! a i v))
      (set! i (+ i 1))))
  (return 0))

;; Share the nonzero twiddle rotation on Wasm32 to reduce emitted code size.
(def- sp_fft_rotate ((tw (slice f32)) (w i64) (ar f32) (ai f32)) -> (values f32 f32)
  (let ((wr f32 (load-f32 tw (bit-and w 511))) (wi f32 (load-f32 tw (bit-and (+ w 400) 1023))))
    (return (values (f32- (f32* ar wr) (f32* ai wi)) (f32+ (f32* ar wi) (f32* ai wr))))))

;; Transform one bank of 400 complex samples into the other with radix five or four.
;; Each 16-bit stage shape contains the butterfly stride in the low byte and the group count in the high byte.
;; in_off alternates between 0 and 800. The real indices run through the first 400 floats of each bank;
;; adding 400 selects its imaginary component, so every access is within the 1600-float workspace.
;; The masks bound index arithmetic for codegen and leave all valid indices intact.
(def- sp_fft_stage ((tmp (ptr f32 mut)) (tw (slice f32)) (in_off i64) (shape i64)) -> i64
  (let* ((m i64 (bit-and shape 255)) (q i64 (bit-and (shr shape 8) 255))
         (r5 i64 (if (>= q 16) 1 0))
         (out_off i64 (- 800 in_off))
         (qm i64 (if (!= r5 0) 80 100)) (skip i64 (* (+ 3 r5) m))
         (c1 f32 (load-f32 tw 80)) (s1 f32 (load-f32 tw 480))
         (c2 f32 (load-f32 tw 160)) (s2 f32 (load-f32 tw 560))
         (r0 i64 in_off) (end i64 (+ in_off qm)) (out i64 out_off) (j i64 0))
    (while (< r0 end)
      (let* ((o0 i64 (bit-and out 2047)) (o1 i64 (bit-and (+ o0 m) 2047))
             (o2 i64 (bit-and (+ o1 m) 2047)) (o3 i64 (bit-and (+ o2 m) 2047)))
        (let* ((w1 i64 (bit-and (* q j) 511))
               (i0 i64 (bit-and r0 2047))
               (ar0 f32 (load-f32 tmp i0)) (ai0 f32 (load-f32 tmp (+ i0 400)))
               (i1 i64 (bit-and (+ r0 qm) 2047))
               (ar1 f32 (load-f32 tmp i1)) (ai1 f32 (load-f32 tmp (+ i1 400)))
               (i2 i64 (bit-and (+ r0 (* 2 qm)) 2047))
               (ar2 f32 (load-f32 tmp i2)) (ai2 f32 (load-f32 tmp (+ i2 400)))
               (i3 i64 (bit-and (+ r0 (* 3 qm)) 2047))
               (ar3 f32 (load-f32 tmp i3)) (ai3 f32 (load-f32 tmp (+ i3 400))))
          (if (!= j 0)
            (progn
              (if (= (sizeof SpeechPtrSlot) 4)
                (let-mv ((r f32) (im f32)) (call-leaf sp_fft_rotate tw w1 ar1 ai1)
                  (set! ar1 r)
                  (set! ai1 im))
                (let ((wr f32 (load-f32 tw w1)) (wi f32 (load-f32 tw (bit-and (+ w1 400) 1023))) (ar f32 ar1))
                  (set! ar1 (f32- (f32* ar wr) (f32* ai1 wi)))
                  (set! ai1 (f32+ (f32* ar wi) (f32* ai1 wr)))))
              (if (= (sizeof SpeechPtrSlot) 4)
                (let-mv ((r f32) (im f32)) (call-leaf sp_fft_rotate tw (* 2 w1) ar2 ai2)
                  (set! ar2 r)
                  (set! ai2 im))
                (let* ((w2 i64 (bit-and (* 2 w1) 511))
                       (wr f32 (load-f32 tw w2)) (wi f32 (load-f32 tw (bit-and (+ w2 400) 1023))) (ar f32 ar2))
                  (set! ar2 (f32- (f32* ar wr) (f32* ai2 wi)))
                  (set! ai2 (f32+ (f32* ar wi) (f32* ai2 wr)))))
              (if (= (sizeof SpeechPtrSlot) 4)
                (let-mv ((r f32) (im f32)) (call-leaf sp_fft_rotate tw (* 3 w1) ar3 ai3)
                  (set! ar3 r)
                  (set! ai3 im))
                (let* ((w3 i64 (bit-and (* 3 w1) 511))
                       (wr f32 (load-f32 tw w3)) (wi f32 (load-f32 tw (bit-and (+ w3 400) 1023))) (ar f32 ar3))
                  (set! ar3 (f32- (f32* ar wr) (f32* ai3 wi)))
                  (set! ai3 (f32+ (f32* ar wi) (f32* ai3 wr)))))))
          (if (!= r5 0)
            (let* ((i4 i64 (bit-and (+ r0 (* 4 qm)) 2047))
                   (ar4 f32 (load-f32 tmp i4)) (ai4 f32 (load-f32 tmp (+ i4 400))))
              (if (!= j 0)
                (if (= (sizeof SpeechPtrSlot) 4)
                  (let-mv ((r f32) (im f32)) (call-leaf sp_fft_rotate tw (* 4 w1) ar4 ai4)
                    (set! ar4 r)
                    (set! ai4 im))
                  (let* ((w4 i64 (bit-and (* 4 w1) 511))
                         (wr f32 (load-f32 tw w4)) (wi f32 (load-f32 tw (bit-and (+ w4 400) 1023))) (ar f32 ar4))
                    (set! ar4 (f32- (f32* ar wr) (f32* ai4 wi)))
                    (set! ai4 (f32+ (f32* ar wi) (f32* ai4 wr))))))
              (let* ((o4 i64 (bit-and (+ o3 m) 2047))
                     (t1r f32 (f32+ ar1 ar4)) (t1i f32 (f32+ ai1 ai4))
                     (t2r f32 (f32+ ar2 ar3)) (t2i f32 (f32+ ai2 ai3))
                     (d1r f32 (f32- ar1 ar4)) (d1i f32 (f32- ai1 ai4))
                     (d2r f32 (f32- ar2 ar3)) (d2i f32 (f32- ai2 ai3))
                     (m1r f32 (f32+ ar0 (f32+ (f32* c1 t1r) (f32* c2 t2r))))
                     (m1i f32 (f32+ ai0 (f32+ (f32* c1 t1i) (f32* c2 t2i))))
                     (m2r f32 (f32+ ar0 (f32+ (f32* c2 t1r) (f32* c1 t2r))))
                     (m2i f32 (f32+ ai0 (f32+ (f32* c2 t1i) (f32* c1 t2i))))
                     (n1r f32 (f32+ (f32* s1 d1r) (f32* s2 d2r))) (n1i f32 (f32+ (f32* s1 d1i) (f32* s2 d2i)))
                     (n2r f32 (f32- (f32* s2 d1r) (f32* s1 d2r)))
                     (n2i f32 (f32- (f32* s2 d1i) (f32* s1 d2i))))
                (put-f32! tmp o0 (f32+ ar0 (f32+ t1r t2r)))
                (put-f32! tmp (+ o0 400) (f32+ ai0 (f32+ t1i t2i)))
                (put-f32! tmp o1 (f32- m1r n1i))
                (put-f32! tmp (+ o1 400) (f32+ m1i n1r))
                (put-f32! tmp o4 (f32+ m1r n1i))
                (put-f32! tmp (+ o4 400) (f32- m1i n1r))
                (put-f32! tmp o2 (f32- m2r n2i))
                (put-f32! tmp (+ o2 400) (f32+ m2i n2r))
                (put-f32! tmp o3 (f32+ m2r n2i))
                (put-f32! tmp (+ o3 400) (f32- m2i n2r))))
            (let* ((t0r f32 (f32+ ar0 ar2)) (t0i f32 (f32+ ai0 ai2))
                   (t1r f32 (f32- ar0 ar2)) (t1i f32 (f32- ai0 ai2))
                   (t2r f32 (f32+ ar1 ar3)) (t2i f32 (f32+ ai1 ai3))
                   (t3r f32 (f32- ar1 ar3)) (t3i f32 (f32- ai1 ai3)))
              (put-f32! tmp o0 (f32+ t0r t2r))
              (put-f32! tmp (+ o0 400) (f32+ t0i t2i))
              (put-f32! tmp o2 (f32- t0r t2r))
              (put-f32! tmp (+ o2 400) (f32- t0i t2i))
              (put-f32! tmp o3 (f32- t1r t3i))
              (put-f32! tmp (+ o3 400) (f32+ t1i t3r))
              (put-f32! tmp o1 (f32+ t1r t3i))
              (put-f32! tmp (+ o1 400) (f32- t1i t3r))))))
      ;; Inputs advance consecutively. Outputs skip the other radix lanes at each group boundary.
      (set! r0 (+ r0 1))
      (set! out (+ out 1))
      (set! j (+ j 1))
      (if (= j m)
        (progn (set! j 0) (set! out (+ out skip)))))
    (return 0)))

;; Op 23 for one frame: Hann window w[ho..ho+400) times a[fo..fo+400), 400-point FFT, then the power spectrum of the first
;; n bins into a[oo..oo+n). tw holds the 400 real and 400 imaginary twiddles. The C ABI supplies the
;; workspace length in floats. The 1600 floats hold two banks with 400 real floats followed by 400 imaginary floats each.
(def ampk_speech_e10_stft_frame ((a (slice f32 mut)) (w (slice f32)) (tw (slice f32)) (tmp (ptr f32 mut)) (tn i64)
                                 (fo i64) (ho i64) (oo i64) (n i64)) -> i64
  (if (or (< (len tw) 800) (< tn 1600) (< (len a) 400) (< (len w) 400) (u> fo (- (len a) 400))
          (u> ho (- (len w) 400)) (u> n 400) (u> oo (- (len a) n)))
    (return 1))
  (if (= (sizeof SpeechPtrSlot) 4)
    (let ((i i64 0))
      (while (< i 400)
        (let ((v f32 (f32* (load-f32 a (+ fo i)) (load-f32 w (+ ho i)))))
          (if (= (bit-and (f32->bits v) 0x7f800000) 0x7f800000) (return 5))
          (put-f32! tmp (bit-and i 511) v)
          (put-f32! tmp (bit-and (+ 400 i) 1023) 0.0))
        (set! i (+ i 1))))
    (let ((i i64 0) (zero v128 (v128-splat-f32 0.0)))
      (while (< i 400)
        (let* ((j i64 (bit-and i 511))
               (p v128 (v128-f32x4-mul (load-v128-f32 a (+ fo j)) (load-v128-f32 w (+ ho j))))
               ;; Subtraction yields zero for finite lanes. The sum detects any NaN or infinity.
               (z v128 (v128-f32x4-sub p p))
               (y v128 (v128-f32x4-add z (v128-shuffle-f32 z z 78))))
          (if (= (f32-eq (f32+ (v128-f32x4-extract y 0) (v128-f32x4-extract y 1)) 0.0) 0) (return 5))
          (put-v128-f32! tmp j p)
          (put-v128-f32! tmp (bit-and (+ 400 j) 1023) zero))
        (set! i (+ i 4)))))
  ;; Stride and group counts, in order: (1,80), (5,16), (25,4), (100,1).
  (let ((shapes i64 0x0164041910055001) (off i64 0))
    (while (!= shapes 0)
      (call-leaf sp_fft_stage tmp tw off shapes)
      (set! shapes (shr shapes 16))
      (set! off (- 800 off))))
  (let ((k i64 0))
    (while (< k n)
      (let* ((ar f32 (load-f32 tmp (bit-and k 511))) (ai f32 (load-f32 tmp (bit-and (+ k 400) 1023)))
             (pwr f32 (f32+ (f32* ar ar) (f32* ai ai))))
        (if (= (bit-and (f32->bits pwr) 0x7F800000) 0x7F800000) (return 5))
        (put-f32! a (+ oo k) pwr))
      (set! k (+ k 1))))
  (return 0))

;; Op 29 for neurons j0..j0+cnt of hid. ws[go..go+4*cnt) holds the raw gates [i, f, g, o] and w[bo..bo+4*hid) their bias
;; (bo < 0 for none). Reads the old cell state at a[ci..) and writes the new hidden and cell state at a[ho..) and a[co..).
(def ampk_speech_e10_lstm_gates ((ws (slice f32 mut)) (w (slice f32)) (a (slice f32 mut)) (go i64) (bo i64)
                                 (ci i64) (ho i64) (co i64) (cnt i64) (hid i64) (j0 i64)) -> i64
  (if (or (<= cnt 0) (> cnt hid) (> hid 134217728) (< j0 0) (> j0 (- hid cnt))) (return 1))
  (if (or (> (* 4 cnt) (len ws)) (u> go (- (len ws) (* 4 cnt)))
          (and (>= bo 0) (or (> (* 4 hid) (len w)) (> bo (- (len w) (* 4 hid)))))
          (> cnt (len a)) (u> ci (- (len a) cnt)) (u> ho (- (len a) cnt))
          (u> co (- (len a) cnt))) (return 1))
  (let ((g i64 0))
    (while (< g 4)
      (let ((goff i64 (+ go (* g cnt))) (boff i64 (+ bo (+ (* g hid) j0))) (k i64 0))
        (while (< k cnt)
          (let ((v f32 (load-f32 ws (+ goff k))))
            (if (>= bo 0) (progn (set! v (f32+ v (load-f32 w (+ boff k)))) (put-f32! ws (+ goff k) v)))
            (if (= (bit-and (f32->bits v) 0x7F800000) 0x7F800000) (return 5)))
          (set! k (+ k 1)))
        (let ((rc i64 (call-leaf sp_act_row ws goff cnt (if (= g 2) 1 0))))
          (if (!= rc 0) (return rc))))
      (set! g (+ g 1))))
  (let ((k i64 0))
    (while (< k cnt)
      (let* ((gk i64 (+ go k))
             (cn f32 (f32+ (f32* (load-f32 ws (+ gk cnt)) (load-f32 a (+ ci k)))
                           (f32* (load-f32 ws gk) (load-f32 ws (+ gk (* 2 cnt)))))))
        (if (= (bit-and (f32->bits cn) 0x7F800000) 0x7F800000) (return 5))
        (put-f32! a (+ co k) cn) (put-f32! a (+ ho k) cn))
      (set! k (+ k 1))))
  (let ((rc i64 (call-leaf sp_act_row a ho cnt 1)) (k i64 0))
    (if (!= rc 0) (return rc))
    (while (< k cnt)
      (put-f32! a (+ ho k) (f32* (load-f32 ws (+ (+ go (* 3 cnt)) k)) (load-f32 a (+ ho k))))
      (set! k (+ k 1)))
    (return 0)))

;; Element offset of row r of operand k.
(def- sp_row ((s (slice u8)) (k i64) (r i64)) -> i64
  (let ((v i64 (+ (sizeof Op) (* k (sizeof View)))))
    (return (+ (field-get View off s v) (* r (field-get View step s v))))))

;; Copy n floats forward, or clear the destination when pad is set.
(def- sp_load ((d (slice f32 mut)) (dst i64) (a (slice f32)) (src i64) (n i64) (pad i64)) -> i64
  (if (or (u> n (len d)) (u> dst (- (len d) n))) (return 1))
  (if (and (= pad 0) (or (u> n (len a)) (u> src (- (len a) n)))) (return 1))
  (let ((i i64 0) (zero f32 (bits->f32 0)))
    (while (<= i (- n 4))
      (put-v128-f32! d (+ dst i)
        (if (!= pad 0) (v128-splat-f32 zero) (load-v128-f32 a (+ src i))))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! d (+ dst i) (if (!= pad 0) zero (load-f32 a (+ src i))))
      (set! i (+ i 1)))
    (return 0)))

;; Resolve the operands of the op record at word o into the View array. A buffer view starts in the arena and a tensor
;; view in the weights. The validator has bounded the tables and aligned every offset to four bytes.
(def- sp_views ((s (slice u8 mut)) (plan (ptr u64)) (mem (ptr u64)) (ten (ptr u64)) (v0 i64) (o i64) (n i64)) -> i64
  (let ((k i64 0) (items i64 0))
    (while (< k n)
      (let* ((pair i64 (ptr-load-u64 plan (+ (+ o 1) (shr k 1)))) (id i64 (bit-and (shr pair (shl (bit-and k 1) 5)) 0xffffffff))
             (v i64 (+ v0 (* 4 id))) (target i64 (ptr-load-u64 plan v)) (region i64 (bit-and target 0x7fffffff))
             (base i64 (if (!= (bit-and target 0x80000000) 0) (ptr-load-u64 ten (+ 6 (* 8 region)))
                         (ptr-load-u64 mem (+ 3 (* 4 region)))))
             (d i64 (+ (sizeof Op) (* k (sizeof View)))))
        (field-put! View off s d (shr (+ base (ptr-load-u64 plan (+ v 1))) 2))
        (field-put! View step s d (shr (bit-and (ptr-load-u64 plan (+ v 2)) 0xffffffff) 2))
        ;; The row ops visit the rows of their first operand. ROWS_ONE views leave the row count zero.
        (if (= k 0)
          (set! items (if (= (shr target 32) 2) 1 (bit-and (ptr-load-u64 plan (+ v 3)) 0xffffffff)))))
      (set! k (+ k 1)))
    (return items)))

;; Check the weights and state that an op reads throughout, then set how many items it has and where they run.
(def- sp_prepare ((s (slice u8 mut)) (a (slice f32)) (w (slice f32)) (t_src i64)) -> i64
  (let* ((op i64 (field-get Op op s 0)) (x i64 (field-get Op i0 s 0)) (y i64 (field-get Op i1 s 0)) (rc i64 0)
         (items i64 x))
    (cond
      ((or (= op 23) (= op 24))
       (let ((count i64 400))
         (if (= op 24)
           (progn
             (field-put! Op phase s 0 1)
             (set! count (* (field-get Op fft s 0) (field-get Op mel s 0)))))
         (set! rc (call-leaf ampk_speech_e10_check_finite w (call-leaf sp_row s 1 0) count)))
       (if (and (= op 23) (= rc 0) (= (field-get Op operands s 0) 4))
         (set! rc (call-leaf ampk_speech_e10_check_finite w (call-leaf sp_row s 3 0) 800))))
      ((= op 25)
       (let ((r i64 0))
         (while (and (= rc 0) (< r (field-get Op i4 s 0)))
           (set! rc (call-leaf ampk_speech_e10_check_finite a (call-leaf sp_row s 0 r) x))
           (set! r (+ r 1))))
       (if (and (= rc 0) (!= (bit-and (field-get Op flags s 0) 4) 0))
         (set! rc (call-leaf ampk_speech_e10_check_finite w (call-leaf sp_row s 3 0) y)))
       (set! items (field-get Op i5 s 0)))
      ((= op 27)
       (if (< (field-get Op kv s 0) 0) (return 8))
       (set! items (* t_src (field-get Op heads s 0))))
      ((= op 29)
       ;; Use four dot tiles and one state update per block of up to 32 neurons.
       (if (or (= y 0) (> (+ x y) 2048)) (return 1))
       (set! rc (call-leaf ampk_speech_e10_check_finite a (call-leaf sp_row s 0 0) x))
       (if (= rc 0) (set! rc (call-leaf ampk_speech_e10_check_finite a (call-leaf sp_row s 1 0) (* 2 y))))
       (field-put! Op mode s 0 1)
       (set! items (* 5 (shr (+ y 31) 5)))))
    (field-put! Op items s 0 (bit-and items 0xffffffff))
    (return rc)))

;; Ops 12 to 16 and 26 on row r.
(def- sp_row_op ((s (slice u8)) (a (slice f32 mut)) (r i64)) -> i64
  (let ((op i64 (field-get Op op s 0)) (x i64 (field-get Op i0 s 0)) (y i64 (field-get Op i1 s 0))
        (in i64 (call-leaf sp_row s 0 r)) (out i64 (call-leaf sp_row s 1 r)))
    (cond
      ((= op 14) (if (!= (bit-and x 3) 0) (return 1)) (return (call-leaf sp_copy a in out (shr x 2) 2)))
      ((= op 15)
       (if (!= (bit-and (bit-or x y) 3) 0) (return 1))
       (let ((dst i64 (call-leaf sp_row s 2 r)))
         (let ((rc i64 (call-leaf sp_copy a in dst (shr x 2) 2)))
           (if (!= rc 0) (return rc)))
         (return (call-leaf sp_copy a out (+ dst (shr x 2)) (shr y 2) 2))))
      ((= op 16)
       (return (call-leaf ampk_speech_e10_reflect_pad a in x out y (field-get Op i2 s 0)
                          (bit-and (field-get Op flags s 0) 16))))
      ((= op 26) (return (call-leaf ampk_speech_e10_magnitude a in out x))))
    (return (call-leaf ampk_speech_e10_unary a in out x (- op 12)))))

;; Decode PLAN op `index` into s, or finish the first MEL_LOG pass when phase is 1. VAD_STEP and AUDIO_ENCODE accept
;; different ops. The tables are the validated META, PLAN, MEMPLAN and TENSORS sections.
(def ampk_speech_next ((s (slice u8 mut)) (meta (ptr u64)) (plan (ptr u64)) (mem (ptr u64)) (ten (ptr u64))
                       (a (slice f32 mut)) (w (slice f32)) (index i64) (vad i64)) -> i64
  (if (< (len s) (+ (sizeof Op) (* 6 (sizeof View)))) (return 1))
  (if (= (field-get Op phase s 0) 1)
    (let* ((row i64 0) (items i64 (field-get Op items s 0)) (mel i64 (field-get Op mel s 0))
           (first i64 (call-leaf sp_row s 2 0)) (step i64 (field-get View step s (+ (sizeof Op) (* 2 (sizeof View)))))
           (limit i64 (- (len a) mel)) (mx f32 (bits->f32 0)))
      ;; Check the last row via division so a malformed stride cannot wrap the offset.
      (if (or (= items 0) (= mel 0) (< (len a) mel) (u> first limit)
              (and (> items 1) (u> step (udiv (- limit first) (- items 1))))) (return 1))
      (set! mx (load-f32 a first))
      (while (< row items)
        (set! mx (call-leaf ampk_speech_e10_mel_max a (+ first (* row step)) mel mx))
        (set! row (+ row 1)))
      (field-put! Op floor s 0 (f32->bits (f32- mx (bits->f32 0x41000000))))
      (put-u64! s (offsetof Op mode) 0x200000002)
      (return 0)))
  (let* ((v0 i64 (+ 2 (* 2 (bit-and (ptr-load-u64 plan 0) 0xffffffff))))
         (o i64 (+ v0 (+ (* 4 (bit-and (ptr-load-u64 plan 1) 0xffffffff)) (* 8 index))))
         (tag i64 (ptr-load-u64 plan o)) (op i64 (bit-and tag 0xffff)) (n i64 (bit-and (shr tag 32) 255))
         (bit i64 (shl 1 (bit-and op 63))))
    (field-put! Op phase s 0 0)
    (if (or (> op 34) (> n 6)) (return 4))
    ;; Bit i allows op i: REFLECT_PAD and CONV1D in both programs, RELU, SIGMOID, COPY, CONCAT, MAGNITUDE and LSTM in
    ;; VAD_STEP, and STFT_POWER, MEL_LOG and CROSS_KV in AUDIO_ENCODE, which leaves the rest to the C encoder ops.
    (if (= (bit-and bit (if (= vad 0) 0xb810000 0x2601f000)) 0)
      (progn (field-put! Op mode s 0 3) (return (if (= vad 0) 0 4))))
    (put-u64! s (offsetof Op op) (bit-or op (shl (bit-and (shr tag 16) 0xffff) 32)))
    (field-put! Op operands s 0 n)
    (put-u64! s (offsetof Op i0) (ptr-load-u64 plan (+ o 4)))
    (put-u64! s (offsetof Op i2) (ptr-load-u64 plan (+ o 5)))
    (put-u64! s (offsetof Op i4) (ptr-load-u64 plan (+ o 6)))
    (let ((rows i64 (call-leaf sp_views s plan mem ten v0 o n)))
      (if (!= (bit-and bit 0x401f000) 0)
        (let ((row i64 0))
          (while (< row rows)
            (let ((rc i64 (call-leaf sp_row_op s a row)))
              (if (!= rc 0) (return rc)))
            (set! row (+ row 1)))
          (put-u64! s (offsetof Op mode) 1)
          (put-u64! s (offsetof Op items) 0)
          (return 0))))
    (field-put! Op mode s 0 2)
    (if (and (!= vad 0) (= op 25) (= (field-get Op i2 s 0) 1) (= (field-get Op i4 s 0) 1)
             (= (field-get Op i5 s 0) 1) (= (bit-and (field-get Op i0 s 0) 7) 0)
             (u<= (field-get Op i0 s 0) 1073741824) (= (bit-and (field-get Op flags s 0) 16) 0))
      (field-put! Op mode s 0 4))
    (cond
      ((= op 27)
       (let ((shape i64 (ptr-load-u64 meta 7)))
         (put-u64! s (offsetof Op heads) shape)
         (field-put! Op fmt s 0 (shr (ptr-load-u64 meta 9) 32))))
      ((or (= op 23) (= op 24))
       (field-put! Op mel s 0 (shr (ptr-load-u64 meta 18) 32))
       (field-put! Op fft s 0 (bit-and (ptr-load-u64 meta 19) 0xffffffff))))
    (return (call-leaf sp_prepare s a w (if (= op 27) (bit-and (ptr-load-u64 meta 11) 0xffffffff) 0)))))

;; Get a view of the C tile with the native pointer width used by this target.
(def- sp_tile_u32 ((base i64)) -> (values (ptr u32 mut) i64)
  (return (values base 0)))

;; The bridge's tile is checked at entry. Slots 0..65 follow the fixed-width header.
(def- sp_place ((tile (ptr u64 mut)) (k i64) (addr i64)) -> i64
  (if (= (sizeof SpeechPtrSlot) 4)
    (let-mv ((slot (ptr u32 mut)) (_ i64)) (call-leaf sp_tile_u32 (ptr-addr tile))
      (ptr-put-u32! slot (+ (shr (sizeof Tile) 2) k) addr))
    (ptr-put-u64! tile (+ (shr (sizeof Tile) 3) k) addr))
  (return 0))

;; Store pointer number k of the tile: element off of the region at base, after checking that n elements fit in its lim.
(def- sp_ref ((tile (ptr u64 mut)) (k i64) (base i64) (off i64) (n i64) (lim i64)) -> i64
  (if (or (u> n lim) (u> off (- lim n))) (return 1))
  (call-leaf sp_place tile k (+ base (* 4 off)))
  (return 0))

;; Request a GEMM of the `rows` inputs already in the tile against `outs` weight rows of `dim` elements at element wo of base.
(def- sp_gemm ((tile (ptr u64 mut)) (lim i64) (wo i64) (rows i64) (outs i64) (dim i64) (floor i64)) -> i64
  (ptr-put-u64! tile 4 (bit-or 1 (shl rows 32)))
  (ptr-put-u64! tile 5 (bit-or outs (shl dim 32)))
  (ptr-put-u64! tile 6 floor)
  (return (call-leaf sp_ref tile 0 (ptr-load-u64 tile 1) wo (* outs dim) lim)))

;; Op 24, first pass: check up to 32 power rows and request their log10 mel projection.
(def- sp_mel_tile ((s (slice u8)) (tile (ptr u64 mut)) (a (slice f32)) (w (slice f32)) (pos i64) (rows i64)) -> i64
  (let ((fft i64 (field-get Op fft s 0)) (mel i64 (field-get Op mel s 0)) (base i64 (ptr-load-u64 tile 0))
        (k i64 0) (rc i64 0))
    (while (< k rows)
      (let ((in i64 (call-leaf sp_row s 0 (+ pos k))))
        (set! rc (call-leaf ampk_speech_e10_check_finite a in fft))
        (if (= rc 0) (set! rc (call-leaf sp_ref tile (+ 2 k) base in fft (len a))))
        (if (= rc 0) (set! rc (call-leaf sp_ref tile (+ 34 k) base (call-leaf sp_row s 2 (+ pos k)) mel (len a))))
        (if (!= rc 0) (return rc)))
      (set! k (+ k 1)))
    ;; Mel energies below 1e-10 (0x2EDBE6FF) are raised to it before the logarithm.
    (return (call-leaf sp_gemm tile (len w) (call-leaf sp_row s 1 0) rows mel fft
                       0x2EDBE6FF))))

;; Use AMPK's eight partial sums: independent lanes followed by a pairwise binary32 reduction.
(def- sp_dot8 ((a (ptr f32)) (w (ptr f32)) (dim i64)) -> f32
  (let ((lo v128 (v128-splat-f32 0.0)) (hi v128 (v128-splat-f32 0.0)) (i i64 0))
    (while (< i dim)
      (let ((x i64 (bit-and i 0x3fffffff)) (y i64 (bit-and (+ i 4) 0x3fffffff)))
        (set! lo (v128-f32x4-add lo (v128-f32x4-mul (load-v128-f32 a x) (load-v128-f32 w x))))
        (set! hi (v128-f32x4-add hi (v128-f32x4-mul (load-v128-f32 a y) (load-v128-f32 w y)))))
      (set! i (+ i 8)))
    (return (f32+ (f32+ (f32+ (v128-f32x4-extract lo 0) (v128-f32x4-extract lo 1))
                       (f32+ (v128-f32x4-extract lo 2) (v128-f32x4-extract lo 3)))
                  (f32+ (f32+ (v128-f32x4-extract hi 0) (v128-f32x4-extract hi 1))
                       (f32+ (v128-f32x4-extract hi 2) (v128-f32x4-extract hi 3)))))))

;; Recover a validated row pointer from the addresses and extents provided by the C bridge.
(def- sp_dot_ptrs ((a i64) (w i64)) -> (values (ptr f32) (ptr f32))
  (return (values a w)))

;; Run the single-row convolution selected by next. Check every span before forming raw row pointers.
(def- sp_conv_one ((s (slice u8)) (tile (ptr u64)) (a (slice f32 mut)) (w (slice f32)) (dim i64)) -> i64
  (let* ((x i64 (call-leaf sp_row s 0 0)) (wo i64 (call-leaf sp_row s 1 0)) (out i64 (call-leaf sp_row s 2 0))
         (n i64 (field-get Op i1 s 0)) (i i64 0)
         (have_bias i64 (bit-and (field-get Op flags s 0) 4))
         (bias i64 (if (= have_bias 0) 0 (call-leaf sp_row s 3 0))) (wn i64 (* n dim)))
    (if (or (u> dim 1073741824) (!= (bit-and dim 7) 0) (u> dim (len a)) (u> x (- (len a) dim))
            (u> wn (len w)) (u> wo (- (len w) wn)) (u> n (len a)) (u> out (- (len a) n))
            (and (!= have_bias 0) (or (u> n (len w)) (u> bias (- (len w) n)))))
      (return 1))
    (let ((ap i64 (+ (ptr-load-u64 tile 0) (* 4 x))) (wp i64 (+ (ptr-load-u64 tile 1) (* 4 wo))))
      (while (< i n)
        (let-mv ((ar (ptr f32)) (wr (ptr f32))) (call-leaf sp_dot_ptrs ap wp)
          (let ((v f32 (call-leaf sp_dot8 ar wr dim)))
            (if (!= have_bias 0) (set! v (f32+ v (load-f32 w (+ bias i)))))
            (if (= (bit-and (f32->bits v) 0x7F800000) 0x7F800000) (return 5))
            (put-f32! a (+ out i) v)))
        (set! wp (+ wp (* 4 dim)))
        (set! i (+ i 1)))))
  (return 0))

;; Op 25: request up to 32 output rows. A window that lies inside contiguous input is used in place. Any other window is
;; gathered into scratch, with zeros outside the input, for as many as fit. Returns the row count, or minus a status.
(def- sp_conv_tile ((s (slice u8)) (tile (ptr u64 mut)) (a (slice f32)) (w (slice f32)) (scr (slice f32 mut))
                    (pos i64) (rows i64)) -> i64
  (let* ((c_in i64 (field-get Op i0 s 0)) (c_out i64 (field-get Op i1 s 0)) (width i64 (field-get Op i2 s 0))
         (in_len i64 (field-get Op i4 s 0)) (flags i64 (field-get Op flags s 0)) (dim i64 (* width c_in))
         (pad i64 (bit-and (shr flags 4) 1)) (used i64 0) (n i64 0) (rc i64 0)
         (contig i64 (if (= (field-get View step s (sizeof Op)) c_in) 1 0)))
    ;; The tile carries dim in a u32. The unsigned comparison also rejects negative products.
    (if (u> dim 0xffffffff) (return -1))
    (while (< n rows)
      (let ((first i64 (- (* (+ pos n) (field-get Op i3 s 0)) pad)) (k i64 0)
            (base i64 0) (off i64 0) (limit i64 0))
        (if (and (= contig 1) (>= first 0) (<= (+ first width) in_len))
          (progn
            (set! base (ptr-load-u64 tile 0))
            (set! off (call-leaf sp_row s 0 first))
            (set! limit (len a)))
          (progn
            (if (> (+ used dim) (len scr)) (break))
            (while (< k width)
              (let* ((r i64 (+ first k)) (padding i64 (if (or (< r 0) (>= r in_len)) 1 0)))
                (set! rc (call-leaf sp_load scr (+ used (* k c_in)) a
                             (if (= padding 0) (call-leaf sp_row s 0 r) 0) c_in padding))
                (if (!= rc 0) (return (- 0 rc))))
              (set! k (+ k 1)))
            (set! base (ptr-load-u64 tile 2))
            (set! off used)
            (set! limit (len scr))
            (set! used (+ used dim))))
        (set! rc (call-leaf sp_ref tile (+ 2 n) base off dim limit)))
      (if (= rc 0)
        (set! rc (call-leaf sp_ref tile (+ 34 n) (ptr-load-u64 tile 0) (call-leaf sp_row s 2 (+ pos n)) c_out (len a))))
      (if (!= rc 0) (return (- 0 rc)))
      (set! n (+ n 1)))
    (if (= n 0) (return -1))
    (if (!= (bit-and flags 4) 0)
      (set! rc (call-leaf sp_ref tile 1 (ptr-load-u64 tile 1) (call-leaf sp_row s 3 0) c_out (len w))))
    (if (= rc 0)
      (set! rc (call-leaf sp_gemm tile (len w) (call-leaf sp_row s 1 0) n c_out dim 0)))
    (return (if (= rc 0) n (- 0 rc)))))

;; Op 27: request the K and V stores of up to 16 (source row, head) pairs. A head stores t_src rows, K before V.
(def- sp_kv_tile ((s (slice u8)) (tile (ptr u64 mut)) (a (slice f32)) (pos i64) (rows i64)) -> i64
  (let* ((heads i64 (field-get Op heads s 0)) (dim i64 (field-get Op dim s 0)) (fmt i64 (field-get Op fmt s 0))
         (row i64 (if (= fmt 1) (* 2 dim) (* 34 (shr dim 5)))) (total i64 (field-get Op items s 0))
         (kv i64 (field-get Op kv s 0)) (kv_size i64 (field-get Op kv_size s 0))
         (layer_id i64 (field-get Op i0 s 0)) (arena_bytes i64 (* 4 (len a)))
         (base i64 (ptr-load-u64 tile 0)) (k i64 0))
    (if (or (= heads 0) (= row 0) (u> (+ pos rows) total)
            (u> (len a) 0x1fffffffffffffff) (u> kv arena_bytes)
            (u> kv_size (- arena_bytes kv)) (u> row kv_size)) (return 1))
    ;; Bound the layer and rows before converting their offsets to bytes.
    (let* ((head_rows i64 (udiv total heads)) (layer_rows i64 (* 2 total))
           (last i64 (udiv (- kv_size row) row)))
      (if (u> layer_id (udiv last layer_rows)) (return 1))
      (let* ((layer i64 (* layer_id layer_rows)) (limit i64 (- last layer))
             (layer_base i64 (+ base (+ kv (* layer row)))))
        (while (< k rows)
          (let* ((p i64 (udiv (+ pos k) heads)) (h i64 (- (+ pos k) (* p heads))) (side i64 0)
                 (offset i64 (+ p (* h head_rows))))
            (while (< side 2)
              (let* ((e i64 (+ (* 2 k) side))
                     (rc i64 (call-leaf sp_ref tile (+ 2 e) base (+ (call-leaf sp_row s side p) (* h dim)) dim (len a))))
                ;; Q8_0 rows are 34 bytes per block. Check against the role in bytes.
                (if (or (!= rc 0) (u> offset limit)) (return 1))
                (call-leaf sp_place tile (+ 34 e) (+ layer_base (* offset row))))
              (set! offset (+ offset total))
              (set! side (+ side 1))))
          (set! k (+ k 1)))))
    (ptr-put-u64! tile 4 (bit-or 2 (shl rows 33)))
    (ptr-put-u64! tile 5 (bit-or fmt (shl dim 32)))
    (return 0)))

;; Op 29, step pos of the block of 32 neurons at j0. Steps 0 to 3 request one gate each, as the products of 32
;; rows of w with the joined input ws[0..x+hid). Step 4 updates the state. The gates of the block are at ws[2048..2176).
(def- sp_lstm ((s (slice u8)) (tile (ptr u64 mut)) (a (slice f32 mut)) (w (slice f32)) (ws (slice f32 mut))
               (pos i64)) -> i64
  (let* ((x i64 (field-get Op i0 s 0)) (hid i64 (field-get Op i1 s 0)) (dim i64 (+ x hid))
         (block i64 (udiv pos 5)) (g i64 (- pos (* 5 block))) (j0 i64 (* 32 block)) (cnt i64 (if (< (- hid j0) 32) (- hid j0) 32))
         (rc i64 0))
    (if (= g 4)
      (let ((old i64 (call-leaf sp_row s 1 0)) (out i64 (call-leaf sp_row s 3 0)) (new i64 (call-leaf sp_row s 4 0)))
        (set! rc (call-leaf ampk_speech_e10_lstm_gates ws w a 2048
                            (if (= (bit-and (field-get Op flags s 0) 4) 0) -1 (call-leaf sp_row s 5 0))
                            (+ (+ old hid) j0) (+ out j0) (+ (+ new hid) j0) cnt hid j0))
        (if (and (= rc 0) (= (+ j0 cnt) hid)) (set! rc (call-leaf sp_copy a out new hid 2)))
        (return rc)))
    (if (= pos 0)
      (progn
        (set! rc (call-leaf sp_load ws 0 a (call-leaf sp_row s 0 0) x 0))
        (if (= rc 0) (set! rc (call-leaf sp_load ws x a (call-leaf sp_row s 1 0) hid 0)))
        (if (!= rc 0) (return rc))))
    ;; One activation row: the joined input against the weight rows of the block.
    (let ((work i64 (ptr-load-u64 tile 3)))
      (call-leaf sp_place tile 2 work)
      (call-leaf sp_place tile 34 (+ work (* 4 (+ 2048 (* g cnt))))))
    (return (call-leaf sp_gemm tile (len w) (+ (call-leaf sp_row s 2 0) (* dim (+ (* g hid) j0))) 1 cnt dim 0))))

;; The worker's float workspace can hold packed pairs for STFT.
(def- sp_fft_workspace ((addr i64)) -> (values (ptr f32 mut) i64)
  (return (values addr 0)))

;; Op 23 on frames [pos, end), 160 samples apart, with the packed twiddles of a fourth operand or the built-in table.
(def- sp_stft ((s (slice u8)) (a (slice f32 mut)) (w (slice f32)) (work i64) (tw (slice f32 mut))
               (pos i64) (end i64)) -> i64
  (let* ((hann i64 (call-leaf sp_row s 1 0)) (pcm i64 (call-leaf sp_row s 0 0)) (n i64 (field-get Op fft s 0))
         (rc i64 (if (= (field-get Op operands s 0) 4)
                   (call-leaf sp_load tw 0 w (call-leaf sp_row s 3 0) 800 0)
                   (call-leaf ampk_speech_e10_fill_twiddles400 tw))))
    (if (!= rc 0) (return rc))
    (let-mv ((tmp (ptr f32 mut)) (_ i64)) (call-leaf sp_fft_workspace work)
      (while (< pos end)
        (let ((rc i64 (call-leaf ampk_speech_e10_stft_frame a w tw tmp 1600 (+ pcm (* 160 pos)) hann
                                 (call-leaf sp_row s 2 pos) n)))
          (if (!= rc 0) (return rc)))
        (set! pos (+ pos 1))))
    (return 0)))

;; Run items of the op in s from pos, up to end, and return the next item, or minus a status. When it sets the tile kind, C must
;; run that kernel before the next call. scr is this thread's scratch region. ws and tw must keep their contents until
;; end: ws needs 2176 elements and tw 800, which may be the tail of ws because only STFT_POWER uses tw.
(def ampk_speech_task ((s (slice u8)) (tile (ptr u64 mut)) (tn i64) (a (slice f32 mut)) (w (slice f32)) (scr (slice f32 mut))
                       (ws (slice f32 mut)) (tw (slice f32 mut)) (pos i64) (end i64)) -> i64
  (if (or (< (len s) (+ (sizeof Op) (* 6 (sizeof View)))) (< tn (+ (sizeof Tile) (* 66 (sizeof SpeechPtrSlot))))
          (< (len ws) 2176) (< (len tw) 800) (< (bit-or pos (bit-or (len a) (bit-or (len w) (len scr)))) 0)
          (>= pos end)) (return -1))
  (ptr-put-u64! tile 4 0)
  (call-leaf sp_place tile 1 0)
  (let ((op i64 (field-get Op op s 0)) (rc i64 0) (rows i64 (if (< (- end pos) 32) (- end pos) 32)))
    (cond
      ((= op 25)
       (if (= (field-get Op mode s 0) 4)
         (let ((status i64 (call-leaf sp_conv_one s tile a w (field-get Op i0 s 0))))
           (return (if (= status 0) end (- 0 status)))))
       (set! rows (call-leaf sp_conv_tile s tile a w scr pos rows))
       (return (if (< rows 0) rows (+ pos rows))))
      ((= op 23)
       (set! rows (- end pos))
       (set! rc (call-leaf sp_stft s a w (ptr-load-u64 tile 3) tw pos end)))
      ((and (= op 24) (= (field-get Op phase s 0) 1)) (set! rc (call-leaf sp_mel_tile s tile a w pos rows)))
      ((= op 27)
       (if (> rows 16) (set! rows 16))
       (set! rc (call-leaf sp_kv_tile s tile a pos rows)))
      (t
       (set! rows 1)
       (set! rc (cond
                  ((= op 24) (call-leaf ampk_speech_e10_mel_scale a (call-leaf sp_row s 2 pos)
                                        (field-get Op mel s 0) (bits->f32 (field-get Op floor s 0))))
                  ((= op 29) (call-leaf sp_lstm s tile a w ws pos))
                  (t 4)))))
    (return (if (= rc 0) (+ pos rows) (- 0 rc)))))

;; ---- Programs ----

;; speech_ctx in ampk_run.c: the decoded op and its views, the model, the arena and weights as element
;; spans, and the program position. index names the operator of the current step.
(struct-layout SpeechCtx
  (op Op) (views (array u64 12)) (m c-ptr) (arena c-ptr) (an i64) (weights c-ptr) (wn i64)
  (i i64) (count i64) (first i64) (vad i64) (index i64))

;; A pointer, u32 or u64 field of ampk_model. Pointer-bearing tails move between LP64 and ILP32, and
;; mlm_abi_pins.aln pins both layouts.
(def- sp_model_ptr ((m (ptr u32)) (lp i64) (il i64)) -> i64
  (let ((i i64 (shr (if (= (sizeof SpeechPtrSlot) 8) lp il) 2)))
    (return (if (= (sizeof SpeechPtrSlot) 8)
              (bit-or (ptr-load-u32 m i) (shl (ptr-load-u32 m (+ i 1)) 32))
              (ptr-load-u32 m i)))))
(def- sp_model_u32 ((m (ptr u32)) (lp i64) (il i64)) -> i64
  (return (ptr-load-u32 m (shr (if (= (sizeof SpeechPtrSlot) 8) lp il) 2))))
(def- sp_model_u64 ((m (ptr u32)) (off i64)) -> i64
  (let ((i i64 (shr off 2)))
    (return (bit-or (ptr-load-u32 m i) (shl (ptr-load-u32 m (+ i 1)) 32)))))
(def- sp_words ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))
(def- sp_ints ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))

;; Start the AUDIO_ENCODE program, or VAD_STEP when vad is set. The encoder cache is a byte offset into the
;; arena, or -1 without one, and the arena spans the static region that MEMPLAN sizes.
(def ampk_speech_begin ((c (slice u8 mut)) (m (ptr u32)) (vad i64)) -> i64
  (if (!= (len c) (sizeof SpeechCtx)) (return 0))
  (let* ((r2 i64 (call-leaf sp_model_ptr m 2144 2120))
         (kv i64 (call-leaf sp_model_ptr m 2240 2168)) (at i64 (if (= vad 0) 2448 2456))
         (it i64 (if (= vad 0) 2332 2340)))
    (field-put! Op phase c 0 0)
    (field-put! Op kv c 0 (if (= kv 0) -1 (- kv r2)))
    (field-put! Op kv_size c 0 (call-leaf sp_model_u64 m (+ (if (= (sizeof SpeechPtrSlot) 8) 2288 2192) 64)))
    (field-put! SpeechCtx m c 0 (ptr-addr m))
    (field-put! SpeechCtx arena c 0 r2)
    (let-mv ((mem (ptr u64)) (_m i64)) (call-leaf sp_words (call-leaf sp_model_ptr m 2136 2116))
      (field-put! SpeechCtx an c 0 (shr (ptr-load-u64 mem 0) 2)))
    (field-put! SpeechCtx weights c 0 (call-leaf sp_model_ptr m 48 48))
    (field-put! SpeechCtx wn c 0 (shr (call-leaf sp_model_u64 m 56) 2))
    (field-put! SpeechCtx i c 0 0)
    (field-put! SpeechCtx first c 0 (call-leaf sp_model_u32 m at it))
    (field-put! SpeechCtx count c 0 (call-leaf sp_model_u32 m (+ at 4) (+ it 4)))
    (field-put! SpeechCtx vad c 0 vad)
    (return 1)))

;; Decode the next operator and say how C runs it: 1 on this thread, 2 in the pool, 3 as an operator shared
;; with vision, 0 at the end of the program, or minus a status. MEL_LOG keeps its position for a second pass.
(def ampk_speech_step ((c (slice u8 mut)) (a (slice f32 mut)) (w (slice f32))) -> i64
  (if (or (!= (len c) (sizeof SpeechCtx)) (>= (field-get SpeechCtx i c 0) (field-get SpeechCtx count c 0)))
    (return 0))
  (let-mv ((m (ptr u32)) (_m i64)) (call-leaf sp_ints (field-get SpeechCtx m c 0))
    (let ((index i64 (+ (field-get SpeechCtx first c 0) (field-get SpeechCtx i c 0))))
      (field-put! SpeechCtx index c 0 index)
      (slice-sub op c 0 (+ (sizeof Op) 96))
      (let-mv ((meta (ptr u64)) (_a i64)) (call-leaf sp_words (call-leaf sp_model_ptr m 672 672))
        (let-mv ((plan (ptr u64)) (_b i64)) (call-leaf sp_words (call-leaf sp_model_ptr m 2128 2112))
          (let-mv ((mem (ptr u64)) (_d i64)) (call-leaf sp_words (call-leaf sp_model_ptr m 2136 2116))
            (let-mv ((ten (ptr u64)) (_e i64)) (call-leaf sp_words (call-leaf sp_model_ptr m 2120 2108))
              (let ((rc i64 (call-leaf ampk_speech_next op meta plan mem ten a w index (field-get SpeechCtx vad c 0))))
                (if (!= rc 0) (return (- 0 rc))))))))))
  (if (!= (field-get Op phase c 0) 1) (field-put! SpeechCtx i c 0 (+ (field-get SpeechCtx i c 0) 1)))
  (let ((mode i64 (field-get Op mode c 0)))
    (return
      (cond
        ((= mode 3) 3)
        ((= mode 2) 2)
        (t 1)))))

;; Fill a worker's Tile bases around its stack work, and return its scratch length in elements.
(def ampk_speech_worker ((c (slice u8)) (tile (ptr u64 mut)) (tid i64) (work (ptr u8 mut))) -> i64
  (let-mv ((m (ptr u32)) (_m i64)) (call-leaf sp_ints (field-get SpeechCtx m c 0))
    (let ((scratch i64 (call-leaf sp_model_u64 m 792)))
      (ptr-put-u64! tile 0 (field-get SpeechCtx arena c 0))
      (ptr-put-u64! tile 1 (field-get SpeechCtx weights c 0))
      (ptr-put-u64! tile 4 0)
      (ptr-put-u64! tile 2 (+ (call-leaf sp_model_ptr m 2160 2128) (* tid scratch)))
      (ptr-put-u64! tile 3 (ptr-addr work))
      (return (shr scratch 2)))))

;; Pointer number k of a Tile.
(def- sp_slot ((tile (ptr u64 mut)) (k i64)) -> i64
  (if (= (sizeof SpeechPtrSlot) 4)
    (let-mv ((slot (ptr u32 mut)) (_s i64)) (call-leaf sp_tile_u32 (ptr-addr tile))
      (return (ptr-load-u32 slot (+ (shr (sizeof Tile) 2) k)))))
  (return (ptr-load-u64 tile (+ (shr (sizeof Tile) 3) k))))

;; Run a worker's items until C must make a call: 1 for the Tile GEMM, 2 for one KV row in args, 0 at the
;; end, or minus a status. The state holds the item, the end and the KV row of the current Tile.
(def ampk_speech_work ((c (slice u8)) (tile (ptr u64 mut)) (a (slice f32 mut)) (w (slice f32))
                       (scr (slice f32 mut)) (ws (slice f32 mut)) (tw (slice f32 mut)) (s (ptr u64 mut))
                       (args (ptr u64 mut))) -> i64
  (slice-sub op c 0 (+ (sizeof Op) 96))
  (while (< 0 1)
    (let ((head i64 (ptr-load-u64 tile 4)))
      (if (and (= (bit-and head 4294967295) 2) (< (ptr-load-u64 s 2) (shr head 32)))
        (let ((k i64 (ptr-load-u64 s 2)) (dims i64 (ptr-load-u64 tile 5)))
          (ptr-put-u64! args 0 (call-leaf sp_slot tile (+ 2 k)))
          (ptr-put-u64! args 1 (call-leaf sp_slot tile (+ 34 k)))
          (ptr-put-u64! args 2 (shr dims 32))
          (ptr-put-u64! args 3 (bit-and dims 4294967295))
          (ptr-put-u64! s 2 (+ k 1))
          (return 2))))
    (if (>= (ptr-load-u64 s 0) (ptr-load-u64 s 1)) (return 0))
    (let ((pos i64 (call-leaf ampk_speech_task op tile (+ (sizeof Tile) (* 66 (sizeof SpeechPtrSlot)))
                     a w scr ws tw (ptr-load-u64 s 0) (ptr-load-u64 s 1))))
      (if (< pos 0) (return pos))
      (ptr-put-u64! s 0 pos)
      (ptr-put-u64! s 2 0)
      (if (= (bit-and (ptr-load-u64 tile 4) 4294967295) 1) (return 1))))
  (return 0))
