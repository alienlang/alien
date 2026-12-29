;;; CoreAudio core policy for adsp_coreaudio_core.c. The C shell owns allocation, the gate's acquire
;;; and release operations, and every call through a function pointer. These leaves own the rest of
;;; the render callback, and decide every step of a start, stop or destruction. The layouts mirror
;;; adsp_coreaudio.h, adsp_gate.h and the run record of the C shell, which checks every generated
;;; size and offset against the real struct.

;; Callback gate words. The gate, the stats and the frame-0 marker are byte arrays where they're
;; embedded below, so that a leaf can take a checked slice of them.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; The 18 kernel entry points, which only C calls.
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

;; One stream run.
(struct-layout adsp_ca_ctx
  (gate (array u8 12) :align 4) (h_max u32) (speaker_chans u32) (input_chans u32)
  (output_chans u32) (has_validity_bus u32) (sample_rate u32) (vt kernel_vtable) (slab c-ptr)
  (max_frames u32) (zero_in_buf c-ptr) (validity_buf c-ptr) (extra_out_buf c-ptr)
  (extra_out_chans u32) (last_sample_time f64) (last_frames u32) (ts_baseline_valid u32)
  (last_frame0_gap (array u8 4) :align 4) (stats c-ptr) (test_hook c-ptr) (test_hook_user c-ptr))

;; Stream lifecycle state, after the four words of its platform operations.
(struct-layout adsp_ca_manager
  (user c-ptr) (create_and_start c-ptr) (stop_unit c-ptr) (dispose_unit c-ptr) (prod_gate u32) (stats (array u8 96) :align 8) (active_ctx c-ptr)
  (active_unit c-ptr) (retired_ctx c-ptr) (slab c-ptr) (slab_bytes u32) (slab_align u32)
  (slab_mlocked i32) (h_max u32) (speaker_chans u32) (has_validity_bus u32)
  (quiesce_timeout_ns u64) (failed i32))

;; One start=0, stop=1 or destruction=2 while it runs. ctx and unit are the ones the current step
;; works on: the old stream until it's gone, then the new one.
(struct-layout adsp_ca_run
  (goal u32) (rate u32) (slab_bytes u32) (slab_align u32) (eff_rate u32) (eff_slice u32) (had_active u32)
  (result i32) (vt c-ptr) (replay c-ptr) (ctx c-ptr) (replay_user c-ptr) (unit c-ptr))

(extern-leaf adsp_s_sh_core_cfg_ok ((ci i64) (co i64) (spk i64) (has_val i64) (sr i64)) -> i64)
(extern-leaf adsp_s_sh_ca_bufs_check ((bufs (slice u8)) (num_bufs i64) (want_chans i64) (frames i64) (mode i64)) -> i64)
(extern-leaf adsp_s_sh_ca_cb_gate ((st (slice u8 mut)) (dec i64) (oversized i64) (val_err i64)) -> i64)
(extern-leaf adsp_s_sh_ca_ts_step ((last_st (ptr f64 mut)) (last_fr (ptr u32 mut)) (base_ok (ptr u32 mut)) (valid i64) (st f64) (frames i64)) -> i64)
(extern-leaf adsp_s_sh_core_val_prep ((ctx (slice u8 mut)) (st (slice u8 mut)) (val (ptr u32 mut)) (frames i64) (flags i64) (last_off i64)) -> i64)
(extern-leaf adsp_s_sh_ca_chunk_ptrs ((ctx (slice u8)) (in_bufs (slice u8)) (io_bufs (slice u8)) (in_ptrs (ptr u64 mut)) (out_ptrs (ptr u64 mut)) (off_mask i64)) -> i64)
(extern-leaf adsp_s_sh_slab_reusable ((slab_addr i64) (cur_b i64) (cur_a i64) (need_b i64) (need_a i64)) -> i64)

;; Turn an address from a struct back into a typed pointer.
(def- ca-as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- ca-as-u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- ca-as-f64 ((addr i64)) -> (values (ptr f64 mut) i64) (return (values addr 0)))
(def- ca-tables ((ins i64) (outs i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values ins outs)))

