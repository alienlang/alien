
;;; Public functions of a loaded model and of a package reader, which make the calls that ampk_run_s.als decides on.
;;;
;;; A word is an address or a size. build_run.aln makes it the i64 or, on Wasm32, the u32 of the C ABI, and (bit-and x word-mask)
;;; narrows x to it. A status is a message number of ampk_run_text_s.als in bits 0..7 plus the roles to clear from bit 8 up.

(extern-c c-set ((p word) (v u32) (n word)) -> word "memset")
(extern-c fenv-enter ((saved (ptr u8 mut))) -> void "ampk_fenv_enter")
(extern-c fenv-leave ((saved (ptr u8))) -> void "ampk_fenv_leave")
(extern-c hash-init ((s word) (n i64)) -> i64 "ampk_xxh64_e11_init")
(extern-c hash-update ((lanes word) (ln i64) (body word) (bn i64) (data word) (n i64)) -> i64 "ampk_xxh64_e11_update")
(extern-c hash-final ((s word) (n i64)) -> i64 "ampk_xxh64_e11_final")
(extern-c validate-prefix ((p word) (size i64) (wasm word) (out word) (diag word)) -> int "ampk_validate_prefix")
(extern-c thread-scratch ((pi (ptr RunPrefixBytes))) -> i64 "ampk_per_thread_scratch")
(extern-c plan-work ((pi (ptr RunPrefixBytes))) -> word "ampk_plan_work_bytes")
(extern-c open-layout ((l word) (ln i64) (s word) (sn i64) (m word) (mn i64) (o word) (on i64) (b word) (bn i64)) -> i64 "ampk_open_layout")
(extern-c open-programs ((p word) (pn i64) (idx word) (n i64) (kind i64)) -> i64 "ampk_open_programs")
(extern-c exec-step ((m (ptr RunModelBytes)) (pos word) (n word) (last word)) -> int "ampk_exec_step")
(extern-c sample-core ((logits word) (vocab i64) (mask word) (mask_n i64) (hist word) (hist_n i64) (scratch word) (scratch_n i64)
                       (s word) (sn i64) (pos i64)) -> i64 "ampk_sample_e10_core")

;; ampk_run_s.als
(extern-c run-at ((p (ptr u8)) (off i64)) -> word "ampk_run_at")
(extern-c run-meta ((m (ptr RunModelBytes)) (off i64)) -> int "ampk_run_meta")
(extern-c run-section ((m (ptr RunModelBytes)) (kind i64)) -> i64 "ampk_run_section")
;; ampk_run_text_s.als
(extern-c run-report ((e (ptr RunErrBytes mut)) (k i64) (rc i64)) -> i64 "ampk_run_report")
(extern-c run-sizes ((pi (ptr RunPrefixBytes)) (pn i64) (out word) (n i64) (lay word) (ln i64) (region0 i64) (stack i64) (scratch i64) (work i64)) -> i64 "ampk_run_sizes")
(extern-c run-init ((m (ptr RunModelBytes mut)) (mn i64) (mp word) (n i64)) -> i64 "ampk_run_init")
(extern-c run-admit ((m (ptr RunModelBytes mut)) (mn i64) (toks word) (n i64)) -> i64 "ampk_run_prefill")
(extern-c run-commit ((m (ptr RunModelBytes mut)) (mn i64) (n i64) (rc i64)) -> i64 "ampk_run_commit")
(extern-c run-ready ((m (ptr RunModelBytes mut)) (mn i64) (args i64) (decode i64)) -> i64 "ampk_run_ready")
(extern-c run-reset ((m (ptr RunModelBytes mut)) (mn i64) (keep i64)) -> i64 "ampk_run_reset")
(extern-c run-pcm ((m (ptr RunModelBytes mut)) (mn i64) (pcm word) (n i64) (out word) (vad i64)) -> i64 "ampk_run_pcm")
(extern-c run-audio-end ((m (ptr RunModelBytes mut)) (mn i64) (rc i64)) -> i64 "ampk_run_audio_end")
(extern-c run-vad-end ((m (ptr RunModelBytes)) (mn i64) (out word) (rc i64)) -> i64 "ampk_run_vad_end")
(extern-c run-vad-reset ((m (ptr RunModelBytes)) (mn i64)) -> i64 "ampk_run_vad_reset")

