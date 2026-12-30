;;; Freestanding integer layout engine for Touch, called through the runtime's engine-dispatch boundary.
;;;
;;; Layout model (q4 integer units, frames relative to the parent), four passes over the views and then the list rows:
;;;  0. Intrinsic widths bottom-up, with texts measured on a single line (max_w = 2^29 - 1).
;;;  1. Widths top-down: main-axis flex in rows, stretched or fitted to the parent elsewhere.
;;;  2. Intrinsic heights bottom-up, with texts wider than their content width measured again, wrapped.
;;;  3. Heights and positions top-down: main-axis flex in columns, overlays, and scroll views with a content height.
;;; A pass that misses a measurement still asks for all of its texts, and then waits for the reply.

;; The app and what it holds, field by field as am_runtime.h, am_arena.h and am_aot_rt.h declare them, on both pointer
;; widths. test_layout_leaf_s.aln checks the emitted records against the host on x86-64, AArch64 and Wasm32;
;; build_wasm.aln also checks the Wasm32 host before linking. Arrays of other structs are arrays of words here.
(struct-layout Word (bits usize))
(struct-layout AmArena (base usize) (cap usize) (used usize) (arena_id u8))
(struct-layout AmSlabConfig (frame_arena_bytes u32) (state_nursery_bytes u32) (old_gen_bytes u32) (layout_scratch_bytes u32)
  (patch_buf_bytes u32) (effect_buf_bytes u32) (tree_snapshot_bytes u32) (mmq_buf_bytes u32) (mcache_slots u32)
  (mcache_max_entries u32) (mcache_pool_bytes u32) (reload_amst_bytes u32) (bc_max_bytes u32) (bc_max_consts u32)
  (bc_max_strs u32) (code_str_arena_bytes u32) (bc_verify_scratch_bytes u32))
(struct-layout AmVNodeObj (hdr u64) (kind u8) (prop_count u8) (bind_count u8) (flags u8) (child_count u32) (key i64)
  (field_id u32) (list_id u32) (lazy_total_items u32) (lazy_item_h_q4 u32) (lazy_base_overscan u16) (lazy_max_overscan u16)
  (scroll_target_y_q4 i64) (scroll_jump_seq u32) (pad1 u32) (style (array u32 15)) (props usize) (binds usize)
  (children usize))
(struct-layout AmExecCtx (app usize) (arena usize) (spaces (array usize 8)) (nspaces u32) (depth u32) (fuel i64) (work i64)
  (cap_mask u32) (trap u32) (code_slot usize))
;; The fields from w to keyboard_bot are those of AmTurn.vp.
(struct-layout AmTurn (kind u32) (token u64) (is_full_reset u8) (want_full_reset u8) (state_changed u8) (compacted u8)
  (tree_changed u8) (has_old_tree u8) (staged_view_epoch u32) (staged_frame_seq u32) (staged_code_epoch u32)
  (staged_code_slot u32) (measure_env_gen u32) (w u32) (h u32) (safe_top u32) (safe_bot u32) (scale u32) (safe_left u32)
  (safe_right u32) (keyboard_bot u32) (staged_state u64) (view_root u64) (frame_mark usize) (fuel_mark i64) (work_mark i64)
  (old_watermark usize) (staged_next_effect_id u32) (pending_async_count u32) (pending_async (array u32 512))
  (consumed_count u32) (text_rev_count u32) (scroll_ack_count u32) (staged_scroll_count u32) (staged_sv_count u32)
  (staged_edit_count u32) (effect_count u32) (measure_round u32) (measure_misses u32) (next_req_id u32) (mismatch_epoch u32)
  (mismatch_seq u32) (record_mismatch u8) (is_reload u8) (mcache_evicted u8) (fast_scroll_state u8) (ef_buf usize)
  (ef_cap u32) (ef_len u32) (ef_count u32))
(struct-layout AmCodeSlot (loaded u8) (is_aot u8) (aot_has_render_row u8) (aot usize) (cap_mask u32) (schema_hash u64)
  (desc usize) (desc_len u32) (bc usize) (bc_len u32) (hdr (array u64 6)) (fn_table usize) (code usize) (consts usize)
  (strs usize) (str_arena AmArena))
(struct-layout AmApp (magic u32) (host_policy_mask u32) (owner_tid usize) (busy u32) (owns_slab u8) (slab usize)
  (slab_free usize) (gc_runs u32) (gc_compactions u32) (cfg AmSlabConfig) (mcache_mask u32) (slab_bytes usize)
  (frame AmArena) (nursery (array AmArena 2)) (old_gen (array AmArena 2)) (scratch AmArena) (patch_buf usize)
  (effect_buf usize) (tree_buf (array usize 2)) (mmq_buf usize) (fwd_frame usize) (fwd_nursery usize) (fwd_old usize)
  (fwd_code (array usize 2)) (verify_scratch usize) (reload_buf usize) (mcache usize) (mcache_pool usize)
  (mcache_pool_used u32) (mcache_count u32) (mcache_env_gen u32) (mcache_seed u32) (mreqs (array u64 2560)) (mreq_count u32)
  (mmq_len u32) (vm_regs usize) (vm_state (array u64 514)) (ev_recs (array u64 8192)) (consumed (array u32 2048))
  (text_revs (array u32 2048)) (scroll_acks (array u32 3072)) (staged_scroll (array u64 4096)) (staged_sv (array u64 2048))
  (staged_edit (array u64 3072)) (code (array AmCodeSlot 2)) (code_active u32) (state_active u32) (old_active u32)
  (tree_active u32) (has_tree u8) (force_full_reset u8) (unacked_effects u8) (profile u8) (committed_view_epoch u32)
  (next_view_epoch u32) (committed_code_epoch u32) (committed_frame_seq u32) (committed_measure_env_gen u32)
  (committed_vp (array u32 8)) (committed_state u64) (next_effect_id u32) (pending_async_count u32)
  (pending_async (array u32 512)) (last_mismatch_epoch u32) (last_mismatch_seq u32) (has_mismatch u8) (effect_len u32)
  (staged_effect_len u32) (next_token u64) (turn_state u32) (turn AmTurn) (ctx AmExecCtx) (stats (array u32 8)))

;; Clamp overflowing sums to the endpoint indicated by the signs of the operands.
(def- sat-add ((a i64) (b i64)) -> i64
  (let ((s i64 (+ a b)))
    (return (if (< (bit-and (bit-xor a s) (bit-xor b s)) 0)
                (bit-xor (sar a 63) 0x7fffffffffffffff) s))))

;; Compute only the nonnegative leftover; positive overflow becomes INT64_MAX.
(def- flex-left ((inner i64) (used i64)) -> i64
  (if (<= inner used) (return 0))
  (let ((d i64 (- inner used)))
    (return (if (< d 0) 0x7fffffffffffffff d))))

;; Emit main-axis offsets, preserving the order of signed saturation in the Q4 sum.
;; The C entrypoint supplies a u32 count, a u8 justify value and two n-entry arrays.
(def am_layout_s_flex_positions ((sizes (ptr i64)) (n i64) (inner i64) (gap i64)
                                 (justify i64) (out (ptr i64 mut))) -> i64
  (if (= n 0) (return 0))
  (if (or (u> n 0xffffffff) (ptr-null? sizes) (ptr-null? out)) (return -1))
  (let ((last i64 (- n 1)) (used i64 0) (i i64 (- 1 n)))
    ;; Repeated saturating addition of one value saturates its product. The gaps come first.
    (while (< i n) (let ((v i64 gap))
        (if (>= i 0) (if (= (sizeof Word) 8) (set! v (ptr-load-i64 sizes i))
            (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at sizes i 0 0) (set! v (ptr-load-i64 o 0)))))
        (set! used (call-leaf sat-add used v))) (set! i (+ i 1)))
    (let* ((left i64 (call-leaf flex-left inner used)) (mode i64 (if (> left 0) justify 0))
           (slots i64 (cond ((and (= mode 3) (> last 0)) last) ((= mode 5) (+ n 1)) (else n)))
           ;; BETWEEN with one item keeps one slot, and modes without space divide zero by n.
           (space i64 (if (u< (- mode 3) 3) left 0)) (q i64 (udiv space slots)) (r i64 (- space (* q slots)))
           ;; Around splits neighboring slots at their midpoints. At i = r - 1, the bonus is one only for even q.
           ;; Evenly spends its first slot before item 0.
           (cut i64 (- r (cond ((= mode 4) (bit-and q 1)) ((= mode 5) 1) (else 0)))) (edge i64 (+ q (if (> r 0) 1 0)))
           (pos i64 (cond ((= mode 1) (sar left 1)) ((= mode 2) left) ((= mode 4) (sar edge 1)) ((= mode 5) edge) (else 0))))
      (set! i 0)
      (while (< i n) (let ((v i64 0))
          (if (= (sizeof Word) 8)
            (let ((idx i64 (bit-and i 0xffffffff))) (ptr-put-i64! out idx pos) (set! v (ptr-load-i64 sizes idx)))
            (progn (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut out i 0 0) (ptr-put-i64! o 0 pos))
                   (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at sizes i 0 0) (set! v (ptr-load-i64 o 0)))))
          (let* ((bonus i64 (+ q (if (< i cut) 1 0))) (g i64 (call-leaf sat-add gap bonus)))
            (set! pos (call-leaf sat-add pos (call-leaf sat-add v g))))) (set! i (+ i 1))))) (return 0))

;; Place wrapped lines in traversal order, with stretch remainder assigned in logical order.
;; The scratch buffer contains n Q4 sizes, then n positions and n adjusted sizes.
(def am_layout_s_place_lines ((align i64) (wrap i64) (avail i64) (gap i64)
                            (buf (ptr i64 mut)) (n i64)) -> i64
  (if (or (= n 0) (u> n 0xffffffff) (ptr-null? buf)) (return 0))
  (let* ((last i64 (- n 1)) (used i64 (* gap last)) (i i64 0))
    (while (< i n) (if (= (sizeof Word) 8) (set! used (+ used (ptr-load-i64 buf i)))
        (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut buf i 0 0) (set! used (+ used (ptr-load-i64 o 0)))))
      (set! i (+ i 1)))
    (let* ((extra i64 (if (> avail used) (- avail used) 0)) (slots i64 (if (and (= align 3) (> last 0)) last n))
           (space i64 (if (u< (- align 3) 3) extra 0)) (q i64 (udiv space slots)) (r i64 (- space (* q slots)))
           (pos i64 (cond ((= align 1) (sar extra 1)) ((= align 2) extra) ((= align 4) (sar q 1)) (else 0)))
           (step i64 (+ gap q)) (adjusted i64 (* 2 n)) (ord i64 0) (dir i64 (if (= wrap 2) -1 1))
           (line i64 (if (= wrap 2) last 0)))
      ;; The unsigned bound stops both directions and proves every indexed access.
      (while (u< line n) (let* ((size i64 0) (bump i64 (if (< (if (= align 5) line ord) r) 1 0)))
          (if (= (sizeof Word) 8)
            (progn (set! size (ptr-load-i64 buf line)) (ptr-put-i64! buf (+ n line) pos)
                   (ptr-put-i64! buf (+ adjusted line) (if (= align 5) (+ size (+ q bump)) size)))
            (progn (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut buf line 0 0) (set! size (ptr-load-i64 o 0)))
                   (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut buf (+ n line) 0 0) (ptr-put-i64! o 0 pos))
                   (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut buf (+ adjusted line) 0 0)
                     (ptr-put-i64! o 0 (if (= align 5) (+ size (+ q bump)) size)))))
          (set! pos (+ pos (+ size (+ step bump))))) (set! line (+ line dir)) (set! ord (+ ord 1))))) (return 0))

;; Clamp a signed subtraction without overflowing on a negated INT64_MIN.
(def- sat-sub ((a i64) (b i64)) -> i64
  (let ((d i64 (- a b)))
    (return (if (< (bit-and (bit-xor a b) (bit-xor a d)) 0)
                (bit-xor (sar a 63) 0x7fffffffffffffff) d))))

;; Meter the same passes as the C kernel; a null budget means unmetered.
(def- flex-charge ((work (ptr i64 mut)) (units i64)) -> i64
  (if (ptr-null? work) (return 0))
  (let ((left i64 (ptr-load-i64 work 0)))
    (if (< left units)
      (progn (ptr-put-i64! work 0 0) (return -5)))
    (ptr-put-i64! work 0 (- left units)))
  (return 0))

;; Clamp to the flex bounds even when the upper bound is below the lower bound.
(def- flex-cap ((v i64) (mn i64) (mx i64)) -> i64
  (let ((upper i64 (if (< v mx) v mx)))
    (return (if (> upper mn) upper mn))))

;; Read the hypothetical size shared by line breaking and the first resolution pass.
(def- flex-basis ((items (ptr i64)) (off i64)) -> i64
  (let ((k i64 (bit-and off 0x3fffffffc)))
    (if (= (sizeof Word) 8)
      (return (call-leaf flex-cap (ptr-load-i64 items k) (ptr-load-i64 items (+ k 1)) (ptr-load-i64 items (+ k 2)))))
    (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items k 0 0)
      (return (call-leaf flex-cap (ptr-load-i64 o 0) (ptr-load-i64 o 1) (ptr-load-i64 o 2))))))

;; Style words 0..9 are width/height, min/max pairs and TRBL padding; vn_parse_style keeps them in
;; [0, 2^29-1], except auto width/height (-1). Returns the unclamped intrinsic size << 32 | the clamped one, or -2 on
;; overflow.
(def am_layout_s_size ((slab (slice u8)) (s i64) (height i64) (content i64)) -> i64
  (if (or (< (len slab) 60) (u> s (- (len slab) 60))) (return -1))
  (slice-sub st slab s 60)
  (let ((base i64 (load-u32 st 0)) (pads i64 (+ (load-u32 st 28) (load-u32 st 36))) (bounds i64 (load-u64 st 8))
        (mn i64 0) (mx i64 0))
    (if (!= height 0)
      (progn (set! base (load-u32 st 4)) (set! pads (+ (load-u32 st 24) (load-u32 st 32))) (set! bounds (load-u64 st 16))))
    (set! mn (bit-and bounds 0xffffffff)) (set! mx (shr bounds 32))
    ;; Bit 31 is the C sign bit: a negative word is auto.
    (if (!= (shr base 31) 0) (set! base (+ content pads)))
    ;; The minimum still wins over a lower maximum. 64-bit code has flex-cap inline on this per-node path.
    (let* ((top i64 (if (< base mx) base mx))
           (size i64 (if (= (sizeof Word) 8) (if (> top mn) top mn) (call-leaf flex-cap base mn mx))))
      (if (!= (shr base 29) 0) (return -2))
      (return (bit-or (shl base 32) (bit-and size 0xffffffff))))))

;; Scroll extents include padding even for empty lists. Check logical and scaled limits in order.
(def am_layout_s_scroll ((top i64) (bottom i64) (extent i64) (scale i64)) -> i64
  (let ((h i64 (+ (if (> extent top) extent top) bottom)))
    (if (or (!= (shr h 29) 0) (> (* h scale) 1073741824)) (return -2))
    (return h)))

;; AmFlexItem is four 64-bit words; word 3 packs signed grow and shrink, low to high.
(def- flex-factor ((items (ptr i64)) (off i64) (positive i64)) -> i64
  (let ((pair i64 (ptr-load-i64 items (+ (bit-and off 0x3fffffffc) 3))))
    (return (sar (if (> positive 0) (shl pair 32) pair) 32))))

