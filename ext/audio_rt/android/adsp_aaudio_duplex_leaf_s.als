;;; AAudio duplex decisions, callback-owned state and the capture FIFO. C runs the SDK and kernel
;;; callbacks, enters and leaves the gate, allocates, and moves the far-end and send FIFOs, whose
;;; other end is on another thread. Only the admitted callback touches the capture FIFO. The layouts
;;; below mirror the C structs in adsp_aaudio_duplex.h, native/adsp_fifo.h and native/adsp_gate.h,
;;; and _Static_assert in adsp_aaudio_duplex.c compares every generated size and offset with them.

;; struct adsp_gate (12 B). C enters and leaves the gate. The leaves only mark a gap in word.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; struct adsp_spsc_fifo (384 B). Each index has its own cache line.
(struct-layout spsc_fifo
  (buf c-ptr) (cap_frames u32) (chans u32) (mask u32) (wr_idx u32 :align 128) (rd_idx u32 :align 128))

;; struct adsp_kernel_vtable (144 B), called only from C.
(struct-layout kernel_vtable (fns (array c-ptr 18)))

;; struct adsp_shim_stats (96 B) of relaxed telemetry counters.
(struct-layout shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))

;; struct adsp_aa_duplex_account (112 B) of relaxed frame counters and the open-time probe.
(struct-layout duplex_account
  (handoff_frames u64) (kernel_attempted_frames u64) (kernel_ok_frames u64) (speaker_frames u64)
  (zero_filled_frames u64) (repeated_frames u64) (dropped_frames u64) (discarded_resync_frames u64)
  (resync_events u64) (xrun_delta_sum u64) (far_end_underflows u64) (send_drops u64)
  (xrun_probe_result u32) (capture_read_errors u64))

;; struct adsp_aa_input_ops (32 B).
(struct-layout input_ops (user c-ptr) (read_nonblocking c-ptr) (get_xrun_count c-ptr) (get_frames_read c-ptr))

;; struct adsp_aa_duplex_ctx (400 B). scratch is read_ilv_buf through last_cap_fr, which C
;; declares as ten adjacent pointers.
(struct-layout duplex_ctx
  (gate gate_words) (teardown_req u32) (h_max u32) (cap_chans u32) (far_chans u32) (spk_chans u32)
  (send_chans u32) (input_capacity u32) (fifo_low_water u32) (fifo_high_water u32) (vt kernel_vtable)
  (slab c-ptr) (max_frames u32) (sample_rate u32) (in_stream c-ptr) (in_ops input_ops)
  (cap_fifo c-ptr) (far_fifo c-ptr) (send_fifo c-ptr) (scratch (array c-ptr 10))
  (last_xrun_count u32) (have_xrun_baseline u32) (pending_next_gap u32) (has_last_cap_fr u32)
  (stats c-ptr) (acct c-ptr) (test_hook c-ptr) (test_hook_user c-ptr))

;; struct adsp_aa_duplex_pair_ops (32 B).
(struct-layout pair_ops (user c-ptr) (open_pair c-ptr) (start_pair c-ptr) (stop_and_close_stream c-ptr))

;; struct adsp_aa_duplex_manager (336 B).
(struct-layout duplex_manager
  (ops pair_ops) (in_ops input_ops) (prod_gate u32) (stats shim_stats) (acct duplex_account)
  (active_ctx c-ptr) (active_ctx_owned u32) (active_in_stream c-ptr) (active_out_stream c-ptr)
  (slab c-ptr) (slab_bytes u32) (restart_count u32) (failed_fatal u32))

