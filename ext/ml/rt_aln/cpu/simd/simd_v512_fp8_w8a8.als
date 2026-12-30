;;; ext/ml/rt_aln/cpu/simd/simd_v512_fp8_w8a8.als -- AVX-512 INT8 and FP8 GEMM kernels of the Pure-Alien runtime
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no allocation and no libc. The only outside reference is the weak
;;; `environ` that the CPU probe reads. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_fp8_w8a8.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --out-obj simd_v512_fp8_w8a8.o
;;;
;;; Row-major C = A * B, with A m x k, B k x n and one byte per element of A and B:
;;;   - v512_w8a8_gemm_i32: signed INT8 inputs, exact INT32 sums. k is at most 131,071, so no sum can overflow.
;;;   - v512_w8a8_gemm_i8: signed INT8 inputs, C[i][j] = f32(f64(sum) * (sa[i] * sb[j])). The sum is exact for every k.
;;;   - v512_fp8_e4m3_gemm_f32 and v512_fp8_e5m2_gemm_f32: OCP FP8 inputs, with an optional scale per block of K.
;;;
;;; Dispatch: INT8 uses AVX-512 VNNI and FP8 uses AVX-512F, both checked at run time. Other CPUs, and runs with
;;; ALIEN_NO_AVX512=1, use SSE2 tiles that return the same bits; only the sign and payload of a NaN can differ. There is
;;; no init call; the runtime CPU probe caches its result in 32 B of .bss. `v512_fp8_isa` reports the path the CPU and environment select.
;;;
;;; Floating-point scope: the results below assume the default IEEE-754 state, round-to-nearest-even with FTZ and DAZ
;;; off. The kernels do not read or change that state, and they never clear the sticky exception flags, so callers must
;;; not treat flags from arithmetic that C needs as part of the result contract. The spare-lane promise below is the
;;; exception to that sentence, and the kernels keep it with traps on as well as off.
;;;
;;; Numerics:
;;;   - INT8: VPDPBUSD takes unsigned by signed bytes, so A is stored as a + 128 and the tile subtracts 128 * sum(b) for
;;;     its column. All of it is arithmetic modulo 2^32 on a sum that fits, so the result is exact.
;;;   - FP8: decoding is exact. E4M3FN has no infinity, stops at 448.0 and keeps 0x7f and 0xff for NaN, while E5M2
;;;     stops at 57,344.0 and has the usual infinities and NaNs. Both formats keep subnormals and signed zeros. This file
;;;     has no encoder, so nothing here saturates an out-of-range value into FP8. Each f32 product is exact too, because
;;;     the significands have at most four bits. That makes
;;;     a fused step equal a multiply and an add. Runs of at most 256 steps sum in f32 and then join an f64 total,
;;;     which keeps the error of a result within about 2^-16 of the sum of the magnitudes for every k.
;;;   - Scales are multiplied in f64, where the product of two f32 values is exact and cannot leave the range. A pair
;;;     such as 2^-80 and 2^80 keeps full accuracy, and 0 * (2^100 * 2^100) is 0, not NaN. Each result rounds to f32
;;;     once, ties to even and subnormals included. A zero total gives +0 whatever the signs of its finite scales, and
;;;     an infinite total or one past the f32 overflow threshold stores an infinity (values just above FLT_MAX still round to FLT_MAX).
;;;   - Tiles are always 6 x 32. Where C has fewer rows or columns left, spare ones repeat rows of the tile and the
;;;     first column of the panel, with its scale. Every lane then does arithmetic that C needs anyway, so spare lanes
;;;     raise no floating-point exception, even with traps on. No kernel reads workspace bytes that it did not write.
;;;
;;; Calling convention:
;;;   - Dimensions and strides count elements and are at most 2^30, and bs has the same bound. ws needs the bytes that
;;;     the *_ws_len leaf returns. There is no separate cap on the workspace length, since the FP8 kernels need more than
;;;     2^62 bytes when n and k both reach 2^30. No operand needs any alignment.
;;;   - sa has one scale per row of A and sb one per column of B. With bs > 0, FP8 takes sa[i][p / bs] and sb[j][p / bs]
;;;     instead, both row-major with ceil(k / bs) columns.
;;;   - Every argument is checked first, even when a dimension is 0. A NULL pointer, bad size or short workspace returns
;;;     -1 before any write, and so does a C or workspace that overlaps an input or each other. The check covers the
;;;     whole byte range of an operand, with the gaps between its rows, so byte inputs and four-byte scales or outputs
;;;     compare by address rather than by element. Inputs may share memory with each other. A nonempty range that ends
;;;     at or past 2^64 counts as wrapping and gets rejected, because its end address would no longer describe it.
;;;   - Success returns 0. Empty C stays untouched, and k = 0 stores zeros. Gaps between rows of C are never written.

;; ---- FP8 decoding ----

