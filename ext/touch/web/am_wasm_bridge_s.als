;;; Freestanding wasm32 exports shared by the VM and the AOT-only core. The host owns the
;;; instance and writes only to input buffers; output pointers are borrowed until admission.
;;; Turn policy lives in am_wasm_exports_s.als and linear-memory growth in
;;; am_wasm_memory_s.als. This module owns the instance state and calls the engine, which
;;; is still C in ext/touch/core, through extern-c. Wasm32 pointers travel as u32, so each
;;; declaration below is the exact Wasm type of the C prototype it names. The mode modules
;;; (dev, release, AOT) supply the hooks and the exports this file does not have.
;;;
;;; The record sizes and offsets used here and in the mode modules are the wasm32 layouts
;;; of the core structs: AmApp is 197600 bytes, AmPatchEnvelope 48, AmMeasureEnvelope 24,
;;; and the output record the host reads is 32. am_wasm_exports_s.als pins the field
;;; offsets the policy reads. Re-audit all of them if the core structs change.

(static-buf out 32 :align 8)
;; The policy plans three packed words: the buffer addresses, then their capacities.
(static-buf buf 24 :align 8)
(static-buf patch 48 :align 8)
(static-buf meas 24 :align 8)
;; The borrowed effects span, as the engine writes it: an address, then a length.
(static-buf eff 8 :align 8)
(static-u32 appw 0)
(static-u32 gen 0)

;; The three slab tiers, 17 u32 fields each in AmSlabConfig order, widget first. Typed
;; Alien-S cannot import the AM_SLAB_* data symbols on Wasm32 yet, so the values are
;; repeated here and build_wasm.aln refuses to build when the core definitions move.
(static-data cfg (array u32 51)
  (32768 16384 32768 32768 32768 12288 24576 16384 128 64 16384 32768 32768 512 512 32768 4096
   131072 65536 131072 131072 65536 16384 98304 65536 512 256 65536 131072 131072 2048 2048 262144 32768
   262144 262144 524288 393216 196608 32768 393216 131072 2048 1024 131072 393216 262144 4096 4096 262144 32768))

;; Engine calls. Signatures follow am_runtime.h and am_aot_rt.h.
(extern-c c-required ((cfg u32)) -> u32 "am_app_required_bytes_for")
(extern-c c-init ((profile u32) (mask u32) (slab u32) (bytes u32) (cfg u32)) -> u32
  "am_app_init_with_config_profile")
(extern-c c-destroy ((app u32)) -> void "am_app_destroy")
(extern-c c-view-epoch ((app u32)) -> u32 "am_app_committed_view_epoch")
(extern-c c-code-epoch ((app u32)) -> u32 "am_app_committed_code_epoch")
(extern-c c-frame-seq ((app u32)) -> u32 "am_app_committed_frame_seq")
(extern-c c-step ((app u32) (ev u32) (n u32) (p u32) (m u32)) -> i32 "am_app_step")
(extern-c c-measures ((app u32) (token i64) (r u32) (n u32) (p u32) (m u32)) -> i32
  "am_app_provide_measures")
(extern-c c-commit ((app u32) (token i64)) -> i32 "am_app_commit")
(extern-c c-abort ((app u32) (token i64) (reason i32)) -> i32 "am_app_abort")
(extern-c c-recovery ((app u32) (p u32)) -> i32 "am_app_emit_recovery_reset")
(extern-c c-effects ((app u32) (span u32) (n u32)) -> i32 "am_app_read_effects")
(extern-c c-ack ((app u32)) -> i32 "am_app_ack_effects")

