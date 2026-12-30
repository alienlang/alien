;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_fp8_w8a8.als -- Portable 128-bit INT8 and FP8 GEMM kernels
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF and AArch64 ELF: no allocation, no libc, no static-mut/atomics,
;;; and zero external symbols (nm -u is empty on x86-64-linux, x86-64-none, aarch64-linux and aarch64-none).
;;; Build with --quoted-def v128-fp8-w8a8-x64 or --quoted-def v128-fp8-w8a8-a64:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_fp8_w8a8.als \
;;;     --quoted-def v128-fp8-w8a8-x64 --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v128_fp8_w8a8.o
;;; The quoted selector supplies the target address policy; arithmetic leaves are shared.
;;;
;;; Row-major C = A * B, with A m x k, B k x n and one byte per element of A and B:
;;;   - v128_w8a8_gemm_i32: signed INT8 inputs, exact INT32 sums. k is at most 131071, so no sum can overflow.
;;;   - v128_w8a8_gemm_i8: signed INT8 inputs, C[i][j] = f32(f64(sum) * (sa[i] * sb[j])). The sum is exact for every k.
;;;   - v128_fp8_e4m3_gemm_f32 and v128_fp8_e5m2_gemm_f32: OCP FP8 inputs, with an optional scale per block of K.
;;;
;;; Dispatch (caller-owned, no environment access, no writable state):
;;;   - Call v128_fp8_w8a8_init(off) once to make a token. off = 0 gives 1 (SIMD), any nonzero off (including 2
;;;     and -1, conventionally when ALIEN_NO_SIMD is set to any non-empty value) gives 0 (scalar).
;;;   - Pass the token as the last argument (simd) of every GEMM. simd = 1 selects the 4-lane v128 micro-kernels
;;;     (SSE2 on x86-64, NEON on AArch64); any other value runs the packed scalar arm with identical results,
;;;     except that the sign and payload of a NaN may differ. The scalar arm executes no v128 code at all.
;;;   - v128_fp8_w8a8_has_simd(simd) returns 1 only for token 1; v128_fp8_isa(simd) reports the same path.
;;;   - Narrow or shallow shapes (n < 4 or k < 8) route to the packed scalar arm even with token 1, because the
;;;     fixed tile work can't pay there. FP8's tiles win from a single row up, but INT8's tile needs a fuller
;;;     corner, so an INT8 tile runs wide only when it holds at least four real rows and four real columns.
;;;     That per-tile test is also the call-level m cutoff, since a call with m < 4 has no tile that qualifies,
;;;     and it sends a leftover tile of one to three rows or a panel of one to three columns to the same packed
;;;     scalar code that token 0 runs. Wide execution therefore doesn't regress below scalar on small shapes.
;;;     Requires IEEE-754 default state: FTZ/DAZ off and round-to-nearest-even.
;;;
;;; The micro-kernels (8 columns per panel, four FP8 rows or up to six INT8 rows per tile, with a one-row FP8 tile):
;;;   - FP8 decodes B once into f32 panels and A once per 32-row block, interleaving each tile's four rows, so no
;;;     byte is ever decoded per multiply-add. The tile loads each packed B row as two f32x4 vectors and serves
;;;     all four rows from them with v128-f32x4-mul and v128-f32x4-add into eight accumulators.
;;;   - INT8 copies B once into byte panels and walks each packed row once per tile: it widens eight bytes to i16
;;;     (v128-widen-lo-i8->i16), multiplies by each splatted A byte with v128-mull-lo-i16->i32 and
;;;     v128-mull-hi-i16->i32, and accumulates into i32x4. Widening to i32 before the add means nothing saturates,
;;;     even on (-128) * (-128).
;;;   - The scalar arm reads the same packs and keeps eight accumulators per row, or takes a plain dot product per
;;;     cell when a panel holds fewer than four real columns. Its INT8 loops spell the byte sign extension out as
;;;     (sar (shl x 56) 56) instead of calling vf8-sx, because the compiler keeps a real call per byte in those
;;;     loops even at -O2, while it inlines the same leaf into the vector tiles. It isn't a strawman: benchmarks
;;;     compare the tiles against this best packed scalar code, packing included in both arms, and the measured
;;;     four-row crossover above comes from that comparison rather than from a guess. Forcing the INT8 tile wide
;;;     on an AMD EPYC 9D25 put three rows at 0.83x scalar or worse at k = 256, while four rows with at least
;;;     four columns started at 1.03x, and a three-column panel hovered near parity even at six rows before
;;;     falling below it at longer k. With the gate in place, token 1 measures 1.00x at 1x9x256 through 3x9x256,
;;;     1.03x at 4x9x256, and 1.52x scaled or 1.54x INT32 at 128x128x256. FP8 keeps its own tiles and reaches
;;;     3.24x at that bulk shape. AArch64 shares the routing, although that crossover was measured on x86-64.
;;;
;;; Numerics and floating-point exceptions:
;;;   - INT8: every product is exact in i32 and chunks of at most 131071 steps cannot overflow i32 (largest chunk
;;;     magnitude 131071 * 16384 < 2^31). gemm_i32 checks k <= 131071 and runs all steps at once. gemm_i8 joins
;;;     each chunk to an f64 total, which holds every sum with k up to 2^30 exactly (magnitude below 2^44 < 2^53),
;;;     then scales the exact sum and rounds to f32 once.
;;;   - FP8: decoding through the table is exact and every f32 product is exact (at most 4 significand bits), so a
;;;     multiply and an add give the bits of a fused step for every result that isn't NaN. Runs of at most 256 steps
;;;     sum in f32 and also end at every scale block boundary. Each run then scales in f64 and joins an f64 total,
;;;     which keeps relative error within about 2^-16 of the sum of magnitudes for every k (and <= 1e-6 on typical
;;;     random inputs), plus the single rounding of the result to f32.
;;;   - Scales multiply in f64, where the product of two f32 values is exact and cannot leave the f64 range. A pair
;;;     such as 2^-80 and 2^80 keeps full accuracy, and each result rounds to f32 once. A zero total gives +0.0
;;;     whatever the signs of its finite scales, because an explicit zero check canonicalizes -0.0 to +0.0. FP8
;;;     scales each run on its own, so an infinite scale over runs of opposite signs gives NaN.
;;;   - NaN and Inf: E4M3FN NaN codes map to a quiet NaN (E4M3 has no Inf); E5M2 Inf and NaN follow IEEE rules.
;;;     Scales that are NaN or Inf propagate via f64 (0 * Inf is NaN and raises INVALID; NaN payloads are
;;;     canonicalized to quiet and signs may differ between the SIMD and scalar paths and across targets).
;;;   - Spare lanes only repeat work that C already needs: packed panels repeat column 0 and tiles repeat row 0,
;;;     while scaling and stores touch the valid corner only, so spare lanes raise no spurious floating-point
;;;     exception even with traps on. Finite results leave INVALID, DIVBYZERO and OVERFLOW clear. No kernel reads
;;;     workspace bytes that it didn't write.
;;;
;;; Calling convention:
;;;   - Dimensions and strides count elements and are at most 2^30. ws needs the bytes that the *_ws_len leaf
;;;     returns (0 for empty work, otherwise room for the packs and the tile, plus 63 bytes of alignment slack);
;;;     it needs no alignment of its own. Those limits interact for FP8, though, because a call also refuses a
;;;     workspace length above 2^62 bytes. The FP8 leaf still reports the arithmetic need for dimensions that
;;;     each fit in 2^30, and at m = n = k = 2^30 with bs = 0 that need is 4611686155866342143 bytes, which
;;;     sits above 2^62. No workspace length can satisfy such a call, so the kernel refuses it before any write
;;;     even though no dimension is out of range on its own. INT8 can't hit this case, since its largest need is
;;;     1152921504606847743 bytes.
;;;   - sa has one scale per row of A and sb one per column of B. With bs > 0, FP8 takes sa[i][p / bs] and
;;;     sb[j][p / bs] instead, both row-major with ceil(k / bs) columns.
;;;   - Declared-range byte-length bounds (checked before byte multiplication), wraparound and overlap checks run
;;;     BEFORE any empty early-return (m = 0, n = 0 or k = 0). A NULL pointer, bad size, short workspace or
;;;     overlapping C/ws returns -1 before any write, even for empty shapes. Success returns 0. Empty C stays
;;;     untouched and k = 0 stores zeros. Gaps between rows of C are never written.
;;;
;;; Addresses (TBI):
;;;   - x86-64 keeps full unsigned 64-bit validation, including synthetic high spans.
;;;   - AArch64 strips only the top byte for validation (addr & 0x00ffffffffffffff): untagged null == 0 is
;;;     refused, an end past 2^56 is refused, and b4/b5 tags (or b4/untagged) with the same low 56 bits overlap
;;;     as 1 and are refused; memory accesses keep the original tagged pointers. Different tags are not exact
;;;     aliases for writes. The policy is selected by the quoted def, so cross builds keep the same arithmetic.

