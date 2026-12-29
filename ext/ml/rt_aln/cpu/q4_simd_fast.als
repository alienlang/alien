;;; ext/ml/rt_aln/cpu/q4_simd_fast.als -- Blocked 128-bit SIMD GEMM and GEMV over GGML Q4_0 and Q8_0 weights
;;;
;;; Freestanding Typed Alien-S: no heap, no libc and no constant pool. Build with --allow-fp-simd.
;;;
;;; CPU requirements, which the kernels do not check. The caller must, before the first call:
;;;   x86-64   SSSE3, for the pshufb that expands Q4_0 weights. Baseline x86-64 has only SSE2: test CPUID leaf 1, ECX
;;;            bit 9, or the ssse3 flag in /proc/cpuinfo.
;;;   AArch64  baseline NEON. An object built with --a64-dotprod uses SDOT and needs DotProd: bit 20 of AT_HWCAP on
;;;            Linux. Nothing in an object tells how it was built, so require the bit for one that you did not build.
;;;
;;;   qsimd_q4_0_gemm       C[m,n] = A[m,k] * W[n,k]^T, f32 A. qsimd_q8_0_gemm is the same for Q8_0 weights.
;;;   qsimd_q4_0_gemv       y[n] = W[n,k] * x[k], f32 x. qsimd_q8_0_gemv is the same for Q8_0 weights.
;;;   qsimd_q4_0_gemm_q8a   C[m,n] = A[m,k] * W[n,k]^T with Q8_0 rows in A. qsimd_q8_0_gemm_q8a takes Q8_0 weights.
;;;
;;;   qsimd_q4_simd_fast_abi  the ABI number. A loader compares it before it trusts any other symbol of a shared object.
;;;
;;; Weight rows are contiguous runs of ceil(k / 32) blocks, each a scale and 32 weights:
;;;   Q4_0  16 bytes; byte i holds weight i in its low nibble and weight 16 + i in its high nibble, both biased by 8.
;;;   Q8_0  32 signed bytes.
;;; The scale is binary16 (18 and 34 byte blocks) when `wide` is 0 and binary32 (20 and 36) when it is 1. In a q8a GEMM
;;; bit 0 of `wide` is the width of W's scales and bit 1 that of A's. Weights past k in the last block are ignored. A,
;;; C, x and y are dense row-major f32; lda and ldc count elements.
;;;
;;; Every buffer is a pointer and its length in bytes. The result is 0, or -1 for a dimension or stride outside [0, 2^30],
;;; a stride shorter than its row, a bad `wide`, a null buffer, a negative length, a buffer too short for the shape, or
;;; an overlap. Every argument is checked before anything is written, even for an empty product: m = 0 or n = 0 then
;;; writes nothing and k = 0 stores zeros. The bound on dimensions keeps every size and byte offset below 2^63.
;;;
;;; Neither the output (C or y) nor ws may overlap the other or any input (A or x, and W), over the whole lengths passed.
;;; Every kernel checks that itself and returns -1 without touching a buffer. A and W may share bytes.
;;; qsimd_check_overlap runs the same check alone. The leaves below the entry points trust their arguments, and none of
;;; them is exported.
;;;
;;; The caller supplies ws, at least 21,824 bytes that no other running call uses. Its contents need not be set. The
;;; compiler keeps bounds checks inside loops over a leaf's own stack buffers, so a stack workspace would be slower.
;;;   0      result of one register tile
;;;   64     f32 scales of one row, up to 128 blocks
;;;   576    one row's expanded bytes, up to 512, or the padded tail of x
;;;   1088   f32 weight panel (8,192 bytes), or packed activation bytes (2,048) and their scales from 3136
;;;   3392   packed weight bytes for 32 rows (16,384), and their scales from 19776. A q8a GEMM with a binary32 scale packs
;;;          16 rows (8,192) and keeps the f64 sums of 64 x 16 results from 11584 (8,192)
;;;
;;; Numerics, in the caller's rounding and flush-to-zero modes:
;;;   GEMM      sums a * (scale * weight) in f32, in an order that depends only on k, so any split of m or n across
;;;             calls gives the same bits. A binary16 scale times a weight is exact; a binary32 product rounds once.
;;;             A finite scale of 2^121 or more can overflow when it meets its weight, which gives infinity.
;;;   GEMV      sums x * weight over each block in four f32 lanes, then multiplies the lanes by the scale. A row whose
;;;             largest |x|, largest scale and k allow a sum near the f32 limit runs as a scalar f64 sum of
;;;             x * (scale * weight) instead, rounded once. The choice reads only exponent bits, before any arithmetic
;;;             on the values they belong to, so it is the same on every target. A row with an infinity or a NaN also
;;;             takes the f64 sum.
;;;   q8a GEMM  multiplies each block's exact integer dot product by the exact product of its two scales. Two binary16
;;;             scales need only f32. When either is binary32, the products and their sum over all k are f64, rounded
;;;             once at the end.
;;; AArch64 fuses each vector multiply-add and x86-64 does not, so the two can differ in the last bits. Subnormal
;;; scales keep their value. Infinities and NaNs in A, x or a scale follow IEEE 754 through these formulas, and 0 times
;;; infinity is NaN. So an infinite scale gives NaN in a GEMM or GEMV if a weight or an operand of its block is 0, and
;;; in a q8a GEMM if the block's dot product is 0. Weights past k never matter, whatever their scale.
;;;
;;; Exception flags: no kernel raises FE_INVALID, FE_OVERFLOW or FE_DIVBYZERO, and none traps where those are enabled, if
;;; the operands are finite, the absolute terms of each result add up to at most 2^127 and, in a GEMM with f32
;;; activations, every scale is below 2^121. What ws holds on entry does not matter. Inexact, underflow and denormal
;;; flags mean nothing.

;; "QSIMD" in ASCII above a 20-bit version. Raise the version when an exported signature, the size of ws or the meaning
;; of an argument changes. cpu/fast_lowbit_gemm.aln expects the same number.
(def qsimd_q4_simd_fast_abi () -> i64
  (return 0x5153494D4400001))

;; ---- Argument checks ----

;; 1 when both sizes are in [0, 2^30].
(def- in_range ((x i64) (y i64)) -> i64
  (return (if (or (u> x 1073741824) (u> y 1073741824)) 0 1)))

;; 1 when `rows` rows of `cols` units, ld >= cols units apart, fit in len units. Dimensions that passed in_range keep
;; the size below 2^62.
(def- fits ((rows i64) (cols i64) (ld i64) (len i64)) -> i64
  (if (or (= rows 0) (= cols 0)) (return 1))
  (return (if (<= (+ (* (- rows 1) ld) cols) len) 1 0)))

;; 1 when the pn bytes at p and the qn bytes at q share none. Each start must lie at least one length past the other,
;; modulo 2^64.
(def- apart ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (if (or (= pn 0) (= qn 0)) (return 1))
  (return (if (and (u>= (- q p) pn) (u>= (- p q) qn)) 1 0)))

