;;; Freestanding row-major f32 statistics. Build with --allow-fp-simd --verify-ir on x86-64 ELF.
;;; Lengths are implicit in the dimensions; callers supply live spans of that size. Nulls,
;;; invalid dimensions or parameters, wrapped addresses and forbidden overlap return -1
;;; without writes. Valid empty work returns 0. Only EMA and L2 permit exact in-place use.
;;; beta must be in [0, 1] (with -0.0 allowed) and eps must be positive (infinity allowed).
;;; Both checks compare f64 bits, so a NaN parameter, even a signaling one, is refused without
;;; raising a floating-point flag or taking a trap.
;;; Linux dispatch reads ALIEN_NO_AVX512 at the first probe, and only the exact value 1 forces
;;; scalar code; bare metal has no environment. Wide EMA splits beta into two nonnegative f32
;;; weights, forms 1-beta in f64, and skips a zero low weight to avoid an extra 0*Inf.
;;;
;;; Column tiles are masked one lane at a time, which is where this kernel differs from a
;;; whole-tile fallback. A tile can therefore hold wide lanes, exact constants (including the
;;; canonical +0 for an all -0.0 column) and repair lanes at once, and none of those writes is
;;; dead. The masks are disjoint, so an out-of-range or badly cancelling column is scanned by
;;; the classifier and then computed once with scalar code, never twice. Row range scans use a
;;; masked tail load, so they see every one of the last d mod 16 elements too.
;;;
;;; Fallbacks are not free, and some of them cost more than the scalar arm alone. On an AVX-512
;;; host at -O2, columns that all need repair took 1.05x the scalar time, or 1.11x when severe
;;; mean cancellation is found only after the wide sum. Pearson rows outside the f32 range took
;;; 1.03x, and rows whose wide moments cancel too much took 1.12x because they're computed
;;; again in f64. L2 rows that end up fully scalar took 1.04x, although a row with one huge
;;; element usually still scales wide and stays well ahead. A subnormal EMA beta goes straight
;;; to scalar code with no scan, so it costs the same as the scalar arm.

;; Tests the inclusive last byte, allowing a range that ends exactly at UINT64_MAX.
(def- stats-wraps ((base u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u> (- bytes 1) (bit-not base))) 1 0)))

;; Returns 1 for intersecting byte ranges or a wrapped nonempty span, 0 otherwise.
;; Subtract the lower address from the higher to avoid a wrapped one-past-end address.
(def v512_stats_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf stats-wraps a an) 1) (= (call-leaf stats-wraps b bn) 1)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Reports the cached feature decision used by the four dispatchers.
(def v512_stats_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Computes stable two-pass f64 moments for a half-open column range, shared
;; by the scalar dispatcher and by lanes that need scalar recomputation.
(def- stats-col-scalar ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64)
                        (lo i64) (hi i64) (count f64) (df f64)) -> i64
  (let ((j i64 lo))
    (while (< j hi)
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
    (return 0)))

;; Classifies each column independently. Bitwise variation detects exact constants
;; without arithmetic on their values. Comparing only exponents is safe even for NaNs.
(def- stats-col-classify ((x (ptr f32)) (n i64) (d i64) (j i64) (mask i64) (tile (slice u8 mut))) -> i64
  (attrs avx512)
  (let* ((base f32x16 (v512-maskz-loadu-f32 mask x j)) (bits i32x16 (v512-cast-f32->i512 base))
         (exp i32x16 (v512-set1-i32 0x7f800000))
         (hi f32x16 (v512-cast-i512->f32 (v512-and-i512 bits exp))) (vary i32x16 (v512-setzero-i512))
         (i i64 1) (p i64 (+ j d)))
    (while (< i n)
      (let ((v i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 mask x p))))
        (set! vary (v512-or-i512 vary (v512-xor-i512 v bits)))
        (set! hi (v512-max-f32 hi (v512-cast-i512->f32 (v512-and-i512 v exp)))))
      (set! p (+ p d)) (set! i (+ i 1)))
    (v512-storeu-f32! tile 0 base)
    (v512-storeu-i512! tile 64 vary)
    (v512-storeu-f32! tile 128 hi)
    (return 0)))

