;;; Browser VM exports beyond the shared turn ABI: bytecode, springs, the stream gate,
;;; variable-height lists and gesture reducers. The AOT-only core links none of this.
;;; The build prepends shared ABI declarations from am_layouts.als.
;;; The animation engine takes each record as a Wasm32 address and an i64 byte count.

(static-buf anim AmAnimEngine :align 8)
(static-buf anim-out AmWasmAnimResults :align 8)
(static-buf gate AmAmbsHostGate :align 8)
(static-buf varlist AmVarList :align 8)
;; The host reads six i64 words. A window query fills words 1..5 in place, then widens
;; its packed row pair into words 0 and 1.
(static-buf vl-out AmWasmWindow :align 8)
;; Gate and spring out-parameters, which never outlive the call that fills them.
(static-buf spring AmSpringConfig :align 8)
(static-buf scratch AmWasmStreamResult :align 8)
(static-i64 tier-end 0)
(static-u32 ambs-region 0)
(static-u32 varlist-region 0)

(extern-c b-app () -> i64 "am_wasm_b_app")
(extern-c b-input ((k i64)) -> i64 "am_wasm_b_input")
(extern-c b-cap ((k i64)) -> i64 "am_wasm_b_cap")
(extern-c b-admit ((op i64) (x i64) (y i64)) -> i64 "am_wasm_b_admit")
(extern-c b-finish ((rc i64)) -> u32 "am_wasm_b_finish")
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

;; Engine calls. Retarget and cancel return canonical 0 or 1.
(extern-c c-load ((app u32) (bc u32) (n u32)) -> i32 "am_app_load_bytecode")
(extern-c anim-init ((eng u32) (eng-len i64)) -> i64 "am_anim_s_init")
(extern-c anim-start ((eng u32) (eng-len i64) (nid i64) (pk i64) (fmt i64)
                      (pos f64) (vel f64) (tgt f64) (cfg u32) (cfg-len i64)) -> i64
  "am_anim_s_spring_start")
(extern-c anim-retarget ((eng u32) (eng-len i64) (h i64) (target f64)) -> i64
  "am_anim_s_spring_retarget")
(extern-c anim-cancel ((eng u32) (eng-len i64) (h i64)) -> i64 "am_anim_s_cancel")
(extern-c anim-active ((eng u32) (eng-len i64)) -> i64 "am_anim_s_active_count")
(extern-c anim-tick ((eng u32) (eng-len i64) (dt i64) (dst u32) (dst-len i64)) -> i64
  "am_anim_s_tick_spring")
(extern-c c-gate-init ((g u32) (dst u32) (cap u32)) -> i32 "am_ambs_gate_init")
(extern-c c-gate-direct ((g u32) (bp u32) (n u32) (ep u32) (seq u32)) -> i32
  "am_ambs_gate_admit_direct")
(extern-c c-gate-commit-direct ((g u32) (ep u32) (seq u32)) -> i32 "am_ambs_gate_commit_direct")
(extern-c c-gate-feed ((g u32) (chunk u32) (n u32) (bp u32) (bn u32) (ep u32) (seq u32)) -> i32
  "am_ambs_gate_feed_chunk")
(extern-c c-gate-commit ((g u32) (ep u32) (seq u32)) -> i32 "am_ambs_gate_commit_ambs")
(extern-c c-gate-abort ((g u32)) -> void "am_ambs_gate_abort_inflight")
(extern-c c-vl-init ((vl u32) (heights u32) (bit u32) (cap u32) (count u32) (first u32) (h u32)) -> u32
  "am_varlist_init")
(extern-c c-vl-anchor ((vl u32) (idx u32) (h u32) (anchor u32) (scroll i64) (vp i64)
                       (delta u32) (next u32)) -> u32 "am_varlist_set_height_anchored")
(extern-c c-vl-window ((vl u32) (y i64) (vp i64) (overscan u32) (dst u32)) -> i32
  "am_varlist_window_checked")
(extern-c c-pull ((st i64) (ev u32) (drag i64)) -> i64 "am_prim_pull_step")
;; The sheet's dismiss flag is a C bool, and the bridge only ever passes 0 or 1.
(extern-c c-sheet ((st i64) (ev u32) (y i64) (vel i64) (vp i64) (kb i64) (peek i64) (top i64)
                   (dis u32)) -> i64 "am_prim_sheet_step")
(extern-c c-swipe ((st i64) (ev u32) (tr i64) (rw i64) (aw i64)) -> i64 "am_prim_swipe_step")