;; 1 when no length is negative and C and ws overlap neither each other nor A (or x) nor W. Takes addresses.
(def- disjoint ((a i64) (al i64) (w i64) (wl i64) (c i64) (cl i64) (ws i64) (sl i64)) -> i64
  (if (or (< al 0) (< wl 0) (< cl 0) (< sl 0)) (return 0))
  (if (or (= (call-leaf apart c cl a al) 0) (= (call-leaf apart c cl w wl) 0) (= (call-leaf apart c cl ws sl) 0))
    (return 0))
  (return (if (or (= (call-leaf apart ws sl a al) 0) (= (call-leaf apart ws sl w wl) 0)) 0 1)))

;; 1 when no buffer is null, ws is long enough and `disjoint` holds.
(def- buffers_ok ((a i64) (al i64) (w i64) (wl i64) (c i64) (cl i64) (ws i64) (sl i64)) -> i64
  (if (or (= a 0) (= w 0) (= c 0) (= ws 0)) (return 0))
  (if (< sl 21824) (return 0))
  (return (call-leaf disjoint a al w wl c cl ws sl)))

;; Returns 0 when C and ws overlap neither each other nor A (or x) nor W, and -1 when they do or a length is negative.
;; Every kernel runs the same check. For a GEMV, x is A and y is C. Nothing is read or written.
(def qsimd_check_overlap ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64)
                          (ws (ptr u8)) (sl i64)) -> i64
  (return (- (call-leaf disjoint (ptr-addr a) al (ptr-addr w) wl (ptr-addr c) cl (ptr-addr ws) sl) 1)))

;; Typed views of the bytes at an address, for scalar loads and stores. An index into one counts its elements.
(def- f32_view ((p i64)) -> (values (ptr f32 mut) (ptr u32 mut)) (return (values p p)))
(def- half_view ((p i64)) -> (values (ptr u16) (ptr f32)) (return (values p p)))
(def- f64_view ((p i64)) -> (values (ptr f64 mut) (ptr f32 mut)) (return (values p p)))

;; Blocks that hold k weights.
(def- block_count ((k i64)) -> i64
  (return (+ (shr k 5) (if (= (bit-and k 31) 0) 0 1))))

;; Bytes of one weight block.
(def- block_bytes ((q4 i64) (wide i64)) -> i64
  (return (+ (if (= q4 1) 18 34) (* wide 2))))

