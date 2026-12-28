;;; AlienPic entry point for bundled bytecode. Link with -Wl,-e,_alienpic_ios_main.

;; UIKit's application:didFinishLaunchingWithOptions: method.
(def- pic-launch ((self i64) (cmd i64) (app i64) (options i64)) -> i64
  (return (call-leaf launch-inner self 0 0)))

;; Enter UIKit with the AlienPic delegate.
(def alienpic_ios_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf pic-start argc argv)))
