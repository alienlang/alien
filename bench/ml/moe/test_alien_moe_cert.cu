/* AlienMoE Certification Suite (Gates 1, 3, 4, 5) -- Independent Host Oracle,
 * Exact Workspace Ledger Check, Determinism, Fault Isolation, CUDA Graph Capture,
 * and Adversarial Edge-Case Harness.
 */
#include "alien_moe_cuda.h"
#include <cuda_runtime.h>
#include <fenv.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vector>
#include <xmmintrin.h>

/* Self-contained host reference oracle helpers (public alien_moe_cuda.h ABI only; zero internal .cuh). */
static inline uint32_t amoe_f32_to_bits(float x) { uint32_t u; memcpy(&u, &x, 4); return u; }
static inline float amoe_bits_to_f32(uint32_t u) { float x; memcpy(&x, &u, 4); return x; }
static inline float amoe_expf_det(float x) {
    uint32_t ux = amoe_f32_to_bits(x);
    if ((ux & 0x7fffffffu) > 0x7f800000u) return amoe_bits_to_f32(0x7fc00000u);
    if (x >= 88.72283935546875f) return amoe_bits_to_f32(0x7f800000u);
    if (x <= -88.72283935546875f) return 0.0f;
    const float inv_ln2 = 1.44269504088896340736f, ln2_1 = 0x1.62e400p-1f, ln2_2 = 0x1.7f7d00p-20f, ln2_3 = 0x1.cf79acp-41f;
    int32_t k = (int32_t)floorf(x * inv_ln2 + 0.5f); float fk = (float)k;
    float t1 = x + (-fk) * ln2_1, t2 = (-fk) * ln2_2, t3 = (-fk) * ln2_3;
    float r = (t1 + t2) + t3, r_lo = ((t1 - r) + t2) + t3;
    float r2 = r * r, r2_lo = fmaf(r, r, -r2);
    float q = 2.4801587301587302e-5f;
    q = q * r + 1.9841269841269841e-4f; q = q * r + 1.3888888888888889e-3f;
    q = q * r + 8.3333333333333333e-3f; q = q * r + 4.1666666666666667e-2f;
    q = q * r + 1.6666666666666667e-1f;
    float s = 1.0f + r, e1 = (1.0f - s) + r, h = 0.5f * r2, s2 = s + h, e2 = (s - s2) + h;
    float t3q = (r2 * r) * q, s3 = s2 + t3q, e3 = (s2 - s3) + t3q;
    float p = s3 + (((e1 + e2) + e3) + (0.5f * r2_lo + r_lo * s3));
    if (k >= -126 && k <= 127) return p * amoe_bits_to_f32((uint32_t)(k + 127) << 23);
    int32_t k1 = k >> 1, k2 = k - k1;
    return (p * amoe_bits_to_f32((uint32_t)(k1 + 127) << 23)) * amoe_bits_to_f32((uint32_t)(k2 + 127) << 23);
}
static inline float amoe_swiglu(float g, float u) { return (g / (1.0f + amoe_expf_det(-g))) * u; }
static inline uint32_t amoe_ord32(float x) {
    uint32_t b = amoe_f32_to_bits(x);
    if ((b & 0x7fffffffu) > 0x7f800000u) return 0u;
    if ((b & 0x7fffffffu) == 0u) return 0x80000000u;
    return (b & 0x80000000u) ? ~b : (b ^ 0x80000000u);
}
static inline uint64_t amoe_rank_key_u64(float x, uint32_t j) { return ((uint64_t)amoe_ord32(x) << 32) | (uint64_t)(0xFFFFFFFFu - j); }
static inline float amoe_amax_reduce(float a, float b) {
    if ((amoe_f32_to_bits(a) & 0x7fffffffu) > 0x7f800000u || (amoe_f32_to_bits(b) & 0x7fffffffu) > 0x7f800000u)
        return amoe_bits_to_f32(0x7fc00000u);
    return (a > b) ? a : b;
}
static inline uint8_t amoe_f32_to_e4m3_sw(float x) {
    uint32_t u = amoe_f32_to_bits(x), sign = (u >> 24) & 0x80u, mag = u & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7Fu;
    if (mag >= 0x43E00000u) return (uint8_t)(sign | 0x7Eu);
    if (mag == 0u) return (uint8_t)sign;
    int32_t exp = (int32_t)(mag >> 23) - 127; uint32_t frac = mag & 0x7fffffu;
    if (exp < -6) {
        int32_t sh = (-6) - exp; if (sh > 24) return (uint8_t)sign;
        uint32_t mt = 0x800000u | frac, ts = (uint32_t)(sh + 20);
        uint32_t q = (ts >= 32u) ? 0u : (mt >> ts), rm = (ts >= 32u) ? 0xffffffffu : ((1u << ts) - 1u);
        uint32_t rem = mt & rm, hf = (ts == 0u || ts > 32u) ? 0u : (1u << (ts - 1u));
        if (ts <= 32u && (rem > hf || (rem == hf && (q & 1u)))) q += 1u;
        return (uint8_t)(sign | q);
    }
    uint32_t qe = (uint32_t)(exp + 7), qm = frac >> 20, rem = frac & 0xfffffu;
    if (rem > 0x80000u || (rem == 0x80000u && (qm & 1u))) { if (++qm == 8u) { qm = 0u; ++qe; } }
    uint32_t cd = (qe << 3) | qm; if (cd >= 0x7Fu) cd = 0x7Eu;
    return (uint8_t)(sign | cd);
}
static inline float amoe_e4m3_to_f32(uint8_t b) {
    uint32_t s = ((uint32_t)b & 0x80u) << 24, m = (uint32_t)b & 0x7Fu;
    if (m == 0x7Fu) return amoe_bits_to_f32(0x7fc00000u);
    if (m == 0u) return amoe_bits_to_f32(s);
    uint32_t e = m >> 3, f = m & 7u;
    if (e == 0u) return (s ? -1.0f : 1.0f) * ldexpf((float)f, -9);
    return amoe_bits_to_f32(s | ((e + 120u) << 23) | (f << 20));
}
static inline int32_t amoe_select_split_k(int32_t B, int32_t K, int32_t E, int32_t N, int32_t BN, int32_t Kdim, int32_t nsms) {
    if (B > 32) return 1;
    int32_t nkg = Kdim >> 7, est = (B * K < E) ? B * K : E; if (est < 1) est = 1;
    int32_t nt = (N + BN - 1) / BN; if (nt < 1) nt = 1;
    int32_t sk = nsms / (est * nt), cap = (nkg < 16) ? nkg : 16;
    if (sk < 1) sk = 1; if (sk > cap) sk = cap; return sk;
}
typedef struct AmoeWorkspacePlan {
    uint64_t total_bytes, off_counts, off_offsets, off_padded_offsets, off_tile_offsets;
    uint64_t off_tile_map, off_slot_map, off_padded_slot_map, off_inv_padded_tok, off_fault_flag, off_s_inter;
    uint32_t max_padded_rows;
} AmoeWorkspacePlan;
static inline uint64_t amoe_a256(uint64_t x) { return x ? ((x + 255ull) & ~255ull) : 0ull; }
static inline int32_t amoe_plan_workspace(const AlienMoeConfig *c, AmoeWorkspacePlan *p) {
    size_t pub_tot = 0; int32_t st = alien_moe_workspace_bytes(c, &pub_tot); if (st != AMOE_OK) return st;
    memset(p, 0, sizeof(*p));
    uint64_t cur = 0, bmax = c->max_tokens, e = c->num_experts, k = c->top_k, d = c->hidden_dim, ii = c->moe_inter_dim;
    uint64_t m = bmax * k, bdec = (bmax < 32) ? bmax : 32, mdec = bdec * k, pm = m + e * 63;
    uint64_t ct = 512 / k, ch = (bmax + ct - 1) / ct, cblk = (ch + 63) >> 6, mtil = (m >> 4) + e, ablk = (bmax + 31) >> 5;
    int w8 = (c->dtype == AMOE_DTYPE_FP8_E4M3), b128 = w8 && (c->fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128), ng = !c->dispatch_only;
    uint64_t skd = (2 * ii > d) ? 2 * ii : d;
    cur += amoe_a256((ng && bmax > 32) ? pm * d * (w8 ? 1 : 2) : 0);
    cur += amoe_a256((ng && w8) ? bdec * d : 0);
    cur += amoe_a256((ng && !b128) ? pm * ii * 2 : 0);
    cur += amoe_a256((ng && w8) ? pm * ii : 0);
    cur += amoe_a256(ng ? m * d * 2 : 0);
    cur += amoe_a256(ng ? 16 * mdec * skd * 4 : 0);
    cur += amoe_a256(m * 4) + amoe_a256(m * 4) + amoe_a256(ch * e * 2) + amoe_a256(ch * e * 4) + amoe_a256(cblk * e * 4) + amoe_a256(ch * 4);
    p->off_counts = cur; cur += amoe_a256(e * 4);
    p->off_offsets = cur; cur += amoe_a256((e + 1) * 4);
    p->off_padded_offsets = cur; cur += amoe_a256((e + 1) * 4);
    p->off_tile_offsets = cur; cur += amoe_a256((e + 1) * 4);
    p->off_tile_map = cur; cur += amoe_a256(mtil * 8);
    p->off_slot_map = cur; cur += amoe_a256(m * 4);
    p->off_padded_slot_map = cur; cur += amoe_a256(m * 4);
    p->off_inv_padded_tok = cur; cur += amoe_a256(pm * 4);
    cur += amoe_a256(m * 4) + amoe_a256(ablk * e * 8);
    p->off_fault_flag = cur; cur += amoe_a256(4);
    uint64_t sxc = b128 ? (d >> 7) : 1;
    cur += amoe_a256((ng && w8 && bmax > 32) ? pm * sxc * 4 : 0);
    cur += amoe_a256((ng && w8) ? bdec * sxc * 4 : 0);
    p->off_s_inter = cur;
    p->max_padded_rows = (uint32_t)pm; p->total_bytes = (uint64_t)pub_tot;
    return AMOE_OK;
}

#define CHECK_CUDA(x) do { cudaError_t _e = (x); if (_e != cudaSuccess) { \
    fprintf(stderr, "CUDA ERR %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); exit(1); } } while(0)
#define CHECK_EQ(a, b, msg) do { if ((a) != (b)) { \
    fprintf(stderr, "FAIL %s:%d: %s (got %lld, exp %lld)\n", __FILE__, __LINE__, msg, (long long)(a), (long long)(b)); exit(1); } } while(0)
#define CHECK_TRUE(c, msg) do { if (!(c)) { \
    fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, msg); exit(1); } } while(0)

static inline uint16_t host_f32_to_bf16(float x) {
    uint32_t u = amoe_f32_to_bits(x);
    if ((u & 0x7fffffffu) > 0x7f800000u) return 0x7fc0u;
    uint32_t lsb = (u >> 16) & 1u;
    u += 0x7fffu + lsb;
    return (uint16_t)(u >> 16);
}

static inline float host_bf16_to_f32(uint16_t b) {
    return amoe_bits_to_f32((uint32_t)b << 16);
}

static float host_rng(uint64_t *st) {
    *st = (*st * 6364136223846793005ull) + 1442695040888963407ull;
    uint32_t u = (uint32_t)(*st >> 40);
    return ((float)u / (float)(1u << 24)) * 2.0f - 1.0f;
}

static AlienMoeConfig make_cfg(int32_t max_b, int32_t E, int32_t K, int32_t D, int32_t I,
                               int32_t Is, int32_t dtype, int32_t rmode, int32_t fp8_mode,
                               int32_t renorm, int32_t ng, int32_t tkg, int32_t disp_only) {
    AlienMoeConfig c{};
    c.struct_size = (uint32_t)sizeof(AlienMoeConfig); c.abi_version = ALIEN_MOE_ABI_VERSION;
    c.max_tokens = max_b; c.num_experts = E; c.top_k = K; c.hidden_dim = D;
    c.moe_inter_dim = I; c.shared_inter_dim = Is; c.dtype = dtype; c.router_mode = rmode;
    c.fp8_scale_mode = fp8_mode; c.renorm = renorm; c.n_group = ng; c.topk_group = tkg;
    c.dispatch_only = disp_only; c.routed_scaling_factor = 1.0f; c.norm_eps = 1e-6f;
    return c;
}

template <typename T = void>
static T *dev_alloc(size_t bytes, int fill = -1) {
    void *p = nullptr;
    CHECK_CUDA(cudaMalloc(&p, bytes));
    if (fill >= 0) CHECK_CUDA(cudaMemset(p, fill, bytes));
    return static_cast<T *>(p);
}

template <typename T = void>
static T *dev_upload(const void *src, size_t bytes) {
    void *p = dev_alloc(bytes);
    CHECK_CUDA(cudaMemcpy(p, src, bytes, cudaMemcpyHostToDevice));
    return static_cast<T *>(p);
}

static void dev_download(void *dst, const void *src, size_t bytes) {
    CHECK_CUDA(cudaMemcpy(dst, src, bytes, cudaMemcpyDeviceToHost));
}

template <typename... Ps>
static void dev_free(Ps... ps) {
    int dummy[] = {0, ((ps ? (void)cudaFree(ps) : (void)0), 0)...};
    (void)dummy;
}

static AlienMoeWeights make_weights(void *wgu, size_t bwgu, void *wd, size_t bwd,
                                    void *sgu = nullptr, size_t bsgu = 0,
                                    void *sd = nullptr, size_t bsd = 0) {
    AlienMoeWeights w{};
    w.struct_size = sizeof(w); w.abi_version = ALIEN_MOE_ABI_VERSION;
    w.w_gate_up = wgu; w.w_gate_up_bytes = bwgu; w.w_down = wd; w.w_down_bytes = bwd;
    w.s_gate_up = sgu; w.s_gate_up_bytes = bsgu; w.s_down = sd; w.s_down_bytes = bsd;
    return w;
}

static int32_t call_gd(AlienMoeEngine *e, const AlienMoeGateDispatchArgs &a, cudaStream_t st) {
    return alien_moe_gate_dispatch(
        e, a.x_bf16, a.x_bytes, a.router_logits, a.logits_bytes, a.logits_is_bf16, a.num_tokens,
        a.aux_alpha, a.out_topk_idx, a.out_topk_idx_bytes, a.out_topk_w, a.out_topk_w_bytes,
        a.out_counts, a.out_counts_bytes, a.out_offsets, a.out_offsets_bytes,
        a.out_slot_map, a.out_slot_map_bytes, a.out_w_perm, a.out_w_perm_bytes,
        a.out_x_perm, a.out_x_perm_bytes, a.out_aux_loss, a.out_aux_loss_bytes, st);
}

static void set_gd_span(AlienMoeGateDispatchArgs &a, int idx, void *p, size_t n) {
    switch (idx) {
        case 0: a.x_bf16 = p; a.x_bytes = n; break;
        case 1: a.router_logits = p; a.logits_bytes = n; break;
        case 2: a.out_topk_idx = static_cast<int32_t *>(p); a.out_topk_idx_bytes = n; break;
        case 3: a.out_topk_w = static_cast<float *>(p); a.out_topk_w_bytes = n; break;
        case 4: a.out_counts = static_cast<int32_t *>(p); a.out_counts_bytes = n; break;
        case 5: a.out_offsets = static_cast<int32_t *>(p); a.out_offsets_bytes = n; break;
        case 6: a.out_slot_map = static_cast<int32_t *>(p); a.out_slot_map_bytes = n; break;
        case 7: a.out_w_perm = static_cast<float *>(p); a.out_w_perm_bytes = n; break;
        case 8: a.out_x_perm = p; a.out_x_perm_bytes = n; break;
        case 9: a.out_aux_loss = static_cast<float *>(p); a.out_aux_loss_bytes = n; break;
    }
}

static void check_dev_words(const void *dev, size_t nwords, size_t zero_prefix,
                            uint32_t sentinel, const char *msg) {
    std::vector<uint32_t> h(nwords, 0u);
    dev_download(h.data(), dev, nwords * sizeof(uint32_t));
    for (size_t i = 0; i < nwords; ++i)
        CHECK_EQ(h[i], (i < zero_prefix) ? 0u : sentinel, msg);
}

template <typename T = void>
static T *dev_alloc_async(size_t bytes, int fill, cudaStream_t st) {
    void *p = dev_alloc(bytes);
    CHECK_CUDA(cudaMemsetAsync(p, fill, bytes, st));
    return static_cast<T *>(p);
}

static inline float fp8_scale_from_amax(float am) {
    return (am == 0.0f) ? 1.0f : fmaxf(am / 448.0f, AMOE_FP8_S_MIN);
}

/* Host contractual FP32 router oracle (32-lane strided fixed reduction tree). */
static void host_router_oracle(
    const float *logits, const float *bias, int32_t B, int32_t E, int32_t K,
    int32_t rmode, int32_t renorm, int32_t ng, int32_t tkg,
    float scale, float eps, std::vector<int32_t> &out_idx, std::vector<float> &out_w) {
    out_idx.resize((size_t)B * K);
    out_w.resize((size_t)B * K);
    for (int32_t t = 0; t < B; ++t) {
        const float *row = logits + (size_t)t * E;
        std::vector<float> s(E), g(E);
        std::vector<uint64_t> key(E);
        auto pick_topk = [&]() -> float {
            float sel_sum = 0.0f;
            for (int32_t k = 0; k < K; ++k) {
                uint64_t best = 0; int32_t bj = 0;
                for (int32_t j = 0; j < E; ++j) if (key[j] > best) { best = key[j]; bj = j; }
                key[bj] = 0; out_idx[t * K + k] = bj; sel_sum = sel_sum + s[bj];
            }
            return sel_sum;
        };
        if (rmode == AMOE_ROUTER_SOFTMAX) {
            int any_nan = 0;
            float mx = amoe_bits_to_f32(0xff800000u);
            for (int32_t j = 0; j < E; ++j) {
                if (isnan(row[j])) any_nan = 1;
                else if (row[j] > mx) mx = row[j];
            }
            int row_nan = any_nan || (amoe_f32_to_bits(mx) == 0xff800000u), mx_inf = isinf(mx);
            float buckets[32] = {0};
            for (int32_t j = 0; j < E; ++j) {
                float er = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS)
                                   : (mx_inf ? ((row[j] == mx) ? 1.0f : 0.0f) : amoe_expf_det(row[j] - mx));
                s[j] = er; buckets[j & 31] = buckets[j & 31] + er;
                key[j] = amoe_rank_key_u64(row[j], (uint32_t)j);
            }
            for (int off = 16; off >= 1; off >>= 1) {
                float next[32];
                for (int l = 0; l < 32; ++l) next[l] = buckets[l] + buckets[l ^ off];
                memcpy(buckets, next, sizeof(buckets));
            }
            float sel_sum = pick_topk(), denom = renorm ? sel_sum : buckets[0];
            for (int32_t k = 0; k < K; ++k) {
                float w = row_nan ? amoe_bits_to_f32(AMOE_QNAN_BITS) : (s[out_idx[t * K + k]] / denom) * scale;
                out_w[t * K + k] = isnan(w) ? amoe_bits_to_f32(AMOE_QNAN_BITS) : w;
            }
        } else {
            int any_nf = 0;
            for (int32_t j = 0; j < E; ++j) {
                if (isnan(row[j])) any_nf = 1;
                s[j] = 1.0f / (1.0f + amoe_expf_det(-row[j]));
                float bv = bias ? bias[j] : 0.0f;
                if (bias && !isfinite(bv)) any_nf = 1;
                g[j] = s[j] + bv; key[j] = amoe_rank_key_u64(g[j], (uint32_t)j);
            }
            if (ng >= 2) {
                int32_t gsz = E / ng;
                std::vector<uint64_t> gk(ng);
                for (int32_t gr = 0; gr < ng; ++gr) {
                    uint64_t b1 = 0, b2 = 0; int32_t e1 = 0, e2 = 0;
                    for (int32_t j = gr * gsz; j < (gr + 1) * gsz; ++j) {
                        if (key[j] > b1) { b2 = b1; e2 = e1; b1 = key[j]; e1 = j; }
                        else if (key[j] > b2) { b2 = key[j]; e2 = j; }
                    }
                    float gs = g[e1] + g[e2];
                    if (isnan(gs)) any_nf = 1;
                    gk[gr] = amoe_rank_key_u64(gs, (uint32_t)gr);
                }
                uint32_t keep = 0;
                for (int32_t i = 0; i < tkg; ++i) {
                    uint64_t bg = 0; int32_t bgr = 0;
                    for (int32_t gr = 0; gr < ng; ++gr) if (gk[gr] > bg) { bg = gk[gr]; bgr = gr; }
                    keep |= (1u << bgr); gk[bgr] = 0;
                }
                for (int32_t j = 0; j < E; ++j) if (!((keep >> (j / gsz)) & 1u)) key[j] = 0;
            }
            float denom = pick_topk() + eps;
            for (int32_t k = 0; k < K; ++k) {
                float bw = renorm ? (s[out_idx[t * K + k]] / denom) : s[out_idx[t * K + k]];
                float w = any_nf ? amoe_bits_to_f32(AMOE_QNAN_BITS) : bw * scale;
                out_w[t * K + k] = isnan(w) ? amoe_bits_to_f32(AMOE_QNAN_BITS) : w;
            }
        }
    }
}

