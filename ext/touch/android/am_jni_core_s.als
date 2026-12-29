;;; ext/touch/android/am_jni_core_s.als -- Process-wide slot table, mutex and
;;; owner-thread state of the AlienTouch Android JNI bridge, without a runtime or a GC.
;;;
;;; This is a function-by-function port of the state half of ext/touch/android/am_jni_bridge.c
;;; (at 46c344637e, as amended upstream through b7d248f2be): g_slots, slots_lock/unlock, the owner token and
;;; slot_transition/slot_release. The pure table logic stays in lib/touch/am_jni_leaf_s.aln;
;;; this file only serializes calls to it, owns the retired snapshot, and frees it.
;;;
;;; The slot stride is ALWAYS 112 bytes (dev layout), in every build mode: release builds
;;; simply never touch the dev_tape fields. The leaf accepts both 6144 and 7168 byte tables,
;;; so one layout serves all modes and no size is ever guessed.
;;;
;;; Threading mirrors the C bridge exactly: one pthread mutex serializes every slot-table and
;;; registry transition, and a pthread key carries a per-thread monotonic owner token (small
;;; integers cast through void*, never dereferenced). Tokens are assigned lazily on INSTALL
;;; under the lock, starting at 1; 0 means no owner yet. Like the C _Thread_local, this needs
;;; no destructor: tokens are plain integers, not pointers.
;;;
;;; Compile with --allow-extern-c --allow-static-mut -O2 --verify-ir for x86-64/AArch64 Linux
;;; and Android ELF64. Other bridge modules reach the slots only through the am_jni_b_*
;;; accessors below, so this file is the single home of the slot layout.
;;;
;;; Test hooks: slot_transition, slot_release and g_slots keep their C ABI and symbol names,
;;; so tests/touch/leaf_s/android_cases/bridge_state.als drives them unchanged.

;; AmJniSlot, byte for byte as in the retired am_jni_leaf_s.h (dev layout, 112 bytes).
;; Struct layouts do not auto-pad: every pad is explicit, and test rows pin the owned
;; pointer offsets 24, 32, 40, 72, 80 and 96.
(struct-layout AmJniSlot
  (in_use u8) (busy u8) (apply_in_progress u8) (deferred_destroy u8)
  (gen u32) (owner_tid u64)
  (app c-ptr) (anim c-ptr) (ambs_gate c-ptr) (ambs_buf c-ptr)
  (vl_heights c-ptr) (vl_bit c-ptr) (vl_cap u32) (vl_count u32)
  (varlist_heights c-ptr) (varlist_bit c-ptr) (varlist_inited u8)
  (abi_pad (array u8 7)) (dev_tape c-ptr) (tape_recording u8) (abi_pad2 (array u8 7)))

;; The 64 slots and one sync block. The mutable AOT registry table lives in
;; am_jni_aotreg_s.als, so Wave 3 and AOT-only links contain no registry at all.
;; The sync block holds: pthread_once_t at 0, pthread_key_t at 4, ready flag at 8,
;; last owner token at 16, and a 64-byte pthread_mutex_t at 24.
(static-buf g_slots 7168 :align 8 :export)
(static-buf am_jni_b_sync 128 :align 8)
(const-ptr-table am_jni_b_addrs ((static-addr am_jni_b_sync) (static-addr g_slots)))

(extern-c c_free "free" ((pp i64)) -> void)
(extern-c c_mutex_init "pthread_mutex_init" ((mm i64) (aa i64)) -> i32)
(extern-c c_mutex_destroy "pthread_mutex_destroy" ((mm i64)) -> i32)
(extern-c c_mutex_lock "pthread_mutex_lock" ((mm i64)) -> i32)
(extern-c c_mutex_unlock "pthread_mutex_unlock" ((mm i64)) -> i32)
(extern-c c_key_create "pthread_key_create" ((kk i64) (dd i64)) -> i32)
(extern-c c_key_get "pthread_getspecific" ((kk i64)) -> i64)
(extern-c c_key_set "pthread_setspecific" ((kk i64) (vv i64)) -> i32)
(extern-c c_once "pthread_once" ((oo i64) (ff (c-fn () -> void))) -> i32)
(extern-c s_slots "am_jni_s_slots"
  ((tab c-ptr) (nn i64) (op i64) (hh i64) (tid i64) (dead c-ptr) (dlen i64)) -> i64)
(extern-c app_destroy "am_app_destroy" ((aa i64)) -> void)

;; Base address of the sync block.
(def- sync-base () -> i64 (return (table-ref am_jni_b_addrs 0)))

