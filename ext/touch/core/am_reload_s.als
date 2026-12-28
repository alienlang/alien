;;; AlienTouch development reload: AMDP patches, gesture tapes, State migration and hot reload. am_runtime.h has the C
;;; prototypes. Release builds do not link this object, and am_reload_auth_s.als has the authenticated entry.
;;;
;;; The byte work is in am_reload_leaf_s.als and lib/touch/am_core_reload_leaf_s.aln, which stay free of C calls. This
;;; file orders those kernels and the runtime's turn functions. A failure at any step leaves the committed code, State
;;; and tree as they were. Results are C ints: isize is as wide as an int's register on every target, and size_t.

;; A size_t and a pointer in memory.
(struct-layout RlWord (v usize))
(struct-layout RlCell (p (ptr u8 mut)))

;; Fields of a record at a byte offset. A cast traps on a null or misaligned address.
(def- get8 ((p (ptr u8)) (off i64)) -> i64 (return (ptr-load-u8 p off)))
;; Load a u16 field.
(def- get16 ((p (ptr u8)) (off i64)) -> i64
  (return (ptr-load-u16 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u16)) 0)))
;; Load a u32 field.
(def- get32 ((p (ptr u8)) (off i64)) -> i64
  (return (ptr-load-u32 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u32)) 0)))
;; Load a u64 field.
(def- get64 ((p (ptr u8)) (off i64)) -> i64
  (return (ptr-load-u64 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u64)) 0)))
;; Load a size_t field.
(def- getw ((p (ptr u8)) (off i64)) -> i64
  (return (field-get RlWord v (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr RlWord)))))
;; Load a pointer field.
(def- getp ((p (ptr u8)) (off i64)) -> (ptr u8 mut)
  (return (field-get RlCell p (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr RlCell)))))
;; View an array of u32 for reading.
(def- words-at ((p (ptr u8)) (off i64)) -> (ptr u32)
  (return (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u32))))
;; View a u32 field for writing.
(def- at32 ((p (ptr u8 mut)) (off i64)) -> (ptr u32 mut)
  (return (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u32 mut))))
;; Store a u32 field.
(def- put32 ((p (ptr u8 mut)) (off i64) (v i64)) -> i64
  (ptr-put-u32! (call-leaf at32 p off) 0 v)
  (return 0))
;; Store a u64 field.
(def- put64 ((p (ptr u8 mut)) (off i64) (v i64)) -> i64
  (ptr-put-u64! (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u64 mut)) 0 v)
  (return 0))
;; Store a size_t field.
(def- putw ((p (ptr u8 mut)) (off i64) (v i64)) -> i64
  (field-put! RlWord v (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr RlWord mut)) v)
  (return 0))

;; Clear n bytes, a multiple of 8.
(def- clear ((p (ptr u8 mut)) (n i64)) -> i64
  (let ((q (ptr u64 mut) (ptr-cast (ptr-cast p c-ptr) (ptr u64 mut))) (i i64 0) (words i64 (shr n 3)))
    (while (< i words)
      (ptr-put-u64! q i 0)
      (set! i (+ i 1))))
  (return 0))

;;; AMDP patches.

