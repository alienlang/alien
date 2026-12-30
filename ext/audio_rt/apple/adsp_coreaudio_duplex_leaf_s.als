;;; The CoreAudio duplex engine: the three functions that adsp_coreaudio_duplex.h declares, over the policy leaves
;;; below. There is no C file beside it. The public half enters and leaves the gate, calls the capture pull and the
;;; kernel, and moves both FIFOs. It reaches calloc and free only in init and destroy, so a callback allocates nothing.
;;; Build with --hidden --allow-extern-c --allow-fp-simd --verify-ir and the allowlist in ca-duplex-flags, and link
;;; adsp_gate.c, the FIFO leaf and the shared leaves. The adsp_s_cad_* leaves stay hidden.
;;; The layouts mirror adsp_coreaudio.h, adsp_coreaudio_duplex.h, adsp_fifo.h and adsp_gate.h, and the suite has a C
;;; compiler compare every size, offset and constant with them. The ThreadSanitizer build turns atomics into external
;;; calls, and the x86-64 verifier rejects a call to a private leaf that has one after any external call. So
;;; setup checks the FIFOs first, and the callback leaves keep their atomics in their own bodies.

;; Callback gate words. The embedded gate is a byte array below, so that a leaf can take a
;; checked slice of it for its atomics.
(struct-layout gate_words (word u32) (ready u32) (ever_opened u32))

;; A kernel's entry points. Only the typed ones are called here. The channel tables of process are the callback's
;; stack storage, so a kernel may read them but can't keep them.
(struct-layout adsp_kernel_vtable
  (abi_version c-ptr) (layout_hash c-ptr) (slab_bytes c-ptr) (slab_align c-ptr) (max_frames (c-fn () -> u32))
  (channels_in (c-fn () -> u32)) (channels_out (c-fn () -> u32)) (latency_frames c-ptr) (ring_capacity c-ptr)
  (init c-ptr) (param_set c-ptr) (table_set c-ptr) (bank_set c-ptr) (prefault c-ptr) (position c-ptr) (ring_push_n c-ptr)
  (process (c-fn ((slab u64) (ins (ptr u64) :borrowed) (outs (ptr u64) :borrowed) (frames u32)) -> i32))
  (process_interleaved c-ptr))

;; Relaxed telemetry counters shared by every shim.
(struct-layout shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))

;; Counters that only the duplex path keeps.
(struct-layout adsp_ca_duplex_stats
  (capture_pull_errors u64) (far_end_underflows u64) (send_drops u64) (ts_discontinuities u64)
  (valid_frames u64) (invalid_frames u64))

;; One platform buffer descriptor, the list that holds them, and the render timestamp.
(struct-layout adsp_ca_buffer (num_channels u32) (data_byte_size u32) (data c-ptr))
(struct-layout adsp_ca_buffer_list (num_buffers u32) (buffers c-ptr))
(struct-layout adsp_ca_timestamp (sample_time f64) (flags u32))

;; One stream's FIFO. Setup only checks it.
(struct-layout spsc_fifo
  (buf c-ptr) (cap_frames u32) (chans u32) (mask u32) (wr_idx u32 :align 128) (rd_idx u32 :align 128))

;; One duplex stream run. scratch is cap_buf through send_ilv_buf, which C declares as six adjacent
;; pointers: capture=0, far planar=1, far interleaved=2, validity=3, send planar=4, send interleaved=5.
(struct-layout adsp_ca_duplex_ctx
  (gate (array u8 12) :align 4) (h_max u32) (cap_chans u32) (far_chans u32) (spk_chans u32)
  (send_chans u32) (sample_rate u32) (vt adsp_kernel_vtable) (slab c-ptr) (max_frames u32)
  (pull_capture (c-fn ((user u64) (frames u32) (ts (ptr adsp_ca_timestamp)) (planes (ptr u64) :borrowed) (chans u32)) -> i32))
  (pull_user c-ptr) (far_fifo c-ptr) (send_fifo c-ptr) (scratch (array c-ptr 6))
  (last_sample_time f64) (last_frames u32) (ts_baseline_valid u32) (last_frame0_valid u32)
  (stats c-ptr) (dstats c-ptr))

;; Whole records as bytes, for the leaves that take slices.
(struct-layout ctx_bytes (b (array u8 320)))
(struct-layout stats_bytes (b (array u8 96)))
(struct-layout dstats_bytes (b (array u8 48)))

;; libc, the native gate and the FIFOs.
(extern-c c-calloc ((count u64) (size u64)) -> c-ptr "calloc")
(extern-c c-free ((p u64)) -> void "free")
(extern-c vtable-ok ((vt (ptr adsp_kernel_vtable)) (h_max u32)) -> i32 "adsp_validate_kernel_vtable")
(extern-c stats-record ((stats c-ptr) (frames u32)) -> void "adsp_shim_stats_record_frames")
(extern-c fifo-pop ((fifo c-ptr) (dst u64) (frames u32)) -> u32 "adsp_fifo_pop")
(extern-c fifo-push ((fifo c-ptr) (src u64) (frames u32)) -> u32 "adsp_fifo_push")

