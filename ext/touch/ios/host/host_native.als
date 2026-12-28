;;; ext/touch/ios/host/host_native.als -- Views that the app supplies.
;;;
;;; Part A, not ported yet. Source: AMUIKitHost.m 105-110, 347-388, 1003-1012 and 1137-1143. The app's blocks run through c_try_create and the like only.

;; Creates the hosted view of n if its kind is known and it has none. Host.m 359-388.
(const-cstr stub-host-native-mount "UIKit host stub: host_native_mount")
(def- host_native_mount ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-native-mount 134217984))))

;; Applies a new config string to the hosted view, and drops the view if the app's block throws. Host.m 1003-1012.
(const-cstr stub-host-native-update "UIKit host stub: host_native_update")
(def- host_native_update ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-native-update 134217984))))

;; Takes the hosted view of n out and tells the app. Host.m 347-357.
(const-cstr stub-host-native-unmount "UIKit host stub: host_native_unmount")
(def- host_native_unmount ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-native-unmount 134217984))))

;; ---- Methods ----

(const-cstr stub-native-on-register-view "UIKit host stub: host_native on-register-view")
(def- on-register-view ((self i64) (cmd i64) (kind i64) (create i64) (update i64) (destroy i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-native-on-register-view 134217984))))

(const-cstr native-methods "registerNativeViewKind:create:update:destroy: v@:@@?@?@? ")
(struct-layout NativeCalls
  (register_view (c-fn ((self i64) (cmd i64) (kind i64) (create i64) (update i64) (destroy i64)) -> i64)))
(def- to-native-calls ((p c-ptr)) -> (ptr NativeCalls mut) (return (ptr-cast p (ptr NativeCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_native_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof NativeCalls))))
    (if (= p 0) (return -1))
    (field-put! Host native_calls m p)
    (let ((t0 (ptr NativeCalls mut) (call-leaf to-native-calls p)))
      (field-put! NativeCalls register_view t0 (leaf-addr on-register-view)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) native-methods 1))))