(extern-c c_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                    (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64 "am_codec_s_sha256")
(extern-c c_utf8 ((s (ptr u8)) (n i64)) -> i64 "am_codec_s_utf8")
(extern-c c_next ((patch (ptr u8)) (n i64) (plan (ptr u32 mut))) -> i64 "am_reload_s_next")
(extern-c c_base ((base (ptr u8)) (n i64) (plan (ptr u32 mut))) -> i64 "am_reload_s_base")
(extern-c c_finish ((patch (ptr u8)) (n i64) (base (ptr u8)) (base_n i64) (plan (ptr u32 mut)) (cap i64)) -> i64
          "am_reload_s_finish")
(extern-c c_emit ((out (ptr u8 mut)) (out_n i64) (base (ptr u8)) (base_n i64) (patch (ptr u8)) (n i64)
                  (plan (ptr u32))) -> i64 "am_reload_s_emit")

;; SHA-256 of n bytes at msg into the 32 bytes at out. The hash refuses a missing or impossible range with -1 and writes
;; nothing, so any code but 0 divides by 0, which traps, as am_sha256 does.
(def- sha-with ((out (slice u8 mut)) (work (slice u8 mut)) (tail (slice u8 mut)) (msg (ptr u8)) (n i64)) -> i64
  (let ((rc i64 (c_sha256 msg n 0 0 out 32 work 288 tail 64)))
    (return (if (= rc 0) 0 (udiv 1 0)))))

;; The same with the work area that the kernel wants.
(def- sha ((msg (ptr u8)) (n i64) (out (slice u8 mut))) -> i64
  (local-buf work 288)
  (local-buf tail 64)
  (return (call-leaf sha-with out work tail msg n)))

;; 1 if two digests are equal.
(def- same-digest ((a (slice u8)) (b (ptr u8))) -> i64
  (let ((i i64 0) (diff i64 0))
    (while (< i 32)
      (set! diff (bit-or diff (bit-xor (at a i) (ptr-load-u8 b i))))
      (set! i (+ i 1)))
    (return (if (= diff 0) 1 0))))

;; 0 if the base ends in the digest of what comes before it and the patch names that digest as its base. Otherwise
;; AM_ERR_VERIFY.
(def- check-base ((base (ptr u8)) (base_len i64) (patch (ptr u8))) -> i64
  (local-buf digest 32)
  (call-leaf sha base (- base_len 32) digest)
  (return (if (and (= (call-leaf same-digest digest (ptr-add base (- base_len 32))) 1)
                   (= (call-leaf same-digest digest (ptr-add patch 8)) 1)) 0 -22)))

;; Append a digest to the target's body.
(def- put-digest ((out (ptr u8 mut)) (body i64) (digest (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i 32)
      (ptr-put-u8! out (+ body i) (at digest i))
      (set! i (+ i 1))))
  (return 0))

;; Append the digest that the patch names as its target's.
(def- keep-digest ((out (ptr u8 mut)) (body i64) (patch (ptr u8))) -> i64
  (let ((i i64 0))
    (while (< i 32)
      (ptr-put-u8! out (+ body i) (ptr-load-u8 patch (+ 40 i)))
      (set! i (+ i 1))))
  (return 0))

;; Append the digest of the target's body, and return AM_ERR_VERIFY unless the patch names it.
(def- check-target ((out (ptr u8 mut)) (body i64) (patch (ptr u8))) -> i64
  (local-buf digest 32)
  (call-leaf sha out body digest)
  (call-leaf put-digest out body digest)
  (return (if (= (call-leaf same-digest digest (ptr-add patch 40)) 1) 0 -22)))

;; The arguments of one rebuild.
(struct-layout RlDelta
  (base (ptr u8)) (base_len i64) (patch (ptr u8)) (patch_len i64) (out (ptr u8 mut)) (cap i64))

;; 0 if the pointers and the patch's size are ones to start on, else AM_ERR_INVALID.
(def- admit-delta ((d (ptr RlDelta) :borrowed)) -> i64
  (return (if (or (ptr-null? (field-get RlDelta base d)) (ptr-null? (field-get RlDelta patch d))
                  (ptr-null? (field-get RlDelta out d)) (u> (field-get RlDelta patch_len d) 4194304)) -1 0)))

;; Check every new string's UTF-8 as the cursor passes it. Return 0 at the end of the strings or an error.
(def- check-strings ((d (ptr RlDelta) :borrowed) (plan (slice u8 mut))) -> i64
  (if (< (len plan) 72) (return -1))
  (let ((n i64 (c_next (field-get RlDelta patch d) (field-get RlDelta patch_len d) plan)))
    (while (> n 0)
      (if (= (c_utf8 (ptr-add (field-get RlDelta patch d) n) (- (load-u32 plan 56) n)) 0) (return -24))
      (set! n (c_next (field-get RlDelta patch d) (field-get RlDelta patch_len d) plan)))
    (return n)))

;; Write the body of the target and return its size with the digest, or an error.
(def- write-body ((d (ptr RlDelta) :borrowed) (plan (slice u8 mut))) -> i64
  (if (< (len plan) 72) (return -1))
  (let* ((cap i64 (field-get RlDelta cap d))
         (n i64 (c_finish (field-get RlDelta patch d) (field-get RlDelta patch_len d) (field-get RlDelta base d)
                          (field-get RlDelta base_len d) plan (if (u< cap 4194304) cap 4194304))))
    (if (< n 0) (return n))
    (let ((out (ptr u8 mut) (field-get RlDelta out d)) (base (ptr u8) (field-get RlDelta base d))
          (patch (ptr u8) (field-get RlDelta patch d)))
      (return (if (= (c_emit out (- n 32) base (field-get RlDelta base_len d) patch (field-get RlDelta patch_len d)
                             plan) (- n 32)) n -1)))))

;; plan is the zeroed AmReloadPlan of 18 words, then one word for each function of the base. Return the size of the
;; target or an error. The patch header comes before the size of the base, the base before its digests, every new
;; string's UTF-8 before the end of the patch, and the capacity of out before the constants.
(def- rebuild ((d (ptr RlDelta) :borrowed) (plan (slice u8 mut))) -> i64
  (if (< (len plan) 72) (return -1))
  (let ((n i64 (call-leaf admit-delta d)))
    (if (= n 0) (set! n (c_next (field-get RlDelta patch d) (field-get RlDelta patch_len d) plan)))
    (if (!= n 0) (return -1))
    (if (u> (field-get RlDelta base_len d) 4194304) (return -22))
    (set! n (c_base (field-get RlDelta base d) (field-get RlDelta base_len d) plan))
    (if (> (+ 72 (shl (load-u32 plan 8) 2)) (len plan)) (return -22))
    (if (= n 0) (set! n (call-leaf check-base (field-get RlDelta base d) (field-get RlDelta base_len d)
                                              (field-get RlDelta patch d))))
    (if (= n 0) (set! n (call-leaf check-strings d plan)))
    (return (if (= n 0) (call-leaf write-body d plan) n))))

;; A base has at most 4096 functions, and few enough need little of that cleared. 1 if there are up to 64, or if the
;; arguments are ones that rebuild refuses before it reads the base.
(def- few-functions ((d (ptr RlDelta) :borrowed)) -> i64
  (if (or (!= (call-leaf admit-delta d) 0) (u> (- (field-get RlDelta base_len d) 80) 4194224)) (return 1))
  (let ((base (ptr u8) (field-get RlDelta base d)))
    (return (if (<= (bit-or (ptr-load-u8 base 32) (shl (ptr-load-u8 base 33) 8)) 64) 1 0))))

;; Rebuild from a base of up to 64 functions.
(def- rebuild-small ((d (ptr RlDelta) :borrowed)) -> i64
  (local-buf plan 328)
  (return (call-leaf rebuild d plan)))

;; Rebuild from a base of up to 4096 functions.
(def- rebuild-large ((d (ptr RlDelta) :borrowed)) -> i64
  (local-buf plan 16456)
  (return (call-leaf rebuild d plan)))

;; Set *out_len unless the caller has no use for it.
(def- put-len ((out_len (ptr RlWord mut)) (n i64)) -> i64
  (if (not (ptr-null? out_len)) (field-put! RlWord v out_len n))
  (return 0))

;; Rebuild the target without its digest. Return its size with one, or an error.
(def- rebuild-body ((base (ptr u8)) (base_len i64) (patch (ptr u8)) (patch_len i64) (out (ptr u8 mut)) (cap i64)) -> i64
  (alloca-fixed d RlDelta
    (field-put! RlDelta base d base)
    (field-put! RlDelta base_len d base_len)
    (field-put! RlDelta patch d patch)
    (field-put! RlDelta patch_len d patch_len)
    (field-put! RlDelta out d out)
    (field-put! RlDelta cap d cap)
    (if (= (call-leaf few-functions d) 1) (return (call-leaf rebuild-small d)))
    (return (call-leaf rebuild-large d))))

;; Only a C bool's low byte is defined, so mask check_target.
(def am_bc_rebuild_delta ((base (ptr u8)) (base_len usize) (patch (ptr u8)) (patch_len usize) (out (ptr u8 mut))
                          (cap usize) (out_len (ptr RlWord mut)) (check_target usize)) -> isize
  (call-leaf put-len out_len 0)
  (let ((n i64 (call-leaf rebuild-body base base_len patch patch_len out cap)))
    (if (< n 0) (return n))
    (if (= (bit-and check_target 255) 0) (call-leaf keep-digest out (- n 32) patch)
      (if (!= (call-leaf check-target out (- n 32) patch) 0) (return -22)))
    (return (call-leaf put-len out_len n))))

;; Apply a patch and check both digests.
(def am_bc_apply_delta ((base (ptr u8)) (base_len usize) (patch (ptr u8)) (patch_len usize) (out (ptr u8 mut))
                        (cap usize) (out_len (ptr RlWord mut))) -> isize
  (return (call-leaf am_bc_rebuild_delta base base_len patch patch_len out cap out_len 1)))

;; Apply a patch without checking the target's digest.
(def am_bc_apply_delta_unverified ((base (ptr u8)) (base_len usize) (patch (ptr u8)) (patch_len usize)
                                   (out (ptr u8 mut)) (cap usize) (out_len (ptr RlWord mut))) -> isize
  (return (call-leaf am_bc_rebuild_delta base base_len patch patch_len out cap out_len 0)))

;;; The app, whose turn functions are in am_runtime.c.

(extern-c c_enter ((app (ptr u8 mut))) -> i32 "am_app_enter")
(extern-c c_leave ((app (ptr u8 mut))) -> void "am_app_leave")
(extern-c c_guard ((app (ptr u8 mut))) -> i32 "am_app_guard_turn")
(extern-c c_ctx_setup ((app (ptr u8 mut)) (ctx (ptr u8 mut)) (slot (ptr u8 mut))) -> void "am_ctx_setup")

;; The app's execution context.
(def- ctx-of ((app (ptr u8 mut))) -> (ptr u8 mut) (return (ptr-add app (offsetof AmApp ctx))))
;; The frame arena, which the context allocates from and looks in first.
(def- frame-of ((app (ptr u8 mut))) -> (ptr RlWord)
  (return (ptr-cast (ptr-cast (ptr-add app (offsetof AmApp frame)) (ptr void)) (ptr RlWord))))
;; The app's event records.
(def- recs-of ((app (ptr u8 mut))) -> (ptr u8 mut) (return (ptr-add app (offsetof AmApp ev_recs))))
;; The execution context's fuel, which its work follows.
(def- budget-of ((app (ptr u8 mut))) -> (ptr u64 mut)
  (return (ptr-cast (ptr-cast (ptr-add app (+ (offsetof AmApp ctx) (offsetof AmExecCtx fuel))) c-ptr) (ptr u64 mut))))
;; Code slot i.
(def- slot-of ((app (ptr u8 mut)) (i i64)) -> (ptr u8 mut)
  (return (ptr-add app (+ (offsetof AmApp code) (* i (sizeof AmCodeSlot))))))

;;; Gesture tapes.

(extern-c c_encode ((ctx (ptr u8 mut)) (v u64) (desc (ptr u8)) (n u32) (out (ptr u8 mut)) (cap u32)
                    (out_n (ptr u32 mut))) -> i32 "am_amst_encode")
(extern-c c_tape_record ((dst (ptr u8 mut)) (dst_n i64) (ev (ptr u8)) (n i64) (limit i64) (off (ptr u32 mut))
                         (sizes (ptr u32 mut)) (count (ptr u32 mut)) (used (ptr u32 mut))) -> i64
          "am_reload_s_tape_record")

;; Clear a tape.
(def am_dev_tape_init ((tape (ptr u8 mut))) -> isize
  (if (not (ptr-null? tape)) (call-leaf clear tape (sizeof AmDevTape)))
  (return 0))

;; Append one event batch to a tape.
(def am_dev_tape_record ((tape (ptr u8 mut)) (amev (ptr u8)) (n usize)) -> isize
  (if (ptr-null? tape) (return -1))
  (let ((buf (ptr u8 mut) (ptr-add tape (offsetof AmDevTape ev_buf)))
        (off (ptr u32 mut) (call-leaf at32 tape (offsetof AmDevTape ev_off)))
        (sizes (ptr u32 mut) (call-leaf at32 tape (offsetof AmDevTape ev_len)))
        (count (ptr u32 mut) (call-leaf at32 tape (offsetof AmDevTape turn_count)))
        (used (ptr u32 mut) (call-leaf at32 tape (offsetof AmDevTape ev_used))))
    (return (c_tape_record buf (countof AmDevTape ev_buf) amev (if (u> n (countof AmDevTape ev_buf)) -1 n)
                           (countof AmDevTape ev_off) off sizes count used))))

;; The slot of the running code.
(def- active-slot ((app (ptr u8 mut))) -> (ptr u8 mut)
  (return (call-leaf slot-of app (call-leaf get32 app (offsetof AmApp code_active)))))

;; Encode the committed State into the tape with its descriptor and schema hash, which change only if that succeeds.
(def- encode-checkpoint ((tape (ptr u8 mut)) (app (ptr u8 mut))) -> i64
  (let* ((slot (ptr u8 mut) (call-leaf active-slot app)) (ctx (ptr u8 mut) (call-leaf ctx-of app))
         (desc (ptr u8) (call-leaf getp slot (offsetof AmCodeSlot desc)))
         (out_len (ptr u32 mut) (call-leaf at32 tape (offsetof AmDevTape ckpt_len))))
    (c_ctx_setup app ctx slot)
    (call-leaf put64 ctx (offsetof AmExecCtx work) 1000000)
    (let ((rc i64 (c_encode ctx (call-leaf get64 app (offsetof AmApp committed_state)) desc
                            ;; ckpt_amst is the first field of AmDevTape.
                            (call-leaf get32 slot (offsetof AmCodeSlot desc_len)) tape (countof AmDevTape ckpt_amst) out_len)))
      (call-leaf putw app (+ (offsetof AmApp frame) (offsetof AmArena used)) 0)
      (call-leaf put32 ctx (offsetof AmExecCtx trap) 0)
      (return rc))))

;; Keep the running schema's hash and descriptor beside the snapshot.
(def- keep-schema ((tape (ptr u8 mut)) (app (ptr u8 mut))) -> i64
  (let* ((slot (ptr u8 mut) (call-leaf active-slot app)) (desc (ptr u8) (call-leaf getp slot (offsetof AmCodeSlot desc)))
         (n i64 (call-leaf get32 slot (offsetof AmCodeSlot desc_len))) (at0 i64 (offsetof AmDevTape ckpt_desc)) (i i64 0))
    (call-leaf put64 tape (offsetof AmDevTape ckpt_schema_hash) (call-leaf get64 slot (offsetof AmCodeSlot schema_hash)))
    (call-leaf put32 tape (offsetof AmDevTape ckpt_desc_len) n)
    (while (< i n)
      (ptr-put-u8! tape (+ at0 i) (ptr-load-u8 desc i))
      (set! i (+ i 1)))
    (ptr-put-u8! tape (offsetof AmDevTape has_ckpt) 1)
    (return 0)))

;; Take a checkpoint of an app that this thread has entered.
(def- checkpoint ((tape (ptr u8 mut)) (app (ptr u8 mut))) -> i64
  (let ((rc i64 (c_guard app)) (slot (ptr u8 mut) (call-leaf active-slot app)))
    (if (!= rc 0) (return rc))
    (if (= (call-leaf get8 slot (offsetof AmCodeSlot loaded)) 0) (return -1))
    (if (> (call-leaf get32 slot (offsetof AmCodeSlot desc_len)) (countof AmDevTape ckpt_desc)) (return -9))
    (set! rc (call-leaf encode-checkpoint tape app))
    (if (= rc 0) (call-leaf keep-schema tape app))
    (return rc)))

;; Snapshot the committed State into a tape.
(def am_dev_tape_checkpoint ((tape (ptr u8 mut)) (app (ptr u8 mut))) -> isize
  (if (or (ptr-null? tape) (ptr-null? app)) (return -1))
  (let ((rc i64 (c_enter app)))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf checkpoint tape app))
    (c_leave app)
    (return rc)))