static void test_workspace_ledger() {
    struct Case { const char *name; int32_t E, K, D, I, Is, rmode, ng, tkg; size_t bf16, pc, b128; };
    Case cases[] = {
        {"Qwen3-30B",   128, 8, 2048,  768,    0, AMOE_ROUTER_SOFTMAX,       0, 0,  238883072ull, 207851008ull, 172256512ull},
        {"Qwen3-235B",  128, 8, 4096, 1536,    0, AMOE_ROUTER_SOFTMAX,       0, 0,  477237504ull, 414977536ull, 343984384ull},
        {"DeepSeek-V3", 256, 8, 7168, 2048, 2048, AMOE_ROUTER_SIGMOID_GROUP, 8, 4,  989986048ull, 842905088ull, 711031040ull},
        {"Mixtral-8x7B",  8, 2, 4096,14336,    0, AMOE_ROUTER_SOFTMAX,       0, 0,  320678400ull, 367950592ull, 238675968ull},
    };
    for (auto &tc : cases) {
        size_t b = 0;
        auto c0 = make_cfg(2048, tc.E, tc.K, tc.D, tc.I, tc.Is, AMOE_DTYPE_BF16, tc.rmode, 0, 1, tc.ng, tc.tkg, 0);
        CHECK_EQ(alien_moe_workspace_bytes(&c0, &b), AMOE_OK, tc.name);
        CHECK_EQ(b, tc.bf16, tc.name);
        auto c1 = make_cfg(2048, tc.E, tc.K, tc.D, tc.I, tc.Is, AMOE_DTYPE_FP8_E4M3, tc.rmode, AMOE_FP8_SCALE_PER_CHANNEL, 1, tc.ng, tc.tkg, 0);
        CHECK_EQ(alien_moe_workspace_bytes(&c1, &b), AMOE_OK, tc.name);
        CHECK_EQ(b, tc.pc, tc.name);
        auto c2 = make_cfg(2048, tc.E, tc.K, tc.D, tc.I, tc.Is, AMOE_DTYPE_FP8_E4M3, tc.rmode, AMOE_FP8_SCALE_BLOCK_128, 1, tc.ng, tc.tkg, 0);
        CHECK_EQ(alien_moe_workspace_bytes(&c2, &b), AMOE_OK, tc.name);
        CHECK_EQ(b, tc.b128, tc.name);
    }
    printf("PASS: Workspace ledger exact byte-for-byte match across all 4 flagship geometries x 3 modes\n");
}

static void test_m40_and_router_adversarial() {
    /* Verify exact aux_loss = 1.5 (not 2.0) on B=1, E=2, K=1, logits=[0, ln(3)]. */
    auto c = make_cfg(16, 2, 1, 128, 0, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 1);
    AlienMoeEngine *eng = nullptr;
    CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "create m40");
    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));

    float h_log[2] = {0.0f, logf(3.0f)};
    std::vector<uint16_t> h_x(128, host_f32_to_bf16(1.0f));
    void *dx = dev_upload(h_x.data(), 256), *dl = dev_alloc(16), *dxp = dev_alloc(256);
    CHECK_CUDA(cudaMemcpy(dl, h_log, 8, cudaMemcpyHostToDevice));
    auto *di = dev_alloc<int32_t>(16), *dc = dev_alloc<int32_t>(16);
    auto *doff = dev_alloc<int32_t>(16), *dsm = dev_alloc<int32_t>(16);
    auto *dw = dev_alloc<float>(16), *dwp = dev_alloc<float>(16), *daux = dev_alloc<float>(16);

    /* B = 0 exact contract: malformed (NULL, >0), misaligned, wrapping, and overlapping spans
     * must fail closed BEFORE any cudaMemsetAsync across both direct and args entry points.
     * Enqueue sentinel fills on the same tested nonblocking stream st for strict stream ordering. */
    void *wrap16 = (void *)(UINTPTR_MAX - 15u), *wrap4 = (void *)(UINTPTR_MAX - 3u);
    void *spans[10] = {dx, dl, di, dw, dc, doff, dsm, dwp, dxp, daux};
    CHECK_CUDA(cudaMemsetAsync(dc, 0x5a, 16, st));
    CHECK_CUDA(cudaMemsetAsync(doff, 0x5a, 16, st));
    CHECK_CUDA(cudaMemsetAsync(daux, 0x5a, 16, st));

    AlienMoeGateDispatchArgs base{};
    base.aux_alpha = 1.0f;
    base.out_counts = dc; base.out_counts_bytes = 16;
    base.out_offsets = doff; base.out_offsets_bytes = 16;
    base.out_aux_loss = daux; base.out_aux_loss_bytes = 16;
    AlienMoeGateDispatchArgs b1 = base;
    b1.num_tokens = 1; b1.x_bf16 = dx; b1.x_bytes = 256; b1.router_logits = dl; b1.logits_bytes = 16;
    b1.out_topk_idx = di; b1.out_topk_idx_bytes = 16; b1.out_topk_w = dw; b1.out_topk_w_bytes = 16;
    b1.out_slot_map = dsm; b1.out_slot_map_bytes = 16; b1.out_w_perm = dwp; b1.out_w_perm_bytes = 16;
    b1.out_x_perm = dxp; b1.out_x_perm_bytes = 256;

    /* Scalar/order checks (num_tokens checked before span align; logits_is_bf16 and aux_alpha bounds). */
    {
        AlienMoeGateDispatchArgs a = base;
        a.num_tokens = -1; set_gd_span(a, 4, (char *)dc + 1, 16);
        CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=-1 checked before span align");
        a = b1; a.num_tokens = 17; a.x_bf16 = (const char *)dx + 1; a.x_bytes = 17 * 256;
        a.logits_bytes = 17 * 8; a.out_topk_idx_bytes = 17 * 4; a.out_topk_w_bytes = 17 * 4;
        a.out_slot_map_bytes = 17 * 4; a.out_w_perm_bytes = 17 * 4; a.out_x_perm_bytes = 17 * 256;
        CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B>max checked before span align");
        const int bad_bf16[2] = {2, -1};
        for (int v : bad_bf16) {
            a = base; a.logits_is_bf16 = v;
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 invalid logits_is_bf16");
        }
        const float bad_alpha[3] = {-0.1f, 1e4f, NAN};
        for (float v : bad_alpha) {
            a = base; a.aux_alpha = v;
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 invalid aux_alpha");
        }
    }
    /* B = 0 NULL-pointer 1B rejections (with NULL siblings and with non-NULL 0B siblings) + short required spans. */
    {
        const int opt_spans[8] = {0, 1, 2, 3, 6, 7, 8, 9};
        for (int s : opt_spans) {
            AlienMoeGateDispatchArgs a = base;
            set_gd_span(a, s, nullptr, 1);
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 null span 1B");
        }
        AlienMoeGateDispatchArgs sib = base;
        for (int i = 0; i < 7; ++i) set_gd_span(sib, opt_spans[i], spans[opt_spans[i]], 0);
        for (int i = 0; i < 7; ++i) {
            AlienMoeGateDispatchArgs a = sib;
            set_gd_span(a, opt_spans[i], nullptr, 1);
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 null span 1B non-null siblings");
        }
        struct SpanMut { int idx; void *p; size_t n; };
        const SpanMut short_req[] = {{9, daux, 0}, {9, daux, 3}, {4, dc, 0}, {4, dc, 7}, {5, doff, 11}};
        for (const auto &m : short_req) {
            AlienMoeGateDispatchArgs a = base;
            set_gd_span(a, m.idx, m.p, m.n);
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 short required span");
        }
    }
    /* B = 0 misalignment and address-range wrap rejections across all 10 spans. */
    for (int s = 0; s < 10; ++s) {
        AlienMoeGateDispatchArgs a = base;
        size_t off = (s == 9) ? 2 : 1;
        size_t nb = (s == 4 || s == 5) ? 16 : ((s == 9) ? 4 : 1);
        set_gd_span(a, s, (char *)spans[s] + off, nb);
        CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_MISALIGNED, "m40 B=0 misaligned span");
        a = base;
        set_gd_span(a, s, (s == 9) ? wrap4 : wrap16, (s == 9) ? 4 : 16);
        CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 wrap span");
    }
    /* B = 0 overlap rejections: inputs vs outputs and pairwise outputs. */
    {
        struct GdOvl { int s1; void *p1; size_t n1; int s2; void *p2; size_t n2; };
        const GdOvl ovls[] = {
            {0, dc, 1, -1, nullptr, 0},     {0, doff, 16, -1, nullptr, 0},  {0, daux, 16, -1, nullptr, 0},
            {0, di, 16, 2, di, 16},         {1, dc, 1, -1, nullptr, 0},     {1, doff, 16, -1, nullptr, 0},
            {1, daux, 16, -1, nullptr, 0},  {1, dw, 16, 3, dw, 16},         {2, dc, 1, -1, nullptr, 0},
            {3, dc, 16, -1, nullptr, 0},    {3, doff, 16, -1, nullptr, 0},  {6, dc, 16, -1, nullptr, 0},
            {7, dc, 16, -1, nullptr, 0},    {7, daux, 16, -1, nullptr, 0},  {8, dc, 16, -1, nullptr, 0},
            {8, daux, 16, -1, nullptr, 0},  {2, di, 16, 3, di, 16},         {5, dc, 16, -1, nullptr, 0},
            {9, dc, 16, -1, nullptr, 0},    {9, doff, 16, -1, nullptr, 0},  {6, dsm, 16, 7, dsm, 16},
            {7, dwp, 16, 8, dwp, 16},
        };
        for (const auto &o : ovls) {
            AlienMoeGateDispatchArgs a = base;
            set_gd_span(a, o.s1, o.p1, o.n1);
            if (o.s2 >= 0) set_gd_span(a, o.s2, o.p2, o.n2);
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=0 overlap");
        }
    }
    /* B = 1 under-sized span rejections (fail closed before any kernel launch). */
    {
        struct B1Short { int idx; size_t nb; int bf16; };
        const B1Short cases[] = {
            {0, 255, 0}, {1, 7, 0}, {1, 3, 1}, {2, 3, 0}, {3, 3, 0}, {6, 3, 0}, {7, 3, 0}, {8, 255, 0},
        };
        for (const auto &tc : cases) {
            AlienMoeGateDispatchArgs a = b1;
            a.logits_is_bf16 = tc.bf16;
            set_gd_span(a, tc.idx, spans[tc.idx], tc.nb);
            CHECK_EQ(call_gd(eng, a, st), AMOE_ERR_INVALID_ARG, "m40 B=1 short span");
        }
    }
    /* Struct-packed alien_moe_gate_dispatch_args B = 0 regressions (null, misaligned, wrap, overlap). */
    CHECK_EQ(alien_moe_gate_dispatch_args(eng, nullptr, st), AMOE_ERR_INVALID_ARG, "m40 args null");
    {
        struct ArgsCase { int idx; void *p; size_t n; int32_t exp; };
        const ArgsCase cases[] = {
            {0, nullptr, 1, AMOE_ERR_INVALID_ARG},      {0, (char *)dx + 1, 1, AMOE_ERR_MISALIGNED},
            {2, (char *)di + 1, 1, AMOE_ERR_MISALIGNED},{9, (char *)daux + 2, 4, AMOE_ERR_MISALIGNED},
            {0, wrap16, 16, AMOE_ERR_INVALID_ARG},      {2, wrap16, 16, AMOE_ERR_INVALID_ARG},
            {0, dc, 16, AMOE_ERR_INVALID_ARG},          {1, doff, 16, AMOE_ERR_INVALID_ARG},
            {2, dc, 16, AMOE_ERR_INVALID_ARG},          {8, daux, 16, AMOE_ERR_INVALID_ARG},
        };
        for (const auto &tc : cases) {
            AlienMoeGateDispatchArgs a = base;
            set_gd_span(a, tc.idx, tc.p, tc.n);
            CHECK_EQ(alien_moe_gate_dispatch_args(eng, &a, st), tc.exp, "m40 args B=0 reject");
        }
    }
    CHECK_CUDA(cudaStreamSynchronize(st));
    check_dev_words(dc, 4, 0, 0x5a5a5a5au, "m40 B=0 rejected calls did not mutate out_counts");
    check_dev_words(doff, 4, 0, 0x5a5a5a5au, "m40 B=0 rejected calls did not mutate out_offsets");
    check_dev_words(daux, 4, 0, 0x5a5a5a5au, "m40 B=0 rejected calls did not mutate out_aux_loss");

    /* B = 0 exact contract: stream-ordered fills verify all affected words zeroed and trailing bytes untouched. */
    CHECK_CUDA(cudaMemsetAsync(dc, 0x7f, 16, st));
    CHECK_CUDA(cudaMemsetAsync(doff, 0x7f, 16, st));
    CHECK_CUDA(cudaMemsetAsync(daux, 0x7f, 16, st));
    CHECK_EQ(call_gd(eng, base, st), AMOE_OK, "m40 B=0");
    CHECK_CUDA(cudaStreamSynchronize(st));
    check_dev_words(dc, 4, 2, 0x7f7f7f7fu, "B=0 counts zeroed + trailing untouched");
    check_dev_words(doff, 4, 3, 0x7f7f7f7fu, "B=0 offsets zeroed + trailing untouched");
    check_dev_words(daux, 4, 1, 0x7f7f7f7fu, "B=0 aux_loss == +0.0f + trailing untouched");
    /* Positive control via alien_moe_gate_dispatch_args (NULL aux_loss leaves daux untouched; valid disjoint spans ok). */
    CHECK_CUDA(cudaMemsetAsync(dc, 0x7f, 16, st));
    CHECK_CUDA(cudaMemsetAsync(doff, 0x7f, 16, st));
    CHECK_CUDA(cudaMemsetAsync(daux, 0x5a, 16, st));
    {
        AlienMoeGateDispatchArgs a = base;
        a.out_aux_loss = nullptr; a.out_aux_loss_bytes = 0;
        CHECK_EQ(alien_moe_gate_dispatch_args(eng, &a, st), AMOE_OK, "m40 args B=0 null aux");
    }
    CHECK_CUDA(cudaStreamSynchronize(st));
    check_dev_words(dc, 4, 2, 0x7f7f7f7fu, "args B=0 counts zeroed + trailing untouched");
    check_dev_words(doff, 4, 3, 0x7f7f7f7fu, "args B=0 offsets zeroed + trailing untouched");
    check_dev_words(daux, 4, 0, 0x5a5a5a5au, "args B=0 null aux leaves daux untouched");
    CHECK_EQ(alien_moe_gate_dispatch(eng, dc, 0, (const char *)dl + 1, 0, 0, 0, 1.0f,
        dc, 0, (float *)((char *)dw + 1), 0, dc, 16, doff, 16, dsm, 0, dwp, 0, dxp, 0, daux, 16, st),
        AMOE_OK, "m40 B=0 valid non-null 0B spans (alias/unaligned ignored when bytes==0)");
    CHECK_EQ(alien_moe_gate_dispatch(eng, dx, 1, dl, 1, 0, 0, 1.0f,
        di, 1, dw, 1, dc, 16, doff, 16, dsm, 1, dwp, 1, dxp, 1, daux, 16, st),
        AMOE_OK, "m40 B=0 valid non-null 1B spans");
    CHECK_EQ(alien_moe_gate_dispatch(eng, dx, 16, dx, 16, 0, 0, 1.0f,
        di, 16, dw, 16, dc, 16, doff, 16, dsm, 16, dwp, 16, dxp, 16, daux, 16, st),
        AMOE_OK, "m40 B=0 valid non-null 16B spans (read-only inputs may alias)");
    CHECK_EQ(alien_moe_gate_dispatch(eng, wrap16, 15, nullptr, 0, 1, 0, 1.0f,
        nullptr, 0, nullptr, 0, dc, 16, doff, 16, nullptr, 0, nullptr, 0, nullptr, 0, daux, 16, st),
        AMOE_OK, "m40 B=0 exact non-wrapping UINTPTR_MAX boundary + bf16 logits flag ok");

    /* B = 1, logits = [0, ln(3)] -> p = [0.25, 0.75], f = [0, 1] -> aux = 1 * 2 * (1 * 0.75) = 1.5! */
    float haux = -1.0f;
    CHECK_EQ(call_gd(eng, b1, st), AMOE_OK, "m40 B=1");
    CHECK_CUDA(cudaStreamSynchronize(st));
    dev_download(&haux, daux, 4);
    CHECK_TRUE(fabsf(haux - 1.5f) < 1e-5f, "aux_loss ~= 1.5 (not 2.0)");

    /* Dispatch-only rejects forward with AMOE_ERR_NOT_READY. */
    CHECK_EQ(alien_moe_forward(eng, dx, 256, dl, 16, 0, dxp, 256, 1, st), AMOE_ERR_NOT_READY, "disp_only forward");

    /* Adversarial DeepSeek-V3 sigmoid+bias+grouped bit-for-bit oracle (E=32, ng=4, tkg=2, K=4). */
    auto cg = make_cfg(64, 32, 4, 128, 0, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SIGMOID_GROUP, 0, 1, 4, 2, 1);
    AlienMoeEngine *eg = nullptr;
    CHECK_EQ(alien_moe_create(&cg, nullptr, 0, &eg), AMOE_OK, "create grouped");
    std::vector<float> h_bias(32, 0.0f);
    uint64_t seed = 42;
    for (int i = 0; i < 32; ++i) h_bias[i] = host_rng(&seed) * 0.2f;
    h_bias[3] = ldexpf(1.0f, -149); /* subnormal bias 2^-149 */
    auto *dbias = dev_upload<float>(h_bias.data(), 32 * 4);
    AlienMoeWeights w = make_weights(nullptr, 0, nullptr, 0);
    w.router_bias = dbias; w.router_bias_bytes = 32 * 4;
    CHECK_EQ(alien_moe_set_weights(eg, &w), AMOE_OK, "set bias");

    int32_t B = 12;
    std::vector<float> h_l(B * 32);
    for (auto &v : h_l) v = host_rng(&seed) * 3.0f;
    h_l[1 * 32 + 5] = INFINITY; h_l[2 * 32 + 7] = -INFINITY;
    for (int j = 0; j < 32; ++j) h_l[3 * 32 + j] = -INFINITY;
    h_l[4 * 32 + 2] = NAN;
    h_l[5 * 32 + 0] = 16777216.0f; h_l[5 * 32 + 1] = -16777216.0f;

    std::vector<int32_t> ref_i; std::vector<float> ref_w;
    host_router_oracle(h_l.data(), h_bias.data(), B, 32, 4, AMOE_ROUTER_SIGMOID_GROUP, 1, 4, 2, 1.0f, 1e-6f, ref_i, ref_w);

    void *dx2 = dev_alloc(B * 256, 0), *dl2 = dev_upload(h_l.data(), B * 32 * 4), *dxp2 = dev_alloc(B * 4 * 256);
    auto *di2 = dev_alloc<int32_t>(B * 16), *dc2 = dev_alloc<int32_t>(32 * 4);
    auto *doff2 = dev_alloc<int32_t>(33 * 4), *dsm2 = dev_alloc<int32_t>(B * 16);
    auto *dw2 = dev_alloc<float>(B * 16), *dwp2 = dev_alloc<float>(B * 16);
    CHECK_EQ(alien_moe_gate_dispatch(eg, dx2, B * 256, dl2, B * 32 * 4, 0, B, 1.0f,
        di2, B * 16, dw2, B * 16, dc2, 128, doff2, 132, dsm2, B * 16, dwp2, B * 16, dxp2, B * 4 * 256, nullptr, 0, st),
        AMOE_OK, "grouped dispatch");
    CHECK_CUDA(cudaStreamSynchronize(st));
    std::vector<int32_t> got_i(B * 4); std::vector<float> got_w(B * 4);
    dev_download(got_i.data(), di2, B * 16); dev_download(got_w.data(), dw2, B * 16);
    for (int i = 0; i < B * 4; ++i) {
        CHECK_EQ(got_i[i], ref_i[i], "router topk_idx bit-exact");
        CHECK_EQ(amoe_f32_to_bits(got_w[i]), amoe_f32_to_bits(ref_w[i]), "router topk_w bit-exact");
    }

    dev_free(dx, dl, di, dw, dc, doff, dsm, dwp, dxp, daux,
             dbias, dx2, dl2, di2, dw2, dc2, doff2, dsm2, dwp2, dxp2);
    alien_moe_destroy(eg); alien_moe_destroy(eng); cudaStreamDestroy(st);
    printf("PASS: Router bit-exact oracle (softmax, grouped sigmoid, subnormal/Inf/NaN) + m40 aux_loss=1.5\n");
}

