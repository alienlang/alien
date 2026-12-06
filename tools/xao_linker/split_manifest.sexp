;; Reproduce the mechanical split against this commit's parent source.
(split-manifest
  (source "tools/xa_xao_linker.aln")
  (default "tools/xa_xao_linker.aln")
  (rules
    (slice-until (top "xal-parse-xao1") "tools/xao_linker/xa_xao_objects.aln")
    (slice-until (top "xal-link-emit-elf64") "tools/xao_linker/xa_xao_elf.aln")
    (slice-until (top "xal-collect-global-decls-h16") "tools/xao_linker/xa_xao_interfaces.aln")
    (slice-until (top "xal-build-manifest-private") "tools/xao_linker/xa_xao_build.aln")
    (slice-until (top "xal-run-self-test") "tools/xao_linker/xa_xao_self_test.aln")
    (slice-until (top "xal-run-self-test-all") "tools/xao_linker/xa_xao_cli.aln")))