;;; Hot reload.

;; Room for the pointer that am_sd_index returns.
(struct-layout RlTypes (p (ptr u32 mut)))

(extern-c c_load_slot ((app (ptr u8 mut)) (slot (ptr u8 mut)) (ambc (ptr u8)) (n @SIZE_T@)) -> i32 "am_vm_load_slot")
(extern-c c_turn_begin ((app (ptr u8 mut)) (kind u32)) -> i32 "am_turn_begin")
(extern-c c_turn_rollback ((app (ptr u8 mut))) -> void "am_turn_rollback")
(extern-c c_turn_finish ((app (ptr u8 mut)) (state u64) (changed i32) (patch (ptr u8 mut)) (measure (ptr u8 mut)))
          -> i32 "am_turn_view_and_pipeline")
(extern-c c_viewport_admit ((app (ptr u8 mut)) (rec (ptr u8))) -> i32 "am_viewport_admit")
(extern-c c_insets_admit ((app (ptr u8 mut)) (viewport (ptr u8)) (insets (ptr u8))) -> i32 "am_insets_admit")
(extern-c c_event_value ((ctx (ptr u8 mut)) (rec (ptr u8)) (out (ptr u64 mut))) -> i32 "am_ev_to_val")
(extern-c c_init ((app (ptr u8 mut)) (slot (ptr u8 mut)) (out (ptr u64 mut))) -> i32 "am_engine_init")
(extern-c c_update ((app (ptr u8 mut)) (slot (ptr u8 mut)) (state u64) (event u64) (out (ptr u64 mut))) -> i32
          "am_engine_update")
(extern-c c_migrate ((app (ptr u8 mut)) (slot (ptr u8 mut)) (tree u64) (schema u64) (out (ptr u64 mut))) -> i32
          "am_engine_migrate")
(extern-c c_mk_str ((ctx (ptr u8 mut)) (s (ptr u8)) (n u32) (err (ptr i32 mut))) -> u64 "am_rt_mk_str")
(extern-c c_events ((profile u32) (amev (ptr u8)) (n @SIZE_T@) (hdr (ptr u32 mut)) (recs (ptr u8 mut)) (max u32)) -> i32
          "am_amev_decode_profile")
(extern-c c_schema_index ((ctx (ptr u8 mut)) (desc (ptr u8)) (n u32) (types (ptr RlTypes mut)) (count (ptr u32 mut)))
          -> i32 "am_sd_index")
(extern-c c_conforms ((ctx (ptr u8 mut)) (v u64) (desc (ptr u8)) (n u32)) -> i32 "am_state_conforms")
(extern-c c_decode ((ctx (ptr u8 mut)) (amst (ptr u8)) (n u32) (desc (ptr u8)) (desc_n u32) (out (ptr u64 mut))) -> i32
          "am_amst_decode_direct")
(extern-c c_decode_tree ((ctx (ptr u8 mut)) (amst (ptr u8)) (n u32) (out (ptr u64 mut))) -> i32
          "am_amst_decode_amstval")

(extern-c c_viewport ((profile i64) (flags i64) (tree i64) (bytes i64) (evflags i64) (count i64) (kinds i64) (first i64)
                      (second i64) (coherent i64)) -> i64 "am_reload_s_viewport")
(extern-c c_admit ((valid i64) (view i64) (code i64)) -> i64 "am_reload_s_admit")
(extern-c c_mode ((old (ptr u8)) (old_n i64) (next (ptr u8)) (next_n i64) (same_hash i64) (flags i64) (migrate i64))
          -> i64 "am_reload_s_mode")
(extern-c c_full_reset ((flags i64) (tree i64) (forced i64) (viewport_n i64) (mode i64)) -> i64
          "am_reload_s_full_reset")
