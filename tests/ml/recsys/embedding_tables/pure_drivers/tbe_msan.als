;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_msan.als
;;; MemorySanitizer sees no store of an Alien leaf. The runtime unpoisons what most of its leaves write, but not the plan of a new
;;; tensor, so the MSan build of the TBE audit puts slot_plan in the place of that leaf (ld --wrap=w7rt_slot_alloc_plan).

(extern-leaf real_plan "real_slot_plan" ((desc i64) (n i64) (arena i64) (target i64) (plan i64) (size i64)) -> i64)
(extern-leaf unpoison "msan_unpoison" ((p i64) (n i64)) -> void)

;; The leaf itself; status 1 means that it wrote the plan.
(def slot_plan ((desc i64) (n i64) (arena i64) (target i64) (plan i64) (size i64)) -> i64
  (let ((rc i64 (call-leaf real_plan desc n arena target plan size)))
    (if (= rc 1) (call-leaf unpoison plan size))
    (return rc)))
