;;; ext/ml_mobile/runtime/ampk_run_s.als -- Model state machines of the AMPK runtime: layout inputs, role binding,
;;; prefill, sampling, reset, audio, VAD and the read-only accessors. The modules that build_run.aln joins make the
;;; other calls: reader callbacks, kernels, the FP-environment bracket and Metal hooks.
;;;
;;; A status is a message number of ampk_run_text_s.als in bits 0..7 (0 for success) plus the roles to clear from bit 8 up, where
;;; role 0 stands for Region 3. The caller clears them because Region 3 can hold hundreds of megabytes.

;; Pointer-width word, and opaque spans of the structs mirrored below. mlm_abi_check.aln compares every named field
;; with its C counterpart on LP64 and Wasm32.
(struct-layout RunWord (p c-ptr))
(struct-layout RunQuads (a u64) (b u64) (c u64) (d u64) (e u64) (f u64) (g u64) (h u64))
(struct-layout RunWords (a u32) (b u32) (c u32) (d u32) (e u32) (f u32) (g u32) (h u32)
  (i u32) (j u32) (k u32) (l u32) (m u32) (n u32) (o u32) (p u32))
(struct-layout RunKilo (a RunWords) (b RunWords) (c RunWords) (d RunWords) (e RunWords) (f RunWords) (g RunWords)
  (h RunWords) (i RunWords) (j RunWords) (k RunWords) (l RunWords) (m RunWords) (n RunWords) (o RunWords) (p RunWords))

;; ampk_prefix_info, ampk_layout and ampk_tok_info.
(struct-layout RunPrefix (file_size u64) (count u64) (s0 RunQuads) (s1 RunQuads) (s2 RunQuads) (s3 RunQuads)
  (s4 RunQuads) (s5 RunQuads) (s6 RunQuads) (s7 RunQuads) (i0 u64) (i2 u64) (i4 u64) (i6 u32)
  (unknown_optional u64) (meta c-ptr))
(struct-layout RunLayout (r0 RunQuads) (r3_size u64) (r4_off u64) (r4_size u64) (r5_off u64) (r5_size u64)
  (slab_size u64) (per_thread_scratch u64) (kv_row_bytes u64) (kv_head_stride u64) (kv_side_stride u64)
  (kv_layer_stride u64) (plan_work_off u64) (rest0 RunQuads) (rest1 RunQuads) (eff_ctx u32) (eff_threads u32))
(struct-layout RunTok (sec c-ptr) (sec_size u64) (family u32) (vocab u32) (merges u32) (ranges u32) (blob_bytes u32)
  (specials u32) (special_bytes u32) (tok_tab_off u64) (merge_off u64) (range_off u64) (blob_off u64) (trie c-ptr)
  (trie_nodes u32) (has_user_defined u32) (vocab_idx c-ptr) (vocab_idx_len u32) (byte_tok RunKilo))

;; ampk_wpg_cache, ampk_metal_open_stats, and the prefix of ampk_model that the leaves use.
(struct-layout RunGrammar (len u32) (st u32) (hdr_len u32) (last_ts u32) (has_nots u32) (valid u32))
(struct-layout RunString32 (a u64) (b u64) (c u64) (d u64))
(struct-layout RunStats (active u32) (profile u32) (fallback_reason u32) (object_created u32)
  (residual_bytes u64) (step_metal_bytes u64) (gpu_family RunString32) (os_build RunString32) (allowance_bytes u64))
