;;; ext/ml/rt_aln/cpu/simd/simd_v512_moe.als -- AVX-512F f32x16 Mixture-of-Experts kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S: no allocation and no libc. Bare-metal (x86-64-none) has no undefined symbols
;;; (nm -u is empty); Linux (x86-64-linux) has one weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_moe.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --ir-verify-bin build/alien-ir-verify --out-obj simd_v512_moe.o
;;; or --target x86-64-none. Elements stay in f32 lanes; thresholds and the exact recompute use f64.
;;;
;;; The three entry points below implement the MoE token path for x86-64 hosts with AVX-512F, BW, DQ and VL. Each
;;; entry point is a thin dispatcher: when (cpu-has-avx512) proves the feature and the row width is at least 16 it
;;; runs an (attrs avx512) leaf over 16-wide f32x16 vectors, otherwise a scalar leaf with the same accuracy bounds. Below
;;; one vector width the scalar loop is competitive, so narrow shapes take the scalar path and AVX-512 is never
;;; slower than the fallback. The router vectorizes max, stable exp (range-reduced, 2^k construction, TwoSum
;;; accumulation into f64) and the divide, and keeps deterministic lowest-index selection scalar;
;;; gather and combine vectorize the copy and the FMA fold. ALIEN_NO_AVX512=1 selects the scalar path, and the
;;; kernels stay correct without AVX-512.
;;; The AVX-512 object requires AVX512F with BW, DQ and VL (the one-time probe also requires AVX2, FMA and OS
;;; ZMM state). On older CPUs the dispatchers always take the scalar leaf, so the linked object still runs and
;;; only the (attrs avx512) leaves are skipped. The router picks top-K by raw score, never by softmax
;;; probability, so probabilities that underflow to 0.0 can never merge distinct scores into a tie.
;;;
;;; Combine accuracy: gather is a bit-exact copy per lane. Combine accumulates each 16-wide chunk in one ZMM
;;; across K experts, stores it once, and recomputes only the lanes of a non-finite chunk (Inf or NaN) in exact
;;; scalar f64 rounded once to f32. Finite chunks are never rescanned and inputs are never pre-scanned. Versus
;;; the exact f64 weighted sum, finite-lane error is bounded by normal f32 accumulation order (tested below
;;; 1e-6 relative to the sum of |terms| for K <= 8); the vector FMA order and the scalar f32 order both stay
;;; inside that bound and are NOT bit-identical to each other. Past the round-to-nearest midpoint (2 - 2^-24) *
;;; 2^127 the exact lane writes the Inf bits without an FP exception, between FLT_MAX and the midpoint it writes
;;; FLT_MAX (the f32 path itself may still set FE_OVERFLOW or FE_INVALID for extreme finite intermediates). NaN
;;; inputs propagate as NaN.
;;; Router exp accuracy: scalar e^z uses degree-5 factored minimax on [-ln2/2, ln2/2] after k = round(z / ln2)
;;; reduction, clamped at -88.0; AVX-512 e^z uses degree-6 Taylor on the same remainder with k = round(z / ln2),
;;; cut at -87.33654475 (about -87.34). Both build 2^k from integer bits. For z in [-87.34, 0] the normal
;;; result has |relative error| below 3e-7. Softmax probabilities match the f64 oracle within 1e-5 absolute,
;;; and within 1e-5 relative where the oracle value is at least 2^-126 (the smallest normal); below that f32
;;; underflows to 0.0, so tiny probabilities carry only an absolute-error bound. Selection reads raw scores with a separate picked set
;;; (tidx itself) and never overwrites scores, so read-only score slices stay valid. Equal scores pick the lowest
;;; index. A NaN score in any position makes every probability of that token NaN; selection then emits the lowest
;;; indices deterministically. A +inf top splits evenly over top lanes (1/count each, 0 elsewhere); an all -inf
;;; token gives NaN probabilities. Both infinities take one scalar form on both paths, so AVX-512 and scalar
;;; agree bit for bit there. Selection is a min-heap over tidx in O(E log K + K log K) from K = 1 on, with the
;;; same total order, then a heap sort to descending score order.
;;;
;;; Exports:
;;;   v512_moe_gather_rows_f32        dst[t] = src[idx[t]] over D lanes; rows are strided, trailing lanes masked
;;;   v512_moe_weighted_combine_f32   out[t] = sum_k w[t,k] * expert_out[slot[t,k]] with FMA accumulation
;;;   v512_moe_router_topk_softmax_f32 stable per-token softmax, lowest-index top-K pick, optional renorm
;;;   v512_moe_check_overlap          -1 when a byte range wraps past 2^64, 1 when half-open ranges share a byte
;;;   v512_moe_has_avx512            1 when the AVX-512 path is live, else 0 (honors ALIEN_NO_AVX512=1)
;;;
;;; Calling convention:
;;;   - A slice is (base address, length). f32 slices count elements; u32 slices count 32-bit words.
;;;   - Every kernel validates ALL arguments before an empty early return, including row counts and index ranges
;;;     that a zero-width operand would otherwise skip. It returns -1 before any write on a null base, a negative
;;;     dimension or length, a dimension above 2^30, a product above 2^60 elements, an operand that does not fit
;;;     its slice, an idx or slot outside [0, E), K > E, a wrapped byte range, or an output that overlaps an
;;;     operand it reads. It returns 0 on success and writes nothing when rows = 0 or D = 0 (router: rows = 0 or
;;;     E = 0). Every product and sum is checked with division guards before any multiplication and before any
;;;     byte offset is formed, and every idx and slot is range-checked before any leaf dereferences memory.
;;;   - Gather allows dst == src only when idx[t] == t for every t AND ldst == lds; any other in-place permutation,
;;;     any stride mismatch under an identical base (dst rows would overwrite unread src rows when ldst differs
;;;     from lds), or any partial overlap of dst with src or idx is rejected. Combine allows no overlap at all
;;;     between out and expert_out, weights or slot. Router requires scores, probs, tidx, slot and tmp spans to be
;;;     pairwise disjoint.
;;;   - Router scores, probabilities and weights are f32. topk_idx and topk_slot are u32 words holding [0, E). E is
;;;     the expert count, K the top-K depth; the router requires K <= E, and K = 0 returns cleanly with no picks
;;;     and no renorm division. Callers needing standalone softmax can call swf32_softmax in simd_wide_f32.als;
;;;     measured K = 0 at 1024x64 is 149 us here versus 107 us there, at 1024x1024 is 1062 us here versus
;;;     1315 us there (medians, 1 thread). tmp must
;;;     hold rows*K + rows*E words: the E-word scratch for token t starts at rows*K + t*E and the leading rows*K
;;;     words are reserved. When renorm is nonzero or K = E the selected probabilities are divided by their f64
;;;     sum so the top-K entries sum to 1 within roundoff; a zero sum leaves probabilities unchanged.
;;;   - Gather bounds are checked per row, so an idx at or past E fails the whole call before any write. The check
;;;     must finish before the copy starts: the AVX-512 leaves cannot keep vectors live across call-leaf helpers.
;;;
;;; Semantics notes:
;;;   - Gather is a bit-exact copy per lane, so masked tails leave stale dst lanes untouched.
;;;   - Combine runs the f32 path first, then recomputes only the non-finite lanes of a flagged chunk in exact
;;;     f64, so finite extremes never clamp and inputs are never pre-scanned.

