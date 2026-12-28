;;; ext/touch/ios/host/host_bind.als -- Event bindings: targets, recognizers and pull to refresh.
;;;
;;; Part A, not ported yet. Source: AMUIKitHost.m 1022-1080.

;; Binds AM_EV_* event to a handler, or unbinds it for handler 0. Host.m 1022-1077.
(const-cstr stub-host-bind-event "UIKit host stub: host_bind_event")
(def- host_bind_event ((n (ptr Node mut)) (event i64) (handler0 i64) (incarnation i64) (gen i64) (jump i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-bind-event 134217984))))
