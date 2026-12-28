;;; ext/audio_rt/windows/adsp_wasapi_leaf_s.als -- Typed Alien-S state and decisions of the WASAPI shim (zero GC,
;;; zero libc, zero undefined symbols). `adsp_wasapi.c` keeps what the dialect cannot express: COM and kernel
;;; calls through function pointers, the allocation calls, and the FIFO and render copies that race detectors watch.
;;; The layouts below mirror the public structs of the same name, and the C file pins every field used here against
;;; the offsets in the generated header. `tests/audio_rt/windows/wasapi_leaf_s_test.aln` drives the real C ABI on top
;;; of this object. Build with `--hidden` on ELF, or `--target x86-64-windows` for COFF. A default `_WIN32` build
;;; uses the C copies at the end of `adsp_wasapi.h` until the native Windows gate passes.

;; The gate word holds BUSY (1), CLOSED (2) and GAP (4).
(struct-layout adsp_gate (word u32) (ready u32) (ever_opened u32))

;; Relaxed counters any thread may read.
(struct-layout adsp_shim_stats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64) (callbacks_rejected_held u64)
  (callbacks_oversized u64) (callbacks_bad_buffers u64) (chunk_errors u64) (ts_discontinuities u64)
  (gap_frames_marked u64) (frames_rendered u64) (restarts u64)
  (min_callback_frames u32) (max_callback_frames u32))

;; Capture FIFO: each index owns a 128-byte line.
(struct-layout adsp_spsc_fifo
  (buf c-ptr) (cap_frames u32) (chans u32) (mask u32)
  (wr_idx u32 :align 128) (rd_idx u32 :align 128))

;; State of one start, freed only by destroy.
(struct-layout adsp_wasapi_active_ctx
  (gate adsp_gate) (slab c-ptr) (slab_bytes u32) (slab_mlocked i32)
  (sample_rate u32) (share_mode u32) (max_frames u32) (channels_in u32) (channels_out u32)
  (has_validity_ch u32) (buffer_frames u32)
  (cap_fifo adsp_spsc_fifo) (cap_fifo_mem c-ptr) (in_chunk_buf c-ptr) (out_chunk_buf c-ptr) (cap_pack_buf c-ptr)
  (last_discontinuity_frames u32) (last_clean_frames u32) (retired_next c-ptr))

;; Stream manager: 18 kernel entry points, then the four COM clients.
(struct-layout adsp_wasapi_shim
  (vt (array c-ptr 18))
  (render_client_ctl c-ptr) (render_client c-ptr) (capture_client_ctl c-ptr) (capture_client c-ptr)
  (share_mode u32) (has_validity_ch u32) (quiesce_timeout_ns u64)
  (stats adsp_shim_stats) (active_ctx c-ptr) (retired_list c-ptr))

;; Method slots of the three COM facades, all pointer sized.
(struct-layout adsp_wasapi_audio_client_vtbl
  (get_buffer_size c-ptr) (get_current_padding c-ptr) (start c-ptr) (stop c-ptr) (reset c-ptr))
(struct-layout adsp_wasapi_render_client_vtbl (get_buffer c-ptr) (release_buffer c-ptr))
(struct-layout adsp_wasapi_capture_client_vtbl (get_next_packet_size c-ptr) (get_buffer c-ptr) (release_buffer c-ptr))

;; Type the address of a COM object or vtable that the host stored in the shim.
(def- as-words ((addr i64)) -> (values (ptr u64) i64)
  (return (values addr 0)))

;; First word at a nonzero address, else 0: the vtable of a COM object, or 0 for a missing one.
(def- com-vtbl ((obj i64)) -> i64
  (if (= obj 0) (return 0))
  (let-mv ((p (ptr u64)) (z i64)) (call-leaf as-words obj)
    (return (ptr-load-u64 p z))))

;; Whether the method at byte offset `at` of a nonzero vtable is present.
(def- has-method ((vtbl i64) (at i64)) -> i64
  (return (if (!= (call-leaf com-vtbl (+ vtbl at)) 0) 1 0)))

;; Add `n` to one relaxed counter, at offset `at` of the stats block.
(def- count ((sh (slice u8 mut)) (at i64) (n i64)) -> i64
  (return (atomic-xadd-u64! sh (+ (offsetof adsp_wasapi_shim stats) at) n :relaxed)))

