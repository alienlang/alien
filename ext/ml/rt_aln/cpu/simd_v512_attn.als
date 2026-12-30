;;; ext/ml/rt_aln/cpu/simd_v512_attn.als -- AVX-512 attention kernels of the Pure-Alien CPU runtime
;;;
;;; Scaled dot-product attention with grouped heads (GQA), a causal mask and an additive bias, and one decode step over
;;; a paged KV cache. Freestanding Typed Alien-S: no heap, no libc and one undefined symbol, a weak environ for the CPU
;;; check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd_v512_attn.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v512_attn.o
;;;
;;; Method: online softmax over tiles of at most 64 keys, as in FlashAttention. A query row keeps its largest score m so
;;; far, the sum l of e^(score - m), and the matching weighted sum of values in its output row. A tile with a larger
;;; score scales l and the output row down first, so the workspace does not grow with the number of keys or queries. If
;;; at least 8 rows share contiguous keys, a tile is transposed once and scores 4 rows by 32 keys at a time. Otherwise,
;;; and always in the paged step, whose keys rarely are in L2, each key takes one dot product.
;;;
;;; Dispatch: the f32x16 path runs if (cpu-has-avx512) holds. Without AVX-512, or with ALIEN_NO_AVX512=1, every row runs
;;; in scalar f64. The f32x16 path also hands a row to the f64 code, which is about 50 times slower, if the row sees
;;;   - a NaN or an infinity, or operands so large that f32 could overflow or lose a score to cancellation, or
;;;   - scores more than 87 apart, because f32 cannot hold their weights.
;;; So the f32x16 path never drops a weight, and how the keys are split into tiles, pages or calls does not matter
;;; beyond rounding. Both paths agree on special values.
;;;
;;; Scope: the accuracy bound below applies to default IEEE-754 round-to-nearest-even with FTZ and DAZ off;
;;; the kernels neither check nor change MXCSR, and directed rounding modes are outside the accuracy contract
;;; (special values and the flag rules below still hold). An f64 row computes in f64 and rounds each result to
;;; f32 once. For an f32x16 row that sees n keys, the bound depends on head width d because a wider dot product
;;; rounds more terms before cancellation: let B be the largest |bias| and S the f32 sum of |q| times the largest
;;; |k| times |scale| (both below 2^8). Since every key tile has at least one key (covering 64-key tiles, 32-key
;;; tiles for 128 < d <= 256, and page-split tiles in paged decode), T <= n and n + 2 * T <= 3 * n, giving
;;;   E = 2^-24 * (2 * (d / 16 + 18) * S + 2 * B + 3 * n + 220).
;;; While E is below 0.01 (which very wide heads can miss when S is near 2^8), an output is within 1.01 * E times
;;; the weighted mean of |v|, plus n * 2^-149 for underflow, of the exact result. Both ways to score a key meet
;;; this, since each product takes part in at most d / 16 + 16 roundings. The bound is for the worst case; random
;;; operands stay below 3e-6 in the test.
;;; Finite operands never raise the invalid, overflow or divide-by-zero flag, because integer checks keep operands
;;; that could raise them out of f32 before any arithmetic. Non-finite operands sit outside that promise, so
;;; infinities and a visible signaling NaN may raise invalid in the usual IEEE ways, such as an infinite value
;;; meeting one of the other sign. The underflow and inexact flags are not part of the contract: tiny products or
;;; weighted values may raise them, and the two paths may differ in that.
;;;
;;; Calling convention:
;;;   - Arrays are dense and row-major. Pointers need no alignment. No access leaves an operand: the last 1 to 15
;;;     elements go through masked loads and stores.
;;;   - ws is scratch of wlen >= v512_attn_ws_len(d) f32 elements, one per thread. Its contents do not matter. All wlen
;;;     elements must be apart from the other operands, also those past the needed length.
;;;   - A kernel checks every argument first, even if a dimension is 0. It returns -1 before any write if a dimension is
;;;     negative or above 2^30, an operand or ws exceeds 2^58 elements, a required pointer is NULL, the output or ws
;;;     overlaps another operand, ws is too short, or a shape, flag or block index is invalid. It returns 0 on success.
;;;     Empty output returns 0 and writes nothing.
;;;   - An array with a dimension of 0 has no elements, so it has no size limit and overlaps nothing, whatever its other
;;;     dimensions are. Likewise a bias has none if b, h, sq or sk is 0, and then ldb may be anything from 0 to 2^30.
;;;
;;; Special values, per output row over the keys that it sees:
;;;   - A NaN score gives NaN in the whole row, also with scale = 0, and so does a largest score of +inf.
;;;   - No visible key, or only scores of -inf, gives +0 in the whole row. Another -inf score has weight 0.
;;;   - Weights are relative to the largest one of the row. Those below e^-708 are 0 on both paths. A NaN or infinite
;;;     value counts only if its weight is not 0.
;;;   - A mean of finite values stays finite, up to the largest f32. The f64 quotient can land a few units past
;;;     +-FLT_MAX when every value is that large, and it clamps back to exactly +-FLT_MAX rather than becoming an
;;;     infinity, while a value that really is +-inf stays +-inf and is never clamped. NaN and infinite values stay
;;;     in their own column.
;;;   - A signaling NaN counts as a NaN wherever a quiet one would in the values above. A visible one may still
;;;     raise invalid when the f64 row converts it, which is the usual IEEE behavior and outside the finite flag
;;;     promise; a hidden or zero-weight one is never converted at all.
;;;   - Keys, values and bias entries that a causal mask hides do not affect a row at all, whatever they hold. The
;;;     prescans decide a row by the prefix of keys and the bias entries that it actually sees, so a NaN, an infinity
;;;     or a 1e20 spike past the mask leaves every byte of the row unchanged.

;; ---- Arguments ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range that
;; runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v512_attn_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 if the kernels take their AVX-512 path, else 0.
(def v512_attn_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Workspace layout in f32 elements from the first 64-byte boundary:
;;   0    4 rows of 64 scores or weights
;;   256  64 f64 scores, or before that the exponents that v5a-begin and v5a-key-exps store as bytes
;;   384  largest score of 256 rows
;;   640  f64 weight sum of 256 rows
;;   1152 smallest score of 256 rows
;;   1408 one f64 output row, then the packed keys at the next multiple of 16

;; Keys that a packed tile holds: at most 8,192 floats, which leaves room for as many values in a 32 KiB L1 cache. 0
;; means that heads this wide are not packed.
(def- v5a-pack-keys ((d i64)) -> i64
  (return
    (cond
      ((<= d 128) 64)
      ((<= d 256) 32)
      (t 0))))

;; Offset of the packed keys in the workspace.
(def- v5a-pack-at ((d i64)) -> i64
  (return (bit-and (+ (+ 1408 (* d 2)) 15) -16)))

;; Returns the f32 elements of workspace for heads of d elements, or -1 if d is negative or above 2^30. Fifteen elements
;; are for the alignment.
(def v512_attn_ws_len ((d i64)) -> i64
  (if (u> d 1073741824) (return -1))
  (return (+ (+ (call-leaf v5a-pack-at d) (* (call-leaf v5a-pack-keys d) d)) 15)))

;; Returns the bytes of an a x b x c x d f32 array, or -1 if a dimension is negative or above 2^30 or the array has more
;; than 2^58 elements. A dimension of 0 leaves no elements to count.
(def- v5a-bytes ((a i64) (b i64) (c i64) (d i64)) -> i64
  (if (or (u> a 1073741824) (u> b 1073741824) (u> c 1073741824) (u> d 1073741824)) (return -1))
  (if (or (= a 0) (= b 0) (= c 0) (= d 0)) (return 0))
  (let ((p i64 (* a b)) (cap i64 288230376151711744))
    (if (> p (/ cap c)) (return -1))
    (set! p (* p c))
    (if (> p (/ cap d)) (return -1))
    (return (* (* p d) 4))))

;; Returns 1 if the output and the workspace are apart from each other and from the n bytes at x.
(def- v5a-apart ((out i64) (on i64) (ws i64) (wn i64) (x i64) (n i64)) -> i64
  (return
    (if (or (= (call-leaf v512_attn_check_overlap out on x n) 1)
          (= (call-leaf v512_attn_check_overlap ws wn x n) 1)
          (= (call-leaf v512_attn_check_overlap out on ws wn) 1))
      0
      1)))

;; Pointers from addresses.
(def- v5a-ptrs ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
;; Writable form of v5a-ptrs for an output and its queries.
(def- v5a-out-ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32)) (return (values a b)))
;; f64 and f32 views of a workspace.
(def- v5a-ws-ptrs ((a i64) (b i64)) -> (values (ptr f64 mut) (ptr f32 mut)) (return (values a b)))
;; Integer views of two f32 arrays, for broadcasts: a scalar f32 load keeps the upper lanes of its register, so it would
;; wait for the last use of that register.
(def- v5a-bits ((a i64) (b i64)) -> (values (ptr u32) (ptr u32)) (return (values a b)))
;; An absent block table.
(def- v5a-no-table () -> (values (ptr u32) i64) (return (values 0 0)))

;; Keys that query row i sees: all sk, or with a causal mask those up to key i + sk - sq. off is sk - sq for a causal
;; mask and 2^31 otherwise.
(def- v5a-seen ((i i64) (off i64) (sk i64)) -> i64
  (let ((n i64 (+ (+ i off) 1)))
    (return
      (cond
        ((< n 0) 0)
        ((< n sk) n)
        (t sk)))))

