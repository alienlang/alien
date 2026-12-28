;;; ext/touch/ios/host/host_anim.als -- Physics animations on the display link, and the list and gesture functions of the public API.
;;;
;;; - The engine am_anim_abi.als owns the physics. A tick asks it for the changed values and writes each to UIKit once, inside one
;;;   transaction without implicit animations. A tick allocates nothing.
;;; - The display link keeps a context, never the controller. A tick without a controller ends the link.
;;; - The five physics methods are for the main thread. On another one a start gives no handle, and the others do nothing and answer 0.

;; Addresses go to these functions as i64: the engine is an opaque record of 7,192 bytes, and the leaves take several places of one record.
(def- physics ((s (ptr Host))) -> i64 (return (+ (ptr-addr s) (offsetof Host anim_engine_words))))
(def- active-count ((s (ptr Host))) -> i64 (return (e_anim_count (call-leaf physics s) 7192)))

;; ---- Display link ----

;; Starts the clock unless it runs. -1 if UIKit gives no link or there is no memory.
(def- start-link ((s (ptr Host mut))) -> i64
  (if (!= (field-get Host display_link s) 0) (return 0))
  (let* ((c i64 (call-leaf context-new s))
         (link i64 (if (= c 0) 0 (call-leaf send-2 (field-get Host class_cadisplay_link s) (field-get Host display_link_with_target_selector s) c
                                   (field-get Host on_tick s))))
         (rate i64 (field-get Host set_preferred_frame_rate_range s)))
    (c_release c)
    (if (= link 0) (return -1))
    (if (!= (bit-and (call-leaf send-1 link (field-get Host responds_to_selector s) rate) 255) 0)
      (call-leaf send-f32x3 (ptr-addr s) link rate 60.0 120.0 120.0))
    (ptr-put-f64! (ptr-field Host anim_last s) 0 0.0)
    (c_store (ptr-field Host display_link s) link)
    (call-leaf send-2 link (field-get Host add_to_run_loop_for_mode s)
      (call-leaf send (field-get Host class_nsrun_loop s) (field-get Host main_run_loop s)) (field-get Host common_modes s))
    (return 0)))

;; Stops the clock. The link lets go of its context.
(def- host_anim_stop ((s (ptr Host mut))) -> i64
  (call-leaf send (field-get Host display_link s) (field-get Host invalidate s))
  (ptr-put-f64! (ptr-field Host anim_last s) 0 0.0)
  (c_store (ptr-field Host display_link s) 0)
  (return 0))

;; Tells the slot table of a handle: 0 forget all, 1 a started spring, 2 a started hero, 3 a cancelled one. 1 if the slot is valid.
(def- record-slot ((s (ptr Host)) (handle i64) (op i64)) -> i64
  (alloca-fixed h (array u32 1)
    (ptr-put-u32! h 0 handle)
    (return (l_anim_slot (+ (ptr-addr s) (offsetof Host anim_handles)) (+ (ptr-addr s) (offsetof Host hero_mask)) h op))))

;; Forgets every animation, for a reset of the host.
(def- host_anim_reset ((s (ptr Host mut))) -> i64
  (call-leaf host_anim_stop s)
  (e_anim_init (call-leaf physics s) 7192)
  (call-leaf record-slot s 0 0)
  (return 0))

;; ---- Tick ----

;; 1 while n is a node of the host and view is its view. The caller holds n, which keeps the view.
(def- anim-owns ((n (ptr Node)) (view i64)) -> i64 (return (if (= (field-get Node view n) view) (call-leaf tree-has n) 0)))
(def- write-radius ((n (ptr Node)) (s0 i64) (view i64) (x f64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf to-host s0)) (layer i64 (call-leaf send view (field-get Host layer s))))
    (if (= (call-leaf anim-owns n view) 1) (call-leaf send-f layer (field-get Host set_corner_radius s) x))
    (return 0)))