(struct-layout RunModel (state u32) (committed_pos u32) (eff_ctx u32) (eff_threads u32) (weights_mode u32)
  (ledger_slot u32) (has_tok u32) (max_stack_used u32) (slab_base c-ptr) (slab_size u64) (weights_base c-ptr)
  (weights_size u64) (weights_map_base c-ptr) (weights_map_size u64) (owned_bytes u64) (budget_b u64) (budget_b_cg u64)
  (pi RunPrefix) (lay RunLayout) (tok RunTok) (meta_sec c-ptr) (tensors_sec c-ptr) (plan_sec c-ptr) (memplan_sec c-ptr)
  (r2_static c-ptr) (r3_kv c-ptr) (r4_scratch c-ptr) (r0_bounce c-ptr)
  (role_ptr c-ptr) (tokens_in c-ptr) (pcm_in c-ptr) (rgb_in c-ptr) (logits_out c-ptr) (embedding_out c-ptr)
  (vad_prob_out c-ptr) (token_history c-ptr) (encoder_kv c-ptr) (vad_state c-ptr) (vad_stage c-ptr)
  (sampler_scratch c-ptr) (tokenizer_scratch c-ptr) (logit_mask c-ptr)
  (role_size RunQuads) (encoder_kv_size u64) (vad_state_size u64) (vad_stage_size u64) (sampler_scratch_size u64)
  (tokenizer_scratch_size u64) (logit_mask_size u64)
  (tier c-ptr) (pool c-ptr) (par_run c-ptr) (par_run_dyn c-ptr) (record_sp c-ptr)
  (step_first_op u32) (step_op_count u32) (audio_first_op u32) (audio_op_count u32) (vad_first_op u32)
  (vad_op_count u32) (image_first_op u32) (image_op_count u32) (enc_state u32)
  (wm RunKilo) (wm_tail RunWords) (wm_last0 u32) (wm_last1 u32) (wpg RunGrammar) (wpg_tent RunGrammar)
  (wasm_ingress_ptr c-ptr) (wasm_ingress_cap u32) (wasm_max_input u32) (wasm_ingress_valid u32) (ffi_tok_count u32)
  (ffi_emb_dim u32) (metal_ctx c-ptr) (metal_active u32) (metal_obj_created u32) (metal_stats RunStats)
  (metal_exec_step c-ptr) (metal_sample_argmax c-ptr))

;; Vision workspace for a square edge, including 64-byte-aligned coefficients, row ring and input row.
(def- run-vis-ws ((s i64)) -> i64
  (if (<= s 0) (return 0))
  (let* ((k i64 (+ (udiv 16384 s) 1)) (km i64 (if (< k 5) 5 k)))
    (return (+ (+ (* 2 (bit-and (+ (* 4 s) 63) -64)) (bit-and (+ (* 4 (* s km)) 63) -64))
               (+ (bit-and (+ (* 4 km) 63) -64) (+ (bit-and (+ (* 3 (* s km)) 63) -64) 12288))))))
(def ampk_open_vis_ws ((s i64)) -> i64 (return (call-leaf run-vis-ws s)))

;; View an address stored in the model as 32-bit words.
(def- run-words ((addr i64)) -> (values (ptr u32 mut) i64)
  (return (values addr 0)))

;; Check finiteness when requested, then copy n words and clear any remaining padding.
;; A missing destination is reported after validation, with no writes on either failure.
(def- run-transfer ((dst (ptr u32 mut)) (src (ptr u32)) (n i64) (end i64) (check i64) (result i64)) -> i64
  (let ((i i64 0))
    (if (!= check 0)
      (progn
        (while (< i check)
          (if (= (bit-and (ptr-load-u32 src i) 0x7f800000) 0x7f800000) (return -1))
          (set! i (+ i 1)))
        (if (ptr-null? dst) (return -2))
        (set! i 0)))
    (while (< i end)
      (ptr-put-u32! dst i (if (< i n) (ptr-load-u32 src i) 0))
      (set! i (+ i 1))))
  (return result))