;; Element offset of key j. Keys lie in segments of bs, and segment s starts at bt[s] * stride. Without a table there is
;; one segment.
(def- v5a-key ((bt (ptr u32)) (bs i64) (stride i64) (d i64) (j i64)) -> i64
  (if (= (ptr-addr bt) 0) (return (* j d)))
  (return (+ (* (ptr-load-u32 bt (/ j bs)) stride) (* (mod j bs) d))))

;; Keys in the tile at j: at most cap, up to key n and within one segment.
(def- v5a-tile ((j i64) (n i64) (bs i64) (cap i64)) -> i64
  (let* ((a i64 (- n j)) (b i64 (- bs (mod j bs))) (m i64 (if (< a b) a b)))
    (return (if (< m cap) m cap))))

;; ---- IEEE-754 bit helpers (no runtime division by zero or FP exceptions) ----

;; Exact -inf, +inf and quiet NaN bit patterns for f64 and f32.
(def- v5a-f64-ninf () -> f64 (return (bits->f64 -4503599627370496)))
(def- v5a-f64-qnan () -> f64 (return (bits->f64 9221120237041090560)))
(def- v5a-f32-ninf () -> f32 (return (bits->f32 -8388608)))
(def- v5a-f32-qnan () -> f32 (return (bits->f32 2143289344)))

;; Returns 1 if x is NaN (quiet or signaling) without raising FP exceptions.
(def- v5a-f64-nan-p ((x f64)) -> i64
  (return (if (u> (bit-and (f64->bits x) 9223372036854775807) 9218868437227405312) 1 0)))

;; Returns 1 if x is NaN or +/-inf without raising FP exceptions.
(def- v5a-f64-nonfin-p ((x f64)) -> i64
  (return (if (u>= (bit-and (f64->bits x) 9223372036854775807) 9218868437227405312) 1 0)))

;; ceil(log2(d)) for d >= 1, or 0 for d <= 0.
(def- v5a-dbits ((d i64)) -> i64
  (if (<= d 1) (return 0))
  (let ((b i64 0) (x i64 (- d 1)))
    (while (> x 0)
      (set! b (+ b 1))
      (set! x (sar x 1)))
    (return b)))

;; Integer and byte views of a workspace pointer.
(def- v5a-i64-ptr ((a i64)) -> (values (ptr i64) (ptr u8 mut)) (return (values a a)))
(def- v5a-u32-ptr ((a i64)) -> (values (ptr u32) i64) (return (values a 0)))

;; Rounds a mean of finite values to f32. The f64 quotient can be a few units above the largest |v|. If that is the
;; largest f32, a directed mode would round it to infinity. NaN and infinities pass.
(def- v5a-mean-f32 ((x f64)) -> f32
  (let* ((b i64 (f64->bits x)) (a i64 (bit-and b 9223372036854775807)))
    (if (and (> a 5183643170566569984) (< a 9218868437227405312))
      (return (f64->f32 (bits->f64 (+ (- b a) 5183643170566569984)))))
    (return (f64->f32 x))))

;; ---- Scalar f64 path ----

;; e^x for x <= 0, with relative error below 2^-45. The x < -708 test comes first, so -inf and anything below -708
;; return exactly +0.0 and never reach the polynomial, while NaN falls through and stays NaN.
(def- v5a-exp ((x f64)) -> f64
  (if (= (f64-lt x -708.0) 1) (return 0.0))
  (let* ((s f64 (f64+ (f64* x 1.4426950408889634) 6755399441055744.0)) (k f64 (f64- s 6755399441055744.0))
         (r f64 (f64- (f64- x (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (p f64 (f64+ (f64* r 2.505210838544172e-8) 2.755731922398589e-7)))
    (set! p (f64+ (f64* p r) 2.7557319223985893e-6))
    (set! p (f64+ (f64* p r) 2.48015873015873e-5))
    (set! p (f64+ (f64* p r) 0.0001984126984126984))
    (set! p (f64+ (f64* p r) 0.001388888888888889))
    (set! p (f64+ (f64* p r) 0.008333333333333333))
    (set! p (f64+ (f64* p r) 0.041666666666666664))
    (set! p (f64+ (f64* p r) 0.16666666666666666))
    (set! p (f64+ (f64* p r) 0.5))
    (set! p (f64+ (f64* p r) 1.0))
    (set! p (f64+ (f64* p r) 1.0))
    (return (f64* p (bits->f64 (shl (+ (f64->bits s) 1023) 52))))))

;; Sets n elements of x from o to v.
(def- v5a-fill ((x (ptr f32 mut)) (o i64) (n i64) (v f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! x (+ o i) v)
      (set! i (+ i 1)))
    (return 0)))

;; Stores the f64 scores of n keys from ko in s and returns their largest, or qNaN if any is NaN. The NaN flag is
;; separate from the running maximum, so a NaN followed only by -inf scores still wins: folding it into the maximum
;; would lose it to the -inf that comes after it and turn an all-NaN row into +0. bias may be NULL.
(def- v5a-scores-f64 ((s (ptr f64 mut)) (n i64) (q (ptr f32)) (qo i64) (k (ptr f32)) (ko i64) (d i64) (bias (ptr f32))
                      (bo i64) (scale f64)) -> f64
  (let ((j i64 0) (top f64 (call-leaf v5a-f64-ninf)) (has-nan i64 0))
    (while (< j n)
      (let ((x f64 0.0) (i i64 0) (o i64 (+ ko (* j d))))
        (while (< i d)
          (set! x (f64+ x (f64* (f32->f64 (ptr-load-f32 q (+ qo i))) (f32->f64 (ptr-load-f32 k (+ o i))))))
          (set! i (+ i 1)))
        (set! x (f64* x scale))
        (if (!= (ptr-addr bias) 0) (set! x (f64+ x (f32->f64 (ptr-load-f32 bias (+ bo j))))))
        (ptr-put-f64! s j x)
        (if (= (call-leaf v5a-f64-nan-p x) 1)
          (set! has-nan 1)
          (if (= (f64-gt x top) 1) (set! top x))))
      (set! j (+ j 1)))
    (if (= has-nan 1) (return (call-leaf v5a-f64-qnan)))
    (return top)))

;; acc[i] = acc[i] * a for n values.
(def- v5a-scale-f64 ((acc (ptr f64 mut)) (n i64) (a f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f64! acc i (f64* (ptr-load-f64 acc i) a))
      (set! i (+ i 1)))
    (return 0)))

;; acc[i] += w * v[o + i] for n values.
(def- v5a-axpy-f64 ((acc (ptr f64 mut)) (n i64) (v (ptr f32)) (o i64) (w f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f64! acc i (f64+ (ptr-load-f64 acc i) (f64* w (f32->f64 (ptr-load-f32 v (+ o i))))))
      (set! i (+ i 1)))
    (return 0)))

;; Stores 0 in n elements of acc.
(def- v5a-zero-f64 ((acc (ptr f64 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f64! acc i 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; Returns 1 if any of the n f32 values at address a is NaN or infinite. Integer operations only, two values per word:
;; adding one to the exponent field of |x| carries into the sign bit exactly when that field is all ones.
(def- v5a-any-nonfin ((a i64) (n i64)) -> i64
  (let-mv ((p (ptr i64)) (_a (ptr u8 mut))) (call-leaf v5a-i64-ptr a)
    (let-mv ((w (ptr u32)) (_b i64)) (call-leaf v5a-u32-ptr a)
      (let ((i i64 0) (e i64 (sar n 1)) (bad i64 0) (am i64 9223372034707292159) (one i64 36028797027352576))
        (while (<= (+ i 4) e)
          (set! bad
            (bit-or bad
                    (bit-or (bit-or (+ (bit-and (ptr-load-i64 p i) am) one)
                                    (+ (bit-and (ptr-load-i64 p (+ i 1)) am) one))
                            (bit-or (+ (bit-and (ptr-load-i64 p (+ i 2)) am) one)
                                    (+ (bit-and (ptr-load-i64 p (+ i 3)) am) one)))))
          (set! i (+ i 4)))
        (while (< i e)
          (set! bad (bit-or bad (+ (bit-and (ptr-load-i64 p i) am) one)))
          (set! i (+ i 1)))
        (if (= (bit-and n 1) 1)
          (set! bad (bit-or bad (+ (bit-and (ptr-load-u32 w (- n 1)) 2147483647) 8388608))))
        (return (if (!= (bit-and bad -9223372034707292160) 0) 1 0))))))

;; Returns the largest biased exponent of n values of p from o, or 255 if one is NaN or infinite. Masking the mantissas
;; first turns every NaN into an infinity, which the FP maximum takes without an exception.
(def- v5a-max-exp ((p (ptr f32)) (o i64) (n i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (em i32x16 (v512-set1-i32 2139095040)) (a f32x16 (v512-setzero-f32)) (b f32x16 (v512-setzero-f32))
        (c f32x16 (v512-setzero-f32)) (e f32x16 (v512-setzero-f32)))
    (while (<= (+ i 64) n)
      (let* ((s i64 (+ o i)) (x0 i32x16 (v512-cast-f32->i512 (v512-loadu-f32 p s)))
             (x1 i32x16 (v512-cast-f32->i512 (v512-loadu-f32 p (+ s 16))))
             (x2 i32x16 (v512-cast-f32->i512 (v512-loadu-f32 p (+ s 32))))
             (x3 i32x16 (v512-cast-f32->i512 (v512-loadu-f32 p (+ s 48)))))
        (set! a (v512-max-f32 a (v512-cast-i512->f32 (v512-and-i512 em x0))))
        (set! b (v512-max-f32 b (v512-cast-i512->f32 (v512-and-i512 em x1))))
        (set! c (v512-max-f32 c (v512-cast-i512->f32 (v512-and-i512 em x2))))
        (set! e (v512-max-f32 e (v512-cast-i512->f32 (v512-and-i512 em x3)))))
      (set! i (+ i 64)))
    (while (< i n)
      (let* ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535))
             (x i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k p (+ o i)))))
        (set! a (v512-max-f32 a (v512-cast-i512->f32 (v512-and-i512 em x)))))
      (set! i (+ i 16)))
    (return (shr (bit-and (f32->bits (v512-reduce-max-f32 (v512-max-f32 (v512-max-f32 a b) (v512-max-f32 c e))))
                          2147483647)
                 23))))

