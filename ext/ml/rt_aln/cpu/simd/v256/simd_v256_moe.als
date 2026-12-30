;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_moe.als -- AVX2 + FMA3 Mixture-of-Experts kernels of the CPU runtime
;;;
;;; Freestanding Typed Alien-S twin of simd_v512_moe.als with 8-lane f32x8 vectors: no allocation, no libc and no
;;; undefined symbols on x86-64-linux or x86-64-none. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_moe.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --ir-verify-bin build/alien-ir-verify --out-obj simd_v256_moe.o
;;;
;;; Exports (f32 buffers are (base, element count) pairs; u32 tables take base pointers with no count; counts are i64):
;;;   v256_moe_init                    probe the CPU for caller-supplied off (off != 0 selects scalar; does not read env)
;;;   v256_moe_has_avx2                1 when the AVX2 path is live, else 0
;;;   v256_moe_check_overlap           -1 when a byte range wraps past 2^64, 1 when two ranges share a byte, else 0
;;;   v256_moe_gather_rows_f32         dst[t] = src[idx[t]] over D lanes, rows strided
;;;   v256_moe_weighted_combine_f32    out[t] = sum_k w[t,k] * expert_out[slot[t,k]] over D lanes
;;;   v256_moe_router_topk_softmax_f32 softmax per token, lowest-index top-K, optional renorm
;;;
;;; Dispatch: the host calls v256_moe_init before dispatch, passing off != 0 to select scalar (for example when
;;; the caller sees a non-empty ALIEN_NO_AVX2; init does not read the environment itself), and off = 0 on bare metal. The probe needs AVX2, FMA, F16C and enabled YMM
;;; state. The scalar path runs until init is called, on CPUs without those features, and for rows narrower than 8
;;; lanes. The only writable state is the compiler's 8-byte CPU word. No kernel here uses an F16C instruction.
;;;
;;; Status: 0 on success, empty work included. -1 before any write when a base is null, a dimension or stride is
;;; negative or above 2^30, a stride is below D, a declared count is negative, too short, above 2^62 - 1 or wraps the
;;; address space, K > E, renorm < 0, an idx or slot entry is outside [0, E), rows * (K + E) is above 2^60, or the
;;; elements an output touches overlap those of another operand (tmp overlap checks only the touched
;;; rows * (K + E) words; all tmp_len words are still validated for address wrap). Gather accepts dst == src only for idx[t] == t with
;;; ldst == lds. All checks run before the empty early return.
;;;
;;; Gather copies bits, NaN payloads included.
;;; Combine accumulates in f32: FMA in full vectors, multiply then add in the scalar tail and the scalar path, so the
;;; two paths can differ in the last bits. Lanes that end as Inf or NaN are recomputed as an f64 sum of exact products
;;; and rounded once to f32; finite lanes keep their f32 bits. Extreme inputs may raise FE_OVERFLOW or FE_INVALID.
;;; Router picks by raw score, so probabilities that underflow never create ties. NaN detection and the maximum use
;;; integer operations only, so a signaling NaN score raises nothing: its token gets quiet-NaN probabilities and
;;; picks 0..K-1. A +Inf maximum splits evenly over the +Inf lanes; an all -Inf token gives NaN probabilities.
;;; Vector lanes more than 87.33654475 below the maximum count as zero. The K picks are rescaled to sum to 1 when
;;; renorm > 0 or K = E. tmp needs rows*K reserved words, which are never written, then E words per token, which
;;; receive its probabilities before renorm. NaN tokens and K = 0 leave tmp alone. Scores that differ by more than
;;; FLT_MAX may raise FE_OVERFLOW.
;;; Results assume the default MXCSR: round to nearest, no FTZ or DAZ.

;; ---- Startup ----

;; Probes CPUID and XGETBV for caller-supplied off. A nonzero off forces the cached flag to 0 (scalar path).
(def v256_moe_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Reports the flag that every kernel dispatches on.
(def v256_moe_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))

;; ---- Validation ----