;; Shrink weights scale by base size and saturate in the unsigned domain.
(def- flex-weight ((items (ptr i64)) (off i64) (positive i64)) -> i64
  (let ((pair i64 0) (base i64 0))
    (if (= (sizeof Word) 8) (set! pair (ptr-load-i64 items (+ (bit-and off 0x3fffffffc) 3)))
      (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items off 0 0) (set! pair (ptr-load-i64 o 3))
        (set! base (ptr-load-i64 o 0))))
    (let ((factor i64 (if (> positive 0) (sar (shl pair 32) 32) (sar pair 32))))
      (if (<= factor 0) (return 0)) (if (> positive 0) (return factor))
      (if (= (sizeof Word) 8) (set! base (ptr-load-i64 items (bit-and off 0x3fffffffc))))
      (if (<= base 0) (return 0))
      (return (if (u<= base (udiv -1 factor)) (* base factor) -1)))))

;; Exact floor(magnitude * weight / sum) for weight <= sum. A product past 64 bits adds the weight for each bit of the
;; magnitude, and keeps the remainder below the sum.
(def- flex-muldiv ((mag i64) (weight i64) (sum i64)) -> i64
  (if (= (if (= (sizeof Word) 8) (umulh mag weight) (shr (bit-or mag weight) 32)) 0) (return (udiv (* mag weight) sum)))
  (let ((q i64 0) (rem i64 0) (n i64 128))
    (while (> n 0)
      (set! n (- n 1))
      (let ((add i64 rem))
        ;; Double, and then add the weight if this bit is set.
        (if (= (bit-and n 1) 0) (set! add (if (= (bit-and (shr mag (shr n 1)) 1) 0) 0 weight))
          (set! q (shl q 1)))
        (set! rem (+ rem add))
        (if (or (u< rem add) (u>= rem sum))
          (progn (set! rem (- rem sum)) (set! q (+ q 1))))))
    (return q)))

;; Resolve main-axis grow/shrink against clamped bounds. `items`, `sizes`, `flags`, and `indices` hold n entries
;; (0..UINT32_MAX); `work` may be null. Keep saturating sums in C order and scratch writes on the fuel-error path.
(def am_layout_s_flex_resolve ((items (ptr i64)) (n i64) (inner i64) (gaps i64) (sizes (ptr i64 mut))
                               (flags (ptr u8 mut)) (indices (ptr u32 mut)) (work (ptr i64 mut))) -> i64
  (if (= n 0) (return 0))
  (if (or (u> n 0xffffffff) (ptr-null? items) (ptr-null? sizes) (ptr-null? flags) (ptr-null? indices)) (return -1))
  (if (!= (call-leaf flex-charge work n) 0) (return -5))
  (let ((i i64 0) (hyp i64 0) (un i64 0) (iter i64 0))
    (while (< i n) (if (= (sizeof Word) 8) (ptr-put-u8! flags i 0)
        (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (ptr-put-u8! b 0 0)))
      (let ((v i64 (call-leaf flex-basis items (shl i 2))))
        (if (= (sizeof Word) 8) (ptr-put-i64! sizes (bit-and i 0xffffffff) v)
          (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes i 0 0) (ptr-put-i64! o 0 v)))
        (set! hyp (call-leaf sat-add hyp v))) (set! i (+ i 1)))
    (let ((free i64 (call-leaf sat-sub (call-leaf sat-sub inner hyp) gaps))
          (space i64 (call-leaf sat-sub inner gaps))) (set! i 0)
      (while (< i n) (let ((off i64 (shl i 2)) (frozen i64 1))
          (if (and (!= free 0) (> (call-leaf flex-factor items off free) 0))
            (let ((mn i64 0) (mx i64 0))
              (if (= (sizeof Word) 8)
                (progn (set! mn (ptr-load-i64 items (+ off 1))) (set! mx (ptr-load-i64 items (+ off 2))))
                (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items off 0 0)
                  (set! mn (ptr-load-i64 o 1)) (set! mx (ptr-load-i64 o 2)))) (if (> mx mn) (set! frozen 0))))
          (if (!= frozen 0) (if (= (sizeof Word) 8) (ptr-put-u8! flags i 1)
              (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (ptr-put-u8! b 0 1)))
            (progn (if (= (sizeof Word) 8) (ptr-put-u32! indices (bit-and un 0xffffffff) (bit-and i 0xffffffff))
                     (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices un 0 0) (ptr-put-u32! u 0 i)))
                   (set! un (+ un 1))))) (set! i (+ i 1)))
      (while (and (< iter n) (> un 0))
        (if (!= (call-leaf flex-charge work un) 0) (return -5))
        (let ((rem i64 space) (k i64 0) (sum i64 0) (viol i64 0) (lim i64 (if (= (sizeof Word) 8) (bit-and un 0xffffffff) un))) (set! i 0)
          (while (< i n) (let ((f i64 0) (v i64 0))
              (if (= (sizeof Word) 8)
                (progn (set! f (ptr-load-u8 flags i)) (if (= f 1) (set! v (ptr-load-i64 sizes (bit-and i 0xffffffff)))))
                (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (set! f (ptr-load-u8 b 0))
                  (if (= f 1) (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes i 0 0) (set! v (ptr-load-i64 o 0))))))
              (if (= f 1) (set! rem (call-leaf sat-sub rem v)))) (set! i (+ i 1)))
          (while (if (= (sizeof Word) 8) (u< k lim) (< k lim)) (let ((v i64 0))
              (if (= (sizeof Word) 8) (set! v (ptr-load-i64 items (shl (ptr-load-u32 indices k) 2)))
                (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices k 0 0)
                  (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items (shl (ptr-load-u32 u 0) 2) 0 0) (set! v (ptr-load-i64 o 0)))))
              (set! rem (call-leaf sat-sub rem v))) (set! k (+ k 1))) (set! k 0)
          (while (and (!= rem 0) (if (= (sizeof Word) 8) (u< k lim) (< k lim)))
            (let ((j i64 0)) (if (= (sizeof Word) 8) (set! j (ptr-load-u32 indices k))
                (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices k 0 0) (set! j (ptr-load-u32 u 0))))
              (let* ((w i64 (call-leaf flex-weight items (shl j 2) rem)) (s i64 (+ sum w)))
                (set! sum (if (u< s sum) -1 s)))) (set! k (+ k 1)))
          ;; The fallback below clamps and freezes the remaining indices in order.
          (if (= sum 0) (break)) (set! k 0)
          (while (if (= (sizeof Word) 8) (u< k lim) (< k lim)) (let ((j i64 0) (base i64 0) (mn i64 0) (mx i64 0))
              (if (= (sizeof Word) 8) (set! j (ptr-load-u32 indices k))
                (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices k 0 0) (set! j (ptr-load-u32 u 0))))
              (let* ((off i64 (shl j 2)) (d i64 (call-leaf flex-muldiv (if (> rem 0) rem (neg rem))
                                                                       (call-leaf flex-weight items off rem) sum)))
                (if (= (sizeof Word) 8) (set! base (ptr-load-i64 items (bit-and off 0x3fffffffc)))
                  (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items off 0 0)
                    (set! base (ptr-load-i64 o 0)) (set! mn (ptr-load-i64 o 1)) (set! mx (ptr-load-i64 o 2))))
                (let ((target i64 (call-leaf sat-add base (if (> rem 0) d (neg d)))))
                  (if (= (sizeof Word) 8)
                    (progn (set! mn (ptr-load-i64 items (+ off 1))) (set! mx (ptr-load-i64 items (+ off 2)))))
                  (let* ((v i64 (call-leaf flex-cap target mn mx)) (d i64 (call-leaf sat-sub v target)))
                    (if (= (sizeof Word) 8) (ptr-put-i64! sizes j v))
                    (let ((f i64 (bit-or (cond ((> d 0) 4) ((< d 0) 8) (else 0)) (if (if (> rem 0) (< v mx) (> v mn)) 2 0))))
                      (if (= (sizeof Word) 8) (ptr-put-u8! flags j f)
                        (progn (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes j 0 0) (ptr-put-i64! o 0 v))
                               (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags j 0 0) (ptr-put-u8! b 0 f)))))
                    (set! viol (call-leaf sat-add viol d)))))) (set! k (+ k 1)))
          ;; Replace transient violation bits with final flags, or compact survivors. Clipping uses bits 2 and 3;
          ;; bit 1 marks slack for a zero-violation pass.
          (let ((k i64 0) (result i64 0) (freeze i64 (if (> viol 0) 4 8)) (lim i64 (if (= (sizeof Word) 8) (bit-and un 0xffffffff) un)))
            (while (if (= (sizeof Word) 8) (u< k lim) (< k lim)) (let ((i i64 0) (f i64 0))
                (if (= (sizeof Word) 8) (progn (set! i (ptr-load-u32 indices k)) (set! f (ptr-load-u8 flags i)))
                  (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices k 0 0) (set! i (ptr-load-u32 u 0))
                    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (set! f (ptr-load-u8 b 0)))))
                (let* ((slack i64 (bit-and f 2)) (final i64 (if (= viol 0) (+ slack 1) (if (= (bit-and f freeze) 0) 0 1))))
                  (if (= (sizeof Word) 8) (ptr-put-u8! flags i final)
                    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (ptr-put-u8! b 0 final)))
                  (if (= viol 0) (set! result (bit-or result slack))
                    (if (= final 0) (progn (if (= (sizeof Word) 8) (ptr-put-u32! indices result i)
                               (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices result 0 0) (ptr-put-u32! u 0 i)))
                             (set! result (+ result 1))))))) (set! k (+ k 1))) (set! un result))
          (if (= viol 0) (if (= un 0) (return 0) (progn
              ;; Spend the integer rounding remainder in index order, charging each full scan.
              (let ((rem i64 space) (i i64 0) (lim i64 (if (= (sizeof Word) 8) (bit-and n 0xffffffff) n)))
                (while (if (= (sizeof Word) 8) (u< i lim) (< i lim)) (if (= (sizeof Word) 8) (set! rem (call-leaf sat-sub rem (ptr-load-i64 sizes i)))
                    (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes i 0 0)
                      (set! rem (call-leaf sat-sub rem (ptr-load-i64 o 0))))) (set! i (+ i 1)))
                (while (!= rem 0) (if (!= (call-leaf flex-charge work n) 0) (return -5))
                  (let ((start i64 rem) (d i64 (bit-or (sar rem 63) 1)) (bound i64 (if (> rem 0) 2 1))) (set! i 0)
                    (while (and (< i n) (!= rem 0))
                      (let ((f i64 0) (v i64 0) (limv i64 0))
                        (if (= (sizeof Word) 8)
                          (progn (set! f (ptr-load-u8 flags i))
                                 (if (= f 3) (let ((idx i64 (bit-and i 0xffffffff))) (set! v (ptr-load-i64 sizes idx))
                                               (set! limv (ptr-load-i64 items (+ (shl idx 2) bound))))))
                          (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags i 0 0) (set! f (ptr-load-u8 b 0))
                            (if (= f 3)
                              (progn (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes i 0 0) (set! v (ptr-load-i64 o 0)))
                                     (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at items (+ (shl i 2) bound) 0 0)
                                       (set! limv (ptr-load-i64 o 0)))))))
                        (if (and (= f 3) (!= v limv))
                          (progn (if (= (sizeof Word) 8) (ptr-put-i64! sizes (bit-and i 0xffffffff) (+ v d))
                              (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes i 0 0) (ptr-put-i64! o 0 (+ v d))))
                            (set! rem (- rem d))))) (set! i (+ i 1)))
                    (if (= rem start) (return 0)))))
              (return 0))))) (set! iter (+ iter 1))))
    (let ((k i64 0) (lim i64 (if (= (sizeof Word) 8) (bit-and un 0xffffffff) un)))
      (while (if (= (sizeof Word) 8) (u< k lim) (< k lim)) (let ((j i64 0)) (if (= (sizeof Word) 8) (set! j (ptr-load-u32 indices k))
            (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut indices k 0 0) (set! j (ptr-load-u32 u 0))))
          (let ((v i64 (call-leaf flex-basis items (shl j 2))))
            (if (= (sizeof Word) 8) (progn (ptr-put-i64! sizes j v) (ptr-put-u8! flags j 1))
              (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes j 0 0) (ptr-put-i64! o 0 v)
                (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf u8-mut flags j 0 0) (ptr-put-u8! b 0 1)))))) (set! k (+ k 1)))))
  (return 0))

;; A layout record is twelve u32 words that only this file interprets, one record per tree node in the same order:
;;   +0  slab offset of the node's style, the fifteen words of am_layout_s_size plus gap, flex factors and enums
;;   +4  size on the current axis from the content alone, and +8 the same within its style bounds
;;   +12 measured text width, or in a scroll view the tree buffer offset of its content height property
;;   +16 measured text height
;;   +20 line of a wrapping parent
;;   +24 index of the first child, +28 number of children, +32 index of the parent plus one, or 0
;;   +36 view kind u8, and above it in a text the index of the next one in pre-order plus one, or 0
;; A text has no children. Its measurement key fills these words instead:
;;   +24 text offset in the tree buffer, +28 line limit u16, +30 text length u16
;;   +40 font id u16, +42 weight u16, +44 size i32

;; The next four kernels visit n sibling nodes, a u32 count. `node` and `rec` are the slab offsets of the first one's
;; tree node and record, and each kind is consecutive. `base` is the slab's address. A kernel returns -1 when it reaches
;; a record or style outside the slab.

