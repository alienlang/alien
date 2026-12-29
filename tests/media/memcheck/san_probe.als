;;; Empty native entrypoint for probing host sanitizer link and runtime availability.
;;; The compiler driver still supplies the sanitizer flags when linking this verified object.

;; Like the former trivial C main, this has no allocations or application checks.
(def san_probe_entry () -> i32
  (return 0))