;; Leave a gap mark for the next admitted period.
(def- mark-gap ((ctx (slice u8 mut))) -> i64
  (return (atomic-fetch-or-u32! ctx (offsetof adsp_gate word) 4 :relaxed)))

;; Whether a proposed shim can run: render needs its buffer methods (and padding in shared mode), capture is
;; all or nothing and needs its client, channels stay in 1..32 out and 0..32 in, and validity needs an input.
(def adsp_s_wasapi_init_ok ((sh (slice u8)) (ci i64) (co i64)) -> i64
  (let* ((mode i64 (field-get adsp_wasapi_shim share_mode sh 0))
         (rc i64 (call-leaf com-vtbl (field-get adsp_wasapi_shim render_client_ctl sh 0)))
         (rr i64 (call-leaf com-vtbl (field-get adsp_wasapi_shim render_client sh 0)))
         (cap_ctl i64 (field-get adsp_wasapi_shim capture_client_ctl sh 0))
         (cap i64 (field-get adsp_wasapi_shim capture_client sh 0)))
    (if (or (= rc 0) (= rr 0) (> mode 1)) (return 0))
    (if (= (call-leaf has-method rc (offsetof adsp_wasapi_audio_client_vtbl get_buffer_size)) 0) (return 0))
    (if (and (= mode 0) (= (call-leaf has-method rc (offsetof adsp_wasapi_audio_client_vtbl get_current_padding)) 0)) (return 0))
    (if (= (call-leaf has-method rr (offsetof adsp_wasapi_render_client_vtbl get_buffer)) 0) (return 0))
    (if (= (call-leaf has-method rr (offsetof adsp_wasapi_render_client_vtbl release_buffer)) 0) (return 0))
    (if (and (!= cap_ctl 0) (= (call-leaf com-vtbl cap_ctl) 0)) (return 0))
    (if (!= cap 0)
      (let ((cv i64 (call-leaf com-vtbl cap)))
        (if (or (= cap_ctl 0) (= cv 0)) (return 0))
        (if (= (call-leaf has-method cv (offsetof adsp_wasapi_capture_client_vtbl get_next_packet_size)) 0) (return 0))
        (if (= (call-leaf has-method cv (offsetof adsp_wasapi_capture_client_vtbl get_buffer)) 0) (return 0))
        (if (= (call-leaf has-method cv (offsetof adsp_wasapi_capture_client_vtbl release_buffer)) 0) (return 0))))
    (if (or (< ci 0) (> ci 32) (<= co 0) (> co 32)) (return 0))
    (return (if (and (!= (field-get adsp_wasapi_shim has_validity_ch sh 0) 0) (= ci 0)) 0 1))))

;; Capture ring frames for a render buffer of 1..16384 frames: the next power of two at or above four
;; buffers, and at least 256.
(def- ring-frames ((buf_frames i64)) -> i64
  (let ((cap i64 (shl 1 (- 64 (clz (- (shl buf_frames 2) 1))))))
    (return (if (< cap 256) 256 cap))))

;; Bytes of one chunk of `frames` by `chans` samples, rounded up to a 128-byte line.
(def- chunk-bytes ((frames i64) (chans i64)) -> i64
  (return (bit-and (+ (shl (* frames chans) 2) 127) -128)))

