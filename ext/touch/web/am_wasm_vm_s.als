;;; Browser VM exports beyond the shared turn ABI: bytecode, springs, the stream gate,
;;; variable-height lists and gesture reducers. The AOT-only core links none of this.
;;; Record sizes are the wasm32 layouts in am_anim.h, am_ambp_stream.h and
;;; am_layout_v2.h. A spring handle travels as the i32 its slot and generation pack
;;; into, its configuration by address, and am_anim_spring_start writes the handle
;;; through a hidden first argument, which is how Clang lowers those structs here.

(static-buf anim 7192 :align 8)
(static-buf anim-out 768 :align 8)
(static-buf gate 60 :align 8)
(static-buf varlist 16 :align 8)
;; The host reads six i64 words. A window query fills words 1..5 in place, then widens
;; its packed row pair into words 0 and 1.
(static-buf vl-out 48 :align 8)
;; Gate and spring out-parameters, which never outlive the call that fills them.
(static-buf scratch 64 :align 8)
(static-i64 tier-end 0)
(static-u32 ambs-region 0)
(static-u32 varlist-region 0)

(extern-c b-app () -> i64 "am_wasm_b_app")
(extern-c b-input ((k i64)) -> i64 "am_wasm_b_input")
(extern-c b-cap ((k i64)) -> i64 "am_wasm_b_cap")
(extern-c b-admit ((op i64) (x i64) (y i64)) -> i64 "am_wasm_b_admit")
(extern-c b-finish ((rc i64)) -> i64 "am_wasm_b_finish")
(extern-c b-output ((rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  "am_wasm_b_output")
(extern-c b-clear ((addr i64) (n i64)) -> i64 "am_wasm_b_clear")

(extern-c s-region ((slot u32) (end i64) (pages i64)) -> i64 "am_wasm_s_region")
(extern-c s-spring-valid ((pk i64) (fmt i64)) -> i64 "am_wasm_s_spring_valid")
(extern-c s-handle ((slot i64) (gen i64)) -> i64 "am_wasm_s_handle")
(extern-c s-varlist-valid ((app u32) (count i64)) -> i64 "am_wasm_s_varlist_valid")
(extern-c s-window ((q u32) (rc i64)) -> i64 "am_wasm_s_window")
(extern-c s-varlist-clear ((at i64) (end i64)) -> i64 "am_wasm_s_varlist_clear")
(extern-c s-sticky ((b u32) (bn i64) (n i64) (y i64) (lim i64) (q u32)) -> i64 "am_wasm_s_sticky")

;; Engine calls. The two animation calls that answer bool in C leave only the low byte
;; defined, and the bridge masks it before the host sees anything.
(extern-c c-load ((app u32) (bc u32) (n u32)) -> i32 "am_app_load_bytecode")
(extern-c c-anim-init ((eng u32)) -> void "am_anim_init")
(extern-c c-spring ((handle u32) (eng u32) (nid u32) (pk u32) (fmt u32)
                    (pos f64) (vel f64) (tgt f64) (cfg u32)) -> void "am_anim_spring_start")
(extern-c c-retarget ((eng u32) (h i32) (tgt f64)) -> i32 "am_anim_spring_retarget")
(extern-c c-cancel ((eng u32) (h i32)) -> i32 "am_anim_cancel")
(extern-c c-active ((eng u32)) -> u32 "am_anim_active_count")
(extern-c c-tick ((eng u32) (dt u32) (dst u32) (cap u32)) -> u32 "am_anim_tick")
(extern-c c-gate-init ((g u32) (dst u32) (cap u32)) -> i32 "am_ambs_gate_init")
(extern-c c-gate-direct ((g u32) (bp u32) (n u32) (ep u32) (seq u32)) -> i32
  "am_ambs_gate_admit_direct")
(extern-c c-gate-commit-direct ((g u32) (ep u32) (seq u32)) -> i32 "am_ambs_gate_commit_direct")
(extern-c c-gate-feed ((g u32) (chunk u32) (n u32) (bp u32) (bn u32) (ep u32) (seq u32)) -> i32
  "am_ambs_gate_feed_chunk")
(extern-c c-gate-commit ((g u32) (ep u32) (seq u32)) -> i32 "am_ambs_gate_commit_ambs")
(extern-c c-gate-abort ((g u32)) -> void "am_ambs_gate_abort_inflight")
(extern-c c-vl-init ((vl u32) (heights u32) (bit u32) (cap u32) (count u32) (first u32) (h i32)) -> i32
  "am_varlist_init")
(extern-c c-vl-anchor ((vl u32) (idx u32) (h i32) (anchor u32) (scroll i64) (vp i64)
                       (delta u32) (next u32)) -> i32 "am_varlist_set_height_anchored")
(extern-c c-vl-window ((vl u32) (y i64) (vp i64) (overscan u32) (dst u32)) -> i32
  "am_varlist_window_checked")
(extern-c c-pull ((st i64) (ev i32) (drag i64)) -> i64 "am_prim_pull_step")
;; The sheet's dismiss flag is a C bool, and the bridge only ever passes 0 or 1.
(extern-c c-sheet ((st i64) (ev i32) (y i64) (vel i64) (vp i64) (kb i64) (peek i64) (top i64)
                   (dis i32)) -> i64 "am_prim_sheet_step")
(extern-c c-swipe ((st i64) (ev i32) (tr i64) (rw i64) (aw i64)) -> i64 "am_prim_swipe_step")

;; Reserve a region past the live tier the first time a feature needs one.
(def- lazy ((slot i64) (pages i64)) -> i64 (return (s-region slot (static-get tier-end) pages)))

;; Each instance starts with a fresh stream gate and its own lazy-region floor.
(def am_wasm_b_vm_init ((pages i64)) -> i64
  (static-set! tier-end (* pages 65536))
  (c-gate-init (static-addr gate) 0 0)
  (return 0))

;; Destroying the instance also empties the animation, the gate and the list, while a
;; list region a larger tier has overtaken stays untouched.
(def am_wasm_b_vm_destroy () -> i64
  (c-anim-init (static-addr anim))
  (slice-memset! anim-out 0 0 768)
  (slice-memset! gate 0 0 60)
  (let ((n i64 (s-varlist-clear (static-get varlist-region) (static-get tier-end))))
    (if (!= n 0) (b-clear (static-get varlist-region) n)))
  (slice-memset! varlist 0 0 16)
  (slice-memset! vl-out 0 0 48)
  (return 0))

;; The floor lazy regions grow from, for the dev tape.
(def am_wasm_b_tier_end () -> i64 (return (static-get tier-end)))

;; Load the one bytecode module this instance runs.
(def am_wasm_load_bytecode ((n u32)) -> i32
  (let ((rc i64 (b-admit 6 n 0)))
    (if (!= rc 0) (return rc))
    (return (b-finish (c-load (b-app) (b-input 0) n)))))

;; Start a spring, initializing the engine on first use. Configuration, in order, is
;; stiffness, damping, unit mass and the default position and velocity epsilons.
(def am_wasm_anim_start_spring ((nid u32) (pk u32) (fmt u32)
                               (pos f64) (vel f64) (tgt f64) (k f64) (d f64)) -> u32
  (if (= (load-u32 anim 16) 0) (c-anim-init (static-addr anim)))
  (if (= (s-spring-valid pk fmt) 0) (return 0))
  (put-f64! scratch 0 k)
  (put-f64! scratch 8 d)
  (put-f64! scratch 16 1.0)
  (put-f64! scratch 24 0.01)
  (put-f64! scratch 32 0.01)
  (c-spring (+ (static-addr scratch) 40) (static-addr anim) nid pk fmt pos vel tgt
            (static-addr scratch))
  (return (s-handle (load-u16 scratch 40) (load-u16 scratch 42))))

;; Retarget or cancel a spring by its packed handle, whose generation keeps a stale
;; handle from reaching a reused slot.
(def am_wasm_anim_retarget_spring ((p u32) (tgt f64)) -> i32
  (return (bit-and (c-retarget (static-addr anim) p tgt) 255)))
(def am_wasm_anim_cancel ((p u32)) -> i32
  (return (bit-and (c-cancel (static-addr anim) p) 255)))
(def am_wasm_anim_active_count () -> u32 (return (c-active (static-addr anim))))
(def am_wasm_anim_tick ((dt u32)) -> u32
  (return (c-tick (static-addr anim) dt (static-addr anim-out) 64)))
(def am_wasm_anim_out_ptr () -> u32 (return (static-addr anim-out)))

;; Admit a direct patch through the stream gate, then commit it once the host applies it.
(def am_wasm_ambs_admit_direct ((n u32)) -> i32
  (let ((rc i64 (b-admit 10 n 0)))
    (if (!= rc 0) (return rc))
    (slice-memset! scratch 0 0 16)
    (set! rc (c-gate-direct (static-addr gate) (b-input 1) n
                            (static-addr scratch) (+ (static-addr scratch) 4)))
    (return (b-output rc 0 0 0 (load-u32 scratch 0) (load-u32 scratch 4)))))
(def am_wasm_ambs_commit_direct ((ep u32) (seq u32)) -> i32
  (return (if (!= (b-app) 0) (c-gate-commit-direct (static-addr gate) ep seq) -1)))

;; Feed one stream chunk, reserving the gate's reassembly page on first use. The gate
;; record holds its reader first, so the two destination fields sit at 0 and 32 and
;; their capacities right after them.
(def am_wasm_ambs_feed ((n u32)) -> i32
  (let ((rc i64 (b-admit 11 n 0)))
    (if (!= rc 0) (return rc))
    (if (= (load-u32 gate 32) 0)
      (let ((dst i64 (call-leaf lazy (static-addr ambs-region) 1)))
        (if (= dst 0) (return (b-finish -7)))
        (put-u32! gate 32 dst)
        (put-u32! gate 0 dst)
        (put-u32! gate 36 65536)
        (put-u32! gate 4 65536)))
    (slice-memset! scratch 0 0 16)
    (set! rc (c-gate-feed (static-addr gate) (b-input 1) n
                          (static-addr scratch) (+ (static-addr scratch) 4)
                          (+ (static-addr scratch) 8) (+ (static-addr scratch) 12)))
    (return (b-output rc 0 (load-u32 scratch 0) (load-u32 scratch 4)
                      (load-u32 scratch 8) (load-u32 scratch 12)))))
(def am_wasm_ambs_commit ((ep u32) (seq u32)) -> i32
  (return (if (!= (b-app) 0) (c-gate-commit (static-addr gate) ep seq) -1)))
(def am_wasm_ambs_abort () -> i32
  (if (= (b-app) 0) (return -1))
  (c-gate-abort (static-addr gate))
  (return 0))

;; The six words every list and sticky-header answer lands in.
(def am_wasm_varlist_out_ptr () -> u32 (return (static-addr vl-out)))

;; Start a list in its lazy page: 4096 heights, then the Fenwick tree over them.
(def am_wasm_varlist_init ((count u32) (h i32)) -> i32
  (if (= (s-varlist-valid (b-app) count) 0) (return -1))
  (let ((pg i64 (call-leaf lazy (static-addr varlist-region) 1)))
    (if (= pg 0) (return -7))
    (return (c-vl-init (static-addr varlist) pg (+ pg 16384) 4096 count 0 h))))

;; Change one height while the anchor row keeps its place on screen.
(def am_wasm_varlist_set_height_anchored ((idx u32) (h i32) (anchor u32)
                                         (scroll i64) (vp i64)) -> i32
  (slice-memset! vl-out 0 0 48)
  (return (c-vl-anchor (static-addr varlist) idx h anchor scroll vp
                       (static-addr vl-out) (+ (static-addr vl-out) 8))))

;; The rows a viewport shows, widened into the host's six words.
(def am_wasm_varlist_window ((y i64) (vp i64) (overscan u32)) -> i32
  (return (s-window (static-addr vl-out)
                    (c-vl-window (static-addr varlist) y vp overscan
                                 (+ (static-addr vl-out) 8)))))

;; Pinned section header over the records the host staged in the event buffer. The
;; coordinate limit is 2^46, as am_layout_v2.h fixes it.
(def am_wasm_prim_sticky_header ((n u32) (y i64)) -> i32
  (slice-memset! vl-out 0 0 48)
  (if (= (b-app) 0) (return -1))
  (return (s-sticky (b-input 1) (b-cap 1) n y 70368744177664 (static-addr vl-out))))

;; Gesture reducers, which are pure functions of a packed state and an event.
(def am_wasm_prim_pull_step ((st i64) (ev i32) (drag i64)) -> i64
  (return (c-pull st ev drag)))
(def am_wasm_prim_sheet_step ((st i64) (ev i32) (y i64) (vel i64) (vp i64) (kb i64)
                              (peek i64) (top i64) (dis i32)) -> i64
  (return (c-sheet st ev y vel vp kb peek top (if (!= dis 0) 1 0))))
(def am_wasm_prim_swipe_step ((st i64) (ev i32) (tr i64) (rw i64) (aw i64)) -> i64
  (return (c-swipe st ev tr rw aw)))