(extern-c c_schema_hex ((out (ptr u8 mut)) (hash i64)) -> i64 "am_reload_s_schema_hex")
(extern-c c_tape_valid ((snap i64) (snap_cap i64) (desc i64) (desc_cap i64) (used i64) (cap i64) (count i64) (limit i64)
                        (off (ptr u32)) (sizes (ptr u32))) -> i64 "am_reload_s_tape_valid")
(extern-c c_structural ((desc (ptr u8)) (n i64) (types (ptr u32)) (arena (ptr u8 mut)) (cap i64) (none (ptr u8))
                        (none_n i64) (st (ptr u8 mut)) (st_n i64)) -> i64 "am_reload_s_migrate")

;; One reload. tape is null for a live one. The snapshot amst and its schema come from the committed State or from the
;; tape's checkpoint. tree, aux, event and result hold values between calls, heap to root what the migration kernel
;; needs, and ctx to kinds what every replayed turn needs. ev_flags to ev_count are an AmEvHdr, whose flags have only 16
;; bits, and the last six words an AmTapeReplayReport.
(struct-layout RlCall
  (app (ptr u8 mut)) (old (ptr u8 mut)) (slot (ptr u8 mut)) (ambc (ptr u8)) (ambc_len i64) (flags i64) (tape (ptr u8))
  (patch (ptr u8 mut)) (measure (ptr u8 mut)) (amev (ptr u8)) (amev_len i64) (viewports i64)
  (amst (ptr u8)) (amst_len i64) (desc (ptr u8)) (desc_len i64) (hash u64) (new_desc (ptr u8)) (new_desc_len i64)
  (mode i64) (state u64) (tree u64) (aux u64) (event u64) (result u64)
  (heap (ptr u8 mut)) (heap_cap i64) (used i64) (work i64) (root i64) (types RlTypes) (type_count u32)
  (ev_flags u32) (ev_view u32) (ev_frame u32) (ev_count u32)
  (ctx (ptr u8 mut)) (frame (ptr RlWord)) (recs (ptr u8 mut)) (budget (ptr u64 mut)) (offs (ptr u32)) (profile i64)
  (kinds i64)
  (turns u32) (failed i32) (rep_mode u32) (rep_kept u32) (rep_defaulted u32) (rep_full u32))

;; Point the app's execution context at the new code.
(def- use-new ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall slot c))
         (ctx (ptr u8 mut) (call-leaf ctx-of app)))
    (c_ctx_setup app ctx slot)
    (return 0)))

;; Point it at the running code.
(def- use-old ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall old c))
         (ctx (ptr u8 mut) (call-leaf ctx-of app)))
    (c_ctx_setup app ctx slot)
    (return 0)))

;; Drop the strings of a code slot whose module did not become the app's.
(def- drop-strings ((c (ptr RlCall mut) :borrowed)) -> i64
  (return (call-leaf putw (field-get RlCall slot c) (+ (offsetof AmCodeSlot str_arena) (offsetof AmArena used)) 0)))

;; Check a State against the new code's schema.
(def- conforms ((c (ptr RlCall mut) :borrowed) (v i64)) -> i64
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (desc (ptr u8) (field-get RlCall new_desc c)))
    (return (c_conforms ctx v desc (field-get RlCall new_desc_len c)))))

;; Index the new schema's types in the frame arena. Return its root or an error.
(def- index-schema ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (desc (ptr u8) (field-get RlCall new_desc c))
        (count u32 0))
    (let ((root i64 (c_schema_index ctx desc (field-get RlCall new_desc_len c) (ptr-field RlCall types c)
                                    (slot-addr count))))
      (field-put! RlCall type_count c count)
      (return root))))

;; The migration kernel's block starts with nine words: the frame arena's address and use, the work budget, the kept and
;; defaulted counts, the tree that the result replaces, its default, and the schema's root and type count.
(def- block-in ((st (slice u8 mut)) (c (ptr RlCall mut) :borrowed)) -> i64
  (put-u64! st 0 (ptr-addr (field-get RlCall heap c)))
  (put-u64! st 8 (field-get RlCall used c))
  (put-u64! st 16 (field-get RlCall work c))
  (put-u64! st 40 (field-get RlCall tree c))
  (put-u64! st 48 (field-get RlCall aux c))
  (put-u64! st 56 (field-get RlCall root c))
  (put-u64! st 64 (field-get RlCall type_count c))
  (return 0))

;; Run the kernel on the block.
(def- block-run ((st (slice u8 mut)) (c (ptr RlCall mut) :borrowed)) -> i64
  (if (< (len st) 6760) (return -1))
  (let ((heap (ptr u8 mut) (field-get RlCall heap c)) (desc (ptr u8) (field-get RlCall new_desc c))
        (types (ptr u32) (field-get RlTypes p (ptr-field RlCall types c))))
    (return (c_structural desc (field-get RlCall new_desc_len c) types heap (field-get RlCall heap_cap c) 0 -1
                          st 6760))))

;; Take its results from the block.
(def- block-out ((st (slice u8)) (c (ptr RlCall mut) :borrowed)) -> i64
  (field-put! RlCall used c (load-u64 st 8))
  (field-put! RlCall work c (load-u64 st 16))
  (field-put! RlCall rep_kept c (bit-and (load-u64 st 24) 4294967295))
  (field-put! RlCall rep_defaulted c (bit-and (load-u64 st 32) 4294967295))
  (field-put! RlCall state c (load-u64 st 40))
  (return 0))

;; Run the migration kernel. The block is its nine words and 64 stack frames of 13 words.
(def- run-block ((c (ptr RlCall mut) :borrowed)) -> i64
  (local-buf st 6760)
  (call-leaf block-in st c)
  (let ((rc i64 (call-leaf block-run st c)))
    (call-leaf block-out st c)
    (return rc)))

;; The arena that the context allocates from.
(def- arena-of ((app (ptr u8 mut))) -> (ptr u8 mut)
  (return (call-leaf getp (call-leaf ctx-of app) (offsetof AmExecCtx arena))))
;; That arena's address.
(def- arena-base ((app (ptr u8 mut))) -> (ptr u8 mut) (return (call-leaf getp (call-leaf arena-of app) (offsetof AmArena base))))
;; One of its size_t fields.
(def- arena-word ((app (ptr u8 mut)) (off i64)) -> i64 (return (call-leaf getw (call-leaf arena-of app) off)))
;; The work budget.
(def- work-left ((app (ptr u8 mut))) -> i64 (return (call-leaf get64 (call-leaf ctx-of app) (offsetof AmExecCtx work))))
;; Clear the context's first error.
(def- clear-trap ((app (ptr u8 mut))) -> i64
  (return (call-leaf put32 (call-leaf ctx-of app) (offsetof AmExecCtx trap) 0)))
;; Set that arena's use.
(def- set-used ((app (ptr u8 mut)) (n i64)) -> i64
  (return (call-leaf putw (call-leaf arena-of app) (offsetof AmArena used) n)))
;; Set the work budget.
(def- set-work ((app (ptr u8 mut)) (n i64)) -> i64
  (return (call-leaf put64 (call-leaf ctx-of app) (offsetof AmExecCtx work) n)))

;; Fill State from an AMST tree by name and type, and from the new init's State where the tree has no match. What the
;; kernel took of the arena and the work budget stays taken after a failure.
(def- structural ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((rc i64 (call-leaf index-schema c)))
    (if (< rc 0) (return rc))
    (field-put! RlCall root c rc)
    (field-put! RlCall heap c (call-leaf arena-base (field-get RlCall app c)))
    (field-put! RlCall heap_cap c (call-leaf arena-word (field-get RlCall app c) (offsetof AmArena cap)))
    (field-put! RlCall used c (call-leaf arena-word (field-get RlCall app c) (offsetof AmArena used)))
    (field-put! RlCall work c (call-leaf work-left (field-get RlCall app c)))
    (field-put! RlCall root c (call-leaf run-block c)))
  (let ((app (ptr u8 mut) (field-get RlCall app c)) (used i64 (field-get RlCall used c))
        (work i64 (field-get RlCall work c)) (rc i64 (field-get RlCall root c)))
    (call-leaf set-used app used)
    (call-leaf set-work app work)
    (return rc)))