(extern-leaf adsp_s_sh_aa_dup_xrun_step ((state (ptr u64 mut)) (count i64)) -> i64)
(extern-leaf adsp_s_sh_copy_u32 ((dst (ptr u32 mut)) (dst_off i64) (src (ptr u32)) (src_off i64) (n i64)) -> i64)
(extern-leaf adsp_s_sh_aa_dup_cap_finish ((ilv (ptr u32 mut)) (last (ptr u32 mut)) (val (ptr u32 mut)) (acct (slice u8 mut)) (fr_got i64) (pos_ch i64) (gap i64)) -> i64)
(extern-leaf adsp_s_sh_aa_dup_cap_disconn ((ilv (ptr u32 mut)) (val (ptr u32 mut)) (acct (slice u8 mut)) (fr_ch i64)) -> i64)
(extern-leaf adsp_s_sh_deinterleave ((planar (ptr u32 mut)) (ilv (ptr u32)) (ch_h i64) (frames i64)) -> i64)
(extern-leaf adsp_s_sh_aa_dup_chunk_ptrs ((ctx (slice u8)) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (done i64)) -> i64)
(extern-leaf adsp_s_sh_zero_u32 ((dst (ptr u32 mut)) (off i64) (n i64)) -> i64)
(extern-leaf adsp_s_sh_interleave ((ilv (ptr u32 mut)) (planar (ptr u32)) (ch_h i64) (frames i64)) -> i64)
(extern-leaf adsp_s_sh_dup_far_finish ((ilv (ptr u32 mut)) (planar (ptr u32 mut)) (acct (slice u8 mut)) (fr_got i64) (ch_h i64) (off i64)) -> i64)
(extern-leaf adsp_s_sh_aa_validate_cb ((frames i64) (h_max i64) (audio i64)) -> i64)
(extern-leaf adsp_s_sh_aa_dup_cb_gate ((stats (slice u8 mut)) (audio (ptr u32 mut)) (dec i64) (ve i64) (fr_spk i64)) -> i64)
(extern-leaf adsp_s_sh_duplex_cfg_ok ((dims i64) (vt_io i64) (h_max i64) (rate i64) (in_cap i64)) -> i64)
(extern-leaf adsp_s_sh_fifo_ok ((fifo (slice u8)) (chans i64) (wr_rd i64) (lo i64) (hi i64)) -> i64)
(extern-leaf adsp_s_sh_aa_dup_ctx_init ((ctx (slice u8 mut)) (vt (slice u8)) (in_ops (slice u8)) (ptrs (ptr u64)) (dims i64) (h_incap i64) (lo_hi i64) (mf_sr i64)) -> i64)

;; Pack two unsigned 32-bit counts for the shared shim leaves.
(def- pack-u32 ((lo i64) (hi i64)) -> i64
  (return (bit-or lo (shl hi 32))))

