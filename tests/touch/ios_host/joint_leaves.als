;;; tests/touch/ios_host/joint_leaves.als -- The table of operations of a controller, and its context, for joint_script.aln.

(def x_ops ((c i64)) -> i64 (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return 0)) (return (field-get Host ops_calls s))))
(def x_ctx ((c i64)) -> i64 (return (ptr-addr (call-leaf state-of c))))
;; Forgets every node, as a reset in the middle of something would.
(def x_clear ((c i64)) -> i64 (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return 0)) (return (call-leaf registry-clear s))))
