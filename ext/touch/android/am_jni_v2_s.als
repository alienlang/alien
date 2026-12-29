;;; ext/touch/android/am_jni_v2_s.als -- V2 primitive exports of the Touch Android bridge.
;;;
;;; Function-by-function port of am_jni_v2_prim.h (at 46c344637e): 120 Hz spring physics
;;; (start, retarget, cancel, active count, tick), AMBS streaming (admit, commit, feed,
;;; take, abort), AmVarList (init, anchored height, window), chunked sticky headers, and the
;;; sheet/pull/swipe gesture primitives. V2 needs only the validated slot index, never the
;;; app pointer, so every export shares one claiming acquisition.
;;;
;;; Engine struct sizes and field offsets come from ext/touch/core/am_layouts.als (joined
;;; via compile_layout.aln). This module owns no static storage, and its fixed-size
;;; buffers keep the C model's stack storage.
;;; Compile joined, --allow-extern-c --allow-fp-simd -O2 --verify-ir.

(extern-c c_malloc "malloc" ((nn u64)) -> c-ptr)
(extern-c c_free "free" ((pp i64)) -> void)
(extern-c c_memset "memset" ((pp i64) (vv i32) (nn u64)) -> c-ptr)
(extern-c b_trans "slot_transition" ((hh i64) (op i64) (appo i64) (idxo i64)) -> i64)
(extern-c b_release "slot_release" ((idx i64)) -> void)
(extern-c b_anim "am_jni_b_slot_anim" ((idx i64)) -> i64)
(extern-c b_put_anim "am_jni_b_slot_put_anim" ((idx i64) (vv i64)) -> i64)
(extern-c b_gate "am_jni_b_slot_gate" ((idx i64)) -> i64)
(extern-c b_put_gate "am_jni_b_slot_put_gate" ((idx i64) (vv i64)) -> i64)
(extern-c b_buf "am_jni_b_slot_buf" ((idx i64)) -> i64)
(extern-c b_put_buf "am_jni_b_slot_put_buf" ((idx i64) (vv i64)) -> i64)
(extern-c b_vl "am_jni_b_slot_vl" ((idx i64)) -> i64)
(extern-c b_heights "am_jni_b_slot_heights" ((idx i64)) -> i64)
(extern-c b_put_heights "am_jni_b_slot_put_heights" ((idx i64) (vv i64)) -> i64)
(extern-c b_bit "am_jni_b_slot_bit" ((idx i64)) -> i64)
(extern-c b_put_bit "am_jni_b_slot_put_bit" ((idx i64) (vv i64)) -> i64)
(extern-c b_vl_inited "am_jni_b_slot_vl_inited" ((idx i64)) -> i64)
(extern-c b_put_vl_inited "am_jni_b_slot_put_vl_inited" ((idx i64) (vv i64)) -> i64)
(extern-c j_copy_len "am_jni_b_copy_len" ((env i64) (arr i64) (req i64) (mode i64) (maxb i64)) -> i64)
(extern-c j_copy_fill "am_jni_b_copy_fill" ((env i64) (arr i64) (ln i64) (sb c-ptr) (sc i64) (out c-ptr)) -> i64)
(extern-c j_copy_out "am_jni_b_copy_out"
  ((env i64) (src i64) (ln i64) (maxb i64) (buf i64) (ol i64)) -> i64)
(extern-c j_arr_len "am_jni_b_arr_len" ((env i64) (arr i64)) -> i64)
(extern-c j_set_longs "am_jni_b_set_longs" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c j_set_ints "am_jni_b_set_ints" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c b_sticky "am_jni_b_sticky"
  ((secs c-ptr) (env i64) (ids i64) (tops i64) (heights i64) (sy i64) (op i64) (nn i64)) -> i64)
(extern-c j_get_bytes "am_jni_b_get_bytes" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c s_anim_op "am_jni_s_anim_op" ((mm i64) (aa i64) (bb i64) (cc i64)) -> i64)
(extern-c s_pack_v2 "am_jni_s_pack_v2" ((dst c-ptr) (dlen i64) (src c-ptr) (slen i64) (nn i64)) -> i64)
(extern-c s_sticky_op "am_jni_s_sticky_op" ((se c-ptr) (slen i64) (ic c-ptr) (tc c-ptr) (hc c-ptr) (cm c-ptr)) -> i64)
(extern-c anim_init "am_anim_s_init" ((ee i64) (nn i64)) -> i64)
(extern-c anim_start "am_anim_s_spring_start"
  ((ee i64) (nn i64) (nid i64) (pk i64) (vf i64) (pp f64) (vv f64) (tt f64) (cc c-ptr) (cl i64)) -> i32)