;; Clear the roles a status names (bit 8 is Region 3), then report its message.
(def- run-end ((m (ptr RunModelBytes mut)) (e (ptr RunErrBytes mut)) (status i64) (rc i64)) -> i64
  (let ((roles i64 (shr status 8)) (r i64 0))
    (while (!= roles 0)
      (field-slice v RunModelBytes b m)
      (let ((p i64 (field-get RunModel r3_kv v 0)) (n i64 (field-get RunLayout r3_size v (offsetof RunModel lay))))
        (if (!= r 0)
          (progn
            (set! p (field-get RunWord p v (+ (offsetof RunModel role_ptr) (* (bit-and r 15) (sizeof RunWord)))))
            (set! n (load-u64 v (+ (offsetof RunModel role_size) (* 8 (bit-and r 15)))))))
        (if (and (!= (bit-and roles 1) 0) (!= p 0) (!= n 0)) (c-set (bit-and p word-mask) 0 (bit-and n word-mask))))
      (set! roles (shr roles 1))
      (set! r (+ r 1)))
    (return (run-report e (bit-and status 255) rc))))

;; Hash the package behind r against its header. Returns a message number.
(def- verify ((r (ptr RunReaderBytes))) -> i64
  ;; The file size at 0, the hash state at 16, the parsed prefix at 96 and the bytes at 784. All in this frame and zeroed, so
  ;; a reader may verify another package, and a size callback that stores nothing leaves 0.
  (local-buf hash-space 4880)
  (let* ((a i64 (run-at hash-space 0)) (bytes i64 (+ a 784)) (n i64 (call-leaf read-size r (bit-and a word-mask))) (size i64 (load-u64 hash-space 0)) (want i64 0) (pos i64 0))
    (if (!= n 0) (return n))
    (if (u>= (- size 1152) 1099511626624) (return 34))
    (hash-init (bit-and (+ a 16) word-mask) 80)
    (set! n 1152)
    (while (< pos size)
      (if (!= (call-leaf read-all r pos (bit-and bytes word-mask) (bit-and n word-mask)) 1) (return (if (= pos 0) 35 37)))
      (if (= pos 0)
        (progn
          (if (!= (validate-prefix (bit-and bytes word-mask) size 0 (bit-and (+ a 96) word-mask) (bit-and a word-mask)) 0) (return 36))
          (set! want (load-u64 hash-space 840))
          (put-u64! hash-space 840 0)))
      (hash-update (bit-and (+ a 16) word-mask) 32 (bit-and (+ a 48) word-mask) 44 (bit-and bytes word-mask) n)
      (set! pos (+ pos n))
      (set! n (if (< (- size pos) 4096) (- size pos) 4096)))
    ;; A read at the end must succeed without a byte.
    (if (!= (call-leaf read-all r size (bit-and bytes word-mask) 1) 0) (return 38))
    (return (if (= (hash-final (bit-and (+ a 16) word-mask) 80) want) 0 39))))
(def ampk_verify_hash ((r (ptr RunReaderBytes)) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (run-report e (call-leaf verify r) 0)))

;; Size the slab of a package, and its budget when b is not null.
(static-buf size-space 168 :align 16) ; @wasm32
(def ampk_compute_layout ((pi (ptr RunPrefixBytes)) (o word) (base u64) (stack u64) (lay word) (b word) (e (ptr RunErrBytes mut))) -> u32
  ;; The size words, then default options.
  (local-buf size-space 168) ; @native
  (c-set (bit-and (address size-space) word-mask) 0 168) ; @wasm32
  (field-slice v RunPrefixBytes b pi)
  (put-u64! size-space 88 (initial-extent)) ; @wasm32
  (let ((a i64 (address size-space)))
    (run-sizes pi (sizeof RunPrefix) (bit-and a word-mask) 104 lay (sizeof RunLayout) base stack (thread-scratch pi) (plan-work pi))
    (return (run-report e
      (open-layout lay (sizeof RunLayout) (bit-and a word-mask) 104 (field-get RunPrefix meta v 0) 512
                   (bit-and (if (= o 0) (+ a 104) o) word-mask) 64 b (if (= b 0) 0 88)) 0))))

