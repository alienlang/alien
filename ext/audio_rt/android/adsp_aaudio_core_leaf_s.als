;;; AAudio core policy, callback steps and plain state for ext/audio_rt/android/adsp_aaudio_core.c.
;;; Typed Alien-S has no indirect C calls, so the C shell keeps function-pointer dispatch, gate entry
;;; and exit, the teardown word, allocation and RT scope hooks. The layouts below mirror the C structs in
;;; adsp_aaudio.h and native/adsp_gate.h, and _Static_assert in that shell compares every generated size
;;; and offset with them. An absent stats slice has length 0 and records nothing.
;;; The compiler doesn't inline helpers into these leaves, so the path of a valid callback spells out its
;;; short steps, and the helpers below serve the rarer paths.

;; struct adsp_gate (12 B). C enters and leaves the gate. The leaves only mark a gap in word.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; struct adsp_kernel_vtable (144 B), copied whole and called only from C.
(struct-layout kernel_vtable (fns (array c-ptr 18)))

;; struct adsp_shim_stats (96 B) of relaxed telemetry counters.
(struct-layout shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))

;; struct adsp_aa_stream_info (36 B), read as raw 32-bit words.
(struct-layout stream_info
  (format u32) (sample_rate u32) (channel_count u32) (performance_mode u32) (sharing_mode u32)
  (frames_per_burst u32) (buffer_capacity u32) (buffer_size u32) (xrun_probe_result u32))

;; struct adsp_aa_ctx (264 B). scratch is zero_in_buf, validity_buf, planar_in_buf and
;; planar_out_buf, which C declares as four adjacent pointers.
(struct-layout aa_ctx
  (gate gate_words) (teardown_req u32) (h_max u32) (speaker_chans u32) (input_chans u32)
  (output_chans u32) (has_validity_bus u32) (vt kernel_vtable) (slab c-ptr) (max_frames u32)
  (sample_rate u32) (scratch (array c-ptr 4)) (last_frame0_gap u32) (stats c-ptr)
  (test_hook c-ptr) (test_hook_user c-ptr))

;; struct adsp_aa_platform_ops (64 B).
(struct-layout platform_ops
  (user c-ptr) (open_stream c-ptr) (start_stream c-ptr) (get_state c-ptr) (request_stop c-ptr)
  (wait_for_state_change c-ptr) (close_stream c-ptr) (get_xrun_count c-ptr))

;; struct adsp_aa_manager (288 B).
(struct-layout aa_manager
  (ops platform_ops) (prod_gate u32) (stats shim_stats) (last_info stream_info) (active_ctx c-ptr)
  (active_stream c-ptr) (retired_ctx c-ptr) (slab c-ptr) (slab_bytes u32) (slab_align u32)
  (slab_mlocked u32) (h_max u32) (speaker_chans u32) (has_validity_bus u32)
  (quiesce_timeout_ns u64) (stop_wait_timeout_ns u64) (failed u32))

(extern-leaf adsp_s_sh_core_cfg_ok ((ci i64) (co i64) (spk i64) (has_val i64) (rate i64)) -> i64)
(extern-leaf adsp_s_sh_aa_ctx_init ((ctx (slice u8 mut)) (vt (slice u8)) (h_spk i64) (ci_co i64) (val_sr i64) (slab i64) (max_fr i64) (stats i64)) -> i64)
(extern-leaf adsp_s_sh_aa_validate_cb ((frames i64) (h_max i64) (audio i64)) -> i64)
(extern-leaf adsp_s_sh_aa_cb_gate ((stats (slice u8 mut)) (audio (ptr u32 mut)) (dec i64) (ve i64) (fr_spk i64)) -> i64)
(extern-leaf adsp_s_sh_core_val_prep ((ctx (slice u8 mut)) (stats (slice u8 mut)) (val (ptr u32 mut)) (frames i64) (flags i64) (last_off i64)) -> i64)
(extern-leaf adsp_s_sh_aa_chunk_prep ((ctx (slice u8)) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (planar_in (ptr u32 mut)) (in_inter (ptr u32)) (off_chunk i64) (cap_ok i64)) -> i64)
(extern-leaf adsp_s_sh_interleave ((ilv (ptr u32 mut)) (planar (ptr u32)) (ch_h i64) (fr_off i64)) -> i64)
(extern-leaf adsp_s_sh_zero_u32 ((dst (ptr u32 mut)) (start i64) (n i64)) -> i64)
(extern-leaf adsp_s_sh_aa_stop_step ((state i64) (rc i64) (phase i64)) -> i64)
(extern-leaf adsp_s_sh_aa_wait_rem ((t0 i64) (now i64) (timeout_ns i64) (iter i64)) -> i64)
(extern-leaf adsp_s_sh_slab_reusable ((slab i64) (bytes i64) (align i64) (need_b i64) (need_a i64)) -> i64)
(extern-leaf adsp_s_sh_aa_stream_info_ok ((info (slice u8)) (spk i64) (h_max i64)) -> i64)
(extern-leaf adsp_s_sh_aa_default_info ((info (slice u8 mut)) (req_spk i64) (h_max i64)) -> i64)