;; Run the new code's init.
(def- run-init ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall slot c)))
    (return (c_init app slot (ptr-field RlCall aux c)))))

;; Decode a snapshot whose schema is unchanged.
(def- decode-snapshot ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (amst (ptr u8) (field-get RlCall amst c))
        (desc (ptr u8) (field-get RlCall new_desc c)))
    (return (c_decode ctx amst (field-get RlCall amst_len c) desc (field-get RlCall new_desc_len c)
                      (ptr-field RlCall state c)))))

;; Decode a snapshot into a generic tree.
(def- decode-tree ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (amst (ptr u8) (field-get RlCall amst c)))
    (field-put! RlCall tree c 1)
    (return (c_decode_tree ctx amst (field-get RlCall amst_len c) (ptr-field RlCall tree c)))))

;; The app's migrate gets the old schema's hash as a string of 16 hex digits.
(def- schema-name ((c (ptr RlCall mut) :borrowed)) -> i64
  (local-buf hex 16)
  (c_schema_hex hex (field-get RlCall hash c))
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (err i32 0))
    (field-put! RlCall aux c (c_mk_str ctx hex 16 (slot-addr err)))
    (return err)))

;; Run the app's migrate on the tree and the old schema's hash.
(def- migrate-by-app ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((err i64 (call-leaf schema-name c)))
    (if (!= err 0) (return err))
    (let ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall slot c)))
      (return (c_migrate app slot (field-get RlCall tree c) (field-get RlCall aux c) (ptr-field RlCall state c))))))

;; Build the State that the new code starts from, by the recipe in mode: 0 decodes the snapshot, 1 fills it in by
;; structure, 2 runs the app's migrate and 3 its init. A negative mode is the error of a schema that fits no recipe.
(def- migrate-state ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((mode i64 (field-get RlCall mode c)) (rc i64 0))
    (call-leaf use-new c)
    (if (< mode 0) (return mode))
    (field-put! RlCall rep_mode c mode)
    (cond
      ((= mode 3)
       (set! rc (call-leaf run-init c))
       (field-put! RlCall state c (field-get RlCall aux c)))
      ((= mode 0) (set! rc (call-leaf decode-snapshot c)))
      (t
       (set! rc (call-leaf decode-tree c))
       (if (!= rc 0) (return rc))
       (if (= mode 2) (set! rc (call-leaf migrate-by-app c))
         (progn
           (set! rc (call-leaf run-init c))
           (if (= rc 0) (set! rc (call-leaf structural c)))))))
    (return (if (= rc 0) (call-leaf conforms c (field-get RlCall state c)) rc))))

;; Decode the event batch at amev into the app's records and header.
(def- decode-events ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((app (ptr u8 mut) (field-get RlCall app c)) (recs (ptr u8 mut) (call-leaf recs-of app))
         (amev (ptr u8) (field-get RlCall amev c)) (len i64 (field-get RlCall amev_len c)))
    (return (c_events (call-leaf get8 app (offsetof AmApp profile)) amev len (ptr-field RlCall ev_flags c) recs (countof AmApp ev_recs)))))
;; The kind of record i.
(def- event-kind ((app (ptr u8 mut)) (i i64)) -> i64
  (return (call-leaf get8 (call-leaf recs-of app) (+ (* i (sizeof AmEvRec)) (offsetof AmEvRec kind)))))
;; A u32 field of record i.
(def- event-word ((app (ptr u8 mut)) (i i64) (off i64)) -> i64
  (return (call-leaf get32 (call-leaf recs-of app) (+ (* i (sizeof AmEvRec)) off))))

;;; Replay runs each recorded turn with a new allowance and discards its effects. Its leaves use typed pointers that
;;; start-replay leaves in the record, because a turn takes little more time than a few field lookups.

;; The object of a pair value if its header and payload are inside this arena, else null. A header is the kind, the
;; arena id, two bytes of flags and the payload's size.
(def- pair-in ((space (ptr u8)) (v i64)) -> (ptr u64)
  (let* ((base (ptr u8 mut) (call-leaf getp space (offsetof AmArena base))) (used i64 (call-leaf getw space (offsetof AmArena used)))
         (off i64 (- (if (= (sizeof RlWord) 8) (- v 6) (bit-and (- v 6) 4294967295)) (ptr-addr base))))
    (if (or (ptr-null? base) (u< used (sizeof AmPairObj)) (u> off (- used (sizeof AmPairObj)))) (return (null-ptr (ptr u64))))
    (let ((p (ptr u64) (ptr-cast (ptr-cast (ptr-add base off) (ptr void)) (ptr u64))))
      (return (if (= (bit-and (ptr-load-u64 p 0) (bit-xor -1 (shl 65535 (* 8 (offsetof AmObjHdr flags)))))
                     (bit-or (bit-or (shl (- (sizeof AmPairObj) (sizeof AmObjHdr)) (* 8 (offsetof AmObjHdr payload_len)))
                             (shl 6 (* 8 (offsetof AmObjHdr kind_tag)))) (shl (ptr-load-u8 space (offsetof AmArena arena_id)) (* 8 (offsetof AmObjHdr arena_id)))))
                p (null-ptr (ptr u64)))))))

;; The object of a value if it is a pair in any of the context's arenas, else null: am_val_obj. The arenas do not
;; overlap, so at most one can have it.
(def- pair-of ((ctx (ptr u8)) (v i64)) -> (ptr u64)
  (if (!= (bit-and v 7) 6) (return (null-ptr (ptr u64))))
  (let ((i i64 0) (n i64 (call-leaf get32 ctx (offsetof AmExecCtx nspaces))))
    (while (< i n)
      (let ((space (ptr u8 mut) (call-leaf getp ctx (+ (offsetof AmExecCtx spaces) (* i (sizeof RlWord))))))
        (if (not (ptr-null? space))
          (let ((p (ptr u64) (call-leaf pair-in space v)))
            (if (not (ptr-null? p)) (return p)))))
      (set! i (+ i 1)))
    (return (null-ptr (ptr u64)))))

;; Keep a State that conforms.
(def- keep-state ((c (ptr RlCall mut) :borrowed) (state i64)) -> i64
  (let* ((ctx (ptr u8 mut) (field-get RlCall ctx c)) (desc (ptr u8) (field-get RlCall new_desc c))
         (rc i64 (c_conforms ctx state desc (field-get RlCall new_desc_len c))))
    (if (= rc 0) (field-put! RlCall state c state))
    (return rc)))

;; Take the State from the pair that update returned. update makes that pair in the frame arena, whose id is 0, so look
;; there first, without a call.
(def- take-state ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((frame (ptr RlWord) (field-get RlCall frame c)) (v i64 (field-get RlCall result c))
         (used i64 (field-get RlWord v frame (shr (offsetof AmArena used) (if (= (sizeof RlWord) 8) 3 2))))
         (off i64 (- (if (= (sizeof RlWord) 8) (- v 6) (bit-and (- v 6) 4294967295)) (field-get RlWord v frame (shr (offsetof AmArena base) (if (= (sizeof RlWord) 8) 3 2))))))
    (if (and (= (bit-and v 7) 6) (u>= used (sizeof AmPairObj)) (u<= off (- used (sizeof AmPairObj))))
      (let ((p (ptr u64) (ptr-cast (ptr-cast (ptr-add (field-get RlCall heap c) off) (ptr void)) (ptr u64))))
        (if (= (bit-and (ptr-load-u64 p 0) (bit-xor -1 (shl 65535 (* 8 (offsetof AmObjHdr flags))))) (bit-or (shl (- (sizeof AmPairObj) (sizeof AmObjHdr)) (* 8 (offsetof AmObjHdr payload_len)))
                             (shl 6 (* 8 (offsetof AmObjHdr kind_tag)))))
          (return (call-leaf keep-state c (ptr-load-u64 p (shr (offsetof AmPairObj car) 3)))))))
    (let ((pair (ptr u64) (call-leaf pair-of (field-get RlCall ctx c) v)))
      (return (if (ptr-null? pair) -1 (call-leaf keep-state c (ptr-load-u64 pair (shr (offsetof AmPairObj car) 3))))))))

