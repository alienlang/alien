;;; ext/touch/ios/host/host_control.als -- The controller: start, end, viewport, keyboard, Dynamic Type, deep links, app code.
;;;
;;; - A controller has a state from the end of init until dealloc. Every method works without one: a subclass can be started with a
;;;   plain init, call a method from its own dealloc, or be released because init failed.
;;; - dealloc never makes a weak reference: iOS ends the app if it refers to a deallocating object. Off main, transfer the detached
;;;   state itself to main for the display link, engine destruction, label handoff and release. No context is needed.
;;; - App code can let go of the controller in any message. Who uses self or the state after one holds the controller.
;;; - viewDidLayoutSubviews and the rest reach the viewport through its message, since a subclass may override it.

(const-cstr control-attrs-name "com.alien.touch.ui_measure.attrs")
(const-cstr control-sizes-name "com.alien.touch.ui_measure.sizes")
(const-cstr control-viewport-line "Alien viewport")
(const-cstr control-type-line "Alien Dynamic Type reset")
;; Constant i as a new string. One leaf for all, as --verify-ir lets no address of a constant live on over a call of another leaf.
(def- control-text ((i i64)) -> i64
  (return (cond ((= i 0) (c_string 0 control-attrs-name 134217984))
                ((= i 1) (c_string 0 control-sizes-name 134217984))
                ((= i 2) (c_string 0 control-viewport-line 134217984))
                (t (c_string 0 control-type-line 134217984)))))

;; ---- Start and end ----

;; Each initializer calls the next through a message, as a subclass may override any of them.
(def- on-init-mask ((self i64) (cmd i64) (mask i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (return (call-leaf send-2 self (field-get Host init_with_policy_mask_slab_config h) (bit-and mask 4294967295) 0))))
(def- on-init-slab ((self i64) (cmd i64) (mask i64) (cfg i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (return (call-leaf send-3 self (field-get Host init_with_profile_policy_mask_slab_config h) 0 (bit-and mask 4294967295) cfg))))
;; The rest of self belongs to the result, as for every initializer. 0 if UIKit gives no controller or there is no memory. A profile
;; or slab that the engine refuses leaves a controller whose alienHost is 0, on which every method does nothing.
(def- on-init ((self i64) (cmd i64) (profile i64) (mask i64) (cfg i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (let ((me i64 (call-leaf send-super self (field-get Host controller_class h) (field-get Host init h) 0)))
      (if (= me 0) (return 0))
      (if (= (call-leaf control-start me (bit-and profile 4294967295) (bit-and mask 4294967295) cfg) 0) (return me))
      (c_release me)
      (return 0))))

;; Makes the state of a controller. 0, or -7 without memory: then nothing is left behind.
(def- control-start ((me i64) (profile i64) (mask i64) (cfg i64)) -> i64
  (let ((s0 i64 (call-leaf state-new me)))
    (if (= s0 0) (return -7))
    (let ((s (ptr Host mut) (call-leaf to-host s0)) (dictionary i64 0))
      (set! dictionary (field-get Host class_nsmutable_dictionary s))
      (field-put! Host profile s profile)
      (field-put! Host factories s (call-leaf send dictionary (field-get Host new s)))
      (field-put! Host effect_handlers s (call-leaf send dictionary (field-get Host new s)))
      (if (or (= (field-get Host factories s) 0) (= (field-get Host effect_handlers s) 0) (!= (call-leaf state-attach me s0) 0))
        (progn (call-leaf state-free s0) (return -7)))
      (field-put! Host attr_cache s (call-leaf control-cache s 128 (call-leaf control-text 0)))
      (field-put! Host size_cache s (call-leaf control-cache s 256 (call-leaf control-text 1)))
      (field-put! Host engine s (e_create profile mask (field-get Host ops_calls s) s0 (if (= cfg 0) (field-get Host slab_max s) cfg)))
      (let ((nc i64 (c_retain (call-leaf send (field-get Host class_nsnotification_center s) (field-get Host default_center s)))))
        (call-leaf control-observe s nc (field-get Host content_size_category_did_change s) (field-get Host size_category_note s))
        (call-leaf control-observe s nc (field-get Host keyboard_will_change_frame s) (field-get Host keyboard_change_note s))
        (call-leaf control-observe s nc (field-get Host keyboard_will_hide s) (field-get Host keyboard_hide_note s))
        (c_release nc))
      (return 0))))
;; A new cache at +1. Releases name.
(def- control-cache ((h (ptr Host)) (limit i64) (name i64)) -> i64
  (let ((cache i64 (call-leaf host_font_cache h limit name))) (c_release name) (return cache)))
(def- control-observe ((s (ptr Host)) (nc i64) (sel i64) (note i64)) -> i64
  (return (msg nc (field-get Host add_observer_selector_name_object s) (field-get Host controller s) sel note 0 0.0 0.0 0.0 0.0)))

(const-cstr control-stop-link "stopAnimDisplayLink")
(const-cstr control-stop-method "stopAnimDisplayLink v@: ")
;; Keeps the ObjC selector for subclasses that intercept dealloc's display-link stop.
;; Holds the controller, but not from its dealloc, which has taken it out of the state by then.
(def- on-stop-link ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf host_anim_stop s)
      (return (call-leaf let-go c)))))
