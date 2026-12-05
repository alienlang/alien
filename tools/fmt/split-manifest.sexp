;; Wave R1b split manifest for tools/xa_fmt.aln (docs/REFACTORING-PLAN.md section 4).
;; Five contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (FMT_MODULES) into build/xa_fmt_all.aln.
(split-manifest
  (source "tools/xa_fmt.aln")
  (default "tools/xa_fmt.aln")
  (rules
    (slice-until (top "xaf-try-then-guard") "tools/fmt/xa_fmt_core.aln")
    (slice-until (top "xaf-flatten-andor-items") "tools/fmt/xa_fmt_fold.aln")
    (slice-until (top "xaf-format-source") "tools/fmt/xa_fmt_emit.aln")
    (slice-until (top "xaf-discover-files") "tools/fmt/xa_fmt_discover.aln")
    (slice-until (top "xaf-run-self-test") "tools/fmt/xa_fmt_selftest.aln")))
