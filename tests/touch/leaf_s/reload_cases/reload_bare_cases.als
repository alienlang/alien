;;; Linux AArch64 entry for the fixed AMDP rows and migration replay, linked without a libc or sysroot.
;;; Imports use the flattened ABI for the real C applicator and the separately verified migration replay.
(extern-leaf apply_delta "am_bc_apply_delta"
  ((b i64) (bn i64) (p i64) (pn i64) (o i64) (cap i64) (n i64)) -> i64)
(extern-leaf replay "reload_replay"
  ((data i64) (n i64) (h i64) (hn i64) (st i64) (sn i64) (types i64) (none i64) (nn i64)) -> i64)
(extern-blob amdp_cases)
(extern-blob migration_cases)
(static-buf bare_output 256)
(static-buf bare_size 8)
(static-buf bare_heap 262144)
(static-buf bare_stack 6760)
(static-buf bare_types 256)
(const-ptr-table bare_ptrs ((blob-addr amdp_cases) (static-addr bare_output) (static-addr bare_size)
                            (blob-addr migration_cases) (static-addr bare_heap) (static-addr bare_stack) (static-addr bare_types)))

;; Exercise every fixed wire case, including the output bytes beyond each advertised capacity.
(def- bare_deltas () -> i64
  (let ((p i64 0) (i i64 1) (j i64 0) (b i64 (table-ref bare_ptrs 0)))
    (while (< p (len (extern-blob amdp_cases)))
      (let* ((bn i64 (load-u32 (extern-blob amdp_cases) p)) (pn i64 (load-u32 (extern-blob amdp_cases) (+ p 4)))
             (cap i64 (load-u32 (extern-blob amdp_cases) (+ p 8)))
             (want i64 (sar (shl (load-u32 (extern-blob amdp_cases) (+ p 12)) 32) 32))
             (base i64 (+ p 16)) (patch i64 (+ base bn)) (end i64 (+ patch pn)))
        (if (or (> cap 256) (> end (len (extern-blob amdp_cases)))) (return 255))
        (set! j 0)
        (while (< j 256) (put-u64! bare_output j -6510615555426900571) (set! j (+ j 8)))
        (put-u64! bare_size 0 999)
        (let* ((r i64 (call-leaf apply_delta (+ b base) bn (+ b patch) pn (table-ref bare_ptrs 1) cap (table-ref bare_ptrs 2)))
               (rc i64 (sar (shl r 32) 32)) (n i64 (load-u64 bare_size 0)))
          (if (or (!= rc want) (and (!= rc 0) (!= n 0)) (u> n cap)) (return i)))
        (set! j cap)
        (while (< j 256) (if (!= (at bare_output j) 165) (return 254)) (set! j (+ j 1)))
        (set! p end) (set! i (+ i 1))))
    (return (if (= i 1) 255 0))))

;; Make the linker select this entry and report failures directly through the Linux exit syscall.
(def am_reload_bare_start () -> i64
  (let ((rc i64 (call-leaf bare_deltas)))
    (if (!= rc 0) (return (linux-syscall 93 rc)))
    (let ((digest i64 (call-leaf replay (table-ref bare_ptrs 3) (len (extern-blob migration_cases))
                        (table-ref bare_ptrs 4) (len bare_heap) (table-ref bare_ptrs 5) (len bare_stack)
                        (table-ref bare_ptrs 6) 0 -1)))
      (return (linux-syscall 93 (if (= digest -5552815473019598266) 0 200))))))
