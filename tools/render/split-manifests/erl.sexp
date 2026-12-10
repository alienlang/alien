;; Wave R1b contiguous split of tools/render/xa_render_erl.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_erl.aln")
  (default "tools/render/xa_render_erl_forms.aln")
  (rules
    (slice-until (top "xar-erl-render-asserts") "tools/render/xa_render_erl.aln")))
