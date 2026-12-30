;;; Baseline SSE2 / AArch64 NEON Q4_0 and Q8_0 GEMV/GEMM. Build with --allow-fp-simd --verify-ir.
;;; Select --quoted-def v128-vnni-q4-kernels,v128-vnni-q4-x64 for x86-64, or
;;; --quoted-def v128-vnni-q4-kernels,v128-vnni-q4-a64 for AArch64, matching --target.
;;; The selector must match the machine that will run the object, because the compiler cannot check
;;; that for you. The x64 policy on AArch64 is the dangerous direction: it would treat two tags on
;;; one buffer as different addresses, read a tagged null as nonzero, and let a span cross 2^56, so
;;; an alias the kernel should refuse would reach memory. The a64 policy on x86-64 instead collapses
;;; addresses that differ only in the top byte and refuses spans the machine could hold, which is why
;;; only the test suite builds it that way, to run the AArch64 validation on x86-64 hardware.
;;; Selecting the kernels without exactly one policy fails closed at build time: with none the address
;;; helpers are unresolved, and with both they are duplicate symbols.
;;;
;;; Weight rows hold ceil(k/32) GGML blocks. Q4_0 holds 16 bytes: low nibbles are depths 0..15, high nibbles 16..31,
;;; each biased by 8. Q8_0 holds 32 signed bytes. Each block starts with a little-endian binary16 scale, or binary32
;;; when bit 0 of wide is set. GEMM activations are Q8_0 with scale width in bit 1 of wide. GEMV x and all outputs
;;; are f32. GEMM C is row-major; ldc counts elements. No buffer needs alignment. Depths past k never contribute.
;;;
;;; Lengths count bytes. A and W may alias; C and scratch must each be disjoint from all other declared ranges.
;;; x86-64 checks full unsigned 64-bit ranges; an exclusive end that wraps is invalid, and its standalone
;;; overlap checks keep their original treatment of null and empty spans. AArch64 drops the top byte with
;;; (bit-and addr 0x00ffffffffffffff) before every null, range and overlap check, in the products and in the
;;; standalone checks alike. A pointer that is null once untagged is refused even when its span or the product
;;; is empty, and the exclusive end may equal 2^56 but not exceed it. Only the validation copies lose the tag,
;;; so memory accesses keep the caller's original tagged pointers. Nulls, negative lengths, short buffers, bad
;;; modes or widths, dimensions outside [0, 2^30], and ldc < n also give -1. Validation precedes any access,
;;; even for empty products.
;;; m = 0 or n = 0 writes nothing; k = 0 writes +0 to each logical cell. Scratch is private to each concurrent call.
;;;
;;; GEMM sums exact integer block dots times the A scale and then the W scale in f64, in block order, without FMA.
;;; GEMV uses a balanced f32 dot over 32 ordinary inputs, widens its four lanes before reducing, and scales and sums
;;; blocks in f64. For a normal f32 result the fast path's absolute error is bounded by 2^-21 times the sum of
;;; absolute terms, under default rounding and subnormal modes. Tiny or huge results, extreme inputs, tails, and
;;; nonfinite scales use the f64 depth loop where needed. Either product skips scale multiplication for a zero block
;;; dot, even with a signaling NaN scale.
;;; Genuine IEEE exceptions (e.g. a nonzero result outside f32 range) are not masked by this leaf.

;; x86-64 preserves every address bit for validation, including synthetic high unsigned ranges.
(def v128-vnni-q4-x64 ()
  '(
;; Full unsigned pointer identity, without a target probe or runtime dispatch.
(def- checked_addr ((p i64)) -> i64 (return p))
;; An empty interval is legal, but an exclusive endpoint of 2^64 wraps and is invalid.
(def- valid_range ((p i64) (n i64)) -> i64
  (return (if (or (< n 0) (u< (+ p n) p)) 0 1)))
  ))

;; AArch64 TBI policy is selected at build time and never changes access pointers.
(def v128-vnni-q4-a64 ()
  '(
;; Linux AArch64 ignores the top byte when identifying the memory behind a pointer.
(def- checked_addr ((p i64)) -> i64 (return (bit-and p 0x00ffffffffffffff)))
;; A normalized null is invalid even for an empty span. The exclusive endpoint may equal 2^56, but it
;; cannot cross into a tag byte, so one byte past it is already too far.
(def- valid_range ((p i64) (n i64)) -> i64
  (return (if (or (= p 0) (< n 0) (u> n (- 72057594037927936 p))) 0 1)))
  ))

