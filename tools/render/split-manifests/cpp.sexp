;; Wave R1b contiguous split of tools/render/xa_render_cpp.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_cpp.aln")
  (default "tools/render/xa_render_cpp_prelude.aln")
  (rules
    (slice-until (top "xar-cpp-pat-list") "tools/render/xa_render_cpp.aln")
    (slice-until (top "xar-cpp-render-module-env") "tools/render/xa_render_cpp_forms.aln")))