(extern-c anim_retarget "am_anim_s_spring_retarget" ((ee i64) (nn i64) (hh i64) (tt f64)) -> i64)
(extern-c anim_cancel "am_anim_s_cancel" ((ee i64) (nn i64) (hh i64)) -> i64)
(extern-c anim_count "am_anim_s_active_count" ((ee i64) (nn i64)) -> i64)
(extern-c anim_tick "am_anim_s_tick" ((ee i64) (nn i64) (dt i64) (oo c-ptr) (ol i64)) -> i64)
(extern-c ambs_init "am_ambs_gate_init" ((gg i64) (dd i64) (cc i64)) -> i32)
(extern-c ambs_admit "am_ambs_gate_admit_direct" ((gg i64) (bb c-ptr) (nn i64) (ee c-ptr) (ss c-ptr)) -> i32)
(extern-c ambs_commit_d "am_ambs_gate_commit_direct" ((gg i64) (ee i64) (ss i64)) -> i32)
(extern-c ambs_commit_a "am_ambs_gate_commit_ambs" ((gg i64) (ee i64) (ss i64)) -> i32)
(extern-c b_feed "am_jni_b_feed"
  ((bp c-ptr) (bl c-ptr) (ep c-ptr) (sq c-ptr) (gg i64) (bb i64) (ln i64)) -> i64)
(extern-c ambs_complete "am_ambs_reader_is_complete" ((rr i64)) -> i64)
(extern-c ambs_abort "am_ambs_gate_abort_inflight" ((gg i64)) -> void)
(extern-c ambs_storage "am_ambs_gate_storage" ((gg i64) (dd i64) (cc i64) (op i64)) -> i64)
(extern-c vl_init "am_varlist_init" ((vv c-ptr) (hh i64) (bb i64) (cc i64) (nn i64) (ih i64) (dh i64)) -> i32)
(extern-c b_vl_set "am_jni_b_vl_set"
  ((dd c-ptr) (ns c-ptr) (vv i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64)) -> i64)
(extern-c vl_window "am_varlist_window_checked" ((vv i64) (sy i64) (vh i64) (ov i64) (ww c-ptr)) -> i32)
(extern-c prim_anchor "am_prim_sheet_anchor" ((dd i64) (vp i64) (kb i64) (pk i64) (tp i64)) -> i64)
(extern-c prim_pull "am_prim_pull_step" ((ss i64) (ev i64) (dd i64)) -> i64)
(extern-c prim_sheet "am_prim_sheet_step"
  ((ss i64) (ev i64) (yy i64) (vv i64) (vp i64) (kb i64) (pk i64) (tp i64) (dm i64)) -> i64)
(extern-c prim_swipe "am_prim_swipe_step" ((ss i64) (ev i64) (tr i64) (rw i64) (aw i64)) -> i64)

;; i64 address as an opaque pointer; 32-bit result normalization.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))
(def- as-u32 ((vv i64)) -> i64 (return (bit-and vv 4294967295)))

;; Acquire a slot for a V2 primitive, returning its index or the negative status.
(def- claim ((hh i64)) -> i64
  (let ((rc i64 (b_trans hh 0 0 0)))
    (return (if (= rc 0) (call-leaf as-u32 hh) rc))))

;; Write one (a, b) pair into a Java long[]. Returns 1 when published cleanly. The
;; pair lives on the stack, so a mutation that already happened can't turn into -1
;; just because sixteen bytes didn't allocate.
(def am_jni_b_write_pair ((env i64) (out i64) (aa i64) (bb i64)) -> i64
  (if (< (j_arr_len env out) 2) (return 0))
  (local-buf tmp 16)
  (put-u64! tmp 0 aa)
  (put-u64! tmp 8 bb)
  (return (if (= (j_set_longs env out 0 2 tmp) 0) 1 0)))

