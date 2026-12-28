;;; ext/touch/ios/host/host_tree.als -- Tree operations.
;;;
;;; - host_ops.als holds the nodes that an operation names, and the controller. It checks ids and places.
;;; - A view that leaves the window, or goes, can run app code: a hosted view below it, or a delegate. That code may destroy the node, its
;;;   parent or all nodes. So a step that names a node by id, or gives a view to a pool, asks again whether the node is still registered.

;; Holds a node and its controller while a function sends messages to it. op-leave lets go of both.
(def- tree-hold ((n (ptr Node mut))) -> i64 (c_retain (field-get Node keeper n)) (return (call-leaf node-retain n)))
;; 1 while n is the registered node of its id.
(def- tree-has ((n (ptr Node))) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (return (if (= (ptr-addr (call-leaf find-serial s (field-get Node id n) (field-get Node serial n))) (ptr-addr n)) 1 0))))

;; ---- Unused views: pool 1 labels, 2 images, 3 boxes ----

;; The last view of a pool at +1, 0 for none.
(def- pool-pop ((s (ptr Host mut)) (pool i64)) -> i64
  (if (or (< pool 1) (> pool 3)) (return 0))
  (let ((count i64 (field-at Host pool_counts s pool)))
    (if (= count 0) (return 0))
    (field-at-put! Host pool_counts s pool (- count 1))
    (return (call-leaf pool-take s (+ (* 64 (- pool 1)) (- count 1))))))
(def- pool-take ((s (ptr Host mut)) (i i64)) -> i64
  (let ((view i64 (field-at Host pool_views s i))) (field-at-put! Host pool_views s i 0) (return view)))
;; 1 if a pool takes one more view. Pool 0 takes none.
(def- pool-room ((s (ptr Host)) (pool i64)) -> i64
  (if (or (< pool 1) (> pool 3)) (return 0))
  (return (if (< (field-at Host pool_counts s pool) 64) 1 0)))
(def- pool-push ((s (ptr Host mut)) (pool i64) (view i64)) -> i64
  (if (= (call-leaf pool-room s pool) 0) (return -1))
  (let ((count i64 (field-at Host pool_counts s pool)))
    (field-at-put! Host pool_counts s pool (+ count 1))
    (return (call-leaf pool-put s (+ (* 64 (- pool 1)) count) (c_retain view)))))
(def- pool-put ((s (ptr Host mut)) (i i64) (view i64)) -> i64 (field-at-put! Host pool_views s i view) (return 0))

;; Gives a view of a pool the state of a new one. -1 without a new one to read, and then the view must not be used again. UIKit computes
;; whether a view is a VoiceOver element until that is set, so only host_access.als writes it. Host.m 495-518.
(def- pool-reset ((s (ptr Host mut)) (v i64) (pool i64)) -> i64
  (let ((d i64 (call-leaf unused-like s v)))
    (if (= d 0) (return -1))
    (call-leaf send-1 v (field-get Host set_gesture_recognizers s) 0)
    (if (= pool 2) (call-leaf send-1 v (field-get Host set_image s) 0))
    (if (= pool 1) (call-leaf send-1 v (field-get Host set_text s) 0))
    (call-leaf pool-reset-transform s v)
    (call-leaf send-f v (field-get Host set_alpha s) 1.0)
    (call-leaf send-1 v (field-get Host set_clips_to_bounds s) 0)
    (call-leaf send-1 v (field-get Host set_hidden s) 0)
    (call-leaf send-1 v (field-get Host set_user_interaction_enabled s) (bit-and (call-leaf send d (field-get Host is_user_interaction_enabled s)) 255))
    (call-leaf send-1 v (field-get Host set_opaque s) (bit-and (call-leaf send d (field-get Host is_opaque s)) 255))
    (call-leaf send-1 v (field-get Host set_background_color s) (call-leaf send d (field-get Host background_color s)))
    (call-leaf send-1 v (field-get Host set_tint_color s) 0)
    (call-leaf send-1 v (field-get Host set_tag s) 0)
    (call-leaf send-f4 v (field-get Host set_frame s) 0.0 0.0 0.0 0.0)
    (call-leaf send-1 v (field-get Host set_autoresizing_mask s) 0)
    (let ((redraw i64 (call-leaf pool-reset-layer s (call-leaf send v (field-get Host layer s)) (call-leaf send d (field-get Host layer s)) pool)))
      (call-leaf send-1 v (field-get Host set_accessibility_traits s) (call-leaf send d (field-get Host accessibility_traits s)))
      (call-leaf send-1 v (field-get Host set_accessibility_view_is_modal s) 0)
      (call-leaf send-1 v (field-get Host set_accessibility_elements_hidden s) 0)
      (call-leaf send-1 v (field-get Host set_accessibility_identifier s) 0)
      (call-leaf send-1 v (field-get Host set_accessibility_value s) 0)
      (call-leaf send-1 v (field-get Host set_accessibility_hint s) 0)
      (call-leaf send-1 v (field-get Host set_accessibility_label s) 0)
      (if (!= redraw 0) (call-leaf send v (field-get Host set_needs_display s))))
    (return 0)))
