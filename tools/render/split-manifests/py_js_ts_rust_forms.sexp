;; Wave R1b contiguous split of tools/render/xa_render_py_js_ts_rust_forms.aln, in RENDER_MODULES order.
(split-manifest
  (source "tools/render/xa_render_py_js_ts_rust_forms.aln")
  (default "tools/render/xa_render_py_js_ts_rust_decls.aln")
  (rules
    (slice-until (top "xar-trait-tp-stbl") "tools/render/xa_render_py_js_ts_rust_forms.aln")))
