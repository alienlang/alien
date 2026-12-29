;;; tests/ml/cpu/darwin_view/random.als -- The one function of macOS's <sys/random.h> that the ML runtime calls. glibc's header
;;; also has getrandom and its GRND_ flags, which macOS lacks. m13_metal_ml_rt_test.aln uses this one. Nothing links it.

(def getentropy ((p c-ptr) (n usize)) -> i32 (return -1))