;; The identity.
(def- pool-reset-transform ((s (ptr Host mut)) (v i64)) -> i64
  (alloca-fixed six (array f64 6)
    (ptr-put-f64! six 0 1.0) (ptr-put-f64! six 1 0.0) (ptr-put-f64! six 2 0.0) (ptr-put-f64! six 3 1.0) (ptr-put-f64! six 4 0.0) (ptr-put-f64! six 5 0.0)
    (return (call-leaf set-transform s v six))))
(def- pool-reset-shadow ((s (ptr Host mut)) (ly i64) (dl i64)) -> i64
  (alloca-fixed o (array f64 2)
    (call-leaf shadow-offset s dl o)
    (return (call-leaf send-f2 ly (field-get Host set_shadow_offset s) (ptr-load-f64 o 0) (ptr-load-f64 o 1)))))
;; The same for its layer. 1 if a box had contents and must draw again.
(def- pool-reset-layer ((s (ptr Host mut)) (ly i64) (dl i64) (pool i64)) -> i64
  (let ((redraw i64 (if (= pool 3) (if (= (call-leaf send ly (field-get Host contents s)) 0) 0 1) 0)))
    (call-leaf send-1 ly (field-get Host set_contents s) 0)
    (call-leaf send-f32 (ptr-addr s) ly (field-get Host set_shadow_opacity s) 0.0)
    (call-leaf send-f ly (field-get Host set_zposition s) 0.0)
    (call-leaf send-f ly (field-get Host set_border_width s) 0.0)
    (call-leaf send-f ly (field-get Host set_corner_radius s) 0.0)
    (call-leaf send-1 ly (field-get Host set_corner_curve s) (call-leaf send dl (field-get Host corner_curve s)))
    (call-leaf send-1 ly (field-get Host set_border_color s) (call-leaf send dl (field-get Host border_color s)))
    (call-leaf send-f ly (field-get Host set_shadow_radius s) (call-leaf get-f (ptr-addr s) dl (field-get Host shadow_radius s)))
    (call-leaf pool-reset-shadow s ly dl)
    (call-leaf send-1 ly (field-get Host set_shadow_color s) (call-leaf send dl (field-get Host shadow_color s)))
    (call-leaf send-1 ly (field-get Host set_shadow_path s) 0)
    (call-leaf send-1 ly (field-get Host set_mask s) 0)
    (call-leaf send ly (field-get Host remove_all_animations s))
    (return redraw)))

;; ---- Reset ----

