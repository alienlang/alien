;;; The whole CoreAudio core in Typed Alien-S, with no C shell. The hidden leaves own the callback
;;; policy and decide every step of a start, stop or destruction, while the public half below
;;; allocates, enters and leaves the gate, fills the channel tables, and calls the kernel and the
;;; platform. The layouts mirror adsp_coreaudio.h and adsp_gate.h, and the suite checks every
;;; generated size and offset against the real struct. The compiler doesn't inline helpers into
;;; these leaves, so the path of a valid callback spells out its short steps.

;; Callback gate words. The gate, the stats and the frame-0 marker are byte arrays where they're
;; embedded below, so that a leaf can take a checked slice of them.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; The 18 kernel entry points as plain words, for the layout contract.
(struct-layout kernel_vtable (fns (array c-ptr 18)))

;; Relaxed telemetry counters shared by every shim.
(struct-layout shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))

;; One platform buffer descriptor, the list that holds them, and the callback's timestamp.
(struct-layout adsp_ca_buffer (num_channels u32) (data_byte_size u32) (data c-ptr))
(struct-layout adsp_ca_buffer_list (num_buffers u32) (buffers c-ptr))
(struct-layout adsp_ca_timestamp (sample_time f64) (flags u32))

;; Typed views of the public records. Words the leaves store stay words in the records below.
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
  (process_interleaved (c-fn ((slab u64) (in c-ptr) (out c-ptr) (frames u32)) -> i32)))
(struct-layout adsp_gate (word u32) (ready u32) (ever_opened u32))
(struct-layout adsp_producer_gate (word u32))
(struct-layout adsp_shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))

;; One stream run.
(struct-layout adsp_ca_ctx
  (gate (array u8 12) :align 4) (h_max u32) (speaker_chans u32) (input_chans u32)
  (output_chans u32) (has_validity_bus u32) (sample_rate u32) (vt adsp_kernel_vtable) (slab c-ptr)
  (max_frames u32) (zero_in_buf c-ptr) (validity_buf c-ptr) (extra_out_buf c-ptr)
  (extra_out_chans u32) (last_sample_time f64) (last_frames u32) (ts_baseline_valid u32)
  (last_frame0_gap (array u8 4) :align 4) (stats c-ptr) (test_hook (c-fn ((ctx u64) (user c-ptr)
    (stage u32)) -> void)) (test_hook_user c-ptr))

;; Platform operations, matching adsp_coreaudio.h.
(struct-layout adsp_ca_platform_ops
  (user u64)
  (create_and_start (c-fn ((user u64) (ctx u64) (sample_rate u32) (h_max u32)
                           (eff_rate (ptr u32 mut) :borrowed) (eff_slice (ptr u32 mut) :borrowed)
                           (unit (ptr u64 mut))) -> i32))
  (stop_unit (c-fn ((user u64) (unit u64)) -> i32))
  (dispose_unit (c-fn ((user u64) (unit u64)) -> i32)))

;; Stream lifecycle state, after the four words of its platform operations. The streams, units and slab that
;; the leaves store here and in a run are plain address words, because strict verification proves stores of
;; words through a struct parameter and refuses stores of pointers. No leaf reads through them.
(struct-layout adsp_ca_manager
  (user c-ptr) (create_and_start c-ptr) (stop_unit c-ptr) (dispose_unit c-ptr) (prod_gate u32) (stats (array u8 96) :align 8) (active_ctx u64)
  (active_unit u64) (retired_ctx u64) (slab u64) (slab_bytes u32) (slab_align u32)
  (slab_mlocked i32) (h_max u32) (speaker_chans u32) (has_validity_bus u32)
  (quiesce_timeout_ns u64) (failed i32))

;; One start=0, stop=1 or destruction=2 while it runs. ctx and unit are the ones the current step
;; works on: the old stream until it's gone, then the new one.
(struct-layout adsp_ca_run
  (goal u32) (rate u32) (slab_bytes u32) (slab_align u32) (eff_rate u32) (eff_slice u32) (had_active u32)
  (result i32) (vt (ptr adsp_kernel_vtable))
  (replay (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32)) -> i32))
  (ctx u64) (replay_user c-ptr) (unit u64))

(extern-leaf adsp_s_sh_core_cfg_ok ((ci i64) (co i64) (spk i64) (has_val i64) (sr i64)) -> i64)
(extern-leaf adsp_s_sh_ca_bufs_check ((bufs (slice u8)) (num_bufs i64) (want_chans i64) (frames i64) (mode i64)) -> i64)
(extern-leaf adsp_s_sh_ca_cb_gate ((st (slice u8 mut)) (dec i64) (oversized i64) (val_err i64)) -> i64)
(extern-leaf adsp_s_sh_ca_ts_step ((last_st (ptr f64 mut)) (last_fr (ptr u32 mut)) (base_ok (ptr u32 mut)) (valid i64) (st f64) (frames i64)) -> i64)
(extern-leaf adsp_s_sh_core_val_prep ((ctx (slice u8 mut)) (st (slice u8 mut)) (val (ptr u32 mut)) (frames i64) (flags i64) (last_off i64)) -> i64)
(extern-leaf adsp_s_sh_slab_reusable ((slab_addr i64) (cur_b i64) (cur_a i64) (need_b i64) (need_a i64)) -> i64)
(extern-leaf adsp_s_sh_ca_ctx_init ((ctx (slice u8 mut)) (vt (slice u8)) (h_spk i64) (ci_co i64) (val_sr i64) (slab_addr i64) (max_fr i64) (stats_addr i64)) -> i64)

;; Turn addresses from a struct back into typed pointers, two in one call.
(def- ca-as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- ca-as-f64-u32 ((a i64) (b i64)) -> (values (ptr f64 mut) (ptr u32 mut)) (return (values a b)))
(def- ca-as-u32-pair ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))

;; Count one event at byte offset off of the relaxed counters, which are empty without telemetry.
(def- ca-count ((st (slice u8 mut)) (off i64)) -> void
  (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st off 1 :relaxed)))

