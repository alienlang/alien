;;; Android AAudio host adapter (API 29+): the platform operations of adsp_aaudio.h over the NDK's C functions.
;;; There is no C file beside it. Build with --hidden --allow-extern-c --verify-ir, and link the object with the
;;; AAudio core and libaaudio. Only adsp_aa_android_ops_init and adsp_aa_android_ops_destroy are exported. The six
;;; adsp_s_aa_host_* policy leaves stay hidden and make no C calls.
;;; NDK enumerators are plain numbers here. aaudio_host_leaf_sdk.aln lists them with every NDK prototype, and the
;;; suites compare that list with this file and with <aaudio/AAudio.h>.

;; struct adsp_aa_stream_info (36 B).
(struct-layout adsp_aa_stream_info
  (format i32) (sample_rate i32) (channel_count i32) (performance_mode i32) (sharing_mode i32)
  (frames_per_burst i32) (buffer_capacity i32) (buffer_size i32) (xrun_probe_result i32))

;; struct adsp_aa_platform_ops (64 B). out_stream is a void ** in C and a word here, since no leaf can store
;; through a pointer to a pointer.
(struct-layout adsp_aa_platform_ops
  (user c-ptr)
  (open_stream (c-fn ((user c-ptr) (ctx c-ptr) (req_rate u32) (speaker_chans u32) (h_max u32)
                      (out_info (ptr adsp_aa_stream_info mut)) (out_stream (ptr u64 mut))) -> i32))
  (start_stream (c-fn ((user c-ptr) (stream c-ptr)) -> i32))
  (get_state (c-fn ((user c-ptr) (stream c-ptr)) -> i32))
  (request_stop (c-fn ((user c-ptr) (stream c-ptr)) -> i32))
  (wait_for_state_change (c-fn ((user c-ptr) (stream c-ptr) (input_state i32) (next_state (ptr i32 mut)) (timeout_ns i64)) -> i32))
  (close_stream (c-fn ((user c-ptr) (stream c-ptr)) -> i32))
  (get_xrun_count (c-fn ((user c-ptr) (stream c-ptr)) -> i32)))

