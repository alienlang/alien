;;; Freestanding wasm32 exports shared by the VM and the AOT-only core. The host owns the
;;; instance and writes only to input buffers; output pointers are borrowed until admission.
;;; Turn policy lives in am_wasm_exports_s.als and linear-memory growth in
;;; am_wasm_memory_s.als. This module owns the instance state and calls the engine, which
;;; is still C in ext/touch/core, through extern-c. Wasm32 pointers travel as u32, so each
;;; declaration below is the exact Wasm type of the C prototype it names. The mode modules
;;; (dev, release, AOT) supply the hooks and the exports this file does not have.
;;;
;;; The build prepends the shared engine and browser ABI layouts, and fills in @WASM_MODE@: 0 for dev, 1 for release and
;;; 2 for the AOT-only core, which is how am_wasm_s_tier numbers them.

(static-buf out AmWasmOut :align 8)
;; The policy plans three packed words: the buffer addresses, then their capacities.
(static-buf buf AmWasmBuffers :align 8)
(static-u32 appw 0)
(static-u32 gen 0)
;; The effects span the engine fills. Reading effects calls no app code, so it needs no frame of its own.
(static-buf span 8 :align 8)

;; Resolve the engine-owned objects, which the engine checks by address.
(extern-c c-tier ((tier u32)) -> (ptr u32) "am_wasm_b_slab_config")

;; Engine calls. Signatures follow am_runtime.h and am_aot_rt.h.
(extern-c c-required ((cfg u32)) -> u32 "am_app_required_bytes_for")
(extern-c c-init ((profile u32) (mask u32) (slab u32) (bytes u32) (cfg u32)) -> u32
  "am_app_init_with_config_profile")
(extern-c c-destroy ((app u32)) -> void "am_app_destroy")
(extern-c c-view-epoch ((app u32)) -> u32 "am_app_committed_view_epoch")
(extern-c c-code-epoch ((app u32)) -> u32 "am_app_committed_code_epoch")
(extern-c c-frame-seq ((app u32)) -> u32 "am_app_committed_frame_seq")
(extern-c c-step ((app u32) (ev u32) (n u32) (p (ptr AmPatchEnvelope mut)) (m (ptr AmMeasureEnvelope mut))) -> i32
  "am_app_step")
(extern-c c-measures ((app u32) (token i64) (r u32) (n u32) (p (ptr AmPatchEnvelope mut))
                      (m (ptr AmMeasureEnvelope mut))) -> i32 "am_app_provide_measures")
(extern-c c-commit ((app u32) (token i64)) -> i32 "am_app_commit")
(extern-c c-abort ((app u32) (token i64) (reason i32)) -> i32 "am_app_abort")
(extern-c c-recovery ((app u32) (p (ptr AmPatchEnvelope mut))) -> i32 "am_app_emit_recovery_reset")
(extern-c c-effects ((app u32) (span u32) (n u32)) -> i32 "am_app_read_effects")
(extern-c c-ack ((app u32)) -> i32 "am_app_ack_effects")

