#include "ae_flash_varlen.cuh"
#include "ae_kernels.cuh"
#include "ae_vit_kernels.cuh"

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<64, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d64_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<64, 1>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d80_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                        const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                        uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<80, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_bidir(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                         const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                         uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<128, 0>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }

extern "C" __global__ void __launch_bounds__(128, 2)
ae_flash_attn_d128_causal(const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                          const AeAttnWorkItem *w, const uint32_t *nt, uint16_t *O,
                          uint32_t Hq, uint32_t Hkv, uint32_t qs, uint32_t kvs, float scale_log2e)
{ ae_flash_attn_varlen_fwd_bf16_impl<128, 1>(Q, K, V, w, nt, O, Hq, Hkv, qs, kvs, scale_log2e); }
