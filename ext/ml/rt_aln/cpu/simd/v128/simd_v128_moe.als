;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_moe.als -- Portable 128-bit Mixture-of-Experts kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S: no allocation, no libc, no imports, no statics, no atomics. One source for x86-64
;;; (SSE2) and AArch64 (baseline NEON-v2); only portable 4-lane v128 leaves are used, so one source builds two
;;; objects, one for each target family. Bare-metal targets have no undefined symbols (nm -u is empty); Linux has no undefined symbols either.
;;; Build with --allow-fp-simd --verify-ir:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_moe.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --ir-verify-bin build/alien-ir-verify --quoted-def v128-moe-x64 --out-obj simd_v128_moe.o
;;; or --target x86-64-none with the same --quoted-def. Elements stay in f32 lanes; thresholds and the exact
;;; recompute use f64.
;;;
;;; Target selection via --quoted-def (Typed Alien-S has no arch-id query, so the caller picks address validation
;;; at compile time to match --target):
;;;   --quoted-def v128-moe-x64 for --target x86-64-linux and x86-64-none.
;;;     Keeps full 64-bit checks: null means the tagged address is zero, any non-wrapping 64-bit range is valid,
;;;     and different top bytes are different memory (tagged aliases are disjoint).
;;;   --quoted-def v128-moe-a64 for --target aarch64-linux and aarch64-none.
;;;     Applies AArch64 top-byte-ignore (TBI): each address is untagged with addr AND 0x00ffffffffffffff before
;;;     validation, a span is null when its untagged address is zero (so 0xb400000000000000 counts as null), and
;;;     a span is valid only when untagged address plus length is at most 2^56 (crossing 2^56 is refused). The
;;;     same low 56 bits under 0xb4 vs 0xb5, or 0xb4 vs untagged, is the same memory for overlap purposes. Memory
;;;     access keeps the original tagged pointer (hardware ignores the top byte); only validation untags.
;;; Always pass the entry matching the target; mixing (for example x64 defs on an aarch64 target) misvalidates
;;; tagged addresses. Inner quoted forms start at column zero so the test fault mutator (which searches for a
;;; newline followed by "(def") keeps working without changes.
;;;
;;; Stateless dispatch: v128_moe_init(off) returns a caller-owned mode token. Pass it as the final simd argument
;;; to every kernel, including to v128_moe_has_simd/active. A hosted caller passes getenv("ALIEN_NO_SIMD") != NULL
;;; as off. Nothing is cached globally; reinitialization and concurrent independent modes are safe. Kernels never
;;; probe the CPU themselves: simd = 1 runs the 4-lane v128 leaves, any other token runs the tight scalar loop.
;;;
;;; Width policy: kernels with fewer than 8 lanes in the vectorized dimension go straight to the tight scalar
;;; loop with no vector prologue, so tiny widths cannot regress below scalar; wider shapes use 4-lane v128.
;;; Every kernel returns 0 on success in both modes, empty work included, and -1 on a validation error. The
;;; status never reports which path ran; the test proves dispatch with a marked copy of the vector leaves.
;;;
;;; The three entry points below implement the MoE token path. Each entry point validates every argument before
;;; any write, then dispatches on the caller-owned simd token and the width. Gather vectorizes the copy 4 lanes
;;; at a time with a scalar tail; combine vectorizes the FMA fold 4 lanes at a time with a scalar tail; the
;;; router vectorizes max, stable exp (range-reduced, 2^k construction from integer bits, f64 sum) and the
;;; divide, and keeps deterministic lowest-index selection scalar. The router picks top-K by raw score, never by
;;; softmax probability, so probabilities that underflow to 0.0 can never merge distinct scores into a tie.
;;;
;;; Combine accuracy: gather is a bit-exact copy per lane. Combine accumulates each 4-wide chunk in one v128
;;; across K experts, stores it once, and recomputes only the lanes of a non-finite chunk (Inf or NaN) in exact
;;; scalar f64 rounded once to f32. Finite chunks are never rescanned and inputs are never pre-scanned. Versus
;;; the exact f64 weighted sum, finite-lane error is bounded by normal f32 accumulation order (tested below
;;; 1e-6 relative to the sum of |terms| for K <= 8); the vector FMA order and the scalar f32 order both stay
;;; inside that bound and are NOT bit-identical to each other. Past the round-to-nearest midpoint (2 - 2^-24) *
;;; 2^127 the exact lane writes the Inf bits without an FP exception, between FLT_MAX and the midpoint it writes
;;; FLT_MAX (the f32 path itself may still set FE_OVERFLOW or FE_INVALID for extreme finite intermediates). NaN
;;; inputs propagate as NaN.
;;; Router exp accuracy: scalar e^z uses degree-5 factored minimax on [-ln2/2, ln2/2] after k = round(z / ln2)
;;; reduction, clamped at -88.0; v128 e^z uses degree-6 Taylor on the same remainder with k = round(z / ln2),
;;; clamped into [-88.0, 0] with a vector max. At the clamp k is -127, so the lane becomes exactly 0.0 on both
;;; paths, and no scale has to multiply it into a slow subnormal. Both build 2^k from integer bits. For z in [-87.34, 0] the normal result has |relative error| below 3e-7. Softmax
;;; probabilities match the f64 oracle within 1e-5 absolute, and within 1e-5 relative where the oracle value is
;;; at least 2^-126 (the smallest normal); below that f32 underflows to 0.0, so tiny probabilities carry only an
;;; absolute-error bound. Selection reads raw scores with a separate picked set (tidx itself) and never
;;; overwrites scores, so read-only score slices stay valid. Equal scores pick the lowest index. A NaN score in
;;; any position makes every probability of that token NaN; selection then emits the lowest indices
;;; deterministically. A +inf top splits evenly over top lanes (1/count each, 0 elsewhere); an all -inf token
;;; gives NaN probabilities. Both infinities take one scalar form on both paths, so vector and scalar agree bit
;;; for bit there. Selection is a min-heap over tidx in O(E log K + K log K) from K = 1 on, with the same total
;;; order, then a heap sort to descending score order.
;;;
;;; Exports:
;;;   v128_moe_gather_rows_f32        dst[t] = src[idx[t]] over D lanes; rows are strided, tails are scalar
;;;   v128_moe_weighted_combine_f32   out[t] = sum_k w[t,k] * expert_out[slot[t,k]], rounded after each step or fused
;;;   v128_moe_router_topk_softmax_f32 stable per-token softmax, lowest-index top-K pick, optional renorm
;;;   v128_moe_check_overlap          -1 when a byte range wraps past 2^64 (x64) or breaks TBI (a64), 1 when
;;;                                   half-open ranges share a byte. The x64 wrap test is last-byte-precise:
;;;                                   a range ending exactly at 2^64 (last byte 2^64 - 1) is valid, and empty
;;;                                   spans never overlap. This matches the AArch64 rule where an untagged end
;;;                                   exactly at 2^56 is valid.
;;;   v128_moe_init                   caller-owned mode token: 1 for SIMD, 0 for scalar (off != 0 gives 0)
;;;   v128_moe_has_simd               1 when the token selects the v128 path, else 0
;;;   v128_moe_active                 same contract as has_simd, mirroring the dispatch indicator
;;;
;;; Calling convention:
;;;   - A buffer is (base address, declared element count). f32 buffers count f32 elements; u32 buffers count
;;;     32-bit words; the mask-free MoE ABI needs no byte buffers. Slices travel as (pointer, length) pairs,
;;;     with a trailing caller-owned simd token.
;;;   - Every kernel validates ALL arguments before an empty early return, including row counts and index ranges
;;;     that a zero-width operand would otherwise skip. It returns -1 before any write on a null base, a negative
;;;     dimension or length, a dimension above 2^30, a product above 2^60 elements, an operand that does not fit
;;;     its declared count, an idx or slot outside [0, E), K > E, a wrapped byte range, or an output that overlaps
;;;     an operand it reads. It returns 0 on every success, scalar, vector and empty work alike, and writes
;;;     nothing when rows = 0 or D = 0 (router: rows = 0 or E = 0). The 2^30 dimension caps bound every
;;;     product and sum before any byte offset is formed, except the router's rows * (K + E), which keeps a
;;;     division guard of its own. Every idx and slot is range-checked before anything dereferences memory.
;;;   - Gather allows dst == src only when idx[t] == t for every t AND ldst == lds; any other in-place permutation,
;;;     any stride mismatch under an identical base (dst rows would overwrite unread src rows when ldst differs
;;;     from lds), or any partial overlap of dst with src or idx is rejected. Combine allows no overlap at all
;;;     between out and expert_out, weights or slot. Router requires scores, probs, tidx, slot and tmp spans to be
;;;     pairwise disjoint.
;;;   - Router scores, probabilities and weights are f32. topk_idx and topk_slot are u32 words holding [0, E). E is
;;;     the expert count, K the top-K depth; the router requires K <= E, and K = 0 returns cleanly with no picks
;;;     and no renorm division. tmp must hold rows*K + rows*E words: the E-word scratch for token t starts at
;;;     rows*K + t*E and the leading rows*K words are reserved. When renorm is nonzero or K = E the selected
;;;     probabilities are divided by their f64 sum so the top-K entries sum to 1 within roundoff; a zero sum
;;;     leaves probabilities unchanged.
;;;   - Gather bounds are checked per row, so an idx at or past E fails the whole call before any write. The check
;;;     must finish before the copy starts: the v128 leaves never span a call-leaf helper with live vectors.
;;;
;;; Semantics notes:
;;;   - Gather is a bit-exact copy per lane, so scalar tails copy exactly what the vector body would.
;;;   - Combine runs the f32 path first, then recomputes only the non-finite lanes of a flagged chunk in exact
;;;     f64, so finite extremes never clamp and inputs are never pre-scanned.