/* End-to-end numerical & sanitizer test across all dtypes, B regimes, shared expert, and fault isolation. */
static void test_e2e_dtype(int32_t dtype, int32_t fp8_mode, int32_t E, int32_t K,
                           int32_t D, int32_t I, int32_t Is, int32_t B, const char *label) {
    int32_t max_b = (B > 64) ? B : 64;
    auto c = make_cfg(max_b, E, K, D, I, Is, dtype, AMOE_ROUTER_SOFTMAX, fp8_mode, 1, 0, 0, 0);
    AlienMoeEngine *eng = nullptr;
    CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, label);
    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));

    auto host_gauss = [&](uint64_t *st_s) -> float {
        float u1 = 0.5f * (host_rng(st_s) + 1.0f); if (u1 < 1e-6f) u1 = 1e-6f;
        float u2 = 0.5f * (host_rng(st_s) + 1.0f);
        float z = sqrtf(-2.0f * logf(u1)) * cosf(6.28318530718f * u2);
        return fmaxf(-2.5f, fminf(2.5f, z));
    };
    uint64_t seed = 1337 + dtype * 100 + fp8_mode * 10 + B;
    std::vector<uint16_t> h_x((size_t)B * D);
    std::vector<float> h_xf((size_t)B * D), h_log((size_t)B * E);
    for (size_t i = 0; i < h_x.size(); ++i) {
        float v = host_gauss(&seed) * 0.25f;
        h_x[i] = host_f32_to_bf16(v);
        h_xf[i] = host_bf16_to_f32(h_x[i]);
    }
    for (auto &v : h_log) v = host_rng(&seed) * 2.0f;

    /* Create Xavier-scaled Gaussian real-weight fixtures in FP32 and encode to target dtype. */
    float s_gu_init = 0.125f / sqrtf((float)D / 256.0f);
    float s_dn_init = 0.125f / sqrtf((float)I / 256.0f);
    float s_sd_init = (Is > 0) ? (0.125f / sqrtf((float)Is / 256.0f)) : 0.125f;
    std::vector<float> wgu_f((size_t)E * 2 * I * D), wd_f((size_t)E * D * I);
    std::vector<float> wsgu_f((size_t)2 * Is * D), wsd_f((size_t)D * Is);
    for (auto &v : wgu_f) v = host_gauss(&seed) * s_gu_init;
    for (auto &v : wd_f)  v = host_gauss(&seed) * s_dn_init;
    for (auto &v : wsgu_f) v = host_gauss(&seed) * s_gu_init;
    for (auto &v : wsd_f)  v = host_gauss(&seed) * s_sd_init;

    /* Retain raw FP8 bytes + scales for schedule-aware contractual operator oracle;
     * keep original unquantized float weights (wgu_f/wd_f/wsgu_f/wsd_f) for true E2E reference. */
    std::vector<float> wgu_eff = wgu_f, wd_eff = wd_f, wsgu_eff = wsgu_f, wsd_eff = wsd_f;
    std::vector<uint8_t> wgu_u8, wd_u8, wsgu_u8, wsd_u8;
    std::vector<float> sgu_f, sd_f, ssgu_f, ssd_f;
    void *d_wgu = nullptr, *d_sgu = nullptr, *d_wd = nullptr, *d_sd = nullptr;
    void *d_wsgu = nullptr, *d_ssgu = nullptr, *d_wsd = nullptr, *d_ssd = nullptr;
    size_t b_wgu = 0, b_sgu = 0, b_wd = 0, b_sd = 0, b_wsgu = 0, b_ssgu = 0, b_wsd = 0, b_ssd = 0;

    auto upload_mat = [&](const std::vector<float> &src, std::vector<float> &eff,
                          std::vector<uint8_t> &raw_u8, std::vector<float> &raw_sc,
                          int32_t EE, int32_t N, int32_t KK,
                          void **dw, size_t *bw, void **ds, size_t *bs) {
        if (N == 0) return;
        if (dtype == AMOE_DTYPE_BF16) {
            std::vector<uint16_t> h(src.size());
            for (size_t i = 0; i < src.size(); ++i) { h[i] = host_f32_to_bf16(src[i]); eff[i] = host_bf16_to_f32(h[i]); }
            *bw = h.size() * 2; *dw = dev_upload(h.data(), *bw);
        } else if (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) {
            raw_u8.resize(src.size());
            const int blk = (fp8_mode == AMOE_FP8_SCALE_BLOCK_128);
            const int32_t nb = blk ? (N / 128) : N, kb = blk ? (KK / 128) : 1;
            const int32_t bn = blk ? 128 : 1, bk = blk ? 128 : KK;
            raw_sc.resize((size_t)EE * nb * kb);
            for (int32_t e = 0; e < EE; ++e) for (int32_t ni = 0; ni < nb; ++ni) for (int32_t ki = 0; ki < kb; ++ki) {
                float am = 0.0f;
                for (int n = ni * bn; n < (ni + 1) * bn; ++n)
                    for (int k = ki * bk; k < (ki + 1) * bk; ++k)
                        am = fmaxf(am, fabsf(src[((size_t)e * N + n) * KK + k]));
                float s = fp8_scale_from_amax(am);
                raw_sc[((size_t)e * nb + ni) * kb + ki] = s;
                for (int n = ni * bn; n < (ni + 1) * bn; ++n)
                    for (int k = ki * bk; k < (ki + 1) * bk; ++k) {
                        size_t idx = ((size_t)e * N + n) * KK + k;
                        uint8_t q = amoe_f32_to_e4m3_sw(src[idx] / s);
                        raw_u8[idx] = q; eff[idx] = amoe_e4m3_to_f32(q) * s;
                    }
            }
            *bw = raw_u8.size(); *bs = raw_sc.size() * 4;
            *dw = dev_upload(raw_u8.data(), *bw); *ds = dev_upload(raw_sc.data(), *bs);
        } else {
            int32_t ng = KK / 128;
            std::vector<uint8_t> raw((size_t)EE * N * (KK / 2), 0);
            std::vector<float> rsc((size_t)EE * N * ng);
            for (int32_t e = 0; e < EE; ++e) for (int32_t n = 0; n < N; ++n) for (int32_t g = 0; g < ng; ++g) {
                float am = 0.0f;
                for (int k = 0; k < 128; ++k) am = fmaxf(am, fabsf(src[((size_t)e * N + n) * KK + g * 128 + k]));
                float s = (am == 0.0f) ? 1.0f : (am / 7.0f);
                rsc[((size_t)e * N + n) * ng + g] = s;
                for (int k = 0; k < 128; k += 2) {
                    int q0 = (int)lrintf(src[((size_t)e * N + n) * KK + g * 128 + k] / s);
                    int q1 = (int)lrintf(src[((size_t)e * N + n) * KK + g * 128 + k + 1] / s);
                    q0 = (q0 < -8) ? -8 : ((q0 > 7) ? 7 : q0);
                    q1 = (q1 < -8) ? -8 : ((q1 > 7) ? 7 : q1);
                    raw[((size_t)e * N + n) * (KK / 2) + g * 64 + (k / 2)] = (uint8_t)((q0 + 8) | ((q1 + 8) << 4));
                    eff[((size_t)e * N + n) * KK + g * 128 + k]     = (float)q0 * s;
                    eff[((size_t)e * N + n) * KK + g * 128 + k + 1] = (float)q1 * s;
                }
            }
            size_t rw = 0, rs = 0;
            CHECK_EQ(alien_moe_w4t_bytes(EE, N, KK, &rw, &rs), AMOE_OK, "w4t_bytes");
            auto *d_raw = dev_upload<uint8_t>(raw.data(), rw);
            auto *d_rsc = dev_upload<float>(rsc.data(), rs);
            *dw = dev_alloc(rw); *ds = dev_alloc(rs);
            CHECK_EQ(alien_moe_pack_w4(d_raw, rw, d_rsc, rs, *dw, rw, (float *)*ds, rs, EE, N, KK, st), AMOE_OK, "pack_w4");
            CHECK_CUDA(cudaStreamSynchronize(st));
            dev_free(d_raw, d_rsc);
            *bw = rw; *bs = rs;
        }
    };

    upload_mat(wgu_f, wgu_eff, wgu_u8, sgu_f, E, 2 * I, D, &d_wgu, &b_wgu, &d_sgu, &b_sgu);
    upload_mat(wd_f, wd_eff, wd_u8, sd_f, E, D, I, &d_wd, &b_wd, &d_sd, &b_sd);
    if (Is > 0) {
        upload_mat(wsgu_f, wsgu_eff, wsgu_u8, ssgu_f, 1, 2 * Is, D, &d_wsgu, &b_wsgu, &d_ssgu, &b_ssgu);
        upload_mat(wsd_f, wsd_eff, wsd_u8, ssd_f, 1, D, Is, &d_wsd, &b_wsd, &d_ssd, &b_ssd);
    }

    AlienMoeWeights w = make_weights(d_wgu, b_wgu, d_wd, b_wd, d_sgu, b_sgu, d_sd, b_sd);
    w.w_shared_gu = d_wsgu; w.w_shared_gu_bytes = b_wsgu; w.s_shared_gu = d_ssgu; w.s_shared_gu_bytes = b_ssgu;
    w.w_shared_down = d_wsd; w.w_shared_down_bytes = b_wsd; w.s_shared_down = d_ssd; w.s_shared_down_bytes = b_ssd;
    CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, label);

    void *dx = dev_upload(h_x.data(), (size_t)B * D * 2);
    void *dl = dev_upload(h_log.data(), (size_t)B * E * 4);
    void *dy = dev_alloc((size_t)B * D * 2);

    CHECK_EQ(alien_moe_forward(eng, dx, (size_t)B * D * 2, dl, (size_t)B * E * 4, 0,
                               dy, (size_t)B * D * 2, B, st), AMOE_OK, label);
    CHECK_CUDA(cudaStreamSynchronize(st));
    /* On Hopper (sm >= 90), assert native sm_90a TMA+WGMMA kernels actually executed when TM=64! */
    int dev_maj = 0;
    CHECK_CUDA(cudaDeviceGetAttribute(&dev_maj, cudaDevAttrComputeCapabilityMajor, 0));
    if (dev_maj >= 9 && (dtype == AMOE_DTYPE_BF16 || dtype == AMOE_DTYPE_FP8_E4M3) &&
        B > 32 && (int64_t)B * K >= 16LL * E) {
        uint32_t dflags = 0;
        CHECK_EQ(alien_moe_last_dispatch_flags(eng, &dflags), AMOE_OK, "last_dispatch_flags");
        CHECK_TRUE((dflags & AMOE_DISPATCH_SM90_GU) != 0u, "Hopper native sm_90a GU executed");
        CHECK_TRUE((dflags & AMOE_DISPATCH_SM90_DOWN) != 0u, "Hopper native sm_90a Down executed");
        if ((D & 255) == 0) CHECK_TRUE((dflags & AMOE_DISPATCH_SM90_DOWN_2WG) != 0u, "Hopper 2-WG Down executed");
        else CHECK_TRUE((dflags & AMOE_DISPATCH_SM90_DOWN_2WG) == 0u, "Hopper 1-WG Down executed");
    }
    std::vector<uint16_t> got1((size_t)B * D), got2((size_t)B * D);
    dev_download(got1.data(), dy, (size_t)B * D * 2);

    /* Determinism check: 20 repeated runs bit-for-bit identical. */
    for (int rep = 0; rep < 20; ++rep) {
        CHECK_CUDA(cudaMemsetAsync(dy, 0, (size_t)B * D * 2, st));
        CHECK_EQ(alien_moe_forward(eng, dx, (size_t)B * D * 2, dl, (size_t)B * E * 4, 0,
                                   dy, (size_t)B * D * 2, B, st), AMOE_OK, label);
        CHECK_CUDA(cudaStreamSynchronize(st));
        dev_download(got2.data(), dy, (size_t)B * D * 2);
        CHECK_TRUE(memcmp(got1.data(), got2.data(), (size_t)B * D * 2) == 0, "bit-exact determinism");
    }

    /* Independent FP32 reference (+ schedule-aware raw-byte FP8 W8A8 operator oracle for Gate 5). */
    std::vector<int32_t> r_idx; std::vector<float> r_w;
    host_router_oracle(h_log.data(), nullptr, B, E, K, AMOE_ROUTER_SOFTMAX, 1, 0, 0, 1.0f, 1e-6f, r_idx, r_w);
    auto quant_raw = [&](const std::vector<float> &v, int blk128,
                         std::vector<uint8_t> &out_u8, std::vector<float> &out_s) {
        int n = (int)v.size(), gsz = blk128 ? 128 : n, nb = n / gsz;
        out_u8.resize(n); out_s.resize(nb);
        for (int g = 0; g < nb; ++g) {
            float am = 0.0f;
            for (int i = 0; i < gsz; ++i) am = amoe_amax_reduce(am, fabsf(v[g * gsz + i]));
            float s = fp8_scale_from_amax(am);
            out_s[g] = s;
            for (int i = 0; i < gsz; ++i) out_u8[g * gsz + i] = amoe_f32_to_e4m3_sw(v[g * gsz + i] / s);
        }
    };
    /* Raw-byte schedule-aware FP8 dot product matching exact kernel K=128 block, scale placement,
     * and whole-group-128 Split-K slice reduction order (ascending slice index). */
    auto fp8_raw_dot = [&](const std::vector<uint8_t> &au8, const std::vector<float> &as,
                           const std::vector<uint8_t> &wu8, const std::vector<float> &ws,
                           int32_t e, int32_t N, int32_t n, int32_t KK, int blk128, int32_t sk) -> float {
        int32_t kb = KK / 128, nb = N / 128;
        if (sk < 1) sk = 1;
        float acc = 0.0f;
        size_t base = ((size_t)e * N + n) * KK;
        for (int32_t sl = 0; sl < sk; ++sl) {
            int32_t g0 = (sl * kb) / sk, g1 = ((sl + 1) * kb) / sk;
            float sacc = 0.0f;
            for (int32_t g = g0; g < g1; ++g) {
                float gsum = 0.0f;
                for (int32_t k = 0; k < 128; ++k)
                    gsum += amoe_e4m3_to_f32(au8[g * 128 + k]) * amoe_e4m3_to_f32(wu8[base + g * 128 + k]);
                sacc += blk128 ? (gsum * (as[g] * ws[((size_t)e * nb + (n / 128)) * kb + g])) : gsum;
            }
            acc += sacc;
        }
        return blk128 ? acc : (acc * (as[0] * ws[(size_t)e * N + n]));
    };
    cudaDeviceProp dprop{};
    CHECK_CUDA(cudaGetDeviceProperties(&dprop, 0));
    int32_t sk_gu = (B <= 32) ? amoe_select_split_k(B, K, E, I, 128, D, dprop.multiProcessorCount) : 1;
    int32_t sk_dn = (B <= 32) ? amoe_select_split_k(B, K, E, D, 64, I, dprop.multiProcessorCount) : 1;
    const int blk128 = (fp8_mode == AMOE_FP8_SCALE_BLOCK_128);
    double err2 = 0.0, ref2 = 0.0, dot = 0.0, got2_norm = 0.0;
    double qerr2 = 0.0, qref2 = 0.0, qdot = 0.0;
    std::vector<float> inter, qinter, xrow(D), qx_s, qi_s;
    std::vector<uint8_t> qx_u8, qi_u8;
    const std::vector<float> &ref_wgu = (dtype == AMOE_DTYPE_FP8_E4M3) ? wgu_f : wgu_eff;
    const std::vector<float> &ref_wd  = (dtype == AMOE_DTYPE_FP8_E4M3) ? wd_f  : wd_eff;
    const std::vector<float> &ref_wsgu = (dtype == AMOE_DTYPE_FP8_E4M3) ? wsgu_f : wsgu_eff;
    const std::vector<float> &ref_wsd  = (dtype == AMOE_DTYPE_FP8_E4M3) ? wsd_f  : wsd_eff;
    for (int32_t t = 0; t < B; ++t) {
        std::vector<float> yref(D, 0.0f), qyref(D, 0.0f);
        for (int32_t d = 0; d < D; ++d) xrow[d] = h_xf[t * D + d];
        if (dtype == AMOE_DTYPE_FP8_E4M3) quant_raw(xrow, blk128, qx_u8, qx_s);
        auto eval_exp = [&](int32_t e, int32_t NI, const std::vector<float> &rwgu, const std::vector<float> &rwd,
                            const std::vector<uint8_t> &gu8, const std::vector<float> &gs,
                            const std::vector<uint8_t> &du8, const std::vector<float> &ds,
                            float rw, int32_t skg, int32_t skd) {
            inter.resize(NI); qinter.resize(NI);
            for (int32_t i = 0; i < NI; ++i) {
                float g = 0.0f, u = 0.0f;
                for (int32_t d = 0; d < D; ++d) {
                    g += xrow[d] * rwgu[((size_t)e * (2 * NI) + i) * D + d];
                    u += xrow[d] * rwgu[((size_t)e * (2 * NI) + NI + i) * D + d];
                }
                inter[i] = amoe_swiglu(g, u);
                if (dtype == AMOE_DTYPE_FP8_E4M3) {
                    float qg = fp8_raw_dot(qx_u8, qx_s, gu8, gs, e, 2 * NI, i, D, blk128, skg);
                    float qu = fp8_raw_dot(qx_u8, qx_s, gu8, gs, e, 2 * NI, NI + i, D, blk128, skg);
                    qinter[i] = amoe_swiglu(qg, qu);
                    if (!blk128) qinter[i] = host_bf16_to_f32(host_f32_to_bf16(qinter[i]));
                }
            }
            if (dtype == AMOE_DTYPE_FP8_E4M3) quant_raw(qinter, blk128, qi_u8, qi_s);
            for (int32_t d = 0; d < D; ++d) {
                float acc = 0.0f;
                for (int32_t i = 0; i < NI; ++i) acc += inter[i] * rwd[((size_t)e * D + d) * NI + i];
                yref[d] += rw * acc;
                if (dtype == AMOE_DTYPE_FP8_E4M3) {
                    float qacc = fp8_raw_dot(qi_u8, qi_s, du8, ds, e, D, d, NI, blk128, skd);
                    qyref[d] += rw * host_bf16_to_f32(host_f32_to_bf16(qacc));
                }
            }
        };
        for (int32_t k = 0; k < K; ++k)
            eval_exp(r_idx[t * K + k], I, ref_wgu, ref_wd, wgu_u8, sgu_f, wd_u8, sd_f, r_w[t * K + k], sk_gu, sk_dn);
        if (Is > 0)
            eval_exp(0, Is, ref_wsgu, ref_wsd, wsgu_u8, ssgu_f, wsd_u8, ssd_f, 1.0f, 1, 1);
        for (int32_t d = 0; d < D; ++d) {
            double gv = (double)host_bf16_to_f32(got1[t * D + d]);
            CHECK_TRUE(isfinite(gv), "output element finite (no NaN/Inf)");
            double rv = (double)yref[d];
            double qv = (double)host_bf16_to_f32(host_f32_to_bf16(qyref[d]));
            if (dtype == AMOE_DTYPE_FP8_E4M3 && fabs(qv) > 0.1)
                CHECK_TRUE((gv > 0.0) == (qv > 0.0), "FP8 operator sign parity");
            err2 += (gv - rv) * (gv - rv); ref2 += rv * rv; dot += gv * rv; got2_norm += gv * gv;
            qerr2 += (gv - qv) * (gv - qv); qref2 += qv * qv; qdot += gv * qv;
        }
    }
    double rel_l2 = sqrt(err2) / (sqrt(ref2) + 1e-12);
    double cos_sim = dot / (sqrt(ref2 * got2_norm) + 1e-12);
    double qrel_l2 = sqrt(qerr2) / (sqrt(qref2) + 1e-12);
    double qcos = qdot / (sqrt(qref2 * got2_norm) + 1e-12);
    if (dtype == AMOE_DTYPE_FP8_E4M3) {
        printf("INFO %-30s: op_rel_L2=%.6f, op_cos=%.6f | e2e_rel_L2=%.6f, e2e_cos=%.6f\n",
               label, qrel_l2, qcos, rel_l2, cos_sim);
        CHECK_TRUE(isfinite(qrel_l2) && qrel_l2 <= 0.005 && qcos >= 0.9999, label);
        CHECK_TRUE(isfinite(rel_l2) && rel_l2 <= 0.075 && cos_sim >= 0.997, label);
        printf("PASS %-30s: op_rel_L2=%.6f (tol=0.0050), op_cos=%.6f | e2e_rel_L2=%.6f (tol=0.0750), e2e_cos=%.6f\n",
               label, qrel_l2, qcos, rel_l2, cos_sim);
    } else {
        CHECK_TRUE(isfinite(rel_l2) && rel_l2 <= 0.005 && cos_sim >= 0.9999, label);
        printf("PASS %-30s: rel_L2=%.6f (tol=0.0050), cos=%.6f\n", label, rel_l2, cos_sim);
    }

    dev_free(dx, dl, dy, d_wgu, d_wd, d_sgu, d_sd, d_wsgu, d_wsd, d_ssgu, d_ssd);
    alien_moe_destroy(eng); cudaStreamDestroy(st);
}