;; Shared leaves occur once; the selected address policy completes the module.
(def v128-fp8-w8a8-common ()
  (quote (
;; f32 bits of each E4M3FN byte (0 to 255) and then of each E5M2 byte (256 to 511). NaN codes map to quiet NaN.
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

;; Construct a caller-owned dispatch token. Any nonzero off selects scalar.
(def v128_fp8_w8a8_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Only the enabled token selects the 4-lane v128 implementation.
(def v128_fp8_w8a8_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Vector path taken here: 1 with the enabled token, 0 for scalar.
(def v128_fp8_isa ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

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

;; Workspace bytes needed by INT8 kernels: 0 for empty work, -1 for a dimension outside [0, 2^30]. Non-empty
;; work takes the tile and scales (704 bytes), one byte panel per eight columns and 63 bytes of alignment slack.
(def v128_w8a8_ws_len ((m i64) (n i64) (k i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (> m 1073741824) (> n 1073741824) (> k 1073741824)) (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (return (+ 767 (* k (bit-and (+ n 7) -8)))))

;; Workspace bytes needed by FP8 kernels: 0 for empty work, -1 for a dimension or bs outside [0, 2^30]. Non-empty
;; work takes the tile (640 bytes), the column scales, every decoded B panel and one 32-row block of decoded A.
(def v128_fp8_ws_len ((m i64) (n i64) (k i64) (bs i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (< bs 0) (> m 1073741824) (> n 1073741824) (> k 1073741824) (> bs 1073741824))
    (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (return (+ (+ 703 (* (call-leaf vf8-blocks k bs) 64)) (* (* k (+ (bit-and (+ n 7) -8) 32)) 4))))

;; Checks a full call BEFORE any empty early-return: 0 if valid, 1 on overlap, -1 on any invalid argument.
;; Byte-length overflow checks happen explicitly BEFORE multiplying element counts by 4.
;; A negative bs indicates an unscaled call (w8a8_gemm_i32).
(def- vf8-check ((m i64) (n i64) (k i64) (a i64) (lda i64) (b i64) (ldb i64) (sa i64) (sb i64) (bs i64) (c i64)
                 (ldc i64) (ws i64) (wl i64) (need i64)) -> i64
  (let* ((an i64 (call-leaf vf8-span m k lda)) (bn i64 (call-leaf vf8-span k n ldb))
         (ce i64 (call-leaf vf8-span m n ldc)) (blocks i64 (if (< bs 0) 0 (call-leaf vf8-blocks k bs))))
    (if (or (< (bit-or (bit-or an bn) (bit-or ce need)) 0) (< wl need) (> wl 4611686018427387904)) (return -1))
    (let ((au i64 (call-leaf vf8-untag a)) (bu i64 (call-leaf vf8-untag b))
          (cu i64 (call-leaf vf8-untag c)) (wu i64 (call-leaf vf8-untag ws))
          (sua i64 (if (< bs 0) 1 (call-leaf vf8-untag sa)))
          (sub i64 (if (< bs 0) 1 (call-leaf vf8-untag sb))))
      (if (or (= au 0) (= bu 0) (= cu 0) (= wu 0)) (return -1))
      (if (and (>= bs 0) (or (= sua 0) (= sub 0))) (return -1)))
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

;; Checks operands of a scaled call without running it: 0 valid and disjoint, 1 overlap, -1 bad argument.
(def v128_fp8_w8a8_check_overlap ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                                  (sa (ptr f32)) (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64)
                                  (ws (ptr u8 mut)) (wl i64)) -> i64
  (if (< (call-leaf v128_fp8_ws_len m n k bs) 0) (return -1))
  (return (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs
                     (ptr-addr c) ldc (ptr-addr ws) wl 0)))

;; Mirror alias matching wider kernels.
(def v128_fp8_check_overlap ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                             (sa (ptr f32)) (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64)
                             (ws (ptr u8 mut)) (wl i64)) -> i64
  (return (call-leaf v128_fp8_w8a8_check_overlap m n k a lda b ldb sa sb bs c ldc ws wl)))

;; Workspace layout from the first 64-byte boundary (8 columns per panel, at most 6 rows per tile):
;;   0..383    f64 tile totals (6 x 8)
;;   384..447  f64 row scales (6 used)
;;   448..639  4-byte tile lanes (f32 sums or i32 sums, 6 x 8)
;;   640..     f64 column scales (8 per scale block; INT8 has one block)
;;   FP8 packed B follows the column scales: k * 32 bytes per panel, then one 32-row block of packed A.
;;   INT8 packed B starts at 704: k * 8 bytes per panel. The scalar arm reads the same packs and runs no v128 code.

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

;; Sign-extends one byte in [0, 255] to i64.
(def- vf8-sx ((x i64)) -> i64 (return (sar (shl x 56) 56)))

;; Widens count scales, step elements apart, to f64 at d.
(def- vf8-scales ((w (ptr f64 mut)) (d i64) (s (ptr f32)) (so i64) (step i64) (count i64)) -> i64
  (let ((i i64 0))
    (while (< i count)
      (ptr-put-f64! w (+ d i) (f32->f64 (ptr-load-f32 s (+ so (* i step)))))
      (set! i (+ i 1)))
    (return 0)))

;; Stores zeros in an m x n matrix C, for k = 0.
(def- vf8-clear ((c (ptr f32 mut)) (ldc i64) (m i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let* ((j i64 (* i ldc)) (e i64 (+ j n)))
        (while (< j e)
          (ptr-put-f32! c j 0.0)
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Rounds one f64 total to f32, canonicalizing any zero to +0.0.
(def- vf8-round ((total f64)) -> f32
  (if (= (f64-eq total 0.0) 1) (return 0.0))
  (return (f64->f32 total)))

;; ---- FP8: packing (decode once, shared by the vector and scalar arms) ----

;; Decodes k rows of a full 8-column FP8 panel to f32, one 8-byte load per row.
(def- fp8-pack-b8 ((d (ptr u32 mut)) (o i64) (b i64) (ldb i64) (k i64) (base i64)) -> i64
  (let ((p i64 0))
    (while (< p k)
      (let-mv ((s (ptr u64 mut)) (z i64)) (call-leaf vf8-u64 (+ b (* p ldb)))
        (let ((x i64 (ptr-load-u64 s 0)) (e i64 (+ o (* p 8))))
          (ptr-put-u32! d e (table-ref Vf8Decode (+ base (bit-and x 255))))
          (ptr-put-u32! d (+ e 1) (table-ref Vf8Decode (+ base (bit-and (shr x 8) 255))))
          (ptr-put-u32! d (+ e 2) (table-ref Vf8Decode (+ base (bit-and (shr x 16) 255))))
          (ptr-put-u32! d (+ e 3) (table-ref Vf8Decode (+ base (bit-and (shr x 24) 255))))
          (ptr-put-u32! d (+ e 4) (table-ref Vf8Decode (+ base (bit-and (shr x 32) 255))))
          (ptr-put-u32! d (+ e 5) (table-ref Vf8Decode (+ base (bit-and (shr x 40) 255))))
          (ptr-put-u32! d (+ e 6) (table-ref Vf8Decode (+ base (bit-and (shr x 48) 255))))
          (ptr-put-u32! d (+ e 7) (table-ref Vf8Decode (+ base (bit-and (shr x 56) 255))))))
      (set! p (+ p 1)))
    (return 0)))

;; Decodes k rows of the last FP8 panel (nr < 8 columns) and repeats column 0 into the spare columns, so spare
;; lanes only ever repeat arithmetic that column 0 already needs.
(def- fp8-pack-b ((d (ptr u32 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (k i64) (base i64)) -> i64
  (let ((p i64 0))
    (while (< p k)
      (let* ((j i64 1) (s i64 (+ bo (* p ldb))) (e i64 (+ o (* p 8)))
             (first i64 (table-ref Vf8Decode (+ base (ptr-load-u8 b s)))))
        (ptr-put-u32! d e first)
        (while (< j nr)
          (ptr-put-u32! d (+ e j) (table-ref Vf8Decode (+ base (ptr-load-u8 b (+ s j)))))
          (set! j (+ j 1)))
        (while (< j 8)
          (ptr-put-u32! d (+ e j) first)
          (set! j (+ j 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Decodes one row of A to every fourth f32 from o, interleaving the four rows of a tile.
(def- fp8-pack-a ((d (ptr u32 mut)) (o i64) (words (ptr u64)) (row (ptr u8)) (k i64) (base i64)) -> i64
  (let ((p i64 0) (full i64 (bit-and k -8)))
    (while (< p full)
      (let ((x i64 (ptr-load-u64 words (sar p 3))) (e i64 (+ o (* p 4))))
        (ptr-put-u32! d e (table-ref Vf8Decode (+ base (bit-and x 255))))
        (ptr-put-u32! d (+ e 4) (table-ref Vf8Decode (+ base (bit-and (shr x 8) 255))))
        (ptr-put-u32! d (+ e 8) (table-ref Vf8Decode (+ base (bit-and (shr x 16) 255))))
        (ptr-put-u32! d (+ e 12) (table-ref Vf8Decode (+ base (bit-and (shr x 24) 255))))
        (ptr-put-u32! d (+ e 16) (table-ref Vf8Decode (+ base (bit-and (shr x 32) 255))))
        (ptr-put-u32! d (+ e 20) (table-ref Vf8Decode (+ base (bit-and (shr x 40) 255))))
        (ptr-put-u32! d (+ e 24) (table-ref Vf8Decode (+ base (bit-and (shr x 48) 255))))
        (ptr-put-u32! d (+ e 28) (table-ref Vf8Decode (+ base (bit-and (shr x 56) 255)))))
      (set! p (+ p 8)))
    (while (< p k)
      (ptr-put-u32! d (+ o (* p 4)) (table-ref Vf8Decode (+ base (ptr-load-u8 row p))))
      (set! p (+ p 1)))
    (return 0)))

;; ---- FP8: tiles (4 x 8) ----

;; Genuine 4-lane v128 tile: four rows by eight columns of f32 sums over kc decoded steps. Each B row loads once as
;; two f32x4 vectors and serves all four rows through v128-f32x4-mul and v128-f32x4-add. Rows from mr on repeat
;; row 0, so spare lanes raise no spurious FP exceptions.
(def- fp8-tile-v128 ((tl (ptr f32 mut)) (w (ptr f32)) (ao i64) (bo i64) (kc i64) (mr i64)) -> i64
  (let* ((z v128 (v128-splat-f32 0.0)) (c00 v128 z) (c01 v128 z) (c10 v128 z) (c11 v128 z)
         (c20 v128 z) (c21 v128 z) (c30 v128 z) (c31 v128 z) (i i64 0)
         (r1 i64 (if (> mr 1) 1 0)) (r2 i64 (if (> mr 2) 2 0)) (r3 i64 (if (> mr 3) 3 0)))
    (while (< i kc)
      (let* ((q i64 (+ bo (* i 8))) (p i64 (+ ao (* i 4)))
             (b0 v128 (ptr-load-v128 w q)) (b1 v128 (ptr-load-v128 w (+ q 4))))
        (let ((x v128 (v128-splat-f32 (ptr-load-f32 w p))))
          (set! c00 (v128-f32x4-add c00 (v128-f32x4-mul x b0)))
          (set! c01 (v128-f32x4-add c01 (v128-f32x4-mul x b1))))
        (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ p r1)))))
          (set! c10 (v128-f32x4-add c10 (v128-f32x4-mul x b0)))
          (set! c11 (v128-f32x4-add c11 (v128-f32x4-mul x b1))))
        (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ p r2)))))
          (set! c20 (v128-f32x4-add c20 (v128-f32x4-mul x b0)))
          (set! c21 (v128-f32x4-add c21 (v128-f32x4-mul x b1))))
        (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ p r3)))))
          (set! c30 (v128-f32x4-add c30 (v128-f32x4-mul x b0)))
          (set! c31 (v128-f32x4-add c31 (v128-f32x4-mul x b1)))))
      (set! i (+ i 1)))
    (ptr-put-v128! tl 0 c00)
    (ptr-put-v128! tl 4 c01)
    (ptr-put-v128! tl 8 c10)
    (ptr-put-v128! tl 12 c11)
    (ptr-put-v128! tl 16 c20)
    (ptr-put-v128! tl 20 c21)
    (ptr-put-v128! tl 24 c30)
    (ptr-put-v128! tl 28 c31)
    (return 0)))

;; One-row form of fp8-tile-v128, so a single row never pays for four.
(def- fp8-tile1-v128 ((tl (ptr f32 mut)) (w (ptr f32)) (ao i64) (bo i64) (kc i64)) -> i64
  (let* ((z v128 (v128-splat-f32 0.0)) (c0 v128 z) (c1 v128 z) (i i64 0))
    (while (< i kc)
      (let ((x v128 (v128-splat-f32 (ptr-load-f32 w (+ ao (* i 4))))) (q i64 (+ bo (* i 8))))
        (set! c0 (v128-f32x4-add c0 (v128-f32x4-mul x (ptr-load-v128 w q))))
        (set! c1 (v128-f32x4-add c1 (v128-f32x4-mul x (ptr-load-v128 w (+ q 4))))))
      (set! i (+ i 1)))
    (ptr-put-v128! tl 0 c0)
    (ptr-put-v128! tl 4 c1)
    (return 0)))

;; Best packed scalar form over the same decoded packs, with the exact same operations per cell: eight f32
;; accumulators per row, or a plain dot product per cell when the panel holds at most four real columns.
(def- fp8-tile-scalar ((tl (ptr f32 mut)) (w (ptr f32)) (ao i64) (bo i64) (kc i64) (rows i64) (nr i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (if (<= nr 4)
        (let ((j i64 0))
          (while (< j nr)
            (let ((s f32 0.0) (i i64 0))
              (while (< i kc)
                (set! s (f32+ s (f32* (ptr-load-f32 w (+ (+ ao r) (* i 4))) (ptr-load-f32 w (+ (+ bo j) (* i 8))))))
                (set! i (+ i 1)))
              (ptr-put-f32! tl (+ (* r 8) j) s))
            (set! j (+ j 1))))
        (let* ((s0 f32 0.0) (s1 f32 0.0) (s2 f32 0.0) (s3 f32 0.0)
               (s4 f32 0.0) (s5 f32 0.0) (s6 f32 0.0) (s7 f32 0.0) (i i64 0))
          (while (< i kc)
            (let ((x f32 (ptr-load-f32 w (+ (+ ao r) (* i 4)))) (q i64 (+ bo (* i 8))))
              (set! s0 (f32+ s0 (f32* x (ptr-load-f32 w q))))
              (set! s1 (f32+ s1 (f32* x (ptr-load-f32 w (+ q 1)))))
              (set! s2 (f32+ s2 (f32* x (ptr-load-f32 w (+ q 2)))))
              (set! s3 (f32+ s3 (f32* x (ptr-load-f32 w (+ q 3)))))
              (set! s4 (f32+ s4 (f32* x (ptr-load-f32 w (+ q 4)))))
              (set! s5 (f32+ s5 (f32* x (ptr-load-f32 w (+ q 5)))))
              (set! s6 (f32+ s6 (f32* x (ptr-load-f32 w (+ q 6)))))
              (set! s7 (f32+ s7 (f32* x (ptr-load-f32 w (+ q 7))))))
            (set! i (+ i 1)))
          (let ((d i64 (* r 8)))
            (ptr-put-f32! tl d s0)
            (ptr-put-f32! tl (+ d 1) s1)
            (ptr-put-f32! tl (+ d 2) s2)
            (ptr-put-f32! tl (+ d 3) s3)
            (ptr-put-f32! tl (+ d 4) s4)
            (ptr-put-f32! tl (+ d 5) s5)
            (ptr-put-f32! tl (+ d 6) s6)
            (ptr-put-f32! tl (+ d 7) s7))))
      (set! r (+ r 1)))
    (return 0)))

;; Scales one run of f32 tile sums by row scale * w[cs + col] in f64 and joins the f64 totals, valid corner only.
(def- fp8-accum ((w (ptr f64 mut)) (tl (ptr f32)) (cs i64) (first i64) (rows i64) (cols i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((s f64 (ptr-load-f64 w (+ 48 r))) (j i64 0) (row i64 (* r 8)))
        (while (< j cols)
          (let ((x f64 (f64* (f32->f64 (ptr-load-f32 tl (+ row j))) (f64* s (ptr-load-f64 w (+ cs j)))))
                (acc f64 0.0))
            (if (= first 0) (set! acc (ptr-load-f64 w (+ row j))))
            (ptr-put-f64! w (+ row j) (f64+ acc x)))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Computes one 4 x 8 FP8 tile over k steps. Runs of f32 sums end after 256 steps and at every scale block
;; boundary, and each run joins the f64 totals at full accuracy.
(def- fp8-cell ((w (ptr f64 mut)) (tl (ptr f32 mut)) (wf (ptr f32)) (ao i64) (bo i64) (k i64) (bs i64)
                (blocks i64) (sa (ptr f32)) (so i64) (mr i64) (nr i64) (vec i64)) -> i64
  (let ((p i64 0) (blk i64 0) (stop i64 (if (and (> bs 0) (< bs k)) bs k)))
    (while (< p k)
      (let ((kc i64 (if (< (- stop p) 256) (- stop p) 256)))
        (if (= vec 1)
          (if (= mr 1)
            (call-leaf fp8-tile1-v128 tl wf (+ ao (* p 4)) (+ bo (* p 8)) kc)
            (call-leaf fp8-tile-v128 tl wf (+ ao (* p 4)) (+ bo (* p 8)) kc mr))
          (call-leaf fp8-tile-scalar tl wf (+ ao (* p 4)) (+ bo (* p 8)) kc mr nr))
        (call-leaf vf8-scales w 48 sa (+ so blk) blocks mr)
        (call-leaf fp8-accum w tl (+ 80 (* blk 8)) (if (= p 0) 1 0) mr nr)
        (set! p (+ p kc))
        (if (= p stop)
          (progn
            (set! blk (+ blk 1))
            (set! stop (if (< (- k p) bs) k (+ p bs)))))))
    (return 0)))

;; Rounds the scaled f64 totals of a tile once to f32 and stores its valid corner into C at co.
(def- fp8-emit ((w (ptr f64)) (c (ptr f32 mut)) (co i64) (ldc i64) (rows i64) (cols i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0) (d i64 (+ co (* r ldc))) (row i64 (* r 8)))
        (while (< j cols)
          (ptr-put-f32! c (+ d j) (call-leaf vf8-round (ptr-load-f64 w (+ row j))))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Runs a checked FP8 call on the 64-byte aligned workspace at ws: pack B once, then 32-row blocks of A.
(def- fp8-run ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
               (bs i64) (c (ptr f32 mut)) (ldc i64) (ws i64) (vec i64) (base i64)) -> i64
  (let-mv ((w (ptr f64 mut)) (z0 i64)) (call-leaf vf8-f64 ws)
    (let-mv ((wf (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 ws)
      (let-mv ((tl (ptr f32 mut)) (z2 i64)) (call-leaf vf8-f32 (+ ws 448))
        (let-mv ((wi (ptr u32 mut)) (z3 i64)) (call-leaf vf8-u32 ws)
          (let* ((blocks i64 (call-leaf vf8-blocks k bs)) (pb i64 (+ 160 (* blocks 16))) (j i64 0) (ic i64 0)
                 (pa i64 (+ pb (* k (bit-and (+ n 7) -8)))))
            (while (< j n)
              (if (>= (- n j) 8)
                (call-leaf fp8-pack-b8 wi (+ pb (* j k)) (+ (ptr-addr b) j) ldb k base)
                (call-leaf fp8-pack-b wi (+ pb (* j k)) b j ldb (- n j) k base))
              (set! j (+ j 8)))
            (while (< ic m)
              (let ((mc i64 (if (< (- m ic) 32) (- m ic) 32)) (i i64 0))
                (while (< i mc)
                  (let ((q i64 (bit-and i -4)) (row i64 (+ (ptr-addr a) (* (+ ic i) lda))))
                    (let-mv ((rq (ptr u64 mut)) (z5 i64)) (call-leaf vf8-u64 row)
                      (let-mv ((rb (ptr u8 mut)) (z6 i64)) (call-leaf vf8-u8 row)
                        (call-leaf fp8-pack-a wi (+ pa (+ (* q k) (- i q))) rq rb k base))))
                  (set! i (+ i 1)))
                (set! j 0)
                (while (< j n)
                  (let ((nr i64 (if (< (- n j) 8) (- n j) 8)) (blk i64 0))
                    (while (< blk blocks)
                      (call-leaf vf8-scales w (+ 80 (* blk 8)) sb (+ (* j blocks) blk) blocks nr)
                      (set! blk (+ blk 1)))
                    (set! i 0)
                    (while (< i mc)
                      (let ((mr i64 (if (< (- mc i) 4) (- mc i) 4)))
                        (call-leaf fp8-cell w tl wf (+ pa (* i k)) (+ pb (* j k)) k bs blocks sa
                                   (* (+ ic i) blocks) mr nr vec)
                        (call-leaf fp8-emit w c (+ (* (+ ic i) ldc) j) ldc mr nr))
                      (set! i (+ i 4))))
                  (set! j (+ j 8))))
              (set! ic (+ ic 32)))
            (return 0)))))))

;; ---- INT8: packing and tiles (6 x 8, widening i8 -> i16 -> i32) ----

;; Copies k rows of an 8-column INT8 panel into the workspace, repeating column 0 into spare columns.
(def- w8-pack-b ((d (ptr u64 mut)) (dw (ptr u8 mut)) (o i64) (b (ptr u8)) (bo i64) (ldb i64) (nr i64) (k i64)) -> i64
  (let ((p i64 0))
    (while (< p k)
      (let ((s i64 (+ bo (* p ldb))) (e i64 (+ o (* p 8))))
        (if (= nr 8)
          (let-mv ((sq (ptr u64 mut)) (z i64)) (call-leaf vf8-u64 (+ (ptr-addr b) s))
            (ptr-put-u64! d (sar e 3) (ptr-load-u64 sq 0)))
          (let ((j i64 1) (first i64 (ptr-load-u8 b s)))
            (ptr-put-u8! dw e first)
            (while (< j nr)
              (ptr-put-u8! dw (+ e j) (ptr-load-u8 b (+ s j)))
              (set! j (+ j 1)))
            (while (< j 8)
              (ptr-put-u8! dw (+ e j) first)
              (set! j (+ j 1))))))
      (set! p (+ p 1)))
    (return 0)))

;; Genuine v128 INT8 tile: six rows by eight columns over kc steps. Each packed B row widens once from i8 to i16
;; and each splatted A byte multiplies it with the lo and hi widening multiplies into i32x4 accumulators. Rows
;; from mr on repeat row 0. kc is at most 131071, so no i32 sum can overflow. Six rows measured far faster than
;; four on x86-64, where the compiler gives this form the better register allocation.
(def- w8-tile-v128 ((tl (ptr u8 mut)) (a (ptr u8)) (ao i64) (lda i64) (bq (ptr u64)) (bo i64) (kc i64)
                    (mr i64)) -> i64
  (let* ((z v128 (v128-splat-i32 0)) (c00 v128 z) (c01 v128 z) (c10 v128 z) (c11 v128 z)
         (c20 v128 z) (c21 v128 z) (c30 v128 z) (c31 v128 z) (c40 v128 z) (c41 v128 z) (c50 v128 z) (c51 v128 z)
         (i i64 0) (d1 i64 (if (> mr 1) lda 0)) (d2 i64 (if (> mr 2) (* 2 lda) 0))
         (d3 i64 (if (> mr 3) (* 3 lda) 0)) (d4 i64 (if (> mr 4) (* 4 lda) 0))
         (d5 i64 (if (> mr 5) (* 5 lda) 0)))
    (while (< i kc)
      (let ((bv v128 (v128-widen-lo-i8->i16 (v128-splat-i64 (ptr-load-u64 bq (+ bo i)))))
            (p i64 (+ ao i)))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a p)))))
          (set! c00 (v128-i32x4-add c00 (v128-mull-lo-i16->i32 bv x)))
          (set! c01 (v128-i32x4-add c01 (v128-mull-hi-i16->i32 bv x))))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a (+ p d1))))))
          (set! c10 (v128-i32x4-add c10 (v128-mull-lo-i16->i32 bv x)))
          (set! c11 (v128-i32x4-add c11 (v128-mull-hi-i16->i32 bv x))))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a (+ p d2))))))
          (set! c20 (v128-i32x4-add c20 (v128-mull-lo-i16->i32 bv x)))
          (set! c21 (v128-i32x4-add c21 (v128-mull-hi-i16->i32 bv x))))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a (+ p d3))))))
          (set! c30 (v128-i32x4-add c30 (v128-mull-lo-i16->i32 bv x)))
          (set! c31 (v128-i32x4-add c31 (v128-mull-hi-i16->i32 bv x))))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a (+ p d4))))))
          (set! c40 (v128-i32x4-add c40 (v128-mull-lo-i16->i32 bv x)))
          (set! c41 (v128-i32x4-add c41 (v128-mull-hi-i16->i32 bv x))))
        (let ((x v128 (v128-splat-i16 (call-leaf vf8-sx (ptr-load-u8 a (+ p d5))))))
          (set! c50 (v128-i32x4-add c50 (v128-mull-lo-i16->i32 bv x)))
          (set! c51 (v128-i32x4-add c51 (v128-mull-hi-i16->i32 bv x))))
      (set! i (+ i 1))))
    (ptr-put-v128! tl 0 c00)
    (ptr-put-v128! tl 16 c01)
    (ptr-put-v128! tl 32 c10)
    (ptr-put-v128! tl 48 c11)
    (ptr-put-v128! tl 64 c20)
    (ptr-put-v128! tl 80 c21)
    (ptr-put-v128! tl 96 c30)
    (ptr-put-v128! tl 112 c31)
    (ptr-put-v128! tl 128 c40)
    (ptr-put-v128! tl 144 c41)
    (ptr-put-v128! tl 160 c50)
    (ptr-put-v128! tl 176 c51)
    (return 0)))