;; Tell the next admitted callback that audio was lost. Only the gate holder calls this.
(def- ca-mark-gap ((ctx (ptr adsp_ca_ctx mut))) -> void
  (field-slice gate adsp_ca_ctx gate ctx)
  (atomic-fetch-or-u32! gate (offsetof gate_words word) 4 :relaxed))

;; Address and byte size of a list's descriptors. A missing list and one without descriptors have neither.
(def- ca-bufs ((bl c-ptr)) -> (values i64 i64)
  (if (= bl 0) (return (values 0 0)))
  (let ((l (slice u8) (slice-from-addr bl (sizeof adsp_ca_buffer_list))))
    (let ((addr i64 (field-get adsp_ca_buffer_list buffers l 0)))
      (return (values addr (if (= addr 0) 0 (* (field-get adsp_ca_buffer_list num_buffers l 0) (sizeof adsp_ca_buffer))))))))

;; Silence frames [start, frames) on every channel in mask. A channel past the descriptors or one
;; with a null data pointer has no writable buffer, so the leaf leaves it alone.
(def- ca-zero ((bl c-ptr) (mask i64) (start i64) (frames i64)) -> void
  (if (or (< start 0) (<= frames start)) (return))
  (let-mv ((addr i64) (bytes i64)) (call-leaf ca-bufs bl)
    (let ((bufs (slice u8) (slice-from-addr addr bytes)))
      (let ((c i64 0) (m i64 mask))
        (while (and (!= m 0) (<= (* (+ c 1) (sizeof adsp_ca_buffer)) (len bufs)))
          (let ((data i64 (field-get adsp_ca_buffer data bufs (* c (sizeof adsp_ca_buffer)))))
            (if (and (!= (bit-and m 1) 0) (!= data 0))
              (let-mv ((p (ptr u32 mut)) (_x i64)) (call-leaf ca-as-u32 data)
                (let ((i i64 start))
                  (while (< i frames) (ptr-put-u32! p i 0) (set! i (+ i 1)))))))
          (set! c (+ c 1))
          (set! m (shr m 1)))))))

;; Round a size up to the alignment that calloc gives the context.
(def- ca-round ((n i64)) -> i64 (return (bit-and (+ n 15) -16)))

;; Bytes for the context, a zero span, the validity bus and one span per output channel past the
;; speakers. Each span covers h_max samples. 0 refuses the configuration.
(def adsp_s_cac_ctx_bytes ((ci u32) (co u32) (spk u32) (has u32) (rate u32) (h_max u32)) -> i64
  (if (= (call-leaf adsp_s_sh_core_cfg_ok ci co spk has rate) 0) (return 0))
  (return (+ (call-leaf ca-round (sizeof adsp_ca_ctx))
             (+ (* 2 (call-leaf ca-round (* h_max 4))) (* (- co spk) (* h_max 4))))))

;; Point a new context at the scratch spans that follow it.
(def adsp_s_cac_ctx_bufs ((ctx (slice u8 mut))) -> void
  (let ((zero i64 (+ (slice-addr ctx) (call-leaf ca-round (sizeof adsp_ca_ctx))))
        (span i64 (call-leaf ca-round (* (field-get adsp_ca_ctx h_max ctx 0) 4))))
    (field-put! adsp_ca_ctx zero_in_buf ctx 0 zero)
    (field-put! adsp_ca_ctx validity_buf ctx 0 (+ zero span))
    (field-put! adsp_ca_ctx extra_out_buf ctx 0 (+ zero (* span 2)))))

;; Initialize a fresh allocation and point it at its scratch spans. Creation validates the
;; kernel, measures the allocation with the bytes leaf, allocates it and owns the failure checks.
(def adsp_s_cac_ctx_post ((ctx (slice u8 mut)) (vt (slice u8)) (h_spk i64) (ci_co i64) (val_sr i64) (slab_addr i64) (max_fr i64) (stats_addr i64)) -> void
  (call-leaf adsp_s_sh_ca_ctx_init ctx vt h_spk ci_co val_sr slab_addr max_fr stats_addr)
  (call-leaf adsp_s_cac_ctx_bufs ctx))

;; Validate a callback and answer the gate, which is admitted=0, held=1, closed=2 or, before the
;; context is published, unready=3. st is the context's telemetry, which is empty when it has none.
;; The result is the validation status when admitted, and otherwise what the callback returns. A bad
;; list silences its valid channels, and an oversized one isn't read, because it may be invalid.
;; Either leaves a gap when admitted. A closed gate also turns a valid block into silence, while an
;; unready or held context leaves the output alone.
(def adsp_s_cac_gate ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (flags (ptr u32 mut)) (io c-ptr)
                      (frames u32) (gate i32)) -> i32
  (if (ptr-null? ctx) (return -10863))
  (if (= gate 3)
    (progn (call-leaf ca-count st (offsetof shim_stats callbacks_rejected_unready)) (return -10863)))
  (let ((spk i64 (field-get adsp_ca_ctx speaker_chans ctx)) (h_max i64 (field-get adsp_ca_ctx h_max ctx))
        (addr i64 0) (num i64 0) (err i64 -10874) (act i64 0))
    (if (<= frames h_max)
      (progn
        (if (!= io 0)
          (let ((l (slice u8) (slice-from-addr io (sizeof adsp_ca_buffer_list))))
            (set! addr (field-get adsp_ca_buffer_list buffers l 0))
            (if (!= addr 0) (set! num (field-get adsp_ca_buffer_list num_buffers l 0)))))
        (let ((bufs (slice u8) (slice-from-addr addr (* num (sizeof adsp_ca_buffer)))))
          (set! err (call-leaf adsp_s_sh_ca_bufs_check bufs num spk frames 0)))))
    (set! act (call-leaf adsp_s_sh_ca_cb_gate st gate (if (= err -10874) 1 0) err))
    (if (= act 1) (return (if (= err 0) -10863 err)))
    (if (and (= act 0) (= err 0)) (return 0))
    (if (= act 0)
      (progn
        (call-leaf ca-count st
          (if (= err -10874) (offsetof shim_stats callbacks_oversized) (offsetof shim_stats callbacks_bad_buffers)))
        (call-leaf ca-mark-gap ctx)))
    (if (or (= err -50) (= act 4))
      (let ((bufs (slice u8) (slice-from-addr addr (* num (sizeof adsp_ca_buffer)))))
        (call-leaf ca-zero io (call-leaf adsp_s_sh_ca_bufs_check bufs num spk frames 2) 0 frames)))
    (if (and (= act 4) (not (ptr-null? flags))) (ptr-put-u32! flags 0 (bit-or (ptr-load-u32 flags 0) 16)))
    (return err)))