;; Takes the view of a node off the screen, with everything that could still call back for it. The caller holds n. Clear pending focus
;; before resigning or calling into the app, not merely when the registry finally forgets the node. Host.m 458-470.
(def- tree-detach ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (kind i64 (field-get Node kind n)))
    (if (or (ptr-null? s) (!= (field-get Node tree_detaching n) 0)) (return 0))
    (field-put! Node tree_detaching n 1)
    (field-put! Node shown_parent n 0)
    (if (= (field-get Host pending_focus s) (ptr-addr n)) (field-put! Host pending_focus s 0))
    ;; Fields and the two scroll views are the kinds with a delegate.
    (if (or (= kind 6) (= kind 8) (= kind 9)) (call-leaf send-1 view (field-get Host set_delegate s) 0))
    (if (!= (bit-and (call-leaf send view (field-get Host is_first_responder s)) 255) 0) (call-leaf send view (field-get Host resign_first_responder s)))
    (call-leaf mark-view s view 0)
    (if (= kind 12) (call-leaf host_native_unmount n))
    (call-leaf host_image_cancel n)
    (call-leaf send (field-get Node refresh n) (field-get Host end_refreshing s))
    (call-leaf send (field-get Node blur n) (field-get Host remove_from_superview s))
    ;; App code destroyed the node: another one may have the view.
    ;; Recursive destroy cannot recycle this view before the current detach returns. A nested reset may already have cleared the registry.
    (call-leaf send view (field-get Host remove_from_superview s))
    (field-put! Node tree_detaching n 0)
    (return 0)))
;; Detaches every node. If app code changes the registry meanwhile, the walk starts again: a node that is already detached costs only
;; messages that change nothing.
(def- tree-detach-all ((s (ptr Host mut))) -> i64
  (let ((i i64 (call-leaf registry-next s 0)))
    (while (>= i 0)
      (let ((n (ptr Node mut) (call-leaf to-node (call-leaf entry-node s i))) (count i64 (field-get Host node_count s)) (last i64 (field-get Host last_serial s)))
        (call-leaf node-retain n)
        (call-leaf tree-detach n)
        (call-leaf node-release n)
        (set! i (call-leaf registry-next s (if (and (= count (field-get Host node_count s)) (= last (field-get Host last_serial s))) (+ i 1) 0)))))
    (return 0)))

;; Empties the host. Callbacks and animations are held back meanwhile. Host.m 471-488.
(def- host_tree_reset ((s (ptr Host mut))) -> i64
  (if (or (ptr-null? s) (!= (field-get Host tree_resetting s) 0)) (return 0))
  (field-put! Host tree_resetting s 1)
  (field-put! Host tree_reset_serial s (+ (field-get Host tree_reset_serial s) 1))
  (let ((before i64 (field-get Host suppressed s)) (pool i64 0))
    (field-put! Host suppressed s 1) (field-put! Host still s 1)
    (call-leaf host_anim_reset s)
    (call-leaf tree-detach-all s)
    (call-leaf host_present_drop_modals s 0)
    (call-leaf registry-clear s)
    (while (< pool 4) (call-leaf pool-forget s pool) (set! pool (+ pool 1)))
    (call-leaf release-words (+ (ptr-addr s) (offsetof Host pool_views)) 192)
    (c_store (ptr-field Host root_view s) 0)
    (field-put! Host still s 0) (field-put! Host suppressed s before) (field-put! Host tree_resetting s 0)
    (return 0)))
(def- pool-forget ((s (ptr Host mut)) (pool i64)) -> i64 (field-at-put! Host pool_counts s pool 0) (return 0))

;; ---- Create and destroy ----

;; A view for a plan of the kind_bits_v2 leaf at +1, from its pool if that has one. 0 if UIKit gives none.
(def- tree-new-view ((s (ptr Host mut)) (plan i64)) -> i64
  (let ((class i64 (bit-and (shr plan 4) 7)))
    ;; UIButtonTypeCustom.
    (if (= class 2) (return (c_retain (call-leaf send-1 (field-get Host class_uibutton s) (field-get Host button_with_type s) 0))))
    (let ((old i64 (call-leaf pool-pop s (bit-and (shr plan 7) 3))))
      (if (!= old 0) (return old))
      (return (call-leaf send
                (cond ((= class 1) (field-get Host class_uilabel s)) ((= class 3) (field-get Host class_uitext_field s)) ((= class 4) (field-get Host class_uiswitch s))
                      ((= class 5) (field-get Host class_uiimage_view s)) ((= class 6) (field-get Host class_uiscroll_view s)) (t (field-get Host class_uiview s)))
                (field-get Host new s))))))
