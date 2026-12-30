;;; AUv3 lifecycle for adsp_auv3.h. Only admission runs on the audio thread.
;;; The render leaf still owns descriptor checks, scratch wiring, replay, and retired-list primitives.

;; The vtable's C slots. Only the control-thread operations invoked here need callable types.
(struct-layout adsp_kernel_vtable
  (abi_version u64) (layout_hash u64)
  (slab_bytes (c-fn () -> u32)) (slab_align (c-fn () -> u32))
  (max_frames (c-fn () -> u32)) (channels_in (c-fn () -> u32)) (channels_out (c-fn () -> u32))
  (latency_frames u64) (ring_capacity (c-fn () -> u32))
  (init (c-fn ((slab u64) (rate u32)) -> i32)) (param_set (c-fn ((slab u64) (id u32) (value f64)) -> i32))
  (table_set u64) (bank_set u64) (prefault (c-fn ((slab u64)) -> i32))
  (position u64) (ring_push_n u64) (process u64) (process_interleaved u64))

;; C struct adsp_gate and its bit constants in native/adsp_gate.h.
(struct-layout adsp_gate (word u32) (ready u32) (ever_opened u32))

;; The portable C records; render-only data stays opaque.
(struct-layout adsp_auv3_adapter
  (vt adsp_kernel_vtable) (desc u64) (quiesce_timeout_ns u64) (active_ctx u64) (retired_list u64)
  (param_bits (array u64 64)) (param_dirty_mask u64))
(struct-layout adsp_auv3_active_ctx
  (gate adsp_gate) (slab u64) (slab_bytes u32) (slab_mlocked i32) (sample_rate u32) (max_frames u32) (h_max u32)
  (ring_cap u32) (channels_in u32) (channels_out u32) (in_scratch_mem u64) (out_scratch_mem u64)
  (in_ptrs (array u64 32)) (out_ptrs (array u64 32)) (voices (array u64 99)) (ev_nodes (array u64 10245)) (retired_next u64))

;; The init entry point borrows this record; the render leaf validates its contents.
(struct-layout adsp_plugin_desc
  (abi_version u32) (id u64) (name u64) (param_count u32) (params u64) (note_map u64) (state_version u32))

;; C allocation and native gate services, reachable only on the control thread.
;; Raw addresses are passed as words where no typed memory access is needed.
(extern-c c-calloc ((count u64) (width u64)) -> u64 "calloc")
(extern-c c-free ((addr u64)) -> void "free")
(extern-c vtable-ok ((vt (ptr adsp_kernel_vtable)) (h_max u32)) -> i32 "adsp_validate_kernel_vtable")
(extern-c slab-alloc ((bytes u32) (align u32) (locked (ptr i32 mut))) -> u64 "adsp_slab_alloc")
(extern-c slab-free ((slab u64) (bytes u32) (locked i32)) -> void "adsp_slab_free")
(extern-c gate-close ((gate u64) (timeout_ns u64)) -> i32 "adsp_gate_close_and_wait")

;; These existing leaves use a C-compatible (pointer, byte length) view for each record.
(extern-c init-adapter ((ad (ptr adsp_auv3_adapter mut)) (ad_n i64) (vt (ptr adsp_kernel_vtable)) (vt_n i64) (desc (ptr adsp_plugin_desc)) (timeout_ns u64)) -> i32 "adsp_s_auv3_init")
(extern-c plan-context ((ctx u64) (ctx_n i64) (bytes u32) (max_frames u32) (ring_cap u32) (channels_in u32)
                        (channels_out u32) (rate u32) (h_max u32)) -> i32 "adsp_s_auv3_ctx_plan")
(extern-c wire-context ((ctx u64) (ctx_n i64)) -> i32 "adsp_s_auv3_ctx_wire")
(extern-c clear-context ((ctx u64) (ctx_n i64)) -> void "adsp_s_auv3_ctx_clear")
(extern-c replay-step ((ad u64) (ad_n i64) (step u32) (id (ptr u32 mut)) (value (ptr f64 mut))) -> i32 "adsp_s_auv3_replay")
(extern-c retire-context ((ad u64) (ad_n i64) (ctx u64) (ctx_n i64)) -> void "adsp_s_auv3_retire")
(extern-c unretire-context ((ad u64) (ad_n i64)) -> u64 "adsp_s_auv3_unretire")

;; Recover typed views only after the caller checks the address is nonzero.
(def- gate-view ((addr c-ptr)) -> (ptr adsp_gate mut) (return (ptr-cast addr (ptr adsp_gate mut))))
(def- ctx-view ((addr c-ptr)) -> (ptr adsp_auv3_active_ctx mut) (return (ptr-cast addr (ptr adsp_auv3_active_ctx mut))))