;; Turn an address that C stored in a struct back into a typed pointer.
(def- as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- as-u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Record an optional relaxed counter at a named account or stats offset.
(def- add-count ((counters (slice u8 mut)) (off i64) (delta i64)) -> void
  (if (and (> delta 0) (>= (len counters) (+ off 8)))
    (atomic-xadd-u64! counters off delta :relaxed)))

;; Tell the next admitted callback that audio was lost.
(def- mark-gate-gap ((ctx (slice u8 mut))) -> void
  (atomic-fetch-or-u32! ctx (+ (offsetof duplex_ctx gate) (offsetof gate_words word)) 4 :relaxed))

;; Ask the control thread to tear the pair down. The callback itself never closes a stream.
(def- request-teardown ((ctx (slice u8 mut))) -> void
  (atomic-store-u32! ctx (offsetof duplex_ctx teardown_req) 1 :release))

;; Both ends of a sample copy, typed in one call.
(def- copy-ends ((dst i64) (src i64)) -> (values (ptr f32 mut) (ptr f32)) (return (values dst src)))

;; Copy n samples between separate buffers, sixteen at a time while they last.
(def- copy-samples ((dst i64) (src i64) (n i64)) -> void
  (let-mv ((to (ptr f32 mut)) (from (ptr f32))) (call-leaf copy-ends dst src)
    (let ((i i64 0))
      (while (<= (+ i 16) n)
        (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
        (ptr-put-v128-u8! to (+ i 4) (ptr-load-v128-u8 from (+ i 4)))
        (ptr-put-v128-u8! to (+ i 8) (ptr-load-v128-u8 from (+ i 8)))
        (ptr-put-v128-u8! to (+ i 12) (ptr-load-v128-u8 from (+ i 12)))
        (set! i (+ i 16)))
      (while (< i n)
        (ptr-put-f32! to i (ptr-load-f32 from i))
        (set! i (+ i 1))))))

;; Push up to n frames from the samples at ext, or pop them to it, as adsp_fifo_push and adsp_fifo_pop
;; do. A pop to address 0 drops its frames. The copy splits where the ring wraps, and the release store
;; of the own index follows it. Returns the frames moved, which is 0 when the indices are inconsistent.
(def- fifo-move ((fifo (slice u8 mut)) (ext i64) (n i64) (is_pop i64)) -> i64
  (let* ((own_off i64 (if (!= is_pop 0) (offsetof spsc_fifo rd_idx) (offsetof spsc_fifo wr_idx)))
         (peer_off i64 (if (!= is_pop 0) (offsetof spsc_fifo wr_idx) (offsetof spsc_fifo rd_idx)))
         (own i64 (atomic-load-u32 fifo own_off :relaxed)) (peer i64 (atomic-load-u32 fifo peer_off :acquire))
         (cap i64 (field-get spsc_fifo cap_frames fifo 0)) (ch i64 (field-get spsc_fifo chans fifo 0))
         (used i64 (bit-and (if (!= is_pop 0) (- peer own) (- own peer)) 4294967295))
         (room i64 (if (!= is_pop 0) used (- cap used)))
         (take i64 (if (< n room) n room))
         (start i64 (bit-and own (field-get spsc_fifo mask fifo 0)))
         (first i64 (* (if (< take (- cap start)) take (- cap start)) ch)) (rest i64 (- (* take ch) first))
         (base i64 (field-get spsc_fifo buf fifo 0)) (ring i64 (+ base (* (* start ch) 4))) (tail i64 (+ ext (* first 4))))
    (if (or (> used cap) (<= take 0) (>= start cap)) (return 0))
    (cond ((and (!= is_pop 0) (!= ext 0)) (call-leaf copy-samples ext ring first) (call-leaf copy-samples tail base rest))
          ((= is_pop 0) (call-leaf copy-samples ring ext first) (call-leaf copy-samples base tail rest)))
    (atomic-store-u32! fifo own_off (bit-and (+ own take) 4294967295) :release)
    (return take)))

;; Reject a channel count that cannot fit the packed configuration before querying the kernel.
(def adsp_s_aa_duplex_dims ((cap u32) (far u32) (spk u32) (send u32)) -> i64
  (if (u> (bit-or (bit-or cap far) (bit-or spk send)) 255) (return -1))
  (return (bit-or (bit-or cap (shl far 8)) (bit-or (shl spk 16) (shl send 24)))))

;; Check for the addresses an init needs before it calls the kernel: a nonblocking read
;; operation, a slab and three FIFOs. ptrs is slab, in_stream, then the capture, far and send
;; FIFOs. The stream may be null.
(def adsp_s_aa_duplex_args_ok ((in_ops (slice u8)) (ptrs (ptr u64))) -> i32
  (if (or (< (len in_ops) (sizeof input_ops)) (ptr-null? ptrs)) (return 0))
  (if (or (= (field-get input_ops read_nonblocking in_ops 0) 0) (= (ptr-load-u64 ptrs 0) 0)) (return 0))
  (return (if (or (= (ptr-load-u64 ptrs 2) 0) (= (ptr-load-u64 ptrs 3) 0) (= (ptr-load-u64 ptrs 4) 0)) 0 1)))

;; Check one stream's FIFO: its shape, its channel count, its occupancy and its watermarks.
(def- fifo-ok ((addr i64) (chans i64) (lo_hi i64)) -> i64
  (let ((fifo (slice u8) (slice-from-addr addr (sizeof spsc_fifo))))
    (return (call-leaf adsp_s_sh_fifo_ok fifo chans
              (call-leaf pack-u32 (atomic-load-u32 fifo (offsetof spsc_fifo wr_idx) :acquire)
                                  (atomic-load-u32 fifo (offsetof spsc_fifo rd_idx) :acquire))
              (bit-and lo_hi 4294967295) (shr lo_hi 32)))))

;; Check the stream against the channels that the kernel reported, refuse a FIFO used for two
;; streams, then fill the context. ptrs is the table above, followed by stats and account. Returns 0
;; and leaves the context alone when a check fails.
(def adsp_s_aa_duplex_setup ((ctx (slice u8 mut)) (vt (slice u8)) (in_ops (slice u8)) (ptrs (ptr u64)) (dims i64)
                             (vt_in u32) (vt_out u32) (h_max u32) (rate u32) (in_cap u32) (lo u32) (hi u32) (max_frames u32)) -> i32
  (if (ptr-null? ptrs) (return 0))
  (let ((cap i64 (ptr-load-u64 ptrs 2)) (far i64 (ptr-load-u64 ptrs 3)) (send i64 (ptr-load-u64 ptrs 4))
        (lo_hi i64 (call-leaf pack-u32 lo hi)))
    (if (= (call-leaf adsp_s_sh_duplex_cfg_ok dims (call-leaf pack-u32 vt_in vt_out) h_max rate in_cap) 0) (return 0))
    (if (or (= cap far) (= cap send) (= far send)) (return 0))
    (if (= (call-leaf fifo-ok cap (bit-and dims 255) lo_hi) 0) (return 0))
    (if (= (call-leaf fifo-ok far (bit-and (shr dims 8) 255) 0) 0) (return 0))
    (if (= (call-leaf fifo-ok send (bit-and (shr dims 24) 255) 0) 0) (return 0))
    (return (if (= (call-leaf adsp_s_sh_aa_dup_ctx_init ctx vt in_ops ptrs dims (call-leaf pack-u32 h_max in_cap) lo_hi
                              (call-leaf pack-u32 max_frames rate)) 0) 1 0))))

;; Samples in scratch buffer i, or 0 past the last one: interleaved read, interleaved and planar
;; capture, interleaved and planar far end, validity, planar speaker, planar and interleaved
;; send, then the one capture frame kept for repeats.
(def adsp_s_aa_duplex_buf_samples ((ctx (slice u8)) (i i64)) -> i64
  (if (or (< (len ctx) (sizeof duplex_ctx)) (u>= i (countof duplex_ctx scratch))) (return 0))
  (let ((h_max i64 (field-get duplex_ctx h_max ctx 0)))
    (return
      (cond
        ((< i 3) (* h_max (field-get duplex_ctx cap_chans ctx 0)))
        ((< i 5) (* h_max (field-get duplex_ctx far_chans ctx 0)))
        ((= i 5) h_max)
        ((= i 6) (* h_max (field-get duplex_ctx spk_chans ctx 0)))
        ((< i 9) (* h_max (field-get duplex_ctx send_chans ctx 0)))
        (t (field-get duplex_ctx cap_chans ctx 0))))))

;; Install scratch buffer i and return the address it replaces, so init stores each
;; allocation and destruction takes each one back.
(def adsp_s_aa_duplex_buf_swap ((ctx (slice u8 mut)) (i i64) (addr i64)) -> i64
  (if (or (< (len ctx) (sizeof duplex_ctx)) (u>= i (countof duplex_ctx scratch))) (return 0))
  (let ((old i64 (field-at duplex_ctx scratch ctx 0 i)))
    (field-at-put! duplex_ctx scratch ctx 0 i addr)
    (return old)))

;; Bound an input read by the available space or drain budget and the scratch capacity.
;; The ordinary read passes zero previous reads. Drain stops after sixteen attempts.
(def adsp_s_aa_duplex_ask ((remaining u32) (limit u32) (reads u32)) -> i32
  (if (>= reads 16) (return 0))
  (return (if (< remaining limit) remaining limit)))

;; Mark the next fresh capture frame invalid after a gate gap or resync.
(def- mark-next-gap ((ctx (slice u8 mut))) -> void
  (field-put! duplex_ctx pending_next_gap ctx 0 1))

;; Admit, reject or finish a callback from the gate's answer, which is admitted=0, held=1, closed=2
;; or, before the context is published, unready=3. 0 renders, after moving a gate gap to the next
;; fresh frame. Otherwise the callback is over: bit 0 stops the pair, bit 2 leaves the admitted gate
;; and bit 3 is a rejection. A missing context stops without anything to record. An error or an empty
;; block puts the gap back before C leaves the gate, and every stop of a live context asks for teardown.
(def adsp_s_aa_duplex_admit ((ctx (slice u8 mut)) (stats (slice u8 mut)) (audio c-ptr) (gate i32) (frames i32) (took_gap i32)) -> i32
  (if (= (len ctx) 0) (return 9))
  (if (= gate 3)
    (progn (call-leaf add-count stats (offsetof shim_stats callbacks_rejected_unready) 1)
           (call-leaf request-teardown ctx) (return 9)))
  (let ((ve i64 (call-leaf adsp_s_sh_aa_validate_cb frames (field-get duplex_ctx h_max ctx 0) audio)))
    (let-mv ((out (ptr u32 mut)) (_o i64)) (call-leaf as-u32 (if (= ve 0) audio 0))
      (let ((act i64 (call-leaf adsp_s_sh_aa_dup_cb_gate stats out gate ve
                       (call-leaf pack-u32 (if (> frames 0) frames 0) (field-get duplex_ctx spk_chans ctx 0)))))
        (if (= act 1) (progn (call-leaf request-teardown ctx) (return 9)))
        (if (!= act 0) (return 8))))
    (if (!= ve 0)
      (progn
        (call-leaf add-count stats
          (if (= ve 1) (offsetof shim_stats callbacks_oversized) (offsetof shim_stats callbacks_bad_buffers)) 1)
        (call-leaf mark-gate-gap ctx) (call-leaf request-teardown ctx)
        (return 5)))
    (if (= frames 0) (progn (if (!= took_gap 0) (call-leaf mark-gate-gap ctx)) (return 4)))
    (if (!= took_gap 0) (call-leaf mark-next-gap ctx))
    (return 0)))

;; Clamp an over-reporting read and queue its frames for the kernel, or only count them when drain
;; is set. A negative result asks for teardown and stays negative, so C stops reading.
(def adsp_s_aa_duplex_read_result ((ctx (slice u8 mut)) (fifo (slice u8 mut)) (acct (slice u8 mut)) (got i32) (asked i32) (drain i32)) -> i32
  (if (< got 0)
    (progn
      (call-leaf request-teardown ctx)
      (call-leaf add-count acct (offsetof duplex_account capture_read_errors) 1)
      (if (= drain 0) (call-leaf mark-next-gap ctx))
      (return got)))
  (let ((used i64 (if (> got asked) asked got)))
    (if (!= drain 0)
      (call-leaf add-count acct (offsetof duplex_account discarded_resync_frames) used)
      (progn
        (if (> got asked) (call-leaf mark-next-gap ctx))
        (call-leaf fifo-move fifo (field-at duplex_ctx scratch ctx 0 0) used 0)))
    (return used)))

;; An xrun makes the capture backlog stale, so discard it and mark the next fresh frame invalid.
(def adsp_s_aa_duplex_resync ((ctx (slice u8 mut)) (fifo (slice u8 mut)) (acct (slice u8 mut))) -> void
  (call-leaf mark-next-gap ctx)
  (call-leaf add-count acct (offsetof duplex_account discarded_resync_frames)
    (call-leaf fifo-move fifo 0 4294967295 1)))

;; Publish the open probe or record a positive xrun delta using the shared baseline step.
(def adsp_s_aa_duplex_xrun ((ctx (slice u8 mut)) (acct (slice u8 mut)) (count i32) (probe i32)) -> i32
  (if (!= probe 0)
    (progn
      (if (>= (len acct) (sizeof duplex_account))
        (field-put! duplex_account xrun_probe_result acct 0 (bit-and count 4294967295)))
      (if (>= count 0)
        (progn (field-put! duplex_ctx last_xrun_count ctx 0 count) (field-put! duplex_ctx have_xrun_baseline ctx 0 1)))
      (return 0)))
  ;; The count and its flag are adjacent words, so the shared step reads them as one.
  (let-mv ((state (ptr u64 mut)) (_s i64)) (call-leaf as-u64 (+ (slice-addr ctx) (offsetof duplex_ctx last_xrun_count)))
    (let ((delta i64 (call-leaf adsp_s_sh_aa_dup_xrun_step state count)))
      (if (> delta 0)
        (progn (call-leaf add-count acct (offsetof duplex_account resync_events) 1)
               (call-leaf add-count acct (offsetof duplex_account xrun_delta_sum) delta)))
      (return delta))))

;; After a requested drop has been popped, account for it and prepend a remembered frame
;; when asked. Return the number of frames prepended before the fresh FIFO pop.
(def- capture-start ((ctx (slice u8 mut)) (acct (slice u8 mut)) (ilv (ptr u32 mut)) (last (ptr u32)) (plan i64)) -> i64
  (if (!= (bit-and plan 1) 0)
    (progn (call-leaf add-count acct (offsetof duplex_account dropped_frames) 1) (call-leaf mark-next-gap ctx)))
  (if (= (bit-and plan 2) 0) (return 0))
  (call-leaf adsp_s_sh_copy_u32 ilv 0 last 0 (field-get duplex_ctx cap_chans ctx 0))
  (call-leaf add-count acct (offsetof duplex_account repeated_frames) 1)
  (return 1))

;; Assemble capture and validity after the FIFO pop. A negative got marks disconnection.
;; Only a fresh frame can replace the remembered sample or consume a pending gap.
(def- capture-end ((ctx (slice u8 mut)) (acct (slice u8 mut)) (ilv (ptr u32 mut)) (last (ptr u32 mut)) (val (ptr u32 mut)) (planar (ptr u32 mut)) (frames i64) (got i64) (out_pos i64)) -> i64
  (let ((ch i64 (field-get duplex_ctx cap_chans ctx 0)))
    (if (< got 0)
      (call-leaf adsp_s_sh_aa_dup_cap_disconn ilv val acct (call-leaf pack-u32 frames ch))
      (let ((fin i64 (call-leaf adsp_s_sh_aa_dup_cap_finish ilv last val acct
                              (call-leaf pack-u32 frames got) (call-leaf pack-u32 out_pos ch)
                              (field-get duplex_ctx pending_next_gap ctx 0))))
        (if (>= fin 2) (field-put! duplex_ctx has_last_cap_fr ctx 0 1))
        (field-put! duplex_ctx pending_next_gap ctx 0 (bit-and fin 1))))
    (call-leaf add-count acct (offsetof duplex_account handoff_frames) frames)
    (return (call-leaf adsp_s_sh_deinterleave planar ilv (call-leaf pack-u32 ch (field-get duplex_ctx h_max ctx 0)) frames))))

;; Assemble the callback's capture and validity buses from the shared drift plan, which may first drop
;; one waiting frame (bit 0) or repeat the last one (bit 1), then takes the frames in its high word. A
;; negative plan is a lost input, which gives silence and leaves the FIFO alone.
(def adsp_s_aa_duplex_capture ((ctx (slice u8 mut)) (fifo (slice u8 mut)) (acct (slice u8 mut)) (frames u32) (plan i64)) -> void
  (let-mv ((ilv (ptr u32 mut)) (_i i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 1))
    (let-mv ((last (ptr u32 mut)) (_l i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 9))
      (let ((got i64 -1) (out_pos i64 0))
        (if (>= plan 0)
          (progn
            (if (!= (bit-and plan 1) 0) (call-leaf fifo-move fifo 0 1 1))
            (set! out_pos (call-leaf capture-start ctx acct ilv last plan))
            (set! got (call-leaf fifo-move fifo (+ (field-at duplex_ctx scratch ctx 0 1) (* (* out_pos (field-get duplex_ctx cap_chans ctx 0)) 4))
                                 (shr plan 32) 1))))
        (let-mv ((val (ptr u32 mut)) (_v i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 5))
          (let-mv ((planar (ptr u32 mut)) (_p i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 2))
            (call-leaf capture-end ctx acct ilv last val planar frames got out_pos)))))))

;; Finish the far-end bus after C popped got of its frames. A short block ends in counted silence.
(def adsp_s_aa_duplex_far ((ctx (slice u8)) (acct (slice u8 mut)) (frames u32) (got u32)) -> void
  (let-mv ((ilv (ptr u32 mut)) (_i i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 3))
    (let-mv ((planar (ptr u32 mut)) (_p i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 4))
      (call-leaf adsp_s_sh_dup_far_finish ilv planar acct (call-leaf pack-u32 frames got)
        (call-leaf pack-u32 (field-get duplex_ctx far_chans ctx 0) (field-get duplex_ctx h_max ctx 0))
        (offsetof duplex_account far_end_underflows)))))

;; Build the kernel channel table and account for the next bounded chunk.
(def adsp_s_aa_duplex_chunk ((ctx (slice u8)) (acct (slice u8 mut)) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (done u32) (frames u32)) -> u32
  (let* ((left i64 (- frames done)) (limit i64 (field-get duplex_ctx max_frames ctx 0))
         (chunk i64 (if (> left limit) limit left)))
    (call-leaf adsp_s_sh_aa_dup_chunk_ptrs ctx ins outs done)
    (call-leaf add-count acct (offsetof duplex_account kernel_attempted_frames) chunk)
    (return chunk)))

;; A failed kernel call silences the rest of every speaker plane and leaves a gate gap.
(def adsp_s_aa_duplex_chunk_error ((ctx (slice u8 mut)) (stats (slice u8 mut)) (done u32) (frames u32)) -> void
  (call-leaf mark-gate-gap ctx)
  (call-leaf add-count stats (offsetof shim_stats chunk_errors) 1)
  (let-mv ((spk (ptr u32 mut)) (_s i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 6))
    (let ((stride i64 (field-get duplex_ctx h_max ctx 0)) (chans i64 (field-get duplex_ctx spk_chans ctx 0)) (ch i64 0))
      (while (< ch chans)
        (call-leaf adsp_s_sh_zero_u32 spk (+ (* ch stride) done) (- frames done))
        (set! ch (+ ch 1))))))

;; Interleave the speaker block for the device, and the finished frames for the send FIFO.
(def adsp_s_aa_duplex_output ((ctx (slice u8)) (audio c-ptr) (frames u32) (done u32)) -> void
  (let ((h_max i64 (field-get duplex_ctx h_max ctx 0)))
    (let-mv ((out (ptr u32 mut)) (_o i64)) (call-leaf as-u32 audio)
      (let-mv ((spk (ptr u32 mut)) (_s i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 6))
        (call-leaf adsp_s_sh_interleave out spk (call-leaf pack-u32 (field-get duplex_ctx spk_chans ctx 0) h_max) frames)))
    (let-mv ((ilv (ptr u32 mut)) (_i i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 8))
      (let-mv ((send (ptr u32 mut)) (_n i64)) (call-leaf as-u32 (field-at duplex_ctx scratch ctx 0 7))
        (call-leaf adsp_s_sh_interleave ilv send (call-leaf pack-u32 (field-get duplex_ctx send_chans ctx 0) h_max) done)))))

;; Count only the frames processed successfully as rendered or eligible to be sent.
(def adsp_s_aa_duplex_complete ((acct (slice u8 mut)) (stats (slice u8 mut)) (frames u32) (done u32) (pushed u32)) -> void
  (if (>= (len acct) (sizeof duplex_account))
    (progn
      (if (> done pushed) (atomic-xadd-u64! acct (offsetof duplex_account send_drops) (- done pushed) :relaxed))
      (atomic-xadd-u64! acct (offsetof duplex_account speaker_frames) frames :relaxed)
      (if (> done 0) (atomic-xadd-u64! acct (offsetof duplex_account kernel_ok_frames) done :relaxed))))
  (if (>= (len stats) (sizeof shim_stats))
    (progn
      (atomic-xadd-u64! stats (offsetof shim_stats callbacks_admitted) 1 :relaxed)
      (if (> done 0) (atomic-xadd-u64! stats (offsetof shim_stats frames_rendered) done :relaxed)))))

;; Latch the sticky failure that keeps the pair and its context alive, and return its error.
(def adsp_s_aa_duplex_mgr_fail ((mgr (slice u8 mut)) (rc i32)) -> i32
  (if (>= (len mgr) (sizeof duplex_manager)) (field-put! duplex_manager failed_fatal mgr 0 1))
  (return rc))

;; Decide whether a pair can stop: 1 proceeds and 0 has nothing active. An earlier failure
;; gives -3, and a live stream with no close operation latches -4.
(def adsp_s_aa_duplex_stop_ready ((mgr (slice u8 mut))) -> i32
  (if (or (< (len mgr) (sizeof duplex_manager)) (= (field-get duplex_manager active_ctx mgr 0) 0)) (return 0))
  (if (!= (field-get duplex_manager failed_fatal mgr 0) 0) (return -3))
  (if (and (or (!= (field-get duplex_manager active_out_stream mgr 0) 0) (!= (field-get duplex_manager active_in_stream mgr 0) 0))
           (= (field-get pair_ops stop_and_close_stream mgr (offsetof duplex_manager ops)) 0))
    (return (call-leaf adsp_s_aa_duplex_mgr_fail mgr -4)))
  (return 1))