;; Best packed scalar INT8 form over the same packed B panels: eight i64 accumulators per row, or a plain dot
;; product per cell when the panel holds fewer than four real columns. Sums land as i32 lanes, like the tile.
;; Both loops sign-extend each byte inline as (sar (shl x 56) 56). Calling vf8-sx here looks equivalent in the
;; source, but -O2 keeps eleven real calls in this leaf, and that call per byte more than doubles the scalar
;; time. Spelling the shifts out is what makes this arm an honest baseline for the tile.
(def- w8-tile-scalar ((tl (ptr u32 mut)) (a (ptr u8)) (ao i64) (lda i64) (wb (ptr u8)) (bo i64) (kc i64)
                      (rows i64) (nr i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (if (< nr 4)
        (let ((j i64 0))
          (while (< j nr)
            (let ((s i64 0) (i i64 0))
              (while (< i kc)
                (set! s (+ s (* (sar (shl (ptr-load-u8 a (+ (+ ao (* r lda)) i)) 56) 56)
                                (sar (shl (ptr-load-u8 wb (+ (+ bo j) (* i 8))) 56) 56))))
                (set! i (+ i 1)))
              (ptr-put-u32! tl (+ (* r 8) j) (bit-and s 4294967295)))
            (set! j (+ j 1))))
        (let* ((s0 i64 0) (s1 i64 0) (s2 i64 0) (s3 i64 0)
               (s4 i64 0) (s5 i64 0) (s6 i64 0) (s7 i64 0) (i i64 0))
          (while (< i kc)
            (let ((x i64 (sar (shl (ptr-load-u8 a (+ (+ ao (* r lda)) i)) 56) 56)) (q i64 (+ bo (* i 8))))
              (set! s0 (+ s0 (* x (sar (shl (ptr-load-u8 wb q) 56) 56))))
              (set! s1 (+ s1 (* x (sar (shl (ptr-load-u8 wb (+ q 1)) 56) 56))))
              (set! s2 (+ s2 (* x (sar (shl (ptr-load-u8 wb (+ q 2)) 56) 56))))
              (set! s3 (+ s3 (* x (sar (shl (ptr-load-u8 wb (+ q 3)) 56) 56))))
              (set! s4 (+ s4 (* x (sar (shl (ptr-load-u8 wb (+ q 4)) 56) 56))))
              (set! s5 (+ s5 (* x (sar (shl (ptr-load-u8 wb (+ q 5)) 56) 56))))
              (set! s6 (+ s6 (* x (sar (shl (ptr-load-u8 wb (+ q 6)) 56) 56))))
              (set! s7 (+ s7 (* x (sar (shl (ptr-load-u8 wb (+ q 7)) 56) 56)))))
            (set! i (+ i 1)))
          (let ((d i64 (* r 8)))
            (ptr-put-u32! tl d (bit-and s0 4294967295))
            (ptr-put-u32! tl (+ d 1) (bit-and s1 4294967295))
            (ptr-put-u32! tl (+ d 2) (bit-and s2 4294967295))
            (ptr-put-u32! tl (+ d 3) (bit-and s3 4294967295))
            (ptr-put-u32! tl (+ d 4) (bit-and s4 4294967295))
            (ptr-put-u32! tl (+ d 5) (bit-and s5 4294967295))
            (ptr-put-u32! tl (+ d 6) (bit-and s6 4294967295))
            (ptr-put-u32! tl (+ d 7) (bit-and s7 4294967295)))))
      (set! r (+ r 1)))
    (return 0)))