;; ---- Range helper ----

;; Returns 1 when half-open unsigned byte ranges [a, a + alen) and [b, b + blen) share at least one byte, 0 when
;; disjoint or empty, and -1 when either range wraps past 2^64. Ends are never formed, so a huge length is refused.
(def v512_moe_check_overlap ((a u64) (alen u64) (b u64) (blen u64)) -> i64
  (if (or (u> alen (bit-not a)) (u> blen (bit-not b))) (return -1))
  (if (or (= alen 0) (= blen 0)) (return 0))
  (return (if (and (u< a (+ b blen)) (u< b (+ a alen))) 1 0)))

;; Reports the cached CPUID and XGETBV probe, for dispatch checks by callers.
(def v512_moe_has_avx512 () -> i64 (return (if (cpu-has-avx512) 1 0)))

;; True when a and b are nonnegative and a * b stays at or below 2^60 elements. The division guard runs before
;; any multiplication, so a huge product is refused instead of wrapping.
(def- moe-mul-ok ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return 0))
  (if (or (= a 0) (= b 0)) (return 1))
  (return (if (> a (/ 1152921504606846976 b)) 0 1)))

;; True when a and b are nonnegative and a + b stays at or below 2^60 elements. The subtraction runs before any
;; addition of offsets, so a huge sum is refused instead of wrapping.
(def- moe-add-ok ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return 0))
  (return (if (> a (- 1152921504606846976 b)) 0 1)))

;; Returns 1 when r rows of c columns with leading dimension ld fits in len elements. Dimensions above 2^30 are
;; refused so spans stay below 2^61 elements; ld >= c keeps (r - 1) * ld + c within checked 64-bit arithmetic.
;; The overflow guards run before the product is formed, so a wrapping span never reaches the overlap check.
(def- moe-fits ((r i64) (c i64) (ld i64) (len i64)) -> i64
  (if (or (< r 0) (< c 0) (< len 0) (< ld c) (> ld 1073741824) (> r 1073741824)
          (> c 1073741824))
    (return 0))
  (if (or (= r 0) (= c 0)) (return 1))
  (if (= (call-leaf moe-mul-ok (- r 1) ld) 0) (return 0))
  (if (= (call-leaf moe-add-ok (* (- r 1) ld) c) 0) (return 0))
  (return (if (<= (+ (* (- r 1) ld) c) len) 1 0)))

;; Bytes spanned by an r x c strided f32 operand: ((r - 1) * ld + c) * 4, or 0 for empty work. The last row needs
;; only c columns, so an exact-size buffer never causes a false overlap. Callers must prove moe-fits first, so
;; the product and the * 4 never wrap before the 2^64 overlap check runs.
(def- moe-span-bytes ((r i64) (c i64) (ld i64)) -> i64
  (if (or (= r 0) (= c 0)) (return 0))
  (return (* 4 (+ (* (- r 1) ld) c))))

;; True when idx holds rows words each below E; an empty table passes.
(def- moe-idx-ok ((idx (ptr u32)) (rows i64) (e i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (if (>= (ptr-load-u32 idx ti) e) (return 0))
      (set! ti (+ ti 1)))
    (return 1)))

;; True when slot holds rows * k words each below E; an empty table passes. Callers must prove
;; moe-mul-ok rows k before this leaf forms the product and before any byte offset is computed.
(def- moe-slots-ok ((slot (ptr u32)) (rows i64) (k i64) (e i64)) -> i64
  (let ((ti i64 0) (end i64 (* rows k)))
    (while (< ti end)
      (if (>= (ptr-load-u32 slot ti) e) (return 0))
      (set! ti (+ ti 1)))
    (return 1)))

;; True when a scalar f32 is Inf or NaN (exponent all ones), so a combine lane needs the exact recompute.
(def- moe-f32-nonfinite ((x f32)) -> i64
  (return (if (= (bit-and (f32->bits x) 2139095040) 2139095040) 1 0)))

;; True when a scalar f32 is NaN (exponent all ones, mantissa nonzero).
(def- moe-f32-isnan ((x f32)) -> i64
  (return (if (> (bit-and (f32->bits x) 2147483647) 2139095040) 1 0)))

;; Rounds an f64 combine sum to f32 once; at the round-to-nearest midpoint (2 - 2^-24) * 2^127 it writes the inf
;; bits so no FP overflow fires, between FLT_MAX and the midpoint it writes FLT_MAX. A plain (f64->f32 x) would
;; still decide correctly, but returning the bits directly keeps both bands free of any FP exception.
(def- moe-f64-to-f32 ((x f64)) -> f32
  (let* ((fmax f64 (f32->f64 (bits->f32 2139095039))) (thr f64 (bits->f64 0x47effffff0000000)))
    (if (= (f64-ge x thr) 1) (return (bits->f32 2139095040)))
    (if (= (f64-le x (f64- 0.0 thr)) 1) (return (bits->f32 4286578688)))
    (if (= (f64-gt x fmax) 1) (return (bits->f32 2139095039)))
    (if (= (f64-lt x (f64- 0.0 fmax)) 1) (return (bits->f32 4286578687)))
    (return (f64->f32 x))))