;; Shared kernels and arch-independent helpers. Extracted only as part of
;; v128-moe-x64 or v128-moe-a64, never alone (address helpers come from
;; the matching addr group).
(def v128-moe-common ()
  '(
;; True when a * b stays at or below 2^60 elements. Callers have already refused negative and over-cap
;; dimensions, so only the product itself needs a guard here, and the division runs before any multiplication.
;; The one product the 2^30 dimension caps do not already bound is the router's rows * (K + E): every other
;; product multiplies two capped dimensions, or a strided span that moe-fits bounds, and cannot pass 2^60.
(def- moe-mul-ok ((a i64) (b i64)) -> i64
  (if (= b 0) (return 1))
  (return (if (> a (/ 1152921504606846976 b)) 0 1)))

;; Returns 1 when r rows of c columns with leading dimension ld fits in len elements. The caps keep the span in
;; range by construction, because r, c and ld all stay at or below 2^30 with ld >= c, so (r - 1) * ld + c can
;; reach 2^60 but never pass it and no overflow guard is needed before the product. Declared ranges govern even
;; when r or c is zero: ld < c and negative lengths still reject.
(def- moe-fits ((r i64) (c i64) (ld i64) (len i64)) -> i64
  (if (or (< r 0) (< c 0) (< len 0) (< ld c) (> ld 1073741824) (> r 1073741824)
          (> c 1073741824))
    (return 0))
  (if (or (= r 0) (= c 0)) (return 1))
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

;; True when slot holds rows * k words each below E; an empty table passes. The dispatcher's 2^30 caps on
;; rows and k keep the product at or below 2^60, so this leaf can form it directly.
(def- moe-slots-ok ((slot (ptr u32)) (rows i64) (k i64) (e i64)) -> i64
  (let ((ti i64 0) (end i64 (* rows k)))
    (while (< ti end)
      (if (>= (ptr-load-u32 slot ti) e) (return 0))
      (set! ti (+ ti 1)))
    (return 1)))

;; True when a scalar f32 is Inf or NaN (exponent all ones), so a combine lane needs the exact recompute.
(def- moe-f32-nonfinite ((x f32)) -> i64
  (return (if (= (bit-and (f32->bits x) 2139095040) 2139095040) 1 0)))

;; True when a scalar f32 is NaN (exponent all ones, mantissa nonzero). Integer ops only, so an sNaN input never
;; raises FE_INVALID here.
(def- moe-f32-isnan ((x f32)) -> i64
  (return (if (> (bit-and (f32->bits x) 2147483647) 2139095040) 1 0)))

;; Rounds an f64 combine sum to f32 once. At or past the round-to-nearest midpoint (2 - 2^-24) * 2^127 it
;; writes the inf bits, because the exact midpoint itself belongs to Inf and a plain conversion would also
;; raise overflow here. Below the midpoint the conversion already does the right thing on both signs, the
;; band between FLT_MAX and the midpoint included, so that band needs no branch of its own.
(def- moe-f64-to-f32 ((x f64)) -> f32
  (let ((thr f64 (bits->f64 0x47effffff0000000)))
    (if (= (f64-ge x thr) 1) (return (bits->f32 2139095040)))
    (if (= (f64-le x (f64- 0.0 thr)) 1) (return (bits->f32 4286578688)))
    (return (f64->f32 x))))

;; Exact f64 form of one combine lane: f64 sum of f32 weights times f32 expert lanes, rounded once to f32.
(def- moe-exact-lane ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (ptr f32))
                      (slot (ptr u32)) (base i64) (k i64) (j i64)) -> i64
  (let* ((sum f64 0.0) (q i64 0))
    (while (< q k)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 w (+ base q)))
                                 (f32->f64 (ptr-load-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) j))))))
      (set! q (+ q 1)))
    (ptr-put-f32! out (+ o j) (call-leaf moe-f64-to-f32 sum))
    (return 0)))