;; Adds one chunk of exact i32 sums to the f64 totals, valid corner only. f64 holds every sum for k up to 2^30.
(def- w8-accum ((w (ptr f64 mut)) (tl (ptr u32)) (first i64) (rows i64) (cols i64)) -> i64
  (let ((i i64 0) (e i64 (* rows 8)))
    (while (< i e)
      (let ((j i64 0))
        (while (< j cols)
          (let ((x f64 (i64->f64 (sar (shl (ptr-load-u32 tl (+ i j)) 32) 32))) (acc f64 0.0))
            (if (= first 0) (set! acc (ptr-load-f64 w (+ i j))))
            (ptr-put-f64! w (+ i j) (f64+ acc x)))
          (set! j (+ j 1))))
      (set! i (+ i 8)))
    (return 0)))

;; Scales the exact f64 totals by row scale * column scale, rounds once to f32 and stores the valid corner.
(def- w8-emit ((w (ptr f64)) (c (ptr f32 mut)) (co i64) (ldc i64) (rows i64) (cols i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((s f64 (ptr-load-f64 w (+ 48 r))) (j i64 0) (d i64 (+ co (* r ldc))) (row i64 (* r 8)))
        (while (< j cols)
          (ptr-put-f32! c (+ d j)
                        (call-leaf vf8-round (f64* (ptr-load-f64 w (+ row j)) (f64* s (ptr-load-f64 w (+ 80 j))))))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Stores the valid corner of an i32 tile into C at co.
(def- w8-store ((tl (ptr u32)) (c (ptr u32 mut)) (co i64) (ldc i64) (rows i64) (cols i64)) -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((j i64 0) (d i64 (+ co (* r ldc))))
        (while (< j cols)
          (ptr-put-u32! c (+ d j) (ptr-load-u32 tl (+ (* r 8) j)))
          (set! j (+ j 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Computes one 6 x 8 INT8 tile. The scaled result runs in chunks of at most 131071 steps, whose i32 sums cannot
;; overflow, and each chunk joins the exact f64 totals. The raw result takes all steps at once (k is checked).
;; Only a tile with at least four real rows and four real columns takes the v128 tile, because measurement puts
;; the crossover there. That one test covers calls with m < 4, leftover row tiles of one to three rows, and
;; panels of one to three columns, so token 1 never pays for lanes or rows that the result doesn't need.
(def- w8-cell ((w (ptr f64 mut)) (tw (ptr u32 mut)) (tb (ptr u8 mut)) (a (ptr u8)) (ao i64) (lda i64)
               (bq (ptr u64)) (wb (ptr u8)) (bo i64) (k i64) (raw i64) (mr i64) (nr i64) (vec i64)) -> i64
  (let ((p i64 0))
    (while (< p k)
      (let ((kc i64 (if (< (- k p) 131071) (- k p) 131071)))
        (if (and (= vec 1) (>= mr 4) (>= nr 4))
          (call-leaf w8-tile-v128 tb a (+ ao p) lda bq (sar (+ bo (* p 8)) 3) kc mr)
          (call-leaf w8-tile-scalar tw a (+ ao p) lda wb (+ bo (* p 8)) kc mr nr))
        (if (= raw 0) (call-leaf w8-accum w tw (if (= p 0) 1 0) mr nr))
        (set! p (+ p kc))))
    (return 0)))

;; Runs a checked INT8 call on the 64-byte aligned workspace at ws. raw = 1 stores INT32 sums and ignores scales.
(def- w8-run ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
              (raw i64) (c (ptr f32 mut)) (ldc i64) (ws i64) (vec i64)) -> i64
  (let-mv ((w (ptr f64 mut)) (z0 i64)) (call-leaf vf8-f64 ws)
    (let-mv ((tw (ptr u32 mut)) (z1 i64)) (call-leaf vf8-u32 (+ ws 448))
      (let-mv ((tb (ptr u8 mut)) (z2 i64)) (call-leaf vf8-u8 (+ ws 448))
        (let-mv ((wb (ptr u8 mut)) (z3 i64)) (call-leaf vf8-u8 ws)
          (let-mv ((bq (ptr u64 mut)) (z4 i64)) (call-leaf vf8-u64 ws)
            (let-mv ((cu (ptr u32 mut)) (z5 i64)) (call-leaf vf8-u32 (ptr-addr c))
              (let ((j i64 0))
                (while (< j n)
                  (call-leaf w8-pack-b bq wb (+ 704 (* j k)) b j ldb (if (< (- n j) 8) (- n j) 8) k)
                  (set! j (+ j 8)))
                (set! j 0)
                (while (< j n)
                  (let ((nr i64 (if (< (- n j) 8) (- n j) 8)) (i i64 0))
                    (if (= raw 0) (call-leaf vf8-scales w 80 sb j 1 nr))
                    (while (< i m)
                      (let ((mr i64 (if (< (- m i) 6) (- m i) 6)))
                        (if (= raw 0) (call-leaf vf8-scales w 48 sa i 1 mr))
                        (call-leaf w8-cell w tw tb a (* i lda) lda bq wb (+ 704 (* j k)) k raw mr nr vec)
                        (if (= raw 1)
                          (call-leaf w8-store tw cu (+ (* i ldc) j) ldc mr nr)
                          (call-leaf w8-emit w c (+ (* i ldc) j) ldc mr nr)))
                      (set! i (+ i 6))))
                  (set! j (+ j 8)))
                (return 0)))))))))

;; Call-level vector routing: narrow or shallow shapes run the packed scalar arm, where the fixed tile work
;; can't pay. INT8 adds its per-tile four-row and four-column gate in w8-cell.
(def- vf8-vec ((simd i64) (n i64) (k i64)) -> i64
  (return (if (and (= simd 1) (>= n 4) (>= k 8)) 1 0)))

;; Checks and runs an FP8 call. base is 0 for E4M3FN and 256 for E5M2.
(def- fp8-gemm ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32)) (sb (ptr f32))
                (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64) (simd i64) (base i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) bs (ptr-addr c)
                     ldc (ptr-addr ws) wl (call-leaf v128_fp8_ws_len m n k bs))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf fp8-run m n k a lda b ldb sa sb bs c ldc (bit-and (+ (ptr-addr ws) 63) -64)
                     (call-leaf vf8-vec simd n k) base)))

;; C = A * B for E4M3FN A and B with scales. Each element sums runs of at most 256 f32 products, scales each run
;; in f64 by its block scales and rounds the f64 total to f32 once. A zero total gives +0.0.
(def v128_fp8_e4m3_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)
                             (simd i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl simd 0)))

