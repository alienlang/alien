;;; ext/ml/rt_aln/cpu/simd/simd_v512_tbe.als -- AVX-512 embedding-table kernels of the Pure-Alien CPU runtime
;;;
;;; Embedding-bag pooling of f32 and BF16 tables, row-wise Adagrad and row scatter-add in freestanding Typed Alien-S: no
;;; heap, no libc and one undefined symbol, a weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_tbe.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v512_tbe.o
;;;
;;; Dispatch: each kernel takes its 16-lane f32x16 path when (cpu-has-avx512) holds. Without AVX-512, or with
;;; ALIEN_NO_AVX512=1, it runs four SSE2 lanes. So do updates of very short rows, at most 2 elements for Adagrad and 8
;;; for scatter-add: a masked 64-byte load would wait for recent stores to the rows beside it.
;;;
;;; Tables: a buffer holds `total` rows of dim elements, and one table is its rows [base, base + rows). Indices are i64
;;; and relative to base, so many tables can share one buffer. No operand has padding between rows.
;;;
;;; Calling convention:
;;;   - A kernel checks every argument first, also when a dimension is 0. It returns -1 before any write if a dimension
;;;     or count is negative or above 2^30, the table does not fit in its buffer, a required pointer is NULL, an offset
;;;     or index is out of range, a flag is not 0 or 1, or an output overlaps any other operand. 0 means success.
;;;   - Pointers need no alignment. No access leaves an operand: tails use masked loads and stores.
;;;   - Index and offset buffers must not change during a call.
;;;   - To use many threads, give each one a range of bags, or index lists that share no row. Updates scale best if each
;;;     thread owns a contiguous range of rows, because one cache line of accumulators covers sixteen rows.
;;;
;;; Rounding: pooling and scatter-add round each product and each sum to f32 in index order, as TBE_FWD of cpu/tbe.aln
;;; does, so both paths and any split into threads give the same bits, except for the payload of a NaN. Adagrad fuses
;;; its multiply-adds with AVX-512 only.

;; ---- Arguments ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range that
;; runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v512_tbe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX-512 paths, else 0.
(def v512_tbe_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- v5t-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns 1 if rows [base, base + rows) of dim elements lie in a buffer of total rows.
(def- v5t-table-ok ((total i64) (base i64) (rows i64) (dim i64)) -> i64
  (if (or (= (call-leaf v5t-dim-ok total) 0) (= (call-leaf v5t-dim-ok base) 0) (= (call-leaf v5t-dim-ok rows) 0)
        (= (call-leaf v5t-dim-ok dim) 0))
    (return 0))
  (return (if (<= (+ base rows) total) 1 0)))

;; Returns 1 if off[0..bags] never decreases and stays within [0, nidx].
(def- v5t-offsets-ok ((off (ptr i64)) (bags i64) (nidx i64)) -> i64
  (let ((prev i64 0) (b i64 0))
    (while (<= b bags)
      (let ((v i64 (ptr-load-i64 off b)))
        (if (< v prev) (return 0))
        (set! prev v))
      (set! b (+ b 1)))
    (return (if (<= prev nidx) 1 0))))

;; Returns 1 if idx[lo..hi) all name one of `rows` rows.
(def- v5t-indices-ok ((idx (ptr i64)) (lo i64) (hi i64) (rows i64)) -> i64
  (let ((k i64 lo))
    (while (< k hi)
      (if (u>= (ptr-load-i64 idx k) rows) (return 0))
      (set! k (+ k 1)))
    (return 1)))

;; Returns the mask of the first n of 16 lanes, for any n.
(def- v5t-lanes ((n i64)) -> i64
  (if (<= n 0) (return 0))
  (return (if (>= n 16) 65535 (- (shl 1 n) 1))))

;; Returns the mask of the first n of 64 bytes, for any n.
(def- v5t-bytes ((n i64)) -> i64
  (if (<= n 0) (return 0))
  (return (if (>= n 64) -1 (- (shl 1 n) 1))))

;; ---- Rows with SSE2 ----

;; dst[d + i] += src[s + i] * w for n elements. SSE2 fma rounds the product and then the sum.
(def- v5t-add-row ((dst (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64) (n i64) (w f32)) -> i64
  (let ((i i64 0) (vw v128 (v128-splat-f32 w)))
    (while (<= i (- n 4))
      (ptr-put-v128! dst (+ d i) (v128-fma-f32 (ptr-load-v128 dst (+ d i)) (ptr-load-v128 src (+ s i)) vw))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i)) (f32* (ptr-load-f32 src (+ s i)) w)))
      (set! i (+ i 1)))
    (return 0)))

;; v5t-add-row for a BF16 source, also given as bytes. A BF16 value is the top half of its f32.
(def- v5t-add-row-bf16 ((dst (ptr f32 mut)) (d i64) (src (ptr u16)) (bytes (ptr u8)) (s i64) (n i64) (w f32)) -> i64
  (let ((i i64 0) (vw v128 (v128-splat-f32 w)) (zero v128 (v128-splat-f32 0.0)))
    (while (<= i (- n 8))
      (let ((v v128 (ptr-load-v128 bytes (* 2 (+ s i)))) (p i64 (+ d i)) (q i64 (+ d (+ i 4))))
        (ptr-put-v128! dst p (v128-fma-f32 (ptr-load-v128 dst p) (v128-unpacklo-i16 zero v) vw))
        (ptr-put-v128! dst q (v128-fma-f32 (ptr-load-v128 dst q) (v128-unpackhi-i16 zero v) vw)))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i))
                                      (f32* (bits->f32 (shl (ptr-load-u16 src (+ s i)) 16)) w)))
      (set! i (+ i 1)))
    (return 0)))

