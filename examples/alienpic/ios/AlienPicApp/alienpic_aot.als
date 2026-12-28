;;; AlienPic entry point for embedded AOT, emitted with prefix am_touch_aot.

(extern-c pic-vtable () -> i64 "am_touch_aot_get_vtable")

;; UIKit's application:didFinishLaunchingWithOptions: method.
(def- pic-launch ((self i64) (cmd i64) (app i64) (options i64)) -> i64
  (return (call-leaf launch-inner self 1 (pic-vtable))))

;; Enter UIKit with the AlienPic delegate.
(def alienpic_ios_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf pic-start argc argv)))