;; Pack two unsigned 32-bit counts for the shared shim leaves.
(def- pack-u32 ((lo i64) (hi i64)) -> i64 (return (bit-or lo (shl hi 32))))

;; Turn an address from C into a typed pointer.
(def- as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Count one event at byte offset off of the relaxed counters, unless there are none.
(def- count-one ((st (slice u8 mut)) (off i64)) -> void
  (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st off 1 :relaxed)))

;; Tell the next admitted callback that audio was lost.
(def- mark-gate-gap ((ctx (slice u8 mut))) -> void
  (atomic-fetch-or-u32! ctx (+ (offsetof aa_ctx gate) (offsetof gate_words word)) 4 :relaxed))

;; Check the stream against the channels that the kernel reported, then fill the zeroed context. dims is
;; the kernel's inputs, outputs and frame limit, then h_max, speaker channels, validity bus and rate.
;; Returns 0 and leaves the context alone when the configuration is refused.
(def adsp_s_aa_ctx_setup ((ctx (slice u8 mut)) (vt (slice u8)) (slab c-ptr) (stats c-ptr) (dims (ptr u32))) -> i32
  (let ((ci i64 (ptr-load-u32 dims 0)) (co i64 (ptr-load-u32 dims 1)) (spk i64 (ptr-load-u32 dims 4))
        (has i64 (ptr-load-u32 dims 5)) (rate i64 (ptr-load-u32 dims 6)))
    (if (= (call-leaf adsp_s_sh_core_cfg_ok ci co spk has rate) 0) (return 0))
    (return (if (= (call-leaf adsp_s_sh_aa_ctx_init ctx vt (call-leaf pack-u32 (ptr-load-u32 dims 3) spk) (call-leaf pack-u32 ci co)
                              (call-leaf pack-u32 has rate) slab (ptr-load-u32 dims 2) stats) 0) 1 0))))

;; Samples in scratch buffer i, or 0 past the last one. Both input-side buffers keep one
;; channel when the kernel takes none, because callbacks still need a zero buffer.
(def adsp_s_aa_ctx_buf_samples ((ctx (slice u8)) (i i64)) -> i64
  (if (or (< (len ctx) (sizeof aa_ctx)) (u>= i (countof aa_ctx scratch))) (return 0))
  (let ((h_max i64 (field-get aa_ctx h_max ctx 0)) (ci i64 (field-get aa_ctx input_chans ctx 0)))
    (if (= i 1) (return h_max))
    (if (= i 3) (return (* h_max (field-get aa_ctx output_chans ctx 0))))
    (return (* h_max (if (> ci 0) ci 1)))))

;; Install scratch buffer i and return the address it replaces, so creation stores each
;; allocation and destruction takes each one back.
(def adsp_s_aa_ctx_buf_swap ((ctx (slice u8 mut)) (i i64) (addr i64)) -> i64
  (if (or (< (len ctx) (sizeof aa_ctx)) (u>= i (countof aa_ctx scratch))) (return 0))
  (let ((old i64 (field-at aa_ctx scratch ctx 0 i)))
    (field-at-put! aa_ctx scratch ctx 0 i addr)
    (return old)))

