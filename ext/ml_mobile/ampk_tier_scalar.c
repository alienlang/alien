/* AMPK scalar tier: the portable C11 kernels every other tier must match bit for bit
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.4 and 5.5). */
#include "ampk_kernels.h"

/* Quantize one block of 32 finite or non-finite inputs to one A8_32 block (Section 5.4). */
static int quant_block_a8_32(const float *x, uint8_t *blk) {
    float amax = 0.0f;
    for (int j = 0; j < 32; j++) {
        if (!ampk_is_finite(x[j])) return AMPK_ERR_NONFINITE;
    }
    for (int j = 0; j < 32; j++) {
        amax = ampk_fmax(amax, ampk_bits_f32(ampk_f32_bits(x[j]) & 0x7FFFFFFFu));
    }
    uint16_t h = ampk_f32_to_f16(amax / 127.0f);
    if (h == 0x7C00u) return AMPK_ERR_RANGE;
    if (h == 0) {
        AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES);
        return AMPK_OK;
    }
    float id = 127.0f / amax;
    int32_t s = 0;
    for (int j = 0; j < 32; j++) {
        int32_t q = (int32_t)ampk_rne_small(x[j] * id);
        if (q > 127) q = 127;
        if (q < -127) q = -127;
        blk[4 + j] = (uint8_t)(int8_t)q;
        s += q;
    }
    ampk_store_u16(blk, h);
    ampk_store_u16(blk + 2, (uint16_t)(int16_t)s);
    return AMPK_OK;
}

int ampk_quant_a8_32_scalar(const float *x, size_t k, uint8_t *out) {
    if (k % 32 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 32; b++) {
        int rc = quant_block_a8_32(x + b * 32, out + b * AMPK_A8_32_BYTES);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Block b contributes f32(isum) * (dw * da); two accumulators by block parity (Section 5.5). */
float ampk_dot_q8_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        int32_t isum = 0;
        for (int j = 0; j < 32; j++) {
            isum += (int32_t)(int8_t)wb[2 + j] * (int32_t)(int8_t)ab[4 + j];
        }
        float scale = ampk_f16_to_f32(ampk_load_u16(wb)) * ampk_f16_to_f32(ampk_load_u16(ab));
        acc[b & 1u] += (float)isum * scale;
    }
    return acc[0] + acc[1];
}

/* Q4_0 weights are (n - 8) for the nibble n: low nibbles hold elements 0..15, high ones 16..31. */
float ampk_dot_q4_0_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        int32_t isum = 0;
        for (int j = 0; j < 16; j++) {
            int32_t lo = (int32_t)(wb[2 + j] & 15u) - 8;
            int32_t hi = (int32_t)(wb[2 + j] >> 4) - 8;
            isum += lo * (int32_t)(int8_t)ab[4 + j] + hi * (int32_t)(int8_t)ab[4 + 16 + j];
        }
        float scale = ampk_f16_to_f32(ampk_load_u16(wb)) * ampk_f16_to_f32(ampk_load_u16(ab));
        acc[b & 1u] += (float)isum * scale;
    }
    return acc[0] + acc[1];
}

/* Layout-1 (R=4, C=32) Q8_0 4-row group dot product with A8_32 activations (Sections 4.3, 5.5). */
void ampk_dot_q8_0_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    float acc[4][2] = {{0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        float da = ampk_f16_to_f32(ampk_load_u16(ab));
        for (size_t l = 0; l < 4u; l++) {
            const uint8_t *ql = wq + (b * 4u + l) * 32u;
            int32_t isum = 0;
            for (int j = 0; j < 32; j++) {
                isum += (int32_t)(int8_t)ql[j] * (int32_t)(int8_t)ab[4 + j];
            }
            float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 4u + l) * 2u));
            acc[l][b & 1u] += (float)isum * (dw * da);
        }
    }
    for (size_t l = 0; l < 4u; l++) out[l] = acc[l][0] + acc[l][1];
}

/* Layout-1 (R=4, C=16) XOR-0x88 Q4_0 4-row group dot product with A8_32 activations (Section 8.1,
 * Theorems B3 and B4: shifted signed bytes give exact 16 * isum, divided by 16). */
void ampk_dot_q4_0_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    float acc[4][2] = {{0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        float da = ampk_f16_to_f32(ampk_load_u16(ab));
        for (size_t l = 0; l < 4u; l++) {
            const uint8_t *ql = wq + (b * 4u + l) * 16u;
            int32_t sum16 = 0;
            for (int j = 0; j < 16; j++) {
                int8_t wlo = (int8_t)(uint8_t)(ql[j] << 4);
                int8_t whi = (int8_t)(uint8_t)(ql[j] & 0xF0u);
                sum16 += (int32_t)wlo * (int32_t)(int8_t)ab[4 + j] + (int32_t)whi * (int32_t)(int8_t)ab[4 + 16 + j];
            }
            int32_t isum = sum16 / 16;
            float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 4u + l) * 2u));
            acc[l][b & 1u] += (float)isum * (dw * da);
        }
    }
    for (size_t l = 0; l < 4u; l++) out[l] = acc[l][0] + acc[l][1];
}

/* Eight interleaved partial sums, element e into p[e mod 8], combined pairwise (Section 5.5). */
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n) {
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (size_t e = 0; e < n; e++) {
        float t = x[e] * y[e];
        p[e & 7u] += t;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

const ampk_tier ampk_tier_scalar = {
    "scalar",
    ampk_quant_a8_32_scalar,
    ampk_dot_q8_0_a8_32_scalar,
    ampk_dot_q4_0_a8_32_scalar,
    ampk_dot_q8_0_l1_a8_32_scalar,
    ampk_dot_q4_0_l1_a8_32_scalar,
    ampk_dot_f32_scalar,
};