;; Fetch the slot's animation engine, creating and initializing it on first use.
(def- ensure-anim ((idx i64)) -> i64
  (let ((ee i64 (b_anim idx)))
    (if (!= ee 0) (return ee))
    (let ((nw c-ptr (c_malloc (sizeof AmAnimEngine))))
      (if (= nw 0) (return 0))
      (c_memset nw 0 (sizeof AmAnimEngine))
      (anim_init nw (sizeof AmAnimEngine))
      (b_put_anim idx nw)
      (return nw))))

;; Unpack a packed animation handle into its (generation << 16 | slot) word.
(def- unpack-anim ((packed i64)) -> i64
  (return (call-leaf as-u32 (s_anim_op 1 packed 0 0))))

(def Java_com_alien_touch_AlienJniBridge_nativeAnimStartSpring
  ((env c-ptr) (cls c-ptr) (hh i64) (nid i32) (pk i32) (vf i32) (pos f64) (vel f64) (tgt f64)
   (kk f64) (dd f64)) -> i64 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return -1))
    (let ((out i64 (call-leaf start-spring idx (call-leaf as-i32 nid) (call-leaf as-i32 pk)
                                             (call-leaf as-i32 vf) pos vel tgt kk dd)))
      (b_release idx)
      (return out))))

;; Validate, configure, and start one spring on a claimed slot. Returns the packed handle
;; or -1.
(def- start-spring ((idx i64) (nid i64) (pk i64) (vf i64) (pos f64) (vel f64) (tgt f64)
                     (kk f64) (dd f64)) -> i64
  (let ((ee i64 (call-leaf ensure-anim idx)))
    (if (= ee 0) (return -1))
    (if (= (s_anim_op 2 nid pk vf) 0) (return -1))
    (local-buf cfg (sizeof AmSpringConfig))
    (put-f64! cfg 0 kk)
    (put-f64! cfg 8 dd)
    (put-f64! cfg 16 1.0)
    (put-f64! cfg 24 0.01)
    (put-f64! cfg 32 0.01)
    (let ((ah i64 (call-leaf as-u32 (anim_start ee (sizeof AmAnimEngine) nid pk vf pos vel tgt cfg
                                                 (sizeof AmSpringConfig)))))
      (return (s_anim_op 0 (bit-and ah 65535) (bit-and (shr ah 16) 65535) 0)))))

;; One simple animation query on a claimed slot: 0 retarget, 1 cancel, 2 active count.
(def- anim-simple ((hh i64) (op i64) (ah i64) (nt f64)) -> i64
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return 0))
    (let ((ee i64 (b_anim idx)))
      (if (= ee 0) (progn (b_release idx) (return 0)))
      (let ((rr i64 (cond ((= op 0) (anim_retarget ee (sizeof AmAnimEngine) (call-leaf unpack-anim ah) nt))
                          ((= op 1) (anim_cancel ee (sizeof AmAnimEngine) (call-leaf unpack-anim ah)))
                          (t (anim_count ee (sizeof AmAnimEngine))))))
        (b_release idx)
        (return (call-leaf as-i32 rr))))))

