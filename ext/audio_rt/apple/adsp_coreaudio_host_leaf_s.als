;;; Apple host adapter for macOS HAL and iOS RemoteIO: the platform operations of adsp_coreaudio.h over the AudioToolbox
;;; C functions. There is no C file beside it. Build with --hidden --allow-extern-c --allow-fp-simd --verify-ir, and link
;;; the object with the CoreAudio core, AudioToolbox and one device module: adsp_coreaudio_macos_leaf_s.als for macOS or
;;; adsp_coreaudio_ios_leaf_s.als for iOS and its Simulator. Only adsp_ca_apple_ops_init and adsp_ca_apple_ops_destroy
;;; are exported. The eight adsp_s_cah_* policy leaves stay hidden and make no C calls.
;;; SDK enumerators are plain numbers here. coreaudio_host_leaf_sdk.aln lists them with every SDK prototype and layout,
;;; and the suites compare that list with this file and with <AudioToolbox/AudioToolbox.h>.

;; Match the SDK's AudioStreamBasicDescription layout on the supported 64-bit targets.
(struct-layout AdspCaStreamFormat
  (mSampleRate f64) (mFormatID u32) (mFormatFlags u32) (mBytesPerPacket u32)
  (mFramesPerPacket u32) (mBytesPerFrame u32) (mChannelsPerFrame u32)
  (mBitsPerChannel u32) (mReserved u32))

;; AudioComponentDescription.
(struct-layout AdspCaComponent (type u32) (subtype u32) (manufacturer u32) (flags u32) (flags_mask u32))

;; The host state: 1 for live output or 0 for manual rendering, and the component that plays it.
(struct-layout AdspCaHostState (live i64) (component AdspCaComponent))

;; AURenderCallbackStruct. Both fields are pointers in C and words here, since a leaf can't pass a struct that holds
;; pointers as the untyped data of a property.
(struct-layout AdspCaRenderCallback (proc u64) (ref u64))

;; AudioTimeStamp, with its SMPTE time as plain bytes.
(struct-layout AdspCaSdkTime
  (sample_time f64) (host_time u64) (rate_scalar f64) (word_clock u64) (smpte (array u8 24)) (flags u32) (reserved u32))

;; The start of AudioBufferList. Its AudioBuffer array follows at once.
(struct-layout AdspCaSdkBuffers (count u32) (pad u32))

;; The core's views of a timestamp and of a buffer list, and the start of its stream context.
(struct-layout adsp_ca_timestamp (sample_time f64) (flags u32))
(struct-layout adsp_ca_buffer_list (num_buffers u32) (buffers c-ptr))
(struct-layout AdspCaCtxHead (gate (array u8 12) :align 4) (h_max u32) (speaker_chans u32))

;; struct adsp_ca_platform_ops (32 B). out_unit_handle is a void ** in C and a word here, since no leaf can store
;; through a pointer to a pointer.
(struct-layout adsp_ca_platform_ops
  (user c-ptr)
  (create_and_start (c-fn ((user c-ptr) (ctx c-ptr) (sample_rate u32) (h_max u32) (out_eff_rate (ptr u32 mut))
                           (out_eff_max_slice (ptr u32 mut)) (out_unit_handle (ptr u64 mut))) -> i32))
  (stop_unit (c-fn ((user c-ptr) (unit_handle c-ptr)) -> i32))
  (dispose_unit (c-fn ((user c-ptr) (unit_handle c-ptr)) -> i32)))

(extern-c find-component ((after c-ptr) (desc (ptr AdspCaComponent))) -> c-ptr "AudioComponentFindNext")
(extern-c new-unit ((component c-ptr) (out (ptr c-ptr mut))) -> i32 "AudioComponentInstanceNew")
(extern-c dispose-unit ((unit c-ptr)) -> i32 "AudioComponentInstanceDispose")
(extern-c initialize-unit ((unit c-ptr)) -> i32 "AudioUnitInitialize")
(extern-c uninitialize-unit ((unit c-ptr)) -> i32 "AudioUnitUninitialize")
(extern-c start-unit ((unit c-ptr)) -> i32 "AudioOutputUnitStart")
(extern-c stop-unit ((unit c-ptr)) -> i32 "AudioOutputUnitStop")
(extern-c set-property ((unit c-ptr) (id u32) (scope u32) (element u32) (data (ptr void)) (size u32)) -> i32 "AudioUnitSetProperty")
(extern-c get-property ((unit c-ptr) (id u32) (scope u32) (element u32) (data c-ptr) (size (ptr u32 mut))) -> i32 "AudioUnitGetProperty")
(extern-c core-render ((ctx c-ptr) (action_flags (ptr u32 mut)) (ts (ptr adsp_ca_timestamp)) (frames u32) (in_opt c-ptr)
                       (io_data (ptr adsp_ca_buffer_list mut))) -> i32 "adsp_ca_render_callback")