;; Exact f64 form of one combine lane: f64 sum of f32 weights times f32 expert lanes, rounded once to f32.
(def- moe-exact-lane ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (slice f32))
                      (slot (ptr u32)) (base i64) (k i64) (j i64)) -> i64
  (let* ((sum f64 0.0) (q i64 0))
    (while (< q k)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 w (+ base q)))
                                 (f32->f64 (ptr-load-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) j))))))
      (set! q (+ q 1)))
    (ptr-put-f32! out (+ o j) (call-leaf moe-f64-to-f32 sum))
    (return 0)))

;; Scalar-path repair: recomputes every output lane that is non-finite in exact f64; finite lanes are left
;; alone. The scalar rescan visits every lane with the integer exponent mask in moe-f32-nonfinite; no f32 sum
;; ever decides. The AVX-512 path flags chunks with a vector mask sum and repairs those chunks instead.
(def- moe-combine-fixup ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                         (w (slice f32)) (slot (ptr u32)) (k i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let* ((o i64 (* ti ldo)) (base i64 (* ti k)) (j i64 0))
        (while (< j d)
          (if (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o j))) 1)
            (call-leaf moe-exact-lane out o eo lde w slot base k j))
          (set! j (+ j 1))))
      (set! ti (+ ti 1)))
    (return 0)))

;; ---- Gather: scalar ----

;; Copies each row t of dst from row idx[t] of src over D lanes from stride-laden bases. In-place dst = src stays
;; safe because the dispatcher allows it only for identity indices with ldst == lds, which copies each row onto
;; itself.
(def- moe-gather-scalar ((rows i64) (d i64) (dst (ptr f32 mut)) (src (slice f32)) (lds i64) (idx (ptr u32)) (ldst i64))
  -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let ((s i64 (* (ptr-load-u32 idx ti) lds)) (j i64 0))
        (while (< j d)
          (ptr-put-f32! dst (+ (* ti ldst) j) (load-f32 src (+ s j)))
          (set! j (+ j 1))))
      (set! ti (+ ti 1)))
    (return 0)))

;; ---- Gather: AVX-512F ----

;; One row of the gather over 16 lanes, with a masked tail for the last 1..15 lanes. The mask is (1 << rem) - 1 in
;; i64; masked-off lanes touch no memory, so a tail may end inside an unmapped page.
(def- moe-gather-512-row ((dst (ptr f32 mut)) (o i64) (src (slice f32)) (s i64) (d i64)) -> i64
  (attrs avx512)
  (let ((j i64 0))
    (while (<= j (- d 16))
      (v512-storeu-f32! dst (+ o j) (v512-loadu-f32 src (+ s j)))
      (set! j (+ j 16)))
    (if (< j d)
      (let ((k i64 (- (shl 1 (- d j)) 1)))
        (v512-mask-storeu-f32! k dst (+ o j) (v512-maskz-loadu-f32 k src (+ s j)))))
    (return 0)))

;; One row of the gather over rows * D lanes, resolved through idx[t] before the AVX-512 row helper runs.
(def- moe-gather-512 ((rows i64) (d i64) (dst (ptr f32 mut)) (src (slice f32)) (lds i64) (idx (ptr u32)) (ldst i64))
  -> i64
  (attrs avx512)
  (let ((ti i64 0))
    (while (< ti rows)
      (call-leaf moe-gather-512-row dst (* ti ldst) src (* (ptr-load-u32 idx ti) lds) d)
      (set! ti (+ ti 1)))
    (return 0)))

;; True when idx[t] == t for every t; with ldst == lds the only in-place gather that cannot clobber a later
;; source row (each row copies onto itself).
(def- moe-gather-ident ((idx (ptr u32)) (rows i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (if (!= (ptr-load-u32 idx ti) ti) (return 0))
      (set! ti (+ ti 1)))
    (return 1)))

;; ---- Gather: public dispatcher ----

;; dst[t, :] = src[idx[t], :] over D lanes, with src row stride lds and dst row stride ldst. Each idx[t] is
;; bounds-checked against E before any write; a violation returns -1 and writes nothing. Returns 0 on success.
;; An identical dst and src base is allowed only for identity indices with ldst == lds; any stride mismatch
;; there would let an early dst row overwrite a later unread src row, so it is rejected.
(def v512_moe_gather_rows_f32 ((rows i64) (d i64) (dst (ptr f32 mut)) (dlen i64) (src (slice f32)) (lds i64)
                               (idx (ptr u32)) (e i64) (ldst i64)) -> i64
  (if (or (ptr-null? dst) (= (slice-addr src) 0) (ptr-null? idx)
          (< rows 0) (< d 0) (< lds 0) (< ldst 0) (< e 0) (> rows 1073741824) (> d 1073741824)
          (> lds 1073741824) (> ldst 1073741824))
    (return -1))
  (if (or (= (call-leaf moe-mul-ok rows 4) 0)
          (= (call-leaf moe-fits rows d ldst dlen) 0)
          (= (call-leaf moe-fits e d lds (len src)) 0))
    (return -1))
  (let ((db u64 (ptr-addr dst)) (sb u64 (slice-addr src)) (ib u64 (ptr-addr idx))
        (dby i64 (call-leaf moe-span-bytes rows d ldst)) (sby i64 (call-leaf moe-span-bytes e d lds))
        (iby i64 (* 4 rows)))
    (if (or (= (call-leaf v512_moe_check_overlap db dby db 0) -1)
            (= (call-leaf v512_moe_check_overlap sb sby sb 0) -1)
            (= (call-leaf v512_moe_check_overlap ib iby ib 0) -1)
            (!= (call-leaf v512_moe_check_overlap db dby ib iby) 0)
            (and (!= db sb) (!= (call-leaf v512_moe_check_overlap db dby sb sby) 0)))
      (return -1))
    (if (and (= db sb) (or (!= ldst lds) (= (call-leaf moe-gather-ident idx rows) 0))) (return -1)))
  (if (and (> rows 0) (= (call-leaf moe-idx-ok idx rows e) 0)) (return -1))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (cpu-has-avx512) (>= d 16))
    (return (call-leaf moe-gather-512 rows d dst src lds idx ldst)))
  (return (call-leaf moe-gather-scalar rows d dst src lds idx ldst)))

;; ---- Weighted combine: scalar ----