;; Fold a compensated block into the f64 totals. One length check covers all
;; fixed offsets, which let strict MIR verify the tile's stack accesses.
(def- stats-col-fold-sum ((tile (slice u8 mut)) (width i64)) -> i64
  (if (< (len tile) 448) (return -1))
  (put-f64! tile 320 (f64+ (load-f64 tile 320) (f64+ (f32->f64 (load-f32 tile 192)) (f32->f64 (load-f32 tile 256)))))
  (if (= width 1) (return 0))
  (put-f64! tile 328 (f64+ (load-f64 tile 328) (f64+ (f32->f64 (load-f32 tile 196)) (f32->f64 (load-f32 tile 260)))))
  (put-f64! tile 336 (f64+ (load-f64 tile 336) (f64+ (f32->f64 (load-f32 tile 200)) (f32->f64 (load-f32 tile 264)))))
  (put-f64! tile 344 (f64+ (load-f64 tile 344) (f64+ (f32->f64 (load-f32 tile 204)) (f32->f64 (load-f32 tile 268)))))
  (put-f64! tile 352 (f64+ (load-f64 tile 352) (f64+ (f32->f64 (load-f32 tile 208)) (f32->f64 (load-f32 tile 272)))))
  (put-f64! tile 360 (f64+ (load-f64 tile 360) (f64+ (f32->f64 (load-f32 tile 212)) (f32->f64 (load-f32 tile 276)))))
  (put-f64! tile 368 (f64+ (load-f64 tile 368) (f64+ (f32->f64 (load-f32 tile 216)) (f32->f64 (load-f32 tile 280)))))
  (put-f64! tile 376 (f64+ (load-f64 tile 376) (f64+ (f32->f64 (load-f32 tile 220)) (f32->f64 (load-f32 tile 284)))))
  (put-f64! tile 384 (f64+ (load-f64 tile 384) (f64+ (f32->f64 (load-f32 tile 224)) (f32->f64 (load-f32 tile 288)))))
  (put-f64! tile 392 (f64+ (load-f64 tile 392) (f64+ (f32->f64 (load-f32 tile 228)) (f32->f64 (load-f32 tile 292)))))
  (put-f64! tile 400 (f64+ (load-f64 tile 400) (f64+ (f32->f64 (load-f32 tile 232)) (f32->f64 (load-f32 tile 296)))))
  (put-f64! tile 408 (f64+ (load-f64 tile 408) (f64+ (f32->f64 (load-f32 tile 236)) (f32->f64 (load-f32 tile 300)))))
  (put-f64! tile 416 (f64+ (load-f64 tile 416) (f64+ (f32->f64 (load-f32 tile 240)) (f32->f64 (load-f32 tile 304)))))
  (put-f64! tile 424 (f64+ (load-f64 tile 424) (f64+ (f32->f64 (load-f32 tile 244)) (f32->f64 (load-f32 tile 308)))))
  (put-f64! tile 432 (f64+ (load-f64 tile 432) (f64+ (f32->f64 (load-f32 tile 248)) (f32->f64 (load-f32 tile 312)))))
  (put-f64! tile 440 (f64+ (load-f64 tile 440) (f64+ (f32->f64 (load-f32 tile 252)) (f32->f64 (load-f32 tile 316)))))
  (return 0))

;; Fold centered square blocks in f64, with no compensation term to merge.
(def- stats-col-fold-squares ((tile (slice u8 mut)) (width i64)) -> i64
  (if (< (len tile) 448) (return -1))
  (put-f64! tile 320 (f64+ (load-f64 tile 320) (f32->f64 (load-f32 tile 0))))
  (if (= width 1) (return 0))
  (put-f64! tile 328 (f64+ (load-f64 tile 328) (f32->f64 (load-f32 tile 4))))
  (put-f64! tile 336 (f64+ (load-f64 tile 336) (f32->f64 (load-f32 tile 8))))
  (put-f64! tile 344 (f64+ (load-f64 tile 344) (f32->f64 (load-f32 tile 12))))
  (put-f64! tile 352 (f64+ (load-f64 tile 352) (f32->f64 (load-f32 tile 16))))
  (put-f64! tile 360 (f64+ (load-f64 tile 360) (f32->f64 (load-f32 tile 20))))
  (put-f64! tile 368 (f64+ (load-f64 tile 368) (f32->f64 (load-f32 tile 24))))
  (put-f64! tile 376 (f64+ (load-f64 tile 376) (f32->f64 (load-f32 tile 28))))
  (put-f64! tile 384 (f64+ (load-f64 tile 384) (f32->f64 (load-f32 tile 32))))
  (put-f64! tile 392 (f64+ (load-f64 tile 392) (f32->f64 (load-f32 tile 36))))
  (put-f64! tile 400 (f64+ (load-f64 tile 400) (f32->f64 (load-f32 tile 40))))
  (put-f64! tile 408 (f64+ (load-f64 tile 408) (f32->f64 (load-f32 tile 44))))
  (put-f64! tile 416 (f64+ (load-f64 tile 416) (f32->f64 (load-f32 tile 48))))
  (put-f64! tile 424 (f64+ (load-f64 tile 424) (f32->f64 (load-f32 tile 52))))
  (put-f64! tile 432 (f64+ (load-f64 tile 432) (f32->f64 (load-f32 tile 56))))
  (put-f64! tile 440 (f64+ (load-f64 tile 440) (f32->f64 (load-f32 tile 60))))
  (return 0))