(extern-c device-subtype () -> i64 "adsp_s_cah_device_subtype")
(extern-c c-calloc ((count u64) (size u64)) -> c-ptr "calloc")
(extern-c c-free ((p c-ptr)) -> void "free")

;; Build the planar float32 PCM client format, or return -1 for a short destination.
(def adsp_s_cah_pcm_format ((dst (slice u8 mut)) (rate i64) (channels i64)) -> i64
  (if (< (len dst) (sizeof AdspCaStreamFormat)) (return -1))
  (put-f64! dst (offsetof AdspCaStreamFormat mSampleRate) (i64->f64 rate))
  (field-put! AdspCaStreamFormat mFormatID dst 0 1819304813)
  (field-put! AdspCaStreamFormat mFormatFlags dst 0 41)
  (field-put! AdspCaStreamFormat mBytesPerPacket dst 0 4)
  (field-put! AdspCaStreamFormat mFramesPerPacket dst 0 1)
  (field-put! AdspCaStreamFormat mBytesPerFrame dst 0 4)
  (field-put! AdspCaStreamFormat mChannelsPerFrame dst 0 channels)
  (field-put! AdspCaStreamFormat mBitsPerChannel dst 0 32)
  (field-put! AdspCaStreamFormat mReserved dst 0 0)
  (return 0))

;; Check the effective channel count and the format properties the callback relies on.
(def adsp_s_cah_format_ok ((channels i64) (bits i64) (flags i64) (speakers i64)) -> i64
  (return (if (and (= channels speakers) (= bits 32) (= (bit-and flags 33) 33)) 1 0)))

;; Prefer a positive device rate from a successful property read. Publish the observed
;; values before rejecting a valid readback that exceeds the negotiated limits.
(def adsp_s_cah_readback ((client_rate f64) (device_rate f64) (device_status i64)
                         (sample_rate i64) (frames i64) (max_frames i64)
                         (out_rate (ptr u32 mut)) (out_frames (ptr u32 mut))) -> i64
  (let ((rate f64 (if (and (= device_status 0) (!= (f64-gt device_rate 0.0) 0)) device_rate client_rate)))
    (if (not (and (!= (f64-gt rate 0.0) 0) (!= (f64-le rate 4294967295.0) 0))) (return -10))
    (let ((rounded i64 (f64->i64 (f64+ rate 0.5))))
      (if (not (ptr-null? out_rate)) (ptr-put-u32! out_rate 0 rounded))
      (if (not (ptr-null? out_frames)) (ptr-put-u32! out_frames 0 frames))
      (return (if (or (!= rounded sample_rate) (> frames max_frames)) -12 0)))))

;; Require the context and sink for the AudioUnit handle before configuring it.
(def adsp_s_cah_create_ok ((host c-ptr) (context c-ptr) (out_unit c-ptr)) -> i64
  (return (if (or (= host 0) (= context 0) (= out_unit 0)) 0 1)))

;; Require both sinks before allocating the platform state.
(def adsp_s_cah_init_ok ((ops c-ptr) (out_host c-ptr)) -> i64
  (return (if (or (= ops 0) (= out_host 0)) 0 1)))

;; Live units use the device; manual GenericOutput is driven by the caller.
(def adsp_s_cah_live ((manual i64)) -> i64
  (return (if (= manual 0) 1 0)))

;; Stop plan: 0 for no unit, 1 for uninitialize only, 2 for stop then uninitialize.
;; A missing host state preserves the live-unit stop path.
(def adsp_s_cah_stop_action ((unit c-ptr) (live (ptr i64))) -> i64
  (if (= unit 0) (return 0))
  (if (ptr-null? live) (return 2))
  (return (if (= (ptr-load-i64 live 0) 0) 1 2)))

;; Failed disposal takes precedence because the callback may still hold its context.
(def adsp_s_cah_cleanup_error ((dispose_status i64) (error i64)) -> i64
  (return (if (= dispose_status 0) error -100)))