;; v128_fp8_e4m3_gemm_f32 for E5M2 A and B, whose infinities and NaNs follow IEEE rules.
(def v128_fp8_e5m2_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64) (sa (ptr f32))
                             (sb (ptr f32)) (bs i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)
                             (simd i64)) -> i64
  (return (call-leaf fp8-gemm m n k a lda b ldb sa sb bs c ldc ws wl simd 256)))

;; C[i][j] = f32(f64(sum) * (sa[i] * sb[j])) for signed INT8 A and B, where sum is the exact dot product.
;; A zero sum gives +0.0.
(def v128_w8a8_gemm_i8 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                        (sa (ptr f32)) (sb (ptr f32)) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64)
                        (simd i64)) -> i64
  (if (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb (ptr-addr sa) (ptr-addr sb) 0 (ptr-addr c)
                     ldc (ptr-addr ws) wl (call-leaf v128_w8a8_ws_len m n k))
          0)
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf vf8-clear c ldc m n)))
  (return (call-leaf w8-run m n k a lda b ldb sa sb 0 c ldc (bit-and (+ (ptr-addr ws) 63) -64)
                     (call-leaf vf8-vec simd n k))))

;; C = A * B in exact INT32 for signed INT8 A and B. k is at most 131071.
(def v128_w8a8_gemm_i32 ((m i64) (n i64) (k i64) (a (ptr u8)) (lda i64) (b (ptr u8)) (ldb i64)
                         (c (ptr u32 mut)) (ldc i64) (ws (ptr u8 mut)) (wl i64) (simd i64)) -> i64
  (if (or (> k 131071)
        (!= (call-leaf vf8-check m n k (ptr-addr a) lda (ptr-addr b) ldb 0 0 -1 (ptr-addr c) ldc (ptr-addr ws) wl
                       (call-leaf v128_w8a8_ws_len m n k))
            0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (let-mv ((cf (ptr f32 mut)) (z0 i64)) (call-leaf vf8-f32 (ptr-addr c))
    (if (= k 0) (return (call-leaf vf8-clear cf ldc m n)))
    (let-mv ((s (ptr f32 mut)) (z1 i64)) (call-leaf vf8-f32 (ptr-addr ws))
      (return (call-leaf w8-run m n k a lda b ldb s s 1 cf ldc (bit-and (+ (ptr-addr ws) 63) -64)
                         (call-leaf vf8-vec simd n k))))))
  )))