;; Resolve the main axis of a stack line by line. Store each child's size, line and offset, the last as its x or y.
;; `mode` is 1 for a column, plus 2 or more to wrap. `sizes` to `flags` hold n entries each and `tmp`, which is also in
;; the slab, holds n flex items. Every node is checked before the first line is charged. Also returns resolver errors.
(def am_layout_s_flex ((slab (slice u8 mut)) (base i64) (node i64) (rec i64) (n i64) (tmp (ptr i64))
                       (sizes (ptr i64 mut)) (pos (ptr i64 mut)) (indices (ptr u32 mut)) (flags (ptr u8 mut))
                       (work (ptr i64 mut)) (inner i64) (gap i64) (justify i64) (mode i64)) -> i64
  (if (or (< (len slab) 144) (< node 0) (> node (- (len slab) (* n 144))))
    (return -1))
  (let* ((column i64 (bit-and mode 1)) (q i64 (+ node (* 4 column))) (a i64 rec) (left i64 n) (line i64 0))
    (while (> left 0) (let ((k i64 0)
            (used i64 0)
            (b i64 a)
            (item i64 (- (ptr-addr tmp) base)))
        (while (< k left) (if (or (u> b (- (len slab) 48)) (u> item (- (len slab) 32))) (return -1))
          (let ((s i64 (load-u32 slab b)))
            (if (> s (- (len slab) 60)) (return -1))
            (let ((base-size i64 (load-u32 slab (+ s 52))) (factors i64 (load-u64 slab (+ s 44)))
                  (bounds i64 (if (= column 0) (load-u64 slab (+ s 8)) (load-u64 slab (+ s 16)))))
              ;; Bit 31 is the C sign bit: an auto basis takes the intrinsic size.
              (if (!= (shr base-size 31) 0) (set! base-size (load-u32 slab (+ b 4)))) (put-u64! slab item base-size)
              (put-u64! slab (+ item 8) (bit-and bounds 0xffffffff)) (put-u64! slab (+ item 16) (shr bounds 32))
              (put-u64! slab (+ item 24) factors)))
          ;; Greedily fill one line. Its first item always fits, even when oversized.
          (if (> mode 1) (progn (set! used (+ used (call-leaf flex-basis tmp (* 4 k))))
              (if (and (> used inner) (> k 0)) (break)) (set! used (+ used gap)))) (set! item (+ item 32)) (set! b (+ b 48))
          (set! k (+ k 1)))
        (let ((rc i64 (call-leaf am_layout_s_flex_resolve tmp k inner (* gap (- k 1)) sizes flags indices work)))
          (if (!= rc 0) (return rc)))
        (if (!= justify 0) (call-leaf am_layout_s_flex_positions sizes k inner gap justify pos)) (set! left (- left k))
        (set! b 0) (set! used 0)
        (while (if (= (sizeof Word) 8) (u< b (bit-and k 0xffffffff)) (< b k))
          ;; These records passed above. The guard only proves the writes in bounds, including the column's shifted q.
          (if (or (u> q (- (len slab) 140)) (u> a (- (len slab) 48))) (return -1))
          ;; Resolved sizes lie between two style bounds, so running offsets from the start cannot overflow.
          (let ((size i64 0) (at i64 used))
            (if (= (sizeof Word) 8) (set! size (ptr-load-i64 sizes b))
              (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut sizes b 0 0) (set! size (ptr-load-i64 o 0))))
            (put-u32! slab (+ q 52) (bit-and size 0xffffffff))
            (if (!= justify 0) (if (= (sizeof Word) 8) (set! at (ptr-load-i64 pos b))
                (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut pos b 0 0) (set! at (ptr-load-i64 o 0)))))
            (set! used (+ used (+ size gap)))
            ;; Saturate past the coordinate limit, so that am_layout_s_place still sees the overflow.
            (put-u32! slab (+ q 44) (bit-and (if (u> at 0x3fffffff) 0x3fffffff at) 0xffffffff)))
          ;; nodes-new clears the records, so a single line is already 0.
          (if (> mode 1) (put-u32! slab (+ a 20) (bit-and line 0xffffffff))) (set! q (+ q 144)) (set! a (+ a 48)) (set! b (+ b 1))))
      (set! line (+ line 1)))) (return 0))

;; Set the widths of the children of any node but a row: fixed, stretched to `inner`, or fitted to it. `align` applies
;; to a child whose own alignment is 255.
(def am_layout_s_widths ((slab (slice u8 mut)) (node i64) (rec i64) (n i64) (inner i64) (align i64)) -> i64
  (if (< (len slab) 144) (return -1))
  (let ((left i64 n) (q i64 node) (a i64 rec))
    (while (> left 0)
      (if (or (u> q (- (len slab) 144)) (u> a (- (len slab) 48))) (return -1))
      (let ((s i64 (load-u32 slab a)))
        (if (> s (- (len slab) 60)) (return -1))
        (let ((own i64 (at slab (+ s 58))) (v i64 (load-u32 slab s)))
          (if (!= (shr v 31) 0)
            (progn
              (set! v (load-u32 slab (+ a 8)))
              (if (or (< inner v) (= (if (= own 255) align own) 3)) (set! v inner))))
          (put-u32! slab (+ q 52)
            (bit-and (call-leaf flex-cap v (load-u32 slab (+ s 8)) (load-u32 slab (+ s 12))) 0xffffffff))))
      (set! q (+ q 144))
      (set! a (+ a 48))
      (set! left (- left 1))))
  (return 0))

;; Find the cross-axis extents of wrapped lines and place the lines in `inner`. `tmp` gets the three arrays of
;; am_layout_s_place_lines, and `bits` is AmLayoutStyle.layout_flags.
(def am_layout_s_lines ((slab (slice u8)) (node i64) (rec i64) (n i64) (tmp (ptr i64 mut)) (lines i64) (column i64)
                        (inner i64) (gap i64) (bits i64)) -> i64
  (if (or (< (len slab) 144) (u>= (- lines 1) n)) (return -1))
  (let ((i i64 0) (q i64 node) (a i64 rec))
    (while (< i lines) (if (= (sizeof Word) 8) (ptr-put-i64! tmp i 0)
        (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut tmp i 0 0) (ptr-put-i64! o 0 0))) (set! i (+ i 1))) (set! i n)
    (while (> i 0) (if (or (u> q (- (len slab) 144)) (u> a (- (len slab) 48))) (return -1))
      (let ((line i64 (load-u32 slab (+ a 20)))
            (size i64 (if (= column 0) (load-u32 slab (+ a 8)) (load-u32 slab (+ q 52)))))
        (if (u>= line lines) (return -1))
        (if (= (sizeof Word) 8) (if (> size (ptr-load-i64 tmp line)) (ptr-put-i64! tmp line size))
          (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut tmp line 0 0)
            (if (> size (ptr-load-i64 o 0)) (ptr-put-i64! o 0 size))))) (set! q (+ q 144)) (set! a (+ a 48)) (set! i (- i 1)))
    (return (call-leaf am_layout_s_place_lines (bit-and (shr bits 2) 7) (bit-and bits 3) inner gap tmp lines))))

;; Give the children of a node of `kind`, with style `parent`, their heights and places in w by h. Stacks have their
;; main sizes and offsets from am_layout_s_flex, and with nonzero `lines` their lines from am_layout_s_lines. A
;; nonnegative `rtl` is the parent's width: mirror each placed child in it, clipping to a nonnegative x.
;; Returns n, or the first child outside the signed Q4 envelope.
(def am_layout_s_place ((slab (slice u8 mut)) (node i64) (rec i64) (n i64) (tmp (ptr i64)) (kind i64)
                        (parent i64) (w i64) (h i64) (lines i64) (rtl i64)) -> i64
  (if (or (< (len slab) 144) (u> parent (- (len slab) 60))) (return -1))
  (let ((c i64 0) (q i64 node) (a i64 rec) (top i64 (load-u32 slab (+ parent 24))) (left i64 (load-u32 slab (+ parent 36)))
        (gap i64 (load-u32 slab (+ parent 40))) (align i64 (at slab (+ parent 56))) (full i64 (if (= kind 1) w h)))
    (while (< c n) (if (or (u> q (- (len slab) 144)) (u> a (- (len slab) 48))) (return -1))
      (let ((s i64 (load-u32 slab a)) (ch i64 (load-u32 slab (+ a 8)))
            (cross i64 full) (off i64 0) (x i64 left) (y i64 top) (dx i64 0) (dy i64 0))
        (if (> s (- (len slab) 60)) (return -1))
        (if (!= lines 0) (let ((line i64 (load-u32 slab (+ a 20))))
            (if (u>= line lines) (return -1))
            (if (= (sizeof Word) 8)
              (progn (set! off (ptr-load-i64 tmp (bit-and (+ lines line) 0x1ffffffff)))
                     (set! cross (ptr-load-i64 tmp (bit-and (+ (* 2 lines) line) 0x3ffffffff))))
              (progn (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at tmp (bit-and (+ lines line) 0x1ffffffff) 0 0)
                       (set! off (ptr-load-i64 o 0)))
                     (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at tmp (bit-and (+ (* 2 lines) line) 0x3ffffffff) 0 0)
                       (set! cross (ptr-load-i64 o 0)))))))
        (let ((al i64 (at slab (+ s 58))))
          (if (= al 255) (set! al align))
          (if (= kind 1) (progn (set! ch (load-u32 slab (+ q 56))) (set! x (+ x off)) (set! dx (- cross (load-u32 slab (+ q 52))))
              (set! y (+ y (load-u32 slab (+ q 48)))))
            (progn
              ;; A scroll view keeps the intrinsic heights. Others fit or stretch them to the cross axis.
              (if (!= kind 8) (let ((v i64 (load-u32 slab (+ s 4))))
                  (if (!= (shr v 31) 0) (set! v (if (or (< cross ch) (= al 3)) cross ch)))
                  (set! ch (call-leaf flex-cap v (load-u32 slab (+ s 16)) (load-u32 slab (+ s 20)))) (set! y (+ y off))
                  (set! dy (- cross ch))))
              (if (= kind 2) (set! x (+ x (load-u32 slab (+ q 44)))) (set! dx (- w (load-u32 slab (+ q 52)))))))
          ;; Only center (1) and end (2) move a child. Center rounds negative odd slack down.
          (if (u< (- al 1) 2)
            (progn (set! x (+ x (sar dx (- 2 al)))) (set! y (+ y (sar dy (- 2 al)))))) (put-u32! slab (+ q 56) (bit-and ch 0xffffffff))
          (if (or (!= (shr (+ x 536870912) 30) 0) (!= (shr (+ y 536870912) 30) 0)) (return c))
          (if (>= rtl 0) (set! x (call-leaf flex-cap (- (- rtl x) (load-u32 slab (+ q 52))) 0 536870911)))
          ;; Checked u32 stores require the bit pattern, not a sign-extended negative coordinate.
          (put-u32! slab (+ q 44) (bit-and x 0xffffffff)) (put-u32! slab (+ q 48) (bit-and y 0xffffffff)))
        (if (= kind 8) (progn (set! top (+ (+ top ch) gap))
            (if (and (> top 536870911) (< (+ c 1) n)) (return c))))) (set! q (+ q 144)) (set! a (+ a 48)) (set! c (+ c 1))))
  (return n))

;; A cached measurement and a request of the pending batch (AmMReq) are both 40-byte entries, and the first 20 bytes of a
;; request are also those of its AMMQ record:
;;   +0  tag: nonzero for a used cache slot, and the id of a request
;;   +4  the sixteen key bytes as the words k0 and k1: font id u16, weight u16, size i32, width limit i32, line limit u16,
;;       text length u16
;;   +20 text offset within the cache pool or the AMMQ buffer
;;   +24 hash of the key and the text, which spares an unequal entry the comparison of its text
;;   +32 measured width and height in the cache, and the runtime's answer mark in a request

;; Whether the entry at slab offset e has this hash and key and the text at slab offset `from`, with its own text at
;; texts + +20.
(def- entry-same ((slab (slice u8)) (e i64) (texts i64) (h i64) (k0 i64) (k1 i64) (from i64)) -> i64
  (if (or (< (len slab) 40) (< e 0) (> e (- (len slab) 40))) (return 0))
  (slice-sub ent slab e 40)
  (let ((n i64 (shr k1 48)) (i i64 0) (p i64 (+ texts (load-u32 ent 20))))
    (if (!= (bit-or (bit-or (bit-xor (load-u64 ent 24) h) (bit-xor (load-u64 ent 4) k0))
                    (bit-xor (load-u64 ent 12) k1)) 0) (return 0))
    ;; The last eight bytes can include some that follow the texts. They are shifted out. No text ends the slab.
    (while (< i n)
      (let ((w i64 (bit-xor (load-u64 slab (+ from i)) (load-u64 slab (+ p i)))))
        (set! i (+ i 8))
        (if (> i n) (set! w (shl w (* 8 (- i n)))))
        (if (!= w 0) (return 0))))
    (return 1)))

;; Spread a word over all bits. A product only carries upwards, so the high half is folded back into the low bits.
(def- mix ((h i64)) -> i64
  (let ((p i64 (* h 0x9E3779B97F4A7C15))) (return (bit-xor p (shr p 32)))))

;; One round of the hash: the product of both halves of h, after adding the secret numbers a and b. The products of two
;; different h differ by a given amount for at most one value of a, or else of b. With a constant factor, a change of only the
;; top bits would have the same effect in each app, and so would texts made from such changes.
(def- round ((h i64) (a i64) (b i64)) -> i64
  (return (* (+ (bit-and h 0xffffffff) a) (+ (shr h 32) b))))

;; Probe the cache for the text at slab offset `from` with this key. Returns the offset of its entry, or minus that of the
;; free slot that ends its chain, and the hash. The key and each word of the text take one round. The seed is the address of
;; the slab, which differs from run to run in 64-bit code, plus the app's own number, which a browser draws. Two more steps
;; spread the last round: after one, up to 24 of 1,024 short texts shared a slot in trials, and after two 9, against 8 with
;; random hashes. Probes are double hashed: the low bits of the hash pick a slot, and those from bit 16 on an odd stride,
;; which reaches every slot. So texts that share a first slot go separate ways after it.
(def- entry-find ((slab (slice u8)) (k0 i64) (k1 i64) (from i64)) -> (values i64 i64)
  (if (< (len slab) (sizeof AmApp)) (return (values 0 0)))
  (let* ((base i64 (field-get AmApp slab slab 0)) (b i64 (call-leaf mix (+ base (field-get AmApp mcache_seed slab 0))))
         (a i64 (bit-and b 0xffffffff)) (h i64 k0) (w i64 k1) (n i64 (shr k1 48)) (i i64 0)
         (slots i64 (- (field-get AmApp mcache slab 0) base))
         (texts i64 (- (field-get AmApp mcache_pool slab 0) base)) (mask i64 (field-get AmApp mcache_mask slab 0)))
    (set! b (shr b 32))
    (set! h (+ (call-leaf round h a b) w))
    (while (< i n)
      (set! w (load-u64 slab (+ from i)))
      (set! i (+ i 8))
      (if (> i n) (set! w (shl w (* 8 (- i n)))))
      ;; A round in place.
      (set! h (+ (* (+ (bit-and h 0xffffffff) a) (+ (shr h 32) b)) w)))
    (set! h (call-leaf mix (call-leaf mix (call-leaf round h a b))))
    (set! i h)
    ;; A free slot ends each chain, because a valid configuration has more slots than entries.
    (while (>= mask 0)
      (let ((e i64 (+ slots (* 40 (bit-and i mask)))))
        (if (= (load-u32 slab e) 0) (return (values (- 0 e) h)))
        (if (!= (call-leaf entry-same slab e texts h k0 k1 from) 0) (return (values e h))))
      (set! i (+ i (bit-or 1 (shr h 16)))))
    (return (values 0 h))))

;; Cached size of the text at slab offset `from`, height << 32 | width, or -1.
(def am_layout_s_cached ((slab (slice u8)) (k0 i64) (k1 i64) (from i64)) -> i64
  (let-mv ((e i64) (h i64)) (call-leaf entry-find slab k0 k1 from)
    (return (if (<= e 0) -1 (load-u64 slab (+ e 32))))))

;; A layout's job is an array of i64 words, which stays in the app's event records while the layout waits for the host:
;;   0 tree nodes, 1 records and 2 tree buffer, as slab offsets, 3 the address of the free scratch and 4 its bytes
;;   5 id of the current list and 6 its next row, which C reads, 7 texts missing, 8 the first text plus one, or 0, and 9 the
;;   last one, for the sweep, 10 bytes of native configurations, 11 whether a text has children, which stops the sweep
;;   12 whether the app renders rows, 13 the current list, -1 before the first, 14 number of nodes in the views
;;   15 number of roots that wait for their sizes, 16 next pass, 17 work left before its measuring pass, 18 before pass 0
;;   24 to 31 a list's window
;; The scratch holds the records, 2,048 bytes for the properties of the view that is filled and later for the request table in
;; `measure`, and then the free part.
;;
;; Everything from here on is a slab offset, which each access checks against the slab, unless a comment says address. An
;; address may have a tag in its top byte, as on Android, so its sign means nothing: compare addresses unsigned. Wasm
;; shares calls of the small helpers, and 64-bit code loads in place where that is faster. A test of the word size folds
;; away.

