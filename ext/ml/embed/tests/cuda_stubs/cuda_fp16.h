#ifndef AE_HOST_STUB_CUDA_FP16_H
#define AE_HOST_STUB_CUDA_FP16_H

/* Minimal host-side __half stub with exact IEEE-754 binary16 -> binary32 conversion. */

#include <stdint.h>
#include <string.h>

typedef struct __half {
    uint16_t raw;
} __half;

static inline float __half2float(__half h) {
    uint32_t s = ((uint32_t)h.raw & 0x8000u) << 16;
    uint32_t e = ((uint32_t)h.raw >> 10) & 0x1fu;
    uint32_t m = (uint32_t)h.raw & 0x03ffu;
    uint32_t f = 0u;
    if (e == 0u) {
        if (m == 0u) {
            f = s;
        } else {
            int shift = 0;
            while ((m & 0x0400u) == 0u) {
                m <<= 1;
                shift++;
            }
            m &= 0x03ffu;
            uint32_t exp32 = (uint32_t)(127 - 14 - shift);
            f = s | (exp32 << 23) | (m << 13);
        }
    } else if (e == 31u) {
        f = s | 0x7f800000u | (m << 13);
        if (m != 0u) f |= 0x00400000u; /* quiet NaN */
    } else {
        uint32_t exp32 = e + (127u - 15u);
        f = s | (exp32 << 23) | (m << 13);
    }
    float out = 0.0f;
    memcpy(&out, &f, 4u);
    return out;
}

#endif /* AE_HOST_STUB_CUDA_FP16_H */