;; Shared shim leaves that get a table on the stack, which only a C call may take, and then the others.
(extern-c sh-ctx-init ((ctx (ptr adsp_ca_duplex_ctx mut)) (ctx_len i64) (vt (ptr adsp_kernel_vtable)) (vt_len i64) (ptrs (ptr u64)) (dims i64) (h_mf i64) (rate i64)) -> i64 "adsp_s_sh_ca_dup_ctx_init")
(extern-c sh-chunk-ptrs ((ctx (slice u8)) (bufs (slice u8)) (ins (ptr u64 mut)) (outs (ptr u64 mut)) (done i64)) -> i64 "adsp_s_sh_ca_dup_chunk_ptrs")
(extern-c sh-fill-ptrs ((ptrs (ptr u64 mut)) (base i64) (count i64) (stride i64) (start i64)) -> i64 "adsp_s_sh_fill_ptrs")
(extern-leaf adsp_s_sh_duplex_cfg_ok ((dims i64) (vt_io i64) (h_max i64) (rate i64) (in_cap i64)) -> i64)
(extern-leaf adsp_s_sh_fifo_ok ((fifo (slice u8)) (chans i64) (wr_rd i64) (lo i64) (hi i64)) -> i64)
(extern-leaf adsp_s_sh_ca_bufs_check ((bufs (slice u8)) (count i64) (want i64) (frames i64) (mode i64)) -> i64)
(extern-leaf adsp_s_sh_ca_dup_cb_gate ((stats (slice u8 mut)) (gate i64) (err i64)) -> i64)
(extern-leaf adsp_s_sh_ca_ts_step ((last_time (ptr f64 mut)) (last_frames (ptr u32 mut)) (baseline (ptr u32 mut)) (valid i64) (time f64) (frames i64)) -> i64)
(extern-leaf adsp_s_sh_val_fill ((val (ptr u32 mut)) (frames i64) (mode i64)) -> i64)
(extern-leaf adsp_s_sh_zero_u32 ((dst (ptr u32 mut)) (off i64) (n i64)) -> i64)
(extern-leaf adsp_s_sh_dup_far_finish ((ilv (ptr u32 mut)) (planar (ptr u32 mut)) (acct (slice u8 mut)) (fr_got i64) (ch_h i64) (off i64)) -> i64)
(extern-leaf adsp_s_sh_ca_dup_send_acct ((val (ptr u32)) (dstats (slice u8 mut)) (done i64)) -> i64)
(extern-leaf adsp_s_sh_interleave ((ilv (ptr u32 mut)) (planar (ptr u32)) (ch_h i64) (frames i64)) -> i64)

;; Pack two unsigned 32-bit counts for the shared shim leaves.
(def- pack-u32 ((lo i64) (hi i64)) -> i64 (return (bit-or lo (shl hi 32))))

;; Turn addresses that C stored in a struct, or that point into one, back into typed pointers.
(def- as-u32 ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- as-u32-pair ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- as-f64 ((addr i64)) -> (values (ptr f64 mut) i64) (return (values addr 0)))

;; Recover both counter blocks of a context. An absent block stays null.
(def- cad-counters ((ctx (ptr adsp_ca_duplex_ctx mut))) -> (values (ptr u64 mut) (ptr u64 mut))
  (return (values (field-get adsp_ca_duplex_ctx stats ctx) (field-get adsp_ca_duplex_ctx dstats ctx))))

;; Descriptors in a list, or -1 when it is absent or has no array.
(def- list-count ((list (ptr adsp_ca_buffer_list))) -> i64
  (if (or (ptr-null? list) (= (field-get adsp_ca_buffer_list buffers list) 0)) (return -1))
  (return (field-get adsp_ca_buffer_list num_buffers list)))

;; Check the speaker descriptors: mode 0 gives a status and mode 2 a mask of the valid channels.
(def- check-list ((ctx (ptr adsp_ca_duplex_ctx)) (list (ptr adsp_ca_buffer_list)) (frames i64) (mode i64)) -> i64
  (let ((count i64 (call-leaf list-count list)))
    (if (< count 0) (return (if (= mode 0) -50 0)))
    (let ((bufs (slice u8) (slice-from-addr (field-get adsp_ca_buffer_list buffers list) (* count (sizeof adsp_ca_buffer)))))
      (return (call-leaf adsp_s_sh_ca_bufs_check bufs count (field-get adsp_ca_duplex_ctx spk_chans ctx) frames mode)))))

