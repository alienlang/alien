;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_tbe.als -- AVX2 + FMA3 embedding-table kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding 8-lane twin of simd_v512_tbe.als: embedding-bag pooling of f32 and BF16 tables, row-wise Adagrad and
;;; row scatter-add in freestanding Typed Alien-S. No heap, no libc, no static-i64 and no atomics in this file.
;;; Dispatch reads the 8-byte compiler-owned CPU feature word set once by v256_tbe_init through (cpu-features-init!
;;; off); that word is a writable .bss word owned by the compiler, not a static in this file, and (cpu-features-init!
;;; off) requires --out-obj. Every kernel takes its 8-lane f32x8 path when (cpu-has-avx2-fma) holds: pooling always,
;;; Adagrad for dim >= 8 and scatter-add for dim >= 4 take the wide path when available. Without AVX2 + FMA3,
;;; or with ALIEN_NO_AVX2=1, every kernel runs an exact scalar path. The host must call v256_tbe_init once with the
;;; ALIEN_NO_AVX2 switch before any kernel. Until then (cpu-has-avx2-fma) is 0 and kernels run scalar only. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_tbe.als --target x86-64-linux -O2
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_tbe.o
;;;
;;; Tables: a buffer holds `total` rows of dim elements, and one table is its rows [base, base + rows). Indices are i64
;;; and relative to base, so many tables can share one buffer. No operand has padding between rows.
;;;
;;; Calling convention:
;;;   - A kernel checks every argument first, also when a dimension is 0. It returns -1 before any write if a dimension
;;;     or count is negative or above 2^30, the table does not fit in its buffer, a required pointer is NULL, an offset
;;;     or index is out of range, a flag is not 0 or 1, or an output overlaps any other operand, or a declared byte span
;;;     runs past 2^64 and wraps to a lower address (a span ending exactly at 2^64 does not wrap). 0 means success.
;;;   - Pointers need no alignment. No access leaves an operand: v256 has no masked loads, so 32-column blocks run
;;;     first, then one 8-column vector block per remaining chunk of 8, then one 4-column v128 vector step when 4 or
;;;     more columns remain, leaving only 0..3 columns for scalar tails.
;;;   - Index and offset buffers must not change during a call.
;;;   - To use many threads, give each one a range of bags, or index lists that share no row. Updates scale best if each
;;;     thread owns a contiguous range of rows.
;;;
;;; Rounding: pooling and scatter-add round each product and each sum to f32 in index order, as TBE_FWD of cpu/tbe.aln
;;; does, so both paths and any split into threads give the same bits, except for the payload of a NaN. Adagrad fuses
;;; its multiply-adds with AVX2 (v256-fmadd) only; the scalar path rounds each product and then each sum. The v128
;;; 4-column step and the dim % 4 scalar tail of the wide Adagrad path do not fuse either; they round each product
;;; and then each sum like the scalar path.
;;;
;;; Numeric and FE contract: assumes FTZ and DAZ off and rounding to nearest. On the listed finite, overflow-free test
;;; inputs the kernels set no FE_INVALID, FE_DIVBYZERO or FE_OVERFLOW flag, and this was verified under live
;;; feenableexcept traps. A signaling NaN in a table value, gradient or weight propagates as a qNaN and sets
;;; FE_INVALID everywhere, as IEEE requires; the scalar parameters lr, eps and wd are instead tested on their integer
;;; bit patterns ((bits & 0x7fffffff) > 0x7f800000 means NaN or infinity, so an sNaN parameter is rejected with -1
;;; before any floating point operation and never traps). Adagrad sums squared gradients in f32 before dividing by
;;; dim, so 32 grads of 1e19 overflow the intermediate sum to +Inf even though the mean square 1e38 fits in f32; this
;;; matches the f32 rounding contract and the scalar fallback. Finite inputs whose true Adagrad accumulator overflows
;;; f32 legitimately produce Inf there. FE_OVERFLOW may be raised when lr / (sqrt(acc) + eps) overflows even if the
;;; final update is finite (the scalar fallback then uses a divide-first path that still gives the finite result).
;;; The f32 norm has a scalar fallback for the all-zero versus underflowed-squares case, so no exact f64 repair is
;;; needed for the f32 rounding contract.
;;;
;;; Vector constants for table weights inside AVX2 pooling loops are integer broadcasts (v256-set1-i32 plus
;;; v256-cast-i256->f32), so no legacy SSE movss or movq transition stalls occur there. The Adagrad row loop
;;; broadcasts its runtime f32 scalars (wd and the negated step) the same way, from their integer bit patterns.
;;; The v128 4-column steps use v128-splat-f32. Adagrad tails run in separate leaves with no YMM live across
;;; their calls, so vzeroupper precedes every legacy SSE region.

;; ---- Startup and range test ----