;; out[t] = sum_k w[t,k] * expert_out[slot[t,k]] over D lanes, with weight and slot rows at stride K. Each slot was
;; range-checked by the entry point, so every load stays inside expert_out.
(def- moe-combine-scalar ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                          (w (slice f32)) (slot (ptr u32)) (k i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let* ((o i64 (* ti ldo)) (base i64 (* ti k)) (j i64 0))
        (while (< j d)
          (ptr-put-f32! out (+ o j) 0.0)
          (set! j (+ j 1)))
        (let ((q i64 0))
          (while (< q k)
            (let* ((weight f32 (load-f32 w (+ base q))) (s i64 (* (ptr-load-u32 slot (+ base q)) lde))
                   (j2 i64 0))
              (while (< j2 d)
                (ptr-put-f32! out (+ o j2) (f32+ (ptr-load-f32 out (+ o j2)) (f32* weight (ptr-load-f32 eo (+ s j2)))))
                (set! j2 (+ j2 1))))
            (set! q (+ q 1)))))
      (set! ti (+ ti 1)))
    (call-leaf moe-combine-fixup rows d out ldo eo lde w slot k)
    (return 0)))

;; ---- Weighted combine: AVX-512F ----

;; Exact f64 repair for lanes [j, j + n) of one combine row, called only when a 16-wide chunk held a non-finite
;; lane. Lanes outside [j, j + n) are never touched, so a masked tail over a guard page stays inside the row.
(def- moe-exact-chunk ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (slice f32))
                        (slot (ptr u32)) (base i64) (k i64) (j i64) (n i64)) -> i64
  (let ((q i64 0))
    (while (< q n)
      (if (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o (+ j q)))) 1)
        (call-leaf moe-exact-lane out o eo lde w slot base k (+ j q)))
      (set! q (+ q 1)))
    (return 0)))

;; Folds each 16-wide chunk of K slot rows into one ZMM accumulator and stores it once, so K experts cost one
;; read and one write per chunk instead of one round trip per expert. Per lane, the masked exponent plus 2^23
;; sets its sign bit if and only if the lane is Inf or NaN; the per-lane signs OR across the row into one flag
;; vector and a single max per row names the rare row with a non-finite lane. Only that row takes a second
;; repair pass over its chunks, and no vector is live across its call. Masked tails load zero outside D and
;; carry a zeroed broadcast weight, so an infinite weight never forms Inf * 0 in padding and padding lanes
;; stay zero and never repair.
(def- moe-combine-512 ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                       (w (slice f32)) (slot (ptr u32)) (k i64)) -> i64
  (attrs avx512)
  (let ((ti i64 0))
    (while (< ti rows)
      (let* ((o i64 (* ti ldo)) (base i64 (* ti k)) (j i64 0)
             (flag i32x16 (v512-setzero-i512)))
        (while (< j d)
          (let* ((cnt i64 (if (< (- d j) 16) (- d j) 16)) (mk i64 (- (shl 1 cnt) 1))
                 (acc f32x16 (v512-setzero-f32)) (q i64 0))
            (while (< q k)
              (let* ((weight f32 (load-f32 w (+ base q)))
                     (wvec f32x16 (if (= cnt 16)
                        (v512-cast-i512->f32 (v512-set1-i32 (f32->bits weight)))
                        (v512-maskz-mov-f32 mk (v512-cast-i512->f32 (v512-set1-i32 (f32->bits weight))))))
                     (s i64 (* (ptr-load-u32 slot (+ base q)) lde)))
                (if (= cnt 16)
                  (set! acc (v512-fmadd-f32 wvec (v512-loadu-f32 eo (+ s j)) acc))
                  (set! acc (v512-fmadd-f32 wvec (v512-maskz-loadu-f32 mk eo (+ s j)) acc))))
              (set! q (+ q 1)))
            (if (= cnt 16)
              (v512-storeu-f32! out (+ o j) acc)
              (v512-mask-storeu-f32! mk out (+ o j) acc))
            (let ((seen i32x16 (v512-add-i32
                        (v512-and-i512 (v512-cast-f32->i512 acc) (v512-set1-i32 2139095040))
                        (v512-set1-i32 8388608))))
              (set! flag (v512-or-i512 flag (v512-and-i512 seen (v512-set1-i32 0x80000000)))))
            (set! j (+ j cnt))))
        (if (= (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
                        (v512-xor-i512 flag (v512-set1-i32 0xbf800000))))) 0x3f800000)
          (let ((j2 i64 0))
            (while (< j2 d)
              (let ((cnt2 i64 (if (< (- d j2) 16) (- d j2) 16)))
                (call-leaf moe-exact-chunk out o eo lde w slot base k j2 cnt2)
                (set! j2 (+ j2 cnt2))))))
        (set! ti (+ ti 1))))
    (return 0)))

;; ---- Combine: public dispatcher ----

;; out[t, d] = sum_{k<K} w[t,k] * expert_out[slot[t,k], d] over D lanes. Every slot is bounds-checked against E up
;; front, so an invalid slot returns -1 and writes nothing. An out overlap with expert_out, weights or slot is
;; also rejected.
(def v512_moe_weighted_combine_f32 ((rows i64) (d i64) (out (ptr f32 mut)) (olen i64) (ldo i64) (eo (ptr f32)) (elen i64)
                                     (lde i64) (w (slice f32)) (slot (ptr u32)) (k i64) (e i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? eo) (= (slice-addr w) 0) (ptr-null? slot)
          (< rows 0) (< d 0) (< ldo 0) (< lde 0) (< k 0) (< e 0)
          (> rows 1073741824) (> d 1073741824) (> ldo 1073741824) (> lde 1073741824) (> k 1073741824)
          (> k e))
    (return -1))
  (if (or (= (call-leaf moe-mul-ok rows k) 0)
          (= (call-leaf moe-mul-ok rows 4) 0)
          (= (call-leaf moe-fits rows d ldo olen) 0)
          (= (call-leaf moe-fits e d lde elen) 0))
    (return -1))
  (if (> (* rows k) (len w)) (return -1))
  (let* ((ob u64 (ptr-addr out)) (eb u64 (ptr-addr eo)) (wb u64 (slice-addr w)) (sb u64 (ptr-addr slot))
         (oby i64 (call-leaf moe-span-bytes rows d ldo)) (eby i64 (call-leaf moe-span-bytes e d lde))
         (wby i64 (* 4 (* rows k))) (sby i64 (* 4 (* rows k))))
    (if (or (= (call-leaf v512_moe_check_overlap ob oby ob 0) -1)
            (= (call-leaf v512_moe_check_overlap eb eby eb 0) -1)
            (= (call-leaf v512_moe_check_overlap wb wby wb 0) -1)
            (= (call-leaf v512_moe_check_overlap sb sby sb 0) -1)
            (!= (call-leaf v512_moe_check_overlap ob oby eb eby) 0)
            (!= (call-leaf v512_moe_check_overlap ob oby wb wby) 0)
            (!= (call-leaf v512_moe_check_overlap ob oby sb sby) 0)) (return -1)))
  (if (= (call-leaf moe-slots-ok slot rows k e) 0) (return -1))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (cpu-has-avx512) (>= d 16))
    (return (call-leaf moe-combine-512 rows d out ldo eo lde w slot k)))
  (return (call-leaf moe-combine-scalar rows d out ldo eo lde w slot k)))

