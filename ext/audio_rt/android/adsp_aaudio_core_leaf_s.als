;;; The AAudio core: every public function that adsp_aaudio.h declares for the core, over the policy
;;; leaves below. There is no C file beside it. The callback enters and leaves the gate itself, calls the
;;; kernel through its vtable, and allocates nothing; only creation and the control thread reach libc or
;;; adsp_gate.c. Build with --hidden --allow-extern-c --allow-fp-simd --verify-ir and the shared shim
;;; allowlist in aa-core-leaf-flags, then link the native gate and shim objects. The layouts below mirror
;;; the C structs in adsp_aaudio.h and native/adsp_gate.h, and the suites compare every size and field
;;; offset with those headers. An absent stats slice has length 0 and records nothing.
;;; The compiler doesn't inline helpers into these leaves, so the path of a valid callback spells out its
;;; short steps, and the helpers below serve the rarer paths.

;; struct adsp_gate (12 B). The public callback below enters and leaves the gate.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; struct adsp_kernel_vtable (144 B), copied whole by the policy leaves.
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
;; planar_out_buf, which the header declares as four adjacent pointers.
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

(extern-c sh-core-cfg-ok ((ci i64) (co i64) (spk i64) (has_val i64) (rate i64)) -> i64 "adsp_s_sh_core_cfg_ok")
(extern-leaf adsp_s_sh_aa_validate_cb ((frames i64) (h_max i64) (audio i64)) -> i64)
;; The tables are the callback's own stack storage, so chunk preparation counts as a C call below
;; rather than an external leaf, whose borrowed arguments are slices and struct pointers.
(extern-c sh-aa-chunk-prep ((ctx (slice u8)) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (planar_in (ptr u32 mut)) (in_inter (ptr u32)) (off_chunk i64) (cap_ok i64)) -> i64 "adsp_s_sh_aa_chunk_prep")
(extern-c sh-aa-ctx-init ((ctx (slice u8 mut)) (vt (slice u8)) (h_spk i64) (ci_co i64) (val_sr i64) (slab i64) (max_fr i64) (stats i64)) -> i64 "adsp_s_sh_aa_ctx_init")
(extern-c sh-aa-stream-info-ok ((info (slice u8)) (spk i64) (h_max i64)) -> i64 "adsp_s_sh_aa_stream_info_ok")
(extern-c sh-aa-default-info ((info (slice u8 mut)) (req_spk i64) (h_max i64)) -> i64 "adsp_s_sh_aa_default_info")
(extern-c sh-aa-cb-gate ((stats (slice u8 mut)) (audio (ptr u32 mut)) (dec i64) (ve i64) (fr_spk i64)) -> i64 "adsp_s_sh_aa_cb_gate")
(extern-c sh-core-val-prep ((ctx (slice u8 mut)) (stats (slice u8 mut)) (val (ptr u32 mut)) (frames i64) (flags i64) (last_off i64)) -> i64 "adsp_s_sh_core_val_prep")
(extern-c sh-aa-mgr-init ((mgr (slice u8 mut)) (ops (slice u8)) (h_spk i64) (has_val i64) (quiesce i64) (stop_wait i64)) -> i64 "adsp_s_sh_aa_mgr_init")
(extern-leaf adsp_s_sh_interleave ((ilv (ptr u32 mut)) (planar (ptr u32)) (ch_h i64) (fr_off i64)) -> i64)
(extern-leaf adsp_s_sh_zero_u32 ((dst (ptr u32 mut)) (start i64) (n i64)) -> i64)
(extern-leaf adsp_s_sh_aa_stop_step ((state i64) (rc i64) (phase i64)) -> i64)
(extern-leaf adsp_s_sh_aa_wait_rem ((t0 i64) (now i64) (timeout_ns i64) (iter i64)) -> i64)
(extern-leaf adsp_s_sh_slab_reusable ((slab i64) (bytes i64) (align i64) (need_b i64) (need_a i64)) -> i64)

;; Pack two unsigned 32-bit counts for the shared shim leaves.
(def- pack-u32 ((lo i64) (hi i64)) -> i64 (return (bit-or lo (shl hi 32))))

;; Turn an address from C into a typed pointer.
(def- as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Tell the next admitted callback that audio was lost.
(def- mark-gate-gap ((ctx (slice u8 mut))) -> void
  (atomic-fetch-or-u32! ctx (+ (offsetof aa_ctx gate) (offsetof gate_words word)) 4 :relaxed))

;; Check the stream against the channels that the kernel reported, then fill the zeroed context. dims is
;; the kernel's inputs, outputs and frame limit, then h_max, speaker channels, validity bus and rate.
;; Returns 0 and leaves the context alone when the configuration is refused.
(def- ctx-setup ((ctx (slice u8 mut)) (vt (slice u8) :borrowed) (dims (ptr u32) :borrowed) (slab c-ptr) (stats c-ptr)) -> i32
  (let ((ci i64 (ptr-load-u32 dims 0)) (co i64 (ptr-load-u32 dims 1)) (spk i64 (ptr-load-u32 dims 4))
        (has i64 (ptr-load-u32 dims 5)) (rate i64 (ptr-load-u32 dims 6)))
    (if (= (sh-core-cfg-ok ci co spk has rate) 0) (return 0))
    (let ((h i64 (ptr-load-u32 dims 3)) (mf i64 (ptr-load-u32 dims 2)))
      (return (if (= (sh-aa-ctx-init ctx vt (bit-or h (shl spk 32)) (bit-or ci (shl co 32))
                                     (bit-or has (shl rate 32)) slab mf stats) 0) 1 0)))))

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
;; admitted after a gap=4. Bit 0 of the answer stops the stream, and the callback then asks for teardown. Bit 1
;; renders num_frames, and bit 2 renders them through the interleaved kernel entry point, which takes a
;; kernel without a validity bus whose outputs are exactly the speaker channels. A held gate stops, and
;; a closed one silences a valid block and continues. An admitted error always leaves a gap, an empty
;; block puts its gap back, and missing capture on a validity bus marks the next callback as well.
;; Capture is usable when it's present and aligned to a sample. Without a bus, only the frame-0 gap is left to record.
(def- cb-admit ((ctx (slice u8 mut)) (st (slice u8 mut) :borrowed) (in c-ptr) (audio (ptr u32 mut)) (num_frames i32) (gate i32)) -> i32
  (if (< (len ctx) (sizeof aa_ctx)) (return 1))
  (if (= gate 3) (progn (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st (offsetof shim_stats callbacks_rejected_unready) 1 :relaxed)) (return 1)))
  (let* ((spk i64 (field-get aa_ctx speaker_chans ctx 0)) (has i64 (field-get aa_ctx has_validity_bus ctx 0)) (gap i64 (if (= gate 4) 1 0))
         (ve i64 (call-leaf adsp_s_sh_aa_validate_cb num_frames (field-get aa_ctx h_max ctx 0) (ptr-addr audio)))
         (act i64 (sh-aa-cb-gate st audio gate ve (bit-or (if (= ve 0) num_frames 0) (shl spk 32)))))
    (if (!= act 0) (return (if (= act 1) 1 0)))
    (if (!= ve 0)
      (progn
        (if (>= (len st) (sizeof shim_stats))
          (if (= ve 1) (atomic-xadd-u64! st (offsetof shim_stats callbacks_oversized) 1 :relaxed)
            (atomic-xadd-u64! st (offsetof shim_stats callbacks_bad_buffers) 1 :relaxed)))
        (call-leaf mark-gate-gap ctx)
        (return 1)))
    (if (= num_frames 0) (progn (if (!= gap 0) (call-leaf mark-gate-gap ctx)) (return 0)))
    (if (= has 0)
      (progn
        (field-put! aa_ctx last_frame0_gap ctx 0 gap)
        (if (and (!= gap 0) (>= (len st) (sizeof shim_stats))) (atomic-xadd-u64! st (offsetof shim_stats gap_frames_marked) 1 :relaxed))
        (return (if (= (field-get aa_ctx output_chans ctx 0) spk) 6 2))))
    (let ((cap_ok i64 (if (and (!= in 0) (= (bit-and in 3) 0)) 1 0)))
      (if (= cap_ok 0) (call-leaf mark-gate-gap ctx))
      (let-mv ((val (ptr u32 mut)) (_v i64)) (call-leaf as-u32 (field-at aa_ctx scratch ctx 0 1))
        (sh-core-val-prep ctx st val num_frames
          (bit-or 1 (bit-or (shl cap_ok 1) (shl gap 2))) (offsetof aa_ctx last_frame0_gap))))
    (return 2)))

;; Fill the kernel's channel tables for the chunk at frame off and return its length, which is what remains
;; capped by the kernel's own limit. An interleaved chunk uses entry 0 of each table: no input for an
;; output-only kernel, the capture offset when capture is usable, and the zero buffer otherwise.
(def- cb-chunk ((ctx (slice u8)) (in (ptr u32)) (audio c-ptr) (ins (ptr u64 mut) :borrowed) (outs (ptr u64 mut) :borrowed) (off u32) (frames u32)) -> u32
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
      (sh-aa-chunk-prep ctx ins outs planar in (bit-or off (shl n 32)) cap_ok))
    (return n)))