;; Startup probe. The host calls this once with getenv("ALIEN_NO_AVX2") != NULL, then the kernels dispatch on
;; (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_tbe_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range that
;; runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v256_tbe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 if [a, a + len) wraps past 2^64, else 0. Empty spans never wrap.
(def- v25t-span-wraps ((a u64) (len u64)) -> i64
  (if (= len 0) (return 0))
  (return (if (u< (+ a (- len 1)) a) 1 0)))

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. The caller must have already rejected every
;; wrapping span with v25t-span-wraps: unlike v256_tbe_check_overlap this never treats a wrapping span as
;; overlapping, so each span check stays load-bearing and dropping any one of them fails the wrapping-span tests.
(def- v25t-overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX2 + FMA3 paths, else 0.
(def v256_tbe_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- v25t-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns 1 if rows [base, base + rows) of dim elements lie in a buffer of total rows.
(def- v25t-table-ok ((total i64) (base i64) (rows i64) (dim i64)) -> i64
  (if (or (= (call-leaf v25t-dim-ok total) 0) (= (call-leaf v25t-dim-ok base) 0) (= (call-leaf v25t-dim-ok rows) 0)
        (= (call-leaf v25t-dim-ok dim) 0))
    (return 0))
  (return (if (<= (+ base rows) total) 1 0)))

;; Returns 1 if off[0..bags] never decreases and stays within [0, nidx].
(def- v25t-offsets-ok ((off (ptr i64)) (bags i64) (nidx i64)) -> i64
  (let ((prev i64 0) (b i64 0))
    (while (<= b bags)
      (let ((v i64 (ptr-load-i64 off b)))
        (if (< v prev) (return 0))
        (set! prev v))
      (set! b (+ b 1)))
    (return (if (<= prev nidx) 1 0))))

;; Returns 1 if idx[lo..hi) all name one of `rows` rows.
(def- v25t-indices-ok ((idx (ptr i64)) (lo i64) (hi i64) (rows i64)) -> i64
  (let ((k i64 lo))
    (while (< k hi)
      (if (u>= (ptr-load-i64 idx k) rows) (return 0))
      (set! k (+ k 1)))
    (return 1)))

;; ---- Scalar rows ----

;; dst[d + i] += src[s + i] * w for n elements, scalar. Rounds each product and each sum to f32.
(def- v25t-add-row ((dst (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64) (n i64) (w f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i)) (f32* (ptr-load-f32 src (+ s i)) w)))
      (set! i (+ i 1)))
    (return 0)))

;; v25t-add-row for a BF16 source. A BF16 value is the top half of its f32.
(def- v25t-add-row-bf16 ((dst (ptr f32 mut)) (d i64) (src (ptr u16)) (s i64) (n i64) (w f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i))
                                      (f32* (bits->f32 (shl (ptr-load-u16 src (+ s i)) 16)) w)))
      (set! i (+ i 1)))
    (return 0)))

;; Fills n elements from dst[d] with zeros.
(def- v25t-zero ((dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; Multiplies n elements from dst[d] by f.
(def- v25t-scale ((dst (ptr f32 mut)) (d i64) (n i64) (f f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst (+ d i) (f32* (ptr-load-f32 dst (+ d i)) f))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Pooling with scalar ----

;; Pools n columns of the bag idx[s..e): out[o + i] = f * sum of tab[org + idx[k] * dim + i] * psw[k]. A NULL psw
;; counts as ones.
(def- v25t-pool-scalar ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64)
                       (e i64) (psw (ptr f32)) (n i64) (f f32)) -> i64
  (let ((k i64 s) (w f32 1.0))
    (call-leaf v25t-zero out o n)
    (while (< k e)
      (if (!= (ptr-addr psw) 0) (set! w (ptr-load-f32 psw k)))
      (call-leaf v25t-add-row out o tab (+ org (* (ptr-load-i64 idx k) dim)) n w)
      (set! k (+ k 1)))
    (call-leaf v25t-scale out o n f)
    (return 0)))

;; v25t-pool-scalar for a BF16 table.
(def- v25t-pool-scalar-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (org i64) (dim i64) (idx (ptr i64)) (s i64)
                             (e i64) (psw (ptr f32)) (n i64) (f f32)) -> i64
  (let ((k i64 s) (w f32 1.0))
    (call-leaf v25t-zero out o n)
    (while (< k e)
      (if (!= (ptr-addr psw) 0) (set! w (ptr-load-f32 psw k)))
      (call-leaf v25t-add-row-bf16 out o tab (+ org (* (ptr-load-i64 idx k) dim)) n w)
      (set! k (+ k 1)))
    (call-leaf v25t-scale out o n f)
    (return 0)))

;; ---- Pooling with AVX2 ----

;; Views f32 weights as words. The 256-bit loops broadcast them as integers, which needs no SSE load.
(def- v25t-as-words ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; 32 columns with 8 lanes. The product rounds before the sum, so this is not a fused multiply-add.
(def- v25t-pool32 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                  (psw (ptr u32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 f32x8 (v256-setzero-f32)) (a1 f32x8 (v256-setzero-f32)) (a2 f32x8 (v256-setzero-f32))
        (a3 f32x8 (v256-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (set! a0 (v256-add-f32 a0 (v256-loadu-f32 tab r)))
          (set! a1 (v256-add-f32 a1 (v256-loadu-f32 tab (+ r 8))))
          (set! a2 (v256-add-f32 a2 (v256-loadu-f32 tab (+ r 16))))
          (set! a3 (v256-add-f32 a3 (v256-loadu-f32 tab (+ r 24)))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim)))
              (w f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v256-add-f32 a0 (v256-mul-f32 (v256-loadu-f32 tab r) w)))
          (set! a1 (v256-add-f32 a1 (v256-mul-f32 (v256-loadu-f32 tab (+ r 8)) w)))
          (set! a2 (v256-add-f32 a2 (v256-mul-f32 (v256-loadu-f32 tab (+ r 16)) w)))
          (set! a3 (v256-add-f32 a3 (v256-mul-f32 (v256-loadu-f32 tab (+ r 24)) w))))
        (set! k (+ k 1))))
    (let ((vf f32x8 (v256-set1-f32 f)))
      (v256-storeu-f32 out o (v256-mul-f32 a0 vf))
      (v256-storeu-f32 out (+ o 8) (v256-mul-f32 a1 vf))
      (v256-storeu-f32 out (+ o 16) (v256-mul-f32 a2 vf))
      (v256-storeu-f32 out (+ o 24) (v256-mul-f32 a3 vf)))
    (return 0)))

