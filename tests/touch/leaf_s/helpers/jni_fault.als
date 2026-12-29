;;; tests/touch/leaf_s/helpers/jni_fault.als -- Fault-injection and tagged-pointer
;;; program for the Typed Alien-S JNI bridge, linked against the pristine dev bridge
;;; objects. The linker wraps malloc/free/pthread_setspecific into the leaves below
;;; (--wrap plus --defsym, since Alien-S reserves the __wrap_ names), so the bridge
;;; under test is byte for byte the shipped one.
;;;
;;; Three acts. First, a fresh thread whose pthread_setspecific fails must refuse the
;;; install without consuming an owner token. Second, with malloc failing outright,
;;; every fixed-size path (acquire/release, staged finish, finish-apply, effects,
;;; VarList height, step, destroy, full-table install) succeeds and the allocation
;;; count doesn't move. Third, the mock allocator hands the bridge AArch64 MTE/TBI
;;; style pointers with top byte 0xb4 -- a tagged app and tagged heap copy buffers --
;;; which are negative as signed i64. The mocks untag only when they dereference,
;;; exactly what TBI hardware does, and record the raw addresses they were given, so
;;; a bridge that multiplexed a pointer with a signed status would fail here on any
;;; host. On AArch64 the same addresses are ordinary heap pointers.
;;;
;;; Compile with --alien-s --allow-extern-c --allow-static-mut -O2 --verify-ir. The
;;; workspace is one real allocation, so no static address crosses a call boundary.

(extern-c real_malloc "__real_malloc" ((nn u64)) -> c-ptr)
(extern-c real_free "__real_free" ((pp i64)) -> void)
(extern-c real_setspecific "__real_pthread_setspecific" ((kk i64) (vv i64)) -> i32)
(extern-c c_write "write" ((fd i64) (pp (ptr u8)) (nn i64)) -> i64)
(extern-c p_create "pthread_create"
  ((th i64) (aa i64) (ff (c-fn ((xx i64)) -> i64)) (arg i64)) -> i32)
(extern-c p_join "pthread_join" ((th i64) (out i64)) -> i32)
(extern-c slot_transition "slot_transition" ((hh i64) (op i64) (appo i64) (idxo i64)) -> i64)
(extern-c slot_release "slot_release" ((idx i64)) -> void)
(extern-c finish_staged "am_jni_b_finish_staged"
  ((env i64) (app i64) (rc i64) (pp i64) (mm i64) (om i64) (orr i64) (op i64) (into i64)) -> i64)
(extern-c j_finish "Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit"
  ((env i64) (cls i64) (hh i64) (tok i64)) -> i32)
(extern-c j_destroy "Java_com_alien_touch_AlienJniBridge_nativeDestroy"
  ((env i64) (cls i64) (hh i64)) -> i32)
(extern-c j_apply "Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress"
  ((env i64) (cls i64) (hh i64) (ip i32)) -> i32)
(extern-c j_effects "Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto"
  ((env i64) (cls i64) (hh i64) (ob i64) (ol i64)) -> i64)
(extern-c j_step "Java_com_alien_touch_AlienJniBridge_nativeStep"
  ((env i64) (cls i64) (hh i64) (aa i64) (om i64) (orr i64)) -> i64)
(extern-c j_vl_init "Java_com_alien_touch_AlienJniBridge_nativeVarListInit"
  ((env i64) (cls i64) (hh i64) (count i32) (dh i32)) -> i32)
(extern-c j_vl_set "Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored"
  ((env i64) (cls i64) (hh i64) (ii i32) (nh i32) (ai i32) (os i64) (vh i64) (ods i64)) -> i32)
(extern-c j_feed "Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk"
  ((env i64) (cls i64) (hh i64) (ch i64) (oes i64)) -> i32)
(extern-c j_delta "Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp"
  ((env i64) (cls i64) (bb i64) (dd i64)) -> i64)
(extern-c j_view "Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch"
  ((env i64) (cls i64) (hh i64)) -> i64)