;; Exact f64 repair for lanes [j, j + n) of one combine row, called only when a 4-wide chunk held a non-finite
;; lane. Only non-finite lanes are rewritten, so finite neighbours keep their f32 accumulation bit for bit.
(def- moe-exact-chunk ((out (ptr f32 mut)) (o i64) (eo (ptr f32)) (lde i64) (w (ptr f32))
                        (slot (ptr u32)) (base i64) (k i64) (j i64) (n i64)) -> i64
  (let ((q i64 0))
    (while (< q n)
      (if (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o (+ j q)))) 1)
        (call-leaf moe-exact-lane out o eo lde w slot base k (+ j q)))
      (set! q (+ q 1)))
    (return 0)))

;; Scalar-path repair: recomputes every output lane that is non-finite in exact f64; finite lanes are left
;; alone. The scalar rescan visits every lane with the integer exponent mask in moe-f32-nonfinite; no f32 sum
;; ever decides. The v128 path flags chunks with a stored-lane scan and repairs those chunks instead.
(def- moe-combine-fixup ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                         (w (ptr f32)) (slot (ptr u32)) (k i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let* ((o i64 (* ti ldo)) (base i64 (* ti k)) (j i64 0))
        (while (< j d)
          (if (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o j))) 1)
            (call-leaf moe-exact-lane out o eo lde w slot base k j))
          (set! j (+ j 1))))
      (set! ti (+ ti 1)))
    (return 0)))

;; Both requested architectures have baseline v128. Off is a host policy bit, never a CPU probe.
(def v128_moe_init ((off i64)) -> i64 (return (if (= off 0) 1 0)))

;; Inspect a caller-owned token, with no mutable module state.
(def v128_moe_has_simd ((simd i64)) -> i64 (return (if (= simd 1) 1 0)))

;; Mirror the dispatch indicator with the same stateless contract.
(def v128_moe_active ((simd i64)) -> i64 (return (call-leaf v128_moe_has_simd simd)))

;; ---- Gather: scalar ----

;; Copies each row t of dst from row idx[t] of src over D lanes from stride-laden bases. In-place dst = src stays
;; safe because the dispatcher allows it only for identity indices with ldst == lds, which copies each row onto
;; itself.
(def- moe-gather-scalar ((rows i64) (d i64) (dst (ptr f32 mut)) (src (ptr f32)) (lds i64) (idx (ptr u32)) (ldst i64))
  -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let ((s i64 (* (ptr-load-u32 idx ti) lds)) (j i64 0))
        (while (< j d)
          (ptr-put-f32! dst (+ (* ti ldst) j) (load-f32 src (+ s j)))
          (set! j (+ j 1))))
      (set! ti (+ ti 1)))
    (return 0)))

;; ---- Gather: v128 ----

;; One row of the gather over 4 lanes at a time, with a scalar tail for the last 1..3 lanes. The scalar tail
;; touches exactly the remaining lanes, so a tail may end inside an unmapped page.
(def- moe-gather-v128-row ((dst (ptr f32 mut)) (o i64) (src (ptr f32)) (s i64) (d i64)) -> i64
  (let ((j i64 0))
    (while (<= j (- d 4))
      (put-v128-f32! dst (+ o j) (load-v128-f32 src (+ s j)))
      (set! j (+ j 4)))
    (while (< j d)
      (put-f32! dst (+ o j) (load-f32 src (+ s j)))
      (set! j (+ j 1)))
    (return 0)))