;; Fill the zeroed size words of ampk_open_layout from a validated prefix: the six sections, Region 0, the vocabulary
;; index of a Llama merge tokenizer, the vision workspace and the stack or retained bytes, and clear the layout that the
;; layout leaf fills. The caller has the scratch and work sizes of the validators, and word 11 on Wasm32.
(def ampk_run_sizes ((pi (slice u8)) (out (slice u8 mut)) (lay (slice u8 mut)) (region0 i64) (stack i64) (scratch i64)
                     (work i64)) -> i64
  (if (or (< (len pi) (sizeof RunPrefix)) (< (len out) 104)) (return 0))
  (let ((i i64 0))
    (while (<= (+ i 8) (len lay))
      (put-u64! lay i 0)
      (set! i (+ i 8))))
  (put-u64! out 56 scratch)
  (put-u64! out 64 work)
  (let ((i i64 (offsetof RunPrefix s0)) (end i64 (+ (offsetof RunPrefix s0) (* 32 (load-u32 pi (offsetof RunPrefix count))))))
    (while (and (< i end) (< i (offsetof RunPrefix i0)))
      (let ((kind i64 (- (load-u32 pi i) 1)))
        (if (u< kind 6) (put-u64! out (* 8 kind) (load-u64 pi (+ i 16)))))
      (set! i (+ i 32))))
  (put-u64! out 48 region0)
  (put-u64! out 96 stack)
  (let-mv ((meta (ptr u32 mut)) (z i64)) (call-leaf run-words (field-get RunPrefix meta pi 0))
    (let ((vocab i64 (ptr-load-u32 meta 16)))
      (if (and (!= (load-u64 out 40) 0) (= (ptr-load-u32 meta 1) 1) (!= (ptr-load-u32 meta 41) 0) (<= vocab 262144))
        (put-u64! out 72 (* 4 vocab))))
    (if (= (ptr-load-u32 meta 0) 4) (put-u64! out 80 (call-leaf run-vis-ws (ptr-load-u32 meta 24)))))
  (return 1))

;; Reset grammar caches and return the caller's status. A nonzero mask also clears state and committed_pos.
;; The caller passes -1 to preserve enc_state.
(def- run-clear ((m (slice u8 mut)) (status i64) (encoder i64)) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel))) (return 7))
  (if (>= encoder 0) (field-put! RunModel enc_state m 0 (bit-and encoder 1)))
  (if (!= status 0) (put-u64! m 0 0))
  (put-u64! m (offsetof RunModel wpg) 0)
  (put-u64! m (+ (offsetof RunModel wpg) 8) 0)
  (put-u64! m (+ (offsetof RunModel wpg) 16) 0x100000000)
  (field-put! RunGrammar valid m (offsetof RunModel wpg_tent) 0)
  (return status))

;; Bind roles from the validated MEMPLAN and start with no encoder state. The caller clears the role words first.
(def ampk_run_init ((m (slice u8 mut)) (mp (slice u8))) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel)) (< (len mp) 16)) (return 7))
  (slice-sub v m 0 (sizeof RunModel))
  (let* ((nb i64 (load-u16 mp 8)) (r i64 (+ 16 (* 32 nb))) (end i64 (+ r (* 8 (load-u16 mp 10))))
         (base i64 (field-get RunModel r2_static v 0)))
    (while (< r end)
      (let* ((role i64 (load-u32 mp r)) (b i64 (load-u32 mp (+ r 4))))
        (set! role (bit-and role 65535))
        (if (and (u< (- role 1) 13) (< b nb))
          (progn
            (set! role (bit-and role 15))
            (set! b (* 32 b))
            (field-put! RunWord p v (+ (offsetof RunModel role_ptr) (* role (sizeof RunWord))) (+ base (load-u64 mp (+ 24 b))))
            (put-u64! v (+ (offsetof RunModel role_size) (* 8 role)) (load-u64 mp (+ 32 b))))))
      (set! r (+ r 8))))
  (return (call-leaf run-clear m 0 0)))

;; Share the STEP and encoder gates. Mode 0 resets to arg tokens, mode 1 admits a prefill of arg tokens,
;; and mode 2 admits sampling or decoding with arg indicating valid output arguments.
(def- run-admit ((m (slice u8 mut)) (arg i64) (decode i64) (mode i64)) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel))) (return 7))
  (let-mv ((meta (ptr u32 mut)) (z i64))
      (call-leaf run-words (field-get RunPrefix meta m (offsetof RunModel pi)))
    (let ((kind i64 (ptr-load-u32 meta 0)))
      (if (or (u>= (- kind 1) 2) (= (field-get RunModel step_op_count m 0) 0)) (return 8))
      (if (and (= kind 2) (or (!= (field-get RunModel enc_state m 0) 1)
                              (and (= mode 1) (= (load-u32 m (offsetof RunModel wm)) 0)))) (return 9))

      (let ((state i64 (field-get RunModel state m 0))
            (pos i64 (field-get RunModel committed_pos m 0))
            (ctx i64 (field-get RunModel eff_ctx m 0)))
        (if (= mode 0)
          (progn
            (if (u> arg pos) (return 18))
            ;; Include the Region 3 KV bit (0x100) with the decoder roles.
            (if (= arg 0) (return (call-leaf run-clear m 0x389300 -1)))
            (if (< arg pos)
              (progn
                (field-put! RunGrammar valid m (offsetof RunModel wpg) 0)
                (field-put! RunGrammar valid m (offsetof RunModel wpg_tent) 0)))
            (put-u64! m 0 (bit-or (shl arg 32) 2))
            (return 0)))
        (if (= mode 1)
          (return (if (or (= state 3) (u>= (- arg 1) (- ctx pos))) 10 0)))
        (if (or (!= state 1) (= arg 0) (and (!= decode 0) (>= pos ctx))) (return (+ 14 decode))))))
  (return 0))

