;;; ext/touch/ios/host/host_input.als -- Touches and control edits.
;;;
;;; Part D, not ported yet. Source: AMUIKitHost.m 1427-1514.

;; ---- Methods ----

(const-cstr stub-input-on-down "UIKit host stub: host_input on-down")
(def- on-down ((self i64) (cmd i64) (button i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-input-on-down 134217984))))
(const-cstr stub-input-on-up "UIKit host stub: host_input on-up")
(def- on-up ((self i64) (cmd i64) (button i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-input-on-up 134217984))))
(const-cstr stub-input-on-touch "UIKit host stub: host_input on-touch")
(def- on-touch ((self i64) (cmd i64) (sender i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-input-on-touch 134217984))))
(const-cstr stub-input-on-change "UIKit host stub: host_input on-change")
(def- on-change ((self i64) (cmd i64) (control i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-input-on-change 134217984))))

(const-cstr input-methods "buttonTouchDown: v@:@ buttonTouchUp: v@:@ touchFired: v@:@ controlChanged: v@:@ ")
(struct-layout InputCalls
  (down (c-fn ((self i64) (cmd i64) (button i64)) -> i64))
  (up (c-fn ((self i64) (cmd i64) (button i64)) -> i64))
  (touch (c-fn ((self i64) (cmd i64) (sender i64)) -> i64))
  (change (c-fn ((self i64) (cmd i64) (control i64)) -> i64)))
(def- to-input-calls ((p c-ptr)) -> (ptr InputCalls mut) (return (ptr-cast p (ptr InputCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_input_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof InputCalls))))
    (if (= p 0) (return -1))
    (field-put! Host input_calls m p)
    (let ((t0 (ptr InputCalls mut) (call-leaf to-input-calls p)))
      (field-put! InputCalls down t0 (leaf-addr on-down)) (field-put! InputCalls up t0 (leaf-addr on-up))
      (field-put! InputCalls touch t0 (leaf-addr on-touch)) (field-put! InputCalls change t0 (leaf-addr on-change)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) input-methods 4))))
