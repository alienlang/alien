;;; ext/touch/ios/host/host_tree.als -- Tree operations.
;;;
;;; Part A, not ported yet. Source: AMUIKitHost.m 458-518, 547-635 and 651-710.

;; Empties the host. Host.m 471-488.
(const-cstr stub-host-tree-reset "UIKit host stub: host_tree_reset")
(def- host_tree_reset ((s (ptr Host mut))) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-reset 134217984))))

;; Creates the view of a node. -7 without memory. Host.m 552-605.
(const-cstr stub-host-tree-create "UIKit host stub: host_tree_create")
(def- host_tree_create ((s (ptr Host mut)) (id i64) (kind i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-create 134217984))))

;; Destroys a node and pools its view. Host.m 606-620.
(const-cstr stub-host-tree-destroy "UIKit host stub: host_tree_destroy")
(def- host_tree_destroy ((n (ptr Node mut))) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-destroy 134217984))))

;; Shows node id as the root, or nothing for 0. Host.m 623-635.
(const-cstr stub-host-tree-root "UIKit host stub: host_tree_root")
(def- host_tree_root ((s (ptr Host mut)) (id i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-root 134217984))))

;; Inserts the child at address k into n at place i. Host.m 651-666.
(const-cstr stub-host-tree-insert "UIKit host stub: host_tree_insert")
(def- host_tree_insert ((n (ptr Node mut)) (k i64) (i i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-insert 134217984))))

;; Removes the child at address k from n. Host.m 667-680.
(const-cstr stub-host-tree-remove "UIKit host stub: host_tree_remove")
(def- host_tree_remove ((n (ptr Node mut)) (k i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-remove 134217984))))

;; Moves the child at address k of n to place i. Host.m 681-691.
(const-cstr stub-host-tree-move "UIKit host stub: host_tree_move")
(def- host_tree_move ((n (ptr Node mut)) (k i64) (i i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-move 134217984))))

;; Sets the frame of n in Q4 points. Host.m 692-710.
(const-cstr stub-host-tree-frame "UIKit host stub: host_tree_frame")
(def- host_tree_frame ((n (ptr Node mut)) (x i64) (y i64) (w i64) (h i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-tree-frame 134217984))))