;; v5a-any-nonfin for n values of v from o, with AVX-512 if this CPU has it. Rows that the f32x16 path hands over are
;; then no slower than without it, although their operands were checked before.
(def- v5a-vals-nonfin ((v (ptr f32)) (o i64) (n i64)) -> i64
  (if (cpu-has-avx512) (return (if (= (call-leaf v5a-max-exp v o n) 255) 1 0)))
  (return (call-leaf v5a-any-nonfin (+ (ptr-addr v) (* o 4)) n)))

;; Adds the values of n keys from ko to acc, weighted by e^(s - m), and returns l plus the weights. A key of weight 0 is
;; skipped before its values are read, so 0 times an infinity never occurs.
(def- v5a-mix-f64 ((acc (ptr f64 mut)) (s (ptr f64 mut)) (n i64) (v (ptr f32)) (ko i64) (d i64) (m f64) (l f64)) -> f64
  (let ((u i64 0) (sum f64 l) (ninf f64 (call-leaf v5a-f64-ninf)))
    (while (< u n)
      (let ((x f64 (ptr-load-f64 s u)))
        (if (= (f64-gt x ninf) 1)
          (let ((e f64 (call-leaf v5a-exp (f64- x m))))
            (if (= (f64-gt e 0.0) 1)
              (progn
                (set! sum (f64+ sum e))
                (call-leaf v5a-axpy-f64 acc d v (+ ko (* u d)) e))))))
      (set! u (+ u 1)))
    (return sum)))

;; One output row in f64: query and output at o, jn visible keys, and a bias row at bo unless bias is NULL. ws is
;; aligned. Each result rounds to f32 once.
;; Mode 0 is the online softmax. Its running weights shrink as the largest score grows, but an infinite value would not
;; shrink with them. So the first tile with such a value switches to mode 1, which only looks for the largest score, and
;; mode 2 then starts over with the final weights.
(def- v5a-row-f64 ((ws i64) (out (ptr f32 mut)) (q (ptr f32)) (o i64) (k (ptr f32)) (v (ptr f32)) (bias (ptr f32))
                   (bo i64) (bt (ptr u32)) (bs i64) (stride i64) (d i64) (jn i64) (scale f32)) -> i64
  (let-mv ((s (ptr f64 mut)) (_a (ptr f32 mut))) (call-leaf v5a-ws-ptrs (+ ws 1024) ws)
    (let-mv ((acc (ptr f64 mut)) (_b (ptr f32 mut))) (call-leaf v5a-ws-ptrs (+ ws 5632) ws)
      (let ((ninf f64 (call-leaf v5a-f64-ninf)) (m f64 0.0) (l f64 0.0) (j i64 0) (i i64 0) (mode i64 0))
        (set! m ninf)
        (call-leaf v5a-zero-f64 acc d)
        (while (< j jn)
          (let* ((n i64 (call-leaf v5a-tile j jn bs 64)) (ko i64 (call-leaf v5a-key bt bs stride d j))
                 (top f64 (call-leaf v5a-scores-f64 s n q o k ko d bias (+ bo j) (f32->f64 scale))))
            ;; NaN and +inf are the non-finite values other than -inf.
            (if (and (= (call-leaf v5a-f64-nonfin-p top) 1) (!= (f64->bits top) -4503599627370496))
              (progn (call-leaf v5a-fill out o d (call-leaf v5a-f32-qnan)) (return 0)))
            (if (= mode 0)
              (set! mode (call-leaf v5a-vals-nonfin v ko (* n d))))
            (if (= (f64-gt top m) 1)
              (progn
                (if (and (= mode 0) (= (f64-gt l 0.0) 1))
                  (let ((a f64 (call-leaf v5a-exp (f64- m top))))
                    (call-leaf v5a-scale-f64 acc d a)
                    (set! l (f64* l a))))
                (set! m top)))
            (if (!= mode 1) (set! l (call-leaf v5a-mix-f64 acc s n v ko d m l)))
            (set! j (+ j n))
            (if (and (= mode 1) (>= j jn))
              (progn
                (call-leaf v5a-zero-f64 acc d)
                (set! l 0.0)
                (set! j 0)
                (set! mode 2)))))
        (if (= (f64-gt m ninf) 0) (progn (call-leaf v5a-fill out o d 0.0) (return 0)))
        (while (< i d)
          (ptr-put-f32! out (+ o i) (call-leaf v5a-mean-f32 (f64/ (ptr-load-f64 acc i) l)))
          (set! i (+ i 1)))
        (return 0)))))

;; ---- AVX-512: operand limits ----

;; The f32 kernels only run where no intermediate result can leave the f32 range or lose the score to cancellation. A
;; biased exponent e bounds its values by 2^(e - 126), and 255 marks NaN and infinities, so integer comparisons of the
;; largest exponents decide before any arithmetic. The limits, per query row and tile of keys that it sees:
;;   - sum |q| * max |k| below 2^126, and times |scale| below 2^8. That bounds the rounding error of a score.
;;   - every |bias| below 2^8, for the same reason: next to a bias of 1e8, an f32 sum drops the score. v5a-begin checks
;;     the bias of the whole row, before its first dot product.
;;   - max |v| times the number of keys below 2^127. Weights are at most 1, so that bounds the weighted sums.
;; Each row that breaks a limit is marked by a NaN weight sum and runs in f64 instead. Keys and values are read once per
;; tile for this, not once per row.

;; Sum of |x| over n values of p from o. The caller rules out overflow.
(def- v5a-sum-abs ((p (ptr f32)) (o i64) (n i64)) -> f32 (attrs avx512)
  (let ((i i64 0) (am i32x16 (v512-set1-i32 2147483647)) (a f32x16 (v512-setzero-f32)))
    (while (< i n)
      (let* ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535))
             (x i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k p (+ o i)))))
        (set! a (v512-add-f32 a (v512-cast-i512->f32 (v512-and-i512 am x)))))
      (set! i (+ i 16)))
    (return (v512-reduce-add-f32 a))))

;; Returns the smallest key exponent, 0 to 255, for which the query at o needs f64: 0 for every key, and 255 only for
;; NaN and infinite ones.
(def- v5a-key-limit ((q (ptr f32)) (o i64) (d i64) (scale f32)) -> i64 (attrs avx512)
  (let ((se i64 (bit-and (shr (f32->bits scale) 23) 255)))
    ;; With a scale of 2^64 or more, products too small for f32 would still count.
    (if (or (> se 190) (> (+ (call-leaf v5a-max-exp q o d) (call-leaf v5a-dbits d)) 253)) (return 0))
    (let* ((sum f32 (call-leaf v5a-sum-abs q o d)) (es i64 (shr (f32->bits sum) 23))
           (p i64 (f64->bits (f64* (f32->f64 sum) (f32->f64 scale))))
           ;; sum |q| < 2^(es - 126), and that times |scale| < 2^(ep - 1022).
           (ep i64 (bit-and (shr p 52) 2047)) (a i64 (- 379 es)) (b i64 (- 1157 ep)) (m i64 (if (< a b) a b)))
      (return
        (cond
          ((< m 0) 0)
          ((> m 255) 255)
          (t m))))))

;; Returns the smallest value exponent for which a row that sees jn keys needs f64.
(def- v5a-value-limit ((jn i64)) -> i64
  (return (- 254 (call-leaf v5a-dbits jn))))

;; For each of the n keys from ko, stores the largest exponent of the keys up to it at 1280 of wb, and that of their
;; values at 1344. A row can then look up the keys that it sees, without an effect of those that a mask hides.
(def- v5a-key-exps ((wb (ptr u8 mut)) (k (ptr f32)) (v (ptr f32)) (ko i64) (n i64) (d i64)) -> i64 (attrs avx512)
  (let ((j i64 0) (ke i64 0) (ve i64 0))
    (while (< j n)
      (let ((x i64 (call-leaf v5a-max-exp k (+ ko (* j d)) d)) (y i64 (call-leaf v5a-max-exp v (+ ko (* j d)) d)))
        (if (> x ke) (set! ke x))
        (if (> y ve) (set! ve y))
        (ptr-put-u8! wb (+ 1280 j) ke)
        (ptr-put-u8! wb (+ 1344 j) ve))
      (set! j (+ j 1)))
    (return 0)))

;; ---- AVX-512: scores ----

