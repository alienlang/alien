;;; UIKit SDK entry with bundled bytecode. Link with -Wl,-e,_am_touch_sdk_main.

;; No embedded module or live projection in a normal app.
(def- sdk-vtable () -> i64 (return 0))
(def- sdk-smoke-check () -> i64 (return 0))

;; Hand this process to UIKit; the return is UIApplicationMain's status.
(def am_touch_sdk_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf sdk-start argc argv)))