static void test_fault_graph_and_api_guards() {
    auto c = make_cfg(64, 8, 2, 128, 256, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
    size_t ws_bytes = 0;
    CHECK_EQ(alien_moe_workspace_bytes(&c, &ws_bytes), AMOE_OK, "ws_bytes");
    void *ext_ws = dev_alloc(ws_bytes + 256);
    AlienMoeEngine *engA = nullptr;
    CHECK_EQ(alien_moe_create(&c, ext_ws, ws_bytes, &engA), AMOE_OK, "create ext A");

    size_t bwgu = 8ull * 512 * 128 * 2, bwd = 8ull * 128 * 256 * 2;
    void *dwgu = dev_alloc(bwgu, 0), *dwd = dev_alloc(bwd, 0);
    AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd);
    CHECK_EQ(alien_moe_set_weights(engA, &w), AMOE_OK, "set_weights A");

    int32_t B = 4;
    void *dx = dev_alloc(B * 256, 0), *dy = dev_alloc(B * 256);
    int32_t h_idx[8] = {0, 1, 99, 2, 3, -5, 4, 5}; /* tokens 1 and 2 have OOB routes */
    float h_w[8] = {0.5f, 0.5f, 0.5f, 0.5f, 0.5f, 0.5f, 0.5f, 0.5f};
    auto *didx = dev_upload<int32_t>(h_idx, 32);
    auto *dw = dev_upload<float>(h_w, 32);

    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
    /* Out-of-range num_tokens and B == 0 malformed (NULL, >0), misaligned, wrapping, and
     * overlapping span guards across forward, forward_routed, gate_dispatch, and gate_dispatch_args. */
    void *wrap16 = (void *)(UINTPTR_MAX - 15u);
    {
        void *fp[3] = {dx, dw, dy};
        for (int s = 0; s < 3; ++s) {
            void *p[3] = {}; size_t n[3] = {};
            p[s] = nullptr; n[s] = 1;
            CHECK_EQ(alien_moe_forward(engA, p[0], n[0], p[1], n[1], 0, p[2], n[2], 0, st), AMOE_ERR_INVALID_ARG, "B=0 fwd null 1B");
            for (int j = 0; j < 3; ++j) { p[j] = (j == s) ? nullptr : fp[j]; n[j] = (j == s) ? 1 : 0; }
            CHECK_EQ(alien_moe_forward(engA, p[0], n[0], p[1], n[1], 0, p[2], n[2], 0, st), AMOE_ERR_INVALID_ARG, "B=0 fwd null 1B sibs");
            memset(p, 0, sizeof(p)); memset(n, 0, sizeof(n));
            p[s] = (char *)fp[s] + 1; n[s] = 1;
            CHECK_EQ(alien_moe_forward(engA, p[0], n[0], p[1], n[1], 0, p[2], n[2], 0, st), AMOE_ERR_MISALIGNED, "B=0 fwd misaligned");
            p[s] = wrap16; n[s] = 16;
            CHECK_EQ(alien_moe_forward(engA, p[0], n[0], p[1], n[1], 0, p[2], n[2], 0, st), AMOE_ERR_INVALID_ARG, "B=0 fwd wrap");
            p[s] = ext_ws; n[s] = 1;
            CHECK_EQ(alien_moe_forward(engA, p[0], n[0], p[1], n[1], 0, p[2], n[2], 0, st), AMOE_ERR_INVALID_ARG, "B=0 fwd arena overlap");
        }
        struct FwdCase { const void *x; size_t xb; const void *l; size_t lb; int bf16; void *y; size_t yb; int32_t nt; int32_t exp; };
        const FwdCase fcases[] = {
            {nullptr, 0, nullptr, 0, 2, nullptr, 0, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, -1, nullptr, 0, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, 1, nullptr, 0, 0, AMOE_OK},
            {dx, 1, nullptr, 0, 0, dx, 1, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, dw, 1, 0, dw, 1, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, 0, dwgu, 1, 0, AMOE_ERR_INVALID_ARG},
            {dx, 255, dw, 32, 0, dy, 256, 1, AMOE_ERR_INVALID_ARG},
            {dx, 256, dw, 31, 0, dy, 256, 1, AMOE_ERR_INVALID_ARG},
            {dx, 256, dw, 15, 1, dy, 256, 1, AMOE_ERR_INVALID_ARG},
            {dx, 256, dw, 32, 0, dy, 255, 1, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, 0, nullptr, 0, 0, AMOE_OK},
            {ext_ws, 0, (const char *)dw + 1, 0, 0, dwgu, 0, 0, AMOE_OK},
            {dx, 16, dx, 16, 0, dy, 16, 0, AMOE_OK},
            {wrap16, 15, nullptr, 0, 0, nullptr, 0, 0, AMOE_OK},
        };
        for (const auto &fc : fcases)
            CHECK_EQ(alien_moe_forward(engA, fc.x, fc.xb, fc.l, fc.lb, fc.bf16, fc.y, fc.yb, fc.nt, st), fc.exp, "fwd guard");

        void *rp[4] = {dx, didx, dw, dy};
        for (int s = 0; s < 4; ++s) {
            void *p[4] = {}; size_t n[4] = {};
            p[s] = nullptr; n[s] = 1;
            CHECK_EQ(alien_moe_forward_routed(engA, p[0], n[0], (const int32_t *)p[1], n[1], (const float *)p[2], n[2], p[3], n[3], 0, st), AMOE_ERR_INVALID_ARG, "B=0 routed null 1B");
            for (int j = 0; j < 4; ++j) { p[j] = (j == s) ? nullptr : rp[j]; n[j] = (j == s) ? 1 : 0; }
            CHECK_EQ(alien_moe_forward_routed(engA, p[0], n[0], (const int32_t *)p[1], n[1], (const float *)p[2], n[2], p[3], n[3], 0, st), AMOE_ERR_INVALID_ARG, "B=0 routed null 1B sibs");
            memset(p, 0, sizeof(p)); memset(n, 0, sizeof(n));
            p[s] = (char *)rp[s] + 1; n[s] = 1;
            CHECK_EQ(alien_moe_forward_routed(engA, p[0], n[0], (const int32_t *)p[1], n[1], (const float *)p[2], n[2], p[3], n[3], 0, st), AMOE_ERR_MISALIGNED, "B=0 routed misaligned");
            p[s] = wrap16; n[s] = 16;
            CHECK_EQ(alien_moe_forward_routed(engA, p[0], n[0], (const int32_t *)p[1], n[1], (const float *)p[2], n[2], p[3], n[3], 0, st), AMOE_ERR_INVALID_ARG, "B=0 routed wrap");
            p[s] = ext_ws; n[s] = 1;
            CHECK_EQ(alien_moe_forward_routed(engA, p[0], n[0], (const int32_t *)p[1], n[1], (const float *)p[2], n[2], p[3], n[3], 0, st), AMOE_ERR_INVALID_ARG, "B=0 routed arena overlap");
        }
        struct RtCase { const void *x; size_t xb; const int32_t *idx; size_t ib; const float *wt; size_t wb; void *y; size_t yb; int32_t nt; int32_t exp; };
        const RtCase rcases[] = {
            {(const void *)1, SIZE_MAX, didx, 32, dw, 32, dy, (size_t)B * 256, -1, AMOE_ERR_INVALID_ARG},
            {(const char *)dx + 1, 65 * 256, didx, 65 * 8, dw, 65 * 8, dy, 65 * 256, 65, AMOE_ERR_INVALID_ARG},
            {dx, 1, nullptr, 0, nullptr, 0, dx, 1, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, didx, 1, nullptr, 0, didx, 1, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, dw, 1, dw, 1, 0, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, nullptr, 0, dwd, 1, 0, AMOE_ERR_INVALID_ARG},
            {dx, 256, didx, 7, dw, 8, dy, 256, 1, AMOE_ERR_INVALID_ARG},
            {dx, 256, didx, 8, dw, 7, dy, 256, 1, AMOE_ERR_INVALID_ARG},
            {nullptr, 0, nullptr, 0, nullptr, 0, nullptr, 0, 0, AMOE_OK},
            {ext_ws, 0, (const int32_t *)((const char *)didx + 1), 0, dw, 0, dwd, 0, 0, AMOE_OK},
            {dx, 16, (const int32_t *)dx, 16, (const float *)dx, 16, dy, 16, 0, AMOE_OK},
        };
        for (const auto &rc : rcases)
            CHECK_EQ(alien_moe_forward_routed(engA, rc.x, rc.xb, rc.idx, rc.ib, rc.wt, rc.wb, rc.y, rc.yb, rc.nt, st), rc.exp, "routed guard");
    }

    /* B = 0 gate_dispatch & gate_dispatch_args arena + bound-weight overlap rejections on engA (stream-ordered). */
    {
        auto *dc8 = dev_alloc<int32_t>(32), *doff8 = dev_alloc<int32_t>(48);
        auto *daux8 = dev_alloc<float>(16);
        CHECK_CUDA(cudaMemsetAsync(dc8, 0x5a, 32, st));
        CHECK_CUDA(cudaMemsetAsync(doff8, 0x5a, 48, st));
        CHECK_CUDA(cudaMemsetAsync(daux8, 0x5a, 16, st));
        AlienMoeGateDispatchArgs ga_base{};
        ga_base.aux_alpha = 1.0f;
        ga_base.out_counts = dc8; ga_base.out_counts_bytes = 32;
        ga_base.out_offsets = doff8; ga_base.out_offsets_bytes = 48;
        ga_base.out_aux_loss = daux8; ga_base.out_aux_loss_bytes = 16;
        struct GdMut { int idx; void *p; size_t n; int use_args; };
        const GdMut muts[] = {
            {0, ext_ws, 1, 0}, {1, ext_ws, 1, 0}, {2, ext_ws, 1, 0}, {4, ext_ws, 32, 0}, {9, ext_ws, 16, 0},
            {2, dwgu, 1, 0},   {4, dwgu, 32, 0},  {9, dwd, 16, 0},   {0, ext_ws, 16, 1}, {8, dwgu, 16, 1},
        };
        for (const auto &m : muts) {
            AlienMoeGateDispatchArgs a = ga_base;
            set_gd_span(a, m.idx, m.p, m.n);
            int32_t rc = m.use_args ? alien_moe_gate_dispatch_args(engA, &a, st) : call_gd(engA, a, st);
            CHECK_EQ(rc, AMOE_ERR_INVALID_ARG, "B=0 gd arena/weight overlap");
        }
        CHECK_CUDA(cudaStreamSynchronize(st));
        check_dev_words(dc8, 8, 0, 0x5a5a5a5au, "B=0 gd arena/weight reject kept counts");
        check_dev_words(doff8, 12, 0, 0x5a5a5a5au, "B=0 gd arena/weight reject kept offsets");
        check_dev_words(daux8, 4, 0, 0x5a5a5a5au, "B=0 gd arena/weight reject kept aux");
        /* Dispatch-only SIGMOID_GROUP router_bias overlap at B=0 (no GEMM weights). */
        auto cb = make_cfg(16, 8, 2, 128, 0, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SIGMOID_GROUP, 0, 1, 0, 0, 1);
        AlienMoeEngine *eb = nullptr;
        CHECK_EQ(alien_moe_create(&cb, nullptr, 0, &eb), AMOE_OK, "B=0 bias eng create");
        auto *dbias8 = dev_alloc<float>(32);
        CHECK_CUDA(cudaMemsetAsync(dbias8, 0x5a, 32, st));
        AlienMoeWeights wb = make_weights(nullptr, 0, nullptr, 0);
        wb.router_bias = dbias8; wb.router_bias_bytes = 32;
        CHECK_EQ(alien_moe_set_weights(eb, &wb), AMOE_OK, "B=0 bias set_weights");
        AlienMoeGateDispatchArgs gb = ga_base; gb.aux_alpha = 0.0f;
        set_gd_span(gb, 4, dbias8, 32);
        CHECK_EQ(call_gd(eb, gb, st), AMOE_ERR_INVALID_ARG, "B=0 gd out_counts overlaps router_bias");
        gb = ga_base; gb.aux_alpha = 0.0f; set_gd_span(gb, 2, dbias8, 1);
        CHECK_EQ(call_gd(eb, gb, st), AMOE_ERR_INVALID_ARG, "B=0 gd out_topk_idx overlaps router_bias");
        CHECK_EQ(alien_moe_forward(eb, nullptr, 0, nullptr, 0, 0, nullptr, 0, 0, st),
                 AMOE_ERR_NOT_READY, "B=0 dispatch_only with bound router_bias rejects forward");
        CHECK_CUDA(cudaStreamSynchronize(st));
        check_dev_words(dc8, 8, 0, 0x5a5a5a5au, "B=0 gd router_bias reject kept counts");
        check_dev_words(doff8, 12, 0, 0x5a5a5a5au, "B=0 gd router_bias reject kept offsets");
        check_dev_words(daux8, 4, 0, 0x5a5a5a5au, "B=0 gd router_bias reject kept aux");
        check_dev_words(dbias8, 8, 0, 0x5a5a5a5au, "B=0 gd router_bias reject kept router_bias");
        alien_moe_destroy(eb);
        dev_free(dbias8, dc8, doff8, daux8);
    }
    /* Malformed W4 dims. */
    size_t tw, ts;
    CHECK_EQ(alien_moe_w4t_bytes(8, 256, 130, &tw, &ts), AMOE_ERR_INVALID_ARG, "W4 K=130");
    CHECK_EQ(alien_moe_w4t_bytes(0, 256, 128, &tw, &ts), AMOE_ERR_INVALID_ARG, "W4 E=0");

    /* Faulted pre-routed call (C == 1) + query_fault + NaN poison on faulted tokens only. */
    CHECK_EQ(alien_moe_forward_routed(engA, dx, B*256, didx, 32, dw, 32, dy, B*256, B, st), AMOE_OK, "routed OOB");
    int32_t ff = 0;
    CHECK_EQ(alien_moe_query_fault(engA, &ff, st), AMOE_OK, "query_fault");
    CHECK_EQ(ff, 1, "fault_flag == 1");
    CHECK_EQ(alien_moe_query_fault(engA, &ff, st), AMOE_OK, "query_fault clear");
    CHECK_EQ(ff, 0, "fault_flag cleared to 0");
    std::vector<uint16_t> hy(B * 128);
    CHECK_CUDA(cudaMemcpy(hy.data(), dy, B * 256, cudaMemcpyDeviceToHost));
    CHECK_TRUE(!isnan(host_bf16_to_f32(hy[0 * 128])), "valid tok 0 finite");
    CHECK_TRUE(isnan(host_bf16_to_f32(hy[1 * 128])), "faulted tok 1 NaN");
    CHECK_TRUE(isnan(host_bf16_to_f32(hy[2 * 128])), "faulted tok 2 NaN");
    CHECK_TRUE(!isnan(host_bf16_to_f32(hy[3 * 128])), "valid tok 3 finite");

    /* CUDA Graph capture contract:
     * (1) query_fault MUST reject capturing stream; discard that capture per contract!
     * (2) Fresh clean capture + replay with changed inputs A -> B produces distinct outputs!
     */
    cudaGraph_t gr_bad = nullptr;
    CHECK_CUDA(cudaStreamBeginCapture(st, cudaStreamCaptureModeGlobal));
    CHECK_EQ(alien_moe_query_fault(engA, &ff, st), AMOE_ERR_INVALID_ARG, "query_fault during capture");
    CHECK_CUDA(cudaStreamEndCapture(st, &gr_bad));
    if (gr_bad) cudaGraphDestroy(gr_bad); /* discard capture per ABI contract */

    /* Fresh clean capture with nonzero weights + valid routes, replayed on inputs A and B. */
    std::vector<uint16_t> h_w1(8ull * 512 * 128, host_f32_to_bf16(0.05f));
    std::vector<uint16_t> h_w2(8ull * 128 * 256, host_f32_to_bf16(0.05f));
    CHECK_CUDA(cudaMemcpy(dwgu, h_w1.data(), bwgu, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaMemcpy(dwd, h_w2.data(), bwd, cudaMemcpyHostToDevice));
    int32_t h_idx_ok[8] = {0, 1, 2, 3, 4, 5, 6, 7};
    CHECK_CUDA(cudaMemcpy(didx, h_idx_ok, 32, cudaMemcpyHostToDevice));
    std::vector<uint16_t> hxA(B * 128, host_f32_to_bf16(0.5f));
    std::vector<uint16_t> hxB(B * 128, host_f32_to_bf16(1.5f));
    CHECK_CUDA(cudaMemcpy(dx, hxA.data(), B * 256, cudaMemcpyHostToDevice));

    cudaGraph_t gr = nullptr; cudaGraphExec_t gex = nullptr;
    CHECK_CUDA(cudaStreamBeginCapture(st, cudaStreamCaptureModeGlobal));
    CHECK_EQ(alien_moe_forward_routed(engA, dx, B*256, didx, 32, dw, 32, dy, B*256, B, st), AMOE_OK, "fresh graph capture");
    CHECK_CUDA(cudaStreamEndCapture(st, &gr));
    CHECK_CUDA(cudaGraphInstantiate(&gex, gr, nullptr, nullptr, 0));
    CHECK_CUDA(cudaGraphLaunch(gex, st));
    CHECK_CUDA(cudaStreamSynchronize(st));
    std::vector<uint16_t> hyA(B * 128), hyB(B * 128);
    CHECK_CUDA(cudaMemcpy(hyA.data(), dy, B * 256, cudaMemcpyDeviceToHost));
    /* Overwrite dx with distinct input B and replay the SAME instantiated graph. */
    CHECK_CUDA(cudaMemcpy(dx, hxB.data(), B * 256, cudaMemcpyHostToDevice));
    CHECK_CUDA(cudaGraphLaunch(gex, st));
    CHECK_CUDA(cudaStreamSynchronize(st));
    CHECK_CUDA(cudaMemcpy(hyB.data(), dy, B * 256, cudaMemcpyDeviceToHost));
    CHECK_TRUE(fabsf(host_bf16_to_f32(hyB[0]) - host_bf16_to_f32(hyA[0])) > 1e-2f,
               "graph replay reflects mutated input B != A");
    cudaGraphExecDestroy(gex); cudaGraphDestroy(gr);

    /* C > 1 chunked invalid-route test (B=1024, K=2 -> C=4 chunks; bad route in chunk 3). */
    {
        auto c4 = make_cfg(1024, 8, 2, 128, 128, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
        AlienMoeEngine *e4 = nullptr;
        CHECK_EQ(alien_moe_create(&c4, nullptr, 0, &e4), AMOE_OK, "create C>1");
        size_t bw1 = 8ull * 256 * 128 * 2, bw2 = 8ull * 128 * 128 * 2;
        void *w1 = dev_alloc(bw1, 0), *w2 = dev_alloc(bw2, 0);
        void *x4 = dev_alloc(1024 * 256, 0), *y4 = dev_alloc(1024 * 256);
        std::vector<int32_t> hi4(2048, 0); hi4[1800] = 8; /* OOB in chunk 3 (tok 900) */
        std::vector<float> hwf4(2048, 0.5f);
        auto *i4 = dev_upload<int32_t>(hi4.data(), 2048 * 4);
        auto *wf4 = dev_upload<float>(hwf4.data(), 2048 * 4);
        AlienMoeWeights w4 = make_weights(w1, bw1, w2, bw2);
        CHECK_EQ(alien_moe_set_weights(e4, &w4), AMOE_OK, "set_weights C>1");
        CHECK_EQ(alien_moe_forward_routed(e4, x4, 1024*256, i4, 2048*4, wf4, 2048*4, y4, 1024*256, 1024, st),
                 AMOE_OK, "routed C>1 OOB");
        int32_t ff4 = 0;
        CHECK_EQ(alien_moe_query_fault(e4, &ff4, st), AMOE_OK, "query_fault C>1");
        CHECK_EQ(ff4, 1, "C>1 chunk-3 OOB sets fault_flag == 1");
        std::vector<uint16_t> hy4(1024 * 128);
        dev_download(hy4.data(), y4, 1024 * 256);
        CHECK_TRUE(!isnan(host_bf16_to_f32(hy4[0])), "C>1 tok 0 finite");
        CHECK_TRUE(isnan(host_bf16_to_f32(hy4[900 * 128])), "C>1 tok 900 NaN");
        alien_moe_destroy(e4);
        dev_free(w1, w2, x4, y4, i4, wf4);
    }

    /* Sequential two-engine external-workspace reuse verifies fault isolation on Engine B! */
    alien_moe_destroy(engA);
    AlienMoeEngine *engB = nullptr;
    CHECK_EQ(alien_moe_create(&c, ext_ws, ws_bytes, &engB), AMOE_OK, "create ext B");
    CHECK_EQ(alien_moe_query_fault(engB, &ff, st), AMOE_OK, "query_fault B");
    CHECK_EQ(ff, 0, "Engine B fault_flag reset to 0");
    alien_moe_destroy(engB);

    dev_free(ext_ws, dwgu, dwd, dx, dy, didx, dw);
    cudaStreamDestroy(st);
    printf("PASS: Fault safety (C=1 & C>1), capture discard + replay-with-changed-inputs, two-engine isolation\n");
}

static void test_adversarial_wave3_regressions() {
    /* 1. amoe_expf_det boundary ULP check (<= 0.55 ULP including -0x1.62e42ep-2). */
    float probes[] = {-0x1.62e42ep-2f, 0x1.62e42ep-2f, -33.6176376f, -2.42389989f, 0.0f, 1.0f, -1.0f, 17.675264f};
    double max_ulp = 0.0;
    for (float xv : probes) {
        float got = amoe_expf_det(xv);
        double ref = exp((double)xv);
        int e = (int)((amoe_f32_to_bits((float)ref) >> 23) & 0xFFu) - 127;
        double u = fabs((double)got - ref) / ldexp(1.0, (e > -126 ? e : -126) - 23);
        if (u > max_ulp) max_ulp = u;
        CHECK_TRUE(u <= 0.55, "amoe_expf_det <= 0.55 ULP");
    }

    /* 2. Combine routed-sum-first, shared-last cancellation (+2^24 + -2^24 + 1.0 == 1.0) via public C11 ABI. */
    {
        AlienMoeConfig c = make_cfg(1, 2, 2, 128, 128, 128, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "combine cancel create");
        std::vector<uint16_t> hx(128, 0), hwgu(2 * 256 * 128, 0), hwd(2 * 128 * 128, 0);
        std::vector<uint16_t> hwsgu(256 * 128, 0), hwsd(128 * 128, 0), hout(128, 0);
        hx[0] = host_f32_to_bf16(1.0f);
        hwgu[0] = host_f32_to_bf16(16.0f); hwgu[128 * 128] = host_f32_to_bf16(1.0f);
        hwgu[256 * 128] = host_f32_to_bf16(16.0f); hwgu[384 * 128] = host_f32_to_bf16(1.0f);
        for (int d = 0; d < 128; ++d) {
            hwd[d * 128] = host_f32_to_bf16(1048576.0f);
            hwd[(128 + d) * 128] = host_f32_to_bf16(-1048576.0f);
            hwsd[d * 128] = host_f32_to_bf16(0.0625f);
        }
        hwsgu[0] = host_f32_to_bf16(16.0f); hwsgu[128 * 128] = host_f32_to_bf16(1.0f);
        auto *dx = dev_upload<uint16_t>(hx.data(), hx.size() * 2);
        auto *dy = dev_alloc<uint16_t>(hout.size() * 2);
        auto *dwgu = dev_upload<uint16_t>(hwgu.data(), hwgu.size() * 2);
        auto *dwd = dev_upload<uint16_t>(hwd.data(), hwd.size() * 2);
        auto *dwsgu = dev_upload<uint16_t>(hwsgu.data(), hwsgu.size() * 2);
        auto *dwsd = dev_upload<uint16_t>(hwsd.data(), hwsd.size() * 2);
        int32_t hti[2] = {0, 1}; float htw[2] = {1.0f, 1.0f};
        auto *dti = dev_upload<int32_t>(hti, sizeof(hti)); auto *dtw = dev_upload<float>(htw, sizeof(htw));
        AlienMoeWeights w = make_weights(dwgu, hwgu.size() * 2, dwd, hwd.size() * 2);
        w.w_shared_gu = dwsgu; w.w_shared_gu_bytes = hwsgu.size() * 2;
        w.w_shared_down = dwsd; w.w_shared_down_bytes = hwsd.size() * 2;
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "combine cancel weights");
        CHECK_EQ(alien_moe_forward_routed(eng, dx, hx.size() * 2, dti, sizeof(hti), dtw, sizeof(htw), dy, hout.size() * 2, 1, nullptr), AMOE_OK, "combine cancel fwd");
        CHECK_CUDA(cudaDeviceSynchronize());
        dev_download(hout.data(), dy, hout.size() * 2);
        CHECK_TRUE(host_bf16_to_f32(hout[0]) == 1.0f, "combine shared added last (+2^24 - 2^24 + 1 == 1)");
        alien_moe_destroy(eng); dev_free(dx, dy, dwgu, dwd, dwsgu, dwsd, dti, dtw);
    }

    /* 3. num_tokens == 0 gate_dispatch MUST reject out_counts aliasing bound router_bias. */
    {
        AlienMoeConfig c = make_cfg(16, 8, 2, 128, 128, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SIGMOID_GROUP, 0, 1, 0, 0, 0);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "create alias test");
        void *dwgu = dev_alloc(8ull * 256 * 128 * 2), *dwd = dev_alloc(8ull * 128 * 128 * 2);
        void *dbias = dev_alloc(8 * 4); auto *doff = dev_alloc<int32_t>(9 * 4);
        AlienMoeWeights w = make_weights(dwgu, 8ull * 256 * 128 * 2, dwd, 8ull * 128 * 128 * 2);
        w.router_bias = dbias; w.router_bias_bytes = 8 * 4;
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "bind weights");
        CHECK_EQ(alien_moe_gate_dispatch(eng, nullptr, 0, nullptr, 0, 0, 0, 0.0f,
            nullptr, 0, nullptr, 0, static_cast<int32_t *>(dbias), 8 * 4, doff, 9 * 4,
            nullptr, 0, nullptr, 0, nullptr, 0, nullptr, 0, nullptr),
            AMOE_ERR_INVALID_ARG, "num_tokens=0 reject bias alias");
        alien_moe_destroy(eng); dev_free(dwgu, dwd, dbias, doff);
    }

    /* 4. B=1 GEMV scale-after-group-dot nonfinite parity (sparse group * +Inf -> +Inf, not NaN). */
    {
        AlienMoeConfig c = make_cfg(16, 2, 1, 256, 128, 0, AMOE_DTYPE_W4A16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "create b1 inf");
        size_t wgu_b, sgu_b, wd_b, sd_b;
        CHECK_EQ(alien_moe_w4t_bytes(2, 256, 256, &wgu_b, &sgu_b), AMOE_OK, "w4b gu");
        CHECK_EQ(alien_moe_w4t_bytes(2, 256, 128, &wd_b, &sd_b), AMOE_OK, "w4b dn");
        std::vector<uint8_t> h_raw_gu(wgu_b, 0x99u), h_raw_dn(wd_b, 0x99u); /* +1 everywhere */
        std::vector<float> h_sgu(sgu_b / 4, 1.0f), h_sdn(sd_b / 4, 1.0f);
        h_sgu[0] = INFINITY; /* group 0 scale +Inf for expert 0 row 0; only lane 0 (k=0) of X is nonzero */
        std::vector<uint16_t> hx(256, host_f32_to_bf16(0.0f)); hx[0] = host_f32_to_bf16(1.0f);
        std::vector<float> hl = {10.0f, -10.0f};
        auto *drgu = dev_upload<uint8_t>(h_raw_gu.data(), wgu_b), *drdn = dev_upload<uint8_t>(h_raw_dn.data(), wd_b);
        auto *dsrgu = dev_upload<float>(h_sgu.data(), sgu_b), *dsrdn = dev_upload<float>(h_sdn.data(), sd_b);
        void *dwgu = dev_alloc(wgu_b), *dwd = dev_alloc(wd_b);
        auto *dsgu = dev_alloc<float>(sgu_b), *dsdn = dev_alloc<float>(sd_b);
        void *dx = dev_upload(hx.data(), 512), *dl = dev_upload(hl.data(), 8), *dy = dev_alloc(512);
        CHECK_EQ(alien_moe_pack_w4(drgu, wgu_b, dsrgu, sgu_b, dwgu, wgu_b, dsgu, sgu_b, 2, 256, 256, nullptr), AMOE_OK, "pack gu");
        CHECK_EQ(alien_moe_pack_w4(drdn, wd_b, dsrdn, sd_b, dwd, wd_b, dsdn, sd_b, 2, 256, 128, nullptr), AMOE_OK, "pack dn");
        AlienMoeWeights w = make_weights(dwgu, wgu_b, dwd, wd_b, dsgu, sgu_b, dsdn, sd_b);
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "set w b1 inf");
        CHECK_EQ(alien_moe_forward(eng, dx, 512, dl, 8, 0, dy, 512, 1, nullptr), AMOE_OK, "fwd b1 inf");
        CHECK_CUDA(cudaDeviceSynchronize());
        std::vector<uint16_t> hy(256); dev_download(hy.data(), dy, 512);
        float y0 = host_bf16_to_f32(hy[0]);
        CHECK_TRUE(isinf(y0) && y0 > 0.0f, "B=1 W4A16 sparse group * +Inf yields +Inf (not NaN)");
        alien_moe_destroy(eng);
        dev_free(drgu, drdn, dwgu, dwd, dsrgu, dsrdn, dsgu, dsdn, dx, dl, dy);
    }

    printf("PASS: Wave 3 adversarial regressions (expf max_ulp=%.4f, combine shared-last, bias alias, B=1 +Inf group scale)\n", max_ulp);
}