;; Policy and memory leaves.
(extern-c s-state ((app u32)) -> i64 "am_wasm_s_state")
(extern-c s-admit ((app u32) (o u32) (b u32) (op i64) (x i64) (y i64)) -> i64 "am_wasm_s_admit")
(extern-c s-tier ((app u32) (profile i64) (tier i64) (mode i64)) -> i64 "am_wasm_s_tier")
(extern-c s-seed ((app u32)) -> i64 "am_wasm_s_seed")
(extern-c s-buffer ((app u32) (b u32) (k i64) (cap i64)) -> i64 "am_wasm_s_buffer")
(extern-c s-pending ((o u32) (rc i64) (p u32) (m u32)) -> i64 "am_wasm_s_pending")
(extern-c s-output ((o u32) (rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  "am_wasm_s_output")
(extern-c s-plan ((b u32) (slab i64) (bc i64) (pages i64)) -> i64 "am_wasm_s_plan")

;; What the linked mode module supplies. The mode is 0 for dev, 1 for release and 2 for
;; the AOT-only core, which is how am_wasm_s_tier numbers them.
(extern-c b-mode () -> i32 "am_wasm_b_mode")
(extern-c b-aux-init ((pages i64)) -> i64 "am_wasm_b_aux_init")
(extern-c b-aux-destroy () -> i64 "am_wasm_b_aux_destroy")
(extern-c b-tape-stage ((rc i64) (ev i64) (n i64)) -> i64 "am_wasm_b_tape_stage")
(extern-c b-tape-commit ((token i64)) -> i64 "am_wasm_b_tape_commit")

;; Turn a stored Wasm32 address back into a pointer, which is the language's one
;; integer-to-pointer form.
(def- as-ptr ((addr i64)) -> (values (ptr u8 mut) i64) (return (values addr 0)))

;; Zero n bytes at a Wasm32 address.
(def am_wasm_b_clear ((addr i64) (n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as-ptr addr)
    (let ((i i64 0))
      (while (< i n)
        (ptr-put-u8! p i 0)
        (set! i (+ i 1))))
    (return 0)))

;; Memory helpers the C compiler may call for struct copies. Nothing references them in
;; today's link, so the linker drops them, but another compiler may synthesize a call.
(def memcpy ((d (ptr u8 mut)) (s (ptr u8)) (n usize)) -> usize
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! d i (ptr-load-u8 s i))
      (set! i (+ i 1)))
    (return (ptr-addr d))))

;; Copy n bytes either way, so overlapping spans keep their original bytes.
(def memmove ((d (ptr u8 mut)) (s (ptr u8)) (n usize)) -> usize
  (let ((i i64 0))
    (if (< (ptr-addr d) (ptr-addr s))
      (while (< i n)
        (ptr-put-u8! d i (ptr-load-u8 s i))
        (set! i (+ i 1)))
      (progn
        (set! i n)
        (while (> i 0)
          (set! i (- i 1))
          (ptr-put-u8! d i (ptr-load-u8 s i)))))
    (return (ptr-addr d))))

;; Fill n bytes with the low byte of c.
(def memset ((d (ptr u8 mut)) (c i32) (n usize)) -> usize
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! d i c)
      (set! i (+ i 1)))
    (return (ptr-addr d))))

;; Shared state for the mode modules. Addresses stay plain integers, as the policy and
;; the engine both take them that way on Wasm32.
(def am_wasm_b_app () -> i64 (return (static-get appw)))
(def am_wasm_b_out () -> i64 (return (static-addr out)))
(def am_wasm_b_patch () -> i64 (return (static-addr patch)))
(def am_wasm_b_meas () -> i64 (return (static-addr meas)))
(def am_wasm_b_input ((k i64)) -> i64 (return (load-u32 buf (* k 4))))
(def am_wasm_b_cap ((k i64)) -> i64 (return (load-u32 buf (+ 12 (* k 4)))))

;; Admit an operation, preserving the old output record when the policy rejects it.
(def am_wasm_b_admit ((op i64) (x i64) (y i64)) -> i64
  (return (s-admit (static-get appw) (static-addr out) (static-addr buf) op x y)))

;; Publish a status on its own, or the envelope a turn left pending.
(def am_wasm_b_finish ((rc i64)) -> i64
  (put-i32! out 0 rc)
  (return rc))
(def am_wasm_b_pending ((rc i64) (p i64) (m i64)) -> i64
  (return (s-pending (static-addr out) rc p m)))
