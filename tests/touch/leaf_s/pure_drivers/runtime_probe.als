;;; Memory work of runtime_probe.aln: random inputs written into AmApp, its trees and wire packets, and the trace digest.
;;; The layouts mirror am_runtime.h under the C field names. test_runtime_leaf_s.aln compares the header this file emits
;;; with the layouts clang reports.

(struct-layout AmViewport (w i32) (h i32) (safe_top i32) (safe_bot i32) (scale i32) (safe_left i32) (safe_right i32)
  (keyboard_bot i32))
(struct-layout AmArena (base c-ptr) (cap usize) (used usize) (arena_id u8))
(struct-layout AmMReq (req_id u32) (font_id u16) (font_weight u16) (font_size_q4 i32) (max_w_q4 i32) (max_lines u16)
  (text_len u16) (text_off u32) (hash u64) (answered u32))
(struct-layout AmEvRec (kind u8) (str_len u16) (target_node_id u32) (handler_id u32) (timestamp_ms u32) (arg0 i64) (arg1 i32)
  (arg2 i32) (arg3 i32) (arg4 i32) (arg1_u u32) (arg3_u u32) (arg4_u u32) (aux_seq u32) (str c-ptr))
(struct-layout AmStagedScroll (list_id u32) (scroll_y i64) (velocity i32) (sample_seq u32) (origin_gen u32))
(struct-layout AmStagedSv (old_node_id u32) (scroll_y i64))
(struct-layout AmStagedEdit (field_id u32) (old_node_id u32) (rev u32) (text u64))
(struct-layout AmTNode (key i64) (node_id u32) (parent u32) (first_child u32) (child_count u32) (extra_off u32)
  (prop_count u16) (bind_count u16) (kind u8) (flags u8) (depth u16) (field_id u32) (list_id u32) (x i32) (y i32) (w i32)
  (h i32) (text_rev u32) (last_host_rev u32) (total_items u32) (item_h i32) (base_ov u16) (max_ov u16) (first_idx u32)
  (end_idx u32) (scroll_gen u32) (last_sample_seq u32) (jump_seq u32) (velocity i32) (eff_scroll i64) (max_scroll i64)
  (content_h i64) (req_jump_target i64) (req_jump_seq u32) (match u32))
(struct-layout AmTurn (kind u32) (token u64) (is_full_reset u8) (want_full_reset u8) (state_changed u8) (compacted u8)
  (tree_changed u8) (has_old_tree u8) (staged_view_epoch u32) (staged_frame_seq u32) (staged_code_epoch u32)
  (staged_code_slot u32) (measure_env_gen u32) (vp AmViewport) (staged_state u64) (view_root u64) (frame_mark usize)
  (fuel_mark i64) (work_mark i64) (old_watermark usize) (staged_next_effect_id u32) (pending_async_count u32)
  (pending_async (array u64 256)) (consumed_count u32) (text_rev_count u32) (scroll_ack_count u32) (staged_scroll_count u32)
  (staged_sv_count u32) (staged_edit_count u32) (effect_count u32) (measure_round u32) (measure_misses u32)
  (next_req_id u32) (mismatch_epoch u32) (mismatch_seq u32) (record_mismatch u8) (is_reload u8) (mcache_evicted u8)
  (fast_scroll_state u8) (ef (array u64 3)))
(struct-layout AmCodeSlot (loaded u8) (is_aot u8) (aot_has_render_row u8) (aot c-ptr) (cap_mask u32) (schema_hash (array u64 19)))
(struct-layout AmExecCtx (app c-ptr) (arena c-ptr) (spaces (array c-ptr 8)) (nspaces u32) (depth u32) (fuel i64) (work i64)
  (cap_mask u32) (trap i32) (code_slot c-ptr))
;; Runs of fields that no case names are one array each.
(struct-layout AmApp (magic u32) (host_policy_mask u32) (owner_tid usize) (busy u32) (owns_slab u8)
  (slab (array u64 3)) (cfg (array u32 17)) (mcache_mask u32) (slab_bytes usize) (frame AmArena) (nursery (array AmArena 2))
  (old_gen (array AmArena 2)) (scratch AmArena) (patch_buf c-ptr) (effect_buf c-ptr) (tree_buf (array c-ptr 2)) (mmq_buf c-ptr)
  (fwd_frame (array u64 10)) (mcache_env_gen u32) (mreqs (array AmMReq 512)) (mreq_count u32) (mmq_len u32)
  (vm_regs (array u64 515)) (ev_recs (array AmEvRec 1024)) (consumed (array u64 1024)) (text_revs (array u64 1024))
  (scroll_acks (array u32 3072)) (staged_scroll (array AmStagedScroll 1024)) (staged_sv (array AmStagedSv 1024))
  (staged_edit (array AmStagedEdit 1024)) (code (array AmCodeSlot 2)) (code_active u32) (state_active u32) (old_active u32)
  (tree_active u32) (has_tree u8) (force_full_reset u8) (unacked_effects u8) (profile u8) (committed_view_epoch u32)
  (next_view_epoch u32) (committed_code_epoch u32) (committed_frame_seq u32) (committed_measure_env_gen u32)
  (committed_vp AmViewport) (committed_state u64) (next_effect_id u32) (pending_async_count u32)
  (pending_async (array u64 256)) (last_mismatch_epoch u32) (last_mismatch_seq u32) (has_mismatch u8) (effect_len u32)
  (staged_effect_len u32) (next_token u64) (turn_state u32) (turn AmTurn) (ctx AmExecCtx) (stats (array u64 4)))