;; Policy and memory leaves.
(extern-c s-state ((app u32)) -> i64 "am_wasm_s_state")
(extern-c s-admit ((app u32) (o u32) (b u32) (op i64) (x i64) (y i64)) -> i64 "am_wasm_s_admit")
(extern-c s-tier ((app u32) (profile i64) (tier i64) (pages i64)) -> i64 "am_wasm_s_tier")
(extern-c s-seed ((app u32) (random i64)) -> i64 "am_wasm_s_seed")
(extern-c s-buffer ((app u32) (b u32) (k i64) (cap i64)) -> i64 "am_wasm_s_buffer")
(extern-c s-pending ((o u32) (rc i64) (p (ptr AmPatchEnvelope)) (m (ptr AmMeasureEnvelope))) -> i64 "am_wasm_s_pending")
(extern-c s-output ((o u32) (rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  "am_wasm_s_output")
(extern-c s-plan ((b u32) (slab i64) (bc i64) (pages i64)) -> i64 "am_wasm_s_plan")

;; What the linked mode module supplies: the first two in the VM builds, the tape in dev alone.
(extern-c b-aux-init ((pages i64)) -> i64 "am_wasm_b_aux_init")
(extern-c b-aux-destroy () -> i64 "am_wasm_b_aux_destroy")
(extern-c b-tape-stage ((rc i64) (ev i64) (n i64) (p (ptr AmPatchEnvelope)) (m (ptr AmMeasureEnvelope))) -> i64
  "am_wasm_b_tape_stage")
(extern-c b-tape-commit ((token i64)) -> i64 "am_wasm_b_tape_commit")

;; Turn a stored Wasm32 address back into a pointer, which is the language's one
;; integer-to-pointer form.
(def- as-ptr ((addr i64)) -> (values (ptr u8 mut) i64) (return (values addr 0)))

;; Zero n bytes at a Wasm32 address.
(def am_wasm_b_clear ((addr i64) (n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as-ptr addr)
    (while (> n 0)
      (set! n (- n 1))
      (ptr-put-u8! p n 0))
    (return 0)))

;; Compiler-generated copies and fills use the same out-of-line engine operations
;; as the C bridge. In particular, memmove supports overlap and memset uses the low byte.
(extern-c c-memcpy ((d (ptr u8 mut)) (s (ptr u8)) (n u32)) -> (ptr u8 mut) "am_memcpy")
(extern-c c-memmove ((d (ptr u8 mut)) (s (ptr u8)) (n u32)) -> (ptr u8 mut) "am_memmove")
(extern-c c-memset ((d (ptr u8 mut)) (c i32) (n u32)) -> (ptr u8 mut) "am_memset")
(def memcpy ((d (ptr u8 mut)) (s (ptr u8)) (n u32)) -> (ptr u8 mut) (return (c-memcpy d s n)))
(def memmove ((d (ptr u8 mut)) (s (ptr u8)) (n u32)) -> (ptr u8 mut) (return (c-memmove d s n)))
(def memset ((d (ptr u8 mut)) (c i32) (n u32)) -> (ptr u8 mut) (return (c-memset d c n)))

;; Shared state for the mode modules. Addresses stay plain integers, as the policy and
;; the engine both take them that way on Wasm32.
(def am_wasm_b_app () -> i64 (return (static-get appw)))
(def am_wasm_b_out () -> i64 (return (static-addr out)))
(def am_wasm_b_input ((k i64)) -> i64 (return (load-u32 buf (+ (offsetof AmWasmBuffers ptrs) (* k 4)))))
(def am_wasm_b_cap ((k i64)) -> i64 (return (call-leaf am_wasm_b_input (+ k (countof AmWasmBuffers ptrs)))))

;; Admit an operation, preserving the old output record when the policy rejects it.
(def am_wasm_b_admit ((op i64) (x i64) (y i64)) -> i64
  (return (s-admit (static-get appw) (static-addr out) (static-addr buf) op x y)))

;; Publish a status on its own, or the envelope a turn left pending.
(def am_wasm_b_finish ((rc i64)) -> i32
  (put-u32! out (offsetof AmWasmOut status) (bit-and rc 4294967295))
  (return rc))
(def am_wasm_b_output ((rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  (return (s-output (static-addr out) rc flags addr n m0 m1)))

;; The turn state the host polls: none, no code, ready, measure or patch.
(def am_wasm_turn_state () -> u32 (return (s-state (static-get appw))))

;; Grow memory to the tier, carve the slab and the input buffers out of it, and start
;; the engine in the slab. A failed init leaves only its status in the output record. The host passes a random number,
;; whose bits seed the text hash.
(def am_wasm_init ((profile u32) (mask u32) (tier u32) (random f64)) -> i32
  (let ((pages i64 (s-tier (static-get appw) profile tier (cond ((= @WASM_MODE@ 0) 7944983) ((= @WASM_MODE@ 1) 7223574) (t 6172182)))))
    (if (< pages 0) (return pages))
    (let* ((cfg (ptr u32) (c-tier tier))
           (c i64 (ptr-addr cfg))
           (slab i64 (c-required c))
           (bc i64 (if (= @WASM_MODE@ 2) 0 (ptr-load-u32 cfg (shr (offsetof AmSlabConfig bc_max_bytes) 2))))
           (base i64 (s-plan (static-addr buf) slab bc pages))
           (app i64 (c-init profile mask (bit-and base 4294967295) slab c)))
      (if (= app 0) (return (call-leaf am_wasm_b_finish @AM_ERR_OOM@)))
      (static-set! appw app)
      (s-seed app (f64->bits random))
      (if (!= @WASM_MODE@ 2) (b-aux-init pages))
      ;; The AOT-only core has no bytecode buffer.
      (if (= @WASM_MODE@ 2) (put-u32! buf (offsetof AmWasmBuffers ptrs) 0))
      (return (call-leaf am_wasm_b_finish @AM_OK@)))))

;; Destroy the instance, clear every borrowed span, and move the generation on so the
;; host can tell a stale pointer from a live one.
(def am_wasm_destroy () -> void
  (let ((app i64 (static-get appw)))
    (if (!= app 0)
      (progn
        (c-destroy app)
        (call-leaf am_wasm_b_clear app (sizeof AmApp))
        (static-set! appw 0)))
    (if (!= @WASM_MODE@ 2) (b-aux-destroy))
    (static-set! gen (bit-and (+ (static-get gen) 1) 4294967295))
    (call-leaf am_wasm_b_clear (static-addr out) (sizeof AmWasmOut))
    (return)))

;; Instance generation, output record, and the input buffers the host writes to.
(def am_wasm_instance_gen () -> u32 (return (static-get gen)))
(def am_wasm_out_ptr () -> u32 (return (static-addr out)))
(def am_wasm_buf_ptr ((k u32)) -> u32 (return (s-buffer (static-get appw) (static-addr buf) k 0)))
(def am_wasm_buf_cap ((k u32)) -> u32 (return (s-buffer (static-get appw) (static-addr buf) k (countof AmWasmBuffers ptrs))))

;; What the last committed frame was built from.
(def am_wasm_committed_view_epoch () -> u32 (return (c-view-epoch (static-get appw))))
(def am_wasm_committed_code_epoch () -> u32 (return (c-code-epoch (static-get appw))))
(def am_wasm_committed_frame_seq () -> u32 (return (c-frame-seq (static-get appw))))

;; Run one of the calls that can leave an envelope pending, after the policy admits it as operation op: a step over x bytes of
;; events, an answer of y bytes to the measure round with token x, or the full reset, which only ever leaves a patch.
;; Keep outputs per call: AOT JS imports can reenter, and destroy must also recover after an import traps with the
;; engine's busy flag still set. The dev tape sees the batch before the envelope is published. A reset reads a capacity it ignores.
(def- turn ((op i64) (x i64) (y i64)) -> i64
  (let ((rc i64 (call-leaf am_wasm_b_admit op x y)))
    (if (!= rc 0) (return rc))
    (alloca-fixed patch AmPatchEnvelope
      (alloca-fixed meas AmMeasureEnvelope
        (let ((app i64 (static-get appw)) (in i64 (bit-and (call-leaf am_wasm_b_input (+ op 1)) 4294967295)))
        (set! rc (cond ((= op 0) (c-step app in (bit-and x 4294967295) patch meas))
                       ((= op 1) (c-measures app x in (bit-and y 4294967295) patch meas))
                       (else (c-recovery app patch))))
        (if (and (= @WASM_MODE@ 0) (= op 0)) (b-tape-stage rc in x patch meas))
        (return (s-pending (static-addr out) rc patch meas)))))))

;; Run a turn over the event batch that the host staged.
(def am_wasm_step ((n u32)) -> i32 (return (call-leaf turn 0 n 0)))

;; Answer a pending measure round with the host's measurements.
(def am_wasm_provide_measures ((token i64) (n u32)) -> i32 (return (call-leaf turn 1 token n)))

;; Emit the full reset a host applies when its tree and the engine's disagree.
(def am_wasm_emit_recovery_reset () -> i32 (return (call-leaf turn 4 0 0)))

;; Commit, abort or ack after admission.
(def- finish-op ((op i64) (token i64) (reason i64)) -> i64
  (let ((rc i64 (call-leaf am_wasm_b_admit op token reason)))
    (if (!= rc 0) (return rc))
    (let ((app i64 (static-get appw))) (set! rc (cond ((= op 2) (c-commit app token)) ((= op 3) (c-abort app token (bit-and reason 255))) (else (c-ack app)))))
    (if (and (= @WASM_MODE@ 0) (= op 2) (= rc 0)) (b-tape-commit token))
    (return (call-leaf am_wasm_b_finish rc))))

(def am_wasm_commit ((token i64)) -> i32 (return (call-leaf finish-op 2 token 0)))
(def am_wasm_abort ((token i64) (reason u32)) -> i32 (return (call-leaf finish-op 3 token reason)))

;; Borrow the committed effects span until the host acknowledges it.
(def am_wasm_read_effects () -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 5 0 0)))
    (if (!= rc 0) (return rc))
    (let ((app i64 (static-get appw)))
      (set! rc (c-effects app (static-addr span) (bit-and (+ (static-addr span) 4) 4294967295)))
      (return (call-leaf am_wasm_b_output rc 4 (load-u32 span 0) (load-u32 span 4) (c-code-epoch app) 0)))))

;; Release the effects span, which also unblocks the next turn.
(def am_wasm_ack_effects () -> i32
  (return (call-leaf finish-op 5 0 0)))