;; Transposes keys [0, n) of k from ko into panels of 32: element i of key j goes to float
;; 32 * (d * (j / 32) + i) + j mod 32 of kp. Lanes at or past n keep old bits.
(def- v5a-pack ((kp (ptr f32 mut)) (k (ptr f32)) (ko i64) (n i64) (d i64)) -> i64
  (let ((j i64 0))
    (while (<= (+ j 4) n)
      (let* ((s i64 (+ ko (* j d))) (e i64 (+ s d)) (o i64 (+ (* (sar j 5) (* d 32)) (bit-and j 31))))
        (while (<= (+ s 4) e)
          (let* ((a v128 (load-v128-f32 k s)) (b v128 (load-v128-f32 k (+ s d)))
                 (c v128 (load-v128-f32 k (+ s (* d 2))))
                 (f v128 (load-v128-f32 k (+ s (* d 3)))) (t0 v128 (v128-unpacklo-f32 a b))
                 (t1 v128 (v128-unpackhi-f32 a b))
                 (t2 v128 (v128-unpacklo-f32 c f)) (t3 v128 (v128-unpackhi-f32 c f)))
            (put-v128-f32! kp o (v128-unpacklo-f64 t0 t2))
            (put-v128-f32! kp (+ o 32) (v128-unpackhi-f64 t0 t2))
            (put-v128-f32! kp (+ o 64) (v128-unpacklo-f64 t1 t3))
            (put-v128-f32! kp (+ o 96) (v128-unpackhi-f64 t1 t3)))
          (set! s (+ s 4))
          (set! o (+ o 128)))
        (while (< s e)
          (ptr-put-f32! kp o (ptr-load-f32 k s))
          (ptr-put-f32! kp (+ o 1) (ptr-load-f32 k (+ s d)))
          (ptr-put-f32! kp (+ o 2) (ptr-load-f32 k (+ s (* d 2))))
          (ptr-put-f32! kp (+ o 3) (ptr-load-f32 k (+ s (* d 3))))
          (set! s (+ s 1))
          (set! o (+ o 32))))
      (set! j (+ j 4)))
    (while (< j n)
      (let* ((s i64 (+ ko (* j d))) (e i64 (+ s d)) (o i64 (+ (* (sar j 5) (* d 32)) (bit-and j 31))))
        (while (< s e)
          (ptr-put-f32! kp o (ptr-load-f32 k s))
          (set! s (+ s 1))
          (set! o (+ o 32))))
      (set! j (+ j 1)))
    (return 0)))

;; Zeroes the lanes of keys n and up in the last panel of kp, which v5a-score4 loads too. They would hold old bits.
(def- v5a-pack-zero-tail ((kp (ptr f32 mut)) (n i64) (d i64)) -> i64 (attrs avx512)
  (let ((rem i64 (bit-and n 31)))
    (if (= rem 0) (return 0))
    (let* ((z f32x16 (v512-setzero-f32))
           (base i64 (* (sar n 5) (* d 32)))
           (m0 i64 (if (< rem 16) (bit-xor (- (shl 1 rem) 1) 65535) 0))
           (m1 i64 (if (< rem 16) 65535 (bit-xor (- (shl 1 (- rem 16)) 1) 65535)))
           (i i64 0))
      (while (< i d)
        (if (!= m0 0) (v512-mask-storeu-f32! m0 kp base z))
        (v512-mask-storeu-f32! m1 kp (+ base 16) z)
        (set! base (+ base 32))
        (set! i (+ i 1))))
    (return 0)))

;; Dot products of nr <= 4 queries from qo with np panels of 32 packed keys. Query r fills 32 * np floats of sb from
;; 64 * r. A missing query repeats the last one. Each block of 16 elements has its own sum, which then joins the total
;; in sb. One running sum would round d times and could lose every small product next to a large first one. Each query
;; has its own pointer, so one bounds check per block covers all four.
(def- v5a-score4 ((sb (ptr f32 mut)) (kp (ptr f32)) (q (ptr u32)) (qo i64) (d i64) (nr i64) (np i64)) -> i64
  (attrs avx512)
  (let* ((a i64 (+ (ptr-addr q) (* qo 4))) (b i64 (+ a (if (> nr 1) (* d 4) 0))) (c i64 (+ b (if (> nr 2) (* d 4) 0)))
         (p i64 0) (j i64 0))
    (let-mv ((q0 (ptr u32)) (q1 (ptr u32))) (call-leaf v5a-bits a b)
      (let-mv ((q2 (ptr u32)) (q3 (ptr u32))) (call-leaf v5a-bits c (+ c (if (> nr 3) (* d 4) 0)))
        (while (< p np)
          (let-mv ((to (ptr f32 mut)) (_t (ptr f32))) (call-leaf v5a-out-ptrs (+ (ptr-addr sb) (* p 128)) 0)
            (let ((i i64 0))
              (while (< i d)
                (let ((a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32)) (b0 f32x16 (v512-setzero-f32))
                      (b1 f32x16 (v512-setzero-f32)) (c0 f32x16 (v512-setzero-f32)) (c1 f32x16 (v512-setzero-f32))
                      (d0 f32x16 (v512-setzero-f32)) (d1 f32x16 (v512-setzero-f32))
                      (e i64 (if (< (- d i) 16) d (+ i 16))) (first i64 (if (= i 0) 1 0)))
                  (while (< i e)
                    (let ((k0 f32x16 (v512-loadu-f32 kp j)) (k1 f32x16 (v512-loadu-f32 kp (+ j 16))))
                      (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 q0 i)))))
                        (set! a0 (v512-fmadd-f32 r k0 a0))
                        (set! a1 (v512-fmadd-f32 r k1 a1)))
                      (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 q1 i)))))
                        (set! b0 (v512-fmadd-f32 r k0 b0))
                        (set! b1 (v512-fmadd-f32 r k1 b1)))
                      (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 q2 i)))))
                        (set! c0 (v512-fmadd-f32 r k0 c0))
                        (set! c1 (v512-fmadd-f32 r k1 c1)))
                      (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 q3 i)))))
                        (set! d0 (v512-fmadd-f32 r k0 d0))
                        (set! d1 (v512-fmadd-f32 r k1 d1))))
                    (set! i (+ i 1))
                    (set! j (+ j 32)))
                  (if (= first 0)
                    (progn
                      (set! a0 (v512-add-f32 a0 (v512-loadu-f32 to 0)))
                      (set! a1 (v512-add-f32 a1 (v512-loadu-f32 to 16)))
                      (set! b0 (v512-add-f32 b0 (v512-loadu-f32 to 64)))
                      (set! b1 (v512-add-f32 b1 (v512-loadu-f32 to 80)))
                      (set! c0 (v512-add-f32 c0 (v512-loadu-f32 to 128)))
                      (set! c1 (v512-add-f32 c1 (v512-loadu-f32 to 144)))
                      (set! d0 (v512-add-f32 d0 (v512-loadu-f32 to 192)))
                      (set! d1 (v512-add-f32 d1 (v512-loadu-f32 to 208)))))
                  (v512-storeu-f32! to 0 a0)
                  (v512-storeu-f32! to 16 a1)
                  (v512-storeu-f32! to 64 b0)
                  (v512-storeu-f32! to 80 b1)
                  (v512-storeu-f32! to 128 c0)
                  (v512-storeu-f32! to 144 c1)
                  (v512-storeu-f32! to 192 d0)
                  (v512-storeu-f32! to 208 d1)))))
          (set! p (+ p 1)))))
    (return 0)))

;; Dot products of the query at qo with n unpacked keys from ko, into the first n floats of sb.
(def- v5a-dots ((sb (ptr f32 mut)) (q (ptr f32)) (qo i64) (k (ptr f32)) (ko i64) (n i64) (d i64)) -> i64 (attrs avx512)
  (let ((j i64 0) (e i64 (bit-and d -16)) (km i64 (- (shl 1 (bit-and d 15)) 1)))
    (while (<= (+ j 4) n)
      (let* ((s0 i64 (+ ko (* j d))) (s1 i64 (+ s0 d)) (s2 i64 (+ s1 d)) (s3 i64 (+ s2 d)) (i i64 0)
             (a f32x16 (v512-setzero-f32)) (b f32x16 (v512-setzero-f32)) (c f32x16 (v512-setzero-f32))
             (f f32x16 (v512-setzero-f32)))
        (while (< i e)
          (let ((x f32x16 (v512-loadu-f32 q (+ qo i))))
            (set! a (v512-fmadd-f32 x (v512-loadu-f32 k (+ s0 i)) a))
            (set! b (v512-fmadd-f32 x (v512-loadu-f32 k (+ s1 i)) b))
            (set! c (v512-fmadd-f32 x (v512-loadu-f32 k (+ s2 i)) c))
            (set! f (v512-fmadd-f32 x (v512-loadu-f32 k (+ s3 i)) f)))
          (set! i (+ i 16)))
        (if (< e d)
          (let ((x f32x16 (v512-maskz-loadu-f32 km q (+ qo e))))
            (set! a (v512-fmadd-f32 x (v512-maskz-loadu-f32 km k (+ s0 e)) a))
            (set! b (v512-fmadd-f32 x (v512-maskz-loadu-f32 km k (+ s1 e)) b))
            (set! c (v512-fmadd-f32 x (v512-maskz-loadu-f32 km k (+ s2 e)) c))
            (set! f (v512-fmadd-f32 x (v512-maskz-loadu-f32 km k (+ s3 e)) f))))
        (ptr-put-f32! sb j (v512-reduce-add-f32 a))
        (ptr-put-f32! sb (+ j 1) (v512-reduce-add-f32 b))
        (ptr-put-f32! sb (+ j 2) (v512-reduce-add-f32 c))
        (ptr-put-f32! sb (+ j 3) (v512-reduce-add-f32 f)))
      (set! j (+ j 4)))
    (while (< j n)
      (let* ((s0 i64 (+ ko (* j d))) (i i64 0) (a f32x16 (v512-setzero-f32)))
        (while (< i e)
          (set! a (v512-fmadd-f32 (v512-loadu-f32 q (+ qo i)) (v512-loadu-f32 k (+ s0 i)) a))
          (set! i (+ i 16)))
        (if (< e d)
          (set! a (v512-fmadd-f32 (v512-maskz-loadu-f32 km q (+ qo e)) (v512-maskz-loadu-f32 km k (+ s0 e)) a)))
        (ptr-put-f32! sb j (v512-reduce-add-f32 a)))
      (set! j (+ j 1)))
    (return 0)))

