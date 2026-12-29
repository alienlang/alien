;;; The hot-swap rack's public API: every C function that adsp_swap_rack.h declares, except its inline getters.
;;; The rack calls its kernels through their vtables, and calls adsp_gate.c, the hidden leaves of
;;; adsp_native_leaf_s.aln and adsp_native_core_leaf_s.aln, and libc's calloc, free and memset as C functions.
;;; Only setup and teardown reach libc or allocate. Windows builds adsp_swap_rack.c instead, since C calls and
;;; callbacks have no COFF support yet. Build with --hidden --allow-extern-c --allow-fp-simd --verify-ir.

;; The kernel vtable of adsp_gate.h. Slabs are address words, because a pointer loaded from a slot
;; could alias the buffers that go to the same callback.
(struct-layout adsp_event (kind u16) (flags u16) (target u32) (when u32) (group u32) (value f64))
(struct-layout adsp_kernel_vtable
  (abi_version (c-fn () -> u32)) (layout_hash (c-fn () -> u64))
  (slab_bytes (c-fn () -> u32)) (slab_align (c-fn () -> u32)) (max_frames (c-fn () -> u32))
  (channels_in (c-fn () -> u32)) (channels_out (c-fn () -> u32))
  (latency_frames (c-fn () -> u32)) (ring_capacity (c-fn () -> u32))
  (init (c-fn ((slab u64) (rate u32)) -> i32))
  (param_set (c-fn ((slab u64) (id u32) (value f64)) -> i32))
  (table_set (c-fn ((slab u64) (id u32) (data (ptr f32)) (n u32)) -> i32))
  (bank_set (c-fn ((slab u64) (id u32) (coeffs (ptr f64)) (n u32)) -> i32))
  (prefault (c-fn ((slab u64)) -> i32))
  (position (c-fn ((slab u64) (pos (ptr u32 mut))) -> i32))
  (ring_push_n (c-fn ((slab u64) (evs (ptr adsp_event)) (n u32)) -> i32))
  (process (c-fn ((slab u64) (ins (ptr u64)) (outs (ptr u64)) (frames u32)) -> i32))
  (process_interleaved (c-fn ((slab u64) (in (ptr f32)) (out (ptr f32 mut)) (frames u32)) -> i32)))

;; The slot and rack of adsp_swap_rack.h. native_core_leaf_s_test compares every offset with that header.
(struct-layout adsp_swap_slot
  (vt adsp_kernel_vtable) (slab u64) (slab_bytes u32) (slab_cap_bytes u32) (slab_align u32) (mlocked i32)
  (sample_rate u32) (max_frames u32) (ch_in u32) (ch_out u32) (initialized i32))
(struct-layout adsp_producer_gate (word u32))
(struct-layout adsp_swap_rack
  (slot0 adsp_swap_slot) (slot1 adsp_swap_slot) (max_frames u32) (ch_in u32) (ch_out u32) (xfade_buf u64) (xfade_ptrs u64)
  (active_idx u32) (swap_state u32) (gen u32) (req_xfade_frames u32) (ctrl_active_idx u32) (standby_ready i32)
  (failed i32) (xfade_total u32) (xfade_pos u32) (prod_gate adsp_producer_gate) (swaps_completed u64)
  (swap_errors u64) (xfade_samples_rendered u64) (process_calls u64) (process_errors u64))

;; Allocation and setup.
(extern-c c-calloc ((n u64) (size u64)) -> u64 "calloc")
(extern-c c-free ((p u64)) -> void "free")
(extern-c c-memset ((p u64) (byte i32) (n u64)) -> u64 "memset")
(extern-c slab-alloc ((bytes u32) (align u32) (mlocked (ptr i32 mut))) -> u64 "adsp_slab_alloc")
(extern-c slab-free ((slab u64) (bytes u32) (mlocked i32)) -> void "adsp_slab_free")
(extern-c prefault ((p u64) (n i64) (zero i64)) -> i64 "adsp_s_prefault")

;; Kernel checks and the producer gate.
(extern-c vtable-ok ((vt (ptr adsp_kernel_vtable)) (h_max u32)) -> i32 "adsp_validate_kernel_vtable")
(extern-c producer-enter ((pg (ptr adsp_producer_gate mut))) -> i32 "adsp_producer_try_enter")
(extern-c producer-leave ((pg (ptr adsp_producer_gate mut))) -> void "adsp_producer_leave")
(extern-c producer-pause ((pg (ptr adsp_producer_gate mut)) (timeout_ns u64)) -> i32 "adsp_producer_pause_and_wait")
(extern-c producer-resume ((pg (ptr adsp_producer_gate mut))) -> void "adsp_producer_resume")

