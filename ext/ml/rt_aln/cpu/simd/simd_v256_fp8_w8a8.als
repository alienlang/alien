;;; ext/ml/rt_aln/cpu/simd/simd_v256_fp8_w8a8.als -- AVX2+FMA3 INT8 and FP8 GEMM kernels of the Pure-Alien runtime
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no allocation, no libc, no static-mut/atomics, and zero external symbols
;;; (`nm -u` is empty on both x86-64-linux and x86-64-none). Build with:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v256_fp8_w8a8.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_fp8_w8a8.o
;;;
;;; Row-major C = A * B, with A m x k, B k x n and one byte per element of A and B:
;;;   - v256_w8a8_gemm_i32: signed INT8 inputs, exact INT32 sums. k is at most 131,071, so no sum can overflow.
;;;   - v256_w8a8_gemm_i8: signed INT8 inputs, C[i][j] = f32(f64(sum) * (sa[i] * sb[j])). The sum is exact for every k.
;;;   - v256_fp8_e4m3_gemm_f32 and v256_fp8_e5m2_gemm_f32: OCP FP8 inputs, with an optional scale per block of K.
;;;
;;; Dispatch and environment requirements:
;;;   - Call `v256_fp8_w8a8_init(off)` once before using the kernels. With off = 0, native dispatch requires
;;;     AVX2 + FMA + F16C (probed via `(cpu-features-init! off)` and gated on `(cpu-has-avx2-fma)`).
;;;   - Any nonzero off (conventionally when `ALIEN_NO_AVX2` is set to any non-empty value) disables AVX2 and forces
;;;     the scalar/SSE2 fallback path.
;;;   - Short dimensions (n < 8 or k < 8) route directly to the scalar/SSE2 path so wide execution never regresses
;;;     below scalar on small shapes. An FP8 tile with one row (m = 1, or the last row for m mod 6 = 1) uses the SSE2
;;;     tile: the 6-row AVX2 tile computes six rows for it and was slower. Partial C column tails (< 8) use scalar stores after `vzeroupper`.
;;;   - Requires IEEE-754 default MXCSR state: FTZ/DAZ off and round-to-nearest-even (RNE).
;;;
;;; Numerics and floating-point exceptions:
;;;   - INT8: inputs are packed as signed 16-bit depth pairs and multiplied with `vpmaddwd` (`v256-madd-i16->i32`).
;;;     Unlike `vpmaddubsw`, `vpmaddwd` produces 32-bit intermediate sums and never saturates even on (-128)*(-128)
;;;     pairs, with zero column-sum bias subtraction. `gemm_i8` runs in chunks of at most 65,536 steps (max chunk sum
;;;     magnitude 2^30 < 2^31 - 1) and accumulates exact f64 totals before scaling and rounding to f32 once.
;;;   - FP8: decoding is exact and every f32 product is exact (at most 4 significand bits), so FMA equals mul+add
;;;     for every result that isn't NaN. With NaN or infinite inputs the AVX2 and SSE2 tiles can give NaNs of different
;;;     sign, also in rows of one call, and 0 * Inf after a NaN in the same run raises INVALID only in the SSE2 tile.
;;;     Runs of at most 256 steps sum in f32, are scaled and join an f64 total, keeping relative error within ~2^-16 of the sum
;;;     of magnitudes for every k (and <= 1e-6 on typical random inputs), plus the rounding of the scaled result to f32.
;;;   - Scales multiply in f64 (exact for two f32 inputs, no premature overflow/underflow) and round to f32 once.
;;;     A total of zero before that rounding yields +0.0, whatever the signs of the finite scales. FP8 scales each run of
;;;     steps on its own, so with an infinite scale runs of opposite signs give NaN.
;;;   - FP8 tiles are 6 x 16 and INT8 tiles are 4 x 16. Unused rows/columns repeat valid rows and panel column 0
;;;     (with its scale), so spare lanes raise no spurious INVALID/OVERFLOW/DIVBYZERO exceptions even with traps on.
;;;     Finite results leave INVALID, DIVBYZERO, and OVERFLOW clear. No kernel reads unwritten workspace bytes.
;;;
;;; Calling convention:
;;;   - Dimensions and strides count elements and are at most 2^30. `ws` needs the bytes returned by `*_ws_len`;
;;;     no alignment is required.
;;;   - `sa` has one scale per row of A and `sb` one per column of B. With bs > 0, FP8 uses sa[i][p / bs] and
;;;     sb[j][p / bs] row-major with ceil(k / bs) columns.
;;;   - Declared-range byte-length bounds (checked before byte multiplication), wraparound, and overlap checks run
;;;     BEFORE any empty early-return (m = 0, n = 0, or k = 0). NULL pointers, bad sizes, short workspaces, or
;;;     overlapping C/ws return -1 before any write. Success returns 0. Empty C stays untouched; k = 0 stores zeros;
;;;     gaps between rows of C are never written.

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

;; ---- CPU probe and dispatch ----