;; Applies the geometry of a hero slot. In flight the engine has it. A settled slot is already free, so the last frame comes
;; from the rects kept at the start.
(def- write-hero ((n (ptr Node mut)) (s0 i64) (view i64) (slot i64) (progress f64)) -> i64
  (let ((s (ptr Host mut) (call-leaf to-host s0)))
  (if (u> slot 63) (return 0))
  (alloca-fixed rect (array f32 6)
    (alloca-fixed g (array f64 6)
      (if (= (e_anim_hero_rect (call-leaf physics s) 7192 (field-get Host retired_handle s) rect 24) 0)
        (e_anim_hero_eval (+ (+ (ptr-addr s) (offsetof Host hero_from)) (* slot 24)) 24 (+ (+ (ptr-addr s) (offsetof Host hero_to)) (* slot 24)) 24
          progress rect 24))
      (l_hero_geom rect g)
      ;; Each of these can run app code that takes the node away, and its view may then be another node's.
      (call-leaf send-f4 view (field-get Host set_bounds s) 0.0 0.0 (ptr-load-f64 g 0) (ptr-load-f64 g 1))
      (if (= (call-leaf anim-owns n view) 0) (return 0))
      (call-leaf send-f2 view (field-get Host set_center s) (ptr-load-f64 g 2) (ptr-load-f64 g 3))
      (if (= (call-leaf anim-owns n view) 0) (return 0))
      (call-leaf write-radius n (ptr-addr s) view (ptr-load-f64 g 4))
      (if (= (call-leaf anim-owns n view) 0) (return 0))
      (call-leaf send-f view (field-get Host set_alpha s) (ptr-load-f64 g 5))
      (return 0)))))

;; A record names its node by id only. An earlier write of the same tick can put a new node under that id, which the values are not for.
(def- anim-serial ((s (ptr Host)) (i i64)) -> i64 (return (field-at Host anim_serials s i)))
(def- anim-note ((s (ptr Host mut)) (i i64)) -> i64
  (let* ((recs (ptr AnimOut) (ptr-field Host anim_outs s)) (n (ptr Node mut) (call-leaf find-node s (field-get AnimOut node_id recs i))))
    (field-at-put! Host anim_serials s i (if (ptr-null? n) 0 (field-get Node serial n)))
    (return 0)))
;; Applies one AmAnimOut. The leaf retires a settled slot, even for a node that is gone, and says what to write: 1 opacity,
;; 2 corner radius, 3 a transform property that it has stored in the node, 4 hero progress. Afterwards the property state
;; forgets what the animation overwrote, so the next property write is not taken for a repeat.
(def- write-one ((s (ptr Host mut)) (i i64)) -> i64
  (let* ((recs (ptr AnimOut mut) (ptr-field Host anim_outs s)) (n (ptr Node mut) (call-leaf find-serial s (field-get AnimOut node_id recs i) (call-leaf anim-serial s i)))
         (view i64 (if (ptr-null? n) 0 (field-get Node view n))) (slot i64 (field-get AnimOut slot recs i))
         (xf i64 (if (= view 0) (+ (ptr-addr s) (offsetof Host anim_unused)) (+ (ptr-addr n) (+ (offsetof Node props) 88)))))
    (alloca-fixed value (array f64 1)
      (let ((act i64 (l_anim_out (+ (ptr-addr recs) (* i (sizeof AnimOut))) (+ (ptr-addr s) (offsetof Host anim_handles))
                       (+ (ptr-addr s) (offsetof Host hero_mask)) xf value)))
        (if (= view 0) (return 0))
        (call-leaf node-retain n)
        (cond
          ((= act 1) (call-leaf send-f view (field-get Host set_alpha s) (ptr-load-f64 value 0)))
          ((= act 2) (call-leaf write-radius n (ptr-addr s) view (ptr-load-f64 value 0)))
          ((= act 3) (alloca-fixed six (array f64 6) (call-leaf node-xform n six) (call-leaf set-transform s view six)))
          ((= act 4) (call-leaf write-hero n (ptr-addr s) view slot (ptr-load-f64 value 0))))
        (l_prop_state (ptr-field Node props_mask n) 4 act 0)
        (return (call-leaf node-release n))))))