;; 1 when the last byte of [p, p + bytes) lies past 2^64 - 1. An empty range never wraps.
(def- moe-wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Compares half-open unsigned byte ranges by the distance between their bases, so no end address is ever formed.
(def v256_moe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf moe-wraps a an) 0) (!= (call-leaf moe-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; 1 when a declared buffer is usable: non-null, len >= 0, and len * 4 bytes neither overflow nor wrap.
(def- moe-span-ok ((p u64) (len i64)) -> i64
  (if (or (= p 0) (< len 0) (> len 4611686018427387903)) (return 0))
  (return (if (= (call-leaf moe-wraps p (* len 4)) 0) 1 0)))

;; 1 when x is a valid dimension or stride.
(def- moe-dim-ok ((x i64)) -> i64
  (return (if (or (< x 0) (> x 1073741824)) 0 1)))

;; Elements touched by r rows of c columns at stride ld; the last row needs only c. The 2^30 caps bound this at 2^60.
(def- moe-extent ((r i64) (c i64) (ld i64)) -> i64
  (if (or (= r 0) (= c 0)) (return 0))
  (return (+ (* (- r 1) ld) c)))

;; 1 when all n table entries are below e.
(def- moe-table-ok ((p (ptr u32)) (n i64) (e i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (>= (ptr-load-u32 p i) e) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; 1 when idx[t] == t for every row, the only in-place gather that can't overwrite a row it still has to read.
(def- moe-identity ((idx (ptr u32)) (rows i64)) -> i64
  (let ((row i64 0))
    (while (< row rows)
      (if (!= (ptr-load-u32 idx row) row) (return 0))
      (set! row (+ row 1)))
    (return 1)))

;; ---- Gather ----

;; Scalar copy of lanes [j, d) of one row.
(def- moe-copy-row ((dst (ptr f32 mut)) (o i64) (src (ptr f32)) (s i64) (j i64) (d i64)) -> i64
  (while (< j d)
    (ptr-put-f32! dst (+ o j) (ptr-load-f32 src (+ s j)))
    (set! j (+ j 1)))
  (return 0))

;; Copies one row 32, then 8, then 1 lane at a time, so no access leaves the row.
(def- moe-copy-row-256 ((dst (ptr f32 mut)) (o i64) (src (ptr f32)) (s i64) (d i64)) -> i64
  (attrs avx2-fma)
  (let ((j i64 0))
    (while (<= j (- d 32))
      (let ((v0 f32x8 (v256-loadu-f32 src (+ s j))) (v1 f32x8 (v256-loadu-f32 src (+ s (+ j 8))))
            (v2 f32x8 (v256-loadu-f32 src (+ s (+ j 16)))) (v3 f32x8 (v256-loadu-f32 src (+ s (+ j 24)))))
        (v256-storeu-f32 dst (+ o j) v0)
        (v256-storeu-f32 dst (+ o (+ j 8)) v1)
        (v256-storeu-f32 dst (+ o (+ j 16)) v2)
        (v256-storeu-f32 dst (+ o (+ j 24)) v3))
      (set! j (+ j 32)))
    (while (<= j (- d 8))
      (v256-storeu-f32 dst (+ o j) (v256-loadu-f32 src (+ s j)))
      (set! j (+ j 8)))
    (while (< j d)
      (ptr-put-f32! dst (+ o j) (ptr-load-f32 src (+ s j)))
      (set! j (+ j 1)))
    (return 0)))

;; dst[t, :] = src[idx[t], :] over D lanes, with row strides ldst and lds.
(def v256_moe_gather_rows_f32 ((rows i64) (d i64) (dst (ptr f32 mut)) (dlen i64) (src (ptr f32)) (srclen i64)
                               (lds i64) (idx (ptr u32)) (e i64) (ldst i64)) -> i64
  (if (or (= (call-leaf moe-dim-ok rows) 0) (= (call-leaf moe-dim-ok d) 0) (= (call-leaf moe-dim-ok e) 0)
          (= (call-leaf moe-dim-ok lds) 0) (= (call-leaf moe-dim-ok ldst) 0) (< lds d) (< ldst d)
          (= (call-leaf moe-span-ok (ptr-addr dst) dlen) 0) (= (call-leaf moe-span-ok (ptr-addr src) srclen) 0)
          (= (call-leaf moe-span-ok (ptr-addr idx) rows) 0))
    (return -1))
  (let ((db u64 (ptr-addr dst)) (sb u64 (ptr-addr src))
        (dn i64 (call-leaf moe-extent rows d ldst)) (sn i64 (call-leaf moe-extent e d lds)))
    (if (or (> dn dlen) (> sn srclen)
            (!= (call-leaf v256_moe_check_overlap db (* dn 4) (ptr-addr idx) (* rows 4)) 0))
      (return -1))
    (if (= db sb)
      (if (or (!= ldst lds) (= (call-leaf moe-identity idx rows) 0)) (return -1))
      (if (!= (call-leaf v256_moe_check_overlap db (* dn 4) sb (* sn 4)) 0) (return -1))))
  (if (= (call-leaf moe-table-ok idx rows e) 0) (return -1))
  (if (= d 0) (return 0))
  (let ((row i64 0))
    (if (and (cpu-has-avx2-fma) (>= d 8))
      (while (< row rows)
        (call-leaf moe-copy-row-256 dst (* row ldst) src (* (ptr-load-u32 idx row) lds) d)
        (set! row (+ row 1)))
      (while (< row rows)
        (call-leaf moe-copy-row dst (* row ldst) src (* (ptr-load-u32 idx row) lds) 0 d)
        (set! row (+ row 1)))))
  (return 0))

;; ---- Weighted combine ----

;; 1 when x is Inf or NaN. The exponent test is an integer mask, so it raises no FP exception.
(def- moe-nonfinite ((x f32)) -> i64
  (return (if (= (bit-and (f32->bits x) 2139095040) 2139095040) 1 0)))

;; Recomputes the non-finite lanes of one output row from f64 products, which are exact for f32 factors, and rounds the
;; sum once. Finite lanes are only read. Up to the midpoint (2 - 2^-24) * 2^127 a sum rounds to FLT_MAX, from there on
;; to Inf.
(def- moe-repair-row ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (ptr f32)) (slot (ptr u32))
                      (base i64) (k i64) (d i64)) -> i64
  (let ((j i64 0))
    (while (< j d)
      (if (= (call-leaf moe-nonfinite (ptr-load-f32 out (+ o j))) 1)
        (let ((sum f64 0.0) (q i64 0))
          (while (< q k)
            (set! sum (f64+ sum (f64* (f32->f64 (ptr-load-f32 w (+ base q)))
                                      (f32->f64 (ptr-load-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) j))))))
            (set! q (+ q 1)))
          (ptr-put-f32! out (+ o j) (f64->f32 sum))))
      (set! j (+ j 1)))
    (return 0)))

;; Combines lanes [j, d) of one row, multiply then add in expert order. Returns 1 when some lane ended as Inf or NaN.
(def- moe-combine-lanes ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (slice u8)) (slot (ptr u32))
                         (base i64) (k i64) (j i64) (d i64)) -> i64
  (let ((bad i64 0))
    (while (< j d)
      (let ((s f32 0.0) (q i64 0))
        (while (< q k)
          (set! s (f32+ s (f32* (load-f32 w (* 4 (+ base q)))
                                (ptr-load-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) j)))))
          (set! q (+ q 1)))
        (ptr-put-f32! out (+ o j) s)
        (set! bad (bit-or bad (call-leaf moe-nonfinite s))))
      (set! j (+ j 1)))
    (return bad)))