;; Zeroes an m x n output, for k = 0.
(def- zero_out ((c (ptr f32 mut)) (m i64) (n i64) (ldc i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let ((j i64 0) (row i64 (* i ldc)))
        (while (< j n)
          (ptr-put-f32! c (+ row j) 0.0)
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; ---- Unpacking weights ----

;; Packs the binary16 scales of the last nb < 4 blocks, hb halfwords apart, into the low lanes of one word.
(def- last_scales ((h (ptr u16)) (o i64) (hb i64) (nb i64)) -> i64
  (return (bit-or (ptr-load-u16 h o)
            (bit-or (if (> nb 1) (shl (ptr-load-u16 h (+ o hb)) 16) 0)
                    (if (> nb 2) (shl (ptr-load-u16 h (+ o (* hb 2))) 32) 0)))))

;; Writes the scales of nb blocks as consecutive f32 from byte 64 of ws. Binary16 scales convert four at a time, which
;; may store up to three zeros past the end. Moving their bits into place and multiplying by 2^112 rebases the exponent
;; exactly, subnormals included, and the sign rides on the multiplier. A group that holds an infinity or a NaN takes the
;; slower general conversion.
(def- read_scales ((ws (ptr u8 mut)) (w (ptr u8)) (off i64) (bb i64) (nb i64) (wide i64)) -> i64
  (let-mv ((h (ptr u16)) (f (ptr f32))) (call-leaf half_view (+ (ptr-addr w) off))
    (if (= wide 1)
      (let-mv ((s (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (+ (ptr-addr ws) 64))
        (let ((b i64 0) (o i64 0) (fb i64 (shr bb 2)))
          (while (< b nb)
            (ptr-put-f32! s b (ptr-load-f32 f o))
            (set! o (+ o fb)) (set! b (+ b 1)))))
      (let ((b i64 0) (o i64 0) (hb i64 (shr bb 1)) (z v128 (v128-splat-i16 0)) (up v128 (v128-splat-i16 8192)))
        (while (< b nb)
          (let* ((bits i64 (if (< (- nb b) 4) (call-leaf last_scales h o hb (- nb b))
                             (bit-or (bit-or (ptr-load-u16 h o) (shl (ptr-load-u16 h (+ o hb)) 16))
                                     (bit-or (shl (ptr-load-u16 h (+ o (* hb 2))) 32)
                                             (shl (ptr-load-u16 h (+ o (* hb 3))) 48))))))
            (put-v128-f32! ws (+ 64 (* b 4))
              (if (= (bit-and (+ (bit-and bits 0x7c007c007c007c00) 0x0400040004000400) 0x8000800080008000) 0)
                ;; 0x7780 is the upper half of 2^112 as f32.
                (v128-fma-f32 (v128-splat-f32 0.0)
                  (v128-mull-lo-i16->i32 (v128-splat-i64 (bit-and bits 0x7fff7fff7fff7fff)) up)
                  (v128-unpacklo-i16 z (v128-splat-i64 (bit-or (bit-and bits 0x8000800080008000) 0x7780778077807780))))
                (v128-f16x4->f32x4 (v128-splat-i64 bits)))))
          (set! o (+ o (* hb 4))) (set! b (+ b 4))))))
  (return 0))

;; Expands nb Q4_0 blocks to signed bytes from byte 576, each 16 times its weight. That scaling needs no nibble shift:
;; flipping the top bit of a high nibble in place is (n - 8) * 16, and a table maps the low nibbles.
(def- expand_q4 ((ws (ptr u8 mut)) (w (ptr u8)) (off i64) (bb i64) (nb i64)) -> i64
  (let ((b i64 0) (o i64 (+ off (- bb 16))) (d i64 576) (low v128 (v128-splat-u8 15)) (top v128 (v128-splat-u8 128))
        (table v128 (v128-unpacklo-f64 (v128-splat-i64 0xF0E0D0C0B0A09080) (v128-splat-i64 0x7060504030201000))))
    (while (< b nb)
      (let* ((v v128 (load-v128 w o)) (lo v128 (v128-u8x16-and v low)))
        (put-v128! ws d (v128-swizzle-u8 table lo))
        (put-v128! ws (+ d 16) (v128-u8x16-xor (v128-u8x16-xor v lo) top)))
      (set! o (+ o bb)) (set! d (+ d 32)) (set! b (+ b 1))))
  (return 0))

;; Copies the 32 signed bytes of each of nb Q8_0 blocks to byte 576 on.
(def- expand_q8 ((ws (ptr u8 mut)) (w (ptr u8)) (off i64) (bb i64) (nb i64)) -> i64
  (let ((b i64 0) (o i64 (+ off (- bb 32))) (d i64 576))
    (while (< b nb)
      (put-v128! ws d (load-v128 w o))
      (put-v128! ws (+ d 16) (load-v128 w (+ o 16)))
      (set! o (+ o bb)) (set! d (+ d 32)) (set! b (+ b 1))))
  (return 0))

;; ---- GEMM with f32 activations ----

;; Decodes column j of the f32 panel from the expanded bytes and the scales at s. The panel holds groups of four depths;
;; group g has the four weights of column j at byte g * 64 + j * 16. A Q8_0 byte v becomes the f32 2^23 + (v + 128) by
;; bit insertion, so one exact subtraction converts it. A Q4_0 byte is 16 times its weight; inserting it below 2^19
;; instead divides by 16 exactly. The subtraction is written as a multiply-add because only that form accepts integer
;; lanes as f32 without an extra instruction.
(def- pack_f32 ((ws (ptr u8 mut)) (s (ptr f32)) (nb i64) (j i64) (q4 i64)) -> i64
  (let ((b i64 0) (o i64 576) (d i64 (+ 1088 (* j 16))) (z v128 (v128-splat-u8 0)) (flip v128 (v128-splat-u8 128))
        (exp v128 (v128-splat-i16 (if (= q4 1) 0x4900 0x4B00))) (one v128 (v128-splat-f32 1.0))
        (bias v128 (v128-splat-f32 (if (= q4 1) -524296.0 -8388736.0))))
    (while (< b nb)
      (let ((sb v128 (v128-splat-f32 (ptr-load-f32 s b))) (half i64 0))
        (while (< half 2)
          (let* ((v v128 (v128-u8x16-xor (load-v128 ws o) flip))
                 (lo v128 (v128-unpacklo-u8 v z)) (hi v128 (v128-unpackhi-u8 v z)))
            (put-v128-f32! ws d (v128-f32x4-mul (v128-fma-f32 (v128-unpacklo-i16 lo exp) bias one) sb))
            (put-v128-f32! ws (+ d 64) (v128-f32x4-mul (v128-fma-f32 (v128-unpackhi-i16 lo exp) bias one) sb))
            (put-v128-f32! ws (+ d 128) (v128-f32x4-mul (v128-fma-f32 (v128-unpacklo-i16 hi exp) bias one) sb))
            (put-v128-f32! ws (+ d 192) (v128-f32x4-mul (v128-fma-f32 (v128-unpackhi-i16 hi exp) bias one) sb)))
          (set! o (+ o 16)) (set! d (+ d 256)) (set! half (+ half 1))))
      (set! b (+ b 1))))
  (return 0))

;; Register tile: two rows of A, lda elements apart from element ao, times a four-column panel over kc depths. Eight sums
;; of four lanes fit the 16 registers of x86-64 without a spill. Writes the 2 x 4 result to byte 0.
(def- tile_f32 ((ws (ptr u8 mut)) (a (ptr f32)) (ao i64) (lda i64) (kc i64)) -> i64
  (let* ((z v128 (v128-splat-f32 0.0)) (a00 v128 z) (a01 v128 z) (a02 v128 z) (a03 v128 z)
         (a10 v128 z) (a11 v128 z) (a12 v128 z) (a13 v128 z)
         (end i64 (+ ao (bit-and kc -4))) (i i64 ao) (d i64 1088) (r i64 (bit-and kc 3)))
    (while (< i end)
      (let ((x v128 (load-v128-f32 a i)) (y v128 (load-v128-f32 a (+ lda i))))
        (let ((w v128 (load-v128-f32 ws d)))
          (set! a00 (v128-fma-f32 a00 w x)) (set! a10 (v128-fma-f32 a10 w y)))
        (let ((w v128 (load-v128-f32 ws (+ d 16))))
          (set! a01 (v128-fma-f32 a01 w x)) (set! a11 (v128-fma-f32 a11 w y)))
        (let ((w v128 (load-v128-f32 ws (+ d 32))))
          (set! a02 (v128-fma-f32 a02 w x)) (set! a12 (v128-fma-f32 a12 w y)))
        (let ((w v128 (load-v128-f32 ws (+ d 48))))
          (set! a03 (v128-fma-f32 a03 w x)) (set! a13 (v128-fma-f32 a13 w y))))
      (set! i (+ i 4)) (set! d (+ d 64)))
    ;; One to three depths are left. Load exactly those elements of A; the panel is zero past kc.
    (if (> r 0)
      (let ((x v128 (v128-insert-f32 z 0 (ptr-load-f32 a i))) (y v128 (v128-insert-f32 z 0 (ptr-load-f32 a (+ lda i)))))
        (if (> r 1)
          (progn (set! x (v128-insert-f32 x 1 (ptr-load-f32 a (+ i 1))))
                 (set! y (v128-insert-f32 y 1 (ptr-load-f32 a (+ (+ lda i) 1))))))
        (if (> r 2)
          (progn (set! x (v128-insert-f32 x 2 (ptr-load-f32 a (+ i 2))))
                 (set! y (v128-insert-f32 y 2 (ptr-load-f32 a (+ (+ lda i) 2))))))
        (set! a00 (v128-fma-f32 a00 (load-v128-f32 ws d) x)) (set! a10 (v128-fma-f32 a10 (load-v128-f32 ws d) y))
        (set! a01 (v128-fma-f32 a01 (load-v128-f32 ws (+ d 16)) x)) (set! a11 (v128-fma-f32 a11 (load-v128-f32 ws (+ d 16)) y))
        (set! a02 (v128-fma-f32 a02 (load-v128-f32 ws (+ d 32)) x)) (set! a12 (v128-fma-f32 a12 (load-v128-f32 ws (+ d 32)) y))
        (set! a03 (v128-fma-f32 a03 (load-v128-f32 ws (+ d 48)) x)) (set! a13 (v128-fma-f32 a13 (load-v128-f32 ws (+ d 48)) y))))
    ;; Transpose each row's four sums, then add their lanes.
    (let ((u v128 (v128-f32x4-add (v128-unpacklo-f32 a00 a01) (v128-unpackhi-f32 a00 a01)))
          (v v128 (v128-f32x4-add (v128-unpacklo-f32 a02 a03) (v128-unpackhi-f32 a02 a03))))
      (put-v128-f32! ws 0 (v128-f32x4-add (v128-shuffle-f32 u v 68) (v128-shuffle-f32 u v 238))))
    (let ((u v128 (v128-f32x4-add (v128-unpacklo-f32 a10 a11) (v128-unpackhi-f32 a10 a11)))
          (v v128 (v128-f32x4-add (v128-unpacklo-f32 a12 a13) (v128-unpackhi-f32 a12 a13))))
      (put-v128-f32! ws 16 (v128-f32x4-add (v128-shuffle-f32 u v 68) (v128-shuffle-f32 u v 238)))))
  (return 0))

;; Stores the leading rows x cols part of the four-column tile at element co of c, or adds it when acc is 1.
(def- store_tile ((ws (ptr u8 mut)) (c (ptr f32 mut)) (co i64) (ldc i64) (rows i64) (cols i64) (acc i64)) -> i64
  (let-mv ((v (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (ptr-addr ws))
    (let ((i i64 0) (s i64 0) (d i64 co))
      (while (< i rows)
        (if (= cols 4)
          (if (= acc 0)
            (put-v128-f32! c d (load-v128-f32 v s))
            (put-v128-f32! c d (v128-f32x4-add (load-v128-f32 c d) (load-v128-f32 v s))))
          (let ((j i64 0))
            (while (< j cols)
              (let ((e f32 (ptr-load-f32 v (+ s j))))
                (ptr-put-f32! c (+ d j) (if (= acc 0) e (f32+ (ptr-load-f32 c (+ d j)) e))))
              (set! j (+ j 1)))))
        (set! s (+ s 4)) (set! d (+ d ldc)) (set! i (+ i 1)))))
  (return 0))

;; Copies column `cols` - 1 of the f32 panel over kc depths to the columns after it. The tile always multiplies four, and
;; whatever an older call left in ws could overflow there, or trap.
(def- repeat_column ((ws (ptr u8 mut)) (kc i64) (cols i64)) -> i64
  (let ((d i64 1088) (end i64 (+ 1088 (* (shr (+ kc 3) 2) 64))))
    (while (< d end)
      (let ((v v128 (load-v128-f32 ws (+ d (* (- cols 1) 16)))) (j i64 cols))
        (while (< j 4)
          (put-v128-f32! ws (+ d (* j 16)) v)
          (set! j (+ j 1))))
      (set! d (+ d 64))))
  (return 0))

;; Decodes up to four weight rows, from byte wo and rb bytes apart, into a panel over kc depths. The rest of the last
;; group of four depths becomes 0, because a decoded weight past kc can be infinite and would turn its lane into NaN.
(def- panel_f32 ((ws (ptr u8 mut)) (w (ptr u8)) (wo i64) (rb i64) (bb i64) (kc i64) (cols i64) (q4 i64) (wide i64)) -> i64
  (let-mv ((f (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (+ (ptr-addr ws) 64))
    (let ((j i64 0) (o i64 wo) (nb i64 (call-leaf block_count kc)))
      (while (< j cols)
        (call-leaf read_scales ws w o bb nb wide)
        (if (= q4 1) (call-leaf expand_q4 ws w o bb nb) (call-leaf expand_q8 ws w o bb nb))
        (call-leaf pack_f32 ws f nb j q4)
        ;; Element 256 past the scales is byte 1088, the start of the panel.
        (let ((p i64 (bit-and kc 3)) (last i64 (+ (+ 256 (* (shr kc 2) 16)) (* j 4))))
          (while (and (> p 0) (< p 4))
            (ptr-put-f32! f (+ last p) 0.0)
            (set! p (+ p 1))))
        (set! o (+ o rb)) (set! j (+ j 1)))))
  (return (if (< cols 4) (call-leaf repeat_column ws kc cols) 0)))

;; Checked product over depth slabs of 512 and row blocks of 128, which keep a panel in L1 and a block of A in L2.
(def- gemm_f32 ((m i64) (n i64) (k i64) (a (ptr f32)) (lda i64) (w (ptr u8)) (q4 i64) (wide i64)
                (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut))) -> i64
  (let* ((bb i64 (call-leaf block_bytes q4 wide)) (rb i64 (* (call-leaf block_count k) bb)) (pc i64 0))
    (while (< pc k)
      (let ((kc i64 (if (< (- k pc) 512) (- k pc) 512)) (ic i64 0))
        (while (< ic m)
          (let ((ie i64 (if (< (- m ic) 128) m (+ ic 128))) (jc i64 0))
            (while (< jc n)
              (let ((cols i64 (if (< (- n jc) 4) (- n jc) 4)) (i i64 ic))
                (call-leaf panel_f32 ws w (+ (* jc rb) (* (shr pc 5) bb)) rb bb kc cols q4 wide)
                (while (< i ie)
                  (let ((two i64 (if (< (+ i 1) ie) 1 0)))
                    ;; A single last row fills both halves of the tile and stores one.
                    (call-leaf tile_f32 ws a (+ (* i lda) pc) (if (= two 1) lda 0) kc)
                    (call-leaf store_tile ws c (+ (* i ldc) jc) ldc (+ two 1) cols (if (= pc 0) 0 1)))
                  (set! i (+ i 2))))
              (set! jc (+ jc 4))))
          (set! ic (+ ic 128))))
      (set! pc (+ pc 512))))
  (return 0))

;; Validates a product with f32 activations, then runs it.
(def- run_f32 ((m i64) (n i64) (k i64) (a (ptr f32)) (al i64) (lda i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64)
               (c (ptr f32 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (= (call-leaf in_range m n) 0) (= (call-leaf in_range k lda) 0) (= (call-leaf in_range ldc 0) 0)) (return -1))
  (if (or (< lda k) (< ldc n) (u> wide 1)) (return -1))
  (if (= (call-leaf buffers_ok (ptr-addr a) al (ptr-addr w) wl (ptr-addr c) cl (ptr-addr ws) sl) 0) (return -1))
  (let ((rb i64 (* (call-leaf block_count k) (call-leaf block_bytes q4 wide))))
    (if (or (= (call-leaf fits m k lda (shr al 2)) 0) (= (call-leaf fits n rb rb wl) 0)
            (= (call-leaf fits m n ldc (shr cl 2)) 0))
      (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf zero_out c m n ldc)))
  (return (call-leaf gemm_f32 m n k a lda w q4 wide c ldc ws)))

;; C[m,n] = A[m,k] * W[n,k]^T for f32 A and Q4_0 rows W.
(def qsimd_q4_0_gemm ((m i64) (n i64) (k i64) (a (ptr f32)) (al i64) (lda i64) (w (ptr u8)) (wl i64) (wide i64)
                      (c (ptr f32 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_f32 m n k a al lda w wl 1 wide c cl ldc ws sl)))

;; C[m,n] = A[m,k] * W[n,k]^T for f32 A and Q8_0 rows W.
(def qsimd_q8_0_gemm ((m i64) (n i64) (k i64) (a (ptr f32)) (al i64) (lda i64) (w (ptr u8)) (wl i64) (wide i64)
                      (c (ptr f32 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_f32 m n k a al lda w wl 0 wide c cl ldc ws sl)))

;; ---- GEMV with f32 activations ----

;; Dot product of nb Q4_0 blocks, whose scales are at s, with the f32 values from element xo of x. A nibble u becomes
;; 2^23 + u in the low half of the byte and 2^19 + u in the high half, so neither needs a shift. Weights are used once,
;; straight from the row.
(def- dot_q4 ((s (ptr f32)) (x (ptr f32)) (w (ptr u8)) (off i64) (bb i64) (nb i64) (xo i64)) -> f32
  (let ((b i64 0) (o i64 (+ off (- bb 16))) (i i64 xo) (sum v128 (v128-splat-f32 0.0))
        (z v128 (v128-splat-u8 0)) (low v128 (v128-splat-u8 15))
        (elo v128 (v128-splat-i16 0x4B00)) (ehi v128 (v128-splat-i16 0x4900))
        (blo v128 (v128-splat-f32 -8388616.0)) (bhi v128 (v128-splat-f32 -524296.0)) (one v128 (v128-splat-f32 1.0)))
    (while (< b nb)
      (let* ((v v128 (load-v128 w o)) (lo v128 (v128-u8x16-and v low)) (hi v128 (v128-u8x16-xor v lo))
             (h v128 (v128-unpacklo-u8 lo z))
             (p v128 (v128-f32x4-mul (v128-fma-f32 (v128-unpacklo-i16 h elo) blo one) (load-v128-f32 x i)))
             (r v128 (v128-f32x4-mul (v128-fma-f32 (v128-unpackhi-i16 h elo) blo one) (load-v128-f32 x (+ i 4)))))
        (set! h (v128-unpackhi-u8 lo z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h elo) blo one) (load-v128-f32 x (+ i 8))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h elo) blo one) (load-v128-f32 x (+ i 12))))
        (set! h (v128-unpacklo-u8 hi z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h ehi) bhi one) (load-v128-f32 x (+ i 16))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h ehi) bhi one) (load-v128-f32 x (+ i 20))))
        (set! h (v128-unpackhi-u8 hi z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h ehi) bhi one) (load-v128-f32 x (+ i 24))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h ehi) bhi one) (load-v128-f32 x (+ i 28))))
        (set! sum (v128-fma-f32 sum (v128-f32x4-add p r) (v128-splat-f32 (ptr-load-f32 s b)))))
      (set! o (+ o bb)) (set! i (+ i 32)) (set! b (+ b 1)))
    (return (v128-reduce-add-f32 sum))))