;; Begin an admitted callback that validation gave status. A negative result ends it, and anything
;; else is the mask of inputs that the kernel may read. The callback's sample time must continue the
;; previous one, or it jumped. A callback without frames only carries forward a gap it took or a jump it
;; saw. The validity bus takes the last kernel input when one is present. With it every audio input must
;; be valid, or the capture is unusable, which leaves a gap and an invalid bus.
(def adsp_s_cac_begin ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (ts c-ptr)
                       (in c-ptr) (frames u32) (status i32) (took_gap i32)) -> i64
  (let ((base i64 (ptr-addr ctx)) (timed i64 0) (now f64 0.0) (gap i64 took_gap))
    (if (!= ts 0)
      (let ((rec (slice u8) (slice-from-addr ts (sizeof adsp_ca_timestamp))))
        (if (!= (bit-and (field-get adsp_ca_timestamp flags rec 0) 1) 0)
          (progn (set! timed 1) (set! now (load-f64 rec (offsetof adsp_ca_timestamp sample_time)))))))
    (let-mv ((last (ptr f64 mut)) (prev (ptr u32 mut)))
        (call-leaf ca-as-f64-u32 (+ base (offsetof adsp_ca_ctx last_sample_time)) (+ base (offsetof adsp_ca_ctx last_frames)))
      (let-mv ((valid (ptr u32 mut)) (val (ptr u32 mut)))
          (call-leaf ca-as-u32-pair (+ base (offsetof adsp_ca_ctx ts_baseline_valid)) (field-get adsp_ca_ctx validity_buf ctx))
        (if (!= (call-leaf adsp_s_sh_ca_ts_step last prev valid timed now frames) 0)
          (progn (set! gap 1) (call-leaf ca-count st (offsetof shim_stats ts_discontinuities))))
        (if (!= status 0) (return -1))
        (if (= frames 0) (progn (if (!= gap 0) (call-leaf ca-mark-gap ctx)) (return -1)))
        (let* ((has i64 (field-get adsp_ca_ctx has_validity_bus ctx)) (ci i64 (field-get adsp_ca_ctx input_chans ctx))
               (chans i64 (if (!= has 0) (bit-and (- ci 1) 4294967295) ci)) (addr i64 0) (num i64 0) (mask i64 0) (cap i64 1))
          (if (!= in 0)
            (let ((l (slice u8) (slice-from-addr in (sizeof adsp_ca_buffer_list))))
              (set! addr (field-get adsp_ca_buffer_list buffers l 0))
              (if (!= addr 0) (set! num (field-get adsp_ca_buffer_list num_buffers l 0)))))
          (let ((bufs (slice u8) (slice-from-addr addr (* num (sizeof adsp_ca_buffer)))))
            (set! mask (call-leaf adsp_s_sh_ca_bufs_check bufs num chans frames 2)))
          (if (and (!= has 0) (or (= addr 0) (!= mask (- (shl 1 chans) 1))))
            (progn (set! cap 0) (set! mask 0) (call-leaf ca-mark-gap ctx)))
          (field-slice last0 adsp_ca_ctx last_frame0_gap ctx)
          (call-leaf adsp_s_sh_core_val_prep last0 st val frames (bit-or (bit-or has (shl cap 1)) (if (!= gap 0) 4 0)) 0)
          (return mask))))))

;; Finish an admitted callback that rendered done of its frames. A short count means a kernel chunk
;; failed, so the rest of every speaker channel becomes silence and the next callback sees a gap.
;; The whole output is silence only when the first chunk failed.
(def adsp_s_cac_finish ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (io c-ptr) (flags (ptr u32 mut))
                        (done u32) (frames u32)) -> void
  (if (< done frames)
    (progn
      (call-leaf ca-count st (offsetof shim_stats chunk_errors))
      (call-leaf ca-zero io (- (shl 1 (field-get adsp_ca_ctx speaker_chans ctx)) 1) done frames)
      (call-leaf ca-mark-gap ctx)))
  (if (not (ptr-null? flags))
    (ptr-put-u32! flags 0 (bit-or (bit-and (ptr-load-u32 flags 0) 4294967279) (if (= done 0) 16 0))))
  (if (>= (len st) (sizeof shim_stats)) (atomic-xadd-u64! st (offsetof shim_stats frames_rendered) done :relaxed)))

;;; Manager steps, numbered as the shell numbered them: check=1, pause=2, close=3, stop old=4, dispose
;;; old=5, free old=6, measure=7, free slab=8, allocate=9, init=10, replay=11, create=12, start=13,
;;; stop new=14, dispose new=15, free new=16, open=17 and resume=18. The public half runs one step
;;; at a time and hands back its result, so these leaves own the order, the state and every status.

;; Latch the sticky failure, after which nothing restarts the stream or frees its memory.
(def- ca-latch ((mgr (ptr adsp_ca_manager mut)) (rc i64)) -> i64
  (field-put! adsp_ca_manager failed mgr 1)
  (return rc))

;; Keep a new context that its unit may still call, because the unit couldn't be disposed.
(def- ca-strand ((run (ptr adsp_ca_run) :borrowed) (mgr (ptr adsp_ca_manager mut))) -> i64
  (field-put! adsp_ca_manager retired_ctx mgr (field-get adsp_ca_run ctx run))
  (return (call-leaf ca-latch mgr -8)))

;; The step after the old stream is gone: a start measures the new slab, a stop is complete and a
;; destruction frees the slab.
(def- ca-retired ((run (ptr adsp_ca_run) :borrowed)) -> i64
  (let ((goal i64 (field-get adsp_ca_run goal run)))
    (return (cond ((= goal 0) 7) ((= goal 1) 0) (t 8)))))