;; One frame. The caller holds the controller.
(def- host_anim_tick ((s (ptr Host mut)) (link i64)) -> i64
  (let* ((us i64 (l_anim_dt_us (call-leaf get-f (ptr-addr s) link (field-get Host timestamp s)) (ptr-field Host anim_last s)))
         (count i64 (e_anim_tick (call-leaf physics s) 7192 us (ptr-field Host anim_outs s) (* 64 (sizeof AnimOut)))) (i i64 0))
    (while (< i count) (call-leaf anim-note s i) (set! i (+ i 1)))
    (set! i 0)
    (if (!= count 0)
      (let ((transaction i64 (field-get Host class_catransaction s)))
        (call-leaf send transaction (field-get Host begin s))
        (call-leaf send-1 transaction (field-get Host set_disable_actions s) 1)
        (while (< i count) (call-leaf write-one s i) (set! i (+ i 1)))
        (call-leaf send transaction (field-get Host commit s))))
    (if (= (call-leaf active-count s) 0) (call-leaf host_anim_stop s))
    (return 0)))

;; The display link's callback on a context.
(def- on-tick ((self i64) (cmd i64) (link i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold self)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (ptr-null? s) (call-leaf send link (c_sel invalidate-name)) (call-leaf host_anim_tick s link))
    (return (call-leaf let-go controller))))
(const-cstr invalidate-name "invalidate")

;; ---- Starting and stopping ----

;; The engine starts out zeroed, and its first use sets it up.
(def- ready ((s (ptr Host mut))) -> i64
  (if (= (field-get Host anim_next_gen s) 0) (e_anim_init (call-leaf physics s) 7192))
  (return (call-leaf physics s)))
;; Starts the clock for a new animation. AM_ANIM_INVALID_HANDLE, as a word 65535, if there is none: the animation is taken back.
(def- run-handle ((s (ptr Host mut)) (h i64)) -> i64
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf start-link s)))
    (if (!= rc 0) (progn (e_anim_cancel (call-leaf physics s) 7192 h) (call-leaf record-slot s h 3)))
    (call-leaf let-go c)
    (return (if (= rc 0) h 65535))))

(def- physics-state ((self i64)) -> (ptr Host mut)
  (if (= (call-leaf control-main) 0) (return (null-ptr (ptr Host mut))))
  (return (call-leaf state-of self)))
;; A value format other than Q4 and Q8 starts nothing.
(def- on-spring ((self i64) (cmd i64) (id i64) (prop0 i64) (format i64) (from f64) (velocity f64) (to f64) (stiffness f64) (damping f64)) -> i64
  (let ((s (ptr Host mut) (call-leaf physics-state self)) (f i64 (bit-and format 255)))
    (if (or (ptr-null? s) (> f 1)) (return 65535))
    (alloca-fixed cfg (array f64 5)
      (ptr-put-f64! cfg 0 stiffness) (ptr-put-f64! cfg 1 damping) (ptr-put-f64! cfg 2 1.0) (ptr-put-f64! cfg 3 0.01) (ptr-put-f64! cfg 4 0.01)
      (let ((h i64 (e_anim_spring (call-leaf ready s) 7192 (bit-and id 4294967295) (bit-and prop0 255) f from velocity to cfg 40)))
        (if (= (call-leaf record-slot s h 1) 1) (return (call-leaf run-handle s h)))
        (return h)))))

;; The AmSpringConfig of a hero in words that the state lends: this argument goes on the stack of the call, where a stack buffer can't.
(def- hero-config ((s (ptr Host mut)) (stiffness f64) (damping f64)) -> i64
  (field-at-put! Host call_args s 0 (f64->bits stiffness)) (field-at-put! Host call_args s 1 (f64->bits damping)) (field-at-put! Host call_args s 2 (f64->bits 1.0))
  (field-at-put! Host call_args s 3 (f64->bits 0.001)) (field-at-put! Host call_args s 4 (f64->bits 0.001))
  (return (call-leaf args-at s 0)))