;; Each instance starts with a fresh stream gate and its own lazy-region floor.
(def am_wasm_b_vm_init ((pages i64)) -> i64
  (static-set! tier-end (* pages 65536))
  (c-gate-init (static-addr gate) 0 0)
  (return 0))

;; Zero the six-word window/sticky output buffer without a byte loop.
(def- clear-vl () -> void
  (put-u64! vl-out 0 0) (put-u64! vl-out 8 0) (put-u64! vl-out 16 0)
  (put-u64! vl-out 24 0) (put-u64! vl-out 32 0) (put-u64! vl-out 40 0) (return))

;; Destroying the instance also empties the animation, the gate and the list, while a
;; list region a larger tier has overtaken stays untouched.
(def am_wasm_b_vm_destroy () -> i64
  (anim-init (static-addr anim) (len anim)) (b-clear (static-addr anim-out) (len anim-out))
  (c-gate-init (static-addr gate) 0 0)
  (let ((n i64 (s-varlist-clear (static-get varlist-region) (static-get tier-end))))
    (if (!= n 0) (b-clear (static-get varlist-region) n)))
  (b-clear (static-addr varlist) (sizeof AmVarList)) (call-leaf clear-vl) (return 0))

;; The floor lazy regions grow from, for the dev tape.
(def am_wasm_b_tier_end () -> i64 (return (static-get tier-end)))

;; Load the one bytecode module this instance runs.
(def am_wasm_load_bytecode ((n u32)) -> u32
  (let ((rc i64 (b-admit 6 n 0)))
    (if (!= rc 0) (return rc))
    (return (b-finish (c-load (bit-and (b-app) 4294967295) (bit-and (b-input 0) 4294967295) n)))))

;; Start a spring, initializing the engine on first use. Configuration, in order, is
;; stiffness, damping, unit mass and the default position and velocity epsilons.
(def am_wasm_anim_start_spring ((nid u32) (pk u32) (fmt u32) (pos f64) (vel f64) (tgt f64) (k f64) (d f64)) -> u32
  (if (= (load-u32 anim (offsetof AmAnimEngine next_gen)) 0) (anim-init (static-addr anim) (len anim)))
  (if (= (s-spring-valid pk fmt) 0) (return 0))
  (put-f64! spring (offsetof AmSpringConfig stiffness) k) (put-f64! spring (offsetof AmSpringConfig damping) d)
  (put-f64! spring (offsetof AmSpringConfig mass) 1.0)
  (put-f64! spring (offsetof AmSpringConfig pos_eps) 0.01) (put-f64! spring (offsetof AmSpringConfig vel_eps) 0.01)
  (let ((h i64 (anim-start (static-addr anim) (len anim) nid pk fmt pos vel tgt (static-addr spring) (sizeof AmSpringConfig))))
    (return (s-handle (bit-and h 65535) (shr h 16)))))

;; Retarget or cancel a spring by its packed handle, whose generation keeps a stale
;; handle from reaching a reused slot.
(def am_wasm_anim_retarget_spring ((p u32) (tgt f64)) -> u32
  (return (anim-retarget (static-addr anim) (len anim) p tgt)))
(def am_wasm_anim_cancel ((p u32)) -> u32
  (return (anim-cancel (static-addr anim) (len anim) p)))
(def am_wasm_anim_active_count () -> u32 (return (anim-active (static-addr anim) (len anim))))
(def am_wasm_anim_tick ((dt u32)) -> u32
  (return (anim-tick (static-addr anim) (len anim) dt (static-addr anim-out) (len anim-out))))
(def am_wasm_anim_out_ptr () -> u32 (return (static-addr anim-out)))

;; Admit a direct patch through the stream gate, then commit it once the host applies it.
(def am_wasm_ambs_admit_direct ((n u32)) -> u32
  (let ((rc i64 (b-admit 10 n 0)))
    (if (!= rc 0) (return rc))
    (put-u64! scratch 0 0)
    (set! rc (c-gate-direct (static-addr gate) (bit-and (b-input 1) 4294967295) n
                            (static-addr scratch) (bit-and (+ (static-addr scratch) (offsetof AmWasmStreamResult len)) 4294967295)))
    (return (b-output rc 0 0 0 (load-u32 scratch (offsetof AmWasmStreamResult ptr)) (load-u32 scratch (offsetof AmWasmStreamResult len))))))
(def am_wasm_ambs_commit_direct ((ep u32) (seq u32)) -> u32
  (return (if (!= (b-app) 0) (c-gate-commit-direct (static-addr gate) ep seq) @AM_ERR_INVALID@)))