;; Counters and records. The tag size names the one allocation size the mock
;; allocator tags next; every other block stays ordinary, because the bridge
;; legitimately memsets gates and tapes, which only TBI hardware could dereference
;; through a tag on this host.
(static-i64 base 0)
(static-i64 fail_malloc 0)
(static-i64 fail_set 0)
(static-i64 mallocs 0)
(static-i64 destroys 0)
(static-i64 commits 0)
(static-i64 aborts 0)
(static-i64 pending 0)
(static-i64 tag_size 0)
(static-i64 tagged_allocs 0)
(static-i64 tagged_frees 0)
(static-i64 tagged_effects 0)
(static-i64 last_destroyed 0)
(static-i64 last_step_app 0)
(static-i64 last_step_buf 0)
(static-i64 last_step_len 0)
(static-i64 step_first 0)
(static-i64 step_last 0)
(static-i64 last_commit_app 0)
(static-i64 last_effects_app 0)
(static-i64 last_feed_buf 0)
(static-i64 last_feed_len 0)
(static-i64 last_delta_bb 0)
(static-i64 last_delta_dd 0)
(static-i64 last_epoch_app 0)

;; The 0xb4 top byte in place, and one address with it added or removed. Removing
;; it is what TBI hardware does on every dereference.
(def- tag () -> i64 (return (shl 180 56)))
(def- tagged ((pp i64)) -> i64 (return (bit-or pp (call-leaf tag))))
(def- raw ((pp i64)) -> i64
  (return (if (= (bit-and (shr pp 56) 255) 180) (bit-and pp 0x00ffffffffffffff) pp)))
(def- is-tagged ((pp i64)) -> i64 (return (if (= (bit-and (shr pp 56) 255) 180) 1 0)))

;; Typed views of one address. Every mock dereference goes through raw first.
(def- words ((aa i64)) -> (values (ptr u64 mut) i64) (return (values aa 0)))
(def- bytes-at ((aa i64)) -> (values (ptr u8 mut) i64) (return (values aa 0)))
(def- rd ((aa i64)) -> i64
  (let-mv ((pp (ptr u64 mut)) (zz i64)) (call-leaf words (call-leaf raw aa)) (return (ptr-load-u64 pp zz))))
(def- wr ((aa i64) (vv i64)) -> i64
  (let-mv ((pp (ptr u64 mut)) (zz i64)) (call-leaf words (call-leaf raw aa)) (ptr-put-u64! pp zz vv) (return 0)))
(def- rd32 ((aa i64)) -> i64
  (let-mv ((pp (ptr u64 mut)) (zz i64)) (call-leaf words (call-leaf raw aa))
    (return (bit-and (ptr-load-u64 pp zz) 4294967295))))
(def- wr32 ((aa i64) (vv i64)) -> i64
  (call-leaf wr aa (bit-or (bit-and (call-leaf rd aa) -4294967296) (bit-and vv 4294967295))) (return 0))
(def- byte ((aa i64)) -> i64
  (let-mv ((pp (ptr u8 mut)) (zz i64)) (call-leaf bytes-at (call-leaf raw aa)) (return (ptr-load-u8 pp zz))))
(def- put-byte ((aa i64) (vv i64)) -> i64
  (let-mv ((pp (ptr u8 mut)) (zz i64)) (call-leaf bytes-at (call-leaf raw aa)) (ptr-put-u8! pp zz vv) (return 0)))
(def- move ((dd i64) (ss i64) (nn i64)) -> i64
  (let ((ii i64 0))
    (while (< ii nn) (call-leaf put-byte (+ dd ii) (call-leaf byte (+ ss ii))) (set! ii (+ ii 1)))
    (return 0)))
(def- zero ((aa i64) (nn i64)) -> i64
  (let ((ii i64 0))
    (while (< ii nn) (call-leaf put-byte (+ aa ii) 0) (set! ii (+ ii 1)))
    (return 0)))
(def- w32 ((xx i64)) -> i64 (return (sar (shl xx 32) 32)))

;; Workspace offsets: JNI table 0, env 2048, payload 2064, apps 2080, metadata
;; 2432, small input 2512, effects out 2528, out length 2592, pair 2600, measure
;; envelope 2616, array descriptors 2656 (16 bytes each), fresh data 2816, handles
;; 3072, out words 3584, big step input 4096, chunk 12288, delta base 12544, delta
;; image 12800.
(def- at-off ((kk i64)) -> i64 (return (+ (static-get base) kk)))
(def- env () -> i64 (return (call-leaf at-off 2048)))
(def- payload () -> i64 (return (call-leaf at-off 2064)))
(def- fresh () -> i64 (return (call-leaf at-off 2736)))

;; Wrapped allocator: count every call, fail on demand, tag the named size.
(def wrap_malloc ((nn i64)) -> i64
  (static-set! mallocs (+ (static-get mallocs) 1))
  (if (!= (static-get fail_malloc) 0) (return 0))
  (let ((pp i64 (real_malloc nn)))
    (if (and (!= pp 0) (!= (static-get tag_size) 0) (= nn (static-get tag_size)))
      (progn (static-set! tagged_allocs (+ (static-get tagged_allocs) 1)) (set! pp (call-leaf tagged pp))))
    (return pp)))