;; Silence frames [start, frames) on every channel in mask that has a buffer in the list.
(def- silence-list ((list (ptr adsp_ca_buffer_list)) (mask i64) (start i64) (frames i64)) -> void
  (let ((count i64 (call-leaf list-count list)) (c i64 0) (m i64 mask))
    (if (< count 0) (return))
    (let ((bufs (slice u8) (slice-from-addr (field-get adsp_ca_buffer_list buffers list) (* count (sizeof adsp_ca_buffer)))))
      (while (and (!= m 0) (< c count))
        (let-mv ((dst (ptr u32 mut)) (_d i64)) (call-leaf as-u32 (field-get adsp_ca_buffer data bufs (* c (sizeof adsp_ca_buffer))))
          (if (and (!= (bit-and m 1) 0) (not (ptr-null? dst)))
            (call-leaf adsp_s_sh_zero_u32 dst start (- frames start))))
        (set! c (+ c 1))
        (set! m (shr m 1))))))

;; Check both FIFOs: their shape, their channel counts and their occupancy.
(def- fifos-ok ((far_addr i64) (far i64) (send_addr i64) (send i64)) -> i64
  (let ((far_fifo (slice u8) (slice-from-addr far_addr (sizeof spsc_fifo))))
    (let ((send_fifo (slice u8) (slice-from-addr send_addr (sizeof spsc_fifo))))
      (let ((far_wr i64 (atomic-load-u32 far_fifo (offsetof spsc_fifo wr_idx) :acquire))
            (far_rd i64 (atomic-load-u32 far_fifo (offsetof spsc_fifo rd_idx) :acquire))
            (send_wr i64 (atomic-load-u32 send_fifo (offsetof spsc_fifo wr_idx) :acquire))
            (send_rd i64 (atomic-load-u32 send_fifo (offsetof spsc_fifo rd_idx) :acquire)))
        (if (= (call-leaf adsp_s_sh_fifo_ok far_fifo far (call-leaf pack-u32 far_wr far_rd) 0 0) 0) (return 0))
        (return (call-leaf adsp_s_sh_fifo_ok send_fifo send (call-leaf pack-u32 send_wr send_rd) 0 0))))))

;; Check a stream against the channels its kernel reported. ptrs is slab, capture pull, its user pointer, the far-end
;; and send FIFOs, then the two optional counter blocks. A count over 255 can't fit the packed form. Returns the packed
;; channel counts, or 0 when a check fails. Every count is a word, since Apple packs 32-bit stack arguments and the
;; verifier can't follow a stack table past those.
(def- check-setup ((ptrs (ptr u64) :borrowed) (cap i64) (far i64) (spk i64) (send i64) (vt_in i64) (vt_out i64) (h_max i64) (rate i64)) -> i64
  (if (or (ptr-null? ptrs) (u> (bit-or (bit-or cap far) (bit-or spk send)) 255)) (return 0))
  (let ((dims i64 (bit-or (bit-or cap (shl far 8)) (bit-or (shl spk 16) (shl send 24))))
        (far_fifo i64 (ptr-load-u64 ptrs 3)) (send_fifo i64 (ptr-load-u64 ptrs 4)))
    (if (or (= (ptr-load-u64 ptrs 0) 0) (= (ptr-load-u64 ptrs 1) 0) (= far_fifo 0) (= send_fifo 0) (= far_fifo send_fifo)) (return 0))
    (if (= (call-leaf fifos-ok far_fifo far send_fifo send) 0) (return 0))
    (return (if (= (call-leaf adsp_s_sh_duplex_cfg_ok dims (call-leaf pack-u32 vt_in vt_out) h_max rate 0) 0) 0 dims))))

;; Fill a context from checked values. Returns 0 and leaves it alone when dims is 0 or a record is too short.
(def- fill-ctx ((ctx (ptr adsp_ca_duplex_ctx mut)) (ctx_len i64) (vt (ptr adsp_kernel_vtable)) (vt_len i64) (ptrs (ptr u64) :borrowed)
                (dims i64) (h_max i64) (max_frames i64) (rate i64)) -> i64
  (if (= dims 0) (return 0))
  (return (if (= (sh-ctx-init ctx ctx_len vt vt_len ptrs dims (call-leaf pack-u32 h_max max_frames) rate) 0) 1 0)))

;; Both steps of a setup over a caller's records and pointer table.
(def adsp_s_cad_setup ((ctx (ptr adsp_ca_duplex_ctx mut)) (ctx_len i64) (vt (ptr adsp_kernel_vtable)) (vt_len i64) (ptrs (ptr u64))
                       (cap u32) (far u32) (spk u32) (send u32) (vt_in u32) (vt_out u32) (h_max u32) (rate u32) (max_frames u32)) -> i32
  (if (ptr-null? ctx) (return 0))
  (let ((dims i64 (call-leaf check-setup ptrs cap far spk send vt_in vt_out h_max rate)))
    (return (call-leaf fill-ctx ctx ctx_len vt vt_len ptrs dims h_max max_frames rate))))