;; The same dot product for Q8_0 blocks, converting bytes as pack_f32 does.
(def- dot_q8 ((s (ptr f32)) (x (ptr f32)) (w (ptr u8)) (off i64) (bb i64) (nb i64) (xo i64)) -> f32
  (let ((b i64 0) (o i64 (+ off (- bb 32))) (i i64 xo) (sum v128 (v128-splat-f32 0.0))
        (z v128 (v128-splat-u8 0)) (flip v128 (v128-splat-u8 128))
        (exp v128 (v128-splat-i16 0x4B00)) (bias v128 (v128-splat-f32 -8388736.0)) (one v128 (v128-splat-f32 1.0)))
    (while (< b nb)
      (let* ((v v128 (v128-u8x16-xor (load-v128 w o) flip)) (h v128 (v128-unpacklo-u8 v z))
             (p v128 (v128-f32x4-mul (v128-fma-f32 (v128-unpacklo-i16 h exp) bias one) (load-v128-f32 x i)))
             (r v128 (v128-f32x4-mul (v128-fma-f32 (v128-unpackhi-i16 h exp) bias one) (load-v128-f32 x (+ i 4)))))
        (set! h (v128-unpackhi-u8 v z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h exp) bias one) (load-v128-f32 x (+ i 8))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h exp) bias one) (load-v128-f32 x (+ i 12))))
        (set! v (v128-u8x16-xor (load-v128 w (+ o 16)) flip))
        (set! h (v128-unpacklo-u8 v z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h exp) bias one) (load-v128-f32 x (+ i 16))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h exp) bias one) (load-v128-f32 x (+ i 20))))
        (set! h (v128-unpackhi-u8 v z))
        (set! p (v128-fma-f32 p (v128-fma-f32 (v128-unpacklo-i16 h exp) bias one) (load-v128-f32 x (+ i 24))))
        (set! r (v128-fma-f32 r (v128-fma-f32 (v128-unpackhi-i16 h exp) bias one) (load-v128-f32 x (+ i 28))))
        (set! sum (v128-fma-f32 sum (v128-f32x4-add p r) (v128-splat-f32 (ptr-load-f32 s b)))))
      (set! o (+ o bb)) (set! i (+ i 32)) (set! b (+ b 1)))
    (return (v128-reduce-add-f32 sum))))