;; Bind the roles and programs of a loaded model.
(def ampk_init_roles ((m (ptr RunModelBytes mut)) (e (ptr RunErrBytes mut))) -> u32
  (if (ptr-null? m) (return (run-report e 7 0)))
  (field-slice v RunModelBytes b m)
  (c-set (bit-and (+ (ptr-addr m) (offsetof RunModel role_ptr)) word-mask) 0 (- (offsetof RunModel tier) (offsetof RunModel role_ptr)))
  (let ((bad i64 (run-init m (sizeof RunModel) (field-get RunModel memplan_sec v 0) (run-section m 5))))
    (if (and (= bad 0)
             (= (open-programs (field-get RunModel plan_sec v 0) (run-section m 4)
                               (bit-and (+ (ptr-addr m) (offsetof RunModel step_first_op)) word-mask) 32 (run-meta m 0)) 0))
      (set! bad 31))
    (return (call-leaf run-end m e bad 0))))

;; Run n tokens through STEP, in pieces of at most P. Token and grammar checks precede the canonical FP execution pass.
(def ampk_prefill ((m (ptr RunModelBytes mut)) (toks word) (n i32) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (local-buf env 16) ; @native
  (let ((bad i64 (run-admit m (sizeof RunModel) toks n)) (rc i64 0) (left i64 n))
    (if (= bad 0) (set! bad (call-leaf admit m toks n))) ; @speech
    (if (= bad 0)
      (progn
        (field-slice v RunModelBytes b m)
        (let ((cap i64 (run-meta m 72)) (pos i64 (field-get RunModel committed_pos v 0)))
          (fenv-enter env) ; @native
          (while (and (= rc 0) (!= left 0))
            (let ((k i64 (if (< left cap) left cap)))
              (copy (field-get RunModel tokens_in v 0) toks (bit-and (* 4 k) word-mask))
              ;; A decode passes the history slot itself, which memcpy may not copy onto itself.
              (let ((slot i64 (bit-and (+ (field-get RunModel token_history v 0) (* 4 pos)) word-mask)))
                (if (!= slot (bit-and toks word-mask)) (copy slot toks (bit-and (* 4 k) word-mask))))
              (set! left (- left k))
              (set! rc (call-leaf step m pos k (if (= left 0) 1 0)))
              (set! toks (bit-and (+ toks (* 4 k)) word-mask))
              (set! pos (+ pos k))))
          (fenv-leave env) ; @native
          (set! bad (run-commit m (sizeof RunModel) n rc)))))
    (return (call-leaf run-end m e bad rc))))
(static-buf token-space 8 :align 16) ; @wasm32
(def ampk_append ((m (ptr RunModelBytes mut)) (token i32) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (local-buf token-space 8) ; @native
  (put-u32! token-space 0 (bit-and token 0xffffffff))
  (let ((rc i64 (call-leaf ampk_prefill m (address token-space) 1 e))) (return (+ rc 0))))

;; Store one sampled token at dst. Returns 0, the error of Metal, or minus 1, 2, 5 or 9 from the sampler.
(def- draw ((m (ptr RunModelBytes)) (s word) (dst word)) -> i64
  (field-slice v RunModelBytes b m)
  (let ((token i64 -1))
    (set! token (call-leaf metal-sample m s dst)) ; @native
    (if (>= token 0) (return token)) ; @native
    (let ((hist i64 (field-get RunModel token_history v 0)) (pos i64 (field-get RunModel committed_pos v 0))
          (logits i64 (field-get RunModel logits_out v 0)) (mask i64 (field-get RunModel logit_mask v 0))
          (scratch i64 (field-get RunModel sampler_scratch v 0)) (vocab i64 (run-meta m 64)))
      (if (!= scratch 0)
        (set! token (sample-core logits (if (= logits 0) 0 vocab) mask (if (= mask 0) 0 (shr (+ vocab 7) 3)) hist (if (= hist 0) 0 (* 4 pos))
                                 scratch (field-get RunModel sampler_scratch_size v 0) s 48 pos)))
      (if (< token 0) (return token))
      (call-leaf store dst token)
      (return 0))))
(def- store ((p c-ptr) (v i64)) -> i64 (ptr-put-u32! (ptr-cast p (ptr u32 mut)) 0 (bit-and v 0xffffffff)) (return 0))

;; Sample one token. A decode samples into the history slot of the next token, which stays unread until the token is
;; committed, then appends it and only then stores it in out.
(def- sample ((m (ptr RunModelBytes mut)) (s word) (out word) (e (ptr RunErrBytes mut)) (decode i64)) -> i64
  (local-buf env 16) ; @native
  (let ((bad i64 (run-ready m (sizeof RunModel) (if (or (= s 0) (= out 0)) 0 1) decode)) (rc i64 0) (dst i64 out))
    (if (= bad 0) (set! bad (call-leaf admit m 0 (- 0 decode)))) ; @speech
    (if (= bad 0)
      (progn
        (field-slice v RunModelBytes b m)
        (if (!= decode 0) (set! dst (+ (field-get RunModel token_history v 0) (* 4 (field-get RunModel committed_pos v 0)))))
        (fenv-enter env) ; @native
        (set! rc (call-leaf draw m s (bit-and dst word-mask)))
        (fenv-leave env) ; @native
        ;; The sampler's errors are messages 44 to 47.
        (if (< rc 0) (set! bad (if (< rc -2) (- 44 (sar rc 2)) (- 43 rc))))
        (if (> rc 0) (set! bad (if (= rc 8) 42 43))) ; @native
        (if (and (= bad 0) (!= decode 0))
          (progn
            (set! rc (call-leaf ampk_prefill m (bit-and dst word-mask) 1 e))
            (if (= rc 0) (copy out (bit-and dst word-mask) 4))
            (return rc)))))
    (return (call-leaf run-end m e bad rc))))
(def ampk_sample ((m (ptr RunModelBytes mut)) (s word) (out word) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf sample m s out e 0)))
(def ampk_decode ((m (ptr RunModelBytes mut)) (s word) (out word) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf sample m s out e 1)))