;; Keep the low part of each center: rounding a midpoint by half an ULP
;; biases the variance of adjacent f32 values. Use fixed stack offsets.
(def- stats-col-centers ((tile (slice u8 mut)) (width i64) (count f64)) -> i64
  (if (< (len tile) 448) (return -1))
  (let ((inv f64 (f64/ 1.0 count)))
    (let* ((m f64 (f64* (load-f64 tile 320) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 192 hi) (put-f32! tile 256 (f64->f32 (f64- m (f32->f64 hi)))))
    (if (= width 1) (return 0))
    (let* ((m f64 (f64* (load-f64 tile 328) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 196 hi) (put-f32! tile 260 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 336) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 200 hi) (put-f32! tile 264 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 344) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 204 hi) (put-f32! tile 268 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 352) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 208 hi) (put-f32! tile 272 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 360) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 212 hi) (put-f32! tile 276 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 368) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 216 hi) (put-f32! tile 280 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 376) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 220 hi) (put-f32! tile 284 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 384) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 224 hi) (put-f32! tile 288 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 392) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 228 hi) (put-f32! tile 292 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 400) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 232 hi) (put-f32! tile 296 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 408) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 236 hi) (put-f32! tile 300 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 416) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 240 hi) (put-f32! tile 304 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 424) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 244 hi) (put-f32! tile 308 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 432) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 248 hi) (put-f32! tile 312 (f64->f32 (f64- m (f32->f64 hi)))))
    (let* ((m f64 (f64* (load-f64 tile 440) inv)) (hi f32 (f64->f32 m)))
      (put-f32! tile 252 hi) (put-f32! tile 316 (f64->f32 (f64- m (f32->f64 hi)))))
    (return 0)))

;; Narrow each variance only after scaling the total by 1/(n - ddof).
(def- stats-col-variances ((tile (slice u8 mut)) (width i64) (df f64)) -> i64
  (if (< (len tile) 448) (return -1))
  (let ((inv f64 (f64/ 1.0 df)))
    (put-f32! tile 192 (f64->f32 (f64* (load-f64 tile 320) inv)))
    (if (= width 1) (return 0))
    (put-f32! tile 196 (f64->f32 (f64* (load-f64 tile 328) inv)))
    (put-f32! tile 200 (f64->f32 (f64* (load-f64 tile 336) inv)))
    (put-f32! tile 204 (f64->f32 (f64* (load-f64 tile 344) inv)))
    (put-f32! tile 208 (f64->f32 (f64* (load-f64 tile 352) inv)))
    (put-f32! tile 212 (f64->f32 (f64* (load-f64 tile 360) inv)))
    (put-f32! tile 216 (f64->f32 (f64* (load-f64 tile 368) inv)))
    (put-f32! tile 220 (f64->f32 (f64* (load-f64 tile 376) inv)))
    (put-f32! tile 224 (f64->f32 (f64* (load-f64 tile 384) inv)))
    (put-f32! tile 228 (f64->f32 (f64* (load-f64 tile 392) inv)))
    (put-f32! tile 232 (f64->f32 (f64* (load-f64 tile 400) inv)))
    (put-f32! tile 236 (f64->f32 (f64* (load-f64 tile 408) inv)))
    (put-f32! tile 240 (f64->f32 (f64* (load-f64 tile 416) inv)))
    (put-f32! tile 244 (f64->f32 (f64* (load-f64 tile 424) inv)))
    (put-f32! tile 248 (f64->f32 (f64* (load-f64 tile 432) inv)))
    (put-f32! tile 252 (f64->f32 (f64* (load-f64 tile 440) inv))))
  (return 0))