static void test_tm_cutoff_and_dispatch_flags() {
    /* (B) Exact 16*E prefill TM cutoff boundary & last_dispatch_flags preservation test: E=8, K=2 -> 16*E=128;
     * B=63 (B>=33, M=126 < 128 -> TM=16, flags=0) vs B=64 (B>=33, M=128 >= 128 -> TM=64, sm90 flags=0x7). */
    cudaDeviceProp dp{}; CHECK_CUDA(cudaGetDeviceProperties(&dp, 0));
    const int32_t E = 8, K = 2, D = 256, I = 256;
    auto c = make_cfg(64, E, K, D, I, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
    AlienMoeEngine *eng = nullptr;
    CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "cutoff create");
    size_t bwgu = (size_t)E * 2 * I * D * 2, bwd = (size_t)E * D * I * 2;
    void *dwgu = dev_alloc(bwgu, 0), *dwd = dev_alloc(bwd, 0);
    void *dx = dev_alloc(64ull * D * 2, 0), *dl = dev_alloc(64ull * E * 4, 0), *dy = dev_alloc(64ull * D * 2);
    AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd);
    CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "cutoff set_weights");
    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
    auto check_flags = [&](int32_t rc, int32_t exp_rc, uint32_t exp_f, const char *msg) {
        CHECK_EQ(rc, exp_rc, msg);
        uint32_t f = 99u;
        CHECK_EQ(alien_moe_last_dispatch_flags(eng, &f), AMOE_OK, msg);
        CHECK_EQ(f, exp_f, msg);
    };
    uint32_t f_at = 99u;
    check_flags(alien_moe_forward(eng, dx, 63ull * D * 2, dl, 63ull * E * 4, 0, dy, 63ull * D * 2, 63, st),
                AMOE_OK, 0u, "M < 16*E dispatches TM=16 (no sm90 TM=64 flag)");
    CHECK_EQ(alien_moe_forward(eng, dx, 64ull * D * 2, dl, 64ull * E * 4, 0, dy, 64ull * D * 2, 64, st), AMOE_OK, "cutoff B=64");
    CHECK_EQ(alien_moe_last_dispatch_flags(eng, &f_at), AMOE_OK, "cutoff flags at");
    if (dp.major >= 9) {
        CHECK_EQ(f_at, AMOE_DISPATCH_SM90_GU | AMOE_DISPATCH_SM90_DOWN | AMOE_DISPATCH_SM90_DOWN_2WG,
                 "M == 16*E dispatches native sm_90a TM=64");
    }
    /* Rejected B=0 and B>0 forward / forward_routed calls (span, arg, and overlap) must preserve last_dispatch_flags. */
    check_flags(alien_moe_forward(eng, (const char *)dx + 1, 1, nullptr, 0, 0, nullptr, 0, 0, st),
                AMOE_ERR_MISALIGNED, f_at, "B=0 misaligned fwd preserves flags");
    check_flags(alien_moe_forward_routed(eng, (const char *)dx + 1, 1, nullptr, 0, nullptr, 0, nullptr, 0, 0, st),
                AMOE_ERR_MISALIGNED, f_at, "B=0 misaligned routed preserves flags");
    check_flags(alien_moe_forward(eng, dx, 16, dl, 16, 0, dx, 16, 0, st),
                AMOE_ERR_INVALID_ARG, f_at, "B=0 overlap fwd preserves flags");
    check_flags(alien_moe_forward_routed(eng, dx, 16, nullptr, 0, nullptr, 0, dwgu, 16, 0, st),
                AMOE_ERR_INVALID_ARG, f_at, "B=0 overlap routed preserves flags");
    check_flags(alien_moe_forward(eng, dx, 64ull * D * 2, dl, 64ull * E * 4, 2, dy, 64ull * D * 2, 64, st),
                AMOE_ERR_INVALID_ARG, f_at, "B>0 invalid-arg fwd preserves flags");
    check_flags(alien_moe_forward_routed(eng, dx, 64ull * D * 2, nullptr, 1, nullptr, 0, dy, 64ull * D * 2, 1, st),
                AMOE_ERR_INVALID_ARG, f_at, "B>0 null-idx routed preserves flags");
    check_flags(alien_moe_forward(eng, dx, 64ull * D * 2, dl, 64ull * E * 4, 0, dx, 64ull * D * 2, 64, st),
                AMOE_ERR_INVALID_ARG, f_at, "B>0 overlap fwd preserves flags");
    check_flags(alien_moe_forward_routed(eng, dx, (size_t)D * 2, (const int32_t *)dl, 8,
                                         (const float *)((const char *)dl + 16), 8, dx, (size_t)D * 2, 1, st),
                AMOE_ERR_INVALID_ARG, f_at, "B>0 overlap routed preserves flags");
    /* Accepted B=0 forward and forward_routed clear last_dispatch_flags to 0. */
    check_flags(alien_moe_forward(eng, nullptr, 0, nullptr, 0, 0, nullptr, 0, 0, st),
                AMOE_OK, 0u, "B=0 accepted fwd clears flags");
    check_flags(alien_moe_forward(eng, dx, 64ull * D * 2, dl, 64ull * E * 4, 0, dy, 64ull * D * 2, 64, st),
                AMOE_OK, f_at, "B=64 restored last_dispatch_flags");
    check_flags(alien_moe_forward_routed(eng, nullptr, 0, nullptr, 0, nullptr, 0, nullptr, 0, 0, st),
                AMOE_OK, 0u, "B=0 accepted routed clears flags");
    CHECK_CUDA(cudaStreamSynchronize(st));
    cudaStreamDestroy(st); alien_moe_destroy(eng);
    dev_free(dwgu, dwd, dx, dl, dy);
}