;; Keep the gate state machine identical to adsp_gate_try_enter with no out_gap. A failed CAS
;; retries from the word it read; a busy callback gets GAP only when neither GAP nor CLOSED is set.
(def- admit ((addr c-ptr)) -> i32
  (let* ((gate (ptr adsp_gate mut) (ptr-cast addr (ptr adsp_gate mut)))
         (ready (ptr u32 mut) (ptr-field adsp_gate ready gate)))
    (if (= (atomic-load-u32 ready 0 :acquire) 0) (return 0))
    (let* ((word (ptr u32 mut) (ptr-field adsp_gate word gate)) (cur i64 (atomic-load-u32 word 0 :relaxed)))
      (while (= 0 0)
        (cond ((!= (bit-and cur 1) 0)
               (if (= (bit-and cur 6) 0)
                 (let ((prev i64 (atomic-cas-u32! word 0 cur (bit-or cur 4) :relaxed)))
                   (if (!= prev cur) (progn (set! cur prev) (continue)))))
               (return 0))
              ((!= (bit-and cur 2) 0) (return 0))
              (t (let ((prev i64 (atomic-cas-u32! word 0 cur 1 :acquire)))
                   (if (= prev cur) (return 1))
                   (set! cur prev)))))
      (return 0))))

;; Borrow the published context and admit one callback without allocation, locks or host calls.
;; Leave the symbol hidden so a shared library can call it without lazy binding on the audio thread.
(def adsp_auv3_enter ((ad (ptr adsp_auv3_adapter mut))) -> (ptr adsp_auv3_active_ctx mut)
  (attrs (visibility hidden))
  (if (ptr-null? ad) (return (null-ptr (ptr adsp_auv3_active_ctx mut))))
  (let* ((active (ptr u64 mut) (ptr-field adsp_auv3_adapter active_ctx ad))
         (ctx i64 (atomic-load-u64 active 0 :acquire)))
    (if (or (= ctx 0) (= (call-leaf admit ctx) 0)) (return (null-ptr (ptr adsp_auv3_active_ctx mut))))
    (return (call-leaf ctx-view ctx))))

;; A new adapter is usable only after both the kernel table and the descriptor pass validation.
(def adsp_auv3_adapter_init ((ad (ptr adsp_auv3_adapter mut)) (vt (ptr adsp_kernel_vtable)) (desc (ptr adsp_plugin_desc)) (timeout_ns u64)) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ad) (ptr-null? desc) (= (vtable-ok vt 4096) 0)) (return 0))
  (return (init-adapter ad (sizeof adsp_auv3_adapter) vt (sizeof adsp_kernel_vtable) desc timeout_ns)))

;; Release the backing storage but retain the context itself for any callback that sampled its address.
(def- ctx-release ((ctx (ptr adsp_auv3_active_ctx mut))) -> void
  (slab-free (field-get adsp_auv3_active_ctx slab ctx) (field-get adsp_auv3_active_ctx slab_bytes ctx) (field-get adsp_auv3_active_ctx slab_mlocked ctx))
  (c-free (field-get adsp_auv3_active_ctx in_scratch_mem ctx))
  (c-free (field-get adsp_auv3_active_ctx out_scratch_mem ctx))
  (clear-context (ptr-addr ctx) (sizeof adsp_auv3_active_ctx)))

;; Unpublish before closing. If the wait times out, the retired context keeps all backing storage.
(def adsp_auv3_adapter_deallocate ((ad (ptr adsp_auv3_adapter mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? ad) (return))
  (let* ((active (ptr u64 mut) (ptr-field adsp_auv3_adapter active_ctx ad))
         (ctx i64 (atomic-xchg-u64! active 0 0 :acq-rel)))
    (if (= ctx 0) (return))
    (if (= (gate-close ctx (field-get adsp_auv3_adapter quiesce_timeout_ns ad)) 1) (call-leaf ctx-release (call-leaf ctx-view ctx)))
    (retire-context (ptr-addr ad) (sizeof adsp_auv3_adapter) ctx (sizeof adsp_auv3_active_ctx))))

;; Allocate and wire disjoint scratch. Stop at the first failed allocation or kernel call;
;; the caller releases exactly the blocks that were obtained.
(def- ctx-build ((vt (ptr adsp_kernel_vtable)) (addr u64) (rate u32) (h_max u32)) -> i32
  (let* ((ctx (ptr adsp_auv3_active_ctx mut) (call-leaf ctx-view addr))
         (bytes i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_bytes vt)))
         (max_frames i64 (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt)))
         (ring_cap i64 (call-fn-ptr (field-get adsp_kernel_vtable ring_capacity vt)))
         (ci i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
         (co i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt))))
    (if (= (plan-context (ptr-addr ctx) (sizeof adsp_auv3_active_ctx) bytes max_frames ring_cap ci co rate h_max) 0) (return 0))
    (let ((align i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_align vt))))
      (let ((slab i64 (slab-alloc bytes align (ptr-field adsp_auv3_active_ctx slab_mlocked ctx)))
            (plane i64 (* (field-get adsp_auv3_active_ctx h_max ctx) 4)))
        (field-put! adsp_auv3_active_ctx slab ctx slab)
        (if (= slab 0) (return 0))
        (if (!= ci 0)
          (let ((buf i64 (c-calloc ci plane)))
            (field-put! adsp_auv3_active_ctx in_scratch_mem ctx buf)
            (if (= buf 0) (return 0))))
        (if (!= co 0)
          (let ((buf i64 (c-calloc co plane)))
            (field-put! adsp_auv3_active_ctx out_scratch_mem ctx buf)
            (if (= buf 0) (return 0))))
        (if (or (= (wire-context (ptr-addr ctx) (sizeof adsp_auv3_active_ctx)) 0)
                (!= (call-fn-ptr (field-get adsp_kernel_vtable init vt) slab rate) 0)
                (!= (call-fn-ptr (field-get adsp_kernel_vtable prefault vt) slab) 0))
          (return 0))
        (return 1)))))

