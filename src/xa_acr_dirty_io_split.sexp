;; R5 symbol-to-shard map for rebasing edits to the pre-split dirty I/O module.
;; Replay on the parent revision to recover the move before decomposition.
(split-manifest
  (source "src/xa_acr_dirty_io.aln")
  (default "src/xa_acr_dirty_io.aln")
  (rules
    (slice-until (top "xa-acr-dio-data-forms") "src/xa_acr_dirty_io.aln")
    (slice-until (top "xa-acr-dio-pool-routines") "src/xa_acr_dirty_io_pool.aln")))