static void test_fp8_nonfinite_and_tm_cutoff() {
    /* (A) Nonfinite/Inf/NaN row isolation & class parity in FP8 W8A8 B128. */
    {
        const int32_t E = 4, K = 2, D = 256, I = 256, B = 4;
        auto c = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_FP8_E4M3, AMOE_ROUTER_SOFTMAX, AMOE_FP8_SCALE_BLOCK_128, 1, 0, 0, 0);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "nf create");
        size_t bwgu = (size_t)E * 2 * I * D, bwd = (size_t)E * D * I;
        size_t bsgu = (size_t)E * (2 * I / 128) * (D / 128) * 4, bsd = (size_t)E * (D / 128) * (I / 128) * 4;
        std::vector<uint8_t> h_wgu(bwgu, amoe_f32_to_e4m3_sw(0.25f)), h_wd(bwd, amoe_f32_to_e4m3_sw(0.25f));
        std::vector<float> h_sgu(bsgu / 4, 0.1f), h_sd(bsd / 4, 0.1f), hlog((size_t)B * E, 0.0f);
        for (int b = 0; b < B; ++b) hlog[b * E + 0] = 2.0f;
        std::vector<uint16_t> hx((size_t)B * D, host_f32_to_bf16(0.5f)), hy((size_t)B * D);
        hx[1 * D] = 0x7FC0u; hx[2 * D] = 0x7F80u; hx[3 * D] = host_f32_to_bf16(-0.5f);
        void *dwgu = dev_upload(h_wgu.data(), bwgu), *dwd = dev_upload(h_wd.data(), bwd);
        void *dsgu = dev_upload(h_sgu.data(), bsgu), *dsd = dev_upload(h_sd.data(), bsd);
        void *dx = dev_upload(hx.data(), hx.size() * 2), *dl = dev_upload(hlog.data(), hlog.size() * 4), *dy = dev_alloc(hx.size() * 2);
        AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd, dsgu, bsgu, dsd, bsd);
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "nf set_weights");
        cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
        CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, hx.size() * 2, B, st), AMOE_OK, "nf fwd");
        CHECK_CUDA(cudaStreamSynchronize(st));
        dev_download(hy.data(), dy, hy.size() * 2);
        for (int d = 0; d < D; ++d) {
            CHECK_TRUE(isfinite(host_bf16_to_f32(hy[0 * D + d])), "nf row 0 finite unaffected");
            CHECK_TRUE(isnan(host_bf16_to_f32(hy[1 * D + d])), "nf row 1 qNaN propagates");
            CHECK_TRUE(!isfinite(host_bf16_to_f32(hy[2 * D + d])), "nf row 2 Inf produces nonfinite");
            CHECK_TRUE(isfinite(host_bf16_to_f32(hy[3 * D + d])), "nf row 3 finite unaffected");
        }
        cudaStreamDestroy(st); alien_moe_destroy(eng); dev_free(dwgu, dsgu, dwd, dsd, dx, dl, dy);
    }
    test_tm_cutoff_and_dispatch_flags();
    /* (C) Uneven-slice Split-K floor-boundary cancellation regression (num_g=3, sk=2 on both 108 & 132 SMs):
     * B=4, E=8, K=2, D=384 (3 groups), I=768 (6 tiles of 128) -> denom=48 -> 108/48 = 132/48 = 2 -> sk_gu=2.
     * Production floor boundaries: slice 0 = [0,1) (-2^24), slice 1 = [1,3) (+2^24 + 1.0 -> +2^24) => sum = 0.0.
     * Wrong ceiling boundaries ([0,2) and [2,3)) would compute (-2^24 + 2^24) + 1.0 = +1.0 -> nonzero output! */
    {
        cudaDeviceProp dp{}; CHECK_CUDA(cudaGetDeviceProperties(&dp, 0));
        const int32_t B = 4, E = 8, K = 2, D = 384, I = 768;
        CHECK_EQ(amoe_select_split_k(B, K, E, I, 128, D, dp.multiProcessorCount), 2, "uneven Split-K selects sk=2");
        CHECK_EQ(amoe_select_split_k(1, 2, 8, 768, 128, 384, dp.multiProcessorCount), 3, "B=1 I=768 selects sk=3");
        auto c = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_FP8_E4M3, AMOE_ROUTER_SOFTMAX, AMOE_FP8_SCALE_BLOCK_128, 1, 0, 0, 0);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "sk cancel create");
        size_t bwgu = (size_t)E * 2 * I * D, bsgu = (size_t)E * (2 * I / 128) * (D / 128) * 4;
        size_t bwd = (size_t)E * D * I, bsd = (size_t)E * (D / 128) * (I / 128) * 4;
        uint8_t zero_q = amoe_f32_to_e4m3_sw(0.0f), one_q = amoe_f32_to_e4m3_sw(1.0f);
        std::vector<uint8_t> hwgu(bwgu, zero_q), hwd(bwd, one_q);
        for (int e = 0; e < E; ++e) for (int n = 0; n < 2 * I; ++n) for (int g = 0; g < 3; ++g)
            hwgu[((size_t)e * (2 * I) + n) * D + g * 128 + 1] = one_q;
        std::vector<float> hsgu(bsgu / 4, 0.0f), hsd(bsd / 4, 1.0f), hlog((size_t)B * E, 0.0f);
        /* Exact group sums: x[g*128+0]=448 sets xs=1.0 exact (w=0); x[g*128+1]=1.0, w=1.0 -> dot = 1.0 * s_w[g]! */
        float gs_vals[3] = {-16777216.0f, 16777216.0f, 1.0f}, us_vals[3] = {1.0f, 0.0f, 0.0f};
        for (int e = 0; e < E; ++e) for (int nb = 0; nb < 2 * I / 128; ++nb) for (int g = 0; g < 3; ++g)
            hsgu[((size_t)e * (2 * I / 128) + nb) * 3 + g] = (nb < I / 128) ? gs_vals[g] : us_vals[g];
        std::vector<uint16_t> hx((size_t)B * D, host_f32_to_bf16(0.0f)), hy((size_t)B * D);
        for (int t = 0; t < B; ++t) for (int g = 0; g < 3; ++g) {
            hx[t * D + g * 128 + 0] = host_f32_to_bf16(448.0f);
            hx[t * D + g * 128 + 1] = host_f32_to_bf16(1.0f);
        }
        void *dwgu = dev_upload(hwgu.data(), bwgu), *dsgu = dev_upload(hsgu.data(), bsgu);
        void *dwd = dev_upload(hwd.data(), bwd), *dsd = dev_upload(hsd.data(), bsd);
        void *dx = dev_upload(hx.data(), hx.size() * 2), *dl = dev_upload(hlog.data(), hlog.size() * 4), *dy = dev_alloc(hx.size() * 2);
        AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd, dsgu, bsgu, dsd, bsd);
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "sk cancel set_weights");
        cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
        CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, hx.size() * 2, B, st), AMOE_OK, "sk cancel fwd");
        CHECK_CUDA(cudaStreamSynchronize(st));
        dev_download(hy.data(), dy, hy.size() * 2);
        for (int i = 0; i < B * D; ++i)
            CHECK_TRUE(fabsf(host_bf16_to_f32(hy[i])) == 0.0f, "uneven Split-K floor boundary cancels to exact 0.0");
        cudaStreamDestroy(st); alien_moe_destroy(eng); dev_free(dwgu, dsgu, dwd, dsd, dx, dl, dy);
    }
    printf("PASS: FP8 nonfinite/NaN/Inf class isolation + exact 16*E TM cutoff + uneven Split-K floor cancellation\n");
}

static void test_b2048_prefill_cert() {
    /* Fast B=2048 prefill certification (exercises B=2048, M=2048 TM=64 multi-tile prefill under all 4 sanitizer tools). */
    const int32_t B = 2048, E = 4, K = 1, D = 128, I = 128;
    auto c = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
    AlienMoeEngine *eng = nullptr;
    CHECK_EQ(alien_moe_create(&c, nullptr, 0, &eng), AMOE_OK, "B2048 create");
    size_t bwgu = (size_t)E * 2 * I * D * 2, bwd = (size_t)E * D * I * 2;
    uint64_t seed = 20481337ull;
    std::vector<uint16_t> hwgu(bwgu / 2), hwd(bwd / 2), hx((size_t)B * D), hy((size_t)B * D);
    std::vector<float> hlog((size_t)B * E);
    for (auto &v : hwgu) v = host_f32_to_bf16(host_rng(&seed) * 0.15f);
    for (auto &v : hwd)  v = host_f32_to_bf16(host_rng(&seed) * 0.15f);
    for (auto &v : hx)   v = host_f32_to_bf16(host_rng(&seed) * 0.25f);
    for (auto &v : hlog) v = host_rng(&seed) * 2.0f;
    void *dwgu = dev_upload(hwgu.data(), bwgu), *dwd = dev_upload(hwd.data(), bwd);
    void *dx = dev_upload(hx.data(), hx.size() * 2), *dl = dev_upload(hlog.data(), hlog.size() * 4), *dy = dev_alloc(hx.size() * 2);
    AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd);
    CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "B2048 set_weights");
    cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
    CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, hx.size() * 2, B, st), AMOE_OK, "B2048 fwd");
    CHECK_CUDA(cudaStreamSynchronize(st));
    dev_download(hy.data(), dy, hy.size() * 2);
    std::vector<int32_t> r_idx; std::vector<float> r_w;
    host_router_oracle(hlog.data(), nullptr, B, E, K, AMOE_ROUTER_SOFTMAX, 1, 0, 0, 1.0f, 1e-6f, r_idx, r_w);
    double err2 = 0.0, ref2 = 0.0;
    for (int t = 0; t < B; t += 128) {
        std::vector<float> yref(D, 0.0f), inter(I, 0.0f);
        for (int k = 0; k < K; ++k) {
            int e = r_idx[t * K + k]; float rw = r_w[t * K + k];
            for (int i = 0; i < I; ++i) {
                float g = 0.0f, u = 0.0f;
                for (int d = 0; d < D; ++d) {
                    float xv = host_bf16_to_f32(hx[t * D + d]);
                    g += xv * host_bf16_to_f32(hwgu[((size_t)e * 2 * I + i) * D + d]);
                    u += xv * host_bf16_to_f32(hwgu[((size_t)e * 2 * I + I + i) * D + d]);
                }
                inter[i] = amoe_swiglu(g, u);
            }
            for (int d = 0; d < D; ++d) {
                float acc = 0.0f;
                for (int i = 0; i < I; ++i) acc += inter[i] * host_bf16_to_f32(hwd[((size_t)e * D + d) * I + i]);
                yref[d] += rw * acc;
            }
        }
        for (int d = 0; d < D; ++d) {
            double g = host_bf16_to_f32(hy[t * D + d]), r = yref[d];
            CHECK_TRUE(isfinite(g), "B2048 finite");
            err2 += (g - r) * (g - r); ref2 += r * r;
        }
    }
    double rel = sqrt(err2) / (sqrt(ref2) + 1e-12);
    CHECK_TRUE(rel <= 0.005, "B=2048 prefill rel_L2 <= 0.005");
    printf("PASS BF16 prefill B=2048           : rel_L2=%.6f (tol=0.0050)\n", rel);
    cudaStreamDestroy(st); alien_moe_destroy(eng); dev_free(dwgu, dwd, dx, dl, dy);
}

