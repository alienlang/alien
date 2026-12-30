;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_stats.als -- Portable 128-bit statistics kernels in Typed Alien-S
;;;
;;; Column mean and variance, EMA update, row L2 normalization and row Pearson correlation of f32 data, for baseline
;;; x86-64 (SSE2) and AArch64 (NEON). There is no heap, libc, import or mutable state. Build it like this:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_stats.als --quoted-def v128-stats-x64 \
;;;     --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v128_stats.o
;;; v128-stats-x64 is for x86-64-linux and x86-64-none, v128-stats-a64 for aarch64-linux and aarch64-none.
;;;
;;; DANGER: the compiler can't tell a wrong --quoted-def, and the object still builds. v128-stats-x64 on AArch64 takes a
;;; tagged null for memory and tagged aliases for separate buffers. v128-stats-a64 on x86-64 refuses valid buffers whose
;;; addresses differ only in the top byte. Never ship either. The test suite builds the second one on purpose, to run the
;;; AArch64 checks on an x86-64 host.
;;;
;;; Calling convention. The kernels mirror simd_v512_stats.als, with one more argument at the end:
;;;   - simd is a mode that the caller owns: v128_stats_init(0) gives 1, for vectors, and any other argument (2 and -1
;;;     too) gives 0, for scalar code. v128_stats_has_simd(mode) is 1 only for mode 1. A host maps ALIEN_NO_SIMD=1 to
;;;     init(1). Neither call reads the environment or stores anything, so callers with different modes never interfere.
;;;   - The four kernels return 0 on success, in both modes, or -1 before any write. They never return 1.
;;;     v128_stats_check_overlap is a predicate: 1 if two byte ranges overlap or one runs past the last address, else 0.
;;;   - Matrices are row-major. n, d and rows are in [0, 2^30], and buffers have the size that these imply. No pointer may
;;;     be null, even for empty work. Pointers need no alignment.
;;;   - Columns need n > ddof, with ddof 0 or 1. beta is in [0, 1]. eps is positive and may be infinite. The checks of
;;;     beta and eps compare bits, so a NaN raises no flag.
;;;   - Outputs may not overlap inputs or each other. Only the EMA and L2 kernels also accept dst equal to their input.
;;;     Pearson's x and y may overlap. Empty work writes nothing.
;;;
;;; Addresses. x86-64 checks all 64 bits. AArch64 ignores the top byte of an address (TBI), so every check there uses the
;;; low 56 bits: a tagged null is null, a span may end at 2^56 but not past it, and pointers with different tags to the
;;; same bytes overlap, which also means that they are not equal for in-place use. Loads and stores always use the
;;; caller's pointer with its tag.
;;;
;;; Accuracy, for round-to-nearest with gradual underflow. u is 2^-24. The scalar arm computes in f64 and rounds each
;;; result once, like the fallback of simd_v512_stats.als.
;;;   - Columns: x86-64 vectors give the bits of the scalar arm, except for NaN payloads. On AArch64, FMLA rounds each
;;;     square and its sum once, so there a variance can differ in its last place.
;;;   - EMA: with r the exact result and w = min(beta, 1 - beta), a vector result is within
;;;     u * |r| + 3.01 * u * w * |src - dst| + 2^-149 of r. A zero can have the other sign. Each block of 16 elements (from
;;;     the start of the call), and then each group of 4, uses the scalar formula if it has a NaN or a magnitude of 2^127 or
;;;     more, and so do the last n mod 4 elements. Splitting a call at multiples of 16 into parts of at least 16 elements
;;;     keeps every bit.
;;;   - L2: a normal vector result is within 6e-7 relative.
;;;   - Pearson: a vector result is within 1.2e-5 absolute by a worst-case count of roundings. Random rows stay below 1e-6.
;;; EMA, L2 and Pearson use no fused operation, so their bits are the same on both targets, except for NaN payloads.
;;;
;;; Exceptions. Finite inputs raise neither INVALID nor DIVBYZERO, and OVERFLOW only if a result overflows f32.
;;;
;;; Short calls use scalar code where vectors would not pay: columns below 8 rows or 4 columns, EMA below 16 elements,
;;; L2 rows below 12 and Pearson rows below 24. So does an EMA with 0 < beta < 2^-126. For rows whose largest magnitude
;;; is outside [2^-38, 2^56), L2 computes the norm in f64 (while still scaling with a normal f32 reciprocal when in
;;; range) and Pearson uses its scalar f64 path; EMA blocks at 2^127 or more also fall back to scalar code after scan. That
;;; costs more than the scalar arm alone: up to 1.25x its time for a short L2 or Pearson row, and for an EMA with every
;;; block at 2^127 1.52x at n = 16, about as much up to n = 31, and 1.25x at n = 4096. A column with a NaN or an infinity
;;; is computed twice.