;; f32 bits of each E4M3FN byte (0 to 255) and then of each E5M2 byte (256 to 511). NaN codes map to a quiet NaN.
(const-table Vf8Decode (array u32 512)
  (
   0x00000000 0x3b000000 0x3b800000 0x3bc00000 0x3c000000 0x3c200000 0x3c400000 0x3c600000
   0x3c800000 0x3c900000 0x3ca00000 0x3cb00000 0x3cc00000 0x3cd00000 0x3ce00000 0x3cf00000
   0x3d000000 0x3d100000 0x3d200000 0x3d300000 0x3d400000 0x3d500000 0x3d600000 0x3d700000
   0x3d800000 0x3d900000 0x3da00000 0x3db00000 0x3dc00000 0x3dd00000 0x3de00000 0x3df00000
   0x3e000000 0x3e100000 0x3e200000 0x3e300000 0x3e400000 0x3e500000 0x3e600000 0x3e700000
   0x3e800000 0x3e900000 0x3ea00000 0x3eb00000 0x3ec00000 0x3ed00000 0x3ee00000 0x3ef00000
   0x3f000000 0x3f100000 0x3f200000 0x3f300000 0x3f400000 0x3f500000 0x3f600000 0x3f700000
   0x3f800000 0x3f900000 0x3fa00000 0x3fb00000 0x3fc00000 0x3fd00000 0x3fe00000 0x3ff00000
   0x40000000 0x40100000 0x40200000 0x40300000 0x40400000 0x40500000 0x40600000 0x40700000
   0x40800000 0x40900000 0x40a00000 0x40b00000 0x40c00000 0x40d00000 0x40e00000 0x40f00000
   0x41000000 0x41100000 0x41200000 0x41300000 0x41400000 0x41500000 0x41600000 0x41700000
   0x41800000 0x41900000 0x41a00000 0x41b00000 0x41c00000 0x41d00000 0x41e00000 0x41f00000
   0x42000000 0x42100000 0x42200000 0x42300000 0x42400000 0x42500000 0x42600000 0x42700000
   0x42800000 0x42900000 0x42a00000 0x42b00000 0x42c00000 0x42d00000 0x42e00000 0x42f00000
   0x43000000 0x43100000 0x43200000 0x43300000 0x43400000 0x43500000 0x43600000 0x43700000
   0x43800000 0x43900000 0x43a00000 0x43b00000 0x43c00000 0x43d00000 0x43e00000 0x7fc00000
   0x80000000 0xbb000000 0xbb800000 0xbbc00000 0xbc000000 0xbc200000 0xbc400000 0xbc600000
   0xbc800000 0xbc900000 0xbca00000 0xbcb00000 0xbcc00000 0xbcd00000 0xbce00000 0xbcf00000
   0xbd000000 0xbd100000 0xbd200000 0xbd300000 0xbd400000 0xbd500000 0xbd600000 0xbd700000
   0xbd800000 0xbd900000 0xbda00000 0xbdb00000 0xbdc00000 0xbdd00000 0xbde00000 0xbdf00000
   0xbe000000 0xbe100000 0xbe200000 0xbe300000 0xbe400000 0xbe500000 0xbe600000 0xbe700000
   0xbe800000 0xbe900000 0xbea00000 0xbeb00000 0xbec00000 0xbed00000 0xbee00000 0xbef00000
   0xbf000000 0xbf100000 0xbf200000 0xbf300000 0xbf400000 0xbf500000 0xbf600000 0xbf700000
   0xbf800000 0xbf900000 0xbfa00000 0xbfb00000 0xbfc00000 0xbfd00000 0xbfe00000 0xbff00000
   0xc0000000 0xc0100000 0xc0200000 0xc0300000 0xc0400000 0xc0500000 0xc0600000 0xc0700000
   0xc0800000 0xc0900000 0xc0a00000 0xc0b00000 0xc0c00000 0xc0d00000 0xc0e00000 0xc0f00000
   0xc1000000 0xc1100000 0xc1200000 0xc1300000 0xc1400000 0xc1500000 0xc1600000 0xc1700000
   0xc1800000 0xc1900000 0xc1a00000 0xc1b00000 0xc1c00000 0xc1d00000 0xc1e00000 0xc1f00000
   0xc2000000 0xc2100000 0xc2200000 0xc2300000 0xc2400000 0xc2500000 0xc2600000 0xc2700000
   0xc2800000 0xc2900000 0xc2a00000 0xc2b00000 0xc2c00000 0xc2d00000 0xc2e00000 0xc2f00000
   0xc3000000 0xc3100000 0xc3200000 0xc3300000 0xc3400000 0xc3500000 0xc3600000 0xc3700000
   0xc3800000 0xc3900000 0xc3a00000 0xc3b00000 0xc3c00000 0xc3d00000 0xc3e00000 0xffc00000
   0x00000000 0x37800000 0x38000000 0x38400000 0x38800000 0x38a00000 0x38c00000 0x38e00000
   0x39000000 0x39200000 0x39400000 0x39600000 0x39800000 0x39a00000 0x39c00000 0x39e00000
   0x3a000000 0x3a200000 0x3a400000 0x3a600000 0x3a800000 0x3aa00000 0x3ac00000 0x3ae00000
   0x3b000000 0x3b200000 0x3b400000 0x3b600000 0x3b800000 0x3ba00000 0x3bc00000 0x3be00000
   0x3c000000 0x3c200000 0x3c400000 0x3c600000 0x3c800000 0x3ca00000 0x3cc00000 0x3ce00000
   0x3d000000 0x3d200000 0x3d400000 0x3d600000 0x3d800000 0x3da00000 0x3dc00000 0x3de00000
   0x3e000000 0x3e200000 0x3e400000 0x3e600000 0x3e800000 0x3ea00000 0x3ec00000 0x3ee00000
   0x3f000000 0x3f200000 0x3f400000 0x3f600000 0x3f800000 0x3fa00000 0x3fc00000 0x3fe00000
   0x40000000 0x40200000 0x40400000 0x40600000 0x40800000 0x40a00000 0x40c00000 0x40e00000
   0x41000000 0x41200000 0x41400000 0x41600000 0x41800000 0x41a00000 0x41c00000 0x41e00000
   0x42000000 0x42200000 0x42400000 0x42600000 0x42800000 0x42a00000 0x42c00000 0x42e00000
   0x43000000 0x43200000 0x43400000 0x43600000 0x43800000 0x43a00000 0x43c00000 0x43e00000
   0x44000000 0x44200000 0x44400000 0x44600000 0x44800000 0x44a00000 0x44c00000 0x44e00000
   0x45000000 0x45200000 0x45400000 0x45600000 0x45800000 0x45a00000 0x45c00000 0x45e00000
   0x46000000 0x46200000 0x46400000 0x46600000 0x46800000 0x46a00000 0x46c00000 0x46e00000
   0x47000000 0x47200000 0x47400000 0x47600000 0x7f800000 0x7fc00000 0x7fc00000 0x7fc00000
   0x80000000 0xb7800000 0xb8000000 0xb8400000 0xb8800000 0xb8a00000 0xb8c00000 0xb8e00000
   0xb9000000 0xb9200000 0xb9400000 0xb9600000 0xb9800000 0xb9a00000 0xb9c00000 0xb9e00000
   0xba000000 0xba200000 0xba400000 0xba600000 0xba800000 0xbaa00000 0xbac00000 0xbae00000
   0xbb000000 0xbb200000 0xbb400000 0xbb600000 0xbb800000 0xbba00000 0xbbc00000 0xbbe00000
   0xbc000000 0xbc200000 0xbc400000 0xbc600000 0xbc800000 0xbca00000 0xbcc00000 0xbce00000
   0xbd000000 0xbd200000 0xbd400000 0xbd600000 0xbd800000 0xbda00000 0xbdc00000 0xbde00000
   0xbe000000 0xbe200000 0xbe400000 0xbe600000 0xbe800000 0xbea00000 0xbec00000 0xbee00000
   0xbf000000 0xbf200000 0xbf400000 0xbf600000 0xbf800000 0xbfa00000 0xbfc00000 0xbfe00000
   0xc0000000 0xc0200000 0xc0400000 0xc0600000 0xc0800000 0xc0a00000 0xc0c00000 0xc0e00000
   0xc1000000 0xc1200000 0xc1400000 0xc1600000 0xc1800000 0xc1a00000 0xc1c00000 0xc1e00000
   0xc2000000 0xc2200000 0xc2400000 0xc2600000 0xc2800000 0xc2a00000 0xc2c00000 0xc2e00000
   0xc3000000 0xc3200000 0xc3400000 0xc3600000 0xc3800000 0xc3a00000 0xc3c00000 0xc3e00000
   0xc4000000 0xc4200000 0xc4400000 0xc4600000 0xc4800000 0xc4a00000 0xc4c00000 0xc4e00000
   0xc5000000 0xc5200000 0xc5400000 0xc5600000 0xc5800000 0xc5a00000 0xc5c00000 0xc5e00000
   0xc6000000 0xc6200000 0xc6400000 0xc6600000 0xc6800000 0xc6a00000 0xc6c00000 0xc6e00000
   0xc7000000 0xc7200000 0xc7400000 0xc7600000 0xff800000 0xffc00000 0xffc00000 0xffc00000
  ))

;; ---- Arguments ----