;; One-time mutex and key setup. The ready flag is set only when both calls succeed,
;; so a failed init fails every later call closed instead of running unlocked. A key
;; failure destroys the mutex it just made, because nothing will ever lock it.
(def- sync-init () -> void
  (let ((bb i64 (call-leaf sync-base)))
    (if (= (c_mutex_init (+ bb 24) 0) 0)
      (if (= (c_key_create (+ bb 4) 0) 0)
        (put-u32! am_jni_b_sync 8 1)
        (c_mutex_destroy (+ bb 24))))))

;; Run the one-time setup and report whether the bridge is ready.
(def- sync-ensure () -> i64
  (c_once (call-leaf sync-base) (leaf-addr sync-init))
  (return (load-u32 am_jni_b_sync 8)))

;; Serialize one slot-table or registry transition.
(def- slots-lock () -> i64 (return (c_mutex_lock (+ (call-leaf sync-base) 24))))
(def- slots-unlock () -> i64 (return (c_mutex_unlock (+ (call-leaf sync-base) 24))))

;; This thread's owner token, or 0 when unset. Callers hold the slot lock and the
;; bridge is already ready, so the key is read directly instead of running
;; pthread_once again under the lock. The key holds small integer tokens cast
;; through void*, so the value is used as-is and never dereferenced.
(def- my-token () -> i64
  (return (c_key_get (load-u32 am_jni_b_sync 4))))

;; Assign this thread a fresh monotonic token under the caller's lock (INSTALL only).
;; Returns 0 when saturated or pthread_setspecific fails, without consuming the token:
;; the leaf then refuses the install and the caller destroys the app, rather than
;; stranding it behind an owner this thread can never present again.
(def- ensure-owner () -> i64
  (let ((tt i64 (call-leaf my-token)))
    (if (!= tt 0) (return tt))
    (let ((last i64 (load-u64 am_jni_b_sync 16)))
      (if (= last -1) (return 0))
      (set! tt (+ last 1))
      (if (!= (c_key_set (load-u32 am_jni_b_sync 4) tt) 0) (return 0))
      (put-u64! am_jni_b_sync 16 tt)
      (return tt))))

;; Base address of slot idx.
(def- slot-at ((idx i64)) -> i64
  (return (+ (table-ref am_jni_b_addrs 1) (* idx (sizeof AmJniSlot)))))

;; i64 address as an opaque pointer.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))

;; Take the lock and pick the owner token under it. The install path assigns the token
;; here, like the C bridge, so two threads installing at once never draw the same one.
(def- lock-token ((op i64) (hh i64)) -> i64
  (call-leaf slots-lock)
  (return (if (and (= op 7) (!= hh 0)) (call-leaf ensure-owner) (call-leaf my-token))))

;; App of one slot under the lock, or 0 outside the table.
(def- slot-app ((idx i64)) -> i64
  (return (if (< idx 64) (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot app))) 0)))

;; Move one slot transition under the lock, retiring under it exactly like the C bridge.
;; The return value is always a signed status (or the install handle); a live app goes to
;; app_out when set, never through the status word, because an AArch64 MTE/TBI tagged heap
;; pointer has its top bits set and would read as a negative status. The out slot is
;; cleared at entry, so a retirement (1 here, mapped to 0 by the wrappers) and every
;; failure path report no app rather than whatever the caller left there. The retire
;; snapshot lives on the stack like the C local, so release and destroy can't fail
;; on allocation. Ownership is explicit even before the lock exists: an install
;; the failed one-time setup rejects destroys its fresh app exactly once, the
;; same end a full table gives it, so nativeCreate's 0 never leaves the caller
;; owning an app it can't name.
(def- trans-run ((handle i64) (op i64) (app_out i64)) -> i64
  (if (!= app_out 0)
    (ptr-put-u64! (ptr-cast (call-leaf as-ptr app_out) (ptr u64 mut)) 0 0))
  (if (= (call-leaf sync-ensure) 0)
    (progn
      (if (and (= op 7) (!= handle 0)) (app_destroy handle))
      (return (if (= op 7) 0 -1))))
  (local-buf dead (sizeof AmJniSlot))
  (let ((tid i64 (call-leaf lock-token op handle)) (idx i64 (bit-and handle 4294967295)))
    ;; Read the app under the lock first: no transition that returns 0 changes it, and
    ;; the verifier can't follow a static load after C receives the stack snapshot.
    (let ((app i64 (call-leaf slot-app idx)))
      (let ((rc i64 (s_slots g_slots (* 64 (sizeof AmJniSlot)) op handle tid dead
                             (sizeof AmJniSlot))))
        (let ((d0 i64 (load-u64 dead (offsetof AmJniSlot anim))) (d1 i64 (load-u64 dead (offsetof AmJniSlot ambs_gate)))
              (d2 i64 (load-u64 dead (offsetof AmJniSlot ambs_buf))) (d3 i64 (load-u64 dead (offsetof AmJniSlot varlist_heights)))
              (d4 i64 (load-u64 dead (offsetof AmJniSlot varlist_bit))) (d5 i64 (load-u64 dead (offsetof AmJniSlot dev_tape)))
              (d6 i64 (load-u64 dead (offsetof AmJniSlot app))))
        (call-leaf slots-unlock)
        (if (and (= op 7) (= rc 0) (!= handle 0)) (app_destroy handle))
        (if (!= rc 1)
          (progn
            (if (and (!= app_out 0) (= rc 0))
              (ptr-put-u64! (ptr-cast (call-leaf as-ptr app_out) (ptr u64 mut)) 0 app))
            (return rc)))
        (call-leaf free-one d0)
        (call-leaf free-one d1)
        (call-leaf free-one d2)
        (call-leaf free-one d3)
        (call-leaf free-one d4)
        (call-leaf free-one d5)
        (app_destroy d6)
        (return 1))))))