;; Wrapped free: a tagged block must come back with its tag; the real free gets the
;; raw address, as the Android allocator would mask it itself.
(def wrap_free ((pp i64)) -> i64
  (if (= (call-leaf is-tagged pp) 1) (static-set! tagged_frees (+ (static-get tagged_frees) 1)))
  (real_free (call-leaf raw pp))
  (return 0))
;; Wrapped pthread_setspecific: fail with ENOMEM (12) on demand.
(def wrap_pthread_setspecific ((kk i64) (vv i64)) -> i64
  (return (if (!= (static-get fail_set) 0) 12 (call-leaf w32 (real_setspecific (call-leaf w32 kk) vv)))))

;; Mock JNI table. An array descriptor holds its length at 0 and data at 8.
(def- m-arr-len ((ee i64) (aa i64)) -> i64 (return (if (= aa 0) -1 (call-leaf rd32 aa))))
(def- m-new-bytes ((ee i64) (nn i64)) -> i64
  (call-leaf wr32 (call-leaf fresh) (call-leaf w32 nn)) (return (call-leaf fresh)))
(def- m-get ((aa i64) (oo i64) (nn i64) (dd i64) (zz i64)) -> i64
  (return (call-leaf move dd (+ (call-leaf rd (+ aa 8)) (* (call-leaf w32 oo) zz)) (* (call-leaf w32 nn) zz))))
(def- m-set ((aa i64) (oo i64) (nn i64) (ss i64) (zz i64)) -> i64
  (return (call-leaf move (+ (call-leaf rd (+ aa 8)) (* (call-leaf w32 oo) zz)) ss (* (call-leaf w32 nn) zz))))
(def- m-get-bytes ((ee i64) (aa i64) (oo i64) (nn i64) (dd i64)) -> i64 (return (call-leaf m-get aa oo nn dd 1)))
(def- m-get-longs ((ee i64) (aa i64) (oo i64) (nn i64) (dd i64)) -> i64 (return (call-leaf m-get aa oo nn dd 8)))
(def- m-set-bytes ((ee i64) (aa i64) (oo i64) (nn i64) (ss i64)) -> i64 (return (call-leaf m-set aa oo nn ss 1)))
(def- m-set-ints ((ee i64) (aa i64) (oo i64) (nn i64) (ss i64)) -> i64 (return (call-leaf m-set aa oo nn ss 4)))
(def- m-set-longs ((ee i64) (aa i64) (oo i64) (nn i64) (ss i64)) -> i64 (return (call-leaf m-set aa oo nn ss 8)))
(def- m-exc ((ee i64)) -> i64 (return (static-get pending)))
(def- m-find ((ee i64) (ss i64)) -> i64 (return 1))
(def- m-throw ((ee i64) (cc i64) (ss i64)) -> i64 (static-set! pending 1) (return 0))
(def- m-unlocal ((ee i64) (rr i64)) -> i64 (return 0))
(def- m-strlen ((ee i64) (ss i64)) -> i64
  (let ((nn i64 0)) (while (!= (call-leaf byte (+ ss nn)) 0) (set! nn (+ nn 1))) (return nn)))
(def- m-str-region ((ee i64) (ss i64) (oo i64) (nn i64) (dd i64)) -> i64
  (return (call-leaf move dd (+ ss (call-leaf w32 oo)) (call-leaf w32 nn))))
(const-ptr-table members
  ((leaf-addr m-find) (leaf-addr m-throw) (leaf-addr m-unlocal) (leaf-addr m-strlen)
   (leaf-addr m-arr-len) (leaf-addr m-new-bytes) (leaf-addr m-get-bytes) (leaf-addr m-get-longs)
   (leaf-addr m-set-bytes) (leaf-addr m-set-ints) (leaf-addr m-set-longs)
   (leaf-addr m-str-region) (leaf-addr m-exc)))

