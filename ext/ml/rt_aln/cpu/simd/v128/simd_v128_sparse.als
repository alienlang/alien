;;; Freestanding x86-64 SSE2 and AArch64 NEON leaves. Build with --allow-fp-simd --verify-ir and select the
;;; leaf forms with --quoted-def sparse-kernels,sparse-x86-64 (x86-64) or sparse-kernels,sparse-aarch64 (AArch64).
;;; Use the selector that matches --target. No libc, heap, or mutable state.
;;; Lengths count elements. The caller owns the live memory backing every declared span. No alignment is needed.
;;; Invalid arguments return -1 without writes. Empty work returns 0. Aliasing is checked over
;;; declared spans, including spare capacity. Floating-point arithmetic assumes round-to-nearest with subnormals.
;;; No mutable dispatch state: hosts pass their ALIEN_NO_SIMD policy to init and select the matching entry points.
;;; AArch64 checks low 56 bits for null, range and overlap (Top Byte Ignore), without changing the pointers used
;;; for memory access. x86-64 checks all 64 bits, including synthetic high spans. A tagged null reads as null and
;;; no span may cross the 2^56 ceiling on AArch64; pointers with different tags over the same low bytes alias.

;; x86-64 addresses retain the full word in range and overlap checks.
(def sparse-x86-64 ()
  '((def- sparse-address-mask () -> u64 (return 0xffffffffffffffff))
    (def- sparse-span-limit () -> u64 (return 0xffffffffffffffff))))

;; AArch64 TBI treats all top-byte tags for one address as the same memory.
(def sparse-aarch64 ()
  '((def- sparse-address-mask () -> u64 (return 0x00ffffffffffffff))
    (def- sparse-span-limit () -> u64 (return 0x0100000000000000))))