;; Fills n elements from dst[d] with zeros.
(def- v5t-zero ((dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= i (- n 4))
      (ptr-put-v128! dst (+ d i) (v128-splat-f32 0.0))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; Multiplies n elements from dst[d] by f.
(def- v5t-scale ((dst (ptr f32 mut)) (d i64) (n i64) (f f32)) -> i64
  (let ((i i64 0) (vf v128 (v128-splat-f32 f)))
    (while (<= i (- n 4))
      (ptr-put-v128! dst (+ d i) (v128-f32x4-mul (ptr-load-v128 dst (+ d i)) vf))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32* (ptr-load-f32 dst (+ d i)) f))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Pooling with SSE2 ----

;; Pools 32 columns of the bag idx[s..e): out[o + i] = f * sum of tab[org + idx[k] * dim + i] * psw[k]. A NULL psw
;; counts as ones.
(def- v5t-pool32-sse ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                      (psw (ptr f32)) (f f32)) -> i64
  (let ((k i64 s) (vf v128 (v128-splat-f32 f)) (w v128 (v128-splat-f32 1.0)) (hw i64 (ptr-addr psw))
        (a0 v128 (v128-splat-f32 0.0)) (a1 v128 (v128-splat-f32 0.0)) (a2 v128 (v128-splat-f32 0.0))
        (a3 v128 (v128-splat-f32 0.0)) (a4 v128 (v128-splat-f32 0.0)) (a5 v128 (v128-splat-f32 0.0))
        (a6 v128 (v128-splat-f32 0.0)) (a7 v128 (v128-splat-f32 0.0)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
        (set! a0 (v128-fma-f32 a0 (ptr-load-v128 tab r) w))
        (set! a1 (v128-fma-f32 a1 (ptr-load-v128 tab (+ r 4)) w))
        (set! a2 (v128-fma-f32 a2 (ptr-load-v128 tab (+ r 8)) w))
        (set! a3 (v128-fma-f32 a3 (ptr-load-v128 tab (+ r 12)) w))
        (set! a4 (v128-fma-f32 a4 (ptr-load-v128 tab (+ r 16)) w))
        (set! a5 (v128-fma-f32 a5 (ptr-load-v128 tab (+ r 20)) w))
        (set! a6 (v128-fma-f32 a6 (ptr-load-v128 tab (+ r 24)) w))
        (set! a7 (v128-fma-f32 a7 (ptr-load-v128 tab (+ r 28)) w)))
      (set! k (+ k 1)))
    (ptr-put-v128! out o (v128-f32x4-mul a0 vf))
    (ptr-put-v128! out (+ o 4) (v128-f32x4-mul a1 vf))
    (ptr-put-v128! out (+ o 8) (v128-f32x4-mul a2 vf))
    (ptr-put-v128! out (+ o 12) (v128-f32x4-mul a3 vf))
    (ptr-put-v128! out (+ o 16) (v128-f32x4-mul a4 vf))
    (ptr-put-v128! out (+ o 20) (v128-f32x4-mul a5 vf))
    (ptr-put-v128! out (+ o 24) (v128-f32x4-mul a6 vf))
    (ptr-put-v128! out (+ o 28) (v128-f32x4-mul a7 vf))
    (return 0)))

;; v5t-pool32-sse for a BF16 table; tab holds bytes, and org and dim count columns.
(def- v5t-pool32-bf16-sse ((out (ptr f32 mut)) (o i64) (tab (ptr u8)) (org i64) (dim i64) (idx (ptr i64)) (s i64)
                           (e i64) (psw (ptr f32)) (f f32)) -> i64
  (let ((k i64 s) (vf v128 (v128-splat-f32 f)) (w v128 (v128-splat-f32 1.0)) (zero v128 (v128-splat-f32 0.0))
        (hw i64 (ptr-addr psw))
        (a0 v128 (v128-splat-f32 0.0)) (a1 v128 (v128-splat-f32 0.0)) (a2 v128 (v128-splat-f32 0.0))
        (a3 v128 (v128-splat-f32 0.0)) (a4 v128 (v128-splat-f32 0.0)) (a5 v128 (v128-splat-f32 0.0))
        (a6 v128 (v128-splat-f32 0.0)) (a7 v128 (v128-splat-f32 0.0)))
    (while (< k e)
      (let ((r i64 (* 2 (+ org (* (ptr-load-i64 idx k) dim)))))
        (if (!= hw 0) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
        (let ((v v128 (ptr-load-v128 tab r)))
          (set! a0 (v128-fma-f32 a0 (v128-unpacklo-i16 zero v) w))
          (set! a1 (v128-fma-f32 a1 (v128-unpackhi-i16 zero v) w)))
        (let ((v v128 (ptr-load-v128 tab (+ r 16))))
          (set! a2 (v128-fma-f32 a2 (v128-unpacklo-i16 zero v) w))
          (set! a3 (v128-fma-f32 a3 (v128-unpackhi-i16 zero v) w)))
        (let ((v v128 (ptr-load-v128 tab (+ r 32))))
          (set! a4 (v128-fma-f32 a4 (v128-unpacklo-i16 zero v) w))
          (set! a5 (v128-fma-f32 a5 (v128-unpackhi-i16 zero v) w)))
        (let ((v v128 (ptr-load-v128 tab (+ r 48))))
          (set! a6 (v128-fma-f32 a6 (v128-unpacklo-i16 zero v) w))
          (set! a7 (v128-fma-f32 a7 (v128-unpackhi-i16 zero v) w))))
      (set! k (+ k 1)))
    (ptr-put-v128! out o (v128-f32x4-mul a0 vf))
    (ptr-put-v128! out (+ o 4) (v128-f32x4-mul a1 vf))
    (ptr-put-v128! out (+ o 8) (v128-f32x4-mul a2 vf))
    (ptr-put-v128! out (+ o 12) (v128-f32x4-mul a3 vf))
    (ptr-put-v128! out (+ o 16) (v128-f32x4-mul a4 vf))
    (ptr-put-v128! out (+ o 20) (v128-f32x4-mul a5 vf))
    (ptr-put-v128! out (+ o 24) (v128-f32x4-mul a6 vf))
    (ptr-put-v128! out (+ o 28) (v128-f32x4-mul a7 vf))
    (return 0)))

;; Pools the last n columns of a bag into memory, one row at a time.
(def- v5t-pool-rest-sse ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                         (psw (ptr f32)) (n i64) (f f32)) -> i64
  (let ((k i64 s) (w f32 1.0))
    (call-leaf v5t-zero out o n)
    (while (< k e)
      (if (!= (ptr-addr psw) 0) (set! w (ptr-load-f32 psw k)))
      (call-leaf v5t-add-row out o tab (+ org (* (ptr-load-i64 idx k) dim)) n w)
      (set! k (+ k 1)))
    (call-leaf v5t-scale out o n f)
    (return 0)))

;; v5t-pool-rest-sse for a BF16 table.
(def- v5t-pool-rest-bf16-sse ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (bytes (ptr u8)) (org i64) (dim i64)
                              (idx (ptr i64)) (s i64) (e i64) (psw (ptr f32)) (n i64) (f f32)) -> i64
  (let ((k i64 s) (w f32 1.0))
    (call-leaf v5t-zero out o n)
    (while (< k e)
      (if (!= (ptr-addr psw) 0) (set! w (ptr-load-f32 psw k)))
      (call-leaf v5t-add-row-bf16 out o tab bytes (+ org (* (ptr-load-i64 idx k) dim)) n w)
      (set! k (+ k 1)))
    (call-leaf v5t-scale out o n f)
    (return 0)))

;; ---- Pooling with AVX-512 ----

;; Views f32 weights as words. The 512-bit loops broadcast them as integers, which needs no SSE load.
(def- v5t-as-words ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; 128 columns of v5t-pool32-sse with 16 lanes. The product rounds before the sum, so this is not a fused multiply-add.
(def- v5t-pool128 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                   (psw (ptr u32)) (f f32)) -> i64 (attrs avx512)
  (let ((k i64 s) (a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32)) (a2 f32x16 (v512-setzero-f32))
        (a3 f32x16 (v512-setzero-f32)) (a4 f32x16 (v512-setzero-f32)) (a5 f32x16 (v512-setzero-f32))
        (a6 f32x16 (v512-setzero-f32)) (a7 f32x16 (v512-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (set! a0 (v512-add-f32 a0 (v512-loadu-f32 tab r)))
          (set! a1 (v512-add-f32 a1 (v512-loadu-f32 tab (+ r 16))))
          (set! a2 (v512-add-f32 a2 (v512-loadu-f32 tab (+ r 32))))
          (set! a3 (v512-add-f32 a3 (v512-loadu-f32 tab (+ r 48))))
          (set! a4 (v512-add-f32 a4 (v512-loadu-f32 tab (+ r 64))))
          (set! a5 (v512-add-f32 a5 (v512-loadu-f32 tab (+ r 80))))
          (set! a6 (v512-add-f32 a6 (v512-loadu-f32 tab (+ r 96))))
          (set! a7 (v512-add-f32 a7 (v512-loadu-f32 tab (+ r 112)))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim)))
              (w f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-loadu-f32 tab r) w)))
          (set! a1 (v512-add-f32 a1 (v512-mul-f32 (v512-loadu-f32 tab (+ r 16)) w)))
          (set! a2 (v512-add-f32 a2 (v512-mul-f32 (v512-loadu-f32 tab (+ r 32)) w)))
          (set! a3 (v512-add-f32 a3 (v512-mul-f32 (v512-loadu-f32 tab (+ r 48)) w)))
          (set! a4 (v512-add-f32 a4 (v512-mul-f32 (v512-loadu-f32 tab (+ r 64)) w)))
          (set! a5 (v512-add-f32 a5 (v512-mul-f32 (v512-loadu-f32 tab (+ r 80)) w)))
          (set! a6 (v512-add-f32 a6 (v512-mul-f32 (v512-loadu-f32 tab (+ r 96)) w)))
          (set! a7 (v512-add-f32 a7 (v512-mul-f32 (v512-loadu-f32 tab (+ r 112)) w))))
        (set! k (+ k 1))))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! out o (v512-mul-f32 a0 vf))
      (v512-storeu-f32! out (+ o 16) (v512-mul-f32 a1 vf))
      (v512-storeu-f32! out (+ o 32) (v512-mul-f32 a2 vf))
      (v512-storeu-f32! out (+ o 48) (v512-mul-f32 a3 vf))
      (v512-storeu-f32! out (+ o 64) (v512-mul-f32 a4 vf))
      (v512-storeu-f32! out (+ o 80) (v512-mul-f32 a5 vf))
      (v512-storeu-f32! out (+ o 96) (v512-mul-f32 a6 vf))
      (v512-storeu-f32! out (+ o 112) (v512-mul-f32 a7 vf)))
    (return 0)))