(def Java_com_alien_touch_AlienJniBridge_nativeAnimRetargetSpring
  ((env c-ptr) (cls c-ptr) (hh i64) (ah i64) (nt f64)) -> i32 (attrs (visibility default))
  (return (if (= (call-leaf anim-simple hh 0 ah nt) 0) 0 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeAnimCancel
  ((env c-ptr) (cls c-ptr) (hh i64) (ah i64)) -> i32 (attrs (visibility default))
  (return (if (= (call-leaf anim-simple hh 1 ah 0.0) 0) 0 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeAnimActiveCount
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (return (call-leaf anim-simple hh 2 0 0.0)))

(def Java_com_alien_touch_AlienJniBridge_nativeAnimTick
  ((env c-ptr) (cls c-ptr) (hh i64) (dt i32) (out_r c-ptr)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return 0))
    (let ((ww i64 (call-leaf tick-run env idx (call-leaf as-i32 dt) out_r)))
      (b_release idx)
      (return ww))))

;; Tick the engine and publish packed records. Returns the record count or 0.
(def- tick-run ((env i64) (idx i64) (dt i64) (out_r i64)) -> i64
  (let ((al i64 (if (and (!= (b_anim idx) 0) (> dt 0)) (j_arr_len env out_r) -1)))
    (let ((cap i64 (s_anim_op 3 dt al 0)))
      (if (<= cap 0) (return 0))
      (local-buf outs 768) ;; 64 AmAnimOut records
      (local-buf pk 1024)
      (let ((nn i64 (anim_tick (b_anim idx) (sizeof AmAnimEngine) dt outs (* cap (sizeof AmAnimOut)))))
        (let ((ni i64 (if (= nn 0) 0 (s_pack_v2 pk 1024 outs (* 64 (sizeof AmAnimOut)) nn))))
          (let ((ww i64 0))
            (if (> ni 0)
              (if (= (j_set_ints env out_r 0 ni pk) 0) (set! ww (call-leaf as-i32 nn))))
            (return ww)))))))

(def Java_com_alien_touch_AlienJniBridge_nativeSheetAnchor
  ((env c-ptr) (cls c-ptr) (dd i32) (vp i32) (kb i32) (pk i32) (tp i32)) -> i32 (attrs (visibility default))
  (return (call-leaf as-i32
            (prim_anchor (call-leaf as-i32 dd) (call-leaf as-i32 vp) (call-leaf as-i32 kb)
                         (call-leaf as-i32 pk) (call-leaf as-i32 tp)))))

;; Fetch the slot's AMBS gate, creating it (and the 64 KiB reassembly buffer on demand).
(def- ensure-gate ((idx i64) (need_buf i64)) -> i64
  (let ((gg i64 (b_gate idx)))
    (if (= gg 0)
      (progn
        (set! gg (call-leaf make-gate idx))
        (if (= gg 0) (return 0))))
    (if (and (= need_buf 1) (= (b_buf idx) 0))
      (if (= (call-leaf make-buf idx gg) 0) (return 0)))
    (return gg)))

;; Create, init, and store one AMBS gate. The gate is opaque storage: the stream leaf
;; names its size, attaches the buffer, and reports used bytes and the chunk header size
;; (ops 0 to 3), so no gate offset ever appears here.
(def- make-gate ((idx i64)) -> i64
  (let ((nn i64 (ambs_storage 0 0 0 0)))
    (if (<= nn 0) (return 0))
    (let ((nw c-ptr (c_malloc nn)))
      (if (= nw 0) (return 0))
      (c_memset nw 0 nn)
      (ambs_init nw 0 0)
      (b_put_gate idx nw)
      (return nw))))

;; Create the 64 KiB buffer and wire it as the gate and reader destination.
(def- make-buf ((idx i64) (gg i64)) -> i64
  (let ((bb c-ptr (c_malloc 65536)))
    (if (= bb 0) (return 0))
    (c_memset bb 0 65536)
    (b_put_buf idx bb)
    (ambs_storage gg bb 65536 1)
    (return bb)))

(def Java_com_alien_touch_AlienJniBridge_nativeAmbsAdmitDirect
  ((env c-ptr) (cls c-ptr) (hh i64) (ambp c-ptr) (oes c-ptr)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (let ((ln i64 (j_arr_len env ambp)))
      (if (< ln 20) (progn (b_release idx) (return -1)))
      (let ((rc i64 (call-leaf admit-run env idx ambp ln oes)))
        (b_release idx)
        (return rc)))))

;; Read the AMBP header and admit it, publishing the epoch/seq pair when asked.
(def- admit-run ((env i64) (idx i64) (ambp i64) (ln i64) (oes i64)) -> i64
  (local-buf hb 20)
  (if (!= (j_get_bytes env ambp 0 20 hb) 0) (return -1))
  (let ((gg i64 (call-leaf ensure-gate idx 0)) (ep u32 0) (sq u32 0))
    (if (= gg 0) (return -7))
    (let ((rc i64 (call-leaf as-i32 (ambs_admit gg hb ln (slot-addr ep) (slot-addr sq)))))
      (if (and (= rc 0) (!= oes 0))
        (if (= (call-leaf am_jni_b_write_pair env oes ep sq) 0) (set! rc -1)))
      (return rc))))

;; Commit one direct or completed AMBS turn after u32 validation of both counters.
(def- commit-common ((hh i64) (ep i64) (sq i64) (is_ambs i64)) -> i64
  (if (= (s_check_args 2 ep sq 0 0) 0) (return -1))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (let ((gg i64 (if (= is_ambs 1) (b_gate idx) (call-leaf ensure-gate idx 0))))
      (if (= gg 0) (progn (b_release idx) (return (if (= is_ambs 1) -1 -7))))
      (let ((rc i64 0))
        (if (= is_ambs 1)
          (set! rc (call-leaf as-i32 (ambs_commit_a gg (call-leaf as-u32 ep) (call-leaf as-u32 sq))))
          (set! rc (call-leaf as-i32 (ambs_commit_d gg (call-leaf as-u32 ep) (call-leaf as-u32 sq)))))
        (b_release idx)
        (return rc)))))

(def Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitDirect
  ((env c-ptr) (cls c-ptr) (hh i64) (ep i64) (sq i64)) -> i32 (attrs (visibility default))
  (return (call-leaf commit-common hh ep sq 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeAmbsCommitCompleted
  ((env c-ptr) (cls c-ptr) (hh i64) (ep i64) (sq i64)) -> i32 (attrs (visibility default))
  (return (call-leaf commit-common hh ep sq 1)))

(def Java_com_alien_touch_AlienJniBridge_nativeAmbsFeedChunk
  ((env c-ptr) (cls c-ptr) (hh i64) (ch c-ptr) (oes c-ptr)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (let ((rc i64 (call-leaf feed-run env idx ch oes)))
      (b_release idx)
      (return rc))))

;; Copy one chunk and feed it through the gate, publishing the epoch/seq pair when
;; asked. The variable chunk keeps the C heap copy; its out words are stack storage.
(def- feed-run ((env i64) (idx i64) (ch i64) (oes i64)) -> i64
  (let ((ln i64 (j_copy_len env ch 0 6 (+ 65536 (ambs_storage 0 0 0 3)))) (rc i64 0) (bb i64 0))
    (if (< ln 0) (set! rc ln)
      (let ((cst i64 (if (= ln 0) 0 (j_copy_fill env ch ln 0 0 (slot-addr bb)))))
        (if (!= cst 0) (set! rc cst) (set! rc (call-leaf feed-core env idx bb ln oes)))))
    (if (!= bb 0) (c_free bb))
    (return rc)))

;; Feed a copied chunk through the ensured gate.
(def- feed-core ((env i64) (idx i64) (bb i64) (ln i64) (oes i64)) -> i64
  (let ((gg i64 (call-leaf ensure-gate idx 1)))
    (if (= gg 0) (return -7))
    (local-buf bpw 8)
    (local-buf blw 8)
    (local-buf epw 8)
    (local-buf sqw 8)
    (let ((rc i64 (b_feed bpw blw epw sqw gg bb ln)))
      (if (and (= rc 0) (!= oes 0))
        (if (= (call-leaf am_jni_b_write_pair env oes (load-u32 epw 0) (load-u32 sqw 0)) 0)
          (set! rc -1)))
      (return rc))))

(def Java_com_alien_touch_AlienJniBridge_nativeAmbsTakeCompleted
  ((env c-ptr) (cls c-ptr) (hh i64)) -> c-ptr (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return 0))
    (let ((out i64 (call-leaf take-run env idx)))
      (b_release idx)
      (return out))))

;; Publish the completed reassembly when the reader is complete.
(def- take-run ((env i64) (idx i64)) -> i64
  (let ((gg i64 (b_gate idx)))
    (if (= gg 0) (return 0))
    (if (= (bit-and (ambs_complete gg) 255) 0) (return 0))
    (return (j_copy_out env (b_buf idx) (ambs_storage gg 0 0 2) 65536 0 0))))

(def Java_com_alien_touch_AlienJniBridge_nativeAmbsAbortInflight
  ((env c-ptr) (cls c-ptr) (hh i64)) -> void (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return))
    (let ((gg i64 (b_gate idx)))
      (if (!= gg 0) (ambs_abort gg)))
    (b_release idx)
    (return)))

