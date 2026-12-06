;; R5 symbol-to-shard map for rebasing edits to the pre-split ACR reactor module.
;; Replay on the parent revision to recover the move before decomposition.
(split-manifest
  (source "src/xa_acr_reactor.aln")
  (default "src/xa_acr_reactor.aln")
  (rules
    (slice-until (top "xa-acr-reactor-data-forms") "src/xa_acr_reactor.aln")
    (slice-until (top "xa-acr-reactor-close-routines") "src/xa_acr_reactor_uring.aln")
    (slice-until (top "xa-acr-reactor-wait-routines") "src/xa_acr_reactor_core.aln")
    (slice-until (top "xa-acr-reactor-v6-udp-routines") "src/xa_acr_reactor_net.aln")
    (slice-until (top "xa-acr-reactor-node-routines") "src/xa_acr_reactor_node.aln")))