;; 64 columns of v5t-pool32-sse.
(def- v5t-pool64 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                  (psw (ptr u32)) (f f32)) -> i64 (attrs avx512)
  (let ((k i64 s) (a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32)) (a2 f32x16 (v512-setzero-f32))
        (a3 f32x16 (v512-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (set! a0 (v512-add-f32 a0 (v512-loadu-f32 tab r)))
          (set! a1 (v512-add-f32 a1 (v512-loadu-f32 tab (+ r 16))))
          (set! a2 (v512-add-f32 a2 (v512-loadu-f32 tab (+ r 32))))
          (set! a3 (v512-add-f32 a3 (v512-loadu-f32 tab (+ r 48)))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim)))
              (w f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-loadu-f32 tab r) w)))
          (set! a1 (v512-add-f32 a1 (v512-mul-f32 (v512-loadu-f32 tab (+ r 16)) w)))
          (set! a2 (v512-add-f32 a2 (v512-mul-f32 (v512-loadu-f32 tab (+ r 32)) w)))
          (set! a3 (v512-add-f32 a3 (v512-mul-f32 (v512-loadu-f32 tab (+ r 48)) w))))
        (set! k (+ k 1))))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! out o (v512-mul-f32 a0 vf))
      (v512-storeu-f32! out (+ o 16) (v512-mul-f32 a1 vf))
      (v512-storeu-f32! out (+ o 32) (v512-mul-f32 a2 vf))
      (v512-storeu-f32! out (+ o 48) (v512-mul-f32 a3 vf)))
    (return 0)))

;; The last n of 1 to 63 columns of a bag. Zero both operands of each inactive multiply, even for infinite weights.
(def- v5t-pool-rest ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                     (psw (ptr u32)) (n i64) (f f32)) -> i64 (attrs avx512)
  (let* ((k0 i64 (call-leaf v5t-lanes n)) (k1 i64 (call-leaf v5t-lanes (- n 16)))
         (k2 i64 (call-leaf v5t-lanes (- n 32))) (k3 i64 (call-leaf v5t-lanes (- n 48))) (k i64 s)
         (w f32x16 (v512-set1-f32 1.0))
         (a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32)) (a2 f32x16 (v512-setzero-f32))
         (a3 f32x16 (v512-setzero-f32)) (hw i64 (ptr-addr psw)))
    (if (<= n 16)
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-maskz-loadu-f32 k0 tab r) (v512-maskz-mov-f32 k0 w)))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-loadu-f32 tab r) w)))
          (set! a1 (v512-add-f32 a1 (v512-mul-f32 (v512-maskz-loadu-f32 k1 tab (+ r 16)) (v512-maskz-mov-f32 k1 w))))
          (if (> n 32)
            (progn
              (set! a2 (v512-add-f32 a2 (v512-mul-f32 (v512-maskz-loadu-f32 k2 tab (+ r 32)) (v512-maskz-mov-f32 k2 w))))
              (set! a3 (v512-add-f32 a3 (v512-mul-f32 (v512-maskz-loadu-f32 k3 tab (+ r 48)) (v512-maskz-mov-f32 k3 w)))))))
        (set! k (+ k 1))))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-mask-storeu-f32! k0 out o (v512-mul-f32 a0 vf))
      (if (> n 16) (v512-mask-storeu-f32! k1 out (+ o 16) (v512-mul-f32 a1 vf)))
      (if (> n 32) (v512-mask-storeu-f32! k2 out (+ o 32) (v512-mul-f32 a2 vf)))
      (if (> n 48) (v512-mask-storeu-f32! k3 out (+ o 48) (v512-mul-f32 a3 vf))))
    (return 0)))

;; ---- BF16 pooling with AVX-512 ----

;; v512 has no shift and no move between lanes, so columns are widened in place. A 64-byte load from an even column
;; holds each odd column in the top half of a lane, and a load that is two bytes off does the same for the even columns.
;; Clearing the low halves completes the widening. Even and odd columns have separate sums, which v5t-weave interleaves
;; once per bag. The first column has its own sum, so that no load needs the two bytes before a row: they can belong to
;; another cache line or to an unmapped page. Hence the first even vector starts at column 2 and the others at multiples
;; of 32. The first one is stored one element late; the odd sums then overwrite its last lane. In the 64- and
;; 128-column blocks that lane duplicates real column 32, so it cannot add any FP exceptions.