;; What a view of each class needs before its first property. Event masks are UIControlEvents. Host.m 566-592.
(def- tree-prepare ((s (ptr Host mut)) (view i64) (class i64)) -> i64
  (let ((controller i64 (field-get Host controller s)) (target i64 (field-get Host add_target_action_for_control_events s)) (color0 i64 (field-get Host class_uicolor s)))
    (cond
      ((= class 1)
        (call-leaf send-1 view (field-get Host set_number_of_lines s) 0)
        (call-leaf send-1 view (field-get Host set_text_color s) (call-leaf send color0 (field-get Host label_color s)))
        ;; NSTextAlignmentNatural.
        (call-leaf send-1 view (field-get Host set_text_alignment s) 4))
      ((= class 2)
        ;; Normal and disabled titles. Touch down, then up inside, up outside and cancel.
        (call-leaf send-2 view (field-get Host set_title_color_for_state s) (call-leaf send color0 (field-get Host label_color s)) 0)
        (call-leaf send-2 view (field-get Host set_title_color_for_state s) (call-leaf send color0 (field-get Host tertiary_label_color s)) 2)
        (call-leaf send-3 view target controller (field-get Host button_touch_down s) 1)
        (call-leaf send-3 view target controller (field-get Host button_touch_up s) 448))
      ((= class 3)
        ;; Off until a handler is bound. Editing changed, and ended by the return key.
        (call-leaf send-1 view (field-get Host set_enabled s) 0)
        (call-leaf send-1 view (field-get Host set_delegate s) controller)
        (call-leaf send-3 view target controller (field-get Host control_changed s) 655360))
      ;; Value changed.
      ((= class 4) (call-leaf send-3 view target controller (field-get Host control_changed s) 4096))
      ;; UIViewContentModeScaleAspectFit.
      ((= class 5) (call-leaf send-1 view (field-get Host set_content_mode s) 1))
      ((= class 6)
        ;; UIScrollViewContentInsetAdjustmentNever.
        (call-leaf send-1 view (field-get Host set_content_inset_adjustment_behavior s) 2)
        (call-leaf send-1 view (field-get Host set_delegate s) controller)))
    (return 0)))
;; The traits that a view keeps under those of its role: static text, image, or UIKit's own without `not enabled`.
(def- tree-intrinsic ((s (ptr Host)) (view i64) (kind i64)) -> i64
  (cond
    ((= kind 4) (return (field-at Host traits_rest s 4)))
    ((= kind 7) (return (field-at Host traits_rest s 1))))
  (return (bit-and (call-leaf send view (field-get Host accessibility_traits s)) (bit-xor (field-at Host traits_rest s 7) -1))))

;; Creates the view of a node. -7 without memory, with the tree unchanged. committed_text stays 0, which its readers take for "".
;; Host.m 552-605.
(def- host_tree_create ((s (ptr Host mut)) (id i64) (kind i64)) -> i64
  (if (or (= id 0) (not (ptr-null? (call-leaf find-node s id)))) (return -1))
  (if (!= (call-leaf registry-reserve s) 0) (return -7))
  (let* ((reset0 i64 (field-get Host tree_reset_serial s)) (plan i64 (l_kind_bits_v2 kind)) (n (ptr Node mut) (call-leaf node-new s id kind 0)) (view i64 (if (ptr-null? n) 0 (call-leaf tree-new-view s plan))))
    (if (= view 0) (progn (call-leaf node-release n) (return -7)))
    (field-put! Node view n view)
    (call-leaf tree-prepare s view (bit-and (shr plan 4) 7))
    (field-put! Node clips n (if (= (bit-and (call-leaf send view (field-get Host clips_to_bounds s)) 255) 0) 0 1))
    (l_list_state (ptr-field Node list_parked n) 0 0 (bit-and plan 512) 0 0)
    (l_prop_state (ptr-field Node props_mask n) 1 0 0)
    (field-put! Node intrinsic n (call-leaf tree-intrinsic s view kind))
    (call-leaf host_access_sync n)
    (field-put! Host last_mount s (+ (field-get Host last_mount s) 1))
    (field-put! Node mount_gen n (field-get Host last_mount s))
    ;; Again, in case a message ran code that made the same node.
    (if (!= (field-get Host tree_reset_serial s) reset0) (progn (call-leaf node-release n) (return 0)))
    (if (not (ptr-null? (call-leaf find-node s id))) (progn (call-leaf node-release n) (return -1)))
    (if (!= (call-leaf registry-reserve s) 0) (progn (call-leaf node-release n) (return -7)))
    (if (!= (call-leaf registry-add s (ptr-addr n)) 0) (progn (call-leaf node-release n) (return -1)))
    (call-leaf mark-view s view id)
    (if (= (bit-and plan 1) 0) (return 0))
    (call-leaf tree-hold n)
    (call-leaf host_font_apply n)
    (return (call-leaf op-leave n 0))))