;; Kernels for both address models. Always select them with one of the two complete modules below.
(def v128-stats-kernels ()
  '(
;; Turn a host's ALIEN_NO_SIMD policy into a caller-owned mode: 0 selects vectors, all else scalar.
(def v128_stats_init ((off i64)) -> i64 (return (if (= off 0) 1 0)))

;; Report the arm that a mode selects. Only 1 enables vectors.
(def v128_stats_has_simd ((simd i64)) -> i64 (return (if (= simd 1) 1 0)))

;; Return 1 if two byte ranges share a byte or a nonempty one runs past the last address, else 0. mask holds the address
;; bits that the target translates, and so it is also the last address.
(def- stats-clash ((a u64) (an u64) (b u64) (bn u64) (mask u64)) -> i64
  (let ((p u64 (bit-and a mask)) (q u64 (bit-and b mask)))
    (if (or (and (!= an 0) (u> (- an 1) (- mask p))) (and (!= bn 0) (u> (- bn 1) (- mask q)))) (return 1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (if (u<= p q) (u< (- q p) an) (u< (- p q) bn)) 1 0))))

;; The same for a caller's ranges. Like v512_stats_check_overlap, this is a predicate and no status: 1 means unsafe.
(def v128_stats_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (return (call-leaf stats-clash a an b bn (call-leaf stats-mask))))

;; ---- Column moments ----

;; Two-pass f64 moments of columns j to end - 1.
(def- stats-col-scalar ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64)
                        (j i64) (end i64) (count f64) (df f64)) -> i64
  (while (< j end)
    (let ((i i64 0) (p i64 j) (sum f64 0.0) (ss f64 0.0))
      (while (< i n)
        (set! sum (f64+ sum (f32->f64 (load-f32 x p))))
        (set! i (+ i 1))
        (set! p (+ p d)))
      (let ((m f64 (f64/ sum count)))
        (set! i 0)
        (set! p j)
        (while (< i n)
          (let ((dx f64 (f64- (f32->f64 (load-f32 x p)) m)))
            (set! ss (f64+ ss (f64* dx dx))))
          (set! i (+ i 1))
          (set! p (+ p d)))
        (put-f32! mean j (f64->f32 m))
        (put-f32! var j (f64->f32 (f64/ ss df)))))
    (set! j (+ j 1)))
  (return 0))