;; An AmHeroRect argument arrives by address on arm64. The two rects stay in the state for the last frame. They are copied by
;; address, since the compiler can't tell the caller's rect from the record.
(def- on-hero ((self i64) (cmd i64) (id i64) (from (ptr f32)) (to (ptr f32)) (stiffness f64) (damping f64)) -> i64
  (let ((s (ptr Host mut) (call-leaf physics-state self)))
    (if (or (ptr-null? s) (ptr-null? from) (ptr-null? to))
      (return 65535))
    ;; The engine gets copies: the compiler wants typed pointers of known origin here.
    (alloca-fixed a (array f32 6)
      (alloca-fixed z (array f32 6)
        (let ((i i64 0))
          (while (< i 6) (ptr-put-f32! a i (ptr-load-f32 from i)) (ptr-put-f32! z i (ptr-load-f32 to i)) (set! i (+ i 1))))
        (let* ((h i64 (e_anim_hero (call-leaf ready s) 7192 (bit-and id 4294967295) a 24 z 24 0.0 0.0 1.0 (call-leaf hero-config s stiffness damping) 40)) (at0 i64 (* (bit-and h 65535) (sizeof HeroRect))))
          (if (!= (call-leaf record-slot s h 2) 1) (return h))
          (c_memcpy (+ (+ (ptr-addr s) (offsetof Host hero_from)) at0) (ptr-addr from) 24)
          (c_memcpy (+ (+ (ptr-addr s) (offsetof Host hero_to)) at0) (ptr-addr to) 24)
          (return (call-leaf run-handle s h)))))))

(def- on-retarget ((self i64) (cmd i64) (handle i64) (to f64)) -> i64
  (let ((s (ptr Host mut) (call-leaf physics-state self)))
    (if (ptr-null? s) (return 0))
    (return (e_anim_retarget (call-leaf physics s) 7192 (bit-and handle 4294967295) to))))
(def- on-cancel ((self i64) (cmd i64) (handle i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf physics-state self)) (h i64 (bit-and handle 4294967295)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (if (!= (e_anim_cancel (call-leaf physics s) 7192 h) 0) (call-leaf record-slot s h 3))
      (if (= (call-leaf active-count s) 0) (call-leaf host_anim_stop s))
      (return (call-leaf let-go c)))))
(def- on-active ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf physics-state self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf active-count s))))

;; ---- Engine functions of the public API ----

;; The AmIosHost of a controller, 0 without one: the engine answers AM_ERR_INVALID to it.
(def- engine-of ((self i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self))) (if (ptr-null? s) (return 0)) (return (field-get Host engine s))))
(def- on-ambs ((self i64) (cmd i64) (chunk i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (let* ((c i64 (c_retain self)) (p i64 (call-leaf send chunk (field-get Host bytes h))) (n i64 (call-leaf send chunk (field-get Host length h)))
           (rc i64 (e_apply_ambs (call-leaf engine-of self) p n 0)))
      (call-leaf let-go c)
      (return rc))))
(def- on-list-init ((self i64) (cmd i64) (count i64) (height i64)) -> i64
  (return (e_varlist_init (call-leaf engine-of self) (bit-and count 4294967295) (sar (shl height 32) 32))))
(def- on-list-height ((self i64) (cmd i64) (index i64) (height i64) (anchor i64) (scroll i64) (view_h i64) (delta i64) (new_scroll i64)) -> i64
  (return (e_varlist_set_height (call-leaf engine-of self) (bit-and index 4294967295) (sar (shl height 32) 32) (bit-and anchor 4294967295) scroll view_h
            delta new_scroll)))
(def- on-list-window ((self i64) (cmd i64) (scroll i64) (view_h i64) (overscan i64) (out i64)) -> i64
  (return (e_varlist_window (call-leaf engine-of self) scroll view_h (bit-and overscan 4294967295) out)))
(def- on-sticky ((self i64) (cmd i64) (sections i64) (count i64) (scroll i64) (out i64)) -> i64
  (return (e_sticky_header sections count scroll out)))
(def- on-pull ((self i64) (cmd i64) (state i64) (event i64) (drag i64)) -> i64 (return (e_pull_step state (bit-and event 4294967295) drag)))
(def- on-sheet ((self i64) (cmd i64) (state i64) (event i64) (y i64) (velocity i64) (view_h i64) (keyboard i64) (peek i64) (top i64) (dismiss i64)) -> i64
  (return (e_sheet_step state (bit-and event 4294967295) y velocity view_h keyboard peek top (if (= (bit-and dismiss 255) 0) 0 1))))
(def- on-swipe ((self i64) (cmd i64) (state i64) (event i64) (travel i64) (row_w i64) (action_w i64)) -> i64
  (return (e_swipe_step state (bit-and event 4294967295) travel row_w action_w)))

;; ---- Attachment ----

;; An AmAnimHandle fills the low half of a register.
(const-cstr anim-methods "startSpringForNodeId:propKind:valueFormat:from:velocity:to:stiffness:damping: {?=SS}@:ICCddddd startHeroForNodeId:from:to:stiffness:damping: {?=SS}@:I{?=ffffff}{?=ffffff}dd retargetSpring:to: B@:{?=SS}d cancelPhysicsAnimation: v@:{?=SS} activePhysicsAnimations I@: applyAmbsChunk: i@:@ varlistInitCount:defaultHeightQ4: i@:Ii varlistSetHeightAtIndex:heightQ4:anchorIndex:scrollYQ4:viewportHQ4:outDelta:outScrollQ4: i@:IiIqq^q^q varlistWindowForScrollYQ4:viewportHQ4:overscan:outWindow: i@:qqI^{?=IIqqqq} stickyHeaderForSections:count:scrollYQ4:outPinned: i@:r^{?=qqq}Qq^{?=qq} pullStepState:event:dragQ4: q@:qiq sheetStepState:event:yQ4:velocityQ4:viewportHQ4:keyboardQ4:peekQ4:topQ4:dismiss: q@:qiqqqqqqB swipeStepState:event:travelQ4:rowWidthQ4:actionWidthQ4: q@:qiqqq ")
(const-cstr anim-context-methods "onTick: v@:@ ")
(struct-layout AnimCalls
  (spring (c-fn ((self i64) (cmd i64) (id i64) (prop i64) (format i64) (from f64) (velocity f64) (to f64) (k f64) (c f64)) -> i64))
  (hero (c-fn ((self i64) (cmd i64) (id i64) (from (ptr f32)) (to (ptr f32)) (k f64) (c f64)) -> i64))
  (retarget (c-fn ((self i64) (cmd i64) (handle i64) (to f64)) -> i64))
  (cancel (c-fn ((self i64) (cmd i64) (handle i64)) -> i64))
  (active (c-fn ((self i64) (cmd i64)) -> i64))
  (ambs (c-fn ((self i64) (cmd i64) (a i64)) -> i64))
  (list_init (c-fn ((self i64) (cmd i64) (a i64) (b i64)) -> i64))
  (list_height (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64))
  (list_window (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64) (d i64)) -> i64))
  (sticky (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64) (d i64)) -> i64))
  (pull (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64)) -> i64))
  (sheet (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64)) -> i64))
  (swipe (c-fn ((self i64) (cmd i64) (a i64) (b i64) (c i64) (d i64) (e i64)) -> i64))
  (tick (c-fn ((self i64) (cmd i64) (link i64)) -> i64)))