;; Give the event to update.
(def- replay-update ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall slot c))
         (rc i64 (c_update app slot (field-get RlCall state c) (field-get RlCall event c) (ptr-field RlCall result c))))
    (return (if (= rc 0) (call-leaf take-state c) rc))))

;; Run one event of the decoded batch. Viewport and insets events only matter to the live turn.
(def- replay-event ((c (ptr RlCall mut) :borrowed) (i i64)) -> i64
  (let* ((rec (ptr u8 mut) (ptr-add (field-get RlCall recs c) (* i (sizeof AmEvRec))))
         (kind i64 (ptr-load-u8 rec (offsetof AmEvRec kind))) (ctx (ptr u8 mut) (field-get RlCall ctx c)) (rc i64 0))
    (if (or (= kind 1) (= kind 13)) (return 0))
    (if (or (> kind 63) (= (bit-and (shr (field-get RlCall kinds c) kind) 1) 0)) (return -1))
    (field-put! RlCall event c 1)
    (field-put! RlCall result c 1)
    (set! rc (c_event_value ctx rec (ptr-field RlCall event c)))
    (return (if (= rc 0) (call-leaf replay-update c) rc))))

;; Decode turn i of the tape and run its events. A tape's sizes follow its offsets.
(def- replay-turn ((c (ptr RlCall mut) :borrowed) (i i64)) -> i64
  (let ((budget (ptr u64 mut) (field-get RlCall budget c)))
    (ptr-put-u64! budget 0 500000)
    (ptr-put-u64! budget (shr (- (offsetof AmExecCtx work) (offsetof AmExecCtx fuel)) 3) 1000000))
  (let* ((offs (ptr u32) (field-get RlCall offs c)) (recs (ptr u8 mut) (field-get RlCall recs c))
         (amev (ptr u8) (ptr-add (field-get RlCall amev c) (ptr-load-u32 offs i))) (n i64 0)
         (rc i64 0) (k i64 0))
    (set! n (ptr-load-u32 offs (+ i (shr (- (offsetof AmDevTape ev_len) (offsetof AmDevTape ev_off)) 2))))
    (set! rc (c_events (field-get RlCall profile c) amev n (ptr-field RlCall ev_flags c) recs (countof AmApp ev_recs)))
    (if (!= rc 0) (return rc))
    (while (< k (field-get RlCall ev_count c))
      (set! rc (call-leaf replay-event c k))
      (if (!= rc 0) (return rc))
      (set! k (+ k 1)))
    (return 0)))

;; The kinds that a profile admits, as bits. Legacy has 1 to 9, Wave 3 adds 11 to 14 and UI adds 15 to 19.
(def- kinds-in ((profile i64)) -> i64
  (return (cond ((= profile 0) 0x3fe) ((= profile 1) 0x7bfe) ((= profile 2) 0xffbfe) (t 0))))

;; Look up what every replayed turn needs.
(def- start-replay ((c (ptr RlCall mut) :borrowed)) -> i64
  (field-put! RlCall ctx c (call-leaf ctx-of (field-get RlCall app c)))
  (field-put! RlCall frame c (call-leaf frame-of (field-get RlCall app c)))
  (field-put! RlCall heap c (call-leaf getp (field-get RlCall app c) (+ (offsetof AmApp frame) (offsetof AmArena base))))
  (field-put! RlCall recs c (call-leaf recs-of (field-get RlCall app c)))
  (field-put! RlCall budget c (call-leaf budget-of (field-get RlCall app c)))
  (field-put! RlCall profile c (call-leaf get8 (field-get RlCall app c) (offsetof AmApp profile)))
  (field-put! RlCall kinds c (call-leaf kinds-in (field-get RlCall profile c)))
  (field-put! RlCall amev c (ptr-add (field-get RlCall tape c) (offsetof AmDevTape ev_buf)))
  (field-put! RlCall offs c (call-leaf words-at (field-get RlCall tape c) (offsetof AmDevTape ev_off)))
  (return 0))

;; Replay every turn of the tape. After a failure the report names the turn.
(def- replay ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((i i64 0) (turns i64 (call-leaf get32 (field-get RlCall tape c) (offsetof AmDevTape turn_count))))
    (call-leaf start-replay c)
    (while (< i turns)
      (let ((rc i64 (call-leaf replay-turn c i)))
        (if (!= rc 0)
          (progn
            (field-put! RlCall failed c i)
            (return rc))))
      (set! i (+ i 1))
      (field-put! RlCall turns c i))
    (return 0)))

;;; One reload: check, load the new module into the idle slot, move State to it and run a turn.

;; 1 if the tape's sizes and offsets stay inside it.
(def- tape-ok ((tape (ptr u8))) -> i64
  (let ((off (ptr u32) (call-leaf words-at tape (offsetof AmDevTape ev_off)))
        (sizes (ptr u32) (call-leaf words-at tape (offsetof AmDevTape ev_len))))
    (return (c_tape_valid (call-leaf get32 tape (offsetof AmDevTape ckpt_len)) (countof AmDevTape ckpt_amst)
                          (call-leaf get32 tape (offsetof AmDevTape ckpt_desc_len)) (countof AmDevTape ckpt_desc)
                          (call-leaf get32 tape (offsetof AmDevTape ev_used)) (countof AmDevTape ev_buf)
                          (call-leaf get32 tape (offsetof AmDevTape turn_count)) (countof AmDevTape ev_off) off sizes))))

;; 0 if the call and its tape are well formed and both epochs can advance, else an error.
(def- admit ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((app (ptr u8 mut) (field-get RlCall app c)) (valid i64 1))
    (if (or (= (call-leaf get8 (field-get RlCall old c) (offsetof AmCodeSlot loaded)) 0) (ptr-null? (field-get RlCall ambc c))
            (ptr-null? (field-get RlCall patch c)) (ptr-null? (field-get RlCall measure c))
            (and (ptr-null? (field-get RlCall amev c)) (!= (field-get RlCall amev_len c) 0))) (set! valid 0))
    (if (and (!= valid 0) (not (ptr-null? (field-get RlCall tape c))))
      (set! valid (call-leaf tape-ok (field-get RlCall tape c))))
    (return (c_admit valid (call-leaf get32 app (offsetof AmApp next_view_epoch))
                     (call-leaf get32 app (offsetof AmApp committed_code_epoch))))))

;; The viewport batch is judged as 1 for a VIEWPORT and INSETS pair, 0 for plain viewports or none, or an error.

;; The kinds of the first count records, as bits.
(def- kinds-of ((app (ptr u8 mut)) (count i64)) -> i64
  (let ((i i64 0) (kinds i64 0))
    (while (< i count)
      (set! kinds (bit-or kinds (shl 1 (call-leaf event-kind app i))))
      (set! i (+ i 1)))
    (return kinds)))

;; 1 if records 0 and 1 share their sequence number and time.
(def- coherent ((app (ptr u8 mut))) -> i64
  (return (if (and (= (call-leaf event-word app 0 (offsetof AmEvRec aux_seq))
                      (call-leaf event-word app 1 (offsetof AmEvRec aux_seq)))
                   (= (call-leaf event-word app 0 (offsetof AmEvRec timestamp_ms))
                      (call-leaf event-word app 1 (offsetof AmEvRec timestamp_ms)))) 1 0)))

;; Judge a decoded batch of count events, or no batch if count is negative.
(def- judge-viewport ((app (ptr u8 mut)) (flags i64) (evflags i64) (count i64)) -> i64
  (let ((profile i64 (call-leaf get8 app (offsetof AmApp profile)))
        (tree i64 (call-leaf get8 app (offsetof AmApp has_tree))))
    (if (< count 0) (return (c_viewport profile flags tree 0 0 0 0 0 0 0)))
    (if (!= count 2) (return (c_viewport profile flags tree 1 evflags count (call-leaf kinds-of app count) 0 0 0)))
    (return (c_viewport profile flags tree 1 evflags 2 (call-leaf kinds-of app 2) (call-leaf event-kind app 0)
                        (call-leaf event-kind app 1) (call-leaf coherent app)))))