;; Answer a callback from the gate decision: admitted=0, held=1, closed=2, not yet published=3 or
;; admitted after a gap=4. Bit 0 of the answer stops the stream, and C then asks for teardown. Bit 1
;; renders num_frames, and bit 2 renders them through the interleaved kernel entry point, which takes a
;; kernel without a validity bus whose outputs are exactly the speaker channels. A held gate stops, and
;; a closed one silences a valid block and continues. An admitted error always leaves a gap, an empty
;; block puts its gap back, and missing capture on a validity bus marks the next callback as well.
;; Capture is usable when it's present and aligned to a sample. Without a bus, only the frame-0 gap is left to record.
(def adsp_s_aa_cb_admit ((ctx (slice u8 mut)) (st (slice u8 mut)) (in c-ptr) (audio (ptr u32 mut)) (num_frames i32) (gate i32)) -> i32
  (if (< (len ctx) (sizeof aa_ctx)) (return 1))
  (if (= gate 3) (progn (call-leaf count-one st (offsetof shim_stats callbacks_rejected_unready)) (return 1)))
  (let* ((spk i64 (field-get aa_ctx speaker_chans ctx 0)) (has i64 (field-get aa_ctx has_validity_bus ctx 0)) (gap i64 (if (= gate 4) 1 0))
         (ve i64 (call-leaf adsp_s_sh_aa_validate_cb num_frames (field-get aa_ctx h_max ctx 0) (ptr-addr audio)))
         (act i64 (call-leaf adsp_s_sh_aa_cb_gate st audio gate ve (bit-or (if (= ve 0) num_frames 0) (shl spk 32)))))
    (if (!= act 0) (return (if (= act 1) 1 0)))
    (if (!= ve 0)
      (progn
        (call-leaf count-one st (if (= ve 1) (offsetof shim_stats callbacks_oversized) (offsetof shim_stats callbacks_bad_buffers)))
        (call-leaf mark-gate-gap ctx)
        (return 1)))
    (if (= num_frames 0) (progn (if (!= gap 0) (call-leaf mark-gate-gap ctx)) (return 0)))
    (if (= has 0)
      (progn
        (field-put! aa_ctx last_frame0_gap ctx 0 gap)
        (if (!= gap 0) (call-leaf count-one st (offsetof shim_stats gap_frames_marked)))
        (return (if (= (field-get aa_ctx output_chans ctx 0) spk) 6 2))))
    (let ((cap_ok i64 (if (and (!= in 0) (= (bit-and in 3) 0)) 1 0)))
      (if (= cap_ok 0) (call-leaf mark-gate-gap ctx))
      (let-mv ((val (ptr u32 mut)) (_v i64)) (call-leaf as-u32 (field-at aa_ctx scratch ctx 0 1))
        (call-leaf adsp_s_sh_core_val_prep ctx st val num_frames
          (bit-or 1 (bit-or (shl cap_ok 1) (shl gap 2))) (offsetof aa_ctx last_frame0_gap))))
    (return 2)))

;; Fill the kernel's channel tables for the chunk at frame off and return its length, which is what remains
;; capped by the kernel's own limit. An interleaved chunk uses entry 0 of each table: no input for an
;; output-only kernel, the capture offset when capture is usable, and the zero buffer otherwise.
(def adsp_s_aa_cb_chunk ((ctx (slice u8)) (in (ptr u32)) (audio c-ptr) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (off u32) (frames u32)) -> u32
  (if (< (len ctx) (sizeof aa_ctx)) (return 0))
  (let* ((limit i64 (field-get aa_ctx max_frames ctx 0)) (rem i64 (- frames off)) (n i64 (if (> rem limit) limit rem))
         (spk i64 (field-get aa_ctx speaker_chans ctx 0)) (ci i64 (field-get aa_ctx input_chans ctx 0))
         (cap_ok i64 (if (and (not (ptr-null? in)) (= (bit-and (ptr-addr in) 3) 0)) 1 0)))
    (if (and (= (field-get aa_ctx has_validity_bus ctx 0) 0) (= (field-get aa_ctx output_chans ctx 0) spk))
      (progn
        (ptr-put-u64! ins 0
          (cond
            ((= ci 0) 0)
            ((!= cap_ok 0) (+ (ptr-addr in) (* (* off ci) 4)))
            (t (field-at aa_ctx scratch ctx 0 0))))
        (ptr-put-u64! outs 0 (+ audio (* (* off spk) 4)))
        (return n)))
    (let-mv ((planar (ptr u32 mut)) (_p i64)) (call-leaf as-u32 (field-at aa_ctx scratch ctx 0 2))
      (call-leaf adsp_s_sh_aa_chunk_prep ctx ins outs planar in (bit-or off (shl n 32)) cap_ok))
    (return n)))