;; Destroys a node, and keeps its view for another one if it is plain and empty. A parent that still lists the node keeps it. Host.m 606-620.
(def- host_tree_destroy ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (pool i64 (bit-and (shr (l_kind_bits_v2 (field-get Node kind n)) 1) 3)))
    (if (ptr-null? s) (return -1))
    (if (!= (field-get Node tree_detaching n) 0)
      (progn
        ;; A nested destroy can retire the id, but must not give away a view UIKit is still using.
        (if (= (field-get Host root_view s) view) (c_store (ptr-field Host root_view s) 0))
        (return (call-leaf registry-erase s (field-get Node id n)))))
    (call-leaf tree-detach n)
    ;; App code destroyed it first. Its view may be in a pool or in use again.
    (if (= (call-leaf tree-has n) 0) (return 0))
    (if (= (field-get Host root_view s) view) (c_store (ptr-field Host root_view s) 0))
    ;; A destroyed child may remain in its parent's logical list. Never give its view to a new node while that reference exists.
    (if (and (= (call-leaf pool-room s pool) 1)
             (= (call-leaf send (call-leaf send view (field-get Host subviews s)) (field-get Host count s)) 0)
             (= (call-leaf send (field-get Node chrome_role n) (field-get Host length s)) 0)
             (= (field-get Node parent n) 0)
             (= (call-leaf tree-pool-reset n pool) 0)
             (= (call-leaf tree-has n) 1))
      (call-leaf pool-push s pool view))
    (if (= (call-leaf tree-has n) 1) (call-leaf registry-erase s (field-get Node id n)))
    (return 0)))

;; Pool reset sends messages too: a callback must not recursively destroy and hand out the same view.
(def- tree-pool-reset ((n (ptr Node mut)) (pool i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (or (ptr-null? s) (= (call-leaf tree-has n) 0)) (return -1))
    (field-put! Node tree_detaching n 1)
    (let ((rc i64 (call-leaf pool-reset s (field-get Node view n) pool)))
      (field-put! Node tree_detaching n 0)
      (return rc))))

;; ---- Root and children ----

;; Shows node id as the root, or nothing for 0. Host.m 623-635.
(def- host_tree_root ((s (ptr Host mut)) (id i64)) -> i64
  (let ((old i64 (field-get Host root_view s)) (request i64 (+ (field-get Host root_serial s) 1)) (reset0 i64 (field-get Host tree_reset_serial s)))
    ;; Give the field's reference away before a callback can request another root.
    (field-put! Host root_serial s request)
    (field-put! Host root_view s 0)
    (call-leaf send old (field-get Host remove_from_superview s))
    (c_release old)
    (if (or (= id 0) (!= request (field-get Host root_serial s)) (!= reset0 (field-get Host tree_reset_serial s))) (return 0))
    (let ((n (ptr Node mut) (call-leaf find-node s id)))
      (if (ptr-null? n) (return -1))
      (call-leaf tree-hold n)
      (c_store (ptr-field Host root_view s) (field-get Node view n))
      ;; The first use of the controller's view loads it, which runs viewDidLoad.
      (let ((parent i64 (call-leaf send (field-get Host controller s) (field-get Host view s))))
        (if (and (= (call-leaf tree-has n) 1) (= (field-get Host root_view s) (field-get Node view n)) (= request (field-get Host root_serial s)))
          (progn
            (field-put! Node shown_parent n 0)
            (call-leaf send-2 parent (field-get Host insert_subview_at_index s) (field-get Node view n) 0)
            (if (= request (field-get Host root_serial s)) (call-leaf host_frame_apply n)))))
      (return (call-leaf op-leave n 0)))))

