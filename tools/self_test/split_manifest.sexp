;; Wave R2b split manifest for tools/xa_self_test.aln (docs/REFACTORING-PLAN.md section 4).
;; Seven contiguous original-order shards plus the thin CLI driver, concatenated by the
;; Makefile (SELF_TEST_MODULES) into build/xa_self_test_all.aln.
;; The shards are byte-exact manifest output only at the mechanical split commit; the follow-up
;; decomposition commit edits them, so replay `split-file.aln --check` against that commit.
(split-manifest
  (source "tools/xa_self_test.aln")
  (default "tools/xa_self_test.aln")
  (rules
    (slice-until (top "xat-phase0-wave12-selfcheck") "tools/self_test/xa_st_core.aln")
    (slice-until (top "xat-ir-test-args-str") "tools/self_test/xa_st_phase0.aln")
    (slice-until (top "xat-p9-types-src") "tools/self_test/xa_st_phases1_8.aln")
    (slice-until (top "xat-sec-sandbox-src") "tools/self_test/xa_st_phases9_13.aln")
    (slice-until (top "xat-check-cli-rejects-loop") "tools/self_test/xa_st_phases14_15.aln")
    (slice-until (top "xat-p17a-src") "tools/self_test/xa_st_phases16_17.aln")
    (slice-until (top "xat-default-cfg") "tools/self_test/xa_st_phases18plus.aln")))
