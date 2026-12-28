;;; ext/touch/ios/host/host_chrome.als -- Semantic chrome roles: style, blur, root theme, layout.
;;;
;;; Part C, not ported yet. Source: AMUIKitHostChrome.h 189-282 and 288-333.

;; Lays out the blur view of n and tints its subtree once. Chrome.h 189-212.
(const-cstr stub-host-chrome-sync-layout "UIKit host stub: host_chrome_sync_layout")
(def- host_chrome_sync_layout ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-chrome-sync-layout 134217984))))

;; Applies the light or dark theme of a chrome:root background. Chrome.h 259-281.
(const-cstr stub-host-chrome-root-theme "UIKit host stub: host_chrome_root_theme")
(def- host_chrome_root_theme ((n (ptr Node mut)) (dark i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-chrome-root-theme 134217984))))

;; Takes the chrome role of n off and shows its own properties again. Applies a covered image again through host_image. Chrome.h
;; 290-320.
(const-cstr stub-host-chrome-clear-role "UIKit host stub: host_chrome_clear_role")
(def- host_chrome_clear_role ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-chrome-clear-role 134217984))))

;; Applies a chrome: role. role is a borrowed NSString of the bytes in utf8. Chrome.h 322-333.
(const-cstr stub-host-chrome-apply-role "UIKit host stub: host_chrome_apply_role")
(def- host_chrome_apply_role ((n (ptr Node mut)) (role i64) (utf8 (slice u8))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-chrome-apply-role 134217984))))