;; Combines one row, keeping 32 then 8 lanes in registers across all K experts; the scalar leaf finishes the tail.
;; Returns nonzero when some lane ended as Inf or NaN: masked to its magnitude, such a lane compares above FLT_MAX.
;; Weights are loaded as integers so that no legacy SSE load runs between vector instructions.
(def- moe-combine-row-256 ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (slice u8)) (slot (ptr u32))
                           (base i64) (k i64) (d i64)) -> i64
  (attrs avx2-fma)
  (let ((mag i32x8 (v256-set1-i32 2147483647)) (fmax i32x8 (v256-set1-i32 2139095039)) (j i64 0) (bad i64 0))
    (while (<= j (- d 32))
      (let ((a0 f32x8 (v256-setzero-f32)) (a1 f32x8 (v256-setzero-f32))
            (a2 f32x8 (v256-setzero-f32)) (a3 f32x8 (v256-setzero-f32)) (q i64 0))
        (while (< q k)
          (let ((wv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 w (* 4 (+ base q))))))
                (s i64 (+ (* (ptr-load-u32 slot (+ base q)) lde) j)))
            (set! a0 (v256-fmadd-f32 wv (v256-loadu-f32 eo s) a0))
            (set! a1 (v256-fmadd-f32 wv (v256-loadu-f32 eo (+ s 8)) a1))
            (set! a2 (v256-fmadd-f32 wv (v256-loadu-f32 eo (+ s 16)) a2))
            (set! a3 (v256-fmadd-f32 wv (v256-loadu-f32 eo (+ s 24)) a3)))
          (set! q (+ q 1)))
        (v256-storeu-f32 out (+ o j) a0)
        (v256-storeu-f32 out (+ o (+ j 8)) a1)
        (v256-storeu-f32 out (+ o (+ j 16)) a2)
        (v256-storeu-f32 out (+ o (+ j 24)) a3)
        (let ((b0 i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a0) mag) fmax))
              (b1 i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a1) mag) fmax))
              (b2 i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a2) mag) fmax))
              (b3 i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a3) mag) fmax)))
          (set! bad (bit-or bad (v256-movemask-i8 (v256-or-i256 (v256-or-i256 b0 b1) (v256-or-i256 b2 b3)))))))
      (set! j (+ j 32)))
    (while (<= j (- d 8))
      (let ((a f32x8 (v256-setzero-f32)) (q i64 0))
        (while (< q k)
          (let ((wv f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 w (* 4 (+ base q)))))))
            (set! a (v256-fmadd-f32 wv (v256-loadu-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) j)) a)))
          (set! q (+ q 1)))
        (v256-storeu-f32 out (+ o j) a)
        (set! bad (bit-or bad (v256-movemask-i8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a) mag) fmax)))))
      (set! j (+ j 8)))
    (return (bit-or bad (call-leaf moe-combine-lanes out o eo lde w slot base k j d)))))