(const-table BigCounts (array u32 13)
  ;; Counts whose tables no arena holds, then counts whose doubled value wraps at 32 bits.
  (0 4 5 9 1048576 0x20000000 0x20000001 0x40000000 0x40000001 0x80000000 0x80000001 0xc0000000 0xffffffff))
(const-table UiKinds (array u8 5) (4 6 12 18 2))
(const-table UiViews (array u8 4) (6 9 8 12))
(const-table Revisions (array u32 9) (0 1 2 3 4 100 0xfffffefe 0xffffff00 0xfffffffe))
(const-table HostKinds (array u8 8) (8 1 13 19 14 7 9 2))
(const-table TurnKinds (array u8 15) (1 2 2 4 6 6 6 7 8 8 9 11 12 14 19))
(const-table Viewport (array u32 8) (16 25 1 3 16 2 4 9))

(static-u32 seed 1208701727)
(static-i64 digest 0)
;; Clock, scroll sample and text revision of the whole-turn events, and the random word of the last batch.
(static-u32 clock 0)
(static-u32 sample 0)
(static-u32 revision 0)
(static-u32 batch-word 0)

;; Next xorshift32 value.
(def am_probe_random () -> i64
  (let ((x i64 (static-get seed)))
    (set! x (bit-and (bit-xor x (shl x 13)) 4294967295))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 4294967295))
    (static-set! seed x)
    (return x)))

;; Fold one value, or each byte of s, into the digest. am_probe_take returns it and starts over.
(def am_probe_mark ((v i64)) -> i64
  (static-set! digest (* (bit-xor (static-get digest) v) 0x100000001b3))
  (return 0))
(def am_probe_bytes ((s (slice u8))) -> i64
  (let ((h i64 (static-get digest)) (i i64 0))
    (while (< i (len s))
      (set! h (* (bit-xor h (at s i)) 0x100000001b3))
      (set! i (+ i 1)))
    (static-set! digest h)
    (return 0)))
(def am_probe_take ((out (slice u8 mut))) -> i64
  (put-u64! out 0 (static-get digest))
  (static-set! digest 0)
  (return 0))

;; Offsets in AmApp that the driver needs: 0 turn, 1 scratch arena, 2 tree buffers, 3 effect buffer, 4 staged edits,
;; 5 the AOT table of the first code slot, 6 the execution context and 7 the next view epoch.
(def am_probe_offset ((k i64)) -> i64
  (return
    (cond
      ((= k 0) (offsetof AmApp turn))
      ((= k 1) (offsetof AmApp scratch))
      ((= k 2) (offsetof AmApp tree_buf))
      ((= k 3) (offsetof AmApp effect_buf))
      ((= k 4) (offsetof AmApp staged_edit))
      ((= k 5) (+ (offsetof AmApp code) (offsetof AmCodeSlot aot)))
      ((= k 6) (offsetof AmApp ctx))
      (t (offsetof AmApp next_view_epoch)))))

