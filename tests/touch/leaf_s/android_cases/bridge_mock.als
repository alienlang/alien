;;; Mock JNIEnv and AmApp runtime of the bridge suite. The environment is a block of words in the case
;;; workspace, so the tables of jni_rows.aln arm faults and read counters there: 0 the function table, 1 a pending
;;; exception, 3 local refs deleted, 6 the last ref deleted, 9 calls made while an exception was pending, 10 length
;;; queries and 11 the failing one, 16 and 17 region copies in and out, 18 the publish fault, 20 to 27 the arrays
;;; whose length was asked. The runtime stubs use 28 the
;;; retired app, 29 retirements, 30 to 32 the effect source, length and status, 33 the bound table, 34 the target check
;;; of a delta, 35 to 40 the frees of the words at 41, 47 and 48 direct and AMBS commits, 49 and 50 the committed
;;; view and code epochs, and 51 app commits. An array is the words kind (1 byte, 2 long, 3 char, 4 int),
;;; length, data address, pins, bytes read, bytes written and length queries.

(static-i64 env0 0)
(static-i64 array_count 0)
(static-data known_arrays (array i64 32) (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0))
;; Only descriptors registered by this case are valid array handles; reject arbitrary addresses before dereferencing them.
(def- known-array ((a i64)) -> i64
  (let ((i i64 0))
    (while (< i (static-get array_count))
      (if (= a (table-ref known_arrays i)) (return 1))
      (set! i (+ i 1)))
    (return 0)))
(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- bytes-at ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- rd ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (ptr-load-u64 p z))))
(def- wr ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (ptr-put-u64! p z v) (return 0)))
(def- add ((a i64) (n i64)) -> i64 (return (call-leaf wr a (+ (call-leaf rd a) n))))
(def- byte ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bytes-at a) (return (ptr-load-u8 p z))))
(def- move ((d i64) (s i64) (n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bytes-at d)
    (while (< z n) (ptr-put-u8! p z (call-leaf byte (+ s z))) (set! z (+ z 1)))
    (return 0)))
(def- w32 ((x i64)) -> i64 (return (sar (shl x 32) 32)))
;; Word k of the environment, and the count of calls that ran while an exception was pending.
(def- slot ((e i64) (k i64)) -> i64 (return (+ e (shl k 3))))
(def- enter ((e i64)) -> i64 (return (if (= (call-leaf rd (+ e 8)) 0) 0 (call-leaf add (call-leaf slot e 9) 1))))
;; Count one more event in word k and raise when it is the one that word f names.
(def- count ((e i64) (k i64) (f i64)) -> i64
  (call-leaf add (call-leaf slot e k) 1)
  (if (= (call-leaf rd (call-leaf slot e k)) (call-leaf rd (call-leaf slot e f))) (call-leaf wr (+ e 8) 1))
  (return 0))

(def- m-throw ((e i64) (c i64) (msg i64)) -> i64 (return (call-leaf wr (+ e 8) 1)))
(def- m-check ((e i64)) -> i64 (return (call-leaf rd (+ e 8))))
(def- m-unlocal ((e i64) (o i64)) -> i64
  (call-leaf wr (call-leaf slot e 6) o)
  (return (call-leaf add (call-leaf slot e 3) 1)))
;; A string is NUL-terminated bytes.
(def- m-strlen ((e i64) (s i64)) -> i64
  (let ((n i64 0)) (while (!= (call-leaf byte (+ s n)) 0) (set! n (+ n 1))) (return n)))
(def- m-chars ((e i64) (s i64) (o i64) (n i64) (d i64)) -> i64
  (return (call-leaf move d (+ s (call-leaf w32 o)) (call-leaf w32 n))))
(def- m-length ((e i64) (a i64)) -> i64
  (call-leaf enter e)
  (call-leaf wr (call-leaf slot e (+ 20 (bit-and (call-leaf rd (call-leaf slot e 10)) 7))) a)
  (call-leaf add (+ a 48) 1)
  (call-leaf count e 10 11)
  (return (call-leaf rd (+ a 8))))