;; Samples in scratch buffer i.
(def adsp_s_cad_scratch_n ((ctx (ptr adsp_ca_duplex_ctx)) (i i64)) -> i64
  (return (* (field-get adsp_ca_duplex_ctx h_max ctx)
             (cond
               ((= i 0) (field-get adsp_ca_duplex_ctx cap_chans ctx))
               ((< i 3) (field-get adsp_ca_duplex_ctx far_chans ctx))
               ((= i 3) 1)
               (t (field-get adsp_ca_duplex_ctx send_chans ctx))))))

;; Install scratch buffer i and return the address it replaces, so init stores each allocation and
;; destruction takes each one back.
(def adsp_s_cad_scratch_swap ((ctx (ptr adsp_ca_duplex_ctx mut)) (i i64) (addr i64)) -> i64
  (let ((old i64 (field-at adsp_ca_duplex_ctx scratch ctx i)))
    (field-at-put! adsp_ca_duplex_ctx scratch ctx i addr)
    (return old)))

;; Step the sample-time baseline and return 1 when the clock jumped. An absent or invalid time clears it.
(def- step-time ((ctx (ptr adsp_ca_duplex_ctx mut)) (ts (ptr adsp_ca_timestamp)) (frames i64)) -> i64
  (let-mv ((last_time (ptr f64 mut)) (_t i64)) (call-leaf as-f64 (+ (ptr-addr ctx) (offsetof adsp_ca_duplex_ctx last_sample_time)))
    (let-mv ((last_frames (ptr u32 mut)) (baseline (ptr u32 mut)))
        (call-leaf as-u32-pair (+ (ptr-addr ctx) (offsetof adsp_ca_duplex_ctx last_frames))
                               (+ (ptr-addr ctx) (offsetof adsp_ca_duplex_ctx ts_baseline_valid)))
      (if (or (ptr-null? ts) (= (bit-and (field-get adsp_ca_timestamp flags ts) 1) 0))
        (return (call-leaf adsp_s_sh_ca_ts_step last_time last_frames baseline 0 0.0 frames)))
      (let-mv ((time (ptr f64 mut)) (_n i64)) (call-leaf as-f64 (+ (ptr-addr ts) (offsetof adsp_ca_timestamp sample_time)))
        (return (call-leaf adsp_s_sh_ca_ts_step last_time last_frames baseline 1 (ptr-load-f64 time 0) frames))))))

;; Admit, reject or finish a callback from the gate's answer, which is admitted=0, held=1, closed=2 or,
;; before the context is published, unready=3. 1 renders and 2 renders with frame zero invalid, after a gate
;; gap or a clock jump. Any other result is the callback's status, and the caller leaves the gate if it was admitted.
;; An oversized or empty list may be invalid, so the leaf doesn't read it. A closed gate silences the valid
;; channels of the rest, and so does an admitted bad list. An error, or an empty callback that saw either,
;; leaves a gap for the next callback.
(def adsp_s_cad_admit ((ctx (ptr adsp_ca_duplex_ctx mut)) (stats (slice u8 mut)) (flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp))
                       (list (ptr adsp_ca_buffer_list)) (frames u32) (gate i32) (took_gap i32)) -> i32
  (if (ptr-null? ctx) (return -10863))
  (if (= gate 3)
    (progn
      (if (>= (len stats) (sizeof shim_stats)) (atomic-xadd-u64! stats (offsetof shim_stats callbacks_rejected_unready) 1 :relaxed))
      (return -10863)))
  (let* ((err i64 (cond ((u> frames (field-get adsp_ca_duplex_ctx h_max ctx)) -10874)
                        ((= frames 0) 0)
                        (t (call-leaf check-list ctx list frames 0))))
         (act i64 (call-leaf adsp_s_sh_ca_dup_cb_gate stats gate err)))
    (if (and (> frames 0) (or (>= act 3) (and (= act 0) (= err -50))))
      (call-leaf silence-list list (call-leaf check-list ctx list frames 2) 0 frames))
    (if (= act 4)
      (progn
        (if (and (> frames 0) (not (ptr-null? flags))) (ptr-put-u32! flags 0 (bit-or (ptr-load-u32 flags 0) 16)))
        (return 0)))
    (if (!= act 0) (return (if (and (= act 1) (= err 0)) -10863 err)))
    (let ((jump i64 (call-leaf step-time ctx ts frames)))
      (field-slice gate_bytes adsp_ca_duplex_ctx gate ctx)
      (let-mv ((_st (ptr u64 mut)) (ds (ptr u64 mut))) (call-leaf cad-counters ctx)
        (if (and (!= jump 0) (not (ptr-null? ds)))
          (atomic-xadd-u64! ds (shr (offsetof adsp_ca_duplex_stats ts_discontinuities) 3) 1 :relaxed))
        (let ((gap i64 (bit-or took_gap jump)))
          (if (or (!= err 0) (and (= frames 0) (!= gap 0)))
            (atomic-fetch-or-u32! gate_bytes (offsetof gate_words word) 4 :relaxed))
          (if (and (!= err 0) (>= (len stats) (sizeof shim_stats)))
            (atomic-xadd-u64! stats
              (if (= err -50) (offsetof shim_stats callbacks_bad_buffers) (offsetof shim_stats callbacks_oversized)) 1 :relaxed))
          (return (cond ((!= err 0) err) ((= frames 0) 0) ((!= gap 0) 2) (t 1))))))))

