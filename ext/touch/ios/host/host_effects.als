;;; ext/touch/ios/host/host_effects.als -- Effects: delivery, receipts and the standard services.
;;;
;;; Part D, not ported yet. Source: AMUIKitHost.m 1144-1275. The app's handler runs through c_try_effect only.

;; ---- Methods ----

(const-cstr stub-effects-on-dispatch "UIKit host stub: host_effects on-dispatch")
(def- on-dispatch ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-effects-on-dispatch 134217984))))
(const-cstr stub-effects-on-register-service "UIKit host stub: host_effects on-register-service")
(def- on-register-service ((self i64) (cmd i64) (service i64) (handler0 i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-effects-on-register-service 134217984))))
(const-cstr stub-effects-on-standard "UIKit host stub: host_effects on-standard")
(def- on-standard ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-effects-on-standard 134217984))))

(const-cstr effects-methods "dispatchCommittedEffects v@: registerNativeEffectService:handler: v@:@@? registerStandardNativeEffects v@: ")
(struct-layout EffectsCalls
  (dispatch (c-fn ((self i64) (cmd i64)) -> i64))
  (register_service (c-fn ((self i64) (cmd i64) (service i64) (handler0 i64)) -> i64))
  (standard (c-fn ((self i64) (cmd i64)) -> i64)))
(def- to-effects-calls ((p c-ptr)) -> (ptr EffectsCalls mut) (return (ptr-cast p (ptr EffectsCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_effects_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof EffectsCalls))))
    (if (= p 0) (return -1))
    (field-put! Host effects_calls m p)
    (let ((t0 (ptr EffectsCalls mut) (call-leaf to-effects-calls p)))
      (field-put! EffectsCalls dispatch t0 (leaf-addr on-dispatch)) (field-put! EffectsCalls register_service t0 (leaf-addr on-register-service))
      (field-put! EffectsCalls standard t0 (leaf-addr on-standard)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) effects-methods 3))))