(extern-c create-builder ((out (ptr c-ptr mut))) -> i32 "AAudio_createStreamBuilder")
(extern-c set-direction ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setDirection")
(extern-c set-format ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setFormat")
(extern-c set-channels ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setChannelCount")
(extern-c set-rate ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setSampleRate")
(extern-c set-performance ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setPerformanceMode")
(extern-c set-sharing ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setSharingMode")
(extern-c set-capacity ((b c-ptr) (v i32)) -> void "AAudioStreamBuilder_setBufferCapacityInFrames")
(extern-c set-data-callback ((b c-ptr) (cb (c-fn ((stream c-ptr) (user c-ptr) (audio c-ptr) (frames i32)) -> i32)) (user c-ptr)) -> void
  "AAudioStreamBuilder_setDataCallback")
(extern-c set-error-callback ((b c-ptr) (cb (c-fn ((stream c-ptr) (user c-ptr) (error i32)) -> void)) (user c-ptr)) -> void
  "AAudioStreamBuilder_setErrorCallback")
(extern-c open-builder ((b c-ptr) (out (ptr c-ptr mut))) -> i32 "AAudioStreamBuilder_openStream")
(extern-c delete-builder ((b c-ptr)) -> i32 "AAudioStreamBuilder_delete")
(extern-c stream-burst ((s c-ptr)) -> i32 "AAudioStream_getFramesPerBurst")
(extern-c stream-capacity ((s c-ptr)) -> i32 "AAudioStream_getBufferCapacityInFrames")
(extern-c stream-buffer ((s c-ptr)) -> i32 "AAudioStream_getBufferSizeInFrames")
(extern-c stream-set-buffer ((s c-ptr) (n i32)) -> i32 "AAudioStream_setBufferSizeInFrames")
(extern-c stream-format ((s c-ptr)) -> i32 "AAudioStream_getFormat")
(extern-c stream-rate ((s c-ptr)) -> i32 "AAudioStream_getSampleRate")
(extern-c stream-channels ((s c-ptr)) -> i32 "AAudioStream_getChannelCount")
(extern-c stream-performance ((s c-ptr)) -> i32 "AAudioStream_getPerformanceMode")
(extern-c stream-sharing ((s c-ptr)) -> i32 "AAudioStream_getSharingMode")
(extern-c stream-xruns ((s c-ptr)) -> i32 "AAudioStream_getXRunCount")
(extern-c stream-state ((s c-ptr)) -> i32 "AAudioStream_getState")
(extern-c stream-start ((s c-ptr)) -> i32 "AAudioStream_requestStart")
(extern-c stream-stop ((s c-ptr)) -> i32 "AAudioStream_requestStop")
(extern-c stream-wait ((s c-ptr) (state i32) (next (ptr i32 mut)) (timeout_ns i64)) -> i32 "AAudioStream_waitForStateChange")
(extern-c stream-close ((s c-ptr)) -> i32 "AAudioStream_close")
(extern-c core-data-callback ((ctx c-ptr) (audio c-ptr) (frames i32)) -> i32 "adsp_aa_data_callback")
(extern-c core-error-callback ((ctx c-ptr) (error i32)) -> void "adsp_aa_error_callback")

;; Admit only requests that fit the AAudio builder's signed fields and channel limit.
(def adsp_s_aa_host_request_ok ((has_ctx i64) (rate i64) (channels i64) (max_frames i64) (max_channels i64)) -> i64
  (return (if (and (!= has_ctx 0) (> rate 0) (<= rate 2147483647)
                   (> channels 0) (<= channels max_channels)
                   (> max_frames 0) (<= max_frames 2147483647)) 1 0)))

;; Both a successful SDK status and a returned handle are needed before using it.
(def adsp_s_aa_host_handle_ok ((status i64) (has_handle i64)) -> i64
  (return (if (and (= status 0) (!= has_handle 0)) 1 0)))

;; Reject invalid capacities with -3. Otherwise request two bursts if they fit.
(def adsp_s_aa_host_buffer_request ((capacity i64) (burst i64) (max_frames i64)) -> i64
  (if (or (<= capacity 0) (> capacity max_frames)) (return -3))
  (return (if (and (> burst 0) (<= burst (sar capacity 1))) (* burst 2) capacity)))

;; A positive setBufferSizeInFrames result is already the effective size.
(def adsp_s_aa_host_buffer_set_ok ((size i64)) -> i64
  (return (if (> size 0) 1 0)))

;; Retry in shared mode on exclusive failure or a measured exclusive rate mismatch.
(def adsp_s_aa_host_retry_shared ((status i64) (has_info i64) (actual_rate i64) (requested_rate i64)) -> i64
  (return (if (or (!= status 0) (and (!= has_info 0) (!= actual_rate requested_rate))) 1 0)))

;; With no stream, start reports an invalid handle, state reports closed, and xruns are unavailable.
;; Stop, wait and close are successful no-ops (operation 0).
(def adsp_s_aa_host_no_stream ((operation i64)) -> i64
  (if (= operation 1) (return -892))
  (if (= operation 2) (return 12))
  (return (if (= operation 3) -1 0)))

;; AAudio's real-time data callback. The core reads everything it needs from its own context.
(def- on-data ((_stream c-ptr) (user c-ptr) (audio c-ptr) (frames i32)) -> i32
  (return (core-data-callback user audio frames)))

;; AAudio's error callback, which only asks the core for a teardown.
(def- on-error ((_stream c-ptr) (user c-ptr) (error i32)) -> void
  (core-error-callback user error))

;; Ask for low-latency float32 output (direction 0, format 2, performance mode 12) that calls back into ctx.
(def- configure ((b c-ptr) (ctx c-ptr) (rate i64) (channels i64) (h_max i64) (sharing i64)) -> void
  (set-direction b 0)
  (set-format b 2)
  (set-channels b channels)
  (set-rate b rate)
  (set-performance b 12)
  (set-sharing b sharing)
  (set-capacity b h_max)
  (set-data-callback b (leaf-addr on-data) ctx)
  (set-error-callback b (leaf-addr on-error) ctx))

;; Open one stream in a sharing mode and return its handle, or 0. A handle that comes with an error is closed here.
(def- open-handle ((ctx c-ptr) (rate i64) (channels i64) (h_max i64) (sharing i64)) -> c-ptr
  (let* ((builder c-ptr (null-ptr)) (stream c-ptr (null-ptr)) (made i64 (create-builder (slot-addr builder))))
    (if (= (call-leaf adsp_s_aa_host_handle_ok made builder) 0) (return 0))
    (call-leaf configure builder ctx rate channels h_max sharing)
    (let ((opened i64 (open-builder builder (slot-addr stream))))
      (delete-builder builder)
      (if (= (call-leaf adsp_s_aa_host_handle_ok opened stream) 0)
        (progn
          (if (!= stream 0) (stream-close stream))
          (return 0))))
    (return stream)))

;; Record what the device granted, in the order of the fields.
(def- read-info ((s c-ptr) (info (ptr adsp_aa_stream_info mut)) (burst i64) (cap i64) (size i64)) -> void
  (field-put! adsp_aa_stream_info format info (stream-format s))
  (field-put! adsp_aa_stream_info sample_rate info (stream-rate s))
  (field-put! adsp_aa_stream_info channel_count info (stream-channels s))
  (field-put! adsp_aa_stream_info performance_mode info (stream-performance s))
  (field-put! adsp_aa_stream_info sharing_mode info (stream-sharing s))
  (field-put! adsp_aa_stream_info frames_per_burst info burst)
  (field-put! adsp_aa_stream_info buffer_capacity info cap)
  (field-put! adsp_aa_stream_info buffer_size info size)
  (field-put! adsp_aa_stream_info xrun_probe_result info (stream-xruns s)))

;; Open one stream, shrink its buffer to about two bursts and fill info if there is one. Returns the handle, or 0
;; when the open failed or the capacity was unusable, in which case the stream is closed again.
(def- open-mode ((ctx c-ptr) (rate i64) (channels i64) (h_max i64) (sharing i64)
                 (info (ptr adsp_aa_stream_info mut))) -> c-ptr
  (let ((s c-ptr (call-leaf open-handle ctx rate channels h_max sharing)))
    (if (= s 0) (return 0))
    (let* ((burst i64 (stream-burst s)) (cap i64 (stream-capacity s))
           (want i64 (call-leaf adsp_s_aa_host_buffer_request cap burst h_max)))
      (if (< want 0)
        (progn
          (stream-close s)
          (return 0)))
      (let ((size i64 (stream-set-buffer s want)))
        (if (= (call-leaf adsp_s_aa_host_buffer_set_ok size) 0) (set! size (stream-buffer s)))
        (if (not (ptr-null? info)) (call-leaf read-info s info burst cap size))))
    (return s)))

;; Open a stream in exclusive mode (0), or in shared mode (1) when that fails or changes the rate. Two streams never
;; exist at once: an exclusive one that doesn't close ends the attempt with -2. 32 is ADSP_AA_MAX_CHANS.
(def- op-open ((_user c-ptr) (ctx c-ptr) (req_rate u32) (speaker_chans u32) (h_max u32)
               (out_info (ptr adsp_aa_stream_info mut)) (out_stream (ptr u64 mut))) -> i32
  (if (= (call-leaf adsp_s_aa_host_request_ok ctx req_rate speaker_chans h_max 32) 0) (return -1))
  (let* ((s c-ptr (call-leaf open-mode ctx req_rate speaker_chans h_max 0 out_info))
         (has_info i64 (if (ptr-null? out_info) 0 1))
         (rate i64 (if (and (!= s 0) (!= has_info 0)) (field-get adsp_aa_stream_info sample_rate out_info) 0)))
    (if (!= (call-leaf adsp_s_aa_host_retry_shared (if (= s 0) -1 0) has_info rate req_rate) 0)
      (progn
        (if (and (!= s 0) (!= (stream-close s) 0)) (return -2))
        (set! s (call-leaf open-mode ctx req_rate speaker_chans h_max 1 out_info))
        (if (= s 0) (return -1))))
    (ptr-put-u64! out_stream 0 s)
    (return 0)))

;; Start an open stream.
(def- op-start ((_user c-ptr) (stream c-ptr)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 1)))
  (return (stream-start stream)))

;; Read the state of a stream.
(def- op-state ((_user c-ptr) (stream c-ptr)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 2)))
  (return (stream-state stream)))

;; Ask a stream to stop.
(def- op-stop ((_user c-ptr) (stream c-ptr)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 0)))
  (return (stream-stop stream)))