;; Finish the capture and validity buses after the pull. A failed pull leaves silence, no valid frame and
;; a gap for the next callback. Otherwise the admit status marks frame zero invalid: status 2 is a gap,
;; status 1 renders the frame valid, so the callback passes the status itself.
(def adsp_s_cad_capture ((ctx (ptr adsp_ca_duplex_ctx mut)) (frames u32) (failed i32) (status i32)) -> void
  (let ((mode i64 (cond ((!= failed 0) 0) ((= status 2) 2) (t 1))) (c i64 0)
        (chans i64 (field-get adsp_ca_duplex_ctx cap_chans ctx)) (h_max i64 (field-get adsp_ca_duplex_ctx h_max ctx)))
    (field-put! adsp_ca_duplex_ctx last_frame0_valid ctx (if (= mode 1) 1 0))
    (let-mv ((cap (ptr u32 mut)) (val (ptr u32 mut)))
        (call-leaf as-u32-pair (field-at adsp_ca_duplex_ctx scratch ctx 0) (field-at adsp_ca_duplex_ctx scratch ctx 3))
      (call-leaf adsp_s_sh_val_fill val frames mode)
      (if (= failed 0) (return))
      (while (< c chans)
        (call-leaf adsp_s_sh_zero_u32 cap (* c h_max) frames)
        (set! c (+ c 1))))
    (field-slice gate adsp_ca_duplex_ctx gate ctx)
    (let-mv ((_st (ptr u64 mut)) (ds (ptr u64 mut))) (call-leaf cad-counters ctx)
      (if (not (ptr-null? ds))
        (atomic-xadd-u64! ds (shr (offsetof adsp_ca_duplex_stats capture_pull_errors) 3) 1 :relaxed))
      (atomic-fetch-or-u32! gate (offsetof gate_words word) 4 :relaxed))))

;; Finish the far-end bus after the callback popped got of its frames. A short block ends in counted silence.
(def adsp_s_cad_far ((ctx (ptr adsp_ca_duplex_ctx)) (dstats (slice u8 mut)) (frames u32) (got u32)) -> void
  (let-mv ((ilv (ptr u32 mut)) (planar (ptr u32 mut)))
      (call-leaf as-u32-pair (field-at adsp_ca_duplex_ctx scratch ctx 2) (field-at adsp_ca_duplex_ctx scratch ctx 1))
    (call-leaf adsp_s_sh_dup_far_finish ilv planar dstats (call-leaf pack-u32 frames got)
      (call-leaf pack-u32 (field-get adsp_ca_duplex_ctx far_chans ctx) (field-get adsp_ca_duplex_ctx h_max ctx))
      (offsetof adsp_ca_duplex_stats far_end_underflows))))

;; Build the kernel's channel tables for the next chunk and return its length. Zero ends the callback.
(def adsp_s_cad_chunk ((ctx (slice u8)) (list (ptr adsp_ca_buffer_list)) (ins (ptr u64 mut) :borrowed) (outs (ptr u64 mut) :borrowed) (frames u32) (done u32)) -> u32
  (let ((left i64 (- frames done)) (max_frames i64 (field-get adsp_ca_duplex_ctx max_frames ctx 0)))
    (if (= left 0) (return 0))
    (let ((bufs (slice u8) (slice-from-addr (field-get adsp_ca_buffer_list buffers list)
                                            (* (field-get adsp_ca_buffer_list num_buffers list) (sizeof adsp_ca_buffer)))))
      (sh-chunk-ptrs ctx bufs ins outs done))
    (return (if (< left max_frames) left max_frames))))

;; Count the validity of the rendered frames and interleave them for the send FIFO.
(def adsp_s_cad_send ((ctx (ptr adsp_ca_duplex_ctx)) (dstats (slice u8 mut)) (done u32)) -> void
  (let-mv ((val (ptr u32 mut)) (_v i64)) (call-leaf as-u32 (field-at adsp_ca_duplex_ctx scratch ctx 3))
    (call-leaf adsp_s_sh_ca_dup_send_acct val dstats done))
  (let-mv ((ilv (ptr u32 mut)) (planar (ptr u32 mut)))
      (call-leaf as-u32-pair (field-at adsp_ca_duplex_ctx scratch ctx 5) (field-at adsp_ca_duplex_ctx scratch ctx 4))
    (call-leaf adsp_s_sh_interleave ilv planar
      (call-leaf pack-u32 (field-get adsp_ca_duplex_ctx send_chans ctx) (field-get adsp_ca_duplex_ctx h_max ctx)) done)))

