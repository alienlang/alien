;;; Data symbols and one word of state for uikit_double.aln, which has no globals of its own. The names of exported statics
;;; are lower case, so test_ios_sdk_app.aln gives them their C names with --defsym.

(static-i64 state 0)
(static-i64 double_slab_feed 1 :export)
(static-i64 double_slab_compact 2 :export)
(static-i64 double_slab_max 3 :export)
(static-i64 double_size_category 0 :export)
(static-i64 double_main_queue 4 :export)

;; The address of the double's state block.
(def double_get () -> i64 (return (static-get state)))
(def double_set ((p i64)) -> i64 (static-set! state p) (return p))

;; The notification name is an object, so the double creates it.
(def double_set_category ((p i64)) -> i64 (static-set! double_size_category p) (return p))