;; The engine frees itself later if a turn is still running. A hosted view that the app keeps gets its own label back. Views go last,
;; without a state on the controller, since they can run app code.
(def- on-dealloc ((self i64) (cmd i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)) (s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? h) (return 0))
    (if (not (ptr-null? s)) (field-put! Host controller s 0))
    ;; Off main the clock stops with the rest: a tick may be running on main, and UIKit wants the link's own thread.
    (if (!= (call-leaf on-main h) 0) (call-leaf send self (c_sel control-stop-link)))
    (call-leaf send-1 (call-leaf send (field-get Host class_nsnotification_center h) (field-get Host default_center h))
      (field-get Host remove_observer h) self)
    (if (not (ptr-null? s))
      (progn
        (call-leaf send (field-get Host image_session s) (field-get Host invalidate_and_cancel s))
        (call-leaf state-attach self 0)
        (let ((finish (c-fn ((x i64)) -> i64) (field-get ControlCalls finish (call-leaf to-control-calls (field-get Host control_calls h)))))
          (if (!= (call-leaf on-main h) 0) (call-fn-ptr finish (ptr-addr s))
            (c_async_f (field-get Host main_queue h) (ptr-addr s) finish)))))
    (return (call-leaf send-super self (field-get Host controller_class h) (field-get Host dealloc h) 0))))
;; Receives the existing state, not an Objective-C context. Only the owner thread can destroy the engine.
(def- control-finish ((s0 i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf to-host s0)) (i i64 0))
    (if (!= (field-get Host display_link s) 0) (call-leaf host_anim_stop s))
    (e_destroy (field-get Host engine s))
    (field-put! Host engine s 0)
    (while (>= i 0)
      (set! i (call-leaf registry-next s i))
      (if (>= i 0) (progn (call-leaf control-let-go-label s i) (set! i (+ i 1)))))
    (return (call-leaf state-free s0))))
(def- control-let-go-label ((s (ptr Host mut)) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node (call-leaf entry-node s i))))
    (if (ptr-null? n) (return 0))
    (field-put! Node keeper n 0)
    (return (call-leaf host_access_release_name n))))

(def- on-host ((self i64) (cmd i64)) -> i64 (return (call-leaf engine-of self)))

;; ---- View events ----