;; Uses two passes over each masked tile after classifying its columns.
(def- stats-col-wide ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64) (ddof i64)) -> i64
  (attrs avx512)
  ;; Base (reused for square blocks), variation and exponent bits at 0/64/128.
  ;; Work vectors at 192/256: sum/error, then center hi/lo, then output variance
  ;; at 192. The 16 f64 totals at 320/384 are reused for each pass. A local-buf
  ;; counts bytes, not elements, so lane k of an f32 vector sits at (* k 4).
  (local-buf tile 448)
  (let ((count f64 (i64->f64 n)) (df f64 (i64->f64 (- n ddof))) (j i64 0))
    (while (< j d)
      (let* ((width i64 (if (>= (- d j) 16) 16 (- d j))) (tail i64 (- (shl 1 width) 1))
             (mask i64 0) (repair i64 0) (negative-zero i64 0) (k i64 0) (block i64 32))
        (call-leaf stats-col-classify x n d j tail tile)
        (while (< k width)
          (let* ((f i64 (* k 4)) (bit i64 (shl 1 k)) (exp i64 (load-u32 tile (+ 128 f))))
            (cond
              ((and (!= exp 0x7f800000) (= (load-u32 tile (+ 64 f)) 0))
                (if (= (load-u32 tile f) 0x80000000) (set! negative-zero (bit-or negative-zero bit))))
              ;; Accept maximum exponents from -30 through 60 for f32 squares.
              ((u<= (- exp 0x30800000) 0x2d000000)
                (set! mask (bit-or mask bit))
                (if (= exp 0x5d800000) (set! block 8)))
              (t (set! repair (bit-or repair bit)))))
          (set! k (+ k 1)))
        ;; Constants return their original bits (canonical +0), without division.
        (let ((constants i64 (bit-xor tail (bit-or (bit-or mask repair) negative-zero))))
          (if (!= constants 0) (v512-mask-storeu-f32! constants mean j (v512-loadu-f32 tile 0))))
        (if (!= negative-zero 0) (v512-mask-storeu-f32! negative-zero mean j (v512-setzero-f32)))
        (if (!= mask 0)
          (progn
            (v512-storeu-f64! tile 320 (v512-setzero-f64)) (v512-storeu-f64! tile 384 (v512-setzero-f64))
            ;; TwoSum recovers the rounding error of unshifted f32 additions.
            (let ((i i64 0) (p i64 j))
              (while (< i n)
                (let ((stop i64 (if (< (+ i 16) n) (+ i 16) n)) (sum f32x16 (v512-setzero-f32))
                      (err f32x16 (v512-setzero-f32)))
                  (while (< i stop)
                    (let* ((v f32x16 (v512-maskz-loadu-f32 mask x p)) (hi f32x16 (v512-add-f32 sum v))
                           (z f32x16 (v512-sub-f32 hi sum)))
                      (set! err (v512-add-f32 err (v512-add-f32 (v512-sub-f32 sum (v512-sub-f32 hi z)) (v512-sub-f32 v z))))
                      (set! sum hi))
                    (set! p (+ p d)) (set! i (+ i 1)))
                  (v512-storeu-f32! tile 192 sum) (v512-storeu-f32! tile 256 err))
                (call-leaf stats-col-fold-sum tile width)))
            (call-leaf stats-col-centers tile width count)
            (set! k 0)
            (while (< k width)
              ;; Repair severe mean cancellation, not large mean/variance ratios.
              ;; For these exponents, subtracting 30 exponent steps is exact.
              (let* ((f i64 (* k 4)) (bit i64 (shl 1 k)))
                (if (and (!= (bit-and mask bit) 0)
                         (< (bit-and (load-u32 tile (+ 192 f)) 0x7fffffff) (- (load-u32 tile (+ 128 f)) 0x0f000000)))
                  (progn (set! mask (bit-xor mask bit)) (set! repair (bit-or repair bit)))))
              (set! k (+ k 1)))
            (v512-mask-storeu-f32! mask mean j (v512-loadu-f32 tile 192))))
        (if (!= mask 0)
          (progn
            (v512-storeu-f64! tile 320 (v512-setzero-f64)) (v512-storeu-f64! tile 384 (v512-setzero-f64))
            ;; 32 squares of |x - mean| < 2^61 fit in f32; use eight if any
            ;; lane can reach 2^62. At n = 16, n*max(|x|)^2 also fits.
            (let ((i i64 0) (p i64 j))
              (while (< i n)
                (let ((hi f32x16 (v512-maskz-mov-f32 mask (v512-loadu-f32 tile 192)))
                      (lo f32x16 (v512-maskz-mov-f32 mask (v512-loadu-f32 tile 256)))
                      (stop i64 (if (or (= n 16) (>= (+ i block) n)) n (+ i block))) (ss f32x16 (v512-setzero-f32)))
                  (while (< i stop)
                    (let ((dx f32x16 (v512-sub-f32 (v512-sub-f32 (v512-maskz-loadu-f32 mask x p) hi) lo)))
                      (set! ss (v512-fmadd-f32 dx dx ss)))
                    (set! p (+ p d)) (set! i (+ i 1)))
                  (v512-storeu-f32! tile 0 ss))
                (call-leaf stats-col-fold-squares tile width)))
            (call-leaf stats-col-variances tile width df)
            ;; Repair lanes get their variance from the scalar loop below, so leave
            ;; them out here instead of writing a zero that it would just replace.
            (v512-mask-storeu-f32! (bit-xor tail repair) var j (v512-loadu-f32 tile 192)))
          (v512-mask-storeu-f32! (bit-xor tail repair) var j (v512-setzero-f32)))
        (set! k 0)
        (while (!= repair 0)
          (let ((bit i64 (shl 1 k)))
            (if (!= (bit-and repair bit) 0)
              (let ((out i64 (+ j k)))
                (call-leaf stats-col-scalar x mean var n d out (+ out 1) count df)
                (set! repair (bit-xor repair bit)))))
          (set! k (+ k 1)))
        (set! j (+ j width))))
    (return 0)))