;; ---- AVX-512: softmax step ----

;; Turns the n <= 64 dot products at so of sb into scores of row r: times scale, plus a bias row at bo unless bias is
;; NULL. Lanes past n become -inf. Returns the larger of m and the largest score, and 1 if the scores of the row so far
;; are more than 87 apart, else 0. f32 cannot hold the weights of such a row, whatever the order of its keys. Updates
;; the smallest score of the row.
(def- v5a-top ((sb (ptr f32 mut)) (r i64) (so i64) (n i64) (bias (ptr f32)) (bo i64) (m f32) (scale f32))
    -> (values f32 i64) (attrs avx512)
  (let ((i i64 0) (hb i64 (ptr-addr bias)) (vs f32x16 (v512-set1-f32 scale)) (hi f32x16 (v512-set1-f32 m))
        (lo f32x16 (v512-set1-f32 (ptr-load-f32 sb (+ 1152 r)))))
    (while (<= (+ i 16) n)
      (let ((x f32x16 (v512-mul-f32 (v512-loadu-f32 sb (+ so i)) vs)))
        (if (!= hb 0) (set! x (v512-add-f32 x (v512-loadu-f32 bias (+ bo i)))))
        (v512-storeu-f32! sb (+ so i) x)
        (set! hi (v512-max-f32 hi x))
        (set! lo (v512-min-f32 lo x)))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1)) (rest i64 (bit-xor k 65535))
             (x f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 k sb (+ so i)) vs)))
        (if (!= hb 0) (set! x (v512-add-f32 x (v512-maskz-loadu-f32 k bias (+ bo i)))))
        (set! lo (v512-min-f32 lo (v512-add-f32 x (v512-maskz-mov-f32 rest (v512-set1-f32 (bits->f32 2139095040))))))
        ;; A literal -inf, because a call would keep every vector of the loop above in memory.
        (set! x (v512-add-f32 x (v512-maskz-mov-f32 rest (v512-set1-f32 (bits->f32 -8388608)))))
        (v512-storeu-f32! sb (+ so i) x)
        (set! hi (v512-max-f32 hi x))))
    (let ((top f32 (v512-reduce-max-f32 hi)) (nlow f32 (v512-reduce-max-f32 (v512-sub-f32 (v512-setzero-f32) lo))))
      (ptr-put-f32! sb (+ 1152 r) (f32- 0.0 nlow))
      (return (values top (if (= (f32-gt (f32+ top nlow) 87.0) 1) 1 0))))))

;; Replaces the n scores x at so of sb by e^(x - m) and returns their sum. n is a multiple of 16. m is at least every
;; score and at most 87 above it, so the weights are normal f32 values in every rounding mode.
;; e^z = 2^k * e^r with k = round(z / ln 2) and |r| <= ln(2) / 2. e^r is a degree-5 minimax polynomial with relative
;; error 1.5e-7. The low 10 bits of z / ln 2 + 12288.5 are its fraction. Clearing them rounds down without an FP
;; operation, so the rounding mode moves k by one only next to a tie. k + 639 has k + 127 in its mantissa bits 14 to 21
;; and zeros in bits 22 and 23, so nine doublings leave the bits of 2^k.
(def- v5a-exps ((sb (ptr f32 mut)) (so i64) (n i64) (m f32)) -> f32 (attrs avx512)
  (let ((i i64 0) (sum f32x16 (v512-setzero-f32)) (vm f32x16 (v512-set1-f32 m))
        (half f32x16 (v512-set1-f32 12288.5)) (base f32x16 (v512-set1-f32 12288.0))
        (cl f32x16 (v512-set1-f32 1.44269504))
        (ln f32x16 (v512-set1-f32 -0.693147181)) (c3 f32x16 (v512-set1-f32 0.00836916547))
        (c2 f32x16 (v512-set1-f32 0.0419176295)) (c1 f32x16 (v512-set1-f32 0.166665226))
        (c0 f32x16 (v512-set1-f32 0.499989927)) (bias f32x16 (v512-set1-f32 639.0)))
    (while (< i n)
      (let* ((z f32x16 (v512-sub-f32 (v512-loadu-f32 sb (+ so i)) vm))
             ;; -1024 is no variable, because one more would leave a vector of this loop in memory.
             (kb i32x16 (v512-and-i512 (v512-set1-i32 -1024) (v512-cast-f32->i512 (v512-fmadd-f32 z cl half))))
             (kf f32x16 (v512-sub-f32 (v512-cast-i512->f32 kb) base)) (r f32x16 (v512-fmadd-f32 kf ln z))
             (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 (v512-fmadd-f32 r c3 c2) r c1) r c0))
             (q i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias))))
        (set! p (v512-fmadd-f32 p (v512-mul-f32 r r) r))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (set! q (v512-add-i32 q q))
        (let* ((w f32x16 (v512-cast-i512->f32 q)) (e f32x16 (v512-fmadd-f32 p w w)))
          (v512-storeu-f32! sb (+ so i) e)
          (set! sum (v512-add-f32 sum e))))
      (set! i (+ i 16)))
    (return (v512-reduce-add-f32 sum))))

;; v5a-exps for any n up to 64. Lanes past n take the score m, so their z is 0 and cannot raise a flag in any rounding
;; mode. Their weights then become +0.
(def- v5a-weights ((sb (ptr f32 mut)) (so i64) (n i64) (m f32)) -> f32 (attrs avx512)
  (let ((sum f32 (call-leaf v5a-exps sb so (bit-and n -16) m)) (at i64 (+ so (bit-and n -16)))
        (live i64 (- (shl 1 (bit-and n 15)) 1)))
    (if (= live 0) (return sum))
    (v512-storeu-f32! sb at (v512-add-f32 (v512-maskz-loadu-f32 live sb at)
                                          (v512-maskz-mov-f32 (bit-xor live 65535) (v512-set1-f32 m))))
    (call-leaf v5a-exps sb at 16 m)
    (let ((w f32x16 (v512-maskz-loadu-f32 live sb at)))
      (v512-storeu-f32! sb at w)
      (return (f32+ sum (v512-reduce-add-f32 w))))))

;; ---- AVX-512: weighted sums of values ----

;; Columns c to d - 1 of v5a-acc4, at most 32.
(def- v5a-acc4-tail ((sb (ptr u32)) (out (ptr f32 mut)) (oo i64) (v (ptr f32)) (vo i64) (n i64) (d i64) (c i64)) -> i64
  (attrs avx512)
  (let ((o1 i64 (+ oo d)) (o2 i64 (+ oo (* d 2))) (o3 i64 (+ oo (* d 3))))
    (let* ((w i64 (- d c)) (k0 i64 (if (< w 16) (- (shl 1 w) 1) 65535))
           (k1 i64 (if (< w 32) (if (> w 16) (- (shl 1 (- w 16)) 1) 0) 65535)) (g i64 (if (> w 16) 16 0))
           (h i64 (+ c g))
           (a0 f32x16 (v512-maskz-loadu-f32 k0 out (+ oo c))) (a1 f32x16 (v512-maskz-loadu-f32 k1 out (+ oo h)))
           (b0 f32x16 (v512-maskz-loadu-f32 k0 out (+ o1 c))) (b1 f32x16 (v512-maskz-loadu-f32 k1 out (+ o1 h)))
           (c0 f32x16 (v512-maskz-loadu-f32 k0 out (+ o2 c))) (c1 f32x16 (v512-maskz-loadu-f32 k1 out (+ o2 h)))
           (d0 f32x16 (v512-maskz-loadu-f32 k0 out (+ o3 c))) (d1 f32x16 (v512-maskz-loadu-f32 k1 out (+ o3 h)))
           (j i64 0) (s i64 (+ vo c)))
      (while (< j n)
        (let ((v0 f32x16 (v512-maskz-loadu-f32 k0 v s)) (v1 f32x16 (v512-maskz-loadu-f32 k1 v (+ s g))))
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb j)))))
            (set! a0 (v512-fmadd-f32 r v0 a0))
            (set! a1 (v512-fmadd-f32 r v1 a1)))
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 64))))))
            (set! b0 (v512-fmadd-f32 r v0 b0))
            (set! b1 (v512-fmadd-f32 r v1 b1)))
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 128))))))
            (set! c0 (v512-fmadd-f32 r v0 c0))
            (set! c1 (v512-fmadd-f32 r v1 c1)))
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 192))))))
            (set! d0 (v512-fmadd-f32 r v0 d0))
            (set! d1 (v512-fmadd-f32 r v1 d1))))
        (set! s (+ s d))
        (set! j (+ j 1)))
      (v512-mask-storeu-f32! k0 out (+ oo c) a0)
      (v512-mask-storeu-f32! k0 out (+ o1 c) b0)
      (v512-mask-storeu-f32! k0 out (+ o2 c) c0)
      (v512-mask-storeu-f32! k0 out (+ o3 c) d0)
      (v512-mask-storeu-f32! k1 out (+ oo h) a1)
      (v512-mask-storeu-f32! k1 out (+ o1 h) b1)
      (v512-mask-storeu-f32! k1 out (+ o2 h) c1)
      (v512-mask-storeu-f32! k1 out (+ o3 h) d1))
    (return 0)))