;; 1 if the node at address k is n or above it. UIKit throws for a view inside itself.
(def- tree-inside ((n (ptr Node)) (k i64)) -> i64
  (let ((up i64 (ptr-addr n)))
    (while (!= up 0)
      (if (= up k) (return 1))
      (let ((x (ptr Node mut) (call-leaf to-node up))) (set! up (field-get Node parent x))))
    (return 0)))
;; 1 if k has a parent or is the root on the screen.
(def- tree-placed ((k (ptr Node))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of k)))
    (if (or (ptr-null? s) (!= (field-get Node parent k) 0)) (return 1))
    (return (if (and (!= (field-get Host root_view s) 0) (= (field-get Host root_view s) (field-get Node view k))) 1 0))))
(def- tree-has-z ((n (ptr Node))) -> i64 (return (if (= (call-leaf prop n 9) 0) 0 1)))
;; 1 if the view of k sits in the view of n.
(def- tree-shows ((n (ptr Node)) (k (ptr Node))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (or (ptr-null? s) (ptr-null? k)) (return 0))
    (return (if (= (call-leaf send (field-get Node view k) (field-get Host superview s)) (field-get Node view n)) 1 0))))

;; Inserts the child at address k into n at place i. -7 without memory, and -1 for a child that is somewhere already, with the tree
;; unchanged. The engine inserts only nodes that it has just made. Host.m 651-666.
(def- host_tree_insert ((n (ptr Node mut)) (k0 i64) (i i64)) -> i64
  (if (or (= (call-leaf tree-inside n k0) 1) (= (call-leaf tree-placed (call-leaf to-node k0)) 1)) (return -1))
  (let ((rc i64 (call-leaf kid-insert n i k0)) (k (ptr Node mut) (call-leaf to-node k0)))
    (if (!= rc 0) (return rc))
    (field-put! Node parent k (ptr-addr n))
    (field-put! Node nested n (+ (field-get Node nested n) (field-get Node weight k)))
    (field-put! Node z_count n (+ (field-get Node z_count n) (call-leaf tree-has-z k)))
    (call-leaf host_access_sync n)
    (if (= (field-get Node parent k) (ptr-addr n))
      (call-leaf host_frame_place n k0 (if (= (ptr-addr (call-leaf kid n i)) k0) i (call-leaf kid-index n k0))))
    (if (or (= (call-leaf tree-has k) 0) (= (call-leaf tree-has n) 0) (!= (field-get Node parent k) (ptr-addr n))) (return 0))
    (let ((tint i64 (call-leaf host_tint_active k)))
      (if (!= tint 0) (call-leaf host_tint_apply k tint)))
    (let ((body i64 (call-leaf node-body k)))
      (c_release body)
      (if (!= body 0) (call-leaf host_frame_apply k)))
    (return 0)))

;; Removes the child at address k from n. Host.m 667-680.
(def- host_tree_remove ((n (ptr Node mut)) (k0 i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (k (ptr Node mut) (call-leaf to-node k0)))
    (if (or (ptr-null? s) (= (call-leaf tree-shows n k) 0) (= (call-leaf tree-has n) 0) (= (call-leaf tree-has k) 0) (!= (call-leaf kid-remove n k0) 0)) (return -1))
    (field-put! Node nested n (- (field-get Node nested n) (field-get Node weight k)))
    (field-put! Node z_count n (- (field-get Node z_count n) (call-leaf tree-has-z k)))
    (field-put! Node parent k 0)
    (call-leaf host_access_sync n)
    ;; AMC_TINTED: a chrome role of its own keeps its tint. A callback may have already reparented the child.
    (let ((tinted i64 (if (= (bit-and (field-get Node chrome_bits k) 1024) 0) (call-leaf host_tint_active n) 0)))
      (if (or (= (call-leaf tree-has k) 0) (!= (field-get Node parent k) 0)) (return 0))
      (field-put! Node shown_parent k 0)
      (call-leaf send (field-get Node view k) (field-get Host remove_from_superview s))
      (if (and (!= tinted 0) (= (call-leaf tree-has k) 1) (= (field-get Node parent k) 0)) (call-leaf host_tint_restore k)))
    (return 0)))

