/* AMPK binary64 sampler (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.7).
 * Freestanding C11, zero heap allocations: stores parallel `double vals[vocab]`, `uint32_t ids[vocab]`
 * and history bitmap `uint8_t bmp[ceil(vocab / 8)]` inside `SAMPLER_SCRATCH` (exact 12*vocab + ceil(vocab/8)
 * bytes, Appendix A.6). Matches `lib/ml_mobile/ref_sample.aln` bit for bit. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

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

int ampk_validate_sampling_params(const ampk_sampling *s, uint32_t vocab) {
    if (!s || vocab == 0u) return 0;
    if (!ampk_f64_is_finite(s->temperature)) return 0;
    if (!(s->temperature == 0.0 || (s->temperature >= 0.001 && s->temperature <= 100.0))) return 0;
    if (s->top_k < 0 || (uint64_t)s->top_k > (uint64_t)vocab) return 0;
    if (!ampk_f64_is_finite(s->top_p) || !(s->top_p > 0.0 && s->top_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->min_p) || !(s->min_p >= 0.0 && s->min_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->repetition_penalty) ||
        !(s->repetition_penalty >= 1.0 && s->repetition_penalty <= 10.0)) return 0;
    return 1;
}

int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask,
                     const int32_t *hist, uint32_t hist_len, uint64_t philox_pos,
                     uint8_t *scratch, uint64_t scratch_size,
                     const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    if (!logits || !scratch || !out_token || !ampk_validate_sampling_params(s, vocab)) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid sampling arguments");
    }
    uint64_t bmp_bytes = ((uint64_t)vocab + 7u) / 8u;
    uint64_t need = 12ull * (uint64_t)vocab + bmp_bytes;
    if (scratch_size < need) {
        return ampk_set_err(e, AMPK_ERR_ARG, "sampler scratch too small");
    }
    double *vals = (double *)(void *)scratch;
    uint32_t *ids = (uint32_t *)(void *)(scratch + 8ull * (uint64_t)vocab);
    uint8_t *bmp = scratch + 12ull * (uint64_t)vocab;

    /* Step 1: deduplicate history tokens into bitmap and gather eligible penalized logits. */
    AMPK_MEMSET(bmp, 0, (size_t)bmp_bytes);
    if (hist && s->repetition_penalty != 1.0) {
        for (uint32_t i = 0; i < hist_len; i++) {
            int32_t tid = hist[i];
            if (tid >= 0 && (uint32_t)tid < vocab) bmp[(uint32_t)tid >> 3] |= (uint8_t)(1u << ((uint32_t)tid & 7u));
        }
    }
    uint32_t count = 0u;
    double rp = s->repetition_penalty;
    for (uint32_t id = 0; id < vocab; id++) {
        if (mask && ((mask[id >> 3] >> (id & 7u)) & 1u) == 0u) continue;
        float lf = logits[id];
        if (!ampk_is_finite(lf)) return ampk_set_err(e, AMPK_ERR_NONFINITE, "non-finite logit in sampler");
        double v = (double)lf;
        if (rp != 1.0 && ((bmp[id >> 3] >> (id & 7u)) & 1u) != 0u) {
            v = (v > 0.0) ? (v / rp) : (v * rp);
        }
        vals[count] = v;
        ids[count] = id;
        count++;
    }
    if (count == 0u) return ampk_set_err(e, AMPK_ERR_MASKED, "all tokens masked");

    /* Step 2: greedy argmax (lowest id among maximal logits) when temperature == 0. */
    if (s->temperature == 0.0) {
        uint32_t best = 0u;
        for (uint32_t i = 1u; i < count; i++) {
            if (cand_before(vals[i], ids[i], vals[best], ids[best])) best = i;
        }
        *out_token = (int32_t)ids[best];
        return AMPK_OK;
    }

    /* Step 3: sort descending by penalized logit (lowest id first on ties) and apply top_k. */
    sort_cands(vals, ids, count);
    uint32_t kept = (s->top_k > 0 && (uint32_t)s->top_k < count) ? (uint32_t)s->top_k : count;

    /* Step 4: binary64 softmax in sorted order using AMPK binary64 exp polynomial. */
    double l0 = vals[0];
    double temp = s->temperature;
    double z = 0.0;
    for (uint32_t i = 0; i < kept; i++) {
        double ev = ampk_exp_f64((vals[i] - l0) / temp);
        vals[i] = ev;
        z += ev;
    }
    for (uint32_t i = 0; i < kept; i++) vals[i] = vals[i] / z;

    /* Step 5: top_p prefix. */
    if (s->top_p < 1.0) {
        double csum = 0.0;
        uint32_t np = kept;
        for (uint32_t i = 0; i < kept; i++) {
            csum += vals[i];
            if (csum >= s->top_p) {
                np = i + 1u;
                break;
            }
        }
        kept = np;
    }

    /* Step 6: min_p threshold against p_0. */
    if (s->min_p > 0.0) {
        double thresh = s->min_p * vals[0];
        uint32_t nm = 0u;
        for (uint32_t i = 0; i < kept; i++) {
            if (vals[i] >= thresh) {
                vals[nm] = vals[i];
                ids[nm] = ids[i];
                nm++;
            }
        }
        if (nm > 0u) kept = nm;
    }

    /* Step 7: Philox-4x32-10 draw u in [0, 1) and CDF pick in sorted order. */
    double tot = 0.0;
    for (uint32_t i = 0; i < kept; i++) tot += vals[i];
    uint32_t pw[4];
    ampk_philox4x32_10((uint32_t)(philox_pos & 0xFFFFFFFFull), (uint32_t)(philox_pos >> 32), 0u, 0u,
                       (uint32_t)(s->seed & 0xFFFFFFFFull), (uint32_t)(s->seed >> 32), pw);
    double u = ((double)(pw[0] >> 6) * 134217728.0 + (double)(pw[1] >> 5)) * 1.1102230246251565404e-16;
    double target = u * tot;
    double acc = 0.0;
    uint32_t chosen = kept - 1u;
    for (uint32_t i = 0; i < kept; i++) {
        acc += vals[i];
        if (acc > target) {
            chosen = i;
            break;
        }
    }
    *out_token = (int32_t)ids[chosen];
    return AMPK_OK;
}