;; Elements from the first to the last one of an r x c operand with stride ld, or -1 if ld is bad. The *_ws_len leaves
;; check r and c, so this is below 2^61.
(def- vf8-span ((r i64) (c i64) (ld i64)) -> i64
  (if (or (< ld c) (> ld 1073741824)) (return -1))
  (if (or (= r 0) (= c 0)) (return 0))
  (return (+ (* (- r 1) ld) c)))

;; Scale blocks along k: none for k = 0, one for bs = 0, else ceil(k / bs).
(def- vf8-blocks ((k i64) (bs i64)) -> i64
  (if (= k 0) (return 0))
  (if (= bs 0) (return 1))
  (return (sdiv (+ k (- bs 1)) bs)))

;; Workspace layout, from the first 64-byte boundary, in f64 elements unless noted:
;;   0 results of one 6 x 32 tile; 192 its newest partial sums; 384 the same as 4-byte lanes; 480 row scales;
;;   512 thirty-two ones; 544 exact INT8 totals; 736 column scales, 32 per block; then packed B; then packed A. A panel
;;   of INT8 B has 128 bytes for its column sums after each run of at most 65,536 steps.

;; Workspace bytes that the INT8 kernels need: 0 for empty work, or -1 for a dimension below 0 or above 2^30.
(def v512_w8a8_ws_len ((m i64) (n i64) (k i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (> m 1073741824) (> n 1073741824) (> k 1073741824)) (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (let ((k4 i64 (bit-and (+ k 3) -4)))
    (return (+ 6208 (+ (* (sar (+ n 31) 5) (+ (* k4 32) (* (sar (+ k4 65535) 16) 128))) (* k4 96))))))

;; Workspace bytes that the FP8 kernels need, with the same special values. bs is also limited to [0, 2^30].
(def v512_fp8_ws_len ((m i64) (n i64) (k i64) (bs i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (< bs 0) (> m 1073741824) (> n 1073741824) (> k 1073741824) (> bs 1073741824))
    (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (return (+ (+ 5952 (* (call-leaf vf8-blocks k bs) 256)) (* (* k (+ (bit-and (+ n 31) -32) 96)) 4))))

;; Returns 1 if the pn bytes at p and the qn bytes at q share an address. Addresses compare as unsigned.
(def- vf8-hit ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (return (if (and (> pn 0) (> qn 0) (u< p (+ q qn)) (u< q (+ p pn))) 1 0)))

;; Returns 1 if the n bytes at p run past the end of the address space.
(def- vf8-wraps ((p i64) (n i64)) -> i64
  (return (if (u< (+ p n) p) 1 0)))

;; Checks a whole call: 0 if it is valid, 1 if C or the workspace overlaps an input or each other, -1 if anything else
;; is wrong. need is the workspace size, or -1 if a dimension is bad. A negative bs means that the call has no scales.
(def- vf8-check ((m i64) (n i64) (k i64) (a i64) (lda i64) (b i64) (ldb i64) (sa i64) (sb i64) (bs i64) (c i64)
                 (ldc i64) (ws i64) (wl i64) (need i64)) -> i64
  ;; need comes from a *_ws_len leaf, so this also settles m, n, k and bs before any span or byte length multiplies them.
  (if (< need 0) (return -1))
  (let* ((an i64 (call-leaf vf8-span m k lda)) (bn i64 (call-leaf vf8-span k n ldb))
         (cn i64 (call-leaf vf8-span m n ldc)) (blocks i64 (if (< bs 0) 0 (call-leaf vf8-blocks k bs)))
         (sn i64 (* (* m blocks) 4)) (tn i64 (* (* n blocks) 4)))
    (if (or (< (bit-or (bit-or an bn) cn) 0) (< wl need)) (return -1))
    (if (or (= a 0) (= b 0) (= c 0) (= ws 0)) (return -1))
    (if (and (>= bs 0) (or (= sa 0) (= sb 0))) (return -1))
    (set! cn (* cn 4))
    (let ((wraps i64 (+ (+ (call-leaf vf8-wraps a an) (call-leaf vf8-wraps b bn))
                        (+ (call-leaf vf8-wraps c cn) (call-leaf vf8-wraps ws wl)))))
      (if (> (+ wraps (+ (call-leaf vf8-wraps sa sn) (call-leaf vf8-wraps sb tn))) 0) (return -1)))
    (let ((hits i64 (+ (+ (call-leaf vf8-hit c cn a an) (call-leaf vf8-hit c cn b bn))
                       (+ (call-leaf vf8-hit c cn sa sn) (call-leaf vf8-hit c cn sb tn))))
          (more i64 (+ (+ (call-leaf vf8-hit ws wl a an) (call-leaf vf8-hit ws wl b bn))
                       (+ (call-leaf vf8-hit ws wl sa sn) (call-leaf vf8-hit ws wl sb tn)))))
      (return (if (> (+ (+ hits more) (call-leaf vf8-hit c cn ws wl)) 0) 1 0)))))

;; Checks the operands of a scaled kernel without running it: 0 if they are valid and C and the workspace are clear of
;; every input and of each other, 1 if they overlap, -1 if another argument is bad. INT8 callers pass bs = 0. INT8 and
;; FP8 need different sizes, so wl is only checked as a range here. Each kernel also rejects a wl that is too short.
(def v512_fp8_check_overlap ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (< (call-leaf v512_fp8_ws_len m n k bs) 0) (return -1))
  (return (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs (ptr-addr c) ldc
                     (ptr-addr ws) wl 0)))

;; Vector path that the kernels take here: 2 with AVX-512 VNNI, 1 with only AVX-512F (FP8), 0 for SSE2.
(def v512_fp8_isa () -> i64
  (if (cpu-has-avx512-vnni) (return 2))
  (return (if (cpu-has-avx512) 1 0)))

;; ---- Typed views of an address ----

;; View as f64 elements.
(def- vf8-f64 ((p i64)) -> (values (ptr f64 mut) i64) (return (values p 0)))
;; View as f32 elements.
(def- vf8-f32 ((p i64)) -> (values (ptr f32 mut) i64) (return (values p 0)))
;; View as 32-bit words.
(def- vf8-u32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
;; View as 64-bit words.
(def- vf8-u64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
;; View as bytes.
(def- vf8-u8 ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))

;; ---- Shared tile steps ----

;; Adds one tile of partial sums at tl, less the offset sub, times its scales to the results at o. first = 1 starts
;; from 0. Rows scale by w[rs + row] and columns by w[cs + column].
(def- vf8-accum-512 ((w (ptr f64 mut)) (o i64) (tl i64) (sub f64) (rs i64) (cs i64) (first i64)
                       (rows i64)) -> i64
  (attrs avx512)
  (let ((r i64 0) (off f64x8 (v512-set1-f64 sub)))
    (while (< r rows)
      (let ((s f64x8 (v512-set1-f64 (ptr-load-f64 w (+ rs r)))) (q i64 0) (row i64 (* r 32)))
        (while (< q 32)
          (let ((x f64x8 (v512-mul-f64 (v512-sub-f64 (v512-loadu-f64 w (+ (+ tl row) q)) off)
                                       (v512-mul-f64 s (v512-loadu-f64 w (+ cs q)))))
                (acc f64x8 (v512-setzero-f64)))
            (if (= first 0) (set! acc (v512-loadu-f64 w (+ (+ o row) q))))
            (v512-storeu-f64! w (+ (+ o row) q) (v512-add-f64 acc x)))
          (set! q (+ q 8))))
      (set! r (+ r 1)))
    (return 0)))

;; Scalar form of vf8-accum-512, with the same operations per element.
(def- vf8-accum ((w (ptr f64 mut)) (o i64) (tl i64) (sub f64) (rs i64) (cs i64) (first i64)
                       (rows i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((s f64 (ptr-load-f64 w (+ rs r))) (q i64 0) (row i64 (* r 32)))
        (while (< q 32)
          (let ((x f64 (f64* (f64- (ptr-load-f64 w (+ (+ tl row) q)) sub) (f64* s (ptr-load-f64 w (+ cs q)))))
                (acc f64 0.0))
            (if (= first 0) (set! acc (ptr-load-f64 w (+ (+ o row) q))))
            (ptr-put-f64! w (+ (+ o row) q) (f64+ acc x)))
          (set! q (+ q 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Rounds the f64 results of a tile to its f32 lanes, four per store.
(def- vf8-narrow ((w (ptr f64)) (tl (ptr f32 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 32)))
    (while (< i e)
      (let ((a v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w i))))
            (b v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 1)))))
            (c v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 2)))))
            (d v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 3))))))
        (ptr-put-v128! tl i (v128-unpacklo-f64 (v128-unpacklo-f32 a b) (v128-unpacklo-f32 c d))))
      (set! i (+ i 4)))
    (return 0)))

