;; Wave R1a split manifest for tools/xa_air_eval.aln (docs/REFACTORING-PLAN.md section 4).
;; Five contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (AIR_EVAL_MODULES) into build/xa_air_eval_all.aln.
;; The shards are byte-exact manifest output only at the mechanical split commit; the follow-up
;; decomposition commit edits them, so replay `split-file.aln --check` against that commit.
(split-manifest
  (source "tools/xa_air_eval.aln")
  (default "tools/xa_air_eval.aln")
  (rules
    (slice-until (top "xaire-check-facts-list") "tools/air_eval/xa_air_eval_core.aln")
    (slice-until (top "xaire-vec-ref-val") "tools/air_eval/xa_air_eval_mem.aln")
    (slice-until (top "xaire-eval-simd") "tools/air_eval/xa_air_eval_exec.aln")
    (slice-until (top "xaire-run-src-io") "tools/air_eval/xa_air_eval_builtins.aln")
    (slice-until (top "xaire-report-self-tests") "tools/air_eval/xa_air_eval_selftest.aln")))