;; Returns f32 column means and population (ddof=0) or sample (ddof=1) variances.
(def v512_col_mean_var_f32 ((x (ptr f32)) (mean (ptr f32 mut)) (var (ptr f32 mut)) (n i64) (d i64) (ddof i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? mean) (ptr-null? var) (u> n 1073741824) (u> d 1073741824)
          (u> ddof 1) (<= n ddof))
    (return -1))
  (let ((col i64 (* d 4)) (size i64 (* (* n d) 4)))
    (if (or (= (call-leaf v512_stats_check_overlap (ptr-addr x) size (ptr-addr mean) col) 1)
            (= (call-leaf v512_stats_check_overlap (ptr-addr x) size (ptr-addr var) col) 1)
            (= (call-leaf v512_stats_check_overlap (ptr-addr mean) col (ptr-addr var) col) 1))
      (return -1)))
  (if (= d 0) (return 0))
  ;; Amortize tile setup and f64 folding over at least 16 rows.
  (if (and (>= d 32) (>= n 16) (cpu-has-avx512)) (return (call-leaf stats-col-wide x mean var n d ddof)))
  (return (call-leaf stats-col-scalar x mean var n d 0 d (i64->f64 n) (i64->f64 (- n ddof)))))

;; Applies the recurrence in f64 and rounds each result once.
(def- stats-ema-scalar ((dst (ptr f32 mut)) (src (ptr f32)) (n i64) (beta f64)) -> i64
  (let ((i i64 0) (gamma f64 (f64- 1.0 beta)))
    (while (< i n)
      (let ((a f64 (f32->f64 (load-f32 dst i))) (b f64 (f32->f64 (load-f32 src i))))
        (put-f32! dst i (f64->f32 (f64+ (f64* beta a) (f64* gamma b)))))
      (set! i (+ i 1)))
    (return 0)))

;; Splits beta into nonnegative f32 coefficients to correct drift without creating
;; opposite-signed infinities. Compute 1-beta in f64 before rounding it.
(def- stats-ema-wide ((dst (ptr f32 mut)) (src (ptr f32)) (n i64) (beta f64)) -> i64
  (attrs avx512)
  (local-buf coeff 12)
  (let ((hi f32 (f64->f32 (bits->f64 (bit-and (f64->bits beta) 0xffffffffe0000000)))) (i i64 0))
    (put-u32! coeff 0 (f32->bits hi))
    (put-u32! coeff 4 (f32->bits (f64->f32 (f64- beta (f32->f64 hi)))))
    (put-u32! coeff 8 (f32->bits (f64->f32 (f64- 1.0 beta))))
    (let ((h f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 coeff 0))))
          (l f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 coeff 4))))
          (g f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 coeff 8)))))
      ;; The zero residual still multiplies dst in the plain recurrence, but must
      ;; not introduce an extra 0*Inf when the high coefficient is nonzero.
      (let ((use-lo i64 (if (= (bit-and (load-u32 coeff 4) 0x7fffffff) 0) 0 1)))
        (while (<= (+ i 16) n)
          (let* ((a f32x16 (v512-loadu-f32 dst i))
                 (b f32x16 (v512-mul-f32 g (v512-loadu-f32 src i))))
            (if (= use-lo 1) (set! b (v512-fmadd-f32 l a b)))
            (v512-storeu-f32! dst i (v512-fmadd-f32 h a b)))
          (set! i (+ i 16)))
        (if (< i n)
          (let* ((mask i64 (- (shl 1 (- n i)) 1))
                 (a f32x16 (v512-maskz-loadu-f32 mask dst i))
                 (b f32x16 (v512-mul-f32 g (v512-maskz-loadu-f32 mask src i))))
            (if (= use-lo 1) (set! b (v512-fmadd-f32 l a b)))
            (v512-mask-storeu-f32! mask dst i (v512-fmadd-f32 h a b))))))
    (return 0)))