;; Probes CPU features (AVX2 + FMA + F16C). Nonzero `off` forces the scalar/SSE2 fallback path.
;; Returns 1 if AVX2 + FMA + F16C is enabled, 0 otherwise.
(def v256_fp8_w8a8_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if AVX2 + FMA + F16C dispatch is active, 0 otherwise.
(def v256_fp8_w8a8_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Vector path taken here: 1 with AVX2 + FMA + F16C enabled, 0 for scalar/SSE2 fallback.
(def v256_fp8_isa () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; ---- Arguments ----

;; Elements from the first to the last one of an r x c operand with stride ld, or -1 if invalid.
(def- vf8-span ((r i64) (c i64) (ld i64)) -> i64
  (if (or (< r 0) (< c 0) (< ld c) (> r 1073741824) (> c 1073741824) (> ld 1073741824)) (return -1))
  (if (or (= r 0) (= c 0)) (return 0))
  (return (+ (* (- r 1) ld) c)))

;; Scale blocks along k: none for k = 0, one for bs = 0, else ceil(k / bs).
(def- vf8-blocks ((k i64) (bs i64)) -> i64
  (if (= k 0) (return 0))
  (if (= bs 0) (return 1))
  (return (sdiv (+ k (- bs 1)) bs)))

;; Workspace layout from the first 64-byte boundary (in bytes):
;;   0..767     f64 tile results (6 x 16 max; INT8 uses 4 x 16)
;;   768..1535  f64 tile partial sums (6 x 16 max)
;;   1536..1919 4-byte tile lanes (f32 or i32, 6 x 16 max)
;;   1920..1983 f64 row scales (up to 6, padded to 8)
;;   1984..2111 f64 ones (16 values)
;;   2112..2879 f64 exact INT8 totals (4 x 16 used, 6 x 16 reserved)
;;   2880..     f64 column scales (16 per scale block)
;;   INT8 packed B starts at 3072: k2 * 32 bytes per 16-column panel (i16 depth pairs), then packed A (k2 * 192 bytes).
;;   FP8 packed B starts at 2880 + blocks * 128: k * 64 bytes per 16-column panel, then packed A (k * 384 bytes).

;; Workspace bytes needed by INT8 kernels: 0 for empty work, -1 for a dimension outside [0, 2^30] or workspace > 2^62.
(def v256_w8a8_ws_len ((m i64) (n i64) (k i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (> m 1073741824) (> n 1073741824) (> k 1073741824)) (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (let* ((k2 i64 (bit-and (+ k 1) -2))
         (need i64 (+ 3136 (+ (* (sar (+ n 15) 4) (* k2 32)) (* k2 192)))))
    (return (if (> need 4611686018427387904) -1 need))))

;; Workspace bytes needed by FP8 kernels: 0 for empty work, -1 for a dimension or bs outside [0, 2^30] or workspace > 2^62.
(def v256_fp8_ws_len ((m i64) (n i64) (k i64) (bs i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (< bs 0) (> m 1073741824) (> n 1073741824) (> k 1073741824) (> bs 1073741824))
    (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (let ((need i64 (+ (+ 2944 (* (call-leaf vf8-blocks k bs) 128)) (* (* k (+ (bit-and (+ n 15) -16) 96)) 4))))
    (return (if (> need 4611686018427387904) -1 need))))

;; Returns 1 if the pn bytes at p and the qn bytes at q share an address (unsigned comparison).
(def- vf8-hit ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (return (if (and (> pn 0) (> qn 0) (u< p (+ q qn)) (u< q (+ p pn))) 1 0)))

;; Returns 1 if the n bytes at p wrap past the end of the 64-bit address space.
(def- vf8-wraps ((p i64) (n i64)) -> i64
  (return (if (u< (+ p n) p) 1 0)))

;; Checks a full call BEFORE any empty early-return: 0 if valid, 1 on overlap, -1 on any invalid argument or wrap.
;; Byte-length overflow checks happen explicitly BEFORE multiplying element counts by 4.
;; A negative bs indicates an unscaled call (w8a8_gemm_i32).
(def- vf8-check ((m i64) (n i64) (k i64) (a i64) (lda i64) (b i64) (ldb i64) (sa i64) (sb i64) (bs i64) (c i64)
                 (ldc i64) (ws i64) (wl i64) (need i64)) -> i64
  (let* ((an i64 (call-leaf vf8-span m k lda)) (bn i64 (call-leaf vf8-span k n ldb))
         (ce i64 (call-leaf vf8-span m n ldc)) (blocks i64 (if (< bs 0) 0 (call-leaf vf8-blocks k bs))))
    (if (or (< (bit-or (bit-or an bn) (bit-or ce need)) 0) (< wl need) (> wl 4611686018427387904)) (return -1))
    (if (or (= a 0) (= b 0) (= c 0) (= ws 0)) (return -1))
    (if (and (>= bs 0) (or (= sa 0) (= sb 0))) (return -1))
    ;; Check element counts BEFORE multiplying by 4 bytes per element.
    (let ((se i64 (* m blocks)) (te i64 (* n blocks)))
      (if (or (u> ce 2305843009213693951) (u> se 2305843009213693951) (u> te 2305843009213693951)) (return -1))
      (let ((cn i64 (* ce 4)) (sn i64 (* se 4)) (tn i64 (* te 4)))
        (let ((wraps i64 (+ (+ (call-leaf vf8-wraps a an) (call-leaf vf8-wraps b bn))
                            (+ (call-leaf vf8-wraps c cn) (call-leaf vf8-wraps ws wl)))))
          (if (> (+ wraps (+ (call-leaf vf8-wraps sa sn) (call-leaf vf8-wraps sb tn))) 0) (return -1)))
        (let ((hits i64 (+ (+ (call-leaf vf8-hit c cn a an) (call-leaf vf8-hit c cn b bn))
                           (+ (call-leaf vf8-hit c cn sa sn) (call-leaf vf8-hit c cn sb tn))))
              (more i64 (+ (+ (call-leaf vf8-hit ws wl a an) (call-leaf vf8-hit ws wl b bn))
                           (+ (call-leaf vf8-hit ws wl sa sn) (call-leaf vf8-hit ws wl sb tn)))))
          (return (if (> (+ (+ hits more) (call-leaf vf8-hit c cn ws wl)) 0) 1 0)))))))

;; Checks operands of a scaled call without running it: 0 valid and disjoint, 1 overlap, -1 bad argument or wrap.
(def v256_fp8_w8a8_check_overlap ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                                  (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (< (call-leaf v256_fp8_ws_len m n k bs) 0) (return -1))
  (return (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs (ptr-addr c) ldc
                     (ptr-addr ws) wl 0)))

;; Mirror alias matching `v512_fp8_check_overlap`.
(def v256_fp8_check_overlap ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf v256_fp8_w8a8_check_overlap m n k a lda b ldb sa sb bs c ldc ws wl)))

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

;; ---- Shared tile steps (16 columns per panel) ----

;; AVX2 accumulation of a tile of partial sums at tl (biased=1 subtracts 2^52 + 2^31), scaled by w[rs + row] * w[cs + col],
;; into o. Uses integer broadcast (`v256-set1-i64` + bitcast) hoisted outside the inner column loop.
(def- vf8-accum-256 ((w (ptr f64 mut)) (o i64) (tl i64) (biased i64) (rs i64) (cs i64) (first i64)
                     (rows i64)) -> i64
  (attrs avx2-fma)
  (let-mv ((uq (ptr u64 mut)) (z0 i64)) (call-leaf vf8-u64 (ptr-addr w))
    (let ((r i64 0)
          (off f64x4 (v256-cast-i256->f64 (v256-set1-i64 (if (= biased 0) 0 4841369601570766848)))))
      (while (< r rows)
        (let ((s f64x4 (v256-cast-i256->f64 (v256-set1-i64 (ptr-load-u64 uq (+ rs r)))))
              (q i64 0) (row i64 (* r 16)))
          (while (< q 16)
            (let ((x f64x4 (v256-mul-f64 (v256-sub-f64 (v256-loadu-f64 w (+ (+ tl row) q)) off)
                                         (v256-mul-f64 s (v256-loadu-f64 w (+ cs q)))))
                  (acc f64x4 (v256-setzero-f64)))
              (if (= first 0) (set! acc (v256-loadu-f64 w (+ (+ o row) q))))
              (v256-storeu-f64 w (+ (+ o row) q) (v256-add-f64 acc x)))
            (set! q (+ q 4))))
        (set! r (+ r 1)))
      (return 0))))

;; Scalar form of vf8-accum-256 with the exact same operations per element.
(def- vf8-accum ((w (ptr f64 mut)) (o i64) (tl i64) (biased i64) (rs i64) (cs i64) (first i64)
                 (rows i64)) -> i64
  (let ((r i64 0)
        (sub f64 (if (= biased 0) 0.0 4503601774854144.0)))
    (while (< r rows)
      (let ((s f64 (ptr-load-f64 w (+ rs r))) (q i64 0) (row i64 (* r 16)))
        (while (< q 16)
          (let ((x f64 (f64* (f64- (ptr-load-f64 w (+ (+ tl row) q)) sub) (f64* s (ptr-load-f64 w (+ cs q)))))
                (acc f64 0.0))
            (if (= first 0) (set! acc (ptr-load-f64 w (+ (+ o row) q))))
            (ptr-put-f64! w (+ (+ o row) q) (f64+ acc x)))
          (set! q (+ q 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Rounds the f64 results of a 16-column tile to its f32 lanes, four per store.
(def- vf8-narrow ((w (ptr f64)) (tl (ptr f32 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 16)))
    (while (< i e)
      (let ((a v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w i))))
            (b v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 1)))))
            (c v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 2)))))
            (d v128 (v128-splat-f32 (f64->f32 (ptr-load-f64 w (+ i 3))))))
        (ptr-put-v128! tl i (v128-unpacklo-f64 (v128-unpacklo-f32 a b) (v128-unpacklo-f32 c d))))
      (set! i (+ i 4)))
    (return 0)))