;; Finish a chunk: move planar output to the device block and count its frames. A kernel error is counted,
;; silences every speaker sample from this chunk on, marks a gap and returns 0 to end the callback.
(def adsp_s_aa_cb_chunk_end ((ctx (slice u8 mut)) (st (slice u8 mut)) (audio (ptr u32 mut)) (rc i32) (off u32) (frames u32)) -> i32
  (if (< (len ctx) (sizeof aa_ctx)) (return 0))
  (let* ((limit i64 (field-get aa_ctx max_frames ctx 0)) (rem i64 (- frames off)) (n i64 (if (> rem limit) limit rem))
         (spk i64 (field-get aa_ctx speaker_chans ctx 0)))
    (if (!= rc 0)
      (progn
        (call-leaf count-one st (offsetof shim_stats chunk_errors))
        (call-leaf adsp_s_sh_zero_u32 audio (* off spk) (* rem spk))
        (call-leaf mark-gate-gap ctx)
        (return 0)))
    (if (or (!= (field-get aa_ctx has_validity_bus ctx 0) 0) (!= (field-get aa_ctx output_chans ctx 0) spk))
      (let-mv ((planar (ptr u32 mut)) (_p i64)) (call-leaf as-u32 (field-at aa_ctx scratch ctx 0 3))
        (call-leaf adsp_s_sh_interleave audio planar (bit-or spk (shl (field-get aa_ctx h_max ctx 0) 32)) (bit-or n (shl off 32)))))
    (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st (offsetof shim_stats frames_rendered) n :relaxed))
    (return 1)))

;; Decide how a stream closes: 0 has no stream, 1 can only close, and 2 has the
;; full get-state, request-stop and wait operations.
(def adsp_s_aa_stop_begin ((mgr (slice u8)) (stream c-ptr)) -> i32
  (if (or (< (len mgr) (sizeof aa_manager)) (= stream 0)) (return 0))
  (return (if (and (!= (field-get platform_ops get_state mgr (offsetof aa_manager ops)) 0)
                   (!= (field-get platform_ops request_stop mgr (offsetof aa_manager ops)) 0)
                   (!= (field-get platform_ops wait_for_state_change mgr (offsetof aa_manager ops)) 0)) 2 1)))

;; Decide the next step of a stop wait from the current state and the result of the previous wait, which
;; starts as 0. A positive result is the time left for one more wait. 0 ends the wait because the stream
;; stopped or disconnected, and a negative result is an error or the timeout.
(def adsp_s_aa_wait_next ((mgr (slice u8)) (state i32) (rc i32) (t0 u64) (now u64) (iter u32)) -> i64
  (if (or (< (len mgr) (sizeof aa_manager)) (= rc -899)) (return 0))
  (if (!= rc 0) (return -13))
  (if (!= (call-leaf adsp_s_sh_aa_stop_step state 0 2) 0) (return 0))
  (let ((rem i64 (call-leaf adsp_s_sh_aa_wait_rem t0 now (field-get aa_manager stop_wait_timeout_ns mgr 0) iter)))
    (return (if (= rem 0) 1 rem))))

;; Retire the active stream before quiescence, so no new work can find it.
(def adsp_s_aa_retire_active ((mgr (slice u8 mut))) -> i32
  (if (or (< (len mgr) (sizeof aa_manager)) (= (field-get aa_manager active_ctx mgr 0) 0)) (return 0))
  (field-put! aa_manager retired_ctx mgr 0 (field-get aa_manager active_ctx mgr 0))
  (field-put! aa_manager active_ctx mgr 0 0) (field-put! aa_manager active_stream mgr 0 0)
  (return 1))

;; Latch the sticky failed state and keep the error that caused it.
(def adsp_s_aa_mgr_fail ((mgr (slice u8 mut)) (rc i32)) -> i32
  (if (>= (len mgr) (sizeof aa_manager)) (field-put! aa_manager failed mgr 0 1))
  (return rc))

;; The retired context is gone once the C shell has destroyed it.
(def adsp_s_aa_clear_retired ((mgr (slice u8 mut))) -> void
  (if (>= (len mgr) (sizeof aa_manager)) (field-put! aa_manager retired_ctx mgr 0 0)))