;; CoreAudio's real-time render callback. The core gets the timestamp and the buffer list in its own layouts, and a zero
;; time, no buffers or no flags where the SDK passes a null pointer.
(def- on-render ((ref c-ptr) (flags (ptr u32 mut)) (time (ptr AdspCaSdkTime)) (_bus u32) (frames u32)
                 (data (ptr AdspCaSdkBuffers mut))) -> i32
  (alloca-fixed ts adsp_ca_timestamp
    (alloca-fixed buffers adsp_ca_buffer_list
      (let ((action u32 0))
        (if (not (ptr-null? time))
          (progn
            (field-put! adsp_ca_timestamp sample_time ts (field-get AdspCaSdkTime sample_time time))
            (field-put! adsp_ca_timestamp flags ts (field-get AdspCaSdkTime flags time))))
        (if (not (ptr-null? data))
          (progn
            (field-put! adsp_ca_buffer_list num_buffers buffers (field-get AdspCaSdkBuffers count data))
            (field-put! adsp_ca_buffer_list buffers buffers (+ (ptr-addr data) (sizeof AdspCaSdkBuffers)))))
        (if (not (ptr-null? flags)) (set! action (ptr-load-u32 flags 0)))
        (let ((status i64 (core-render ref (slot-addr action) ts frames (null-ptr) buffers)))
          (if (not (ptr-null? flags)) (ptr-put-u32! flags 0 action))
          (return status))))))

;; Set the client format (property 8), the largest slice (14) and the callback (23) of a new unit, and initialize it.
;; Scope 0 is global, 1 input and 2 output. GenericOutput needs matching input and output formats, and a live unit keeps
;; the format of its device. Returns 0 or the error of the step that failed.
(def- configure ((unit c-ptr) (ctx c-ptr) (rate i64) (channels i64) (h_max i64) (live i64)) -> i64
  (alloca-fixed cb AdspCaRenderCallback
    (local-buf format (sizeof AdspCaStreamFormat))
    (let ((slice u32 h_max))
      (call-leaf adsp_s_cah_pcm_format format rate channels)
      (field-put! AdspCaRenderCallback proc cb (ptr-addr (leaf-addr on-render)))
      (field-put! AdspCaRenderCallback ref cb (ptr-addr ctx))
      (if (!= (set-property unit 8 1 0 format (sizeof AdspCaStreamFormat)) 0) (return -4))
      (if (and (= live 0) (!= (set-property unit 8 2 0 format (sizeof AdspCaStreamFormat)) 0)) (return -4))
      (if (!= (set-property unit 14 0 0 (slot-addr slice) 4) 0) (return -5))
      (if (!= (set-property unit 23 1 0 cb (sizeof AdspCaRenderCallback)) 0) (return -6))
      (return (if (= (initialize-unit unit) 0) 0 -7)))))

;; Read one stream format of an initialized unit. Returns the SDK status.
(def- read-format ((unit c-ptr) (scope i64) (format (ptr AdspCaStreamFormat mut) :borrowed)) -> i64
  (let ((size u32 (sizeof AdspCaStreamFormat)))
    (return (get-property unit 8 scope 0 format (slot-addr size)))))

;; Check what an initialized unit granted, and start a live one. Returns 0 or the error of the step that failed.
(def- check-and-start ((unit c-ptr) (rate i64) (channels i64) (h_max i64) (live i64)
                       (out_rate (ptr u32 mut)) (out_slice (ptr u32 mut))) -> i64
  (alloca-fixed client AdspCaStreamFormat
    (alloca-fixed device AdspCaStreamFormat
      (let ((frames u32 0) (size u32 4))
        (if (!= (call-leaf read-format unit 1 client) 0) (return -8))
        (if (!= (get-property unit 14 0 0 (slot-addr frames) (slot-addr size)) 0) (return -9))
        (if (= (call-leaf adsp_s_cah_format_ok (field-get AdspCaStreamFormat mChannelsPerFrame client)
                          (field-get AdspCaStreamFormat mBitsPerChannel client)
                          (field-get AdspCaStreamFormat mFormatFlags client) channels) 0) (return -10))
        (let* ((status i64 (if (!= live 0) (call-leaf read-format unit 2 device) -1))
               (client_rate f64 (ptr-load-f64 (ptr-field AdspCaStreamFormat mSampleRate client) 0))
               (device_rate f64 (ptr-load-f64 (ptr-field AdspCaStreamFormat mSampleRate device) 0))
               (error i64 (call-leaf adsp_s_cah_readback client_rate device_rate status rate frames h_max out_rate out_slice)))
          (if (!= error 0) (return error))
          (return (if (and (!= live 0) (!= (start-unit unit) 0)) -11 0)))))))

