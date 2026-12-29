;;; tests/ml/recsys/regressions/bp21_alloc_symbols.als -- Address-only imports for the compiled alloc helpers.
;;; The Alien caller uses linker aliases of the live runtime allocators, never a copied implementation.
(extern-data alloc_slot "bp21_alloc_slot")
(extern-data free_slot "bp21_free_slot")

;; Return the actual compiled runtime allocator's address, never a copied implementation.
(def bp21_alloc_fn ((kind i64)) -> i64
  (return (cond ((= kind 0) (extern-addr alloc_slot))
                ((= kind 1) (extern-addr free_slot))
                (t 0))))