;; The same two passes over columns j to j + 3. There is no packed f32-to-f64 conversion, so integer shifts move the
;; sign, exponent and fraction of each f32 into an f64. The exponent is not rebased, which leaves x * 2^-896 exactly,
;; for zeros and subnormals too, and multiplying by 2^896 gives x. Only NaN and infinity (exponent 255) come out wrong.
;; Their columns are found from the largest high half of |x| and computed again with scalar code.
(def- stats-col-tile ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64)
                      (j i64) (count f64) (df f64)) -> i64
  (local-buf tile 48)
  (let ((unit f64x2 (v128-splat-f64 (bits->f64 0x77f0000000000000))) (i i64 0) (p i64 j)
        ;; Adding zero bytes types an i32 mask as bytes, which the bitwise operations want.
        (mag u8x16 (v128-i8x16-add (v128-splat-i32 0x7fffffff) (v128-splat-i32 0)))
        (sign u8x16 (v128-i8x16-add (v128-splat-i32 0x80000000) (v128-splat-i32 0)))
        (top i16x8 (v128-splat-i16 0)) (a f64x2 (v128-splat-f64 0.0)) (b f64x2 (v128-splat-f64 0.0)))
    (while (< i n)
      (let* ((v v128 (load-v128-u8 x p)) (w v128 (v128-u8x16-and v mag)) (lo i32x4 (v128-i32x4-shl v 29))
             (hi i32x4 (v128-i32x4-add (v128-i32x4-lshr w 3) (v128-u8x16-and v sign))))
        (set! top (v128-i16x8-max top w))
        (set! a (v128-fma-f64 a (v128-unpacklo-i32 lo hi) unit))
        (set! b (v128-fma-f64 b (v128-unpackhi-i32 lo hi) unit)))
      (set! i (+ i 1))
      (set! p (+ p d)))
    (put-v128! tile 0 a)
    (put-v128! tile 16 b)
    (put-v128! tile 32 top)
    (let ((m0 f64 (f64/ (load-f64 tile 0) count)) (m1 f64 (f64/ (load-f64 tile 8) count))
          (m2 f64 (f64/ (load-f64 tile 16) count)) (m3 f64 (f64/ (load-f64 tile 24) count)))
      (put-f32! mean j (f64->f32 m0))
      (put-f32! mean (+ j 1) (f64->f32 m1))
      (put-f32! mean (+ j 2) (f64->f32 m2))
      (put-f32! mean (+ j 3) (f64->f32 m3))
      (let ((ma f64x2 (v128-unpacklo-f64 (v128-splat-f64 (f64- 0.0 m0)) (v128-splat-f64 (f64- 0.0 m1))))
            (mb f64x2 (v128-unpacklo-f64 (v128-splat-f64 (f64- 0.0 m2)) (v128-splat-f64 (f64- 0.0 m3)))))
        (set! a (v128-splat-f64 0.0))
        (set! b (v128-splat-f64 0.0))
        (set! i 0)
        (set! p j)
        (while (< i n)
          (let* ((v v128 (load-v128-u8 x p)) (lo i32x4 (v128-i32x4-shl v 29))
                 (hi i32x4 (v128-i32x4-add (v128-i32x4-lshr (v128-u8x16-and v mag) 3) (v128-u8x16-and v sign)))
                 (da f64x2 (v128-fma-f64 ma (v128-unpacklo-i32 lo hi) unit))
                 (db f64x2 (v128-fma-f64 mb (v128-unpackhi-i32 lo hi) unit)))
            (set! a (v128-fma-f64 a da da))
            (set! b (v128-fma-f64 b db db)))
          (set! i (+ i 1))
          (set! p (+ p d)))))
    (put-v128! tile 0 a)
    (put-v128! tile 16 b)
    (put-f32! var j (f64->f32 (f64/ (load-f64 tile 0) df)))
    (put-f32! var (+ j 1) (f64->f32 (f64/ (load-f64 tile 8) df)))
    (put-f32! var (+ j 2) (f64->f32 (f64/ (load-f64 tile 16) df)))
    (put-f32! var (+ j 3) (f64->f32 (f64/ (load-f64 tile 24) df)))
    (if (u>= (load-u32 tile 32) 0x7f800000) (call-leaf stats-col-scalar x mean var n d j (+ j 1) count df))
    (if (u>= (load-u32 tile 36) 0x7f800000) (call-leaf stats-col-scalar x mean var n d (+ j 1) (+ j 2) count df))
    (if (u>= (load-u32 tile 40) 0x7f800000) (call-leaf stats-col-scalar x mean var n d (+ j 2) (+ j 3) count df))
    (if (u>= (load-u32 tile 44) 0x7f800000) (call-leaf stats-col-scalar x mean var n d (+ j 3) (+ j 4) count df))
    (return 0)))

;; Mean and population (ddof 0) or sample (ddof 1) variance of each column of a row-major n * d matrix.
(def v128_stats_col_mean_var_f32 ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64) (ddof i64)
                                  (simd i64)) -> i64
  (let ((mask u64 (call-leaf stats-mask)))
    (if (or (= (bit-and (ptr-addr x) mask) 0) (= (bit-and (ptr-addr mean) mask) 0) (= (bit-and (ptr-addr var) mask) 0)
            (u> n 1073741824) (u> d 1073741824) (u> ddof 1) (<= n ddof)) (return -1))
    (let ((col i64 (* d 4)) (size i64 (* (* n d) 4)))
      (if (or (= (call-leaf stats-clash (ptr-addr x) size (ptr-addr mean) col mask) 1)
              (= (call-leaf stats-clash (ptr-addr x) size (ptr-addr var) col mask) 1)
              (= (call-leaf stats-clash (ptr-addr mean) col (ptr-addr var) col mask) 1)) (return -1))))
  (let ((j i64 0) (count f64 (i64->f64 n)) (df f64 (i64->f64 (- n ddof))))
    (if (and (= simd 1) (>= n 8) (>= d 4))
      ;; Two or three last columns take a tile that repeats columns before them. That writes the same values again.
      (while (>= (- d j) 2)
        (if (< (- d j) 4) (set! j (- d 4)))
        (call-leaf stats-col-tile x mean var n d j count df)
        (set! j (+ j 4))))
    (return (call-leaf stats-col-scalar x mean var n d j d count df))))

;; ---- EMA ----