(def ampk_reset ((m (ptr RunModelBytes mut)) (keep i32) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf run-end m e (run-reset m (sizeof RunModel) keep) 0)))

;; Encode n samples of audio or, with vad = 1, one VAD frame whose probability goes to out.
(def- encode ((m (ptr RunModelBytes mut)) (pcm word) (n i64) (e (ptr RunErrBytes mut)) (out word) (vad i64)) -> i64
  (local-buf env 16) ; @native
  (let ((st i64 (run-pcm m (sizeof RunModel) pcm n out vad)) (rc i64 0))
    (if (= st 0)
      (progn
        (fenv-enter env) ; @native
        (set! rc (call-leaf ampk_exec_speech m vad))
        (fenv-leave env) ; @native
        (set! st (if (= vad 0) (run-audio-end m (sizeof RunModel) rc) (run-vad-end m (sizeof RunModel) out rc)))))
    (return (call-leaf run-end m e st rc))))
(def ampk_audio_encode ((m (ptr RunModelBytes mut)) (pcm word) (n i32) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf encode m pcm n e 0 0)))
(def ampk_vad_step ((m (ptr RunModelBytes mut)) (pcm word) (out word) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf encode m pcm 512 e out 1)))
(def ampk_vad_reset ((m (ptr RunModelBytes mut)) (e (ptr RunErrBytes mut))) -> u32 (attrs (visibility default))
  (return (call-leaf run-end m e (run-vad-reset m (sizeof RunModel)) 0)))
;; The read-only accessors.
(extern-c run-vocab ((m word) (out word)) -> word "ampk_run_vocab")
(def ampk_logits ((m word) (out word)) -> word (attrs (visibility default)) (return (run-vocab m out)))
(extern-c run-profile ((m word)) -> u32 "ampk_run_profile")
(def ampk_metal_active_profile ((m word)) -> u32 (attrs (visibility default)) (return (run-profile m)))