;; Finish an admitted callback that rendered done of its frames and pushed some of them to the send
;; FIFO. A short count means a kernel chunk failed, so the rest of every speaker channel becomes
;; silence and the next callback sees a gap. The whole output is silence only when the first chunk
;; failed. The callback releases the gate afterward.
(def adsp_s_cad_finish ((ctx (ptr adsp_ca_duplex_ctx mut)) (list (ptr adsp_ca_buffer_list)) (flags (ptr u32 mut))
                        (frames u32) (done u32) (pushed u32)) -> void
  (if (< done frames)
    (call-leaf silence-list list (- (shl 1 (field-get adsp_ca_duplex_ctx spk_chans ctx)) 1) done frames))
  (if (not (ptr-null? flags))
    (let ((old i64 (ptr-load-u32 flags 0)))
      (ptr-put-u32! flags 0 (if (= done 0) (bit-or old 16) (bit-and old 4294967279)))))
  (field-slice gate adsp_ca_duplex_ctx gate ctx)
  (let-mv ((st (ptr u64 mut)) (ds (ptr u64 mut))) (call-leaf cad-counters ctx)
    (if (< done frames) (atomic-fetch-or-u32! gate (offsetof gate_words word) 4 :relaxed))
    (if (and (< pushed done) (not (ptr-null? ds)))
      (atomic-xadd-u64! ds (shr (offsetof adsp_ca_duplex_stats send_drops) 3) (- done pushed) :relaxed))
    (if (ptr-null? st) (return))
    (if (< done frames)
      (atomic-xadd-u64! st (shr (offsetof shim_stats chunk_errors) 3) 1 :relaxed))
    (atomic-xadd-u64! st (shr (offsetof shim_stats callbacks_admitted) 3) 1 :relaxed)
    (if (> done 0)
      (atomic-xadd-u64! st (shr (offsetof shim_stats frames_rendered) 3) done :relaxed))))

;; View the context as bytes. The leaves below that also take a counter record get two addresses and name both views at
;; once, which is how the compiler knows that they are different records.
(def- as-ctx-bytes ((addr c-ptr)) -> (ptr ctx_bytes mut) (return (ptr-cast addr (ptr ctx_bytes mut))))

;; The address of an optional counter record, or the context's own when it is absent. Its reader then cuts it to
;; length 0, so nothing is counted.
(def- record-or-ctx ((record i64) (ctx (ptr adsp_ca_duplex_ctx))) -> i64 (return (if (= record 0) (ptr-addr ctx) record)))

;; Zero a whole context.
(def- clear-ctx ((bytes (ptr ctx_bytes mut))) -> void
  (field-slice b ctx_bytes b bytes)
  (slice-memset! b 0 0 (sizeof adsp_ca_duplex_ctx)))

;; Free the scratch buffers and clear the context, which must be closed and quiet. Null is fine.
(def adsp_ca_duplex_ctx_destroy ((ctx (ptr adsp_ca_duplex_ctx mut))) -> void (attrs (visibility default))
  (if (ptr-null? ctx) (return))
  (let ((i i64 0))
    (while (< i (countof adsp_ca_duplex_ctx scratch))
      (c-free (call-leaf adsp_s_cad_scratch_swap ctx i 0))
      (set! i (+ i 1))))
  (call-leaf clear-ctx (call-leaf as-ctx-bytes (ptr-addr ctx))))

