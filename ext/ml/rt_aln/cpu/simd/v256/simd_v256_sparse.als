;;; Freestanding x86-64 ELF, built with --allow-fp-simd. Dispatch requires AVX2 + FMA (FMA3) + F16C and OS YMM state.
;;; Call v256_sparse_init once before sharing the object with workers. Pass nonzero off for any non-empty
;;; ALIEN_NO_AVX2 value. Before init, the object runs scalar; it never reads the environment itself.
;;; Lengths count elements of the pointed-to type. Even empty calls need non-null pointers. Declared spans
;;; must be live and disjoint where specified, including unused capacity. No alignment is needed.
;;; Arithmetic assumes RNE with FTZ/DAZ off. Active arithmetic can raise IEEE exceptions; flags and NaN
;;; payloads from arithmetic need not agree across paths. Argmax does not perform FP arithmetic.

;; Initializes the compiler-owned dispatch word. Returns the live hardware/OS capability independently of off.
(def v256_sparse_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (cpu-probe-avx2-fma)))

;; Reports effective dispatch, not just hardware capability.
(def v256_sparse_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Tests the declared count against the bytes remaining before UINT64_MAX, before shifting it into bytes.
(def- sparse-span ((base u64) (len i64) (shift i64)) -> i64
  (return (if (and (!= base 0) (>= len 0) (u<= len (shr (bit-not base) shift))) 1 0)))

;; Returns 1 on overlap or wrap of either half-open byte range. Empty and adjacent ranges do not overlap.
(def v256_sparse_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (return (if (or (u< ae a) (u< be b) (and (!= an 0) (!= bn 0) (u< a be) (u< b ae))) 1 0))))

;; Validates both complete declared spans even when the requested prefix is empty.
(def- sparse-buffers ((n i64) (dst u64) (dl i64) (ds i64) (src u64) (sl i64) (ss i64)) -> i64
  (if (or (< dl n) (< sl n) (= (call-leaf sparse-span dst dl ds) 0)
          (= (call-leaf sparse-span src sl ss) 0)) (return 0))
  (return (if (= (call-leaf v256_sparse_check_overlap dst (shl dl ds) src (shl sl ss)) 0) 1 0)))

;; Checks all CSR offsets and column indices before any store, even for a zero-width matrix.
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

