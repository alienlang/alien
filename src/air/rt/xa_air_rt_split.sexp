;; R5a symbol-to-shard map for rebasing edits to the pre-split src/xa_air_rt.aln.
;; Replay on the parent revision to recover the mechanical move; R5a then decomposes the six
;; core routine bundles into same-shard def- parts and splits the over-cap CPS dispatchers,
;; the x86-64 tail guard emitter and the self-test. src/xa_air_rt_w1_num.aln is split inside
;; xa-air-rt-w1n-routines: its routines from rt_err_f64_int through the Number <-> String
;; group moved to src/xa_air_rt_w1_num_big.aln (xa-air-rt-w1n-big-routines).
(split-manifest
  (source "src/xa_air_rt.aln")
  (default "src/xa_air_rt_link.aln")
  (rules
    (slice-until (top "xa-air-rt-s-form-p") "src/xa_air_rt.aln")
    (slice-until (top "xa-air-rt-bin-alu-op") "src/xa_air_rt_expand.aln")
    (slice-until (top "xa-air-rt-core-data") "src/xa_air_rt.aln")
    (slice-until (top "xa-air-rt-core-str-routines") "src/xa_air_rt_core.aln")
    (slice-until (top "xa-air-rt-core-routines") "src/xa_air_rt_core_str.aln")
    (slice-until (top "xa-air-rt-variadic-rt-p") "src/xa_air_rt_core.aln")))