;; Apply the recurrence in f64 to elements i to end and round each result once.
(def- stats-ema-scalar ((dst (ptr f32 mut)) (src (ptr f32)) (i i64) (end i64) (beta f64)) -> i64
  (let ((gamma f64 (f64- 1.0 beta)))
    (while (< i end)
      (let ((a f64 (f32->f64 (load-f32 dst i))) (b f64 (f32->f64 (load-f32 src i))))
        (put-f32! dst i (f64->f32 (f64+ (f64* beta a) (f64* gamma b)))))
      (set! i (+ i 1)))
    (return 0)))

;; Update elements i to end in groups of 4. A group with a NaN, an infinity or a magnitude of 2^127 or more goes to the
;; scalar loop, since a difference in it could overflow. So do the last elements that do not fill a group.
(def- stats-ema-groups ((dst (ptr f32 mut)) (src (ptr f32)) (i i64) (end i64) (beta f64) (w f32) (swap i64)) -> i64
  (let ((s f32x4 (v128-splat-f32 w)) (mag u8x16 (v128-i8x16-add (v128-splat-i32 0x7fffffff) (v128-splat-i32 0))))
    (while (<= (+ i 4) end)
      (let* ((a f32x4 (load-v128-f32 dst i)) (b f32x4 (load-v128-f32 src i))
             (u i16x8 (v128-i16x8-max (v128-u8x16-and (load-v128-u8 dst i) mag) (v128-u8x16-and (load-v128-u8 src i) mag)))
             (v i16x8 (v128-i16x8-max u (v128-shuffle-f32 u u 78))))
        (if (< (v128-extract-i32 (v128-i16x8-max v (v128-shuffle-f32 v v 177)) 0) 0x7f000000)
          (if (= swap 1)
            (put-v128-f32! dst i (v128-f32x4-add b (v128-f32x4-mul s (v128-f32x4-sub a b))))
            (put-v128-f32! dst i (v128-f32x4-add a (v128-f32x4-mul s (v128-f32x4-sub b a)))))
          (call-leaf stats-ema-scalar dst src i (+ i 4) beta)))
      (set! i (+ i 4)))
    (return (call-leaf stats-ema-scalar dst src i end beta))))

;; Update all n elements, 16 at a time while the largest magnitude of a block allows it.
(def- stats-ema-wide ((dst (ptr f32 mut)) (src (ptr f32)) (n i64) (beta f64) (w f32) (swap i64)) -> i64
  (let ((i i64 0) (s f32x4 (v128-splat-f32 w)) (full i64 (bit-and n -16))
        (mag u8x16 (v128-i8x16-add (v128-splat-i32 0x7fffffff) (v128-splat-i32 0))))
    (while (< i full)
      (let ((u i16x8 (v128-i16x8-max (v128-u8x16-and (load-v128-u8 dst i) mag) (v128-u8x16-and (load-v128-u8 src i) mag)))
            (end i64 (+ i 16)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 dst (+ i 4)) mag)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 src (+ i 4)) mag)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 dst (+ i 8)) mag)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 src (+ i 8)) mag)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 dst (+ i 12)) mag)))
        (set! u (v128-i16x8-max u (v128-u8x16-and (load-v128-u8 src (+ i 12)) mag)))
        (set! u (v128-i16x8-max u (v128-shuffle-f32 u u 78)))
        (if (>= (v128-extract-i32 (v128-i16x8-max u (v128-shuffle-f32 u u 177)) 0) 0x7f000000)
          (progn (call-leaf stats-ema-scalar dst src i end beta) (set! i end)))
        (while (< i end)
          (let ((a f32x4 (load-v128-f32 dst i)) (b f32x4 (load-v128-f32 src i)))
            (if (= swap 1)
              (put-v128-f32! dst i (v128-f32x4-add b (v128-f32x4-mul s (v128-f32x4-sub a b))))
              (put-v128-f32! dst i (v128-f32x4-add a (v128-f32x4-mul s (v128-f32x4-sub b a))))))
          (set! i (+ i 4)))))
    (return (call-leaf stats-ema-groups dst src full n beta w swap))))