;; Decode and judge the viewport batch, if there is one.
(def- plan-viewport ((c (ptr RlCall mut) :borrowed)) -> i64
  (if (= (field-get RlCall amev_len c) 0)
    (return (call-leaf judge-viewport (field-get RlCall app c) (field-get RlCall flags c) 0 -1)))
  (let ((rc i64 (call-leaf decode-events c)))
    (if (!= rc 0) (return rc))
    (return (call-leaf judge-viewport (field-get RlCall app c) (field-get RlCall flags c)
                       (bit-and (field-get RlCall ev_flags c) 65535)
                       (field-get RlCall ev_count c)))))

;; Load the module into the idle slot. The slot counts as empty until then, and again after a failure.
(def- load-module ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((app (ptr u8 mut) (field-get RlCall app c)) (slot (ptr u8 mut) (field-get RlCall slot c))
        (ambc (ptr u8) (field-get RlCall ambc c)) (len i64 (field-get RlCall ambc_len c)))
    (ptr-put-u8! slot (offsetof AmCodeSlot loaded) 0)
    (let ((rc i64 (c_load_slot app slot ambc len)))
      (if (!= rc 0)
        (progn
          (ptr-put-u8! slot (offsetof AmCodeSlot loaded) 0)
          (field-put! RlWord v
            (ptr-cast (ptr-cast (ptr-add slot (+ (offsetof AmCodeSlot str_arena) (offsetof AmArena used))) c-ptr)
                      (ptr RlWord mut)) 0)))
      (return rc))))

;; Admit the viewport events into the open turn.
(def- admit-viewports ((app (ptr u8 mut)) (count i64) (pair i64)) -> i64
  (let ((rec (ptr u8 mut) (call-leaf recs-of app)) (rc i64 0) (i i64 0))
    (if (!= pair 0)
      (let ((insets (ptr u8 mut) (ptr-add rec (sizeof AmEvRec)))) (return (c_insets_admit app rec insets))))
    (while (and (= rc 0) (< i count))
      (set! rc (c_viewport_admit app rec))
      (set! rec (ptr-add rec (sizeof AmEvRec)))
      (set! i (+ i 1)))
    (return rc)))

;; Begin the turn on the new slot. The effect ids run on.
(def- open-turn ((app (ptr u8 mut))) -> i64
  (c_turn_begin app 1)
  (let ((turn (ptr u8 mut) (ptr-add app (offsetof AmApp turn))))
    (call-leaf put32 turn (offsetof AmTurn staged_code_slot) (- 1 (call-leaf get32 app (offsetof AmApp code_active))))
    (call-leaf put32 turn (offsetof AmTurn staged_code_epoch)
               (+ (call-leaf get32 app (offsetof AmApp committed_code_epoch)) 1))
    (ptr-put-u8! turn (offsetof AmTurn is_reload) 1)
    (call-leaf put32 turn (offsetof AmTurn pending_async_count) 0)
    (return 0)))

;; 1 if the new code has a migrate of its own.
(def- has-migrate ((slot (ptr u8 mut))) -> i64
  (if (= (call-leaf get8 slot (offsetof AmCodeSlot is_aot)) 0)
    (return (if (= (call-leaf get16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader entry_migrate))) 65535) 0 1)))
  (return (if (ptr-null? (call-leaf getp (call-leaf getp slot (offsetof AmCodeSlot aot)) (offsetof AmAotVTable fn_migrate)))
            0 1)))

;; The snapshot is the committed State, still to be encoded, or the tape's checkpoint.
(def- choose-source ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((tape (ptr u8) (field-get RlCall tape c)) (old (ptr u8 mut) (field-get RlCall old c)))
    (if (ptr-null? tape)
      (progn
        (field-put! RlCall desc c (call-leaf getp old (offsetof AmCodeSlot desc)))
        (field-put! RlCall desc_len c (call-leaf get32 old (offsetof AmCodeSlot desc_len)))
        (field-put! RlCall hash c (call-leaf get64 old (offsetof AmCodeSlot schema_hash)))
        (field-put! RlCall amst c (call-leaf getp (field-get RlCall app c) (offsetof AmApp reload_buf)))
        (field-put! RlCall amst_len c 0))
      (progn
        (field-put! RlCall desc c (ptr-add tape (offsetof AmDevTape ckpt_desc)))
        (field-put! RlCall desc_len c (call-leaf get32 tape (offsetof AmDevTape ckpt_desc_len)))
        (field-put! RlCall hash c (call-leaf get64 tape (offsetof AmDevTape ckpt_schema_hash)))
        (field-put! RlCall amst c (ptr-add tape (offsetof AmDevTape ckpt_amst)))
        (field-put! RlCall amst_len c (call-leaf get32 tape (offsetof AmDevTape ckpt_len))))))
  (let ((slot (ptr u8 mut) (field-get RlCall slot c)))
    (field-put! RlCall new_desc c (call-leaf getp slot (offsetof AmCodeSlot desc)))
    (field-put! RlCall new_desc_len c (call-leaf get32 slot (offsetof AmCodeSlot desc_len))))
  (let ((desc (ptr u8) (field-get RlCall desc c)) (new (ptr u8) (field-get RlCall new_desc c)))
    (field-put! RlCall mode c
      (c_mode desc (field-get RlCall desc_len c) new (field-get RlCall new_desc_len c)
              (if (= (field-get RlCall hash c)
                     (call-leaf get64 (field-get RlCall slot c) (offsetof AmCodeSlot schema_hash))) 1 0)
              (field-get RlCall flags c) (call-leaf has-migrate (field-get RlCall slot c)))))
  (return 0))

;; Encode the committed State under the old code's schema into the app's reload buffer.
(def- encode-with ((n4 (slice u8 mut)) (c (ptr RlCall mut) :borrowed)) -> i64
  (if (< (len n4) 4) (return -1))
  (let ((ctx (ptr u8 mut) (call-leaf ctx-of (field-get RlCall app c))) (desc (ptr u8) (field-get RlCall desc c))
        (out (ptr u8 mut) (field-get RlCall heap c)))
    (return (c_encode ctx (field-get RlCall state c) desc (field-get RlCall desc_len c) out
                      (field-get RlCall heap_cap c) n4))))

;; Encode the committed State and keep its size.
(def- encode-state ((c (ptr RlCall mut) :borrowed)) -> i64
  (local-buf n4 4)
  (call-leaf use-old c)
  (let ((app (ptr u8 mut) (field-get RlCall app c)))
    (field-put! RlCall state c (call-leaf get64 app (offsetof AmApp committed_state)))
    (field-put! RlCall heap c (call-leaf getp app (offsetof AmApp reload_buf)))
    (field-put! RlCall heap_cap c (call-leaf get32 app (+ (offsetof AmApp cfg) (offsetof AmSlabConfig reload_amst_bytes)))))
  (let ((rc i64 (call-leaf encode-with n4 c)))
    (field-put! RlCall amst_len c (load-u32 n4 0))
    (return rc)))

;; Finish the turn with the new State: its view, layout and patch.
(def- finish-turn ((c (ptr RlCall mut) :borrowed)) -> i64
  (let* ((app (ptr u8 mut) (field-get RlCall app c)) (patch (ptr u8 mut) (field-get RlCall patch c))
         (measure (ptr u8 mut) (field-get RlCall measure c))
         (full i64 (c_full_reset (field-get RlCall flags c) (call-leaf get8 app (offsetof AmApp has_tree))
                                 (call-leaf get8 app (offsetof AmApp force_full_reset)) (field-get RlCall viewports c)
                                 (field-get RlCall mode c))))
    (ptr-put-u8! (ptr-add app (offsetof AmApp turn)) (offsetof AmTurn want_full_reset) (if (= full 0) 0 1))
    (field-put! RlCall rep_full c (if (= full 0) 0 1))
    (return (c_turn_finish app (field-get RlCall state c) 1 patch measure))))

