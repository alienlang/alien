;;; ext/touch/ios/host/host_text.als -- Text fields: pending text and focus.
;;;
;;; Part B, not ported yet. Source: AMUIKitHost.m 308-320, 711-726 and 1276-1280.

;; Writes the pending text of a field unless the user is composing. Host.m 308-320.
(const-cstr stub-host-text-apply-pending "UIKit host stub: host_text_apply_pending")
(def- host_text_apply_pending ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-text-apply-pending 134217984))))

;; Moves focus as AM_PROP_FOCUSED asks. direct 1 is a property write; else only the latest request counts. Host.m 711-726.
(const-cstr stub-host-text-focus "UIKit host stub: host_text_focus")
(def- host_text_focus ((n (ptr Node mut)) (direct i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-text-focus 134217984))))

;; ---- Methods ----

(const-cstr stub-text-on-begin-editing "UIKit host stub: host_text on-begin-editing")
(def- on-begin-editing ((self i64) (cmd i64) (field i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-text-on-begin-editing 134217984))))
(const-cstr stub-text-on-appear "UIKit host stub: host_text on-appear")
(def- on-appear ((self i64) (cmd i64) (animated i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-text-on-appear 134217984))))

(const-cstr text-methods "textFieldDidBeginEditing: v@:@ viewDidAppear: v@:B ")
(struct-layout TextCalls
  (begin_editing (c-fn ((self i64) (cmd i64) (field i64)) -> i64))
  (appear (c-fn ((self i64) (cmd i64) (animated i64)) -> i64)))
(def- to-text-calls ((p c-ptr)) -> (ptr TextCalls mut) (return (ptr-cast p (ptr TextCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_text_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof TextCalls))))
    (if (= p 0) (return -1))
    (field-put! Host text_calls m p)
    (let ((t0 (ptr TextCalls mut) (call-leaf to-text-calls p)))
      (field-put! TextCalls begin_editing t0 (leaf-addr on-begin-editing)) (field-put! TextCalls appear t0 (leaf-addr on-appear)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) text-methods 2))))
