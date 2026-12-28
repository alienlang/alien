;;; ext/touch/ios/host/host_font.als -- Fonts and text attributes.
;;;
;;; Part B, not ported yet. Source: AMUIKitHostChrome.h 16-43 and AMUIKitHost.m 99-103.

;; A new NSCache at +1 with a count limit. name is 0 or an NSString. Chrome.h 16-21.
(const-cstr stub-host-font-cache "UIKit host stub: host_font_cache")
(def- host_font_cache ((h (ptr Host)) (limit i64) (name i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-font-cache 134217984))))

;; Cached attribute dictionary of a font. Borrowed. Chrome.h 23-34.
(const-cstr stub-host-font-attributes "UIKit host stub: host_font_attributes")
(def- host_font_attributes ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-font-attributes 134217984))))

;; Applies the font properties of n to its button, label or field. Chrome.h 36-43.
(const-cstr stub-host-font-apply "UIKit host stub: host_font_apply")
(def- host_font_apply ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-font-apply 134217984))))