;; dst = beta * dst + (1 - beta) * src for each element. The vector form is a + w * (b - a), where w is the smaller of
;; beta and 1 - beta and a is the operand with the larger weight. Rounding w to f32 affects only the difference term;
;; subsequent f32 rounding can still accumulate error or stall repeated updates.
(def v128_stats_ema_update_f32 ((dst (ptr f32 mut)) (src (ptr f32)) (n i64) (beta f64) (simd i64)) -> i64
  (let ((mask u64 (call-leaf stats-mask)) (bytes i64 (* n 4)))
    (if (or (= (bit-and (ptr-addr dst) mask) 0) (= (bit-and (ptr-addr src) mask) 0) (u> n 1073741824)
            (and (u> (f64->bits beta) 0x3ff0000000000000) (!= (f64->bits beta) 0x8000000000000000))) (return -1))
    ;; In place there is only one span to check.
    (if (= (call-leaf stats-clash (ptr-addr dst) bytes (ptr-addr src) (if (= (ptr-addr dst) (ptr-addr src)) 0 bytes) mask) 1)
      (return -1)))
  ;; A positive beta below the normal f32 range would lose its precision or vanish.
  (if (and (= simd 1) (>= n 16) (or (= (f64-eq beta 0.0) 1) (= (f64-ge beta 1.1754943508222875e-38) 1)))
    (if (= (f64-ge beta 0.5) 1)
      (return (call-leaf stats-ema-wide dst src n beta (f64->f32 (f64- 1.0 beta)) 0))
      (return (call-leaf stats-ema-wide dst src n beta (f64->f32 beta) 1))))
  (return (call-leaf stats-ema-scalar dst src 0 n beta)))

;; ---- Rows ----

;; Return 1 if the largest magnitude m of the row is in [2^-38, 2^56). Then no sum of 128 f32 squares, of elements or of
;; differences between them, can overflow. Underflow does no harm either: a difference of one unit in the last place of m
;; still has a normal square, and the total of anything smaller is negligible next to m^2. The last d mod 4 elements count
;; too, although the callers sum them in f64: one large value there moves the mean, and the second pass of Pearson takes
;; the mean from every f32 element. Every caller has d >= 12, so an overlapping vector can read the last 4 elements.
(def- stats-row-safe ((x (ptr f32)) (off i64) (d i64)) -> i64
  (let ((i i64 off) (end i64 (+ off d)) (a i16x8 (v128-splat-i16 0)) (b i16x8 (v128-splat-i16 0))
        (mag u8x16 (v128-i8x16-add (v128-splat-i32 0x7fffffff) (v128-splat-i32 0))))
    (while (<= (+ i 16) end)
      (set! a (v128-i16x8-max (v128-i16x8-max a (v128-u8x16-and (load-v128-u8 x i) mag))
                              (v128-u8x16-and (load-v128-u8 x (+ i 4)) mag)))
      (set! b (v128-i16x8-max (v128-i16x8-max b (v128-u8x16-and (load-v128-u8 x (+ i 8)) mag))
                              (v128-u8x16-and (load-v128-u8 x (+ i 12)) mag)))
      (set! i (+ i 16)))
    (while (<= (+ i 4) end)
      (set! a (v128-i16x8-max a (v128-u8x16-and (load-v128-u8 x i) mag)))
      (set! i (+ i 4)))
    (set! a (v128-i16x8-max a (v128-u8x16-and (load-v128-u8 x (- end 4)) mag)))
    (set! a (v128-i16x8-max a b))
    (set! a (v128-i16x8-max a (v128-shuffle-f32 a a 78)))
    (return (if (u< (- (v128-extract-i32 (v128-i16x8-max a (v128-shuffle-f32 a a 177)) 0) 0x2c800000) 0x2f000000) 1 0))))

;; f64 norm of one row. Every finite f32 square is exact in f64.
(def- stats-norm-scalar ((x (ptr f32)) (off i64) (d i64)) -> f64
  (let ((i i64 off) (end i64 (+ off d)) (ss f64 0.0))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! ss (f64+ ss (f64* v v))))
      (set! i (+ i 1)))
    (return (f64-sqrt ss))))