;; Shared arithmetic and ABI leaves; select exactly one address policy alongside these forms.
(def v128-vnni-q4-kernels ()
  '(
;; Scratch is eight aligned i64 words plus up to seven bytes of alignment padding. No initialization needed.
(def v128_vnni_ws_bytes () -> i64 (return 72))

;; SSE2 and NEON are baseline on the supported targets; no probe, process state, or environment access.
(def v128_vnni_has_simd () -> i64 (return 1))

;; Reports the mode of the default entries, matching the v512 capability-query ABI.
(def v128_vnni_active () -> i64 (return (call-leaf v128_vnni_has_simd)))

;; Returns a caller-owned mode. A host honoring ALIEN_NO_SIMD requests scalar by passing a nonzero `disabled`.
(def v128_vnni_init ((disabled i64)) -> i64 (return (if (= disabled 0) 1 0)))

;; Tests two intervals that have already passed valid_range. Adjacency and empty ranges are legal.
(def- apart ((p i64) (pn i64) (q i64) (qn i64)) -> i64
  (return (if (or (= pn 0) (= qn 0) (u<= (+ p pn) q) (u<= (+ q qn) p)) 1 0)))

;; Reports 1 for overlap, 0 for disjoint/empty spans, or -1 for invalid extents; never accesses memory.
(def v128_vnni_overlap ((a (ptr u8)) (al i64) (b (ptr u8)) (bl i64)) -> i64
  (let ((pa i64 (call-leaf checked_addr (ptr-addr a))) (pb i64 (call-leaf checked_addr (ptr-addr b))))
    (if (or (= (call-leaf valid_range pa al) 0) (= (call-leaf valid_range pb bl) 0)) (return -1))
    (return (if (= (call-leaf apart pa al pb bl) 0) 1 0))))

;; Checks all writable byte ranges without access. A and W may alias, and what counts as a usable
;; span comes from the selected policy, so the AArch64 check refuses a null span here as well.
(def v128_vnni_check_overlap ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64)
                              (ws (ptr u8)) (sl i64)) -> i64
  (let ((pa i64 (call-leaf checked_addr (ptr-addr a))) (pw i64 (call-leaf checked_addr (ptr-addr w)))
        (pc i64 (call-leaf checked_addr (ptr-addr c))) (ps i64 (call-leaf checked_addr (ptr-addr ws))))
    (if (or (= (call-leaf valid_range pa al) 0) (= (call-leaf valid_range pw wl) 0)
            (= (call-leaf valid_range pc cl) 0) (= (call-leaf valid_range ps sl) 0)) (return -1))
    (if (or (= (call-leaf apart pc cl pa al) 0) (= (call-leaf apart pc cl pw wl) 0) (= (call-leaf apart pc cl ps sl) 0)
            (= (call-leaf apart ps sl pa al) 0) (= (call-leaf apart ps sl pw wl) 0)) (return -1))
    (return 0)))