;; Add one positive delta to the relaxed counter at byte offset off when the context has telemetry.
(def- ca-stat-add ((ctx (ptr adsp_ca_ctx)) (off i64) (d i64)) -> void
  (let ((addr i64 (field-get adsp_ca_ctx stats ctx)))
    (if (or (= addr 0) (<= d 0)) (return))
    (let-mv ((st (ptr u64 mut)) (_x i64)) (call-leaf ca-as-u64 addr)
      (atomic-xadd-u64! st (shr off 3) d :relaxed))))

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

;; 1 when a list has descriptors. A context whose only input is the validity bus still needs that much.
(def- ca-has-bufs ((bl c-ptr)) -> i64
  (let-mv ((addr i64) (_b i64)) (call-leaf ca-bufs bl) (return (if (!= addr 0) 1 0))))

;; Validate a list in the shared leaf: mode 0 gives a status and mode 2 the mask of valid channels. A
;; missing list counts as an empty one, which never satisfies the one or more speakers of a context.
(def- ca-check ((bl c-ptr) (want i64) (frames i64) (mode i64)) -> i64
  (let-mv ((addr i64) (bytes i64)) (call-leaf ca-bufs bl)
    (let ((bufs (slice u8) (slice-from-addr addr bytes)))
      (return (call-leaf adsp_s_sh_ca_bufs_check bufs (shr bytes 4) want frames mode)))))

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

;; Set or clear CoreAudio's output-is-silence action flag when the platform supplied one.
(def- ca-silence ((flags (ptr u32 mut)) (silence i64)) -> void
  (if (ptr-null? flags) (return))
  (ptr-put-u32! flags 0
                (if (!= silence 0)
                  (bit-or (ptr-load-u32 flags 0) 16)
                  (bit-and (ptr-load-u32 flags 0) 4294967279))))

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

;; Validate a callback and answer the gate, which is admitted=0, held=1, closed=2 or, before the
;; context is published, unready=3. st is the context's telemetry, which is empty when it has none.
;; The result is the validation status when admitted, and otherwise what the callback returns. A bad
;; list silences its valid channels, and an oversized one isn't read, because it may be invalid.
;; Either leaves a gap when admitted. A closed gate also turns a valid block into silence, while an
;; unready or held context leaves the output alone.
(def adsp_s_cac_gate ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (flags (ptr u32 mut)) (io c-ptr) (frames u32) (gate i32)) -> i32
  (if (ptr-null? ctx) (return -10863))
  (if (= gate 3)
    (progn (call-leaf ca-stat-add ctx (offsetof shim_stats callbacks_rejected_unready) 1) (return -10863)))
  (let* ((spk i64 (field-get adsp_ca_ctx speaker_chans ctx))
         (oversized i64 (if (> frames (field-get adsp_ca_ctx h_max ctx)) 1 0))
         (err i64 (if (!= oversized 0) -10874 (call-leaf ca-check io spk frames 0)))
         (act i64 (call-leaf adsp_s_sh_ca_cb_gate st gate oversized err)))
    (if (= act 1) (return (if (= err 0) -10863 err)))
    (if (= act 0)
      (if (!= err 0)
        (progn
          (call-leaf ca-stat-add ctx
            (if (!= oversized 0) (offsetof shim_stats callbacks_oversized) (offsetof shim_stats callbacks_bad_buffers)) 1)
          (call-leaf ca-mark-gap ctx))))
    (if (or (= err -50) (= act 4)) (call-leaf ca-zero io (call-leaf ca-check io spk frames 2) 0 frames))
    (if (= act 4) (call-leaf ca-silence flags 1))
    (return err)))