;; Shared leaves; select one target's address mask alongside these forms.
(def sparse-kernels ()
  '(
;; Select the portable SIMD arm unless the host disables it. Both supported ABIs have baseline v128.
(def v128_sparse_init ((disable i64)) -> i64
  (return (if (= disable 0) 1 0)))

;; Query the returned dispatch selector: 1 selects v128_*, 0 selects v128_scalar_*.
(def v128_sparse_has_simd ((mode i64)) -> i64
  (return (if (= mode 1) 1 0)))

;; Check the element count against the remaining address space before multiplying by its width (2^shift).
;; The mask strips the AArch64 top-byte tag, so a tagged null reads as null; a half-open endpoint may equal
;; the span limit (2^56 on AArch64) but never cross it. x86-64 keeps the full 64-bit word, as before.
(def- sparse-span ((base u64) (count i64) (shift i64)) -> i64
  (let* ((mask u64 (call-leaf sparse-address-mask)) (addr u64 (bit-and base mask)))
    (return (if (and (!= addr 0) (>= count 0) (u<= count (shr (- (call-leaf sparse-span-limit) addr) shift))) 1 0))))

;; Return 1 for wrapping spans, spans crossing the address ceiling, or overlapping half-open byte ranges.
;; Adjacent and empty spans do not overlap. The mask strips the AArch64 tag before every check, so pointers
;; with different tags over the same low bytes alias; x86-64 compares the full 64-bit word, as before.
(def v128_sparse_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let* ((mask u64 (call-leaf sparse-address-mask)) (x u64 (bit-and a mask)) (y u64 (bit-and b mask)))
    (if (or (and (!= an 0) (or (u< (+ x an) x) (u> (- an 1) (- mask x))))
            (and (!= bn 0) (or (u< (+ y bn) y) (u> (- bn 1) (- mask y))))) (return 1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (if (u<= x y) (return (if (u< (- y x) an) 1 0)))
    (return (if (u< (- x y) bn) 1 0))))

;; Validate declared ranges before converting counts to bytes, then reject any alias.
(def- sparse-buffers ((dst u64) (dl i64) (ds i64) (src u64) (sl i64) (ss i64)) -> i64
  (if (or (= (call-leaf sparse-span dst dl ds) 0) (= (call-leaf sparse-span src sl ss) 0)) (return 0))
  (return (if (= (call-leaf v128_sparse_check_overlap dst (shl dl ds) src (shl sl ss)) 0) 1 0)))

;; Check all CSR offsets and column indices before any store, even for a dense matrix with zero columns.
(def- sparse-csr-valid ((m i64) (k i64) (nnz i64) (row (ptr u32)) (col (ptr u32))) -> i64
  (if (or (!= (ptr-load-u32 row 0) 0) (!= (ptr-load-u32 row m) nnz)) (return 0))
  (let ((i i64 1) (prev i64 0) (p i64 0))
    (while (<= i m)
      (let ((end i64 (ptr-load-u32 row i)))
        (if (or (< end prev) (> end nnz)) (return 0))
        (set! prev end))
      (set! i (+ i 1)))
    (while (< p nnz)
      (if (>= (ptr-load-u32 col p) k) (return 0))
      (set! p (+ p 1)))
    (return 1)))

;; The v512 scalar contract widens before multiplying and adding. SSE2 packed mul/add alone would round twice
;; in f32 and could overflow a finite product before cancellation. Preserve the widening in generic lanes.
(def- sparse-spmm-row ((n i64) (o i64) (start i64) (end i64) (col (ptr u32)) (val (ptr f32)) (b (ptr f32))
                       (y (ptr f32 mut)) (simd i64)) -> i64
  (let ((j i64 0) (zero v128 (v128-splat-f32 0.0)))
    (if (= simd 1)
      (while (<= (+ j 4) n)
        (let ((acc v128 zero) (p i64 start))
          (while (< p end)
            (let ((bi i64 (+ (* (ptr-load-u32 col p) n) j)) (a f32 (ptr-load-f32 val p)))
              (let ((bv v128 (ptr-load-v128 b bi)) (ab i64 (bit-and (f32->bits a) 0x7fffffff)))
                (if (= ab 0x3f800000)
                  (set! acc (v128-fma-f32 acc (v128-splat-f32 a) bv))
                  (let* ((aw f64 (f32->f64 a))
                         (s0 f32 (f64->f32 (f64+ (f32->f64 (v128-extract-f32 acc 0)) (f64* aw (f32->f64 (v128-extract-f32 bv 0))))))
                         (s1 f32 (f64->f32 (f64+ (f32->f64 (v128-extract-f32 acc 1)) (f64* aw (f32->f64 (v128-extract-f32 bv 1))))))
                         (s2 f32 (f64->f32 (f64+ (f32->f64 (v128-extract-f32 acc 2)) (f64* aw (f32->f64 (v128-extract-f32 bv 2))))))
                         (s3 f32 (f64->f32 (f64+ (f32->f64 (v128-extract-f32 acc 3)) (f64* aw (f32->f64 (v128-extract-f32 bv 3)))))))
                    (set! acc (v128-unpacklo-f64 (v128-unpacklo-f32 (v128-splat-f32 s0) (v128-splat-f32 s1))
                                               (v128-unpacklo-f32 (v128-splat-f32 s2) (v128-splat-f32 s3))))))))
            (set! p (+ p 1)))
          (ptr-put-v128! y (+ o j) acc))
        (set! j (+ j 4))))
    ;; Reuse the scalar row walk for the tail (or the entire row in scalar mode).
    (let ((first i64 j) (p i64 start))
      (while (< j n)
        (ptr-put-f32! y (+ o j) 0.0)
        (set! j (+ j 1)))
      (while (and (< first n) (< p end))
        (let ((bi i64 (* (ptr-load-u32 col p) n)) (aw f64 (f32->f64 (ptr-load-f32 val p))))
          (set! j first)
          (while (< j n)
            (let* ((yi i64 (+ o j)) (bw f64 (f32->f64 (ptr-load-f32 b (+ bi j))))
                   (sum f64 (f64+ (f32->f64 (ptr-load-f32 y yi)) (f64* aw bw))))
              (ptr-put-f32! y yi (f64->f32 sum)))
            (set! j (+ j 1))))
        (set! p (+ p 1))))
    (return 0)))

;; Validate all dense and sparse spans before looking at CSR data or taking the empty exit.
(def- sparse-spmm ((m i64) (n i64) (k i64) (nnz i64) (row (ptr u32)) (rl i64) (col (ptr u32)) (cl i64)
                   (val (ptr f32)) (vl i64) (b (ptr f32)) (bl i64) (y (ptr f32 mut)) (yl i64) (simd i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> k 1073741824) (u> nnz 1073741824)) (return -1))
  (if (or (< rl (+ m 1)) (< cl nnz) (< vl nnz) (< bl (* k n)) (< yl (* m n))) (return -1))
  (let ((ya u64 (ptr-addr y)) (ra u64 (ptr-addr row)) (ca u64 (ptr-addr col))
        (va u64 (ptr-addr val)) (ba u64 (ptr-addr b)))
    (if (or (= (call-leaf sparse-span ya yl 2) 0) (= (call-leaf sparse-span ra rl 2) 0)
            (= (call-leaf sparse-span ca cl 2) 0) (= (call-leaf sparse-span va vl 2) 0)
            (= (call-leaf sparse-span ba bl 2) 0)) (return -1))
    (let ((yb u64 (shl yl 2)))
      (if (or (= (call-leaf v128_sparse_check_overlap ya yb ra (shl rl 2)) 1)
              (= (call-leaf v128_sparse_check_overlap ya yb ca (shl cl 2)) 1)
              (= (call-leaf v128_sparse_check_overlap ya yb va (shl vl 2)) 1)
              (= (call-leaf v128_sparse_check_overlap ya yb ba (shl bl 2)) 1)) (return -1))))
  (if (= (call-leaf sparse-csr-valid m k nnz row col) 0) (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (let ((r i64 0))
    (while (< r m)
      (call-leaf sparse-spmm-row n (* r n) (ptr-load-u32 row r) (ptr-load-u32 row (+ r 1)) col val b y simd)
      (set! r (+ r 1))))
  (return 0))

;; Y[m,n] = CSR[m,k] * B[k,n], row-major. Duplicate u32 indices sum in stored order; empty rows write +0.
(def v128_csr_spmm_f32 ((m i64) (n i64) (k i64) (nnz i64) (row (ptr u32)) (rl i64) (col (ptr u32)) (cl i64)
                        (val (ptr f32)) (vl i64) (b (ptr f32)) (bl i64) (y (ptr f32 mut)) (yl i64)) -> i64
  (return (call-leaf sparse-spmm m n k nnz row rl col cl val vl b bl y yl 1)))

;; Scalar arm of the same CSR ABI.
(def v128_scalar_csr_spmm_f32 ((m i64) (n i64) (k i64) (nnz i64) (row (ptr u32)) (rl i64) (col (ptr u32)) (cl i64)
                               (val (ptr f32)) (vl i64) (b (ptr f32)) (bl i64) (y (ptr f32 mut)) (yl i64)) -> i64
  (return (call-leaf sparse-spmm m n k nnz row rl col cl val vl b bl y yl 0)))

;; Return the first NaN by bits or the first maximum, without comparing a signaling NaN as a float.
(def- sparse-maximum-base ((x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (best i64 0) (top f32 (bits->f32 0xff800000)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 x i)))
        (if (> (bit-and (f32->bits v) 0x7fffffff) 0x7f800000) (return i))
        (if (= (f32-gt v top) 1)
          (progn (set! best i) (set! top v))))
      (set! i (+ i 1)))
    (return best)))