;; Fill the JNI table at the real slot numbers the bridge calls.
(def- install-table () -> i64
  (call-leaf zero (static-get base) 16384)
  (call-leaf wr (call-leaf env) (static-get base))
  (call-leaf put-byte (call-leaf payload) 7)
  (call-leaf put-byte (+ (call-leaf payload) 1) 9)
  (progn
    (call-leaf wr (+ (static-get base) (* 6 8)) (table-ref members 0))
    (call-leaf wr (+ (static-get base) (* 14 8)) (table-ref members 1))
    (call-leaf wr (+ (static-get base) (* 23 8)) (table-ref members 2))
    (call-leaf wr (+ (static-get base) (* 164 8)) (table-ref members 3))
    (call-leaf wr (+ (static-get base) (* 168 8)) (table-ref members 3))
    (call-leaf wr (+ (static-get base) (* 171 8)) (table-ref members 4))
    (call-leaf wr (+ (static-get base) (* 176 8)) (table-ref members 5))
    (call-leaf wr (+ (static-get base) (* 200 8)) (table-ref members 6))
    (call-leaf wr (+ (static-get base) (* 204 8)) (table-ref members 7))
    (call-leaf wr (+ (static-get base) (* 208 8)) (table-ref members 8))
    (call-leaf wr (+ (static-get base) (* 211 8)) (table-ref members 9))
    (call-leaf wr (+ (static-get base) (* 212 8)) (table-ref members 10))
    (call-leaf wr (+ (static-get base) (* 221 8)) (table-ref members 11))
    (call-leaf wr (+ (static-get base) (* 228 8)) (table-ref members 12))
    (return 0)))

;; Describe one array descriptor at offset oo over data at doff.
(def- arr ((oo i64) (nn i64) (doff i64)) -> i64
  (call-leaf wr32 (call-leaf at-off oo) nn)
  (call-leaf wr (+ (call-leaf at-off oo) 8) (call-leaf at-off doff))
  (return (call-leaf at-off oo)))

;; Runtime mocks. They record the raw app and buffer addresses, so the checks can
;; prove a tag survived the whole bridge.
(def am_app_destroy ((aa i64)) -> i64
  (static-set! last_destroyed aa) (static-set! destroys (+ (static-get destroys) 1)) (return 0))
(def am_app_commit ((aa i64) (tok i64)) -> i64
  (static-set! last_commit_app aa) (static-set! commits (+ (static-get commits) 1)) (return 0))
(def am_app_abort ((aa i64) (tok i64) (rr i64)) -> i64
  (static-set! aborts (+ (static-get aborts) 1)) (return 0))
(def am_app_read_effects ((aa i64) (bb i64) (nn i64)) -> i64
  (static-set! last_effects_app aa)
  (call-leaf wr bb (if (!= (static-get tagged_effects) 0) (call-leaf tagged (call-leaf payload)) (call-leaf payload)))
  (call-leaf wr32 nn 2)
  (return 0))
(def am_app_committed_view_epoch ((aa i64)) -> i64 (static-set! last_epoch_app aa) (return 7))
(def am_app_committed_code_epoch ((aa i64)) -> i64 (static-set! last_epoch_app aa) (return 9))
;; One measure turn: token 42, the two payload bytes. The copied input is recorded
;; raw and read at both ends, which proves the tagged copy really carried the bytes.
(def am_app_step ((aa i64) (bb i64) (nn i64) (pp i64) (mm i64)) -> i64
  (static-set! last_step_app aa) (static-set! last_step_buf bb) (static-set! last_step_len nn)
  (static-set! step_first (if (> nn 0) (call-leaf byte bb) 0))
  (static-set! step_last (if (> nn 0) (call-leaf byte (+ bb (- nn 1))) 0))
  (call-leaf zero mm 32)
  (call-leaf wr mm 42)
  (call-leaf wr (+ mm 16) (call-leaf payload))
  (call-leaf wr32 (+ mm 24) 2)
  (return 1))
(def am_varlist_init ((vv i64) (hh i64) (bb i64) (cc i64) (nn i64) (ih i64) (dh i64)) -> i64
  (call-leaf wr vv hh) (call-leaf wr (+ vv 8) bb)
  (call-leaf wr32 (+ vv 16) cc) (call-leaf wr32 (+ vv 20) nn)
  (return 0))
(def am_varlist_set_height_anchored ((vv i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64) (dd i64) (ns i64)) -> i64
  (call-leaf wr dd 5) (call-leaf wr ns 6) (return 0))
(def am_ambs_gate_storage ((gg i64) (dd i64) (cc i64) (op i64)) -> i64
  (return (cond ((= op 0) 72) ((= op 3) 28) (t 0))))
(def am_ambs_gate_feed_chunk ((gg i64) (cc i64) (nn i64) (bp i64) (bl i64) (ee i64) (ss i64)) -> i64
  (static-set! last_feed_buf cc) (static-set! last_feed_len nn) (return 0))
