;; Wave R1b split manifest for tools/xa_lean.aln.
;; LEAN_MODULES concatenates these original-order shards and then the CLI driver.
;; Replay split-file.aln --check at the mechanical split commit, using its parent's
;; tools/xa_lean.aln as --source-file; the later decomposition changes the shards.
;; Rule targets name the current responsibility-grouped paths; for a replay use the
;; manifest as of that split commit, which names the original flat paths.
(split-manifest
  (source "tools/xa_lean.aln")
  (default "tools/xa_lean.aln")
  (rules
    (slice-until (top "xal-ta-flatten-or") "tools/lean/frontend/xa_lean_frontend.aln")
    (slice-until (top "xal-emit-cond") "tools/lean/prelude/xa_lean_prelude.aln")
    (slice-until (top "xal-vt-bind-i64vec-info") "tools/lean/boxed/xa_lean_values.aln")
    (slice-until (top "xal-contract-arith-op") "tools/lean/typed/xa_lean_typed.aln")
    (slice-until (top "xal-check-i64vec-match-clauses") "tools/lean/typed/xa_lean_contracts.aln")
    (slice-until (top "xal-expand-modules") "tools/lean/frontend/xa_lean_modules.aln")
    (slice-until (top "xal-t9c-rw-plain") "tools/lean/boxed/xa_lean_pipeline.aln")
    (slice-until (top "xal-st-no-warn-p") "tools/lean/traits/xa_lean_traits.aln")
    (slice-until (top "xal-st-prep-neg-batches") "tools/lean/selftest/xa_lean_selftest_core.aln")
    (slice-until (top "xal-run-self-test-parallel") "tools/lean/selftest/xa_lean_selftest_typing.aln")))