;; Retire the active stream before its teardown. The retired context stays the only owner that the
;; manager names until disposal succeeds.
(def- ca-retire ((run (ptr adsp_ca_run mut) :borrowed) (mgr (ptr adsp_ca_manager mut))) -> i64
  (let ((old i64 (field-get adsp_ca_manager active_ctx mgr)))
    (if (= old 0) (return (call-leaf ca-retired run)))
    (field-put! adsp_ca_run had_active run 1)
    (field-put! adsp_ca_run ctx run old)
    (field-put! adsp_ca_run unit run (field-get adsp_ca_manager active_unit mgr))
    (field-put! adsp_ca_manager retired_ctx mgr old)
    (field-put! adsp_ca_manager active_ctx mgr 0)
    (field-put! adsp_ca_manager active_unit mgr 0)
    (return 3)))

;; Publish the started stream and count a restart. The gate opens and the producer resumes afterwards.
(def- ca-publish ((run (ptr adsp_ca_run) :borrowed) (mgr (ptr adsp_ca_manager mut))) -> i64
  (field-put! adsp_ca_manager active_ctx mgr (field-get adsp_ca_run ctx run))
  (field-put! adsp_ca_manager active_unit mgr (field-get adsp_ca_run unit run))
  (field-slice st adsp_ca_manager stats mgr)
  (if (!= (field-get adsp_ca_run had_active run) 0)
    (atomic-xadd-u64! st (offsetof shim_stats restarts) 1 :relaxed))
  (return 17))

;; After the kernel is measured, keep a slab of the right size and alignment, or replace it.
(def- ca-measured ((run (ptr adsp_ca_run) :borrowed) (mgr (ptr adsp_ca_manager))) -> i64
  (let ((fits i64 (call-leaf adsp_s_sh_slab_reusable (field-get adsp_ca_manager slab mgr)
                    (field-get adsp_ca_manager slab_bytes mgr) (field-get adsp_ca_manager slab_align mgr)
                    (field-get adsp_ca_run slab_bytes run) (field-get adsp_ca_run slab_align run))))
    (return (if (!= fits 0) 10 8))))

;; Record that a step succeeded and name the next one. Zero or a negative status ends the run.
(def- ca-after ((run (ptr adsp_ca_run mut) :borrowed) (mgr (ptr adsp_ca_manager mut)) (step i64)) -> i64
  (cond
    ((= step 2) (return (call-leaf ca-retire run mgr)))
    ((= step 6)
     (field-put! adsp_ca_manager retired_ctx mgr 0) (field-put! adsp_ca_run unit run 0)
     (return (call-leaf ca-retired run)))
    ((= step 7) (return (call-leaf ca-measured run mgr)))
    ((= step 8)
     (field-put! adsp_ca_manager slab mgr 0) (field-put! adsp_ca_manager slab_mlocked mgr 0)
     (field-put! adsp_ca_manager slab_bytes mgr 0) (field-put! adsp_ca_manager slab_align mgr 0)
     (return (if (= (field-get adsp_ca_run goal run) 0) 9 0)))
    ((= step 9)
     (field-put! adsp_ca_manager slab_bytes mgr (field-get adsp_ca_run slab_bytes run))
     (field-put! adsp_ca_manager slab_align mgr (field-get adsp_ca_run slab_align run)))
    ((= step 12)
     (field-put! adsp_ca_run eff_rate run (field-get adsp_ca_run rate run))
     (field-put! adsp_ca_run eff_slice run (field-get adsp_ca_manager h_max mgr)))
    ((= step 13) (return (call-leaf ca-publish run mgr)))
    ((= step 16) (field-put! adsp_ca_run result run -8) (return 18))
    ((= step 18) (return (field-get adsp_ca_run result run))))
  (return (+ step 1)))

;; Handle a failed step. A producer that won't pause or an old stream that won't go away latches the
;; failure. A failed setup resumes the producer and reports its own status. A unit that didn't start
;; cleanly gets stopped and disposed, unless status -100 says that its disposal is already uncertain,
;; and a failed stop isn't followed by disposal.
(def- ca-failed ((run (ptr adsp_ca_run mut) :borrowed) (mgr (ptr adsp_ca_manager mut)) (step i64)
  (rc i64)) -> i64
  (cond
    ((= step 1) (return -2))
    ((= step 2) (return (call-leaf ca-latch mgr -3)))
    ((<= step 5) (return (call-leaf ca-latch mgr (- -7 step))))
    ((<= step 12) (field-put! adsp_ca_run result run (- 5 step)) (return 18)))
  (return (if (and (= step 13) (!= rc -100)) 14 (call-leaf ca-strand run mgr))))

;; 1 when a step has nothing to do: no unit or no operation for it, no slab to free, or no replay.
(def- ca-idle ((run (ptr adsp_ca_run) :borrowed) (mgr (ptr adsp_ca_manager)) (step i64)) -> i64
  (let ((unit i64 (field-get adsp_ca_run unit run)))
    (return (cond ((or (= step 4) (= step 14)) (if (or (= unit 0) (= (field-get adsp_ca_manager stop_unit mgr) 0)) 1 0))
                  ((or (= step 5) (= step 15)) (if (or (= unit 0) (= (field-get adsp_ca_manager dispose_unit mgr) 0)) 1 0))
                  ((= step 8) (if (= (field-get adsp_ca_manager slab mgr) 0) 1 0))
                  ((= step 11) (if (ptr-null? (field-get adsp_ca_run replay run)) 1 0))
                  ((= step 13) (if (= (field-get adsp_ca_manager create_and_start mgr) 0) 1 0))
                  (t 0)))))