;; Views a halfword table as bytes, the element type that 16-byte loads accept.
(def- v5t-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; Interleaves blocks of 32 results in place. The first half of a block holds its even columns, the second its odd ones.
(def- v5t-weave ((out (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((a0 v128 (ptr-load-v128 out (+ o i))) (b0 v128 (ptr-load-v128 out (+ o (+ i 16))))
             (a1 v128 (ptr-load-v128 out (+ o (+ i 4)))) (b1 v128 (ptr-load-v128 out (+ o (+ i 20))))
             (a2 v128 (ptr-load-v128 out (+ o (+ i 8)))) (b2 v128 (ptr-load-v128 out (+ o (+ i 24))))
             (a3 v128 (ptr-load-v128 out (+ o (+ i 12)))) (b3 v128 (ptr-load-v128 out (+ o (+ i 28)))))
        (ptr-put-v128! out (+ o i) (v128-unpacklo-f32 a0 b0))
        (ptr-put-v128! out (+ o (+ i 4)) (v128-unpackhi-f32 a0 b0))
        (ptr-put-v128! out (+ o (+ i 8)) (v128-unpacklo-f32 a1 b1))
        (ptr-put-v128! out (+ o (+ i 12)) (v128-unpackhi-f32 a1 b1))
        (ptr-put-v128! out (+ o (+ i 16)) (v128-unpacklo-f32 a2 b2))
        (ptr-put-v128! out (+ o (+ i 20)) (v128-unpackhi-f32 a2 b2))
        (ptr-put-v128! out (+ o (+ i 24)) (v128-unpacklo-f32 a3 b3))
        (ptr-put-v128! out (+ o (+ i 28)) (v128-unpackhi-f32 a3 b3)))
      (set! i (+ i 32)))
    (return 0)))

;; v5t-weave for one block in a stack buffer. The IR verifier wants constant offsets there.
(def- v5t-weave-buf ((buf (slice u8 mut))) -> i64
  (let* ((a0 v128 (load-v128-f32 buf 0)) (b0 v128 (load-v128-f32 buf 64))
         (a1 v128 (load-v128-f32 buf 16)) (b1 v128 (load-v128-f32 buf 80))
         (a2 v128 (load-v128-f32 buf 32)) (b2 v128 (load-v128-f32 buf 96))
         (a3 v128 (load-v128-f32 buf 48)) (b3 v128 (load-v128-f32 buf 112)))
    (put-v128-f32! buf 0 (v128-unpacklo-f32 a0 b0))
    (put-v128-f32! buf 16 (v128-unpackhi-f32 a0 b0))
    (put-v128-f32! buf 32 (v128-unpacklo-f32 a1 b1))
    (put-v128-f32! buf 48 (v128-unpackhi-f32 a1 b1))
    (put-v128-f32! buf 64 (v128-unpacklo-f32 a2 b2))
    (put-v128-f32! buf 80 (v128-unpackhi-f32 a2 b2))
    (put-v128-f32! buf 96 (v128-unpacklo-f32 a3 b3))
    (put-v128-f32! buf 112 (v128-unpackhi-f32 a3 b3)))
  (return 0))

;; v5t-pool128 for a BF16 table.
(def- v5t-pool128-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (org i64) (dim i64) (idx (ptr i64)) (s i64)
                        (e i64) (psw (ptr u32)) (f f32)) -> i64 (attrs avx512)
  (let* ((k i64 s) (hi i32x16 (v512-set1-i32 -65536)) (x i32x16 hi) (w f32x16 (v512-set1-f32 1.0))
         (hw i64 (ptr-addr psw)) (c0 f32x16 (v512-setzero-f32)) (a0 f32x16 (v512-setzero-f32))
         (a1 f32x16 (v512-setzero-f32)) (a2 f32x16 (v512-setzero-f32)) (a3 f32x16 (v512-setzero-f32))
         (b0 f32x16 (v512-setzero-f32)) (b1 f32x16 (v512-setzero-f32)) (b2 f32x16 (v512-setzero-f32))
         (b3 f32x16 (v512-setzero-f32)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
        (set! x (v512-set1-i32 (shl (ptr-load-u16 tab r) 16)))
        (set! c0 (v512-add-f32 c0 (v512-mul-f32 (v512-cast-i512->f32 x) w)))
        (set! x (v512-loadu-i512 tab (+ r 1)))
        (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab r))
        (set! b0 (v512-add-f32 b0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 31)))
        (set! a1 (v512-add-f32 a1 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 32)))
        (set! b1 (v512-add-f32 b1 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 63)))
        (set! a2 (v512-add-f32 a2 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 64)))
        (set! b2 (v512-add-f32 b2 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 95)))
        (set! a3 (v512-add-f32 a3 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 96)))
        (set! b3 (v512-add-f32 b3 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w))))
      (set! k (+ k 1)))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! out (+ o 1) (v512-mul-f32 a0 vf))
      (v512-storeu-f32! out (+ o 16) (v512-mul-f32 b0 vf))
      (v512-storeu-f32! out (+ o 32) (v512-mul-f32 a1 vf))
      (v512-storeu-f32! out (+ o 48) (v512-mul-f32 b1 vf))
      (v512-storeu-f32! out (+ o 64) (v512-mul-f32 a2 vf))
      (v512-storeu-f32! out (+ o 80) (v512-mul-f32 b2 vf))
      (v512-storeu-f32! out (+ o 96) (v512-mul-f32 a3 vf))
      (v512-storeu-f32! out (+ o 112) (v512-mul-f32 b3 vf))
      (v512-mask-storeu-f32! 1 out o (v512-mul-f32 c0 vf)))
    (return (call-leaf v5t-weave out o 128))))

;; v5t-pool64 for a BF16 table.
(def- v5t-pool64-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                       (psw (ptr u32)) (f f32)) -> i64 (attrs avx512)
  (let* ((k i64 s) (hi i32x16 (v512-set1-i32 -65536)) (x i32x16 hi) (w f32x16 (v512-set1-f32 1.0))
         (hw i64 (ptr-addr psw)) (c0 f32x16 (v512-setzero-f32)) (a0 f32x16 (v512-setzero-f32))
         (a1 f32x16 (v512-setzero-f32))
         (b0 f32x16 (v512-setzero-f32)) (b1 f32x16 (v512-setzero-f32)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
        (set! x (v512-set1-i32 (shl (ptr-load-u16 tab r) 16)))
        (set! c0 (v512-add-f32 c0 (v512-mul-f32 (v512-cast-i512->f32 x) w)))
        (set! x (v512-loadu-i512 tab (+ r 1)))
        (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab r))
        (set! b0 (v512-add-f32 b0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 31)))
        (set! a1 (v512-add-f32 a1 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w)))
        (set! x (v512-loadu-i512 tab (+ r 32)))
        (set! b1 (v512-add-f32 b1 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w))))
      (set! k (+ k 1)))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! out (+ o 1) (v512-mul-f32 a0 vf))
      (v512-storeu-f32! out (+ o 16) (v512-mul-f32 b0 vf))
      (v512-storeu-f32! out (+ o 32) (v512-mul-f32 a1 vf))
      (v512-storeu-f32! out (+ o 48) (v512-mul-f32 b1 vf))
      (v512-mask-storeu-f32! 1 out o (v512-mul-f32 c0 vf)))
    (return (call-leaf v5t-weave out o 64))))

