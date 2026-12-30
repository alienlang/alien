
;;; The speech and VAD programs: the FP bracket, the pool and the kernels that ampk_ops_speech_s.als asks for.
(extern-c whisper-admit ((m (ptr RunModelBytes)) (toks word) (n i64)) -> i64 "ampk_whisper_admit")
(extern-c whisper-meta-check ((m (ptr RunModelBytes)) (tail word) (n i64) (raw i64)) -> word "ampk_whisper_meta_check")
(extern-c speech-next ((op word) (on i64) (meta word) (plan word) (mem word) (ten word) (arena word) (an i64) (weights word) (wn i64)
                       (index i64) (vad i64)) -> i64 "ampk_speech_next")
(extern-c speech-task ((op word) (on i64) (tile word) (tn i64) (arena word) (an i64) (weights word) (wn i64) (scratch word) (sn i64)
                       (work word) (n i64) (twiddles word) (twn i64) (pos i64) (end i64)) -> i64 "ampk_speech_task")
(extern-c store-kv ((m word) (src word) (dst word) (dim word) (fmt word)) -> int "ampk_store_kv_row")
(extern-c log-tile ((tile word)) -> i64 "ampk_math_e10_log10_tile")

(def ampk_whisper_parse_meta ((m (ptr RunModelBytes)) (tail word) (n u64) (e (ptr RunErrBytes mut))) -> u32
  ;; Keep the checked slice in range even when the raw length has bit 63 set.
  (let ((k i64 (whisper-meta-check m tail (if (u> n 16777216) 16777216 n) n)))
    (return (if (= k 0) 0 (run-report e (+ k 54) 0)))))

;; Check tokens against the Whisper prompt grammar.
(def- admit ((m (ptr RunModelBytes)) (toks word) (n i64)) -> i64
  (return (if (= (run-meta m 0) 2) (whisper-admit m toks n) 0)))

;; Op of ampk_ops_speech_s.als with its six Views, then what every worker needs. A Tile has the weight, bias, 32 input and
;; 32 output pointers behind it.
(struct-layout SpeechOp (op u32) (flags u32) (mode u32) (phase u32) (items u32) (floor u32) (kv i64) (kv_size u64) (rest (array u64 18))
  (model u64) (arena u64) (an u64) (weights u64) (wn u64) (scratch u64) (scratch_size u64))
(struct-layout SpeechTile (base (array u64 4)) (kind u32) (rows u32) (outs u32) (dim u32) (floor u32) (pad u32) (w c-ptr) (bias c-ptr))

;; Run the operator at ctx from item pos on, with the Tile, its pointers and a workspace of 2400 floats at w, until a kernel
;; computed the Tile that the leaf asks for. Returns the next item, or minus a status. The last 800 floats hold twiddles.
(def- speech-step ((ctx (ptr RunTask)) (w (ptr RunTask)) (pos i64) (end i64)) -> i64
  (field-slice c RunTask b ctx)
  (field-slice v RunTask b w)
  (let ((next i64 (speech-task (bit-and (ptr-addr ctx) word-mask) (offsetof SpeechOp model) (bit-and (ptr-addr w) word-mask) (+ (sizeof SpeechTile) (* 64 (sizeof RunWord)))
                    (bit-and (load-u64 v 0) word-mask) (field-get SpeechOp an c 0) (bit-and (load-u64 v 8) word-mask) (field-get SpeechOp wn c 0)
                    (bit-and (load-u64 v 16) word-mask) (shr (field-get SpeechOp scratch_size c 0) 2) (bit-and (load-u64 v 24) word-mask) 2400
                    (bit-and (+ (load-u64 v 24) 6400) word-mask) 800 pos end))
        (rows i64 (field-get SpeechTile rows v 0)) (kind i64 (field-get SpeechTile kind v 0)) (r i64 0) (rc i64 0))
    (if (or (< next 0) (= kind 0)) (return next))
    (if (= kind 1)
      (progn
        (set! rc (gemm (field-get SpeechTile w v 0) (field-get SpeechTile bias v 0) (bit-and (+ (ptr-addr w) (sizeof SpeechTile)) word-mask)
                       (bit-and (+ (ptr-addr w) (+ (sizeof SpeechTile) (* 32 (sizeof RunWord)))) word-mask) rows (field-get SpeechTile dim v 0) 0
                       (field-get SpeechTile outs v 0)))
        (if (= rc 0) (log-tile (bit-and (ptr-addr w) word-mask)))
        (set! r rows)))
    (while (and (= rc 0) (< r rows))
      (let ((at i64 (+ (sizeof SpeechTile) (* (bit-and r 31) (sizeof RunWord)))))
        (set! rc (store-kv (bit-and (field-get SpeechOp model c 0) word-mask) (field-get RunWord p v at) (field-get RunWord p v (+ at (* 32 (sizeof RunWord))))
                           (field-get SpeechTile dim v 0) (field-get SpeechTile outs v 0))))
      (set! r (+ r 1)))
    (return (if (= rc 0) next (- 0 rc)))))