;; Leaves that check and update rack state. Each takes a struct and its size as one byte slice.
(extern-c init-check ((rate i64) (frames i64) (vt_frames i64) (ci i64) (co i64)) -> i64 "adsp_s_swap_init_check")
(extern-c finish-init ((r (ptr adsp_swap_rack mut)) (n i64) (ptrs u64) (dims i64) (buf u64) (ptrs_word u64)) -> i64 "adsp_s_swap_finish_init")
(extern-c slot-begin ((s (ptr adsp_swap_slot mut)) (n i64) (bytes i64) (align i64)) -> i64 "adsp_s_core_swap_slot_begin")
(extern-c ctrl-standby ((r (ptr adsp_swap_rack)) (n i64) (flags i64) (rate i64) (frames i64)) -> i64 "adsp_s_swap_ctrl_standby")
(extern-c reclaim-apply ((r (ptr adsp_swap_rack mut)) (n i64) (act i64)) -> i64 "adsp_s_swap_reclaim_apply")
(extern-c commit-prep ((r (ptr adsp_swap_rack mut)) (n i64) (fade i64) (warm i64) (state i64) (act i64)) -> i64 "adsp_s_swap_commit_prep")
(extern-c abort-pending ((r (ptr adsp_swap_rack mut)) (n i64)) -> i64 "adsp_s_core_swap_abort")
(extern-c push-fanout ((r (ptr adsp_swap_rack)) (n i64) (state i64) (act i64)) -> i64 "adsp_s_core_swap_push_fanout")

;; Leaves of the real-time path.
(extern-c proc-validate ((r (ptr adsp_swap_rack mut)) (n i64) (ins (ptr u64)) (outs (ptr u64)) (frames i64)) -> i64 "adsp_s_swap_proc_validate")
(extern-c proc-begin ((r (ptr adsp_swap_rack mut)) (n i64)) -> i64 "adsp_s_core_swap_proc_begin")
(extern-c fade-step ((r (ptr adsp_swap_rack mut)) (n i64) (rc_old i64) (rc_new i64) (frames i64)) -> i64 "adsp_s_swap_proc_xfade_step")
(extern-c fade-done ((r (ptr adsp_swap_rack mut)) (n i64) (faded i64)) -> i64 "adsp_s_swap_proc_xfade_done")
(extern-c blend ((outs (ptr u64)) (fades (ptr u64)) (step i64) (total i64) (frames i64) (chans i64)) -> i64 "adsp_s_core_swap_blend")
(extern-c move-words ((dst u64) (dst_off i64) (src u64) (src_off i64) (n i64)) -> i64 "adsp_s_core_swap_u32_move")
(extern-c count-event ((r (ptr adsp_swap_rack mut)) (n i64) (off i64)) -> i64 "adsp_s_swap_telemetry_inc")

;; View an address, or a vtable, as words.
(def- as-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))

;; One of the two slots.
(def- slot-at ((r (ptr adsp_swap_rack mut)) (i i64)) -> (ptr adsp_swap_slot mut)
  (if (= i 0) (return (ptr-field adsp_swap_rack slot0 r)))
  (return (ptr-field adsp_swap_rack slot1 r)))

;; Acquire the swap state.
(def- load-state ((r (ptr adsp_swap_rack))) -> i64
  (let ((state (ptr u32) (ptr-field adsp_swap_rack swap_state r)))
    (return (atomic-load-u32 state 0 :acquire))))

;; Acquire the index of the active slot.
(def- load-active ((r (ptr adsp_swap_rack))) -> i64
  (let ((active (ptr u32) (ptr-field adsp_swap_rack active_idx r)))
    (return (atomic-load-u32 active 0 :acquire))))

;; Free a slot's slab and clear the slot.
(def- slot-free ((s (ptr adsp_swap_slot mut))) -> void
  (if (!= (field-get adsp_swap_slot slab s) 0)
    (slab-free (field-get adsp_swap_slot slab s) (field-get adsp_swap_slot slab_cap_bytes s) (field-get adsp_swap_slot mlocked s)))
  (c-memset (ptr-addr s) 0 (sizeof adsp_swap_slot)))