;; Decide how an aborted new stream closes: 0 needs no call, 1 closes an
;; unstarted stream directly, and 2 runs the full stop, wait and close path.
(def adsp_s_aa_abort_plan ((mgr (slice u8)) (stream c-ptr) (unstarted i32)) -> i32
  (if (or (< (len mgr) (sizeof aa_manager)) (= stream 0)) (return 0))
  (if (= unstarted 0) (return 2))
  (return (if (!= (field-get platform_ops close_stream mgr (offsetof aa_manager ops)) 0) 1 0)))

;; Finish an abort from the close result. An error latches failure and keeps
;; the context retired; otherwise the caller destroys it (1) and may resume
;; the producer (2) only while the manager is healthy and still owns a slab.
(def adsp_s_aa_abort_finish ((mgr (slice u8 mut)) (ctx c-ptr) (close_rc i32)) -> i32
  (if (< (len mgr) (sizeof aa_manager)) (return 0))
  (if (!= close_rc 0)
    (progn (field-put! aa_manager failed mgr 0 1) (field-put! aa_manager retired_ctx mgr 0 ctx) (return 0)))
  (return (if (and (= (field-get aa_manager failed mgr 0) 0) (!= (field-get aa_manager slab mgr 0) 0)) 3 1)))

;; Plan slab replacement for the bytes and alignment a kernel needs: 0 reuses the slab, 1 only
;; allocates, 2 frees the old slab first, and 3 keeps it until its replacement exists.
(def adsp_s_aa_slab_plan ((mgr (slice u8)) (bytes u32) (align u32) (preserve_old i32)) -> i32
  (if (< (len mgr) (sizeof aa_manager)) (return 0))
  (let ((slab i64 (field-get aa_manager slab mgr 0)))
    (if (= slab 0) (return 1))
    (if (!= (call-leaf adsp_s_sh_slab_reusable slab (field-get aa_manager slab_bytes mgr 0)
                       (field-get aa_manager slab_align mgr 0) bytes align) 0) (return 0))
    (return (if (= preserve_old 0) 2 3))))

;; Store a slab and its metrics, or clear all four fields with zeroes.
(def adsp_s_aa_slab_store ((mgr (slice u8 mut)) (slab c-ptr) (bytes u32) (align u32) (mlocked i32)) -> void
  (if (< (len mgr) (sizeof aa_manager)) (return))
  (field-put! aa_manager slab mgr 0 slab) (field-put! aa_manager slab_bytes mgr 0 bytes)
  (field-put! aa_manager slab_align mgr 0 align) (field-put! aa_manager slab_mlocked mgr 0 mlocked))

;; The sticky failed flag gates starts, stops and destruction alike.
(def adsp_s_aa_mgr_failed ((mgr (slice u8))) -> i32
  (if (< (len mgr) (sizeof aa_manager)) (return 1))
  (return (if (!= (field-get aa_manager failed mgr 0) 0) 1 0)))

;; Check start arguments after the C shell validates the kernel, returning
;; the argument error or whether a stream was already active.
(def adsp_s_aa_start_ready ((mgr (slice u8)) (vt_ok i32) (req_rate u32)) -> i32
  (if (or (< (len mgr) (sizeof aa_manager)) (= vt_ok 0) (= req_rate 0)) (return -2))
  (return (if (!= (field-get aa_manager active_ctx mgr 0) 0) 1 0)))

;; Settle the stream parameters after the platform open returned open_rc, adopt their sample rate into
;; the context and return it. 0 refuses a failed open or unusable parameters. A manager without an open
;; operation gets fallback parameters at the requested rate.
(def adsp_s_aa_negotiate ((mgr (slice u8)) (ctx (slice u8 mut)) (info (slice u8 mut)) (open_rc i32) (req_rate u32)) -> u32
  (if (or (< (len mgr) (sizeof aa_manager)) (< (len ctx) (sizeof aa_ctx)) (< (len info) (sizeof stream_info))) (return 0))
  (let ((spk i64 (field-get aa_manager speaker_chans mgr 0)) (h_max i64 (field-get aa_manager h_max mgr 0)))
    (if (= (field-get platform_ops open_stream mgr (offsetof aa_manager ops)) 0)
      (call-leaf adsp_s_sh_aa_default_info info (call-leaf pack-u32 req_rate spk) h_max)
      (if (or (!= open_rc 0) (= (call-leaf adsp_s_sh_aa_stream_info_ok info spk h_max) 0)) (return 0))))
  (let ((rate i64 (field-get stream_info sample_rate info 0)))
    (field-put! aa_ctx sample_rate ctx 0 rate)
    (return rate)))