;; Reject null/wrong-kind array handles, negative start/count, overflow-prone out-of-bounds ranges, and null buffers when count > 0.
(def- region-ok ((a i64) (want i64) (start i64) (cnt i64) (buf i64)) -> i64
  (if (or (= a 0) (= (call-leaf known-array a) 0)) (return 0))
  (if (or (!= (call-leaf rd a) want) (< start 0) (< cnt 0) (and (> cnt 0) (= buf 0))) (return 0))
  (let ((alen i64 (call-leaf rd (+ a 8))))
    (return (if (or (< alen 0) (> start alen) (> cnt (- alen start))) 0 1))))
;; Copy elements after validation; raise a pending exception on any invalid handle, kind, range or buffer.
(def- get-n ((e i64) (a i64) (o i64) (n i64) (d i64) (z i64) (want i64)) -> i64
  (call-leaf enter e)
  (let ((start i64 (call-leaf w32 o)) (cnt i64 (call-leaf w32 n)))
    (if (= (call-leaf region-ok a want start cnt d) 0) (return (call-leaf wr (+ e 8) 1)))
    (call-leaf add (call-leaf slot e 16) 1)
    (call-leaf add (+ a 32) (* z cnt))
    (return (call-leaf move d (+ (call-leaf rd (+ a 16)) (* z start)) (* z cnt)))))
(def- set-n-body ((e i64) (a i64) (start i64) (cnt i64) (s i64) (z i64)) -> i64
  (call-leaf add (call-leaf slot e 17) 1)
  (call-leaf add (+ a 40) (* z cnt))
  (return (call-leaf move (+ (call-leaf rd (+ a 16)) (* z start)) s (* z cnt))))
(def- set-n ((e i64) (a i64) (o i64) (n i64) (s i64) (z i64) (want i64)) -> i64
  (call-leaf enter e)
  (let ((start i64 (call-leaf w32 o)) (cnt i64 (call-leaf w32 n)))
    (if (= (call-leaf region-ok a want start cnt s) 0) (return (call-leaf wr (+ e 8) 1)))
    (return (call-leaf set-n-body e a start cnt s z))))
(def- m-get-bytes ((e i64) (a i64) (o i64) (n i64) (d i64)) -> i64 (return (call-leaf get-n e a o n d 1 1)))
(def- m-get-longs ((e i64) (a i64) (o i64) (n i64) (d i64)) -> i64 (return (call-leaf get-n e a o n d 8 2)))
(def- m-set-bytes ((e i64) (a i64) (o i64) (n i64) (s i64)) -> i64 (return (call-leaf set-n e a o n s 1 1)))
(def- m-set-longs ((e i64) (a i64) (o i64) (n i64) (s i64)) -> i64 (return (call-leaf set-n e a o n s 8 2)))
;; Validate the int[] region first; publishing a nonzero length raises instead when word 18 is set.
(def- m-publish ((e i64) (a i64) (o i64) (n i64) (s i64)) -> i64
  (call-leaf enter e)
  (let ((start i64 (call-leaf w32 o)) (cnt i64 (call-leaf w32 n)))
    (if (= (call-leaf region-ok a 4 start cnt s) 0) (return (call-leaf wr (+ e 8) 1)))
    (if (and (!= (call-leaf rd (call-leaf slot e 18)) 0) (> cnt 0) (!= (call-leaf byte s) 0)) (return (call-leaf wr (+ e 8) 1)))
    (return (call-leaf set-n-body e a start cnt s 4))))
;; Dispatch one region operation from jni_rows.aln: 0 get-bytes, 1 set-bytes, 2 get-longs, 3 set-longs, 4 publish.
(def- region_op ((m (slice u8 mut)) (base i64) (op i64) (e i64) (a i64) (o i64) (n i64) (p i64)) -> i64
  (cond
    ((= op 0) (return (call-leaf m-get-bytes e a o n p)))
    ((= op 1) (return (call-leaf m-set-bytes e a o n p)))
    ((= op 2) (return (call-leaf m-get-longs e a o n p)))
    ((= op 3) (return (call-leaf m-set-longs e a o n p)))
    (t (return (call-leaf m-publish e a o n p)))))
;; The one fresh byte[] is the array at word 100, for 0 or 2 bytes.
(def- m-new-bytes ((e i64) (n i64)) -> i64
  (call-leaf enter e)
  (return (if (= (bit-and n 0xfffffffd) 0) (call-leaf slot e 100) 0)))

;; A class lookup always resolves (no row drives the throw path, but the bridge must never
;; call a null slot).
(def- m-findclass ((e i64) (s i64)) -> i64 (call-leaf enter e) (return 1))