;; One row of the gather over rows * D lanes, resolved through idx[t] before the v128 row helper runs.
(def- moe-gather-v128 ((rows i64) (d i64) (dst (ptr f32 mut)) (src (ptr f32)) (lds i64) (idx (ptr u32)) (ldst i64))
  -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (call-leaf moe-gather-v128-row dst (* ti ldst) src (* (ptr-load-u32 idx ti) lds) d)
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
;; bounds-checked against E before any write; a violation returns -1 and writes nothing. Success returns 0 on
;; both paths. An identical dst and src base is allowed only for identity indices with
;; ldst == lds; any stride mismatch there would let an early dst row overwrite a later unread src row, so it is
;; rejected.
(def v128_moe_gather_rows_f32 ((rows i64) (d i64) (dst (ptr f32 mut)) (dlen i64) (src (ptr f32)) (srclen i64)
                               (lds i64) (idx (ptr u32)) (e i64) (ldst i64) (simd i64)) -> i64
  (if (or (< (call-leaf moe-span4 (ptr-addr dst) dlen dlen) 0)
          (< (call-leaf moe-span4 (ptr-addr src) srclen srclen) 0)
          (< (call-leaf moe-span4 (ptr-addr idx) rows rows) 0)
          (< rows 0) (< d 0) (< lds 0) (< ldst 0) (< e 0) (> rows 1073741824) (> d 1073741824)
          (> lds 1073741824) (> ldst 1073741824))
    (return -1))
  (if (or (= (call-leaf moe-fits rows d ldst dlen) 0)
          (= (call-leaf moe-fits e d lds srclen) 0))
    (return -1))
  (let ((db u64 (ptr-addr dst)) (sb u64 (ptr-addr src)) (ib u64 (ptr-addr idx))
        (dby i64 (call-leaf moe-span-bytes rows d ldst)) (sby i64 (call-leaf moe-span-bytes e d lds))
        (iby i64 (* 4 rows)))
    (if (or (= (call-leaf v128_moe_check_overlap db dby db 0) -1)
            (= (call-leaf v128_moe_check_overlap sb sby sb 0) -1)
            (= (call-leaf v128_moe_check_overlap ib iby ib 0) -1)
            (!= (call-leaf v128_moe_check_overlap db dby ib iby) 0)
            (and (!= db sb) (!= (call-leaf v128_moe_check_overlap db dby sb sby) 0)))
      (return -1))
    (if (and (= db sb) (or (!= ldst lds) (= (call-leaf moe-gather-ident idx rows) 0))) (return -1)))
  (if (and (> rows 0) (= (call-leaf moe-idx-ok idx rows e) 0)) (return -1))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (= simd 1) (>= d 8))
    (progn (call-leaf moe-gather-v128 rows d dst src lds idx ldst) (return 0)))
  (progn (call-leaf moe-gather-scalar rows d dst src lds idx ldst) (return 0)))

;; ---- Weighted combine: scalar ----

;; out[t] = sum_k w[t,k] * expert_out[slot[t,k]] over D lanes, with weight and slot rows at stride K. Each slot was
;; range-checked by the entry point, so every load stays inside expert_out.
(def- moe-combine-scalar ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                          (w (ptr f32)) (slot (ptr u32)) (k i64)) -> i64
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

;; ---- Weighted combine: v128 ----

;; Folds each 4-wide chunk of K slot rows into one v128 accumulator and stores it once, so K experts cost one
;; read and one write per chunk instead of one round trip per expert. The stored lanes are rescanned with the
;; integer exponent mask (no FP exception can fire there); only a chunk holding a non-finite lane takes the
;; exact f64 repair pass. The scalar tail handles the last 1..3 lanes with the same f32 order as the scalar leaf.
;; There is no vector padding: an infinite weight can never form Inf * 0 outside D.
(def- moe-combine-v128 ((rows i64) (d i64) (out (ptr f32 mut)) (ldo i64) (eo (ptr f32)) (lde i64)
                       (w (ptr f32)) (slot (ptr u32)) (k i64)) -> i64
  (let ((ti i64 0))
    (while (< ti rows)
      (let* ((o i64 (* ti ldo)) (base i64 (* ti k)) (j i64 0))
        (while (<= j (- d 4))
          (let ((acc f32x4 (v128-splat-f32 0.0)) (q i64 0))
            (while (< q k)
              (let* ((weight f32 (load-f32 w (+ base q)))
                     (wvec f32x4 (v128-splat-f32 weight))
                     (s i64 (* (ptr-load-u32 slot (+ base q)) lde)))
                (set! acc (v128-fma-f32 acc wvec (load-v128-f32 eo (+ s j)))))
              (set! q (+ q 1)))
            (put-v128-f32! out (+ o j) acc)
            (if (or (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o j))) 1)
                    (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o (+ j 1)))) 1)
                    (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o (+ j 2)))) 1)
                    (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o (+ j 3)))) 1))
              (call-leaf moe-exact-chunk out o eo lde w slot base k j 4)))
          (set! j (+ j 4)))
        (let ((jt i64 j))
          (while (< jt d)
            (let ((sum f32 0.0) (q i64 0))
              (while (< q k)
                (set! sum (f32+ sum (f32* (load-f32 w (+ base q))
                                          (ptr-load-f32 eo (+ (* (ptr-load-u32 slot (+ base q)) lde) jt)))))
                (set! q (+ q 1)))
              (ptr-put-f32! out (+ o jt) sum)
              (if (= (call-leaf moe-f32-nonfinite (ptr-load-f32 out (+ o jt))) 1)
                (call-leaf moe-exact-lane out o eo lde w slot base k jt)))
            (set! jt (+ jt 1)))))
      (set! ti (+ ti 1)))
    (return 0)))

;; ---- Combine: public dispatcher ----

