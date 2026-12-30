;;; Driver for the stack-word programs, which take no arguments of their own and so call their
;;; register guards directly. Each assembly callee they reach checks the order of the arguments
;;; it was given, and the values follow from the bytes it wrote.
(extern-c m1-7 () -> i64 "guard_m1_rodata_7th")
(extern-c m1-9 () -> i64 "guard_m1_rodata_9th")
(extern-c m1-al () -> i64 "guard_m1_rodata_9th_over_aligned")
(extern-c m2-9 () -> i64 "guard_m2_static_9th")
(extern-c m2-local () -> i64 "guard_m2_static_after_local")
(extern-c m2-beside () -> i64 "guard_m2_static_beside_local")
(extern-c m2-al () -> i64 "guard_m2_static_over_aligned")
(extern-c m3-none () -> i64 "guard_m3_no_argument_call")

;; The eight known answers, in the order the static buffers make meaningful.
(def run_tests () -> i64
  (if (!= (m1-7) 101) (return 1))
  (if (!= (m1-9) 101) (return 2))
  (if (!= (m1-al) 102) (return 3))
  (if (!= (m2-9) 63) (return 4))
  (if (!= (m2-local) 64) (return 5))
  (if (!= (m2-beside) 106) (return 6))
  (if (!= (m2-al) 65) (return 7))
  (if (!= (m3-none) 41) (return 8))
  (return 0))