;; ---- Router: softmax primitives ----

;; e^z in f32 for z <= 0, with |relative error| below 3e-7. The factored degree-5 minimax polynomial below uses
;; k = round(z / ln2) and |r| <= ln2 / 2, so it degrades gracefully towards -inf, where 2^k underflows to zero.
;; 2^k is built from the integer form (k + 127) << 23, clamped at k = -127 so it underflows cleanly.
(def- moe-exp-f32 ((z f32)) -> f32
  (let* ((magic f32 12582912.0) (cl f32 1.44269504)
         (k f32 (f32- (f32+ (f32* z cl) magic) magic))
         (hi f32 0.693359375) (lw f32 -0.000212194440)
         (r f32 (f32- (f32- z (f32* k hi)) (f32* k lw)))
         (c3 f32 0.00836916547) (c2 f32 0.0419176295)
         (p f32 (f32+ (f32* r c3) c2))
         (c1 f32 0.166665226) (p f32 (f32+ (f32* p r) c1))
         (c0 f32 0.499989927) (p f32 (f32+ (f32* p r) c0))
         (p f32 (f32+ (f32* p (f32* r r)) r))
         (ki i64 (f32->i64 k)))
    (if (> ki -127)
      (return (f32+ (f32* p (bits->f32 (shl (+ ki 127) 23))) (bits->f32 (shl (+ ki 127) 23)))))
    (return 0.0)))

;; Scalar maximum of scores[sb..sb+e). NaN never reaches this leaf; the caller handles it first.
(def- moe-router-max-scalar ((scores (slice f32)) (sb i64) (e i64)) -> f32
  (let ((m f32 (load-f32 scores sb)) (j i64 1))
    (while (< j e)
      (set! m (f32-max (load-f32 scores (+ sb j)) m))
      (set! j (+ j 1)))
    (return m)))

;; Vector maximum of scores[sb..sb+e); full 16-lane vectors plus a scalar tail so padding never participates.
(def- moe-router-max-avx ((scores (slice f32)) (sb i64) (e i64)) -> f32
  (attrs avx512)
  (let ((mv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (f32->bits (load-f32 scores sb))))) (i i64 0))
    (while (<= (+ i 16) e)
      (set! mv (v512-max-f32 (v512-loadu-f32 scores (+ sb i)) mv))
      (set! i (+ i 16)))
    (let ((m f32 (v512-reduce-max-f32 mv)))
      (while (< i e)
        (set! m (f32-max (load-f32 scores (+ sb i)) m))
        (set! i (+ i 1)))
      (return m))))

;; Returns 1 when scores[sb..sb+e) holds a NaN, else 0. Integer ops only (|x| > Inf iff NaN, via two
;; subtractions and a sign test), so no FP exception can fire and VMAXPS never sees a NaN. The per-lane
;; signs OR across the token and one max names the rare NaN token.
(def- moe-router-has-nan-avx ((scores (slice f32)) (sb i64) (e i64)) -> i64
  (attrs avx512)
  (let ((abs_m i32x16 (v512-set1-i32 0x7fffffff))
        (inf_b i32x16 (v512-set1-i32 0x7f800000))
        (one_b i32x16 (v512-set1-i32 1))
        (sign_m i32x16 (v512-set1-i32 0x80000000))
        (neg1 i32x16 (v512-set1-i32 0xbf800000))
        (flag i32x16 (v512-setzero-i512))
        (i i64 0))
    (while (< i e)
      (let* ((cnt i64 (if (< (- e i) 16) (- e i) 16)) (k i64 (- (shl 1 cnt) 1))
             (vx i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k scores (+ sb i))))
             (abs i32x16 (v512-and-i512 vx abs_m))
             (tmp i32x16 (v512-sub-i32 abs inf_b))
             (tmp2 i32x16 (v512-sub-i32 tmp one_b))
             (sign i32x16 (v512-and-i512 tmp2 sign_m))
             (nan i32x16 (v512-xor-i512 sign sign_m)))
        (set! flag (v512-or-i512 flag nan))
        (set! i (+ i cnt))))
    (return (if (= (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32 (v512-xor-i512 flag neg1)))) 0x3f800000) 1 0))))