;; Adds weights * values to 4 output rows of d from oo, over n keys from vo. Row r has its weights at float 64 * r of
;; sb.
(def- v5a-acc4 ((sb (ptr u32)) (out (ptr f32 mut)) (oo i64) (v (ptr f32)) (vo i64) (n i64) (d i64)) -> i64
  (attrs avx512)
  (let ((c i64 0) (o1 i64 (+ oo d)) (o2 i64 (+ oo (* d 2))) (o3 i64 (+ oo (* d 3))))
    (while (<= (+ c 32) d)
      (let* ((a0 f32x16 (v512-loadu-f32 out (+ oo c))) (a1 f32x16 (v512-loadu-f32 out (+ oo (+ c 16))))
             (b0 f32x16 (v512-loadu-f32 out (+ o1 c))) (b1 f32x16 (v512-loadu-f32 out (+ o1 (+ c 16))))
             (c0 f32x16 (v512-loadu-f32 out (+ o2 c))) (c1 f32x16 (v512-loadu-f32 out (+ o2 (+ c 16))))
             (d0 f32x16 (v512-loadu-f32 out (+ o3 c))) (d1 f32x16 (v512-loadu-f32 out (+ o3 (+ c 16))))
             (j i64 0) (s i64 (+ vo c)))
        (while (< j n)
          (let ((v0 f32x16 (v512-loadu-f32 v s)) (v1 f32x16 (v512-loadu-f32 v (+ s 16))))
            (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb j)))))
              (set! a0 (v512-fmadd-f32 r v0 a0))
              (set! a1 (v512-fmadd-f32 r v1 a1)))
            (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 64))))))
              (set! b0 (v512-fmadd-f32 r v0 b0))
              (set! b1 (v512-fmadd-f32 r v1 b1)))
            (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 128))))))
              (set! c0 (v512-fmadd-f32 r v0 c0))
              (set! c1 (v512-fmadd-f32 r v1 c1)))
            (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ j 192))))))
              (set! d0 (v512-fmadd-f32 r v0 d0))
              (set! d1 (v512-fmadd-f32 r v1 d1))))
          (set! s (+ s d))
          (set! j (+ j 1)))
        (v512-storeu-f32! out (+ oo c) a0)
        (v512-storeu-f32! out (+ o1 c) b0)
        (v512-storeu-f32! out (+ o2 c) c0)
        (v512-storeu-f32! out (+ o3 c) d0)
        (v512-storeu-f32! out (+ oo (+ c 16)) a1)
        (v512-storeu-f32! out (+ o1 (+ c 16)) b1)
        (v512-storeu-f32! out (+ o2 (+ c 16)) c1)
        (v512-storeu-f32! out (+ o3 (+ c 16)) d1))
      (set! c (+ c 32)))
    (if (< c d) (call-leaf v5a-acc4-tail sb out oo v vo n d c))
    (return 0)))

;; Adds weights * values to one output row of d at oo, over n keys from vo with weights from so of sb.
(def- v5a-acc1 ((sb (ptr u32)) (so i64) (out (ptr f32 mut)) (oo i64) (v (ptr f32)) (vo i64) (n i64) (d i64)) -> i64
  (attrs avx512)
  (let ((c i64 0))
    (while (<= (+ c 64) d)
      (let ((a f32x16 (v512-loadu-f32 out (+ oo c))) (b f32x16 (v512-loadu-f32 out (+ oo (+ c 16))))
            (e f32x16 (v512-loadu-f32 out (+ oo (+ c 32)))) (f f32x16 (v512-loadu-f32 out (+ oo (+ c 48))))
            (j i64 0) (s i64 (+ vo c)))
        (while (< j n)
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ so j))))))
            (set! a (v512-fmadd-f32 r (v512-loadu-f32 v s) a))
            (set! b (v512-fmadd-f32 r (v512-loadu-f32 v (+ s 16)) b))
            (set! e (v512-fmadd-f32 r (v512-loadu-f32 v (+ s 32)) e))
            (set! f (v512-fmadd-f32 r (v512-loadu-f32 v (+ s 48)) f)))
          (set! s (+ s d))
          (set! j (+ j 1)))
        (v512-storeu-f32! out (+ oo c) a)
        (v512-storeu-f32! out (+ oo (+ c 16)) b)
        (v512-storeu-f32! out (+ oo (+ c 32)) e)
        (v512-storeu-f32! out (+ oo (+ c 48)) f))
      (set! c (+ c 64)))
    (while (< c d)
      (let* ((k i64 (if (< (- d c) 16) (- (shl 1 (- d c)) 1) 65535)) (a f32x16 (v512-maskz-loadu-f32 k out (+ oo c)))
             (j i64 0) (s i64 (+ vo c)))
        (while (< j n)
          (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 sb (+ so j))))))
            (set! a (v512-fmadd-f32 r (v512-maskz-loadu-f32 k v s) a)))
          (set! s (+ s d))
          (set! j (+ j 1)))
        (v512-mask-storeu-f32! k out (+ oo c) a))
      (set! c (+ c 16)))
    (return 0)))

;; x[o + i] = x[o + i] * a for n elements.
(def- v5a-scale ((x (ptr f32 mut)) (o i64) (n i64) (a f32)) -> i64 (attrs avx512)
  (let ((i i64 0) (va f32x16 (v512-set1-f32 a)))
    (while (< i n)
      (let ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535)))
        (v512-mask-storeu-f32! k x (+ o i) (v512-mul-f32 (v512-maskz-loadu-f32 k x (+ o i)) va)))
      (set! i (+ i 16)))
    (return 0)))

;; v5a-fill for long arrays.
(def- v5a-fill-wide ((x (ptr f32 mut)) (o i64) (n i64) (v f32)) -> i64 (attrs avx512)
  (let ((i i64 0) (e i64 (bit-and n -16)) (vv f32x16 (v512-set1-f32 v)))
    (while (< i e)
      (v512-storeu-f32! x (+ o i) vv)
      (set! i (+ i 16)))
    (if (< e n) (v512-mask-storeu-f32! (- (shl 1 (- n e)) 1) x (+ o e) vv))
    (return 0)))

;; ---- AVX-512: rows ----

;; Adds a tile of n keys to row r: turns its dot products at so of ws into weights and scales the row at oo and its
;; weight sum down if the largest score grew. If the scores are too far apart, it marks the row for f64, and its weights
;; become 0.
(def- v5a-absorb ((ws (ptr f32 mut)) (sums (ptr f64 mut)) (r i64) (so i64) (n i64) (bias (ptr f32)) (bo i64)
                  (out (ptr f32 mut)) (oo i64) (d i64) (scale f32)) -> i64 (attrs avx512)
  (let ((l f64 (ptr-load-f64 sums r)) (m f32 (ptr-load-f32 ws (+ 384 r))))
    (let-mv ((top f32) (bad i64)) (call-leaf v5a-top ws r so n bias bo m scale)
      (if (= bad 1)
        (progn
          (call-leaf v5a-fill ws so n 0.0)
          (ptr-put-f64! sums r (call-leaf v5a-f64-qnan))
          (return 0)))
      ;; Before the first tile, m is -inf and l is 0.
      (if (and (= (f32-gt top m) 1) (= (f64-gt l 0.0) 1))
        (let ((a f32 (f64->f32 (call-leaf v5a-exp (f64- (f32->f64 m) (f32->f64 top))))))
          (call-leaf v5a-scale out oo d a)
          (set! l (f64* l (f32->f64 a)))))
      (set! l (f64+ l (f32->f64 (if (= (bit-and n 15) 0) (call-leaf v5a-exps ws so n top)
                                  (call-leaf v5a-weights ws so n top)))))
      (ptr-put-f32! ws (+ 384 r) top)
      (ptr-put-f64! sums r l)
      (return 0))))

;; Divides the output row at o by its weight sum l. A row without weights, or marked by a NaN sum, runs in f64. The
;; other arguments are those of v5a-row-f64.
(def- v5a-finish ((ws i64) (out (ptr f32 mut)) (q (ptr f32)) (o i64) (k (ptr f32)) (v (ptr f32)) (bias (ptr f32))
                  (bo i64) (bt (ptr u32)) (bs i64) (stride i64) (d i64) (jn i64) (scale f32) (l f64)) -> i64
  (attrs avx512)
  (if (= (call-leaf v5a-f64-nan-p l) 0)
    (if (= (f64-gt l 0.0) 1)
      (progn (call-leaf v5a-scale out o d (f64->f32 (f64/ 1.0 l))) (return 0))))
  (call-leaf v5a-row-f64 ws out q o k v bias bo bt bs stride d jn scale)
  (return 0))

;; Returns 1 if any of nr rows from row r of a block is marked for f64.
(def- v5a-marked ((sums (ptr f64 mut)) (r i64) (nr i64)) -> i64
  (let ((u i64 0) (bad i64 0))
    (while (< u nr)
      (set! bad (bit-or bad (call-leaf v5a-f64-nan-p (ptr-load-f64 sums (+ r u)))))
      (set! u (+ u 1)))
    (return bad)))

;; Returns the first of rows [r, r1) that still needs f32 arithmetic: it is not marked for f64 and sees key j. A row
;; that no longer needs it never does again, so the search can go on from the last result. r0 starts the block.
(def- v5a-next-f32 ((sums (ptr f64 mut)) (r i64) (r0 i64) (r1 i64) (sq i64) (off i64) (sk i64) (j i64)) -> i64
  (while (and (< r r1)
           (or (= (call-leaf v5a-f64-nan-p (ptr-load-f64 sums (- r r0))) 1)
             (and (< off 2147483648) (<= (call-leaf v5a-seen (mod r sq) off sk) j))))
    (set! r (+ r 1)))
  (return r))