;; Give a slot a zeroed slab for nb bytes at alignment na, keeping the old slab if it fits. Returns ADSP_OK or
;; ADSP_ERR_SLAB.
(def- slot-slab ((s (ptr adsp_swap_slot mut)) (nb i64) (na i64)) -> i64
  (if (!= (slot-begin s (sizeof adsp_swap_slot) nb na) 0)
    (progn
      (c-memset (field-get adsp_swap_slot slab s) 0 nb)
      (return 0)))
  (if (!= (field-get adsp_swap_slot slab s) 0)
    (slab-free (field-get adsp_swap_slot slab s) (field-get adsp_swap_slot slab_cap_bytes s) (field-get adsp_swap_slot mlocked s)))
  (field-put! adsp_swap_slot slab s 0)
  (field-put! adsp_swap_slot slab_cap_bytes s 0)
  (field-put! adsp_swap_slot slab_align s 0)
  (field-put! adsp_swap_slot mlocked s 0)
  (let* ((locked i32 0) (mem i64 (slab-alloc nb na (slot-addr locked))))
    (if (= mem 0) (return -1))
    (field-put! adsp_swap_slot slab s mem)
    (field-put! adsp_swap_slot slab_cap_bytes s nb)
    (field-put! adsp_swap_slot slab_align s na)
    (field-put! adsp_swap_slot mlocked s locked)
    (return 0)))

;; Copy a kernel's 18 entry points into a slot.
(def- copy-vtable ((s (ptr adsp_swap_slot mut)) (vt (ptr adsp_kernel_vtable))) -> void
  (let-mv ((dst (ptr u64 mut)) (src (ptr u64 mut))) (call-leaf as-words (ptr-addr s) (ptr-addr vt))
    (let ((i i64 0))
      (while (< i (shr (sizeof adsp_kernel_vtable) 3))
        (ptr-put-u64! dst i (ptr-load-u64 src i))
        (set! i (+ i 1))))))

;; Start kernel vt in slot i, which stays uninitialized when any step fails. It picks the slot itself, because a
;; pointer that slot-at returns could alias vt.
(def- slot-setup ((r (ptr adsp_swap_rack mut)) (i i64) (vt (ptr adsp_kernel_vtable)) (rate i64)) -> i64
  (let* ((s (ptr adsp_swap_slot mut) (if (= i 0) (ptr-field adsp_swap_rack slot0 r) (ptr-field adsp_swap_rack slot1 r)))
         (nb i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_bytes vt)))
         (na i64 (call-fn-ptr (field-get adsp_kernel_vtable slab_align vt)))
         (rc i64 (call-leaf slot-slab s nb na)))
    (if (!= rc 0) (return rc))
    (set! rc (call-fn-ptr (field-get adsp_kernel_vtable init vt) (field-get adsp_swap_slot slab s) rate))
    (if (!= rc 0) (return rc))
    (set! rc (call-fn-ptr (field-get adsp_kernel_vtable prefault vt) (field-get adsp_swap_slot slab s)))
    (if (!= rc 0) (return rc))
    (call-leaf copy-vtable s vt)
    (field-put! adsp_swap_slot slab_bytes s nb)
    (field-put! adsp_swap_slot sample_rate s rate)
    (field-put! adsp_swap_slot max_frames s (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt)))
    (field-put! adsp_swap_slot ch_in s (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
    (field-put! adsp_swap_slot ch_out s (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt)))
    (field-put! adsp_swap_slot initialized s 1)
    (return 0)))

;; Pause the producer for up to 50 ms. Returns ADSP_SWAP_ERR_TIMEOUT when it stays busy.
(def- pause-producer ((r (ptr adsp_swap_rack mut))) -> i64
  (return (if (!= (producer-pause (ptr-field adsp_swap_rack prod_gate r) 50000000) 0) 0 -7)))

;; Check a control operation on the standby slot. Returns that slot's index, 2 when a finished swap must be
;; reclaimed first, or an error.
(def- check-standby ((r (ptr adsp_swap_rack)) (flags i64) (rate i64) (frames i64)) -> i64
  (return (ctrl-standby r (sizeof adsp_swap_rack) (bit-or flags (shl (call-leaf load-state r) 8)) rate frames)))

;; Channel count as 16 bits of the standby flags. One over the maximum of 256 becomes 65535, which no rack has.
(def- chan-bits ((n i64)) -> i64 (return (if (> n 256) 65535 n)))

