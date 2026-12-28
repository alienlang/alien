;;; ext/touch/ios/host/host_props.als -- Property operations.
;;;
;;; Part B, not ported yet. Source: AMUIKitHost.m 727-812 and 917-1021, without the image sources.

;; Sets AM_PROP_* p to x. Host.m 727-812.
(const-cstr stub-host-props-i32 "UIKit host stub: host_props_i32")
(def- host_props_i32 ((n (ptr Node mut)) (p i64) (x i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-props-i32 134217984))))

;; Sets a string property. Host.m 917-945 and 985-1014.
(const-cstr stub-host-props-string "UIKit host stub: host_props_string")
(def- host_props_string ((n (ptr Node mut)) (p i64) (utf8 (slice u8))) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-props-string 134217984))))

;; Sets a property back to its default. Host.m 1015-1021.
(const-cstr stub-host-props-unset "UIKit host stub: host_props_unset")
(def- host_props_unset ((n (ptr Node mut)) (p i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-props-unset 134217984))))