;; [super x] of the method whose selector is at at0 in the table. Not cmd: after a swizzle a method gets the other one's selector.
(def- control-super ((self i64) (at0 i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (return (call-leaf send-super self (field-get Host controller_class h) (call-leaf load-word (+ (ptr-addr h) at0)) 0))))
(def- on-load ((self i64) (cmd i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (let ((c i64 (c_retain self)))
      (call-leaf control-super self (offsetof Host view_did_load))
      (call-leaf send-1 (call-leaf send self (field-get Host view h)) (field-get Host set_background_color h)
        (call-leaf send (field-get Host class_uicolor h) (field-get Host system_background_color h)))
      (return (call-leaf let-go c)))))
;; Sends the viewport message to self. An int result.
(def- control-viewport ((self i64) (reset i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return -1))
    (return (sar (shl (call-leaf send-1 self (field-get Host send_viewport_request_reset h) reset) 32) 32))))
(def- on-layout ((self i64) (cmd i64)) -> i64
  (let ((c i64 (c_retain self)) (rc i64 0))
    (call-leaf control-super self (offsetof Host view_did_layout_subviews))
    (set! rc (call-leaf control-viewport self 0))
    (if (and (!= rc 0) (!= rc -1)) (call-leaf log-number (call-leaf control-text 2) rc))
    (return (call-leaf let-go c))))
(def- on-insets ((self i64) (cmd i64)) -> i64
  (let ((c i64 (c_retain self)))
    (call-leaf control-super self (offsetof Host view_safe_area_insets_did_change))
    (call-leaf control-viewport self 0)
    (return (call-leaf let-go c))))
;; Light content on a dark interface, else dark content.
(def- on-status-style ((self i64) (cmd i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 3))
    (return (if (= (call-leaf send self (field-get Host override_user_interface_style h)) 2) 1 3))))

;; ---- Viewport ----

(def- control-i32 ((x i64)) -> i64 (return (sar (shl x 32) 32)))
;; The ObjC debug assertion cannot unwind through Alien. Refuse before touching main-thread state in every build.
(def- control-main () -> i64 (return (c_main_thread)))
;; Sends size, insets and scale of the view to the engine. -1 without an engine, a window or a width.
(def- on-viewport ((self i64) (cmd i64) (reset i64)) -> i64
  (if (= (call-leaf control-main) 0) (return -20))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return -1))
    (let* ((c i64 (call-leaf host-hold s)) (view i64 (c_retain (call-leaf send self (field-get Host view_if_loaded s)))) (rc i64 (call-leaf viewport-held s view reset)))
      (c_release view)
      (call-leaf let-go c)
      (return rc))))
;; The view is held too: an app's own view can answer bounds with code that puts another one in its place.
(def- viewport-held ((s (ptr Host mut)) (view i64) (reset i64)) -> i64
  (progn
    (if (or (= (field-get Host engine s) 0) (= (call-leaf send view (field-get Host window s)) 0)) (return -1))
    (alloca-fixed r (array f64 4)
      (alloca-fixed p (array f64 8)
        (call-leaf bounds s view r)
        (if (= (f64-le (ptr-load-f64 r 2) 0.0) 1) (return -1))
        (call-leaf safe-insets s view r)
        (ptr-put-f64! p 2 (ptr-load-f64 r 0)) (ptr-put-f64! p 3 (ptr-load-f64 r 2))
        (ptr-put-f64! p 4 (ptr-load-f64 r 1)) (ptr-put-f64! p 5 (ptr-load-f64 r 3))
        ;; A stock Back bar keeps to the safe area, also after a turn of the phone.
        (call-leaf host_present_layout s (ptr-load-f64 r 0) (ptr-load-f64 r 1) (ptr-load-f64 r 2) (ptr-load-f64 r 3))
        (call-leaf bounds s view r) (ptr-put-f64! p 0 (ptr-load-f64 r 2))
        (call-leaf bounds s view r) (ptr-put-f64! p 1 (ptr-load-f64 r 3))
        (ptr-put-f64! p 6 (ptr-load-f64 (ptr-field Host keyboard s) 0))
        (ptr-put-f64! p 7 (call-leaf get-f (ptr-addr s) (call-leaf send view (field-get Host trait_collection s)) (field-get Host display_scale s)))
        (alloca-fixed q (array u32 8)
          (l_q4_vec p q 8)
          (let ((scale i64 (call-leaf control-i32 (ptr-load-u32 q 7))))
          (field-put! Host scale_q4 s (if (< scale 16) 16 scale))
          (return (call-leaf control-send s q (if (= (bit-and reset 255) 0) 0 1)))))))))