;; Applies dst = beta*dst + (1-beta)*src independently at each element.
(def v512_ema_update_f32 ((dst (ptr f32 mut)) (src (ptr f32)) (n i64) (beta f64)) -> i64
  ;; Unsigned bits put every valid beta at or below 1.0, apart from -0.0. A floating-point
  ;; comparison would raise INVALID on a signaling NaN, and trap if the caller armed it.
  (if (or (ptr-null? dst) (ptr-null? src) (u> n 1073741824)
          (and (u> (f64->bits beta) 0x3ff0000000000000) (!= (f64->bits beta) 0x8000000000000000)))
    (return -1))
  (let ((d i64 (ptr-addr dst)) (s i64 (ptr-addr src)) (bytes i64 (* n 4)))
    (if (or (= (call-leaf stats-wraps d bytes) 1)
            (and (!= d s) (= (call-leaf v512_stats_check_overlap d bytes s bytes) 1)))
      (return -1)))
  (if (= n 0) (return 0))
  ;; Positive subnormal weights may narrow to zero and turn a valid Inf into NaN.
  (if (and (>= n 16) (cpu-has-avx512) (or (= (f64-eq beta 0.0) 1) (= (f64-ge beta 1.1754943508222875e-38) 1)))
    (return (call-leaf stats-ema-wide dst src n beta)))
  (return (call-leaf stats-ema-scalar dst src n beta)))

;; Widens before squaring, so both smallest and largest finite f32 inputs are safe.
(def- stats-norm-scalar ((x (ptr f32)) (off i64) (d i64)) -> f64
  (let ((i i64 off) (end i64 (+ off d)) (ss f64 0.0))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! ss (f64+ ss (f64* v v))))
      (set! i (+ i 1)))
    (return (f64-sqrt ss))))

;; Returns the largest binary exponent as a power of two, or +Inf for any nonfinite
;; input. Clearing fraction bits before FP operations also handles signaling NaNs, and a
;; masked load covers the last d mod 16 elements, so no tail value can hide from the scan.
(def- stats-row-max-exp ((x (ptr f32)) (off i64) (d i64)) -> f64
  (attrs avx512)
  (let ((exp i32x16 (v512-set1-i32 0x7f800000)) (hi f32x16 (v512-setzero-f32))
        (i i64 off) (end i64 (+ off d)))
    (while (<= (+ i 16) end)
      (let ((v i32x16 (v512-cast-f32->i512 (v512-loadu-f32 x i))))
        (set! hi (v512-max-f32 hi (v512-cast-i512->f32 (v512-and-i512 v exp)))))
      (set! i (+ i 16)))
    (if (< i end)
      (let* ((mask i64 (- (shl 1 (- end i)) 1)) (v i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 mask x i))))
        (set! hi (v512-max-f32 hi (v512-cast-i512->f32 (v512-and-i512 v exp))))))
    (return (f32->f64 (v512-reduce-max-f32 hi)))))

;; [-20,40) leaves headroom to square differences while a ULP at the maximum still squares to a normal.
(def- stats-row-f32-safe ((x (ptr f32)) (off i64) (d i64)) -> i64
  (attrs avx512)
  (let ((e f64 (call-leaf stats-row-max-exp x off d)))
    (return (if (and (= (f64-ge e 9.5367431640625e-7) 1) (= (f64-lt e 1099511627776.0) 1)) 1 0))))