;; Recover typed pointers from two addresses in the app's own arenas. Dereferencing one checks it against null only, as in C.
(def- longs ((a i64) (b i64)) -> (values (ptr i64 mut) (ptr i64 mut)) (return (values a b)))
(def- ptrs ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u8 mut)) (return (values a b)))

;; A view that starts at element i of a caller-supplied array, so Wasm checks no index against it. The guards above
;; each use keep i inside that array. The second result carries the pointer through the typed-view form, and x and y
;; make the view free at -Os; pass 0.
(def- long-at ((p (ptr i64)) (i i64) (x i64) (y i64)) -> (values (ptr i64) i64) (return (values (+ (ptr-addr p) (shl i 3)) 0)))
(def- long-mut ((p (ptr i64 mut)) (i i64) (x i64) (y i64)) -> (values (ptr i64 mut) i64) (return (values (+ (ptr-addr p) (shl i 3)) 0)))
(def- u32-at ((p (ptr u32)) (i i64) (x i64) (y i64)) -> (values (ptr u32) i64) (return (values (+ (ptr-addr p) (shl i 2)) 0)))
(def- u32-mut ((p (ptr u32 mut)) (i i64) (x i64) (y i64)) -> (values (ptr u32 mut) i64) (return (values (+ (ptr-addr p) (shl i 2)) 0)))
(def- u8-mut ((p (ptr u8 mut)) (i i64) (x i64) (y i64)) -> (values (ptr u8 mut) i64) (return (values (+ (ptr-addr p) i) 0)))

;; Load the word at an address.
(def- word ((p i64)) -> i64
  (let-mv ((o (ptr i64 mut)) (z (ptr i64 mut))) (call-leaf longs p p)
    (return (ptr-load-i64 o 0))))
;; Store two words at an address.
(def- pair ((p i64) (a i64) (b i64)) -> void
  (let-mv ((o (ptr i64 mut)) (z (ptr i64 mut))) (call-leaf longs p p)
    (ptr-put-i64! o 0 a)
    (ptr-put-i64! o 1 b)
    (return)))

;; Zero n bytes at p, both multiples of 8.
(def- zero ((slab (slice u8 mut)) (p i64) (n i64)) -> void
  (let ((i i64 0))
    (if (and (= (sizeof Word) 8) (>= n 48))
      (progn
        (slice-sub to slab p n)
        (while (u<= i (- (len to) 32))
          (slice-sub c to i 32)
          (put-u64! c 0 0)
          (put-u64! c 8 0)
          (put-u64! c 16 0)
          (put-u64! c 24 0)
          (set! i (+ i 32)))))
    (while (< i n)
      (put-u64! slab (+ p i) 0)
      (set! i (+ i 8))))
  (return))

;; Copy n bytes to a disjoint place. The last word of a long copy covers its tail.
(def- copy ((slab (slice u8 mut)) (to i64) (from i64) (n i64)) -> void
  (let ((i i64 0))
    (if (and (= (sizeof Word) 8) (>= n 8))
      (progn
        (slice-sub in slab from n)
        (slice-sub out slab to n)
        (while (u< i (- (len in) 8))
          (put-u64! out i (load-u64 in i))
          (set! i (+ i 8)))
        (put-u64! out (- n 8) (load-u64 in (- n 8)))
        (set! i n)))
    (while (< i n)
      (put! slab (+ to i) (at slab (+ from i)))
      (set! i (+ i 1))))
  (return))

;; Measure the text with its record at r and its tree node at q in the width that a measuring pass leaves it: any in pass
;; 0, and in pass 2 the content width. A single line that already fits keeps its height. Store the height, and in pass 0
;; also the width, or request them. Returns 0, or -1 for a style outside the slab.
(def- measure ((slab (slice u8 mut)) (job (ptr i64 mut)) (r i64) (q i64) (pass i64)) -> i64
  (if (or (< (len slab) (sizeof AmApp)) (< r 0) (> r (- (len slab) 48))) (return -1))
  (slice-sub rec slab r 48)
  (let ((limit i64 536870911) (s i64 (load-u32 rec 0)) (from i64 (+ (ptr-load-i64 job 2) (load-u32 rec 24))))
    (if (!= pass 0)
      (progn
        (if (or (> s (- (len slab) 60)) (< q 0) (> q (- (len slab) 144))) (return -1))
        (slice-sub st slab s 60)
        (slice-sub nd slab q 144)
        (set! limit (- (- (load-u32 nd 52) (load-u32 st 36)) (load-u32 st 28)))
        (if (< limit 0) (set! limit 0))
        (if (<= (load-u32 rec 12) limit) (return 0))))
    (let* ((k0 i64 (load-u64 rec 40))
           (k1 i64 (bit-or limit (shl (load-u32 rec 28) 32))))
      (let-mv ((e i64) (h i64)) (call-leaf entry-find slab k0 k1 from)
        (if (<= e 0) (progn
          ;; Add the text at slab offset `from` to the batch unless an equal one is there. A full batch leaves the request to the
          ;; next round. The app counts the requests and the used bytes of the AMMQ buffer. An open-addressed table of 1,024 u16
          ;; request numbers finds an equal request in O(1). It takes the 2,048 bytes of the property list, which only `fill` uses.
          ;; The low ten bits of the hash pick the first slot, and the bits above them the odd number of slots from one probe to the
          ;; next. So the probes reach every slot, and texts that share a first slot go separate ways after it.
          (let* ((base i64 (field-get AmApp slab slab 0)) (queue i64 (- (field-get AmApp mmq_buf slab 0) base))
                 (used i64 (load-u64 slab (offsetof AmApp mreq_count))) (count i64 (bit-and used 0xffffffff)) (used i64 (shr used 32))
                 (table i64 (- (- (ptr-load-i64 job 3) base) 2048)) (slot i64 table) (i i64 h) (n i64 1)
                 (e i64 (+ (offsetof AmApp mreqs) (* 40 count))) (end i64 (+ (+ used 20) (shr k1 48))))
            (ptr-put-i64! job 7 1)
            (if (= count 0) (call-leaf zero slab table 2048))
            (while (!= n 0)
              (set! slot (+ table (shl (bit-and i 1023) 1)))
              (set! n (load-u16 slab slot))
              (if (and (!= n 0) (!= (call-leaf entry-same slab (+ (- (offsetof AmApp mreqs) 40) (* 40 n)) queue h k0 k1 from) 0))
                (return 0))
              (set! i (+ i (bit-or 1 (shr h 10)))))
            (if (or (>= count 512) (< (field-get AmSlabConfig mmq_buf_bytes slab (offsetof AmApp cfg)) end)) (return 0))
            (put-u64! slab (offsetof AmApp mreq_count) (bit-or (+ count 1) (shl end 32)))
            (put-u16! slab slot (bit-and (+ count 1) 0xffff))
            ;; An AMMQ record starts like the entry and ends with the text. Offset 16 is written first, and the key covers it.
            (call-leaf pair (+ (+ e base) 16) (shl (+ used 20) 32) h)
            (call-leaf pair (+ (+ e base) 4) k0 k1)
            (put-u32! slab e (bit-and (+ (field-get AmTurn next_req_id slab (offsetof AmApp turn)) count) 0xffffffff))
            (set! queue (+ queue used))
            (call-leaf copy slab queue e 20)
            (call-leaf copy slab (+ queue 20) from (shr k1 48))
            (return 0))))
        (put-u32! slab (+ (offsetof AmApp stats) 24) (bit-and (+ (load-u32 slab (+ (offsetof AmApp stats) 24)) 1) 0xffffffff))
        (set! e (load-u64 slab (+ e 32)))
        (if (= pass 0) (put-u64! rec 12 e) (put-u32! rec 16 (bit-and (shr e 32) 0xffffffff)))
        (return 0)))))

;; Place the children of the node at q with its record at r in pass 1 (widths) or 3 (heights and positions). Returns 0, an
;; error, or the index of a misplaced child, which fails the layout only after its subtree, so an earlier work error in
;; there still wins.
(def- arrange ((slab (slice u8 mut)) (job (ptr i64)) (work (ptr i64 mut)) (tmp (ptr i64 mut)) (r i64) (q i64)
               (pass i64)) -> i64
  (if (or (< (len slab) (sizeof AmApp)) (< r 0) (> r (- (len slab) 48)) (< q 0) (> q (- (len slab) 144))) (return -1))
  (slice-sub rec slab r 48)
  (slice-sub nd slab q 144)
  (let* ((s i64 (load-u32 rec 0)) (first i64 (load-u64 nd 16)) (n i64 (shr first 32)) (first i64 (bit-and first 0xffffffff))
         (kind i64 (at rec 36))
         (cq i64 (+ (ptr-load-i64 job 0) (* first 144))) (cr i64 (+ (ptr-load-i64 job 1) (* first 48)))
         (column i64 (if (= kind 1) 1 0)) (rc i64 0) (lines i64 0) (wrap i64 0))
    ;; Without children, only a scroll view has something to place.
    (if (and (= n 0) (!= kind 8)) (return 0))
    (if (> s (- (len slab) 60)) (return -1))
    (slice-sub st slab s 60)
    (let ((gap i64 (load-u32 st 40)) (bits i64 (load-u32 st 56)) (width i64 (load-u32 nd 52))
          (w i64 0) (h i64 (- (- (load-u32 nd 56) (load-u32 st 24)) (load-u32 st 32))))
      (set! w (- (- width (load-u32 st 36)) (load-u32 st 28)))
      (if (< w 0) (set! w 0))
      (if (< h 0) (set! h 0))
      ;; A column wraps only within a fixed height.
      (if (and (u<= (- kind 1) 1) (= (bit-and column (shr (load-u32 st 4) 31)) 0))
        (set! wrap (bit-and (shr bits 24) 3)))
      ;; Rows (2) resolve their main axis in pass 1, and columns (1) in pass 3.
      (if (= (* 2 kind) (- 5 pass))
        (progn
          ;; The free scratch holds 32-byte flex items, sizes, offsets, indices and flags: 53 bytes per child.
          (if (> (* n 53) (ptr-load-i64 job 4)) (return -7))
          (let-mv ((sizes (ptr i64 mut)) (pos (ptr i64 mut)))
            (call-leaf longs (+ (ptr-addr tmp) (* n 32)) (+ (ptr-addr tmp) (* n 40)))
            (let-mv ((indices (ptr u32 mut)) (flags (ptr u8 mut)))
              (call-leaf ptrs (+ (ptr-addr tmp) (* n 48)) (+ (ptr-addr tmp) (* n 52)))
              (set! rc (call-leaf am_layout_s_flex slab (field-get AmApp slab slab 0) cq cr n tmp sizes pos indices flags work
                                  (if (= column 0) w h) gap (bit-and (shr bits 8) 255) (+ column (* 2 wrap)))))))
        (if (= pass 1) (set! rc (call-leaf am_layout_s_widths slab cq cr n w (bit-and bits 255)))))
      (if (or (!= rc 0) (= pass 1)) (return rc))
      (if (!= wrap 0)
        (progn
          (set! lines (+ (load-u32 slab (- (+ cr (* n 48)) 28)) 1))
          (if (!= (call-leaf flex-charge work lines) 0) (return -5))
          (set! rc (call-leaf am_layout_s_lines slab cq cr n tmp lines column (if (= column 0) h w) gap (shr bits 24)))
          (if (!= rc 0) (return rc))))
      (set! rc (call-leaf am_layout_s_place slab cq cr n tmp kind s w h lines
                          (if (= (bit-and bits 0x20000000) 0) -1 width)))
      (if (< rc n) (return (if (< rc 0) rc (+ first rc))))
      (if (!= kind 8) (return 0))
      ;; The last child ends the content.
      (set! cq (+ cq (* (- n 1) 144)))
      (if (u> cq (- (len slab) 144)) (return -1))
      (set! rc (call-leaf am_layout_s_scroll (load-u32 st 24) (load-u32 st 32)
                          (if (= n 0) 0 (+ (load-u32 slab (+ cq 48)) (load-u32 slab (+ cq 56))))
                          (field-get AmTurn scale slab (offsetof AmApp turn))))
      (if (< rc 0) (return (if (= n 0) rc (- (+ first n) 1))))
      (put-u64! nd 120 rc)
      (put-u32! slab (+ (+ (ptr-load-i64 job 2) (load-u32 rec 12)) 4) (bit-and rc 0xffffffff))
      (return 0))))

;; Finish the size of node i on the current axis from what its children, text or control need, and add it to its
;; parent's. a and p are the places of both records, p is 0 at the root, and `kids` holds the first child of the parent and
;; their number above it. A row or column sums along its axis, a
;; wrapping row sums the tallest of each line, and the others take the largest child. Returns 0 or an error.
(def- finish ((slab (slice u8 mut)) (a i64) (p i64) (i i64) (pass i64) (kids i64)) -> i64
  (if (or (< (len slab) 60) (< a 0) (> a (- (len slab) 48)) (< p 0) (> p (- (len slab) 48))) (return -1))
  (slice-sub ar slab a 48)
  (let ((kind i64 (at ar 36)) (size i64 (load-u32 ar 4)) (line i64 (load-u32 ar 20)) (before i64 0))
    (if (u<= (- kind 4) 2) (set! size (load-u32 ar (+ 12 (* 2 pass)))))
    (if (= kind 10) (set! size (- 816 (* 160 pass))))
    (set! size (call-leaf am_layout_s_size slab (load-u32 ar 0) pass size))
    (if (< size 0) (return size))
    (put-u64! ar 4 (bit-or (shl size 32) (shr size 32)))
    (set! size (bit-and size 0xffffffff))
    (if (= p 0) (return 0))
    (slice-sub pr slab p 48)
    (let ((k i64 (at pr 36)) (first i64 (bit-and kids 0xffffffff)) (sum i64 (load-u32 pr 4)) (most i64 0)
          (st i64 (load-u32 pr 0)))
      (if (> st (- (len slab) 60)) (return -1))
      (slice-sub st0 slab st 60)
      (let ((gap i64 (load-u32 st0 40)))
        (cond
          ((if (= pass 0) (= k 2) (or (= k 1) (= k 8)))
           (set! sum (+ sum (+ size (if (= i first) 0 gap)))))
          ((or (!= k 2) (= (bit-and (load-u32 st0 56) 0x3000000) 0))
           (set! sum (if (> size sum) size sum)))
          (t
           (progn
             (set! most (load-u32 pr 8))
             (if (!= i first) (set! before (load-u32 slab (- a 28))))
             (if (!= line before)
               (progn (set! sum (+ sum (+ most (if (= before 0) 0 gap)))) (set! most 0)))
             (set! most (if (> size most) size most))
             (put-u32! pr 8 (bit-and most 0xffffffff))
             (if (= (+ i 1) (+ first (shr kids 32)))
               (set! sum (+ sum (+ most (if (= line 0) 0 gap)))))))))
      (put-u32! pr 4 (bit-and sum 0xffffffff))
      (return (if (> sum 536870911) -2 0)))))

