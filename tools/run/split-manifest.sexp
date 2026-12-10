;; Wave R1b split manifest for tools/xa_run.aln (docs/REFACTORING-PLAN.md section 4).
;; Two contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (RUN_MODULES) into build/xa_run_all.aln.
(split-manifest
  (source "tools/xa_run.aln")
  (default "tools/xa_run.aln")
  (rules
    (slice-until (top "xar-compute-cache-key") "tools/run/xa_run_core.aln")
    (slice-until (top "xar-run-self-test") "tools/run/xa_run_exec.aln")))