;; Prove the row NaN-free before FP max (SSE2 MAXPS can trap on sNaN). On a hit, find the first NaN by
;; bits. Repeating the last four lanes for a partial tile never overreads; the mask sums can't overflow.
(def- sparse-maximum-wide ((x (ptr f32)) (n i64)) -> i64
  (let ((top v128 (v128-splat-f32 (bits->f32 0xff800000))) (inf v128 (v128-splat-i32 0x7f800000))
        (flags v128 (v128-splat-i32 0)) (i i64 0) (last i64 (- n 4)))
    (while (<= i last)
      (let ((mag v128 (v128-i32x4-lshr (v128-i32x4-shl (ptr-load-v128 x i) 1) 1)))
        (set! flags (v128-i32x4-add flags (v128-i32x4-gt mag inf))))
      (set! i (+ i 4)))
    (if (< i n)
      (let ((mag v128 (v128-i32x4-lshr (v128-i32x4-shl (ptr-load-v128 x last) 1) 1)))
        (set! flags (v128-i32x4-add flags (v128-i32x4-gt mag inf)))))
    (if (!= (v128-reduce-add-i32 flags) 0) (return (call-leaf sparse-maximum-base x n)))
    (set! i 0)
    (while (<= i last)
      (set! top (v128-f32x4-max top (ptr-load-v128 x i)))
      (set! i (+ i 4)))
    (if (< i n) (set! top (v128-f32x4-max top (ptr-load-v128 x last))))
    (let ((largest f32 (v128-reduce-max-f32 top)))
      (set! i 0)
      ;; Skip 16 values at once. Signed zero requires numeric equality to preserve the first tie.
      (if (!= (f32-eq largest 0.0) 1)
        (let ((key v128 (v128-splat-f32 largest)))
          (while (<= (+ i 16) n)
            (let ((a v128 (v128-i32x4-eq (ptr-load-v128 x i) key))
                  (b v128 (v128-i32x4-eq (ptr-load-v128 x (+ i 4)) key))
                  (c v128 (v128-i32x4-eq (ptr-load-v128 x (+ i 8)) key))
                  (d v128 (v128-i32x4-eq (ptr-load-v128 x (+ i 12)) key)))
              (if (!= (v128-reduce-add-i32 (v128-i32x4-add (v128-i32x4-add a b) (v128-i32x4-add c d))) 0) (break)))
            (set! i (+ i 16)))))
      (while (< i n)
        (if (= (f32-eq (ptr-load-f32 x i) largest) 1) (return i))
        (set! i (+ i 1)))
      (return 0))))