;; Bound f32 summation error by folding at most eight terms per lane into an f64 total.
(def- stats-norm-wide ((x (ptr f32)) (off i64) (d i64)) -> f64
  (attrs avx512)
  (if (= (call-leaf stats-row-f32-safe x off d) 0) (return (call-leaf stats-norm-scalar x off d)))
  (let ((i i64 off) (end i64 (+ off d)) (full i64 (+ off (bit-and d -16))) (ss f64 0.0))
    (while (< i full)
      (let ((stop i64 (if (< (+ i 128) full) (+ i 128) full)) (a f32x16 (v512-setzero-f32)))
        (while (< i stop)
          (let ((v f32x16 (v512-loadu-f32 x i))) (set! a (v512-fmadd-f32 v v a)))
          (set! i (+ i 16)))
        (set! ss (f64+ ss (f32->f64 (v512-reduce-add-f32 a))))))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i)))) (set! ss (f64+ ss (f64* v v))))
      (set! i (+ i 1)))
    (return (f64-sqrt ss))))

;; Divides one row using f64. Also handles NaN, infinity and extreme scale factors.
(def- stats-scale-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (d i64) (denom f64)) -> i64
  (let ((i i64 off) (end i64 (+ off d)))
    (while (< i end)
      (put-f32! dst i (f64->f32 (f64/ (f32->f64 (load-f32 x i)) denom)))
      (set! i (+ i 1)))
    (return 0)))

;; Scales one row with a finite normal f32 reciprocal; inactive tail values start at +0.
(def- stats-scale-wide ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (d i64) (scale f32)) -> i64
  (attrs avx512)
  (local-buf bits 4)
  (put-u32! bits 0 (f32->bits scale))
  (let ((v f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (i i64 off) (end i64 (+ off d)))
    (while (<= (+ i 16) end)
      (v512-storeu-f32! dst i (v512-mul-f32 (v512-loadu-f32 x i) v))
      (set! i (+ i 16)))
    (if (< i end)
      (let ((mask i64 (- (shl 1 (- end i)) 1)))
        (v512-mask-storeu-f32! mask dst i (v512-mul-f32 (v512-maskz-loadu-f32 mask x i) v))))
    (return 0)))

;; Preserves NaN norms and avoids computing an enormous reciprocal for a zero row.
(def- stats-l2-denom ((norm f64) (eps f64)) -> f64
  (return
    (cond
      ((= (f64-eq norm 0.0) 1) 1.0)
      ((= (f64-lt norm eps) 1) eps)
      (t norm))))