;; Stores the mr x nr corner of a tile of 4-byte lanes in C at co. Bit j of the mask is column j, and a store uses only
;; the low 16 bits of its mask.
(def- vf8-store-512 ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64)) -> i64
  (attrs avx512)
  (let ((r i64 0) (mask i64 (- (shl 1 nr) 1)))
    (while (< r mr)
      (let ((d i64 (+ co (* r ldc))))
        (v512-mask-storeu-f32! mask c d (v512-loadu-f32 tl (* r 32)))
        (v512-mask-storeu-f32! (shr mask 16) c (+ d 16) (v512-loadu-f32 tl (+ (* r 32) 16))))
      (set! r (+ r 1)))
    (return 0)))

;; Scalar form of vf8-store-512.
(def- vf8-store ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64)) -> i64
  (let ((r i64 0))
    (while (< r mr)
      (let ((j i64 0) (d i64 (+ co (* r ldc))))
        (while (< j nr)
          (ptr-put-f32! c (+ d j) (ptr-load-f32 tl (+ (* r 32) j)))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Stores a finished tile on the path that the CPU has.
(def- vf8-emit ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64)) -> i64
  (if (cpu-has-avx512)
    (call-leaf vf8-store-512 tl c co ldc mr nr)
    (call-leaf vf8-store tl c co ldc mr nr))
  (return 0))

;; Accumulates a tile on the path that the CPU has.
(def- vf8-add ((w (ptr f64 mut)) (o i64) (tl i64) (sub f64) (rs i64) (cs i64) (first i64)
                       (rows i64)) -> i64
  (if (cpu-has-avx512)
    (call-leaf vf8-accum-512 w o tl sub rs cs first rows)
    (call-leaf vf8-accum w o tl sub rs cs first rows))
  (return 0))

;; Widens count scales, step elements apart, to f64 at d and fills up to `fill` elements with the first one.
(def- vf8-scales ((w (ptr f64 mut)) (d i64) (s (ptr f32)) (so i64) (step i64) (count i64) (fill i64)) -> i64
  (let ((i i64 0))
    (while (< i fill)
      (ptr-put-f64! w (+ d i) (f32->f64 (ptr-load-f32 s (+ so (* (if (< i count) i 0) step)))))
      (set! i (+ i 1)))
    (return 0)))

;; Stores zeros in an m x n matrix C.
(def- vf8-clear ((c (ptr f32 mut)) (ldc i64) (m i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let* ((j i64 (* i ldc)) (e i64 (+ j n)))
        (while (< j e)
          (ptr-put-f32! c j 0.0)
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))

;; ---- INT8: packing ----

;; Packs an INT8 column panel in groups of four depth steps: byte 4 * column + step of a 128-byte group. Missing steps
;; are zero, and missing columns repeat the first one.
(def- w8-pack-b ((d (ptr u8 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (let-mv ((dw (ptr u32 mut)) (z i64)) (call-leaf vf8-u32 (ptr-addr d))
    (let ((p i64 0))
      (while (< p kc)
        (if (and (= nr 32) (<= p (- kc 4)))
          (let ((v i64 0) (s i64 (+ bo (* p ldb))))
            (while (< v 2)
              (let* ((q i64 (+ s (* v 16))) (e i64 (+ (+ o (* p 32)) (* v 64)))
                     (r0 v128 (ptr-load-v128 b q)) (r1 v128 (ptr-load-v128 b (+ q ldb)))
                     (r2 v128 (ptr-load-v128 b (+ q (* 2 ldb)))) (r3 v128 (ptr-load-v128 b (+ q (* 3 ldb))))
                     (l0 v128 (v128-unpacklo-u8 r0 r1)) (h0 v128 (v128-unpackhi-u8 r0 r1))
                     (l1 v128 (v128-unpacklo-u8 r2 r3)) (h1 v128 (v128-unpackhi-u8 r2 r3)))
                (ptr-put-v128! d e (v128-unpacklo-i16 l0 l1))
                (ptr-put-v128! d (+ e 16) (v128-unpackhi-i16 l0 l1))
                (ptr-put-v128! d (+ e 32) (v128-unpacklo-i16 h0 h1))
                (ptr-put-v128! d (+ e 48) (v128-unpackhi-i16 h0 h1)))
              (set! v (+ v 1))))
          (let ((j i64 0) (first i64 0) (e i64 (+ (sar o 2) (* p 8))) (s i64 (+ bo (* p ldb)))
                (steps i64 (if (< (- kc p) 4) (- kc p) 4)))
            (while (< j nr)
              (let ((x i64 0) (q i64 (- steps 1)))
                (while (>= q 0)
                  (set! x (bit-or (shl x 8) (ptr-load-u8 b (+ (+ s j) (* q ldb)))))
                  (set! q (- q 1)))
                (if (= j 0) (set! first x))
                (ptr-put-u32! dw (+ e j) x))
              (set! j (+ j 1)))
            (while (< j 32)
              (ptr-put-u32! dw (+ e j) first)
              (set! j (+ j 1)))))
        (set! p (+ p 4)))
      (return 0))))

;; Stores 128 * sum(b) modulo 2^32 for each column of g packed groups at o right after them.
(def- w8-sums-512 ((d (ptr u8 mut)) (o i64) (g i64)) -> i64
  (attrs avx512-vnni)
  (let* ((s0 i32x16 (v512-setzero-i512)) (s1 i32x16 (v512-setzero-i512)) (x i32x16 (v512-set1-i32 -2139062144))
         (i i64 o) (e i64 (+ o (* g 128))))
    (while (< i e)
      (set! s0 (v512-dpbusd-i32 s0 x (v512-loadu-i512 d i)))
      (set! s1 (v512-dpbusd-i32 s1 x (v512-loadu-i512 d (+ i 64))))
      (set! i (+ i 128)))
    (v512-storeu-i512! d e s0)
    (v512-storeu-i512! d (+ e 64) s1)
    (return 0)))

;; Packs row r of an A tile: word 6 * group + r holds four bytes of the row, each XORed with one byte of flip.
(def- w8-pack-a ((d (ptr u32 mut)) (o i64) (words (ptr u32)) (row (ptr u8)) (k i64) (flip i64)) -> i64
  (let ((g i64 0) (full i64 (sar k 2)))
    (while (< g full)
      (ptr-put-u32! d (+ o (* g 6)) (bit-xor (ptr-load-u32 words g) flip))
      (set! g (+ g 1)))
    (if (< (* full 4) k)
      (let ((x i64 0) (p i64 (- k 1)))
        (while (>= p (* full 4))
          (set! x (+ (shl x 8) (ptr-load-u8 row p)))
          (set! p (- p 1)))
        (ptr-put-u32! d (+ o (* full 6)) (bit-xor x flip))))
    (return 0)))

;; ---- INT8: tiles ----

;; Exact 6 x 32 tile of signed sums over g groups: packed A words at ao, packed B at bo with its column sums after it. A
;; is read in pairs of rows, and pairs from row mr on repeat the first one.
(def- w8-tile-512 ((tl (ptr u32 mut)) (a (ptr u64)) (ao i64) (b (ptr u8)) (bo i64) (g i64) (mr i64)) -> i64
  (attrs avx512-vnni)
  (let* ((z i32x16 (v512-setzero-i512)) (c00 i32x16 z) (c01 i32x16 z) (c10 i32x16 z) (c11 i32x16 z) (c20 i32x16 z)
         (c21 i32x16 z) (c30 i32x16 z) (c31 i32x16 z) (c40 i32x16 z) (c41 i32x16 z) (c50 i32x16 z) (c51 i32x16 z)
         (i i64 0) (e i64 (+ bo (* g 128))) (p1 i64 (if (> mr 2) 1 0)) (p2 i64 (if (> mr 4) 2 0)))
    (while (< i g)
      (let* ((p i64 (+ ao (* i 3))) (q i64 (+ bo (* i 128)))
             (b0 i32x16 (v512-loadu-i512 b q)) (b1 i32x16 (v512-loadu-i512 b (+ q 64)))
             (y0 i64 (ptr-load-u64 a p)) (y1 i64 (ptr-load-u64 a (+ p p1))) (y2 i64 (ptr-load-u64 a (+ p p2))))
        (let ((x i32x16 (v512-set1-i32 y0)))
          (set! c00 (v512-dpbusd-i32 c00 x b0))
          (set! c01 (v512-dpbusd-i32 c01 x b1)))
        (let ((x i32x16 (v512-set1-i32 (shr y0 32))))
          (set! c10 (v512-dpbusd-i32 c10 x b0))
          (set! c11 (v512-dpbusd-i32 c11 x b1)))
        (let ((x i32x16 (v512-set1-i32 y1)))
          (set! c20 (v512-dpbusd-i32 c20 x b0))
          (set! c21 (v512-dpbusd-i32 c21 x b1)))
        (let ((x i32x16 (v512-set1-i32 (shr y1 32))))
          (set! c30 (v512-dpbusd-i32 c30 x b0))
          (set! c31 (v512-dpbusd-i32 c31 x b1)))
        (let ((x i32x16 (v512-set1-i32 y2)))
          (set! c40 (v512-dpbusd-i32 c40 x b0))
          (set! c41 (v512-dpbusd-i32 c41 x b1)))
        (let ((x i32x16 (v512-set1-i32 (shr y2 32))))
          (set! c50 (v512-dpbusd-i32 c50 x b0))
          (set! c51 (v512-dpbusd-i32 c51 x b1))))
      (set! i (+ i 1)))
    (let ((s0 i32x16 (v512-loadu-i512 b e)) (s1 i32x16 (v512-loadu-i512 b (+ e 64))))
      (v512-storeu-i512! tl 0 (v512-sub-i32 c00 s0))
      (v512-storeu-i512! tl 16 (v512-sub-i32 c01 s1))
      (v512-storeu-i512! tl 32 (v512-sub-i32 c10 s0))
      (v512-storeu-i512! tl 48 (v512-sub-i32 c11 s1))
      (v512-storeu-i512! tl 64 (v512-sub-i32 c20 s0))
      (v512-storeu-i512! tl 80 (v512-sub-i32 c21 s1))
      (v512-storeu-i512! tl 96 (v512-sub-i32 c30 s0))
      (v512-storeu-i512! tl 112 (v512-sub-i32 c31 s1))
      (v512-storeu-i512! tl 128 (v512-sub-i32 c40 s0))
      (v512-storeu-i512! tl 144 (v512-sub-i32 c41 s1))
      (v512-storeu-i512! tl 160 (v512-sub-i32 c50 s0))
      (v512-storeu-i512! tl 176 (v512-sub-i32 c51 s1)))
    (return 0)))

;; SSE2 form of w8-tile-512 over the workspace bytes, for A words that still hold signed bytes. Computes `rows` rows.
(def- w8-tile ((w (ptr u8 mut)) (a (ptr u32)) (ao i64) (bo i64) (g i64) (rows i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0))
        (while (< j 32)
          (let ((s0 v128 (v128-splat-i32 0)) (s1 v128 (v128-splat-i32 0)) (i i64 0))
            (while (< i g)
              (let ((x v128 (v128-splat-i32 (ptr-load-u32 a (+ (+ ao r) (* i 6)))))
                    (q i64 (+ (+ bo (* i 128)) (* j 4))))
                (set! s0 (v128-sdot-i8->i32 s0 x (ptr-load-v128 w q)))
                (set! s1 (v128-sdot-i8->i32 s1 x (ptr-load-v128 w (+ q 16)))))
              (set! i (+ i 1)))
            (let ((d i64 (+ 3072 (* (+ (* r 32) j) 4))))
              (ptr-put-v128! w d s0)
              (ptr-put-v128! w (+ d 16) s1)))
          (set! j (+ j 8))))
      (set! r (+ r 1)))
    (return 0)))

;; Turns the INT32 lanes of a tile into f64 values that are 2^52 + 2^31 too large. Flipping the sign bit gives
;; lane + 2^31 as an unsigned word, which goes under the exponent word of 2^52. sign is built from bytes for its type.
(def- w8-bias ((w (ptr u8 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 128)) (top v128 (v128-splat-i32 1127219200))
        (sign v128 (v128-unpacklo-u8 (v128-splat-u8 0) (v128-splat-i16 32768))))
    (while (< i e)
      (let ((x v128 (v128-u8x16-xor (ptr-load-v128 w (+ 3072 i)) sign)))
        (ptr-put-v128! w (+ 1536 (* i 2)) (v128-unpacklo-i32 x top))
        (ptr-put-v128! w (+ 1552 (* i 2)) (v128-unpackhi-i32 x top)))
      (set! i (+ i 16)))
    (return 0)))

;; Computes one tile of C over k4 depth steps, a multiple of 4. The f32 result runs in chunks of 65,536 steps, whose
;; INT32 sums cannot overflow and whose f64 total is exact. The INT32 result takes all steps at once.
(def- w8-cell ((w (ptr f64 mut)) (tl (ptr f32 mut)) (tw (ptr u32 mut)) (aw (ptr u32)) (aq (ptr u64)) (ao i64)
               (b (ptr u8 mut)) (bo i64) (k4 i64) (raw i64) (mr i64)) -> i64
  (let ((left i64 (sar k4 2)) (cap i64 (if (= raw 1) (sar k4 2) 16384)) (first i64 1))
    (while (> left 0)
      (let ((g i64 (if (< left cap) left cap)))
        (if (cpu-has-avx512-vnni)
          (call-leaf w8-tile-512 tw aq (sar ao 1) b bo g mr)
          (call-leaf w8-tile b aw ao bo g mr))
        (if (= raw 1) (return 0))
        (call-leaf w8-bias b mr)
        (set! left (- left g))
        (if (and (= left 0) (= first 1))
          (progn
            (call-leaf vf8-add w 0 192 4503601774854144.0 480 736 1 mr)
            (call-leaf vf8-narrow w tl mr)
            (return 0)))
        (call-leaf vf8-add w 544 192 4503601774854144.0 512 512 first mr)
        (set! first 0)
        (set! ao (+ ao (* g 6)))
        (set! bo (+ bo (+ (* g 128) 128)))))
    (call-leaf vf8-add w 0 544 0.0 480 736 1 mr)
    (call-leaf vf8-narrow w tl mr)
    (return 0)))

;; Runs a checked INT8 call on the 64-byte aligned workspace at ws. raw = 1 stores INT32 sums and ignores the scales.
(def- w8-run ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
              (raw i64) (c (ptr f32 mut)) (ldc i64) (ws i64)) -> i64
  (let-mv ((w (ptr f64 mut)) (z0 i64)) (call-leaf vf8-f64 ws)
    (let-mv ((tl (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 (+ ws 3072))
      (let-mv ((tw (ptr u32 mut)) (z2 i64)) (call-leaf vf8-u32 (+ ws 3072))
        (let-mv ((wb (ptr u8 mut)) (z3 i64)) (call-leaf vf8-u8 ws)
          (let* ((k4 i64 (bit-and (+ k 3) -4)) (cap i64 (if (= raw 1) k4 65536)) (j i64 0) (ic i64 0) (pb i64 6144)
                 (flip i64 (if (cpu-has-avx512-vnni) 2155905152 0))
                 (ps i64 (+ (* k4 32) (* (sar (+ k4 65535) 16) 128)))
                 (pa i64 (+ pb (* (sar (+ n 31) 5) ps))))
            (while (< j 32)
              (ptr-put-f64! w (+ 512 j) 1.0)
              (set! j (+ j 1)))
            (set! j 0)
            (while (< j n)
              (let ((p i64 0) (o i64 (+ pb (* (sar j 5) ps))))
                (while (< p k)
                  (let ((kc i64 (if (< (- k p) cap) (- k p) cap)))
                    (call-leaf w8-pack-b wb o b (+ (* p ldb) j) ldb (if (< (- n j) 32) (- n j) 32) kc)
                    (if (cpu-has-avx512-vnni) (call-leaf w8-sums-512 wb o (sar (+ kc 3) 2)))
                    ;; Only a run of 65,536 steps has another one after it, 65,536 * 32 + 128 bytes further on.
                    (set! o (+ o 2097280))
                    (set! p (+ p kc)))))
              (set! j (+ j 32)))
            (while (< ic m)
              (let ((mc i64 (if (< (- m ic) 96) (- m ic) 96)) (i i64 0))
                (let-mv ((aw (ptr u32 mut)) (z4 i64)) (call-leaf vf8-u32 (+ ws pa))
                  (let-mv ((aq (ptr u64 mut)) (z7 i64)) (call-leaf vf8-u64 (+ ws pa))
                    (while (< i (bit-and (+ mc 1) -2))
                      (let ((row i64 (+ (ptr-addr a) (* (+ ic (if (< i mc) i (- mc 1))) lda))) (q i64 (sdiv i 6)))
                        (let-mv ((rw (ptr u32 mut)) (z5 i64)) (call-leaf vf8-u32 row)
                          (let-mv ((rb (ptr u8 mut)) (z6 i64)) (call-leaf vf8-u8 row)
                            (call-leaf w8-pack-a aw (+ (* (* q 6) (sar k4 2)) (- i (* q 6))) rw rb k flip))))
                      (set! i (+ i 1)))
                    (set! j 0)
                    (while (< j n)
                      (let ((nr i64 (if (< (- n j) 32) (- n j) 32)))
                        (if (= raw 0) (call-leaf vf8-scales w 736 sb j 1 nr 32))
                        (set! i 0)
                        (while (< i mc)
                          (let ((mr i64 (if (< (- mc i) 6) (- mc i) 6)))
                            (if (= raw 0) (call-leaf vf8-scales w 480 sa (+ ic i) 1 mr mr))
                            (call-leaf w8-cell w tl tw aw aq (* i (sar k4 2)) wb (+ pb (* (sar j 5) ps)) k4 raw mr)
                            (call-leaf vf8-emit tl c (+ (* (+ ic i) ldc) j) ldc mr nr))
                          (set! i (+ i 6))))
                      (set! j (+ j 32))))))
              (set! ic (+ ic 96)))
            (return 0)))))))

;; C = A * B in exact INT32 for signed INT8 A and B. k is at most 131,071.
(def v512_w8a8_gemm_i32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                         (c (ptr u32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (or (> k 131071)
        (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb 0 0 -1 (ptr-addr c) ldc (ptr-addr ws) wl
                       (call-leaf v512_w8a8_ws_len m n k))
            0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (let-mv ((cf (ptr f32 mut)) (z0 i64)) (call-leaf vf8-f32 (ptr-addr c))
    (if (= k 0) (return (call-leaf vf8-clear cf ldc m n)))
    ;; The scales are not read; the workspace stands in for them.
    (let-mv ((s (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 (ptr-addr ws))
      (return (call-leaf w8-run m n k a lda b ldb s s 1 cf ldc (bit-and (+ (ptr-addr ws) 63) -64))))))

;; C[i][j] = f32(f64(sum) * (sa[i] * sb[j])) for signed INT8 A and B, where sum is the exact dot product.
(def v512_w8a8_gemm_i8 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                        (sa (ptr f32)) (sb (ptr f32)) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) 0 (ptr-addr c) ldc
                     (ptr-addr ws) wl (call-leaf v512_w8a8_ws_len m n k))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf w8-run m n k a lda b ldb sa sb 0 c ldc (bit-and (+ (ptr-addr ws) 63) -64))))

;; ---- FP8 ----

;; Decodes k rows of a full FP8 column panel to f32, 32 per row, eight bytes per load. b is the address of its first
;; byte, o counts pairs of f32 and base selects the table half.
(def- fp8-pack-b32 ((d (ptr u64 mut)) (o i64) (b i64) (ldb i64) (k i64) (base i64)) -> i64
  (let ((p i64 0) (h i64 (bit-and base 256)))
    (while (< p k)
      (let-mv ((s (ptr u64 mut)) (z i64)) (call-leaf vf8-u64 (+ b (* p ldb)))
        (let ((q i64 0))
          (while (< q 4)
            (let ((x i64 (ptr-load-u64 s q)) (e i64 (+ (+ o (* p 16)) (* q 4))))
              (ptr-put-u64! d e
                (bit-or (table-ref Vf8Decode (+ h (bit-and x 255)))
                  (shl (table-ref Vf8Decode (+ h (bit-and (shr x 8) 255))) 32)))
              (ptr-put-u64! d (+ e 1)
                (bit-or (table-ref Vf8Decode (+ h (bit-and (shr x 16) 255)))
                  (shl (table-ref Vf8Decode (+ h (bit-and (shr x 24) 255))) 32)))
              (ptr-put-u64! d (+ e 2)
                (bit-or (table-ref Vf8Decode (+ h (bit-and (shr x 32) 255)))
                  (shl (table-ref Vf8Decode (+ h (bit-and (shr x 40) 255))) 32)))
              (ptr-put-u64! d (+ e 3)
                (bit-or (table-ref Vf8Decode (+ h (bit-and (shr x 48) 255)))
                  (shl (table-ref Vf8Decode (+ h (bit-and (shr x 56) 255))) 32))))
            (set! q (+ q 1)))))
      (set! p (+ p 1)))
    (return 0)))

;; Decodes k rows of the last FP8 column panel, which has nr columns, and fills each row up to 32 with its first value.
(def- fp8-pack-b ((d (ptr u32 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (k i64) (base i64)) -> i64
  (let ((p i64 0) (h i64 (bit-and base 256)))
    (while (< p k)
      (let* ((j i64 1) (s i64 (+ bo (* p ldb))) (e i64 (+ o (* p 32)))
             (first i64 (table-ref Vf8Decode (+ h (ptr-load-u8 b s)))))
        (ptr-put-u32! d e first)
        (while (< j nr)
          (ptr-put-u32! d (+ e j) (table-ref Vf8Decode (+ h (ptr-load-u8 b (+ s j)))))
          (set! j (+ j 1)))
        (while (< j 32)
          (ptr-put-u32! d (+ e j) first)
          (set! j (+ j 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Decodes one row of A, given as words and as bytes, to every sixth f32 from o.
(def- fp8-pack-a ((d (ptr u32 mut)) (o i64) (words (ptr u64)) (row (ptr u8)) (k i64) (base i64)) -> i64
  (let ((p i64 0) (h i64 (bit-and base 256)) (full i64 (bit-and k -8)))
    (while (< p full)
      (let ((x i64 (ptr-load-u64 words (sar p 3))) (e i64 (+ o (* p 6))))
        (ptr-put-u32! d e (table-ref Vf8Decode (+ h (bit-and x 255))))
        (ptr-put-u32! d (+ e 6) (table-ref Vf8Decode (+ h (bit-and (shr x 8) 255))))
        (ptr-put-u32! d (+ e 12) (table-ref Vf8Decode (+ h (bit-and (shr x 16) 255))))
        (ptr-put-u32! d (+ e 18) (table-ref Vf8Decode (+ h (bit-and (shr x 24) 255))))
        (ptr-put-u32! d (+ e 24) (table-ref Vf8Decode (+ h (bit-and (shr x 32) 255))))
        (ptr-put-u32! d (+ e 30) (table-ref Vf8Decode (+ h (bit-and (shr x 40) 255))))
        (ptr-put-u32! d (+ e 36) (table-ref Vf8Decode (+ h (bit-and (shr x 48) 255))))
        (ptr-put-u32! d (+ e 42) (table-ref Vf8Decode (+ h (bit-and (shr x 56) 255)))))
      (set! p (+ p 8)))
    (while (< p k)
      (ptr-put-u32! d (+ o (* p 6)) (table-ref Vf8Decode (+ h (ptr-load-u8 row p))))
      (set! p (+ p 1)))
    (return 0)))

;; 6 x 32 tile of f32 sums over kc decoded steps. A is read as words: a scalar f32 load keeps the upper lanes of its
;; register, so six of them in a row would wait for each other. Pairs of rows from row mr on repeat the first pair.
(def- fp8-tile-512 ((tl (ptr f32 mut)) (a (ptr u64)) (ao i64) (w (ptr f32)) (bo i64) (kc i64) (mr i64)) -> i64
  (attrs avx512)
  (let* ((z f32x16 (v512-setzero-f32)) (c00 f32x16 z) (c01 f32x16 z) (c10 f32x16 z) (c11 f32x16 z) (c20 f32x16 z)
         (c21 f32x16 z) (c30 f32x16 z) (c31 f32x16 z) (c40 f32x16 z) (c41 f32x16 z) (c50 f32x16 z) (c51 f32x16 z)
         (i i64 0) (p1 i64 (if (> mr 2) 1 0)) (p2 i64 (if (> mr 4) 2 0)))
    (while (< i kc)
      (let* ((p i64 (+ ao (* i 3))) (q i64 (+ bo (* i 32)))
             (b0 f32x16 (v512-loadu-f32 w q)) (b1 f32x16 (v512-loadu-f32 w (+ q 16)))
             (y0 i64 (ptr-load-u64 a p)) (y1 i64 (ptr-load-u64 a (+ p p1))) (y2 i64 (ptr-load-u64 a (+ p p2))))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 y0))))
          (set! c00 (v512-fmadd-f32 x b0 c00))
          (set! c01 (v512-fmadd-f32 x b1 c01)))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr y0 32)))))
          (set! c10 (v512-fmadd-f32 x b0 c10))
          (set! c11 (v512-fmadd-f32 x b1 c11)))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 y1))))
          (set! c20 (v512-fmadd-f32 x b0 c20))
          (set! c21 (v512-fmadd-f32 x b1 c21)))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr y1 32)))))
          (set! c30 (v512-fmadd-f32 x b0 c30))
          (set! c31 (v512-fmadd-f32 x b1 c31)))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 y2))))
          (set! c40 (v512-fmadd-f32 x b0 c40))
          (set! c41 (v512-fmadd-f32 x b1 c41)))
        (let ((x f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr y2 32)))))
          (set! c50 (v512-fmadd-f32 x b0 c50))
          (set! c51 (v512-fmadd-f32 x b1 c51))))
      (set! i (+ i 1)))
    (v512-storeu-f32! tl 0 c00)
    (v512-storeu-f32! tl 16 c01)
    (v512-storeu-f32! tl 32 c10)
    (v512-storeu-f32! tl 48 c11)
    (v512-storeu-f32! tl 64 c20)
    (v512-storeu-f32! tl 80 c21)
    (v512-storeu-f32! tl 96 c30)
    (v512-storeu-f32! tl 112 c31)
    (v512-storeu-f32! tl 128 c40)
    (v512-storeu-f32! tl 144 c41)
    (v512-storeu-f32! tl 160 c50)
    (v512-storeu-f32! tl 176 c51)
    (return 0)))

