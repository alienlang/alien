;;; Freestanding x86-64 ELF leaves. Build with --allow-fp-simd. Linux can force the baseline with ALIEN_NO_AVX512=1.
;;; Lengths count elements of the pointed-to type. Each pointer must be non-null even for empty work; the caller
;;; owns the live memory backing the declared spans and must not change inputs during a call. No alignment is needed.
;;; The kernels return -1 without writes for invalid arguments; valid empty work returns 0 except for argmax.
;;; Arguments may have excess capacity; only the accessed prefixes participate in overlap checks. Floating-point
;;; arithmetic assumes the default round-to-nearest environment, with subnormals enabled.

;; A byte range may end at UINT64_MAX, but its exclusive end must not wrap.
(def- sparse-span ((base u64) (bytes u64)) -> i64
  (return (if (and (!= base 0) (u>= (+ base bytes) base)) 1 0)))

;; Returns 1 for overlapping half-open byte ranges or a wrapping range, and 0 for disjoint ranges.
;; Adjacent ranges and non-wrapping empty ranges do not overlap. Addresses are compared as unsigned words.
(def v512_sparse_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (return (if (or (u< ae a) (u< be b) (and (!= an 0) (!= bn 0) (u< a be) (u< b ae))) 1 0))))

;; Validates two element spans with widths supplied by the caller, and rejects any overlap.
(def- sparse-buffers ((n i64) (dst u64) (dl i64) (dw i64) (src u64) (sl i64) (sw i64)) -> i64
  (if (or (< n 0) (> n 1073741824) (< dl n) (< sl n)) (return 0))
  (let ((db u64 (* n dw)) (sb u64 (* n sw)))
    (return (if (and (= (call-leaf sparse-span dst db) 1) (= (call-leaf sparse-span src sb) 1)
                  (= (call-leaf v512_sparse_check_overlap dst db src sb) 0)) 1 0))))

;; Checks all CSR offsets and column indices before any store, even for a dense matrix with zero columns.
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

