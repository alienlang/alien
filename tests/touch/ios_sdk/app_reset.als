;;; Test entry whose successful smoke check replaces the scroll view.

(extern-c replace-list () -> i32 "double_replace_list")

;; Force the app to look up fresh invocation targets after a full reset.
(def- sdk-vtable () -> i64 (return 0))
(def- sdk-smoke-check () -> i64 (return (if (= (replace-list) 0) 1 -1)))

;; Run the shipping startup and measurement code.
(def am_touch_sdk_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf sdk-start argc argv)))