;; SSE2 form of fp8-tile-512. Every product is exact, so a multiply and an add give the bits of the fused step.
(def- fp8-tile ((tl (ptr f32 mut)) (w (ptr f32)) (ao i64) (bo i64) (kc i64) (rows i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0))
        (while (< j 32)
          (let* ((z v128 (v128-splat-f32 0.0)) (s0 v128 z) (s1 v128 z) (s2 v128 z) (s3 v128 z) (i i64 0))
            (while (< i kc)
              (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ (+ ao r) (* i 6))))) (q i64 (+ (+ bo j) (* i 32))))
                (set! s0 (v128-fma-f32 s0 x (ptr-load-v128 w q)))
                (set! s1 (v128-fma-f32 s1 x (ptr-load-v128 w (+ q 4))))
                (set! s2 (v128-fma-f32 s2 x (ptr-load-v128 w (+ q 8))))
                (set! s3 (v128-fma-f32 s3 x (ptr-load-v128 w (+ q 12)))))
              (set! i (+ i 1)))
            (let ((d i64 (+ (* r 32) j)))
              (ptr-put-v128! tl d s0)
              (ptr-put-v128! tl (+ d 4) s1)
              (ptr-put-v128! tl (+ d 8) s2)
              (ptr-put-v128! tl (+ d 12) s3)))
          (set! j (+ j 16))))
      (set! r (+ r 1)))
    (return 0)))