;; Vector stable exp(x - top) over e lanes into tmp, returning the f64 sum. Each lane keeps an f32 sum and its
;; TwoSum error, widened to f64 once per row. The per-lane exp is degree-6 Taylor on the reduced remainder,
;; cut at -87.33654475. Terms below the f32 normal range count as zero. Padding is top
;; before subtraction and is masked from the sum, so unused lanes cannot raise FP exceptions. All AVX-512
;; constants are integer broadcasts built once before the loop, so no chunk rebuilds its constants.
(def- moe-router-exp-avx ((scores (slice f32)) (tmp (ptr f32 mut)) (tb i64) (sb i64) (e i64) (top f32) (store i64)) -> f64
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 top)
  (let ((vm f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0) (sum f64 0.0)
        (top1 i64 0) (hi f32x16 (v512-setzero-f32)) (lo f32x16 (v512-setzero-f32))
        (neg88 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0xc2b00000)))
        (one f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f800000)))
        (zero f32x16 (v512-setzero-f32))
        (off f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x42aeac50)))
        (mill f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x49742400)))
        (cut f32x16 (v512-cast-i512->f32 (v512-set1-i32 0xc2aeac50)))
        (magic f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x4b400000)))
        (log2e f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3fb8aa3b)))
        (hic f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f318000)))
        (loc f32x16 (v512-cast-i512->f32 (v512-set1-i32 0xb95e8083)))
        (bias f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x47c03f80)))
        (p0 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3ab60b61)))
        (p1 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3c088888)))
        (p2 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3d2aaaab)))
        (p3 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3e2aaaab)))
        (p4 f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f000000)))
        (m65535 i32x16 (v512-set1-i32 65535)))
    (while (< i e)
      (let* ((cnt i64 (if (< (- e i) 16) (- e i) 16)) (k i64 (- (shl 1 cnt) 1))
             (vx f32x16 (v512-cast-i512->f32
               (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k scores (+ sb i)))
                              (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) vm)))))
             (raw f32x16 (v512-max-f32 neg88 (v512-sub-f32 vx vm)))
             (live f32x16 (v512-min-f32 one (v512-max-f32 zero
               (v512-mul-f32 (v512-add-f32 raw off) mill))))
             (z f32x16 (v512-max-f32 cut raw))
             (q f32x16 (v512-sub-f32 (v512-add-f32 (v512-mul-f32 z log2e) magic) magic))
             (r f32x16 (v512-sub-f32 (v512-sub-f32 z (v512-mul-f32 q hic))
                                     (v512-mul-f32 q loc)))
             (eb i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-add-f32 q bias))
                                      m65535)))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (let ((p f32x16 p0))
          (set! p (v512-fmadd-f32 p r p1))
          (set! p (v512-fmadd-f32 p r p2))
          (set! p (v512-fmadd-f32 p r p3))
          (set! p (v512-fmadd-f32 p r p4))
          (set! p (v512-fmadd-f32 p r one))
          (set! p (v512-fmadd-f32 p r one))
          (let ((e f32x16 (v512-maskz-mov-f32 k (v512-mul-f32 live (v512-mul-f32 p (v512-cast-i512->f32 eb))))))
            (let* ((s f32x16 (v512-add-f32 hi e)) (bb f32x16 (v512-sub-f32 s hi)))
              (set! lo (v512-add-f32 lo (v512-add-f32 (v512-sub-f32 hi (v512-sub-f32 s bb)) (v512-sub-f32 e bb))))
              (set! hi s))
            (if (= store 1) (v512-mask-storeu-f32! k tmp (+ tb i) e))))
        (set! i (+ i cnt))))
    (set! i 0)
    (while (< i (if (< e 16) e 16))
      (let ((h f64 (f32->f64 (v512-reduce-add-f32 (v512-maskz-mov-f32 (shl 1 i) hi)))))
        (if (and (= top1 0) (= (f64-ge h 1.0) 1)) (progn (set! h (f64- h 1.0)) (set! top1 1)))
        (set! sum (f64+ sum h)))
      (set! i (+ i 1)))
    (return (f64+ 1.0 (f64+ sum (f32->f64 (v512-reduce-add-f32 lo)))))))

;; True when expert a is better than expert b for top-K: higher raw score wins, equal scores pick the lower
;; index. Scores are read only; a best never overwrites them.
(def- moe-pick-better ((scores (slice f32)) (sb i64) (a i64) (b i64)) -> i64
  (let ((sa f32 (load-f32 scores (+ sb a))) (sbv f32 (load-f32 scores (+ sb b))))
    (if (= (f32-lt sbv sa) 1) (return 1))
    (if (= (f32-lt sa sbv) 1) (return 0))
    (return (if (< a b) 1 0))))

;; True when j is among the first sel picks in tidx[tb..tb+sel).
(def- moe-picked ((tidx (ptr u32 mut)) (tb i64) (sel i64) (j i64)) -> i64
  (let ((q i64 0))
    (while (< q sel)
      (if (= (ptr-load-u32 tidx (+ tb q)) j) (return 1))
      (set! q (+ q 1)))
    (return 0)))

;; K repeated lowest-index scans over raw scores, kept as a reference oracle; the live path uses the heap.
(def- moe-select-scan ((scores (slice f32)) (sb i64) (e i64) (k i64)
                        (tidx (ptr u32 mut)) (tb i64) (slot (ptr u32 mut)) (tb2 i64)) -> i64
  (if (= k 0) (return 0))
  (let ((sel i64 0))
    (while (< sel k)
      (let* ((best i64 -1) (j i64 0))
        (while (< j e)
          (if (= (call-leaf moe-picked tidx tb sel j) 0)
            (if (= best -1) (set! best j)
              (if (= (call-leaf moe-pick-better scores sb j best) 1) (set! best j))))
          (set! j (+ j 1)))
        (ptr-put-u32! tidx (+ tb sel) best)
        (ptr-put-u32! slot (+ tb2 sel) best))
      (set! sel (+ sel 1)))
    (return 0)))

;; Sift-down for the min-heap in tidx[tb..tb+n): the root is the worst retained candidate.
(def- moe-sift-down ((scores (slice f32)) (sb i64) (tidx (ptr u32 mut)) (tb i64) (n i64) (root i64)) -> i64
  (let* ((v i64 (ptr-load-u32 tidx (+ tb root))) (j i64 root))
    (while (< j n)
      (let ((c i64 (+ (* j 2) 1)))
        (if (>= c n) (break))
        (if (< (+ c 1) n)
          (let ((lv i64 (ptr-load-u32 tidx (+ tb c))) (rv i64 (ptr-load-u32 tidx (+ tb (+ c 1)))))
            (if (= (call-leaf moe-pick-better scores sb lv rv) 1) (set! c (+ c 1)))))
        (let ((cv i64 (ptr-load-u32 tidx (+ tb c))))
          (if (= (call-leaf moe-pick-better scores sb v cv) 1)
            (progn (ptr-put-u32! tidx (+ tb j) cv) (set! j c))
            (break)))))
    (ptr-put-u32! tidx (+ tb j) v)
    (return 0)))