;; v25t-pool32 for a BF16 table; tab holds bytes, and org and dim count columns.
(def- v25t-pool32-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u8)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                        (psw (ptr u32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 f32x8 (v256-setzero-f32)) (a1 f32x8 (v256-setzero-f32)) (a2 f32x8 (v256-setzero-f32))
        (a3 f32x8 (v256-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (* 2 (+ org (* (ptr-load-i64 idx k) dim)))))
          (set! a0 (v256-add-f32 a0 (v256-bf16x8->f32x8 (ptr-load-v128 tab r))))
          (set! a1 (v256-add-f32 a1 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 16)))))
          (set! a2 (v256-add-f32 a2 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 32)))))
          (set! a3 (v256-add-f32 a3 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 48))))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (* 2 (+ org (* (ptr-load-i64 idx k) dim))))
              (w f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v256-add-f32 a0 (v256-mul-f32 (v256-bf16x8->f32x8 (ptr-load-v128 tab r)) w)))
          (set! a1 (v256-add-f32 a1 (v256-mul-f32 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 16))) w)))
          (set! a2 (v256-add-f32 a2 (v256-mul-f32 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 32))) w)))
          (set! a3 (v256-add-f32 a3 (v256-mul-f32 (v256-bf16x8->f32x8 (ptr-load-v128 tab (+ r 48))) w))))
        (set! k (+ k 1))))
    (let ((vf f32x8 (v256-set1-f32 f)))
      (v256-storeu-f32 out o (v256-mul-f32 a0 vf))
      (v256-storeu-f32 out (+ o 8) (v256-mul-f32 a1 vf))
      (v256-storeu-f32 out (+ o 16) (v256-mul-f32 a2 vf))
      (v256-storeu-f32 out (+ o 24) (v256-mul-f32 a3 vf)))
    (return 0)))

;; 8 columns with 8 lanes. The product rounds before the sum, so this is not a fused multiply-add.
(def- v25t-pool8 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                 (psw (ptr u32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 f32x8 (v256-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
          (set! a0 (v256-add-f32 a0 (v256-loadu-f32 tab r))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim)))
              (w f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v256-add-f32 a0 (v256-mul-f32 (v256-loadu-f32 tab r) w))))
        (set! k (+ k 1))))
    (let ((vf f32x8 (v256-set1-f32 f)))
      (v256-storeu-f32 out o (v256-mul-f32 a0 vf)))
    (return 0)))

;; v25t-pool8 for a BF16 table; tab holds bytes, and org and dim count columns.
(def- v25t-pool8-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u8)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                       (psw (ptr u32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 f32x8 (v256-setzero-f32)))
    (if (ptr-null? psw)
      (while (< k e)
        (let ((r i64 (* 2 (+ org (* (ptr-load-i64 idx k) dim)))))
          (set! a0 (v256-add-f32 a0 (v256-bf16x8->f32x8 (ptr-load-v128 tab r)))))
        (set! k (+ k 1)))
      (while (< k e)
        (let ((r i64 (* 2 (+ org (* (ptr-load-i64 idx k) dim))))
              (w f32x8 (v256-cast-i256->f32 (v256-set1-i32 (ptr-load-u32 psw k)))))
          (set! a0 (v256-add-f32 a0 (v256-mul-f32 (v256-bf16x8->f32x8 (ptr-load-v128 tab r)) w))))
        (set! k (+ k 1))))
    (let ((vf f32x8 (v256-set1-f32 f)))
      (v256-storeu-f32 out o (v256-mul-f32 a0 vf)))
    (return 0)))

;; 4 columns with 4 lanes. The product rounds before the sum, so this is not a fused multiply-add. psw stays a float
;; pointer: v128 has no integer-to-float bitcast, so weights broadcast with v128-splat-f32.
(def- v25t-pool4 ((out (ptr f32 mut)) (o i64) (tab (ptr f32)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                 (psw (ptr f32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 v128 (v128-splat-f32 0.0)) (w v128 (v128-splat-f32 1.0)) (hw i64 (ptr-addr psw)))
    (while (< k e)
      (let ((r i64 (+ org (* (ptr-load-i64 idx k) dim))))
        (if (!= hw 0) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
        (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul (ptr-load-v128 tab r) w))))
      (set! k (+ k 1)))
    (let ((vf v128 (v128-splat-f32 f)))
      (ptr-put-v128! out o (v128-f32x4-mul a0 vf)))
    (return 0)))