;; AVX2 store of an mr x nr corner (nr >= 8) of a 16-column tile of 4-byte lanes into C at co.
;; Uses integer vector copies so no FP unit or exception flag is touched.
(def- vf8-store-256 ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64)) -> i64
  (attrs avx2-fma)
  (let-mv ((ti (ptr u32 mut)) (z0 i64)) (call-leaf vf8-u32 (ptr-addr tl))
    (let-mv ((ci (ptr u32 mut)) (z1 i64)) (call-leaf vf8-u32 (ptr-addr c))
      (let ((r i64 0))
        (while (< r mr)
          (let ((s i64 (* r 16)) (d i64 (+ co (* r ldc))))
            (v256-storeu-i256 ci d (v256-loadu-i256 ti s))
            (if (= nr 16)
              (v256-storeu-i256 ci (+ d 8) (v256-loadu-i256 ti (+ s 8)))
              (let ((j i64 8))
                (while (< j nr)
                  (ptr-put-u32! ci (+ d j) (ptr-load-u32 ti (+ s j)))
                  (set! j (+ j 1))))))
          (set! r (+ r 1)))
        (return 0)))))

;; Scalar store of an mr x nr corner of a 16-column tile.
(def- vf8-store ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64)) -> i64
  (let ((r i64 0))
    (while (< r mr)
      (let ((j i64 0) (d i64 (+ co (* r ldc))))
        (while (< j nr)
          (ptr-put-f32! c (+ d j) (ptr-load-f32 tl (+ (* r 16) j)))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Stores a finished tile: routes short tails (nr < 8) and non-wide runs directly to scalar.
(def- vf8-emit ((tl (ptr f32)) (c (ptr f32 mut)) (co i64) (ldc i64) (mr i64) (nr i64) (wide i64)) -> i64
  (if (and (= wide 1) (>= nr 8) (cpu-has-avx2-fma))
    (call-leaf vf8-store-256 tl c co ldc mr nr)
    (call-leaf vf8-store tl c co ldc mr nr))
  (return 0))

;; Accumulates a tile: dispatches AVX2 only when wide = 1 and CPU feature flag is active.
(def- vf8-add ((w (ptr f64 mut)) (o i64) (tl i64) (biased i64) (rs i64) (cs i64) (first i64)
               (rows i64) (wide i64)) -> i64
  (if (and (= wide 1) (cpu-has-avx2-fma))
    (call-leaf vf8-accum-256 w o tl biased rs cs first rows)
    (call-leaf vf8-accum w o tl biased rs cs first rows))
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

;; ---- INT8: packing (signed i16 depth pairs, 16 columns per panel) ----

;; Sign-extends a byte in [0, 255] to its low 16-bit two's-complement lane.
(def- w8-sext16 ((b i64)) -> i64
  (return (bit-and (- (bit-xor b 128) 128) 65535)))

;; Packs an INT8 column panel (16 columns wide) in pairs of depth steps:
;; u32 word at (p/2) * 16 + j holds (i16(b[p, j]) | (i16(b[p+1, j]) << 16)).
;; Missing depth step is 0; missing columns repeat column 0.
(def- w8-pack-b ((dw (ptr u32 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (let ((p i64 0))
    (while (< p kc)
      (let ((j i64 0) (first i64 0) (e i64 (+ o (* (sar p 1) 16))) (s i64 (+ bo (* p ldb)))
            (has1 i64 (if (< (+ p 1) kc) 1 0)))
        (while (< j nr)
          (let* ((b0 i64 (call-leaf w8-sext16 (ptr-load-u8 b (+ s j))))
                 (b1 i64 (if (= has1 1) (call-leaf w8-sext16 (ptr-load-u8 b (+ (+ s ldb) j))) 0))
                 (x i64 (bit-or b0 (shl b1 16))))
            (if (= j 0) (set! first x))
            (ptr-put-u32! dw (+ e j) x))
          (set! j (+ j 1)))
        (while (< j 16)
          (ptr-put-u32! dw (+ e j) first)
          (set! j (+ j 1))))
      (set! p (+ p 2)))
    (return 0)))

;; Packs one row of an A tile in pairs of depth steps: word (p/2) * 4 + r holds (i16(a[p]) | (i16(a[p+1]) << 16)).
(def- w8-pack-a ((d (ptr u32 mut)) (o i64) (row (ptr u8)) (k i64)) -> i64
  (let ((p i64 0))
    (while (< p k)
      (let* ((a0 i64 (call-leaf w8-sext16 (ptr-load-u8 row p)))
             (a1 i64 (if (< (+ p 1) k) (call-leaf w8-sext16 (ptr-load-u8 row (+ p 1))) 0)))
        (ptr-put-u32! d (+ o (* (sar p 1) 4)) (bit-or a0 (shl a1 16))))
      (set! p (+ p 2)))
    (return 0)))

;; ---- INT8: tiles (4 x 16) ----

;; Exact 4 x 16 AVX2 tile of signed INT32 sums over g depth pairs via `vpmaddwd` (`v256-madd-i16->i32`).
;; Never saturates even on (-128)*(-128) pairs. 8 accumulators + 2 B + 1 broadcast + 1 tmp = 12 YMMs (zero spills).
;; Row pair 2..3 repeats pair 0..1 when mr <= 2 so spare rows only compute arithmetic that C already needs.
(def- w8-tile-256 ((tl (ptr u32 mut)) (a (ptr u64)) (ao i64) (b (ptr u32)) (bo i64) (g i64) (mr i64)) -> i64
  (attrs avx2-fma)
  (let* ((z i32x8 (v256-setzero-i256))
         (c00 i32x8 z) (c01 i32x8 z) (c10 i32x8 z) (c11 i32x8 z)
         (c20 i32x8 z) (c21 i32x8 z) (c30 i32x8 z) (c31 i32x8 z)
         (i i64 0) (p1 i64 (if (> mr 2) 1 0)))
    (while (< i g)
      (let* ((p i64 (+ ao (* i 2))) (q i64 (+ bo (* i 16)))
             (b0 i16x16 (v256-loadu-i256 b q)) (b1 i16x16 (v256-loadu-i256 b (+ q 8)))
             (y0 i64 (ptr-load-u64 a p)) (y1 i64 (ptr-load-u64 a (+ p p1))))
        (let ((x i16x16 (v256-set1-i32 y0)))
          (set! c00 (v256-add-i32 c00 (v256-madd-i16->i32 x b0)))
          (set! c01 (v256-add-i32 c01 (v256-madd-i16->i32 x b1))))
        (let ((x i16x16 (v256-set1-i32 (shr y0 32))))
          (set! c10 (v256-add-i32 c10 (v256-madd-i16->i32 x b0)))
          (set! c11 (v256-add-i32 c11 (v256-madd-i16->i32 x b1))))
        (let ((x i16x16 (v256-set1-i32 y1)))
          (set! c20 (v256-add-i32 c20 (v256-madd-i16->i32 x b0)))
          (set! c21 (v256-add-i32 c21 (v256-madd-i16->i32 x b1))))
        (let ((x i16x16 (v256-set1-i32 (shr y1 32))))
          (set! c30 (v256-add-i32 c30 (v256-madd-i16->i32 x b0)))
          (set! c31 (v256-add-i32 c31 (v256-madd-i16->i32 x b1)))))
      (set! i (+ i 1)))
    (v256-storeu-i256 tl 0 c00)
    (v256-storeu-i256 tl 8 c01)
    (v256-storeu-i256 tl 16 c10)
    (v256-storeu-i256 tl 24 c11)
    (v256-storeu-i256 tl 32 c20)
    (v256-storeu-i256 tl 40 c21)
    (v256-storeu-i256 tl 48 c30)
    (v256-storeu-i256 tl 56 c31)
    (return 0)))

;; Scalar form of w8-tile-256 over the packed i16 depth pairs. Computes `rows` rows.
(def- w8-tile ((tl (ptr u32 mut)) (a (ptr u32)) (ao i64) (b (ptr u32)) (bo i64) (g i64) (rows i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0))
        (while (< j 16)
          (let ((s i64 0) (i i64 0))
            (while (< i g)
              (let* ((aw i64 (ptr-load-u32 a (+ (+ ao r) (* i 4))))
                     (bw i64 (ptr-load-u32 b (+ (+ bo (* i 16)) j)))
                     (a0 i64 (sar (shl aw 48) 48)) (a1 i64 (sar (shl aw 32) 48))
                     (b0 i64 (sar (shl bw 48) 48)) (b1 i64 (sar (shl bw 32) 48)))
                (set! s (+ s (+ (* a0 b0) (* a1 b1)))))
              (set! i (+ i 1)))
            (ptr-put-u32! tl (+ (* r 16) j) (bit-and s 4294967295)))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Turns INT32 lanes at ws64 + 1536 into f64 values biased by 2^52 + 2^31 at ws64 + 768.
;; Flipping the sign bit gives lane + 2^31 unsigned, placed under the exponent word of 2^52 (0x43300000).
(def- w8-bias ((w (ptr u8 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 64)) (top v128 (v128-splat-i32 1127219200))
        (sign v128 (v128-unpacklo-u8 (v128-splat-u8 0) (v128-splat-i16 32768))))
    (while (< i e)
      (let ((x v128 (v128-u8x16-xor (ptr-load-v128 w (+ 1536 i)) sign)))
        (ptr-put-v128! w (+ 768 (* i 2)) (v128-unpacklo-i32 x top))
        (ptr-put-v128! w (+ 784 (* i 2)) (v128-unpackhi-i32 x top)))
      (set! i (+ i 16)))
    (return 0)))

;; Computes one 4 x 16 INT8 tile over k2 depth steps (even). `gemm_i8` chunks in 65,536-step runs (32,768 pairs) so
;; every INT32 sum stays within [-2^30, 2^30] and joins an exact f64 total. `gemm_i32` runs all steps at once.
;; 4503601774854144.0 = 2^52 + 2^31, IEEE-754 bits = 0x4330000080000000 = 4841369601570766848.
(def- w8-cell ((w (ptr f64 mut)) (wb (ptr u8 mut)) (tl (ptr f32 mut)) (tw (ptr u32 mut)) (aw (ptr u32)) (aq (ptr u64))
               (ao i64) (bw (ptr u32)) (bo i64) (k2 i64) (raw i64) (mr i64) (wide i64)) -> i64
  (let ((left i64 (sar k2 1)) (cap i64 (if (= raw 1) (sar k2 1) 32768)) (first i64 1))
    (while (> left 0)
      (let ((g i64 (if (< left cap) left cap)))
        (if (and (= wide 1) (cpu-has-avx2-fma))
          (call-leaf w8-tile-256 tw aq (sar ao 1) bw bo g mr)
          (call-leaf w8-tile tw aw ao bw bo g mr))
        (if (= raw 1) (return 0))
        (call-leaf w8-bias wb mr)
        (set! left (- left g))
        (if (and (= left 0) (= first 1))
          (progn
            (call-leaf vf8-add w 0 96 1 240 360 1 mr wide)
            (call-leaf vf8-narrow w tl mr)
            (return 0)))
        (call-leaf vf8-add w 264 96 1 248 248 first mr wide)
        (set! first 0)
        (set! ao (+ ao (* g 4)))
        (set! bo (+ bo (* g 16)))))
    (call-leaf vf8-add w 0 264 0 240 360 1 mr wide)
    (call-leaf vf8-narrow w tl mr)
    (return 0)))

;; Runs a checked INT8 call on the 64-byte aligned workspace at ws. raw = 1 stores INT32 sums and ignores scales.
(def- w8-run ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
              (raw i64) (c (ptr f32 mut)) (ldc i64) (ws i64)) -> i64
  (let-mv ((w (ptr f64 mut)) (z0 i64)) (call-leaf vf8-f64 ws)
    (let-mv ((tl (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 (+ ws 1536))
      (let-mv ((tw (ptr u32 mut)) (z2 i64)) (call-leaf vf8-u32 (+ ws 1536))
        (let-mv ((wb (ptr u8 mut)) (z3 i64)) (call-leaf vf8-u8 ws)
          (let* ((k2 i64 (bit-and (+ k 1) -2)) (g i64 (sar k2 1))
                 (wide i64 (if (and (>= n 8) (>= k 8) (cpu-has-avx2-fma)) 1 0))
                 (j i64 0) (ic i64 0) (pb i64 3072) (ps i64 (* k2 32))
                 (pa i64 (+ pb (* (sar (+ n 15) 4) ps))))
            (let-mv ((bw (ptr u32 mut)) (z8 i64)) (call-leaf vf8-u32 (+ ws pb))
              (while (< j 16)
                (ptr-put-f64! w (+ 248 j) 1.0)
                (set! j (+ j 1)))
              (set! j 0)
              (while (< j n)
                (call-leaf w8-pack-b bw (* (sar j 4) (* g 16)) b j ldb (if (< (- n j) 16) (- n j) 16) k)
                (set! j (+ j 16)))
              (while (< ic m)
                (let ((mc i64 (if (< (- m ic) 96) (- m ic) 96)) (i i64 0))
                  (let-mv ((aw (ptr u32 mut)) (z4 i64)) (call-leaf vf8-u32 (+ ws pa))
                    (let-mv ((aq (ptr u64 mut)) (z7 i64)) (call-leaf vf8-u64 (+ ws pa))
                      (while (< i (bit-and (+ mc 1) -2))
                        (let ((row i64 (+ (ptr-addr a) (* (+ ic (if (< i mc) i (- mc 1))) lda))) (q i64 (sar i 2)))
                          (let-mv ((rb (ptr u8 mut)) (z6 i64)) (call-leaf vf8-u8 row)
                            (call-leaf w8-pack-a aw (+ (* (* q 4) g) (bit-and i 3)) rb k)))
                        (set! i (+ i 1)))
                      (set! j 0)
                      (while (< j n)
                        (let ((nr i64 (if (< (- n j) 16) (- n j) 16)))
                          (if (= raw 0) (call-leaf vf8-scales w 360 sb j 1 nr 16))
                          (set! i 0)
                          (while (< i mc)
                            (let ((mr i64 (if (< (- mc i) 4) (- mc i) 4)))
                              (if (= raw 0) (call-leaf vf8-scales w 240 sa (+ ic i) 1 mr mr))
                              (call-leaf w8-cell w wb tl tw aw aq (* i g) bw (* (sar j 4) (* g 16)) k2 raw mr wide)
                              (call-leaf vf8-emit tl c (+ (* (+ ic i) ldc) j) ldc mr nr wide))
                            (set! i (+ i 4))))
                        (set! j (+ j 16))))))
                (set! ic (+ ic 96)))
              (return 0))))))))

;; C = A * B in exact INT32 for signed INT8 A and B. k is at most 131,071.
(def v256_w8a8_gemm_i32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                         (c (ptr u32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (or (> k 131071)
        (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb 0 0 -1 (ptr-addr c) ldc (ptr-addr ws) wl
                       (call-leaf v256_w8a8_ws_len m n k))
            0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (let-mv ((cf (ptr f32 mut)) (z0 i64)) (call-leaf vf8-f32 (ptr-addr c))
    (if (= k 0) (return (call-leaf vf8-clear cf ldc m n)))
    (let-mv ((s (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 (ptr-addr ws))
      (return (call-leaf w8-run m n k a lda b ldb s s 1 cf ldc (bit-and (+ (ptr-addr ws) 63) -64))))))

;; C[i][j] = f32(f64(sum) * (sa[i] * sb[j])) for signed INT8 A and B, where sum is the exact dot product.
(def v256_w8a8_gemm_i8 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                        (sa (ptr f32)) (sb (ptr f32)) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) 0 (ptr-addr c) ldc
                     (ptr-addr ws) wl (call-leaf v256_w8a8_ws_len m n k))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf w8-run m n k a lda b ldb sa sb 0 c ldc (bit-and (+ (ptr-addr ws) 63) -64))))

;; ---- FP8: packing (16 columns per panel, 6 rows per tile) ----

;; Decodes k rows of a full 16-column FP8 panel to f32, 8 bytes per load. o counts u64 pairs of f32.
(def- fp8-pack-b16 ((d (ptr u64 mut)) (o i64) (b i64) (ldb i64) (k i64) (base i64)) -> i64
  (let ((p i64 0) (h i64 (bit-and base 256)))
    (while (< p k)
      (let-mv ((s (ptr u64 mut)) (z i64)) (call-leaf vf8-u64 (+ b (* p ldb)))
        (let ((q i64 0))
          (while (< q 2)
            (let ((x i64 (ptr-load-u64 s q)) (e i64 (+ (+ o (* p 8)) (* q 4))))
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

;; Decodes k rows of the last FP8 panel (nr <= 16 columns) and repeats column 0 into spare columns up to 16.
(def- fp8-pack-b ((d (ptr u32 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (k i64) (base i64)) -> i64
  (let ((p i64 0) (h i64 (bit-and base 256)))
    (while (< p k)
      (let* ((j i64 1) (s i64 (+ bo (* p ldb))) (e i64 (+ o (* p 16)))
             (first i64 (table-ref Vf8Decode (+ h (ptr-load-u8 b s)))))
        (ptr-put-u32! d e first)
        (while (< j nr)
          (ptr-put-u32! d (+ e j) (table-ref Vf8Decode (+ h (ptr-load-u8 b (+ s j)))))
          (set! j (+ j 1)))
        (while (< j 16)
          (ptr-put-u32! d (+ e j) first)
          (set! j (+ j 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Decodes one row of A to every sixth f32 from o.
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

;; ---- FP8: tiles (6 x 16) ----

;; 6 x 16 AVX2+FMA3 tile of f32 sums over kc decoded steps.
;; Uses integer broadcasts (`v256-set1-i32` + `v256-cast-i256->f32`) inside the loop.
;; Peak YMM usage: 12 accumulators + 2 B loads + 1 broadcast = 15 YMMs (zero spills).
;; Row pairs from mr on repeat the first pair so spare lanes raise no spurious FP exceptions.
(def- fp8-tile-256 ((tl (ptr f32 mut)) (a (ptr u64)) (ao i64) (w (ptr f32)) (bo i64) (kc i64) (mr i64)) -> i64
  (attrs avx2-fma)
  (let* ((z f32x8 (v256-setzero-f32)) (c00 f32x8 z) (c01 f32x8 z) (c10 f32x8 z) (c11 f32x8 z) (c20 f32x8 z)
         (c21 f32x8 z) (c30 f32x8 z) (c31 f32x8 z) (c40 f32x8 z) (c41 f32x8 z) (c50 f32x8 z) (c51 f32x8 z)
         (i i64 0) (p1 i64 (if (> mr 2) 1 0)) (p2 i64 (if (> mr 4) 2 0)))
    (while (< i kc)
      (let* ((p i64 (+ ao (* i 3))) (q i64 (+ bo (* i 16)))
             (b0 f32x8 (v256-loadu-f32 w q)) (b1 f32x8 (v256-loadu-f32 w (+ q 8)))
             (y0 i64 (ptr-load-u64 a p)) (y1 i64 (ptr-load-u64 a (+ p p1))) (y2 i64 (ptr-load-u64 a (+ p p2))))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 y0))))
          (set! c00 (v256-fmadd-f32 x b0 c00))
          (set! c01 (v256-fmadd-f32 x b1 c01)))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 (shr y0 32)))))
          (set! c10 (v256-fmadd-f32 x b0 c10))
          (set! c11 (v256-fmadd-f32 x b1 c11)))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 y1))))
          (set! c20 (v256-fmadd-f32 x b0 c20))
          (set! c21 (v256-fmadd-f32 x b1 c21)))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 (shr y1 32)))))
          (set! c30 (v256-fmadd-f32 x b0 c30))
          (set! c31 (v256-fmadd-f32 x b1 c31)))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 y2))))
          (set! c40 (v256-fmadd-f32 x b0 c40))
          (set! c41 (v256-fmadd-f32 x b1 c41)))
        (let ((x f32x8 (v256-cast-i256->f32 (v256-set1-i32 (shr y2 32)))))
          (set! c50 (v256-fmadd-f32 x b0 c50))
          (set! c51 (v256-fmadd-f32 x b1 c51))))
      (set! i (+ i 1)))
    (v256-storeu-f32 tl 0 c00)
    (v256-storeu-f32 tl 8 c01)
    (v256-storeu-f32 tl 16 c10)
    (v256-storeu-f32 tl 24 c11)
    (v256-storeu-f32 tl 32 c20)
    (v256-storeu-f32 tl 40 c21)
    (v256-storeu-f32 tl 48 c30)
    (v256-storeu-f32 tl 56 c31)
    (v256-storeu-f32 tl 64 c40)
    (v256-storeu-f32 tl 72 c41)
    (v256-storeu-f32 tl 80 c50)
    (v256-storeu-f32 tl 88 c51)
    (return 0)))

;; SSE2 form of fp8-tile-256. Every product is exact, so mul+add yields the bits of FMA, but for the sign of a NaN.
(def- fp8-tile ((tl (ptr f32 mut)) (w (ptr f32)) (ao i64) (bo i64) (kc i64) (rows i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let* ((z v128 (v128-splat-f32 0.0)) (s0 v128 z) (s1 v128 z) (s2 v128 z) (s3 v128 z) (i i64 0))
        (while (< i kc)
          (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ (+ ao r) (* i 6))))) (q i64 (+ bo (* i 16))))
            (set! s0 (v128-fma-f32 s0 x (ptr-load-v128 w q)))
            (set! s1 (v128-fma-f32 s1 x (ptr-load-v128 w (+ q 4))))
            (set! s2 (v128-fma-f32 s2 x (ptr-load-v128 w (+ q 8))))
            (set! s3 (v128-fma-f32 s3 x (ptr-load-v128 w (+ q 12)))))
          (set! i (+ i 1)))
        (let ((d i64 (* r 16)))
          (ptr-put-v128! tl d s0)
          (ptr-put-v128! tl (+ d 4) s1)
          (ptr-put-v128! tl (+ d 8) s2)
          (ptr-put-v128! tl (+ d 12) s3)))
      (set! r (+ r 1)))
    (return 0)))