;; out[t, d] = sum_{k<K} w[t,k] * expert_out[slot[t,k], d] over D lanes. Every slot is bounds-checked against E up
;; front, so an invalid slot returns -1 and writes nothing. An out overlap with expert_out, weights or slot is
;; also rejected. Success returns 0 on both paths.
(def v128_moe_weighted_combine_f32 ((rows i64) (d i64) (out (ptr f32 mut)) (olen i64) (ldo i64) (eo (ptr f32)) (elen i64)
                                     (lde i64) (w (ptr f32)) (wlen i64) (slot (ptr u32)) (k i64) (e i64) (simd i64)) -> i64
  (if (or (< (call-leaf moe-span4 (ptr-addr out) olen olen) 0)
          (< (call-leaf moe-span4 (ptr-addr eo) elen elen) 0)
          (< (call-leaf moe-span4 (ptr-addr w) wlen wlen) 0)
          (< (call-leaf moe-span4 (ptr-addr slot) (* rows k) (* rows k)) 0)
          (< rows 0) (< d 0) (< ldo 0) (< lde 0) (< k 0) (< e 0)
          (> rows 1073741824) (> d 1073741824) (> ldo 1073741824) (> lde 1073741824) (> k 1073741824)
          (> k e))
    (return -1))
  (if (or (= (call-leaf moe-fits rows d ldo olen) 0)
          (= (call-leaf moe-fits e d lde elen) 0))
    (return -1))
  (if (> (* rows k) wlen) (return -1))
  (let* ((ob u64 (ptr-addr out)) (eb u64 (ptr-addr eo)) (wb u64 (ptr-addr w)) (sb u64 (ptr-addr slot))
         (oby i64 (call-leaf moe-span-bytes rows d ldo)) (eby i64 (call-leaf moe-span-bytes e d lde))
         (wby i64 (* 4 (* rows k))) (sby i64 (* 4 (* rows k))))
    (if (or (= (call-leaf v128_moe_check_overlap ob oby ob 0) -1)
            (= (call-leaf v128_moe_check_overlap eb eby eb 0) -1)
            (= (call-leaf v128_moe_check_overlap wb wby wb 0) -1)
            (= (call-leaf v128_moe_check_overlap sb sby sb 0) -1)
            (!= (call-leaf v128_moe_check_overlap ob oby eb eby) 0)
            (!= (call-leaf v128_moe_check_overlap ob oby wb wby) 0)
            (!= (call-leaf v128_moe_check_overlap ob oby sb sby) 0)) (return -1)))
  (if (= (call-leaf moe-slots-ok slot rows k e) 0) (return -1))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (= simd 1) (>= d 8))
    (progn (call-leaf moe-combine-v128 rows d out ldo eo lde w slot k) (return 0)))
  (progn (call-leaf moe-combine-scalar rows d out ldo eo lde w slot k) (return 0)))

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
(def- moe-router-max-scalar ((scores (ptr f32)) (sb i64) (e i64)) -> f32
  (let ((m f32 (load-f32 scores sb)) (j i64 1))
    (while (< j e)
      (set! m (f32-max (load-f32 scores (+ sb j)) m))
      (set! j (+ j 1)))
    (return m)))

;; Vector maximum of scores[sb..sb+e); full 4-lane vectors plus a scalar tail so no lane past E is ever loaded.
(def- moe-router-max-v128 ((scores (ptr f32)) (sb i64) (e i64)) -> f32
  (let ((m f32x4 (v128-splat-f32 (load-f32 scores sb))) (i i64 0))
    (while (<= i (- e 4))
      (set! m (v128-f32x4-max (load-v128-f32 scores (+ sb i)) m))
      (set! i (+ i 4)))
    (let ((top f32 (v128-extract-f32 m 0)))
      (set! top (f32-max (v128-extract-f32 m 1) top))
      (set! top (f32-max (v128-extract-f32 m 2) top))
      (set! top (f32-max (v128-extract-f32 m 3) top))
      (while (< i e)
        (set! top (f32-max (load-f32 scores (+ sb i)) top))
        (set! i (+ i 1)))
      (return top))))

;; Returns 1 when scores[sb..sb+e) holds a NaN, else 0. Integer ops only (|x| > Inf iff NaN, via the
;; moe-f32-isnan bit test), so no FP exception can fire here. Shared by both paths, so NaN handling agrees.
(def- moe-router-has-nan ((scores (ptr f32)) (sb i64) (e i64)) -> i64
  (let ((j i64 0))
    (while (< j e)
      (if (= (call-leaf moe-f32-isnan (load-f32 scores (+ sb j))) 1) (return 1))
      (set! j (+ j 1)))
    (return 0)))

;; Scalar stable exp(x - top) over e lanes into dest[db..db+e), returning the f64 sum. Each lane is clamped at
;; -88.0 before the scalar exp leaf, so deep underflow counts as zero.
(def- moe-router-exp-scalar ((scores (ptr f32)) (sb i64) (e i64) (top f32) (dest (ptr f32 mut)) (db i64)) -> f64
  (let* ((topd f64 (f32->f64 top)) (j i64 0) (s f64 0.0))
    (while (< j e)
      (let* ((diff f64 (f64- (f32->f64 (load-f32 scores (+ sb j))) topd))
             (cld f64 (if (= (f64-gt -88.0 diff) 1) -88.0 diff))
             (q f32 (call-leaf moe-exp-f32 (f64->f32 cld))))
        (put-f32! dest (+ db j) q)
        (set! s (f64+ s (f32->f64 q))))
      (set! j (+ j 1)))
    (return s)))