;; Largest binary32 exponent field among the n values at x, which is 255 for an infinity or a NaN. It masks and compares
;; bits as integers, because even a comparison of floats raises FE_INVALID for a NaN.
(def- peak ((x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (hi v128 (v128-splat-i16 0)) (top i64 0)
        ;; 0x7f800000 in each lane.
        (field v128 (v128-unpacklo-u8 (v128-splat-i16 0x8000) (v128-splat-i16 0x7f00))))
    (while (<= (+ i 4) n)
      ;; The low half of each lane is 0, so a signed 16-bit maximum orders the lanes.
      (set! hi (v128-i16x8-max hi (v128-u8x16-and (load-v128-u8 x i) field)))
      (set! i (+ i 4)))
    ;; Lanes 2 and 3 onto 0 and 1.
    (set! hi (v128-i16x8-max hi (v128-unpackhi-f64 hi hi)))
    (set! top (v128-extract-i32 hi 0))
    (if (> (v128-extract-i32 hi 1) top) (set! top (v128-extract-i32 hi 1)))
    (while (< i n)
      (let ((e i64 (bit-and (f32->bits (ptr-load-f32 x i)) 0x7f800000)))
        (if (> e top) (set! top e)))
      (set! i (+ i 1)))
    (return (shr top 23))))

;; Largest exponent field that a row's scales may have for f32 sums to be safe, or -1 when none is. With exponent fields
;; ex and es, |x| < 2^(ex - 126) and |scale| < 2^(es - 126), and a weight is at most 2^wb. A lane adds 8 products per
;; block, which stay below 2^127 when ex + wb <= 250. The whole row, k <= 2^kb terms, stays below 2^126 when
;; ex + es + wb + kb <= 378. The gap up to 2^128 covers rounding, fused or not. The result is capped at 254, because
;; exponent 255 is an infinity or a NaN, which must always take the f64 row, and no finite scale exceeds 254.
(def- scale_room ((x (ptr f32)) (k i64) (q4 i64)) -> i64
  (let ((ex i64 (call-leaf peak x k)) (wb i64 (if (= q4 1) 3 7)) (kb i64 0))
    (while (< (shl 1 kb) k) (set! kb (+ kb 1)))
    (let ((room i64 (if (> (+ ex wb) 250) -1 (- (- (- 378 ex) wb) kb))))
      (return (if (> room 254) 254 room)))))

