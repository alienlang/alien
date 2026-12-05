;; Wave R1b contiguous split of tools/render/xa_render_go.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_go.aln")
  (default "tools/render/xa_render_go_forms.aln")
  (rules
    (slice-until (top "xar-go-call-stmt-p") "tools/render/xa_render_go.aln")))