;; Shared preflight; called before forming byte counts from dimensions.
(def- buffers_ok ((a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (c (ptr u8)) (cl i64) (ws (ptr u8)) (sl i64)) -> i64
  (if (or (= (call-leaf checked_addr (ptr-addr a)) 0) (= (call-leaf checked_addr (ptr-addr w)) 0)
          (= (call-leaf checked_addr (ptr-addr c)) 0) (= (call-leaf checked_addr (ptr-addr ws)) 0) (< sl 72)) (return 0))
  (return (if (= (call-leaf v128_vnni_check_overlap a al w wl c cl ws sl) 0) 1 0)))

;; Packed block geometry for validated k, q4 and scale width.
(def- block_count ((k i64)) -> i64 (return (shr (+ k 31) 5)))
(def- block_bytes ((q4 i64) (wide i64)) -> i64 (return (+ (if (= q4 1) 18 34) (* wide 2))))

;; Bridge validated byte addresses to the element types used by the inner loops.
(def- bytes_at ((p i64)) -> (values (ptr u8) i64) (return (values p 0)))
(def- u16_at ((p i64)) -> (values (ptr u16) i64) (return (values p 0)))
(def- u32_at ((p i64)) -> (values (ptr u32) i64) (return (values p 0)))
(def- i64_at ((p i64)) -> (values (ptr i64 mut) i64) (return (values p 0)))
(def- f32_at ((p i64)) -> (values (ptr f32 mut) i64) (return (values p 0)))

;; Zeroes only the logical cells of an output (not the padding between rows).
(def- zero_out ((out (ptr f32 mut)) (m i64) (n i64) (ldc i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let ((j i64 0) (o i64 (* i ldc)))
        (while (< j n)
          (put-f32! out (+ o j) 0.0)
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Widen a binary16 encoding without touching FP status, preserving even a signaling payload until it is used.
(def- half_bits ((bits i64)) -> i64
  (let ((sign i64 (shl (bit-and bits 0x8000) 16)) (e i64 (bit-and (shr bits 10) 31)) (f i64 (bit-and bits 1023)))
    (if (= e 31) (return (bit-or sign (bit-or 0x7f800000 (shl f 13)))))
    (if (= e 0)
      (progn
        (if (= f 0) (return sign))
        (set! e 1)
        (while (< f 1024)
          (set! f (shl f 1))
          (set! e (- e 1)))))
    (return (bit-or sign (bit-or (shl (+ e 112) 23) (shl (bit-and f 1023) 13))))))

;; Read a block's scale as binary32 bits; callers decide when conversion to f64 may occur.
(def- scale_bits ((p i64) (wide i64)) -> i64
  (if (= wide 1)
    (let-mv ((s (ptr u32)) (_s i64)) (call-leaf u32_at p)
      (return (load-u32 s 0))))
  (let-mv ((s (ptr u16)) (_s i64)) (call-leaf u16_at p)
    (return (call-leaf half_bits (load-u16 s 0)))))

;; Extracts one signed weight. `p` starts at the data bytes, not the scale.
(def- weight_at ((p (ptr u8)) (i i64) (q4 i64)) -> i64
  (if (= q4 1) (return (- (bit-and (shr (load-u8 p (bit-and i 15)) (if (< i 16) 0 4)) 15) 8)))
  (return (- (bit-xor (load-u8 p i) 128) 128)))

;; Exact scalar integer dot for a partial block or the host's scalar mode.
(def- dot_int_scalar ((a (ptr u8)) (w (ptr u8)) (keep i64) (q4 i64)) -> i64
  (let ((i i64 0) (dot i64 0))
    (while (< i keep)
      (set! dot (+ dot (* (- (bit-xor (load-u8 a i) 128) 128) (call-leaf weight_at w i q4))))
      (set! i (+ i 1)))
    (return dot)))

;; Four i32 lanes hold exact partial sums (including -128 * -128); no saturating intermediate.
(def- dot_int_full ((a (ptr u8)) (w (ptr u8)) (q4 i64)) -> i64
  (let ((lo v128 (load-v128 w 0)) (hi v128 (v128-splat-u8 0)))
    (if (= q4 1)
      (let ((mask v128 (v128-splat-u8 15)) (bias v128 (v128-splat-u8 8)))
        (set! hi (v128-i8x16-sub (v128-i16x8-lshr (v128-u8x16-and lo (v128-splat-u8 240)) 4) bias))
        (set! lo (v128-i8x16-sub (v128-u8x16-and lo mask) bias)))
      (set! hi (load-v128 w 16)))
    (let ((dot v128 (v128-sdot-pairs-i8->i32 (v128-splat-i32 0) (load-v128 a 0) lo)))
      (return (v128-reduce-add-i32 (v128-sdot-pairs-i8->i32 dot (load-v128 a 16) hi))))))

;; One GEMM cell. In full blocks the four lanes are reduced before either scale enters FP arithmetic.
(def- gemm_cell ((h (ptr i64)) (a i64) (w i64)) -> f64
  (let* ((k i64 (load-i64 h 0)) (ab i64 (load-i64 h 4)) (wb i64 (load-i64 h 5)) (fmt i64 (load-i64 h 6))
         (ww i64 (bit-and fmt 1)) (aw i64 (bit-and (shr fmt 1) 1)) (q4 i64 (bit-and (shr fmt 2) 1))
         (simd i64 (shr fmt 3)) (ap i64 a) (wp i64 w) (left i64 k) (sum f64 0.0))
    (while (> left 0)
      (let ((dot i64 0))
        (let-mv ((x (ptr u8)) (_x i64)) (call-leaf bytes_at (+ ap (- ab 32)))
          (let-mv ((y (ptr u8)) (_y i64)) (call-leaf bytes_at (+ wp (- wb (if (= q4 1) 16 32))))
            (set! dot (if (and (= simd 1) (>= left 32)) (call-leaf dot_int_full x y q4)
                         (call-leaf dot_int_scalar x y (if (< left 32) left 32) q4)))))
        (if (!= dot 0)
          (let ((sa f64 (f32->f64 (bits->f32 (call-leaf scale_bits ap aw))))
                (sw f64 (f32->f64 (bits->f32 (call-leaf scale_bits wp ww)))))
            (set! sum (f64+ sum (f64* (f64* (i64->f64 dot) sa) sw))))))
      (set! ap (+ ap ab)) (set! wp (+ wp wb)) (set! left (- left 32)))
    (return sum)))

;; All nonzero inputs in the fast dot are multiples of 2^-113 or larger. No f32 operation in that dot can overflow
;; or underflow: |x| <= 2^110 and there are at most 32 weights with |weight| <= 128.
(def- fast_x ((x (ptr u32)) (k i64)) -> i64
  (let ((i i64 0))
    (while (< i k)
      (let ((mag i64 (bit-and (load-u32 x i) 0x7fffffff)))
        (if (and (!= mag 0) (or (< mag 0x12800000) (> mag 0x76800000))) (return 0)))
      (set! i (+ i 1))))
  (return 1))

;; Scalar f64 dot visits exactly the live inputs, including nonfinite x; 0 * infinity still gives NaN.
(def- dot_vec_exact ((x (ptr f32)) (p i64) (w (ptr u8)) (keep i64) (q4 i64)) -> f64
  (let ((i i64 0) (dot f64 0.0))
    (while (< i keep)
      (set! dot (f64+ dot (f64* (i64->f64 (call-leaf weight_at w i q4)) (f32->f64 (load-f32 x (+ p i))))))
      (set! i (+ i 1)))
    (return dot)))

;; Balanced four-lane f32 products over a full block. Widen before the final reduction across lanes.
(def- dot_vec_full ((x (ptr f32)) (p i64) (w (ptr u8)) (q4 i64)) -> f64
  (let ((h i64 0) (sum v128 (v128-splat-f32 0.0)) (packed v128 (load-v128 w 0)))
    (while (< h 2)
      (let ((i i64 (+ p (* h 16))) (v v128 packed))
        (if (= q4 1)
          (if (= h 0)
            (set! v (v128-i8x16-sub (v128-u8x16-and packed (v128-splat-u8 15)) (v128-splat-u8 8)))
            (set! v (v128-i8x16-sub (v128-i16x8-lshr (v128-u8x16-and packed (v128-splat-u8 240)) 4) (v128-splat-u8 8))))
          (if (= h 1) (set! v (load-v128 w 16))))
        (let* ((lo v128 (v128-widen-lo-i8->i16 v)) (hi v128 (v128-widen-hi-i8->i16 v))
               (u0 v128 (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 lo)))
               (u1 v128 (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 lo)))
               (u2 v128 (v128-i32x4->f32x4 (v128-widen-lo-i16->i32 hi)))
               (u3 v128 (v128-i32x4->f32x4 (v128-widen-hi-i16->i32 hi)))
               (a v128 (v128-f32x4-mul u0 (load-v128-f32 x i)))
               (b v128 (v128-f32x4-mul u1 (load-v128-f32 x (+ i 4))))
               (c v128 (v128-f32x4-mul u2 (load-v128-f32 x (+ i 8))))
               (d v128 (v128-f32x4-mul u3 (load-v128-f32 x (+ i 12)))))
          (set! sum (v128-f32x4-add sum (v128-f32x4-add (v128-f32x4-add a b) (v128-f32x4-add c d))))))
      (set! h (+ h 1)))
    (return (f64+ (f64+ (f32->f64 (v128-extract-f32 sum 0)) (f32->f64 (v128-extract-f32 sum 1)))
                  (f64+ (f32->f64 (v128-extract-f32 sum 2)) (f32->f64 (v128-extract-f32 sum 3)))))))

;; Nonfinite scales need the f64 dot's exact zero check, regardless of the fast dot's rounding error.
(def- gemv_row ((x (ptr f32)) (k i64) (w i64) (bb i64) (fmt i64) (fast i64)) -> f64
  (let ((ww i64 (bit-and fmt 1)) (q4 i64 (bit-and (shr fmt 2) 1)) (p i64 0) (wp i64 w) (sum f64 0.0))
    (while (< p k)
      (let* ((left i64 (- k p)) (s i64 (call-leaf scale_bits wp ww)) (keep i64 (if (< left 32) left 32)))
        (let-mv ((y (ptr u8)) (_y i64)) (call-leaf bytes_at (+ wp (- bb (if (= q4 1) 16 32))))
          (let ((dot f64 (if (and (= fast 1) (= keep 32) (!= (bit-and s 0x7f800000) 0x7f800000))
                              (call-leaf dot_vec_full x p y q4) (call-leaf dot_vec_exact x p y keep q4))))
            (if (!= (bit-and (f64->bits dot) 0x7fffffffffffffff) 0)
              (set! sum (f64+ sum (f64* dot (f32->f64 (bits->f32 s)))))))))
      (set! wp (+ wp bb)) (set! p (+ p 32)))
    (return sum)))

;; GEMM reuses the shape in scratch across cells; each sum stays in f64 until its final store.
(def- gemm_rows ((h (ptr i64)) (out (ptr f32 mut)) (m i64) (n i64)) -> i64
  (let* ((nb i64 (load-i64 h 3)) (ar i64 (* nb (load-i64 h 4))) (wr i64 (* nb (load-i64 h 5)))
         (ldc i64 (load-i64 h 7)) (i i64 0))
    (while (< i m)
      (let ((j i64 0) (a i64 (+ (load-i64 h 1) (* i ar))) (w i64 (load-i64 h 2)))
        (while (< j n)
          (put-f32! out (+ (* i ldc) j) (f64->f32 (call-leaf gemm_cell h a w)))
          (set! w (+ w wr)) (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Single f32 store per row. Near the ends of f32's exponent range use the exact path before narrowing;
;; in particular a rounded fast dot must not cause an overflow exception that the f64 dot would avoid.
(def- gemv_rows ((h (ptr i64)) (x (ptr f32)) (out (ptr f32 mut)) (n i64) (fast i64)) -> i64
  (let* ((k i64 (load-i64 h 0)) (bb i64 (load-i64 h 5)) (wr i64 (* (load-i64 h 3) bb)) (fmt i64 (load-i64 h 6))
         (w i64 (load-i64 h 2)) (j i64 0))
    (while (< j n)
      (let* ((sum f64 (call-leaf gemv_row x k w bb fmt fast)) (mag i64 (bit-and (f64->bits sum) 0x7fffffffffffffff)))
        (if (and (= fast 1) (or (< mag 0x3af0000000000000) (>= mag 0x47e0000000000000)))
          (set! sum (call-leaf gemv_row x k w bb fmt 0)))
        (put-f32! out j (f64->f32 sum)))
      (set! w (+ w wr)) (set! j (+ j 1))))
  (return 0))

;; Initialize the aligned per-call header: k, input addresses, block count, block sizes, format, output stride.
;; `fmt` packs wide, q4 and the SIMD mode into four bits.
(def- set_problem ((h (ptr i64 mut)) (k i64) (a i64) (w i64) (fmt i64) (ldc i64)) -> i64
  (put-i64! h 0 k) (put-i64! h 1 a) (put-i64! h 2 w) (put-i64! h 3 (call-leaf block_count k))
  (put-i64! h 4 (call-leaf block_bytes 0 (bit-and (shr fmt 1) 1)))
  (put-i64! h 5 (call-leaf block_bytes (bit-and (shr fmt 2) 1) (bit-and fmt 1)))
  (put-i64! h 6 fmt) (put-i64! h 7 ldc)
  (return 0))

;; Checked GEMM with an explicit caller-owned mode and weight format (q4: 0 for Q8_0, 1 for Q4_0).
(def v128_vnni_gemm_q8a_mode ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64)
                              (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64) (simd i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> k 1073741824) (u> ldc 1073741824) (< ldc n)
          (u> q4 1) (u> wide 3) (u> simd 1) (= (call-leaf buffers_ok a al w wl c cl ws sl) 0)) (return -1))
  ;; The dimension cap bounds even (2^30 * 2^30 * 4) below 2^63.
  (let* ((nb i64 (call-leaf block_count k)) (an i64 (* (* m nb) (call-leaf block_bytes 0 (shr wide 1))))
         (wn i64 (* (* n nb) (call-leaf block_bytes q4 (bit-and wide 1)))) (empty i64 (if (or (= m 0) (= n 0)) 1 0))
         (cn i64 (if (= empty 1) 0 (* (+ (* (- m 1) ldc) n) 4))))
    (if (or (> an al) (> wn wl) (> cn cl)) (return -1))
    (if (= empty 1) (return 0))
    (let-mv ((out (ptr f32 mut)) (_o i64)) (call-leaf f32_at (ptr-addr c))
      (if (= k 0) (return (call-leaf zero_out out m n ldc)))
      (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (bit-and (+ (ptr-addr ws) 7) -8))
        (call-leaf set_problem h k (ptr-addr a) (ptr-addr w) (+ wide (+ (* q4 4) (* simd 8))) ldc)
        (return (call-leaf gemm_rows h out m n))))))

;; Checked GEMV with an explicit caller-owned mode and weight format.
(def v128_vnni_gemv_f32_mode ((n i64) (k i64) (w (ptr u8)) (wl i64) (q4 i64) (wide i64) (x (ptr u8)) (xl i64)
                              (y (ptr u8 mut)) (yl i64) (ws (ptr u8 mut)) (sl i64) (simd i64)) -> i64
  (if (or (u> n 1073741824) (u> k 1073741824) (u> q4 1) (u> wide 1) (u> simd 1)
          (= (call-leaf buffers_ok x xl w wl y yl ws sl) 0)) (return -1))
  (let ((wn i64 (* (* n (call-leaf block_count k)) (call-leaf block_bytes q4 wide))))
    (if (or (> wn wl) (> (* k 4) xl) (> (* n 4) yl)) (return -1)))
  (if (= n 0) (return 0))
  (let-mv ((out (ptr f32 mut)) (_o i64)) (call-leaf f32_at (ptr-addr y))
    (if (= k 0) (return (call-leaf zero_out out 1 n n)))
    (let ((fast i64 0))
      (if (= simd 1)
        (let-mv ((raw (ptr u32)) (_r i64)) (call-leaf u32_at (ptr-addr x))
          (set! fast (call-leaf fast_x raw k))))
      (let-mv ((h (ptr i64 mut)) (_h i64)) (call-leaf i64_at (bit-and (+ (ptr-addr ws) 7) -8))
        (call-leaf set_problem h k (ptr-addr x) (ptr-addr w) (+ wide (+ (* q4 4) (* simd 8))) n)
        (let-mv ((v (ptr f32 mut)) (_v i64)) (call-leaf f32_at (ptr-addr x))
          (return (call-leaf gemv_rows h v out n fast)))))))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 activations and Q4_0 weights.
(def v128_q4_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                         (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf v128_vnni_gemm_q8a_mode m n k a al w wl 1 wide c cl ldc ws sl 1)))

;; C[m,n] = A[m,k] * W[n,k]^T for Q8_0 activations and Q8_0 weights.
(def v128_q8_0_gemm_q8a ((m i64) (n i64) (k i64) (a (ptr u8)) (al i64) (w (ptr u8)) (wl i64) (wide i64)
                         (c (ptr u8 mut)) (cl i64) (ldc i64) (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf v128_vnni_gemm_q8a_mode m n k a al w wl 0 wide c cl ldc ws sl 1)))

;; y[n] = W[n,k] * x[k] for f32 x and Q4_0 weights.
(def v128_q4_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64) (y (ptr u8 mut)) (yl i64)
                         (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf v128_vnni_gemv_f32_mode n k w wl 1 wide x xl y yl ws sl 1)))

;; y[n] = W[n,k] * x[k] for f32 x and Q8_0 weights.
(def v128_q8_0_gemv_f32 ((n i64) (k i64) (w (ptr u8)) (wl i64) (wide i64) (x (ptr u8)) (xl i64) (y (ptr u8 mut)) (yl i64)
                         (ws (ptr u8 mut)) (sl i64)) -> i64
  (return (call-leaf v128_vnni_gemv_f32_mode n k w wl 0 wide x xl y yl ws sl 1)))
  ))
