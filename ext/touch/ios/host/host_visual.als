;;; ext/touch/ios/host/host_visual.als -- Property changes that may animate.
;;;
;;; Part B, not ported yet. Source: AMUIKitHost.m 390-438. A write that does not animate builds no block and allocates nothing.

;; 1 if the app may animate now: not in a bulk update, a full reset, or a held-back change. Host.m 390-393.
(const-cstr stub-host-visual-motion "UIKit host stub: host_visual_motion")
(def- host_visual_motion ((s (ptr Host mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-visual-motion 134217984))))

;; Applies an opacity with the node's duration and curve. Host.m 394-418.
(const-cstr stub-host-visual-alpha "UIKit host stub: host_visual_alpha")
(def- host_visual_alpha ((n (ptr Node mut)) (alpha f64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-visual-alpha 134217984))))

;; The same for a background UIColor.
(const-cstr stub-host-visual-background "UIKit host stub: host_visual_background")
(def- host_visual_background ((n (ptr Node mut)) (color0 i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-visual-background 134217984))))

;; Applies the node's transform properties. Host.m 420-438.
(const-cstr stub-host-visual-transform "UIKit host stub: host_visual_transform")
(def- host_visual_transform ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-visual-transform 134217984))))