;; Free a rack's crossfade buffers.
(def- free-fades ((buf i64) (ptrs i64)) -> void
  (c-free buf)
  (c-free ptrs))

;; Start kernel vt in slot 0 and allocate the crossfade buffers.
(def adsp_swap_rack_init ((r (ptr adsp_swap_rack mut)) (vt (ptr adsp_kernel_vtable)) (sample_rate u32) (max_frames u32)) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? r) (ptr-null? vt) (= sample_rate 0) (= max_frames 0) (> max_frames 4096)) (return -2))
  (if (= (vtable-ok vt 4096) 0) (return -2))
  (let* ((ci i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in vt)))
         (co i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out vt)))
         (vt_frames i64 (call-fn-ptr (field-get adsp_kernel_vtable max_frames vt))))
    (if (= (init-check sample_rate max_frames vt_frames ci co) 0) (return -2))
    (c-memset (ptr-addr r) 0 (sizeof adsp_swap_rack))
    (let* ((n i64 (* co max_frames)) (buf i64 (c-calloc n 4)) (ptrs i64 (c-calloc co 8)))
      (if (or (= buf 0) (= ptrs 0))
        (progn
          (call-leaf free-fades buf ptrs)
          (return -1)))
      (prefault buf (* n 4) 0)
      (let ((rc i64 (call-leaf slot-setup r 0 vt sample_rate)))
        (if (!= rc 0)
          (progn
            (call-leaf slot-free (call-leaf slot-at r 0))
            (call-leaf free-fades buf ptrs)
            (return rc))))
      (finish-init r (sizeof adsp_swap_rack) ptrs (bit-or max_frames (bit-or (shl ci 16) (shl co 32))) buf ptrs)
      (return 0))))

;; Take a finished swap back to idle, which makes the retired slot the warm standby. Returns whether there was one.
(def adsp_swap_rack_poll_reclaim ((r (ptr adsp_swap_rack mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return 0))
  (if (!= (call-leaf load-state r) 3) (return 0))
  (let ((state (ptr u32 mut) (ptr-field adsp_swap_rack swap_state r)))
    (if (= (reclaim-apply r (sizeof adsp_swap_rack) (call-leaf load-active r)) 0) (return 0))
    (atomic-store-u32! state 0 0 :release)
    (return 1)))

;; Start kernel new_vt in the standby slot, with the producer paused.
(def adsp_swap_rack_prepare ((r (ptr adsp_swap_rack mut)) (new_vt (ptr adsp_kernel_vtable)) (sample_rate u32)) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (if (!= (field-get adsp_swap_rack failed r) 0) (return -7))
  (if (ptr-null? new_vt) (return -2))
  (if (= (vtable-ok new_vt 4096) 0) (return -2))
  (let* ((ci i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_in new_vt)))
         (co i64 (call-fn-ptr (field-get adsp_kernel_vtable channels_out new_vt)))
         (frames i64 (call-fn-ptr (field-get adsp_kernel_vtable max_frames new_vt)))
         (flags i64 (bit-or 2 (bit-or (shl (call-leaf chan-bits ci) 16) (shl (call-leaf chan-bits co) 32))))
         (sb i64 (call-leaf check-standby r flags sample_rate frames)))
    (if (= sb 2)
      (progn
        (call-leaf adsp_swap_rack_poll_reclaim r)
        (set! sb (call-leaf check-standby r flags sample_rate frames))))
    (if (= sb 2) (return -3))
    (if (< sb 0) (return sb))
    (if (!= (call-leaf pause-producer r) 0) (return -7))
    (field-put! adsp_swap_rack standby_ready r 0)
    (let ((rc i64 (call-leaf slot-setup r sb new_vt sample_rate)))
      (field-put! adsp_swap_rack standby_ready r (if (= rc 0) 1 0))
      (producer-resume (ptr-field adsp_swap_rack prod_gate r))
      (return rc))))

;; Set one parameter of the staged standby kernel, with the producer paused.
(def adsp_swap_rack_prepare_param ((r (ptr adsp_swap_rack mut)) (param_id u32) (value f64)) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (let ((sb i64 (call-leaf check-standby r 0 0 0)))
    (if (< sb 0) (return sb))
    (if (!= (call-leaf pause-producer r) 0) (return -7))
    (let* ((s (ptr adsp_swap_slot mut) (call-leaf slot-at r sb))
           (rc i64 (call-fn-ptr (field-get adsp_kernel_vtable param_set (ptr-field adsp_swap_slot vt s))
                                (field-get adsp_swap_slot slab s) param_id value)))
      (producer-resume (ptr-field adsp_swap_rack prod_gate r))
      (return rc))))