;; Widens the f32 sums of a 16-column tile at tl to f64 partial sums at ws64 + 768 (f64 offset 96).
(def- fp8-widen ((tl (ptr f32)) (w (ptr f64 mut)) (rows i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 16)))
    (while (< i e)
      (let* ((x v128 (ptr-load-v128 tl i))
             (a v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 0))))
             (b v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 1))))
             (c v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 2))))
             (d v128 (v128-splat-f64 (f32->f64 (v128-extract-f32 x 3)))))
        (ptr-put-v128! w (+ 96 i) (v128-unpacklo-f64 a b))
        (ptr-put-v128! w (+ 98 i) (v128-unpacklo-f64 c d)))
      (set! i (+ i 4)))
    (return 0)))

;; Computes one 6 x 16 FP8 tile over k steps; a tile with one row takes the SSE2 form, which only computes that row.
;; Runs of f32 sums end after 256 steps and at every scale block boundary.
(def- fp8-cell ((w (ptr f64 mut)) (tl (ptr f32 mut)) (wq (ptr u64)) (wf (ptr f32)) (ao i64) (bo i64) (k i64) (bs i64)
                (blocks i64) (sa (ptr f32)) (so i64) (mr i64) (wide i64)) -> i64
  (let ((p i64 0) (blk i64 0) (stop i64 (if (and (> bs 0) (< bs k)) bs k)))
    (while (< p k)
      (let ((kc i64 (if (< (- stop p) 256) (- stop p) 256)))
        (if (and (= wide 1) (> mr 1) (cpu-has-avx2-fma))
          (call-leaf fp8-tile-256 tl wq (+ (sar ao 1) (* p 3)) wf (+ bo (* p 16)) kc mr)
          (call-leaf fp8-tile tl wf (+ ao (* p 6)) (+ bo (* p 16)) kc mr))
        (call-leaf fp8-widen tl w mr)
        (call-leaf vf8-scales w 240 sa (+ so blk) blocks mr mr)
        (call-leaf vf8-add w 0 96 0 240 (+ 360 (* blk 16)) (if (= p 0) 1 0) mr wide)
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
      (let-mv ((tl (ptr f32 mut)) (z2 i64)) (call-leaf vf8-f32 (+ ws 1536))
        (let-mv ((wi (ptr u32 mut)) (z3 i64)) (call-leaf vf8-u32 ws)
          (let-mv ((wq (ptr u64 mut)) (z4 i64)) (call-leaf vf8-u64 ws)
            (let* ((blocks i64 (call-leaf vf8-blocks k bs)) (pb i64 (+ 720 (* blocks 32))) (j i64 0) (ic i64 0)
                   (wide i64 (if (and (>= n 8) (>= k 8) (cpu-has-avx2-fma)) 1 0))
                   (pa i64 (+ pb (* k (bit-and (+ n 15) -16)))))
              (while (< j n)
                (if (>= (- n j) 16)
                  (call-leaf fp8-pack-b16 wq (sar (+ pb (* j k)) 1) (+ (ptr-addr b) j) ldb k base)
                  (call-leaf fp8-pack-b wi (+ pb (* j k)) b j ldb (- n j) k base))
                (set! j (+ j 16)))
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
                    (let ((nr i64 (if (< (- n j) 16) (- n j) 16)) (blk i64 0))
                      (while (< blk blocks)
                        (call-leaf vf8-scales w (+ 360 (* blk 16)) sb (+ (* j blocks) blk) blocks nr 16)
                        (set! blk (+ blk 1)))
                      (set! i 0)
                      (while (< i mc)
                        (let ((mr i64 (if (< (- mc i) 6) (- mc i) 6)))
                          (call-leaf fp8-cell w tl wq wf (+ pa (* i k)) (+ pb (* j k)) k bs blocks sa
                                     (* (+ ic i) blocks) mr wide)
                          (call-leaf vf8-emit tl c (+ (* (+ ic i) ldc) j) ldc mr nr wide))
                        (set! i (+ i 6))))
                    (set! j (+ j 16))))
                (set! ic (+ ic 96)))
              (return 0))))))))

;; Checks and runs an FP8 call. base is 0 for E4M3FN and 256 for E5M2.
(def- fp8-gemm ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
                (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64) (base i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs (ptr-addr c) ldc
                     (ptr-addr ws) wl (call-leaf v256_fp8_ws_len m n k bs))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf fp8-run m n k a lda b ldb sa sb bs c ldc (bit-and (+ (ptr-addr ws) 63) -64) base)))

;; C = A * B for E4M3FN A and B with scales. Each element is the f64 sum over the scale blocks of
;; (sum of a * b in the block) * (sa * sb), rounded to f32 once.
(def v256_fp8_e4m3_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl 0)))

;; v256_fp8_e4m3_gemm_f32 for E5M2 A and B, whose infinities and NaNs follow IEEE rules.
(def v256_fp8_e5m2_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl 256)))