;; Compare the callback's sample time with the end of the previous one. 1 means that it jumped.
(def- ca-ts-jump ((ctx (ptr adsp_ca_ctx mut)) (ts c-ptr) (frames i64)) -> i64
  (let ((ok i64 0) (now f64 0.0) (base i64 (ptr-addr ctx)))
    (if (!= ts 0)
      (let ((rec (slice u8) (slice-from-addr ts (sizeof adsp_ca_timestamp))))
        (if (!= (bit-and (field-get adsp_ca_timestamp flags rec 0) 1) 0)
          (progn (set! ok 1) (set! now (load-f64 rec (offsetof adsp_ca_timestamp sample_time)))))))
    (let-mv ((last (ptr f64 mut)) (_l i64)) (call-leaf ca-as-f64 (+ base (offsetof adsp_ca_ctx last_sample_time)))
      (let-mv ((prev (ptr u32 mut)) (_p i64)) (call-leaf ca-as-u32 (+ base (offsetof adsp_ca_ctx last_frames)))
        (let-mv ((valid (ptr u32 mut)) (_v i64)) (call-leaf ca-as-u32 (+ base (offsetof adsp_ca_ctx ts_baseline_valid)))
          (return (call-leaf adsp_s_sh_ca_ts_step last prev valid ok now frames)))))))

;; The validity bus takes the last kernel input when one is present.
(def- ca-audio-in ((ctx (ptr adsp_ca_ctx))) -> i64
  (let ((ci i64 (field-get adsp_ca_ctx input_chans ctx)))
    (return (if (!= (field-get adsp_ca_ctx has_validity_bus ctx) 0) (bit-and (- ci 1) 4294967295) ci))))

;; Begin an admitted callback that validation gave status. A negative result ends it, and anything
;; else is the mask of inputs that the kernel may read. A callback without frames only carries forward
;; a gap it took or a timestamp jump it saw. With a validity bus every audio input must be valid, or
;; the capture is unusable, which leaves a gap and an invalid bus.
(def adsp_s_cac_begin ((ctx (ptr adsp_ca_ctx mut)) (st (slice u8 mut)) (ts c-ptr)
                       (in c-ptr) (frames u32) (status i32) (took_gap i32)) -> i64
  (let* ((jump i64 (call-leaf ca-ts-jump ctx ts frames)) (gap i64 (bit-or took_gap jump)))
    (call-leaf ca-stat-add ctx (offsetof shim_stats ts_discontinuities) jump)
    (if (!= status 0) (return -1))
    (if (= frames 0) (progn (if (!= gap 0) (call-leaf ca-mark-gap ctx)) (return -1)))
    (let* ((has i64 (field-get adsp_ca_ctx has_validity_bus ctx)) (chans i64 (call-leaf ca-audio-in ctx))
           (mask i64 (call-leaf ca-check in chans frames 2)) (all i64 (- (shl 1 chans) 1))
           (cap i64 (if (or (= has 0) (and (!= (call-leaf ca-has-bufs in) 0) (= mask all))) 1 0)))
      (if (= cap 0) (call-leaf ca-mark-gap ctx))
      (field-slice last adsp_ca_ctx last_frame0_gap ctx)
      (let-mv ((val (ptr u32 mut)) (_v i64)) (call-leaf ca-as-u32 (field-get adsp_ca_ctx validity_buf ctx))
        (call-leaf adsp_s_sh_core_val_prep last st val frames (bit-or (bit-or has (shl cap 1)) (if (!= gap 0) 4 0)) 0))
      (return (if (!= cap 0) mask 0)))))

;; Point the kernel's channel tables at frame done. One kernel call takes the rest of the callback
;; or the kernel's frame limit, whichever is smaller. Zero ends the callback.
(def adsp_s_cac_chunk ((ctx (ptr adsp_ca_ctx)) (in c-ptr) (io c-ptr)
                       (ins c-ptr) (outs c-ptr) (mask u32) (done u32) (frames u32)) -> u32
  (if (<= frames done) (return 0))
  (let-mv ((in_addr i64) (in_bytes i64)) (call-leaf ca-bufs in)
    (let-mv ((io_addr i64) (io_bytes i64)) (call-leaf ca-bufs io)
      (let-mv ((it (ptr u64 mut)) (ot (ptr u64 mut))) (call-leaf ca-tables ins outs)
        (let ((cs (slice u8) (slice-from-addr (ptr-addr ctx) (sizeof adsp_ca_ctx))))
          (let ((ib (slice u8) (slice-from-addr in_addr in_bytes)))
            (let ((ob (slice u8) (slice-from-addr io_addr io_bytes)))
              (call-leaf adsp_s_sh_ca_chunk_ptrs cs ib ob it ot (bit-or done (shl mask 32)))))))))
  (let ((rem i64 (- frames done)) (limit i64 (field-get adsp_ca_ctx max_frames ctx)))
    (return (if (> rem limit) limit rem))))

