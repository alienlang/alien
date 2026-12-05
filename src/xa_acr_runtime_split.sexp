;; R5 symbol-to-shard map for rebasing edits to the pre-split ACR runtime module.
;; Replay on the parent revision to recover the move before decomposition.
(split-manifest
  (source "src/xa_acr_runtime.aln")
  (default "src/xa_acr_runtime.aln")
  (rules
    (slice-until (top "xa-acr-rt-data-forms") "src/xa_acr_runtime.aln")
    (slice-until (top "xa-acr-rt-core-routines") "src/xa_acr_runtime_core.aln")
    (slice-until (top "xa-acr-rt-sched-routines") "src/xa_acr_runtime_sched.aln")))