;; q is width, height, top, bottom, left, right and keyboard. Only AM_PROFILE_WAVE3_V1 takes the last three, and a deep link that came
;; before the first viewport starts once one is there.
(def- control-send ((s (ptr Host mut)) (q (ptr u32) :borrowed) (reset i64)) -> i64
  (let ((w i64 (call-leaf control-i32 (ptr-load-u32 q 0))) (ht i64 (call-leaf control-i32 (ptr-load-u32 q 1))) (top i64 (call-leaf control-i32 (ptr-load-u32 q 2))) (bottom i64 (call-leaf control-i32 (ptr-load-u32 q 3)))
        (left i64 (call-leaf control-i32 (ptr-load-u32 q 4))) (right i64 (call-leaf control-i32 (ptr-load-u32 q 5))) (keys i64 (call-leaf control-i32 (ptr-load-u32 q 6))) (rc i64 0)
        (e i64 (field-get Host engine s)) (scale i64 (field-get Host scale_q4 s)) (insets i64 (if (= (field-get Host profile s) 1) 1 0)))
    (cond ((= insets 1) (set! rc (e_send_viewport_insets e w ht top bottom left right keys scale reset 0)))
          ((= reset 1) (set! rc (e_send_viewport_reset e w ht top bottom scale)))
          (t (set! rc (e_send_viewport e w ht top bottom scale))))
    (call-leaf effect-flush s)
    (if (and (= insets 1) (= rc 0)) (if (= (e_drain_link e 0) 0) (call-leaf effect-flush s)))
    (return rc)))

;; ---- Notes: Dynamic Type and the keyboard ----

;; Another text size: forgets what was measured, sets every font again and asks for a full layout.
(def- on-size-category ((self i64) (cmd i64) (note i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)) (i i64 0) (rc i64 0))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf send (field-get Host attr_cache s) (field-get Host remove_all_objects s))
      (call-leaf send (field-get Host size_cache s) (field-get Host remove_all_objects s))
      (field-put! Host theme_switching s 0)
      (while (>= i 0)
        (set! i (call-leaf registry-next s i))
        (if (>= i 0) (progn (call-leaf control-font s i) (set! i (+ i 1)))))
      (set! rc (e_invalidate_measure (field-get Host engine s)))
      (if (= rc 0) (set! rc (call-leaf control-viewport self 1)))
      (if (!= rc 0) (call-leaf log-number (call-leaf control-text 3) rc))
      (return (call-leaf let-go c)))))
(def- control-font ((s (ptr Host mut)) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node (call-leaf entry-node s i))))
    (if (ptr-null? n) (return 0))
    (call-leaf node-retain n)
    (call-leaf host_font_apply n)
    (return (call-leaf node-release n))))

;; Height of the docked keyboard over the view, 0 for a floating one. A note comes on the thread that posts it.
(def- on-keyboard-change ((self i64) (cmd i64) (note i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf keyboard-held s self note)
      (return (call-leaf let-go c)))))
