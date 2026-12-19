;; Wave R2d split manifest for tools/xa_cli.aln (docs/REFACTORING-PLAN.md section 4).
;; Shards concatenated by the Makefile (CLI_MODULES) into build/xa_cli_all.aln.
(split-manifest
  (source "tools/xa_cli.aln")
  (default "tools/xa_cli.aln")
  (rules
    (slice-until (top "xac-append-run-flags") "tools/alien_cli/xa_cli_core.aln")
    (slice-until (top "xac-do-jit") "tools/alien_cli/xa_cli_daemon_jit.aln")
    (slice-until (top "xac-skip-str-bytes") "tools/alien_cli/xa_cli_compile.aln")
    (slice-until (top "xac-cleanup-bundle") "tools/alien_cli/xa_cli_bundle.aln")
    (slice-until (top "xac-orig-label") "tools/alien_cli/xa_cli_verify.aln")
    (slice-until (top "xac-on-post-compile") "tools/alien_cli/xa_cli_opt_notes.aln")))
