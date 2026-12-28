;;; ext/touch/ios/host/host_frame.als -- Frames and sibling order.
;;;
;;; Part A, not ported yet. Source: AMUIKitHostChrome.h 335-355 and AMUIKitHost.m 636-650.

;; Applies the layout frame of n as bounds and center, never as frame. Chrome.h 335-355.
(const-cstr stub-host-frame-apply "UIKit host stub: host_frame_apply")
(def- host_frame_apply ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-frame-apply 134217984))))

;; Puts the view of the child at address k at logical place i among its siblings, by z index. Host.m 636-650.
(const-cstr stub-host-frame-place "UIKit host stub: host_frame_place")
(def- host_frame_place ((n (ptr Node mut)) (k i64) (i i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-frame-place 134217984))))