(def- keyboard-held ((s (ptr Host mut)) (self i64) (note i64)) -> i64
  (let ((value i64 (call-leaf send-1 (call-leaf send note (field-get Host user_info s)) (field-get Host object_for_key s) (field-get Host keyboard_end_key s))))
    (if (= value 0) (return 0))
    (let ((loaded i64 (call-leaf send self (field-get Host view_if_loaded s))))
      (if (= (call-leaf send loaded (field-get Host window s)) 0) (return 0)))
    (let ((view i64 (c_retain (call-leaf send self (field-get Host view s)))))
      (alloca-fixed k (array f64 4)
        (call-leaf rect-value s value k)
        (call-leaf rect-from-window s view k)
        (c_release view)
        (alloca-fixed b (array f64 4)
          (call-leaf bounds s (call-leaf send self (field-get Host view s)) b)
          (let ((width f64 (ptr-load-f64 b 2)))
            (call-leaf bounds s (call-leaf send self (field-get Host view s)) b)
            (ptr-put-f64! (ptr-field Host keyboard s) 0
              (l_kb_inset width (ptr-load-f64 b 3) (ptr-load-f64 k 1) (ptr-load-f64 k 2) (ptr-load-f64 k 3)))))))
    (call-leaf control-viewport self 0)
    (return 0)))
