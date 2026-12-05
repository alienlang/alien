;; Wave R1b contiguous split of tools/render/xa_render_core.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_core.aln")
  (default "tools/render/xa_render_core_types.aln")
  (rules
    (slice-until (top "xar-strip-bang") "tools/render/xa_render_core.aln")
    (slice-until (top "xar-num-kind-of-type") "tools/render/xa_render_core_traits.aln")))
