;;; ext/touch/ios/host/host_access.als -- Accessibility of a node and its ancestors, and the label of a hosted view.
;;;
;;; Part A, not ported yet. Source: AMUIKitHost.m 326-345, 519-545 and 1583-1593.

;; Projects traits, label and element state of n, then of each ancestor whose subtree weight changed. Host.m 519-545.
(const-cstr stub-host-access-sync "UIKit host stub: host_access_sync")
(def- host_access_sync ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-access-sync 134217984))))

;; Gives a hosted view the node's label, or its own label back for 0. Host.m 326-345.
(const-cstr stub-host-access-name-hosted "UIKit host stub: host_access_name_hosted")
(def- host_access_name_hosted ((n (ptr Node mut)) (label i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-access-name-hosted 134217984))))

;; Hands a hosted view its own label back on the main thread when the controller goes. Host.m 1583-1593.
(const-cstr stub-host-access-release-name "UIKit host stub: host_access_release_name")
(def- host_access_release_name ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-access-release-name 134217984))))