;; Vector stable exp(x - top) over e lanes into dest[db..db+e), returning the f64 sum. Each 4-lane block is
;; clamped with a vector max into [-88.0, 0] before the degree-6 Taylor poly. k is -127 there, whose exponent
;; field is 0, so the lane is exactly 0.0 as in the scalar leaf. The scalar tail uses that leaf's clamp and poly.
;; Per-lane results are widened to f64 once for the running sum. z = x - top can only overflow towards -inf
;; (x <= top always); the clamp absorbs that, but a gap above FLT_MAX raises FE_OVERFLOW, on this path only.
(def- moe-router-exp-v128 ((scores (ptr f32)) (sb i64) (e i64) (top f32) (dest (ptr f32 mut)) (db i64)) -> f64
  (let* ((vt f32x4 (v128-splat-f32 top)) (cut f32x4 (v128-splat-f32 -88.0))
         (log2e f32x4 (v128-splat-f32 1.44269504)) (one f32x4 (v128-splat-f32 1.0))
         (half f32x4 (v128-splat-f32 0.5)) (i i64 0) (sum f64 0.0))
    (while (<= i (- e 4))
      (let* ((x f32x4 (load-v128-f32 scores (+ sb i)))
             (z f32x4 (v128-f32x4-max cut (v128-f32x4-sub x vt)))
             (q i32x4 (v128-f32x4->i32x4 (v128-f32x4-mul z log2e)))
             (kf f32x4 (v128-i32x4->f32x4 q))
             (r f32x4 (v128-f32x4-sub (v128-f32x4-sub z (v128-f32x4-mul kf (v128-splat-f32 0.693359375)))
                                      (v128-f32x4-mul kf (v128-splat-f32 -0.000212194440))))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul r (v128-splat-f32 0.001388888889)) (v128-splat-f32 0.008333333333)))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul p r) (v128-splat-f32 0.041666666667)))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul p r) (v128-splat-f32 0.166666666667)))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul p r) half))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul p r) one))
             (p f32x4 (v128-f32x4-add (v128-f32x4-mul p r) one))
             (bits i32x4 (v128-i32x4-shl (v128-i32x4-add q (v128-splat-i32 127)) 23))
             (ev f32x4 (v128-f32x4-mul p (v128-shuffle-f32 bits bits 228))))
        (put-v128-f32! dest (+ db i) ev)
        (set! sum (f64+ sum (f32->f64 (v128-extract-f32 ev 0))))
        (set! sum (f64+ sum (f32->f64 (v128-extract-f32 ev 1))))
        (set! sum (f64+ sum (f32->f64 (v128-extract-f32 ev 2))))
        (set! sum (f64+ sum (f32->f64 (v128-extract-f32 ev 3)))))
      (set! i (+ i 4)))
    (let ((topd f64 (f32->f64 top)))
      (while (< i e)
        (let* ((diff f64 (f64- (f32->f64 (load-f32 scores (+ sb i))) topd))
               (cld f64 (if (= (f64-gt -88.0 diff) 1) -88.0 diff))
               (q f32 (call-leaf moe-exp-f32 (f64->f32 cld))))
          (put-f32! dest (+ db i) q)
          (set! sum (f64+ sum (f32->f64 q))))
        (set! i (+ i 1))))
    (return sum)))

;; True when expert a is better than expert b for top-K: higher raw score wins, equal scores pick the lower
;; index. Scores are read only; a best never overwrites them.
(def- moe-pick-better ((scores (ptr f32)) (sb i64) (a i64) (b i64)) -> i64
  (let ((sa f32 (load-f32 scores (+ sb a))) (sbv f32 (load-f32 scores (+ sb b))))
    (if (= (f32-lt sbv sa) 1) (return 1))
    (if (= (f32-lt sa sbv) 1) (return 0))
    (return (if (< a b) 1 0))))