;; The bridge uses only these members of struct JNINativeInterface_ at their real slot
;; numbers (6, 14, 23, 164, 168, 171, 176, 200, 204, 208, 211, 212, 221, 228); every other
;; slot stays null.
(const-ptr-table members15 ((leaf-addr m-findclass) (leaf-addr m-throw) (leaf-addr m-unlocal)
  (leaf-addr m-strlen) (leaf-addr m-length) (leaf-addr m-new-bytes) (leaf-addr m-get-bytes)
  (leaf-addr m-get-longs) (leaf-addr m-set-bytes) (leaf-addr m-publish) (leaf-addr m-set-longs)
  (leaf-addr m-chars) (leaf-addr m-check)))
(def- mock ((m (slice u8 mut)) (base i64) (e i64)) -> i64
  (static-set! env0 e)
  (static-set! array_count 0)
  (slice-memset! m (- e base) 0 4096)
  (put-u64! m (- e base) (+ e 1024))
  (put-u64! m (+ (- e base) (+ 1024 48)) (table-ref members15 0))
  (put-u64! m (+ (- e base) (+ 1024 112)) (table-ref members15 1))
  (put-u64! m (+ (- e base) (+ 1024 184)) (table-ref members15 2))
  (put-u64! m (+ (- e base) (+ 1024 1312)) (table-ref members15 3))
  (put-u64! m (+ (- e base) (+ 1024 1344)) (table-ref members15 3))
  (put-u64! m (+ (- e base) (+ 1024 1368)) (table-ref members15 4))
  (put-u64! m (+ (- e base) (+ 1024 1408)) (table-ref members15 5))
  (put-u64! m (+ (- e base) (+ 1024 1600)) (table-ref members15 6))
  (put-u64! m (+ (- e base) (+ 1024 1632)) (table-ref members15 7))
  (put-u64! m (+ (- e base) (+ 1024 1664)) (table-ref members15 8))
  (put-u64! m (+ (- e base) (+ 1024 1688)) (table-ref members15 9))
  (put-u64! m (+ (- e base) (+ 1024 1696)) (table-ref members15 10))
  (put-u64! m (+ (- e base) (+ 1024 1768)) (table-ref members15 11))
  (put-u64! m (+ (- e base) (+ 1024 1824)) (table-ref members15 12))
  (return 0))

;; Describe an array, or clear its counters.
(def- array ((m (slice u8 mut)) (base i64) (a i64) (kind i64) (n i64) (data i64)) -> i64
  (if (= (call-leaf known-array a) 0)
    (progn
      (if (= (static-get array_count) 32) (call-leaf heap_abort))
      (table-set! known_arrays (static-get array_count) a)
      (static-set! array_count (+ (static-get array_count) 1))))
  (slice-memset! m (- a base) 0 56)
  (put-u64! m (- a base) kind)
  (put-u64! m (+ (- a base) 8) n)
  (put-u64! m (+ (- a base) 16) data)
  (return 0))
(def- clear ((m (slice u8 mut)) (base i64) (a i64)) -> i64 (slice-memset! m (+ (- a base) 24) 0 32) (return 0))

;; Runtime calls of the Typed Alien-S JNI bridge. Count each slot-owned block before passing it on to the real allocator.
(def tracked_free ((p i64)) -> i64
  (let ((i i64 0) (e i64 (static-get env0)))
    (while (and (!= p 0) (< i 6))
      (let ((s i64 (call-leaf slot e (+ 41 i))))
        (if (= p (call-leaf rd s))
          (progn (call-leaf wr s 0) (call-leaf add (call-leaf slot e (+ 35 i)) 1))))
      (set! i (+ i 1)))
    (call-leaf heap_free p)
    (return 0)))
(def am_app_destroy ((app i64)) -> i64
  (call-leaf wr (call-leaf slot (static-get env0) 28) app)
  (return (call-leaf add (call-leaf slot (static-get env0) 29) 1)))
(def am_app_read_effects ((app i64) (buf i64) (n i64)) -> i64
  (call-leaf wr buf (call-leaf rd (call-leaf slot (static-get env0) 30)))
  (call-leaf move n (call-leaf slot (static-get env0) 31) 4)
  (return (call-leaf rd (call-leaf slot (static-get env0) 32))))
(def am_app_register_aot ((app i64) (vt i64)) -> i64
  (call-leaf wr (call-leaf slot (static-get env0) 33) vt)
  (return (if (or (= app 0) (= vt 0)) -1 0)))