;; Finish a chunk: move planar output to the device block and count its frames. A kernel error is counted,
;; silences every speaker sample from this chunk on, marks a gap and returns 0 to end the callback.
(def- cb-chunk-end ((ctx (slice u8 mut)) (st (slice u8 mut) :borrowed) (audio (ptr u32 mut)) (rc i32) (off u32) (frames u32)) -> i32
  (if (< (len ctx) (sizeof aa_ctx)) (return 0))
  (let* ((limit i64 (field-get aa_ctx max_frames ctx 0)) (rem i64 (- frames off)) (n i64 (if (> rem limit) limit rem))
         (spk i64 (field-get aa_ctx speaker_chans ctx 0)))
    (if (!= rc 0)
      (progn
        (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st (offsetof shim_stats chunk_errors) 1 :relaxed))
        (call-leaf adsp_s_sh_zero_u32 audio (* off spk) (* rem spk))
        (call-leaf mark-gate-gap ctx)
        (return 0)))
    (if (or (!= (field-get aa_ctx has_validity_bus ctx 0) 0) (!= (field-get aa_ctx output_chans ctx 0) spk))
      (let-mv ((planar (ptr u32 mut)) (_p i64)) (call-leaf as-u32 (field-at aa_ctx scratch ctx 0 3))
        (call-leaf adsp_s_sh_interleave audio planar (bit-or spk (shl (field-get aa_ctx h_max ctx 0) 32)) (bit-or n (shl off 32)))))
    (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st (offsetof shim_stats frames_rendered) n :relaxed))
    (return 1)))

;; The hidden policy entry points. The callback calls the private forms, whose borrowed tables and
;; stats record may be its own stack storage.
(def adsp_s_aa_cb_admit ((ctx (slice u8 mut)) (st (slice u8 mut)) (in c-ptr) (audio (ptr u32 mut)) (num_frames i32) (gate i32)) -> i32
  (return (call-leaf cb-admit ctx st in audio num_frames gate)))
(def adsp_s_aa_cb_chunk ((ctx (slice u8)) (in (ptr u32)) (audio c-ptr) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (off u32) (frames u32)) -> u32
  (return (call-leaf cb-chunk ctx in audio ins outs off frames)))
(def adsp_s_aa_cb_chunk_end ((ctx (slice u8 mut)) (st (slice u8 mut)) (audio (ptr u32 mut)) (rc i32) (off u32) (frames u32)) -> i32
  (return (call-leaf cb-chunk-end ctx st audio rc off frames)))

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

;; The retired context is gone once the manager has destroyed it.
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

;; Check start arguments after the manager validates the kernel, returning
;; the argument error or whether a stream was already active.
(def adsp_s_aa_start_ready ((mgr (slice u8)) (vt_ok i32) (req_rate u32)) -> i32
  (if (or (< (len mgr) (sizeof aa_manager)) (= vt_ok 0) (= req_rate 0)) (return -2))
  (return (if (!= (field-get aa_manager active_ctx mgr 0) 0) 1 0)))

;; Settle the stream parameters after the platform open returned open_rc, adopt their sample rate into
;; the context and return it. 0 refuses a failed open or unusable parameters. A manager without an open
;; operation gets fallback parameters at the requested rate.
(def- negotiate ((mgr (slice u8)) (ctx (slice u8 mut)) (info (slice u8 mut) :borrowed) (open_rc i32) (req_rate u32)) -> u32
  (if (or (< (len mgr) (sizeof aa_manager)) (< (len ctx) (sizeof aa_ctx)) (< (len info) (sizeof stream_info))) (return 0))
  (let ((spk i64 (field-get aa_manager speaker_chans mgr 0)) (h_max i64 (field-get aa_manager h_max mgr 0)))
    (if (= (field-get platform_ops open_stream mgr (offsetof aa_manager ops)) 0)
      (sh-aa-default-info info (call-leaf pack-u32 req_rate spk) h_max)
      (if (or (!= open_rc 0) (= (sh-aa-stream-info-ok info spk h_max) 0)) (return 0))))
  (let ((rate i64 (field-get stream_info sample_rate info 0)))
    (field-put! aa_ctx sample_rate ctx 0 rate)
    (return rate)))

;; Adopt a reselected kernel, its slab and its own frame limit as one change.
(def- ctx-adopt ((ctx (slice u8 mut)) (vt (slice u8) :borrowed) (slab c-ptr) (max_frames u32)) -> void
  (if (or (< (len ctx) (sizeof aa_ctx)) (< (len vt) (sizeof kernel_vtable))) (return))
  (slice-memmove! ctx (offsetof aa_ctx vt) vt 0 (sizeof kernel_vtable))
  (field-put! aa_ctx slab ctx 0 slab) (field-put! aa_ctx max_frames ctx 0 max_frames))

;; Publish a started stream and count the restart only when one replaced another.
(def- mgr-publish ((mgr (slice u8 mut)) (info (slice u8) :borrowed) (ctx c-ptr) (stream c-ptr) (had_active i32)) -> void
  (if (or (< (len mgr) (sizeof aa_manager)) (< (len info) (sizeof stream_info))) (return))
  (slice-memmove! mgr (offsetof aa_manager last_info) info 0 (sizeof stream_info))
  (field-put! aa_manager active_ctx mgr 0 ctx) (field-put! aa_manager active_stream mgr 0 stream)
  (if (!= had_active 0) (atomic-xadd-u64! mgr (+ (offsetof aa_manager stats) (offsetof shim_stats restarts)) 1 :relaxed)))

;; Hidden policy entry points for the stack records above.
(def adsp_s_aa_ctx_setup ((ctx (slice u8 mut)) (vt (slice u8)) (slab c-ptr) (stats c-ptr) (dims (ptr u32))) -> i32
  (return (call-leaf ctx-setup ctx vt dims slab stats)))
(def adsp_s_aa_negotiate ((mgr (slice u8)) (ctx (slice u8 mut)) (info (slice u8 mut)) (open_rc i32) (req_rate u32)) -> u32
  (return (call-leaf negotiate mgr ctx info open_rc req_rate)))
(def adsp_s_aa_ctx_adopt ((ctx (slice u8 mut)) (vt (slice u8)) (slab c-ptr) (max_frames u32)) -> void
  (call-leaf ctx-adopt ctx vt slab max_frames))
(def adsp_s_aa_mgr_publish ((mgr (slice u8 mut)) (info (slice u8)) (ctx c-ptr) (stream c-ptr) (had_active i32)) -> void
  (call-leaf mgr-publish mgr info ctx stream had_active))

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
;; stop bit. The callback calls this after the gate exit, outside the gate.
(def adsp_s_aa_teardown_finish ((ctx (slice u8 mut)) (plan i32)) -> i32
  (let ((stop i64 (bit-and plan 1)))
    (if (and (>= (len ctx) (sizeof aa_ctx)) (!= stop 0)) (atomic-store-u32! ctx (offsetof aa_ctx teardown_req) 1 :release))
    (return stop)))

;;; The public core below names the same records with their callback types. Addresses that the core only
;;; stores or hands back are words, because a pointer loaded from a record could alias the buffers that
;;; go to the same callback. The byte records after them give the policy leaves their slices: a context
;;; or manager comes from the caller or from calloc, while a vtable or stream info may be the control
;;; thread's own stack storage.

;; struct adsp_event (24 B) and struct adsp_kernel_vtable (144 B) of the public headers. The channel
;; tables of process are the callback's stack storage, so a kernel may read them but can't keep them.
(struct-layout adsp_event (kind u16) (flags u16) (target u32) (when u32) (group u32) (value f64))
(struct-layout adsp_kernel_vtable
  (abi_version (c-fn () -> u32)) (layout_hash (c-fn () -> u64))
  (slab_bytes (c-fn () -> u32)) (slab_align (c-fn () -> u32)) (max_frames (c-fn () -> u32))
  (channels_in (c-fn () -> u32)) (channels_out (c-fn () -> u32))
  (latency_frames (c-fn () -> u32)) (ring_capacity (c-fn () -> u32))
  (init (c-fn ((slab u64) (sample_rate u32)) -> i32))
  (param_set (c-fn ((slab u64) (id u32) (value f64)) -> i32))
  (table_set (c-fn ((slab u64) (table_id u32) (data (ptr f32)) (n u32)) -> i32))
  (bank_set (c-fn ((slab u64) (bank_id u32) (coeffs (ptr f64)) (n u32)) -> i32))
  (prefault (c-fn ((slab u64)) -> i32))
  (position (c-fn ((slab u64) (pos (ptr u32 mut))) -> i32))
  (ring_push_n (c-fn ((slab u64) (evs (ptr adsp_event)) (n u32)) -> i32))
  (process (c-fn ((slab u64) (ins (ptr u64) :borrowed) (outs (ptr u64) :borrowed) (frames u32)) -> i32))
  (process_interleaved (c-fn ((slab u64) (in u64) (out u64) (frames u32)) -> i32)))