;; Norm from f32 squares. A lane adds at most 10 squares before its block joins an f64 total, which bounds the error.
(def- stats-norm-wide ((x (ptr f32)) (off i64) (d i64)) -> f64
  (if (= (call-leaf stats-row-safe x off d) 0) (return (call-leaf stats-norm-scalar x off d)))
  (let ((i i64 off) (end i64 (+ off d)) (ss f64 0.0))
    (while (<= (+ i 4) end)
      (let ((stop i64 (if (< (- end i) 128) end (+ i 128)))
            (a f32x4 (v128-splat-f32 0.0)) (b f32x4 (v128-splat-f32 0.0))
            (c f32x4 (v128-splat-f32 0.0)) (e f32x4 (v128-splat-f32 0.0)))
        (while (<= (+ i 16) stop)
          (let ((p f32x4 (load-v128-f32 x i)) (q f32x4 (load-v128-f32 x (+ i 4)))
                (r f32x4 (load-v128-f32 x (+ i 8))) (s f32x4 (load-v128-f32 x (+ i 12))))
            (set! a (v128-f32x4-add a (v128-f32x4-mul p p)))
            (set! b (v128-f32x4-add b (v128-f32x4-mul q q)))
            (set! c (v128-f32x4-add c (v128-f32x4-mul r r)))
            (set! e (v128-f32x4-add e (v128-f32x4-mul s s))))
          (set! i (+ i 16)))
        (while (<= (+ i 4) stop)
          (let ((p f32x4 (load-v128-f32 x i))) (set! a (v128-f32x4-add a (v128-f32x4-mul p p))))
          (set! i (+ i 4)))
        (set! ss (f64+ ss (f32->f64 (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add a b) (v128-f32x4-add c e))))))))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i)))) (set! ss (f64+ ss (f64* v v))))
      (set! i (+ i 1)))
    (return (f64-sqrt ss))))

;; Divide one row in f64, for any denominator.
(def- stats-scale-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (d i64) (denom f64)) -> i64
  (let ((i i64 off) (end i64 (+ off d)))
    (while (< i end)
      (put-f32! dst i (f64->f32 (f64/ (f32->f64 (load-f32 x i)) denom)))
      (set! i (+ i 1)))
    (return 0)))

;; Multiply one row by a finite, normal f32 reciprocal.
(def- stats-scale-wide ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (d i64) (scale f32)) -> i64
  (let ((v f32x4 (v128-splat-f32 scale)) (i i64 off) (end i64 (+ off d)))
    (while (<= (+ i 4) end)
      (put-v128-f32! dst i (v128-f32x4-mul (load-v128-f32 x i) v))
      (set! i (+ i 4)))
    (while (< i end)
      (put-f32! dst i (f32* (load-f32 x i) scale))
      (set! i (+ i 1)))
    (return 0)))

;; max(norm, eps), with 1 for a zero row and NaN for a NaN norm.
(def- stats-l2-denom ((norm f64) (eps f64)) -> f64
  (return
    (cond
      ((= (f64-eq norm 0.0) 1) 1.0)
      ((= (f64-lt norm eps) 1) eps)
      (t norm))))

;; Divide each row by max(norm, eps). A zero row keeps its signed zeros.
(def v128_stats_row_l2_normalize_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (rows i64) (d i64) (eps f64) (simd i64)) -> i64
  (let ((mask u64 (call-leaf stats-mask)))
    (if (or (= (bit-and (ptr-addr dst) mask) 0) (= (bit-and (ptr-addr x) mask) 0) (u> rows 1073741824) (u> d 1073741824)
            (u> (- (f64->bits eps) 1) 0x7fefffffffffffff)) (return -1))
    (let ((bytes i64 (* (* rows d) 4)))
      (if (= (call-leaf stats-clash (ptr-addr dst) bytes (ptr-addr x) (if (= (ptr-addr dst) (ptr-addr x)) 0 bytes) mask) 1)
        (return -1))))
  (if (= d 0) (return 0))
  (let ((off i64 0) (end i64 (* rows d)))
    (if (and (= simd 1) (>= d 12))
      (while (< off end)
        (let ((denom f64 (call-leaf stats-l2-denom (call-leaf stats-norm-wide x off d) eps)))
          (if (and (= (f64-ge denom 1e-38) 1) (= (f64-le denom 8e37) 1))
            (call-leaf stats-scale-wide dst x off d (f64->f32 (f64/ 1.0 denom)))
            (call-leaf stats-scale-scalar dst x off d denom)))
        (set! off (+ off d)))
      (while (< off end)
        (call-leaf stats-scale-scalar dst x off d (call-leaf stats-l2-denom (call-leaf stats-norm-scalar x off d) eps))
        (set! off (+ off d))))
    (return 0)))

;; Correlation from centered sums. NaN sums propagate, and a zero variance gives 0.
(def- stats-corr ((xx f64) (yy f64) (xy f64)) -> f64
  (if (or (!= (f64-eq xx xx) 1) (!= (f64-eq yy yy) 1)) (return (f64+ xx yy)))
  (if (or (= (f64-eq xx 0.0) 1) (= (f64-eq yy 0.0) 1)) (return 0.0))
  (let ((r f64 (f64/ xy (f64-sqrt (f64* xx yy)))))
    ;; The sums round independently, so a perfect correlation can land just outside [-1, 1].
    (if (= (f64-gt r 1.0) 1) (return 1.0))
    (if (= (f64-lt r -1.0) 1) (return -1.0))
    (return r)))