;; Dispatch for an already validated nonempty row. The wide NaN scan, maximum scan and rescan have fixed
;; overhead that a tiny row cannot repay, so the stats maximum uses the scalar walk below 32 lanes.
(def- sparse-maximum-index ((x (ptr f32)) (n i64) (simd i64)) -> i64
  (if (and (= simd 1) (>= n 32)) (return (call-leaf sparse-maximum-wide x n)))
  (return (call-leaf sparse-maximum-base x n)))

;; Reuse each 16-bit mask word across its live logits. SSE2 has no masked loads, and the portable v128 API
;; has no packed divide. Broadcast over fully inactive tiles; only active lanes use a true scalar division.
(def- sparse-scale ((x (ptr f32)) (mask (ptr u16)) (dst (ptr f32 mut)) (n i64) (temp f32) (simd i64)) -> i64
  (let ((i i64 0) (bot v128 (v128-splat-f32 (bits->f32 0xff800000))))
    (while (< i n)
      (let ((end i64 (if (< (- n i) 16) n (+ i 16))) (on i64 (ptr-load-u16 mask (shr i 4))))
        (while (< i end)
          (if (and (= simd 1) (<= (+ i 4) end) (= (bit-and on 15) 0))
            (progn (ptr-put-v128! dst i bot) (set! i (+ i 4)) (set! on (shr on 4)))
            (progn
              (ptr-put-f32! dst i (if (= (bit-and on 1) 0) (bits->f32 0xff800000) (f32/ (ptr-load-f32 x i) temp)))
              (set! i (+ i 1))
              (set! on (shr on 1)))))))
    (return 0)))

;; Validate temperature by bits (including sNaN) and all declared spans before the empty exit.
(def- sparse-stats ((x (ptr f32)) (xl i64) (mask (ptr u16)) (ml i64) (dst (ptr f32 mut))
                    (dl i64) (best (ptr f32 mut)) (n i64) (temp f32) (simd i64)) -> i64
  (if (or (u> n 1073741824) (< xl n) (< dl n) (< ml (shr (+ n 15) 4))) (return -1))
  (let ((tb i64 (f32->bits temp)))
    (if (or (= tb 0) (u>= tb 0x7f800000)) (return -1)))
  (let ((xa u64 (ptr-addr x)) (ma u64 (ptr-addr mask)) (da u64 (ptr-addr dst)) (ba u64 (ptr-addr best)))
    (if (or (= (call-leaf sparse-span xa xl 2) 0) (= (call-leaf sparse-span da dl 2) 0)
            (= (call-leaf sparse-span ma ml 1) 0) (= (call-leaf sparse-span ba 1 2) 0)) (return -1))
    (let ((xb u64 (shl xl 2)) (db u64 (shl dl 2)) (mb u64 (shl ml 1)))
      (if (or (and (!= da xa) (= (call-leaf v128_sparse_check_overlap da db xa xb) 1))
              (= (call-leaf v128_sparse_check_overlap da db ma mb) 1)
              (= (call-leaf v128_sparse_check_overlap ba 4 xa xb) 1)
              (= (call-leaf v128_sparse_check_overlap ba 4 da db) 1)
              (= (call-leaf v128_sparse_check_overlap ba 4 ma mb) 1)) (return -1))))
  (if (= n 0) (return 0))
  (call-leaf sparse-scale x mask dst n temp simd)
  (let ((i i64 (call-leaf sparse-maximum-index dst n simd)))
    (ptr-put-f32! best 0 (ptr-load-f32 dst i)))
  (return 0))