;; Computes one scalar strip. Widen each product and sum to avoid a separately rounded or overflowing f32 product.
(def- sparse-spmm-strip ((n i64) (j0 i64) (o i64) (start i64) (end i64) (col (ptr u32)) (val (ptr f32))
                         (b (ptr f32)) (y (ptr f32 mut))) -> i64
  (let ((j i64 j0) (p i64 start))
    (while (< j n)
      (ptr-put-f32! y (+ o j) 0.0)
      (set! j (+ j 1)))
    (while (< p end)
      (let ((bi i64 (* (ptr-load-u32 col p) n)) (aw f64 (f32->f64 (ptr-load-f32 val p))))
        (set! j j0)
        (while (< j n)
          (let* ((yi i64 (+ o j)) (bw f64 (f32->f64 (ptr-load-f32 b (+ bi j))))
                 (sum f64 (f64+ (f32->f64 (ptr-load-f32 y yi)) (f64* aw bw))))
            (ptr-put-f32! y yi (f64->f32 sum)))
          (set! j (+ j 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Views f32 inputs as integers so a wide broadcast never passes through a legacy scalar FP load.
(def- sparse-f32-bits ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; Keeps one eight-column tile per row in a register. The call to the scalar strip clears the upper halves first.
(def- sparse-spmm-wide ((m i64) (n i64) (row (ptr u32)) (col (ptr u32)) (val (ptr f32)) (b (ptr f32))
                        (y (ptr f32 mut)) (words (ptr u32))) -> i64
  (attrs avx2-fma)
  (let ((r i64 0))
    (while (< r m)
      (let ((o i64 (* r n)) (start i64 (ptr-load-u32 row r)) (end i64 (ptr-load-u32 row (+ r 1))) (j i64 0))
        (while (<= (+ j 8) n)
          (let ((acc f32x8 (v256-setzero-f32)) (p i64 start))
            (while (< p end)
              (let* ((bi i64 (+ (* (ptr-load-u32 col p) n) j))
                     (a f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 words p)))))
                (set! acc (v256-fmadd-f32 a (v256-loadu-f32 b bi) acc)))
              (set! p (+ p 1)))
            (v256-storeu-f32 y (+ o j) acc))
          (set! j (+ j 8)))
        (if (< j n) (call-leaf sparse-spmm-strip n j o start end col val b y)))
      (set! r (+ r 1)))
    (return 0)))

;; Y[m,n] = CSR[m,k] * B[k,n], row-major. Duplicates accumulate in stored order; empty rows produce +0.
;; FMA performs a single f32 rounding per entry. The f64 scalar intermediate can differ by one f32 ULP per
;; update at double-rounding ties; error can accumulate or grow relative to the result under cancellation.
;; Returns -1 without writes on invalid arguments. The complete output span must be disjoint from all inputs.
(def v256_csr_spmm_f32 ((m i64) (n i64) (k i64) (nnz i64) (row (ptr u32)) (rl i64) (col (ptr u32)) (cl i64)
                        (val (ptr f32)) (vl i64) (b (ptr f32)) (bl i64) (y (ptr f32 mut)) (yl i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> k 1073741824) (u> nnz 1073741824)) (return -1))
  (let ((ra u64 (ptr-addr row)) (ca u64 (ptr-addr col)) (va u64 (ptr-addr val))
        (ba u64 (ptr-addr b)) (ya u64 (ptr-addr y)))
    (if (or (< rl (+ m 1)) (< cl nnz) (< vl nnz) (< bl (* k n)) (< yl (* m n))
            (= (call-leaf sparse-span ra rl 2) 0) (= (call-leaf sparse-span ca cl 2) 0)
            (= (call-leaf sparse-span va vl 2) 0) (= (call-leaf sparse-span ba bl 2) 0)
            (= (call-leaf sparse-span ya yl 2) 0)) (return -1))
    (let ((yb u64 (* yl 4)))
      (if (or (= (call-leaf v256_sparse_check_overlap ya yb ra (* rl 4)) 1)
              (= (call-leaf v256_sparse_check_overlap ya yb ca (* cl 4)) 1)
              (= (call-leaf v256_sparse_check_overlap ya yb va (* vl 4)) 1)
              (= (call-leaf v256_sparse_check_overlap ya yb ba (* bl 4)) 1)) (return -1))))
  (if (= (call-leaf sparse-csr-valid m k nnz row col) 0) (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (and (>= n 8) (cpu-has-avx2-fma))
    (let-mv ((words (ptr u32)) (_unused i64)) (call-leaf sparse-f32-bits val)
      (return (call-leaf sparse-spmm-wide m n row col val b y words))))
  (let ((r i64 0))
    (while (< r m)
      (call-leaf sparse-spmm-strip n 0 (* r n) (ptr-load-u32 row r) (ptr-load-u32 row (+ r 1)) col val b y)
      (set! r (+ r 1))))
  (return 0))

;; Sorts f32 encodings by signed magnitude: opposite zero signs share a key. NaNs are handled before comparisons.
(def- sparse-argmax-base ((x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (best i64 0) (top i64 -2139095040))
    (while (< i n)
      (let* ((bits i64 (f32->bits (ptr-load-f32 x i))) (mag i64 (bit-and bits 0x7fffffff)))
        (if (> mag 0x7f800000) (return i))
        (let ((key i64 (if (= bits mag) mag (- 0 mag))))
          (if (> key top) (progn (set! best i) (set! top key)))))
      (set! i (+ i 1)))
    (return best)))

;; Reduces eight signed keys from a 32-byte stack tile.
(def- sparse-max-key ((p (slice u8))) -> i64
  (let ((i i64 0) (top i64 -2139095040))
    (while (< i 32)
      (let ((key i64 (- (bit-xor (load-u32 p i) 0x80000000) 0x80000000)))
        (if (> key top) (set! top key)))
      (set! i (+ i 4)))
    (return top)))

;; Detects NaNs in integer lanes (including signaling ones), then rescans for the first matching key.
;; When n is not a multiple of eight, the last full tile overlaps only already examined live elements.
(def- sparse-argmax-wide ((x (ptr f32)) (n i64)) -> i64
  (attrs avx2-fma)
  (local-buf keys 32)
  (let ((i i64 0) (zero i32x8 (v256-setzero-i256)) (magmask i32x8 (v256-set1-i32 0x7fffffff))
        (inf i32x8 (v256-set1-i32 0x7f800000)) (top i32x8 (v256-set1-i32 -2139095040)))
    (while (< i n)
      (if (> i (- n 8)) (set! i (- n 8)))
      (let* ((bits i32x8 (v256-loadu-i256 x i)) (mag i32x8 (v256-and-i256 bits magmask))
             (sign i32x8 (v256-cmpgt-i32 zero bits))
             (nan i64 (v256-movemask-f32 (v256-cast-i256->f32 (v256-cmpgt-i32 mag inf)))))
        (if (!= nan 0) (return (+ i (ctz nan))))
        (set! top (v256-max-i32 top (v256-sub-i32 (v256-xor-i256 mag sign) sign))))
      (set! i (+ i 8)))
    (v256-storeu-i256 keys 0 top))
  (let* ((top i64 (call-leaf sparse-max-key keys)) (key i32x8 (v256-set1-i32 top))
         (zero i32x8 (v256-setzero-i256)) (magmask i32x8 (v256-set1-i32 0x7fffffff)) (i i64 0))
    (while (< i n)
      (if (> i (- n 8)) (set! i (- n 8)))
      (let* ((bits i32x8 (v256-loadu-i256 x i)) (sign i32x8 (v256-cmpgt-i32 zero bits))
             (mag i32x8 (v256-and-i256 bits magmask))
             (v i32x8 (v256-sub-i32 (v256-xor-i256 mag sign) sign))
             (less i64 (v256-movemask-f32 (v256-cast-i256->f32 (v256-cmpgt-i32 key v)))))
        (if (!= less 255) (return (+ i (ctz (bit-xor less 255))))))
      (set! i (+ i 8)))
    (return 0)))

;; Dispatches for an already validated nonempty row.
(def- sparse-argmax ((x (ptr f32)) (n i64)) -> i64
  (if (and (>= n 8) (cpu-has-avx2-fma)) (return (call-leaf sparse-argmax-wide x n)))
  (return (call-leaf sparse-argmax-base x n)))

;; Returns the first NaN, otherwise the first maximum, storing its exact original bits. Empty rows return -1.
(def v256_argmax_f32 ((x (ptr f32)) (xl i64) (n i64) (best (ptr f32 mut))) -> i64
  (if (or (u> n 1073741824) (< xl n) (= (call-leaf sparse-span (ptr-addr x) xl 2) 0)
          (= (call-leaf sparse-span (ptr-addr best) 1 2) 0)
          (= (call-leaf v256_sparse_check_overlap (ptr-addr x) (* 4 xl) (ptr-addr best) 4) 1)) (return -1))
  (if (= n 0) (return -1))
  (let ((i i64 (call-leaf sparse-argmax x n)))
    (ptr-put-f32! best 0 (ptr-load-f32 x i))
    (return i)))

;; Writes -inf for inactive lanes without reading their input. Use true f32 division, not a reciprocal approximation.
(def- sparse-scale-base ((x (ptr f32)) (mask (ptr u16)) (dst (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (let ((i i64 0) (on i64 0))
    (while (< i n)
      (if (= (bit-and i 15) 0) (set! on (ptr-load-u16 mask (shr i 4))))
      (ptr-put-f32! dst i (if (= (bit-and on 1) 0) (bits->f32 0xff800000) (f32/ (ptr-load-f32 x i) temp)))
      (set! i (+ i 1))
      (set! on (shr on 1)))
    (return 0)))

;; Divides active logits by finite positive temp and stores the first maximum (NaNs first). The mask ABI is
;; unchanged: 16 logits per u16, low bit first. Exact in-place dst == x is allowed; other output aliasing is not.
;; The native path vectorizes the reduction only (the exposed v256 instruction set has no packed division).
(def v256_masked_softmax_stats_f32 ((x (ptr f32)) (xl i64) (mask (ptr u16)) (ml i64) (dst (ptr f32 mut))
                                   (dl i64) (best (ptr f32 mut)) (n i64) (temp f32)) -> i64
  (let ((tbits i64 (f32->bits temp)))
    (if (or (u> n 1073741824) (< xl n) (< dl n) (< ml (shr (+ n 15) 4))
            (= tbits 0) (u>= tbits 0x7f800000)) (return -1)))
  (let ((xa u64 (ptr-addr x)) (ma u64 (ptr-addr mask)) (da u64 (ptr-addr dst)) (ba u64 (ptr-addr best)))
    (if (or (= (call-leaf sparse-span xa xl 2) 0) (= (call-leaf sparse-span da dl 2) 0)
            (= (call-leaf sparse-span ma ml 1) 0) (= (call-leaf sparse-span ba 1 2) 0)) (return -1))
    (let ((xb u64 (* 4 xl)) (db u64 (* 4 dl)) (mb u64 (* 2 ml)))
      (if (or (and (!= da xa) (= (call-leaf v256_sparse_check_overlap da db xa xb) 1))
              (= (call-leaf v256_sparse_check_overlap da db ma mb) 1)
              (= (call-leaf v256_sparse_check_overlap ba 4 xa xb) 1)
              (= (call-leaf v256_sparse_check_overlap ba 4 da db) 1)
              (= (call-leaf v256_sparse_check_overlap ba 4 ma mb) 1)) (return -1))))
  (if (= n 0) (return 0))
  (call-leaf sparse-scale-base x mask dst n temp)
  (ptr-put-f32! best 0 (ptr-load-f32 dst (call-leaf sparse-argmax dst n)))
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

;; Expands eight quantized bytes per step: each lane gets the four-byte word that holds its byte, a per-lane
;; multiply moves that byte to the top, and a shift brings it down.
;; 0x4b000000 | (q ^ 128) is 2^23 + 128 + signed(q). The subtract is exact before one f32 multiply.
(def- sparse-q8-wide ((dst (ptr f32 mut)) (qs (ptr u32)) (sc (ptr u32)) (blocks i64)) -> i64
  (attrs avx2-fma)
  ;; Multipliers [2^24, 2^16, 2^8, 1] repeat for each word. The blend mask selects word two for lanes 4-7.
  (local-buf tab 64)
  (put-u64! tab 0 0x0001000001000000) (put-u64! tab 8 0x0000000100000100)
  (put-u64! tab 16 0x0001000001000000) (put-u64! tab 24 0x0000000100000100)
  (put-u64! tab 32 0) (put-u64! tab 40 0)
  (put-u64! tab 48 0xffffffffffffffff) (put-u64! tab 56 0xffffffffffffffff)
  (let ((b i64 0) (offset f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x4b000080)))
        (up i32x8 (v256-loadu-i256 tab 0)) (high i32x8 (v256-loadu-i256 tab 32)) (flip i32x8 (v256-set1-i32 0x4b000080)))
    (while (< b blocks)
      (let ((scale f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 sc b))))
            (i i64 (* 8 b)) (end i64 (* 8 (+ b 1))))
        (while (< i end)
          (let* ((w i32x8 (v256-blendv-i8 (v256-set1-i32 (ptr-load-u32 qs i)) (v256-set1-i32 (ptr-load-u32 qs (+ i 1))) high))
                 (q i32x8 (v256-xor-i256 (v256-srli-i32 (v256-mullo-i32 w up) 24) flip)))
            (v256-storeu-f32 dst (* 4 i) (v256-mul-f32 scale (v256-sub-f32 (v256-cast-i256->f32 q) offset))))
          (set! i (+ i 2))))
      (set! b (+ b 1)))
    (return 0)))

;; View quantized bytes as little-endian words for the wide loop's broadcasts.
(def- sparse-q8-words ((p (ptr u8))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; Dequantizes 32 signed bytes per block. Output may not alias either input, even beyond the accessed prefix.
(def v256_dequant_q8_f32 ((dst (ptr f32 mut)) (dl i64) (qs (ptr u8)) (ql i64) (sc (ptr f32)) (sl i64)
                          (blocks i64)) -> i64
  (if (u> blocks 33554432) (return -1))
  (let ((n i64 (* blocks 32)))
    (if (or (= (call-leaf sparse-buffers n (ptr-addr dst) dl 2 (ptr-addr qs) ql 0) 0) (< sl blocks)
            (= (call-leaf sparse-span (ptr-addr sc) sl 2) 0)
            (= (call-leaf v256_sparse_check_overlap (ptr-addr dst) (* 4 dl) (ptr-addr sc) (* 4 sl)) 1)) (return -1)))
  (if (= blocks 0) (return 0))
  (if (cpu-has-avx2-fma)
    (let-mv ((words (ptr u32)) (_unused i64)) (call-leaf sparse-f32-bits sc)
      (let-mv ((packed (ptr u32)) (_also-unused i64)) (call-leaf sparse-q8-words qs)
        (return (call-leaf sparse-q8-wide dst packed words blocks)))))
  (return (call-leaf sparse-q8-base dst qs sc blocks)))

;; Writable byte view for stores of eight packed 16-bit results.
(def- sparse-half-bytes-mut ((p (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Read-only byte view for loads of eight packed 16-bit inputs.
(def- sparse-half-bytes ((p (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr p) 0)))

;; BF16 widens by appending zero bits, including for sNaNs. Binary16 widening quiets sNaNs, and F16C can raise invalid.
(def- sparse-widen-half ((dst (ptr f32 mut)) (src (ptr u16)) (n i64) (bf i64)) -> i64
  (let ((i i64 0))
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (let-mv ((bytes (ptr u8)) (_unused i64)) (call-leaf sparse-half-bytes src)
        (while (<= (+ i 8) n)
          (let ((v v128 (ptr-load-v128 bytes (* 2 i))))
            (if (= bf 1) (v256-storeu-f32 dst i (v256-bf16x8->f32x8 v))
              (v256-storeu-f32 dst i (v256-cvtph-f32 v))))
          (set! i (+ i 8)))))
    (while (< i n)
      (let ((h i64 (ptr-load-u16 src i)))
        (ptr-put-f32! dst i (if (= bf 1) (bits->f32 (shl h 16)) (f16-bits->f32 h))))
      (set! i (+ i 1)))
    (return 0)))

;; BF16 preserves the sign and high NaN payload and sets the quiet bit. Binary16 emits a canonical positive qNaN.
;; F16C can set overflow/underflow/inexact flags; the scalar converters use integer rounding and do not set them.
(def- sparse-narrow-half ((dst (ptr u16 mut)) (src (ptr f32)) (n i64) (bf i64)) -> i64
  (let ((i i64 0))
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (let-mv ((bytes (ptr u8 mut)) (_unused i64)) (call-leaf sparse-half-bytes-mut dst)
        (let ((abs i32x8 (v256-set1-i32 0x7fffffff)) (inf i32x8 (v256-set1-i32 0x7f800000))
              (qnan i32x8 (v256-set1-i32 0x7fc00000)))
          (while (<= (+ i 8) n)
            (let ((v f32x8 (v256-loadu-f32 src i)))
              (if (= bf 1) (ptr-put-v128! bytes (* 2 i) (v256-f32x8->bf16x8 v))
                (let* ((bits i32x8 (v256-cast-f32->i256 v)) (nan i32x8 (v256-cmpgt-i32 (v256-and-i256 bits abs) inf))
                       (clean i32x8 (v256-blendv-i8 bits qnan nan)))
                  (ptr-put-v128! bytes (* 2 i) (v256-cvtps-ph (v256-cast-i256->f32 clean))))))
            (set! i (+ i 8))))))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 src i)))
        (ptr-put-u16! dst
          i
          (cond
            ((= bf 1) (f32->bf16-bits v))
            ((> (bit-and (f32->bits v) 0x7fffffff) 0x7f800000) 0x7e00)
            (t (f32->f16-bits v)))))
      (set! i (+ i 1)))
    (return 0)))

;; Rounds f32 to BF16, nearest with ties to even. Source and destination must be disjoint.
(def v256_f32_to_bf16_rne ((dst (ptr u16 mut)) (dl i64) (src (ptr f32)) (sl i64) (n i64)) -> i64
  (if (or (u> n 1073741824) (= (call-leaf sparse-buffers n (ptr-addr dst) dl 1 (ptr-addr src) sl 2) 0)) (return -1))
  (return (call-leaf sparse-narrow-half dst src n 1)))

;; Widens BF16 by appending 16 zero bits. Source and destination must be disjoint.
(def v256_bf16_to_f32 ((dst (ptr f32 mut)) (dl i64) (src (ptr u16)) (sl i64) (n i64)) -> i64
  (if (or (u> n 1073741824) (= (call-leaf sparse-buffers n (ptr-addr dst) dl 2 (ptr-addr src) sl 1) 0)) (return -1))
  (return (call-leaf sparse-widen-half dst src n 1)))

;; Rounds f32 to IEEE binary16, nearest with ties to even. Source and destination must be disjoint.
(def v256_f32_to_f16_rne ((dst (ptr u16 mut)) (dl i64) (src (ptr f32)) (sl i64) (n i64)) -> i64
  (if (or (u> n 1073741824) (= (call-leaf sparse-buffers n (ptr-addr dst) dl 1 (ptr-addr src) sl 2) 0)) (return -1))
  (return (call-leaf sparse-narrow-half dst src n 0)))

;; Widens IEEE binary16 to f32. Source and destination must be disjoint.
(def v256_f16_to_f32 ((dst (ptr f32 mut)) (dl i64) (src (ptr u16)) (sl i64) (n i64)) -> i64
  (if (or (u> n 1073741824) (= (call-leaf sparse-buffers n (ptr-addr dst) dl 2 (ptr-addr src) sl 1) 0)) (return -1))
  (return (call-leaf sparse-widen-half dst src n 0)))