;; Check the kernel and the stream, allocate the six scratch buffers and publish the context as ready. Returns 0, or
;; -1 when a check or an allocation fails. A refused setup leaves the context alone, and a failed allocation clears it.
(def adsp_ca_duplex_ctx_init
    ((ctx (ptr adsp_ca_duplex_ctx mut)) (vt (ptr adsp_kernel_vtable)) (slab c-ptr) (sample_rate u32) (h_max u32)
     (cap_chans u32) (far_chans u32) (spk_chans u32) (send_chans u32) (pull_capture c-ptr) (pull_user c-ptr)
     (far_fifo c-ptr) (send_fifo c-ptr) (stats c-ptr) (dstats c-ptr)) -> i32 (attrs (visibility default))
  (if (or (= (vtable-ok vt h_max) 0) (ptr-null? ctx)) (return -1))
  (alloca-fixed ptrs (array u64 7)
    (ptr-put-u64! ptrs 0 slab) (ptr-put-u64! ptrs 1 pull_capture) (ptr-put-u64! ptrs 2 pull_user)
    (ptr-put-u64! ptrs 3 far_fifo) (ptr-put-u64! ptrs 4 send_fifo) (ptr-put-u64! ptrs 5 stats) (ptr-put-u64! ptrs 6 dstats)
    (let* ((vt_in i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
           (vt_out i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt)))
           (max_frames i64 (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt)))
           (dims i64 (call-leaf check-setup ptrs cap_chans far_chans spk_chans send_chans vt_in vt_out h_max sample_rate)))
      (if (= (call-leaf fill-ctx ctx (sizeof adsp_ca_duplex_ctx) vt (sizeof adsp_kernel_vtable) ptrs dims h_max max_frames sample_rate) 0)
        (return -1))))
  (let ((i i64 0))
    (while (< i (countof adsp_ca_duplex_ctx scratch))
      (let ((buf c-ptr (c-calloc (call-leaf adsp_s_cad_scratch_n ctx i) 4)))
        (if (= buf 0) (progn (call-leaf adsp_ca_duplex_ctx_destroy ctx) (return -1)))
        (call-leaf adsp_s_cad_scratch_swap ctx i buf))
      (set! i (+ i 1))))
  (field-slice gate adsp_ca_duplex_ctx gate ctx)
  (atomic-store-u32! gate (offsetof gate_words ready) 1 :release)
  (return 0))

;; Enter a published gate as adsp_gate_try_enter does, returning admitted=0, held=1, closed=2, unready=3 or admitted
;; after a gap=4. Admission swaps the whole word to busy, which takes the gap it reports. A busy gate that is neither
;; closing nor marked gets a gap for its owner. A swap that fails retries from the word it saw, so a callback that
;; finds the owner gone is admitted instead of lost.
(def- gate-enter ((ctx (ptr adsp_ca_duplex_ctx mut))) -> i64
  (field-slice gate adsp_ca_duplex_ctx gate ctx)
  (if (= (atomic-load-u32 gate (offsetof gate_words ready) :acquire) 0) (return 3))
  (let ((cur i64 (atomic-load-u32 gate (offsetof gate_words word) :relaxed)) (seen i64 0))
    (while (= 0 0)
      (cond
        ((!= (bit-and cur 1) 0)
         (if (!= (bit-and cur 6) 0) (return 1))
         (set! seen (atomic-cas-u32! gate (offsetof gate_words word) cur (bit-or cur 4) :relaxed))
         (if (= seen cur) (return 1)))
        ((!= (bit-and cur 2) 0) (return 2))
        (t
         (set! seen (atomic-cas-u32! gate (offsetof gate_words word) cur 1 :acquire))
         (if (= seen cur) (return (bit-and cur 4)))))
      (set! cur seen)))
  (return 1))

;; Run admission over the context's counters, or over an empty slice when it has none.
(def- admit-in ((ctx (ptr adsp_ca_duplex_ctx mut)) (stats (ptr stats_bytes mut)) (flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp))
                (list (ptr adsp_ca_buffer_list)) (frames u32) (gate i64)) -> i64
  (field-slice all stats_bytes b stats)
  (slice-sub st all 0 (if (= (field-get adsp_ca_duplex_ctx stats ctx) 0) 0 (sizeof shim_stats)))
  (return (call-leaf adsp_s_cad_admit ctx st flags ts list frames (bit-and gate 3) (shr gate 2))))
(def- admit ((ctx c-ptr) (stats c-ptr) (flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp)) (list (ptr adsp_ca_buffer_list))
             (frames u32) (gate i64)) -> i64
  (return (call-leaf admit-in (ptr-cast ctx (ptr adsp_ca_duplex_ctx mut)) (ptr-cast stats (ptr stats_bytes mut)) flags ts list frames gate)))

;; Finish the far-end and send buses over the duplex counters, or over an empty slice when there are none.
(def- finish-far-in ((ctx (ptr adsp_ca_duplex_ctx)) (dstats (ptr dstats_bytes mut)) (frames u32) (got u32)) -> void
  (field-slice all dstats_bytes b dstats)
  (slice-sub ds all 0 (if (= (field-get adsp_ca_duplex_ctx dstats ctx) 0) 0 (sizeof adsp_ca_duplex_stats)))
  (call-leaf adsp_s_cad_far ctx ds frames got))
(def- finish-far ((ctx c-ptr) (dstats c-ptr) (frames u32) (got u32)) -> void
  (call-leaf finish-far-in (ptr-cast ctx (ptr adsp_ca_duplex_ctx mut)) (ptr-cast dstats (ptr dstats_bytes mut)) frames got))