;; Lay out the sample memory of one start: render chunk, then with inputs the input chunk, pack scratch and ring.
;; Returns the bytes to allocate, or 0 for dimensions the shim refuses. Once `out_chunk_buf` holds that block, a
;; second call points the other buffers into it and sets up the FIFO, whose indices the zeroed context already clears.
(def adsp_s_wasapi_buffers ((ctx (slice u8 mut))) -> i64
  (let* ((mf i64 (field-get adsp_wasapi_active_ctx max_frames ctx 0)) (buf_frames i64 (field-get adsp_wasapi_active_ctx buffer_frames ctx 0))
         (ci i64 (field-get adsp_wasapi_active_ctx channels_in ctx 0)) (co i64 (field-get adsp_wasapi_active_ctx channels_out ctx 0))
         (base i64 (field-get adsp_wasapi_active_ctx out_chunk_buf ctx 0)) (fifo i64 (offsetof adsp_wasapi_active_ctx cap_fifo)))
    (if (or (u> (- buf_frames 1) 16383) (u> (- mf 1) 4095) (u> (- co 1) 31) (u> ci 32)) (return 0))
    (let* ((cap i64 (call-leaf ring-frames buf_frames)) (in_at i64 (call-leaf chunk-bytes mf co))
           (pack_at i64 (+ in_at (call-leaf chunk-bytes mf ci))) (ring_at i64 (+ pack_at (- pack_at in_at))))
      (if (and (!= base 0) (!= ci 0))
        (progn
          (field-put! adsp_wasapi_active_ctx in_chunk_buf ctx 0 (+ base in_at))
          (field-put! adsp_wasapi_active_ctx cap_pack_buf ctx 0 (+ base pack_at))
          (field-put! adsp_wasapi_active_ctx cap_fifo_mem ctx 0 (+ base ring_at))
          (field-put! adsp_spsc_fifo buf ctx fifo (+ base ring_at))
          (field-put! adsp_spsc_fifo cap_frames ctx fifo cap)
          (field-put! adsp_spsc_fifo chans ctx fifo ci)
          (field-put! adsp_spsc_fifo mask ctx fifo (- cap 1))))
      (return (+ ring_at (shl (* cap ci) 2))))))

;; Admit one period: returns the gap mark it consumed (0 or 1), or -1 after counting why it was refused. The ready
;; word is read first, with acquire, and the swap to BUSY acquires. A busy gate gets a gap mark for its owner. Every
;; failed swap retries from the word it saw, so a period that finds the owner gone is admitted instead of lost.
(def adsp_s_wasapi_admit ((sh (slice u8 mut)) (ctx (slice u8 mut))) -> i64
  (if (or (slice-null? ctx) (= (atomic-load-u32 ctx (offsetof adsp_gate ready) :acquire) 0))
    (progn (call-leaf count sh (offsetof adsp_shim_stats callbacks_rejected_unready) 1) (return -1)))
  (let ((cur i64 (atomic-load-u32 ctx (offsetof adsp_gate word) :relaxed)) (prev i64 0))
    (while (= 0 0)
      (cond
        ((= (bit-and cur 3) 0)
         (set! prev (atomic-cas-u32! ctx (offsetof adsp_gate word) cur 1 :acquire))
         (if (= prev cur)
           (progn
             (call-leaf count sh (offsetof adsp_shim_stats callbacks_admitted) 1)
             (field-put! adsp_wasapi_active_ctx last_discontinuity_frames ctx 0 0)
             (field-put! adsp_wasapi_active_ctx last_clean_frames ctx 0 0)
             (return (bit-and (shr cur 2) 1)))))
        ((= cur 1)
         (set! prev (atomic-cas-u32! ctx (offsetof adsp_gate word) 1 5 :relaxed))
         (if (= prev 1) (set! prev 5)))
        (t (call-leaf count sh (if (= (bit-and cur 1) 0) (offsetof adsp_shim_stats callbacks_rejected_closed) (offsetof adsp_shim_stats callbacks_rejected_held)) 1)
           (return -1)))
      (set! cur prev)))
  (return -1))

;; Account `n` capture frames. `flags` 0 counts them clean. An AUDCLNT_BUFFERFLAGS bit makes them one discontinuity,
;; and so does 8, which stands for frames the FIFO had no room for and leaves the next period a gap.
(def adsp_s_wasapi_tally ((sh (slice u8 mut)) (ctx (slice u8 mut)) (n i64) (flags i64)) -> i64
  (if (= flags 0)
    (progn
      (field-put! adsp_wasapi_active_ctx last_clean_frames ctx 0
        (bit-and (+ (field-get adsp_wasapi_active_ctx last_clean_frames ctx 0) n) 4294967295))
      (return 0)))
  (if (= flags 8) (call-leaf mark-gap ctx))
  (call-leaf count sh (offsetof adsp_shim_stats ts_discontinuities) 1)
  (call-leaf count sh (offsetof adsp_shim_stats gap_frames_marked) n)
  (field-put! adsp_wasapi_active_ctx last_discontinuity_frames ctx 0
    (bit-and (+ (field-get adsp_wasapi_active_ctx last_discontinuity_frames ctx 0) n) 4294967295))
  (return 0))