(def Java_com_alien_touch_AlienJniBridge_nativeVarListInit
  ((env c-ptr) (cls c-ptr) (hh i64) (count i32) (dh i32)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (let ((rc i64 (call-leaf varlist-init-run idx (call-leaf as-i32 count) (call-leaf as-i32 dh))))
      (b_release idx)
      (return rc))))

;; Validate and install fresh VarList buffers, replacing the old ones only on success.
(def- varlist-init-run ((idx i64) (count i64) (dh i64)) -> i64
  (if (= (s_check_args 3 1 (- count 1) (- 65536 count) 0) 0) (return -1))
  (let ((nn i64 (call-leaf as-u32 count)))
    (let ((nh c-ptr (c_malloc (* nn 4))))
      (let ((nb c-ptr (if (= nh 0) 0 (c_malloc (* (+ nn 1) 8)))))
        (if (or (= nh 0) (= nb 0)) (progn (c_free nh) (c_free nb) (return -7)))
        (c_memset nh 0 (* nn 4))
        (c_memset nb 0 (* (+ nn 1) 8))
        (local-buf nx (sizeof AmVarList))
        (let ((rc i64 (call-leaf as-i32 (vl_init nx nh nb nn nn 0 dh))))
          (if (!= rc 0)
            (progn (c_free nh) (c_free nb) (return rc)))
          (c_free (b_heights idx))
          (c_free (b_bit idx))
          (b_put_heights idx nh)
          (b_put_bit idx nb)
          (call-leaf copy-varlist nx idx)
          (b_put_vl_inited idx 1)
          (return rc))))))