;; Acquire a slot for the other bridge modules. Returns only the signed status: 0 with
;; the app in app_out, 0 with app_out still clear for a finish-apply that retired a
;; deferred destroy, or the negative status. The index is the handle's low word.
(def am_jni_b_acquire ((handle i64) (op i64) (app_out i64)) -> i64
  (let ((rc i64 (call-leaf trans-run handle op app_out)))
    (return (if (= rc 1) 0 rc))))

;; C ABI test hook. app_out/idx_out take the app and index on an acquired slot; both may be 0.
(def slot_transition ((handle i64) (op i64) (app_out i64) (idx_out i64)) -> i64
  (let ((rc i64 (call-leaf trans-run handle op (if (= op 7) 0 app_out))))
    (if (and (= rc 0) (!= app_out 0) (!= idx_out 0) (!= op 7))
      (ptr-put-u32! (ptr-cast (call-leaf as-ptr idx_out) (ptr u32 mut)) 0 (bit-and handle 4294967295)))
    (return (if (= rc 1) 0 rc))))

;; Free one owned block unless null.
(def- free-one ((pp i64)) -> i64 (if (!= pp 0) (c_free pp)) (return 0))

;; Release an acquired slot by index.
(def slot_release ((idx i64)) -> void (call-leaf slot_transition idx 5 0 0) (return))

;; The slot-table mutex for the AOT registry module, which serializes its table under the
;; same lock as the C bridge did. Locking runs the one-time setup first and returns 0 when
;; the bridge never became ready, so a registry call that arrives before any slot call
;; (a generated AOT module registering at load) still locks an initialized mutex.
(def am_jni_b_slots_lock () -> i64
  (if (= (call-leaf sync-ensure) 0) (return 0))
  (call-leaf slots-lock)
  (return 1))
(def am_jni_b_slots_unlock () -> i64 (call-leaf slots-unlock) (return 0))

;; Slot field accessors for the other bridge modules. Offsets come from the layout above.
(def am_jni_b_slot_anim ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot anim)))))
(def am_jni_b_slot_put_anim ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot anim)) vv) (return 0))
(def am_jni_b_slot_gate ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot ambs_gate)))))
(def am_jni_b_slot_put_gate ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot ambs_gate)) vv) (return 0))
(def am_jni_b_slot_buf ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot ambs_buf)))))
(def am_jni_b_slot_put_buf ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot ambs_buf)) vv) (return 0))
(def am_jni_b_slot_vl ((idx i64)) -> i64
  (return (+ (call-leaf slot-at idx) (offsetof AmJniSlot vl_heights))))
(def am_jni_b_slot_heights ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_heights)))))
(def am_jni_b_slot_put_heights ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_heights)) vv) (return 0))
(def am_jni_b_slot_bit ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_bit)))))
(def am_jni_b_slot_put_bit ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_bit)) vv) (return 0))
(def am_jni_b_slot_vl_inited ((idx i64)) -> i64
  (return (at g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_inited)))))
(def am_jni_b_slot_put_vl_inited ((idx i64) (vv i64)) -> i64
  (put! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot varlist_inited)) vv) (return 0))
(def am_jni_b_slot_tape ((idx i64)) -> i64
  (return (load-u64 g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot dev_tape)))))
(def am_jni_b_slot_put_tape ((idx i64) (vv i64)) -> i64
  (put-u64! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot dev_tape)) vv) (return 0))
(def am_jni_b_slot_recording ((idx i64)) -> i64
  (return (at g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot tape_recording)))))
(def am_jni_b_slot_put_recording ((idx i64) (vv i64)) -> i64
  (put! g_slots (+ (* idx (sizeof AmJniSlot)) (offsetof AmJniSlot tape_recording)) vv) (return 0))