;; Delta rebuild: record both copied images raw, publish the base's first two bytes.
(def am_bc_rebuild_delta ((bb i64) (bn i64) (dd i64) (dn i64) (out i64) (cap i64) (on i64) (ck i64)) -> i64
  (static-set! last_delta_bb bb) (static-set! last_delta_dd dd)
  (if (or (= bb 0) (= dd 0) (< cap 2)) (return -1))
  (call-leaf move out bb 2)
  (call-leaf wr on 2)
  (return 0))

;; Link-only engine stubs: no act below calls them.
(def am_app_ack_effects ((aa i64)) -> i64 (return 0))
(def am_app_committed_frame_seq ((aa i64)) -> i64 (return 0))
(def am_app_create ((mask i64)) -> i64 (return 0))
(def am_app_create_with_config ((mask i64) (cfg i64)) -> i64 (return 0))
(def am_app_create_with_config_profile ((prof i64) (mask i64) (cfg i64)) -> i64 (return 0))
(def am_app_emit_recovery_reset ((aa i64) (pp i64)) -> i64 (return 0))
(def am_app_profile ((aa i64)) -> i64 (return 0))
(def am_app_provide_measures ((aa i64) (tok i64) (bb i64) (nn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_load_bytecode ((aa i64) (bb i64) (nn i64)) -> i64 (return 0))
(def am_app_hot_reload ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_hot_reload_diff ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_hot_reload_live ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i64 (return 0))
(def am_app_register_aot ((aa i64) (vt i64)) -> i64 (return 0))
(def am_dev_tape_checkpoint ((tt i64) (aa i64)) -> i64 (return 0))
(def am_dev_tape_init ((tt i64)) -> i64 (return 0))
(def am_dev_tape_record ((tt i64) (ev i64) (nn i64)) -> i64 (return 0))
(def am_dev_tape_replay_reload ((aa i64) (tt i64) (bb i64) (nn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i64 (return 0))
(def am_ambs_gate_init ((gg i64) (dd i64) (cc i64)) -> i64 (return 0))
(def am_ambs_gate_admit_direct ((gg i64) (bb i64) (nn i64) (ee i64) (ss i64)) -> i64 (return 0))
(def am_ambs_gate_commit_direct ((gg i64) (ee i64) (ss i64)) -> i64 (return 0))
(def am_ambs_gate_commit_ambs ((gg i64) (ee i64) (ss i64)) -> i64 (return 0))
(def am_ambs_reader_is_complete ((rr i64)) -> i64 (return 0))
(def am_ambs_gate_abort_inflight ((gg i64)) -> i64 (return 0))
(def am_anim_s_init ((ee i64) (nn i64)) -> i64 (return 0))
(def am_anim_s_spring_start ((ee i64) (nn i64) (nid i64) (pk i64) (vf i64) (pp i64) (vv i64) (tt i64) (cc i64) (cl i64)) -> i64 (return 0))
(def am_anim_s_spring_retarget ((ee i64) (nn i64) (hh i64) (tt i64)) -> i64 (return 0))
(def am_anim_s_cancel ((ee i64) (nn i64) (hh i64)) -> i64 (return 0))
(def am_anim_s_active_count ((ee i64) (nn i64)) -> i64 (return 0))
(def am_anim_s_tick ((ee i64) (nn i64) (dt i64) (oo i64) (ol i64)) -> i64 (return 0))
(def am_prim_sheet_anchor ((dd i64) (vp i64) (kb i64) (pk i64) (tp i64)) -> i64 (return 0))
(def am_prim_pull_step ((ss i64) (ev i64) (dd i64)) -> i64 (return 0))
(def am_prim_sheet_step ((ss i64) (ev i64) (yy i64) (vv i64) (vp i64) (kb i64) (pk i64) (tp i64) (dm i64)) -> i64 (return 0))
(def am_prim_swipe_step ((ss i64) (ev i64) (tr i64) (rw i64) (aw i64)) -> i64 (return 0))
(def am_varlist_window_checked ((vv i64) (sy i64) (vh i64) (ov i64) (ww i64)) -> i64 (return 0))

;; Act one, on a fresh thread: a failed pthread_setspecific refuses the install,
;; destroys the app, and consumes no owner token, so the retry installs, acquires,
;; releases, and destroys cleanly. The retirement hands in a stale out word,
;; which must come back cleared. Returns 0 or the failed check.
(def- set-thread ((unused i64)) -> i64
  (static-set! fail_set 1)
  (if (!= (slot_transition (call-leaf at-off 2080) 7 0 0) 0) (return 1))
  (if (!= (static-get destroys) 1) (return 2))
  (static-set! fail_set 0)
  (let ((hh i64 (slot_transition (call-leaf at-off 2080) 7 0 0)))
    (if (= hh 0) (return 3))
    (if (!= (slot_transition hh 0 0 0) 0) (return 4))
    (slot_release (bit-and hh 4294967295))
    (call-leaf wr (call-leaf at-off 3584) 123456789)
    (if (!= (slot_transition hh 1 (call-leaf at-off 3584) 0) 0) (return 5))
    (if (!= (call-leaf rd (call-leaf at-off 3584)) 0) (return 7))
    (return (if (= (static-get destroys) 2) 0 6))))

;; Every array the fault act shares, plus the measure envelope it publishes.
(def- fault-fixtures () -> i64
  (call-leaf arr 2736 2 2816)
  (call-leaf arr 2656 10 2432)
  (call-leaf arr 2672 2 2512)
  (call-leaf arr 2688 8 2528)
  (call-leaf arr 2704 1 2592)
  (call-leaf arr 2720 2 2600)
  (call-leaf put-byte (call-leaf at-off 2512) 3)
  (call-leaf put-byte (call-leaf at-off 2513) 5)
  (call-leaf wr32 (call-leaf at-off 2592) 77)
  (call-leaf zero (call-leaf at-off 2616) 32)
  (call-leaf wr (call-leaf at-off 2616) 42)
  (call-leaf wr (call-leaf at-off 2632) (call-leaf payload))
  (call-leaf wr32 (call-leaf at-off 2640) 2)
  (return 0))

;; Act two: malloc fails outright and no fixed-size path may even call it. The
;; VarList buffers are allocated first, while the heap still works.
(def- fault-act () -> i64
  (let ((hh i64 (slot_transition (call-leaf at-off 2080) 7 0 0)))
    (if (= hh 0) (return 11))
    (if (!= (call-leaf w32 (j_vl_init (call-leaf env) 0 hh 4 10)) 0) (return 12))
    (call-leaf fault-fixtures)
    (static-set! fail_malloc 1)
    (let ((before i64 (static-get mallocs)))
      (if (!= (slot_transition hh 0 0 0) 0) (return 13))
      (slot_release (bit-and hh 4294967295))
      (if (!= (finish_staged (call-leaf env) (call-leaf at-off 2080) 1 0 (call-leaf at-off 2616)
                             (call-leaf at-off 2656) 0 0 0) (call-leaf fresh)) (return 14))
      (if (or (!= (call-leaf rd (call-leaf at-off 2448)) 9) (!= (call-leaf rd (call-leaf at-off 2472)) 7)
              (!= (call-leaf byte (call-leaf at-off 2816)) 7)) (return 15))
      (if (!= (call-leaf w32 (j_apply (call-leaf env) 0 hh 1)) 0) (return 16))
      (if (!= (call-leaf w32 (j_finish (call-leaf env) 0 hh 42)) 1) (return 17))
      (if (!= (j_effects (call-leaf env) 0 hh (call-leaf at-off 2688) (call-leaf at-off 2704)) 0) (return 18))
      (if (or (!= (call-leaf rd32 (call-leaf at-off 2592)) 2) (!= (call-leaf byte (call-leaf at-off 2528)) 7)
              (!= (call-leaf byte (call-leaf at-off 2529)) 9)) (return 19))
      (if (!= (call-leaf w32 (j_vl_set (call-leaf env) 0 hh 1 20 0 0 100 (call-leaf at-off 2720))) 0) (return 20))
      (if (or (!= (call-leaf rd (call-leaf at-off 2600)) 5) (!= (call-leaf rd (call-leaf at-off 2608)) 6)) (return 21))
      (call-leaf zero (call-leaf at-off 2432) 80)
      (if (!= (j_step (call-leaf env) 0 hh (call-leaf at-off 2672) (call-leaf at-off 2656) 0) (call-leaf fresh)) (return 22))
      (if (or (!= (call-leaf rd (call-leaf at-off 2432)) 1) (!= (call-leaf rd (call-leaf at-off 2448)) 9)) (return 23))
      (if (!= (call-leaf w32 (j_destroy (call-leaf env) 0 hh)) 0) (return 24))
      (if (!= (static-get mallocs) before) (return 25))
      (static-set! fail_malloc 0)
      (return (call-leaf full-table)))))

;; A full table destroys the app it cannot install, still without allocating.
(def- full-table () -> i64
  (let ((ii i64 0))
    (while (< ii 64)
      (call-leaf wr (call-leaf at-off (+ 3072 (* ii 8)))
                 (slot_transition (call-leaf at-off (+ 2080 ii)) 7 0 0))
      (if (= (call-leaf rd (call-leaf at-off (+ 3072 (* ii 8)))) 0) (return 26))
      (set! ii (+ ii 1)))
    (let ((d0 i64 (static-get destroys)) (before i64 (static-get mallocs)))
      (static-set! fail_malloc 1)
      (if (!= (slot_transition (call-leaf at-off 2080) 7 0 0) 0) (return 27))
      (if (!= (static-get destroys) (+ d0 1)) (return 28))
      (if (!= (static-get mallocs) before) (return 29))
      (static-set! fail_malloc 0)
      (set! ii 0)
      (while (< ii 64)
        (slot_transition (call-leaf rd (call-leaf at-off (+ 3072 (* ii 8)))) 1 0 0)
        (set! ii (+ ii 1)))
      (return 0))))

;; Act three, first half: install and acquire a tagged app through the test hook
;; (the out words must carry the tag untouched), stage-finish it, then step an
;; input past the stack cap so the copy buffer is a tagged heap block.
(def- tagged-step ((app i64) (hh i64)) -> i64
  (call-leaf wr (call-leaf at-off 3584) 99)
  (call-leaf wr32 (call-leaf at-off 3592) 99)
  (if (!= (slot_transition hh 0 (call-leaf at-off 3584) (call-leaf at-off 3592)) 0) (return 33))
  (if (!= (call-leaf rd (call-leaf at-off 3584)) app) (return 34))
  (if (!= (call-leaf rd32 (call-leaf at-off 3592)) (bit-and hh 4294967295)) (return 35))
  (slot_release (bit-and hh 4294967295))
  (if (!= (call-leaf w32 (j_vl_init (call-leaf env) 0 hh 4 10)) 0) (return 36))
  (call-leaf zero (call-leaf at-off 2432) 80)
  (if (!= (finish_staged (call-leaf env) app 1 0 (call-leaf at-off 2616)
                         (call-leaf at-off 2656) 0 0 0) (call-leaf fresh)) (return 37))
  (if (!= (static-get last_epoch_app) app) (return 38))
  (call-leaf arr 2752 5000 4096)
  (call-leaf put-byte (call-leaf at-off 4096) 21)
  (call-leaf put-byte (call-leaf at-off 9095) 33)
  (call-leaf zero (call-leaf at-off 2432) 80)
  (static-set! tag_size 5000)
  (let ((out i64 (j_step (call-leaf env) 0 hh (call-leaf at-off 2752) (call-leaf at-off 2656) 0)))
    (static-set! tag_size 0)
    (if (!= out (call-leaf fresh)) (return 39))
    (if (!= (static-get last_step_app) app) (return 40))
    (if (!= (call-leaf is-tagged (static-get last_step_buf)) 1) (return 41))
    (if (or (!= (static-get last_step_len) 5000) (!= (static-get step_first) 21)
            (!= (static-get step_last) 33)) (return 42))
    (if (or (!= (call-leaf rd (call-leaf at-off 2432)) 1)
            (!= (call-leaf rd (call-leaf at-off 2448)) 9)) (return 43))
    ;; One tagged allocation, freed once with its tag: a signed free guard would leak it.
    (if (or (!= (static-get tagged_allocs) 1) (!= (static-get tagged_frees) 1)) (return 44))
    (return 0)))

;; Act three, second half: finish-apply, tagged effects, a counter query, an AMBS
;; chunk and both delta images through tagged copies, then a deferred destroy that
;; the next finish-apply retires without committing.
(def- tagged-tail ((app i64) (hh i64)) -> i64
  (if (!= (call-leaf w32 (j_apply (call-leaf env) 0 hh 1)) 0) (return 45))
  (if (!= (call-leaf w32 (j_finish (call-leaf env) 0 hh 42)) 1) (return 46))
  (if (!= (static-get last_commit_app) app) (return 47))
  (static-set! tagged_effects 1)
  (call-leaf wr32 (call-leaf at-off 2592) 77)
  (call-leaf zero (call-leaf at-off 2528) 8)
  (if (!= (j_effects (call-leaf env) 0 hh (call-leaf at-off 2688) (call-leaf at-off 2704)) 0) (return 48))
  (static-set! tagged_effects 0)
  (if (!= (static-get last_effects_app) app) (return 49))
  (if (or (!= (call-leaf rd32 (call-leaf at-off 2592)) 2) (!= (call-leaf byte (call-leaf at-off 2528)) 7)
          (!= (call-leaf byte (call-leaf at-off 2529)) 9)) (return 50))
  (if (!= (j_view (call-leaf env) 0 hh) 7) (return 51))
  (call-leaf arr 2768 100 12288)
  (call-leaf put-byte (call-leaf at-off 12288) 17)
  (static-set! tag_size 100)
  (let ((rc i64 (call-leaf w32 (j_feed (call-leaf env) 0 hh (call-leaf at-off 2768) 0))))
    (static-set! tag_size 0)
    (if (!= rc 0) (return 52)))
  (if (or (!= (call-leaf is-tagged (static-get last_feed_buf)) 1)
          (!= (static-get last_feed_len) 100)) (return 53))
  (if (or (!= (static-get tagged_allocs) 2) (!= (static-get tagged_frees) 2)) (return 54))
  (return (call-leaf tagged-close app hh)))

;; The delta copies and the deferred-destroy retirement.
(def- tagged-close ((app i64) (hh i64)) -> i64
  (call-leaf arr 2784 40 12544)
  (call-leaf arr 2800 40 12800)
  (call-leaf put-byte (call-leaf at-off 12544) 7)
  (call-leaf put-byte (call-leaf at-off 12545) 9)
  (static-set! tag_size 40)
  (let ((out i64 (j_delta (call-leaf env) 0 (call-leaf at-off 2784) (call-leaf at-off 2800))))
    (static-set! tag_size 0)
    (if (!= out (call-leaf fresh)) (return 55)))
  (if (or (!= (call-leaf is-tagged (static-get last_delta_bb)) 1)
          (!= (call-leaf is-tagged (static-get last_delta_dd)) 1)) (return 56))
  (if (or (!= (static-get tagged_allocs) 4) (!= (static-get tagged_frees) 4)) (return 57))
  (let ((d0 i64 (static-get destroys)) (c0 i64 (static-get commits)))
    (if (!= (call-leaf w32 (j_apply (call-leaf env) 0 hh 1)) 0) (return 58))
    (if (!= (call-leaf w32 (j_destroy (call-leaf env) 0 hh)) 0) (return 59))
    (if (!= (static-get destroys) d0) (return 60))
    (if (!= (call-leaf w32 (j_finish (call-leaf env) 0 hh 42)) 0) (return 61))
    (if (or (!= (static-get destroys) (+ d0 1)) (!= (static-get commits) c0)) (return 62))
    (if (!= (static-get last_destroyed) app) (return 63))
    (return 0)))

;; Act three: the whole bridge over 0xb4 pointers. The app address itself is
;; negative as i64, which the first checks pin so the act can't go soft.
(def- tagged-act () -> i64
  (let ((app i64 (call-leaf tagged (call-leaf at-off 2208))))
    (if (!= (call-leaf is-tagged app) 1) (return 30))
    (if (>= app 0) (return 31))
    (let ((hh i64 (slot_transition app 7 0 0)))
      (if (= hh 0) (return 32))
      (let ((rc i64 (call-leaf tagged-step app hh)))
        (if (!= rc 0) (return rc))
        (return (call-leaf tagged-tail app hh))))))

;; Spawn act one on its fresh thread and collect its verdict.
(def- token-act () -> i64
  (if (!= (call-leaf w32 (p_create (call-leaf at-off 3680) 0 (leaf-addr set-thread) 0)) 0) (return 91))
  (if (!= (call-leaf w32 (p_join (call-leaf rd (call-leaf at-off 3680)) (call-leaf at-off 3688))) 0) (return 92))
  (return (call-leaf rd (call-leaf at-off 3688))))

;; Run the three acts and print the success line. The exit code is the check that failed.
(def jni_fault_main ((argc i64) (argv i64)) -> i32
  (static-set! base (real_malloc 16384))
  (if (= (static-get base) 0) (return 90))
  (call-leaf install-table)
  (let ((rc i64 (call-leaf token-act)))
    (if (!= rc 0) (return rc)))
  (let ((rc i64 (call-leaf fault-act)))
    (if (!= rc 0) (return rc)))
  (let ((rc i64 (call-leaf tagged-act)))
    (if (!= rc 0) (return rc)))
  (return (call-leaf say-ok)))

;; The success line, after the workspace goes back to the real heap.
(def- say-ok () -> i64
  (real_free (static-get base))
  (c_write 1 (bytes "JNI_FAULT_OK\n") 13)
  (return 0))