;; A zeroed, unpublished context starts closed and must not admit a callback before replay.
(def- gate-init ((gate (ptr adsp_gate mut))) -> void
  (let ((word (ptr u32 mut) (ptr-field adsp_gate word gate)) (ready (ptr u32 mut) (ptr-field adsp_gate ready gate)))
    (atomic-store-u32! word 0 2 :relaxed)
    (atomic-store-u32! ready 0 0 :relaxed)
    (field-put! adsp_gate ever_opened gate 0)))

;; Replay defaults/shadow parameters and close each voice gate before opening this context once.
(def- ctx-start ((ad (ptr adsp_auv3_adapter mut)) (addr u64)) -> void
  (let ((ctx (ptr adsp_auv3_active_ctx mut) (call-leaf ctx-view addr)))
    (alloca-fixed id (array u32 1)
      (alloca-fixed value (array f64 1)
        (let ((i i64 0))
          (while (!= (replay-step (ptr-addr ad) (sizeof adsp_auv3_adapter) i id value) 0)
            (call-fn-ptr (field-get adsp_kernel_vtable param_set (ptr-field adsp_auv3_adapter vt ad))
              (field-get adsp_auv3_active_ctx slab ctx) (ptr-load-u32 id 0) (ptr-load-f64 value 0))
            (set! i (+ i 1))))))
    (let* ((gate (ptr adsp_gate mut) (ptr-field adsp_auv3_active_ctx gate ctx))
           (ready (ptr u32 mut) (ptr-field adsp_gate ready gate)) (word (ptr u32 mut) (ptr-field adsp_gate word gate)))
      (atomic-store-u32! ready 0 1 :release)
      (if (= (field-get adsp_gate ever_opened gate) 0)
        (progn (field-put! adsp_gate ever_opened gate 1)
               (atomic-store-u32! word 0 4 :release))))))

;; Keep the C allocation's return value in a leaf that does not call void local leaves.
(def- alloc-context () -> u64 (return (c-calloc 1 (sizeof adsp_auv3_active_ctx))))

;; Allocate a fresh context and publish it only after it is fully initialized and open.
(def adsp_auv3_adapter_allocate ((ad (ptr adsp_auv3_adapter mut)) (rate u32) (h_max u32)) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ad) (= rate 0) (= h_max 0) (u> h_max 16384)) (return 0))
  (call-leaf adsp_auv3_adapter_deallocate ad)
  (let ((ctx i64 (call-leaf alloc-context))
        (active (ptr u64 mut) (ptr-field adsp_auv3_adapter active_ctx ad)))
    (if (= ctx 0) (return 0))
    (call-leaf gate-init (call-leaf gate-view ctx))
    (if (= (call-leaf ctx-build (ptr-field adsp_auv3_adapter vt ad) ctx rate h_max) 0)
      (progn (call-leaf ctx-release (call-leaf ctx-view ctx)) (c-free ctx) (return 0)))
    (call-leaf ctx-start ad ctx)
    (atomic-store-u64! active 0 ctx :release)
    (return 1)))

;; Relink, without reclaiming, a context still held by a callback.
(def- keep-busy ((ctx (ptr adsp_auv3_active_ctx mut)) (next u64)) -> void
  (field-put! adsp_auv3_active_ctx retired_next ctx next))

;; The host has stopped new callbacks and every started callback has returned or entered the gate.
;; Keep busy contexts for a later destroy; freeing any of those would race the callback.
(def adsp_auv3_adapter_destroy ((ad (ptr adsp_auv3_adapter mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? ad) (return))
  (call-leaf adsp_auv3_adapter_deallocate ad)
  (let ((ctx i64 (unretire-context (ptr-addr ad) (sizeof adsp_auv3_adapter))) (busy i64 0))
    (while (!= ctx 0)
      (if (= (gate-close ctx 0) 1)
        (progn (call-leaf ctx-release (call-leaf ctx-view ctx)) (c-free ctx))
        (progn (call-leaf keep-busy (call-leaf ctx-view ctx) busy) (set! busy ctx)))
      (set! ctx (unretire-context (ptr-addr ad) (sizeof adsp_auv3_adapter))))
    (if (!= busy 0) (field-put! adsp_auv3_adapter retired_list ad busy))))

;; Under the same host precondition, also reclaim the adapter unless a callback still holds it.
(def adsp_auv3_adapter_release ((ad (ptr adsp_auv3_adapter mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? ad) (return 0))
  (call-leaf adsp_auv3_adapter_destroy ad)
  (if (!= (field-get adsp_auv3_adapter retired_list ad) 0) (return 1))
  (c-free (ptr-addr ad))
  (return 0))