;; Sums x * (scale * weight) over the k weights of the row at byte `off` in f64, whose range every term fits, and
;; rounds once. s is the first scale slot of ws.
(def- row_f64 ((ws (ptr u8 mut)) (s (ptr f32)) (x (ptr f32)) (w (ptr u8)) (off i64) (k i64) (q4 i64) (wide i64)) -> f32
  (let ((bb i64 (call-leaf block_bytes q4 wide)) (o i64 off) (p i64 0) (sum f64 0.0))
    (while (< p k)
      (call-leaf read_scales ws w o bb 1 wide)
      (let ((v f64 (f32->f64 (ptr-load-f32 s 0))) (d i64 (+ o (- bb (if (= q4 1) 16 32)))) (i i64 0))
        (while (and (< i 32) (< (+ p i) k))
          (let ((q i64 (if (= q4 1) (- (bit-and (shr (ptr-load-u8 w (+ d (bit-and i 15))) (if (< i 16) 0 4)) 15) 8)
                         (- (bit-xor (ptr-load-u8 w (+ d i)) 128) 128))))
            (set! sum (f64+ sum (f64* (f64* v (i64->f64 q)) (f32->f64 (ptr-load-f32 x (+ p i)))))))
          (set! i (+ i 1))))
      (set! o (+ o bb)) (set! p (+ p 32)))
    (return (f64->f32 sum))))

;; Checked matrix-vector product. The last partial block reads x through a zero-padded copy at byte 576 of ws, element
;; 128 past the scales. No scale or x enters an f32 sum before its exponent is known to fit scale_room. The first scale
;; that does not, or an infinity or a NaN, sends the whole row to f64, so no f32 sum here overflows or is invalid. When x
;; alone is too large, room is -1 and no scale fits.
(def- gemv_rows ((n i64) (k i64) (w (ptr u8)) (q4 i64) (wide i64) (x (ptr f32)) (y (ptr f32 mut)) (ws (ptr u8 mut))) -> i64
  (let-mv ((s (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (+ (ptr-addr ws) 64))
    (let* ((bb i64 (call-leaf block_bytes q4 wide)) (rb i64 (* (call-leaf block_count k) bb)) (full i64 (shr k 5))
           (row i64 0) (j i64 0) (r i64 (bit-and k 31)) (room i64 (call-leaf scale_room x k q4)) (i i64 0))
      (while (< i 32)
        (ptr-put-f32! s (+ 128 i) (if (< i r) (ptr-load-f32 x (+ (* full 32) i)) 0.0))
        (set! i (+ i 1)))
      (while (< j n)
        (let ((b i64 0) (sum f32 0.0) (safe i64 1))
          (while (and (= safe 1) (< b full))
            (let ((nb i64 (if (< (- full b) 128) (- full b) 128)) (o i64 (+ row (* b bb))))
              (call-leaf read_scales ws w o bb nb wide)
              (if (> (call-leaf peak s nb) room) (set! safe 0)
                (set! sum (f32+ sum (if (= q4 1) (call-leaf dot_q4 s x w o bb nb (* b 32))
                                      (call-leaf dot_q8 s x w o bb nb (* b 32))))))
              (set! b (+ b nb))))
          (if (and (= safe 1) (> r 0))
            (let ((o i64 (+ row (* full bb))))
              (call-leaf read_scales ws w o bb 1 wide)
              (if (> (call-leaf peak s 1) room) (set! safe 0)
                (set! sum (f32+ sum (if (= q4 1) (call-leaf dot_q4 s s w o bb 1 128) (call-leaf dot_q8 s s w o bb 1 128)))))))
          (ptr-put-f32! y j (if (= safe 1) sum (call-leaf row_f64 ws s x w row k q4 wide))))
        (set! row (+ row rb)) (set! j (+ j 1)))))
  (return 0))

;; Validates a matrix-vector product, then runs it.
(def- run_gemv ((n i64) (k i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64) (x (ptr f32)) (xl i64) (y (ptr f32 mut)) (yl i64)
                (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (= (call-leaf in_range n k) 0) (u> wide 1)) (return -1))
  (if (= (call-leaf buffers_ok (ptr-addr x) xl (ptr-addr w) wl (ptr-addr y) yl (ptr-addr ws) sl) 0) (return -1))
  (let ((rb i64 (* (call-leaf block_count k) (call-leaf block_bytes q4 wide))))
    (if (or (> k (shr xl 2)) (> n (shr yl 2)) (= (call-leaf fits n rb rb wl) 0)) (return -1)))
  (if (= n 0) (return 0))
  (if (= k 0) (return (call-leaf zero_out y 1 n n)))
  (return (call-leaf gemv_rows n k w q4 wide x y ws)))

;; y[n] = W[n,k] * x[k] for Q4_0 rows W.
(def qsimd_q4_0_gemv ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr f32)) (xl i64) (y (ptr f32 mut)) (yl i64)
                      (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 1 wide x xl y yl ws sl)))

;; y[n] = W[n,k] * x[k] for Q8_0 rows W.
(def qsimd_q8_0_gemv ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr f32)) (xl i64) (y (ptr f32 mut)) (yl i64)
                      (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_gemv n k w wl 0 wide x xl y yl ws sl)))

;; ---- GEMM with Q8_0 activations ----