;; Heap top-K from K = 1 on in O(E log K + K log K), ending in descending score order.
(def- moe-select-heap ((scores (slice f32)) (sb i64) (e i64) (k i64)
                        (tidx (ptr u32 mut)) (tb i64) (slot (ptr u32 mut)) (tb2 i64)) -> i64
  (if (= k 0) (return 0))
  (let ((i i64 0))
    (while (< i k) (ptr-put-u32! tidx (+ tb i) i) (set! i (+ i 1)))
    (set! i (/ k 2))
    (while (> i 0) (set! i (- i 1)) (call-leaf moe-sift-down scores sb tidx tb k i))
    (set! i k)
    (while (< i e)
      (let ((root i64 (ptr-load-u32 tidx tb)))
        (if (= (call-leaf moe-pick-better scores sb i root) 1)
          (progn (ptr-put-u32! tidx tb i) (call-leaf moe-sift-down scores sb tidx tb k 0))))
      (set! i (+ i 1)))
    (set! i (- k 1))
    (while (> i 0)
      (let ((v i64 (ptr-load-u32 tidx tb)) (w i64 (ptr-load-u32 tidx (+ tb i))))
        (ptr-put-u32! tidx tb w) (ptr-put-u32! tidx (+ tb i) v))
      (call-leaf moe-sift-down scores sb tidx tb i 0)
      (set! i (- i 1)))
    (set! i 0)
    (while (< i k) (ptr-put-u32! slot (+ tb2 i) (ptr-load-u32 tidx (+ tb i))) (set! i (+ i 1)))
    (return 0)))

;; Writes probs and tmp for a token whose max score is infinite: a +inf top splits evenly over top lanes, an
;; all -inf top writes NaN everywhere (since -inf - -inf is NaN). One scalar form shared by both paths, so
;; AVX-512 and scalar can never disagree on infinities. When store is 0 only probs is written (K = 0 skips tmp).
(def- moe-router-inf-preset ((scores (slice f32)) (sb i64) (e i64) (probs (ptr f32 mut)) (pb i64)
                              (tmp (ptr f32 mut)) (tb3 i64) (top f32) (store i64)) -> i64
  (if (= (f32->bits top) 2139095040)
    (let* ((num i64 0) (j i64 0))
      (while (< j e)
        (if (= (f32->bits (load-f32 scores (+ sb j))) 2139095040) (set! num (+ num 1)))
        (set! j (+ j 1)))
      (let* ((inv f32 (f32/ 1.0 (i64->f32 num))) (j2 i64 0))
        (while (< j2 e)
          (let ((q f32 (if (= (f32->bits (load-f32 scores (+ sb j2))) 2139095040) inv 0.0)))
            (ptr-put-f32! probs (+ pb j2) q)
            (if (= store 1) (ptr-put-f32! tmp (+ tb3 j2) q)))
          (set! j2 (+ j2 1)))))
    (let ((qn f32 (bits->f32 2143289344)) (j3 i64 0))
      (while (< j3 e)
        (ptr-put-f32! probs (+ pb j3) qn)
        (if (= store 1) (ptr-put-f32! tmp (+ tb3 j3) qn))
        (set! j3 (+ j3 1)))))
  (return 0))

;; Applies inv to e probs lanes in place, 16 at a time with a masked tail. K = 0 uses this to skip tmp.
(def- moe-router-scale-probs-avx ((probs (ptr f32 mut)) (pb i64) (e i64) (inv f32)) -> i64
  (attrs avx512)
  (let* ((wvec f32x16 (v512-cast-i512->f32 (v512-set1-i32 (f32->bits inv)))) (i i64 0))
    (while (< i e)
      (let* ((cnt i64 (if (< (- e i) 16) (- e i) 16)) (mk i64 (- (shl 1 cnt) 1))
             (v f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 mk probs (+ pb i)) wvec)))
        (if (= cnt 16)
          (v512-storeu-f32! probs (+ pb i) v)
          (v512-mask-storeu-f32! mk probs (+ pb i) v))
        (set! i (+ i cnt))))
    (return 0)))

;; Applies inv to e tmp lanes, writing probs and tmp, 16 at a time with a masked tail.
(def- moe-router-scale-avx ((tmp (ptr f32 mut)) (tb i64) (probs (ptr f32 mut)) (pb i64)
                             (e i64) (inv f32)) -> i64
  (attrs avx512)
  (let* ((wvec f32x16 (v512-cast-i512->f32 (v512-set1-i32 (f32->bits inv)))) (i i64 0))
    (while (< i e)
      (let* ((cnt i64 (if (< (- e i) 16) (- e i) 16)) (mk i64 (- (shl 1 cnt) 1))
             (v f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 mk tmp (+ tb i)) wvec)))
        (if (= cnt 16)
          (progn (v512-storeu-f32! probs (+ pb i) v) (v512-storeu-f32! tmp (+ tb i) v))
          (progn (v512-mask-storeu-f32! mk probs (+ pb i) v) (v512-mask-storeu-f32! mk tmp (+ tb i) v)))
        (set! i (+ i cnt))))
    (return 0)))

