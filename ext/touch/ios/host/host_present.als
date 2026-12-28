;;; ext/touch/ios/host/host_present.als -- Presentation: navigation overlays, sheets and alert cards.
;;;
;;; Part C, not ported yet. Source: AMUIKitHostPresent.h 4-254, AMUIKitHost.m 446-457 and 1550-1575.

;; AmIosPresentation.
(struct-layout Presentation (screen_id u32) (root_node_id u32) (kind u8) (title i64) (title_len u16))

;; Dismisses all native sheets and drops the overlays above keep. Host.m 446-457.
(const-cstr stub-host-present-drop-modals "UIKit host stub: host_present_drop_modals")
(def- host_present_drop_modals ((s (ptr Host mut)) (keep i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-present-drop-modals 134217984))))

;; Shows a stack of entries, borrowed for the call. Present.h 214-254.
(const-cstr stub-host-present-show "UIKit host stub: host_present_show")
(def- host_present_show ((s (ptr Host mut)) (entries (ptr Presentation)) (depth i64) (epoch i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-present-show 134217984))))

;; Lays out the stock bars for new insets, and keeps a new transition of a presented screen.
(const-cstr stub-host-present-layout "UIKit host stub: host_present_layout")
(def- host_present_layout ((s (ptr Host mut)) (top f64) (left f64) (bottom f64) (right f64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-present-layout 134217984))))
(const-cstr stub-host-present-transition "UIKit host stub: host_present_transition")
(def- host_present_transition ((n (ptr Node mut)) (tx i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-present-transition 134217984))))

;; ---- Methods ----

(const-cstr stub-present-on-top-tag "UIKit host stub: host_present on-top-tag")
(def- on-top-tag ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-top-tag 134217984))))
(const-cstr stub-present-on-top-overlay "UIKit host stub: host_present on-top-overlay")
(def- on-top-overlay ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-top-overlay 134217984))))
(const-cstr stub-present-on-top-sheet "UIKit host stub: host_present on-top-sheet")
(def- on-top-sheet ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-top-sheet 134217984))))
(const-cstr stub-present-on-epoch "UIKit host stub: host_present on-epoch")
(def- on-epoch ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-epoch 134217984))))
(const-cstr stub-present-on-instance "UIKit host stub: host_present on-instance")
(def- on-instance ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-instance 134217984))))
(const-cstr stub-present-on-dismiss-sheet "UIKit host stub: host_present on-dismiss-sheet")
(def- on-dismiss-sheet ((self i64) (cmd i64) (sheet i64) (instance i64) (epoch i64) (depth i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-dismiss-sheet 134217984))))
(const-cstr stub-present-on-dismiss "UIKit host stub: host_present on-dismiss")
(def- on-dismiss ((self i64) (cmd i64) (sender i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-present-on-dismiss 134217984))))

(const-cstr present-methods "topPresentationTag q@: topPresentationOverlay @@: topPresentationSheet @@: presentationEpoch I@: activeInstanceId Q@: dismissSheet:instance:epoch:depth: v@:@QII dismissPresentation: v@:@ ")
(struct-layout PresentCalls
  (top_tag (c-fn ((self i64) (cmd i64)) -> i64))
  (top_overlay (c-fn ((self i64) (cmd i64)) -> i64))
  (top_sheet (c-fn ((self i64) (cmd i64)) -> i64))
  (epoch (c-fn ((self i64) (cmd i64)) -> i64))
  (instance (c-fn ((self i64) (cmd i64)) -> i64))
  (dismiss_sheet (c-fn ((self i64) (cmd i64) (sheet i64) (instance i64) (epoch i64) (depth i64)) -> i64))
  (dismiss (c-fn ((self i64) (cmd i64) (sender i64)) -> i64)))
(def- to-present-calls ((p c-ptr)) -> (ptr PresentCalls mut) (return (ptr-cast p (ptr PresentCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_present_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof PresentCalls))))
    (if (= p 0) (return -1))
    (field-put! Host present_calls m p)
    (let ((t0 (ptr PresentCalls mut) (call-leaf to-present-calls p)))
      (field-put! PresentCalls top_tag t0 (leaf-addr on-top-tag)) (field-put! PresentCalls top_overlay t0 (leaf-addr on-top-overlay))
      (field-put! PresentCalls top_sheet t0 (leaf-addr on-top-sheet)) (field-put! PresentCalls epoch t0 (leaf-addr on-epoch))
      (field-put! PresentCalls instance t0 (leaf-addr on-instance)) (field-put! PresentCalls dismiss_sheet t0 (leaf-addr on-dismiss-sheet))
      (field-put! PresentCalls dismiss t0 (leaf-addr on-dismiss)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) present-methods 7))))
