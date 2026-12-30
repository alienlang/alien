;;; Dispatch tables of the Wasm32 tiers, appended to their leaves in the same object by build_wasm.aln, because a
;;; pointer table names only leaves of its own compilation unit. A relaxed object therefore holds the SIMD128 leaves
;;; as well, and both tables: the relaxed tier borrows its A8 quantization, Q8_0 dots and f32 dot from SIMD128, while
;;; its Q4_0, Q4_K and Q6_K dots use the relaxed dot on unsigned 4-bit and 6-bit weights. The SIMD128 object holds no
;;; relaxed instruction, since only leaves that name one contain it. Keep the slot order in sync with ampk_tier in
;;; include/ampk_kernels.h. build_wasm.aln appends the first table alone for SIMD128, since a table can't name a leaf
;;; that isn't in its unit.

(const-table wasm_name (array u8 13) (119 97 115 109 95 115 105 109 100 49 50 56 0)) ; "wasm_simd128\0"

(const-ptr-table ampk_tier_wasm
  ((const-addr wasm_name)
   (leaf-addr ampk_quant_a8_32_wasm)
   (leaf-addr ampk_quant_a8_256_wasm)
   (leaf-addr ampk_dot_q8_0_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_4r_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l1_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l1_mt_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_l1_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_l1_mt_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l2_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l2_rg_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_l2_a8_32_wasm)
   (leaf-addr ampk_dot_q4_k_a8_256_wasm)
   (leaf-addr ampk_dot_q4_k_l3_a8_256_wasm)
   (leaf-addr ampk_dot_q4_k_mt_a8_256_wasm)
   (leaf-addr ampk_dot_q6_k_a8_256_wasm)
   (leaf-addr ampk_dot_q6_k_l3_a8_256_wasm)
   (leaf-addr ampk_dot_q6_k_mt_a8_256_wasm)
   (leaf-addr ampk_dot_q4_k_4r_a8_256_wasm)
   (leaf-addr ampk_dot_q6_k_4r_a8_256_wasm)
   (leaf-addr ampk_dot_f32_wasm))
  :u32 :export)

;; Relaxed-SIMD keeps the SIMD128 A8 quantization, Q8_0 dots and f32 dot.

(const-table wasm_relaxed_name (array u8 13) (119 97 115 109 95 114 101 108 97 120 101 100 0)) ; "wasm_relaxed\0"

(const-ptr-table ampk_tier_wasm_relaxed
  ((const-addr wasm_relaxed_name)
   (leaf-addr ampk_quant_a8_32_wasm)
   (leaf-addr ampk_quant_a8_256_wasm)
   (leaf-addr ampk_dot_q8_0_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_4r_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_a8_32_wasm_relaxed)
   (leaf-addr ampk_dot_q8_0_l1_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l1_mt_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_l1_a8_32_wasm_relaxed)
   (leaf-addr ampk_dot_q4_0_l1_mt_a8_32_wasm_relaxed)
   (leaf-addr ampk_dot_q8_0_l2_a8_32_wasm)
   (leaf-addr ampk_dot_q8_0_l2_rg_a8_32_wasm)
   (leaf-addr ampk_dot_q4_0_l2_a8_32_wasm_relaxed)
   (leaf-addr ampk_dot_q4_k_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q4_k_l3_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q4_k_mt_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q6_k_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q6_k_l3_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q6_k_mt_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q4_k_4r_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_q6_k_4r_a8_256_wasm_relaxed)
   (leaf-addr ampk_dot_f32_wasm))
  :u32 :export)