;; Publish a swap to the standby slot. A warm commit also reclaims a finished swap first.
(def- commit-swap ((r (ptr adsp_swap_rack mut)) (fade i64) (warm i64)) -> i64
  (if (ptr-null? r) (return -2))
  (let* ((state i64 (call-leaf load-state r))
         (act i64 (if (and (!= warm 0) (= state 3)) (call-leaf load-active r) 0))
         (rc i64 (commit-prep r (sizeof adsp_swap_rack) fade warm state act)))
    (if (!= rc 0) (return rc))
    (let* ((gen (ptr u32 mut) (ptr-field adsp_swap_rack gen r)) (state_word (ptr u32 mut) (ptr-field adsp_swap_rack swap_state r))
           (_gen i64 (atomic-xadd-u32! gen 0 1 :relaxed)))
      (atomic-store-u32! state_word 0 1 :release)
      (return 0))))

;; Commit the kernel that prepare staged, fading over xfade_frames.
(def adsp_swap_rack_commit ((r (ptr adsp_swap_rack mut)) (xfade_frames u32)) -> i32
  (attrs (visibility default))
  (return (call-leaf commit-swap r xfade_frames 0)))

;; Commit the other slot as it is, without starting its kernel again.
(def adsp_swap_rack_commit_warm ((r (ptr adsp_swap_rack mut)) (xfade_frames u32)) -> i32
  (attrs (visibility default))
  (return (call-leaf commit-swap r xfade_frames 1)))