;; Finish an admitted callback that rendered done of its frames. A short count means a kernel chunk
;; failed, so the rest of every speaker channel becomes silence and the next callback sees a gap.
;; The whole output is silence only when the first chunk failed.
(def adsp_s_cac_finish ((ctx (ptr adsp_ca_ctx mut)) (io c-ptr) (flags (ptr u32 mut)) (done u32) (frames u32)) -> void
  (if (< done frames)
    (progn
      (call-leaf ca-stat-add ctx (offsetof shim_stats chunk_errors) 1)
      (call-leaf ca-zero io (- (shl 1 (field-get adsp_ca_ctx speaker_chans ctx)) 1) done frames)
      (call-leaf ca-mark-gap ctx)))
  (call-leaf ca-silence flags (if (= done 0) 1 0))
  (call-leaf ca-stat-add ctx (offsetof shim_stats frames_rendered) done))

;;; Manager steps, numbered as in the C shell's enum: check=1, pause=2, close=3, stop old=4, dispose
;;; old=5, free old=6, measure=7, free slab=8, allocate=9, init=10, replay=11, create=12, start=13,
;;; stop new=14, dispose new=15, free new=16, open=17 and resume=18. C runs one step at a time and
;;; hands back its result, so these leaves own the order, the stored state and every status code.

;; Latch the sticky failure, after which nothing restarts the stream or frees its memory.
(def- ca-latch ((mgr (ptr adsp_ca_manager mut)) (rc i64)) -> i64
  (field-put! adsp_ca_manager failed mgr 1)
  (return rc))

;; Keep a new context that its unit may still call, because the unit couldn't be disposed.
(def- ca-strand ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run))) -> i64
  (field-put! adsp_ca_manager retired_ctx mgr (field-get adsp_ca_run ctx run))
  (return (call-leaf ca-latch mgr -8)))

;; The step after the old stream is gone: a start measures the new slab, a stop is complete and a
;; destruction frees the slab.
(def- ca-retired ((run (ptr adsp_ca_run))) -> i64
  (let ((goal i64 (field-get adsp_ca_run goal run)))
    (return (cond ((= goal 0) 7) ((= goal 1) 0) (t 8)))))

;; Retire the active stream before its teardown. The retired context stays the only owner that the
;; manager names until disposal succeeds.
(def- ca-retire ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run mut))) -> i64
  (let ((old i64 (field-get adsp_ca_manager active_ctx mgr)))
    (if (= old 0) (return (call-leaf ca-retired run)))
    (field-put! adsp_ca_run had_active run 1)
    (field-put! adsp_ca_run ctx run old)
    (field-put! adsp_ca_run unit run (field-get adsp_ca_manager active_unit mgr))
    (field-put! adsp_ca_manager retired_ctx mgr old)
    (field-put! adsp_ca_manager active_ctx mgr 0)
    (field-put! adsp_ca_manager active_unit mgr 0)
    (return 3)))

;; Publish the started stream and count a restart. C opens the gate and resumes the producer afterwards.
(def- ca-publish ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run))) -> i64
  (field-put! adsp_ca_manager active_ctx mgr (field-get adsp_ca_run ctx run))
  (field-put! adsp_ca_manager active_unit mgr (field-get adsp_ca_run unit run))
  (field-slice st adsp_ca_manager stats mgr)
  (if (!= (field-get adsp_ca_run had_active run) 0)
    (atomic-xadd-u64! st (offsetof shim_stats restarts) 1 :relaxed))
  (return 17))