;; The gate, producer gate, telemetry and stream info of the public headers.
(struct-layout adsp_gate (word u32) (ready u32) (ever_opened u32))
(struct-layout adsp_producer_gate (word u32))
(struct-layout adsp_shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))
(struct-layout adsp_aa_stream_info
  (format i32) (sample_rate i32) (channel_count i32) (performance_mode i32) (sharing_mode i32)
  (frames_per_burst i32) (buffer_capacity i32) (buffer_size i32) (xrun_probe_result i32))

;; struct adsp_aa_ctx (264 B), with its optional test hook.
(struct-layout adsp_aa_ctx
  (gate adsp_gate) (teardown_req u32) (h_max u32) (speaker_chans u32) (input_chans u32)
  (output_chans u32) (has_validity_bus u32) (vt adsp_kernel_vtable) (slab u64) (max_frames u32)
  (sample_rate u32) (zero_in_buf u64) (validity_buf u64) (planar_in_buf u64) (planar_out_buf u64)
  (last_frame0_gap u32) (stats u64)
  (test_hook (c-fn ((ctx u64) (user u64) (stage u32)) -> void)) (test_hook_user u64))

;; struct adsp_aa_platform_ops (64 B). The platform fills the stream info and each out word during
;; the call and can't keep them.
(struct-layout adsp_aa_platform_ops
  (user u64)
  (open_stream (c-fn ((user u64) (ctx u64) (req_rate u32) (speaker_chans u32) (h_max u32)
                      (out_info (ptr adsp_aa_stream_info mut) :borrowed) (out_stream u64)) -> i32))
  (start_stream (c-fn ((user u64) (stream u64)) -> i32))
  (get_state (c-fn ((user u64) (stream u64)) -> i32))
  (request_stop (c-fn ((user u64) (stream u64)) -> i32))
  (wait_for_state_change (c-fn ((user u64) (stream u64) (input_state i32) (next_state (ptr i32 mut) :borrowed) (timeout_ns i64)) -> i32))
  (close_stream (c-fn ((user u64) (stream u64)) -> i32))
  (get_xrun_count (c-fn ((user u64) (stream u64)) -> i32)))

;; struct adsp_aa_manager (288 B).
(struct-layout adsp_aa_manager
  (ops adsp_aa_platform_ops) (prod_gate adsp_producer_gate) (stats adsp_shim_stats)
  (last_info adsp_aa_stream_info) (active_ctx u64) (active_stream u64) (retired_ctx u64) (slab u64)
  (slab_bytes u32) (slab_align u32) (slab_mlocked i32) (h_max u32) (speaker_chans u32)
  (has_validity_bus u32) (quiesce_timeout_ns u64) (stop_wait_timeout_ns u64) (failed i32))

;; Whole records as bytes, for the policy leaves above.
(struct-layout aa_ctx_bytes (b (array u8 264)))
(struct-layout aa_manager_bytes (b (array u8 288)))
(struct-layout aa_vtable_bytes (b (array u8 144)))
(struct-layout aa_info_bytes (b (array u8 36)))
(struct-layout aa_stats_bytes (b (array u8 96)))
(struct-layout aa_ops_bytes (b (array u8 64)))

;; Allocation, which only creation and destruction reach.
(extern-c c-calloc ((count u64) (size u64)) -> u64 "calloc")
(extern-c c-free ((p u64)) -> void "free")

;; The native gate: kernel checks, slabs, the clock, quiescence and telemetry extrema.
(extern-c vtable-ok ((vt (ptr adsp_kernel_vtable)) (h_max u32)) -> i32 "adsp_validate_kernel_vtable")
(extern-c slab-alloc ((bytes u32) (align u32) (mlocked (ptr i32 mut))) -> u64 "adsp_slab_alloc")
(extern-c slab-free ((slab u64) (bytes u32) (mlocked i32)) -> void "adsp_slab_free")
(extern-c monotonic-ns () -> u64 "adsp_monotonic_ns")
(extern-c gate-close ((g (ptr adsp_gate mut)) (timeout_ns u64)) -> i32 "adsp_gate_close_and_wait")
(extern-c producer-init ((pg (ptr adsp_producer_gate mut))) -> void "adsp_producer_gate_init")
(extern-c producer-pause ((pg (ptr adsp_producer_gate mut)) (timeout_ns u64)) -> i32 "adsp_producer_pause_and_wait")
(extern-c producer-resume ((pg (ptr adsp_producer_gate mut))) -> void "adsp_producer_resume")
(extern-c stats-init ((st (ptr adsp_shim_stats mut))) -> void "adsp_shim_stats_init")
(extern-c stats-record ((st u64) (frames u32)) -> void "adsp_shim_stats_record_frames")

;; Copy a kernel's 18 entry points by address. A selected kernel replaces the active copy as a
;; whole, so no call can see half of each kernel.
(def- copy-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- copy-vtable-a ((dst i64) (src i64)) -> void
  (let-mv ((d (ptr u64 mut)) (v (ptr u64 mut))) (call-leaf copy-words dst src)
    (let ((i i64 0))
      (while (< i 18)
        (ptr-put-u64! d i (ptr-load-u64 v i))
        (set! i (+ i 1))))))

;; Write a vtable's words for a policy leaf. The active table can be stack storage, whose address may
;; not escape, so the words go across instead of the address.
(def- vtable-words ((dst (ptr aa_vtable_bytes mut) :borrowed) (src (ptr adsp_kernel_vtable) :borrowed)) -> void
  (field-slice b aa_vtable_bytes b dst)
  (put-u64! b 0 (ptr-addr (field-get adsp_kernel_vtable abi_version src)))
  (put-u64! b 8 (ptr-addr (field-get adsp_kernel_vtable layout_hash src)))
  (put-u64! b 16 (ptr-addr (field-get adsp_kernel_vtable slab_bytes src)))
  (put-u64! b 24 (ptr-addr (field-get adsp_kernel_vtable slab_align src)))
  (put-u64! b 32 (ptr-addr (field-get adsp_kernel_vtable max_frames src)))
  (put-u64! b 40 (ptr-addr (field-get adsp_kernel_vtable channels_in src)))
  (put-u64! b 48 (ptr-addr (field-get adsp_kernel_vtable channels_out src)))
  (put-u64! b 56 (ptr-addr (field-get adsp_kernel_vtable latency_frames src)))
  (put-u64! b 64 (ptr-addr (field-get adsp_kernel_vtable ring_capacity src)))
  (put-u64! b 72 (ptr-addr (field-get adsp_kernel_vtable init src)))
  (put-u64! b 80 (ptr-addr (field-get adsp_kernel_vtable param_set src)))
  (put-u64! b 88 (ptr-addr (field-get adsp_kernel_vtable table_set src)))
  (put-u64! b 96 (ptr-addr (field-get adsp_kernel_vtable bank_set src)))
  (put-u64! b 104 (ptr-addr (field-get adsp_kernel_vtable prefault src)))
  (put-u64! b 112 (ptr-addr (field-get adsp_kernel_vtable position src)))
  (put-u64! b 120 (ptr-addr (field-get adsp_kernel_vtable ring_push_n src)))
  (put-u64! b 128 (ptr-addr (field-get adsp_kernel_vtable process src)))
  (put-u64! b 136 (ptr-addr (field-get adsp_kernel_vtable process_interleaved src))))