;; Copies bytes 4g..4g+3 of the expanded row to byte po + g * 16, the lane order of SDOT, and scale b to so + b * 16.
(def- interleave ((ws (ptr u8 mut)) (nb i64) (po i64) (so i64)) -> i64
  (let-mv ((f (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (ptr-addr ws))
    (let ((s i64 0) (d i64 (shr po 2)) (e i64 (shr so 2)) (b i64 0))
      (while (< s (* nb 8))
        (ptr-put-u32! u d (ptr-load-u32 u (+ 144 s)))
        (set! s (+ s 1)) (set! d (+ d 4)))
      (while (< b nb)
        (ptr-put-u32! u (+ e (* b 4)) (ptr-load-u32 u (+ 16 b)))
        (set! b (+ b 1)))))
  (return 0))

;; Unpacks up to four block rows into interleaved bytes from po and f32 scales, four per block, from so. Bytes past kc
;; become 0. The last row fills the lanes of missing ones, as in repeat_column.
(def- panel_i8 ((ws (ptr u8 mut)) (w (ptr u8)) (wo i64) (rb i64) (bb i64) (kc i64) (rows i64) (q4 i64) (wide i64)
                (po i64) (so i64)) -> i64
  (let ((j i64 0) (o i64 wo) (nb i64 (call-leaf block_count kc)))
    (while (< j rows)
      (call-leaf read_scales ws w o bb nb wide)
      (if (= q4 1) (call-leaf expand_q4 ws w o bb nb) (call-leaf expand_q8 ws w o bb nb))
      (let ((p i64 kc))
        (while (< p (* nb 32))
          (ptr-put-u8! ws (+ 576 p) 0)
          (set! p (+ p 1))))
      (call-leaf interleave ws nb (+ po (* j 4)) (+ so (* j 4)))
      (set! o (+ o rb)) (set! j (+ j 1)))
    (while (< j 4)
      (call-leaf interleave ws nb (+ po (* j 4)) (+ so (* j 4)))
      (set! j (+ j 1))))
  (return 0))

;; Register tile: four activation rows times four weight rows over nb blocks. Lane j of a sum is the integer dot product
;; for weight row j. A sum starts at the bits of 1.5 * 2^23 and moves by at most 2^19, so read as f32 it is exactly
;; 1.5 * 2^23 plus the dot product. Q4_0 bytes are 16 times their weights; starting at 1.5 * 2^19 divides by 16 exactly.
;; Only for two binary16 scales, whose product is exact in f32.
(def- tile_i8 ((ws (ptr u8 mut)) (po i64) (so i64) (nb i64) (q4 i64)) -> i64
  (let ((b i64 0) (i i64 0) (z v128 (v128-splat-u8 0)) (start i64 (if (= q4 1) 0x49400000 0x4B400000))
        (base f32 (if (= q4 1) -786432.0 -12582912.0)))
    (put-v128! ws 0 z) (put-v128! ws 16 z) (put-v128! ws 32 z) (put-v128! ws 48 z)
    (while (< b nb)
      (let* ((s0 v128 (v128-splat-i32 start)) (s1 v128 s0) (s2 v128 s0) (s3 v128 s0) (end i64 (+ i 128)))
        (while (< i end)
          (let ((x v128 (load-v128 ws (+ 1088 i))) (w v128 (load-v128 ws (+ po i))))
            (set! s0 (v128-sdot-i8->i32 s0 (v128-dup-lane-i32 x 0) w))
            (set! s1 (v128-sdot-i8->i32 s1 (v128-dup-lane-i32 x 1) w))
            (set! s2 (v128-sdot-i8->i32 s2 (v128-dup-lane-i32 x 2) w))
            (set! s3 (v128-sdot-i8->i32 s3 (v128-dup-lane-i32 x 3) w)))
          (set! i (+ i 16)))
        ;; The f32 sums live in ws, which keeps SDOT's x86-64 expansion within 16 registers.
        (let ((dw v128 (load-v128-f32 ws (+ so (* b 16)))) (da v128 (load-v128-f32 ws (+ 3136 (* b 16))))
              (minus v128 (v128-splat-f32 base)) (one v128 (v128-splat-f32 1.0)))
          (put-v128-f32! ws 0 (v128-fma-f32 (load-v128-f32 ws 0) (v128-fma-f32 s0 minus one)
                                (v128-f32x4-mul dw (v128-dup-lane-f32 da 0))))
          (put-v128-f32! ws 16 (v128-fma-f32 (load-v128-f32 ws 16) (v128-fma-f32 s1 minus one)
                                 (v128-f32x4-mul dw (v128-dup-lane-f32 da 1))))
          (put-v128-f32! ws 32 (v128-fma-f32 (load-v128-f32 ws 32) (v128-fma-f32 s2 minus one)
                                 (v128-f32x4-mul dw (v128-dup-lane-f32 da 2))))
          (put-v128-f32! ws 48 (v128-fma-f32 (load-v128-f32 ws 48) (v128-fma-f32 s3 minus one)
                                 (v128-f32x4-mul dw (v128-dup-lane-f32 da 3))))))
      (set! b (+ b 1))))
  (return 0))

;; The same tile when a scale is binary32, so that the product of two could overflow, vanish or round in f32. It is exact
;; in f64. Adds to the 16 f64 sums at byte `acc`, which the caller clears and rounds. An integer sum starts at 2^31,
;; unsigned. Under the high word of 2^52 it reads as 2^52 + 2^31 plus the dot product, and the high word of 2^48 divides
;; Q4_0 sums by 16.
(def- tile_i8_f64 ((ws (ptr u8 mut)) (po i64) (so i64) (nb i64) (q4 i64) (acc i64)) -> i64
  (let-mv ((f (ptr f32 mut)) (u (ptr u32 mut))) (call-leaf f32_view (ptr-addr ws))
    (let ((b i64 0) (i i64 0) (z v128 (v128-splat-f64 0.0)) (exp v128 (v128-splat-i32 (if (= q4 1) 0x42F00000 0x43300000)))
          (base f64 (if (= q4 1) -281475110928384.0 -4503601774854144.0)))
      (while (< b nb)
        (let* ((s0 v128 (v128-splat-i32 0x80000000)) (s1 v128 s0) (s2 v128 s0) (s3 v128 s0) (end i64 (+ i 128)))
          (while (< i end)
            (let ((x v128 (load-v128 ws (+ 1088 i))) (w v128 (load-v128 ws (+ po i))))
              (set! s0 (v128-sdot-i8->i32 s0 (v128-dup-lane-i32 x 0) w))
              (set! s1 (v128-sdot-i8->i32 s1 (v128-dup-lane-i32 x 1) w))
              (set! s2 (v128-sdot-i8->i32 s2 (v128-dup-lane-i32 x 2) w))
              (set! s3 (v128-sdot-i8->i32 s3 (v128-dup-lane-i32 x 3) w)))
            (set! i (+ i 16)))
          (put-v128! ws 0 s0) (put-v128! ws 16 s1) (put-v128! ws 32 s2) (put-v128! ws 48 s3))
        (let ((r i64 0) (o i64 (+ (shr so 2) (* b 4))) (minus v128 (v128-splat-f64 base)) (one v128 (v128-splat-f64 1.0)))
          (let ((lo v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (ptr-load-f32 f o)))
                                            (v128-splat-f64 (f32->f64 (ptr-load-f32 f (+ o 1))))))
                (hi v128 (v128-unpacklo-f64 (v128-splat-f64 (f32->f64 (ptr-load-f32 f (+ o 2))))
                                            (v128-splat-f64 (f32->f64 (ptr-load-f32 f (+ o 3)))))))
            (while (< r 4)
              (let ((s v128 (load-v128 ws (* r 16))) (d i64 (+ acc (* r 32)))
                    (sa v128 (v128-splat-f64 (f32->f64 (ptr-load-f32 f (+ (+ 784 (* b 4)) r))))))
                (put-v128! ws d (v128-fma-f64 (load-v128 ws d) (v128-fma-f64 (v128-unpacklo-i32 s exp) minus one) (v128-fma-f64 z lo sa)))
                (put-v128! ws (+ d 16) (v128-fma-f64 (load-v128 ws (+ d 16)) (v128-fma-f64 (v128-unpackhi-i32 s exp) minus one)
                                         (v128-fma-f64 z hi sa))))
              (set! r (+ r 1)))))
        (set! b (+ b 1)))))
  (return 0))

;; Rounds the 16 f64 sums at byte `acc` into the result tile at byte 0.
(def- round_tile ((ws (ptr u8 mut)) (acc i64)) -> i64
  (let-mv ((d (ptr f64 mut)) (f (ptr f32 mut))) (call-leaf f64_view (ptr-addr ws))
    (let ((q i64 0) (s i64 (shr acc 3)))
      (while (< q 16)
        (ptr-put-f32! f q (f64->f32 (ptr-load-f64 d (+ s q))))
        (set! q (+ q 1)))))
  (return 0))