;; Clears the state and output of rows [r0, r1), marks those that see a bias of 2^8 or more or need f64 for every key,
;; stores the key limits, and returns the smallest limit of an unmarked row. The bias arguments are those of v5a-group.
(def- v5a-begin ((sb (ptr f32 mut)) (sums (ptr f64 mut)) (wb (ptr u8 mut)) (out (ptr f32 mut)) (q (ptr f32)) (r0 i64)
                 (r1 i64) (d i64) (scale f32) (bias (ptr f32)) (ldb i64) (sq i64) (off i64) (sk i64)) -> i64
  (attrs avx512)
  (let ((r i64 r0) (low i64 255))
    (call-leaf v5a-fill-wide out (* r0 d) (* (- r1 r0) d) 0.0)
    (call-leaf v5a-fill-wide sb 384 (- r1 r0) (call-leaf v5a-f32-ninf))
    (call-leaf v5a-fill-wide sb 1152 (- r1 r0) (bits->f32 2139095040))
    (while (< r r1)
      (let ((x i64 (call-leaf v5a-key-limit q (* r d) d scale)) (i i64 (mod r sq)) (be i64 0))
        (if (and (!= (ptr-addr bias) 0) (> x 0))
          (set! be (call-leaf v5a-max-exp bias (* i ldb) (call-leaf v5a-seen i off sk))))
        (ptr-put-u8! wb (+ 1024 (- r r0)) x)
        ;; Exponent 135 is 2^8. NaN and infinities have 255.
        (if (or (>= be 135) (= x 0))
          (ptr-put-f64! sums (- r r0) (call-leaf v5a-f64-qnan))
          (progn
            (ptr-put-f64! sums (- r r0) 0.0)
            (if (< x low) (set! low x)))))
      (set! r (+ r 1)))
    (return low)))

;; Decides unmarked row r of a block, which sees `seen` keys and c > 0 keys of a tile whose exponents are stored.
;; Returns 1 if the row runs in f64, and marks it.
(def- v5a-risky ((wb (ptr u8 mut)) (sums (ptr f64 mut)) (r i64) (c i64) (seen i64)) -> i64
  (if (and (< (ptr-load-u8 wb (+ 1279 c)) (ptr-load-u8 wb (+ 1024 r)))
        (< (ptr-load-u8 wb (+ 1343 c)) (call-leaf v5a-value-limit seen)))
    (return 0))
  (ptr-put-f64! sums r (call-leaf v5a-f64-qnan))
  (return 1))

;; Adds a tile of n keys from ko, the first of which is key j, to the rows [r, r + nr) whose dot products are in ws.
;; Four rows share the keys that the first one sees. The later rows then add their own. So every row adds its keys
;; in order, and its bytes do not depend on which rows are its neighbors.
(def- v5a-apply ((ws i64) (out (ptr f32 mut)) (v (ptr f32)) (ko i64) (bias (ptr f32)) (ldb i64) (r i64) (r0 i64)
                 (nr i64) (i i64) (j i64) (n i64) (d i64) (off i64) (sk i64) (scale f32)) -> i64
  (attrs avx512)
  (let-mv ((sums (ptr f64 mut)) (sb (ptr f32 mut))) (call-leaf v5a-ws-ptrs (+ ws 2560) ws)
    (let-mv ((wb (ptr u32)) (_z i64)) (call-leaf v5a-u32-ptr ws)
      (let* ((u i64 0) (c i64 (- (call-leaf v5a-seen i off sk) j))
             (joint i64 (if (and (= nr 4) (> c 0)) (if (< c n) c n) 0)))
        (while (< u nr)
          (set! c (- (call-leaf v5a-seen (+ i u) off sk) j))
          (if (> c 0)
            (call-leaf v5a-absorb sb sums (- (+ r u) r0) (* u 64) (if (< c n) c n) bias (+ (* (+ i u) ldb) j) out
                       (* (+ r u) d) d scale))
          (set! u (+ u 1)))
        (if (> joint 0) (call-leaf v5a-acc4 wb out (* r d) v ko joint d))
        (set! u 0)
        (while (< u nr)
          (set! c (- (call-leaf v5a-seen (+ i u) off sk) j))
          (if (> c n) (set! c n))
          (if (> c joint)
            (call-leaf v5a-acc1 wb (+ (* u 64) joint) out (* (+ r u) d) v (+ ko (* joint d)) (- c joint) d))
          (set! u (+ u 1)))
        (return 0)))))

;; All query rows that share one KV head: `rows` rows of d from out and q, where row r is query r mod sq. k and v point
;; at the head, and a table gives its key segments (see v5a-key). ws is aligned.
(def- v5a-group ((ws i64) (out (ptr f32 mut)) (q (ptr f32)) (k (ptr f32)) (v (ptr f32)) (bias (ptr f32)) (ldb i64)
                 (bt (ptr u32)) (bs i64) (stride i64) (rows i64) (sq i64) (sk i64) (d i64) (off i64) (scale f32)) -> i64
  (attrs avx512)
  (let-mv ((sums (ptr f64 mut)) (sb (ptr f32 mut))) (call-leaf v5a-ws-ptrs (+ ws 2560) ws)
    (let-mv ((kp (ptr f32 mut)) (_q (ptr f32))) (call-leaf v5a-out-ptrs (+ ws (* 4 (call-leaf v5a-pack-at d))) ws)
      (let-mv ((_wb (ptr u32)) (qb (ptr u32))) (call-leaf v5a-bits ws (ptr-addr q))
        (let-mv ((_i (ptr i64)) (xb (ptr u8 mut))) (call-leaf v5a-i64-ptr ws)
          (let* ((cap i64 (call-leaf v5a-pack-keys d))
                 (pack i64 (if (and (>= rows 8) (> cap 0) (= (ptr-addr bt) 0)) 1 0)) (r0 i64 0))
            (if (= pack 0) (set! cap 64))
            (while (< r0 rows)
              (let* ((r1 i64 (if (< (- rows r0) 256) rows (+ r0 256))) (r i64 r0) (j i64 0) (last i64 (- sq 1))
                     (low i64 (call-leaf v5a-begin sb sums xb out q r0 r1 d scale bias ldb sq off sk))
                     (live i64 (call-leaf v5a-next-f32 sums r0 r0 r1 sq off sk 0)))
                ;; The last row sees the most keys, unless an earlier one ends a head.
                (if (= (/ r0 sq) (/ (- r1 1) sq)) (set! last (mod (- r1 1) sq)))
                (let* ((jn i64 (call-leaf v5a-seen last off sk)) (vlow i64 (call-leaf v5a-value-limit jn)))
                  ;; Once every row is done or marked for f64, the other tiles are not even checked.
                  (while (and (< j jn) (< live r1))
                    (let* ((n i64 (call-leaf v5a-tile j jn bs cap)) (ko i64 (call-leaf v5a-key bt bs stride d j))
                           (held i64 0) (ke i64 (call-leaf v5a-max-exp k ko (* n d)))
                           (ve i64 (call-leaf v5a-max-exp v ko (* n d)))
                           (slow i64 (if (and (< ke low) (< ve vlow)) 0 1)))
                      ;; If a tile breaks the limit of any row, each row decides alone, by the keys that it sees, and
                      ;; the packed tile holds only those. If the first query sees the whole tile, all of them do, and
                      ;; only the entries of the last key count.
                      (if (= slow 1)
                        (if (>= (call-leaf v5a-seen 0 off sk) (+ j n))
                          (progn
                            (ptr-put-u8! xb (+ 1279 n) ke)
                            (ptr-put-u8! xb (+ 1343 n) ve))
                          (call-leaf v5a-key-exps xb k v ko n d)))
                      (set! r r0)
                      (while (< r r1)
                        (let* ((i i64 (mod r sq)) (nr i64 (if (< (- r1 r) (- sq i)) (- r1 r) (- sq i)))
                               (nr i64 (if (or (= pack 0) (= slow 1)) 1 (if (< nr 4) nr 4)))
                               ;; Marked rows take no f32 arithmetic, so their neighbors go one at a time.
                               (some i64 (call-leaf v5a-marked sums (- r r0) nr)) (nr i64 (if (= some 1) 1 nr))
                               (seen i64 (call-leaf v5a-seen (- (+ i nr) 1) off sk)) (c i64 (- seen j))
                               (c i64 (if (< c n) c n)) (want i64 (if (= slow 1) c n))
                               (skip i64 (if (> c 0) some 1)))
                          (if (and (= some 1) (> c 0)) (set! skip (call-leaf v5a-marked sums (- r r0) 1)))
                          (if (and (= slow 1) (= skip 0)) (set! skip (call-leaf v5a-risky xb sums (- r r0) c seen)))
                          (if (= skip 0)
                            (progn
                              (if (and (= pack 1) (!= held want))
                                (progn
                                  (set! held want)
                                  (call-leaf v5a-pack kp k ko held d)
                                  (call-leaf v5a-pack-zero-tail kp held d)))
                              (if (= pack 1)
                                (call-leaf v5a-score4 sb kp qb (* r d) d nr (sar (+ c 31) 5))
                                (call-leaf v5a-dots sb q (* r d) k ko c d))
                              (call-leaf v5a-apply ws out v ko bias ldb r r0 nr i j n d off sk scale)))
                          (set! r (+ r nr))))
                      (set! j (+ j n))
                      (if (< j jn) (set! live (call-leaf v5a-next-f32 sums live r0 r1 sq off sk j))))))
                (set! r r0)
                (while (< r r1)
                  (call-leaf v5a-finish ws out q (* r d) k v bias (* (mod r sq) ldb) bt bs stride d
                             (call-leaf v5a-seen (mod r sq) off sk) scale (ptr-load-f64 sums (- r r0)))
                  (set! r (+ r 1)))
                (set! r0 r1)))
            (return 0)))))))

