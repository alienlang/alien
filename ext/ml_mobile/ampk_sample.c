/* AMPK binary64 sampler (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.7).
 * Freestanding C11, zero heap allocations: stores parallel `double vals[vocab]`, `uint32_t ids[vocab]`
 * and history bitmap `uint8_t bmp[ceil(vocab / 8)]` inside `SAMPLER_SCRATCH` (exact 12*vocab + ceil(vocab/8)
 * bytes, Appendix A.6). Matches `lib/ml_mobile/ref_sample.aln` bit for bit. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#if defined(__aarch64__)
#include <arm_neon.h>
#endif

/* Strict ordering: candidate `a` precedes `b` iff `va > vb` or (`va == vb` and `ia < ib`). */
static inline int cand_before(double va, uint32_t ia, double vb, uint32_t ib) {
    return (va > vb) || (va == vb && ia < ib);
}

/* Sift-down for a max-heap ordered by the REVERSE of `cand_before` so heap-popping produces
 * descending `val`, ascending `id` order in-place with O(1) extra space. */
static void heap_sift_down(double *vals, uint32_t *ids, uint32_t start, uint32_t end) {
    uint32_t root = start;
    for (;;) {
        uint32_t child = 2u * root + 1u;
        if (child >= end) break;
        uint32_t worst = root;
        if (cand_before(vals[worst], ids[worst], vals[child], ids[child])) worst = child;
        if (child + 1u < end && cand_before(vals[worst], ids[worst], vals[child + 1u], ids[child + 1u]))
            worst = child + 1u;
        if (worst == root) break;
        double tv = vals[root]; vals[root] = vals[worst]; vals[worst] = tv;
        uint32_t ti = ids[root]; ids[root] = ids[worst]; ids[worst] = ti;
        root = worst;
    }
}

/* In-place O(n log n) worst-case heapsort in descending val, ascending id order. */
static void sort_cands(double *vals, uint32_t *ids, uint32_t n) {
    if (n < 2u) return;
    for (uint32_t i = n / 2u; i > 0u; i--) heap_sift_down(vals, ids, i - 1u, n);
    for (uint32_t end = n - 1u; end > 0u; end--) {
        double tv = vals[0]; vals[0] = vals[end]; vals[end] = tv;
        uint32_t ti = ids[0]; ids[0] = ids[end]; ids[end] = ti;
        heap_sift_down(vals, ids, 0u, end);
    }
}

static void fill_hist_bmp(const int32_t *hist, uint32_t hist_len, uint32_t vocab, uint8_t *bmp, uint64_t bmp_bytes) {
    AMPK_MEMSET(bmp, 0, (size_t)bmp_bytes);
    for (uint32_t i = 0; i < hist_len; i++) {
        int32_t tid = hist[i];
        if (tid >= 0 && (uint32_t)tid < vocab) bmp[(uint32_t)tid >> 3] |= (uint8_t)(1u << ((uint32_t)tid & 7u));
    }
}

