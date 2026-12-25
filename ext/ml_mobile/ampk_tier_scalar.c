/* C ABI for ampk_scalar_s.aln. Only C unpacks the caller's array of activation pointers. */
#include "ampk_kernels.h"
#include "ampk_internal.h"
typedef const uint8_t *bytes;
AMPK_INTERNAL int64_t ampk_scalar_quant(AMPK_RO, AMPK_RW, int64_t);
AMPK_INTERNAL int64_t ampk_scalar_rows(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, int64_t);
AMPK_INTERNAL float ampk_scalar_k(AMPK_RO, int64_t, AMPK_RO, int64_t, AMPK_RO, int64_t);
AMPK_INTERNAL float ampk_scalar_e10_dot_f32(AMPK_RO, AMPK_RO);
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n) { return ampk_scalar_e10_dot_f32(x, n, y, n); }
#define QUANT(N) int ampk_quant_a8_##N##_scalar(const float *x, size_t k, uint8_t *o) \
    { return (int)ampk_scalar_quant(x, k, o, k / N * AMPK_A8_##N##_BYTES, N); }
QUANT(32) QUANT(256)

static void rows(int q4, size_t r, bytes w, bytes s, bytes const *a, size_t m, size_t n, float *o) {
    size_t len = n * r * (q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES), scales = 2 * r * n;
    for (size_t i = 0; i < m; i++)
        ampk_scalar_rows(w, r == 1 ? len : len - scales, s, r == 1 ? len : scales,
                         n ? a[i] : NULL, n * AMPK_A8_32_BYTES, o + i * r, r, q4);
}
#define Q_ROWS(Q, F) \
    float ampk_dot_##Q##_a8_32_scalar(bytes w, bytes a, size_t n) \
        { float o; rows(F, 1, w, w, &a, 1, n, &o); return o; } \
    void ampk_dot_##Q##_l1_a8_32_scalar(bytes w, bytes s, bytes a, size_t n, float o[4]) \
        { rows(F, 4, w, s, &a, 1, n, o); } \
    void ampk_dot_##Q##_l1_mt_a8_32_scalar(bytes w, bytes s, bytes const *a, size_t m, size_t n, float *o) \
        { rows(F, 4, w, s, a, m, n, o); } \
    void ampk_dot_##Q##_l2_a8_32_scalar(bytes w, bytes s, bytes const *a, size_t m, size_t n, float *o) \
        { rows(F, 8, w, s, a, m, n, o); }
Q_ROWS(q8_0, 0)
Q_ROWS(q4_0, 1)

#define Q_K(Q, F, B, H, D, HB, QB) \
    float ampk_dot_##Q##_a8_256_scalar(bytes w, bytes a, size_t n) \
        { return n ? ampk_scalar_k(w + H, n*B - H, B, w + D, n*B - D, B, a, n*AMPK_A8_256_BYTES, F) : 0.0f; } \
    float ampk_dot_##Q##_l3_a8_256_scalar(bytes q, bytes h, bytes a, size_t n) \
        { return ampk_scalar_k(h, n*HB, HB, q, n*QB, QB, a, n*AMPK_A8_256_BYTES, F); } \
    void ampk_dot_##Q##_mt_a8_256_scalar(bytes h, size_t hs, bytes q, size_t qs, bytes const *a, \
                                         size_t m, size_t n, float *o) { \
        for (size_t i = 0; i < m; i++) o[i] = n ? ampk_scalar_k(h, (n-1)*hs+HB, hs, q, (n-1)*qs+QB, qs, \
                                                                 a[i], n*AMPK_A8_256_BYTES, F) : 0.0f; }
Q_K(q4_k, 0, AMPK_Q4_K_BYTES, 0, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES)
Q_K(q6_k, 1, AMPK_Q6_K_BYTES, AMPK_Q6_K_Q_BYTES, 0, AMPK_Q6_K_HDR_BYTES, AMPK_Q6_K_Q_BYTES)

const ampk_tier ampk_tier_scalar = AMPK_TIER_INIT("scalar", scalar, scalar, NULL, scalar,
    ampk_dot_q8_0_l2_a8_32_scalar, NULL, ampk_dot_q4_0_l2_a8_32_scalar, scalar, NULL, NULL);