;; Fields the driver reads: 0 turn state, 1 active tree, 2 staged edits, 3 the in-place scroll state, 4 the measure round
;; and 5 its environment.
(def am_probe_field ((app (slice u8)) (k i64)) -> i64
  (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
  (return
    (cond
      ((= k 0) (load-u32 app (offsetof AmApp turn_state)))
      ((= k 1) (load-u32 app (offsetof AmApp tree_active)))
      ((= k 2) (load-u32 turn (offsetof AmTurn staged_edit_count)))
      ((= k 3) (load-u8 turn (offsetof AmTurn fast_scroll_state)))
      ((= k 4) (load-u32 turn (offsetof AmTurn measure_round)))
      (t (load-u32 turn (offsetof AmTurn measure_env_gen))))))

(def am_probe_set_state ((app (slice u8 mut)) (state i64)) -> i64
  (put-u32! app (offsetof AmApp turn_state) state)
  (return 0))

;; Trace the committed fields, or the turn without its effect writer.
(def am_probe_trace_app ((app (slice u8))) -> i64
  (slice-sub committed app (offsetof AmApp code_active) 2172)
  (return (call-leaf am_probe_bytes committed)))
(def am_probe_trace_turn ((app (slice u8))) -> i64
  (slice-sub turn app (offsetof AmApp turn) (offsetof AmTurn ef))
  (return (call-leaf am_probe_bytes turn)))
(def am_probe_trace_token ((app (slice u8))) -> i64
  (return (call-leaf am_probe_mark (load-u64 app (offsetof AmApp next_token)))))

;; Offset of the used size of old generation arena `active`.
(def- old-used ((active i64)) -> i64
  (return (+ (+ (offsetof AmApp old_gen) (offsetof AmArena used)) (* active (sizeof AmArena)))))

;; Bit k of r.
(def- flag ((r i64) (k i64)) -> i64 (return (bit-and (shr r k) 1)))

;;; Turn lifecycle.

;; Random committed state for case i. Return the random word that picks its shape.
(def am_probe_phase ((app (slice u8 mut)) (i i64)) -> i64
  (let ((r i64 (call-leaf am_probe_random)) (k i64 0) (n i64 (urem i 257)))
    (put-u32! app (offsetof AmApp code_active) 0)
    (put-u8! app (+ (offsetof AmApp code) (offsetof AmCodeSlot loaded)) 1)
    (put-u8! app (+ (+ (offsetof AmApp code) (sizeof AmCodeSlot)) (offsetof AmCodeSlot loaded)) 1)
    (put-u32! app (offsetof AmApp state_active) (bit-and r 1))
    (put-u32! app (offsetof AmApp old_active) (call-leaf flag r 1))
    (put-u32! app (offsetof AmApp tree_active) (call-leaf flag r 2))
    (put-u8! app (offsetof AmApp has_tree) (call-leaf flag r 3))
    (put-u8! app (offsetof AmApp force_full_reset) (call-leaf flag r 4))
    (put-u8! app (offsetof AmApp unacked_effects) (call-leaf flag r 5))
    (put-u32! app (offsetof AmApp committed_code_epoch) (call-leaf am_probe_random))
    (put-u32! app (offsetof AmApp committed_view_epoch) (call-leaf am_probe_random))
    (put-u32! app (offsetof AmApp committed_frame_seq) (call-leaf am_probe_random))
    (put-u32! app (offsetof AmApp committed_measure_env_gen) (call-leaf am_probe_random))
    (while (< k 8)
      (put-u32! app (+ (offsetof AmApp committed_vp) (shl k 2)) (table-ref Viewport k))
      (set! k (+ k 1)))
    (put-u64! app (offsetof AmApp committed_state) (shl (call-leaf am_probe_random) 3))
    (put-u32! app (offsetof AmApp next_effect_id) (call-leaf am_probe_random))
    (if (= (urem i 13) 0) (put-u64! app (offsetof AmApp next_token) -1))
    (put-u32! app (offsetof AmApp pending_async_count) n)
    ;; Timers 1 to n, with padding that must survive.
    (set! k 0)
    (while (< k n)
      (put-u64! app (+ (offsetof AmApp pending_async) (shl k 3)) (bit-or 0x03020108 (shl (+ k 1) 32)))
      (set! k (+ k 1)))
    (put-u64! app (call-leaf old-used (call-leaf flag r 1)) (shl (bit-and r 255) 3))
    (return r)))

;; Add one to a 32-bit field.
(def- bump ((s (slice u8 mut)) (at-byte i64)) -> i64
  (put-u32! s at-byte (bit-and (+ (load-u32 s at-byte) 1) 4294967295))
  (return 0))

;; Stage outcomes in the open turn.
(def am_probe_stage ((app (slice u8 mut)) (r i64)) -> i64
  (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
  (put-u8! turn (offsetof AmTurn tree_changed) (call-leaf flag r 7))
  (put-u8! turn (offsetof AmTurn state_changed) (call-leaf flag r 8))
  (put-u8! turn (offsetof AmTurn compacted) (call-leaf flag r 9))
  (put-u8! turn (offsetof AmTurn is_full_reset) (call-leaf flag r 10))
  (put-u32! turn (offsetof AmTurn staged_code_slot) (call-leaf flag r 11))
  (put-u32! turn (offsetof AmTurn effect_count) (call-leaf flag r 12))
  (put-u8! turn (offsetof AmTurn record_mismatch) (call-leaf flag r 13))
  (put-u32! turn (offsetof AmTurn mismatch_epoch) (call-leaf am_probe_random))
  (put-u32! turn (offsetof AmTurn mismatch_seq) (call-leaf am_probe_random))
  (call-leaf bump turn (offsetof AmTurn staged_code_epoch))
  (call-leaf bump turn (offsetof AmTurn staged_view_epoch))
  (call-leaf bump turn (offsetof AmTurn staged_frame_seq))
  (call-leaf bump turn (offsetof AmTurn measure_env_gen))
  (call-leaf bump turn (offsetof AmTurn staged_next_effect_id))
  (put-u64! turn (offsetof AmTurn staged_state) (shl (call-leaf am_probe_random) 3))
  (call-leaf bump turn (+ (offsetof AmTurn vp) (offsetof AmViewport keyboard_bot)))
  (put-u32! app (offsetof AmApp staged_effect_len) 97)
  (put-u32! app (offsetof AmApp turn_state) (- 2 (- 1 (call-leaf flag r 6))))
  (return 0))

;; Trace what a commit or an abort left behind: loaded code slots, committed fields, the turn, the old generation and
;; the execution context. `base` is the address of app.
(def am_probe_settled ((app (slice u8)) (base i64)) -> i64
  (let ((slot i64 (load-u32 app (offsetof AmApp code_active)))
        (loaded i64 (bit-or (load-u8 app (offsetof AmApp code)) (shl (load-u8 app (+ (offsetof AmApp code) (sizeof AmCodeSlot))) 1))))
    (call-leaf am_probe_mark loaded)
    (call-leaf am_probe_trace_app app)
    (call-leaf am_probe_trace_turn app)
    (call-leaf am_probe_mark (load-u64 app (call-leaf old-used (load-u32 app (offsetof AmApp old_active)))))
    (call-leaf am_probe_mark
      (if (= (load-u64 app (+ (offsetof AmApp ctx) (offsetof AmExecCtx code_slot)))
             (+ base (+ (offsetof AmApp code) (* slot (sizeof AmCodeSlot))))) 1 0))
    (return (call-leaf am_probe_mark (load-u32 app (+ (offsetof AmApp ctx) (offsetof AmExecCtx depth)))))))

;;; Tables. A tree is a 64-byte header with the node count at 4, then its nodes.

(def- node-at ((k i64)) -> i64 (return (+ 64 (* k (sizeof AmTNode)))))

;; Up to 64 nodes, a third of them text fields and the rest lists with colliding IDs.
(def am_probe_tree ((app (slice u8 mut)) (tree (slice u8 mut))) -> i64
  (let ((n i64 (urem (call-leaf am_probe_random) 65)) (k i64 0) (p i64 64))
    (put-u64! app (+ (offsetof AmApp scratch) (offsetof AmArena used)) 0)
    (put-u32! app (offsetof AmApp tree_active) 0)
    (put-u32! tree 4 n)
    (while (< k n)
      (put-u8! tree (+ p (offsetof AmTNode kind)) (if (= (urem k 3) 0) 6 9))
      (put-u32! tree (+ p (offsetof AmTNode list_id)) (shl (urem (call-leaf am_probe_random) 18) 8))
      (put-u32! tree (+ p (offsetof AmTNode node_id)) (+ (shl k 11) 1))
      (set! p (+ p (sizeof AmTNode)))
      (set! k (+ k 1)))
    (return 0)))

;; i % 9 bindings of the first node behind node 64, and up to 24 staged samples with repeated keys.
(def am_probe_staged ((app (slice u8 mut)) (tree (slice u8 mut)) (i i64)) -> i64
  (let ((binds i64 (call-leaf node-at 65)) (n i64 (urem i 9)) (k i64 0) (key i64 0))
    (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
    (put-u32! tree (+ 64 (offsetof AmTNode extra_off)) binds)
    (put-u16! tree (+ 64 (offsetof AmTNode prop_count)) 0)
    (put-u16! tree (+ 64 (offsetof AmTNode bind_count)) n)
    (while (< k n)
      (put-u64! tree (+ binds (shl k 3)) (bit-or (bit-and k 3) (shl (+ k 100) 32)))
      (set! k (+ k 1)))
    (set! n (urem (call-leaf am_probe_random) 25))
    (put-u32! turn (offsetof AmTurn staged_scroll_count) n)
    (put-u32! turn (offsetof AmTurn staged_sv_count) n)
    (put-u32! turn (offsetof AmTurn staged_edit_count) n)
    (set! k 0)
    (while (< k n)
      (set! key (shl (urem (call-leaf am_probe_random) 17) 7))
      (put-u32! app (+ (offsetof AmApp staged_scroll) (* k (sizeof AmStagedScroll))) key)
      (put-u32! app (+ (offsetof AmApp staged_sv) (* k (sizeof AmStagedSv))) key)
      (put-u32! app (+ (+ (offsetof AmApp staged_edit) (offsetof AmStagedEdit old_node_id)) (* k (sizeof AmStagedEdit))) key)
      (set! k (+ k 1)))
    (return 0)))

(def am_probe_big_count ((k i64)) -> i64 (return (table-ref BigCounts k)))

;;; Measurement replies.

;; Requests in app for turn 17. Return the count.
(def am_probe_requests ((app (slice u8 mut)) (i i64)) -> i64
  (let ((n i64 (if (= (urem i 63) 0) 512 (urem i 17))) (first i64 4294967291) (round i64 0) (gen i64 0) (k i64 0)
        (at-req i64 (offsetof AmApp mreqs)))
    (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
    (if (!= (urem i 3) 0) (set! first (call-leaf am_probe_random)))
    (set! round (call-leaf am_probe_random))
    (set! gen (call-leaf am_probe_random))
    (put-u32! app (offsetof AmApp mreq_count) n)
    (put-u32! turn (offsetof AmTurn measure_round) round)
    (put-u32! turn (offsetof AmTurn measure_env_gen) gen)
    (put-u64! turn (offsetof AmTurn token) 17)
    (put-u32! app (offsetof AmApp turn_state) 1)
    (while (< k n)
      (put-u32! app at-req (bit-and (+ first k) 4294967295))
      (put-u32! app (+ at-req (offsetof AmMReq answered)) 23)
      (set! at-req (+ at-req (sizeof AmMReq)))
      (set! k (+ k 1)))
    (return n)))

;; Their replies in reverse order behind the AMMR header in b, one of them wrong for eight cases in nine.
(def am_probe_replies ((app (slice u8 mut)) (b (slice u8 mut)) (i i64)) -> i64
  (let ((n i64 (load-u32 app (offsetof AmApp mreq_count))) (first i64 (load-u32 app (offsetof AmApp mreqs))) (k i64 0)
        (p i64 24) (w i64 0) (kind i64 (urem i 9)))
    (while (< k n)
      (put-u32! b p (bit-and (- (+ first n) (+ k 1)) 4294967295))
      (set! w (bit-and (call-leaf am_probe_random) 0x1fffffff))
      (put-u32! b (+ p 4) w)
      (set! w (bit-and (call-leaf am_probe_random) 0x1fffffff))
      (put-u32! b (+ p 8) w)
      (set! p (+ p 12))
      (set! k (+ k 1)))
    (if (= n 0) (return 0))
    (set! p (- p 12))
    (cond
      ((= kind 1) (put-u32! b (+ p 4) 4294967295))
      ((= kind 2) (put-u32! b (+ p 8) 0x20000000))
      ((= kind 3) (put-u32! b p (bit-and (- first 1) 4294967295)))
      ((= kind 4) (if (> n 1) (put-u32! b p (bit-and (+ first 1) 4294967295))))
      ((= kind 5)
       (put-u32! app (offsetof AmApp mreqs) (bit-and (+ (load-u32 app (offsetof AmApp mreqs)) 2) 4294967295)))
      ((= kind 6) (put-u32! b 16 (bit-xor (load-u32 b 16) 1)))
      ((= kind 7) (put! b 6 (bit-xor (at b 6) 1)))
      ((= kind 8) (put! b 8 (bit-xor (at b 8) 1))))
    (return 0)))

;; Trace the answer mark of the first n requests.
(def am_probe_answered ((app (slice u8)) (n i64)) -> i64
  (let ((k i64 0) (p i64 (+ (offsetof AmApp mreqs) (offsetof AmMReq answered))))
    (while (< k n)
      (call-leaf am_probe_mark (load-u32 app p))
      (set! p (+ p (sizeof AmMReq)))
      (set! k (+ k 1)))
    (return 0)))

;;; In-place scrolls.

;; Committed fields of case i. Return its random word.
(def am_probe_scroll ((app (slice u8 mut)) (i i64)) -> i64
  (put-u32! app (offsetof AmApp tree_active) 0)
  (put-u8! app (offsetof AmApp has_tree) 1)
  (put-u8! app (offsetof AmApp force_full_reset) 0)
  (put-u32! app (offsetof AmApp committed_view_epoch) 51)
  (put-u32! app (offsetof AmApp committed_frame_seq) (if (= (urem i 19) 0) 0xfffffeff i))
  (put-u32! app (offsetof AmApp mcache_env_gen) 7)
  (put-u32! app (offsetof AmApp committed_measure_env_gen) (if (= (urem i 17) 0) 6 7))
  (return (call-leaf am_probe_random)))

;; Node 0 of the scroll tree: a list, or a scroll view when sv is set.
(def- scroll-node ((tree (slice u8 mut)) (i i64) (sv i64) (eff i64)) -> i64
  (slice-memset! tree 64 0 (* 2 (sizeof AmTNode)))
  (slice-sub n tree 64 (sizeof AmTNode))
  (put-u8! n (offsetof AmTNode kind) (- 9 sv))
  (put-u32! n (offsetof AmTNode node_id) 55)
  (put-u32! n (offsetof AmTNode list_id) (if (= (urem i 53) 0) 16 11))
  (put-u64! n (offsetof AmTNode eff_scroll) eff)
  (put-u64! n (offsetof AmTNode max_scroll) 383)
  (put-u32! n (offsetof AmTNode velocity) (if (= (urem i 5) 0) 0x80000000 0xfffffe00))
  (put-u32! n (offsetof AmTNode last_sample_seq) 29)
  (put-u32! n (offsetof AmTNode scroll_gen) (if (= (urem i 3) 0) 0xfffffeff 4))
  (put-u32! n (offsetof AmTNode first_idx) 2)
  (put-u32! n (offsetof AmTNode end_idx) 6)
  (put-u32! n (offsetof AmTNode item_h) (if (= (urem i 47) 0) 0 128))
  (put-u32! n (offsetof AmTNode h) 256)
  (put-u32! n (offsetof AmTNode total_items) 24)
  (put-u64! n (offsetof AmTNode content_h) 3072)
  (put-u32! n (offsetof AmTNode req_jump_seq) (if (= (urem i 41) 0) 1 0))
  (put-u8! n (offsetof AmTNode flags) (if (= (urem i 43) 0) 4 0))
  (return 0))

;; Stage one sample in the open turn and build the tree: node 0, and in some cases a second list. Now and then the
;; sample names that list, so taking either one of two lists shows.
(def am_probe_scroll_tree ((app (slice u8 mut)) (tree (slice u8 mut)) (i i64) (r i64)) -> i64
  (let ((sv i64 (bit-and r 1)) (eff i64 (+ 256 (urem (shr r 1) 64))) (raw i64 0) (p i64 (offsetof AmApp staged_scroll)))
    (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
    (put-u8! turn (offsetof AmTurn want_full_reset) (if (= (urem i 29) 0) 1 0))
    (put-u32! turn (offsetof AmTurn consumed_count) (if (= (urem i 23) 0) 1 0))
    (put-u32! turn (offsetof AmTurn staged_edit_count) (if (= (urem i 31) 0) 1 0))
    (put-u32! turn (offsetof AmTurn effect_count) (if (= (urem i 37) 0) 1 0))
    (put-u32! turn (offsetof AmTurn staged_scroll_count) (- 1 sv))
    (put-u32! turn (offsetof AmTurn staged_sv_count) sv)
    (set! raw (if (= (urem i 11) 0) 4000 eff))
    (put-u32! app p (if (= (urem i 26) 0) 12 11))
    (put-u64! app (+ p (offsetof AmStagedScroll scroll_y)) raw)
    (put-u32! app (+ p (offsetof AmStagedScroll velocity)) (+ 0xfffffe00 (urem r 8)))
    (put-u32! app (+ p (offsetof AmStagedScroll sample_seq)) (if (= (urem i 7) 0) 4294967295 (urem r 413)))
    (put-u32! app (+ p (offsetof AmStagedScroll origin_gen)) 3)
    (put-u32! app (offsetof AmApp staged_sv) 55)
    (put-u64! app (+ (offsetof AmApp staged_sv) (offsetof AmStagedSv scroll_y)) raw)
    (put-u32! tree 4 (if (= (urem i 13) 0) 2 1))
    (call-leaf scroll-node tree i sv eff)
    (slice-memmove! tree (+ 64 (sizeof AmTNode)) tree 64 (sizeof AmTNode))
    (slice-sub other tree (+ 64 (sizeof AmTNode)) (sizeof AmTNode))
    (put-u8! other (offsetof AmTNode kind) 9)
    (put-u32! other (offsetof AmTNode list_id) 12)
    (put-u32! other (offsetof AmTNode node_id) 56)
    (if (= sv 1) (put-u32! other (offsetof AmTNode velocity) 1))
    (return 0)))

;; Trace the committed scroll fields of node 0.
(def am_probe_scrolled ((tree (slice u8))) -> i64
  (slice-sub n tree 64 (sizeof AmTNode))
  (call-leaf am_probe_mark (load-u64 n (offsetof AmTNode eff_scroll)))
  (call-leaf am_probe_mark (field-get AmTNode velocity n 0))
  (call-leaf am_probe_mark (load-u32 n (offsetof AmTNode scroll_gen)))
  (return (call-leaf am_probe_mark (load-u32 n (offsetof AmTNode last_sample_seq)))))

;;; UI event staging.

;; A target node n and an event e with the five-byte text at `text`. Return the random word.
(def am_probe_target ((n (slice u8 mut)) (e (slice u8 mut)) (text i64) (i i64)) -> i64
  (let ((word i64 (call-leaf am_probe_random)))
    (slice-memset! n 0 0 (sizeof AmTNode))
    (put-u32! n (offsetof AmTNode node_id) 56)
    (put-u8! n (offsetof AmTNode kind) (table-ref UiViews (bit-and word 3)))
    (put-u32! n (offsetof AmTNode field_id) 23)
    (put-u32! n (offsetof AmTNode list_id) 33)
    (put-u32! n (offsetof AmTNode scroll_gen) 99)
    (put-u32! n (offsetof AmTNode last_host_rev) (bit-and (shr word 8) 3))
    (put-u32! n (offsetof AmTNode last_sample_seq) 1)
    (slice-memset! e 0 0 (sizeof AmEvRec))
    (put-u8! e (offsetof AmEvRec kind) (table-ref UiKinds (urem (shr word 3) 5)))
    (put-u64! e (offsetof AmEvRec arg0) 11)
    (put-u32! e (offsetof AmEvRec arg2) 4294967277)
    (put-u32! e (offsetof AmEvRec arg4_u) (if (= (urem i 11) 0) 100 99))
    (put-u64! e (offsetof AmEvRec str) text)
    (put-u16! e (offsetof AmEvRec str_len) 5)
    (return word)))

;; Give event e the revision, sample and offset of step j. Return whether it has a handler.
(def am_probe_event_step ((e (slice u8 mut)) (word i64) (j i64)) -> i64
  (let ((aux i64 (urem (shr word j) 21)))
    (put-u32! e (offsetof AmEvRec arg1_u) (table-ref Revisions (urem (bit-and (+ word j) 4294967295) 9)))
    (put-u32! e (offsetof AmEvRec aux_seq) aux)
    (put-u64! e (offsetof AmEvRec arg0) (+ (load-u64 e (offsetof AmEvRec arg0)) aux))
    (return (call-leaf flag word (+ j 16)))))

;; Trace how many edits, scrolls and receipts a turn holds, then edit k, then every scroll and receipt.
(def am_probe_trace_counts ((app (slice u8))) -> i64
  (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
  (call-leaf am_probe_mark (load-u32 turn (offsetof AmTurn staged_edit_count)))
  (call-leaf am_probe_mark (load-u32 turn (offsetof AmTurn staged_scroll_count)))
  (call-leaf am_probe_mark (load-u32 turn (offsetof AmTurn staged_sv_count)))
  (call-leaf am_probe_mark (load-u32 turn (offsetof AmTurn scroll_ack_count)))
  (return (call-leaf am_probe_mark (load-u32 turn (offsetof AmTurn text_rev_count)))))
(def am_probe_trace_edit ((app (slice u8)) (k i64)) -> i64
  (slice-sub e app (+ (offsetof AmApp staged_edit) (* k (sizeof AmStagedEdit))) (sizeof AmStagedEdit))
  (call-leaf am_probe_mark (load-u32 e (offsetof AmStagedEdit old_node_id)))
  (call-leaf am_probe_mark (load-u32 e (offsetof AmStagedEdit field_id)))
  (call-leaf am_probe_mark (load-u32 e (offsetof AmStagedEdit rev)))
  (return (load-u64 e (offsetof AmStagedEdit text))))
(def am_probe_trace_scrolls ((app (slice u8))) -> i64
  (let ((k i64 0) (n i64 0) (p i64 (offsetof AmApp staged_scroll)))
    (slice-sub turn app (offsetof AmApp turn) (sizeof AmTurn))
    (set! n (load-u32 turn (offsetof AmTurn staged_scroll_count)))
    (while (< k n)
      (slice-sub s app (+ p (* k (sizeof AmStagedScroll))) (sizeof AmStagedScroll))
      (call-leaf am_probe_mark (load-u32 s (offsetof AmStagedScroll list_id)))
      (call-leaf am_probe_mark (load-u64 s (offsetof AmStagedScroll scroll_y)))
      (call-leaf am_probe_mark (field-get AmStagedScroll velocity s 0))
      (call-leaf am_probe_mark (load-u32 s (offsetof AmStagedScroll sample_seq)))
      (call-leaf am_probe_mark (load-u32 s (offsetof AmStagedScroll origin_gen)))
      (set! k (+ k 1)))
    (set! n (load-u32 turn (offsetof AmTurn staged_sv_count)))
    (set! p (offsetof AmApp staged_sv))
    (set! k 0)
    (while (< k n)
      (slice-sub v app (+ p (* k (sizeof AmStagedSv))) (sizeof AmStagedSv))
      (call-leaf am_probe_mark (load-u32 v 0))
      (call-leaf am_probe_mark (load-u64 v (offsetof AmStagedSv scroll_y)))
      (set! k (+ k 1)))
    (slice-sub acks app (offsetof AmApp scroll_acks) (* 12 (load-u32 turn (offsetof AmTurn scroll_ack_count))))
    (call-leaf am_probe_bytes acks)
    (slice-sub revs app (offsetof AmApp text_revs) (* 8 (load-u32 turn (offsetof AmTurn text_rev_count))))
    (return (call-leaf am_probe_bytes revs))))

(def am_probe_ui_profile ((app (slice u8 mut))) -> i64
  (slice-sub slot app (offsetof AmApp code) (sizeof AmCodeSlot))
  (put-u32! app (offsetof AmApp code_active) 0)
  (put-u8! slot (offsetof AmCodeSlot loaded) 1)
  (put-u8! slot (offsetof AmCodeSlot is_aot) 1)
  (put-u8! app (offsetof AmApp profile) 2)
  (return 0))

;;; Host batches.

;; Write one event record and return its length: a deep link carries the route "/".
(def- event ((b (slice u8 mut)) (at-byte i64) (kind i64) (when i64) (aux i64) (epoch i64)) -> i64
  (slice-sub p b at-byte 45)
  (slice-memset! p 0 0 45)
  (put-u8! p 0 kind)
  (put-u32! p 12 when)
  (put-u32! p 32 epoch)
  (put-u32! p 40 aux)
  (if (= kind 1)
    (progn
      (put-u32! p 16 16)
      (put-u32! p 24 6400)
      (put-u32! p 28 3200)))
  (if (= kind 8) (put-u32! p 24 5))
  (if (!= kind 14) (return 44))
  (put-u8! p 2 1)
  (put-u8! p 44 47)
  (return 45))

;; An AMEV header.
(def- batch-header ((b (slice u8 mut)) (flags i64) (epoch i64) (seq i64) (count i64)) -> i64
  (slice-memset! b 0 0 (len b))
  (put-u32! b 0 1447382337)
  (put-u16! b 4 1)
  (put-u16! b 6 flags)
  (put-u32! b 8 epoch)
  (put-u32! b 12 seq)
  (put-u32! b 16 count)
  (return 0))

;; Committed state and a batch of up to two events for case i. Return the length of the batch.
(def am_probe_batch ((app (slice u8 mut)) (tree (slice u8 mut)) (b (slice u8 mut)) (i i64)) -> i64
  (let* ((r i64 (call-leaf am_probe_random)) (count i64 (urem (shr r 8) 3)) (epoch i64 (- 18 (call-leaf flag r 2)))
         (seq i64 (- 13 (call-leaf flag r 3))) (n i64 20) (k i64 0) (kind i64 0) (aux i64 0) (late i64 0))
    (call-leaf am_probe_ui_profile app)
    (put-u8! app (offsetof AmApp profile) (urem (shr r 14) 3))
    (put-u32! app (offsetof AmApp tree_active) 0)
    (put-u8! app (offsetof AmApp has_tree) (call-leaf flag r 4))
    (put-u32! app (offsetof AmApp next_view_epoch) 0xffffff00)
    (put-u32! app (offsetof AmApp committed_view_epoch) 17)
    (put-u32! app (offsetof AmApp committed_frame_seq) 12)
    (put-u32! app (offsetof AmApp committed_code_epoch) 23)
    (put-u8! app (offsetof AmApp has_mismatch) (call-leaf flag r 5))
    (put-u32! app (offsetof AmApp last_mismatch_epoch) epoch)
    (put-u32! app (offsetof AmApp last_mismatch_seq) seq)
    (put-u32! app (offsetof AmApp pending_async_count) 1)
    (put-u64! app (offsetof AmApp pending_async) 0x500000008)
    (put-u32! tree 4 0)
    (call-leaf batch-header b (bit-and r 3) epoch seq count)
    (while (< k count)
      (set! kind (if (= k 0) 1 13))
      (if (or (!= count 2) (= (urem i 3) 0)) (set! kind (table-ref HostKinds (bit-and (call-leaf am_probe_random) 7))))
      (set! aux (if (or (= kind 1) (= kind 13)) (+ 7 (if (and (= k 1) (= (urem i 5) 0)) 1 0)) 0))
      (set! late (if (and (= k 1) (= (urem i 7) 0)) 1 0))
      (set! n (+ n (call-leaf event b n kind (+ 111 late) aux (if (= (call-leaf flag r 6) 1) 23 17))))
      (set! k (+ k 1)))
    (return n)))

;;; Whole turns of a small app.

;; Handler that node p of the tree binds to this kind, or 0.
(def- binding ((tree (slice u8)) (p i64) (kind i64)) -> i64
  (let* ((n i64 (load-u16 tree (+ p (offsetof AmTNode bind_count)))) (k i64 0)
         (at-bind i64 (+ (load-u32 tree (+ p (offsetof AmTNode extra_off)))
                         (shl (load-u16 tree (+ p (offsetof AmTNode prop_count))) 4))))
    (while (< k n)
      (if (= (load-u8 tree at-bind) kind) (return (load-u32 tree (+ at-bind 4))))
      (set! at-bind (+ at-bind 8))
      (set! k (+ k 1)))
    (return 0)))

;; Count static word k up: 0 clock, 1 sample. Return the new value.
(def- tick ((k i64)) -> i64
  (if (= k 0)
    (progn (static-set! clock (+ (static-get clock) 1)) (return (static-get clock))))
  (static-set! sample (+ (static-get sample) 1))
  (return (static-get sample)))

;; Aim record e at the last node of the tree that takes events of this kind, mostly with its own handler.
(def- aim ((tree (slice u8)) (e (slice u8 mut)) (kind i64) (r i64)) -> i64
  (let ((want i64 (cond ((= kind 2) 5) ((= kind 4) 6) (t (- 9 (call-leaf flag r 8))))) (n i64 (load-u32 tree 4)) (k i64 0)
        (p i64 64) (y i64 0))
    (while (< k n)
      (if (= (load-u8 tree (+ p (offsetof AmTNode kind))) want)
        (progn
          (put-u32! e 4 (load-u32 tree (+ p (offsetof AmTNode node_id))))
          (put-u32! e 8 (if (= (urem r 11) 0) 99 (call-leaf binding tree p kind)))
          (if (= kind 6)
            (progn
              (set! y (+ (load-u64 tree (+ p (offsetof AmTNode eff_scroll))) (urem (shr r 12) 48)))
              (set! y (- y (if (= (call-leaf flag r 9) 1) 8 40)))
              (put-u64! e 16 (+ y (if (= (urem r 13) 0) 900 0)))
              (put-u32! e 28 (if (= (call-leaf flag r 10) 1) 0 (bit-and (shr r 11) 1023)))
              (put-u32! e 36 (if (= (urem r 17) 0) 77 (load-u32 tree (+ p (offsetof AmTNode scroll_gen)))))
              (put-u32! e 40 (if (= (urem r 19) 0) 0 (call-leaf tick 1)))))))
      (set! p (+ p (sizeof AmTNode)))
      (set! k (+ k 1)))
    (return 0)))

;; Event kind of the random word r.
(def- turn-kind ((r i64)) -> i64 (return (table-ref TurnKinds (urem r 15))))

;; One random event, or a resize, mostly fit for its target and with current epochs. A timer may name an effect that
;; only this batch can issue. Return its length.
(def- turn-event ((app (slice u8)) (tree (slice u8)) (b (slice u8 mut)) (at-byte i64) (resize i64)) -> i64
  (let* ((r i64 (call-leaf am_probe_random)) (kind i64 (if (= resize 1) 1 (call-leaf turn-kind r)))
         (n i64 (load-u32 app (offsetof AmApp pending_async_count)))
         (code i64 (if (or (= kind 8) (= kind 9) (= kind 14) (= kind 19)) 1 0)) (id i64 0))
    (slice-sub e b at-byte 48)
    (slice-memset! e 0 0 48)
    (if (= (load-u8 app (offsetof AmApp has_tree)) 1) (call-leaf aim tree e kind r))
    (put-u8! e 0 kind)
    (put-u32! e 12 (call-leaf tick 0))
    (put-u32! e 32
      (bit-and (+ (if (= code 1) (load-u32 app (offsetof AmApp committed_code_epoch))
                    (load-u32 app (offsetof AmApp committed_view_epoch)))
                  (if (= (urem r 23) 0) 1 0)) 4294967295))
    (if (= kind 1)
      (progn
        (put-u64! e 16 48)
        (put-u32! e 24 (+ 6400 (shl (urem r 3) 4)))
        (put-u32! e 28 3200)
        (put-u32! e 40 (+ (load-u32 app (offsetof AmApp committed_measure_env_gen)) 1))
        (put-u64! e 4 0)
        (put-u64! e 32 0)))
    (if (= kind 8)
      (progn
        (set! id (load-u32 app (offsetof AmApp next_effect_id)))
        (if (and (!= n 0) (< (urem r 7) 5))
          (set! id (load-u32 app (+ (offsetof AmApp pending_async) (+ (shl (urem r n) 3) 4)))))
        (put-u32! e 24 id)))
    (if (= kind 4)
      (progn
        (static-set! revision (+ (static-get revision) 2))
        (put-u32! e 24 (static-get revision))))
    (if (and (!= kind 4) (!= kind 14)) (return 44))
    (put-u16! e 2 2)
    (put-u8! e 44 47)
    (put-u8! e 45 (+ 97 (urem r 26)))
    (return 46)))

;; The batch of turn i: up to three events, now and then with a reset, a quarantine or a wrong epoch. Return its length.
(def am_probe_turn ((app (slice u8)) (tree (slice u8)) (b (slice u8 mut)) (i i64)) -> i64
  (let* ((r i64 (call-leaf am_probe_random))
         (count i64 (if (= i 0) 0 (+ 1 (urem (bit-and r 3) 3))))
         (k i64 0)
         (n i64 20)
         (reset i64 (if (= (urem r 29) 0) 1 0))
         (epoch i64 (load-u32 app (offsetof AmApp committed_view_epoch))))
    (static-set! batch-word r)
    (if (or (= (urem r 37) 0) (and (= reset 1) (= (call-leaf flag r 9) 1))) (set! epoch (+ epoch 1)))
    (call-leaf batch-header
      b
      (cond
        ((= reset 1) 1)
        ((= (urem r 31) 0) 2)
        (t 0))
      epoch
      (load-u32 app (offsetof AmApp committed_frame_seq))
      count)
    (while (< k count)
      (set! n (+ n (call-leaf turn-event app tree b n (if (= k 0) reset 0))))
      (set! k (+ k 1)))
    (return n)))

;; Whether the last turn commits: six in seven do.
(def am_probe_commits () -> i64 (return (if (= (urem (static-get batch-word) 7) 0) 0 1)))

;; Answer every request in reverse order behind an AMMR header: 100 units a byte wide and 256 plus its length high. Return
;; the count.
(def am_probe_answer ((app (slice u8)) (b (slice u8 mut))) -> i64
  (let ((n i64 (load-u32 app (offsetof AmApp mreq_count))) (k i64 0) (p i64 0) (width i64 0))
    (while (< k n)
      (set! p (+ (offsetof AmApp mreqs) (* (- n (+ k 1)) (sizeof AmMReq))))
      (set! width (load-u16 app (+ p (offsetof AmMReq text_len))))
      (put-u32! b (+ 24 (* k 12)) (load-u32 app p))
      (put-u32! b (+ 28 (* k 12)) (* width 100))
      (put-u32! b (+ 32 (* k 12)) (+ width 256))
      (set! k (+ k 1)))
    (return n)))

;;; Symbols whose address the driver passes to C.

(extern-object slab-widget "AM_SLAB_WIDGET" u8 :linker)
(extern-object slab-compact "AM_SLAB_COMPACT" u8 :linker)
(extern-object ack-effects "am_app_ack_effects" u8 :linker)
(def am_probe_symbol ((k i64)) -> i64
  (return (cond ((= k 0) (link-addr slab-widget)) ((= k 1) (link-addr slab-compact)) (t (link-addr ack-effects)))))