;; After the kernel is measured, keep a slab of the right size and alignment, or replace it.
(def- ca-measured ((mgr (ptr adsp_ca_manager)) (run (ptr adsp_ca_run))) -> i64
  (let ((fits i64 (call-leaf adsp_s_sh_slab_reusable (field-get adsp_ca_manager slab mgr)
                    (field-get adsp_ca_manager slab_bytes mgr) (field-get adsp_ca_manager slab_align mgr)
                    (field-get adsp_ca_run slab_bytes run) (field-get adsp_ca_run slab_align run))))
    (return (if (!= fits 0) 10 8))))

;; Record that a step succeeded and name the next one. Zero or a negative status ends the run.
(def- ca-after ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run mut)) (step i64)) -> i64
  (cond
    ((= step 2) (return (call-leaf ca-retire mgr run)))
    ((= step 6)
     (field-put! adsp_ca_manager retired_ctx mgr 0) (field-put! adsp_ca_run unit run 0)
     (return (call-leaf ca-retired run)))
    ((= step 7) (return (call-leaf ca-measured mgr run)))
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
    ((= step 13) (return (call-leaf ca-publish mgr run)))
    ((= step 16) (field-put! adsp_ca_run result run -8) (return 18))
    ((= step 18) (return (field-get adsp_ca_run result run))))
  (return (+ step 1)))

;; Handle a failed step. A producer that won't pause or an old stream that won't go away latches the
;; failure. A failed setup resumes the producer and reports its own status. A unit that didn't start
;; cleanly gets stopped and disposed, unless status -100 says that its disposal is already uncertain,
;; and a failed stop isn't followed by disposal.
(def- ca-failed ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run mut)) (step i64) (rc i64)) -> i64
  (cond
    ((= step 1) (return -2))
    ((= step 2) (return (call-leaf ca-latch mgr -3)))
    ((<= step 5) (return (call-leaf ca-latch mgr (- -7 step))))
    ((<= step 12) (field-put! adsp_ca_run result run (- 5 step)) (return 18)))
  (return (if (and (= step 13) (!= rc -100)) 14 (call-leaf ca-strand mgr run))))

;; 1 when a step has nothing to do: no unit or no operation for it, no slab to free, or no replay.
(def- ca-idle ((mgr (ptr adsp_ca_manager)) (run (ptr adsp_ca_run)) (step i64)) -> i64
  (let ((unit i64 (field-get adsp_ca_run unit run)))
    (return (cond ((or (= step 4) (= step 14)) (if (or (= unit 0) (= (field-get adsp_ca_manager stop_unit mgr) 0)) 1 0))
                  ((or (= step 5) (= step 15)) (if (or (= unit 0) (= (field-get adsp_ca_manager dispose_unit mgr) 0)) 1 0))
                  ((= step 8) (if (= (field-get adsp_ca_manager slab mgr) 0) 1 0))
                  ((= step 11) (if (= (field-get adsp_ca_run replay run) 0) 1 0))
                  ((= step 13) (if (= (field-get adsp_ca_manager create_and_start mgr) 0) 1 0))
                  (t 0)))))

;; Take the result of step, where 0 is success and step 0 begins, and return the next step for C. Zero
;; or a negative status ends the run. A missing or failed manager runs nothing. A started unit must
;; also keep the requested rate and stay within the admission ceiling.
(def adsp_s_cac_mgr_next ((mgr (ptr adsp_ca_manager mut)) (run (ptr adsp_ca_run mut)) (step i32) (rc i32)) -> i32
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
    (set! next (if (!= bad 0) (call-leaf ca-failed mgr run step bad) (call-leaf ca-after mgr run step)))
    (while (and (> next 0) (!= (call-leaf ca-idle mgr run next) 0))
      (set! next (call-leaf ca-after mgr run next)))
    (return next)))