;; Two-pass f64 correlation, relative to the first elements so that constant rows have a variance of exactly 0.
(def- stats-pearson-scalar ((x (ptr f32)) (y (ptr f32)) (off i64) (d i64)) -> f64
  (let ((bx f64 (f32->f64 (load-f32 x off))) (by f64 (f32->f64 (load-f32 y off)))
        (i i64 off) (end i64 (+ off d)) (mx f64 0.0) (my f64 0.0))
    (while (< i end)
      (set! mx (f64+ mx (f64- (f32->f64 (load-f32 x i)) bx)))
      (set! my (f64+ my (f64- (f32->f64 (load-f32 y i)) by)))
      (set! i (+ i 1)))
    (let ((n f64 (i64->f64 d)) (xx f64 0.0) (yy f64 0.0) (xy f64 0.0))
      (set! mx (f64/ mx n))
      (set! my (f64/ my n))
      (set! i off)
      (while (< i end)
        (let ((dx f64 (f64- (f64- (f32->f64 (load-f32 x i)) bx) mx))
              (dy f64 (f64- (f64- (f32->f64 (load-f32 y i)) by) my)))
          (set! xx (f64+ xx (f64* dx dx)))
          (set! yy (f64+ yy (f64* dy dy)))
          (set! xy (f64+ xy (f64* dx dy))))
        (set! i (+ i 1)))
      (return (call-leaf stats-corr xx yy xy)))))

;; Sums of x - bx, y - by, their squares and their product, as five f64 in out. Each lane adds at most 16 terms in f32.
(def- stats-moments ((x (ptr f32)) (y (ptr f32)) (off i64) (d i64) (bx f32) (by f32) (out (slice u8 mut))) -> i64
  (if (< (len out) 40) (return -1))
  (let ((cx f32x4 (v128-splat-f32 bx)) (cy f32x4 (v128-splat-f32 by)) (i i64 off) (end i64 (+ off d))
        (sx f64 0.0) (sy f64 0.0) (xx f64 0.0) (yy f64 0.0) (xy f64 0.0))
    (while (<= (+ i 4) end)
      (let ((stop i64 (if (< (- end i) 64) end (+ i 64))) (u f32x4 (v128-splat-f32 0.0)) (v f32x4 (v128-splat-f32 0.0))
            (a f32x4 (v128-splat-f32 0.0)) (b f32x4 (v128-splat-f32 0.0)) (c f32x4 (v128-splat-f32 0.0)))
        (while (<= (+ i 4) stop)
          (let ((dx f32x4 (v128-f32x4-sub (load-v128-f32 x i) cx)) (dy f32x4 (v128-f32x4-sub (load-v128-f32 y i) cy)))
            (set! u (v128-f32x4-add u dx))
            (set! v (v128-f32x4-add v dy))
            (set! a (v128-f32x4-add a (v128-f32x4-mul dx dx)))
            (set! b (v128-f32x4-add b (v128-f32x4-mul dy dy)))
            (set! c (v128-f32x4-add c (v128-f32x4-mul dx dy))))
          (set! i (+ i 4)))
        (set! sx (f64+ sx (f32->f64 (v128-reduce-add-f32 u))))
        (set! sy (f64+ sy (f32->f64 (v128-reduce-add-f32 v))))
        (set! xx (f64+ xx (f32->f64 (v128-reduce-add-f32 a))))
        (set! yy (f64+ yy (f32->f64 (v128-reduce-add-f32 b))))
        (set! xy (f64+ xy (f32->f64 (v128-reduce-add-f32 c))))))
    (while (< i end)
      (let ((dx f64 (f64- (f32->f64 (load-f32 x i)) (f32->f64 bx))) (dy f64 (f64- (f32->f64 (load-f32 y i)) (f32->f64 by))))
        (set! sx (f64+ sx dx))
        (set! sy (f64+ sy dy))
        (set! xx (f64+ xx (f64* dx dx)))
        (set! yy (f64+ yy (f64* dy dy)))
        (set! xy (f64+ xy (f64* dx dy))))
      (set! i (+ i 1)))
    (put-f64! out 0 sx)
    (put-f64! out 8 sy)
    (put-f64! out 16 xx)
    (put-f64! out 24 yy)
    (put-f64! out 32 xy)
    (return 0)))