;; Slab offset of the object that v names, or 0. As in am_val_obj, its header and payload must lie in one of the context's
;; spaces and carry the tag, and here it also has at least `size` bytes.
(def- object ((slab (slice u8)) (v i64) (tag i64) (size i64)) -> i64
  (if (or (< (len slab) (sizeof AmApp)) (!= (bit-and v 7) tag)) (return 0))
  (let ((i i64 0) (base i64 (field-get AmApp slab slab 0)) (ns i64 (field-get AmExecCtx nspaces slab (offsetof AmApp ctx))))
    (while (< i ns)
      (let ((a i64 (- (field-get Word bits slab (+ (+ (offsetof AmApp ctx) (offsetof AmExecCtx spaces))
                                                   (* (sizeof Word) i))) base)))
        (if (u> a (- (len slab) (sizeof AmArena))) (return 0))
        (let* ((at i64 (- (- v tag) (field-get AmArena base slab a))) (room i64 (- (field-get AmArena used slab a) at)))
          (if (and (>= room 8) (>= at 0))
            (let* ((p i64 (- (- v tag) base)) (n i64 0)
                   (head i64 (if (= (sizeof Word) 8) (load-u64 slab p) (call-leaf word (- v tag)))))
              (set! n (+ (shr head 32) 8))
              (return (if (and (= (bit-and head 65535) (bit-or tag (shl (field-get AmArena arena_id slab a) 8)))
                               (<= n room) (<= size n)) p 0))))))
      (set! i (+ i 1))))
  (return 0))

;; Take n consecutive nodes for the children of node up - 1, or a root for up = 0, with zeros but for their parent and
;; their views, which are at the address `from`. A walk with pass -1 then fills them. Returns the index of the first one,
;; -8 when the tree is full, or -1 for views outside the slab, which Wasm leaves to its memory.
(def- nodes-new ((slab (slice u8 mut)) (job (ptr i64)) (up i64) (n i64) (from i64)) -> i64
  (slice-sub tree slab (ptr-load-i64 job 2) 64)
  (let* ((first i64 (load-u32 tree 4)) (end i64 (+ first n)) (rec i64 (+ (ptr-load-i64 job 1) (* first 48))))
    (if (> (+ (+ 64 (* end 144)) (load-u32 tree 24)) (load-u32 tree 28)) (return -8))
    (put-u32! tree 4 (bit-and end 0xffffffff))
    (call-leaf zero slab (+ (ptr-load-i64 job 0) (* first 144)) (* n 144))
    (call-leaf zero slab rec (* n 48))
    (if (= (sizeof Word) 8)
      (progn
        (set! from (- from (field-get Word bits slab (offsetof AmApp slab))))
        (if (u> from (- (len slab) (* 8 n))) (return -1))))
    (while (!= n 0)
      (set! n (- n 1))
      (put-u32! slab (+ rec 32) (bit-and up 0xffffffff))
      (put-u64! slab (+ rec 40) (if (= (sizeof Word) 8) (load-u64 slab from) (call-leaf word from)))
      (set! from (+ from 8))
      (set! rec (+ rec 48)))
    (return first)))

;; Take n bytes at the back of the tree buffer, rounded up to words, and return their offset in it, or -8. With a
;; nonnegative `from`, copy the n bytes there instead and return offset and length as AmTProp has them, 0 if empty.
(def- back-new ((slab (slice u8 mut)) (job (ptr i64)) (from i64) (n i64)) -> i64
  (if (and (= n 0) (>= from 0)) (return 0))
  (let ((at i64 (ptr-load-i64 job 2)))
    (slice-sub tree slab at 64)
    (let* ((back i64 (+ (load-u32 tree 24) (bit-and (+ n 7) -8))) (off i64 (- (load-u32 tree 28) back)))
      (if (> (+ 64 (* (load-u32 tree 4) 144)) off) (return -8))
      (put-u32! tree 24 (bit-and back 0xffffffff))
      (if (< from 0) (return off))
      (call-leaf copy slab (+ at off) from n)
      (return (bit-or off (shl n 32))))))

;; Fill node i, whose record is at r, from its view, which waits in the record at +40. Lists and native views may not be in
;; a row. Returns 0 or an error.
;;
;; The properties and bindings go to the back of the tree buffer. The scratch behind the records first lists what the node
;; keeps, with the offsets of the strings, because their copies come after the table of all properties. The engine adds its
;; own by id: TEXT_REV 1 (13) and, without another one, an empty TEXT (100) to a text field, and SCROLL_CONTENT_H (17) to a
;; scroll view. A view
;; that am_rt_mk_vnode never saw must still have at most 64 properties, and only a native one has a kind (108), 1 to 64
;; bytes of a-z, 0-9, dot, dash and underscore, and a configuration (109). The native config budget is 8 KiB on
;; slabs below 1 MiB, 64 KiB otherwise. The first pass selects non-default properties and derives the node geometry
;; and scratch style. The second writes the tree payload, records measured text inputs (last property of each id),
;; and only measures the placeholder for an empty text field.
(def- fill ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (i i64) (r i64)) -> i64
  (if (or (< (len slab) (sizeof AmApp)) (< r 0) (> r (- (len slab) 48))) (return -1))
  (slice-sub rec slab r 48)
  (let* ((up i64 (load-u32 rec 32)) (depth i64 0) (v i64 (load-u64 rec 40))
         (base i64 (field-get AmApp slab slab 0)) (nodes i64 (ptr-load-i64 job 0)) (tree i64 (+ base (ptr-load-i64 job 2)))
         ;; Addresses, like the view's own pointers.
         (list i64 (- (ptr-load-i64 job 3) 2048)))
    (if (!= up 0) (set! depth (load-u16 slab (+ (- nodes 110) (* up 144)))))
    (set! v (call-leaf object slab v 5 (sizeof AmVNodeObj)))
    (if (or (= v 0) (> depth 255)) (return -1))
    (if (!= (call-leaf flex-charge work 1) 0) (return -5))
    (set! nodes (+ nodes (* i 144)))
    (if (or (< v 0) (> v (- (len slab) (sizeof AmVNodeObj))) (< nodes 0) (> nodes (- (len slab) 144))) (return -1))
    (slice-sub vn slab v (sizeof AmVNodeObj))
    (slice-sub nd slab nodes 144)
    (let* ((head i64 (load-u64 vn 8)) (kind i64 (bit-and head 255)) (count i64 (shr head 32))
           (binds i64 (bit-and (shr head 13) 0x7f8))
           (p i64 (field-get AmVNodeObj props vn 0)) (end i64 (+ p (bit-and (shr head 4) 0xff0)))
           (own i64 (cond ((= kind 6) 0x10000000d) ((= kind 8) 17) (t 65535))) (to i64 list) (kids i64 0) (out i64 0)
           (more i64 1) (text i64 0) (hint i64 0) (then i64 65535))
      (if (or (> (- end p) 1024) (and (>= (ptr-load-i64 job 13) 0) (or (= kind 9) (= kind 12)))
              (and (= kind 12) (!= count 0))) (return -1))
      ;; The properties and bindings of a view lie in the slab. Wasm leaves that check to its memory.
      (if (and (= (sizeof Word) 8)
               (or (and (!= p end) (or (u> (- p base) (len slab)) (u> (- end base) (len slab))))
                   (and (!= binds 0) (u> (- (field-get AmVNodeObj binds vn 0) base) (- (len slab) binds))))) (return -1))
      (put-u64! nd 0 (load-u64 vn 16))
      (put-u32! nd 12 (bit-and up 0xffffffff))
      (put-u32! nd 32 (bit-and (bit-or kind (shl (+ depth 1) 16)) 0xffffffff))
      (put-u64! nd 36 (if (= kind 9) (load-u64 vn 24) (load-u32 vn 24)))
      (if (= kind 9)
        (progn
          (put-u64! nd 68 (load-u64 vn 32))
          (put-u32! nd 76 (load-u32 vn 40))))
      (put-u64! nd 128 (load-u64 vn 48))
      (put-u32! nd 136 (load-u32 vn 56))
      (put-u32! rec 0 (bit-and (+ v 64) 0xffffffff))
      (put-u32! rec 36 (bit-and kind 255))
      (put-u64! rec 40 0xe001900000)
      ;; `own` is the next property to add, and `then` the one after it.
      (if (= kind 6)
        (progn
          (set! then 65636)
          (set! to p)
          (while (u< to end)
            (let ((a i64 (if (= (sizeof Word) 8) (load-u64 slab (- to base)) (call-leaf word to))))
              (if (and (= (bit-and a 65535) 100) (!= (bit-and a 0xff0000) 0)) (set! then 65535)))
            (set! to (+ to 16)))
          (set! to list)))
      (while (u<= p end)
        (let ((id i64 65535) (a i64 0) (b i64 -1))
          (if (u< p end)
            (progn
              (set! a (if (= (sizeof Word) 8) (load-u64 slab (- p base)) (call-leaf word p)))
              (set! id (bit-and a 65535))
              (set! a (bit-and a -4278190081))
              ;; Keep an integer other than its default, as in am_prop_i32_default, and a string that is not empty.
              ;; NAV_TRANSITION (21) and the FIELD_ID (16) and TEXT (100) of a text field always stay.
              (if (= (bit-and a 0xff0000) 0)
                (if (or (= id (if (= kind 6) 16 21)) (= id 21)
                        (!= (shr a 32)
                            (if (or (> id 23) (= (bit-and (shr 0x80091c id) 1) 0)) 0
                              (bit-and (shr 0x1ff90703fe0001 (* 9 (bit-and (- id (* 3 (shr id 3))) 7))) 511)))) (set! b 0))
                (let ((s i64 (call-leaf object slab
                                        (if (= (sizeof Word) 8) (load-u64 slab (- (+ p 8) base)) (call-leaf word (+ p 8))) 2 8))
                      (n i64 0))
                  (if (!= s 0) (set! n (load-u32 slab (+ s 4))))
                  (if (u<= (- id 108) 1)
                    (progn
                      (if (!= kind 12) (return -1))
                      (if (and (= id 108) (> n 64)) (return -1))
                      (if (= id 109)
                        (progn
                          (ptr-put-i64! job 10 (+ (ptr-load-i64 job 10) n))
                          (if (> (ptr-load-i64 job 10) (if (< (len slab) 1048576) 8192 65536)) (return -7))))
                      (if (and (= id 108) (!= n 0))
                        (let ((j i64 (+ s n)))
                          ;; A native view needs no text size. Its place shows below that the view has a kind.
                          (put-u32! rec 44 (bit-and kind 255))
                          ;; From dash to z, without slash (47), the bytes from : to ^, and backquote (96).
                          (while (> j s)
                            (let ((c i64 (at slab (+ j 7))))
                              (if (or (= c 47) (= c 96) (and (u> (- c 45) 12) (u> (- c 95) 27))) (return -1)))
                            (set! j (- j 1)))))))
                  (if (or (!= n 0) (and (= id 100) (= kind 6)))
                    (progn (set! a (bit-or id 0x10000)) (set! b (bit-or (+ s 8) (shl n 32)))))))))
          (while (< (bit-and own 65535) id)
            (call-leaf pair to own 0)
            (set! own then)
            (set! then 65535)
            (set! to (+ to 16)))
          (if (!= b -1)
            (progn
              (if (= (sizeof Word) 8)
                (progn (put-u64! slab (- to base) a) (put-u64! slab (- (+ to 8) base) b))
                (call-leaf pair to a b))
              (set! to (+ to 16)))))
        (set! p (+ p 16)))
      (if (and (= kind 12) (!= (load-u32 rec 44) 12)) (return -1))
      (set! end to)
      (set! out (call-leaf back-new slab job -1 (+ (- end list) binds)))
      (if (< out 0) (return out))
      (put-u64! nd 24 (bit-or out (bit-or (shl (- end list) 28) (shl binds 45))))
      (set! to (+ tree out))
      (set! p list)
      (while (u< p end)
        (let* ((a i64 (if (= (sizeof Word) 8) (load-u64 slab (- p base)) (call-leaf word p)))
               (b i64 (if (= (sizeof Word) 8) (load-u64 slab (- (+ p 8) base)) (call-leaf word (+ p 8))))
               (id i64 (bit-and a 65535)))
          (if (!= b 0)
            (progn
              (set! b (call-leaf back-new slab job (bit-and b 0xffffffff) (shr b 32)))
              (if (< b 0) (return b))))
          ;; 64-bit code first drops the ids below 64 that are none of these.
          (if (or (= (sizeof Word) 4) (> id 63) (!= (bit-and (shr 0x24018 (bit-and id 63)) 1) 0))
            (progn
              (if (and (= (load-u32 rec 12) 0) (= id 17)) (put-u32! rec 12 (bit-and (- to tree) 0xffffffff)))
              (if (> id 101) (set! more 0))
              (if (!= more 0)
                (cond ((= id 3) (put-u32! rec 44 (bit-and (shr a 32) 0xffffffff)))
                      ((= id 4) (put-u16! rec 42 (bit-and (shr a 32) 65535)))
                      ((= id 14) (put-u16! rec 28 (bit-and (shr a 32) 65535)))
                      ((= id 100) (set! text b))
                      ((= id 101) (set! hint b))))))
          (if (= (sizeof Word) 8)
            (progn (put-u64! slab (- to base) a) (put-u64! slab (- (+ to 8) base) b))
            (call-leaf pair to a b)))
        (set! p (+ p 16))
        (set! to (+ to 16)))
      (call-leaf copy slab (- to base) (- (field-get AmVNodeObj binds vn 0) base) binds)
      (if (!= count 0)
        (progn
          (set! kids (call-leaf nodes-new slab job (+ i 1) count (field-get AmVNodeObj children vn 0)))
          (if (< kids 0) (return kids))
          (set! kids (bit-or kids (shl count 32))) (put-u64! nd 16 kids)))
      (if (u> (- kind 4) 2)
        (if (= (sizeof Word) 8) (put-u64! rec 24 kids))
        (progn
          (if (and (= text 0) (= kind 6)) (set! text hint))
          (put-u32! rec 24 (bit-and text 0xffffffff))
          (put-u16! rec 30 (bit-and (shr text 32) 65535))
          ;; Only the sweep uses the chain of texts, and it skips the children that a forged text can have.
          (if (= (sizeof Word) 8)
            (let ((last i64 (ptr-load-i64 job 9)))
              (set! i (+ i 1)) (if (!= count 0) (ptr-put-i64! job 11 1))
              (if (= last 0) (ptr-put-i64! job 8 i)
                (let ((l i64 (+ (- (ptr-load-i64 job 1) 12) (* last 48))))
                  (put-u32! slab l (bit-and (+ (load-u32 slab l) (shl i 8)) 0xffffffff))))
              (ptr-put-i64! job 9 i)))))
      (return 0))))