;; Sift-down for the min-heap in tidx[tb..tb+n): the root is the worst retained candidate.
(def- moe-sift-down ((scores (ptr f32)) (sb i64) (tidx (ptr u32 mut)) (tb i64) (n i64) (root i64)) -> i64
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
(def- moe-select-heap ((scores (ptr f32)) (sb i64) (e i64) (k i64)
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

;; Writes the probabilities of a token whose max score is infinite: a +inf top splits evenly over top lanes, an
;; all -inf top writes NaN everywhere (since -inf - -inf is NaN). One scalar form shared by both paths, so vector
;; and scalar can never disagree on infinities. Scratch stays untouched here, since nothing reads it back.
(def- moe-router-inf-preset ((scores (ptr f32)) (sb i64) (e i64) (probs (ptr f32 mut)) (pb i64) (top f32)) -> i64
  (if (= (f32->bits top) 2139095040)
    (let* ((num i64 0) (j i64 0))
      (while (< j e)
        (if (= (f32->bits (load-f32 scores (+ sb j))) 2139095040) (set! num (+ num 1)))
        (set! j (+ j 1)))
      (let* ((inv f32 (f32/ 1.0 (i64->f32 num))) (j2 i64 0))
        (while (< j2 e)
          (ptr-put-f32! probs (+ pb j2)
                        (if (= (f32->bits (load-f32 scores (+ sb j2))) 2139095040) inv 0.0))
          (set! j2 (+ j2 1)))))
    (let ((qn f32 (bits->f32 2143289344)) (j3 i64 0))
      (while (< j3 e)
        (ptr-put-f32! probs (+ pb j3) qn)
        (set! j3 (+ j3 1)))))
  (return 0))

;; Applies inv to the e unnormalized lanes in src and writes the probabilities, 4 at a time with a scalar tail.
;; The scratch keeps the unnormalized values, since no later pass reads it and a second store would be waste.
(def- moe-router-scale-v128 ((src (ptr f32)) (tb i64) (probs (ptr f32 mut)) (pb i64)
                              (e i64) (inv f32)) -> i64
  (let ((wvec f32x4 (v128-splat-f32 inv)) (i i64 0))
    (while (<= i (- e 4))
      (put-v128-f32! probs (+ pb i) (v128-f32x4-mul (load-v128-f32 src (+ tb i)) wvec))
      (set! i (+ i 4)))
    (while (< i e)
      (ptr-put-f32! probs (+ pb i) (f32* (load-f32 src (+ tb i)) inv))
      (set! i (+ i 1)))
    (return 0)))

;; Applies inv to e probs lanes in place, 4 at a time with a scalar tail. K = 0 uses this to skip tmp.
(def- moe-router-scale-probs-v128 ((probs (ptr f32 mut)) (pb i64) (e i64) (inv f32)) -> i64
  (let ((wvec f32x4 (v128-splat-f32 inv)) (i i64 0))
    (while (<= i (- e 4))
      (put-v128-f32! probs (+ pb i) (v128-f32x4-mul (load-v128-f32 probs (+ pb i)) wvec))
      (set! i (+ i 4)))
    (while (< i e)
      (ptr-put-f32! probs (+ pb i) (f32* (ptr-load-f32 probs (+ pb i)) inv))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar scale of the e unnormalized lanes in src into probs. Shared fallback for narrow shapes.
(def- moe-router-scale-scalar ((src (ptr f32)) (tb i64) (probs (ptr f32 mut)) (pb i64)
                                (e i64) (inv f32)) -> i64
  (let ((j i64 0))
    (while (< j e)
      (ptr-put-f32! probs (+ pb j) (f32* (load-f32 src (+ tb j)) inv))
      (set! j (+ j 1)))
    (return 0)))

;; Scalar in-place scale of e probs lanes. Shared fallback for narrow K = 0 shapes.
(def- moe-router-scale-probs-scalar ((probs (ptr f32 mut)) (pb i64) (e i64) (inv f32)) -> i64
  (let ((j i64 0))
    (while (< j e)
      (ptr-put-f32! probs (+ pb j) (f32* (ptr-load-f32 probs (+ pb j)) inv))
      (set! j (+ j 1)))
    (return 0)))

;; One router token: stable softmax over E scores, lowest-index top-K pick, optional renorm. When K > 0 tmp
;; holds the E unnormalized exponentials that the scale pass reads; K = 0 writes probs directly and skips tmp
;; entirely, and an infinite top writes probs directly too. Wide shapes
;; (caller-proven E >= 8 with simd) use the v128 max, exp and scale leaves; narrow shapes use the scalar leaves.
;; Returns 0.
(def- moe-router-row ((e i64) (k i64) (renorm i64) (scores (ptr f32)) (sb i64)
                      (probs (ptr f32 mut)) (pb i64) (tidx (ptr u32 mut)) (tb i64)
                      (slot (ptr u32 mut)) (tb2 i64) (tmp (ptr f32 mut)) (tb3 i64) (wide i64)) -> i64
  (if (= (call-leaf moe-router-has-nan scores sb e) 1)
    (let ((qn f32 (bits->f32 2143289344)) (j1 i64 0) (j2 i64 0))
      (while (< j1 e)
        (ptr-put-f32! probs (+ pb j1) qn)
        (set! j1 (+ j1 1)))
      (while (< j2 k)
        (ptr-put-u32! tidx (+ tb j2) j2)
        (ptr-put-u32! slot (+ tb2 j2) j2)
        (set! j2 (+ j2 1)))
      (return 0)))
  (let* ((top f32 (if (= wide 1)
                     (call-leaf moe-router-max-v128 scores sb e)
                     (call-leaf moe-router-max-scalar scores sb e))))
    (if (or (= (f32->bits top) 2139095040) (= (f32->bits top) 4286578688))
      (call-leaf moe-router-inf-preset scores sb e probs pb top)
      (let ((sum f64 0.0))
        (if (= wide 1)
          (if (= k 0)
            (set! sum (call-leaf moe-router-exp-v128 scores sb e top probs pb))
            (set! sum (call-leaf moe-router-exp-v128 scores sb e top tmp tb3)))
          (if (= k 0)
            (set! sum (call-leaf moe-router-exp-scalar scores sb e top probs pb))
            (set! sum (call-leaf moe-router-exp-scalar scores sb e top tmp tb3))))
        (let ((inv f32 (if (= (f64-eq sum 0.0) 1) 0.0 (f32/ 1.0 (f64->f32 sum)))))
          (if (= wide 1)
            (if (= k 0)
              (call-leaf moe-router-scale-probs-v128 probs pb e inv)
              (call-leaf moe-router-scale-v128 tmp tb3 probs pb e inv))
            (if (= k 0)
              (call-leaf moe-router-scale-probs-scalar probs pb e inv)
              (call-leaf moe-router-scale-scalar tmp tb3 probs pb e inv))))))
    (if (= k 0) (return 0))
    (call-leaf moe-select-heap scores sb e k tidx tb slot tb2)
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
    (return 0)))

;; ---- Router: public dispatcher ----

;; Stable per-token softmax over E experts, deterministic lowest-index top-K selection by raw score, and optional
;; top-K weight renormalization so the selected weights sum to 1 when renorm is nonzero or K = E. All lengths are
;; checked first; a null buffer or K above E returns -1 before any write. tmp must hold rows*K + rows*E words.
;; K = 0 returns the full softmax probabilities with no picks. Success returns 0 whether the v128 leaves ran
;; (simd with E >= 8 and nonempty work) or the scalar path did.
(def v128_moe_router_topk_softmax_f32 ((rows i64) (e i64) (k i64) (renorm i64) (scores (ptr f32)) (slen i64)
                                        (probs (ptr f32 mut)) (plen i64) (tidx (ptr u32 mut)) (slot (ptr u32 mut))
                                        (tmp (ptr f32 mut)) (tmp_len i64) (simd i64)) -> i64
  (if (or (< (call-leaf moe-span4 (ptr-addr scores) slen slen) 0)
          (< (call-leaf moe-span4 (ptr-addr probs) plen plen) 0)
          (< (call-leaf moe-span4 (ptr-addr tidx) (* rows k) (* rows k)) 0)
          (< (call-leaf moe-span4 (ptr-addr slot) (* rows k) (* rows k)) 0)
          (< (call-leaf moe-span4 (ptr-addr tmp) (+ (* rows k) (* rows e)) (+ (* rows k) (* rows e))) 0)
          (< rows 0) (< e 0) (< k 0) (< renorm 0) (< tmp_len 0) (> rows 1073741824) (> e 1073741824) (> k 1073741824)
          (> k e))
    (return -1))
  (if (or (= (call-leaf moe-fits rows e e slen) 0)
          (= (call-leaf moe-fits rows e e plen) 0))
    (return -1))
  (if (= (call-leaf moe-mul-ok rows (+ k e)) 0) (return -1))
  (if (> (+ (* rows k) (* rows e)) tmp_len) (return -1))
  (let* ((sba u64 (ptr-addr scores)) (pba u64 (ptr-addr probs)) (iba u64 (ptr-addr tidx))
         (sla u64 (ptr-addr slot)) (tba u64 (ptr-addr tmp))
         (seby i64 (* 4 (* rows e))) (peby i64 (* 4 (* rows e)))
         (kby i64 (* 4 (* rows k))) (tby i64 (* 4 (+ (* rows k) (* rows e)))))
    (if (or (!= (call-leaf v128_moe_check_overlap sba seby pba peby) 0)
            (!= (call-leaf v128_moe_check_overlap sba seby iba kby) 0)
            (!= (call-leaf v128_moe_check_overlap sba seby sla kby) 0)
            (!= (call-leaf v128_moe_check_overlap sba seby tba tby) 0)
            (!= (call-leaf v128_moe_check_overlap pba peby iba kby) 0)
            (!= (call-leaf v128_moe_check_overlap pba peby sla kby) 0)
            (!= (call-leaf v128_moe_check_overlap pba peby tba tby) 0)
            (!= (call-leaf v128_moe_check_overlap iba kby sla kby) 0)
            (!= (call-leaf v128_moe_check_overlap iba kby tba tby) 0)
            (!= (call-leaf v128_moe_check_overlap sla kby tba tby) 0))
      (return -1)))
  (if (or (= rows 0) (= e 0)) (return 0))
  (let ((wide i64 (if (and (= simd 1) (>= e 8)) 1 0)) (ti i64 0))
    (while (< ti rows)
      (call-leaf moe-router-row e k renorm scores (* ti e) probs (* ti e) tidx (* ti k) slot (* ti k)
                 tmp (+ (* ti e) (* rows k)) wide)
      (set! ti (+ ti 1)))
    (return 0)))
))

;; Full 64-bit address validation for x86-64 targets.
(def v128-moe-x64-addr ()
  '(
;; Validate a byte range, allowing its final byte to be UINT64_MAX.
(def- moe-wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Return 1 for overlap, 0 for disjoint, -1 for wrap, even with an empty peer.
(def v128_moe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf moe-wraps a an) 0) (!= (call-leaf moe-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Reject oversized declared element counts BEFORE multiplying by four. A null base is refused even for empty
;; spans, so required pointers are non-null even at n = 0.
(def- moe-span4 ((p u64) (len i64) (n i64)) -> i64
  (if (or (= p 0) (< len 0) (< len n) (> len 4611686018427387903)) (return -1))
  (return (if (!= (call-leaf moe-wraps p (* len 4)) 0) -1 0)))
))

;; TBI address validation for AArch64 targets.
(def v128-moe-a64-addr ()
  '(
;; TBI byte-range check: untag before null, wrap and 2^56 limit tests.
;; Untagged zero with nonzero length is null; untagged end above 2^56 is refused.
(def- moe-wraps ((p u64) (bytes u64)) -> i64
  (let ((up u64 (bit-and p 0x00ffffffffffffff)))
    (if (= bytes 0) (return 0))
    (if (= up 0) (return 1))
    (let ((end u64 (+ up bytes)))
      (if (or (u< end up) (u> end 0x0100000000000000)) (return 1)))
    (return 0)))

;; AArch64 TBI overlap: moe-wraps untags and bounds both ranges first, then the intersection compares the
;; untagged bases, because hardware ignores the top byte. The same low 56 bits under different tags is the
;; same memory. Untagged zero with nonzero length is null, an untagged end above 2^56 (or wrapping) is
;; refused, and empty spans never overlap.
(def v128_moe_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf moe-wraps a an) 0) (!= (call-leaf moe-wraps b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (return (if (if (u<= ua ub) (u< (- ub ua) an) (u< (- ua ub) bn)) 1 0))))

;; AArch64 TBI span check: null means untagged zero, and moe-wraps keeps the untagged base plus len*4 bytes
;; at or below 2^56. Tagged access uses the original pointer; only validation untags. Required pointers are
;; non-null even at n = 0, which moe-wraps alone would not enforce for an empty span.
(def- moe-span4 ((p u64) (len i64) (n i64)) -> i64
  (if (or (= (bit-and p 0x00ffffffffffffff) 0) (< len 0) (< len n) (> len 4611686018427387903)) (return -1))
  (return (if (!= (call-leaf moe-wraps p (* len 4)) 0) -1 0)))
))

;; Full x86-64 module: shared code plus 64-bit address validation.
(def v128-moe-x64 () (append (v128-moe-common) (v128-moe-x64-addr)))

;; Full AArch64 module: shared code plus TBI address validation.
(def v128-moe-a64 () (append (v128-moe-common) (v128-moe-a64-addr)))
