;;; Dispatch table of the scalar tier, appended to its leaves in the same object by build_scalar.aln, which gives it the form each target needs (a relocated pointer table on ELF and Wasm32, a read-only static on Mach-O).
;;; Keep the slot order and null entries in sync with ampk_tier in include/ampk_kernels.h.
(const-table scalar_name (array u8 7) (115 99 97 108 97 114 0)) ; "scalar\0"

(const-ptr-table ampk_tier_scalar
  ((const-addr scalar_name)
   (leaf-addr ampk_quant_a8_32_scalar)
   (leaf-addr ampk_quant_a8_256_scalar)
   (leaf-addr ampk_dot_q8_0_a8_32_scalar)
   null
   (leaf-addr ampk_dot_q4_0_a8_32_scalar)
   (leaf-addr ampk_dot_q8_0_l1_a8_32_scalar)
   (leaf-addr ampk_dot_q8_0_l1_mt_a8_32_scalar)
   (leaf-addr ampk_dot_q4_0_l1_a8_32_scalar)
   (leaf-addr ampk_dot_q4_0_l1_mt_a8_32_scalar)
   (leaf-addr ampk_dot_q8_0_l2_a8_32_scalar)
   null
   (leaf-addr ampk_dot_q4_0_l2_a8_32_scalar)
   (leaf-addr ampk_dot_q4_k_a8_256_scalar)
   (leaf-addr ampk_dot_q4_k_l3_a8_256_scalar)
   (leaf-addr ampk_dot_q4_k_mt_a8_256_scalar)
   (leaf-addr ampk_dot_q6_k_a8_256_scalar)
   (leaf-addr ampk_dot_q6_k_l3_a8_256_scalar)
   (leaf-addr ampk_dot_q6_k_mt_a8_256_scalar)
   null
   null
   (leaf-addr ampk_dot_f32_scalar))
  :export)