;; out[t, :] = sum_k w[t, k] * eo[slot[t, k], :] over D lanes; w and slot rows have stride K. K = 0 writes zeros.
(def v256_moe_weighted_combine_f32 ((rows i64) (d i64) (out (ptr f32 mut)) (olen i64) (ldo i64) (eo (ptr f32))
                                    (elen i64) (lde i64) (w (ptr f32)) (wlen i64) (slot (ptr u32)) (k i64) (e i64))
  -> i64
  (if (or (= (call-leaf moe-dim-ok rows) 0) (= (call-leaf moe-dim-ok d) 0) (= (call-leaf moe-dim-ok k) 0)
          (= (call-leaf moe-dim-ok e) 0) (= (call-leaf moe-dim-ok ldo) 0) (= (call-leaf moe-dim-ok lde) 0)
          (< ldo d) (< lde d) (> k e))
    (return -1))
  (let ((rk i64 (* rows k)) (ob u64 (ptr-addr out))
        (on i64 (call-leaf moe-extent rows d ldo)) (en i64 (call-leaf moe-extent e d lde)))
    (if (or (= (call-leaf moe-span-ok ob olen) 0) (= (call-leaf moe-span-ok (ptr-addr eo) elen) 0)
            (= (call-leaf moe-span-ok (ptr-addr w) wlen) 0) (= (call-leaf moe-span-ok (ptr-addr slot) rk) 0)
            (> on olen) (> en elen) (> rk wlen)
            (!= (call-leaf v256_moe_check_overlap ob (* on 4) (ptr-addr eo) (* en 4)) 0)
            (!= (call-leaf v256_moe_check_overlap ob (* on 4) (ptr-addr w) (* rk 4)) 0)
            (!= (call-leaf v256_moe_check_overlap ob (* on 4) (ptr-addr slot) (* rk 4)) 0)
            (= (call-leaf moe-table-ok slot rk e) 0))
      (return -1)))
  (if (= d 0) (return 0))
  (let ((row i64 0) (bad i64 0))
    (let ((wbits (slice u8) (slice-from-addr (ptr-addr w) (* 4 (* rows k)))))
      (while (< row rows)
        (if (and (cpu-has-avx2-fma) (>= d 8))
          (set! bad (call-leaf moe-combine-row-256 out (* row ldo) eo lde wbits slot (* row k) k d))
          (set! bad (call-leaf moe-combine-lanes out (* row ldo) eo lde wbits slot (* row k) k 0 d)))
        (if (!= bad 0) (call-leaf moe-repair-row out (* row ldo) eo lde w slot (* row k) k d))
        (set! row (+ row 1)))))
  (return 0))

;; ---- Router: maximum ----

;; Folds scores[sb + i .. sb + e) into key, or returns 2^32 when one of them is NaN. A key orders non-NaN floats as
;; signed integers: the bits when positive, -1 - magnitude when negative. No FP operation runs.
(def- moe-top-key ((scores (ptr f32)) (sb i64) (i i64) (e i64) (key i64)) -> i64
  (while (< i e)
    (let* ((b i64 (f32->bits (ptr-load-f32 scores (+ sb i)))) (m i64 (bit-and b 2147483647))
           (v i64 (if (= b m) m (- -1 m))))
      (if (> m 2139095040) (return 4294967296))
      (if (> v key) (set! key v)))
    (set! i (+ i 1)))
  (return key))

;; Eight-lane form of moe-top-key for e >= 8; the scalar leaf finishes the tail.
(def- moe-top-key-256 ((scores (ptr f32)) (sb i64) (e i64)) -> i64
  (attrs avx2-fma)
  (local-buf lanes 32)
  (let ((mag i32x8 (v256-set1-i32 2147483647)) (inf i32x8 (v256-set1-i32 2139095040))
        (zero i32x8 (v256-setzero-i256)) (nan i32x8 (v256-setzero-i256))
        (best i32x8 (v256-set1-i32 0x80000000)) (i i64 0) (nans i64 0) (key i64 -4294967296))
    (while (<= i (- e 8))
      (let ((x i32x8 (v256-cast-f32->i256 (v256-loadu-f32 scores (+ sb i)))))
        (set! nan (v256-or-i256 nan (v256-cmpgt-i32 (v256-and-i256 x mag) inf)))
        (set! best (v256-max-i32 best (v256-xor-i256 x (v256-and-i256 (v256-cmpgt-i32 zero x) mag)))))
      (set! i (+ i 8)))
    (set! nans (v256-movemask-i8 nan))
    (v256-storeu-i256 lanes 0 best)
    (if (!= nans 0) (return 4294967296))
    (let ((n i64 0))
      (while (< n 32)
        (let ((v i64 (- (bit-xor (load-u32 lanes n) 0x80000000) 0x80000000)))
          (if (> v key) (set! key v)))
        (set! n (+ n 4))))
    (return (call-leaf moe-top-key scores sb i e key))))

;; ---- Router: exponential ----

;; e^z for z in [-88, 0]: k = round(z / ln2), a degree-5 polynomial on |r| <= ln2 / 2, and 2^k from integer bits.
;; It returns 0.0 for k = -127.
(def- moe-exp-f32 ((z f32)) -> f32
  (let* ((magic f32 12582912.0)
         (k f32 (f32- (f32+ (f32* z 1.44269504) magic) magic))
         (r f32 (f32- (f32- z (f32* k 0.693359375)) (f32* k -0.000212194440)))
         (p f32 (f32+ (f32* r 0.00836916547) 0.0419176295))
         (p f32 (f32+ (f32* p r) 0.166665226))
         (p f32 (f32+ (f32* p r) 0.499989927))
         (p f32 (f32+ (f32* p (f32* r r)) r))
         (ki i64 (f32->i64 k)))
    (if (<= ki -127) (return 0.0))
    (let ((two f32 (bits->f32 (shl (+ ki 127) 23))))
      (return (f32+ (f32* p two) two)))))