;; v25t-pool4 for a BF16 table; tab holds u16 elements read one at a time so no load crosses the 4 columns.
(def- v25t-pool4-bf16 ((out (ptr f32 mut)) (o i64) (tab (ptr u16)) (org i64) (dim i64) (idx (ptr i64)) (s i64) (e i64)
                       (psw (ptr f32)) (f f32)) -> i64 (attrs avx2-fma)
  (let ((k i64 s) (a0 v128 (v128-splat-f32 0.0)) (w v128 (v128-splat-f32 1.0)) (hw i64 (ptr-addr psw)))
    (while (< k e)
      (let* ((r i64 (+ org (* (ptr-load-i64 idx k) dim)))
             (lo i64 (+ (shl (ptr-load-u16 tab (+ r 1)) 16) (ptr-load-u16 tab r)))
             (hi i64 (+ (shl (ptr-load-u16 tab (+ r 3)) 16) (ptr-load-u16 tab (+ r 2))))
             (v v128 (v128-insert-i32 (v128-insert-i32 (v128-splat-i32 0) 0 lo) 1 hi)))
        (if (!= hw 0) (set! w (v128-splat-f32 (ptr-load-f32 psw k))))
        (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul (v128-bf16x4->f32x4 v) w))))
      (set! k (+ k 1)))
    (let ((vf v128 (v128-splat-f32 f)))
      (ptr-put-v128! out o (v128-f32x4-mul a0 vf)))
    (return 0)))

;; Views a halfword table as bytes, the element type that 16-byte loads accept.
(def- v25t-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; ---- Pooling entry points ----

;; Factor that turns the sum of n rows into the result of a bag: f32 1 / n for a mean, else 1.
(def- v25t-factor ((mean i64) (n i64)) -> f32
  (if (or (= mean 0) (< n 2)) (return 1.0))
  (return (f32/ 1.0 (i64->f32 n))))

;; Checks every argument that both table types share. ebytes is the size of a table element, and the pointers come as
;; addresses.
(def- v25t-fwd-ok ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64) (ebytes i64) (out i64)
                  (tab i64) (idx i64) (off i64) (psw i64)) -> i64
  (if (or (= (call-leaf v25t-table-ok total base rows dim) 0) (= (call-leaf v25t-dim-ok bags) 0)
        (= (call-leaf v25t-dim-ok nidx) 0) (< mean 0) (> mean 1) (= out 0) (= tab 0) (= idx 0) (= off 0))
    (return 0))
  (let ((ob i64 (* (* bags dim) 4)))
    (if (or (= (call-leaf v25t-span-wraps out ob) 1)
          (= (call-leaf v25t-span-wraps tab (* (* total dim) ebytes)) 1)
          (= (call-leaf v25t-span-wraps idx (* nidx 8)) 1)
          (= (call-leaf v25t-span-wraps off (* (+ bags 1) 8)) 1)
          (and (!= psw 0) (= (call-leaf v25t-span-wraps psw (* nidx 4)) 1)))
      (return 0))
    (if (or (= (call-leaf v25t-overlap out ob tab (* (* total dim) ebytes)) 1)
          (= (call-leaf v25t-overlap out ob idx (* nidx 8)) 1)
          (= (call-leaf v25t-overlap out ob off (* (+ bags 1) 8)) 1)
          (and (!= psw 0) (= (call-leaf v25t-overlap out ob psw (* nidx 4)) 1)))
      (return 0)))
  (return 1))

;; Embedding-bag pooling of an f32 table into `bags` contiguous rows of dim elements. Bag b pools the rows named by
;; idx[off[b]..off[b + 1]), each times its element of psw, or times 1 if psw is NULL. mean = 1 divides by the number of
;; indices and not by the sum of the weights. An empty bag gives zeros. off has bags + 1 ascending elements, and idx and
;; psw have nidx elements, of which only those inside bags are used.
(def v256_tbe_fwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64) (out (ptr f32 mut))
                       (tab (ptr f32)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32))) -> i64
  (if (= (call-leaf v25t-fwd-ok total base rows dim bags nidx mean 4 (ptr-addr out) (ptr-addr tab) (ptr-addr idx)
                    (ptr-addr off) (ptr-addr psw))
         0)
    (return -1))
  (if (= (call-leaf v25t-offsets-ok off bags nidx) 0) (return -1))
  (if (= (call-leaf v25t-indices-ok idx (ptr-load-i64 off 0) (ptr-load-i64 off bags) rows) 0) (return -1))
  (if (= (* bags dim) 0) (return 0))
  (let-mv ((pw (ptr u32)) (u0 i64)) (call-leaf v25t-as-words psw)
    (let ((b i64 0) (org i64 (* base dim)))
      (while (< b bags)
        (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1)))
               (f f32 (call-leaf v25t-factor mean (- e s))) (o i64 (* b dim)) (c i64 0))
          (if (cpu-has-avx2-fma)
            (progn
              (while (<= c (- dim 32))
                (call-leaf v25t-pool32 out (+ o c) tab (+ org c) dim idx s e pw f)
                (set! c (+ c 32)))
              (while (<= c (- dim 8))
                (call-leaf v25t-pool8 out (+ o c) tab (+ org c) dim idx s e pw f)
                (set! c (+ c 8)))
              (if (<= (+ c 4) dim)
                (progn
                  (call-leaf v25t-pool4 out (+ o c) tab (+ org c) dim idx s e psw f)
                  (set! c (+ c 4))))
              (if (< c dim)
                (call-leaf v25t-pool-scalar out (+ o c) tab (+ org c) dim idx s e psw (- dim c) f)))
            (call-leaf v25t-pool-scalar out o tab org dim idx s e psw dim f)))
        (set! b (+ b 1)))
      (return 0))))

