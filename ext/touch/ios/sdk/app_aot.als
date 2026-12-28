;;; UIKit SDK entry with an embedded module emitted with prefix am_touch_aot.

(extern-c aot-vtable () -> i64 "am_touch_aot_get_vtable")

;; Capture the module for this scene; the production entry has no live projection.
(def- sdk-vtable () -> i64 (return (aot-vtable)))
(def- sdk-smoke-check () -> i64 (return 0))

;; Hand this process to UIKit; the return is UIApplicationMain's status.
(def am_touch_sdk_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf sdk-start argc argv)))
