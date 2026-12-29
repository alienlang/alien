;;; malloc, calloc and realloc of the runtime under plan_unit_driver.aln, which counts how often one call of the runtime
;;; allocates. build_plan_unit.aln redirects the runtime's own calls here, so the driver's do not count.

(extern-leaf c_malloc "malloc" ((n u64)) -> u64)
(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> u64)
(extern-leaf c_realloc "realloc" ((p u64) (n u64)) -> u64)
(static-i64 calls 0 :atomic)

(def- count () -> i64 (static-atomic-xadd! calls 1) (return 0))
(def plan_malloc ((n u64)) -> u64 (call-leaf count) (return (call-leaf c_malloc n)))
(def plan_calloc ((n u64) (size u64)) -> u64 (call-leaf count) (return (call-leaf c_calloc n size)))
(def plan_realloc ((p u64) (n u64)) -> u64 (call-leaf count) (return (call-leaf c_realloc p n)))

;; How many allocations there were so far.
(def plan_alloc_calls () -> i64 (return (static-atomic-load calls)))