;; v256_tbe_fwd_f32 for a BF16 table. Every BF16 value converts exactly, and the sums and results are f32.
(def v256_tbe_fwd_bf16 ((total i64) (base i64) (rows i64) (dim i64) (bags i64) (nidx i64) (mean i64)
                        (out (ptr f32 mut)) (tab (ptr u16)) (idx (ptr i64)) (off (ptr i64)) (psw (ptr f32))) -> i64
  (if (= (call-leaf v25t-fwd-ok total base rows dim bags nidx mean 2 (ptr-addr out) (ptr-addr tab) (ptr-addr idx)
                    (ptr-addr off) (ptr-addr psw))
         0)
    (return -1))
  (if (= (call-leaf v25t-offsets-ok off bags nidx) 0) (return -1))
  (if (= (call-leaf v25t-indices-ok idx (ptr-load-i64 off 0) (ptr-load-i64 off bags) rows) 0) (return -1))
  (if (= (* bags dim) 0) (return 0))
  (let-mv ((bytes (ptr u8)) (u0 i64)) (call-leaf v25t-as-bytes tab)
    (let-mv ((pw (ptr u32)) (u1 i64)) (call-leaf v25t-as-words psw)
      (let ((b i64 0) (org i64 (* base dim)))
        (while (< b bags)
          (let* ((s i64 (ptr-load-i64 off b)) (e i64 (ptr-load-i64 off (+ b 1)))
                 (f f32 (call-leaf v25t-factor mean (- e s))) (o i64 (* b dim)) (c i64 0))
            (if (cpu-has-avx2-fma)
              (progn
                (while (<= c (- dim 32))
                  (call-leaf v25t-pool32-bf16 out (+ o c) bytes (+ org c) dim idx s e pw f)
                  (set! c (+ c 32)))
                (while (<= c (- dim 8))
                  (call-leaf v25t-pool8-bf16 out (+ o c) bytes (+ org c) dim idx s e pw f)
                  (set! c (+ c 8)))
                (if (<= (+ c 4) dim)
                  (progn
                    (call-leaf v25t-pool4-bf16 out (+ o c) tab (+ org c) dim idx s e psw f)
                    (set! c (+ c 4))))
                (if (< c dim)
                  (call-leaf v25t-pool-scalar-bf16 out (+ o c) tab (+ org c) dim idx s e psw (- dim c) f)))
              (call-leaf v25t-pool-scalar-bf16 out o tab org dim idx s e psw dim f)))
          (set! b (+ b 1)))
        (return 0)))))

;; ---- Row-wise Adagrad ----

;; Norm tail for one Adagrad row: sum of squares of cols [i, dim) with v128 and scalar ops only, no YMM.
;; The caller folds its vector accumulators to a scalar part first, so no 256-bit value is live across the
;; call and the compiler places vzeroupper before it (as for the pooling v128 steps and scatter-add).
(def- v25t-ada-norm-tail ((grad (ptr f32)) (w (ptr f32)) (j i64) (d i64) (i i64) (dim i64) (wd f32) (decay i64))
  -> f32 (attrs avx2-fma)
  (local-buf pad 16)
  (put! pad 0 0)
  (let ((tx f32 0.0))
    (if (<= (+ i 4) dim)
      (progn
        (let ((g4 v128 (ptr-load-v128 grad (+ j i))))
          (if (= decay 1)
            (set! g4 (v128-f32x4-add g4 (v128-f32x4-mul (ptr-load-v128 w (+ d i)) (v128-splat-f32 wd)))))
          (set! tx (v128-reduce-add-f32 (v128-f32x4-mul g4 g4))))
        (set! i (+ i 4))))
    (while (< i dim)
      (let ((g0 f32 (ptr-load-f32 grad (+ j i))))
        (if (= decay 1) (set! g0 (f32+ g0 (f32* (ptr-load-f32 w (+ d i)) wd))))
        (set! tx (f32+ tx (f32* g0 g0))))
      (set! i (+ i 1)))
    (return (f32+ tx (i64->f32 (at pad 0))))))

;; Update tail for one Adagrad row: steps cols [i, dim) with v128 and scalar ops only, no YMM.
(def- v25t-ada-update-tail ((w (ptr f32 mut)) (grad (ptr f32)) (j i64) (d i64) (i i64) (dim i64) (wd f32) (m f32)
                            (decay i64)) -> i64 (attrs avx2-fma)
  (local-buf pad 16)
  (put! pad 0 0)
  (if (<= (+ i 4) dim)
    (progn
      (let ((g4 v128 (ptr-load-v128 grad (+ j i))) (w4 v128 (ptr-load-v128 w (+ d i))))
        (if (= decay 1)
          (set! g4 (v128-f32x4-add g4 (v128-f32x4-mul w4 (v128-splat-f32 wd)))))
        (ptr-put-v128! w (+ d i) (v128-f32x4-add w4 (v128-f32x4-mul g4 (v128-splat-f32 m)))))
      (set! i (+ i 4))))
  (while (< i dim)
    (let* ((g0 f32 (ptr-load-f32 grad (+ j i))) (w0 f32 (ptr-load-f32 w (+ d i))))
      (if (= decay 1) (set! g0 (f32+ g0 (f32* w0 wd))))
      (ptr-put-f32! w (+ d i) (f32+ w0 (f32* g0 m))))
    (set! i (+ i 1)))
  (return (+ 0 (at pad 0))))