;; v5t-pool64-bf16 for 32 columns. Mask off the last lane's high half in the even load and zero its weight as well.
;; bytes is tab as bytes, the element type that byte masks need.
(def- v5t-pool32-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (bytes (ptr u8)) (org i64) (dim i64) (idx (ptr i64))
                       (s i64) (e i64) (psw (ptr u32)) (f f32)) -> i64 (attrs avx512)
  (let* ((k i64 s) (hi i32x16 (v512-set1-i32 -65536)) (x i32x16 hi) (w f32x16 (v512-set1-f32 1.0))
         (hw i64 (ptr-addr psw)) (c0 f32x16 (v512-setzero-f32)) (a0 f32x16 (v512-setzero-f32))
         (b0 f32x16 (v512-setzero-f32)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
        (set! x (v512-set1-i32 (shl (ptr-load-u16 tab r) 16)))
        (set! c0 (v512-add-f32 c0 (v512-mul-f32 (v512-cast-i512->f32 x) w)))
        (set! x (v512-maskz-loadu-i8 4611686018427387903 bytes (+ (* r 2) 2)))
        (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi))
                                               (v512-maskz-mov-f32 32767 w))))
        (set! x (v512-loadu-i512 tab r))
        (set! b0 (v512-add-f32 b0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) w))))
      (set! k (+ k 1)))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! out (+ o 1) (v512-mul-f32 a0 vf))
      (v512-storeu-f32! out (+ o 16) (v512-mul-f32 b0 vf))
      (v512-mask-storeu-f32! 1 out o (v512-mul-f32 c0 vf)))
    (return (call-leaf v5t-weave out o 32))))

;; The last n of 1 to 31 columns of a BF16 bag. Byte masks bound the loads; lane masks zero the weights where no high
;; half was loaded. Results are interleaved in a stack buffer because out has no room for whole vectors.
(def- v5t-pool-rest-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (bytes (ptr u8)) (org i64) (dim i64)
                          (idx (ptr i64)) (s i64) (e i64) (psw (ptr u32)) (n i64) (f f32)) -> i64 (attrs avx512)
  (local-buf buf 128)
  (let* ((ka i64 (call-leaf v5t-bytes (- (* 2 n) 2))) (kb i64 (call-leaf v5t-bytes (* 2 n)))
         (ma i64 (call-leaf v5t-lanes (shr (- n 1) 1))) (mb i64 (call-leaf v5t-lanes (shr n 1))) (k i64 s)
         (hi i32x16 (v512-set1-i32 -65536)) (x i32x16 hi) (w f32x16 (v512-set1-f32 1.0)) (hw i64 (ptr-addr psw))
         (c0 f32x16 (v512-setzero-f32)) (a0 f32x16 (v512-setzero-f32)) (b0 f32x16 (v512-setzero-f32)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 psw k)))))
        (set! x (v512-set1-i32 (shl (ptr-load-u16 tab r) 16)))
        (set! c0 (v512-add-f32 c0 (v512-mul-f32 (v512-cast-i512->f32 x) w)))
        (set! x (v512-maskz-loadu-i8 ka bytes (+ (* r 2) 2)))
        (set! a0 (v512-add-f32 a0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) (v512-maskz-mov-f32 ma w))))
        (set! x (v512-maskz-loadu-i8 kb bytes (* r 2)))
        (set! b0 (v512-add-f32 b0 (v512-mul-f32 (v512-cast-i512->f32 (v512-and-i512 x hi)) (v512-maskz-mov-f32 mb w)))))
      (set! k (+ k 1)))
    (let ((vf f32x16 (v512-set1-f32 f)))
      (v512-storeu-f32! buf 4 (v512-mul-f32 a0 vf))
      (v512-storeu-f32! buf 64 (v512-mul-f32 b0 vf))
      (v512-mask-storeu-f32! 1 buf 0 (v512-mul-f32 c0 vf)))
    (call-leaf v5t-weave-buf buf)
    (v512-mask-storeu-f32! (call-leaf v5t-lanes n) out o (v512-loadu-f32 buf 0))
    (if (> n 16) (v512-mask-storeu-f32! (call-leaf v5t-lanes (- n 16)) out (+ o 16) (v512-loadu-f32 buf 64)))
    (return 0)))

;; ---- Pooling entry points ----

;; Factor that turns the sum of n rows into the result of a bag: f32 1 / n for a mean, else 1.
(def- v5t-factor ((mean i64) (n i64)) -> f32
  (if (or (= mean 0) (< n 2)) (return 1.0))
  (return (f32/ 1.0 (i64->f32 n))))

;; Checks every argument that both table types share. ebytes is the size of a table element, and the pointers come as
;; addresses.
(def- v5t-fwd-ok ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64) (ebytes i64) (out i64)
                  (tab i64) (idx i64) (off i64) (psw i64)) -> i64
  (if (or (= (call-leaf v5t-table-ok total base rows dim) 0) (= (call-leaf v5t-dim-ok bags) 0)
        (= (call-leaf v5t-dim-ok nidx) 0) (< mean 0) (> mean 1) (= out 0) (= tab 0) (= idx 0) (= off 0))
    (return 0))
  (let ((ob i64 (* (* bags dim) 4)))
    (if (or (= (call-leaf v512_tbe_check_overlap out ob tab (* (* total dim) ebytes)) 1)
          (= (call-leaf v512_tbe_check_overlap out ob idx (* nidx 8)) 1)
          (= (call-leaf v512_tbe_check_overlap out ob off (* (+ bags 1) 8)) 1)
          (and (!= psw 0) (= (call-leaf v512_tbe_check_overlap out ob psw (* nidx 4)) 1)))
      (return 0)))
  (return 1))