;; Bring State to the new code: admit the viewport, encode, migrate and replay.
(def- move-state ((c (ptr RlCall mut) :borrowed) (pair i64)) -> i64
  (let ((rc i64 0) (live i64 (if (ptr-null? (field-get RlCall tape c)) 1 0)))
    (call-leaf open-turn (field-get RlCall app c))
    (set! rc (call-leaf admit-viewports (field-get RlCall app c) (field-get RlCall ev_count c) pair))
    (call-leaf choose-source c)
    (if (and (= rc 0) (!= live 0) (!= (field-get RlCall mode c) 3)) (set! rc (call-leaf encode-state c)))
    (if (= rc 0) (set! rc (call-leaf migrate-state c)))
    (if (and (= rc 0) (= live 0)) (set! rc (call-leaf replay c)))
    (return rc)))

;; Refuse a bad call before the idle slot is touched. A failure after that gives the slot and the turn back.
(def- reload ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((rc i64 (c_guard (field-get RlCall app c))) (pair i64 0)
        (active i64 (call-leaf get32 (field-get RlCall app c) (offsetof AmApp code_active))))
    (if (!= rc 0) (return rc))
    (field-put! RlCall old c (call-leaf slot-of (field-get RlCall app c) active))
    (field-put! RlCall slot c (call-leaf slot-of (field-get RlCall app c) (- 1 active)))
    (set! rc (call-leaf admit c))
    (if (!= rc 0) (return rc))
    (field-put! RlCall viewports c (if (= (field-get RlCall amev_len c) 0) 0 1))
    (set! pair (call-leaf plan-viewport c))
    (if (< pair 0) (return pair))
    (set! rc (call-leaf load-module c))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf move-state c pair))
    (if (= rc 0) (set! rc (call-leaf finish-turn c)) (c_turn_rollback (field-get RlCall app c)))
    (if (< rc 0)
      (progn
        (call-leaf drop-strings c)
        (call-leaf clear-trap (field-get RlCall app c))
        (call-leaf use-old c)))
    (return rc)))

;; Enter the app and run one reload. The report's live part is 0 after a failure.
(def- dispatch ((c (ptr RlCall mut) :borrowed)) -> i64
  (let ((rc i64 (c_enter (field-get RlCall app c))))
    (if (!= rc 0) (return rc))
    (if (not (ptr-null? (field-get RlCall patch c)))
      (call-leaf clear (field-get RlCall patch c) (sizeof AmPatchEnvelope)))
    (if (not (ptr-null? (field-get RlCall measure c)))
      (call-leaf clear (field-get RlCall measure c) (sizeof AmMeasureEnvelope)))
    (set! rc (call-leaf reload c))
    (if (< rc 0)
      (progn
        (field-put! RlCall rep_mode c 0)
        (field-put! RlCall rep_kept c 0)
        (field-put! RlCall rep_defaulted c 0)
        (field-put! RlCall rep_full c 0)))
    (c_leave (field-get RlCall app c))
    (return rc)))

;; Copy the report's words from the end of c. at0 is where its live part starts.
(def- put-report ((c (ptr RlCall) :borrowed) (report (ptr u32 mut)) (at0 i64)) -> i64
  (if (= at0 2)
    (progn
      (ptr-put-u32! report 0 (field-get RlCall turns c))
      (ptr-put-u32! report 1 (bit-and (field-get RlCall failed c) 4294967295))))
  (ptr-put-u32! report at0 (field-get RlCall rep_mode c))
  (ptr-put-u32! report (+ at0 1) (field-get RlCall rep_kept c))
  (ptr-put-u32! report (+ at0 2) (field-get RlCall rep_defaulted c))
  (ptr-put-u32! report (+ at0 3) (field-get RlCall rep_full c))
  (return 0))

;; Run one reload for an exported entry. report takes the last `words` of the six report words: 4 are an
;; AmLiveReloadReport and 6 an AmTapeReplayReport.
(def- run ((app (ptr u8 mut)) (ambc (ptr u8)) (ambc_len i64) (vp (ptr u8)) (vp_len i64) (flags i64) (tape (ptr u8))
           (patch (ptr u8 mut)) (measure (ptr u8 mut)) (report (ptr u32 mut)) (words i64)) -> i64
  (alloca-fixed c RlCall
    (field-put! RlCall app c app)
    (field-put! RlCall ambc c ambc)
    (field-put! RlCall ambc_len c ambc_len)
    (field-put! RlCall amev c vp)
    (field-put! RlCall amev_len c vp_len)
    (field-put! RlCall flags c flags)
    (field-put! RlCall tape c tape)
    (field-put! RlCall patch c patch)
    (field-put! RlCall measure c measure)
    (field-put! RlCall failed c -1)
    (field-put! RlCall state c 1)
    (let ((rc i64 (call-leaf dispatch c)))
      (if (not (ptr-null? report)) (call-leaf put-report c report (- words 4)))
      (return rc))))

;; Two flags above the public ones: accept a VIEWPORT and INSETS pair, and reset State whose schema does not fit.
(def- run-live ((app (ptr u8 mut)) (ambc (ptr u8)) (n i64) (vp (ptr u8)) (vp_len i64) (flags i64) (patch (ptr u8 mut))
                (measure (ptr u8 mut)) (report (ptr u32 mut))) -> i64
  (let ((tape (ptr u8) (null-ptr)))
    (return (call-leaf run app ambc n vp vp_len flags tape patch measure report 4))))

;; Reload with a full patch.
(def am_app_hot_reload ((app (ptr u8 mut)) (ambc (ptr u8)) (n usize) (vp (ptr u8)) (vp_len usize) (patch (ptr u8 mut))
                        (measure (ptr u8 mut))) -> isize
  (let ((report (ptr u32 mut) (null-ptr)))
    (return (call-leaf run-live app ambc n vp vp_len 0x40000000 patch measure report))))

;; Reload with a patch against the old tree where State allows it.
(def am_app_hot_reload_diff ((app (ptr u8 mut)) (ambc (ptr u8)) (n usize) (vp (ptr u8)) (vp_len usize)
                             (patch (ptr u8 mut)) (measure (ptr u8 mut))) -> isize
  (let ((report (ptr u32 mut) (null-ptr)))
    (return (call-leaf run-live app ambc n vp vp_len 0xc0000001 patch measure report))))

;; Reload with the public flags and an optional report.
(def am_app_hot_reload_live ((app (ptr u8 mut)) (ambc (ptr u8)) (n usize) (vp (ptr u8)) (vp_len usize) (flags usize)
                             (patch (ptr u8 mut)) (measure (ptr u8 mut)) (report (ptr u32 mut))) -> isize
  (return (call-leaf run-live app ambc n vp vp_len (bit-or 0x40000000 (bit-and flags 0x7fffffff)) patch measure
                     report)))

;; The authenticated entry's reload. It takes neither flag.
(def am_reload_s_plain ((app (ptr u8 mut)) (ambc (ptr u8)) (n i64) (vp (ptr u8)) (vp_len i64) (patch (ptr u8 mut))
                        (measure (ptr u8 mut))) -> i64
  (let ((report (ptr u32 mut) (null-ptr)))
    (return (call-leaf run-live app ambc n vp vp_len 0 patch measure report))))

;; A tape without a checkpoint fails as a null app does.
(def am_dev_tape_replay_reload ((app (ptr u8 mut)) (tape (ptr u8)) (ambc (ptr u8)) (n usize) (flags usize)
                                (patch (ptr u8 mut)) (measure (ptr u8 mut)) (report (ptr u32 mut))) -> isize
  (let ((vp (ptr u8) (null-ptr)) (none (ptr u8 mut) (null-ptr)))
    (if (or (ptr-null? tape) (= (call-leaf get8 tape (offsetof AmDevTape has_ckpt)) 0))
      (return (call-leaf run none ambc n vp 0 0 tape patch measure report 6)))
    (return (call-leaf run app ambc n vp 0 (bit-and flags 0x3fffffff) tape patch measure report 6))))
