;;; ext/touch/ios/am_ios_host.als -- C ABI of the AlienTouch iOS host (am_ios_reconciler.h), without a runtime or a GC.
;;;
;;; am_ios_s_run (lib/touch/am_ios_leaf_s.aln) owns the trees, patches, turns and events, and returns one request at a time.
;;; `answer` serves it through an AMUIKitOps callback, an am_app_* call or realloc. am_ios_leaf_s.aln lists the host words
;;; `w`, the frame words `f` and the requests by number.
;;; This object serves every build. am_ios_host_dev.als adds the reload and tape calls of the dev build through the
;;; am_ios_host_*_via functions, so a release link has no reference to them. Compile both with --allow-extern-c.
;;;
;;; Exports have the C types of the header. A C bool, int16_t, uint8_t or uint16_t is an i32 or u32, because a leaf has no narrower
;;; type, so those exports drop the undefined bits themselves. C addresses that only pass through are i64.

;; AMUIKitOps, in slot order. bind_event and the slots after it, and measure_text, may be NULL. Every slot but
;; bind_tap, measure_text, bind_event and scroll_to takes the same six words: view-call serves them through one call
;; (see below), so they share one type here. The order and count still match am_ios_reconciler.h.
(struct-layout Ops
  (reset_all (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (create_view (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (destroy_view (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (set_root (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (insert_child (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (remove_child (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (move_child (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (set_frame (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (set_prop_i32 (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (set_prop_str (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (unset_prop (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (bind_tap (c-fn ((ctx i64) (id u32) (hd u32) (ep u32)) -> i32))
  (measure_text
    (c-fn ((ctx i64) (font u16) (weight u16) (size i32) (max_w i32) (lines u16) (s i64) (len u16) (out_w i64) (out_h i64)) -> i32))
  (bind_event (c-fn ((ctx i64) (id u32) (ev u8) (hd u32) (ep u32) (inc u64) (gen u32) (jump u32)) -> i32))
  (present_stack (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (list_window (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32))
  (scroll_to (c-fn ((ctx i64) (id u32) (y i64) (jump u32) (inc u64) (restore u8)) -> i32)))

;; AmAmbsHostGate: the buffer and its size are there twice, in the stream reader and in the gate.
(struct-layout Gate (reader_dst c-ptr) (reader_cap u32) (reader (array u8 28)) (dst c-ptr) (dst_cap u32) (rest (array u8 20)))
;; AmVarList. Both arrays belong to the host.
(struct-layout VarList (heights c-ptr) (bit c-ptr) (cap u32) (count u32))

;; AmIosHost, opaque to C. sdk/sim_host.aln reads `ops` at byte 592, and am_ios_host_dev.als the fields up to `tape`.
;; `words`, `env`, `measure`, `size`, `link`, `admitted`, `frames` and `links` name the first element of an array:
;; - words: the 144 words of am_ios_s_run
;; - env, measure: the AmPatchEnvelope and AmMeasureEnvelope of the current run
;; - size: the out arguments of measure_text; link: the arguments of am_ios_s_dl_op
;; - admitted: view epoch and sequence of a patch that the gate let in
;; - frames: two run frames of 152 words; links: the deep-link queue of am_ios_s_dl_op
(struct-layout Host
  (words u32) (words_ (array u32 143))
  (app c-ptr) (profile u32) (gated u32) (ops Ops) (owner c-ptr) (tape c-ptr)
  (record (c-fn ((tape i64) (b i64) (n i64)) -> i64))
  (ctx c-ptr) (gate_buf c-ptr) (gate Gate) (list VarList) (next VarList)
  (env i64) (env_ (array i64 8)) (measure i64) (measure_ (array i64 3)) (size i32) (size_ i32) (link i64) (link_ (array i64 3)) (admitted u32) (admitted_ u32)
  (frames i64) (frames_ (array i64 303)) (links u8) (links_ (array u8 32895)))

(extern-c c-calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-c c-realloc "realloc" ((p i64) (n u64)) -> c-ptr)
(extern-c c-free "free" ((p i64)) -> void)
(extern-c c-self "pthread_self" () -> c-ptr)
(extern-c c-memset "memset" ((p i64) (v i32) (n u64)) -> c-ptr)
(extern-c c-memcpy "memcpy" ((dst i64) (src i64) (n u64)) -> c-ptr)

(extern-c s-run "am_ios_s_run" ((w i64) (f i64)) -> i64)
(extern-c s-misc "am_ios_s_validate_misc" ((b i64) (n i64) (x i64) (y i64) (z i64) (mode i64)) -> i64)
(extern-c s-uri "am_ios_s_valid_uri" ((b i64) (n i64) (mode i64)) -> i64)
(extern-c s-links "am_ios_s_dl_op" ((fifo i64) (size i64) (r i64) (n i64) (meta i64) (mode i64)) -> i64)
(extern-c s-scroll "am_ios_s_scroll_state" ((w i64) (id i64) (out (ptr i64 mut))) -> i64)

(extern-c app-create "am_app_create" ((mask u32)) -> c-ptr)
(extern-c app-create-with "am_app_create_with_config_profile" ((profile u32) (mask u32) (cfg i64)) -> c-ptr)
(extern-c slab-valid "am_slab_config_valid" ((cfg i64)) -> u8)
(extern-c app-destroy "am_app_destroy" ((app i64)) -> void)
(extern-c app-load "am_app_load_bytecode" ((app i64) (b i64) (n u64)) -> i32)
(extern-c app-bind "am_app_register_aot" ((app i64) (vt i64)) -> i32)
(extern-c app-step "am_app_step" ((app i64) (b i64) (n u64) (pe i64) (me i64)) -> i32)
(extern-c app-measures "am_app_provide_measures" ((app i64) (token i64) (b i64) (n u64) (pe i64) (me i64)) -> i32)
(extern-c app-commit "am_app_commit" ((app i64) (token i64)) -> i32)
(extern-c app-abort "am_app_abort" ((app i64) (token i64) (why i32)) -> i32)
(extern-c app-view "am_app_committed_view_epoch" ((app i64)) -> u32)
(extern-c app-code "am_app_committed_code_epoch" ((app i64)) -> u32)
(extern-c app-frame "am_app_committed_frame_seq" ((app i64)) -> u32)
(extern-c app-effects "am_app_read_effects" ((app i64) (b i64) (n i64)) -> i32)
(extern-c app-ack "am_app_ack_effects" ((app i64)) -> i32)
(extern-c bp-header "am_ambp_parse_header" ((b i64) (n u64) (flags i64) (epoch i64) (seq i64) (ops i64)) -> i32)
(extern-c bp-next "am_ambp_next_op_profile" ((profile u32) (b i64) (n u64) (pos i64) (op i64)) -> i32)

(extern-c gate-init "am_ambs_gate_init" ((g i64) (dst i64) (cap u32)) -> i32)
(extern-c gate-admit "am_ambs_gate_admit_direct" ((g i64) (b i64) (n u64) (epoch i64) (seq i64)) -> i32)
(extern-c gate-feed "am_ambs_gate_feed_chunk" ((g i64) (b i64) (n u32) (out i64) (len i64) (epoch i64) (seq i64)) -> i32)
(extern-c gate-drop "am_ambs_gate_abort_inflight" ((g i64)) -> void)
(extern-c gate-commit "am_ambs_gate_commit_direct" ((g i64) (epoch u32) (seq u32)) -> i32)
(extern-c gate-commit-stream "am_ambs_gate_commit_ambs" ((g i64) (epoch u32) (seq u32)) -> i32)

(extern-c vl-init "am_varlist_init" ((vl i64) (heights i64) (bit i64) (cap u32) (count u32) (init i64) (h i32)) -> i32)
(extern-c vl-height "am_varlist_set_height_anchored"
  ((vl i64) (idx u32) (h i32) (anchor u32) (y i64) (vh i64) (delta i64) (out i64)) -> i32)
(extern-c vl-window "am_varlist_window_checked" ((vl i64) (y i64) (vh i64) (over u32) (out i64)) -> i32)
(extern-c sticky "am_prim_sticky_header" ((xs i64) (n u64) (y i64) (out i64)) -> u8)

;; ---- C arguments and host state ----

;; The low bits of a word as C's uint32_t, int32_t, uint16_t and bool.
(def- as-u32 ((v i64)) -> i64 (return (bit-and v 4294967295)))
(def- as-i32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- as-u16 ((v i64)) -> i64 (return (bit-and v 65535)))
(def- as-bool ((v i64)) -> i64 (return (if (= (bit-and v 255) 0) 0 1)))
;; An address as a word, and back.
(def- addr ((p c-ptr)) -> i64 (return p))
(def- as-ptr ((v i64)) -> c-ptr (return v))

(def- host ((h c-ptr)) -> (ptr Host mut) (return (ptr-cast h (ptr Host mut))))
(def- words ((h c-ptr)) -> (ptr u32 mut) (return (ptr-field Host words (call-leaf host h))))
(def- word ((h c-ptr) (i i64)) -> i64 (return (ptr-load-u32 (call-leaf words h) i)))
(def- set-word ((h c-ptr) (i i64) (v i64)) -> i64 (ptr-put-u32! (call-leaf words h) i v) (return 0))
(def- app-of ((h c-ptr)) -> c-ptr (return (field-get Host app (call-leaf host h))))
(def- ops-of ((h c-ptr)) -> (ptr Ops mut) (return (ptr-field Host ops (call-leaf host h))))
(def- gate-of ((h c-ptr)) -> i64 (return (ptr-addr (ptr-field Host gate (call-leaf host h)))))
(def- env-of ((h c-ptr)) -> (ptr i64 mut) (return (ptr-field Host env (call-leaf host h))))
(def- measure-of ((h c-ptr)) -> i64 (return (ptr-addr (ptr-field Host measure (call-leaf host h)))))

;; 0 on the thread that made the host, -1 for a NULL host and AM_ERR_WRONG_THREAD elsewhere.
(def- owner-status ((h c-ptr)) -> i64
  (if (= h 0) (return -1))
  (return (if (= (field-get Host owner (call-leaf host h)) (c-self)) 0 -20)))
;; The status of a call that needs an idle host: also -1 for invalid arguments, then AM_ERR_BUSY.
(def- ready ((h c-ptr) (valid i64)) -> i64
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (if (= valid 0) (return -1))
    (return (if (= (call-leaf word h 86) 0) 0 -21))))
;; Host word i on the owner thread, or 0.
(def- owned-word ((h c-ptr) (i i64)) -> i64
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (return (call-leaf word h i)))

;; ---- Requests of am_ios_s_run ----

;; bind_event, or bind_tap from a host without it.
(def- view-bind ((h c-ptr) (c i64) (f (ptr i64 mut))) -> i64
  (let* ((o (ptr Ops mut) (call-leaf ops-of h)) (id i64 (bit-and (ptr-load-i64 f 1) 4294967295))
         (hd i64 (bit-and (ptr-load-i64 f 3) 4294967295)) (ep i64 (bit-and (ptr-load-i64 f 4) 4294967295))
         (ev (c-fn ((ctx i64) (id u32) (ev u8) (hd u32) (ep u32) (inc u64) (gen u32) (jump u32)) -> i32) (field-get Ops bind_event o)))
    (if (ptr-null? ev) (return (call-fn-ptr (field-get Ops bind_tap o) c id hd ep)))
    (return (call-fn-ptr ev c id (ptr-load-i64 f 2) hd ep (ptr-load-i64 f 5)
              (bit-and (ptr-load-i64 f 6) 4294967295) (bit-and (ptr-load-i64 f 7) 4294967295)))))
;; Measure one text. The size replaces the first two arguments.
(def- view-measure ((h c-ptr) (c i64) (f (ptr i64 mut))) -> i64
  (let ((o (ptr Ops mut) (call-leaf ops-of h)) (size (ptr i32 mut) (ptr-field Host size (call-leaf host h))))
    (ptr-put-i32! size 0 0) (ptr-put-i32! size 1 0)
    (let ((rc i64 (call-fn-ptr (field-get Ops measure_text o) c (ptr-load-i64 f 1) (ptr-load-i64 f 2)
                    (sar (shl (ptr-load-i64 f 3) 32) 32) (sar (shl (ptr-load-i64 f 4) 32) 32)
                    (ptr-load-i64 f 5) (ptr-load-i64 f 6) (ptr-load-i64 f 7) (ptr-addr size) (+ (ptr-addr size) 4))))
      (ptr-put-i64! f 1 (ptr-load-i32 size 0)) (ptr-put-i64! f 2 (ptr-load-i32 size 1))
      (return rc))))
;; Requests 1..17: the AM_BP_* view callbacks, reset_all (16) and measure_text (17). One indirect call serves every slot
;; but bind_event/bind_tap (11), scroll_to (14) and measure_text (17): slots that take fewer words ignore the rest, and
;; the narrow slots mask their words first (prop for 8..10, len for 9, depth for 3), so the callee observes exactly the
;; low bits that the per-slot calls passed. The compiler truncates an i64 to a u8/u16 parameter with no trap, and the
;; masks truncate the same way; u32/i32 slots pass through since their callees read Wn alone. The masks pin the native
;; caller-extended ABI (Apple ARM64 and Clang x86-64 pass u8/u16 zero-extended to 32 bits, and the callee may read the
;; full Wn) for every frame content, although am_ios_s_run writes those words in range already. Native targets only: no
;; Wasm/CFI/arm64e scope. scroll_to keeps its own call because its restore flag is a bool of its word, not the word itself.
(def- view-call ((h c-ptr) (f (ptr i64 mut)) (k i64)) -> i64
  (let ((c i64 (field-get Host ctx (call-leaf host h))))
    (if (= k 11) (return (call-leaf view-bind h c f)))
    (if (= k 17) (return (call-leaf view-measure h c f)))
    ;; Constant frame slots keep the checked reads in this leaf, rather than calling a checked reader for every argument.
    (let* ((o (ptr Ops mut) (call-leaf ops-of h))
           (a0 i64 (ptr-load-i64 f 1)) (a1 i64 (ptr-load-i64 f 2)) (a2 i64 (ptr-load-i64 f 3))
           (a3 i64 (ptr-load-i64 f 4)) (a4 i64 (ptr-load-i64 f 5))
           (slot (c-fn ((ctx i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i32) (field-get Ops reset_all o)))
      (cond
        ((= k 12) (set! slot (field-get Ops set_frame o)))
        ((= k 1) (set! slot (field-get Ops create_view o)))
        ((= k 7) (set! slot (field-get Ops insert_child o)))
        ((= k 8) (progn (set! slot (field-get Ops set_prop_i32 o)) (set! a1 (bit-and a1 65535))))
        ((= k 9) (progn (set! slot (field-get Ops set_prop_str o)) (set! a1 (bit-and a1 65535)) (set! a3 (bit-and a3 65535))))
        ((= k 2) (set! slot (field-get Ops set_root o)))
        ((= k 3) (progn (set! slot (field-get Ops present_stack o)) (set! a1 (bit-and a1 255))))
        ((= k 4) (set! slot (field-get Ops remove_child o)))
        ((= k 5) (set! slot (field-get Ops destroy_view o)))
        ((= k 6) (set! slot (field-get Ops move_child o)))
        ((= k 10) (progn (set! slot (field-get Ops unset_prop o)) (set! a1 (bit-and a1 65535))))
        ((= k 13) (set! slot (field-get Ops list_window o))))
      (if (= k 14)
        (return (call-fn-ptr (field-get Ops scroll_to o) c (bit-and a0 4294967295) a1 (bit-and a2 4294967295) a3
                  (if (= (ptr-load-i64 f 5) 0) 0 1))))
      (return (call-fn-ptr slot c a0 a1 a2 a3 a4)))))

;; Decode ops a[0]..a[3] of the patch a[4] into the array a[5]. a[1] is the position, which each decode advances. Decode only
;; a little ahead of the tree ops, so a rejected patch costs no more than that: the first op of a batch may have any size,
;; and the others must end within 2048 bytes of its start.
(def- decode-batch ((profile i64) (f (ptr i64 mut))) -> i64
  (let* ((i i64 (ptr-load-i64 f 1)) (n i64 (ptr-load-i64 f 4)) (end i64 (ptr-load-i64 f 3)) (near i64 (+ (ptr-load-i64 f 2) 2048))
         (rc i64 0))
    (if (> near end) (set! near end))
    (while (< i n)
      (set! rc (bp-next profile (ptr-load-i64 f 5) end (+ (ptr-addr f) 16) (+ (ptr-load-i64 f 6) (* i 136))))
      (if (!= rc 0) (break))
      (set! i (+ i 1)) (set! end near))
    (ptr-put-i64! f 1 i)
    (return rc)))
;; Parse a patch header. It returns flags, view epoch, sequence, op count, and the committed epoch and sequence of the app.
(def- read-header ((h c-ptr) (f (ptr i64 mut))) -> i64
  (let ((b i64 (ptr-load-i64 f 1)) (n i64 (ptr-load-i64 f 2)) (at i64 (+ (ptr-addr f) 8)))
    (ptr-put-i64! f 1 0) (ptr-put-i64! f 2 0) (ptr-put-i64! f 3 0) (ptr-put-i64! f 4 0)
    (let ((rc i64 (bp-header b n at (+ at 8) (+ at 16) (+ at 24))))
      (ptr-put-i64! f 5 (app-view (call-leaf app-of h))) (ptr-put-i64! f 6 (app-frame (call-leaf app-of h)))
      (return rc))))
;; Resize or free C memory: the new address, or 0.
(def- resize ((p i64) (n i64)) -> i64
  (if (= n 0) (progn (c-free p) (return 0)))
  (return (c-realloc p n)))
;; Append the event to the dev tape. Recording stops when it does not fit. Only a tape that started asks for this.
(def- record ((h c-ptr) (b i64) (n i64)) -> i64
  (let ((p (ptr Host mut) (call-leaf host h)))
    (return (call-leaf set-word h 90 (if (= (call-fn-ptr (field-get Host record p) (field-get Host tape p) b n) 0) 1 0)))))
;; Serve request k of frame f.
(def- answer ((h c-ptr) (f (ptr i64 mut)) (k i64)) -> i64
  (let ((app i64 (call-leaf app-of h)) (a i64 (ptr-load-i64 f 1)) (b i64 (ptr-load-i64 f 2))
        (pe i64 (ptr-load-i64 f 28)) (me i64 (ptr-load-i64 f 29)))
    (return
      (cond
        ((< k 18) (call-leaf view-call h f k))
        ((= k 19) (call-leaf resize a b))
        ((= k 20) (call-leaf read-header h f))
        ((= k 21) (call-leaf decode-batch (field-get Host profile (call-leaf host h)) f))
        ((= k 22) (app-commit app a))
        ((= k 23) (app-abort app a (sar (shl b 32) 32)))
        ((= k 24) (app-measures app a b (ptr-load-i64 f 3) pe me))
        ((= k 25) (app-step app a b pe me))
        (t (call-leaf record h a b))))))

;; ---- Runs ----

;; A zeroed frame that starts in `state`. A callback can start a second run while the host is busy. That run ends with
;; AM_ERR_BUSY before it calls back, so two frames are enough, and it leaves the envelopes of the first run alone.
(def- begin ((h c-ptr) (state i64)) -> (ptr i64 mut)
  (let ((f (ptr i64 mut) (ptr-add (ptr-field Host frames (call-leaf host h)) (if (= (call-leaf word h 86) 0) 0 152))))
    (c-memset (ptr-addr f) 0 1216)
    (ptr-put-i64! f 10 state) (ptr-put-i64! f 28 (ptr-addr (call-leaf env-of h))) (ptr-put-i64! f 29 (call-leaf measure-of h))
    (return f)))
;; Begin a turn, whose first core call fills empty envelopes.
(def- begin-turn ((h c-ptr) (state i64)) -> (ptr i64 mut)
  (if (= (call-leaf word h 86) 0)
    (progn (c-memset (ptr-addr (call-leaf env-of h)) 0 72) (c-memset (call-leaf measure-of h) 0 32)))
  (return (call-leaf begin h state)))
;; Serve requests until the run is done: its C status.
(def- run-steps ((h c-ptr) (f (ptr i64 mut))) -> i64
  (let ((k i64 (s-run h (ptr-addr f))))
    (while (!= k 32)
      (ptr-put-i64! f 0 (call-leaf answer h f k))
      (set! k (s-run h (ptr-addr f))))
    (return (call-leaf as-i32 (ptr-load-i64 f 0)))))
(def- destroy-now ((h c-ptr)) -> i64
  (let ((p (ptr Host mut) (call-leaf host h)) (rc i64 (call-leaf run-steps h (call-leaf begin h 88))))
    (let ((l (ptr VarList mut) (ptr-field Host list p)))
      (c-free (field-get Host gate_buf p)) (c-free (field-get VarList heights l)) (c-free (field-get VarList bit l))
      (c-free (field-get Host tape p)))
    (app-destroy (call-leaf app-of h))
    (c-free h)
    (return rc)))
;; A callback may destroy the host. That waits until the outermost run ends.
(def- settle ((h c-ptr) (rc i64)) -> i64
  (if (and (!= (call-leaf word h 89) 0) (= (call-leaf word h 86) 0)) (call-leaf destroy-now h))
  (return rc))
(def- finish ((h c-ptr) (f (ptr i64 mut))) -> i64 (return (call-leaf settle h (call-leaf run-steps h f))))

;; ---- Create and destroy ----

;; Bit masks of the event kinds 0..18 that a profile admits, and that it binds on view kind `view`: am_profile_event_admitted
;; and am_profile_event_bindable of am_protocol.h.
(def- admits ((profile i64)) -> i64 (return (cond ((= profile 0) 1022) ((= profile 1) 31742) (t 523262))))
(def- binds ((profile i64) (view i64)) -> i64
  (return
    (cond
      ((= profile 0) (if (< view 12) 124 0))
      ((= profile 1) (if (< view 12) 6268 0))
      (t (if (= view 12) 497788 235644)))))
;; Bit `bit` when the optional callback is there.
(def- opt ((f i64) (bit i64)) -> i64 (return (if (= f 0) 0 bit)))
(def- opt-mask ((ops i64)) -> i64
  (let ((p (ptr i64) (ptr-cast (call-leaf as-ptr ops) (ptr i64))))
    (return (+ (+ (+ (+ (call-leaf opt (ptr-load-i64 p 13) 1) (call-leaf opt (ptr-load-i64 p 15) 2)) (call-leaf opt (ptr-load-i64 p 16) 4))
                  (call-leaf opt (ptr-load-i64 p 14) 8)) (call-leaf opt (ptr-load-i64 p 12) 16)))))
;; Whether `ops` has every callback that is not optional.
(def- ops-valid ((ops c-ptr)) -> i64
  (if (= ops 0) (return 0))
  (return (if (= (s-misc ops 136 0 0 0 0) 0) 0 1)))
;; A host over a new app, which gets the config `cfg`, or AM_SLAB_MAX when that is 0.
(def- make-host ((profile i64) (mask i64) (ops c-ptr) (ctx c-ptr) (cfg i64)) -> c-ptr
  (let ((h c-ptr (c-calloc 1 (sizeof Host))) (app c-ptr (null-ptr)) (view i64 0))
    (if (= h 0) (return 0))
    (set! app (if (= cfg 0) (app-create mask) (app-create-with profile mask cfg)))
    (if (= app 0) (progn (c-free h) (return 0)))
    (let ((p (ptr Host mut) (call-leaf host h)))
      (field-put! Host app p app) (field-put! Host owner p (c-self)) (field-put! Host ctx p ctx) (field-put! Host profile p profile)
      (c-memcpy (ptr-addr (ptr-field Host ops p)) ops 136))
    (ptr-put-u32! (call-leaf words h) 82 1) (ptr-put-u32! (call-leaf words h) 83 16)
    (ptr-put-u32! (call-leaf words h) 91 (call-leaf opt-mask ops)) (ptr-put-u32! (call-leaf words h) 92 (call-leaf admits profile))
    (while (< view 13)
      (ptr-put-u32! (call-leaf words h) (+ 124 view) (call-leaf binds profile view))
      (set! view (+ view 1)))
    (return h)))

(def am_ios_host_create ((mask u32) (ops c-ptr) (ctx c-ptr)) -> c-ptr
  (if (= (call-leaf ops-valid ops) 0) (return 0))
  (return (call-leaf make-host 0 mask ops ctx 0)))
(def am_ios_host_create_with_config_profile ((profile u32) (mask u32) (ops c-ptr) (ctx c-ptr) (cfg c-ptr)) -> c-ptr
  (if (or (> profile 2) (= (call-leaf ops-valid ops) 0) (= cfg 0)) (return 0))
  (if (= (slab-valid cfg) 0) (return 0))
  (return (call-leaf make-host profile mask ops ctx cfg)))
(def am_ios_host_create_with_config ((mask u32) (ops c-ptr) (ctx c-ptr) (cfg c-ptr)) -> c-ptr
  (return (call-leaf am_ios_host_create_with_config_profile 0 mask ops ctx cfg)))
(def am_ios_host_profile ((h c-ptr)) -> u32
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (return (field-get Host profile (call-leaf host h))))
(def am_ios_host_destroy ((h c-ptr)) -> void
  (if (!= (call-leaf owner-status h) 0) (return))
  (ptr-put-u32! (call-leaf words h) 89 1)
  (call-leaf settle h 0))
;; Load code through `core`, am_app_load_bytecode for the public call.
(def am_ios_host_load_via ((h c-ptr) (core (c-fn ((app i64) (b i64) (n i64)) -> i64)) (b c-ptr) (n i64)) -> i64
  (let ((rc i64 (call-leaf ready h (if (or (= b 0) (= n 0)) 0 1))))
    (if (!= rc 0) (return rc))
    (return (call-fn-ptr core (call-leaf app-of h) b n))))
(def- load-core ((app i64) (b i64) (n i64)) -> i64 (return (app-load app b n)))
(def am_ios_host_load_bytecode ((h c-ptr) (b c-ptr) (n usize)) -> i32
  (return (call-leaf am_ios_host_load_via h (leaf-addr load-core) b n)))
(def am_ios_host_register_aot ((h c-ptr) (vt c-ptr)) -> i32
  (let ((rc i64 (call-leaf ready h (if (= vt 0) 0 1))))
    (if (!= rc 0) (return rc))
    (return (app-bind (call-leaf app-of h) vt))))

;; ---- Patches ----

;; Start the AMBS gate, and give it a buffer once a stream needs one.
(def- open-gate ((h c-ptr) (need_buf i64)) -> i64
  (let* ((p (ptr Host mut) (call-leaf host h)) (buf c-ptr (field-get Host gate_buf p)) (g (ptr Gate mut) (ptr-field Host gate p)))
    (if (= (field-get Host gated p) 0)
      (let ((rc i64 (gate-init (ptr-addr g) buf (if (= buf 0) 0 65536))))
        (if (!= rc 0) (return rc))
        (field-put! Host gated p 1)))
    (if (or (= need_buf 0) (!= buf 0)) (return 0))
    (set! buf (c-calloc 1 65536))
    (if (= buf 0) (return -7))
    (field-put! Host gate_buf p buf)
    (field-put! Gate dst g buf) (field-put! Gate reader_dst g buf) (field-put! Gate dst_cap g 65536) (field-put! Gate reader_cap g 65536)
    (return 0)))
;; Apply the patch in the envelope, then commit it to the gate. A failed stream patch leaves the gate as it was before.
(def- apply-patch ((h c-ptr) (need_reset c-ptr) (kind i64)) -> i64
  (let* ((f (ptr i64 mut) (call-leaf begin h 40)) (g i64 (call-leaf gate-of h)) (rc i64 (call-leaf set-word h 86 1))
         (in (ptr u32 mut) (ptr-field Host admitted (call-leaf host h))))
    (set! rc (call-leaf run-steps h f))
    (if (!= need_reset 0) (ptr-put-u8! (ptr-cast need_reset (ptr u8 mut)) 0 (if (= (ptr-load-i64 f 31) 0) 0 1)))
    (cond
      ((!= rc 0) (if (= kind 2) (gate-drop g)))
      ((= kind 1) (set! rc (gate-commit g (ptr-load-u32 in 0) (ptr-load-u32 in 1))))
      ((= kind 2) (set! rc (gate-commit-stream g (ptr-load-u32 in 0) (ptr-load-u32 in 1)))))
    (ptr-put-u32! (call-leaf words h) 86 0)
    (return (call-leaf settle h rc))))
;; Kind 0 applies the envelope e, 1 admits it through the gate first, and 2 takes chunk b of a stream. A host whose gate has
;; started treats kind 0 as 1.
(def- patch-entry ((h c-ptr) (e c-ptr) (b c-ptr) (n i64) (need_reset c-ptr) (kind0 i64)) -> i64
  (let ((rc i64 (call-leaf owner-status h)) (kind i64 kind0) (valid i64 1))
    (if (!= rc 0) (return rc))
    (if (and (= kind 0) (!= (field-get Host gated (call-leaf host h)) 0)) (set! kind 1))
    (if (!= need_reset 0) (ptr-put-u8! (ptr-cast need_reset (ptr u8 mut)) 0 0))
    (if (= kind 1) (set! valid (if (= e 0) 0 (ptr-load-i64 (ptr-cast e (ptr i64)) 2))))
    (if (= kind 2) (set! valid (if (or (= b 0) (<= n 0) (> n 65564)) 0 1)))
    (set! rc (call-leaf ready h (if (= valid 0) 0 1)))
    (if (!= rc 0) (return rc))
    (let* ((env (ptr i64 mut) (call-leaf env-of h)) (at i64 (ptr-addr env)) (g i64 (call-leaf gate-of h))
           (in i64 (ptr-addr (ptr-field Host admitted (call-leaf host h)))))
      (if (= e 0) (c-memset at 0 72) (c-memcpy at e 72))
      (if (!= kind 0) (set! rc (call-leaf open-gate h (- kind 1))))
      (if (!= rc 0) (return rc))
      (if (= kind 1) (set! rc (gate-admit g (ptr-load-i64 env 2) (call-leaf as-u32 (ptr-load-i64 env 3)) in (+ in 4))))
      (if (= kind 2) (set! rc (gate-feed g b n (+ at 16) (+ at 24) in (+ in 4))))
      (if (!= rc 0) (return rc))
      (return (call-leaf apply-patch h need_reset kind)))))
(def am_ios_host_apply_patch ((h c-ptr) (e c-ptr) (need_reset c-ptr)) -> i32 (return (call-leaf patch-entry h e 0 0 need_reset 0)))
(def am_ios_host_apply_patch_gated ((h c-ptr) (e c-ptr) (need_reset c-ptr)) -> i32
  (return (call-leaf patch-entry h e 0 0 need_reset 1)))
(def am_ios_host_apply_ambs_chunk ((h c-ptr) (b c-ptr) (n usize) (need_reset c-ptr)) -> i32
  (return (call-leaf patch-entry h 0 b n need_reset 2)))

;; ---- Lists ----

;; A new list replaces the old one only when it is complete.
(def am_ios_host_varlist_init ((h c-ptr) (count u32) (default_h i32)) -> i32
  (let ((rc i64 (call-leaf owner-status h)) (bit c-ptr (null-ptr)))
    (if (!= rc 0) (return rc))
    (if (or (= count 0) (> count 65536)) (return -1))
    (let* ((p (ptr Host mut) (call-leaf host h)) (l (ptr VarList mut) (ptr-field Host list p))
           (next i64 (ptr-addr (ptr-field Host next p))) (heights c-ptr (c-calloc count 4)))
      (if (!= heights 0) (set! bit (c-calloc (+ count 1) 8)))
      (c-memset next 0 24)
      (set! rc (if (= bit 0) -7 (vl-init next heights bit count count 0 default_h)))
      (if (!= rc 0) (progn (c-free heights) (c-free bit) (return rc)))
      (c-free (field-get VarList heights l)) (c-free (field-get VarList bit l))
      (c-memcpy (ptr-addr l) next 24)
      (return 0))))
;; Address of the list, or 0 before am_ios_host_varlist_init.
(def- list-of ((h c-ptr)) -> i64
  (let ((l (ptr VarList mut) (ptr-field Host list (call-leaf host h))))
    (return (if (= (field-get VarList heights l) 0) 0 (ptr-addr l)))))
(def am_ios_host_varlist_set_height_anchored
  ((h c-ptr) (idx u32) (nh i32) (anchor u32) (y i64) (vh i64) (delta c-ptr) (out c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (if (= (call-leaf list-of h) 0) (return -1))
    (return (vl-height (call-leaf list-of h) idx nh anchor y vh delta out))))
(def am_ios_host_varlist_window ((h c-ptr) (y i64) (vh i64) (over u32) (out c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (if (= out 0) (return -1))
    (c-memset out 0 40)
    (if (= (call-leaf list-of h) 0) (return -1))
    (return (vl-window (call-leaf list-of h) y vh over out))))
(def am_ios_host_sticky_header ((xs c-ptr) (count usize) (y i64) (out c-ptr)) -> i32
  (if (= out 0) (return -1))
  (let* ((n i64 (if (u> count 4096) 4097 count)) (v i64 (s-misc xs (if (or (= xs 0) (> n 4096)) 0 (* n 24)) n y 0 3)))
    (if (<= v 0) (return v))
    (return (call-leaf as-bool (sticky xs n y out)))))

;; ---- Events ----

;; Send one event record. `ep` is the origin view epoch, or a code epoch for app events, which have no node or handler.
(def- send ((h c-ptr) (ev i64) (id i64) (hd i64) (ep i64) (ts i64) (a0 i64) (a1 i64) (a2 i64) (a4 i64) (s i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (let ((f (ptr i64 mut) (call-leaf begin-turn h 1)))
      (ptr-put-i64! f 80 ev) (ptr-put-i64! f 81 id) (ptr-put-i64! f 82 hd)
      (ptr-put-i64! f 83 ts) (ptr-put-i64! f 84 a0) (ptr-put-i64! f 85 a1) (ptr-put-i64! f 86 a2)
      (ptr-put-i64! f 87 ep) (ptr-put-i64! f 88 a4) (ptr-put-i64! f 106 s) (ptr-put-i64! f 107 (call-leaf as-u16 n))
      (return (call-leaf finish h f)))))
(def- code-epoch ((h c-ptr)) -> i64
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (return (app-code (call-leaf app-of h))))

(def am_ios_host_step_raw ((h c-ptr) (b c-ptr) (n usize)) -> i32
  (let ((rc i64 (call-leaf ready h (if (or (= b 0) (< n 20) (> n 1048576)) 0 1))))
    (if (!= rc 0) (return rc))
    (let ((f (ptr i64 mut) (call-leaf begin-turn h 6)))
      (ptr-put-i64! f 104 b) (ptr-put-i64! f 105 n)
      (return (call-leaf finish h f)))))
(def am_ios_host_invalidate_measure_env ((h c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (let ((next i64 (+ (call-leaf word h 82) 1))) (return (call-leaf set-word h 82 (if (>= next 4294967040) 1 next))))))

;; Send a viewport of seven int32 values: width, height, safe top and bottom, safe left and right, keyboard. Only a host that
;; sends insets has the last three.
(def- viewport
  ((h c-ptr) (w i64) (ht i64) (st i64) (sb i64) (sl i64) (sr i64) (kb i64) (scale i64) (insets i64) (reset i64) (ts i64)) -> i64
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (let* ((f (ptr i64 mut) (call-leaf begin-turn h 2)) (v (ptr i32 mut) (ptr-cast (call-leaf as-ptr (+ (ptr-addr f) 992)) (ptr i32 mut))))
      (ptr-put-i64! f 80 1) (ptr-put-i64! f 81 insets) (ptr-put-i64! f 82 reset) (ptr-put-i64! f 83 ts)
      (ptr-put-i64! f 84 scale)
      (ptr-put-i32! v 0 w) (ptr-put-i32! v 1 ht) (ptr-put-i32! v 2 st) (ptr-put-i32! v 3 sb) (ptr-put-i32! v 4 sl) (ptr-put-i32! v 5 sr)
      (ptr-put-i32! v 6 kb)
      (return (call-leaf finish h f)))))
(def am_ios_host_send_viewport ((h c-ptr) (w i32) (ht i32) (st i32) (sb i32) (sc i32)) -> i32
  (return (call-leaf viewport h w ht st sb 0 0 0 sc 0 0 0)))
(def am_ios_host_send_viewport_reset ((h c-ptr) (w i32) (ht i32) (st i32) (sb i32) (sc i32)) -> i32
  (return (call-leaf viewport h w ht st sb 0 0 0 sc 0 1 0)))
(def am_ios_host_send_viewport_insets
  ((h c-ptr) (w i32) (ht i32) (st i32) (sb i32) (sl i32) (sr i32) (kb i32) (sc i32) (reset u32) (ts u32)) -> i32
  (return (call-leaf viewport h w ht st sb sl sr kb sc 1 (call-leaf as-bool reset) ts)))

(def am_ios_host_send_tap ((h c-ptr) (id u32) (hd u32) (ep u32) (ts u32)) -> i32
  (return (call-leaf send h 2 id hd ep ts 0 0 0 0 0 0)))
(def am_ios_host_send_long_press ((h c-ptr) (id u32) (hd u32) (ep u32) (ts u32)) -> i32
  (return (call-leaf send h 3 id hd ep ts 0 0 0 0 0 0)))
(def am_ios_host_send_text_change ((h c-ptr) (id u32) (hd u32) (ep u32) (rev u32) (s c-ptr) (n u32) (ts u32)) -> i32
  (return (call-leaf send h 4 id hd ep ts 0 rev 0 0 s n)))
(def am_ios_host_send_text_submit ((h c-ptr) (id u32) (hd u32) (ep u32) (rev u32) (s c-ptr) (n u32) (ts u32)) -> i32
  (return (call-leaf send h 4 id hd ep ts 0 rev 0 0 s n)))
(def am_ios_host_send_toggle ((h c-ptr) (id u32) (hd u32) (ep u32) (on u32) (ts u32)) -> i32
  (return (call-leaf send h 5 id hd ep ts 0 (call-leaf as-bool on) 0 0 0 0)))
(def am_ios_host_send_dismiss_modal ((h c-ptr) (ep u32) (depth u32) (ts u32)) -> i32
  (return (call-leaf send h 7 0 0 ep ts 0 depth 0 0 0 0)))
(def am_ios_host_send_effect_result ((h c-ptr) (eid u32) (st i32) (ep u32) (s c-ptr) (n u32) (ts u32)) -> i32
  (return (call-leaf send h 9 0 0 ep ts 0 eid st 0 s n)))
(def am_ios_host_send_swipe
  ((h c-ptr) (id u32) (hd u32) (ep u32) (dx i32) (dir u32) (dy i32) (ms u32) (ts u32)) -> i32
  (return (call-leaf send h 11 id hd ep ts dx dir dy ms 0 0)))
(def am_ios_host_send_refresh ((h c-ptr) (id u32) (hd u32) (ep u32) (pull i64) (ts u32)) -> i32
  (return (call-leaf send h 12 id hd ep ts pull 0 0 0 0 0)))
(def am_ios_host_send_pinch
  ((h c-ptr) (id u32) (hd u32) (ep u32) (sc i32) (fx i32) (fy i32) (ph u32) (ts u32)) -> i32
  (return (call-leaf send h 15 id hd ep ts sc fx fy ph 0 0)))
;; Bit 32 of a1 marks a pan with velocity {x, y} in its low words.
(def am_ios_host_send_pan
  ((h c-ptr) (id u32) (hd u32) (ep u32) (dx i32) (dy i32) (vx i32) (vy i32) (ph u32) (ts u32)) -> i32
  (let ((v i64 (bit-or 4294967296 (bit-or (shl (call-leaf as-u16 vx) 16) (call-leaf as-u16 vy)))))
    (return (call-leaf send h 16 id hd ep ts dx v dy ph 0 0))))
(def am_ios_host_send_double_tap ((h c-ptr) (id u32) (hd u32) (ep u32) (x i32) (y i32) (ts u32)) -> i32
  (return (call-leaf send h 17 id hd ep ts x 0 y 0 0 0)))
(def am_ios_host_send_native_event
  ((h c-ptr) (id u32) (hd u32) (ep u32) (code i32) (a1 u32) (a2 i32) (s c-ptr) (n u32) (ts u32)) -> i32
  (return (call-leaf send h 18 id hd ep ts code a1 a2 0 s n)))
;; The seven gestures, bits of 235532: tap, long press, swipe, refresh, pinch, pan and double tap. `args` is a0, a1, a2, a4.
(def am_ios_host_send_gesture ((h c-ptr) (ev0 u32) (id u32) (hd u32) (ep u32) (args c-ptr) (ts u32)) -> i32
  ;; Take the low byte of the zero-extended u32. A bitwise mask here can fold away the ABI extension on x86-64.
  (let ((rc i64 (call-leaf owner-status h)) (ev i64 (mod ev0 256)))
    (if (!= rc 0) (return rc))
    (if (or (= args 0) (> ev 18) (= (bit-and (shr 235532 ev) 1) 0)) (return -1))
    (let ((a (ptr i32) (ptr-cast args (ptr i32))))
      (return (call-leaf send h ev id hd ep ts (ptr-load-i32 a 0) (ptr-load-i32 a 1) (ptr-load-i32 a 2) (ptr-load-i32 a 3) 0 0)))))
(def am_ios_host_send_deep_link ((h c-ptr) (r c-ptr) (n u32) (ts u32)) -> i32
  (return (call-leaf send h 14 0 0 (call-leaf code-epoch h) ts 0 0 0 0 r n)))
(def am_ios_host_send_lifecycle ((h c-ptr) (k u32) (ts u32)) -> i32
  (return (call-leaf send h 19 0 0 (call-leaf code-epoch h) ts k 0 0 0 0 0)))

;; Unless `known`, am_ios_s_run takes the bind incarnation and jump sequence from the node itself.
(def- scroll
  ((h c-ptr) (known i64) (id i64) (hd i64) (ep i64) (inc i64) (gen i64) (jump i64) (seq i64) (y i64) (vh i64) (vel i64) (ts i64)) -> i64
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (let ((f (ptr i64 mut) (call-leaf begin-turn h 1)))
      (ptr-put-i64! f 80 6) (ptr-put-i64! f 81 id) (ptr-put-i64! f 82 hd) (ptr-put-i64! f 83 ts) (ptr-put-i64! f 84 y)
      (ptr-put-i64! f 85 vh) (ptr-put-i64! f 86 vel) (ptr-put-i64! f 87 ep) (ptr-put-i64! f 88 gen) (ptr-put-i64! f 89 seq)
      (ptr-put-i64! f 131 inc) (ptr-put-i64! f 132 jump)
      (ptr-put-i64! f 133 known)
      (return (call-leaf finish h f)))))
(def am_ios_host_send_scroll
  ((h c-ptr) (id u32) (hd u32) (ep u32) (gen u32) (seq u32) (y i64) (vh i32) (vel i32) (ts u32)) -> i32
  (return (call-leaf scroll h 0 id hd ep 0 gen 0 seq y vh vel ts)))
(def am_ios_host_send_scroll_provenance
  ((h c-ptr) (id u32) (hd u32) (ep u32) (inc u64) (gen u32) (jump u32) (seq u32) (y i64) (vh i32) (vel i32) (ts u32)) -> i32
  (return (call-leaf scroll h 1 id hd ep inc gen jump seq y vh vel ts)))
;; Every out argument may be NULL.
(def am_ios_host_get_scroll_state
  ((h c-ptr) (id u32) (inc c-ptr) (gen c-ptr) (jump c-ptr) (pending c-ptr) (has c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (alloca-fixed s (array i64 5)
      (set! rc (call-leaf as-i32 (s-scroll h id s)))
      (if (!= rc 0) (return rc))
      (if (!= inc 0) (ptr-put-i64! (ptr-cast inc (ptr i64 mut)) 0 (ptr-load-i64 s 0)))
      (if (!= gen 0) (ptr-put-u32! (ptr-cast gen (ptr u32 mut)) 0 (call-leaf as-u32 (ptr-load-i64 s 1))))
      (if (!= jump 0) (ptr-put-u32! (ptr-cast jump (ptr u32 mut)) 0 (call-leaf as-u32 (ptr-load-i64 s 2))))
      (if (!= pending 0) (ptr-put-i64! (ptr-cast pending (ptr i64 mut)) 0 (ptr-load-i64 s 3)))
      (if (!= has 0) (ptr-put-u8! (ptr-cast has (ptr u8 mut)) 0 (if (= (ptr-load-i64 s 4) 0) 0 1)))
      (return 0))))

;; ---- Deep links ----

;; Whether the active code slot of an AmApp is loaded: code[code_active].loaded, with code at byte 192992 in slots of 176 bytes
;; and code_active at 193344.
(def- app-loaded ((app c-ptr)) -> i64
  (return (ptr-load-u8 (ptr-cast app (ptr u8)) (+ 192992 (* 176 (ptr-load-u32 (ptr-cast app (ptr u32)) 48336))))))
;; Run am_ios_s_dl_op on the queue: mode 0 adds r, 1 peeks and 2 pops. A peek leaves the slot and length in link words 2 and 3.
(def- link-of ((h c-ptr)) -> (ptr i64 mut) (return (ptr-field Host link (call-leaf host h))))
(def- links ((h c-ptr) (r i64) (n i64) (mode i64)) -> i64
  (let ((m (ptr i64 mut) (call-leaf link-of h)))
    (ptr-put-i64! m 0 (call-leaf word h 93)) (ptr-put-i64! m 1 (call-leaf word h 94))
    (ptr-put-i64! m 2 (app-code (call-leaf app-of h))) (ptr-put-i64! m 3 (call-leaf app-loaded (call-leaf app-of h)))
    (let ((rc i64 (s-links (ptr-addr (ptr-field Host links (call-leaf host h))) 32896 r (if (= r 0) 0 (call-leaf as-u16 n))
                    (ptr-addr m) mode)))
      (ptr-put-u32! (call-leaf words h) 93 (ptr-load-i64 m 0)) (ptr-put-u32! (call-leaf words h) 94 (ptr-load-i64 m 1))
      (return rc))))
(def am_ios_host_enqueue_deep_link ((h c-ptr) (r c-ptr) (n u32)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (return (call-leaf links h r n 0))))
;; Send the oldest link, and pop it once the turn took it.
(def am_ios_host_drain_deep_link ((h c-ptr) (ts u32)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (if (<= (call-leaf links h 0 0 1) 0) (return 0))
    (let* ((m (ptr i64 mut) (call-leaf link-of h))
           (at i64 (+ (ptr-addr (ptr-field Host links (call-leaf host h))) (+ (* (ptr-load-i64 m 2) 2056) 6))))
      (set! rc (call-leaf am_ios_host_send_deep_link h at (ptr-load-i64 m 3) ts)))
    (if (= rc 0) (call-leaf links h 0 0 2))
    (return rc)))
(def am_ios_host_pending_deep_links ((h c-ptr)) -> u32 (return (call-leaf owned-word h 94)))
;; Whether u is a safe image URI (mode 0) or deep-link route (1) of at most 2048 bytes.
(def- uri-ok ((u c-ptr) (n i64) (mode i64)) -> i64
  (if (or (= u 0) (u> n 2048)) (return 0))
  (return (if (= (s-uri u n mode) 0) 0 1)))
(def am_ios_valid_image_uri ((u c-ptr) (n usize)) -> u32 (return (call-leaf uri-ok u n 0)))
(def am_ios_valid_deep_link_route ((r c-ptr) (n usize)) -> u32 (return (call-leaf uri-ok r n 1)))

;; ---- Effects and getters ----

(def am_ios_host_read_effects ((h c-ptr) (b c-ptr) (n c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (return (app-effects (call-leaf app-of h) b n))))
(def am_ios_host_ack_effects ((h c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (return (app-ack (call-leaf app-of h)))))
(def am_ios_host_app ((h c-ptr)) -> c-ptr
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (return (call-leaf app-of h)))
(def am_ios_host_view_epoch ((h c-ptr)) -> u32 (return (call-leaf owned-word h 80)))
(def am_ios_host_frame_seq ((h c-ptr)) -> u32 (return (call-leaf owned-word h 81)))
(def am_ios_host_measure_env_gen ((h c-ptr)) -> u32 (return (call-leaf owned-word h 82)))
(def am_ios_host_root_id ((h c-ptr)) -> u32 (return (call-leaf owned-word h 24)))
(def am_ios_host_live_count ((h c-ptr)) -> u32 (return (call-leaf owned-word h 22)))
(def am_ios_host_is_bulk_update ((h c-ptr)) -> u32 (return (if (= (call-leaf owned-word h 87) 0) 0 1)))
(def am_ios_host_is_full_reset ((h c-ptr)) -> u32 (return (if (= (call-leaf owned-word h 88) 0) 0 1)))

;; ---- Reload and tape, for am_ios_host_dev.als ----

;; Whether the tape has a checkpoint: AmDevTape.has_ckpt at byte 131092.
(def- tape-ready ((h c-ptr)) -> i64
  (let ((tape c-ptr (field-get Host tape (call-leaf host h))))
    (return (if (= tape 0) 0 (ptr-load-u8 (ptr-cast tape (ptr u8)) 131092)))))
;; Kind 0 reloads, 1 reloads by diff, 2 checks the request with `auth`, 3 reloads live, 4 replays the tape. Then run the turn.
;; `core` gets {app, auth or tape, code, its length, viewport, its length, flags, MAC or report, both envelopes}. `out` is the
;; MAC or report. It is cleared once the caller is known to be the owner, but a live report only for valid arguments.
(def am_ios_host_reload_via
  ((h c-ptr)
   (core (c-fn ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64))
   (kind i64) (b c-ptr) (n i64) (vp c-ptr) (vn i64) (auth c-ptr) (fl i64) (out c-ptr)) -> i64
  (let ((rc i64 (call-leaf owner-status h)) (x i64 (call-leaf addr auth)))
    (if (!= rc 0) (return rc))
    (if (!= out 0)
      (cond ((= kind 2) (c-memset out 0 32))
            ((= kind 4) (progn (c-memset out 0 24) (ptr-put-i32! (ptr-cast out (ptr i32 mut)) 1 -1)))))
    (set! rc (call-leaf ready h (if (or (= b 0) (and (= kind 2) (= auth 0)) (and (= kind 4) (= n 0))) 0 1)))
    (if (!= rc 0) (return rc))
    (if (and (= kind 3) (!= out 0)) (c-memset out 0 16))
    (if (= kind 4)
      (progn (if (= (call-leaf tape-ready h) 0) (return -1)) (set! x (call-leaf addr (field-get Host tape (call-leaf host h))))))
    (let ((f (ptr i64 mut) (call-leaf begin-turn h 20)))
      (ptr-put-i64! f 123 1)
      (ptr-put-i64! f 0 (call-fn-ptr core (call-leaf app-of h) x b n vp vn fl out (ptr-load-i64 f 28) (ptr-load-i64 f 29)))
      (return (call-leaf finish h f)))))
;; Record from a new checkpoint in a tape of `size` bytes. `start` makes the checkpoint, and `append` adds the bytes of one event.
(def am_ios_host_tape_start_via
  ((h c-ptr) (start (c-fn ((tape i64) (app i64)) -> i64)) (append (c-fn ((tape i64) (b i64) (n i64)) -> i64)) (size i64)) -> i64
  (let ((rc i64 (call-leaf ready h 1)) (p (ptr Host mut) (call-leaf host h)))
    (if (!= rc 0) (return rc))
    (ptr-put-u32! (call-leaf words h) 90 0)
    (if (= (field-get Host tape p) 0) (field-put! Host tape p (c-calloc 1 size)))
    (if (= (field-get Host tape p) 0) (return -7))
    (field-put! Host record p append)
    (set! rc (call-fn-ptr start (field-get Host tape p) (call-leaf app-of h)))
    (if (= rc 0) (ptr-put-u32! (call-leaf words h) 90 1))
    (return rc)))
