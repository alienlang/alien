;; Wave R1b split manifest for tools/xa_verify.aln (docs/REFACTORING-PLAN.md section 4).
;; Eight contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (VERIFY_MODULES) into build/xa_verify_all.aln.
;; The shards are byte-exact manifest output only at the mechanical split commit; the follow-up
;; decomposition commit edits them, so replay `split-file.aln --check` against that commit.
(split-manifest
  (source "tools/xa_verify.aln")
  (default "tools/xa_verify.aln")
  (rules
    (slice-until (top "xan-expand-thread-forms") "tools/verify/xa_verify_parse.aln")
    (slice-until (top "xan-cg-scan-typed") "tools/verify/xa_verify_audit.aln")
    (slice-until (top "xan-prove-refutation") "tools/verify/xa_verify_kernel.aln")
    (slice-until (top "xan-vc-eval-measure-expr") "tools/verify/xa_verify_vc.aln")
    (slice-until (top "xan-mnorm-needed-p") "tools/verify/xa_verify_vc_eval.aln")
    (slice-until (top "xan-verify-source") "tools/verify/xa_verify_traits.aln")
    (slice-until (top "xan-st-t7-types") "tools/verify/xa_verify_equiv.aln")
    (slice-until (top "xan-st-t11-bad-redteam") "tests/tools/verify/xa_verify_selftest.aln")))