;; Widens the f32 sums of a tile to the f64 partial sums, two per store.
(def- fp8-widen ((tl (ptr f32)) (w (ptr f64 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 32)))
    (while (< i e)
      (let* ((x v128 (ptr-load-v128 tl i))
             (a v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 0))))
             (b v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 1))))
             (c v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 2))))
             (d v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 3)))))
        (ptr-put-v128! w (+ 192 i) (v128-unpacklo-f64 a b))
        (ptr-put-v128! w (+ 194 i) (v128-unpacklo-f64 c d)))
      (set! i (+ i 4)))
    (return 0)))

;; Computes one tile of C over k steps. A run of f32 sums ends after 256 steps and at every scale block boundary. so is
;; the first scale of the tile's top row, and rows are `blocks` scales apart.
(def- fp8-cell ((w (ptr f64 mut)) (tl (ptr f32 mut)) (wq (ptr u64)) (wf (ptr f32)) (ao i64) (bo i64) (k i64) (bs i64)
                (blocks i64) (sa (ptr f32)) (so i64) (mr i64)) -> i64
  (let ((p i64 0) (blk i64 0) (stop i64 (if (and (> bs 0) (< bs k)) bs k)))
    (while (< p k)
      (let ((kc i64 (if (< (- stop p) 256) (- stop p) 256)))
        (if (cpu-has-avx512)
          (call-leaf fp8-tile-512 tl wq (+ (sar ao 1) (* p 3)) wf (+ bo (* p 32)) kc mr)
          (call-leaf fp8-tile tl wf (+ ao (* p 6)) (+ bo (* p 32)) kc mr))
        (call-leaf fp8-widen tl w mr)
        (call-leaf vf8-scales w 480 sa (+ so blk) blocks mr mr)
        (call-leaf vf8-add w 0 192 0.0 480 (+ 736 (* blk 32)) (if (= p 0) 1 0) mr)
        (set! p (+ p kc))
        (if (= p stop)
          (progn
            (set! blk (+ blk 1))
            (set! stop (if (< (- k p) bs) k (+ p bs)))))))
    (return (call-leaf vf8-narrow w tl mr))))

