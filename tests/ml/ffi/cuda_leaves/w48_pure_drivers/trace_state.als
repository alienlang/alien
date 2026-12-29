;;; Address of the state of cuda_trace.als. In a module of its own the IR verifier needn't follow this static through
;;; every call there.

(static-i64 block 0)
(def jag_bind ((p i64)) -> i64 (static-set! block p) (return 0))
(def jag_state () -> i64 (return (static-get block)))