(def- finish-send-in ((ctx (ptr adsp_ca_duplex_ctx)) (dstats (ptr dstats_bytes mut)) (done u32)) -> void
  (field-slice all dstats_bytes b dstats)
  (slice-sub ds all 0 (if (= (field-get adsp_ca_duplex_ctx dstats ctx) 0) 0 (sizeof adsp_ca_duplex_stats)))
  (call-leaf adsp_s_cad_send ctx ds done))
(def- finish-send ((ctx c-ptr) (dstats c-ptr) (done u32)) -> void
  (call-leaf finish-send-in (ptr-cast ctx (ptr adsp_ca_duplex_ctx mut)) (ptr-cast dstats (ptr dstats_bytes mut)) done))

;; Build the tables of the next chunk over the context's bytes.
(def- next-chunk ((ctx i64) (list (ptr adsp_ca_buffer_list)) (ins (ptr u64 mut) :borrowed) (outs (ptr u64 mut) :borrowed)
                  (frames u32) (done u32)) -> i64
  (let ((bytes (slice u8) (slice-from-addr ctx (sizeof adsp_ca_duplex_ctx))))
    (return (call-leaf adsp_s_cad_chunk bytes list ins outs frames done))))

;; Render one admitted block: capture, the far end, the kernel in chunks, the send FIFO and then the speaker tail. status
;; is admission's answer, which says whether frame zero is valid. outs holds the capture planes until the first
;; chunk's outputs replace them, and a chunk that fails ends the block. Both tables are this leaf's own stack
;; storage, so it makes the capture and kernel calls itself.
(def- render-block ((ctx (ptr adsp_ca_duplex_ctx mut)) (flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp))
                    (list (ptr adsp_ca_buffer_list)) (frames u32) (status i32)) -> void
  (stats-record (field-get adsp_ca_duplex_ctx stats ctx) frames)
  (alloca-fixed ins (array u64 32)
    (alloca-fixed outs (array u64 32)
      (sh-fill-ptrs outs (field-at adsp_ca_duplex_ctx scratch ctx 0) (field-get adsp_ca_duplex_ctx cap_chans ctx)
                    (* (field-get adsp_ca_duplex_ctx h_max ctx) 4) 0)
      (let ((failed i64 (call-fn-ptr (field-get adsp_ca_duplex_ctx pull_capture ctx) (field-get adsp_ca_duplex_ctx pull_user ctx)
                                     frames ts outs (field-get adsp_ca_duplex_ctx cap_chans ctx))))
        (call-leaf adsp_s_cad_capture ctx frames failed status))
      (call-leaf finish-far (ptr-addr ctx) (call-leaf record-or-ctx (field-get adsp_ca_duplex_ctx dstats ctx) ctx) frames
        (fifo-pop (field-get adsp_ca_duplex_ctx far_fifo ctx) (field-at adsp_ca_duplex_ctx scratch ctx 2) frames))
      (let ((done i64 0) (n i64 (call-leaf next-chunk (ptr-addr ctx) list ins outs frames 0)))
        (while (!= n 0)
          (if (!= (call-fn-ptr (field-get adsp_kernel_vtable process (ptr-field adsp_ca_duplex_ctx vt ctx))
                               (field-get adsp_ca_duplex_ctx slab ctx) ins outs n) 0) (break))
          (set! done (+ done n))
          (set! n (call-leaf next-chunk (ptr-addr ctx) list ins outs frames done)))
        (call-leaf finish-send (ptr-addr ctx) (call-leaf record-or-ctx (field-get adsp_ca_duplex_ctx dstats ctx) ctx) done)
        (call-leaf adsp_s_cad_finish ctx list flags frames done
          (fifo-push (field-get adsp_ca_duplex_ctx send_fifo ctx) (field-at adsp_ca_duplex_ctx scratch ctx 5) done))))))

;; The render callback. It returns -10863 without a published context and otherwise the status admission chose, and
;; it leaves the gate only when it entered. A host under the RT interposer enters that scope around the call, since a
;; leaf can't make it conditional.
(def adsp_ca_duplex_render_callback
    ((ctx (ptr adsp_ca_duplex_ctx mut)) (io_action_flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp)) (num_frames u32)
     (io_data (ptr adsp_ca_buffer_list mut))) -> i32 (attrs (visibility default))
  (if (ptr-null? ctx) (return -10863))
  (let* ((gate i64 (call-leaf gate-enter ctx)) (stats i64 (call-leaf record-or-ctx (field-get adsp_ca_duplex_ctx stats ctx) ctx))
         (status i64 (call-leaf admit (ptr-addr ctx) stats io_action_flags ts io_data num_frames gate)))
    (if (> status 0)
      (progn (call-leaf render-block ctx io_action_flags ts io_data num_frames status) (set! status 0)))
    (if (= (bit-and gate 3) 0)
      (progn
        (field-slice word adsp_ca_duplex_ctx gate ctx)
        (atomic-fetch-and-u32! word (offsetof gate_words word) (bit-not 1) :release)))
    (return status)))
