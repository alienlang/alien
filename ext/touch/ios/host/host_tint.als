;;; ext/touch/ios/host/host_tint.als -- Text and icon colors of a node, and the tint of chrome tabs and chips.
;;;
;;; Part C, not ported yet. Source: AMUIKitHostChrome.h 130-187 and 283-286. The walk over subviews needs a list of its own, since a leaf cannot call itself.

;; Tint of a tinted chrome role: system blue for an active tab, white for an active chip, else 0. n may be null. Borrowed.
;; Chrome.h 130-134.
(const-cstr stub-host-tint-for "UIKit host stub: host_tint_for")
(def- host_tint_for ((n (ptr Node))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-tint-for 134217984))))

;; The same for the nearest tinted node at or above n. Chrome.h 136-140.
(const-cstr stub-host-tint-active "UIKit host stub: host_tint_active")
(def- host_tint_active ((n (ptr Node))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-tint-active 134217984))))

;; Writes color c to the slot of n for a mode of the view-slot leaf (0 own color, 1 tint, 2 restore) and returns the slot.
;; Chrome.h 142-154.
(const-cstr stub-host-tint-set-fg "UIKit host stub: host_tint_set_fg")
(def- host_tint_set_fg ((n (ptr Node mut)) (c i64) (mode i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-tint-set-fg 134217984))))

;; Tints n, or the views below it if n has no color of its own. Chrome.h 184-187.
(const-cstr stub-host-tint-apply "UIKit host stub: host_tint_apply")
(def- host_tint_apply ((n (ptr Node mut)) (c i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-tint-apply 134217984))))

;; Gives n and the views below it their own colors back. Chrome.h 156-182 and 283-286.
(const-cstr stub-host-tint-restore "UIKit host stub: host_tint_restore")
(def- host_tint_restore ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-tint-restore 134217984))))
