/* AMPK binary64 sampler (Section 7.7; freestanding C11, zero heap allocations, bit-exact with ref_sample.aln).
 * Typed Alien-S handles filtering and sampling. Retain NEON until v128 supports horizontal maximum. */
#include <stddef.h>
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__aarch64__)
/* Only inspect lanes of potential winners. Strict comparisons keep the lowest ID on ties. */
static int sample_greedy_simd(const float *x, uint32_t n, int32_t *out, ampk_err *e) {
    float best = x[0]; uint32_t id = 0u, i = 0u;
    for (; i + 4u <= n; i += 4u) {
        ampk_v4f v = ampk_v4f_ld(x + i);
        if (__builtin_expect(ampk_v4u_any(ampk_v4f_nonfinite(v)), 0)) goto bad;
        if (__builtin_expect(vmaxvq_f32(v) > best, 0))
            for (uint32_t j = i; j < i + 4u; j++) if (x[j] > best) { best = x[j]; id = j; }
    }
    for (; i < n; i++) {
        if (!ampk_is_finite(x[i])) goto bad;
        if (x[i] > best) { best = x[i]; id = i; }
    }
    *out = (int32_t)id; return AMPK_OK;
bad:
    return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
}
#endif

_Static_assert(sizeof(ampk_sampling) == 48u, "ampk_sampling ABI size");
_Static_assert(offsetof(ampk_sampling, temperature) == 0u, "temperature offset");
_Static_assert(offsetof(ampk_sampling, top_k) == 8u, "top_k offset");
_Static_assert(offsetof(ampk_sampling, top_p) == 16u, "top_p offset");
_Static_assert(offsetof(ampk_sampling, min_p) == 24u, "min_p offset");
_Static_assert(offsetof(ampk_sampling, repetition_penalty) == 32u, "repetition_penalty offset");
_Static_assert(offsetof(ampk_sampling, seed) == 40u, "seed offset");

AMPK_INTERNAL int64_t ampk_sample_e10_core(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, int64_t philox_pos);

int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask, const int32_t *hist, uint32_t hist_len,
                     uint64_t philox_pos, uint8_t *scratch, uint64_t scratch_size, const ampk_sampling *s,
                     int32_t *out_token, ampk_err *e) {
    if (!logits || !scratch || !out_token || !s || vocab == 0u)
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid sampling arguments");
    int64_t bmp_b = (int64_t)(((uint64_t)vocab + 7u) / 8u);
#if defined(__aarch64__)
    if (!mask && vocab <= 134217728u && (s->temperature == 0.0 || s->top_k == 1) &&
        s->repetition_penalty == 1.0 && ampk_validate_sampling_params(s, vocab) &&
        scratch_size >= 12ull * vocab + (uint64_t)bmp_b)
        return sample_greedy_simd(logits, vocab, out_token, e);
#endif
    int64_t slen = (scratch_size > (uint64_t)INT64_MAX) ? INT64_MAX : (int64_t)scratch_size;
    int64_t hlen = (hist && hist_len > 0u) ? (int64_t)(4ull * (uint64_t)hist_len) : 0;
    int64_t rc = ampk_sample_e10_core(logits, (int64_t)vocab, mask ? mask : scratch, mask ? bmp_b : 0,
                                      (hlen > 0) ? (const uint8_t *)(const void *)hist : scratch, hlen,
                                      scratch, slen, (const uint8_t *)(const void *)s, (int64_t)sizeof(*s),
                                      (int64_t)philox_pos);
    if (rc >= 0) { *out_token = (int32_t)rc; return AMPK_OK; }
    if (rc == -2) return ampk_set_err(e, AMPK_ERR_ARG, "sampler scratch too small");
    if (rc == -5) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
    if (rc == -9) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");
    return ampk_set_err(e, AMPK_ERR_ARG, "invalid sampling arguments");
}