;; ---- Entry points ----

;; v5a-group in f64.
(def- v5a-group-f64 ((ws i64) (out (ptr f32 mut)) (q (ptr f32)) (k (ptr f32)) (v (ptr f32)) (bias (ptr f32)) (ldb i64)
                     (bt (ptr u32)) (bs i64) (stride i64) (rows i64) (sq i64) (sk i64) (d i64) (off i64) (scale f32))
    -> i64
  (let ((r i64 0))
    (while (< r rows)
      (let ((i i64 (mod r sq)))
        (call-leaf v5a-row-f64 ws out q (* r d) k v bias (* i ldb) bt bs stride d (call-leaf v5a-seen i off sk) scale))
      (set! r (+ r 1)))
    (return 0)))

;; Runs one group on the best path for this CPU. The operands are addresses.
(def- v5a-run ((ws i64) (outa i64) (qa i64) (ka i64) (va i64) (bias (ptr f32)) (ldb i64) (bt (ptr u32)) (bs i64)
               (stride i64) (rows i64) (sq i64) (sk i64) (d i64) (off i64) (scale f32)) -> i64
  (let-mv ((out (ptr f32 mut)) (q (ptr f32))) (call-leaf v5a-out-ptrs outa qa)
    (let-mv ((k (ptr f32)) (v (ptr f32))) (call-leaf v5a-ptrs ka va)
      (if (cpu-has-avx512)
        (return (call-leaf v5a-group ws out q k v bias ldb bt bs stride rows sq sk d off scale)))
      (return (call-leaf v5a-group-f64 ws out q k v bias ldb bt bs stride rows sq sk d off scale)))))

;; Returns 1 if h query heads can share hkv KV heads evenly.
(def- v5a-heads-ok ((h i64) (hkv i64)) -> i64
  (if (or (< h 0) (< hkv 0)) (return 0))
  (if (= h 0) (return 1))
  (if (= hkv 0) (return 0))
  (return (if (= (mod h hkv) 0) 1 0)))

;; out = softmax(scale * q k^T + bias) v for b batches: out and q are [b, h, sq, d], k and v are [b, hkv, sk, d], and
;; query head i uses KV head i / (h / hkv). causal = 1 lets query i see keys 0 to i + sk - sq, so the last query sees
;; all keys. bias is NULL or one [sq, sk] array with row stride ldb >= sk, used for every head; pass one head per call
;; for a bias per head.
;; Threads can split the batches or heads, or the queries of one head: rows [i0, i1) of a causal head are the call with
;; sq = i1 - i0 queries from row i0, a bias from row i0, and the first sk' = i1 + sk - sq keys if that is not negative.
(def v512_sdpa_fwd_f32 ((out (ptr f32 mut)) (q (ptr f32)) (k (ptr f32)) (v (ptr f32)) (bias (ptr f32)) (ldb i64) (b i64)
                        (h i64) (hkv i64) (sq i64) (sk i64) (d i64) (causal i64) (scale f32) (ws (ptr f32 mut))
                        (wlen i64)) -> i64
  (let ((on i64 (call-leaf v5a-bytes b h sq d)) (kn i64 (call-leaf v5a-bytes b hkv sk d)) (o i64 (ptr-addr out))
        (w i64 (ptr-addr ws)) (wn i64 (call-leaf v512_attn_ws_len d)) (bn i64 0) (g i64 0))
    (if (or (= o 0) (= (ptr-addr q) 0) (= (ptr-addr k) 0) (= (ptr-addr v) 0) (= w 0) (< on 0) (< kn 0) (< wlen wn)
          (> wlen 288230376151711744) (u> causal 1) (u> ldb 1073741824) (= (call-leaf v5a-heads-ok h hkv) 0))
      (return -1))
    ;; The bias ends after element sk of its last row. sq and ldb are at most 2^30, so the product fits. A bias without
    ;; elements has no stride or size to check, and overlaps nothing.
    (if (and (!= (ptr-addr bias) 0) (> b 0) (> h 0) (> sq 0) (> sk 0))
      (progn
        (set! bn (+ (* (- sq 1) ldb) sk))
        (if (or (< ldb sk) (> bn 288230376151711744)) (return -1))
        (set! bn (* bn 4))))
    ;; The whole workspace of the caller must be apart, not only the part that this width needs.
    (set! wn (* wlen 4))
    (if (or (= (call-leaf v5a-apart o on w wn (ptr-addr q) on) 0)
          (= (call-leaf v5a-apart o on w wn (ptr-addr k) kn) 0)
          (= (call-leaf v5a-apart o on w wn (ptr-addr v) kn) 0)
          (= (call-leaf v5a-apart o on w wn (ptr-addr bias) bn) 0))
      (return -1))
    (if (= on 0) (return 0))
    (let-mv ((bt (ptr u32)) (_z i64)) (call-leaf v5a-no-table)
      (let* ((rows i64 (* (/ h hkv) sq)) (step i64 (* (* rows d) 4)) (kstep i64 (* (* sk d) 4)))
        (while (< g (* b hkv))
          (call-leaf v5a-run (bit-and (+ w 63) -64) (+ o (* g step)) (+ (ptr-addr q) (* g step))
                     (+ (ptr-addr k) (* g kstep)) (+ (ptr-addr v) (* g kstep)) bias ldb bt 2147483648 0 rows sq sk d
                     (if (= causal 1) (- sk sq) 2147483648) scale)
          (set! g (+ g 1)))))
    (return 0)))

;; Returns 1 if the n entries of a block table are all below nb.
(def- v5a-table-ok ((bt (ptr u32)) (n i64) (nb i64)) -> i64
  (let ((i i64 0) (top i64 -1))
    (while (< i n)
      (let ((x i64 (ptr-load-u32 bt i)))
        (if (> x top) (set! top x)))
      (set! i (+ i 1)))
    (return (if (< top nb) 1 0))))

;; One decode step for query heads [h0, h1) of h: out[i] = softmax(scale * q[i] k^T) v over `len` cached keys, with out
;; and q [h, d]. kpool and vpool are [nb, hkv, bs, d], and block bt[j / bs] holds key j in slot j mod bs. bt has
;; ceil(len / bs) i32 entries in [0, nb). Threads can split the heads.
(def v512_paged_kv_decode_f32 ((out (ptr f32 mut)) (q (ptr f32)) (kpool (ptr f32)) (vpool (ptr f32)) (bt (ptr u32))
                               (h i64) (hkv i64) (h0 i64) (h1 i64) (d i64) (bs i64) (nb i64) (len i64) (scale f32)
                               (ws (ptr f32 mut)) (wlen i64)) -> i64
  (let ((hn i64 (call-leaf v5a-bytes 1 1 h d)) (pn i64 (call-leaf v5a-bytes nb hkv bs d)) (w i64 (ptr-addr ws))
        (wn i64 (call-leaf v512_attn_ws_len d)) (i i64 h0))
    (if (or (= (ptr-addr out) 0) (= (ptr-addr q) 0) (= (ptr-addr kpool) 0) (= (ptr-addr vpool) 0) (= (ptr-addr bt) 0)
          (= w 0) (< hn 0) (< pn 0) (< wlen wn) (> wlen 288230376151711744) (< bs 1)
          (u> len 1073741824) (< h0 0) (< h1 h0) (> h1 h) (= (call-leaf v5a-heads-ok h hkv) 0))
      (return -1))
    (let* ((at i64 (* (* h0 d) 4)) (o i64 (+ (ptr-addr out) at)) (qa i64 (+ (ptr-addr q) at))
           (on i64 (* (* (- h1 h0) d) 4))
           (blocks i64 (/ (+ len (- bs 1)) bs)))
      (set! wn (* wlen 4))
      (if (or (= (call-leaf v5a-table-ok bt blocks nb) 0)
            (= (call-leaf v5a-apart (ptr-addr out) hn w wn (ptr-addr q) hn) 0)
            (= (call-leaf v5a-apart (ptr-addr out) hn w wn (ptr-addr kpool) pn) 0)
            (= (call-leaf v5a-apart (ptr-addr out) hn w wn (ptr-addr vpool) pn) 0)
            (= (call-leaf v5a-apart (ptr-addr out) hn w wn (ptr-addr bt) (* blocks 4)) 0))
        (return -1))
      (if (= on 0) (return 0))
      (let-mv ((none (ptr f32)) (_z (ptr f32))) (call-leaf v5a-ptrs 0 0)
        (let ((ratio i64 (/ h hkv)))
          (while (< i h1)
            (let* ((kv i64 (/ i ratio)) (e i64 (* (+ kv 1) ratio)) (e i64 (if (< e h1) e h1))
                   (s i64 (* (* (- i h0) d) 4))
                   (ks i64 (* (* (* kv bs) d) 4)))
              (call-leaf v5a-run (bit-and (+ w 63) -64) (+ o s) (+ qa s) (+ (ptr-addr kpool) ks) (+ (ptr-addr vpool) ks)
                         none 0 bt bs (* (* hkv bs) d) (- e i) 1 len d 2147483648 scale)
              (set! i e))))))
    (return 0)))