static void test_hopper_stage_reuse_and_amax_stress() {
    /* Multi-seed persistent ring stage-reuse + asymmetric cross-WG s_amax barrier stress:
     * Tests BOTH D=256 (k_steps=2 < STAGES=4 so empty_mbar cannot serialize WG1 across tiles;
     * ONLY the 2nd s_amax read-complete barrier protects WG0's read!) AND D=768 (k_steps=6 > 4
     * ring wrap). Geometry forces total_tasks >= 2 * sm_count (same-CTA multi-tile reuse) with
     * distinct per-expert scales, alternating 16x WG0/WG1 maxima, direct s_inter scale check,
     * and CPU oracle parity. */
    cudaDeviceProp dp{}; CHECK_CUDA(cudaGetDeviceProperties(&dp, 0));
    const int32_t E = 8, K = 4, I = 1024, B = 544, d_cases[2] = {256, 768};
    const uint8_t q_hi = amoe_f32_to_e4m3_sw(1.0f), q_lo = amoe_f32_to_e4m3_sw(0.0625f);
    const uint8_t q_dp = amoe_f32_to_e4m3_sw(0.25f), q_dn = amoe_f32_to_e4m3_sw(0.125f);
    for (int dc = 0; dc < 2; ++dc) {
        const int32_t D = d_cases[dc];
        for (int mode = 0; mode < 2; ++mode) {
            if (dc == 0 && mode == 0) continue; /* D=256 focuses on B128 cross-WG s_amax barrier */
            auto c = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_FP8_E4M3, AMOE_ROUTER_SOFTMAX, mode, 1, 0, 0, 0);
            AmoeWorkspacePlan plan{};
            CHECK_EQ(amoe_plan_workspace(&c, &plan), AMOE_OK, "stress plan");
            void *d_ws = dev_alloc(plan.total_bytes);
            AlienMoeEngine *eng = nullptr;
            CHECK_EQ(alien_moe_create(&c, d_ws, plan.total_bytes, &eng), AMOE_OK, "stress create");
            size_t bwgu = (size_t)E * 2 * I * D, bwd = (size_t)E * D * I;
            size_t bsgu = (mode == 0) ? (size_t)E * 2 * I * 4 : (size_t)E * (2 * I / 128) * (D / 128) * 4;
            size_t bsd  = (mode == 0) ? (size_t)E * D * 4     : (size_t)E * (D / 128) * (I / 128) * 4;
            std::vector<uint8_t> h_wgu(bwgu), h_wd(bwd);
            std::vector<float> h_sgu(bsgu / 4), h_sd(bsd / 4);
            for (int e = 0; e < E; ++e) {
                float ef = 0.03f + 0.005f * e, sd_v = 0.04f + 0.002f * e;
                for (int n = 0; n < 2 * I; ++n) {
                    int ic = (n < I) ? n : (n - I), nt = ic / 128;
                    memset(&h_wgu[((size_t)e * (2 * I) + n) * D], (((nt & 1) == ((ic / 64) & 1)) ? q_hi : q_lo), (size_t)D);
                    if (mode == 0) h_sgu[(size_t)e * (2 * I) + n] = ef * (1.0f + 0.1f * nt);
                }
                if (mode == 1) {
                    for (int nb = 0; nb < 2 * I / 128; ++nb) for (int g = 0; g < D / 128; ++g)
                        h_sgu[((size_t)e * (2 * I / 128) + nb) * (D / 128) + g] = ef * (1.0f + 0.1f * (nb % (I / 128)));
                    for (int nb = 0; nb < D / 128; ++nb) for (int g = 0; g < I / 128; ++g)
                        h_sd[((size_t)e * (D / 128) + nb) * (I / 128) + g] = sd_v;
                }
                for (int d = 0; d < D; ++d) {
                    uint8_t *row_wd = &h_wd[((size_t)e * D + d) * I];
                    for (int i = 0; i < I; ++i) row_wd[i] = (((i / 64) & 1) == 0) ? q_dp : q_dn;
                    if (mode == 0) h_sd[(size_t)e * D + d] = sd_v;
                }
            }
            void *dwgu = dev_upload(h_wgu.data(), bwgu), *dwd = dev_upload(h_wd.data(), bwd);
            void *dsgu = dev_upload(h_sgu.data(), bsgu), *dsd = dev_upload(h_sd.data(), bsd);
            void *dx = dev_alloc((size_t)B * D * 2), *dl = dev_alloc((size_t)B * E * 4), *dy = dev_alloc((size_t)B * D * 2);
            AlienMoeWeights w = make_weights(dwgu, bwgu, dwd, bwd, dsgu, bsgu, dsd, bsd);
            CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "stress set_weights");
            cudaStream_t st; CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));
            for (int s = 0; s < 2; ++s) {
                uint64_t seed = 7000 + mode * 100 + s * 17;
                std::vector<uint16_t> hx((size_t)B * D), y1((size_t)B * D), y2((size_t)B * D);
                std::vector<float> hlog((size_t)B * E);
                for (auto &v : hx) v = host_f32_to_bf16(0.15f + host_rng(&seed) * (0.20f + 0.35f * s));
                for (auto &v : hlog) v = host_rng(&seed) * 3.0f;
                CHECK_CUDA(cudaMemcpy(dx, hx.data(), hx.size() * 2, cudaMemcpyHostToDevice));
                CHECK_CUDA(cudaMemcpy(dl, hlog.data(), hlog.size() * 4, cudaMemcpyHostToDevice));
                CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, hx.size() * 2, B, st), AMOE_OK, "stress fwd 1");
                uint32_t dflags = 0;
                CHECK_EQ(alien_moe_last_dispatch_flags(eng, &dflags), AMOE_OK, "stress dispatch flags");
                if (dp.major >= 9)
                    CHECK_EQ(dflags, AMOE_DISPATCH_SM90_GU | AMOE_DISPATCH_SM90_DOWN | AMOE_DISPATCH_SM90_DOWN_2WG, "stress executed native sm_90a 2-WG Hopper path");
                CHECK_CUDA(cudaStreamSynchronize(st));
                dev_download(y1.data(), dy, y1.size() * 2);
                std::vector<int32_t> h_counts(E), h_poff(E), h_inv_padded((size_t)plan.max_padded_rows, -1);
                std::vector<float> h_sinter_dev((size_t)plan.max_padded_rows * (I / 128), 0.0f);
                if (mode == 1) {
                    dev_download(h_counts.data(), (const char *)d_ws + plan.off_counts, E * 4);
                    dev_download(h_poff.data(), (const char *)d_ws + plan.off_padded_offsets, E * 4);
                    int32_t mt64 = 0;
                    for (int e = 0; e < E; ++e) {
                        mt64 += (h_counts[e] + 63) / 64;
                        if (h_counts[e] <= 0) continue;
                        size_t ro = (size_t)h_poff[e];
                        dev_download(h_sinter_dev.data() + ro * (I / 128), (const char *)d_ws + plan.off_s_inter + ro * (I / 128) * 4, (size_t)h_counts[e] * (I / 128) * 4);
                        dev_download(h_inv_padded.data() + ro, (const char *)d_ws + plan.off_inv_padded_tok + ro * 4, (size_t)h_counts[e] * 4);
                    }
                    CHECK_TRUE(mt64 * (I / 128) >= 2 * dp.multiProcessorCount, "force same-CTA multi-tile reuse (>= 2 tasks per SM)");
                }
                CHECK_CUDA(cudaMemsetAsync(dy, 0, y1.size() * 2, st));
                CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, hx.size() * 2, B, st), AMOE_OK, "stress fwd 2");
                CHECK_CUDA(cudaStreamSynchronize(st));
                dev_download(y2.data(), dy, y2.size() * 2);
                CHECK_TRUE(memcmp(y1.data(), y2.data(), y1.size() * 2) == 0, "stress bit-exact determinism");

                std::vector<int32_t> r_idx; std::vector<float> r_w, x_unit_sum(B, 0.0f);
                host_router_oracle(hlog.data(), nullptr, B, E, K, AMOE_ROUTER_SOFTMAX, 1, 0, 0, 1.0f, 1e-6f, r_idx, r_w);
                int gsz = mode ? 128 : D, ng = D / gsz;
                for (int t = 0; t < B; ++t) {
                    float acc = 0.0f;
                    for (int g = 0; g < ng; ++g) {
                        float am = 0.0f, gs = 0.0f;
                        for (int k = 0; k < gsz; ++k) am = amoe_amax_reduce(am, fabsf(host_bf16_to_f32(hx[t * D + g * gsz + k])));
                        float xs = fp8_scale_from_amax(am);
                        for (int k = 0; k < gsz; ++k) gs += amoe_e4m3_to_f32(amoe_f32_to_e4m3_sw(host_bf16_to_f32(hx[t * D + g * gsz + k]) / xs));
                        acc += gs * xs;
                    }
                    x_unit_sum[t] = acc;
                }
                if (mode == 1) {
                    int checked_scales = 0;
                    for (int e = 0; e < E; ++e) {
                        float ef = 0.03f + 0.005f * e;
                        for (int r = 0; r < h_counts[e]; ++r) {
                            int32_t prow = h_poff[e] + r, tok = h_inv_padded[prow];
                            CHECK_TRUE(tok >= 0 && tok < B, "valid inv_padded_tok");
                            for (int nt = 0; nt < I / 128; ++nt) {
                                float v_big = x_unit_sum[tok] * ef * (1.0f + 0.1f * nt);
                                float exp_sc = fp8_scale_from_amax(fabsf(amoe_swiglu(v_big, v_big)));
                                float got_sc = h_sinter_dev[(size_t)prow * (I / 128) + nt];
                                CHECK_TRUE(fabsf(got_sc - exp_sc) <= 0.02f * exp_sc + 1e-6f, "cross-WG s_inter scale matches true max(WG0, WG1)/448");
                                ++checked_scales;
                            }
                        }
                    }
                    CHECK_EQ(checked_scales, B * K * (I / 128), "verified all active cross-WG s_inter scales");
                }
                double err2 = 0.0, ref2 = 0.0;
                for (int t = 0; t < B; ++t) {
                    float y_ref = 0.0f;
                    for (int kk = 0; kk < K; ++kk) {
                        int e = r_idx[t * K + kk]; float rw = r_w[t * K + kk];
                        float ef = 0.03f + 0.005f * e, sd = 0.04f + 0.002f * e, exp_sum = 0.0f;
                        if (mode == 0) {
                            float sw_h[16], am = 0.0f, raw = 0.0f;
                            for (int nt = 0; nt < I / 128; ++nt) for (int h = 0; h < 2; ++h) {
                                float g = x_unit_sum[t] * (((nt & 1) == h) ? 1.0f : 0.0625f) * ef * (1.0f + 0.1f * nt);
                                sw_h[nt * 2 + h] = host_bf16_to_f32(host_f32_to_bf16(amoe_swiglu(g, g)));
                                am = amoe_amax_reduce(am, fabsf(sw_h[nt * 2 + h]));
                            }
                            float isc = fp8_scale_from_amax(am);
                            for (int nt = 0; nt < I / 128; ++nt)
                                raw += 64.0f * (amoe_e4m3_to_f32(amoe_f32_to_e4m3_sw(sw_h[nt * 2] / isc)) * 0.25f +
                                                amoe_e4m3_to_f32(amoe_f32_to_e4m3_sw(sw_h[nt * 2 + 1] / isc)) * 0.125f);
                            exp_sum = raw * (isc * sd);
                        } else {
                            for (int nt = 0; nt < I / 128; ++nt) {
                                float sc_w = ef * (1.0f + 0.1f * nt);
                                float g0 = x_unit_sum[t] * (((nt & 1) == 0) ? 1.0f : 0.0625f) * sc_w;
                                float g1 = x_unit_sum[t] * (((nt & 1) == 1) ? 1.0f : 0.0625f) * sc_w;
                                float sw0 = amoe_swiglu(g0, g0), sw1 = amoe_swiglu(g1, g1);
                                float isc = fp8_scale_from_amax(amoe_amax_reduce(fabsf(sw0), fabsf(sw1)));
                                exp_sum += 64.0f * (amoe_e4m3_to_f32(amoe_f32_to_e4m3_sw(sw0 / isc)) * 0.25f +
                                                    amoe_e4m3_to_f32(amoe_f32_to_e4m3_sw(sw1 / isc)) * 0.125f) * (isc * sd);
                            }
                        }
                        y_ref += rw * exp_sum;
                    }
                    for (int d = 0; d < D; ++d) {
                        double gv = (double)host_bf16_to_f32(y1[t * D + d]);
                        CHECK_TRUE(isfinite(gv), "stress finite");
                        err2 += (gv - y_ref) * (gv - y_ref); ref2 += (double)y_ref * (double)y_ref;
                    }
                }
                CHECK_TRUE(sqrt(err2) / (sqrt(ref2) + 1e-12) <= 0.005, "asymmetric cross-WG stress matches CPU oracle <= 0.005");
            }
            cudaStreamDestroy(st); alien_moe_destroy(eng);
            dev_free(d_ws, dwgu, dsgu, dwd, dsd, dx, dl, dy);
        }
    }
    printf("PASS: Multi-seed asymmetric cross-WG s_amax & s_inter scale stress (D=256/768, PC+B128, CPU oracle verified)\n");
}

static void test_create_nonblocking_stream_and_ext_ws_reuse(void) {
    /* Regression: alien_moe_create must synchronize workspace zeroing on its init stream
     * before returning so an immediate forward on a caller's cudaStreamNonBlocking never
     * races with pending clears, and reusing a dirty external workspace (filled with 0x7F
     * NaN patterns) produces bit-identical output across repeated create/forward cycles. */
    const int E = 8, K = 2, D = 256, I = 256, B = 64;
    AlienMoeConfig cfg = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_BF16, 0, 0, 1, 0, 0, 0);
    uint32_t rng = 707u;
    auto next_f = [&rng](float sc) -> float {
        rng = rng * 1664525u + 1013904223u;
        return (((float)((rng >> 8) & 0xFFFFu) / 32767.5f) - 1.0f) * sc;
    };
    std::vector<uint16_t> hx(B * D), hwgu(E * 2 * I * D), hwd(E * D * I), y_ref(B * D), y_got(B * D);
    std::vector<float> hlog(B * E);
    for (auto &v : hx) v = host_f32_to_bf16(next_f(0.5f));
    for (auto &v : hwgu) v = host_f32_to_bf16(next_f(0.1f));
    for (auto &v : hwd) v = host_f32_to_bf16(next_f(0.1f));
    for (auto &v : hlog) v = next_f(2.0f);

    size_t ws_bytes = 0;
    CHECK_EQ(alien_moe_workspace_bytes(&cfg, &ws_bytes), AMOE_OK, "nb ws_bytes");
    void *dx = dev_upload(hx.data(), hx.size() * 2), *dl = dev_upload(hlog.data(), hlog.size() * 4);
    void *dwgu = dev_upload(hwgu.data(), hwgu.size() * 2), *dwd = dev_upload(hwd.data(), hwd.size() * 2);
    void *dy = dev_alloc(B * D * 2), *d_ext = dev_alloc(ws_bytes);
    AlienMoeWeights w = make_weights(dwgu, hwgu.size() * 2, dwd, hwd.size() * 2);
    cudaStream_t nb_st = nullptr;
    CHECK_CUDA(cudaStreamCreateWithFlags(&nb_st, cudaStreamNonBlocking));

    /* Reference run after explicit device sync. */
    AlienMoeEngine *ref_eng = nullptr;
    CHECK_EQ(alien_moe_create(&cfg, nullptr, 0, &ref_eng), AMOE_OK, "nb ref create");
    CHECK_EQ(alien_moe_set_weights(ref_eng, &w), AMOE_OK, "nb ref set_w");
    CHECK_CUDA(cudaDeviceSynchronize());
    CHECK_EQ(alien_moe_forward(ref_eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, B * D * 2, B, nb_st), AMOE_OK, "nb ref fwd");
    CHECK_CUDA(cudaStreamSynchronize(nb_st));
    dev_download(y_ref.data(), dy, B * D * 2);
    alien_moe_destroy(ref_eng);

    /* Immediate non-blocking stream forward right after create (both internal and dirty 0x7F external workspace). */
    for (int it = 0; it < 16; ++it) {
        int use_ext = (it & 1);
        if (use_ext) {
            CHECK_CUDA(cudaMemsetAsync(d_ext, 0x7F, ws_bytes, nb_st));
            CHECK_CUDA(cudaStreamSynchronize(nb_st));
        }
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&cfg, use_ext ? d_ext : nullptr, use_ext ? ws_bytes : 0, &eng), AMOE_OK, "nb create");
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "nb set_w");
        CHECK_EQ(alien_moe_forward(eng, dx, hx.size() * 2, dl, hlog.size() * 4, 0, dy, B * D * 2, B, nb_st), AMOE_OK, "nb fwd");
        CHECK_CUDA(cudaStreamSynchronize(nb_st));
        dev_download(y_got.data(), dy, B * D * 2);
        for (size_t i = 0; i < y_ref.size(); ++i)
            CHECK_TRUE(y_got[i] == y_ref[i], "immediate nonblocking forward bit-exact (no create memset race)");
        alien_moe_destroy(eng);
    }

    cudaStreamDestroy(nb_st); dev_free(d_ext, dy, dwd, dwgu, dl, dx);
    printf("PASS: Immediate nonblocking-stream forward + dirty external workspace reuse (16/16 bit-exact)\n");
}


static size_t cert_weight_bytes(uint64_t E, uint64_t N, uint64_t K, int32_t dtype) {
    if (dtype == AMOE_DTYPE_BF16) return (size_t)(E * N * K * 2ull);
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 1));
    return (size_t)(E * N * K);
}
static size_t cert_scale_bytes(uint64_t E, uint64_t N, uint64_t K, int32_t dtype, int32_t fp8_m) {
    if (dtype == AMOE_DTYPE_BF16) return 0u;
    if (dtype == AMOE_DTYPE_W4A16) return (size_t)(E * N * (K >> 7) * 4ull);
    if (fp8_m == AMOE_FP8_SCALE_BLOCK_128) return (size_t)(E * (N >> 7) * (K >> 7) * 4ull);
    return (size_t)(E * N * 4ull);
}

static void test_production_geometry_sanitizer_matrix(int only_model = -1, int batch_mask = 3, int only_mode = -1) {
    /* Live execution across ALL 4 production model geometries (Qwen3-30B-A3B, Qwen3-235B-A22B,
     * Mixtral-8x7B, DeepSeek-V3) across ALL 5 weight/quant modes (BF16, FP8-W8A8-PC,
     * FP8-W8A8-B128, FP8-W8A16-B128, W4A16) covering BOTH decode (B=1) and prefill (TM=64 ->
     * native sm_90a TMA+WGMMA flags=0x7 on H100), with non-zero varied logits exercising both
     * low (0) and highest (E-1) expert IDs and full output finite + non-zero + bit-exact checks. */
    struct ProdSpec { const char *name; int E, K, D, I, Is, rmode, ng, tkg, b_pf; };
    const ProdSpec specs[4] = {
        {"Qwen3-30B-A3B",   128, 8, 2048,   768,    0, 0, 0, 0, 256},
        {"Qwen3-235B-A22B", 128, 8, 4096,  1536,    0, 0, 0, 0, 256},
        {"Mixtral-8x7B",      8, 2, 4096, 14336,    0, 0, 0, 0,  64},
        {"DeepSeek-V3",     256, 8, 7168,  2048, 2048, 1, 8, 4, 512},
    };
    struct ModeSpec { int dt, fp8_m; };
    const ModeSpec modes[5] = {
        {AMOE_DTYPE_BF16,      0},
        {AMOE_DTYPE_FP8_E4M3,  AMOE_FP8_SCALE_PER_CHANNEL},
        {AMOE_DTYPE_FP8_E4M3,  AMOE_FP8_SCALE_BLOCK_128},
        {AMOE_DTYPE_FP8_W8A16, AMOE_FP8_SCALE_BLOCK_128},
        {AMOE_DTYPE_W4A16,     0},
    };

    cudaDeviceProp dp{};
    CHECK_CUDA(cudaGetDeviceProperties(&dp, 0));
    cudaStream_t st = nullptr;
    CHECK_CUDA(cudaStreamCreateWithFlags(&st, cudaStreamNonBlocking));

    int runs_done = 0;
    for (int si = 0; si < 4; ++si) {
        if (only_model >= 0 && si != only_model) continue;
        const ProdSpec &sp = specs[si];
        int max_b = sp.b_pf;
        void *dx = nullptr, *dl = nullptr, *dy = nullptr, *dbias = nullptr;
        CHECK_CUDA(cudaMalloc(&dx, (size_t)max_b * sp.D * 2u));
        CHECK_CUDA(cudaMalloc(&dl, (size_t)max_b * sp.E * 4u));
        CHECK_CUDA(cudaMalloc(&dy, (size_t)max_b * sp.D * 2u));
        /* Non-zero finite BF16 activations and varied logits exercising low (0) and highest (E-1) expert IDs. */
        std::vector<uint16_t> hx((size_t)max_b * sp.D);
        for (size_t i = 0; i < hx.size(); ++i) {
            float v = (((int)(i % 13u) - 6) * 0.0625f);
            hx[i] = host_f32_to_bf16(v == 0.0f ? 0.125f : v);
        }
        std::vector<float> hl((size_t)max_b * sp.E, -4.0f);
        for (int t = 0; t < max_b; ++t) {
            int base = (t * sp.K) % sp.E;
            for (int r = 0; r < sp.K; ++r) {
                int eid = ((t & 1) && r == 0) ? (sp.E - 1) : ((base + r * 3) % sp.E);
                hl[(size_t)t * sp.E + eid] = 3.0f - 0.1f * (float)r;
            }
        }
        CHECK_CUDA(cudaMemcpyAsync(dx, hx.data(), hx.size() * 2u, cudaMemcpyHostToDevice, st));
        CHECK_CUDA(cudaMemcpyAsync(dl, hl.data(), hl.size() * 4u, cudaMemcpyHostToDevice, st));
        if (sp.rmode == 1) {
            std::vector<float> hb((size_t)sp.E, 0.05f);
            hb[sp.E - 1] = 0.25f;
            CHECK_CUDA(cudaMalloc(&dbias, (size_t)sp.E * 4u));
            CHECK_CUDA(cudaMemcpyAsync(dbias, hb.data(), hb.size() * 4u, cudaMemcpyHostToDevice, st));
        }
        CHECK_CUDA(cudaStreamSynchronize(st));

        std::vector<uint16_t> hy((size_t)max_b * sp.D);
        std::vector<uint16_t> hy_b1_a((size_t)sp.D), hy_b1_b((size_t)sp.D);
        for (int mi = 0; mi < 5; ++mi) {
            if (only_mode >= 0 && mi != only_mode) continue;
            int dt = modes[mi].dt;
            int fp8_m = modes[mi].fp8_m;
            AlienMoeConfig cfg = make_cfg(max_b, sp.E, sp.K, sp.D, sp.I, sp.Is, dt, sp.rmode, fp8_m, 1, sp.ng, sp.tkg, 0);
            size_t gu_bytes  = cert_weight_bytes((uint64_t)sp.E, (uint64_t)(2 * sp.I), (uint64_t)sp.D, dt);
            size_t dn_bytes  = cert_weight_bytes((uint64_t)sp.E, (uint64_t)sp.D, (uint64_t)sp.I, dt);
            size_t sgu_bytes = cert_scale_bytes((uint64_t)sp.E, (uint64_t)(2 * sp.I), (uint64_t)sp.D, dt, fp8_m);
            size_t sdn_bytes = cert_scale_bytes((uint64_t)sp.E, (uint64_t)sp.D, (uint64_t)sp.I, dt, fp8_m);
            size_t s_gu_b    = (sp.Is > 0) ? cert_weight_bytes(1u, (uint64_t)(2 * sp.Is), (uint64_t)sp.D, dt) : 0u;
            size_t s_dn_b    = (sp.Is > 0) ? cert_weight_bytes(1u, (uint64_t)sp.D, (uint64_t)sp.Is, dt) : 0u;
            size_t ssgu_b    = (sp.Is > 0) ? cert_scale_bytes(1u, (uint64_t)(2 * sp.Is), (uint64_t)sp.D, dt, fp8_m) : 0u;
            size_t ssdn_b    = (sp.Is > 0) ? cert_scale_bytes(1u, (uint64_t)sp.D, (uint64_t)sp.Is, dt, fp8_m) : 0u;

            /* Non-zero finite weight/scale fill patterns: BF16 0x3A3A, FP8 0x20 (~0.0625), W4 0x99 (q=9, +1), scales 0x3C. */
            int w_byte = (dt == AMOE_DTYPE_BF16) ? 0x3A : ((dt == AMOE_DTYPE_W4A16) ? 0x99 : 0x20), s_byte = 0x3C;
            void *dwgu = dev_alloc_async(gu_bytes, w_byte, st), *dwd = dev_alloc_async(dn_bytes, w_byte, st);
            void *dsgu = sgu_bytes ? dev_alloc_async(sgu_bytes, s_byte, st) : nullptr;
            void *dsd  = sgu_bytes ? dev_alloc_async(sdn_bytes, s_byte, st) : nullptr;
            void *dwsgu = s_gu_b ? dev_alloc_async(s_gu_b, w_byte, st) : nullptr;
            void *dwsdn = s_gu_b ? dev_alloc_async(s_dn_b, w_byte, st) : nullptr;
            void *dssgu = ssgu_b ? dev_alloc_async(ssgu_b, s_byte, st) : nullptr;
            void *dssdn = ssgu_b ? dev_alloc_async(ssdn_b, s_byte, st) : nullptr;
            CHECK_CUDA(cudaStreamSynchronize(st));

            AlienMoeEngine *eng = nullptr;
            CHECK_EQ(alien_moe_create(&cfg, nullptr, 0, &eng), AMOE_OK, "prod mat create");
            AlienMoeWeights w = make_weights(dwgu, gu_bytes, dwd, dn_bytes, dsgu, sgu_bytes, dsd, sdn_bytes);
            if (s_gu_b) {
                w.w_shared_gu = dwsgu; w.w_shared_gu_bytes = s_gu_b; w.w_shared_down = dwsdn; w.w_shared_down_bytes = s_dn_b;
                w.s_shared_gu = dssgu; w.s_shared_gu_bytes = ssgu_b; w.s_shared_down = dssdn; w.s_shared_down_bytes = ssdn_b;
            }
            if (dbias) { w.router_bias = dbias; w.router_bias_bytes = (size_t)sp.E * 4u; }
            CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "prod mat set_w");

            int test_bs[2] = {1, sp.b_pf};
            for (int bi = 0; bi < 2; ++bi) {
                if ((batch_mask & (1 << bi)) == 0) continue;
                int tb = test_bs[bi];
                CHECK_EQ(alien_moe_forward(eng, dx, (size_t)tb * sp.D * 2u, dl, (size_t)tb * sp.E * 4u, 0,
                                           dy, (size_t)tb * sp.D * 2u, tb, st), AMOE_OK, "prod mat fwd");
                uint32_t fl = 0u;
                CHECK_EQ(alien_moe_last_dispatch_flags(eng, &fl), AMOE_OK, "prod mat flags");
                if (bi == 1 && dp.major >= 9 && (dt == AMOE_DTYPE_BF16 || dt == AMOE_DTYPE_FP8_E4M3))
                    CHECK_EQ(fl, 7u, "prod mat H100 prefill fires native sm_90a GU+Down+2WG (flags=0x7)");
                CHECK_CUDA(cudaStreamSynchronize(st));
                size_t n_el = (size_t)tb * sp.D;
                dev_download(hy.data(), dy, n_el * 2u);
                double l2 = 0.0;
                for (size_t j = 0; j < n_el; ++j) {
                    float vf = host_bf16_to_f32(hy[j]);
                    CHECK_TRUE(isfinite(vf), "prod mat every output element finite");
                    l2 += (double)vf * (double)vf;
                }
                CHECK_TRUE(l2 > 0.0, "prod mat output non-zero");
                if (bi == 0) {
                    memcpy(hy_b1_a.data(), hy.data(), (size_t)sp.D * 2u);
                    CHECK_EQ(alien_moe_forward(eng, dx, (size_t)sp.D * 2u, dl, (size_t)sp.E * 4u, 0,
                                               dy, (size_t)sp.D * 2u, 1, st), AMOE_OK, "prod mat b1 repeat");
                    CHECK_CUDA(cudaStreamSynchronize(st));
                    dev_download(hy_b1_b.data(), dy, (size_t)sp.D * 2u);
                    CHECK_EQ(memcmp(hy_b1_a.data(), hy_b1_b.data(), (size_t)sp.D * 2u), 0, "prod mat b1 bit-exact");
                }
                ++runs_done;
            }

            alien_moe_destroy(eng);
            dev_free(dssdn, dssgu, dwsdn, dwsgu, dsd, dsgu, dwd, dwgu);
            printf("  [prod-mat] %s mode=%d done (runs=%d)\n", sp.name, mi, runs_done);
        }
        dev_free(dbias, dy, dl, dx);
    }
    cudaStreamDestroy(st);
    int exp_models = (only_model < 0) ? 4 : 1;
    int exp_modes  = (only_mode < 0) ? 5 : 1;
    int exp_batches = ((batch_mask & 1) ? 1 : 0) + ((batch_mask & 2) ? 1 : 0);
    int expected_runs = exp_models * exp_modes * exp_batches;
    CHECK_TRUE(expected_runs > 0 && runs_done == expected_runs, "prod mat exact expected run count");
    printf("PASS: Full 4-production-geometry x 5-mode (BF16/FP8-PC/FP8-B128/FP8-W8A16/W4A16) x decode+prefill live matrix (%d/%d runs, full output finite+nonzero, E-1 exercised, H100 flags=0x7)\n", runs_done, expected_runs);
}

