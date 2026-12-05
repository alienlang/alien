;; R4b symbol-to-shard map for replaying the mechanical assembler split on the parent.
;; R4b also decomposes the O2 peephole emitter, GAS printer, and raw encoder.
(split-manifest
  (source "src/xa_ir_asm.aln")
  (default "src/xa_ir_asm_enc.aln")
  (rules
    (slice-until (top "xa-emit-gas") "src/xa_ir_asm.aln")
    (assign (top "xa-chk-i32-lbl") "src/xa_ir_asm_enc.aln")))