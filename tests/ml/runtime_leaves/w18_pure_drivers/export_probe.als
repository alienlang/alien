;;; The one public function of the shared libraries that the leaf suites link to look for leaked leaf symbols. Finding it
;;; in the symbol listing proves that the listing works.
(def leaf_export_probe () -> i64 (return 1))
