;; Wave R1b split manifest for tools/xa_opt.aln (docs/REFACTORING-PLAN.md section 4).
;; Nine contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (OPT_MODULES) into build/xa_opt_all.aln.
;; The shards are byte-exact manifest output only at the mechanical split commit; the follow-up
;; decomposition commit edits them, so replay `split-file.aln --check` against that commit.
(split-manifest
  (source "tools/xa_opt.aln")
  (default "tools/xa_opt.aln")
  (rules
    (slice-until (top "xao-parse-program") "tools/opt/xa_opt_core.aln")
    (slice-until (top "xao-find-impure-defuns") "tools/opt/xa_opt_pure.aln")
    (slice-until (top "xao-verify-rewrite") "tools/opt/xa_opt_laws_verify.aln")
    (slice-until (top "xao-explain") "tools/opt/xa_opt_egraph.aln")
    (slice-until (top "xao-optimize-program") "tools/opt/xa_opt_rewrite.aln")
    (slice-until (top "xao-emit-lean-proof-text") "tools/opt/xa_opt_lean.aln")
    (slice-until (top "xao-st-test-r2-fixes") "tools/opt/xa_opt_selftest_a.aln")
    (slice-until (top "xao-run-self-test") "tools/opt/xa_opt_selftest_b.aln")
    (slice-until (top "xao-mg-resolve") "tools/opt/xa_opt_guard.aln")))