;; One pass about a first guess at each mean, from 4 elements spread over the row so that a trend does not spoil it. The
;; guess is exact for a constant row, which therefore gives 0. Subtracting the square of the mean cancels too much if a
;; guess is more than a standard deviation off, so then repeat once about the means just found. Rounding those to f32
;; costs at most half a unit in the last place of the elements, and then at least half of the sum of squares remains.
(def- stats-pearson-wide ((x (ptr f32)) (y (ptr f32)) (off i64) (d i64)) -> f64
  (local-buf sums 40)
  (if (or (= (call-leaf stats-row-safe x off d) 0) (= (call-leaf stats-row-safe y off d) 0))
    (return (call-leaf stats-pearson-scalar x y off d)))
  (let* ((n f64 (i64->f64 d)) (h i64 (shr d 3))
         (p i64 (+ off h)) (q i64 (+ off (* 3 h))) (r i64 (+ off (* 5 h))) (s i64 (+ off (* 7 h)))
         (bx f32 (f32* 0.25 (f32+ (f32+ (load-f32 x p) (load-f32 x q)) (f32+ (load-f32 x r) (load-f32 x s)))))
         (by f32 (f32* 0.25 (f32+ (f32+ (load-f32 y p) (load-f32 y q)) (f32+ (load-f32 y r) (load-f32 y s))))))
    (call-leaf stats-moments x y off d bx by sums)
    (let ((sx f64 (load-f64 sums 0)) (sy f64 (load-f64 sums 8)))
      (if (or (= (f64-gt (f64/ (f64* sx sx) n) (f64* 0.5 (load-f64 sums 16))) 1)
              (= (f64-gt (f64/ (f64* sy sy) n) (f64* 0.5 (load-f64 sums 24))) 1))
        (call-leaf stats-moments x y off d (f64->f32 (f64+ (f32->f64 bx) (f64/ sx n)))
                   (f64->f32 (f64+ (f32->f64 by) (f64/ sy n))) sums)))
    (let* ((sx f64 (load-f64 sums 0)) (sy f64 (load-f64 sums 8)) (mx f64 (f64/ sx n)) (my f64 (f64/ sy n)))
      (return (call-leaf stats-corr (f64- (load-f64 sums 16) (f64* sx mx)) (f64- (load-f64 sums 24) (f64* sy my))
                         (f64- (load-f64 sums 32) (f64* sx my)))))))

;; Pearson correlation of each row of x with the same row of y, or 0 if either row is constant.
(def v128_stats_row_pearson_corr_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (y (ptr f32)) (rows i64) (d i64) (simd i64)) -> i64
  (let ((mask u64 (call-leaf stats-mask)))
    (if (or (= (bit-and (ptr-addr dst) mask) 0) (= (bit-and (ptr-addr x) mask) 0) (= (bit-and (ptr-addr y) mask) 0)
            (u> rows 1073741824) (u> d 1073741824)) (return -1))
    (let ((out i64 (* rows 4)) (size i64 (* (* rows d) 4)))
      (if (or (= (call-leaf stats-clash (ptr-addr dst) out (ptr-addr x) size mask) 1)
              (= (call-leaf stats-clash (ptr-addr dst) out (ptr-addr y) size mask) 1)) (return -1))))
  (if (= d 0) (return 0))
  (let ((i i64 0) (off i64 0))
    (if (and (= simd 1) (>= d 24))
      (while (< i rows)
        (put-f32! dst i (f64->f32 (call-leaf stats-pearson-wide x y off d)))
        (set! i (+ i 1))
        (set! off (+ off d)))
      (while (< i rows)
        (put-f32! dst i (f64->f32 (call-leaf stats-pearson-scalar x y off d)))
        (set! i (+ i 1))
        (set! off (+ off d))))
    (return 0)))
))

;; x86-64 uses all 64 bits of an address.
(def v128-stats-x64-mask ()
  '((def- stats-mask () -> u64 (return 0xffffffffffffffff))))

;; AArch64 ignores the top byte (TBI), so every check there uses the low 56 bits.
(def v128-stats-a64-mask ()
  '((def- stats-mask () -> u64 (return 0x00ffffffffffffff))))

;; Complete module for x86-64-linux and x86-64-none.
(def v128-stats-x64 () (append (v128-stats-kernels) (v128-stats-x64-mask)))

;; Complete module for aarch64-linux and aarch64-none.
(def v128-stats-a64 () (append (v128-stats-kernels) (v128-stats-a64-mask)))
