;;; ext/touch/ios/host/host_dev_none.als -- Takes the place of host_dev.als in a release build, which has no developer functions.

(def- host_dev_methods ((m (ptr Host mut))) -> i64 (return 0))
