;;; A malloc for cpu_pr1_oom.aln that fails for one size. The program's own definition wins over that of the C library, for
;;; the runtime library too. glibc's aligned_alloc does not call malloc, and free takes its blocks.

(static-i64 refused 0)
(static-i64 hits 0)
(extern-leaf aligned_alloc ((align i64) (n i64)) -> i64)

;; Refuses blocks of exactly n bytes from now on, or none when n is 0.
(def malloc_limit ((n i64)) -> i64
  (static-set! refused n)
  (return 0))

;; How many blocks have been refused.
(def malloc_hits () -> i64 (return (static-get hits)))

;; A block of n bytes, or 0 for the refused size.
(def malloc ((n i64)) -> i64
  (if (and (!= n 0) (= n (static-get refused)))
    (progn
      (static-set! hits (+ (static-get hits) 1))
      (return 0)))
  (return (call-leaf aligned_alloc 16 n)))