(def- to-anim-calls ((p c-ptr)) -> (ptr AnimCalls mut) (return (ptr-cast p (ptr AnimCalls mut))))
;; Adds the methods to the controller's class and the tick to the context's. 0, or -1.
(def- host_anim_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof AnimCalls))))
    (if (= p 0) (return -1))
    (field-put! Host anim_calls m p)
    (let ((t0 (ptr AnimCalls mut) (call-leaf to-anim-calls p)))
      (field-put! AnimCalls spring t0 (leaf-addr on-spring)) (field-put! AnimCalls hero t0 (leaf-addr on-hero))
      (field-put! AnimCalls retarget t0 (leaf-addr on-retarget)) (field-put! AnimCalls cancel t0 (leaf-addr on-cancel))
      (field-put! AnimCalls active t0 (leaf-addr on-active)) (field-put! AnimCalls ambs t0 (leaf-addr on-ambs))
      (field-put! AnimCalls list_init t0 (leaf-addr on-list-init)) (field-put! AnimCalls list_height t0 (leaf-addr on-list-height))
      (field-put! AnimCalls list_window t0 (leaf-addr on-list-window)) (field-put! AnimCalls sticky t0 (leaf-addr on-sticky))
      (field-put! AnimCalls pull t0 (leaf-addr on-pull)) (field-put! AnimCalls sheet t0 (leaf-addr on-sheet))
      (field-put! AnimCalls swipe t0 (leaf-addr on-swipe)) (field-put! AnimCalls tick t0 (leaf-addr on-tick)))
    (if (!= (call-leaf add-methods (field-get Host context_class m) (call-leaf to-words (+ p (offsetof AnimCalls tick))) anim-context-methods 1) 0) (return -1))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) anim-methods 13))))