;; Run items [begin, end) of the operator at ctx.
(static-buf speech-space 10192 :align 16) ; @wasm32
(def- speech_worker ((ctx (ptr RunTask)) (tid u32) (begin u32) (end u32)) -> i32
  (local-buf speech-space 10192) ; @native
  (field-slice c RunTask b ctx)
  (let ((task (ptr RunTask) (task-at speech-space)) (pos i64 begin))
    (put-u64! speech-space 0 (field-get SpeechOp arena c 0))
    (put-u64! speech-space 8 (field-get SpeechOp weights c 0))
    (put-u64! speech-space 16 (+ (field-get SpeechOp scratch c 0) (* tid (field-get SpeechOp scratch_size c 0))))
    (put-u64! speech-space 24 (+ (ptr-addr task) 592))
    (call-leaf record-sp (field-get SpeechOp model c 0) tid (+ (ptr-addr task) 592)) ; @native
    (while (and (>= pos 0) (< pos end))
      (field-put! SpeechTile kind speech-space 0 0)
      (field-put! SpeechTile bias speech-space 0 0)
      (set! pos (call-leaf speech-step ctx task pos end)))
    (return (if (< pos 0) (- 0 pos) 0))))

;; Run an operator that both encoders share.
(static-buf op-space 336 :align 16) ; @wasm32
(def- shared-op ((m (ptr RunModelBytes)) (k i64)) -> i64
  (local-buf op-space 336) ; @native
  (field-put! EncOp model op-space 0 (ptr-addr m))
  (let ((c (ptr RunTask) (task-at op-space)))
    (call-leaf enc-op m k c)
    (let ((rc i64 (call-leaf ampk_exec_encoder_common_op m c))) (return (+ rc 0)))))

;; Run the Whisper encoder or, with vad = 1, the VAD step. Phase 1 repeats an operator.
(static-buf program-space 240 :align 16) ; @wasm32
(def ampk_exec_speech ((m (ptr RunModelBytes)) (vad i64)) -> i32
  (local-buf program-space 240) ; @native
  (field-slice v RunModelBytes b m)
  (let* ((task (ptr RunTask) (task-at program-space)) (c i64 (ptr-addr task)) (rc i64 0)
         (i i64 (load-u32 v (+ (offsetof RunModel audio_first_op) (* 8 (bit-and vad 1)))))
         (end i64 (+ i (load-u32 v (+ (offsetof RunModel audio_op_count) (* 8 (bit-and vad 1)))))) (r2 i64 (field-get RunModel r2_static v 0)) (kv i64 (field-get RunModel encoder_kv v 0))
         (mem i64 (field-get RunModel memplan_sec v 0)) (an i64 (shr (call-leaf quad mem) 2)) (wn i64 (shr (field-get RunModel weights_size v 0) 2))
         (weights i64 (field-get RunModel weights_base v 0)))
    ;; A program that failed in MEL_LOG left phase 1 in the static record of Wasm32. A frame starts zeroed.
    (field-put! SpeechOp phase program-space 0 0) ; @wasm32
    (field-put! SpeechOp kv program-space 0 (if (= kv 0) -1 (- kv r2)))
    (field-put! SpeechOp kv_size program-space 0 (field-get RunModel encoder_kv_size v 0))
    (field-put! SpeechOp model program-space 0 (ptr-addr m))
    (field-put! SpeechOp arena program-space 0 r2)
    (field-put! SpeechOp an program-space 0 an)
    (field-put! SpeechOp weights program-space 0 weights)
    (field-put! SpeechOp wn program-space 0 wn)
    (field-put! SpeechOp scratch program-space 0 (field-get RunModel r4_scratch v 0))
    (field-put! SpeechOp scratch_size program-space 0 (field-get RunLayout per_thread_scratch v (offsetof RunModel lay)))
    (while (and (= rc 0) (< i end))
      (set! rc (speech-next (bit-and c word-mask) (offsetof SpeechOp model) (field-get RunPrefix meta v (offsetof RunModel pi)) (field-get RunModel plan_sec v 0)
                            (bit-and mem word-mask) (field-get RunModel tensors_sec v 0) (bit-and r2 word-mask) an (bit-and weights word-mask) wn i vad))
      (if (= rc 0)
        (let ((mode i64 (field-get SpeechOp mode program-space 0)) (items i64 (field-get SpeechOp items program-space 0)))
          (set! rc (cond ((= mode 3) (call-leaf shared-op m i))
                         ((= mode 2) (run-par (bit-and (ptr-addr m) word-mask) (bit-and items word-mask) (leaf-addr speech_worker) (bit-and c word-mask) 0))
                         (else (call-leaf speech_worker task 0 0 items))))))
      (if (!= (field-get SpeechOp phase program-space 0) 1) (set! i (+ i 1))))
    (return rc)))
(def- quad ((p c-ptr)) -> i64 (return (ptr-load-u64 (ptr-cast p (ptr u64)) 0)))
