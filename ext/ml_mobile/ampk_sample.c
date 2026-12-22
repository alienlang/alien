/* AMPK binary64 sampler (Section 7.7; freestanding C11, zero heap allocations, bit-exact with ref_sample.aln). */
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#if defined(__aarch64__)
#include <arm_neon.h>
#endif

static inline int cand_before(double va, uint32_t ia, double vb, uint32_t ib) { return (va > vb) || (va == vb && ia < ib); }
static inline uint32_t bmp_bit(const uint8_t *b, uint32_t i) { return (b[i >> 3] >> (i & 7u)) & 1u; }
static inline void swap_cand(double *v, uint32_t *id, uint32_t a, uint32_t b) {
    double tv = v[a]; v[a] = v[b]; v[b] = tv;
    uint32_t ti = id[a]; id[a] = id[b]; id[b] = ti;
}

/* Sift-down for reverse-ordered max-heap (descending val, ascending id after in-place heapsort). */
static void heap_sift_down(double *vals, uint32_t *ids, uint32_t root, uint32_t end) {
    for (uint32_t child; (child = 2u * root + 1u) < end;) {
        uint32_t worst = cand_before(vals[root], ids[root], vals[child], ids[child]) ? child : root;
        if (child + 1u < end && cand_before(vals[worst], ids[worst], vals[child + 1u], ids[child + 1u])) worst = child + 1u;
        if (worst == root) break;
        swap_cand(vals, ids, root, worst); root = worst;
    }
}
static void sort_cands(double *vals, uint32_t *ids, uint32_t n) {
    if (n < 2u) return;
    for (uint32_t i = n / 2u; i > 0u; i--) heap_sift_down(vals, ids, i - 1u, n);
    for (uint32_t end = n - 1u; end > 0u; end--) { swap_cand(vals, ids, 0u, end); heap_sift_down(vals, ids, 0u, end); }
}

#if defined(__aarch64__)
static int sample_greedy_neon(const float *logits, uint32_t vocab, int32_t *out_token, ampk_err *e) {
    if (!ampk_is_finite(logits[0])) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
    float best_f = logits[0]; uint32_t best_id = 0u, id = 0u;
    const uint32x4_t expo = vdupq_n_u32(0x7F800000u);
    for (; id + 4u <= vocab; id += 4u) {
        float32x4_t v = vld1q_f32(logits + id);
        if (__builtin_expect(vmaxvq_u32(vceqq_u32(vandq_u32(vreinterpretq_u32_f32(v), expo), expo)) != 0u, 0))
            return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        if (__builtin_expect(vmaxvq_f32(v) > best_f, 0))
            for (uint32_t k = 0u; k < 4u; k++)
                if (logits[id + k] > best_f) { best_f = logits[id + k]; best_id = id + k; }
    }
    for (; id < vocab; id++) {
        if (!ampk_is_finite(logits[id])) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        if (logits[id] > best_f) { best_f = logits[id]; best_id = id; }
    }
    *out_token = (int32_t)best_id; return AMPK_OK;
}
#endif

int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask, const int32_t *hist, uint32_t hist_len,
                     uint64_t philox_pos, uint8_t *scratch, uint64_t scratch_size,
                     const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    if (!logits || !scratch || !out_token || !ampk_validate_sampling_params(s, vocab))
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid sampling arguments");
    uint64_t bmp_bytes = ((uint64_t)vocab + 7u) / 8u;
    if (scratch_size < 12ull * (uint64_t)vocab + bmp_bytes)
        return ampk_set_err(e, AMPK_ERR_ARG, "sampler scratch too small");
    double rp = s->repetition_penalty;
    int greedy = (s->temperature == 0.0 || s->top_k == 1), use_rp = (hist && rp != 1.0);
#if defined(__aarch64__)
    if (greedy && !mask && rp == 1.0) return sample_greedy_neon(logits, vocab, out_token, e);
#endif
    uint8_t *bmp = scratch + 12ull * (uint64_t)vocab;
    if (use_rp) {
        AMPK_MEMSET(bmp, 0, (size_t)bmp_bytes);
        for (uint32_t i = 0u; i < hist_len; i++)
            if (hist[i] >= 0 && (uint32_t)hist[i] < vocab)
                bmp[(uint32_t)hist[i] >> 3] |= (uint8_t)(1u << ((uint32_t)hist[i] & 7u));
    }
    double g_val = 0.0, *vals = greedy ? &g_val : (double *)(void *)scratch;
    uint32_t g_id = 0u, *ids = greedy ? &g_id : (uint32_t *)(void *)(scratch + 8ull * (uint64_t)vocab);
    uint32_t k_lim = greedy ? 1u : ((s->top_k > 0) ? (uint32_t)s->top_k : vocab), count = 0u;
    for (uint32_t id = 0u; id < vocab; id++) {
        if (mask && bmp_bit(mask, id) == 0u) continue;
        float lf = logits[id];
        if (!ampk_is_finite(lf)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        double v = (double)lf;
        if (use_rp && bmp_bit(bmp, id) != 0u) v = (v > 0.0) ? (v / rp) : (v * rp);
        if (count < k_lim) {
            vals[count] = v; ids[count++] = id;
            if (count == k_lim && k_lim < vocab && k_lim > 1u)
                for (uint32_t i = count / 2u; i > 0u; i--) heap_sift_down(vals, ids, i - 1u, count);
        } else if (cand_before(v, id, vals[0], ids[0])) {
            vals[0] = v; ids[0] = id;
            if (count > 1u) heap_sift_down(vals, ids, 0u, count);
        }
    }
    if (count == 0u) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");
    if (greedy) { *out_token = (int32_t)ids[0]; return AMPK_OK; }
    sort_cands(vals, ids, count);
    uint32_t kept = count, nm = 0u, pw[4];
    double l0 = vals[0], temp = s->temperature, z = 0.0, csum = 0.0, tot = 0.0, acc = 0.0;
    for (uint32_t i = 0u; i < kept; i++) { vals[i] = ampk_exp_f64((vals[i] - l0) / temp); z += vals[i]; }
    for (uint32_t i = 0u; i < kept; i++) {
        vals[i] /= z;
        if (s->top_p < 1.0 && (csum += vals[i]) >= s->top_p) { kept = i + 1u; break; }
    }
    double thresh = (s->min_p > 0.0) ? (s->min_p * vals[0]) : 0.0;
    for (uint32_t i = 0u; i < kept; i++)
        if (vals[i] >= thresh) { vals[nm] = vals[i]; ids[nm++] = ids[i]; tot += vals[i]; }
    if (nm > 0u) kept = nm; else for (uint32_t i = 0u; i < kept; i++) tot += vals[i];
    uint32_t chosen = kept - 1u;
    ampk_philox4x32_10((uint32_t)(philox_pos & 0xFFFFFFFFull), (uint32_t)(philox_pos >> 32), 0u, 0u,
                       (uint32_t)(s->seed & 0xFFFFFFFFull), (uint32_t)(s->seed >> 32), pw);
    double target = ((double)(pw[0] >> 6) * 134217728.0 + (double)(pw[1] >> 5)) * 1.1102230246251565404e-16 * tot;
    for (uint32_t i = 0u; i < kept; i++) if ((acc += vals[i]) > target) { chosen = i; break; }
    *out_token = (int32_t)ids[chosen]; return AMPK_OK;
}