;; Steps rows k, k + 1, ... of an Adagrad call with 8 lanes, and returns the first row it did not step, or n. It stops
;; without a write at a row whose sum of squares is 0 or NaN or whose step lr / (sqrt(acc) + eps) is not a positive
;; finite number. inv is 1 / dim, and decay is 1 if wd is not 0.
(def- v25t-ada-rows ((k i64) (n i64) (base i64) (dim i64) (w (ptr f32 mut)) (acc (ptr f32 mut)) (grad (ptr f32))
                    (idx (ptr i64)) (inv f32) (lr f32) (eps f32) (wd f32) (decay i64)) -> i64 (attrs avx2-fma)
  ;; vd and vm live only inside their vector blocks so the compiler places vzeroupper before the v128 and
  ;; scalar tails; s0..s4 are folded to a scalar part before the first tail for the same reason. This keeps
  ;; legacy SSE out of dirty-YMM regions (see scatter-add, which already has none).
  (let ((body i64 (bit-and dim -32)))
    (while (< k n)
      (let* ((r i64 (+ base (ptr-load-i64 idx k))) (d i64 (* r dim)) (j i64 (* k dim)) (i i64 0)
             (s0 f32x8 (v256-setzero-f32)) (s1 f32x8 (v256-setzero-f32)) (s2 f32x8 (v256-setzero-f32))
             (s3 f32x8 (v256-setzero-f32)) (s4 f32x8 (v256-setzero-f32)))
        (let ((vd f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits wd)))))
          (while (< i body)
            (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x8 (v256-loadu-f32 grad p))
                   (g1 f32x8 (v256-loadu-f32 grad (+ p 8))) (g2 f32x8 (v256-loadu-f32 grad (+ p 16)))
                   (g3 f32x8 (v256-loadu-f32 grad (+ p 24))))
              (if (= decay 1)
                (progn
                  (set! g0 (v256-fmadd-f32 (v256-loadu-f32 w q) vd g0))
                  (set! g1 (v256-fmadd-f32 (v256-loadu-f32 w (+ q 8)) vd g1))
                  (set! g2 (v256-fmadd-f32 (v256-loadu-f32 w (+ q 16)) vd g2))
                  (set! g3 (v256-fmadd-f32 (v256-loadu-f32 w (+ q 24)) vd g3))))
              (set! s0 (v256-fmadd-f32 g0 g0 s0))
              (set! s1 (v256-fmadd-f32 g1 g1 s1))
              (set! s2 (v256-fmadd-f32 g2 g2 s2))
              (set! s3 (v256-fmadd-f32 g3 g3 s3)))
            (set! i (+ i 32)))
          (while (<= i (- dim 8))
            (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x8 (v256-loadu-f32 grad p)))
              (if (= decay 1)
                (set! g0 (v256-fmadd-f32 (v256-loadu-f32 w q) vd g0)))
              (set! s4 (v256-fmadd-f32 g0 g0 s4)))
            (set! i (+ i 8))))
        (let ((sum f32x8 (v256-add-f32 (v256-add-f32 (v256-add-f32 s0 s1) (v256-add-f32 s2 s3)) s4)))
          (let ((part f32 (v256-hsum-f32 sum)))
          (let ((tx f32 (if (< i dim) (call-leaf v25t-ada-norm-tail grad w j d i dim wd decay) 0.0)))
          (let ((sq f32 (f32+ part tx)))
          ;; The scalar tail sum is added here so the norm matches its vector blocks only in f32 roundings; the
          ;; fallback distinguishes all-zero gradients from tiny nonzero gradients whose squares underflow.
          (if (= (f32-gt sq 0.0) 0) (return k))
          (let* ((a f32 (f32+ (ptr-load-f32 acc r) (f32* sq inv))) (step f32 (f32/ lr (f32+ (f32-sqrt a) eps))))
            (if (= (bit-and (f32-gt step 0.0) (f32-le step 3.4028234663852886e38)) 0) (return k))
            (ptr-put-f32! acc r a)
            (let ((m f32 (f32-neg step)))
              (set! i 0)
              (let ((vd2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits wd))))
                    (vm f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits (f32-neg step))))))
              (while (< i body)
                (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x8 (v256-loadu-f32 grad p))
                       (g1 f32x8 (v256-loadu-f32 grad (+ p 8))) (g2 f32x8 (v256-loadu-f32 grad (+ p 16)))
                       (g3 f32x8 (v256-loadu-f32 grad (+ p 24))) (w0 f32x8 (v256-loadu-f32 w q))
                       (w1 f32x8 (v256-loadu-f32 w (+ q 8))) (w2 f32x8 (v256-loadu-f32 w (+ q 16)))
                       (w3 f32x8 (v256-loadu-f32 w (+ q 24))))
                  (if (= decay 1)
                    (progn
                      (set! g0 (v256-fmadd-f32 w0 vd2 g0))
                      (set! g1 (v256-fmadd-f32 w1 vd2 g1))
                      (set! g2 (v256-fmadd-f32 w2 vd2 g2))
                      (set! g3 (v256-fmadd-f32 w3 vd2 g3))))
                  (v256-storeu-f32 w q (v256-fmadd-f32 g0 vm w0))
                  (v256-storeu-f32 w (+ q 8) (v256-fmadd-f32 g1 vm w1))
                  (v256-storeu-f32 w (+ q 16) (v256-fmadd-f32 g2 vm w2))
                  (v256-storeu-f32 w (+ q 24) (v256-fmadd-f32 g3 vm w3)))
                (set! i (+ i 32)))
              (while (<= i (- dim 8))
                (let* ((p i64 (+ j i)) (q i64 (+ d i)) (g0 f32x8 (v256-loadu-f32 grad p))
                       (w0 f32x8 (v256-loadu-f32 w q)))
                  (if (= decay 1)
                    (set! g0 (v256-fmadd-f32 w0 vd2 g0)))
                  (v256-storeu-f32 w q (v256-fmadd-f32 g0 vm w0)))
                (set! i (+ i 8))))
              (if (< i dim) (call-leaf v25t-ada-update-tail w grad j d i dim wd m decay)))))))))
      (set! k (+ k 1)))
    (return n)))