;; Adopt a reselected kernel, its slab and its own frame limit as one change.
(def adsp_s_aa_ctx_adopt ((ctx (slice u8 mut)) (vt (slice u8)) (slab c-ptr) (max_frames u32)) -> void
  (if (or (< (len ctx) (sizeof aa_ctx)) (< (len vt) (sizeof kernel_vtable))) (return))
  (slice-memmove! ctx (offsetof aa_ctx vt) vt 0 (sizeof kernel_vtable))
  (field-put! aa_ctx slab ctx 0 slab) (field-put! aa_ctx max_frames ctx 0 max_frames))

;; Publish a started stream and count the restart only when one replaced another.
(def adsp_s_aa_mgr_publish ((mgr (slice u8 mut)) (info (slice u8)) (ctx c-ptr) (stream c-ptr) (had_active i32)) -> void
  (if (or (< (len mgr) (sizeof aa_manager)) (< (len info) (sizeof stream_info))) (return))
  (slice-memmove! mgr (offsetof aa_manager last_info) info 0 (sizeof stream_info))
  (field-put! aa_manager active_ctx mgr 0 ctx) (field-put! aa_manager active_stream mgr 0 stream)
  (if (!= had_active 0) (atomic-xadd-u64! mgr (+ (offsetof aa_manager stats) (offsetof shim_stats restarts)) 1 :relaxed)))

;; A healthy active stream is the only one teardown polling or destruction stops.
(def adsp_s_aa_mgr_live ((mgr (slice u8))) -> i32
  (if (< (len mgr) (sizeof aa_manager)) (return 0))
  (return (if (and (= (field-get aa_manager failed mgr 0) 0) (!= (field-get aa_manager active_ctx mgr 0) 0)) 1 0)))

;; Polling reports a restart it performed, and otherwise passes the error through.
(def adsp_s_aa_poll_result ((rc i32)) -> i32
  (return (if (= rc 0) 1 rc)))

;; Only a quiescent, healthy manager may release its slab during destruction.
(def adsp_s_aa_can_free_slab ((mgr (slice u8))) -> i32
  (if (< (len mgr) (sizeof aa_manager)) (return 0))
  (return (if (and (= (field-get aa_manager failed mgr 0) 0) (!= (field-get aa_manager slab mgr 0) 0)) 1 0)))

;; Decode the admit plan into a dispatch word: frame count in the high bits and
;; the interleaved selection in bit 0. Bit 1 of the plan renders and bit 2
;; selects the interleaved kernel entry point. A plan without the render bit
;; renders nothing, whatever its other bits are. The count keeps all 32 bits
;; of num_frames, so a negative count renders as its unsigned value, as C did.
(def adsp_s_aa_cb_dispatch ((plan i32) (num_frames i32)) -> i64
  (let ((direct i64 (if (!= (bit-and plan 4) 0) 1 0))
        (frames i64 (if (!= (bit-and plan 2) 0) (bit-and num_frames 4294967295) 0)))
    (return (bit-or (shl frames 1) direct))))

;; Read the teardown latch with acquire ordering. An absent context has no request.
(def adsp_s_aa_teardown_requested ((ctx (slice u8))) -> i32
  (if (< (len ctx) (sizeof aa_ctx)) (return 0))
  (return (if (!= (atomic-load-u32 ctx (offsetof aa_ctx teardown_req) :acquire) 0) 1 0)))

;; Latch teardown with release ordering. The error callback always latches.
(def adsp_s_aa_teardown_latch ((ctx (slice u8 mut))) -> void
  (if (>= (len ctx) (sizeof aa_ctx)) (atomic-store-u32! ctx (offsetof aa_ctx teardown_req) 1 :release)))

;; Finish a callback: latch teardown when the plan asks to stop, and answer the
;; stop bit. C calls this after the gate exit, outside the gate.
(def adsp_s_aa_teardown_finish ((ctx (slice u8 mut)) (plan i32)) -> i32
  (let ((stop i64 (bit-and plan 1)))
    (if (and (>= (len ctx) (sizeof aa_ctx)) (!= stop 0)) (atomic-store-u32! ctx (offsetof aa_ctx teardown_req) 1 :release))
    (return stop)))