;; Moves the child at address k of n to place i. Host.m 681-691.
(def- host_tree_move ((n (ptr Node mut)) (k0 i64) (i i64)) -> i64
  (if (or (= (call-leaf tree-shows n (call-leaf to-node k0)) 0) (= (call-leaf tree-has n) 0) (= (call-leaf tree-has (call-leaf to-node k0)) 0)
          (< i 0) (>= i (field-get Node kid_count n))) (return -1))
  (if (= (ptr-addr (call-leaf kid n i)) k0) (return 0))
  ;; The list keeps its room, so the child fits in again.
  (if (!= (call-leaf kid-remove n k0) 0) (return -1))
  (let ((rc i64 (call-leaf kid-insert n i k0)))
    (if (= rc 0) (call-leaf host_frame_place n k0 i))
    (return rc)))

;; ---- Frame ----

;; Sets the frame of n in Q4 points. A repeated one sends no message, unless chrome or a presented root needs its layout. Host.m 692-710.
(def- host_tree_frame ((n (ptr Node mut)) (x i64) (y i64) (w i64) (h i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (at0 (ptr f64 mut) (ptr-field Node frame_x n)) (kind i64 (field-get Node kind n)) (body i64 (call-leaf node-body n)))
    (c_release body)
    (if (ptr-null? s) (return -1))
    (let* ((fx f64 (f64/ (i64->f64 x) 16.0)) (fy f64 (f64/ (i64->f64 y) 16.0)) (fw f64 (f64/ (i64->f64 w) 16.0)) (fh f64 (f64/ (i64->f64 h) 16.0))
           (same i64 (bit-and (bit-and (f64-eq (ptr-load-f64 at0 0) fx) (f64-eq (ptr-load-f64 at0 1) fy))
                              (bit-and (f64-eq (ptr-load-f64 at0 2) fw) (f64-eq (ptr-load-f64 at0 3) fh)))))
      (if (and (= same 1) (!= (field-get Node framed n) 0) (= body 0) (= (field-get Node blur n) 0)
               (or (!= (field-get Node tinted n) 0) (= (bit-and (field-get Node chrome_bits n) 1024) 0)))
        (return 0))
      (ptr-put-f64! at0 0 fx) (ptr-put-f64! at0 1 fy) (ptr-put-f64! at0 2 fw) (ptr-put-f64! at0 3 fh)
      ;; UIKit reports a scroll for a new size. It must not reach the app from inside a patch.
      (let ((before i64 (field-get Host suppressed s)))
        (field-put! Host suppressed s 1)
        (call-leaf host_frame_apply n)
        (if (and (or (= kind 8) (= kind 9)) (= (call-leaf tree-has n) 1)) (call-leaf tree-fit-width s (field-get Node view n)))
        (field-put! Host suppressed s before)
        (return 0)))))
;; Makes the content of a scroll view as wide as the view.
(def- tree-fit-width ((s (ptr Host mut)) (view i64)) -> i64
  (alloca-fixed b (array f64 4)
    (call-leaf bounds s view b)
    (alloca-fixed c (array f64 2)
      (call-leaf content-size s view c)
      (if (= (f64-eq (ptr-load-f64 c 0) (ptr-load-f64 b 2)) 0)
        (call-leaf send-f2 view (field-get Host set_content_size s) (ptr-load-f64 b 2) (ptr-load-f64 c 1)))
      (return 0))))
