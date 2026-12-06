;; R4c symbol-to-shard map for replaying the mechanical -O2 split on the parent.
;; Split the 8,665-line monolith into 4 domain-cohesive shards: the retained parent
;; `xa_comp_o2.aln` keeps the -O2 driver (weighted parameters, leaf-loop detector,
;; inline/peel table, slice deforestation, AST simplification core); `_rewrite` holds
;; the SRA/ctor-inline/let-binding rewriter driver plus the $f64 dual-entry and
;; multi-value producer analyses (all run from the same AST rewrite pipeline);
;; `_fbip` holds the four FBIP linear-ownership analyses (spine, flat-vec, HAMT,
;; rlin); `_noalloc` holds the inter-procedural noalloc / totality / BCE pre-passes.
(split-manifest
  (source "src/xa_comp_o2.aln")
  (default "src/xa_comp_o2_rewrite.aln")
  (rules
    (slice-until (top "xa-o2-try-sink-slice")      "src/xa_comp_o2.aln")
    (slice-until (top "xa-o2-is-cdr-of-p")         "src/xa_comp_o2_rewrite.aln")
    (slice-until (top "xa-o2-has-raw-struct-loop") "src/xa_comp_o2_fbip.aln")
    (slice-until (top "xa-o2-f64abi-count-f64")    "src/xa_comp_o2_noalloc.aln")))