;; Take the result of step, where 0 is success and step 0 begins, and return the next step. Zero
;; or a negative status ends the run. A missing or failed manager runs nothing. A started unit must
;; also keep the requested rate and stay within the admission ceiling.
(def adsp_s_cac_mgr_next ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run mut) :borrowed) (step i32)
  (rc i32)) -> i32
  (if (= step 0)
    (progn
      (if (ptr-null? mgr) (return -1))
      (if (!= (field-get adsp_ca_manager failed mgr) 0) (return -1))
      (return (if (= (field-get adsp_ca_run goal run) 0) 1 2))))
  (let ((bad i64 rc) (next i64 0))
    (if (and (= step 13) (= rc 0))
      (if (or (!= (field-get adsp_ca_run eff_rate run) (field-get adsp_ca_run rate run))
              (> (field-get adsp_ca_run eff_slice run) (field-get adsp_ca_manager h_max mgr)))
        (set! bad 1)))
    (set! next (if (!= bad 0) (call-leaf ca-failed run mgr step bad) (call-leaf ca-after run mgr step)))
    (while (and (> next 0) (!= (call-leaf ca-idle run mgr next) 0))
      (set! next (call-leaf ca-after run mgr next)))
    (return next)))

;;; The public CoreAudio API. A start, stop or destruction keeps its run record on the control
;;; thread's stack, exactly where the old shell kept it, so no allocation can fail before the old
;;; stream is retired or keep a teardown from stopping it.

;; C runtime and shared native gate imports, resolved at link time.
(extern-c c-calloc ((count u64) (size u64)) -> c-ptr "calloc")
(extern-c c-free ((p u64)) -> void "free")
(extern-c vtable-ok ((vt (ptr adsp_kernel_vtable)) (h_max u32)) -> i32 "adsp_validate_kernel_vtable")
(extern-c slab-alloc ((bytes u32) (align u32) (mlocked (ptr i32 mut))) -> u64 "adsp_slab_alloc")
(extern-c slab-free ((slab u64) (bytes u32) (mlocked i32)) -> void "adsp_slab_free")
(extern-c gate-close ((gate u64) (timeout_ns u64)) -> i32 "adsp_gate_close_and_wait")
(extern-c producer-init ((pg u64)) -> void "adsp_producer_gate_init")
(extern-c producer-pause ((pg u64) (timeout_ns u64)) -> i32 "adsp_producer_pause_and_wait")
(extern-c producer-resume ((pg u64)) -> void "adsp_producer_resume")
(extern-c stats-init ((st u64)) -> void "adsp_shim_stats_init")
(extern-c stats-record ((st u64) (frames u32)) -> void "adsp_shim_stats_record_frames")
(extern-c sh-ca-mgr-init ((mgr u64) (mgr_n i64) (ops u64) (ops_n i64) (h_spk i64) (has_val i64)
  (quiesce i64)) -> i64 "adsp_s_sh_ca_mgr_init")

;; Whole records as bytes, for the policy leaves above.
(struct-layout ca_ctx_bytes (b (array u8 280) :align 8))
(struct-layout ca_stats_bytes (b (array u8 96) :align 8))

;; Turn an address word back into a pointer, or pack two words for the shim leaves.
(def- ca-cptr ((a i64)) -> c-ptr (return a))
(def- ca-pack ((lo i64) (hi i64)) -> i64 (return (bit-or (bit-and lo 4294967295) (shl hi 32))))

;; Enter a ready gate, returning 0 admitted, 4 admitted with a gap, 1 held, 2 closed or 3 before
;; the context is published. Admission swaps the whole word to BUSY with acquire, which is how the
;; callback takes the gap it reports.
(def- gate-enter ((ctx (ptr adsp_ca_ctx mut))) -> i64
  (field-slice gate adsp_ca_ctx gate ctx)
  (if (= (atomic-load-u32 gate (offsetof gate_words ready) :acquire) 0) (return 3))
  (let ((cur i64 (atomic-load-u32 gate (offsetof gate_words word) :relaxed)))
    (while (= 0 0)
      (cond
        ((!= (bit-and cur 1) 0)
         (if (= (bit-and cur 6) 0)
           (let ((prev i64 (atomic-cas-u32! gate (offsetof gate_words word) cur (bit-or cur 4) :relaxed)))
             (if (!= prev cur) (progn (set! cur prev) (continue)))))
         (return 1))
        ((!= (bit-and cur 2) 0) (return 2))
        (t (let ((prev i64 (atomic-cas-u32! gate (offsetof gate_words word) cur 1 :acquire)))
             (if (= prev cur) (return (bit-and cur 4)))
             (set! cur prev))))))
  (return 1))

;; Release BUSY on callback exit, preserving the gap and any close request.
(def- gate-exit ((ctx (ptr adsp_ca_ctx mut))) -> void
  (field-slice gate adsp_ca_ctx gate ctx)
  (atomic-fetch-and-u32! gate (offsetof gate_words word) -2 :release))

;; Run the optional test hook at one stage of a callback.
(def- run-hook ((ctx (ptr adsp_ca_ctx mut)) (stage i64)) -> void
  (let ((h (c-fn ((ctx u64) (user c-ptr) (stage u32)) -> void) (field-get adsp_ca_ctx test_hook ctx)))
    (if (not (ptr-null? h)) (call-fn-ptr h (ptr-addr ctx) (field-get adsp_ca_ctx test_hook_user ctx) stage))))