;; Whether toks[0..n) fit after the committed tokens and belong to the vocabulary. Null tokens are reported first, even
;; for a null model.
(def ampk_run_prefill ((m (slice u8 mut)) (toks (ptr u32)) (n i64)) -> i64
  (if (ptr-null? toks) (return 10))
  (let ((bad i64 (call-leaf run-admit m n 0 1)) (i i64 0))
    (if (!= bad 0) (return bad))
    (let-mv ((meta (ptr u32 mut)) (z i64))
        (call-leaf run-words (field-get RunPrefix meta m (offsetof RunModel pi)))
      (let ((vocab i64 (ptr-load-u32 meta 16)))
        (while (< i n)
          (if (>= (ptr-load-u32 toks i) vocab) (return 11))
          (set! i (+ i 1))))))
  (return 0))

;; Commit n tokens with their grammar state after STEP returned rc, or poison the model.
(def ampk_run_commit ((m (slice u8 mut)) (n i64) (rc i64)) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel))) (return 7))
  (let ((tent i64 (field-get RunGrammar valid m (offsetof RunModel wpg_tent))))
    (field-put! RunGrammar valid m (offsetof RunModel wpg_tent) 0)
    (if (!= rc 0) (progn (field-put! RunModel state m 0 3) (return 13)))
    (if (!= tent 0)
      (progn
        (put-u64! m (offsetof RunModel wpg) (load-u64 m (offsetof RunModel wpg_tent)))
        (put-u64! m (+ (offsetof RunModel wpg) 8) (load-u64 m (+ (offsetof RunModel wpg_tent) 8)))
        (put-u64! m (+ (offsetof RunModel wpg) 16)
          (bit-or 0x100000000 (load-u32 m (+ (offsetof RunModel wpg_tent) 16)))))))
  (field-put! RunModel committed_pos m 0 (bit-and (+ n (field-get RunModel committed_pos m 0)) 0xffffffff))
  (field-put! RunModel state m 0 1)
  (return 0))

;; Admit sampling or decoding before C replays the Whisper grammar.
(def ampk_run_ready ((m (slice u8 mut)) (args i64) (decode i64)) -> i64
  (return (call-leaf run-admit m args decode 2)))

;; Whether Metal may pick the largest logit: it is active, no mask applies and the valid sampling arguments s are greedy
;; without a penalty. The sampler reports invalid ones, and an empty vocabulary.
(def ampk_run_greedy ((m (slice u8)) (s (slice u8))) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel)) (< (len s) 48)) (return 0))
  (let-mv ((meta (ptr u32 mut)) (z i64))
      (call-leaf run-words (field-get RunPrefix meta m (offsetof RunModel pi)))
    (let ((min i64 (load-u64 s 24)) (vocab i64 (ptr-load-u32 meta 16)))
      (return (if (and (!= (field-get RunModel metal_active m 0) 0) (= (field-get RunModel logit_mask m 0) 0)
                       (= (shl (load-u64 s 0) 1) 0) (= (load-u64 s 32) 0x3FF0000000000000)
                       (!= vocab 0) (<= (load-u32 s 8) vocab) (u< (- (load-u64 s 16) 1) 0x3FF0000000000000)
                       (or (= (shl min 1) 0) (u<= min 0x3FF0000000000000))) 1 0)))))

;; Keep the first keep tokens. Logits stay invalid until the next prefill.
(def ampk_run_reset ((m (slice u8 mut)) (keep i64)) -> i64
  (return (call-leaf run-admit m keep 0 0)))