;; Embedding-bag pooling of an f32 table into `bags` contiguous rows of dim elements. Bag b pools the rows named by
;; idx[off[b]..off[b + 1]), each times its element of psw, or times 1 if psw is NULL. mean = 1 divides by the number of
;; indices and not by the sum of the weights. An empty bag gives zeros. off has bags + 1 ascending elements, and idx and
;; psw have nidx elements, of which only those inside bags are used.
(def v512_tbe_fwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64) (out (ptr f32 mut))
                       (tab (ptr f32)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32))) -> i64
  (if (= (call-leaf v5t-fwd-ok total base rows dim bags nidx mean 4 (ptr-addr out) (ptr-addr tab) (ptr-addr idx)
                    (ptr-addr off) (ptr-addr psw))
         0)
    (return -1))
  (if (= (call-leaf v5t-offsets-ok off bags nidx) 0) (return -1))
  (if (= (call-leaf v5t-indices-ok idx (ptr-load-i64 off 0) (ptr-load-i64 off bags) rows) 0) (return -1))
  (if (= (* bags dim) 0) (return 0))
  (let-mv ((pw (ptr u32)) (u0 i64)) (call-leaf v5t-as-words psw)
    (let ((b i64 0) (org i64 (* base dim)))
      (while (< b bags)
        (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1)))
               (f f32 (call-leaf v5t-factor mean (- e s))) (o i64 (* b dim)) (c i64 0))
          (if (cpu-has-avx512)
            (progn
              (while (<= c (- dim 128))
                (call-leaf v5t-pool128 out (+ o c) tab (+ org c) dim idx s e pw f)
                (set! c (+ c 128)))
              (if (<= c (- dim 64))
                (progn
                  (call-leaf v5t-pool64 out (+ o c) tab (+ org c) dim idx s e pw f)
                  (set! c (+ c 64))))
              (if (< c dim) (call-leaf v5t-pool-rest out (+ o c) tab (+ org c) dim idx s e pw (- dim c) f)))
            (progn
              (while (<= c (- dim 32))
                (call-leaf v5t-pool32-sse out (+ o c) tab (+ org c) dim idx s e psw f)
                (set! c (+ c 32)))
              (if (< c dim)
                (call-leaf v5t-pool-rest-sse out (+ o c) tab (+ org c) dim idx s e psw (- dim c) f)))))
        (set! b (+ b 1)))
      (return 0))))

;; v512_tbe_fwd_f32 for a BF16 table. Every BF16 value converts exactly, and the sums and results are f32.
(def v512_tbe_fwd_bf16 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64)
                        (out (ptr f32 mut)) (tab (ptr u16)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32))) -> i64
  (if (= (call-leaf v5t-fwd-ok total base rows dim bags nidx mean 2 (ptr-addr out) (ptr-addr tab) (ptr-addr idx)
                    (ptr-addr off) (ptr-addr psw))
         0)
    (return -1))
  (if (= (call-leaf v5t-offsets-ok off bags nidx) 0) (return -1))
  (if (= (call-leaf v5t-indices-ok idx (ptr-load-i64 off 0) (ptr-load-i64 off bags) rows) 0) (return -1))
  (if (= (* bags dim) 0) (return 0))
  (let-mv ((bytes (ptr u8)) (u0 i64)) (call-leaf v5t-as-bytes tab)
    (let-mv ((pw (ptr u32)) (u1 i64)) (call-leaf v5t-as-words psw)
      (let ((b i64 0) (org i64 (* base dim)))
        (while (< b bags)
          (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1)))
                 (f f32 (call-leaf v5t-factor mean (- e s))) (o i64 (* b dim)) (c i64 0))
            (if (cpu-has-avx512)
              (progn
                (while (<= c (- dim 128))
                  (call-leaf v5t-pool128-bf16 out (+ o c) tab (+ org c) dim idx s e pw f)
                  (set! c (+ c 128)))
                (if (<= c (- dim 64))
                  (progn
                    (call-leaf v5t-pool64-bf16 out (+ o c) tab (+ org c) dim idx s e pw f)
                    (set! c (+ c 64))))
                (if (<= c (- dim 32))
                  (progn
                    (call-leaf v5t-pool32-bf16 out (+ o c) tab bytes (+ org c) dim idx s e pw f)
                    (set! c (+ c 32))))
                (if (< c dim)
                  (call-leaf v5t-pool-rest-bf16 out (+ o c) tab bytes (+ org c) dim idx s e pw (- dim c) f)))
              (progn
                (while (<= c (- dim 32))
                  (call-leaf v5t-pool32-bf16-sse out (+ o c) bytes (+ org c) dim idx s e psw f)
                  (set! c (+ c 32)))
                (if (< c dim)
                  (call-leaf v5t-pool-rest-bf16-sse out (+ o c) tab bytes (+ org c) dim idx s e psw (- dim c) f)))))
          (set! b (+ b 1)))
        (return 0)))))

;; ---- Row-wise Adagrad ----