;; Feed one stream chunk, reserving the gate's reassembly page on first use.
(def am_wasm_ambs_feed ((n u32)) -> u32
  (let ((rc i64 (b-admit 11 n 0)))
    (if (!= rc 0) (return rc))
    (if (= (load-u32 gate (offsetof AmAmbsHostGate dst)) 0)
      (let ((dst i64 (s-region (static-addr ambs-region) (static-get tier-end) 1)))
        (if (= dst 0) (return (b-finish @AM_ERR_OOM@)))
        (let ((span i64 (bit-or dst 281474976710656)))
          (put-u64! gate 0 span) (put-u64! gate (offsetof AmAmbsHostGate dst) span))))
    (put-u64! scratch 0 0) (put-u64! scratch 8 0)
    (set! rc (c-gate-feed (static-addr gate) (bit-and (b-input 1) 4294967295) n
                          (static-addr scratch) (bit-and (+ (static-addr scratch) (offsetof AmWasmStreamResult len)) 4294967295)
                          (bit-and (+ (static-addr scratch) (offsetof AmWasmStreamResult epoch)) 4294967295)
                          (bit-and (+ (static-addr scratch) (offsetof AmWasmStreamResult seq)) 4294967295)))
    (return (b-output rc 0 (load-u32 scratch (offsetof AmWasmStreamResult ptr)) (load-u32 scratch (offsetof AmWasmStreamResult len))
                      (load-u32 scratch (offsetof AmWasmStreamResult epoch)) (load-u32 scratch (offsetof AmWasmStreamResult seq))))))
(def am_wasm_ambs_commit ((ep u32) (seq u32)) -> u32
  (return (if (!= (b-app) 0) (c-gate-commit (static-addr gate) ep seq) @AM_ERR_INVALID@)))
(def am_wasm_ambs_abort () -> u32
  (if (= (b-app) 0) (return @AM_ERR_INVALID@))
  (c-gate-abort (static-addr gate))
  (return 0))

;; The six words every list and sticky-header answer lands in.
(def am_wasm_varlist_out_ptr () -> u32 (return (static-addr vl-out)))

;; Start a list in its lazy page: 4096 heights, then the Fenwick tree over them.
(def am_wasm_varlist_init ((count u32) (h u32)) -> u32
  (if (= (s-varlist-valid (bit-and (b-app) 4294967295) count) 0) (return @AM_ERR_INVALID@))
  (let ((pg i64 (s-region (static-addr varlist-region) (static-get tier-end) 1)))
    (if (= pg 0) (return @AM_ERR_OOM@))
    (return (c-vl-init (static-addr varlist) (bit-and pg 4294967295) (bit-and (+ pg (offsetof AmWasmVarListStorage bit)) 4294967295)
                       (countof AmWasmVarListStorage heights) count 0 h))))

;; Change one height while the anchor row keeps its place on screen.
(def am_wasm_varlist_set_height_anchored ((idx u32) (h u32) (anchor u32)
                                         (scroll i64) (vp i64)) -> u32
  (call-leaf clear-vl)
  (return (c-vl-anchor (static-addr varlist) idx h anchor scroll vp
                       (static-addr vl-out) (bit-and (+ (static-addr vl-out) (offsetof AmWasmWindow window)) 4294967295))))

;; The rows a viewport shows, widened into the host's six words.
(def am_wasm_varlist_window ((y i64) (vp i64) (overscan u32)) -> u32
  (return (s-window (static-addr vl-out)
                    (c-vl-window (static-addr varlist) y vp overscan
                                 (bit-and (+ (static-addr vl-out) (offsetof AmWasmWindow window)) 4294967295)))))

;; Pinned section header over the records the host staged in the event buffer. The
;; coordinate limit is 2^46, as am_layout_v2.h fixes it.
(def am_wasm_prim_sticky_header ((n u32) (y i64)) -> u32
  (call-leaf clear-vl)
  (if (= (b-app) 0) (return @AM_ERR_INVALID@))
  (return (s-sticky (bit-and (b-input 1) 4294967295) (b-cap 1) n y @AM_VARLIST_COORD_MAX@ (static-addr vl-out))))

;; Gesture reducers, which are pure functions of a packed state and an event.
(def am_wasm_prim_pull_step ((st i64) (ev u32) (drag i64)) -> i64
  (return (c-pull st ev drag)))
(def am_wasm_prim_sheet_step ((st i64) (ev u32) (y i64) (vel i64) (vp i64) (kb i64)
                              (peek i64) (top i64) (dis u32)) -> i64
  (return (c-sheet st ev y vel vp kb peek top (if (!= dis 0) 1 0))))
(def am_wasm_prim_swipe_step ((st i64) (ev u32) (tr i64) (rw i64) (aw i64)) -> i64
  (return (c-swipe st ev tr rw aw)))