;; Copy one initialized VarList header into its slot home.
(def- copy-varlist ((nx (slice u8 mut) :borrowed) (idx i64)) -> i64
  (let ((base i64 (b_vl idx)))
    (let ((dp (ptr u64 mut) (ptr-cast (call-leaf as-ptr base) (ptr u64 mut))))
      (ptr-put-u64! dp (shr (offsetof AmVarList heights) 3) (load-u64 nx (offsetof AmVarList heights)))
      (ptr-put-u64! dp (shr (offsetof AmVarList bit) 3) (load-u64 nx (offsetof AmVarList bit))))
    (let ((dp4 (ptr u32 mut) (ptr-cast (call-leaf as-ptr base) (ptr u32 mut))))
      (ptr-put-u32! dp4 (shr (offsetof AmVarList cap) 2) (load-u32 nx (offsetof AmVarList cap)))
      (ptr-put-u32! dp4 (shr (offsetof AmVarList count) 2) (load-u32 nx (offsetof AmVarList count))))
    (return 0)))

(def Java_com_alien_touch_AlienJniBridge_nativeVarListSetHeightAnchored
  ((env c-ptr) (cls c-ptr) (hh i64) (ii i32) (nh i32) (ai i32) (os i64) (vh i64) (ods c-ptr)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (if (= (s_check_args 3 (b_vl_inited idx) (call-leaf as-i32 ii) (call-leaf as-i32 ai)
                           (- (j_arr_len env ods) 2)) 0)
      (progn (b_release idx) (return -1)))
    (let ((rc i64 (call-leaf set-height-run env idx (call-leaf as-i32 ii) (call-leaf as-i32 nh)
                                                    (call-leaf as-i32 ai) os vh ods)))
      (b_release idx)
      (return rc))))

;; Set one height against an anchor, publishing the delta and new scroll.
(def- set-height-run ((env i64) (idx i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64) (ods i64)) -> i64
  (local-buf dw 8)
  (local-buf nsw 8)
  (let ((rc i64 (b_vl_set dw nsw (b_vl idx) (call-leaf as-u32 ii) nh (call-leaf as-u32 ai) os vh)))
    (if (and (= rc 0) (= (call-leaf am_jni_b_write_pair env ods (load-u64 dw 0) (load-u64 nsw 0)) 0))
      (set! rc -1))
    (return rc)))