;; Sum of g'^2 over a row of n elements with scalar ops, where g' = g + wd * w if decay is 1 and g otherwise.
(def- v25t-norm-scalar ((g (ptr f32)) (go i64) (w (ptr f32)) (wo i64) (n i64) (decay i64) (wd f32)) -> f32
  (let ((i i64 0) (t0 f32 0.0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))))
        (if (= decay 1) (set! v (f32+ v (f32* (ptr-load-f32 w (+ wo i)) wd))))
        (set! t0 (f32+ t0 (f32* v v))))
      (set! i (+ i 1)))
    (return t0)))

;; w += g' * m for a row of n elements with scalar ops, which rounds each product.
(def- v25t-step-scalar ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (wd f32) (m f32))
  -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (= decay 1) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32+ x (f32* v m))))
      (set! i (+ i 1)))
    (return 0)))

;; w -= lr * (g' / denom) one element at a time, for a row whose lr / denom overflows or underflows.
(def- v25t-step-divide ((w (ptr f32 mut)) (wo i64) (g (ptr f32)) (go i64) (n i64) (decay i64) (wd f32) (lr f32)
                       (denom f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 g (+ go i))) (x f32 (ptr-load-f32 w (+ wo i))))
        (if (= decay 1) (set! v (f32+ v (f32* x wd))))
        (ptr-put-f32! w (+ wo i) (f32- x (f32* lr (f32/ v denom)))))
      (set! i (+ i 1)))
    (return 0)))

