;;; tests/ml/recsys/regressions/bp21_symbols.als -- Address-only linker imports for the compiled header helpers.
;;; The Alien caller uses the live header's narrow C ABI, never a copied implementation.
(extern-data capture "bp21pure_capture")
(extern-data sync "bp21pure_sync")

;; Return the actual compiled header helper's address, never a copied implementation.
(def bp21_pure_fn ((kind i64)) -> i64
  (return (cond ((= kind 0) (extern-addr capture))
                ((= kind 1) (extern-addr sync))
                (t 0))))