;; Baseline walks each dense row contiguously. Widening each f32 product and add before storing avoids separate
;; f32 multiply rounding and intermediate product overflow when FMA is unavailable.
(def- sparse-spmm-base ((m i64) (n i64) (row (ptr u32)) (col (ptr u32)) (val (ptr f32)) (b (ptr f32))
                        (y (ptr f32 mut))) -> i64
  (let ((r i64 0))
    (while (< r m)
      (let ((o i64 (* r n)) (p i64 (ptr-load-u32 row r)) (end i64 (ptr-load-u32 row (+ r 1))) (j i64 0))
        (while (< j n)
          (ptr-put-f32! y (+ o j) 0.0)
          (set! j (+ j 1)))
        (while (< p end)
          (let ((bi i64 (* (ptr-load-u32 col p) n)) (a f32 (ptr-load-f32 val p)))
            (set! j 0)
            (let ((aw f64 (f32->f64 a)))
              (while (< j n)
                (let* ((yi i64 (+ o j)) (bw f64 (f32->f64 (ptr-load-f32 b (+ bi j))))
                       (sum f64 (f64+ (f32->f64 (ptr-load-f32 y yi)) (f64* aw bw))))
                  (ptr-put-f32! y yi (f64->f32 sum)))
                (set! j (+ j 1)))))
          (set! p (+ p 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Keeps each 16-column tile in a register; the last tile reads and writes only its live lanes.
(def- sparse-spmm-wide ((m i64) (n i64) (row (ptr u32)) (col (ptr u32)) (val (ptr f32)) (b (ptr f32))
                        (y (ptr f32 mut))) -> i64
  (attrs avx512)
  (let ((r i64 0))
    (while (< r m)
      (let ((o i64 (* r n)) (start i64 (ptr-load-u32 row r)) (end i64 (ptr-load-u32 row (+ r 1))) (j i64 0))
        (while (<= (+ j 16) n)
          (let ((acc f32x16 (v512-setzero-f32)) (p i64 start))
            (while (< p end)
              (let ((bi i64 (+ (* (ptr-load-u32 col p) n) j)))
                (set! acc (v512-fmadd-f32 (v512-set1-f32 (ptr-load-f32 val p)) (v512-loadu-f32 b bi) acc)))
              (set! p (+ p 1)))
            (v512-storeu-f32! y (+ o j) acc))
          (set! j (+ j 16)))
        (if (< j n)
          (let ((acc f32x16 (v512-setzero-f32)) (mask i64 (- (shl 1 (- n j)) 1)) (p i64 start))
            (while (< p end)
              (let ((bi i64 (+ (* (ptr-load-u32 col p) n) j))
                    (a f32x16 (v512-maskz-mov-f32 mask (v512-set1-f32 (ptr-load-f32 val p)))))
                (set! acc (v512-fmadd-f32 a (v512-maskz-loadu-f32 mask b bi) acc)))
              (set! p (+ p 1)))
            (v512-mask-storeu-f32! mask y (+ o j) acc))))
      (set! r (+ r 1)))
    (return 0)))

;; Y[m,n] = CSR[m,k] * B[k,n], row-major. Offsets and column indices are u32; duplicates are summed in stored order.
;; Empty rows (including k = 0) produce +0. Y must not overlap any input. The f64 intermediate in the baseline can
;; differ from hardware FMA at rare double-rounding ties.
(def v512_csr_spmm_f32 ((m i64) (n i64) (k i64) (nnz i64) (row (ptr u32)) (rl i64) (col (ptr u32)) (cl i64)
                        (val (ptr f32)) (vl i64) (b (ptr f32)) (bl i64) (y (ptr f32 mut)) (yl i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> k 1073741824) (u> nnz 1073741824)) (return -1))
  (let ((re i64 (+ m 1)) (be i64 (* k n)) (ye i64 (* m n)))
    (if (or (< rl re) (< cl nnz) (< vl nnz) (< bl be) (< yl ye)) (return -1))
    (let ((rb u64 (* 4 re)) (cb u64 (* 4 nnz)) (bb u64 (* 4 be)) (yb u64 (* 4 ye))
          (ra u64 (ptr-addr row)) (ca u64 (ptr-addr col)) (va u64 (ptr-addr val))
          (ba u64 (ptr-addr b)) (ya u64 (ptr-addr y)))
      (if (or (= (call-leaf sparse-span ra rb) 0) (= (call-leaf sparse-span ca cb) 0)
              (= (call-leaf sparse-span va cb) 0) (= (call-leaf sparse-span ba bb) 0) (= (call-leaf sparse-span ya yb) 0)
              (= (call-leaf v512_sparse_check_overlap ya yb ra rb) 1)
              (= (call-leaf v512_sparse_check_overlap ya yb ca cb) 1)
              (= (call-leaf v512_sparse_check_overlap ya yb va cb) 1)
              (= (call-leaf v512_sparse_check_overlap ya yb ba bb) 1)) (return -1)))
    (if (= (call-leaf sparse-csr-valid m k nnz row col) 0) (return -1))
    (if (or (= m 0) (= n 0)) (return 0))
    (if (cpu-has-avx512) (return (call-leaf sparse-spmm-wide m n row col val b y)))
    (return (call-leaf sparse-spmm-base m n row col val b y))))

;; Scalar search returns the first NaN, otherwise the first maximum (including both signs of zero).
(def- sparse-argmax-base ((x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (best i64 0) (top f32 (bits->f32 0xff800000)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 x i)))
        (if (> (bit-and (f32->bits v) 0x7fffffff) 0x7f800000) (return i))
        (if (= (f32-gt v top) 1)
          (progn (set! best i) (set! top v))))
      (set! i (+ i 1)))
    (return best)))

;; Reduces lane maxima with NaNs replaced by -infinity. A parallel bit accumulator detects NaNs without comparisons:
;; adding 0x007fffff to the magnitude sets bit 31 exactly for NaNs. Rescanning finds the first matching index.
(def- sparse-argmax-wide ((x (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let* ((bot f32x16 (v512-set1-f32 (bits->f32 0xff800000))) (top f32x16 bot)
         (mag i32x16 (v512-set1-i32 0x7fffffff)) (bias i32x16 (v512-set1-i32 0x007fffff))
         (flags i32x16 (v512-setzero-i512)) (i i64 0))
    (while (< i n)
      ;; Redo at most 15 elements to make the last read full-width without reading past n.
      (if (> i (- n 16)) (set! i (- n 16)))
      (let ((v f32x16 (v512-loadu-f32 x i)))
        (set! flags (v512-or-i512 flags (v512-add-i32 (v512-and-i512 (v512-cast-f32->i512 v) mag) bias)))
        (set! top (v512-max-f32 top (v512-max-f32 v bot))))
      (set! i (+ i 16)))
    (let ((largest f32 (v512-reduce-max-f32 top)))
      ;; Interpret those bits as +/-1 instead of adding them as i32 (which would lose even numbers of NaNs).
      (if (= (f32-eq (v512-reduce-add-f32
                       (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 flags (v512-set1-i32 0x80000000))
                                                         (v512-set1-i32 0x3f800000)))) 16.0) 0)
        (return (call-leaf sparse-argmax-base x n)))
      ;; Skip 64 values at once; only the first block containing the maximum (or the final tail) needs a scalar scan.
      (set! i 0)
      (while (<= (+ i 64) n)
        (let ((a f32x16 (v512-max-f32 (v512-loadu-f32 x i) (v512-loadu-f32 x (+ i 16))))
              (b f32x16 (v512-max-f32 (v512-loadu-f32 x (+ i 32)) (v512-loadu-f32 x (+ i 48)))))
          (if (= (f32-eq (v512-reduce-max-f32 (v512-max-f32 a b)) largest) 1) (break)))
        (set! i (+ i 64)))
      (while (< i n)
        (if (= (f32-eq (ptr-load-f32 x i) largest) 1) (return i))
        (set! i (+ i 1)))
      (return 0))))

;; Dispatches for an already validated nonempty row.
(def- sparse-argmax ((x (ptr f32)) (n i64)) -> i64
  (if (and (>= n 16) (cpu-has-avx512)) (return (call-leaf sparse-argmax-wide x n)))
  (return (call-leaf sparse-argmax-base x n)))

;; Returns the first maximum index, or the first NaN index if any. Writes that value to best with its exact bits,
;; including NaN payload/signaling bit and the sign of a tied zero. Empty rows return -1 without writing.
(def v512_argmax_f32 ((x (ptr f32)) (xl i64) (n i64) (best (ptr f32 mut))) -> i64
  (if (or (u> n 1073741824) (< xl n) (= (call-leaf sparse-span (ptr-addr x) (* 4 n)) 0)
          (= (call-leaf sparse-span (ptr-addr best) 4) 0)
          (= (call-leaf v512_sparse_check_overlap (ptr-addr x) (* 4 n) (ptr-addr best) 4) 1)) (return -1))
  (if (= n 0) (return -1))
  (let ((i i64 (call-leaf sparse-argmax x n)))
    (ptr-put-f32! best 0 (ptr-load-f32 x i))
    (return i)))

;; Writes one scaled logit per element. A clear mask bit never reads that logit.
(def- sparse-scale-base ((x (ptr f32)) (mask (ptr u16)) (dst (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((on i64 (bit-and (ptr-load-u16 mask (shr i 4)) (shl 1 (bit-and i 15)))))
        (ptr-put-f32! dst i (if (= on 0) (bits->f32 0xff800000) (f32/ (ptr-load-f32 x i) temp))))
      (set! i (+ i 1)))
    (return 0)))

;; Masked loads supply zeros to inactive lanes. Overlay -infinity on just those lanes before storing the row.
(def- sparse-scale-wide ((x (ptr f32)) (mask (ptr u16)) (dst (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (attrs avx512)
  (let ((i i64 0) (tvec f32x16 (v512-set1-f32 temp)) (bot f32x16 (v512-set1-f32 (bits->f32 0xff800000))))
    (while (< i n)
      (let* ((count i64 (if (< (- n i) 16) (- n i) 16)) (valid i64 (- (shl 1 count) 1))
             (on i64 (bit-and valid (ptr-load-u16 mask (shr i 4))))
             (v f32x16 (v512-div-f32 (v512-maskz-loadu-f32 on x i) tvec))
             (s f32x16 (v512-cast-i512->f32
                         (v512-or-i512 (v512-cast-f32->i512 v)
                           (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor valid on) bot))))))
        (v512-mask-storeu-f32! valid dst i s))
      (set! i (+ i 16)))
    (return 0)))

;; Prepares softmax: divides active logits by finite positive temp, writes -inf for masked lanes, and writes the
;; maximum to best. NaN takes priority (first scaled NaN wins); an all-masked row gives -inf. dst may equal x but
;; cannot partly overlap x or overlap mask/best. A mask word holds 16 logits, low bit first. Empty rows write nothing.
(def v512_masked_softmax_stats_f32 ((x (ptr f32)) (xl i64) (mask (ptr u16)) (ml i64) (dst (ptr f32 mut))
                                   (dl i64) (best (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (if (or (u> n 1073741824) (< xl n) (< dl n) (< ml (shr (+ n 15) 4))
          (= (f32-gt temp 0.0) 0) (>= (f32->bits temp) 0x7f800000)) (return -1))
  (let ((bytes u64 (* 4 n)) (mb u64 (* 2 (shr (+ n 15) 4))) (xa u64 (ptr-addr x))
        (ma u64 (ptr-addr mask)) (da u64 (ptr-addr dst)) (ba u64 (ptr-addr best)))
    (if (or (= (call-leaf sparse-span xa bytes) 0) (= (call-leaf sparse-span da bytes) 0)
            (= (call-leaf sparse-span ma mb) 0) (= (call-leaf sparse-span ba 4) 0)
            (and (!= da xa) (= (call-leaf v512_sparse_check_overlap da bytes xa bytes) 1))
            (= (call-leaf v512_sparse_check_overlap da bytes ma mb) 1)
            (= (call-leaf v512_sparse_check_overlap ba 4 xa bytes) 1)
            (= (call-leaf v512_sparse_check_overlap ba 4 da bytes) 1)
            (= (call-leaf v512_sparse_check_overlap ba 4 ma mb) 1)) (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (call-leaf sparse-scale-wide x mask dst n temp)
    (call-leaf sparse-scale-base x mask dst n temp))
  (let ((i i64 (call-leaf sparse-argmax dst n)))
    (ptr-put-f32! best 0 (ptr-load-f32 dst i)))
  (return 0))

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

;; Widen 16 bytes using SSE2 unpack into 32-bit lanes. Interpreting 0x4b000000 | (q ^ 128) as f32 gives
;; 2^23 + 128 + signed(q); one wide subtract recovers all the signed inputs exactly before scaling.
(def- sparse-q8-wide ((dst (ptr f32 mut)) (qs (ptr u8)) (sc (ptr f32)) (blocks i64)) -> i64
  (attrs avx512)
  (local-buf lanes 64)
  (let ((b i64 0) (zero v128 (v128-splat-i32 0)) (sign v128 (v128-splat-u8 128))
        (magic v128 (v128-splat-i16 0x4b00)) (offset f32x16 (v512-set1-f32 8388736.0)))
    (while (< b blocks)
      (let ((scale f32x16 (v512-set1-f32 (ptr-load-f32 sc b))) (i i64 (* 32 b)) (end i64 (* 32 (+ b 1))))
        (while (< i end)
          (let* ((q v128 (v128-u8x16-xor (ptr-load-v128 qs i) sign))
                 (lo v128 (v128-unpacklo-u8 q zero)) (hi v128 (v128-unpackhi-u8 q zero)))
            (put-v128! lanes 0 (v128-unpacklo-i16 lo magic))
            (put-v128! lanes 16 (v128-unpackhi-i16 lo magic))
            (put-v128! lanes 32 (v128-unpacklo-i16 hi magic))
            (put-v128! lanes 48 (v128-unpackhi-i16 hi magic)))
          (v512-storeu-f32! dst i (v512-mul-f32 scale (v512-sub-f32 (v512-loadu-f32 lanes 0) offset)))
          (set! i (+ i 16))))
      (set! b (+ b 1)))
    (return 0)))

;; Dequantizes blocks of 32 signed bytes with one f32 scale per block. GGUF callers supply decoded scales separately.
;; Lengths count f32 elements for dst/sc and bytes for qs. The output may not alias either input.
(def v512_dequant_q8_f32 ((dst (ptr f32 mut)) (dl i64) (qs (ptr u8)) (ql i64) (sc (ptr f32)) (sl i64)
                          (blocks i64)) -> i64
  (if (u> blocks 33554432) (return -1))
  (let ((n i64 (* blocks 32)) (sbytes u64 (* blocks 4)))
    (if (or (= (call-leaf sparse-buffers n (ptr-addr dst) dl 4 (ptr-addr qs) ql 1) 0) (< sl blocks)
            (= (call-leaf sparse-span (ptr-addr sc) sbytes) 0)
            (= (call-leaf v512_sparse_check_overlap (ptr-addr dst) (* 4 n) (ptr-addr sc) sbytes) 1)) (return -1)))
  (if (= blocks 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf sparse-q8-wide dst qs sc blocks)))
  (return (call-leaf sparse-q8-base dst qs sc blocks)))

;; Supplies the byte view used by the packed halfword converters.
(def- sparse-half-bytes ((p (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr p) 0)))

;; Writable byte view for the packed halfword converters.
(def- sparse-half-bytes-mut ((p (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; The compiler exposes these packed casts through v128, not v512. Process pairs of packs without overreading tails.
;; BF16 widening preserves all input bits including signaling NaNs. Binary16 widening quiets signaling NaNs.
(def- sparse-widen-half ((dst (ptr f32 mut)) (src (ptr u16)) (n i64) (bf i64)) -> i64
  (let-mv ((bytes (ptr u8)) (_unused i64)) (call-leaf sparse-half-bytes src)
    (let ((i i64 0))
      (while (<= (+ i 8) n)
        (let* ((v v128 (ptr-load-v128 bytes (* 2 i))) (hi v128 (v128-unpackhi-f64 v v)))
          (if (= bf 1)
            (progn (ptr-put-v128! dst i (v128-bf16x4->f32x4 v))
                   (ptr-put-v128! dst (+ i 4) (v128-bf16x4->f32x4 hi)))
            (progn (ptr-put-v128! dst i (v128-f16x4->f32x4 v))
                   (ptr-put-v128! dst (+ i 4) (v128-f16x4->f32x4 hi)))))
        (set! i (+ i 8)))
      (while (< i n)
        (let ((h i64 (ptr-load-u16 src i)))
          (ptr-put-f32! dst i (if (= bf 1) (bits->f32 (shl h 16))
                                (v128-extract-f32 (v128-f16x4->f32x4 (v128-splat-i32 h)) 0))))
        (set! i (+ i 1)))
      (return 0))))

;; Narrows in pairs of packs. BF16 preserves the NaN sign and high payload bits and sets the quiet bit;
;; binary16 emits the canonical quiet NaN. The same conversion applies in vector and tail lanes.
(def- sparse-narrow-half ((dst (ptr u16 mut)) (src (ptr f32)) (n i64) (bf i64)) -> i64
  (let-mv ((bytes (ptr u8 mut)) (_unused i64)) (call-leaf sparse-half-bytes-mut dst)
    (let ((i i64 0))
      (while (<= (+ i 8) n)
        (let ((lo v128 (ptr-load-v128 src i)) (hi v128 (ptr-load-v128 src (+ i 4))))
          (if (= bf 1)
            (ptr-put-v128! bytes (* 2 i) (v128-unpacklo-f64 (v128-f32x4->bf16x4 lo) (v128-f32x4->bf16x4 hi)))
            (ptr-put-v128! bytes (* 2 i) (v128-unpacklo-f64 (v128-f32x4->f16x4 lo) (v128-f32x4->f16x4 hi)))))
        (set! i (+ i 8)))
      (while (< i n)
        (let ((v v128 (v128-splat-f32 (ptr-load-f32 src i))))
          (ptr-put-u16! dst i (bit-and 65535 (if (= bf 1) (v128-extract-i32 (v128-f32x4->bf16x4 v) 0)
                                             (v128-extract-i32 (v128-f32x4->f16x4 v) 0)))))
        (set! i (+ i 1)))
      (return 0))))

;; Rounds f32 to BF16, nearest with ties to even. Source and destination must be disjoint.
(def v512_f32_to_bf16_rne ((dst (ptr u16 mut)) (dl i64) (src (ptr f32)) (sl i64) (n i64)) -> i64
  (if (= (call-leaf sparse-buffers n (ptr-addr dst) dl 2 (ptr-addr src) sl 4) 0) (return -1))
  (return (call-leaf sparse-narrow-half dst src n 1)))

;; Expands BF16 to f32 by appending 16 zero bits. Source and destination must be disjoint.
(def v512_bf16_to_f32 ((dst (ptr f32 mut)) (dl i64) (src (ptr u16)) (sl i64) (n i64)) -> i64
  (if (= (call-leaf sparse-buffers n (ptr-addr dst) dl 4 (ptr-addr src) sl 2) 0) (return -1))
  (return (call-leaf sparse-widen-half dst src n 1)))

;; Rounds f32 to IEEE binary16, nearest with ties to even. Source and destination must be disjoint.
(def v512_f32_to_f16_rne ((dst (ptr u16 mut)) (dl i64) (src (ptr f32)) (sl i64) (n i64)) -> i64
  (if (= (call-leaf sparse-buffers n (ptr-addr dst) dl 2 (ptr-addr src) sl 4) 0) (return -1))
  (return (call-leaf sparse-narrow-half dst src n 0)))

;; Widens IEEE binary16 to f32. Source and destination must be disjoint.
(def v512_f16_to_f32 ((dst (ptr f32 mut)) (dl i64) (src (ptr u16)) (sl i64) (n i64)) -> i64
  (if (= (call-leaf sparse-buffers n (ptr-addr dst) dl 4 (ptr-addr src) sl 2) 0) (return -1))
  (return (call-leaf sparse-widen-half dst src n 0)))