;; Policy leaves over a context address, with the slice each one takes. A context without stats
;; gives admission and chunk ends a zero-length slice, exactly as the old shell did. That slice starts
;; at the context, which is never null; the slab belongs to whoever holds the gate and can still be null.
(def- setup-b ((c (ptr aa_ctx_bytes mut)) (v (ptr aa_vtable_bytes mut) :borrowed) (slab c-ptr) (stats c-ptr)
               (dims (ptr u32) :borrowed)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (field-slice vt aa_vtable_bytes b v)
  (return (call-leaf ctx-setup ctx vt dims slab stats)))
(def- setup-a ((a c-ptr) (v (ptr aa_vtable_bytes mut) :borrowed) (slab c-ptr) (stats c-ptr) (dims (ptr u32) :borrowed)) -> i64
  (return (call-leaf setup-b (ptr-cast a (ptr aa_ctx_bytes mut)) v slab stats dims)))
(def- buf-samples-b ((c (ptr aa_ctx_bytes mut)) (i i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (return (call-leaf adsp_s_aa_ctx_buf_samples ctx i)))
(def- buf-samples-a ((a c-ptr) (i i64)) -> i64 (return (call-leaf buf-samples-b (ptr-cast a (ptr aa_ctx_bytes mut)) i)))
(def- buf-swap-b ((c (ptr aa_ctx_bytes mut)) (i i64) (addr i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (return (call-leaf adsp_s_aa_ctx_buf_swap ctx i addr)))
(def- buf-swap-a ((a c-ptr) (i i64) (addr i64)) -> i64 (return (call-leaf buf-swap-b (ptr-cast a (ptr aa_ctx_bytes mut)) i addr)))
(def- admit-b ((c (ptr aa_ctx_bytes mut)) (s (ptr aa_stats_bytes mut) :borrowed) (in c-ptr) (audio i64) (n i64) (gate i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (field-slice st aa_stats_bytes b s)
  (let-mv ((data (ptr u32 mut)) (_n i64)) (call-leaf as-u32 audio)
    (return (call-leaf cb-admit ctx st in data n gate))))
(def- admit-0 ((c (ptr aa_ctx_bytes mut)) (s (ptr aa_stats_bytes mut) :borrowed) (in c-ptr) (audio i64) (n i64) (gate i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (field-slice st aa_stats_bytes b s) (slice-sub empty st 0 0)
  (let-mv ((data (ptr u32 mut)) (_n i64)) (call-leaf as-u32 audio)
    (return (call-leaf cb-admit ctx empty in data n gate))))
(def- admit-0a ((a c-ptr) (e c-ptr) (in c-ptr) (audio i64) (n i64) (gate i64)) -> i64
  (return (call-leaf admit-0 (ptr-cast a (ptr aa_ctx_bytes mut)) (ptr-cast e (ptr aa_stats_bytes mut)) in audio n gate)))
(def- admit-a ((a c-ptr) (s c-ptr) (in c-ptr) (audio i64) (n i64) (gate i64)) -> i64
  (if (= s 0) (return (call-leaf admit-0a a a in audio n gate)))
  (return (call-leaf admit-b (ptr-cast a (ptr aa_ctx_bytes mut)) (ptr-cast s (ptr aa_stats_bytes mut)) in audio n gate)))
(def- chunk-b ((c (ptr aa_ctx_bytes mut)) (in i64) (audio c-ptr) (ins (ptr u64 mut) :borrowed)
               (outs (ptr u64 mut) :borrowed) (off i64) (frames i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c)
  (let-mv ((cap (ptr u32 mut)) (_n i64)) (call-leaf as-u32 in)
    (return (call-leaf cb-chunk ctx cap audio ins outs off frames))))
(def- chunk-a ((a c-ptr) (in i64) (audio c-ptr) (ins (ptr u64 mut) :borrowed) (outs (ptr u64 mut) :borrowed)
               (off i64) (frames i64)) -> i64
  (return (call-leaf chunk-b (ptr-cast a (ptr aa_ctx_bytes mut)) in audio ins outs off frames)))
(def- chunk-end-b ((c (ptr aa_ctx_bytes mut)) (s (ptr aa_stats_bytes mut) :borrowed) (audio i64) (rc i64) (off i64) (frames i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (field-slice st aa_stats_bytes b s)
  (let-mv ((data (ptr u32 mut)) (_n i64)) (call-leaf as-u32 audio)
    (return (call-leaf cb-chunk-end ctx st data rc off frames))))
(def- chunk-end-0 ((c (ptr aa_ctx_bytes mut)) (s (ptr aa_stats_bytes mut) :borrowed) (audio i64) (rc i64) (off i64) (frames i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (field-slice st aa_stats_bytes b s) (slice-sub empty st 0 0)
  (let-mv ((data (ptr u32 mut)) (_n i64)) (call-leaf as-u32 audio)
    (return (call-leaf cb-chunk-end ctx empty data rc off frames))))
(def- chunk-end-0a ((a c-ptr) (e c-ptr) (audio i64) (rc i64) (off i64) (frames i64)) -> i64
  (return (call-leaf chunk-end-0 (ptr-cast a (ptr aa_ctx_bytes mut)) (ptr-cast e (ptr aa_stats_bytes mut)) audio rc off frames)))
(def- chunk-end-a ((a c-ptr) (s c-ptr) (audio i64) (rc i64) (off i64) (frames i64)) -> i64
  (if (= s 0) (return (call-leaf chunk-end-0a a a audio rc off frames)))
  (return (call-leaf chunk-end-b (ptr-cast a (ptr aa_ctx_bytes mut)) (ptr-cast s (ptr aa_stats_bytes mut)) audio rc off frames)))

(def- teardown-req-b ((c (ptr aa_ctx_bytes mut))) -> i64
  (field-slice ctx aa_ctx_bytes b c) (return (call-leaf adsp_s_aa_teardown_requested ctx)))
(def- teardown-req-a ((a c-ptr)) -> i64 (return (call-leaf teardown-req-b (ptr-cast a (ptr aa_ctx_bytes mut)))))
(def- teardown-finish-b ((c (ptr aa_ctx_bytes mut)) (plan i64)) -> i64
  (field-slice ctx aa_ctx_bytes b c) (return (call-leaf adsp_s_aa_teardown_finish ctx plan)))
(def- teardown-finish-a ((a c-ptr) (plan i64)) -> i64
  (return (call-leaf teardown-finish-b (ptr-cast a (ptr aa_ctx_bytes mut)) plan)))

;; Policy leaves over a manager address. Each wrapper keeps just the arguments its leaf decides from.
(def- mgr-init-b ((m (ptr aa_manager_bytes mut)) (o (ptr aa_ops_bytes mut) :borrowed) (h_spk i64) (has i64) (q i64) (w i64)) -> void
  (field-slice mgr aa_manager_bytes b m) (field-slice ops aa_ops_bytes b o) (sh-aa-mgr-init mgr ops h_spk has q w))
(def- mgr-init-a ((a c-ptr) (o (ptr aa_ops_bytes mut) :borrowed) (h_spk i64) (has i64) (q i64) (w i64)) -> void
  (call-leaf mgr-init-b (ptr-cast a (ptr aa_manager_bytes mut)) o h_spk has q w))
(def- mgr-init-ops ((a c-ptr) (o c-ptr) (h_spk i64) (has i64) (q i64) (w i64)) -> void
  (call-leaf mgr-init-a a (ptr-cast o (ptr aa_ops_bytes mut)) h_spk has q w))
(def- stop-begin-b ((m (ptr aa_manager_bytes mut)) (stream c-ptr)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_stop_begin mgr stream)))
(def- stop-begin-a ((a c-ptr) (stream c-ptr)) -> i64 (return (call-leaf stop-begin-b (ptr-cast a (ptr aa_manager_bytes mut)) stream)))
(def- wait-next-b ((m (ptr aa_manager_bytes mut)) (state i64) (rc i64) (t0 i64) (now i64) (iter i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_wait_next mgr state rc t0 now iter)))
(def- wait-next-a ((a c-ptr) (state i64) (rc i64) (t0 i64) (now i64) (iter i64)) -> i64
  (return (call-leaf wait-next-b (ptr-cast a (ptr aa_manager_bytes mut)) state rc t0 now iter)))
(def- retire-b ((m (ptr aa_manager_bytes mut))) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_retire_active mgr)))
(def- retire-a ((a c-ptr)) -> i64 (return (call-leaf retire-b (ptr-cast a (ptr aa_manager_bytes mut)))))
(def- fail-b ((m (ptr aa_manager_bytes mut)) (rc i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_mgr_fail mgr rc)))
(def- fail-a ((a c-ptr) (rc i64)) -> i64 (return (call-leaf fail-b (ptr-cast a (ptr aa_manager_bytes mut)) rc)))
(def- clear-retired-b ((m (ptr aa_manager_bytes mut))) -> void
  (field-slice mgr aa_manager_bytes b m) (call-leaf adsp_s_aa_clear_retired mgr))
(def- clear-retired-a ((a c-ptr)) -> void (call-leaf clear-retired-b (ptr-cast a (ptr aa_manager_bytes mut))))
(def- abort-plan-b ((m (ptr aa_manager_bytes mut)) (stream c-ptr) (unstarted i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_abort_plan mgr stream unstarted)))
(def- abort-plan-a ((a c-ptr) (stream c-ptr) (unstarted i64)) -> i64
  (return (call-leaf abort-plan-b (ptr-cast a (ptr aa_manager_bytes mut)) stream unstarted)))
(def- abort-finish-b ((m (ptr aa_manager_bytes mut)) (ctx c-ptr) (rc i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_abort_finish mgr ctx rc)))
(def- abort-finish-a ((a c-ptr) (ctx c-ptr) (rc i64)) -> i64
  (return (call-leaf abort-finish-b (ptr-cast a (ptr aa_manager_bytes mut)) ctx rc)))
(def- slab-plan-b ((m (ptr aa_manager_bytes mut)) (bytes i64) (align i64) (preserve i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_slab_plan mgr bytes align preserve)))
(def- slab-plan-a ((a c-ptr) (bytes i64) (align i64) (preserve i64)) -> i64
  (return (call-leaf slab-plan-b (ptr-cast a (ptr aa_manager_bytes mut)) bytes align preserve)))
(def- slab-store-b ((m (ptr aa_manager_bytes mut)) (slab c-ptr) (bytes i64) (align i64) (locked i64)) -> void
  (field-slice mgr aa_manager_bytes b m) (call-leaf adsp_s_aa_slab_store mgr slab bytes align locked))
(def- slab-store-a ((a c-ptr) (slab c-ptr) (bytes i64) (align i64) (locked i64)) -> void
  (call-leaf slab-store-b (ptr-cast a (ptr aa_manager_bytes mut)) slab bytes align locked))
(def- failed-b ((m (ptr aa_manager_bytes mut))) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_mgr_failed mgr)))
(def- failed-a ((a c-ptr)) -> i64 (return (call-leaf failed-b (ptr-cast a (ptr aa_manager_bytes mut)))))
(def- start-ready-b ((m (ptr aa_manager_bytes mut)) (ok i64) (rate i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_start_ready mgr ok rate)))
(def- start-ready-a ((a c-ptr) (ok i64) (rate i64)) -> i64
  (return (call-leaf start-ready-b (ptr-cast a (ptr aa_manager_bytes mut)) ok rate)))
(def- live-b ((m (ptr aa_manager_bytes mut))) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_mgr_live mgr)))
(def- live-a ((a c-ptr)) -> i64 (return (call-leaf live-b (ptr-cast a (ptr aa_manager_bytes mut)))))
(def- can-free-b ((m (ptr aa_manager_bytes mut))) -> i64
  (field-slice mgr aa_manager_bytes b m) (return (call-leaf adsp_s_aa_can_free_slab mgr)))
(def- can-free-a ((a c-ptr)) -> i64 (return (call-leaf can-free-b (ptr-cast a (ptr aa_manager_bytes mut)))))
(def- negotiate-b ((m (ptr aa_manager_bytes mut)) (c (ptr aa_ctx_bytes mut)) (i (ptr aa_info_bytes mut) :borrowed)
                   (rc i64) (rate i64)) -> i64
  (field-slice mgr aa_manager_bytes b m) (field-slice ctx aa_ctx_bytes b c) (field-slice info aa_info_bytes b i)
  (return (call-leaf negotiate mgr ctx info rc rate)))
(def- negotiate-a ((a c-ptr) (c c-ptr) (i (ptr aa_info_bytes mut) :borrowed) (rc i64) (rate i64)) -> i64
  (return (call-leaf negotiate-b (ptr-cast a (ptr aa_manager_bytes mut)) (ptr-cast c (ptr aa_ctx_bytes mut)) i rc rate)))
(def- adopt-b ((c (ptr aa_ctx_bytes mut)) (v (ptr aa_vtable_bytes mut) :borrowed) (slab c-ptr) (limit i64)) -> void
  (field-slice ctx aa_ctx_bytes b c) (field-slice vt aa_vtable_bytes b v)
  (call-leaf ctx-adopt ctx vt slab limit))
(def- adopt-a ((a c-ptr) (v (ptr aa_vtable_bytes mut) :borrowed) (slab c-ptr) (limit i64)) -> void
  (call-leaf adopt-b (ptr-cast a (ptr aa_ctx_bytes mut)) v slab limit))
(def- adopt-addr ((a c-ptr) (v c-ptr) (slab c-ptr) (limit i64)) -> void
  (call-leaf adopt-a a (ptr-cast v (ptr aa_vtable_bytes mut)) slab limit))
(def- publish-b ((m (ptr aa_manager_bytes mut)) (i (ptr aa_info_bytes mut) :borrowed) (ctx c-ptr) (stream c-ptr) (had i64)) -> void
  (field-slice mgr aa_manager_bytes b m) (field-slice info aa_info_bytes b i)
  (call-leaf mgr-publish mgr info ctx stream had))
(def- publish-a ((a c-ptr) (i (ptr aa_info_bytes mut) :borrowed) (ctx c-ptr) (stream c-ptr) (had i64)) -> void
  (call-leaf publish-b (ptr-cast a (ptr aa_manager_bytes mut)) i ctx stream had))

;; Free a context by address, taking back each scratch buffer the policy leaf recorded.
(def- destroy-a ((a c-ptr)) -> void
  (if (= a 0) (return))
  (let ((i i64 0))
    (while (< i 4)
      (c-free (call-leaf buf-swap-a a i 0))
      (set! i (+ i 1))))
  (c-free a))

;; Create a closed, unready context and its four scratch buffers. The kernel is checked before the slab,
;; and a refused shape or a failed allocation frees everything this call allocated.
(def- ctx-create ((vt (ptr adsp_kernel_vtable) :borrowed) (ok i64) (slab c-ptr) (sample_rate u32) (h_max u32)
                         (speaker_chans u32) (has_validity_bus u32) (stats i64)) -> (ptr adsp_aa_ctx mut)
  (if (or (ptr-null? vt) (= ok 0) (= slab 0)) (return (null-ptr (ptr adsp_aa_ctx mut))))
  (alloca-fixed dims (array u64 4)
    (alloca-fixed words aa_vtable_bytes
      (let* ((ci i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
             (co i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt)))
             (mf i64 (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt))))
        (ptr-put-u64! dims 0 (call-leaf pack-u32 ci co))
        (ptr-put-u64! dims 1 (call-leaf pack-u32 mf h_max))
        (ptr-put-u64! dims 2 (call-leaf pack-u32 speaker_chans has_validity_bus))
        (ptr-put-u64! dims 3 sample_rate))
      (call-leaf vtable-words words vt)
      (let* ((ctx i64 (c-calloc 1 (sizeof adsp_aa_ctx)))
             (good i64 (if (= ctx 0) 0 (call-leaf setup-a ctx words slab stats (ptr-cast (ptr-cast dims c-ptr) (ptr u32))))) (i i64 0))
        (while (and (!= good 0) (< i 4))
          (let ((buf i64 (c-calloc (call-leaf buf-samples-a ctx i) 4)))
            (call-leaf buf-swap-a ctx i buf)
            (set! good (if (= buf 0) 0 1))
            (set! i (+ i 1))))
        (if (= good 0)
          (progn (call-leaf destroy-a ctx) (return (null-ptr (ptr adsp_aa_ctx mut)))))
        (return (call-leaf ctx-typed ctx))))))

;; Create a context over a caller's kernel table.
(def adsp_aa_ctx_create ((vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32) (h_max u32)
                         (speaker_chans u32) (has_validity_bus u32) (stats (ptr adsp_shim_stats mut))) -> (ptr adsp_aa_ctx mut)
  (attrs (visibility default))
  (return (call-leaf ctx-create vt (if (ptr-null? vt) 0 (vtable-ok vt h_max)) slab sample_rate h_max speaker_chans has_validity_bus (ptr-addr stats))))

;; View a context address as the public record. Callers have already refused null.
(def- ctx-typed ((a c-ptr)) -> (ptr adsp_aa_ctx mut) (return (ptr-cast a (ptr adsp_aa_ctx mut))))

;; Destroy a quiescent, closed context. Null is fine.
(def adsp_aa_ctx_destroy ((ctx (ptr adsp_aa_ctx mut))) -> void
  (attrs (visibility default))
  (call-leaf destroy-a (ptr-addr ctx)))

;; Whether a callback or the error callback asked for teardown, read with acquire.
(def adsp_aa_ctx_teardown_requested ((ctx (ptr adsp_aa_ctx))) -> i32
  (attrs (visibility default))
  (if (ptr-null? ctx) (return 0))
  (return (call-leaf teardown-req-a (ptr-addr ctx))))

;; Ask for teardown from the error callback, with release. A stop plan latches the same word the
;; latch leaf does, and the control thread closes the handle.
(def adsp_aa_error_callback ((ctx (ptr adsp_aa_ctx mut)) (error_code i32)) -> void
  (attrs (visibility default))
  (if (not (ptr-null? ctx)) (call-leaf teardown-finish-a (ptr-addr ctx) 1)))

;; Validator and zero-fill for C++ hosts, whose inline code can't name the hidden leaves.
(def adsp_aa_validate_cb ((num_frames i32) (h_max u32) (audio_data c-ptr)) -> i32
  (attrs (visibility default))
  (return (call-leaf adsp_s_sh_aa_validate_cb num_frames h_max audio_data)))
(def adsp_aa_zero_u32 ((dst (ptr u32 mut)) (start i64) (count i64)) -> void
  (attrs (visibility default))
  (call-leaf adsp_s_sh_zero_u32 dst start count))

;; Enter a ready gate, returning 0 admitted, 4 admitted after a gap, 1 held or 2 closed. Admission
;; swaps the whole word to BUSY with acquire, which is how the callback takes the gap it reports. A
;; busy gate without a close request or a gap gets a relaxed gap mark for its owner. Every failed swap
;; retries from the word it saw, so a callback that finds the owner gone is admitted instead of lost.
(def- gate-enter ((ctx (ptr adsp_aa_ctx mut))) -> i64
  (let* ((ready (ptr u32 mut) (ptr-field adsp_gate ready (ptr-field adsp_aa_ctx gate ctx)))
         (w (ptr u32 mut) (ptr-field adsp_gate word (ptr-field adsp_aa_ctx gate ctx))))
    (if (= (atomic-load-u32 ready 0 :acquire) 0) (return 3))
    (let ((cur i64 (atomic-load-u32 w 0 :relaxed)))
      (while (= 0 0)
        (cond
          ((!= (bit-and cur 1) 0)
           (if (= (bit-and cur 6) 0)
             (let ((prev i64 (atomic-cas-u32! w 0 cur (bit-or cur 4) :relaxed)))
               (if (!= prev cur) (progn (set! cur prev) (continue)))))
           (return 1))
          ((!= (bit-and cur 2) 0) (return 2))
          (t (let ((prev i64 (atomic-cas-u32! w 0 cur 1 :acquire)))
               (if (= prev cur) (return (bit-and cur 4)))
               (set! cur prev))))))
    (return 1)))

;; Run the optional test hook at one stage of an admitted or rejected callback.
(def- run-hook ((ctx (ptr adsp_aa_ctx mut)) (stage i64)) -> void
  (let ((h (c-fn ((ctx u64) (user u64) (stage u32)) -> void) (field-get adsp_aa_ctx test_hook ctx)))
    (if (not (ptr-null? h)) (call-fn-ptr h (ptr-addr ctx) (field-get adsp_aa_ctx test_hook_user ctx) stage))))

;; Render one interleaved chunk from the first entry of each table.
(def- run-direct ((ctx (ptr adsp_aa_ctx mut)) (in i64) (out i64) (chunk i64)) -> i64
  (return (call-fn-ptr (field-get adsp_kernel_vtable process_interleaved (ptr-field adsp_aa_ctx vt ctx))
                       (field-get adsp_aa_ctx slab ctx) in out chunk)))

;; One callback over the context's stats record, or no record at all. The channel tables live beside it on the stack, so the callback allocates nothing
;; and needs no room past the public context. Admission decides every counter and silence; this part
;; keeps only the gate, the hooks and the kernel calls in their order.
(def- callback-body ((ctx (ptr adsp_aa_ctx mut)) (st i64)
                     (in c-ptr) (audio c-ptr) (n i64) (gate i64)) -> i64
  (let* ((plan i64 (call-leaf admit-a (ptr-addr ctx) st in audio n gate))
         (disp i64 (call-leaf adsp_s_aa_cb_dispatch plan n)))
    (cond
      ((or (= gate 0) (= gate 4))
       (call-leaf run-hook ctx 1)
       (let ((frames i64 (shr disp 1)))
         (if (!= frames 0) (stats-record (field-get adsp_aa_ctx stats ctx) frames))
         (alloca-fixed ins (array u64 32)
           (alloca-fixed outs (array u64 32)
             (let ((off i64 0))
               (while (< off frames)
                 (let* ((chunk i64 (call-leaf chunk-a (ptr-addr ctx) in audio ins outs off frames))
                        (rc i64 (if (!= (bit-and disp 1) 0)
                               (call-leaf run-direct ctx (ptr-load-u64 ins 0) (ptr-load-u64 outs 0) chunk)
                               (if (= (field-get adsp_aa_ctx input_chans ctx) 0)
                                 (call-fn-ptr (field-get adsp_kernel_vtable process (ptr-field adsp_aa_ctx vt ctx)) (field-get adsp_aa_ctx slab ctx) (null-ptr (ptr u64)) outs chunk)
                                 (call-fn-ptr (field-get adsp_kernel_vtable process (ptr-field adsp_aa_ctx vt ctx)) (field-get adsp_aa_ctx slab ctx) ins outs chunk)))))
                   (if (= (call-leaf chunk-end-a (ptr-addr ctx) st audio rc off frames) 0) (break))
                   (set! off (+ off chunk))))))))
       (call-leaf run-hook ctx 2)
       (let ((w (ptr u32 mut) (ptr-field adsp_gate word (ptr-field adsp_aa_ctx gate ctx))))
         (atomic-fetch-and-u32! w 0 (bit-not 1) :release)))
      ((!= gate 3) (call-leaf run-hook ctx 3)))
    (return (call-leaf teardown-finish-a (ptr-addr ctx) plan))))

;; The real-time data callback, with optional interleaved capture. It reads readiness first, enters
;; the gate only when the context is ready, and asks for teardown after leaving it. A host running
;; under the RT interposer enters that scope first, because a leaf can't make the call conditional.
(def adsp_aa_data_callback_ex ((ctx (ptr adsp_aa_ctx mut)) (in_inter_opt c-ptr) (audio_data c-ptr) (num_frames i32)) -> i32
  (attrs (visibility default))
  (if (ptr-null? ctx) (return 1))
  (let* ((n i64 num_frames) (gate i64 (call-leaf gate-enter ctx)) (st i64 (field-get adsp_aa_ctx stats ctx)))
    (return (call-leaf callback-body ctx st in_inter_opt audio_data n gate))))

;; The output-only data callback.
(def adsp_aa_data_callback ((ctx (ptr adsp_aa_ctx mut)) (audio_data c-ptr) (num_frames i32)) -> i32
  (attrs (visibility default))
  (return (call-leaf adsp_aa_data_callback_ex ctx 0 audio_data num_frames)))

;; Initialize a manager: the policy leaf zeroes it, copies the platform table and applies the defaults,
;; then the producer gate and the telemetry get their own first values. No platform table is a zeroed
;; stack table, which copies the same zeros the manager already holds.
(def adsp_aa_manager_init ((mgr (ptr adsp_aa_manager mut)) (ops (ptr adsp_aa_platform_ops))
                           (h_max u32) (speaker_chans u32) (has_validity_bus u32)
                           (quiesce_timeout_ns u64) (stop_wait_timeout_ns u64)) -> void
  (attrs (visibility default))
  (if (ptr-null? mgr) (return))
  (let ((packed i64 (call-leaf pack-u32 h_max speaker_chans)))
    (if (ptr-null? ops)
      (alloca-fixed none aa_ops_bytes
        (call-leaf mgr-init-a (ptr-addr mgr) none packed has_validity_bus quiesce_timeout_ns stop_wait_timeout_ns))
      (call-leaf mgr-init-ops (ptr-addr mgr) (ptr-addr ops) packed has_validity_bus quiesce_timeout_ns stop_wait_timeout_ns)))
  (producer-init (ptr-field adsp_aa_manager prod_gate mgr))
  (stats-init (ptr-field adsp_aa_manager stats mgr)))

;; Stop a stream, wait for it within the manager's bound, and close it. The policy leaves decide each
;; step from the state and the previous result; the clock starts before the first state read of the
;; wait, and each wait gets the time that is left. Returns 0, -11, -12, -13 or -14.
(def- stop-wait-close ((mgr (ptr adsp_aa_manager mut)) (stream i64)) -> i64
  (let* ((begin i64 (call-leaf stop-begin-a (ptr-addr mgr) stream))
         (ops (ptr adsp_aa_platform_ops) (ptr-field adsp_aa_manager ops mgr))
         (user i64 (field-get adsp_aa_platform_ops user ops)))
    (if (= begin 0) (return 0))
    (if (= begin 2)
      (let* ((cur i32 (call-fn-ptr (field-get adsp_aa_platform_ops get_state ops) user stream)) (wr i64 0)
             (step i64 (call-leaf adsp_s_sh_aa_stop_step cur 0 0)))
        (if (= step 2)
          (let ((sr i64 (call-fn-ptr (field-get adsp_aa_platform_ops request_stop ops) user stream)))
            (if (= sr -895) (set! cur (call-fn-ptr (field-get adsp_aa_platform_ops get_state ops) user stream)))
            (set! step (call-leaf adsp_s_sh_aa_stop_step cur sr 1))))
        (if (= step 1)
          (let ((t0 i64 (monotonic-ns)) (i i64 0))
            (set! cur (call-fn-ptr (field-get adsp_aa_platform_ops get_state ops) user stream))
            (set! step (call-leaf wait-next-a (ptr-addr mgr) cur wr t0 (monotonic-ns) i))
            (while (> step 0)
              (set! wr (call-fn-ptr (field-get adsp_aa_platform_ops wait_for_state_change ops) user stream cur (slot-addr cur) step))
              (set! i (+ i 1))
              (set! step (call-leaf wait-next-a (ptr-addr mgr) cur wr t0 (monotonic-ns) i)))))
        (if (< step 0) (return step))))
    (let ((close (c-fn ((user u64) (stream u64)) -> i32) (field-get adsp_aa_platform_ops close_stream ops)))
      (return (if (and (not (ptr-null? close)) (!= (call-fn-ptr close user stream) 0)) -14 0)))))

;; Close and wait for a context's gate by address.
(def- gate-close-a ((a c-ptr) (timeout i64)) -> i64
  (return (gate-close (ptr-field adsp_aa_ctx gate (ptr-cast a (ptr adsp_aa_ctx mut))) timeout)))

;; Retire the active stream, wait for its callback, then stop and close it. A callback that stays busy
;; or a stream that won't close latches the failure and keeps the retired context alive.
(def- teardown-active ((mgr (ptr adsp_aa_manager mut))) -> i64
  (let ((old-ctx i64 (field-get adsp_aa_manager active_ctx mgr))
        (old-stream i64 (field-get adsp_aa_manager active_stream mgr)))
    (if (= (call-leaf retire-a (ptr-addr mgr)) 0) (return 0))
    (if (= (call-leaf gate-close-a old-ctx (field-get adsp_aa_manager quiesce_timeout_ns mgr)) 0)
      (return (call-leaf fail-a (ptr-addr mgr) -10)))
    (let ((rc i64 (call-leaf stop-wait-close mgr old-stream)))
      (if (!= rc 0) (return (call-leaf fail-a (ptr-addr mgr) rc))))
    (call-leaf destroy-a (field-get adsp_aa_manager retired_ctx mgr))
    (call-leaf clear-retired-a (ptr-addr mgr))
    (return 0)))

;; Unwind a new stream that failed a later start step, keeping its context when the close failed.
(def- abort-rc ((mgr (ptr adsp_aa_manager mut)) (stream i64) (ctx i64) (unstarted i64) (rc i64)) -> i64
  (let* ((plan i64 (call-leaf abort-plan-a (ptr-addr mgr) stream unstarted))
         (ops (ptr adsp_aa_platform_ops) (ptr-field adsp_aa_manager ops mgr)) (crc i64 0))
    (cond
      ((= plan 1) (set! crc (call-fn-ptr (field-get adsp_aa_platform_ops close_stream ops)
                                         (field-get adsp_aa_platform_ops user ops) stream)))
      ((= plan 2) (set! crc (call-leaf stop-wait-close mgr stream))))
    (let ((act i64 (call-leaf abort-finish-a (ptr-addr mgr) ctx crc)))
      (if (!= (bit-and act 1) 0) (call-leaf destroy-a ctx))
      (if (!= (bit-and act 2) 0) (producer-resume (ptr-field adsp_aa_manager prod_gate mgr))))
    (return rc)))

;; Release the slab and clear its record together.
(def- slab-release ((mgr (ptr adsp_aa_manager mut))) -> void
  (slab-free (field-get adsp_aa_manager slab mgr) (field-get adsp_aa_manager slab_bytes mgr)
             (field-get adsp_aa_manager slab_mlocked mgr))
  (call-leaf slab-store-a (ptr-addr mgr) 0 0 0 0))

;; Give the manager a slab that fits the kernel. A preserved slab stays until its replacement exists,
;; because the context that was built over it is still the one a failure would keep.
(def- ensure-slab ((mgr (ptr adsp_aa_manager mut)) (va i64) (preserve i64)) -> i64
  (let ((vt (ptr adsp_kernel_vtable mut) (call-leaf vt-typed va)))
  (let* ((nb i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_bytes vt)))
         (na i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_align vt)))
         (plan i64 (call-leaf slab-plan-a (ptr-addr mgr) nb na preserve)) (locked i32 0))
    (if (= plan 0) (return 0))
    (if (= plan 2) (call-leaf slab-release mgr))
    (let ((ns i64 (slab-alloc nb na (slot-addr locked))))
      (if (= ns 0) (return -1))
      (if (= plan 3)
        (slab-free (field-get adsp_aa_manager slab mgr) (field-get adsp_aa_manager slab_bytes mgr)
                   (field-get adsp_aa_manager slab_mlocked mgr)))
      (call-leaf slab-store-a (ptr-addr mgr) ns nb na locked)
      (return 0)))))

;; Publish a context's metadata, and later open its fresh gate with a gap. Both stores release, and a
;; gate that was opened before is never reopened.
(def- gate-publish ((ctx (ptr adsp_aa_ctx mut))) -> void
  (let ((r (ptr u32 mut) (ptr-field adsp_gate ready (ptr-field adsp_aa_ctx gate ctx))))
    (atomic-store-u32! r 0 1 :release)))
(def- gate-open ((ctx (ptr adsp_aa_ctx mut))) -> i64
  (let ((g (ptr adsp_gate mut) (ptr-field adsp_aa_ctx gate ctx)))
    (if (!= (field-get adsp_gate ever_opened g) 0) (return 0))
    (field-put! adsp_gate ever_opened g 1)
    (let ((w (ptr u32 mut) (ptr-field adsp_gate word g)))
      (atomic-store-u32! w 0 4 :release))
    (return 1)))

;; Read the stream word the platform wrote in the start block. It isn't stack storage, because
;; open_stream takes seven arguments and x86-64 passes the seventh on the stack, where the verifier
;; won't put a stack address.
(def- word-a ((a c-ptr)) -> i64 (return (ptr-load-u64 (ptr-cast a (ptr u64 mut)) 0)))

;; Open the stream and negotiate its rate, returning the stream and the effective rate.
(def- open-negotiate ((mgr (ptr adsp_aa_manager mut)) (nctx i64) (req i64)
                      (ia i64)) -> (values i64 i64)
  (let ((info (ptr adsp_aa_stream_info mut) (call-leaf info-typed ia)))
  (let* ((ops (ptr adsp_aa_platform_ops) (ptr-field adsp_aa_manager ops mgr)) (slot i64 (+ ia 192))
         (open (c-fn ((user u64) (ctx u64) (req_rate u32) (speaker_chans u32) (h_max u32)
                      (out_info (ptr adsp_aa_stream_info mut) :borrowed) (out_stream u64)) -> i32)
               (field-get adsp_aa_platform_ops open_stream ops))
         (orc i64 (if (ptr-null? open) 0
                    (call-fn-ptr open (field-get adsp_aa_platform_ops user ops) nctx req
                                 (field-get adsp_aa_manager speaker_chans mgr)
                                 (field-get adsp_aa_manager h_max mgr) info slot)))
         (stream i64 (call-leaf word-a slot))
         (eff i64 (call-leaf negotiate-a (ptr-addr mgr) nctx (ptr-cast (ptr-cast info c-ptr) (ptr aa_info_bytes mut)) orc req)))
    (return (values stream eff)))))

;; Ask the selector for the kernel that matches the negotiated rate.
(def- call-selector ((selector (c-fn ((user u64) (rate u32) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i32))
                     (user i64) (rate i64) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i64
  (return (call-fn-ptr selector user rate vt)))

;; Replay the setup over a fresh kernel.
(def- call-replay ((replay (c-fn ((user u64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab u64) (rate u32)) -> i32))
                   (user i64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab i64) (rate i64)) -> i64
  (return (call-fn-ptr replay user vt slab rate)))

(def- vt-typed ((a c-ptr)) -> (ptr adsp_kernel_vtable mut) (return (ptr-cast a (ptr adsp_kernel_vtable mut))))

;; View control-thread records by address.
(def- info-typed ((a c-ptr)) -> (ptr adsp_aa_stream_info mut) (return (ptr-cast a (ptr adsp_aa_stream_info mut))))

;; Start or restart a stream over one control-thread block holding the active and selected kernel
;; tables, the stream info, the adopted words and the stream word. The verifier can't follow a selector callback that spills beside stack
;; records a platform call may write, so these three records aren't stack storage. Their order is the
;; order the start needs them: copy the kernel, build the context over it, publish it, open, negotiate,
;; reselect, init, prefault, replay, start, publish the stream, open the gate and resume the producer.
;; The info ends at byte 324, so the adopted words start at 328 to keep every word aligned.
(def- start-alloc ((mgr (ptr adsp_aa_manager mut)) (initial (ptr adsp_kernel_vtable)) (req_rate i64)
                  (selector (c-fn ((user u64) (rate u32) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i32))
                  (selector-user i64)
                  (replay (c-fn ((user u64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab u64) (rate u32)) -> i32))
                  (replay-user i64) (had i64) (block i64)) -> i64
  (let* ((active (ptr adsp_kernel_vtable mut) (call-leaf vt-typed block))
        (selected (ptr adsp_kernel_vtable mut) (call-leaf vt-typed (+ block 144)))
        (info (ptr adsp_aa_stream_info mut) (call-leaf info-typed (+ block 288))))
        (call-leaf copy-vtable-a block (ptr-addr initial))
        (if (!= (call-leaf ensure-slab mgr block 0) 0)
          (progn (producer-resume (ptr-field adsp_aa_manager prod_gate mgr)) (return -4)))
        (let ((nctx (ptr adsp_aa_ctx mut)
                    (call-leaf ctx-create active (vtable-ok active (field-get adsp_aa_manager h_max mgr)) (field-get adsp_aa_manager slab mgr) req_rate
                               (field-get adsp_aa_manager h_max mgr) (field-get adsp_aa_manager speaker_chans mgr)
                               (field-get adsp_aa_manager has_validity_bus mgr) (+ (ptr-addr mgr) (offsetof adsp_aa_manager stats)))))
          (if (ptr-null? nctx)
            (progn (producer-resume (ptr-field adsp_aa_manager prod_gate mgr)) (return -5)))
          (call-leaf gate-publish nctx)
          (let ((ops (ptr adsp_aa_platform_ops) (ptr-field adsp_aa_manager ops mgr)))
          (let-mv ((stream i64) (eff i64)) (call-leaf open-negotiate mgr (ptr-addr nctx) req_rate (+ block 288))
            (if (= eff 0) (return (call-leaf abort-rc mgr stream (ptr-addr nctx) 1 -6)))
            (if (not (ptr-null? selector))
              (progn
                (if (or (!= (call-leaf call-selector selector selector-user eff selected) 0)
                        (= (vtable-ok selected (field-get adsp_aa_manager h_max mgr)) 0)
                        (!= (call-fn-ptr (field-get adsp_kernel_vtable channels_in selected))
                            (call-fn-ptr (field-get adsp_kernel_vtable channels_in initial)))
                        (!= (call-fn-ptr (field-get adsp_kernel_vtable channels_out selected))
                            (call-fn-ptr (field-get adsp_kernel_vtable channels_out initial))))
                  (return (call-leaf abort-rc mgr stream (ptr-addr nctx) 0 -7)))
                (call-leaf copy-vtable-a block (+ block 144))
                (if (!= (call-leaf ensure-slab mgr block 1) 0)
                  (return (call-leaf abort-rc mgr stream (ptr-addr nctx) 0 -8)))
                (call-leaf copy-vtable-a (+ block 328) block)
                (call-leaf adopt-addr (ptr-addr nctx) (+ block 328) (field-get adsp_aa_manager slab mgr)
                           (call-fn-ptr (field-get adsp_kernel_vtable max_frames active)))))
            (if (or (!= (call-fn-ptr (field-get adsp_kernel_vtable init active) (field-get adsp_aa_manager slab mgr) eff) 0)
                    (!= (call-fn-ptr (field-get adsp_kernel_vtable prefault active) (field-get adsp_aa_manager slab mgr)) 0)
                    (and (not (ptr-null? replay))
                         (!= (call-leaf call-replay replay replay-user active (field-get adsp_aa_manager slab mgr) eff) 0)))
              (return (call-leaf abort-rc mgr stream (ptr-addr nctx) 0 -9)))
            (let ((start (c-fn ((user u64) (stream u64)) -> i32) (field-get adsp_aa_platform_ops start_stream ops)))
              (if (and (!= stream 0) (not (ptr-null? start))
                       (!= (call-fn-ptr start (field-get adsp_aa_platform_ops user ops) stream) 0))
                (return (call-leaf abort-rc mgr stream (ptr-addr nctx) 0 -15))))
            (call-leaf publish-a (ptr-addr mgr) (ptr-cast (ptr-cast info c-ptr) (ptr aa_info_bytes mut)) (ptr-addr nctx) stream had)
            (call-leaf gate-open nctx)
            (producer-resume (ptr-field adsp_aa_manager prod_gate mgr))
            (return 0))))))

;; Give one start its control-thread records, and free them on every path out.
(def- start-body ((mgr (ptr adsp_aa_manager mut)) (initial (ptr adsp_kernel_vtable)) (req_rate i64)
                  (selector (c-fn ((user u64) (rate u32) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i32))
                  (selector-user i64)
                  (replay (c-fn ((user u64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab u64) (rate u32)) -> i32))
                  (replay-user i64) (had i64)) -> i64
  (let ((block i64 (c-calloc 1 488)))
    (if (= block 0)
      (progn (producer-resume (ptr-field adsp_aa_manager prod_gate mgr)) (return -4)))
    (let ((rc i64 (call-leaf start-alloc mgr initial req_rate selector selector-user replay replay-user had block)))
      (c-free block)
      (return rc))))

;; Start or restart a stream. A failed manager stays failed, and the producer pauses before the old
;; stream is torn down, so one producer thread survives the restart.
(def adsp_aa_manager_start_or_restart
  ((mgr (ptr adsp_aa_manager mut)) (initial_vt (ptr adsp_kernel_vtable)) (req_rate u32)
   (selector (c-fn ((user u64) (rate u32) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i32)) (selector_user u64)
   (replay (c-fn ((user u64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab u64) (rate u32)) -> i32)) (replay_user u64)) -> i32
  (attrs (visibility default))
  (if (ptr-null? mgr) (return -1))
  (if (!= (call-leaf failed-a (ptr-addr mgr)) 0) (return -1))
  (let ((had i64 (call-leaf start-ready-a (ptr-addr mgr)
                            (if (ptr-null? initial_vt) 0 (vtable-ok initial_vt (field-get adsp_aa_manager h_max mgr)))
                            req_rate)))
    (if (< had 0) (return had))
    (if (= (producer-pause (ptr-field adsp_aa_manager prod_gate mgr)
                           (field-get adsp_aa_manager quiesce_timeout_ns mgr)) 0)
      (return (call-leaf fail-a (ptr-addr mgr) -3)))
    (if (!= had 0)
      (let ((trc i64 (call-leaf teardown-active mgr)))
        (if (!= trc 0) (return trc))))
    (return (call-leaf start-body mgr initial_vt req_rate selector selector_user replay replay_user had))))

;; Whether a context's gate already has a close request, read with acquire.
(def- closed-req-a ((a c-ptr)) -> i64
  (let* ((ctx (ptr adsp_aa_ctx) (ptr-cast a (ptr adsp_aa_ctx mut)))
         (w (ptr u32) (ptr-field adsp_gate word (ptr-field adsp_aa_ctx gate ctx))))
    (return (if (!= (bit-and (atomic-load-u32 w 0 :acquire) 2) 0) 1 0))))
(def- teardown-a ((a c-ptr)) -> i64 (return (call-leaf adsp_aa_ctx_teardown_requested (ptr-cast a (ptr adsp_aa_ctx mut)))))

;; Restart a live stream whose callback asked for teardown, ignoring a context that is already closing.
(def adsp_aa_manager_poll_teardown
  ((mgr (ptr adsp_aa_manager mut)) (fallback_vt (ptr adsp_kernel_vtable)) (req_rate u32)
   (selector (c-fn ((user u64) (rate u32) (vt (ptr adsp_kernel_vtable mut) :borrowed)) -> i32)) (selector_user u64)
   (replay (c-fn ((user u64) (vt (ptr adsp_kernel_vtable) :borrowed) (slab u64) (rate u32)) -> i32)) (replay_user u64)) -> i32
  (attrs (visibility default))
  (if (ptr-null? mgr) (return 0))
  (if (or (= (call-leaf live-a (ptr-addr mgr)) 0)
          (!= (call-leaf closed-req-a (field-get adsp_aa_manager active_ctx mgr)) 0)
          (= (call-leaf teardown-a (field-get adsp_aa_manager active_ctx mgr)) 0))
    (return 0))
  (return (call-leaf adsp_s_aa_poll_result
                     (call-leaf adsp_aa_manager_start_or_restart mgr fallback_vt req_rate selector selector_user
                                replay replay_user))))

;; Pause the producer, then quiescently stop, wait for and close the active stream.
(def adsp_aa_manager_stop ((mgr (ptr adsp_aa_manager mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? mgr) (return -1))
  (if (!= (call-leaf failed-a (ptr-addr mgr)) 0) (return -1))
  (if (= (producer-pause (ptr-field adsp_aa_manager prod_gate mgr)
                         (field-get adsp_aa_manager quiesce_timeout_ns mgr)) 0)
    (return (call-leaf fail-a (ptr-addr mgr) -3)))
  (return (call-leaf teardown-active mgr)))

;; Stop a live stream, pause the producer once more, and free the slab only while the manager is
;; quiescent and healthy. Memory that a late callback may still use stays allocated.
(def adsp_aa_manager_destroy ((mgr (ptr adsp_aa_manager mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? mgr) (return))
  (if (!= (call-leaf live-a (ptr-addr mgr)) 0) (call-leaf adsp_aa_manager_stop mgr))
  (if (and (= (call-leaf failed-a (ptr-addr mgr)) 0)
           (= (producer-pause (ptr-field adsp_aa_manager prod_gate mgr)
                              (field-get adsp_aa_manager quiesce_timeout_ns mgr)) 0))
    (call-leaf fail-a (ptr-addr mgr) -3))
  (if (!= (call-leaf can-free-a (ptr-addr mgr)) 0) (call-leaf slab-release mgr)))
