;;; Dispatch tables of the NEON and DotProd tiers, appended to their leaves in the same object by build_scalar.aln.
;;; Keep the slot order and null entries in sync with ampk_tier in include/ampk_kernels.h.
(const-table neon_name (array u8 5) (110 101 111 110 0)) ; "neon\0"

(const-ptr-table ampk_tier_neon
  ((const-addr neon_name)
   (leaf-addr ampk_quant_a8_32_neon)
   (leaf-addr ampk_quant_a8_256_neon)
   (leaf-addr ampk_dot_q8_0_a8_32_neon)
   null
   (leaf-addr ampk_dot_q4_0_a8_32_neon)
   (leaf-addr ampk_dot_q8_0_l1_a8_32_neon)
   (leaf-addr ampk_dot_q8_0_l1_mt_a8_32_neon)
   (leaf-addr ampk_dot_q4_0_l1_a8_32_neon)
   (leaf-addr ampk_dot_q4_0_l1_mt_a8_32_neon)
   (leaf-addr ampk_dot_q8_0_l2_a8_32_neon)
   null
   (leaf-addr ampk_dot_q4_0_l2_a8_32_neon)
   (leaf-addr ampk_dot_q4_k_a8_256_neon)
   (leaf-addr ampk_dot_q4_k_l3_a8_256_neon)
   (leaf-addr ampk_dot_q4_k_mt_a8_256_neon)
   (leaf-addr ampk_dot_q6_k_a8_256_neon)
   (leaf-addr ampk_dot_q6_k_l3_a8_256_neon)
   (leaf-addr ampk_dot_q6_k_mt_a8_256_neon)
   null
   null
   (leaf-addr ampk_dot_f32_neon))
  :export)

;; DotProd takes quantization and the f32 dot from NEON.
(const-table dotprod_name (array u8 8) (100 111 116 112 114 111 100 0)) ; "dotprod\0"

(const-ptr-table ampk_tier_dotprod
  ((const-addr dotprod_name)
   (leaf-addr ampk_quant_a8_32_neon)
   (leaf-addr ampk_quant_a8_256_neon)
   (leaf-addr ampk_dot_q8_0_a8_32_dotprod)
   (leaf-addr ampk_dot_q8_0_4r_a8_32_dotprod)
   (leaf-addr ampk_dot_q4_0_a8_32_dotprod)
   (leaf-addr ampk_dot_q8_0_l1_a8_32_dotprod)
   (leaf-addr ampk_dot_q8_0_l1_mt_a8_32_dotprod)
   (leaf-addr ampk_dot_q4_0_l1_a8_32_dotprod)
   (leaf-addr ampk_dot_q4_0_l1_mt_a8_32_dotprod)
   (leaf-addr ampk_dot_q8_0_l2_a8_32_dotprod)
   null
   (leaf-addr ampk_dot_q4_0_l2_a8_32_dotprod)
   (leaf-addr ampk_dot_q4_k_a8_256_dotprod)
   (leaf-addr ampk_dot_q4_k_l3_a8_256_dotprod)
   (leaf-addr ampk_dot_q4_k_mt_a8_256_dotprod)
   (leaf-addr ampk_dot_q6_k_a8_256_dotprod)
   (leaf-addr ampk_dot_q6_k_l3_a8_256_dotprod)
   (leaf-addr ampk_dot_q6_k_mt_a8_256_dotprod)
   (leaf-addr ampk_dot_q4_k_4r_a8_256_dotprod)
   (leaf-addr ampk_dot_q6_k_4r_a8_256_dotprod)
   (leaf-addr ampk_dot_f32_neon))
  :export)