;; Writes e^(score - top) for lanes [i, e) to probs and returns sum plus their f64 sum. The difference is taken in
;; f64, so it can't overflow, and is clamped at -88.
(def- moe-exp-row ((scores (ptr f32)) (sb i64) (i i64) (e i64) (top i64) (probs (ptr f32 mut)) (sum f64)) -> f64
  (let ((topd f64 (f32->f64 (bits->f32 top))))
    (while (< i e)
      (let* ((z f64 (f64- (f32->f64 (ptr-load-f32 scores (+ sb i))) topd))
             (q f32 (call-leaf moe-exp-f32 (f64->f32 (if (= (f64-gt -88.0 z) 1) -88.0 z)))))
        (ptr-put-f32! probs (+ sb i) q)
        (set! sum (f64+ sum (f32->f64 q))))
      (set! i (+ i 1)))
    (return sum)))

;; Eight-lane e^-y for y = top - score on one chunk [i, end) (end - i a multiple of 8, at most 4,096 elements),
;; degree-6 Taylor polynomial on |r| <= ln2 / 2. Each lane keeps an f32 sum and its TwoSum error, flushed to f64
;; at chunk exit so long rows cannot stagnate in f32 and YMM registers never mix with scalar f64 inside the loop.
(def- moe-exp-row-256 ((scores (ptr f32)) (sb i64) (i i64) (end i64) (top i64) (probs (ptr f32 mut))) -> f64
  (attrs avx2-fma)
  (local-buf lanes 32)
  (local-buf errlanes 32)
  (let ((vtop f32x8 (v256-cast-i256->f32 (v256-set1-i32 top)))
        (cut f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x42aeac50)))
        (nlog2e f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xbfb8aa3b)))
        (magic f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x4b400000)))
        (ln2hi f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f318000)))
        (ln2lo f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xb95e8083)))
        (c6 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3ab60b61)))
        (c5 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xbc088889)))
        (c4 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3d2aaaab)))
        (c3 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xbe2aaaab)))
        (c2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f000000)))
        (c1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xbf800000)))
        (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
        (bias i32x8 (v256-set1-i32 127))
        (hi f32x8 (v256-setzero-f32)) (lo f32x8 (v256-setzero-f32)))
    (while (< i end)
      (let* ((far f32x8 (v256-sub-f32 vtop (v256-loadu-f32 scores (+ sb i))))
             (dead i32x8 (v256-cmpgt-i32 (v256-cast-f32->i256 far) (v256-cast-f32->i256 cut)))
             (y f32x8 (v256-min-f32 far cut))
             (kb f32x8 (v256-fmadd-f32 y nlog2e magic))
             (k f32x8 (v256-sub-f32 kb magic))
             (r f32x8 (v256-fmadd-f32 k ln2lo (v256-fmadd-f32 k ln2hi y)))
             (p f32x8 (v256-fmadd-f32 c6 r c5))
             (p f32x8 (v256-fmadd-f32 p r c4))
             (p f32x8 (v256-fmadd-f32 p r c3))
             (p f32x8 (v256-fmadd-f32 p r c2))
             (p f32x8 (v256-fmadd-f32 p r c1))
             (p f32x8 (v256-fmadd-f32 p r one))
             (two f32x8 (v256-cast-i256->f32 (v256-slli-i32 (v256-add-i32 (v256-cast-f32->i256 kb) bias) 23)))
             (q f32x8 (v256-andnot-f32 (v256-cast-i256->f32 dead) (v256-mul-f32 p two)))
             (s f32x8 (v256-add-f32 hi q))
             (b f32x8 (v256-sub-f32 s hi)))
        (v256-storeu-f32 probs (+ sb i) q)
        (set! lo (v256-add-f32 lo (v256-add-f32 (v256-sub-f32 hi (v256-sub-f32 s b)) (v256-sub-f32 q b))))
        (set! hi s))
      (set! i (+ i 8)))
    (v256-storeu-i256 lanes 0 (v256-cast-f32->i256 hi))
    (v256-storeu-i256 errlanes 0 (v256-cast-f32->i256 lo))
    (return (f64+
      (f64+ (f64+ (f64+ (f32->f64 (load-f32 lanes 0)) (f32->f64 (load-f32 lanes 4)))
                  (f64+ (f32->f64 (load-f32 lanes 8)) (f32->f64 (load-f32 lanes 12))))
            (f64+ (f64+ (f32->f64 (load-f32 lanes 16)) (f32->f64 (load-f32 lanes 20)))
                  (f64+ (f32->f64 (load-f32 lanes 24)) (f32->f64 (load-f32 lanes 28)))))
      (f64+ (f64+ (f64+ (f32->f64 (load-f32 errlanes 0)) (f32->f64 (load-f32 errlanes 4)))
                  (f64+ (f32->f64 (load-f32 errlanes 8)) (f32->f64 (load-f32 errlanes 12))))
            (f64+ (f64+ (f32->f64 (load-f32 errlanes 16)) (f32->f64 (load-f32 errlanes 20)))
                  (f64+ (f32->f64 (load-f32 errlanes 24)) (f32->f64 (load-f32 errlanes 28)))))))))

;; ---- Router: scaling and infinities ----