;; Create, configure and start one unit. A unit that fails after its creation is uninitialized if it got that far, and
;; disposed of.
(def- op-create ((user c-ptr) (ctx c-ptr) (sample_rate u32) (h_max u32) (out_eff_rate (ptr u32 mut))
                 (out_eff_max_slice (ptr u32 mut)) (out_unit_handle (ptr u64 mut))) -> i32
  (if (= (call-leaf adsp_s_cah_create_ok user ctx (ptr-addr out_unit_handle)) 0) (return -1))
  (ptr-put-u64! out_unit_handle 0 0)
  (let* ((state (ptr AdspCaHostState) (ptr-cast user (ptr AdspCaHostState)))
         (live i64 (field-get AdspCaHostState live state))
         (component c-ptr (find-component (null-ptr) (ptr-field AdspCaHostState component state))) (unit c-ptr (null-ptr)))
    (if (= component 0) (return -2))
    (if (or (!= (new-unit component (slot-addr unit)) 0) (= unit 0)) (return -3))
    (let* ((channels i64 (field-get AdspCaCtxHead speaker_chans (ptr-cast ctx (ptr AdspCaCtxHead))))
           (error i64 (call-leaf configure unit ctx sample_rate channels h_max live)))
      (if (= error 0)
        (progn
          (set! error (call-leaf check-and-start unit sample_rate channels h_max live out_eff_rate out_eff_max_slice))
          (if (= error 0)
            (progn
              (ptr-put-u64! out_unit_handle 0 unit)
              (return 0)))
          (uninitialize-unit unit)))
      (return (call-leaf adsp_s_cah_cleanup_error (dispose-unit unit) error)))))

;; Stop a live unit and uninitialize it. A manual one was never started.
(def- op-stop ((user c-ptr) (unit_handle c-ptr)) -> i32
  (let ((action i64 (call-leaf adsp_s_cah_stop_action unit_handle (ptr-cast user (ptr i64)))))
    (if (= action 0) (return 0))
    (if (and (= action 2) (!= (stop-unit unit_handle) 0)) (return -1))
    (return (if (= (uninitialize-unit unit_handle) 0) 0 -2))))

;; Dispose of a unit. After this succeeds no callback can run.
(def- op-dispose ((_user c-ptr) (unit_handle c-ptr)) -> i32
  (return (if (or (= unit_handle 0) (= (dispose-unit unit_handle) 0)) 0 -1)))

;; View a void ** as the word it points to.
(def- as-word ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Describe Apple's output component, type 'auou' by 'appl': the device's for live output, or 'genr' for manual rendering.
(def- describe ((desc (ptr AdspCaComponent mut)) (live i64)) -> void
  (field-put! AdspCaComponent type desc 1635086197)
  (field-put! AdspCaComponent subtype desc (if (!= live 0) (device-subtype) 1734700658))
  (field-put! AdspCaComponent manufacturer desc 1634758764))

;; Fill the platform operations of a CoreAudio manager, and allocate the host state that they share.
(def adsp_ca_apple_ops_init ((out_ops (ptr adsp_ca_platform_ops mut)) (out_host_state (ptr c-ptr mut)) (use_manual_render i32)) -> i32
  (attrs (visibility default))
  (if (= (call-leaf adsp_s_cah_init_ok (ptr-addr out_ops) (ptr-addr out_host_state)) 0) (return -1))
  (let* ((memory c-ptr (c-calloc 1 (sizeof AdspCaHostState))) (live i64 (call-leaf adsp_s_cah_live use_manual_render)))
    (if (= memory 0) (return -2))
    (let ((state (ptr AdspCaHostState mut) (ptr-cast memory (ptr AdspCaHostState mut))))
      (field-put! AdspCaHostState live state live)
      (call-leaf describe (ptr-field AdspCaHostState component state) live))
    (field-put! adsp_ca_platform_ops user out_ops memory)
    (field-put! adsp_ca_platform_ops create_and_start out_ops (leaf-addr op-create))
    (field-put! adsp_ca_platform_ops stop_unit out_ops (leaf-addr op-stop))
    (field-put! adsp_ca_platform_ops dispose_unit out_ops (leaf-addr op-dispose))
    (let-mv ((word (ptr u64 mut)) (_n i64)) (call-leaf as-word (ptr-addr out_host_state))
      (ptr-put-u64! word 0 memory))
    (return 0)))

;; Free the host state.
(def adsp_ca_apple_ops_destroy ((host_state c-ptr)) -> void
  (attrs (visibility default))
  (c-free host_state))