;; One callback over the context's telemetry, or no record at all. One pair of thirty-two-channel
;; stack tables serves every stream, and the loop fills only the channels the stream has. The
;; verifier won't follow a stack table into a helper that writes it at a dynamic index, so sizing
;; the tables to the stream would mean spelling the whole chunk loop out once per size.
(def- callback-body ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (fl u64) (ts c-ptr)
                     (frames u32) (in-opt c-ptr) (io c-ptr) (code i64)) -> i32
  (let-mv ((flags (ptr u32 mut)) (_f i64)) (call-leaf ca-as-u32 fl)
  (let* ((gate i64 (if (= code 4) 0 code))
         (status i64 (call-leaf adsp_s_cac_gate ctx st flags io frames gate)))
    (if (and (!= gate 3) (not (ptr-null? (field-get adsp_ca_ctx test_hook ctx)))) (call-leaf run-hook ctx
      (if (= gate 0) 1 3)))
    (if (!= gate 0) (return status))
    (let ((inputs i64 (call-leaf adsp_s_cac_begin ctx st ts in-opt frames status (if (= code 4) 1 0))))
      (if (>= inputs 0)
        (progn
          (stats-record (field-get adsp_ca_ctx stats ctx) frames)
          (let-mv ((in-addr i64) (in-bytes i64)) (call-leaf ca-bufs in-opt)
           (let-mv ((io-addr i64) (io-bytes i64)) (call-leaf ca-bufs io)
            (let ((ib (slice u8) (slice-from-addr in-addr in-bytes)))
             (let ((ob (slice u8) (slice-from-addr io-addr io-bytes)))
          (let* ((ci i64 (field-get adsp_ca_ctx input_chans ctx))
                 (co i64 (field-get adsp_ca_ctx output_chans ctx))
                 (done i64 0)
                 (ci-n i64 (if (> ci 32) 32 ci)) (co-n i64 (if (> co 32) 32 co))
                 (spk i64 (field-get adsp_ca_ctx speaker_chans ctx)) (spk-n i64 (if (> spk co-n) co-n spk))
                 (has i64 (field-get adsp_ca_ctx has_validity_bus ctx))
                 (ain i64 (if (!= has 0) (- ci 1) ci))
                 (zero i64 (field-get adsp_ca_ctx zero_in_buf ctx))
                 (val i64 (field-get adsp_ca_ctx validity_buf ctx))
                 (extra i64 (field-get adsp_ca_ctx extra_out_buf ctx))
                 (stride i64 (shl (field-get adsp_ca_ctx h_max ctx) 2))
                 (limit i64 (field-get adsp_ca_ctx max_frames ctx))
                 (proc (c-fn ((slab u64) (ins (ptr u64) :borrowed) (outs (ptr u64) :borrowed)
                   (frames u32)) -> i32)
                       (field-get adsp_kernel_vtable process (ptr-field adsp_ca_ctx vt ctx))))
            (alloca-fixed in (array u64 32)
              (alloca-fixed out (array u64 32)
                (while (< done frames)
                  (let* ((rem i64 (- frames done)) (chunk i64 (if (> rem limit) limit rem))
                         (off i64 (shl done 2)))
                    (if (<= chunk 0) (break))
                    (let ((c i64 0) (ep i64 (+ extra off)))
                      (while (< c ci-n)
                        (ptr-put-u64! in c
                          (cond ((and (!= has 0) (= c ain)) (+ val off))
                                ((!= (bit-and inputs (shl 1 c)) 0)
                                 (+ (field-get adsp_ca_buffer data ib (* c (sizeof adsp_ca_buffer))) off))
                                (t zero)))
                        (set! c (+ c 1)))
                      (set! c 0)
                      (while (< c spk-n)
                        (ptr-put-u64! out c
                          (+ (field-get adsp_ca_buffer data ob (* c (sizeof adsp_ca_buffer))) off))
                        (set! c (+ c 1)))
                      (while (< c co-n)
                        (ptr-put-u64! out c ep) (set! ep (+ ep stride)) (set! c (+ c 1))))
                    (if (!= (if (!= ci 0)
                              (call-fn-ptr proc (field-get adsp_ca_ctx slab ctx) in out chunk)
                              (call-fn-ptr proc (field-get adsp_ca_ctx slab ctx)
                                           (null-ptr (ptr u64)) out chunk)) 0)
                      (break))
                    (set! done (+ done chunk))))))
            (call-leaf adsp_s_cac_finish ctx st io flags done frames))))))))
    (if (not (ptr-null? (field-get adsp_ca_ctx test_hook ctx))) (call-leaf run-hook ctx 2))
    (call-leaf gate-exit ctx)
    (return status)))))

;; The callback over a stats record of `have` bytes. Without telemetry the empty slice starts
;; at the context, which is never null here, and its zero length turns every counter off.
(def- callback-stats ((ctx-addr u64) (s (ptr ca_stats_bytes mut)) (have i64) (flags u64) (ts c-ptr)
                      (frames u32) (in-opt c-ptr) (io c-ptr) (code i64)) -> i32
  (field-slice whole ca_stats_bytes b s) (slice-sub st whole 0 have)
  (return (call-leaf callback-body (ptr-cast (call-leaf ca-cptr ctx-addr) (ptr adsp_ca_ctx mut))
                     st flags ts frames in-opt io code)))

;; The real-time render callback. It allocates nothing, takes no lock and calls no platform code.
;; A host running under the RT interposer wraps this entry at link time, because a leaf can't make
;; that scope conditional in the way the old preprocessor did.
(def adsp_ca_render_callback ((ctx (ptr adsp_ca_ctx mut)) (action_flags (ptr u32 mut))
                              (ts (ptr adsp_ca_timestamp)) (frames u32)
                              (in_opt (ptr adsp_ca_buffer_list)) (io_data
                              (ptr adsp_ca_buffer_list mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? ctx) (return -10863))
  (let* ((code i64 (call-leaf gate-enter ctx)) (st i64 (field-get adsp_ca_ctx stats ctx)))
    (return (call-leaf callback-stats (ptr-addr ctx)
                       (ptr-cast (call-leaf ca-cptr (if (= st 0) (ptr-addr ctx) st))
                         (ptr ca_stats_bytes mut))
                       (if (= st 0) 0 (sizeof ca_stats_bytes))
                       (ptr-addr action_flags) (ptr-addr ts) frames (ptr-addr in_opt)
                       (ptr-addr io_data) code))))

;; Initialize a fresh allocation and point it at its scratch spans.
(def- ctx-post-a ((c (ptr ca_ctx_bytes mut)) (vt u64) (h-spk i64) (ci-co i64) (val-sr i64)
                  (slab i64) (max-fr i64) (stats i64)) -> i64
  (field-slice ctx ca_ctx_bytes b c)
  (let ((v (slice u8) (slice-from-addr vt (sizeof adsp_kernel_vtable))))
    (call-leaf adsp_s_cac_ctx_post ctx v h-spk ci-co val-sr slab max-fr stats))
  (return (ptr-addr c)))

;; Allocate and initialize one stream-run context. Its gate starts closed and unready, and the
;; context and its three scratch buffers share one allocation.
(def- ctx-create ((vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32) (h_max u32)
                   (speaker_chans u32) (has_validity_bus u32) (stats u64)) -> (ptr adsp_ca_ctx mut)
  (if (or (ptr-null? vt) (= (vtable-ok vt h_max) 0) (= slab 0)) (return (null-ptr (ptr adsp_ca_ctx mut))))
  (let* ((ci i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
         (co i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt)))
         (bytes i64 (call-leaf adsp_s_cac_ctx_bytes ci co speaker_chans has_validity_bus sample_rate h_max))
         (ctx c-ptr (if (= bytes 0) (null-ptr) (c-calloc 1 bytes))))
    (if (= ctx 0) (return (null-ptr (ptr adsp_ca_ctx mut))))
    (return (ptr-cast (call-leaf ca-cptr
                        (call-leaf ctx-post-a (ptr-cast ctx (ptr ca_ctx_bytes mut)) (ptr-addr vt)
                                   (call-leaf ca-pack h_max speaker_chans) (call-leaf ca-pack ci co)
                                   (call-leaf ca-pack has_validity_bus sample_rate) slab
                                   (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt)) stats))
                      (ptr adsp_ca_ctx mut)))))