;; Multiplies lanes [i, e) of one probability row by inv.
(def- moe-scale-row ((probs (ptr f32 mut)) (sb i64) (i i64) (e i64) (inv i64)) -> i64
  (while (< i e)
    (ptr-put-f32! probs (+ sb i) (f32* (ptr-load-f32 probs (+ sb i)) (bits->f32 inv)))
    (set! i (+ i 1)))
  (return 0))

;; Eight-lane form of moe-scale-row; the scalar leaf finishes the tail.
(def- moe-scale-row-256 ((probs (ptr f32 mut)) (sb i64) (e i64) (inv i64)) -> i64
  (attrs avx2-fma)
  (let ((v f32x8 (v256-cast-i256->f32 (v256-set1-i32 inv))) (i i64 0))
    (while (<= i (- e 8))
      (v256-storeu-f32 probs (+ sb i) (v256-mul-f32 (v256-loadu-f32 probs (+ sb i)) v))
      (set! i (+ i 8)))
    (return (call-leaf moe-scale-row probs sb i e inv))))

;; Fills n probabilities with the canonical quiet NaN.
(def- moe-fill-nan ((probs (ptr f32 mut)) (sb i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! probs (+ sb i) (bits->f32 2143289344))
      (set! i (+ i 1)))
    (return 0)))

;; Splits probability 1 evenly over the +Inf lanes; every other lane gets 0.
(def- moe-split-inf ((scores (ptr f32)) (sb i64) (e i64) (probs (ptr f32 mut))) -> i64
  (let ((num i64 0) (i i64 0) (j i64 0))
    (while (< i e)
      (if (= (f32->bits (ptr-load-f32 scores (+ sb i))) 2139095040) (set! num (+ num 1)))
      (set! i (+ i 1)))
    (let ((share f32 (f32/ 1.0 (i64->f32 num))))
      (while (< j e)
        (ptr-put-f32! probs (+ sb j)
                      (if (= (f32->bits (ptr-load-f32 scores (+ sb j))) 2139095040) share 0.0))
        (set! j (+ j 1))))
    (return 0)))

;; ---- Router: selection ----

;; 1 when expert a ranks above expert b: a higher score, or an equal score and a lower index.
(def- moe-better ((scores (ptr f32)) (sb i64) (a i64) (b i64)) -> i64
  (let ((sa f32 (ptr-load-f32 scores (+ sb a))) (sc f32 (ptr-load-f32 scores (+ sb b))))
    (if (= (f32-lt sc sa) 1) (return 1))
    (if (= (f32-lt sa sc) 1) (return 0))
    (return (if (< a b) 1 0))))

;; Sifts the entry at root down in the heap tidx[tb .. tb + n), whose root is the worst pick kept so far.
(def- moe-sift-down ((scores (ptr f32)) (sb i64) (tidx (ptr u32 mut)) (tb i64) (n i64) (root i64)) -> i64
  (let ((v i64 (ptr-load-u32 tidx (+ tb root))) (j i64 root))
    (while (< j n)
      (let ((c i64 (+ (* j 2) 1)))
        (if (>= c n) (break))
        (if (< (+ c 1) n)
          (if (= (call-leaf moe-better scores sb (ptr-load-u32 tidx (+ tb c)) (ptr-load-u32 tidx (+ tb (+ c 1)))) 1)
            (set! c (+ c 1))))
        (let ((cv i64 (ptr-load-u32 tidx (+ tb c))))
          (if (= (call-leaf moe-better scores sb v cv) 0) (break))
          (ptr-put-u32! tidx (+ tb j) cv)
          (set! j c))))
    (ptr-put-u32! tidx (+ tb j) v)
    (return 0)))

;; Top K >= 1 by a K-entry heap over tidx, then a heap sort to descending rank, mirrored into slot.
(def- moe-select ((scores (ptr f32)) (sb i64) (e i64) (k i64) (tidx (ptr u32 mut)) (slot (ptr u32 mut)) (tb i64)) -> i64
  (let ((i i64 0) (h i64 (/ k 2)) (n i64 (- k 1)))
    (while (< i k)
      (ptr-put-u32! tidx (+ tb i) i)
      (set! i (+ i 1)))
    (while (> h 0)
      (set! h (- h 1))
      (call-leaf moe-sift-down scores sb tidx tb k h))
    (while (< i e)
      (let ((root i64 (ptr-load-u32 tidx tb)))
        (if (= (call-leaf moe-better scores sb i root) 1)
          (progn (ptr-put-u32! tidx tb i) (call-leaf moe-sift-down scores sb tidx tb k 0))))
      (set! i (+ i 1)))
    (while (> n 0)
      (let ((v i64 (ptr-load-u32 tidx tb)))
        (ptr-put-u32! tidx tb (ptr-load-u32 tidx (+ tb n)))
        (ptr-put-u32! tidx (+ tb n) v))
      (call-leaf moe-sift-down scores sb tidx tb n 0)
      (set! n (- n 1)))
    (set! i 0)
    (while (< i k)
      (ptr-put-u32! slot (+ tb i) (ptr-load-u32 tidx (+ tb i)))
      (set! i (+ i 1)))
    (return 0)))