(def- on-keyboard-hide ((self i64) (cmd i64) (note i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (ptr-put-f64! (ptr-field Host keyboard s) 0 0.0)
    (call-leaf control-viewport self 0)
    (return 0)))

;; ---- Allowed hosts and deep links ----

;; A set of an array's strings, borrowed. 0 for no array, which allows no host.
(def- control-set ((s (ptr Host)) (hosts i64)) -> i64
  (if (= hosts 0) (return 0))
  (return (call-leaf send-1 (field-get Host class_nsset s) (field-get Host set_with_array s) hosts)))
(def- on-image-hosts ((self i64) (cmd i64) (hosts i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (c_store (ptr-field Host image_hosts s) (call-leaf control-set s hosts))
      (return (call-leaf let-go c)))))
(def- on-link-hosts ((self i64) (cmd i64) (hosts i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (c_store (ptr-field Host link_hosts s) (call-leaf control-set s hosts))
      (return (call-leaf let-go c)))))

;; 1 if the app took the link. The leaf reads the raw text, since NSURL's path is already decoded: a route with an escape, a query, a
;; port or a user is refused, and so is a host that is not the allowed one byte for byte. 2,048 bytes is the limit of a route; the
;; check on UTF-16 units keeps a huge link from being converted first.
(def- on-link ((self i64) (cmd i64) (url i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let* ((c i64 (call-leaf host-hold s)) (taken i64 (call-leaf link-held s url)))
      (call-leaf let-go c)
      (return taken))))
(def- link-held ((s (ptr Host mut)) (url i64)) -> i64
  (let ((host i64 (call-leaf send url (field-get Host host s))))
    (if (= host 0) (return 0))
    (if (or (= (field-get Host engine s) 0) (= (bit-and (call-leaf send-1 (field-get Host link_hosts s) (field-get Host contains_object s) host) 255) 0)) (return 0))
    (let ((raw i64 (call-leaf send url (field-get Host absolute_string s))))
      (if (> (call-leaf send raw (field-get Host length s)) (+ 2056 (call-leaf send host (field-get Host length s)))) (return 0))
      (let ((r i64 (call-leaf send-1 raw (field-get Host data_using_encoding s) 4)) (d i64 (call-leaf send-1 host (field-get Host data_using_encoding s) 4)))
        (return (call-fn-ptr (field-get LinkWords f (call-leaf to-link-words (+ (field-get Host control_calls s) (offsetof ControlCalls link_bytes))))
                  (ptr-addr s) (call-leaf send r (field-get Host bytes s)) (call-leaf send r (field-get Host length s))
                  (call-leaf send d (field-get Host bytes s)) (call-leaf send d (field-get Host length s))))))))
;; link_bytes as its caller sees it: two slices are two addresses and two lengths.
(struct-layout LinkWords (f (c-fn ((s i64) (raw i64) (raw_n i64) (host i64) (host_n i64)) -> i64)))
(def- to-link-words ((p c-ptr)) -> (ptr LinkWords) (return (ptr-cast p (ptr LinkWords))))
(def- on-link-bytes ((s0 i64) (raw (slice u8)) (host (slice u8))) -> i64
  (let* ((s (ptr Host mut) (call-leaf to-host s0)) (e i64 (field-get Host engine s)) (path i64 (l_deep_route raw host)) (rc i64 0))
    (if (< path 0) (return 0))
    (if (= path 0)
      (progn
        (if (= (bit-and (e_valid_link_route (bytes "/")) 255) 0) (return 0))
        (set! rc (e_enqueue_link e (bytes "/"))))
      (progn
        (slice-sub route raw path (- (len raw) path))
        (if (= (bit-and (e_valid_link_route route) 255) 0) (return 0))
        (set! rc (e_enqueue_link e route))))
    ;; From here on the link is taken, even if it waits for the app's code or a viewport.
    (if (!= rc 0) (return 0))
    (e_drain_link e 0)
    (call-leaf effect-flush s)
    (return 1)))

;; ---- App code ----

(def- on-aot ((self i64) (cmd i64) (vtable i64)) -> i64
  (let* ((c i64 (c_retain self)) (rc i64 (e_register_aot (call-leaf engine-of self) vtable)))
    (call-leaf let-go c)
    (return rc)))

;; C functions that only some builds have, so host_c.als must not name them: the link would fail. The shell compiles with the app's
;; configuration and passes their addresses, 0 for a missing one. host_dev.als describes the words after the first, and is behind the last.
(struct-layout Optional (load_bytecode (c-fn ((h i64) (p i64) (n i64)) -> i32)) (reload (array i64 7)) (dev (c-fn ((m i64) (variable i64)) -> i64)))
(def- to-optional ((p c-ptr)) -> (ptr Optional) (return (ptr-cast p (ptr Optional))))
;; Word i of the list, 0 if this build leaves the function out.
(def- optional-word ((h (ptr Host)) (i i64)) -> i64 (return (call-leaf call-word (field-get Host optional h) (* 8 i))))
;; Not a method in an AOT-only build.
(def- on-bytecode ((self i64) (cmd i64) (data i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (or (ptr-null? h) (= (call-leaf optional-word h 0) 0)) (return -1))
    (let* ((c i64 (c_retain self)) (p i64 (call-leaf send data (field-get Host bytes h))) (n i64 (call-leaf send data (field-get Host length h)))
           (rc i64 (call-fn-ptr (field-get Optional load_bytecode (call-leaf to-optional (field-get Host optional h))) (call-leaf engine-of self) p n)))
      (call-leaf let-go c)
      (return rc))))

;; ---- Methods ----

;; Types as Clang spells them for the header, here and in the other parts.
(const-cstr control-methods "initWithPolicyMask: @@:I initWithPolicyMask:slabConfig: @@:Ir^{?=IIIIIIIIIIIIIIIII} initWithProfile:policyMask:slabConfig: @@:IIr^{?=IIIIIIIIIIIIIIIII} dealloc v@: alienHost ^{AmIosHost=}@: viewDidLoad v@: viewDidLayoutSubviews v@: viewSafeAreaInsetsDidChange v@: preferredStatusBarStyle q@: sendViewportRequestReset: i@:B contentSizeCategoryDidChange: v@:@ keyboardWillChangeFrame: v@:@ keyboardWillHide: v@:@ setAllowedImageHosts: v@:@ setAllowedDeepLinkHosts: v@:@ handleDeepLinkURL: B@:@ registerAotModule: i@:r^{?=IIQ*II^?^?^?^?^?} ")
(const-cstr control-load-method "loadBytecodeData: i@:@ ")
(struct-layout ControlCalls
  (init_mask (c-fn ((self i64) (cmd i64) (mask i64)) -> i64))
  (init_slab (c-fn ((self i64) (cmd i64) (mask i64) (cfg i64)) -> i64))
  (init (c-fn ((self i64) (cmd i64) (profile i64) (mask i64) (cfg i64)) -> i64))
  (dealloc (c-fn ((self i64) (cmd i64)) -> i64))
  (host (c-fn ((self i64) (cmd i64)) -> i64))
  (load (c-fn ((self i64) (cmd i64)) -> i64))
  (layout (c-fn ((self i64) (cmd i64)) -> i64))
  (insets (c-fn ((self i64) (cmd i64)) -> i64))
  (status_style (c-fn ((self i64) (cmd i64)) -> i64))
  (viewport (c-fn ((self i64) (cmd i64) (reset i64)) -> i64))
  (size_category (c-fn ((self i64) (cmd i64) (note i64)) -> i64))
  (keyboard_change (c-fn ((self i64) (cmd i64) (note i64)) -> i64))
  (keyboard_hide (c-fn ((self i64) (cmd i64) (note i64)) -> i64))
  (image_hosts (c-fn ((self i64) (cmd i64) (hosts i64)) -> i64))
  (link_hosts (c-fn ((self i64) (cmd i64) (hosts i64)) -> i64))
  (link (c-fn ((self i64) (cmd i64) (url i64)) -> i64))
  (aot (c-fn ((self i64) (cmd i64) (vtable i64)) -> i64))
  (bytecode (c-fn ((self i64) (cmd i64) (data i64)) -> i64))
  (link_bytes (c-fn ((s i64) (raw (slice u8)) (host (slice u8))) -> i64))
  (finish (c-fn ((s0 i64)) -> i64))
  (stop_link (c-fn ((self i64) (cmd i64)) -> i64)))
(def- to-control-calls ((p c-ptr)) -> (ptr ControlCalls mut) (return (ptr-cast p (ptr ControlCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_control_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ControlCalls))))
    (if (= p 0) (return -1))
    (field-put! Host control_calls m p)
    (let ((t0 (ptr ControlCalls mut) (call-leaf to-control-calls p)))
      (field-put! ControlCalls init_mask t0 (leaf-addr on-init-mask)) (field-put! ControlCalls init_slab t0 (leaf-addr on-init-slab))
      (field-put! ControlCalls init t0 (leaf-addr on-init)) (field-put! ControlCalls dealloc t0 (leaf-addr on-dealloc))
      (field-put! ControlCalls host t0 (leaf-addr on-host)) (field-put! ControlCalls load t0 (leaf-addr on-load))
      (field-put! ControlCalls layout t0 (leaf-addr on-layout)) (field-put! ControlCalls insets t0 (leaf-addr on-insets))
      (field-put! ControlCalls status_style t0 (leaf-addr on-status-style)) (field-put! ControlCalls viewport t0 (leaf-addr on-viewport))
      (field-put! ControlCalls size_category t0 (leaf-addr on-size-category)) (field-put! ControlCalls keyboard_change t0 (leaf-addr on-keyboard-change))
      (field-put! ControlCalls keyboard_hide t0 (leaf-addr on-keyboard-hide)) (field-put! ControlCalls image_hosts t0 (leaf-addr on-image-hosts))
      (field-put! ControlCalls link_hosts t0 (leaf-addr on-link-hosts)) (field-put! ControlCalls link t0 (leaf-addr on-link))
      (field-put! ControlCalls aot t0 (leaf-addr on-aot)) (field-put! ControlCalls bytecode t0 (leaf-addr on-bytecode))
      (field-put! ControlCalls link_bytes t0 (leaf-addr on-link-bytes))
      (field-put! ControlCalls finish t0 (leaf-addr control-finish))
      (field-put! ControlCalls stop_link t0 (leaf-addr on-stop-link)))
    (if (!= (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words (+ p (offsetof ControlCalls stop_link))) control-stop-method 1) 0)
      (return -1))
    (if (!= (call-leaf optional-word m 0) 0)
      (if (!= (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words (+ p (offsetof ControlCalls bytecode))) control-load-method 1) 0)
        (return -1)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) control-methods 17))))
