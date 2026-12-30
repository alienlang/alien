;;; Error texts and the report of them: one numbered list for the whole runtime.
;;;
;;; A status of the runtime is the number of a message, from 1 on. The first digit of a message is the ampk_err code, or 0
;;; for the status of the call that failed. Messages 1 to 31 are statuses of the leaves, 1 to 6 of ampk_open_layout, and 44
;;; to 47 those of ampk_sample_e10_core. The image errors begin at 48, those of ampk_whisper_meta_check at 55 and those of
;;; ampk_mtl_init_next at 86. 96 is that of an Apple runtime without the Metal objects.
;;;
;;; build_run.aln drops the lines that a target or profile can't report and writes the rest as one table of NUL-terminated
;; strings, in read-only memory on native targets. Nothing writes it, so threads may report at once and callers may keep
;; the address.
(const-cstr messages "1invalid weights mode
1eff_ctx must be >= 1
1vision max_input exceeds 4096
2layout overflow
2budget overflow
3model exceeds 4 GiB WebAssembly linear memory limit
1null model
4model lacks text STEP program
1Whisper encoder state not valid
1invalid prefill state or token count
1token id out of vocab range
1token violates Whisper prompt grammar
0STEP execution failed
1model not in READY state or null output
1invalid decode state or context full
1Whisper header incomplete
1Whisper header incomplete or already at end of text
1keep_pos out of range
4model lacks Whisper AUDIO_ENCODE program
1invalid PCM input or sample count
5non-finite PCM sample in audio_encode
8PCM_IN role unavailable
0AUDIO_ENCODE execution failed
4model lacks VAD_STEP program
1null pcm_512 or out_prob
5non-finite PCM sample in vad_step
8VAD roles unavailable
0VAD_STEP execution failed
5non-finite VAD output or state
4model is not a VAD model
2missing required program
1invalid Whisper history
1invalid reader
2invalid package size
2short prefix read
2prefix validation failed
2short read during hash verification
2trailing bytes past file size
2XXH64 hash mismatch
4Whisper runtime not linked
4vision runtime not linked
0Metal argmax command buffer failed
0Metal argmax failed
1invalid sampling arguments
1sampler scratch too small
5non-finite logit in sampler
9all tokens masked
4model lacks vision IMAGE_ENCODE program
1invalid image size or null output
1image exceeds max_input
1null image or invalid row stride
1image buffer shorter than its extent
1image span outside the WebAssembly ingress buffer
0IMAGE_ENCODE execution failed
2Whisper META tail malformed
2Whisper META tail out of bounds
2duplicate Whisper META key
2Whisper META key misaligned
2Whisper EOT key must have 1 id
2Whisper SOT key must have 1 id
2Whisper PREV key must have 1 id
2Whisper NOTS key must have 1 id
2Whisper BLANK key must have 1 id
2Whisper FIRST_TS key must have 1 id
2Whisper SUPPRESS exceeds cap
2Whisper TRANSCRIBE key must have 1 id
2Whisper TRANSLATE key must have 1 id
2Whisper LANGUAGES count invalid
2Whisper SOLM key must have 1 id
2Whisper PARAMS key must have 3 values
2missing required Whisper META key
2partial multilingual Whisper META keys
2Whisper eot/first_ts ordering invalid
2Whisper blank token must be a text token
2Whisper control id outside [eot, first_ts)
2Whisper task id outside [eot, first_ts)
2Whisper language id outside [eot, first_ts)
2Whisper suppress id outside [eot, first_ts)
2Whisper logit-rule params out of range
2Whisper non-speech suppression unsupported in v1
2Whisper named token ids collide
2Whisper model requires family-4 TOKENIZER
2Whisper model missing META tail keys
2Whisper blank token bytes must be single space
1null model
1invalid Metal init arguments
4invalid Metal qualification profile or binding
4plan outside Metal eligibility or envelope
4Metal MSL hash or compile options tag mismatch
3Metal init footprint query failed
4live Metal device family or name mismatch
3Metal init footprint allowance overflow
4weight span exceeds Metal maxBufferLength
4slab exceeds Metal maxBufferLength
3Metal init footprint exceeded allowance
4ampk_metal_host_s.o not linked")
(extern-c run-at ((p (ptr u8)) (off i64)) -> word "ampk_run_at") ; @native

(struct-layout ReportErr (code i32) (message c-ptr))
(def ampk_run_report ((e (ptr u32 mut)) (k i64) (rc i64)) -> i64
  (let ((i i64 0) (c i64 0))
    (if (= k 0) (return 0))
    (while (!= k 1)
      (if (= (at messages i) 0) (set! k (- k 1)))
      (set! i (+ i 1)))
    (set! c (- (at messages i) 48))
    (if (!= c 0) (set! rc c))
    (if (not (ptr-null? e))
      (let ((text i64 (+ i 1)))
        (set! text (run-at messages text)) ; @native
        (set! text (+ text (static-addr messages))) ; @wasm32
        (ptr-put-u32! e 0 (bit-and rc 0xffffffff))
        (ptr-put-u32! e (shr (offsetof ReportErr message) 2) (bit-and text 0xffffffff))
        (if (= (sizeof ReportErr) 16) (ptr-put-u32! e 3 (shr text 32)))))
    (return rc)))