;; x86-64 keeps full unsigned 64-bit validation, including synthetic high spans.
(def v128-fp8-w8a8-x64-policy ()
  (quote (
;; Check a full unsigned half-open span pair; the endpoint 2^64 is unrepresentable.
(def- vf8-hit ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (return (if (and (> pn 0) (> qn 0) (u< p (+ q qn)) (u< q (+ p pn))) 1 0)))
;; Check one span for wraparound past the end of the 64-bit address space.
(def- vf8-wraps ((p i64) (n i64)) -> i64
  (return (if (u< (+ p n) p) 1 0)))
;; Identity untag on x86-64.
(def- vf8-untag ((a i64)) -> i64
  (return a))
  )))

;; AArch64 strips only the top byte for validation, never for memory access.
(def v128-fp8-w8a8-a64-policy ()
  (quote (
;; Overlap on the low 56 bits; different tags with the same low bits still hit.
(def- vf8-hit ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (let ((x i64 (bit-and p 0x00ffffffffffffff)) (y i64 (bit-and q 0x00ffffffffffffff)))
    (return (if (and (> pn 0) (> qn 0) (u< x (+ y qn)) (u< y (+ x pn))) 1 0))))
;; A half-open end may equal 2^56 but neither range may cross into its tag byte.
(def- vf8-wraps ((p i64) (n i64)) -> i64
  (let ((x i64 (bit-and p 0x00ffffffffffffff)))
    (if (= x 0)
      (return (if (> n 0) 1 0)))
    (return (if (u> n (- 72057594037927936 x)) 1 0))))
;; Strip the tag byte for null and bounds checks only.
(def- vf8-untag ((a i64)) -> i64
  (return (bit-and a 0x00ffffffffffffff)))
  )))

;; Select the x86-64 address policy alongside the shared leaves.
(def v128-fp8-w8a8-x64 () (append (v128-fp8-w8a8-common) (v128-fp8-w8a8-x64-policy)))
;; Select the AArch64 address policy alongside the same arithmetic leaves.
(def v128-fp8-w8a8-a64 () (append (v128-fp8-w8a8-common) (v128-fp8-w8a8-a64-policy)))