(def adsp_ca_ctx_create ((vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32) (h_max u32)
                         (speaker_chans u32) (has_validity_bus u32) (stats (ptr adsp_shim_stats mut)))
    -> (ptr adsp_ca_ctx mut)
  (attrs (visibility default))
  (return (call-leaf ctx-create vt slab sample_rate h_max speaker_chans has_validity_bus (ptr-addr stats))))

;; Destroy a quiescent, disposed context. Null is fine.
(def adsp_ca_ctx_destroy ((ctx (ptr adsp_ca_ctx mut))) -> void
  (attrs (visibility default))
  (c-free (ptr-addr ctx)))

;; Initialize a manager: the policy leaf zeroes it, copies the platform table and applies the
;; defaults, then the producer gate and the telemetry get their own first values.
(def adsp_ca_manager_init ((mgr (ptr adsp_ca_manager mut)) (ops (ptr adsp_ca_platform_ops)) (h_max u32)
                           (speaker_chans u32) (has_validity_bus u32) (quiesce_timeout_ns u64)) -> void
  (attrs (visibility default))
  (if (ptr-null? mgr) (return))
  (sh-ca-mgr-init (ptr-addr mgr) (sizeof adsp_ca_manager) (ptr-addr ops)
                  (if (ptr-null? ops) 0 (sizeof adsp_ca_platform_ops))
                  (call-leaf ca-pack h_max speaker_chans) has_validity_bus quiesce_timeout_ns)
  (producer-init (+ (ptr-addr mgr) (offsetof adsp_ca_manager prod_gate)))
  (stats-init (+ (ptr-addr mgr) (offsetof adsp_ca_manager stats))))

;; Publish immutable metadata before registering the platform callback, and open a fresh gate
;; once with its gap set.
(def- gate-publish ((ctx (ptr adsp_ca_ctx mut))) -> void
  (field-slice gate adsp_ca_ctx gate ctx)
  (atomic-store-u32! gate (offsetof gate_words ready) 1 :release))
(def- gate-open ((ctx (ptr adsp_ca_ctx mut))) -> void
  (field-slice gate adsp_ca_ctx gate ctx)
  (if (= (field-get gate_words ever_opened gate 0) 0)
    (progn (field-put! gate_words ever_opened gate 0 1)
           (atomic-store-u32! gate (offsetof gate_words word) 4 :release))))
(def- gate-open-a ((a u64)) -> void
  (call-leaf gate-open (ptr-cast (call-leaf ca-cptr a) (ptr adsp_ca_ctx mut))))

;; Start one unit. The effective values start from what the policy leaf prefilled, so a platform
;; operation that leaves them untouched still succeeds.
(def- start-unit ((create (c-fn ((user u64) (ctx u64) (sample_rate u32) (h_max u32)
                                  (eff_rate (ptr u32 mut) :borrowed) (eff_slice (ptr u32 mut) :borrowed)
                                  (unit (ptr u64 mut))) -> i32))
                  (user u64) (ctx u64) (rate i64) (h i64) (er i64) (es i64)
                  (unit (ptr u64 mut))) -> (values i64 i64)
  (let* ((eff-rate u32 er) (eff-slice u32 es)
         (rc i64 (call-fn-ptr create user ctx rate h (slot-addr eff-rate) (slot-addr eff-slice) unit)))
    (return (values rc (call-leaf ca-pack eff-rate eff-slice)))))

;; Replay the setup over a fresh kernel.
(def- call-replay ((replay (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr)
  (sample_rate u32)) -> i32))
                   (user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr) (rate i64)) -> i64
  (return (call-fn-ptr replay user vt slab rate)))

