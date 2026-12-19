#ifndef AE_HOST_STUB_CUDA_BF16_H
#define AE_HOST_STUB_CUDA_BF16_H

/* Minimal host-side __nv_bfloat16 stub with exact IEEE-754 RNE float -> BF16 conversion. */

#include <stdint.h>
#include <string.h>

typedef struct __nv_bfloat16 {
    uint16_t raw;
} __nv_bfloat16;

static inline __nv_bfloat16 __float2bfloat16_rn(float f) {
    uint32_t u = 0;
    memcpy(&u, &f, 4u);
    if ((u & 0x7fffffffu) > 0x7f800000u) {
        /* Preserve quiet NaN payload */
        __nv_bfloat16 out;
        out.raw = (uint16_t)((u >> 16) | 0x0040u);
        return out;
    }
    uint32_t lsb = (u >> 16) & 1u;
    uint32_t rounded = u + 0x7fffu + lsb;
    __nv_bfloat16 out;
    out.raw = (uint16_t)(rounded >> 16);
    return out;
}

#endif /* AE_HOST_STUB_CUDA_BF16_H */