(def am_bc_rebuild_delta ((b i64) (bn i64) (d i64) (dn i64) (out i64) (cap i64) (on i64) (check i64)) -> i64
  (call-leaf wr (call-leaf slot (static-get env0) 34) (bit-and check 255))
  (if (or (= b 0) (= d 0) (!= bn 2) (!= dn 2) (< cap 2)) (return -1))
  (call-leaf move out b 2)
  (return (call-leaf wr on 2)))

;; Mostly link-only engine stubs, apart from the counters and epochs above. for the Typed Alien-S bridge objects. No row calls them (the rows
;; drive slots, copies, receipts, deltas, effects, destroy and the AOT registry only); they
;; exist so the atomic bridge objects link without the engine. Each ignores its arguments.
(def am_app_abort ((aa i64) (tok i64) (rr i64)) -> i64 (return 0))
(def am_app_committed_code_epoch ((aa i64)) -> i64 (return (call-leaf rd (call-leaf slot (static-get env0) 50))))
(def am_app_committed_view_epoch ((aa i64)) -> i64 (return (call-leaf rd (call-leaf slot (static-get env0) 49))))
(def am_app_ack_effects ((aa i64)) -> i64 (return 0))
(def am_app_commit ((aa i64) (tok i64)) -> i64 (call-leaf add (call-leaf slot (static-get env0) 51) 1) (return 0))
(def am_app_committed_frame_seq ((aa i64)) -> i64 (return 0))
(def am_app_create ((mask i64)) -> i64 (return 0))
(def am_app_create_with_config ((mask i64) (cfg i64)) -> i64 (return 0))
(def am_app_create_with_config_profile ((prof i64) (mask i64) (cfg i64)) -> i64 (return 0))
(def am_app_emit_recovery_reset ((aa i64) (pp i64)) -> i64 (return 0))
(def am_app_profile ((aa i64)) -> i64 (return 0))
(def am_app_provide_measures ((aa i64) (tok i64) (bb i64) (nn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_step ((aa i64) (bb i64) (nn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_load_bytecode ((aa i64) (bb i64) (nn i64)) -> i64 (return 0))
(def am_app_hot_reload ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_hot_reload_diff ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i64 (return 0))
(def am_app_hot_reload_live ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i64 (return 0))
(def am_dev_tape_checkpoint ((tt i64) (aa i64)) -> i64 (return 0))
(def am_dev_tape_init ((tt i64)) -> i64 (return 0))
(def am_dev_tape_replay_reload ((aa i64) (tt i64) (bb i64) (nn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i64 (return 0))
(def am_dev_tape_record ((tt i64) (ev i64) (nn i64)) -> i64 (return 0))
(def am_ambs_gate_init ((gg i64) (dd i64) (cc i64)) -> i64 (return 0))
(def am_ambs_gate_admit_direct ((gg i64) (bb i64) (nn i64) (ee i64) (ss i64)) -> i64 (return 0))
(def am_ambs_gate_commit_direct ((gg i64) (ee i64) (ss i64)) -> i64 (call-leaf add (call-leaf slot (static-get env0) 47) 1) (return 0))
(def am_ambs_gate_commit_ambs ((gg i64) (ee i64) (ss i64)) -> i64 (call-leaf add (call-leaf slot (static-get env0) 48) 1) (return 0))
(def am_ambs_gate_feed_chunk ((gg i64) (cc i64) (nn i64) (bp i64) (bl i64) (ee i64) (ss i64)) -> i64 (return 0))
(def am_ambs_reader_is_complete ((rr i64)) -> i64 (return 0))
(def am_ambs_gate_abort_inflight ((gg i64)) -> i64 (return 0))
(def am_ambs_gate_storage ((gg i64) (dd i64) (cc i64) (op i64)) -> i64 (return (cond ((= op 0) 72) ((= op 3) 28) (t 0))))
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
(def am_varlist_init ((vv i64) (hh i64) (bb i64) (cc i64) (nn i64) (ih i64) (dh i64)) -> i64 (return 0))
(def am_varlist_set_height_anchored ((vv i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64) (dd i64) (ns i64)) -> i64 (return 0))
(def am_varlist_window_checked ((vv i64) (sy i64) (vh i64) (ov i64) (ww i64)) -> i64 (return 0))