;; Returns 1 if a row of n elements has a value other than 0.
(def- v25t-nonzero ((g (ptr f32)) (go i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (= (f32-eq (ptr-load-f32 g (+ go i)) 0.0) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Returns 1 if x is finite and not negative (allow -0.0). Tested on integer bits, so an sNaN never traps.
(def- v25t-scalar-ok ((x f32)) -> i64
  (let ((b i64 (f32->bits x)))
    (return (if (and (< (bit-and b 2147483647) 2139095040) (<= b 2147483648)) 1 0))))

;; Returns 1 if x is finite and positive (above 0). Tested on integer bits, so an sNaN never traps.
(def- v25t-eps-ok ((x f32)) -> i64
  (let ((b i64 (f32->bits x)))
    (return (if (and (< (bit-and b 2147483647) 2139095040) (< b 2147483648) (!= b 0)) 1 0))))

;; Steps row k of an Adagrad call, whatever its values; the arguments are those of v25t-ada-rows. A gradient of zeros
;; without decay leaves its row alone. NaN counts as a value, and so does one whose square underflows.
(def- v25t-ada-row-scalar ((k i64) (base i64) (dim i64) (w (ptr f32 mut)) (acc (ptr f32 mut)) (grad (ptr f32))
                          (idx (ptr i64)) (inv f32) (lr f32) (eps f32) (wd f32) (decay i64)) -> i64
  (let* ((r i64 (+ base (ptr-load-i64 idx k))) (d i64 (* r dim)) (j i64 (* k dim)) (a f32 (ptr-load-f32 acc r))
         (sq f32 (call-leaf v25t-norm-scalar grad j w d dim decay wd)))
    (if (= (f32-eq sq 0.0) 1)
      (if (and (= decay 0) (= (call-leaf v25t-nonzero grad j dim) 0)) (return 0))
      (set! a (f32+ a (f32* sq inv))))
    (ptr-put-f32! acc r a)
    (let* ((denom f32 (f32+ (f32-sqrt a) eps)) (step f32 (f32/ lr denom)))
      (if (or (= (f32-gt step 3.4028234663852886e38) 1) (and (= (f32-eq step 0.0) 1) (= (f32-gt lr 0.0) 1)))
        (return (call-leaf v25t-step-divide w d grad j dim decay wd lr denom)))
      (return (call-leaf v25t-step-scalar w d grad j dim decay wd (f32-neg step))))))

;; One row-wise Adagrad step for each of n gradient rows. Row k of grad belongs to table row r = idx[k]:
;;   g' = grad[k] + wd * w[r];  acc[r] += (sum of g'^2) / dim;  w[r] -= g' * (lr / (sqrt(acc[r]) + eps))
;; acc has one element for each of the `total` rows. A row that idx names twice gets two steps, so callers first sum
;; such gradients with v256_scatter_add_f32. With wd = 0 a gradient of zeros leaves its row alone. lr, eps and wd must
;; be finite and not negative, and eps must be above 0. NaN or an infinity in a gradient reaches only its own row.
(def v256_tbe_adagrad_bwd_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (w (ptr f32 mut)) (acc (ptr f32 mut))
                               (grad (ptr f32)) (idx (ptr i64)) (lr f32) (eps f32) (wd f32)) -> i64
  (if (or (= (call-leaf v25t-table-ok total base rows dim) 0) (= (call-leaf v25t-dim-ok n) 0) (ptr-null? w)
        (ptr-null? acc) (ptr-null? grad) (ptr-null? idx) (= (call-leaf v25t-scalar-ok lr) 0)
        (= (call-leaf v25t-eps-ok eps) 0) (= (call-leaf v25t-scalar-ok wd) 0))
    (return -1))
  (let ((wb i64 (* (* total dim) 4)) (ab i64 (* total 4)) (gb i64 (* (* n dim) 4)) (ib i64 (* n 8)))
    (if (or (= (call-leaf v25t-span-wraps (ptr-addr w) wb) 1)
          (= (call-leaf v25t-span-wraps (ptr-addr acc) ab) 1)
          (= (call-leaf v25t-span-wraps (ptr-addr grad) gb) 1)
          (= (call-leaf v25t-span-wraps (ptr-addr idx) ib) 1))
      (return -1))
    (if (or (= (call-leaf v25t-overlap (ptr-addr w) wb (ptr-addr acc) ab) 1)
          (= (call-leaf v25t-overlap (ptr-addr w) wb (ptr-addr grad) gb) 1)
          (= (call-leaf v25t-overlap (ptr-addr w) wb (ptr-addr idx) ib) 1)
          (= (call-leaf v25t-overlap (ptr-addr acc) ab (ptr-addr grad) gb) 1)
          (= (call-leaf v25t-overlap (ptr-addr acc) ab (ptr-addr idx) ib) 1))
      (return -1)))
  (if (= (call-leaf v25t-indices-ok idx 0 n rows) 0) (return -1))
  (if (= (* n dim) 0) (return 0))
  (let ((k i64 0) (inv f32 (f32/ 1.0 (i64->f32 dim))) (decay i64 (f32-gt wd 0.0)))
    (while (< k n)
      (if (cpu-has-avx2-fma)
        (if (>= dim 8) (set! k (call-leaf v25t-ada-rows k n base dim w acc grad idx inv lr eps wd decay))))
      (if (< k n)
        (progn
          (call-leaf v25t-ada-row-scalar k base dim w acc grad idx inv lr eps wd decay)
          (set! k (+ k 1)))))
    (return 0)))

;; ---- Scatter-add ----

;; Adds rows [0, n) of src to rows base + idx[k] of dst with 8 lanes.
(def- v25t-add-rows ((n i64) (base i64) (dim i64) (dst (ptr f32 mut)) (src (ptr f32)) (idx (ptr i64))) -> i64
  (attrs avx2-fma)
  (let ((k i64 0) (body i64 (bit-and dim -32)))
    (while (< k n)
      (let ((d i64 (* (+ base (ptr-load-i64 idx k)) dim)) (s i64 (* k dim)) (i i64 0))
        (while (< i body)
          (let ((p i64 (+ d i)) (q i64 (+ s i)))
            (v256-storeu-f32 dst p (v256-add-f32 (v256-loadu-f32 dst p) (v256-loadu-f32 src q)))
            (v256-storeu-f32 dst (+ p 8) (v256-add-f32 (v256-loadu-f32 dst (+ p 8)) (v256-loadu-f32 src (+ q 8))))
            (v256-storeu-f32 dst (+ p 16) (v256-add-f32 (v256-loadu-f32 dst (+ p 16)) (v256-loadu-f32 src (+ q 16))))
            (v256-storeu-f32 dst (+ p 24) (v256-add-f32 (v256-loadu-f32 dst (+ p 24)) (v256-loadu-f32 src (+ q 24)))))
          (set! i (+ i 32)))
        (while (<= i (- dim 8))
          (let ((p i64 (+ d i)) (q i64 (+ s i)))
            (v256-storeu-f32 dst p (v256-add-f32 (v256-loadu-f32 dst p) (v256-loadu-f32 src q))))
          (set! i (+ i 8)))
        (if (<= (+ i 4) dim)
          (progn
            (ptr-put-v128! dst (+ d i)
                           (v128-f32x4-add (ptr-load-v128 dst (+ d i)) (ptr-load-v128 src (+ s i))))
            (set! i (+ i 4))))
        (while (< i dim)
          (ptr-put-f32! dst (+ d i) (f32+ (ptr-load-f32 dst (+ d i)) (ptr-load-f32 src (+ s i))))
          (set! i (+ i 1))))
      (set! k (+ k 1)))
    (return 0)))

;; Adds row k of src to table row idx[k] of dst, for k from 0 to n - 1. A row may appear any number of times.
(def v256_scatter_add_f32 ((total i64) (base i64) (rows i64) (dim i64) (n i64) (dst (ptr f32 mut)) (src (ptr f32))
                           (idx (ptr i64))) -> i64
  (if (or (= (call-leaf v25t-table-ok total base rows dim) 0) (= (call-leaf v25t-dim-ok n) 0) (ptr-null? dst)
        (ptr-null? src) (ptr-null? idx))
    (return -1))
  (let ((db i64 (* (* total dim) 4)))
    (if (or (= (call-leaf v25t-span-wraps (ptr-addr dst) db) 1)
          (= (call-leaf v25t-span-wraps (ptr-addr src) (* (* n dim) 4)) 1)
          (= (call-leaf v25t-span-wraps (ptr-addr idx) (* n 8)) 1))
      (return -1))
    (if (or (= (call-leaf v25t-overlap (ptr-addr dst) db (ptr-addr src) (* (* n dim) 4)) 1)
          (= (call-leaf v25t-overlap (ptr-addr dst) db (ptr-addr idx) (* n 8)) 1))
      (return -1)))
  (if (= (call-leaf v25t-indices-ok idx 0 n rows) 0) (return -1))
  (if (= (* n dim) 0) (return 0))
  (if (cpu-has-avx2-fma)
    (if (>= dim 4) (return (call-leaf v25t-add-rows n base dim dst src idx))))
  (let ((k i64 0))
    (while (< k n)
      (call-leaf v25t-add-row dst (* (+ base (ptr-load-i64 idx k)) dim) src (* k dim) dim 1.0)
      (set! k (+ k 1)))
    (return 0)))