;; Steps rows k, k + 1, ... of an Adagrad call with 16 lanes, and returns the first row it did not step, or n. It stops
;; without a write at a row whose sum of squares is 0 or NaN or whose step lr / (sqrt(acc) + eps) is not a positive
;; finite number. inv is 1 / dim, and decay is 1 if wd is not 0.
(def- v5t-ada-rows ((k i64) (n i64) (base i64) (dim i64) (w (ptr f32 mut)) (acc (ptr f32 mut)) (grad (ptr f32))
                    (idx (ptr i64)) (inv f32) (lr f32) (eps f32) (wd f32) (decay i64)) -> i64 (attrs avx512)
  (let ((vd f32x16 (v512-set1-f32 wd)) (body i64 (bit-and dim -64)) (tail i64 (bit-and dim 15)))
    (while (< k n)
      (let* ((r i64 (+ base (ptr-load-i64 idx k))) (d i64 (* r dim)) (j i64 (* k dim)) (i i64 0)
             (s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32)) (s2 f32x16 (v512-setzero-f32))
             (s3 f32x16 (v512-setzero-f32)))
        (while (< i body)
          (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x16 (v512-loadu-f32 grad p))
                 (g1 f32x16 (v512-loadu-f32 grad (+ p 16))) (g2 f32x16 (v512-loadu-f32 grad (+ p 32)))
                 (g3 f32x16 (v512-loadu-f32 grad (+ p 48))))
            (if (= decay 1)
              (progn
                (set! g0 (v512-fmadd-f32 (v512-loadu-f32 w q) vd g0))
                (set! g1 (v512-fmadd-f32 (v512-loadu-f32 w (+ q 16)) vd g1))
                (set! g2 (v512-fmadd-f32 (v512-loadu-f32 w (+ q 32)) vd g2))
                (set! g3 (v512-fmadd-f32 (v512-loadu-f32 w (+ q 48)) vd g3))))
            (set! s0 (v512-fmadd-f32 g0 g0 s0))
            (set! s1 (v512-fmadd-f32 g1 g1 s1))
            (set! s2 (v512-fmadd-f32 g2 g2 s2))
            (set! s3 (v512-fmadd-f32 g3 g3 s3)))
          (set! i (+ i 64)))
        (while (< i dim)
          (let* ((m i64 (if (<= 16 (- dim i)) 65535 (- (shl 1 tail) 1)))
                 (g0 f32x16 (v512-maskz-loadu-f32 m grad (+ j i))))
            (if (= decay 1) (set! g0 (v512-fmadd-f32 (v512-maskz-loadu-f32 m w (+ d i)) vd g0)))
            (set! s0 (v512-fmadd-f32 g0 g0 s0)))
          (set! i (+ i 16)))
        (let ((sq f32 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 s0 s1) (v512-add-f32 s2 s3)))))
          ;; The fallback distinguishes all-zero gradients from tiny nonzero gradients whose squares underflow.
          ;; Leave that decision to it before touching acc or computing the step.
          (if (= (f32-gt sq 0.0) 0) (return k))
          (let* ((a f32 (f32+ (ptr-load-f32 acc r) (f32* sq inv))) (step f32 (f32/ lr (f32+ (f32-sqrt a) eps))))
            (if (= (bit-and (f32-gt step 0.0) (f32-le step 3.4028234663852886e38)) 0) (return k))
            (ptr-put-f32! acc r a)
            (let ((vm f32x16 (v512-set1-f32 (f32-neg step))))
              (set! i 0)
              (while (< i body)
                (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x16 (v512-loadu-f32 grad p))
                       (g1 f32x16 (v512-loadu-f32 grad (+ p 16))) (g2 f32x16 (v512-loadu-f32 grad (+ p 32)))
                       (g3 f32x16 (v512-loadu-f32 grad (+ p 48))) (w0 f32x16 (v512-loadu-f32 w q))
                       (w1 f32x16 (v512-loadu-f32 w (+ q 16))) (w2 f32x16 (v512-loadu-f32 w (+ q 32)))
                       (w3 f32x16 (v512-loadu-f32 w (+ q 48))))
                  (if (= decay 1)
                    (progn
                      (set! g0 (v512-fmadd-f32 w0 vd g0))
                      (set! g1 (v512-fmadd-f32 w1 vd g1))
                      (set! g2 (v512-fmadd-f32 w2 vd g2))
                      (set! g3 (v512-fmadd-f32 w3 vd g3))))
                  (v512-storeu-f32! w q (v512-fmadd-f32 g0 vm w0))
                  (v512-storeu-f32! w (+ q 16) (v512-fmadd-f32 g1 vm w1))
                  (v512-storeu-f32! w (+ q 32) (v512-fmadd-f32 g2 vm w2))
                  (v512-storeu-f32! w (+ q 48) (v512-fmadd-f32 g3 vm w3)))
                (set! i (+ i 64)))
              (while (< i dim)
                (let* ((m i64 (if (<= 16 (- dim i)) 65535 (- (shl 1 tail) 1)))
                       (g0 f32x16 (v512-maskz-loadu-f32 m grad (+ j i)))
                       (w0 f32x16 (v512-maskz-loadu-f32 m w (+ d i))))
                  (if (= decay 1) (set! g0 (v512-fmadd-f32 w0 vd g0)))
                  (v512-mask-storeu-f32! m w (+ d i) (v512-fmadd-f32 g0 vm w0)))
                (set! i (+ i 16)))))))
      (set! k (+ k 1)))
    (return n)))

;; Sum of g'^2 over a row of n elements with SSE2, where g' = g + wd * w if decay is 1 and g otherwise.
(def- v5t-norm-sse ((g (ptr f32)) (go i64) (w (ptr f32)) (wo i64) (n i64) (decay i64) (wd f32)) -> f32
  (let ((i i64 0) (vd v128 (v128-splat-f32 wd)) (s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0))
        (s2 v128 (v128-splat-f32 0.0)) (s3 v128 (v128-splat-f32 0.0)) (t0 f32 0.0))
    (while (<= i (- n 16))
      (let* ((j i64 (+ go i)) (d i64 (+ wo i)) (g0 v128 (ptr-load-v128 g j)) (g1 v128 (ptr-load-v128 g (+ j 4)))
             (g2 v128 (ptr-load-v128 g (+ j 8))) (g3 v128 (ptr-load-v128 g (+ j 12))))
        (if (= decay 1)
          (progn
            (set! g0 (v128-fma-f32 g0 (ptr-load-v128 w d) vd))
            (set! g1 (v128-fma-f32 g1 (ptr-load-v128 w (+ d 4)) vd))
            (set! g2 (v128-fma-f32 g2 (ptr-load-v128 w (+ d 8)) vd))
            (set! g3 (v128-fma-f32 g3 (ptr-load-v128 w (+ d 12)) vd))))
        (set! s0 (v128-fma-f32 s0 g0 g0))
        (set! s1 (v128-fma-f32 s1 g1 g1))
        (set! s2 (v128-fma-f32 s2 g2 g2))
        (set! s3 (v128-fma-f32 s3 g3 g3)))
      (set! i (+ i 16)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))))
        (if (= decay 1) (set! v (f32+ v (f32* (ptr-load-f32 w (+ wo i)) wd))))
        (set! t0 (f32+ t0 (f32* v v))))
      (set! i (+ i 1)))
    (return (f32+ (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add s0 s1) (v128-f32x4-add s2 s3))) t0))))

;; w += g' * m for a row of n elements with SSE2, which rounds each product.
(def- v5t-step-sse ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (wd f32) (m f32)) -> i64
  (let ((i i64 0) (vd v128 (v128-splat-f32 wd)) (vm v128 (v128-splat-f32 m)))
    (while (<= i (- n 4))
      (let ((v v128 (ptr-load-v128 g (+ go i))) (x v128 (ptr-load-v128 w (+ wo i))))
        (if (= decay 1) (set! v (v128-fma-f32 v x vd)))
        (ptr-put-v128! w (+ wo i) (v128-fma-f32 x v vm)))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (= decay 1) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32+ x (f32* v m))))
      (set! i (+ i 1)))
    (return 0)))

;; w -= lr * (g' / denom) one element at a time, for a row whose lr / denom overflows or underflows.
(def- v5t-step-divide ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (wd f32) (lr f32)
                       (denom f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (= decay 1) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32- x (f32* lr (f32/ v denom)))))
      (set! i (+ i 1)))
    (return 0)))