;; Divide active logits by finite positive temp, replace inactive lanes with -inf, and write the maximum.
;; Each mask word covers 16 logits, low bit first. Exact in-place dst == x is allowed; no other output aliases.
(def v128_masked_softmax_stats_f32 ((x (ptr f32)) (xl i64) (mask (ptr u16)) (ml i64) (dst (ptr f32 mut))
                                   (dl i64) (best (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (return (call-leaf sparse-stats x xl mask ml dst dl best n temp 1)))

;; Scalar arm of the same masked stats ABI.
(def v128_scalar_masked_softmax_stats_f32 ((x (ptr f32)) (xl i64) (mask (ptr u16)) (ml i64) (dst (ptr f32 mut))
                                          (dl i64) (best (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (return (call-leaf sparse-stats x xl mask ml dst dl best n temp 0)))

;; Flip each byte's sign bit, zero-extend in registers, and subtract 128 to recover the signed value.
;; The conversion is exact for all byte values. There is no byte staging store or memory reload.
(def- sparse-q8-wide ((dst (ptr f32 mut)) (qs (ptr u8)) (sc (ptr f32)) (blocks i64)) -> i64
  (let ((b i64 0) (zero v128 (v128-splat-u8 0)) (sign v128 (v128-splat-u8 128)) (bias v128 (v128-splat-i32 128)))
    (while (< b blocks)
      (let ((scale v128 (v128-splat-f32 (ptr-load-f32 sc b))) (i i64 (* 32 b)) (end i64 (* 32 (+ b 1))))
        (while (< i end)
          (let* ((q v128 (v128-u8x16-xor (ptr-load-v128 qs i) sign))
                 (lo v128 (v128-unpacklo-u8 q zero)) (hi v128 (v128-unpackhi-u8 q zero)))
            (ptr-put-v128! dst i (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-unpacklo-i16 lo zero) bias)) scale))
            (ptr-put-v128! dst (+ i 4) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-unpackhi-i16 lo zero) bias)) scale))
            (ptr-put-v128! dst (+ i 8) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-unpacklo-i16 hi zero) bias)) scale))
            (ptr-put-v128! dst (+ i 12) (v128-f32x4-mul (v128-i32x4->f32x4 (v128-i32x4-sub (v128-unpackhi-i16 hi zero) bias)) scale)))
          (set! i (+ i 16))))
      (set! b (+ b 1)))
    (return 0)))

;; Scalar Q8_0 over split arrays of 32 signed bytes and one f32 scale per block.
(def- sparse-q8-base ((dst (ptr f32 mut)) (qs (ptr u8)) (sc (ptr f32)) (blocks i64)) -> i64
  (let ((b i64 0))
    (while (< b blocks)
      (let ((scale f32 (ptr-load-f32 sc b)) (i i64 (* 32 b)) (end i64 (* 32 (+ b 1))))
        (while (< i end)
          (let ((q i64 (- (bit-xor (ptr-load-u8 qs i) 128) 128)))
            (ptr-put-f32! dst i (f32* (i64->f32 q) scale)))
          (set! i (+ i 1))))
      (set! b (+ b 1)))
    (return 0)))

;; Reject overlaps with both input arrays, even if no complete block is requested.
(def- sparse-q8 ((dst (ptr f32 mut)) (dl i64) (qs (ptr u8)) (ql i64) (sc (ptr f32)) (sl i64)
                 (blocks i64) (simd i64)) -> i64
  (if (u> blocks 33554432) (return -1))
  (let ((n i64 (* blocks 32)) (da u64 (ptr-addr dst)))
    (if (or (< dl n) (< ql n) (< sl blocks)
            (= (call-leaf sparse-buffers da dl 2 (ptr-addr qs) ql 0) 0)
            (= (call-leaf sparse-buffers da dl 2 (ptr-addr sc) sl 2) 0)) (return -1)))
  (if (= blocks 0) (return 0))
  (if (= simd 1) (return (call-leaf sparse-q8-wide dst qs sc blocks)))
  (return (call-leaf sparse-q8-base dst qs sc blocks)))

;; Decode 32 signed bytes per block with one independent f32 scale. Lengths count elements of each pointer type.
(def v128_dequant_q8_f32 ((dst (ptr f32 mut)) (dl i64) (qs (ptr u8)) (ql i64) (sc (ptr f32)) (sl i64)
                          (blocks i64)) -> i64
  (return (call-leaf sparse-q8 dst dl qs ql sc sl blocks 1)))

;; Scalar arm of the same Q8_0 ABI.
(def v128_scalar_dequant_q8_f32 ((dst (ptr f32 mut)) (dl i64) (qs (ptr u8)) (ql i64) (sc (ptr f32)) (sl i64)
                                 (blocks i64)) -> i64
  (return (call-leaf sparse-q8 dst dl qs ql sc sl blocks 0)))

))