;; Checked integer product for two binary16 scales, over depth slabs of 512 and column blocks of 32, so that packed
;; weights fit in L1 and each packed group of four activation rows serves eight tiles.
(def- gemm_i8 ((m i64) (n i64) (k i64) (a (ptr u8)) (w (ptr u8)) (q4 i64) (c (ptr f32 mut)) (ldc i64) (ws (ptr u8 mut))) -> i64
  (let* ((wb i64 (call-leaf block_bytes q4 0)) (nbk i64 (call-leaf block_count k)) (rw i64 (* nbk wb))
         (ra i64 (* nbk 34)) (pc i64 0))
    (while (< pc k)
      (let* ((kc i64 (if (< (- k pc) 512) (- k pc) 512)) (nb i64 (call-leaf block_count kc)) (pb i64 (shr pc 5)) (jc i64 0))
        (while (< jc n)
          (let ((je i64 (if (< (- n jc) 32) n (+ jc 32))) (j i64 jc) (i i64 0))
            (while (< j je)
              (call-leaf panel_i8 ws w (+ (* j rw) (* pb wb)) rw wb kc (if (< (- je j) 4) (- je j) 4) q4 0
                (+ 3392 (* (- j jc) 512)) (+ 19776 (* (- j jc) 64)))
              (set! j (+ j 4)))
            (while (< i m)
              (let ((rows i64 (if (< (- m i) 4) (- m i) 4)))
                (call-leaf panel_i8 ws a (+ (* i ra) (* pb 34)) ra 34 kc rows 0 0 1088 3136)
                (set! j jc)
                (while (< j je)
                  (call-leaf tile_i8 ws (+ 3392 (* (- j jc) 512)) (+ 19776 (* (- j jc) 64)) nb q4)
                  (call-leaf store_tile ws c (+ (* i ldc) j) ldc rows (if (< (- je j) 4) (- je j) 4) (if (= pc 0) 0 1))
                  (set! j (+ j 4))))
              (set! i (+ i 4))))
          (set! jc (+ jc 32))))
      (set! pc (+ pc 512))))
  (return 0))

;; Adds depths [pc, pc + 512) of the block of results at (ic, jc) to its f64 sums, 128 bytes per tile and four tiles per
;; group of rows.
(def- slab_f64 ((ws (ptr u8 mut)) (a (ptr u8)) (w (ptr u8)) (k i64) (q4 i64) (wide i64) (ic i64) (ie i64) (jc i64) (je i64)
                (pc i64)) -> i64
  (let* ((wb i64 (call-leaf block_bytes q4 (bit-and wide 1))) (ab i64 (call-leaf block_bytes 0 (shr wide 1)))
         (nbk i64 (call-leaf block_count k)) (rw i64 (* nbk wb)) (ra i64 (* nbk ab)) (pb i64 (shr pc 5))
         (kc i64 (if (< (- k pc) 512) (- k pc) 512)) (nb i64 (call-leaf block_count kc)) (j i64 jc) (i i64 ic))
    (while (< j je)
      (call-leaf panel_i8 ws w (+ (* j rw) (* pb wb)) rw wb kc (if (< (- je j) 4) (- je j) 4) q4 (bit-and wide 1)
        (+ 3392 (* (- j jc) 512)) (+ 19776 (* (- j jc) 64)))
      (set! j (+ j 4)))
    (while (< i ie)
      (call-leaf panel_i8 ws a (+ (* i ra) (* pb ab)) ra ab kc (if (< (- ie i) 4) (- ie i) 4) 0 (shr wide 1) 1088 3136)
      (set! j jc)
      (while (< j je)
        (call-leaf tile_i8_f64 ws (+ 3392 (* (- j jc) 512)) (+ 19776 (* (- j jc) 64)) nb q4
          (+ 11584 (+ (* (- i ic) 128) (* (- j jc) 32))))
        (set! j (+ j 4)))
      (set! i (+ i 4))))
  (return 0))

;; Checked integer product when a scale is binary32. Each block of 64 x 16 results keeps its f64 sums across every depth
;; slab and rounds them once, after the last.
(def- gemm_i8_f64 ((m i64) (n i64) (k i64) (a (ptr u8)) (w (ptr u8)) (q4 i64) (wide i64) (c (ptr f32 mut)) (ldc i64)
                   (ws (ptr u8 mut))) -> i64
  (let ((jc i64 0))
    (while (< jc n)
      (let ((je i64 (if (< (- n jc) 16) n (+ jc 16))) (ic i64 0))
        (while (< ic m)
          (let ((ie i64 (if (< (- m ic) 64) m (+ ic 64))) (pc i64 0) (i i64 ic) (z i64 11584))
            (while (< z (+ 11584 (* (bit-and (+ (- ie ic) 3) -4) 128)))
              (put-v128! ws z (v128-splat-u8 0))
              (set! z (+ z 16)))
            (while (< pc k)
              (call-leaf slab_f64 ws a w k q4 wide ic ie jc je pc)
              (set! pc (+ pc 512)))
            (while (< i ie)
              (let ((j i64 jc))
                (while (< j je)
                  (call-leaf round_tile ws (+ 11584 (+ (* (- i ic) 128) (* (- j jc) 32))))
                  (call-leaf store_tile ws c (+ (* i ldc) j) ldc (if (< (- ie i) 4) (- ie i) 4) (if (< (- je j) 4) (- je j) 4) 0)
                  (set! j (+ j 4))))
              (set! i (+ i 4))))
          (set! ic (+ ic 64))))
      (set! jc (+ jc 16))))
  (return 0))

;; Validates a product with Q8_0 activations, then runs it. Bit 0 of `wide` selects binary32 weight scales and bit 1
;; binary32 activation scales.
(def- run_i8 ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64) (c (ptr f32 mut)) (cl i64)
              (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (if (or (= (call-leaf in_range m n) 0) (= (call-leaf in_range k ldc) 0)) (return -1))
  (if (or (< ldc n) (u> wide 3)) (return -1))
  (if (= (call-leaf buffers_ok (ptr-addr a) al (ptr-addr w) wl (ptr-addr c) cl (ptr-addr ws) sl) 0) (return -1))
  (let* ((nb i64 (call-leaf block_count k)) (ra i64 (* nb (call-leaf block_bytes 0 (shr wide 1))))
         (rw i64 (* nb (call-leaf block_bytes q4 (bit-and wide 1)))))
    (if (or (= (call-leaf fits m ra ra al) 0) (= (call-leaf fits n rw rw wl) 0) (= (call-leaf fits m n ldc (shr cl 2)) 0))
      (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf zero_out c m n ldc)))
  (if (= wide 0) (return (call-leaf gemm_i8 m n k a w q4 c ldc ws)))
  (return (call-leaf gemm_i8_f64 m n k a w q4 wide c ldc ws)))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 rows A and Q4_0 rows W.
(def qsimd_q4_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                          (c (ptr f32 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_i8 m n k a al w wl 1 wide c cl ldc ws sl)))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 rows A and Q8_0 rows W.
(def qsimd_q8_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                          (c (ptr f32 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf run_i8 m n k a al w wl 0 wide c cl ldc ws sl)))