(def Java_com_alien_touch_AlienJniBridge_nativeVarListWindow
  ((env c-ptr) (cls c-ptr) (hh i64) (sy i64) (vh i64) (ov i32) (ow c-ptr)) -> i32 (attrs (visibility default))
  (let ((idx i64 (call-leaf claim hh)))
    (if (< idx 0) (return idx))
    (if (= (s_check_args 3 (b_vl_inited idx) (call-leaf as-i32 ov) 0 (- (j_arr_len env ow) 6)) 0)
      (progn (b_release idx) (return -1)))
    (let ((rc i64 (call-leaf window-run env idx sy vh (call-leaf as-i32 ov) ow)))
      (b_release idx)
      (return rc))))

;; Query one window and always publish the packed six words, even on errors.
(def- window-run ((env i64) (idx i64) (sy i64) (vh i64) (ov i64) (ow i64)) -> i64
  (local-buf win (sizeof AmVarListWindow))
  (local-buf vals 48)
  (let ((rc i64 (call-leaf as-i32 (vl_window (b_vl idx) sy vh (call-leaf as-u32 ov) win))))
    (s_pack_v2 vals 48 win (sizeof AmVarListWindow) 0)
    (if (!= (j_set_longs env ow 0 6 vals) 0) (set! rc -1))
    (return rc)))

(def Java_com_alien_touch_AlienJniBridge_nativeStickyHeader
  ((env c-ptr) (cls c-ptr) (ids c-ptr) (tops c-ptr) (heights c-ptr) (sy i64) (op c-ptr)) -> i32 (attrs (visibility default))
  (let ((ol i64 (j_arr_len env op)))
    (let ((nn i64 (if (>= ol 2) (j_arr_len env ids) -1)))
      (let ((tn i64 (if (>= nn 0) (j_arr_len env tops) -1)))
        (let ((hn i64 (if (and (= tn nn) (>= nn 0)) (j_arr_len env heights) -1)))
          (return (call-leaf sticky-run env ids tops heights sy op ol nn tn hn)))))))

;; Solve one sticky header over chunked section reads. Returns 1 on a hit, 0 on a clean
;; miss, or a negative status.
(def- sticky-run ((env i64) (ids i64) (tops i64) (heights i64) (sy i64) (op i64) (ol i64) (nn i64)
                   (tn i64) (hn i64)) -> i64
  (local-buf hm 40)
  (put-u64! hm 0 nn)
  (put-u64! hm 8 tn)
  (put-u64! hm 16 hn)
  (put-u64! hm 24 ol)
  (put-u64! hm 32 sy)
  (if (= (s_sticky_op 0 0 0 0 0 hm) 0) (return -1))
  (if (= nn 0) (return 0))
  (return (call-leaf sticky-solve env ids tops heights sy op nn)))

;; Sections keep the C stack path through 128 and use the heap only past it.
(def- sticky-solve ((env i64) (ids i64) (tops i64) (heights i64) (sy i64) (op i64) (nn i64)) -> i64
  (if (<= nn 128)
    (progn
      (local-buf secs 3072) ;; 128 AmPrimSection records
      (return (b_sticky secs env ids tops heights sy op nn))))
  (let ((secs c-ptr (c_malloc (* nn (sizeof AmPrimSection)))))
    (if (= secs 0) (return -7))
    (let ((rc i64 (b_sticky secs env ids tops heights sy op nn)))
      (c_free secs)
      (return rc))))

(def Java_com_alien_touch_AlienJniBridge_nativePullStep
  ((env c-ptr) (cls c-ptr) (ss i64) (ev i32) (dd i64)) -> i64 (attrs (visibility default))
  (return (prim_pull ss (call-leaf as-u32 ev) dd)))
(def Java_com_alien_touch_AlienJniBridge_nativeSheetStep
  ((env c-ptr) (cls c-ptr) (ss i64) (ev i32) (yy i64) (vv i64) (vp i64) (kb i64) (pk i64) (tp i64)
   (dm i32)) -> i64 (attrs (visibility default))
  (return (prim_sheet ss (call-leaf as-u32 ev) yy vv vp kb pk tp
                      (if (!= (bit-and (call-leaf as-i32 dm) 255) 0) 1 0))))
(def Java_com_alien_touch_AlienJniBridge_nativeSwipeStep
  ((env c-ptr) (cls c-ptr) (ss i64) (ev i32) (tr i64) (rw i64) (aw i64)) -> i64 (attrs (visibility default))
  (return (prim_swipe ss (call-leaf as-u32 ev) tr rw aw)))
