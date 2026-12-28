;;; Library that bad_dep_lt.als needs. The suite deletes it to leave a missing DT_NEEDED entry.
(def missing_dep_sym () -> i64 (return 1))