;; Run one step for the policy leaf, which only asks for calls that exist. Zero is success. The
;; unit handle goes through the manager's active-unit word, which retirement has already cleared
;; and publication hasn't filled yet, because x86-64 passes that seventh argument on the stack
;; and the verifier won't put a stack address there.
(def- ca-step ((mgr (ptr adsp_ca_manager mut)) (r (ptr adsp_ca_run mut) :borrowed) (step i64)) -> i64
  (let* ((vt (ptr adsp_kernel_vtable) (field-get adsp_ca_run vt r))
         (ops (ptr adsp_ca_platform_ops) (ptr-cast (call-leaf ca-cptr (ptr-addr mgr))
           (ptr adsp_ca_platform_ops)))
         (rate i64 (field-get adsp_ca_run rate r)) (h i64 (field-get adsp_ca_manager h_max mgr))
         (prod i64 (+ (ptr-addr mgr) (offsetof adsp_ca_manager prod_gate))))
    (cond
      ((= step 1) (return (if (or (ptr-null? vt) (= (vtable-ok vt h) 0) (= rate 0)) 1 0)))
      ((= step 2)
       (return (if (= (producer-pause prod (field-get adsp_ca_manager quiesce_timeout_ns mgr)) 0) 1 0)))
      ((= step 3) (return (if (= (gate-close (field-get adsp_ca_run ctx r)
                                              (field-get adsp_ca_manager quiesce_timeout_ns mgr)) 0) 1 0)))
      ((or (= step 4) (= step 14))
       (return (call-fn-ptr (field-get adsp_ca_platform_ops stop_unit ops)
                            (field-get adsp_ca_platform_ops user ops) (field-get adsp_ca_run unit r))))
      ((or (= step 5) (= step 15))
       (return (call-fn-ptr (field-get adsp_ca_platform_ops dispose_unit ops)
                            (field-get adsp_ca_platform_ops user ops) (field-get adsp_ca_run unit r))))
      ((or (= step 6) (= step 16)) (c-free (field-get adsp_ca_run ctx r)) (return 0))
      ((= step 7)
       (field-put! adsp_ca_run slab_bytes r (call-fn-ptr (field-get adsp_kernel_vtable slab_bytes vt)))
       (field-put! adsp_ca_run slab_align r (call-fn-ptr (field-get adsp_kernel_vtable slab_align vt)))
       (return 0))
      ((= step 8)
       (slab-free (field-get adsp_ca_manager slab mgr) (field-get adsp_ca_manager slab_bytes mgr)
                  (field-get adsp_ca_manager slab_mlocked mgr))
       (return 0))
      ((= step 9)
       (let* ((locked i32 0)
              (mem u64 (slab-alloc (field-get adsp_ca_run slab_bytes r) (field-get adsp_ca_run slab_align r)
                                   (slot-addr locked))))
         (field-put! adsp_ca_manager slab_mlocked mgr locked)
         (field-put! adsp_ca_manager slab mgr mem)
         (return (if (= mem 0) 1 0))))
      ((= step 10)
       (let ((slab u64 (field-get adsp_ca_manager slab mgr)))
         (return (if (or (!= (call-fn-ptr (field-get adsp_kernel_vtable init vt) slab rate) 0)
                         (!= (call-fn-ptr (field-get adsp_kernel_vtable prefault vt) slab) 0)) 1 0))))
      ((= step 11)
       (return (call-leaf call-replay (field-get adsp_ca_run replay r)
         (field-get adsp_ca_run replay_user r) vt
                            (call-leaf ca-cptr (field-get adsp_ca_manager slab mgr)) rate)))
      ((= step 12)
       (let ((ctx (ptr adsp_ca_ctx mut)
                  (call-leaf ctx-create vt (call-leaf ca-cptr (field-get adsp_ca_manager slab mgr)) rate h
                             (field-get adsp_ca_manager speaker_chans mgr)
                             (field-get adsp_ca_manager has_validity_bus mgr)
                             (+ (ptr-addr mgr) (offsetof adsp_ca_manager stats)))))
         (field-put! adsp_ca_run ctx r (ptr-addr ctx))
         (if (not (ptr-null? ctx)) (call-leaf gate-publish ctx))
         (return (if (ptr-null? ctx) 1 0))))
      ((= step 13)
       (let-mv ((rc i64) (eff i64))
           (call-leaf start-unit (field-get adsp_ca_platform_ops create_and_start ops)
                      (field-get adsp_ca_platform_ops user ops) (field-get adsp_ca_run ctx r) rate h
                      (field-get adsp_ca_run eff_rate r) (field-get adsp_ca_run eff_slice r)
                      (ptr-field adsp_ca_manager active_unit mgr))
         (field-put! adsp_ca_run eff_rate r (bit-and eff 4294967295))
         (field-put! adsp_ca_run eff_slice r (shr eff 32))
         (field-put! adsp_ca_run unit r (field-get adsp_ca_manager active_unit mgr))
         (field-put! adsp_ca_manager active_unit mgr 0)
         (return rc)))
      ((= step 17) (call-leaf gate-open-a (field-get adsp_ca_run ctx r)) (return 0))
      (t (producer-resume prod) (return 0)))))

;; Drive one run to its end. The policy leaf picks each step, and this part runs it.
(def- ca-drive ((mgr (ptr adsp_ca_manager mut)) (goal i64) (rate i64) (vt u64)
                (replay (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr)
                  (sample_rate u32)) -> i32))
                (user c-ptr)) -> i32
  (alloca-fixed r adsp_ca_run
    (field-put! adsp_ca_run goal r goal) (field-put! adsp_ca_run rate r rate)
    (field-put! adsp_ca_run vt r (ptr-cast (call-leaf ca-cptr vt) (ptr adsp_kernel_vtable)))
    (field-put! adsp_ca_run replay r replay)
    (field-put! adsp_ca_run replay_user r user)
    (let ((step i64 0) (rc i64 0))
      (while (= 0 0)
        (set! step (call-leaf adsp_s_cac_mgr_next mgr r step rc))
        (if (<= step 0) (break))
        (set! rc (call-leaf ca-step mgr r step)))
      (return step))))

;; Start or restart the stream. The run record is stack storage, so a failed allocation can only
;; be the slab or the new context, and both come after the old stream has been retired.
(def adsp_ca_manager_start_or_restart
  ((mgr (ptr adsp_ca_manager mut)) (vt (ptr adsp_kernel_vtable)) (sample_rate u32)
   (replay (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32)) -> i32))
   (replay_user c-ptr)) -> i32
  (attrs (visibility default))
  (return (call-leaf ca-drive mgr 0 sample_rate (ptr-addr vt) replay replay_user)))

;; Stop the stream, or destroy the manager and free its slab only while it's quiescent and healthy.
(def adsp_ca_manager_stop ((mgr (ptr adsp_ca_manager mut))) -> i32
  (attrs (visibility default))
  (return (call-leaf ca-drive mgr 1 0 0 (null-ptr (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable))
    (slab c-ptr) (sample_rate u32)) -> i32)) (null-ptr))))
(def adsp_ca_manager_destroy ((mgr (ptr adsp_ca_manager mut))) -> void
  (attrs (visibility default))
  (call-leaf ca-drive mgr 2 0 0 (null-ptr (c-fn ((user c-ptr) (vt (ptr adsp_kernel_vtable)) (slab c-ptr)
    (sample_rate u32)) -> i32)) (null-ptr)))