(def am_wasm_b_output ((rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  (return (s-output (static-addr out) rc flags addr n m0 m1)))

;; The turn state the host polls: none, no code, ready, measure or patch.
(def am_wasm_turn_state () -> u32 (return (s-state (static-get appw))))

;; Grow memory to the tier, carve the slab and the input buffers out of it, and start
;; the engine in the slab. A failed init leaves only its status in the output record.
(def am_wasm_init ((profile u32) (mask u32) (tier u32)) -> i32
  (let ((pages i64 (s-tier (static-get appw) profile tier (b-mode))))
    (if (< pages 0) (return pages))
    (let* ((c i64 (+ (static-addr cfg) (* tier 68)))
           (slab i64 (c-required c))
           (bc i64 (if (= (b-mode) 2) 0 (table-ref cfg (+ (* tier 17) 12))))
           (base i64 (s-plan (static-addr buf) slab bc pages))
           (app i64 (c-init profile mask base slab c)))
      (if (= app 0) (return (call-leaf am_wasm_b_finish -7)))
      (static-set! appw app)
      (s-seed app)
      (b-aux-init pages)
      ;; The AOT-only core has no bytecode buffer.
      (if (= (b-mode) 2) (put-u32! buf 0 0))
      (return (call-leaf am_wasm_b_finish 0)))))

;; Destroy the instance, clear every borrowed span, and move the generation on so the
;; host can tell a stale pointer from a live one.
(def am_wasm_destroy () -> void
  (let ((app i64 (static-get appw)))
    (if (!= app 0)
      (progn
        (c-destroy app)
        (call-leaf am_wasm_b_clear app 197600)
        (static-set! appw 0)))
    (b-aux-destroy)
    (static-set! gen (+ (static-get gen) 1))
    (slice-memset! out 0 0 32)
    (return)))

;; Instance generation, output record, and the input buffers the host writes to.
(def am_wasm_instance_gen () -> u32 (return (static-get gen)))
(def am_wasm_out_ptr () -> u32 (return (static-addr out)))
(def am_wasm_buf_ptr ((k u32)) -> u32 (return (s-buffer (static-get appw) (static-addr buf) k 0)))
(def am_wasm_buf_cap ((k u32)) -> u32 (return (s-buffer (static-get appw) (static-addr buf) k 1)))

;; What the last committed frame was built from.
(def am_wasm_committed_view_epoch () -> u32 (return (c-view-epoch (static-get appw))))
(def am_wasm_committed_code_epoch () -> u32 (return (c-code-epoch (static-get appw))))
(def am_wasm_committed_frame_seq () -> u32 (return (c-frame-seq (static-get appw))))

;; Run one event batch. The dev tape sees the batch before the envelope is published.
(def am_wasm_step ((n u32)) -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 0 n 0)))
    (if (!= rc 0) (return rc))
    (set! rc (c-step (static-get appw) (load-u32 buf 4) n (static-addr patch) (static-addr meas)))
    (b-tape-stage rc (load-u32 buf 4) n)
    (return (call-leaf am_wasm_b_pending rc (static-addr patch) (static-addr meas)))))

;; Answer a pending measure round with the host's measurements.
(def am_wasm_provide_measures ((token i64) (n u32)) -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 1 token n)))
    (if (!= rc 0) (return rc))
    (return (call-leaf am_wasm_b_pending
                       (c-measures (static-get appw) token (load-u32 buf 8) n
                                   (static-addr patch) (static-addr meas))
                       (static-addr patch) (static-addr meas)))))

;; Commit a pending patch. Only a commit that lands reaches the dev tape.
(def am_wasm_commit ((token i64)) -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 2 token 0)))
    (if (!= rc 0) (return rc))
    (set! rc (c-commit (static-get appw) token))
    (if (= rc 0) (b-tape-commit token))
    (return (call-leaf am_wasm_b_finish rc))))

;; Roll a pending turn back for the host's reason.
(def am_wasm_abort ((token i64) (reason u32)) -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 3 token reason)))
    (if (!= rc 0) (return rc))
    (return (call-leaf am_wasm_b_finish (c-abort (static-get appw) token reason)))))

;; Emit the full reset a host applies when its tree and the engine's disagree.
(def am_wasm_emit_recovery_reset () -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 4 0 0)))
    (if (!= rc 0) (return rc))
    (return (call-leaf am_wasm_b_pending (c-recovery (static-get appw) (static-addr patch))
                       (static-addr patch) 0))))

;; Borrow the committed effects span until the host acknowledges it.
(def am_wasm_read_effects () -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 5 0 0)))
    (if (!= rc 0) (return rc))
    (slice-memset! eff 0 0 8)
    (set! rc (c-effects (static-get appw) (static-addr eff) (+ (static-addr eff) 4)))
    (return (call-leaf am_wasm_b_output rc 4 (load-u32 eff 0) (load-u32 eff 4)
                       (c-code-epoch (static-get appw)) 0))))

;; Release the effects span, which also unblocks the next turn.
(def am_wasm_ack_effects () -> i32
  (let ((rc i64 (call-leaf am_wasm_b_admit 5 0 0)))
    (if (!= rc 0) (return rc))
    (return (call-leaf am_wasm_b_finish (c-ack (static-get appw))))))