;; Take back a swap that the audio thread hasn't started.
(def adsp_swap_rack_abort ((r (ptr adsp_swap_rack mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (return (abort-pending r (sizeof adsp_swap_rack))))

;; Free the standby slot, with the producer paused.
(def adsp_swap_rack_free_standby ((r (ptr adsp_swap_rack mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (call-leaf adsp_swap_rack_poll_reclaim r)
  (let ((sb i64 (call-leaf check-standby r 1 0 0)))
    (if (< sb 0) (return sb))
    (if (!= (call-leaf pause-producer r) 0) (return -7))
    (field-put! adsp_swap_rack standby_ready r 0)
    (call-leaf slot-free (call-leaf slot-at r sb))
    (producer-resume (ptr-field adsp_swap_rack prod_gate r))
    (return 0)))

;; Silence every output, or fill it from the crossfade channels when fades isn't 0.
(def- fill-outs ((r (ptr adsp_swap_rack)) (outs (ptr u64)) (fades i64) (frames i64)) -> void
  (if (or (ptr-null? outs) (= frames 0)) (return))
  (let-mv ((src (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words fades 0)
    (let ((c i64 0) (chans i64 (field-get adsp_swap_rack ch_out r)))
      (while (< c chans)
        (move-words (ptr-load-u64 outs c) 0 (if (ptr-null? src) 0 (ptr-load-u64 src c)) 0 frames)
        (set! c (+ c 1))))))

;; Render one block with slot i's kernel.
(def- run-kernel ((r (ptr adsp_swap_rack)) (i i64) (ins (ptr u64)) (outs (ptr u64)) (frames i64)) -> i64
  (let ((s (ptr adsp_swap_slot) (if (= i 0) (ptr-field adsp_swap_rack slot0 r) (ptr-field adsp_swap_rack slot1 r))))
    (return (call-fn-ptr (field-get adsp_kernel_vtable process (ptr-field adsp_swap_slot vt s))
                         (field-get adsp_swap_slot slab s) ins outs frames))))

;; End a swap with act as the active slot.
(def- publish-done ((r (ptr adsp_swap_rack mut)) (act i64)) -> void
  (let ((active (ptr u32 mut) (ptr-field adsp_swap_rack active_idx r)) (state (ptr u32 mut) (ptr-field adsp_swap_rack swap_state r)))
    (atomic-store-u32! active 0 act :release)
    (atomic-store-u32! state 0 3 :release)))

;; Render one block of a crossfade away from slot act. A kernel that fails ends the fade early: the other
;; kernel's audio plays on, and two failures give silence.
(def- render-fade ((r (ptr adsp_swap_rack mut)) (act i64) (ins (ptr u64)) (outs (ptr u64)) (frames i64)) -> i64
  (let-mv ((fades (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (field-get adsp_swap_rack xfade_ptrs r) 0)
    ;; The standby goes first, because the active kernel overwrites the input of an in-place host.
    (let* ((rc_new i64 (call-leaf run-kernel r (- 1 act) ins fades frames))
           (rc_old i64 (call-leaf run-kernel r act ins outs frames))
           (step i64 (fade-step r (sizeof adsp_swap_rack) rc_old rc_new frames)))
      (cond
        ((= step 1) (call-leaf publish-done r act) (return 0))
        ((= step 2)
         (call-leaf publish-done r (- 1 act))
         (call-leaf fill-outs r outs (ptr-addr fades) frames)
         (return 0))
        ((= step 3)
         (call-leaf publish-done r act)
         (call-leaf fill-outs r outs 0 frames)
         (return rc_old)))
      (blend outs fades step (field-get adsp_swap_rack xfade_total r) frames (field-get adsp_swap_rack ch_out r))
      (if (!= (fade-done r (sizeof adsp_swap_rack) (shr step 32)) 0) (call-leaf publish-done r (- 1 act)))
      (return 0))))

;; Render one block on the audio thread. ins and outs are arrays of channel pointers.
(def adsp_swap_rack_process ((r (ptr adsp_swap_rack mut)) (ins (ptr u64)) (outs (ptr u64)) (frames u32)) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (let ((v i64 (proc-validate r (sizeof adsp_swap_rack) ins outs frames)))
    (if (< v 0)
      (progn
        (if (= v -1) (call-leaf fill-outs r outs 0 frames))
        (return (if (= v -2) 0 -2)))))
  (let* ((begun i64 (proc-begin r (sizeof adsp_swap_rack))) (act i64 (shr begun 32)))
    (if (= (bit-and begun 4294967295) 2) (return (call-leaf render-fade r act ins outs frames)))
    (let ((rc i64 (call-leaf run-kernel r act ins outs frames)))
      (if (!= rc 0)
        (progn
          (call-leaf fill-outs r outs 0 frames)
          (count-event r (sizeof adsp_swap_rack) (offsetof adsp_swap_rack process_errors))))
      (return rc))))

;; Push a batch into slot i's kernel.
(def- push-slot ((r (ptr adsp_swap_rack)) (i i64) (evs (ptr adsp_event)) (n i64)) -> i64
  (let ((s (ptr adsp_swap_slot) (if (= i 0) (ptr-field adsp_swap_rack slot0 r) (ptr-field adsp_swap_rack slot1 r))))
    (return (call-fn-ptr (field-get adsp_kernel_vtable ring_push_n (ptr-field adsp_swap_slot vt s))
                         (field-get adsp_swap_slot slab s) evs n))))

;; Push events from the producer thread, to both slots during a swap. The active slot's error wins.
(def adsp_swap_rack_push_events ((r (ptr adsp_swap_rack mut)) (evs (ptr adsp_event)) (n u32)) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (if (or (= (field-get adsp_swap_rack max_frames r) 0) (and (ptr-null? evs) (> n 0))) (return -2))
  (if (= n 0) (return 0))
  (if (= (producer-enter (ptr-field adsp_swap_rack prod_gate r)) 0) (return -3))
  (let* ((state i64 (call-leaf load-state r)) (act i64 (call-leaf load-active r))
         (rc i64 (call-leaf push-slot r act evs n))
         (sb i64 (push-fanout r (sizeof adsp_swap_rack) state act)))
    (if (>= sb 0)
      (let ((rc2 i64 (call-leaf push-slot r sb evs n)))
        (if (= rc 0) (set! rc rc2))))
    (producer-leave (ptr-field adsp_swap_rack prod_gate r))
    (return rc)))

;; Free the rack. A producer that stays busy latches failed and leaks the rack instead of freeing memory in use.
(def adsp_swap_rack_destroy ((r (ptr adsp_swap_rack mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? r) (return -2))
  (if (= (field-get adsp_swap_rack failed r) 0)
    (if (= (call-leaf pause-producer r) 0)
      (progn
        (call-leaf slot-free (call-leaf slot-at r 0))
        (call-leaf slot-free (call-leaf slot-at r 1))
        (call-leaf free-fades (field-get adsp_swap_rack xfade_buf r) (field-get adsp_swap_rack xfade_ptrs r))
        (c-memset (ptr-addr r) 0 (sizeof adsp_swap_rack))
        (return 0))))
  (field-put! adsp_swap_rack failed r 1)
  (return -7))