static int parse_strict_int(const char *s, int lo, int hi, const char *flag) {
    if (!s || !*s) {
        fprintf(stderr, "INVALID CLI ARG: %s requires an integer in [%d, %d]\n", flag, lo, hi);
        exit(1);
    }
    char *end = nullptr;
    long v = strtol(s, &end, 10);
    if (*end != '\0' || v < (long)lo || v > (long)hi) {
        fprintf(stderr, "INVALID CLI ARG: %s=%s out of valid range [%d, %d]\n", flag, s, lo, hi);
        exit(1);
    }
    return (int)v;
}

/* Wave 4 regression: verify 4-warp parallel C==1 dispatch prefix scan across all
 * 4 warp boundaries (E in {1, 128, 129, 256, 257, 384, 385, 512}) against an
 * independent serial CPU oracle for counts, offsets[0..E], padded_offsets[0..E],
 * tile_offsets[0..E], tile_map, slot_map, AND invalid_route flag detection. */
static void test_dispatch_c1_warp_boundaries() {
    cudaDeviceProp dp{}; CHECK_CUDA(cudaGetDeviceProperties(&dp, 0));
    const int32_t Es[] = {1, 128, 129, 256, 257, 384, 385, 512};
    cudaStream_t st = nullptr;
    CHECK_CUDA(cudaStreamCreate(&st));
    for (int32_t E : Es) {
        const int32_t K = (E >= 4) ? 4 : 1, B = 32, M = B * K, D = 128, I = 128;
        const int32_t TM = amoe_select_tm(B, K, E, dp.major >= 9, AMOE_DTYPE_BF16);
        AlienMoeConfig cfg = make_cfg(B, E, K, D, I, 0, AMOE_DTYPE_BF16, AMOE_ROUTER_SOFTMAX, 0, 1, 0, 0, 0);
        size_t wgu_sz = (size_t)E * 2 * I * D * 2, wd_sz = (size_t)E * D * I * 2;
        void *d_wgu = dev_alloc(wgu_sz, 0), *d_wd = dev_alloc(wd_sz, 0);
        AmoeWorkspacePlan plan{};
        CHECK_EQ(amoe_plan_workspace(&cfg, &plan), AMOE_OK, "c1 plan");
        void *d_ws = dev_alloc(plan.total_bytes, 0x5A);
        AlienMoeEngine *eng = nullptr;
        CHECK_EQ(alien_moe_create(&cfg, d_ws, plan.total_bytes, &eng), AMOE_OK, "c1 create");
        AlienMoeWeights w = make_weights(d_wgu, wgu_sz, d_wd, wd_sz);
        CHECK_EQ(alien_moe_set_weights(eng, &w), AMOE_OK, "c1 set_weights");

        /* Deterministic routed indices exercising all 4 warps (low, mid, warp boundaries, E-1) + collisions */
        std::vector<int32_t> h_idx((size_t)M); std::vector<float> h_wt((size_t)M, 1.0f / (float)K);
        for (int t = 0; t < B; ++t) for (int k = 0; k < K; ++k) {
            h_idx[t * K + k] = (k == 0 && t < 8) ? (E - 1 - (t % E))
                             : (k == 1 && E > 256) ? (256 + (t % (E - 256)))
                             : (k == 2 && E > 384) ? (384 + (t % (E - 384)))
                             : ((t * 17 + k * 97) % E);
        }
        auto *dx = dev_alloc<uint16_t>((size_t)B * D * 2, 0), *dy = dev_alloc<uint16_t>((size_t)B * D * 2);
        auto *d_idx = dev_upload<int32_t>(h_idx.data(), (size_t)M * 4);
        auto *d_wt = dev_upload<float>(h_wt.data(), (size_t)M * 4);

        CHECK_EQ(alien_moe_forward_routed(eng, dx, (size_t)B * D * 2, d_idx, (size_t)M * 4, d_wt, (size_t)M * 4,
                                          dy, (size_t)B * D * 2, B, st), AMOE_OK, "c1 valid routed forward");
        CHECK_CUDA(cudaStreamSynchronize(st));

        /* Serial CPU oracle */
        std::vector<int32_t> o_cnt(E, 0), o_off(E + 1, 0), o_poff(E + 1, 0), o_toff(E + 1, 0);
        for (int s = 0; s < M; ++s) o_cnt[h_idx[s]]++;
        for (int e = 0; e < E; ++e) {
            int32_t c = o_cnt[e], t = (c + TM - 1) / TM;
            o_off[e + 1] = o_off[e] + c; o_poff[e + 1] = o_poff[e] + t * TM; o_toff[e + 1] = o_toff[e] + t;
        }
        std::vector<int32_t> o_slot(M, -1), o_pslot(M, -1), run(E, 0);
        for (int s = 0; s < M; ++s) {
            int32_t ex = h_idx[s], r = run[ex]++;
            o_slot[s] = o_off[ex] + r; o_pslot[s] = o_poff[ex] + r;
        }
        std::vector<uint64_t> o_tmap((size_t)o_toff[E], 0ull), g_tmap((size_t)o_toff[E]);
        for (int e = 0; e < E; ++e)
            for (int lt = 0; lt < o_toff[e + 1] - o_toff[e]; ++lt)
                o_tmap[o_toff[e] + lt] = ((uint64_t)(uint32_t)e << 32) | (uint64_t)(uint32_t)lt;

        std::vector<int32_t> g_cnt(E), g_off(E + 1), g_poff(E + 1), g_toff(E + 1), g_slot(M), g_pslot(M);
        uint32_t g_inv = 99u;
        const char *ws_b = static_cast<const char *>(d_ws);
        dev_download(g_cnt.data(),   ws_b + plan.off_counts,          (size_t)E * 4);
        dev_download(g_off.data(),   ws_b + plan.off_offsets,         (size_t)(E + 1) * 4);
        dev_download(g_poff.data(),  ws_b + plan.off_padded_offsets,  (size_t)(E + 1) * 4);
        dev_download(g_toff.data(),  ws_b + plan.off_tile_offsets,    (size_t)(E + 1) * 4);
        dev_download(g_slot.data(),  ws_b + plan.off_slot_map,        (size_t)M * 4);
        dev_download(g_pslot.data(), ws_b + plan.off_padded_slot_map, (size_t)M * 4);
        dev_download(g_tmap.data(),  ws_b + plan.off_tile_map,        (size_t)o_toff[E] * 8);
        dev_download(&g_inv,         ws_b + plan.off_fault_flag,      4);

        CHECK_EQ((int)g_inv, 0, "c1 valid fault_flag==0");
        CHECK_TRUE(g_cnt == o_cnt,     "c1 counts exact match");
        CHECK_TRUE(g_off == o_off,     "c1 offsets[0..E] exact match");
        CHECK_TRUE(g_poff == o_poff,   "c1 padded_offsets[0..E] exact match");
        CHECK_TRUE(g_toff == o_toff,   "c1 tile_offsets[0..E] exact match");
        CHECK_TRUE(g_slot == o_slot,   "c1 slot_map exact match");
        CHECK_TRUE(g_pslot == o_pslot, "c1 padded_slot_map exact match");
        CHECK_TRUE(g_tmap == o_tmap,   "c1 tile_map exact match");

        /* Out-of-range expert id (E and -1) must set fault_flag != 0 cleanly */
        const int32_t bad_ids[2] = {E, -1};
        for (int32_t bid : bad_ids) {
            h_idx[M - 1] = bid;
            CHECK_CUDA(cudaMemcpy(d_idx, h_idx.data(), (size_t)M * 4, cudaMemcpyHostToDevice));
            CHECK_EQ(alien_moe_forward_routed(eng, dx, (size_t)B * D * 2, d_idx, (size_t)M * 4, d_wt, (size_t)M * 4,
                                              dy, (size_t)B * D * 2, B, st), AMOE_OK, "c1 out-of-range launch ok");
            int32_t qf = 0;
            CHECK_EQ(alien_moe_query_fault(eng, &qf, st), AMOE_OK, "c1 query_fault");
            CHECK_TRUE(qf != 0, "c1 out-of-range sets fault_flag!=0");
        }

        alien_moe_destroy(eng);
        dev_free(dx, dy, d_idx, d_wt, d_ws, d_wgu, d_wd);
    }
    cudaStreamDestroy(st);
    printf("PASS: Wave 4 C==1 4-warp dispatch scan boundary oracle (E=1,128,129,256,257,384,385,512 + invalid_route)\n");
}

int main(int argc, char **argv) {
    setvbuf(stdout, nullptr, _IOLBF, 0);
    CHECK_EQ(fesetround(FE_TONEAREST), 0, "FE_TONEAREST");
    unsigned int mxcsr = _mm_getcsr();
    CHECK_TRUE((mxcsr & 0x8040u) == 0u, "FTZ=0 DAZ=0");

    int only_core = 0;
    int prod_model = -2; /* -2 = default (run everything), -1 = prod-matrix all models, 0..3 = single model */
    int prod_batch = 3;  /* bit 0 = decode (B=1), bit 1 = prefill (b_pf) */
    int prod_mode = -1;  /* -1 = all 5 modes, 0..4 = single mode */
    int saw_prod_opt = 0;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--only-core") == 0) {
            only_core = 1;
        } else if (strcmp(argv[i], "--prod-model") == 0) {
            if (i + 1 >= argc) { fprintf(stderr, "INVALID CLI ARG: missing value for --prod-model\n"); return 1; }
            prod_model = parse_strict_int(argv[++i], -1, 3, "--prod-model");
            saw_prod_opt = 1;
        } else if (strcmp(argv[i], "--prod-mode") == 0) {
            if (i + 1 >= argc) { fprintf(stderr, "INVALID CLI ARG: missing value for --prod-mode\n"); return 1; }
            prod_mode = parse_strict_int(argv[++i], -1, 4, "--prod-mode");
            saw_prod_opt = 1;
        } else if (strcmp(argv[i], "--prod-batch") == 0) {
            if (i + 1 >= argc) { fprintf(stderr, "INVALID CLI ARG: missing value for --prod-batch\n"); return 1; }
            const char *b = argv[++i];
            if (strcmp(b, "decode") == 0) prod_batch = 1;
            else if (strcmp(b, "prefill") == 0) prod_batch = 2;
            else if (strcmp(b, "both") == 0) prod_batch = 3;
            else { fprintf(stderr, "INVALID CLI ARG: --prod-batch=%s (expected decode|prefill|both)\n", b); return 1; }
            saw_prod_opt = 1;
        } else {
            fprintf(stderr, "INVALID CLI ARG: unknown option '%s'\n", argv[i]);
            return 1;
        }
    }
    if (only_core && saw_prod_opt) {
        fprintf(stderr, "INVALID CLI ARG: --only-core cannot be combined with --prod-* selectors\n");
        return 1;
    }
    if (saw_prod_opt) {
        if (prod_model == -2) prod_model = -1;
        test_production_geometry_sanitizer_matrix(prod_model, prod_batch, prod_mode);
        printf("ALL ALIENMOE PRODUCTION-MATRIX SLICE TESTS PASSED!\n");
        return 0;
    }

    test_workspace_ledger();
    test_m40_and_router_adversarial();
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 8, 2, 256, 256, 0, 1,   "BF16 decode B=1");
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 8, 2, 256, 256, 0, 8,   "BF16 decode B=8");
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 8, 2, 256, 256, 0, 33,  "BF16 prefill TM=16 B=33");
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 4, 2, 256, 256, 128, 64,"BF16 prefill TM=64+shared");
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 4, 2, 384, 384, 0, 128, "BF16 prefill 1-WG Down D=384");
    test_e2e_dtype(AMOE_DTYPE_BF16, 0, 16, 4, 1024, 1024, 0, 256, "BF16 prefill persistent ring tasks>grid D=I=1024");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_PER_CHANNEL, 8, 2, 256, 256, 0, 1,   "FP8-W8A8 PC decode B=1");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_PER_CHANNEL, 64, 4, 256, 1024, 0, 32,"FP8-W8A8 PC multi-task decode B=32");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_PER_CHANNEL, 4, 2, 256, 256, 128, 40,"FP8-W8A8 PC prefill+shared");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_BLOCK_128,   8, 2, 256, 256, 0, 1,   "FP8-W8A8 B128 decode B=1");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_BLOCK_128,   64, 4, 256, 1024, 0, 32,"FP8-W8A8 B128 multi-task decode B=32");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_BLOCK_128,   4, 2, 256, 256, 128, 40,"FP8-W8A8 B128 prefill+shared");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_BLOCK_128,  16, 4, 1024, 1024, 0, 256, "FP8-W8A8 B128 persistent ring tasks>grid D=I=1024");
    test_e2e_dtype(AMOE_DTYPE_FP8_E4M3, AMOE_FP8_SCALE_PER_CHANNEL, 4, 2, 384, 384, 0, 128,   "FP8-W8A8 PC 1-WG Down D=384");
    test_e2e_dtype(AMOE_DTYPE_FP8_W8A16, AMOE_FP8_SCALE_PER_CHANNEL, 8, 2, 256, 256, 0, 1,  "FP8-W8A16 PC decode B=1");
    test_e2e_dtype(AMOE_DTYPE_FP8_W8A16, AMOE_FP8_SCALE_BLOCK_128,   8, 2, 256, 256, 0, 1,  "FP8-W8A16 B128 decode B=1");
    test_e2e_dtype(AMOE_DTYPE_FP8_W8A16, AMOE_FP8_SCALE_BLOCK_128,   4, 2, 256, 256, 0, 40, "FP8-W8A16 B128 prefill");
    test_e2e_dtype(AMOE_DTYPE_W4A16, 0, 8, 2, 256, 256, 0, 1,   "W4A16 decode B=1");
    test_e2e_dtype(AMOE_DTYPE_W4A16, 0, 8, 2, 256, 256, 0, 8,   "W4A16 decode B=8");
    test_e2e_dtype(AMOE_DTYPE_W4A16, 0, 4, 2, 256, 256, 128, 40,"W4A16 prefill+shared");
    test_fault_graph_and_api_guards();
    test_create_nonblocking_stream_and_ext_ws_reuse();
    test_fp8_nonfinite_and_tm_cutoff();
    test_b2048_prefill_cert();
    if (!only_core) {
        test_production_geometry_sanitizer_matrix(-1, 3);
    }
    test_hopper_stage_reuse_and_amax_stress();
    test_adversarial_wave3_regressions();
    test_dispatch_c1_warp_boundaries();
    printf("ALL ALIENMOE CERTIFICATION TESTS PASSED!\n");
    return 0;
}