;; One pass over the tree below `root` in pre-order. Pass -1 fills the nodes. A measuring pass (0 or 2) charges each
;; node, clears the sizes that its children add to, measures its text, and finishes it after its subtree. After a missing
;; measurement no size is final, but the walk goes on to charge and to collect every text. In the passes from 0 on, the
;; root already has its position and size. Returns 0 or an error.
(def- walk ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (tmp (ptr i64 mut)) (root i64) (pass i64)) -> i64
  (if (< (len slab) 48) (return -1))
  (let ((nodes i64 (ptr-load-i64 job 0)) (recs i64 (ptr-load-i64 job 1)) (i i64 root) (stop i64 -1) (rc i64 0))
    (while (>= i 0)
      (let ((r i64 (+ recs (* i 48))) (q i64 (+ nodes (* i 144))))
        (if (< pass 0) (set! rc (call-leaf fill slab job work i r)))
        (if (u> r (- (len slab) 48)) (return -1))
        (let ((kids i64 (load-u64 slab (+ q 16))))
          (if (= (bit-and pass 1) 0)
            (progn
              (if (!= (call-leaf flex-charge work 1) 0) (return -5))
              (put-u64! slab (+ r 4) 0)
              (if (u<= (- (at slab (+ r 36)) 4) 2) (set! rc (call-leaf measure slab job r q pass)))))
          (if (= (bit-and pass -3) 1) (set! rc (call-leaf arrange slab job work tmp r q pass)))
          (if (> rc 0) (set! stop rc))
          (if (< rc 0) (return rc))
          (if (!= kids 0)
            (set! i (bit-and kids 0xffffffff))
            ;; Leave this node and each parent whose last child it is.
            (let ((from i64 i))
              (set! i -1)
              (while (< i 0)
                (let ((a i64 (+ recs (* from 48))))
                  (if (u> a (- (len slab) 48)) (return -1))
                  (let* ((up i64 (- (load-u32 slab (+ a 32)) 1)) (p i64 (if (= from root) 0 (+ recs (* up 48)))))
                    (set! kids (load-u64 slab (+ (+ nodes (* up 144)) 16)))
                    (if (= (bit-or (bit-and pass 1) (ptr-load-i64 job 7)) 0)
                      (progn
                        (set! rc (call-leaf finish slab a p from pass kids))
                        (if (< rc 0) (return rc))))
                    (if (= from stop) (return -2))
                    (if (= p 0) (return 0))
                    (set! i (+ from 1))
                    (if (= i (+ (bit-and kids 0xffffffff) (shr kids 32)))
                      (progn (set! from up) (set! i -1))))))))))))
  (return 0))

;; Run a pass over all nodes from lo up to `high` without the walk. Top-down passes go in index order, which has each parent
;; before its children. Bottom-up ones measure the chain of texts, which is in the walk's order, and then go backwards. When
;; a text is missing, they still find each size that the walk would. Returns 0 for the same outcome as the walk's, or 1
;; after a failure: then the caller restores the work and walks, because the order decides which error comes first.
(def- sweep ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (tmp (ptr i64 mut)) (lo i64) (high i64)
             (pass i64)) -> i64
  ;; Only 64-bit code sweeps; the guard lets Wasm32 drop the body it never calls.
  (if (!= (sizeof Word) 8) (return 1))
  (if (< (len slab) (sizeof AmApp)) (return 1))
  (let ((nodes i64 (ptr-load-i64 job 0)) (recs i64 (ptr-load-i64 job 1)) (rc i64 0))
    (if (!= (bit-and pass 1) 0)
      (let ((i i64 lo) (r i64 (+ recs (* lo 48))))
        (set! nodes (+ nodes (* lo 144)))
        (while (and (< i high) (= rc 0))
          (if (u> r (- (len slab) 48)) (return 1))
          (let ((kind i64 (at slab (+ r 36))))
            (if (and (u> (- kind 4) 2) (or (!= (load-u32 slab (+ r 28)) 0) (and (= pass 3) (= kind 8))))
              (set! rc (call-leaf arrange slab job work tmp r nodes pass))))
          (set! nodes (+ nodes 144))
          (set! r (+ r 48))
          (set! i (+ i 1)))
        (return (if (= rc 0) 0 1))))
    (let ((hits i64 (load-u32 slab (+ (offsetof AmApp stats) 24))) (text i64 (ptr-load-i64 job 8)) (i i64 high) (r i64 0))
      (set! rc (call-leaf flex-charge work (- high lo)))
      (while (and (!= text 0) (= rc 0))
        (set! r (+ recs (* (- text 1) 48)))
        (set! rc (call-leaf measure slab job r (+ nodes (* (- text 1) 144)) pass))
        (if (u> r (- (len slab) 48)) (return 1))
        (set! text (shr (load-u32 slab (+ r 36)) 8)))
      ;; Finish the children of each node, whose own children are done, and then a root itself.
      (set! r (+ recs (* high 48)))
      (while (and (> i lo) (= rc 0))
        (set! i (- i 1))
        (set! r (- r 48))
        (if (u> r (- (len slab) 48)) (return 1))
        (put-u64! slab (+ r 4) 0)
        (if (u> (- (at slab (+ r 36)) 4) 2)
          (let* ((kids i64 (load-u64 slab (+ r 24))) (c i64 (bit-and kids 0xffffffff)) (last i64 (+ c (shr kids 32)))
                 (kid i64 (+ recs (* c 48))))
            (while (< c last)
              (set! rc (bit-or rc (call-leaf finish slab kid r c pass kids)))
              (set! kid (+ kid 48))
              (set! c (+ c 1)))))
        (if (<= (load-u32 slab (+ r 32)) lo) (set! rc (bit-or rc (call-leaf finish slab r 0 i pass 0)))))
      (if (= rc 0) (return 0))
      ;; Forget the hits and requests, of which there were none before.
      (ptr-put-i64! job 7 0)
      (put-u32! slab (+ (offsetof AmApp stats) 24) (bit-and hits 0xffffffff))
      (put-u64! slab (offsetof AmApp mreq_count) (shl 24 32))))
  (return 1))

;; Window a fixed-height list (TOUCH 4.2 steps 1-4): take a newer jump or keep the offset, clamp it, then add overscan
;; by velocity within the row budget. Views and turns already limit total, height and scale. The result is eight words of
;; the job from 24 on: the largest offset, the clamped one, the jump number, bit 0 for a new generation and bit 1 for a
;; jump, the visible rows, and the materialized rows. Returns -11 when the visible rows of some offset would exceed the
;; budget.
(def am_layout_s_window ((total i64) (height i64) (viewport i64) (scale i64) (least i64) (most i64) (velocity i64)
                         (offset i64) (old_limit i64) (old_seq i64) (seq i64) (target i64) (job (ptr i64 mut))) -> i64
  (if (ptr-null? job) (return -1))
  (ptr-put-i64! job 28 0)
  (ptr-put-i64! job 29 0)
  (ptr-put-i64! job 30 0)
  (ptr-put-i64! job 31 0)
  (let* ((vh i64 (if (< viewport 0) 0 viewport))
         (content i64 (* total height))
         (limit i64 (if (> content vh) (- content vh) 0))
         (jump i64 (if (> seq old_seq) 1 0))
         (eff i64 (if (!= jump 0) target offset))
         (at i64 (call-leaf flex-cap eff 0 limit)))
    (ptr-put-i64! job 24 limit)
    (ptr-put-i64! job 25 at)
    (ptr-put-i64! job 26 (if (!= jump 0) seq old_seq))
    (ptr-put-i64! job 27 (cond ((!= jump 0) 3) ((or (< at eff) (< limit old_limit)) 1) (t 0)))
    (if (or (= total 0) (= vh 0)) (return 0))
    (let* ((first i64 (udiv at height)) (end i64 (udiv (+ (+ at vh) (- height 1)) height))
           (worst i64 (+ (udiv (- vh 1) height) 2)) (spare i64 (udiv (udiv 536870912 scale) height))
           (vel i64 (shr (if (< velocity 0) (- 0 velocity) velocity) 8)))
      (if (> end total) (set! end total))
      (if (> spare 256) (set! spare 256))
      (if (< spare (if (> worst total) total worst)) (return -11))
      (set! spare (- spare (- end first)))
      (let* ((over i64 (+ least (if (< vel most) vel most))) (half i64 (shr spare 1))
             (up i64 (if (< over first) over first)) (down i64 (if (< over (- total end)) over (- total end))))
        ;; Rows above get at most half of what the visible rows leave.
        (if (< half up) (set! up half))
        (if (< (- spare up) down) (set! down (- spare up)))
        (ptr-put-i64! job 28 first)
        (ptr-put-i64! job 29 end)
        (ptr-put-i64! job 30 (- first up))
        (ptr-put-i64! job 31 (+ end down)))))
  (return 0))

;; Add a root, or take row node i >= 0, and fill it from the view v. Then give it its place and size. Both callers
;; have already checked that the slab holds an app. Returns its index plus one, or an error.
(def- root-new ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (v i64) (row i64) (place i64)
                (size i64)) -> i64
  (let ((i i64 row) (rc i64 0) (base i64 (field-get AmApp slab slab 0)))
    ;; The slab's address stands in for the place of a view that is only known here.
    (if (< i 0)
      (progn
        (set! i (call-leaf nodes-new slab job 0 1 base))
        (ptr-put-i64! job 15 (+ (ptr-load-i64 job 15) 1))))
    (if (< i 0) (return i))
    (put-u64! slab (+ (+ (ptr-load-i64 job 1) (* i 48)) 40) v)
    (let-mv ((tmp (ptr i64 mut)) (z (ptr i64 mut))) (call-leaf longs (ptr-load-i64 job 3) (ptr-addr job))
      (set! rc (call-leaf walk slab job work tmp i -1)))
    (call-leaf pair (+ (+ (+ (field-get AmApp slab slab 0) (ptr-load-i64 job 0)) 44) (* i 144)) place size)
    (return (if (< rc 0) rc (+ i 1)))))