;; Returns 1 if a row of n elements has a value other than 0.
(def- v5t-nonzero ((g (ptr f32)) (go i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (= (f32-eq (ptr-load-f32 g (+ go i)) 0.0) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Returns 1 if x is finite and not negative.
(def- v5t-scalar-ok ((x f32)) -> i64
  (return (bit-and (f32-ge x 0.0) (f32-le x 3.4028234663852886e38))))

;; Steps row k of an Adagrad call, whatever its values; the arguments are those of v5t-ada-rows. A gradient of zeros
;; without decay leaves its row alone. NaN counts as a value, and so does one whose square underflows.
(def- v5t-ada-row-sse ((k i64) (base i64) (dim i64) (w (ptr f32 mut)) (acc (ptr f32 mut)) (grad (ptr f32))
                       (idx (ptr i64)) (inv f32) (lr f32) (eps f32) (wd f32) (decay i64)) -> i64
  (let* ((r i64 (+ base (ptr-load-i64 idx k))) (d i64 (* r dim)) (j i64 (* k dim)) (a f32 (ptr-load-f32 acc r))
         (sq f32 (call-leaf v5t-norm-sse grad j w d dim decay wd)))
    (if (= (f32-eq sq 0.0) 1)
      (if (and (= decay 0) (= (call-leaf v5t-nonzero grad j dim) 0)) (return 0))
      (set! a (f32+ a (f32* sq inv))))
    (ptr-put-f32! acc r a)
    (let* ((denom f32 (f32+ (f32-sqrt a) eps)) (step f32 (f32/ lr denom)))
      (if (or (= (f32-gt step 3.4028234663852886e38) 1) (and (= (f32-eq step 0.0) 1) (= (f32-gt lr 0.0) 1)))
        (return (call-leaf v5t-step-divide w d grad j dim decay wd lr denom)))
      (return (call-leaf v5t-step-sse w d grad j dim decay wd (f32-neg step))))))

;; One row-wise Adagrad step for each of n gradient rows. Row k of grad belongs to table row r = idx[k]:
;;   g' = grad[k] + wd * w[r];  acc[r] += (sum of g'^2) / dim;  w[r] -= g' * (lr / (sqrt(acc[r]) + eps))
;; acc has one element for each of the `total` rows. A row that idx names twice gets two steps, so callers first sum
;; such gradients with v512_scatter_add_f32. With wd = 0 a gradient of zeros leaves its row alone. lr, eps and wd must
;; be finite and not negative, and eps must be above 0. NaN or an infinity in a gradient reaches only its own row.
(def v512_tbe_adagrad_bwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (w (ptr f32 mut)) (acc (ptr f32 mut))
                               (grad (ptr f32)) (idx (ptr i64)) (lr f32) (eps f32) (wd f32)) -> i64
  (if (or (= (call-leaf v5t-table-ok total base rows dim) 0) (= (call-leaf v5t-dim-ok n) 0) (ptr-null? w)
        (ptr-null? acc) (ptr-null? grad) (ptr-null? idx) (= (call-leaf v5t-scalar-ok lr) 0)
        (= (call-leaf v5t-scalar-ok eps) 0) (= (f32-gt eps 0.0) 0) (= (call-leaf v5t-scalar-ok wd) 0))
    (return -1))
  (let ((wb i64 (* (* total dim) 4)) (ab i64 (* total 4)) (gb i64 (* (* n dim) 4)) (ib i64 (* n 8)))
    (if (or (= (call-leaf v512_tbe_check_overlap (ptr-addr w) wb (ptr-addr acc) ab) 1)
          (= (call-leaf v512_tbe_check_overlap (ptr-addr w) wb (ptr-addr grad) gb) 1)
          (= (call-leaf v512_tbe_check_overlap (ptr-addr w) wb (ptr-addr idx) ib) 1)
          (= (call-leaf v512_tbe_check_overlap (ptr-addr acc) ab (ptr-addr grad) gb) 1)
          (= (call-leaf v512_tbe_check_overlap (ptr-addr acc) ab (ptr-addr idx) ib) 1))
      (return -1)))
  (if (= (call-leaf v5t-indices-ok idx 0 n rows) 0) (return -1))
  (if (= (* n dim) 0) (return 0))
  (let ((k i64 0) (inv f32 (f32/ 1.0 (i64->f32 dim))) (decay i64 (f32-gt wd 0.0)))
    (while (< k n)
      (if (cpu-has-avx512)
        (if (> dim 2) (set! k (call-leaf v5t-ada-rows k n base dim w acc grad idx inv lr eps wd decay))))
      (if (< k n)
        (progn
          (call-leaf v5t-ada-row-sse k base dim w acc grad idx inv lr eps wd decay)
          (set! k (+ k 1)))))
    (return 0)))

;; ---- Scatter-add ----

;; Adds rows [0, n) of src to rows base + idx[k] of dst with 16 lanes.
(def- v5t-add-rows ((n i64) (base i64) (dim i64) (dst (ptr f32 mut)) (src (ptr f32)) (idx (ptr i64))) -> i64
  (attrs avx512)
  (let ((k i64 0) (body i64 (bit-and dim -64)) (tail i64 (bit-and dim 15)))
    (while (< k n)
      (let ((d i64 (* (+ base (ptr-load-i64 idx k)) dim)) (s i64 (* k dim)) (i i64 0))
        (while (< i body)
          (let ((p i64 (+ d i)) (q i64 (+ s i)))
            (v512-storeu-f32! dst p (v512-add-f32 (v512-loadu-f32 dst p) (v512-loadu-f32 src q)))
            (v512-storeu-f32! dst (+ p 16) (v512-add-f32 (v512-loadu-f32 dst (+ p 16)) (v512-loadu-f32 src (+ q 16))))
            (v512-storeu-f32! dst (+ p 32) (v512-add-f32 (v512-loadu-f32 dst (+ p 32)) (v512-loadu-f32 src (+ q 32))))
            (v512-storeu-f32! dst (+ p 48) (v512-add-f32 (v512-loadu-f32 dst (+ p 48)) (v512-loadu-f32 src (+ q 48)))))
          (set! i (+ i 64)))
        (while (< i dim)
          (let ((m i64 (if (<= 16 (- dim i)) 65535 (- (shl 1 tail) 1))))
            (v512-mask-storeu-f32! m dst (+ d i) (v512-add-f32 (v512-maskz-loadu-f32 m dst (+ d i))
                                                               (v512-maskz-loadu-f32 m src (+ s i)))))
          (set! i (+ i 16))))
      (set! k (+ k 1)))
    (return 0)))

;; Adds row k of src to table row idx[k] of dst, for k from 0 to n - 1. A row may appear any number of times.
(def v512_scatter_add_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (dst (ptr f32 mut)) (src (ptr f32))
                           (idx (ptr i64))) -> i64
  (if (or (= (call-leaf v5t-table-ok total base rows dim) 0) (= (call-leaf v5t-dim-ok n) 0) (ptr-null? dst)
        (ptr-null? src) (ptr-null? idx))
    (return -1))
  (let ((db i64 (* (* total dim) 4)))
    (if (or (= (call-leaf v512_tbe_check_overlap (ptr-addr dst) db (ptr-addr src) (* (* n dim) 4)) 1)
          (= (call-leaf v512_tbe_check_overlap (ptr-addr dst) db (ptr-addr idx) (* n 8)) 1))
      (return -1)))
  (if (= (call-leaf v5t-indices-ok idx 0 n rows) 0) (return -1))
  (if (= (* n dim) 0) (return 0))
  (if (cpu-has-avx512)
    (if (> dim 8) (return (call-leaf v5t-add-rows n base dim dst src idx))))
  (let ((k i64 0))
    (while (< k n)
      (call-leaf v5t-add-row dst (* (+ base (ptr-load-i64 idx k)) dim) src (* k dim) dim 1.0)
      (set! k (+ k 1)))
    (return 0)))