;; Normalizes each row by max(norm,eps). A zero row keeps its signed zeros.
(def v512_row_l2_normalize_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (rows i64) (d i64) (eps f64)) -> i64
  ;; Subtracting one from the bits leaves every positive eps through infinity in range,
  ;; while zero wraps and negatives and NaNs land above it. No FP comparison, so no flag.
  (if (or (ptr-null? dst) (ptr-null? x) (u> rows 1073741824) (u> d 1073741824)
          (u> (- (f64->bits eps) 1) 0x7fefffffffffffff))
    (return -1))
  (let ((a i64 (ptr-addr dst)) (b i64 (ptr-addr x)) (bytes i64 (* (* rows d) 4)))
    (if (or (= (call-leaf stats-wraps a bytes) 1)
            (and (!= a b) (= (call-leaf v512_stats_check_overlap a bytes b bytes) 1)))
      (return -1)))
  (if (or (= rows 0) (= d 0)) (return 0))
  (let ((off i64 0) (end i64 (* rows d)))
    (if (and (>= d 32) (cpu-has-avx512))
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

;; Divides only when both centered sums of squares are nonzero. NaN inputs propagate.
(def- stats-corr ((xx f64) (yy f64) (xy f64)) -> f64
  (if (or (!= (f64-eq xx xx) 1) (!= (f64-eq yy yy) 1)) (return (f64+ xx yy)))
  (if (or (= (f64-eq xx 0.0) 1) (= (f64-eq yy 0.0) 1)) (return 0.0))
  (let ((r f64 (f64/ xy (f64-sqrt (f64* xx yy)))))
    ;; Independent sum rounding can put a perfectly correlated row just outside [-1,1].
    (if (= (f64-gt r 1.0) 1) (return 1.0))
    (if (= (f64-lt r -1.0) 1) (return -1.0))
    (return r)))

;; Centers relative to a row's first element so constant rows remain exactly zero.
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

;; Accumulates five shifted moments in registers, folding every 128 inputs to f64.
;; A first-element shift protects large common offsets; the variance test rejects cancellation.
(def- stats-pearson-wide ((x (ptr f32)) (y (ptr f32)) (off i64) (d i64)) -> f64
  (attrs avx512)
  (if (or (= (call-leaf stats-row-f32-safe x off d) 0) (= (call-leaf stats-row-f32-safe y off d) 0))
    (return (call-leaf stats-pearson-scalar x y off d)))
  (let* ((cx f32x16 (v512-set1-f32 (load-f32 x off))) (cy f32x16 (v512-set1-f32 (load-f32 y off)))
         (i i64 off) (end i64 (+ off d)) (full i64 (+ off (bit-and d -16)))
         (sx f64 0.0) (sy f64 0.0) (xx f64 0.0) (yy f64 0.0) (xy f64 0.0))
    (while (< i full)
      (let ((stop i64 (if (< (+ i 128) full) (+ i 128) full))
            (a f32x16 (v512-setzero-f32)) (b f32x16 (v512-setzero-f32))
            (c f32x16 (v512-setzero-f32)) (u f32x16 (v512-setzero-f32)) (v f32x16 (v512-setzero-f32)))
        (while (< i stop)
          (let ((dx f32x16 (v512-sub-f32 (v512-loadu-f32 x i) cx))
                (dy f32x16 (v512-sub-f32 (v512-loadu-f32 y i) cy)))
            (set! u (v512-add-f32 u dx))
            (set! v (v512-add-f32 v dy))
            (set! a (v512-fmadd-f32 dx dx a))
            (set! b (v512-fmadd-f32 dy dy b))
            (set! c (v512-fmadd-f32 dx dy c)))
          (set! i (+ i 16)))
        (set! sx (f64+ sx (f32->f64 (v512-reduce-add-f32 u))))
        (set! sy (f64+ sy (f32->f64 (v512-reduce-add-f32 v))))
        (set! xx (f64+ xx (f32->f64 (v512-reduce-add-f32 a))))
        (set! yy (f64+ yy (f32->f64 (v512-reduce-add-f32 b))))
        (set! xy (f64+ xy (f32->f64 (v512-reduce-add-f32 c))))))
    (if (< i end)
      (let ((bx f64 (f32->f64 (load-f32 x off))) (by f64 (f32->f64 (load-f32 y off))))
        (while (< i end)
          (let ((dx f64 (f64- (f32->f64 (load-f32 x i)) bx))
                (dy f64 (f64- (f32->f64 (load-f32 y i)) by)))
            (set! sx (f64+ sx dx)) (set! sy (f64+ sy dy))
            (set! xx (f64+ xx (f64* dx dx))) (set! yy (f64+ yy (f64* dy dy)))
            (set! xy (f64+ xy (f64* dx dy))))
          (set! i (+ i 1)))))
    (let* ((n f64 (i64->f64 d)) (mx f64 (f64/ sx n)) (my f64 (f64/ sy n))
           (vx f64 (f64- xx (f64* sx mx))) (vy f64 (f64- yy (f64* sy my))))
      (if (or (= (f64-lt vx (f64* 0.25 xx)) 1) (= (f64-lt vy (f64* 0.25 yy)) 1))
        (return (call-leaf stats-pearson-scalar x y off d)))
      (return (call-leaf stats-corr vx vy (f64- xy (f64* sx my)))))))

;; Writes one Pearson correlation per row, or 0 for a finite zero-variance row.
(def v512_row_pearson_corr_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (y (ptr f32)) (rows i64) (d i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x) (ptr-null? y) (u> rows 1073741824) (u> d 1073741824))
    (return -1))
  (let ((out i64 (* rows 4)) (size i64 (* (* rows d) 4)))
    (if (or (= (call-leaf v512_stats_check_overlap (ptr-addr dst) out (ptr-addr x) size) 1)
            (= (call-leaf v512_stats_check_overlap (ptr-addr dst) out (ptr-addr y) size) 1))
      (return -1)))
  (if (or (= rows 0) (= d 0)) (return 0))
  (let ((i i64 0) (off i64 0))
    (if (and (>= d 64) (cpu-has-avx512))
      (while (< i rows)
        (put-f32! dst i (f64->f32 (call-leaf stats-pearson-wide x y off d)))
        (set! i (+ i 1))
        (set! off (+ off d)))
      (while (< i rows)
        (put-f32! dst i (f64->f32 (call-leaf stats-pearson-scalar x y off d)))
        (set! i (+ i 1))
        (set! off (+ off d))))
    (return 0)))