;; Wait until a stream leaves input_state. The caller sees the new state even when the wait fails, and input_state
;; when AAudio reports none.
(def- op-wait ((_user c-ptr) (stream c-ptr) (input_state i32) (next_state (ptr i32 mut)) (timeout_ns i64)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 0)))
  (let* ((next i32 input_state) (rc i64 (stream-wait stream input_state (slot-addr next) timeout_ns)))
    (if (not (ptr-null? next_state)) (ptr-put-i32! next_state 0 next))
    (return rc)))

;; Close a stream and free its handle.
(def- op-close ((_user c-ptr) (stream c-ptr)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 0)))
  (return (stream-close stream)))

;; Read how often a stream ran dry.
(def- op-xruns ((_user c-ptr) (stream c-ptr)) -> i32
  (if (= stream 0) (return (call-leaf adsp_s_aa_host_no_stream 3)))
  (return (stream-xruns stream)))

;; View a void ** as the word it points to.
(def- as-word ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Fill the platform operations of an AAudio manager. The adapter keeps no state, so the host state is null.
(def adsp_aa_android_ops_init ((out_ops (ptr adsp_aa_platform_ops mut)) (out_host_state (ptr c-ptr mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? out_ops) (return -1))
  (field-put! adsp_aa_platform_ops user out_ops 0)
  (field-put! adsp_aa_platform_ops open_stream out_ops (leaf-addr op-open))
  (field-put! adsp_aa_platform_ops start_stream out_ops (leaf-addr op-start))
  (field-put! adsp_aa_platform_ops get_state out_ops (leaf-addr op-state))
  (field-put! adsp_aa_platform_ops request_stop out_ops (leaf-addr op-stop))
  (field-put! adsp_aa_platform_ops wait_for_state_change out_ops (leaf-addr op-wait))
  (field-put! adsp_aa_platform_ops close_stream out_ops (leaf-addr op-close))
  (field-put! adsp_aa_platform_ops get_xrun_count out_ops (leaf-addr op-xruns))
  (if (not (ptr-null? out_host_state))
    (let-mv ((word (ptr u64 mut)) (_n i64)) (call-leaf as-word (ptr-addr out_host_state))
      (ptr-put-u64! word 0 0)))
  (return 0))

;; Nothing to free, since the adapter keeps no state.
(def adsp_aa_android_ops_destroy ((host_state c-ptr)) -> void
  (attrs (visibility default))
  (return))
