;;; Simulator-only symbol address. Link this object only with sim_projection.aln, never with a release app.
(extern-data size-category "UIContentSizeCategoryDidChangeNotification")

;; The variable that holds the Dynamic Type notification name used by the projection checks.
(def am_sdk_s_size_category () -> i64 (return (extern-addr size-category)))
