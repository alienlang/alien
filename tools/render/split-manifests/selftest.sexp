;; Wave R1b contiguous split of tools/render/xa_render_selftest.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_selftest.aln")
  (default "tools/render/xa_render_selftest_types.aln")
  (rules
    (slice-until (top "xar-st-wave2-edge-checks") "tools/render/xa_render_selftest.aln")
    (slice-until (top "xar-st-t9b-src") "tools/render/xa_render_selftest_regress.aln")))