;; Check a Whisper window or, with vad = 1, a VAD frame, then copy it to the PCM input role. A null pcm or VAD output is an
;; invalid length. Non-finite PCM or a missing input role also discards the previous encoding.
(def ampk_run_pcm ((m (slice u8 mut)) (pcm (ptr u32)) (n i64) (out c-ptr) (vad i64)) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel))) (return 7))
  (let ((win i64 512) (base i64 (+ 19 (* 5 vad))) (dst i64 (field-get RunModel pcm_in m 0)))
    (let-mv ((meta (ptr u32 mut)) (z i64))
        (call-leaf run-words (field-get RunPrefix meta m (offsetof RunModel pi)))
      (if (or (!= (ptr-load-u32 meta 0) (+ 2 vad))
              (= (if (= vad 0) (field-get RunModel audio_op_count m 0)
                               (field-get RunModel vad_op_count m 0)) 0)) (return base))
      (if (= vad 0) (set! win (ptr-load-u32 meta 23))))
    (if (or (ptr-null? pcm) (u>= (- n 1) win) (and (!= vad 0) (or (!= n win) (= out 0)))) (return (+ base 1)))
    (if (and (!= vad 0)
             (or (= (field-get RunModel vad_prob_out m 0) 0)
                 (= (field-get RunModel vad_state m 0) 0)
                 (= (field-get RunModel vad_stage m 0) 0)))
      (set! dst 0))
    (let-mv ((in (ptr u32 mut)) (z i64)) (call-leaf run-words dst)
      (let ((rc i64 (call-leaf run-transfer in pcm n win n 0)))
        (if (= rc 0) (return 0))
        ;; Audio failures clear the decoder and role 8 (ENCODER_KV).
        (if (= vad 0) (return (call-leaf run-clear m (- 0x399314 rc) 0)))
        (return (- 25 rc))))))

;; A new encoding always starts an empty decoder.
(def ampk_run_audio_end ((m (slice u8 mut)) (rc i64)) -> i64
  (return (call-leaf run-clear m (if (= rc 0) 0x389300 0x399317) (if (= rc 0) 1 0))))

;; Publish the probability and the staged LSTM state together, and only when both are finite.
(def ampk_run_vad_end ((m (slice u8)) (out (ptr u32 mut)) (rc i64)) -> i64
  (if (!= rc 0) (return 28))
  (if (< (len m) (+ (offsetof RunModel vad_stage_size) 8)) (return 7))
  (let-mv ((prob (ptr u32 mut)) (x i64)) (call-leaf run-words (field-get RunModel vad_prob_out m 0))
    (let-mv ((stage (ptr u32 mut)) (y i64)) (call-leaf run-words (field-get RunModel vad_stage m 0))
      (if (= (bit-and (ptr-load-u32 prob 0) 0x7f800000) 0x7f800000) (return 29))
      (let-mv ((state (ptr u32 mut)) (z i64)) (call-leaf run-words (field-get RunModel vad_state m 0))
        (let ((n i64 (shr (field-get RunModel vad_state_size m 0) 2))
              (check i64 (shr (field-get RunModel vad_stage_size m 0) 2)))
          (if (!= (call-leaf run-transfer state stage n n check 0) 0) (return 29)))))
    (ptr-put-u32! out 0 (ptr-load-u32 prob 0)))
  (return 0))

;; Clear the VAD roles 2, 6, 9 and 10.
(def ampk_run_vad_reset ((m (slice u8))) -> i64
  (if (or (slice-null? m) (< (len m) (sizeof RunModel))) (return 7))
  (let-mv ((meta (ptr u32 mut)) (z i64))
      (call-leaf run-words (field-get RunPrefix meta m (offsetof RunModel pi)))
    (return (if (= (ptr-load-u32 meta 0) 3) 0x64400 30))))

;; Load the pointer-width word at an address.
(def- run-ref ((addr i64)) -> i64
  (let-mv ((v (ptr u32 mut)) (z i64)) (call-leaf run-words addr)
    (if (= (sizeof RunWord) 4) (return (ptr-load-u32 v z)))
    (return (bit-or (ptr-load-u32 v 0) (shl (ptr-load-u32 v 1) 32)))))