;; Fill the lists' rows, one request to C at a time: job words 5 and 6 are the current list's id and the row to render.
;; Takes what C found for the list after rc 3, a row's view after 0, and nothing after 1. What C found is the number of the
;; list's node in the committed tree and, above it, that of its scroll event in this turn, each plus one or 0. The first
;; gives an offset and a jump number, and the second a newer offset and its velocity. Returns 3 to look up a list, 2 to
;; render a row, 0 after the last one, or an error.
(def- lists ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (rc i64) (v i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (let* ((i i64 (ptr-load-i64 job 13)) (nodes i64 (ptr-load-i64 job 0)) (q i64 (+ nodes (* i 144))))
    (if (= rc 1)
      (progn (ptr-put-i64! job 8 0) (ptr-put-i64! job 9 0))
      (let ((height i64 0))
        (if (or (< q 0) (> q (- (len slab) 144))) (return -1))
        (slice-sub lnd slab q 144)
        (set! height (load-u32 lnd 72))
        (if (= rc 3)
          ;; A list without an old node reads its own window, which is still zeros. Refuse a number that no node of the
          ;; committed tree or no scroll event of this turn has.
          ;; The committed tree, if there is one, is in the other one of the two buffers.
          (let* ((base i64 (field-get AmApp slab slab 0)) (old i64 (- (- (+ (field-get Word bits slab (offsetof AmApp tree_buf))
                                  (field-get Word bits slab (+ (offsetof AmApp tree_buf) (sizeof Word))))
                               (* 2 base))
                            (ptr-load-i64 job 2)))
                (index i64 (bit-and v 0xffffffff)) (event i64 (shr v 32)) (total i64 (load-u32 lnd 68))
                (over i64 (load-u32 lnd 76)) (velocity i64 0))
            (if (or (> index (if (!= (field-get AmTurn has_old_tree slab (offsetof AmApp turn)) 0) (load-u32 slab (+ old 4)) 0))
                    (< (field-get AmTurn staged_scroll_count slab (offsetof AmApp turn)) event)) (return -1))
            ;; Its number is one more than its index, and the nodes follow a header of 64 bytes.
            (set! old (if (= index 0) q (+ (- old 80) (* index 144))))
            (if (or (< old 0) (> old (- (len slab) 144))) (return -1))
            (slice-sub ond slab old 144)
            (let ((offset i64 (load-u64 ond 104)) (sample i64 (load-u32 ond 92)) (rows i64 0)
                  (old-lim i64 (load-u64 ond 112)) (old-seq i64 (load-u32 ond 96)))
              (if (!= event 0)
                (progn
                  (set! event (+ (- (offsetof AmApp staged_scroll) 24) (* event 32)))
                  (if (u> event (- (len slab) 16)) (return -1))
                  (slice-sub ev slab event 16)
                  (set! offset (load-u64 ev 0)) (set! velocity (sar (shl (load-u32 ev 8) 32) 32))
                  (set! sample (load-u32 ev 12))))
              (set! rows (call-leaf am_layout_s_window total height (load-u32 lnd 56)
                                    (field-get AmTurn scale slab (offsetof AmApp turn)) (bit-and over 65535) (shr over 16)
                                    velocity offset old-lim old-seq
                                    (load-u32 lnd 136) (load-u64 lnd 128) job))
              (if (!= rows 0) (return rows))
              (set! old (ptr-load-i64 job 30))
              (ptr-put-i64! job 6 old)
              (set! over (ptr-load-i64 job 31))
              (set! rows (- over old))
              (put-u64! lnd 80 (bit-or old (shl over 32)))
              (put-u32! lnd 92 (bit-and sample 0xffffffff))
              (put-u64! lnd 96 (bit-or (ptr-load-i64 job 26) (shl velocity 32)))
              (put-u64! lnd 104 (ptr-load-i64 job 25))
              (put-u64! lnd 112 (ptr-load-i64 job 24))
              (put-u64! lnd 120 (* total height))
              ;; Flag 2 for a new generation, also at the end of the sample numbers, 4 for a jump and 16 for an event.
              (set! sample (bit-or (bit-or (ptr-load-i64 job 27) (if (>= sample 0xffffff00) 1 0)) (if (= event 0) 0 8)))
              (put! lnd 33 (bit-and (shl sample 1) 255))
              (if (and (!= total 0) (= (ptr-load-i64 job 12) 0)) (return -12))
              (if (!= rows 0)
                (progn
                  (ptr-put-i64! job 15 (+ (ptr-load-i64 job 15) rows))
                  (set! old (call-leaf nodes-new slab job (+ i 1) rows base))
                  (if (< old 0) (return old))
                  (put-u64! lnd 16 (bit-or old (shl rows 32)))))))
          ;; Put the row below the others, and mark it as one.
          (let* ((row i64 (ptr-load-i64 job 6)) (k i64 (- row (load-u32 lnd 80)))
                 (n i64 (+ (load-u32 lnd 16) k)) (p i64 (+ nodes (* n 144)))
                 (e i64 (call-leaf root-new slab job work v n (shl (* k height) 32)
                                   (bit-or (load-u32 lnd 52) (shl height 32)))))
            (if (< e 0) (return e))
            (if (u> p (- (len slab) 144)) (return -1))
            (put-u64! slab p row)
            (put! slab (+ p 33) 8)
            (ptr-put-i64! job 6 (+ row 1))))
        (if (< (ptr-load-i64 job 6) (load-u32 lnd 84)) (return 2))))
    (set! nodes (ptr-load-i64 job 14))
    (while (< i (- nodes 1))
      (set! i (+ i 1))
      (set! q (+ q 144))
      (if (u> q (- (len slab) 144)) (return -1))
      (if (= (at slab (+ q 32)) 9)
        (progn (ptr-put-i64! job 13 i) (ptr-put-i64! job 5 (load-u32 slab (+ q 40))) (return 3))))
    (ptr-put-i64! job 13 nodes))
  (return 0))

;; Run the remaining passes over the nodes from lo on: the views (lo = 0) or the list rows, whose parents precede lo. Each
;; root already has its position and size. A pass that fails in a sweep runs again as a walk, whose order decides the error.
;; The last pass overwrites its input, so there the walk starts over. Wasm only has walks, to stay small.
(def- subtrees ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (lo i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (let-mv ((tmp (ptr i64 mut)) (z (ptr i64 mut))) (call-leaf longs (ptr-load-i64 job 3) (ptr-addr job))
    (let ((seen i64 -1) (rc i64 0))
      (while (< (ptr-load-i64 job 16) 4)
        (let ((pass i64 (ptr-load-i64 job 16)) (go i64 1) (i i64 lo) (k i64 0) (left i64 (ptr-load-i64 work 0)))
          (if (= (bit-and pass 1) 0) (ptr-put-i64! job 17 left))
          (if (and (= (sizeof Word) 8) (= pass 0)) (ptr-put-i64! job 18 left))
          (if (and (= (sizeof Word) 8) (< seen 0) (= (ptr-load-i64 job 11) 0))
            (let ((mark i64 left))
              (set! go (call-leaf sweep slab job work tmp lo (load-u32 slab (+ (ptr-load-i64 job 2) 4)) pass))
              (if (!= go 0)
                (progn
                  (if (= pass 3)
                    (progn
                      (set! pass 0)
                      (set! mark (ptr-load-i64 job 18))
                      (ptr-put-i64! job 17 mark)
                      (set! seen (load-u32 slab (+ (offsetof AmApp stats) 24)))))
                  (ptr-put-i64! work 0 mark)))))
          (while (and (!= go 0) (< k (ptr-load-i64 job 15)))
            (if (<= (load-u32 slab (+ (+ (ptr-load-i64 job 0) (* i 144)) 12)) lo)
              (progn
                (set! rc (call-leaf walk slab job work tmp i pass))
                (if (!= rc 0)
                  (progn (if (>= seen 0) (put-u32! slab (+ (offsetof AmApp stats) 24) (bit-and seen 0xffffffff)))
                         (return rc)))
                (set! k (+ k 1))))
            (set! i (+ i 1)))
          (ptr-put-i64! job 16 pass)
          (if (!= (ptr-load-i64 job 7) 0) (return 1))
          (ptr-put-i64! job 16 (+ pass 1))))
      (ptr-put-i64! job 16 0)
      (ptr-put-i64! job 15 0)))
  (return 0))

;; Forget all measurements, for another measuring environment `gen` of the host.
(def am_layout_s_flush ((slab (slice u8 mut)) (gen i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (if (!= (field-get AmApp mcache_count slab 0) 0)
    (call-leaf zero slab (- (field-get AmApp mcache slab 0) (field-get AmApp slab slab 0))
               (* 40 (+ (field-get AmApp mcache_mask slab 0) 1))))
  (put-u64! slab (offsetof AmApp mcache_pool_used) 0)
  (field-put! AmApp mcache_env_gen slab 0 (bit-and gen 0xffffffff))
  (return 0))

;; Cache the host's size of the text at slab offset `from`, whose key is k0 and k1. Returns 0, or -7 for a text larger than
;; the pool, or for a second flush in one turn. After the first one the cache holds only this turn's texts, so a second one
;; proves that they exceed it: each further round would evict its own results and ask for them again.
(def am_layout_s_insert ((slab (slice u8 mut)) (k0 i64) (k1 i64) (from i64) (w i64) (h i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (let ((n i64 (shr k1 48)) (base i64 (field-get AmApp slab slab 0)))
    ;; The second round either has room or fails, because the first one set the flag.
    (while (>= n 0)
      (let* ((used i64 (load-u64 slab (offsetof AmApp mcache_pool_used))) (count i64 (shr used 32)) (used i64 (bit-and used 0xffffffff)))
        (let-mv ((e i64) (hash i64)) (call-leaf entry-find slab k0 k1 from)
          (if (> e 0) (return 0))
          (if (and (<= (+ used n) (field-get AmSlabConfig mcache_pool_bytes slab (offsetof AmApp cfg)))
                   (> (field-get AmSlabConfig mcache_max_entries slab (offsetof AmApp cfg)) count))
            (progn
              (put-u64! slab (offsetof AmApp mcache_pool_used) (bit-or (+ used n) (shl (+ count 1) 32)))
              (set! e (- base e))
              ;; Each pair covers the second word of the one before.
              (call-leaf pair (+ e 24) hash (bit-or w (shl h 32)))
              (call-leaf pair (+ e 16) (shl used 32) hash)
              (call-leaf pair e 1 0)
              (call-leaf pair (+ e 4) k0 k1)
              (call-leaf copy slab (+ (- (field-get AmApp mcache_pool slab 0) base) used) from n)
              (return 0)))
          (if (or (!= (field-get AmTurn mcache_evicted slab (offsetof AmApp turn)) 0)
                  (> n (field-get AmSlabConfig mcache_pool_bytes slab (offsetof AmApp cfg)))) (return -7))
          (field-put! AmTurn mcache_evicted slab (offsetof AmApp turn) 1)
          (call-leaf am_layout_s_flush slab (field-get AmApp mcache_env_gen slab 0))))))
  (return -7))

;; Begin a layout: reset the arenas to the end of view(), clear the staged tree and build it from view()'s result, which is
;; one root, or a vec of the main one, which may be nil, and up to eight screens of screen id, presentation, title and root.
;; The main view and the screens get the box inside the safe areas, and a sheet the height below its top margin. Returns 0
;; or an error.
(def- start ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (render i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (slice-sub turn slab (offsetof AmApp turn) (sizeof AmTurn))
  (let* ((base i64 (field-get AmApp slab slab 0)) (w i64 (field-get AmTurn w turn 0))
         (h i64 (field-get AmTurn h turn 0))
         (y i64 (field-get AmTurn safe_top turn 0))
         (low i64 (field-get AmTurn safe_bot turn 0))
         (x i64 (field-get AmTurn safe_left turn 0))
         (right i64 (field-get AmTurn safe_right turn 0))
         (keys i64 (field-get AmTurn keyboard_bot turn 0)) (sides i64 (bit-or x (bit-or right keys)))
         (gen i64 (field-get AmTurn measure_env_gen turn 0))
         (profile i64 (field-get AmApp profile slab 0))
         (cap i64 (bit-and (field-get AmSlabConfig tree_snapshot_bytes slab (offsetof AmApp cfg)) 0xfffffff8))
         ;; A record for each node that fits, 48 * ((cap - 64) / 144), and the property list. The factor is 2^33 / 9,
         ;; rounded up.
         (taken i64 (+ 2048 (* 48 (shr (* (- cap 64) 954437177) 37))))
         (scratch i64 (field-get AmArena base slab (offsetof AmApp scratch)))
         (room i64 (- (field-get AmArena cap slab (offsetof AmApp scratch)) taken))
         (tree i64 (if (= (field-get AmApp tree_active slab 0) 0)
                       (field-get Word bits slab (+ (offsetof AmApp tree_buf) (sizeof Word)))
                     (field-get Word bits slab (offsetof AmApp tree_buf))))
         (i i64 (- tree base)) (view i64 (field-get AmTurn view_root turn 0)) (v i64 view) (p i64 0)
         (end i64 0) (table i64 0))
    ;; Lengths up to 2^29 - 1, and a scale from 16 to 128.
    (if (or (u> (- (field-get AmTurn scale turn 0) 16) 112)
            (!= (shr (bit-or w (bit-or h (bit-or y (bit-or low sides)))) 29) 0)) (return -1))
    (field-put! AmArena used slab (offsetof AmApp frame) (field-get AmTurn frame_mark turn 0))
    (field-put! AmExecCtx fuel slab (offsetof AmApp ctx) (field-get AmTurn fuel_mark turn 0))
    (ptr-put-i64! work 0 (field-get AmTurn work_mark turn 0))
    (if (!= (field-get AmApp mcache_env_gen slab 0) gen) (call-leaf am_layout_s_flush slab gen))
    (ptr-put-i64! job 0 (+ i 64))
    (ptr-put-i64! job 1 (- scratch base))
    (ptr-put-i64! job 2 i)
    (ptr-put-i64! job 3 (+ scratch taken))
    (ptr-put-i64! job 4 room)
    (ptr-put-i64! job 12 render)
    (ptr-put-i64! job 13 -1)
    ;; The header: "AMTS", the capacity, then the measuring environment, viewport, top and bottom areas and scale.
    (call-leaf zero slab i 64)
    (call-leaf pair tree 0x53544d41 0)
    (call-leaf pair (+ tree 24) (shl cap 32) 0)
    (call-leaf copy slab (+ i 32) (+ (offsetof AmApp turn) (offsetof AmTurn measure_env_gen)) 24)
    (if (< room 0) (return -7))
    (field-put! AmArena used slab (offsetof AmApp scratch) (bit-and taken 0xffffffff))
    ;; The side areas and the keyboard, with the profiles that have them.
    (if (or (= profile 1) (and (= profile 2) (!= sides 0)))
      (progn
        (set! i (call-leaf back-new slab job -1 16))
        (if (< i 0) (return i))
        (call-leaf pair (+ tree 56) i 0)
        (call-leaf pair (+ tree i) (bit-or x (shl right 32)) keys)
        (if (< h y) (set! y h))
        (if (< w x) (set! x w))
        (if (< low keys) (set! low keys))
        (set! w (call-leaf flex-cap (- (- w x) right) 0 w)))
      (set! x 0))
    (set! x (bit-or x (shl y 32)))
    (set! h (- h y))
    (set! low (- h low))
    (set! low (bit-or w (shl (if (< low 0) 0 low) 32)))
    (set! h (- h 864))
    (set! h (if (= profile 2) (bit-or w (shl (if (< h 0) 0 h) 32)) low))
    (if (and (!= view 1) (!= (bit-and view 7) 5))
      (progn
        (set! p (call-leaf object slab view 3 16))
        (if (= p 0) (return -1))
        (set! p (+ p base))
        (set! end (- (shr (call-leaf word p) 32) 8))
        (if (or (!= (bit-and end 7) 0) (> end 64)) (return -1))
        (set! v (call-leaf word (+ p 8)))))
    ;; `end` is the size of the screens' vec elements from here on.
    (set! i 0)
    (if (!= v 1)
      (progn
        (set! i (call-leaf root-new slab job work v -1 x low))
        (if (< i 0) (return i))))
    (if (> end 0)
      (progn
        (set! table (call-leaf back-new slab job -1 (* 2 end)))
        (if (< table 0) (return table))))
    (call-leaf pair (+ tree 8) (shl i 32) (bit-or (shr end 3) (shl table 32)))
    (set! table (+ table tree))
    (set! p (+ p 16))
    (set! end (+ p end))
    (set! y table)
    (while (u< p end)
      (let ((s i64 (+ (call-leaf object slab (call-leaf word p) 3 40) base)))
        (if (= s base) (return -1))
        (let* ((id i64 (call-leaf word (+ s 8))) (kind i64 (call-leaf word (+ s 16)))
               (title i64 (call-leaf object slab (call-leaf word (+ s 24)) 2 8))
               ;; A missing title counts as too long.
               (n i64 (if (= title 0) 65536 (shr (call-leaf word (+ title base)) 32))) (j i64 table)
               (root i64 (call-leaf word (+ s 32))))
          ;; Fixnums are shifted by three.
          (if (or (!= (shr (call-leaf word s) 32) 32) (!= (bit-and (bit-or id kind) 7) 0) (u> id 0x7fffffff8)
                  (u> (- kind 8) 16)
                  (= (call-leaf object slab root 5 (sizeof AmVNodeObj)) 0) (> n 65535)) (return -1))
          (set! id (shr id 3))
          (while (u< j y)
            (if (= (bit-and (call-leaf word j) 0xffffffff) id) (return -13))
            (set! j (+ j 16)))
          (set! title (call-leaf back-new slab job (+ title 8) n))
          (if (< title 0) (return title))
          (set! i (call-leaf root-new slab job work root -1 x (if (= kind 16) h low)))
          (if (< i 0) (return i))
          (call-leaf pair y (bit-or id (shl i 32)) (bit-or (bit-or (shr kind 3) (shl n 16)) (shl title 32)))))
      (set! y (+ y 16))
      (set! p (+ p 8)))
    (ptr-put-i64! job 14 (shr (call-leaf word tree) 32))
    (return 0)))

;; Lay out the turn's view, for am_layout_run. C calls this with rc 1 and v 1 if the app can render rows, and again after
;; each answer to a request: 2 for the view of row 6 of list 5 (job words), which comes with its status, and 3 for
;; the numbers of list 5 in the committed tree and in this turn's scroll events, which come back with rc 3. The job of a
;; layout stays in the event records, which are free after a turn's events. `work` is the app's remaining work. A layout
;; that waits for measurements goes on from there, unless an eviction may have dropped earlier ones: then it starts over.
;; Returns the layout's status.
(def am_layout_s_run ((slab (slice u8 mut)) (job (ptr i64 mut)) (work (ptr i64 mut)) (rc i64) (v i64)) -> i64
  (if (< (len slab) (sizeof AmApp)) (return -1))
  (let ((out i64 (if (< rc 0) rc 0)) (next i64 rc) (n i64 0) (queue i64 0))
    (if (= rc 1)
      (progn
        ;; No requests yet, and the AMMQ buffer holds only its 24-byte header. `start` relies on this too.
        (put-u64! slab (offsetof AmApp mreq_count) (shl 24 32))
        (if (and (= (field-get AmApp turn_state slab 0) 1)
                 (= (field-get AmTurn mcache_evicted slab (offsetof AmApp turn)) 0))
          (progn
            (ptr-put-i64! job 7 0)
            (ptr-put-i64! work 0 (ptr-load-i64 job 17)))
          (progn
            (call-leaf zero slab (offsetof AmApp ev_recs) 256)
            (set! out (call-leaf start slab job work v))))
        ;; The views, unless the layout got to its rows before.
        (if (>= (ptr-load-i64 job 13) 0) (set! next -1)
          (if (= out 0)
            (set! out (call-leaf subtrees slab job work 0))))
        (if (!= out 0) (set! next -1))))
    (if (>= next 0) (set! out (call-leaf lists slab job work next v)))
    (if (> out 1) (return out))
    (if (= out 0)
      (progn
        (field-put! AmArena used slab (offsetof AmApp scratch)
                    (bit-and (- (ptr-load-i64 job 3) (field-get AmArena base slab (offsetof AmApp scratch))) 0xffffffff))
        (set! out (call-leaf subtrees slab job work (ptr-load-i64 job 14)))))
    (if (and (= out -5) (= (field-get AmExecCtx trap slab (offsetof AmApp ctx)) 0) (!= rc -5))
      (field-put! AmExecCtx trap slab (offsetof AmApp ctx) 0xfffffffb))
    ;; Count the requests, and after a missing measurement (1) write the AMMQ header: "AMMQ", version 1, the round, token,
    ;; environment and count.
    (set! n (field-get AmApp mreq_count slab 0))
    (field-put! AmTurn next_req_id slab (offsetof AmApp turn)
                (bit-and (+ (field-get AmTurn next_req_id slab (offsetof AmApp turn)) n) 0xffffffff))
    (put-u32! slab (+ (offsetof AmApp stats) 28) (bit-and (+ (load-u32 slab (+ (offsetof AmApp stats) 28)) n) 0xffffffff))
    (if (!= out 1)
      (put-u64! slab (offsetof AmApp mreq_count) n)
      (let ((misses i64 (+ (field-get AmTurn measure_misses slab (offsetof AmApp turn)) n))
            (round i64 (shr (+ 2 (ptr-load-i64 job 16)) 1)))
        (if (> misses 4096) (return -14))
        (if (= n 0) (return -7))
        (put-u64! slab (+ (offsetof AmApp turn) (offsetof AmTurn measure_round))
                  (bit-or (bit-and round 0xffffffff) (shl misses 32)))
        (set! queue (field-get AmApp mmq_buf slab 0))
        (set! misses (field-get AmTurn token slab (offsetof AmApp turn)))
        (call-leaf pair queue (bit-or 0x1514d4d41 (shl round 48)) misses)
        (call-leaf pair (+ queue 8) misses (bit-or (field-get AmTurn measure_env_gen slab (offsetof AmApp turn))
                                                   (shl n 32)))))
    (return out)))

;; Variable-height lists expose a freestanding, allocation-free ABI. The narrow C ABI supplies int32_t, uint32_t,
;; int or size_t in one register (i32 on Wasm32); each entry masks or sign-extends narrow inputs before use.
;; The caller owns cap heights (active heights are in [16, 65536]) and a Fenwick tree of cap + 1 words: word 0
;; is zero and word i sums the (i & -i) heights ending at item i - 1. Positive heights make prefix sums increasing.
(struct-layout AmVarList (heights (ptr i32 mut)) (bit (ptr i64 mut)) (cap u32) (count u32))
(struct-layout AmVarListWindow (first_idx u32) (end_idx u32) (window_origin_y_q4 i64) (content_h_q4 i64) (max_scroll_q4 i64)
  (clamped_scroll_q4 i64))

;; Both C structs arrive as pointers to 64-bit words. The last word of a list packs cap | count << 32, and the first word
;; of a window packs both indices. Two pointers fill two words on 64-bit targets and share one on Wasm32.

;; Recover the two arrays that a caller stored in its list.
(def- list-arrays ((vl (ptr u64))) -> (values (ptr u32 mut) (ptr i64 mut))
  (let ((w i64 (ptr-load-u64 vl 0)))
    (if (= (sizeof AmVarList) 16) (return (values (bit-and w 0xffffffff) (shr w 32))))
    (return (values w (ptr-load-u64 vl 1)))))

;; Clamp the int32_t in h's low half to [AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX].
(def- clamp-row ((h i64)) -> i64 (return (call-leaf flex-cap (sar (shl h 32) 32) 16 65536)))

;; Descend by binary lifting from AM_MAX_LAZY_TOTAL and return the largest index in [0, n] whose prefix sum is <= y.
;; A negative y means no limit: the descent reaches n and returns the sum of all n heights instead. n < 1 reads nothing.
(def- bit-seek ((bit (ptr i64)) (n i64) (y i64)) -> i64
  (let ((pos i64 0) (left i64 y) (step i64 33554432))
    (while (!= step 1) (set! step (shr step 1))
      (let ((next i64 (+ pos step)))
        (if (> next n) (continue))
        (let ((w i64 0)) (if (= (sizeof Word) 8) (set! w (ptr-load-i64 bit (bit-and next 0x3ffffff)))
            (let-mv ((o (ptr i64)) (z i64)) (call-leaf long-at bit next 0 0) (set! w (ptr-load-i64 o 0))))
          (if (u> w left) (continue)) (set! left (- left w))
          (set! pos next))))
    (return (if (< y 0) (- y left) pos))))

;; Move a scroll offset with its anchor, wrapping modulo 2^64, then clamp it to [0, total - viewport].
;; A negative viewport counts as zero, and a list shorter than its viewport cannot scroll.
(def- anchor-scroll ((scroll i64) (shift i64) (total i64) (viewport i64)) -> i64
  (if (< viewport 0) (set! viewport 0))
  (if (< total 0) (set! total 0))
  (return (call-leaf flex-cap (+ scroll shift) 0 (- total viewport))))

;; Store row idx's new height, add the change to every tree word that covers it, and return the change with the
;; list's total when the caller needs it (total is 1) or zero otherwise. Reading the total here, before either
;; output is stored, is what lets an output alias a tree word. Indices keep their u32 width, so the checked
;; pointer forms need not prove that range again.
(def- set-row ((vl (ptr u64)) (n i64) (idx i64) (h i64) (total i64)) -> (values i64 i64)
  (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
    (let* ((new i64 (call-leaf clamp-row h)) (i i64 (bit-and idx 0xffffffff)) (old i64 0) (at i64 (+ i 1)))
      (if (= (sizeof Word) 8) (progn (set! old (ptr-load-u32 heights i)) (ptr-put-u32! heights i (bit-and new 0x1ffff)))
        (let-mv ((u (ptr u32 mut)) (b (ptr u8 mut))) (call-leaf ptrs (+ (ptr-addr heights) (shl i 2)) 0)
          (set! old (ptr-load-u32 u 0)) (ptr-put-u32! u 0 new)))
      (let ((d i64 (- new (sar (shl old 32) 32))))
        (while (and (!= d 0) (u<= at n))
          (if (= (sizeof Word) 8)
            (let ((j i64 (bit-and at 0xffffffff))) (ptr-put-i64! bit j (+ (ptr-load-i64 bit j) d)))
            (let-mv ((o (ptr i64 mut)) (z (ptr i64 mut))) (call-leaf longs (+ (ptr-addr bit) (shl at 3)) 0)
              (ptr-put-i64! o 0 (+ (ptr-load-i64 o 0) d)))) (set! at (+ at (bit-and at (neg at)))))
        (return (values d (if (= total 0) 0 (call-leaf bit-seek bit n -1))))))))

;; Fill `out` with the rows around scroll y. Every tree read precedes the first store. Rows [first, end) cover the
;; viewport [top, top + vh): both searches stop at item n - 1, because sums strictly increase and the last visible item
;; is the one whose prefix sum is <= bottom - 1. Overscan spends only the budget the visible rows leave, at most half
;; above, and more than 256 visible rows is -11.
(def- fill-window ((bit (ptr i64)) (n i64) (y i64) (vh i64) (over i64) (out (ptr i64 mut))) -> i64
  (let ((total i64 (call-leaf bit-seek bit n -1)) (rows i64 0))
    (let ((top i64 (call-leaf anchor-scroll y 0 total vh)))
      (if (> vh 0)
        (let* ((first i64 (call-leaf bit-seek bit (- n 1) top))
               (end i64 (+ (call-leaf bit-seek bit (- n 1) (- (+ top vh) 1)) 1))
               (room i64 (- 256 (- end first))))
          (if (< room 0) (set! rows -11)
            (let* ((ov i64 (call-leaf flex-cap over 0 64))
                   (up i64 (call-leaf flex-cap (shr room 1) 0 (if (< first ov) first ov)))
                   (rest i64 (- room up))
                   (down i64 (+ end (call-leaf flex-cap rest 0 ov))))
              (set! rows (bit-or (- first up) (shl (call-leaf flex-cap down 0 n) 32)))))))
      (let* ((kept i64 (if (< rows 0) 0 rows))
             (origin i64 (call-leaf bit-seek bit (bit-and kept 0xffffffff) -1)))
        (ptr-put-i64! out 0 kept)
        (ptr-put-i64! out (/ (offsetof AmVarListWindow window_origin_y_q4) 8) origin)
        (ptr-put-i64! out (/ (offsetof AmVarListWindow content_h_q4) 8) total)
        (ptr-put-i64! out (/ (offsetof AmVarListWindow max_scroll_q4) 8) (call-leaf anchor-scroll total 0 total vh))
        (ptr-put-i64! out (/ (offsetof AmVarListWindow clamped_scroll_q4) 8) top)
        (return (if (< rows 0) rows 0))))))

;; One more than the count of a live list whose viewport and scroll distance lie in [0, AM_VARLIST_COORD_MAX],
;; or zero. Returning the count saves both host entries from reading the list again.
(def- varlist-ok ((vl (ptr u64)) (vh i64) (dist i64)) -> i64
  (if (ptr-null? vl) (return 0))
  (let* ((size i64 (ptr-load-u64 vl (/ (offsetof AmVarList cap) 8))) (cap i64 (bit-and size 0xffffffff)))
    (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
      (if (or (ptr-null? heights) (ptr-null? bit) (= cap 0) (> (shr size 32) cap)
              (u> vh 0x400000000000) (u> dist 0x400000000000)) (return 0))
      (return (+ (shr size 32) 1)))))

;; Clamp a row height to [AM_LAZY_ITEM_H_MIN, AM_LAZY_ITEM_H_MAX].
(def am_varlist_clamp_height ((h usize)) -> isize (return (call-leaf clamp-row h)))

;; Initialize the Fenwick tree in O(N), using the default height when init is null. Each clamped row's tree word
;; adds the finished words below it: i - 1, i - 2, i - 4, etc., averaging one per item.
(def am_varlist_init ((vl (ptr u64 mut)) (heights (ptr u32 mut)) (bit (ptr i64 mut)) (cap usize) (count usize)
                      (init (ptr u32)) (default_h usize)) -> isize
  (if (ptr-null? vl) (return -1))
  (let ((room i64 (bit-and cap 0xffffffff)) (n i64 (bit-and count 0xffffffff)) (h i64 (call-leaf clamp-row default_h))
        (i i64 0))
    (if (or (> n room) (> room 16777216)) (return -7))
    (if (and (!= n 0) (or (ptr-null? heights) (ptr-null? bit))) (return -1))
    (if (= (sizeof AmVarList) 16)
      (ptr-put-u64! vl 0 (bit-or (ptr-addr heights) (shl (ptr-addr bit) 32)))
      (progn (ptr-put-u64! vl 0 (ptr-addr heights)) (ptr-put-u64! vl 1 (ptr-addr bit))))
    (ptr-put-u64! vl (/ (offsetof AmVarList cap) 8) (bit-or room (shl n 32)))
    (if (not (ptr-null? bit)) (ptr-put-i64! bit 0 0))
    (while (if (= (sizeof Word) 8) (u< i n) (< i n)) (if (= (sizeof Word) 8)
        (progn (if (not (ptr-null? init)) (set! h (call-leaf clamp-row (ptr-load-u32 init (bit-and i 0xffffff)))))
          (ptr-put-u32! heights (bit-and i 0xffffff) (bit-and h 0x1ffff)))
        (progn (if (not (ptr-null? init))
            (let-mv ((u (ptr u32)) (z i64)) (call-leaf u32-at init i 0 0) (set! h (call-leaf clamp-row (ptr-load-u32 u 0)))))
          (let-mv ((u (ptr u32 mut)) (z i64)) (call-leaf u32-mut heights i 0 0) (ptr-put-u32! u 0 h)))) (set! i (+ i 1))
      (let ((w i64 h) (k i64 1))
        (while (= (bit-and i k) 0) (if (= (sizeof Word) 8) (set! w (+ w (ptr-load-i64 bit (bit-and (- i k) 0x1ffffff))))
            (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut bit (- i k) 0 0) (set! w (+ w (ptr-load-i64 o 0)))))
          (set! k (shl k 1)))
        (if (= (sizeof Word) 8) (ptr-put-i64! bit (bit-and i 0x1ffffff) w)
          (let-mv ((o (ptr i64 mut)) (z i64)) (call-leaf long-mut bit i 0 0) (ptr-put-i64! o 0 w))))) (return 0)))

;; Update one row in O(log N) and report its signed change if out_delta is non-null.
(def am_varlist_set_height ((vl (ptr u64)) (idx usize) (h usize) (out_delta (ptr i64 mut))) -> isize
  (if (ptr-null? vl) (return -1))
  (let ((n i64 (shr (ptr-load-u64 vl (/ (offsetof AmVarList cap) 8)) 32)) (i i64 (bit-and idx 0xffffffff)))
    (if (>= i n) (return -7))
    (let-mv ((d i64) (total i64)) (call-leaf set-row vl n i h 0)
      (if (not (ptr-null? out_delta)) (ptr-put-i64! out_delta 0 d))))
  (return 0))

;; Sum heights[0..k) in O(log N), clamping k to the active count.
(def am_varlist_prefix ((vl (ptr u64)) (k usize)) -> i64
  (if (ptr-null? vl) (return 0))
  (let ((n i64 (shr (ptr-load-u64 vl (/ (offsetof AmVarList cap) 8)) 32)) (i i64 (bit-and k 0xffffffff)))
    (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
      (return (call-leaf bit-seek bit (if (< i n) i n) -1)))))

;; Sum the entire list in O(log N).
(def am_varlist_total_height ((vl (ptr u64))) -> i64 (return (call-leaf am_varlist_prefix vl 0xffffffff)))

;; Find the largest index with prefix <= y in O(log N); nonpositive y maps to zero.
(def am_varlist_find_offset ((vl (ptr u64)) (y i64)) -> usize
  (if (or (ptr-null? vl) (<= y 0)) (return 0))
  (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
    (return (call-leaf bit-seek bit (shr (ptr-load-u64 vl (/ (offsetof AmVarList cap) 8)) 32) y))))

;; Preserve the anchor's screen offset exactly for magnitudes <= 2^61, subject to the scroll clamp.
(def am_varlist_anchor_scroll ((scroll i64) (from i64) (to i64) (total i64) (viewport i64)) -> i64
  (return (call-leaf anchor-scroll scroll (- to from) total viewport)))

;; Keep every visible row and budget overscan from the rows left. Return -11 with an empty window if visible rows alone exceed the budget.
(def am_varlist_window ((vl (ptr u64)) (y i64) (vh i64) (over usize) (out (ptr i64 mut))) -> isize
  (if (or (ptr-null? vl) (ptr-null? out)) (return -1))
  (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
    (return (call-leaf fill-window bit (shr (ptr-load-u64 vl (/ (offsetof AmVarList cap) 8)) 32) y vh
                       (bit-and over 0xffffffff) out))))

;; Validate before any store. anchor == count anchors the bottom. The outputs are optional and cannot alias each
;; other; they may alias the tree, so read the new scroll before writing either.
(def am_varlist_set_height_anchored ((vl (ptr u64)) (idx usize) (h usize) (anchor usize) (y i64) (vh i64)
                                     (out_delta (ptr i64 mut)) (out_y (ptr i64 mut))) -> isize
  (let ((ok i64 (call-leaf varlist-ok vl vh y)))
  (if (= ok 0) (return -1))
  (let ((n i64 (- ok 1)) (i i64 (bit-and idx 0xffffffff)) (a i64 (bit-and anchor 0xffffffff)))
    (if (or (> a n) (>= i n) (and (not (ptr-null? out_delta)) (= (ptr-addr out_delta) (ptr-addr out_y)))) (return -1))
    (let-mv ((d i64) (total i64)) (call-leaf set-row vl n i h 1)
      (let ((next i64 (call-leaf anchor-scroll y (if (< i a) d 0) total vh)))
        (if (not (ptr-null? out_delta)) (ptr-put-i64! out_delta 0 d))
        (if (not (ptr-null? out_y)) (ptr-put-i64! out_y 0 next)))))
  (return 0)))

;; Require 0 < vh <= AM_VARLIST_COORD_MAX and abs(y) <= AM_VARLIST_COORD_MAX. Zero the window on any error.
(def am_varlist_window_checked ((vl (ptr u64)) (y i64) (vh i64) (over usize) (out (ptr i64 mut))) -> isize
  (if (ptr-null? out) (return -1))
  (let ((rc i64 -1) (ok i64 (if (> vh 0) (call-leaf varlist-ok vl vh (if (< y 0) (neg y) y)) 0)))
    (if (!= ok 0)
      (let-mv ((heights (ptr u32 mut)) (bit (ptr i64 mut))) (call-leaf list-arrays vl)
        (set! rc (call-leaf fill-window bit (- ok 1) y vh (bit-and over 0xffffffff) out))))
    (if (!= rc 0)
      (let ((i i64 0)) (while (< i 5) (ptr-put-i64! out i 0) (set! i (+ i 1)))))
    (return rc)))