;; Pack packet frames [off, off + frames) (`span` = off | frames << 32) into interleaved FIFO order, adding the
;; section 8.5 validity channel when the stream has one. SILENT, or a packet shorter than its frame count,
;; writes zeros, and any flag clears validity. Returns `frames`, or 0 without writing when `dst` cannot hold them.
(def adsp_s_wasapi_pack ((ctx (slice u8)) (dst (slice u8 mut)) (raw (slice u8)) (flags i64) (span i64)) -> i64
  (let* ((ci i64 (field-get adsp_wasapi_active_ctx channels_in ctx 0))
         (has_val i64 (if (= (field-get adsp_wasapi_active_ctx has_validity_ch ctx 0) 0) 0 1))
         (audio i64 (- ci has_val)) (off i64 (bit-and span 4294967295)) (frames i64 (shr span 32)))
    (if (or (<= ci 0) (> ci 32) (u> (- frames 1) 16383) (u> off 1073741823)) (return 0))
    (if (< (len dst) (shl (* frames ci) 2)) (return 0))
    (let* ((src i64 (shl (* off audio) 2)) (bytes i64 (shl (* frames audio) 2))
           (silent i64 (if (or (!= (bit-and flags 2) 0) (< (len raw) (+ src bytes))) 1 0))
           (valid i64 (if (or (!= silent 0) (!= (bit-and flags 7) 0)) 0 1065353216))
           (d i64 0) (f i64 0) (c i64 0))
      (if (and (= silent 0) (= has_val 0)) (progn (slice-memcpy! dst 0 raw src bytes) (return frames)))
      (while (< f frames)
        (set! c 0)
        (while (< c audio)
          (put-u32! dst d (if (= silent 0) (load-u32 raw src) 0))
          (set! d (+ d 4)) (set! src (+ src 4)) (set! c (+ c 1)))
        (if (!= has_val 0) (progn (put-u32! dst d valid) (set! d (+ d 4))))
        (set! f (+ f 1)))
      (return frames))))

;; Complete a kernel input chunk after the FIFO gave `popped` frames: zero the rest, and clear the validity of
;; frame 0 when the gate left a gap. With a validity channel, count each frame invalidated here.
(def adsp_s_wasapi_fixup ((sh (slice u8 mut)) (ctx (slice u8)) (in_buf (slice u8 mut)) (popped i64) (chunk i64) (gap i64)) -> i64
  (let* ((ci i64 (field-get adsp_wasapi_active_ctx channels_in ctx 0)) (has_val i64 (field-get adsp_wasapi_active_ctx has_validity_ch ctx 0)) (marked i64 0))
    (if (or (<= ci 0) (> ci 32) (< popped 0) (< chunk popped) (> chunk 16384)) (return 0))
    (if (< (len in_buf) (shl (* chunk ci) 2)) (return 0))
    (slice-memset! in_buf (shl (* popped ci) 2) 0 (shl (* (- chunk popped) ci) 2))
    (if (= has_val 0) (return 0))
    (set! marked (- chunk popped))
    (if (and (!= gap 0) (> popped 0))
      (progn (put-u32! in_buf (shl (- ci 1) 2) 0) (set! marked (+ marked 1))))
    (if (> marked 0) (call-leaf count sh (offsetof adsp_shim_stats gap_frames_marked) marked))
    (return marked)))

;; Close an admitted period and return its status. Success counts the rendered frames. A failure marks a gap, and an
;; empty period (S_EMPTY) hands back the gap it consumed. The release of BUSY comes last.
(def adsp_s_wasapi_finish ((sh (slice u8 mut)) (ctx (slice u8 mut)) (status i64) (frames i64) (gap i64)) -> i64
  (if (= status 0) (call-leaf count sh (offsetof adsp_shim_stats frames_rendered) frames))
  (if (or (< status 0) (and (!= status 0) (!= gap 0))) (call-leaf mark-gap ctx))
  (atomic-fetch-and-u32! ctx (offsetof adsp_gate word) -2 :release)
  (return status))