;; Runs a checked FP8 call on the 64-byte aligned workspace at ws.
(def- fp8-run ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
               (bs i64) (c (ptr f32 mut)) (ldc i64) (ws i64) (base i64)) -> i64
  (let-mv ((w (ptr f64 mut)) (z0 i64)) (call-leaf vf8-f64 ws)
    (let-mv ((wf (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 ws)
      (let-mv ((tl (ptr f32 mut)) (z2 i64)) (call-leaf vf8-f32 (+ ws 3072))
        (let-mv ((wi (ptr u32 mut)) (z3 i64)) (call-leaf vf8-u32 ws)
          (let-mv ((wq (ptr u64 mut)) (z4 i64)) (call-leaf vf8-u64 ws)
            (let* ((blocks i64 (call-leaf vf8-blocks k bs)) (pb i64 (+ 1472 (* blocks 64))) (j i64 0) (ic i64 0)
                   (pa i64 (+ pb (* k (bit-and (+ n 31) -32)))))
              (while (< j n)
                (if (>= (- n j) 32)
                  (call-leaf fp8-pack-b32 wq (sar (+ pb (* j k)) 1) (+ (ptr-addr b) j) ldb k base)
                  (call-leaf fp8-pack-b wi (+ pb (* j k)) b j ldb (- n j) k base))
                (set! j (+ j 32)))
              (while (< ic m)
                (let ((mc i64 (if (< (- m ic) 96) (- m ic) 96)) (i i64 0))
                  (while (< i (bit-and (+ mc 1) -2))
                    (let ((q i64 (* (sdiv i 6) 6)) (row i64 (+ (ptr-addr a) (* (+ ic (if (< i mc) i (- mc 1))) lda))))
                      (let-mv ((rq (ptr u64 mut)) (z5 i64)) (call-leaf vf8-u64 row)
                        (let-mv ((rb (ptr u8 mut)) (z6 i64)) (call-leaf vf8-u8 row)
                          (call-leaf fp8-pack-a wi (+ pa (+ (* q k) (- i q))) rq rb k base))))
                    (set! i (+ i 1)))
                  (set! j 0)
                  (while (< j n)
                    (let ((nr i64 (if (< (- n j) 32) (- n j) 32)) (blk i64 0))
                      (while (< blk blocks)
                        (call-leaf vf8-scales w (+ 736 (* blk 32)) sb (+ (* j blocks) blk) blocks nr 32)
                        (set! blk (+ blk 1)))
                      (set! i 0)
                      (while (< i mc)
                        (let ((mr i64 (if (< (- mc i) 6) (- mc i) 6)))
                          (call-leaf fp8-cell w tl wq wf (+ pa (* i k)) (+ pb (* j k)) k bs blocks sa
                                     (* (+ ic i) blocks) mr)
                          (call-leaf vf8-emit tl c (+ (* (+ ic i) ldc) j) ldc mr nr))
                        (set! i (+ i 6))))
                    (set! j (+ j 32))))
                (set! ic (+ ic 96)))
              (return 0))))))))

;; Checks and runs an FP8 call. base is 0 for E4M3 and 256 for E5M2.
(def- fp8-gemm ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
                (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64) (base i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs (ptr-addr c) ldc
                     (ptr-addr ws) wl (call-leaf v512_fp8_ws_len m n k bs))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf fp8-run m n k a lda b ldb sa sb bs c ldc (bit-and (+ (ptr-addr ws) 63) -64) base)))

;; C = A * B for E4M3FN A and B with scales. Each element is the f64 sum over the scale blocks of
;; (sum of a * b in the block) * (sa * sb), rounded to f32 once.
(def v512_fp8_e4m3_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl 0)))

;; v512_fp8_e4m3_gemm_f32 for E5M2 A and B, whose infinities and NaNs follow IEEE rules.
(def v512_fp8_e5m2_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl 256)))