/* Zero-write greedy argmax (temperature == 0 or top_k == 1): never touches the 12*vocab scratch arrays. */
static int sample_greedy(const float *logits, uint32_t vocab, const uint8_t *mask,
                         const int32_t *hist, uint32_t hist_len, uint8_t *bmp, uint64_t bmp_bytes,
                         double rp, int32_t *out_token, ampk_err *e) {
#if defined(__aarch64__)
    if (!mask && rp == 1.0) {
        if (vocab == 0u) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");
        if (!ampk_is_finite(logits[0])) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        float best_f = logits[0];
        uint32_t best_id = 0u, id = 0u;
        const uint32x4_t expo = vdupq_n_u32(0x7F800000u);
        for (; id + 4u <= vocab; id += 4u) {
            float32x4_t v = vld1q_f32(logits + id);
            if (__builtin_expect(vmaxvq_u32(vceqq_u32(vandq_u32(vreinterpretq_u32_f32(v), expo), expo)) != 0u, 0)) {
                return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
            }
            if (__builtin_expect(vmaxvq_f32(v) > best_f, 0)) {
                for (uint32_t k = 0u; k < 4u; k++) {
                    float lf = logits[id + k];
                    if (lf > best_f) { best_f = lf; best_id = id + k; }
                }
            }
        }
        for (; id < vocab; id++) {
            float lf = logits[id];
            if (!ampk_is_finite(lf)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
            if (lf > best_f) { best_f = lf; best_id = id; }
        }
        *out_token = (int32_t)best_id;
        return AMPK_OK;
    }
#endif
    if (hist && rp != 1.0) fill_hist_bmp(hist, hist_len, vocab, bmp, bmp_bytes);
    int found = 0;
    double best_v = 0.0;
    uint32_t best_id = 0u;
    for (uint32_t id = 0; id < vocab; id++) {
        if (mask && ((mask[id >> 3] >> (id & 7u)) & 1u) == 0u) continue;
        float lf = logits[id];
        if (!ampk_is_finite(lf)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        double v = (double)lf;
        if (hist && rp != 1.0 && ((bmp[id >> 3] >> (id & 7u)) & 1u) != 0u) v = (v > 0.0) ? (v / rp) : (v * rp);
        if (!found || cand_before(v, id, best_v, best_id)) { found = 1; best_v = v; best_id = id; }
    }
    if (!found) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");
    *out_token = (int32_t)best_id;
    return AMPK_OK;
}

int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask,
                     const int32_t *hist, uint32_t hist_len, uint64_t philox_pos,
                     uint8_t *scratch, uint64_t scratch_size,
                     const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    if (!logits || !scratch || !out_token || !ampk_validate_sampling_params(s, vocab)) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid sampling arguments");
    }
    uint64_t bmp_bytes = ((uint64_t)vocab + 7u) / 8u, need = 12ull * (uint64_t)vocab + bmp_bytes;
    if (scratch_size < need) return ampk_set_err(e, AMPK_ERR_ARG, "sampler scratch too small");
    uint8_t *bmp = scratch + 12ull * (uint64_t)vocab;
    double rp = s->repetition_penalty;
    if (s->temperature == 0.0 || s->top_k == 1) {
        return sample_greedy(logits, vocab, mask, hist, hist_len, bmp, bmp_bytes, rp, out_token, e);
    }

    double *vals = (double *)(void *)scratch;
    uint32_t *ids = (uint32_t *)(void *)(scratch + 8ull * (uint64_t)vocab);
    if (hist && rp != 1.0) fill_hist_bmp(hist, hist_len, vocab, bmp, bmp_bytes);
    uint32_t k_lim = (s->top_k > 0) ? (uint32_t)s->top_k : vocab, count = 0u;
    for (uint32_t id = 0; id < vocab; id++) {
        if (mask && ((mask[id >> 3] >> (id & 7u)) & 1u) == 0u) continue;
        float lf = logits[id];
        if (!ampk_is_finite(lf)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        double v = (double)lf;
        if (hist && rp != 1.0 && ((bmp[id >> 3] >> (id & 7u)) & 1u) != 0u) v = (v > 0.0) ? (v / rp) : (v * rp);
        if (count < k_lim) {
            vals[count] = v; ids[count++] = id;
            if (count == k_lim && k_lim < vocab) {
                for (uint32_t i = count / 2u; i > 0u; i--) heap_sift_down(vals, ids, i - 1u, count);
            }
        } else if (cand_before(v, id, vals[0], ids[0])) {
            vals[0] = v; ids[0] = id; heap_sift_down(vals, ids, 0u, count);
        }
    }
    if (count == 0u) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");
    sort_cands(vals, ids, count);
    uint32_t kept = count;
    double l0 = vals[0], temp = s->temperature, z = 0.0;
    for (uint32_t i = 0; i < kept; i++) { vals[i] = ampk_exp_f64((vals[i] - l0) / temp); z += vals[i]; }
    for (uint32_t i = 0; i < kept; i++) vals[i] /= z;
    if (s->top_p < 1.0) {
        double csum = 0.0;
        for (uint32_t i = 0; i < kept; i++) { csum += vals[i]; if (csum >= s->top_p) { kept = i + 1u; break; } }
    }
    if (s->min_p > 0.0) {
        double thresh = s->min_p * vals[0];
        uint32_t nm = 0u;
        for (uint32_t i = 0; i < kept; i++) if (vals[i] >= thresh) { vals[nm] = vals[i]; ids[nm++] = ids[i]; }
        if (nm > 0u) kept = nm;
    }
    double tot = 0.0, acc = 0.0;
    for (uint32_t i = 0; i < kept; i++) tot += vals[i];
    uint32_t pw[4];
    ampk_philox4x32_10((uint32_t)(philox_pos & 0xFFFFFFFFull), (uint32_t)(philox_pos >> 32), 0u, 0u,
                       (uint32_t)(s->seed & 0xFFFFFFFFull), (uint32_t)(s->seed >> 32), pw);
    double target = ((double)(pw[0] >> 6) * 134217728.0 + (double)(pw[1] >> 5)) * 1.1102230246251565404e-16 * tot;
    uint32_t chosen = kept - 1u;
    for (uint32_t i = 0; i < kept; i++) { acc += vals[i]; if (acc > target) { chosen = i; break; } }
    *out_token = (int32_t)ids[chosen];
    return AMPK_OK;
}