;; One router token: stable softmax over E scores, lowest-index top-K pick, optional renorm. When K > 0 tmp
;; holds E probabilities from the softmax pass; K = 0 writes probs directly and skips tmp entirely. Returns 0.
(def- moe-router-row ((ti i64) (e i64) (k i64) (renorm i64) (scores (slice f32)) (sb i64)
                      (probs (ptr f32 mut)) (pb i64) (tidx (ptr u32 mut)) (tb i64)
                      (slot (ptr u32 mut)) (tb2 i64) (tmp (ptr f32 mut)) (tb3 i64)) -> i64
  (let ((nan i64 0))
    (if (and (cpu-has-avx512) (>= e 16))
      (set! nan (call-leaf moe-router-has-nan-avx scores sb e))
      (let ((j0 i64 0))
        (while (< j0 e)
          (if (= (call-leaf moe-f32-isnan (load-f32 scores (+ sb j0))) 1) (set! nan 1))
          (set! j0 (+ j0 1)))))
    (if (= nan 1)
      (let ((qn f32 (bits->f32 2143289344)) (j1 i64 0) (j2 i64 0))
        (while (< j1 e)
          (ptr-put-f32! probs (+ pb j1) qn)
          (set! j1 (+ j1 1)))
        (while (< j2 k)
          (ptr-put-u32! tidx (+ tb j2) j2)
          (ptr-put-u32! slot (+ tb2 j2) j2)
          (set! j2 (+ j2 1)))
        (return 0)))
    (let* ((top f32 (if (and (cpu-has-avx512) (>= e 16))
                       (call-leaf moe-router-max-avx scores sb e)
                       (call-leaf moe-router-max-scalar scores sb e)))
           (sum f64 0.0)
           (store i64 (if (= k 0) 0 1)))
      (if (or (= (f32->bits top) 2139095040) (= (f32->bits top) 4286578688))
        (call-leaf moe-router-inf-preset scores sb e probs pb tmp tb3 top store)
        (progn
          (if (and (cpu-has-avx512) (>= e 16))
            (if (= k 0)
              (set! sum (call-leaf moe-router-exp-avx scores probs pb sb e top 1))
              (set! sum (call-leaf moe-router-exp-avx scores tmp tb3 sb e top 1)))
            (let* ((topd f64 (f32->f64 top)) (j2 i64 0) (s f64 0.0))
              (while (< j2 e)
                (let* ((diff f64 (f64- (f32->f64 (load-f32 scores (+ sb j2))) topd))
                       (cld f64 (if (= (f64-gt -88.0 diff) 1) -88.0 diff))
                       (q f32 (call-leaf moe-exp-f32 (f64->f32 cld))))
                  (if (= k 0)
                    (ptr-put-f32! probs (+ pb j2) q)
                    (ptr-put-f32! tmp (+ tb3 j2) q))
                  (set! s (f64+ s (f32->f64 q))))
                (set! j2 (+ j2 1)))
              (set! sum s)))
          (let* ((inv f32 (if (= (f64-eq sum 0.0) 1) 0.0 (f32/ 1.0 (f64->f32 sum)))))
            (if (and (cpu-has-avx512) (>= e 16))
              (if (= k 0)
                (call-leaf moe-router-scale-probs-avx probs pb e inv)
                (call-leaf moe-router-scale-avx tmp tb3 probs pb e inv))
              (let ((j3 i64 0))
                (while (< j3 e)
                  (let ((q f32 (if (= k 0)
                                 (f32* (ptr-load-f32 probs (+ pb j3)) inv)
                                 (f32* (ptr-load-f32 tmp (+ tb3 j3)) inv))))
                    (ptr-put-f32! probs (+ pb j3) q)
                    (if (= store 1) (ptr-put-f32! tmp (+ tb3 j3) q)))
                  (set! j3 (+ j3 1))))))))
      (if (= k 0) (return 0))
      (if (> k 0)
        (call-leaf moe-select-heap scores sb e k tidx tb slot tb2)
        (call-leaf moe-select-scan scores sb e k tidx tb slot tb2))
      (let* ((work f64 0.0) (j6 i64 0))
        (while (< j6 k)
          (let ((id i64 (ptr-load-u32 tidx (+ tb j6))))
            (set! work (f64+ work (f32->f64 (ptr-load-f32 probs (+ pb id))))))
          (set! j6 (+ j6 1)))
        (if (or (> renorm 0) (= k e))
          (if (= (f64-eq work 0.0) 0)
            (let* ((invw f32 (f32/ 1.0 (f64->f32 work))) (j5 i64 0))
              (while (< j5 k)
                (let ((id i64 (ptr-load-u32 tidx (+ tb j5))))
                  (ptr-put-f32! probs (+ pb id) (f32* (ptr-load-f32 probs (+ pb id)) invw)))
                (set! j5 (+ j5 1)))))))
    (return 0))))

;; ---- Router: public dispatcher ----

;; Stable per-token softmax over E experts, deterministic lowest-index top-K selection by raw score, and optional
;; top-K weight renormalization so the selected weights sum to 1 when renorm is nonzero or K = E. All lengths are
;; checked first; a null scratch buffer or K above E returns -1 before any write. tmp must hold rows*K + rows*E
;; words. K = 0 returns 0 with full softmax probabilities and no picks.
(def v512_moe_router_topk_softmax_f32 ((rows i64) (e i64) (k i64) (renorm i64) (scores (slice f32))
                                        (probs (ptr f32 mut)) (plen i64) (tidx (ptr u32 mut)) (slot (ptr u32 mut))
                                        (tmp (ptr f32 mut)) (tmp_len i64)) -> i64
  (if (or (= (slice-addr scores) 0) (ptr-null? probs) (ptr-null? tidx) (ptr-null? slot) (ptr-null? tmp)
          (< rows 0) (< e 0) (< k 0) (< renorm 0) (< tmp_len 0) (> rows 1073741824) (> e 1073741824) (> k 1073741824)
          (> k e))
    (return -1))
  (if (or (= (call-leaf moe-mul-ok rows k) 0)
          (= (call-leaf moe-mul-ok rows e) 0)
          (= (call-leaf moe-mul-ok rows 4) 0)
          (= (call-leaf moe-fits rows e e (len scores)) 0)
          (= (call-leaf moe-fits rows e e plen) 0))
    (return -1))
  (if (= (call-leaf moe-mul-ok rows (+ k e)) 0) (return -1))
  (if (> (+ (* rows k) (* rows e)) tmp_len) (return -1))
  (let* ((sba u64 (slice-addr scores)) (pba u64 (ptr-addr probs)) (iba u64 (ptr-addr tidx))
         (sla u64 (ptr-addr slot)) (tba u64 (ptr-addr tmp))
         (seby i64 (* 4 (* rows e))) (peby i64 (* 4 (* rows e)))
         (kby i64 (* 4 (* rows k))) (tby i64 (* 4 (+ (* rows k) (* rows e)))))
    (if (or (!= (call-leaf v512_moe_check_overlap sba seby pba peby) 0)
            (!= (call-leaf v512_moe_check_overlap sba seby iba kby) 0)
            (!= (call-leaf v512_moe_check_overlap sba seby sla kby) 0)
            (!= (call-leaf v512_moe_check_overlap sba seby tba tby) 0)
            (!= (call-leaf v512_moe_check_overlap pba peby iba kby) 0)
            (!= (call-leaf v512_moe_check_overlap pba peby sla kby) 0)
            (!= (call-leaf v512_moe_check_overlap pba peby tba tby) 0)
            (!= (call-leaf v512_moe_check_overlap iba kby sla kby) 0)
            (!= (call-leaf v512_moe_check_overlap iba kby tba tby) 0)
            (!= (call-leaf v512_moe_check_overlap sla kby tba tby) 0))
      (return -1)))
  (if (or (= rows 0) (= e 0)) (return 0))
  (let ((ti i64 0))
    (while (< ti rows)
      (call-leaf moe-router-row ti e k renorm scores (* ti e) probs (* ti e) tidx (* ti k) slot (* ti k)
                 tmp (+ (* ti e) (* rows k)))
      (set! ti (+ ti 1)))
    (return 0)))