;; Highest key strictly below last among e >= 8 scores, or -2^31 when there is none. Adding +0.0 first turns -0.0 into
;; +0.0, so equal scores have equal keys. The last block may overlap the one before it.
(def- moe-below-256 ((scores (ptr f32)) (sb i64) (e i64) (last i64)) -> i64
  (attrs avx2-fma)
  (local-buf lanes 32)
  (let ((mag i32x8 (v256-set1-i32 2147483647)) (zero i32x8 (v256-setzero-i256)) (none i32x8 (v256-set1-i32 0x80000000))
        (top i32x8 (v256-set1-i32 last)) (best i32x8 (v256-set1-i32 0x80000000)) (i i64 0) (key i64 -2147483648) (n i64 0))
    (while (< i e)
      (let* ((at i64 (if (< i (- e 8)) i (- e 8)))
             (x i32x8 (v256-cast-f32->i256
                        (v256-add-f32 (v256-loadu-f32 scores (+ sb at)) (v256-cast-i256->f32 zero))))
             (k i32x8 (v256-xor-i256 x (v256-and-i256 (v256-cmpgt-i32 zero x) mag))))
        (set! best (v256-max-i32 best (v256-blendv-i8 none k (v256-cmpgt-i32 top k)))))
      (set! i (+ i 8)))
    (v256-storeu-i256 lanes 0 best)
    (while (< n 32)
      (let ((v i64 (- (bit-xor (load-u32 lanes n) 0x80000000) 0x80000000)))
        (set! key (if (> v key) v key)))
      (set! n (+ n 4)))
    (return key)))

;; First index in [i, e) whose score has this key, or e when there is none or i >= e; e >= 8. The last block may start before i, and
;; its earlier lanes are shifted out.
(def- moe-find-256 ((scores (ptr f32)) (sb i64) (i i64) (e i64) (key i64)) -> i64
  (attrs avx2-fma)
  (let ((want i32x8 (v256-set1-i32 (if (< key 0) (- 2147483647 key) key))) (zero i32x8 (v256-setzero-i256)))
    (while (< i e)
      (let* ((at i64 (if (< i (- e 8)) i (- e 8)))
             (x i32x8 (v256-xor-i256 want (v256-cast-f32->i256
                        (v256-add-f32 (v256-loadu-f32 scores (+ sb at)) (v256-cast-i256->f32 zero)))))
             (miss i64 (v256-movemask-i8 (v256-or-i256 (v256-cmpgt-i32 x zero) (v256-cmpgt-i32 zero x))))
             (hit i64 (shr (- 4294967295 (bit-and miss 4294967295)) (* 4 (- i at)))))
        (if (!= hit 0) (return (+ i (shr (ctz hit) 2)))))
      (set! i (+ i 8)))
    (return e)))

;; Top K for 1 <= K <= 32: each pick is the next equal score, or else the first index of the next lower one. Repeated
;; vector passes win on small-to-moderate E and small K, though large E with K = 32 (e.g. 256x16384, ~2.1x) or E = K = 8
;; (~0.89x of scalar) can favor the heap. Starting at e, the first search for an equal score finds nothing.
(def- moe-select-256 ((scores (ptr f32)) (sb i64) (e i64) (k i64) (tidx (ptr u32 mut)) (slot (ptr u32 mut)) (tb i64))
  -> i64
  (attrs avx2-fma)
  (let ((q i64 0) (key i64 2147483647) (at i64 e))
    (while (< q k)
      (set! at (call-leaf moe-find-256 scores sb (+ at 1) e key))
      (if (= at e)
        (progn (set! key (call-leaf moe-below-256 scores sb e key))
               (set! at (call-leaf moe-find-256 scores sb 0 e key))))
      (ptr-put-u32! tidx (+ tb q) at)
      (ptr-put-u32! slot (+ tb q) at)
      (set! q (+ q 1)))
    (return 0)))

;; Divides the K picked probabilities by their f64 sum. The maximum is always a pick, so the sum is never zero.
(def- moe-renorm ((probs (ptr f32 mut)) (sb i64) (tidx (ptr u32 mut)) (tb i64) (k i64)) -> i64
  (let ((sum f64 0.0) (i i64 0) (j i64 0))
    (while (< i k)
      (set! sum (f64+ sum (f32->f64 (ptr-load-f32 probs (+ sb (ptr-load-u32 tidx (+ tb i)))))))
      (set! i (+ i 1)))
    (let ((inv f32 (f32/ 1.0 (f64->f32 sum))))
      (while (< j k)
        (let ((at i64 (+ sb (ptr-load-u32 tidx (+ tb j)))))
          (ptr-put-f32! probs at (f32* (ptr-load-f32 probs at) inv)))
        (set! j (+ j 1))))
    (return 0)))

;; ---- Router: token and dispatcher ----