;; The word of META at off, and the size of the section of a kind.
(def ampk_run_meta ((m (ptr u32)) (off i64)) -> u32
  (let-mv ((meta (ptr u32 mut)) (z i64))
      (call-leaf run-words (+ off (call-leaf run-ref (+ (ptr-addr m) (+ (offsetof RunModel pi) (offsetof RunPrefix meta))))))
    (return (ptr-load-u32 meta z))))
;; Fill the geometry of the full attention leaf, words 32 to 40 of the encoder operator c, for `rows` query rows: the
;; strides of its four operands, rows, heads, KV heads, head dimension and T_src. Returns the number of pool items.
(def ampk_run_attn ((m (ptr u32)) (c (slice u8 mut)) (rows i64)) -> i64
  (if (< (len c) 336) (return 0))
  (let-mv ((meta (ptr u32 mut)) (z i64))
      (call-leaf run-words (call-leaf run-ref (+ (ptr-addr m) (+ (offsetof RunModel pi) (offsetof RunPrefix meta)))))
    (let ((kv i64 (ptr-load-u32 meta 14)))
      (put-u64! c 256 (load-u64 c 16)) (put-u64! c 264 (load-u64 c 48))
      (put-u64! c 272 (load-u64 c 80)) (put-u64! c 280 (load-u64 c 112))
      (put-u64! c 288 rows) (put-u64! c 296 (ptr-load-u32 meta 13)) (put-u64! c 304 kv)
      (put-u64! c 312 (ptr-load-u32 meta 15)) (put-u64! c 320 (ptr-load-u32 meta 22))
      (return (* (shr (+ rows 3) 2) kv)))))
(def ampk_run_section ((m (ptr u32)) (kind i64)) -> i64
  (let ((at i64 (shl (bit-and (ptr-load-u32 m (+ kind (shr (+ (offsetof RunModel pi) (offsetof RunPrefix i0)) 2))) 15) 3)))
    (return (bit-or (ptr-load-u32 m (+ at (shr (+ (offsetof RunModel pi) (+ (offsetof RunPrefix s0) 16)) 2)))
                    (shl (ptr-load-u32 m (+ at (shr (+ (offsetof RunModel pi) (+ (offsetof RunPrefix s0) 20)) 2))) 32)))))

;; The logits while they are current, else null. Their count goes to out, unless it is null.
(def ampk_run_vocab ((m (ptr u32)) (out (ptr u32 mut))) -> c-ptr
  (let ((at i64 0) (n i64 0))
    (if (and (not (ptr-null? m)) (= (ptr-load-u32 m 0) 1))
      (progn
        (set! at (call-leaf run-ref (+ (ptr-addr m) (offsetof RunModel logits_out))))
        (if (!= at 0) (set! n (call-leaf ampk_run_meta m 64)))))
    (if (not (ptr-null? out)) (ptr-put-u32! out 0 n))
    (return (if (= n 0) 0 at))))

;; Profile of an active Metal backend. Wasm32 has none.
(def ampk_run_profile ((m (ptr u32))) -> u32
  (if (or (= (sizeof RunWord) 4) (ptr-null? m)
          (= (ptr-load-u32 m (shr (offsetof RunModel metal_active) 2)) 0)) (return 0))
  (let ((p i64 (ptr-load-u32 m (shr (+ (offsetof RunModel metal_stats) (offsetof RunStats profile)) 2))))
    (return (if (<= p 2) p 0))))

;; Offset an address. The rest of the runtime calls this through the linkage of C, which gives it the address of a constant
;; or of a buffer in its own frame.
(def ampk_run_at ((p (ptr u8)) (off i64)) -> c-ptr (return (+ (ptr-addr p) off)))
(def ampk_run_task ((p (ptr u8))) -> c-ptr (return (ptr-addr p)))
(def ampk_run_copy ((d (ptr u32 mut)) (s (ptr u32)) (n i64)) -> void
  (let ((i i64 0) (end i64 (shr n 2)))
    (while (< i end)
      (ptr-put-u32! d i (ptr-load-u32 s i))
      (set! i (+ i 1))))
  (return))