;; Softmax of one token with a finite maximum, whose bits are top.
(def- moe-softmax-row ((scores (ptr f32)) (sb i64) (e i64) (top i64) (probs (ptr f32 mut))) -> i64
  (if (and (cpu-has-avx2-fma) (>= e 8))
    (let ((full i64 (bit-and e -8)) (i i64 0) (sum f64 0.0))
      (while (< i full)
        (let ((end i64 (if (< (+ i 4096) full) (+ i 4096) full)))
          (set! sum (f64+ sum (call-leaf moe-exp-row-256 scores sb i end top probs)))
          (set! i end)))
      (set! sum (call-leaf moe-exp-row scores sb full e top probs sum))
      (return (call-leaf moe-scale-row-256 probs sb e (f32->bits (f32/ 1.0 (f64->f32 sum)))))))
  (let ((sum f64 (call-leaf moe-exp-row scores sb 0 e top probs 0.0)))
    (return (call-leaf moe-scale-row probs sb 0 e (f32->bits (f32/ 1.0 (f64->f32 sum)))))))

;; One token: probabilities, a copy of them in tmp when K > 0, the K picks, and the optional renorm.
(def- moe-router-row ((e i64) (k i64) (renorm i64) (scores (ptr f32)) (sb i64) (probs (ptr f32 mut))
                      (tidx (ptr u32 mut)) (slot (ptr u32 mut)) (tb i64) (tmp (ptr f32 mut)) (mb i64)) -> i64
  (let ((key i64 -4294967296) (i i64 0))
    (if (and (cpu-has-avx2-fma) (>= e 8))
      (set! key (call-leaf moe-top-key-256 scores sb e))
      (set! key (call-leaf moe-top-key scores sb 0 e key)))
    (if (= key 4294967296)
      (progn
        (call-leaf moe-fill-nan probs sb e)
        (while (< i k)
          (ptr-put-u32! tidx (+ tb i) i)
          (ptr-put-u32! slot (+ tb i) i)
          (set! i (+ i 1)))
        (return 0)))
    (cond ((= key 2139095040) (call-leaf moe-split-inf scores sb e probs))
          ((= key -2139095041) (call-leaf moe-fill-nan probs sb e))
          (t (call-leaf moe-softmax-row scores sb e (if (< key 0) (- 2147483647 key) key) probs))))
  (if (= k 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= e 8))
    (call-leaf moe-copy-row-256 tmp mb probs sb e)
    (call-leaf moe-copy-row tmp mb probs sb 0 e))
  (if (and (cpu-has-avx2-fma) (>= e 8) (<= k 32))
    (call-leaf moe-select-256 scores sb e k tidx slot tb)
    (call-leaf moe-select scores sb e k tidx slot tb))
  (if (or (> renorm 0) (= k e)) (call-leaf moe-renorm probs sb tidx tb k))
  (return 0))

;; Softmax over E scores per token, the K best experts in descending rank in tidx and slot, and optional renorm.
(def v256_moe_router_topk_softmax_f32 ((rows i64) (e i64) (k i64) (renorm i64) (scores (ptr f32)) (slen i64)
                                       (probs (ptr f32 mut)) (plen i64) (tidx (ptr u32 mut)) (slot (ptr u32 mut))
                                       (tmp (ptr f32 mut)) (tmp_len i64)) -> i64
  (if (or (= (call-leaf moe-dim-ok rows) 0) (= (call-leaf moe-dim-ok e) 0) (= (call-leaf moe-dim-ok k) 0)
          (< renorm 0) (> k e))
    (return -1))
  (let ((n i64 (* rows e)) (rk i64 (* rows k)))
    (if (or (> (+ rk n) 1152921504606846976) (> n slen) (> n plen) (> (+ rk n) tmp_len)) (return -1))
    (let ((sa u64 (ptr-addr scores)) (pa u64 (ptr-addr probs)) (ia u64 (ptr-addr tidx)) (la u64 (ptr-addr slot))
          (ta u64 (ptr-addr tmp)) (nb i64 (* n 4)) (kb i64 (* rk 4)) (tn i64 (* (+ rk n) 4)))
      (if (or (= (call-leaf moe-span-ok sa slen) 0) (= (call-leaf moe-span-ok pa plen) 0)
              (= (call-leaf moe-span-ok ia rk) 0) (= (call-leaf moe-span-ok la rk) 0)
              (= (call-leaf moe-span-ok ta tmp_len) 0)
              (!= (call-leaf v256_moe_check_overlap sa nb pa nb) 0)
              (!= (call-leaf v256_moe_check_overlap sa nb ia kb) 0)
              (!= (call-leaf v256_moe_check_overlap sa nb la kb) 0)
              (!= (call-leaf v256_moe_check_overlap sa nb ta tn) 0)
              (!= (call-leaf v256_moe_check_overlap pa nb ia kb) 0)
              (!= (call-leaf v256_moe_check_overlap pa nb la kb) 0)
              (!= (call-leaf v256_moe_check_overlap pa nb ta tn) 0)
              (!= (call-leaf v256_moe_check_overlap ia kb la kb) 0)
              (!= (call-leaf v256_moe_check_overlap ia kb ta tn) 0)
              (!= (call-leaf v256_moe_check_overlap la kb ta tn) 0))
        (return -1)))
    (if (= e 0) (return 0))
    (let ((row i64 0))
      (while (< row rows)
        (call-leaf moe-router-row e k renorm scores (* row e) probs tidx slot (* row k) tmp (+ rk (* row e)))
        (set! row (+ row 1)))))
  (return 0))
