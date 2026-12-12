/* Native hosted test harness for Wave 1 Track 5 core text runtime (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 7.2 to 7.7 and 10.2). Exercises sampler oracle parity, layout-1 kernel bit-exactness,
 * synthetic text model E2E bit-exact parity (prefill vs append across pos 63/64/65, threads 1..8,
 * copy vs map, path vs fd vs forward-only reader, reset(0) == fresh), state machine & poisoning,
 * admission ledger & cgroup hooks, zero-allocation hot interval, stack depth, and RssAnon evidence. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <fcntl.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include "ampk.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
extern void ampk_interpose_open_track(int on);
extern void ampk_interpose_open_stats(uint64_t *anon_peak, uint64_t *anon_net, uint64_t *file_map,
                                      int *file_prot, uint64_t *threads, uint64_t *stack_sum);
#endif

static uint8_t *slurp_file(const char *path, size_t *out_len) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return NULL;
    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size < 0) { close(fd); return NULL; }
    size_t sz = (size_t)st.st_size;
    uint8_t *buf = (uint8_t *)malloc(sz > 0u ? sz : 1u);
    if (!buf) { close(fd); return NULL; }
    size_t done = 0u;
    while (done < sz) {
        ssize_t n = read(fd, buf + done, sz - done);
        if (n <= 0) { free(buf); close(fd); return NULL; }
        done += (size_t)n;
    }
    close(fd);
    *out_len = sz;
    return buf;
}

typedef struct {
    const uint8_t *buf;
    size_t len;
    size_t pos;
    uint64_t declared_len;
} seq_ctx;

static int seq_read(void *ctx, uint8_t *dst, size_t n, size_t *out_n) {
    seq_ctx *c = (seq_ctx *)ctx;
    if (c->pos >= c->len) { *out_n = 0u; return 0; }
    size_t avail = c->len - c->pos;
    size_t take = avail < n ? avail : n;
    if (take > 997u) take = 997u; /* stress partial forward-only chunk reads */
    memcpy(dst, c->buf + c->pos, take);
    c->pos += take;
    *out_n = take;
    return 0;
}

static int seek_read_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n) {
    seq_ctx *c = (seq_ctx *)ctx;
    if (off >= c->len) { *out_n = 0u; return 0; }
    size_t avail = c->len - (size_t)off;
    size_t take = avail < n ? avail : n;
    memcpy(dst, c->buf + off, take);
    *out_n = take;
    return 0;
}

static int seq_size(void *ctx, uint64_t *out_size) {
    *out_size = ((seq_ctx *)ctx)->declared_len;
    return 0;
}

static uint64_t hash_f32_bits(const float *p, int32_t n) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)p, (size_t)n * 4u);
    return ampk_xxh64_final(&st);
}

/* ---- Subcommand 1: sampler oracle replay (ampk_sample_core vs ref_sample.aln vectors) ---- */

static int cmd_sample(const char *path) {
    FILE *fp = fopen(path, "r");
    if (!fp) { fprintf(stderr, "cannot open %s\n", path); return 1; }
    int count = 0;
    if (fscanf(fp, "COUNT %d\n", &count) != 1 || count <= 0) {
        fclose(fp);
        fprintf(stderr, "bad COUNT header\n");
        return 1;
    }
    uint8_t *scratch = (uint8_t *)malloc(12u * 4096u + 512u);
    float *logits = (float *)malloc(4096u * sizeof(float));
    int32_t *hist = (int32_t *)malloc(4096u * sizeof(int32_t));
    uint8_t *mask = (uint8_t *)malloc(512u);
    if (!scratch || !logits || !hist || !mask) return 1;

    for (int i = 0; i < count; i++) {
        int vocab = 0, has_mask = 0, hlen = 0, top_k = 0, exp_rc = 0, exp_tok = 0;
        unsigned long long seed_lo = 0, seed_hi = 0, pos_lo = 0, pos_hi = 0;
        double temp = 0, top_p = 0, min_p = 0, rp = 0;
        if (fscanf(fp, " CASE %d %d %d %lf %d %lf %lf %lf %llu %llu %llu %llu %d %d",
                   &vocab, &has_mask, &hlen, &temp, &top_k, &top_p, &min_p, &rp,
                   &seed_lo, &seed_hi, &pos_lo, &pos_hi, &exp_rc, &exp_tok) != 14) {
            fprintf(stderr, "parse error at case %d\n", i);
            return 1;
        }
        for (int j = 0; j < vocab; j++) {
            unsigned int bits = 0;
            if (fscanf(fp, "%x", &bits) != 1) return 1;
            logits[j] = ampk_bits_f32(bits);
        }
        memset(mask, 0, 512u);
        if (has_mask) {
            for (int j = 0; j < vocab; j++) {
                int m = 0;
                if (fscanf(fp, "%d", &m) != 1) return 1;
                if (m) mask[j >> 3] |= (uint8_t)(1u << (j & 7));
            }
        }
        for (int j = 0; j < hlen; j++) {
            if (fscanf(fp, "%d", &hist[j]) != 1) return 1;
        }
        ampk_sampling s;
        s.temperature = temp;
        s.top_k = top_k;
        s.top_p = top_p;
        s.min_p = min_p;
        s.repetition_penalty = rp;
        s.seed = ((uint64_t)seed_hi << 32) | (uint64_t)seed_lo;
        uint64_t p64 = ((uint64_t)pos_hi << 32) | (uint64_t)pos_lo;
        int32_t tok = -1;
        ampk_err err = {0, NULL};
        int rc = ampk_sample_core(logits, (uint32_t)vocab, has_mask ? mask : NULL, hist, (uint32_t)hlen,
                                  p64, scratch, 12u * (uint64_t)vocab + ((uint64_t)vocab + 7u) / 8u,
                                  &s, &tok, &err);
        if (rc != exp_rc || (rc == AMPK_OK && tok != exp_tok)) {
            fprintf(stderr, "[FAIL] sampler case %d: got rc=%d tok=%d want rc=%d tok=%d\n",
                    i, rc, tok, exp_rc, exp_tok);
            return 1;
        }
    }
    free(mask); free(hist); free(logits); free(scratch); fclose(fp);
    /* Verify zero-write greedy fast-path: double-aligned scratch untouched, NEON winner updates
     * across vector lanes (ids 5,6,8), lowest-id ties, -0/+0 ties, sNaN/qNaN/+Inf/-Inf, and mask. */
    {
        const uint32_t vs[] = {1u, 3u, 4u, 7u, 8u, 9u, 17u};
        const uint32_t bad_bits[] = {0x7FC00001u, 0x7F800001u, 0x7F800000u, 0xFF800000u};
        ampk_sampling gs = {0.0, 0, 1.0, 0.0, 1.0, 0u};
        _Alignas(double) uint8_t sc[12u * 17u + 3u];
        for (size_t vi = 0; vi < sizeof(vs) / sizeof(vs[0]); vi++) {
            uint32_t v = vs[vi];
            float lg[17];
            for (uint32_t k = 0; k < v; k++) lg[k] = (k == 0u) ? -0.0f : ((k == v - 1u) ? 0.0f : -1.0f);
            memset(sc, 0xA5, sizeof(sc));
            int32_t tok = -1;
            ampk_err err = {0, NULL};
            if (ampk_sample_core(lg, v, NULL, NULL, 0u, 0u, sc, sizeof(sc), &gs, &tok, &err) != AMPK_OK || tok != 0) {
                fprintf(stderr, "[FAIL] greedy -0/+0 tie v=%u got tok=%d\n", v, tok);
                return 1;
            }
            for (size_t b = 0; b < sizeof(sc); b++) {
                if (sc[b] != 0xA5u) { fprintf(stderr, "[FAIL] greedy touched scratch byte %zu\n", b); return 1; }
            }
            if (v == 9u) {
                float tie9[9] = {-2.0f, -1.0f, 0.5f, 1.0f, 2.0f, 5.5f, 5.5f, 3.0f, 5.5f};
                if (ampk_sample_core(tie9, 9u, NULL, NULL, 0u, 0u, sc, sizeof(sc), &gs, &tok, &err) != AMPK_OK || tok != 5) {
                    fprintf(stderr, "[FAIL] greedy vector tie at 5/6/8 got tok=%d\n", tok);
                    return 1;
                }
                tie9[8] = 6.25f;
                if (ampk_sample_core(tie9, 9u, NULL, NULL, 0u, 0u, sc, sizeof(sc), &gs, &tok, &err) != AMPK_OK || tok != 8) {
                    fprintf(stderr, "[FAIL] greedy tail winner at id=8 got tok=%d\n", tok);
                    return 1;
                }
                uint8_t msk[2] = {0xFFu, 0x00u}; /* masks out id 8 (non-finite on masked id must be ignored) */
                uint32_t nanb = 0x7FC00001u;
                memcpy(&tie9[8], &nanb, 4u);
                if (ampk_sample_core(tie9, 9u, msk, NULL, 0u, 0u, sc, sizeof(sc), &gs, &tok, &err) != AMPK_OK || tok != 5) {
                    fprintf(stderr, "[FAIL] greedy masked NaN id=8 got tok=%d\n", tok);
                    return 1;
                }
            }
            for (uint32_t pos = 0; pos < v; pos++) {
                for (size_t bi = 0; bi < 4u; bi++) {
                    for (uint32_t k = 0; k < v; k++) lg[k] = (float)k * 0.1f;
                    uint32_t bits = bad_bits[bi];
                    memcpy(&lg[pos], &bits, 4u);
                    if (ampk_sample_core(lg, v, NULL, NULL, 0u, 0u, sc, sizeof(sc), &gs, &tok, &err) != AMPK_ERR_NONFINITE) {
                        fprintf(stderr, "[FAIL] greedy missed non-finite v=%u pos=%u bi=%zu\n", v, pos, bi);
                        return 1;
                    }
                }
            }
        }
    }
    printf("[PASS] sampler oracle: %d vectors bit-exact with ref_sample.aln\n", count);
    return 0;
}

/* ---- Subcommand 2: Layout-1 Q4_0 and Q8_0 bit-exact parity vs Layout-0 ---- */

static int cmd_layout1(void) {
    uint32_t rng = 0x12345678u;
    const uint32_t row_counts[] = {1, 2, 3, 4, 5, 7, 8, 9, 13};
    int checked = 0;
    for (size_t ri = 0; ri < sizeof(row_counts) / sizeof(row_counts[0]); ri++) {
        uint32_t rows = row_counts[ri];
        uint32_t nb = 5u;
        uint32_t nrg = (rows + 3u) / 4u;
        float x[5u * 32u];
        uint8_t a8[5u * AMPK_A8_32_BYTES];
        for (uint32_t j = 0; j < nb * 32u; j++) {
            rng = rng * 1664525u + 1013904223u;
            x[j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.001f;
        }
        if (ampk_quant_a8_32_scalar(x, nb * 32u, a8) != AMPK_OK) return 1;

        /* Test Q4_0 layout 0 vs layout 1 (with 0x88 XOR) */
        uint8_t q4_l0[16u * 5u * AMPK_Q4_0_BYTES];
        uint8_t q4_l1q[4u * 4u * 5u * 16u];
        uint8_t q4_l1s[4u * 4u * 5u * 2u];
        memset(q4_l1q, 0xA5, sizeof(q4_l1q)); /* poison padding lanes */
        memset(q4_l1s, 0x3C, sizeof(q4_l1s));
        for (uint32_t r = 0; r < rows; r++) {
            for (uint32_t b = 0; b < nb; b++) {
                uint8_t *blk = q4_l0 + (r * nb + b) * AMPK_Q4_0_BYTES;
                rng = rng * 1664525u + 1013904223u;
                uint16_t h = ampk_f32_to_f16(((float)(rng & 255u) - 128.0f) * 0.02f);
                ampk_store_u16(blk, h);
                uint32_t idx = ((r >> 2) * nb + b) * 4u + (r & 3u);
                ampk_store_u16(q4_l1s + idx * 2u, h);
                for (uint32_t j = 0; j < 16u; j++) {
                    rng = rng * 1664525u + 1013904223u;
                    uint8_t v = (uint8_t)(rng >> 24);
                    blk[2u + j] = v;
                    q4_l1q[idx * 16u + j] = (uint8_t)(v ^ 0x88u);
                }
            }
        }
        for (uint32_t rg = 0; rg < nrg; rg++) {
            float y4[4];
            ampk_dot_q4_0_l1_a8_32_scalar(q4_l1q + rg * nb * 4u * 16u, q4_l1s + rg * nb * 4u * 2u, a8, nb, y4);
            for (uint32_t l = 0; l < 4u && rg * 4u + l < rows; l++) {
                uint32_t r = rg * 4u + l;
                float ref = ampk_dot_q4_0_a8_32_scalar(q4_l0 + r * nb * AMPK_Q4_0_BYTES, a8, nb);
                if (ampk_f32_bits(y4[l]) != ampk_f32_bits(ref)) {
                    fprintf(stderr, "[FAIL] Q4_0 layout1 mismatch rows=%u r=%u\n", rows, r);
                    return 1;
                }
                checked++;
            }
        }

        /* Test Q8_0 layout 0 vs layout 1 */
        uint8_t q8_l0[16u * 5u * AMPK_Q8_0_BYTES];
        uint8_t q8_l1q[4u * 4u * 5u * 32u];
        uint8_t q8_l1s[4u * 4u * 5u * 2u];
        memset(q8_l1q, 0x5A, sizeof(q8_l1q)); /* deterministic padding lanes (no uninitialized reads) */
        memset(q8_l1s, 0x3C, sizeof(q8_l1s));
        for (uint32_t r = 0; r < rows; r++) {
            for (uint32_t b = 0; b < nb; b++) {
                uint8_t *blk = q8_l0 + (r * nb + b) * AMPK_Q8_0_BYTES;
                rng = rng * 1664525u + 1013904223u;
                uint16_t h = ampk_f32_to_f16(((float)(rng & 255u) - 128.0f) * 0.02f);
                ampk_store_u16(blk, h);
                uint32_t idx = ((r >> 2) * nb + b) * 4u + (r & 3u);
                ampk_store_u16(q8_l1s + idx * 2u, h);
                for (uint32_t j = 0; j < 32u; j++) {
                    rng = rng * 1664525u + 1013904223u;
                    uint8_t v = (uint8_t)(rng >> 24);
                    blk[2u + j] = v;
                    q8_l1q[idx * 32u + j] = v;
                }
            }
        }
        for (uint32_t rg = 0; rg < nrg; rg++) {
            float y4[4];
            ampk_dot_q8_0_l1_a8_32_scalar(q8_l1q + rg * nb * 4u * 32u, q8_l1s + rg * nb * 4u * 2u, a8, nb, y4);
            for (uint32_t l = 0; l < 4u && rg * 4u + l < rows; l++) {
                uint32_t r = rg * 4u + l;
                float ref = ampk_dot_q8_0_a8_32_scalar(q8_l0 + r * nb * AMPK_Q8_0_BYTES, a8, nb);
                if (ampk_f32_bits(y4[l]) != ampk_f32_bits(ref)) {
                    fprintf(stderr, "[FAIL] Q8_0 layout1 mismatch rows=%u r=%u\n", rows, r);
                    return 1;
                }
                checked++;
            }
        }
    }
    printf("[PASS] layout1 parity: %d Q4_0 and Q8_0 rows bit-exact with layout0\n", checked);
    return 0;
}

/* ---- Subcommand 3: Synthetic model E2E bit-exact parity ---- */

static int cmd_e2e(const char *pkg_path, int threads, int wmode, const char *open_via) {
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) { fprintf(stderr, "cannot read %s\n", pkg_path); return 1; }

    /* Verify XXH64 hash via forward-only reader. */
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_err err = {0, NULL};
    if (ampk_verify_hash(&rd, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] ampk_verify_hash failed: %d %s\n", err.code, err.message ? err.message : "");
        free(raw);
        return 1;
    }

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.weights = (uint32_t)wmode;
    opts.threads = (uint32_t)threads;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    ampk_model *m = NULL;
    int rc = AMPK_OK;
    if (strcmp(open_via, "path") == 0) {
        rc = ampk_open_path(pkg_path, &opts, &m, &err);
    } else if (strcmp(open_via, "fd") == 0) {
        int fd = open(pkg_path, O_RDONLY);
        rc = ampk_open_fd(fd, &opts, &m, &err);
        close(fd);
    } else {
        sc.pos = 0u;
        rc = ampk_open_reader(&rd, &opts, &m, &err);
    }
    if (rc != AMPK_OK || !m) {
        fprintf(stderr, "[FAIL] open (%s) failed: %d %s\n", open_via, err.code, err.message ? err.message : "");
        free(raw);
        return 1;
    }

    /* Check token_bytes decode for byte tokens 65 ('A'), 66 ('B'). */
    const uint8_t *tb = NULL;
    size_t tlen = 0u;
    if (ampk_token_bytes(m, 65, &tb, &tlen) != AMPK_OK || tlen != 1u || tb[0] != 'A') {
        fprintf(stderr, "[FAIL] ampk_token_bytes(65) failed\n");
        ampk_close(m); free(raw); return 1;
    }

    /* Run 68 tokens crossing attention tile boundary 63 -> 64 -> 65 via prefill(68). */
    int32_t toks[68];
    for (int i = 0; i < 68; i++) toks[i] = (i * 17 + 3) % 256;
    if (ampk_prefill(m, toks, 68, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] prefill(68) failed: %d %s\n", err.code, err.message ? err.message : "");
        ampk_close(m); free(raw); return 1;
    }
    int32_t vocab = 0;
    const float *lg = ampk_logits(m, &vocab);
    if (!lg || (uint32_t)vocab != ampk_meta32(&m->pi, AMPK_M_VOCAB)) {
        fprintf(stderr, "[FAIL] ampk_logits failed\n"); ampk_close(m); free(raw); return 1;
    }
    uint64_t h_prefill = hash_f32_bits(lg, vocab);
    uint64_t h_kv_pre = ampk_test_model_kv_hash(m);

    /* Sample and decode 3 tokens deterministically. */
    ampk_sampling sp = {0.7, 40, 0.9, 0.05, 1.15, 0x123456789ABCDEF0ull};
    int32_t dec_toks[3] = {-1, -1, -1};
    for (int i = 0; i < 3; i++) {
        if (ampk_decode(m, &sp, &dec_toks[i], &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] decode %d failed: %d\n", i, err.code);
            ampk_close(m); free(raw); return 1;
        }
    }
    const float *lg_dec = ampk_logits(m, &vocab);
    uint64_t h_after_dec = hash_f32_bits(lg_dec, vocab);

    /* Reset(0) and run 68 sequential appends -- MUST match prefill(68) logits AND KV cache bit-for-bit! */
    if (ampk_reset(m, 0, &err) != AMPK_OK) { ampk_close(m); free(raw); return 1; }
    for (int i = 0; i < 68; i++) {
        if (ampk_append(m, toks[i], &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] append %d failed: %d\n", i, err.code);
            ampk_close(m); free(raw); return 1;
        }
    }
    const float *lg_app = ampk_logits(m, &vocab);
    uint64_t h_appends = hash_f32_bits(lg_app, vocab);
    uint64_t h_kv_app = ampk_test_model_kv_hash(m);
    if (h_prefill != h_appends || h_kv_pre != h_kv_app) {
        fprintf(stderr, "[FAIL] prefill(68) (%016llx/%016llx) != 68*append (%016llx/%016llx)\n",
                (unsigned long long)h_prefill, (unsigned long long)h_kv_pre,
                (unsigned long long)h_appends, (unsigned long long)h_kv_app);
        ampk_close(m); free(raw); return 1;
    }

    /* Reset(60) -> NO_LOGITS, then prefill remaining 8 tokens (crossing 63/64/65) -> bit-identical! */
    if (ampk_reset(m, 60, &err) != AMPK_OK) { ampk_close(m); free(raw); return 1; }
    if (ampk_logits(m, &vocab) != NULL || vocab != 0) { fprintf(stderr, "[FAIL] logits non-NULL in NO_LOGITS\n"); ampk_close(m); free(raw); return 1; }
    if (ampk_prefill(m, toks + 60, 8, &err) != AMPK_OK) { ampk_close(m); free(raw); return 1; }
    const float *lg_res = ampk_logits(m, &vocab);
    uint64_t h_resume = hash_f32_bits(lg_res, vocab);
    uint64_t h_kv_res = ampk_test_model_kv_hash(m);
    if (h_resume != h_prefill || h_kv_res != h_kv_pre) {
        fprintf(stderr, "[FAIL] reset(60)+prefill(8) != prefill(68)\n");
        ampk_close(m); free(raw); return 1;
    }

    /* Verify decode after reset(0) matches initial decode tokens & logits bit-for-bit. */
    for (int i = 0; i < 3; i++) {
        int32_t dt = -1;
        if (ampk_decode(m, &sp, &dt, &err) != AMPK_OK || dt != dec_toks[i]) {
            fprintf(stderr, "[FAIL] post-reset decode %d mismatch (%d vs %d)\n", i, dt, dec_toks[i]);
            ampk_close(m); free(raw); return 1;
        }
    }
    const float *lg_dec2 = ampk_logits(m, &vocab);
    uint64_t h_after_dec2 = hash_f32_bits(lg_dec2, vocab);
    if (h_after_dec2 != h_after_dec) {
        fprintf(stderr, "[FAIL] post-reset logits mismatch\n");
        ampk_close(m); free(raw); return 1;
    }

    uint32_t st_used = ampk_test_model_stack_bytes(m);
    ampk_close(m);
    free(raw);
    printf("[PASS] e2e %s t=%d w=%d hash=%016llx kv=%016llx dec=%d,%d,%d after=%016llx stack=%u\n",
           open_via, threads, wmode, (unsigned long long)h_prefill, (unsigned long long)h_kv_pre,
           dec_toks[0], dec_toks[1], dec_toks[2], (unsigned long long)h_after_dec, st_used);
    return 0;
}

/* ---- Subcommand 4: State machine, poisoning, verify_hash tamper, stream framing negatives ---- */

/* Verify public ampk_open_path force_tier accepts supported tiers and rejects unsupported ones. */
static int check_force_tier_open(const char *good_path, const ampk_open_opts *base_opts) {
    ampk_cpu_features feats = ampk_cpu_detect();
    ampk_err err = {0, NULL};
    static const char *const k_tiers[5] = {"scalar", "neon", "dotprod", "i8mm", "bogus_tier"};
    for (int ti = 0; ti < 5; ti++) {
        ampk_open_opts to = *base_opts;
        to.force_tier = k_tiers[ti];
        const ampk_tier *found = ampk_find_tier(k_tiers[ti]);
        int want_ok = (found != NULL) && ampk_tier_supported(found, feats);
        ampk_model *tm = NULL;
        int rc = ampk_open_path(good_path, &to, &tm, &err);
        if (want_ok) {
            if (rc != AMPK_OK || !tm) {
                fprintf(stderr, "[FAIL] force_tier=%s unexpectedly failed rc=%d\n", k_tiers[ti], rc);
                return 0;
            }
            ampk_close(tm);
        } else {
            if (rc != AMPK_ERR_UNSUPPORTED || tm != NULL) {
                fprintf(stderr, "[FAIL] unsupported force_tier=%s returned rc=%d (want UNSUPPORTED)\n", k_tiers[ti], rc);
                if (tm) ampk_close(tm);
                return 0;
            }
        }
    }
    return 1;
}

static int cmd_state(const char *good_path, const char *nan_path) {
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(good_path, &fsz);
    if (!raw) return 1;
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_err err = {0, NULL};

    if (!check_force_tier_open(good_path, &opts)) { free(raw); return 1; }

    ampk_open_opts to_pin = opts;
    to_pin.threads = 4u;
    to_pin.disable_thread_pinning = 1u;
    ampk_model *mpin = NULL;
    if (ampk_open_path(good_path, &to_pin, &mpin, &err) != AMPK_OK || !mpin) {
        fprintf(stderr, "[FAIL] disable_thread_pinning=1 open failed\n");
        free(raw); return 1;
    }
    int32_t pin_toks[4] = {1, 2, 3, 4};
    if (ampk_prefill(mpin, pin_toks, 4, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] disable_thread_pinning=1 prefill failed\n");
        ampk_close(mpin); free(raw); return 1;
    }
    ampk_close(mpin);

    /* 1-bit flip fails ampk_verify_hash. */
    raw[fsz - 1u] ^= 1u;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    if (ampk_verify_hash(&rd, &err) != AMPK_ERR_FORMAT) { fprintf(stderr, "[FAIL] 1-bit flip passed verify_hash\n"); return 1; }
    raw[fsz - 1u] ^= 1u;

    /* Truncated stream, seekable read_at truncated inside trailing optional section, and oversized stream fail open_reader. */
    ampk_model *m = NULL;
    sc.len = fsz - 1u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] truncated seq stream opened\n"); return 1;
    }
    ampk_reader rd_seek = {seek_read_at, NULL, seq_size, &sc};
    sc.len = fsz - 5u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd_seek, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] seekable read_at truncated trailing optional opened\n"); return 1;
    }
    uint8_t *grown = (uint8_t *)malloc(fsz + 1u);
    memcpy(grown, raw, fsz); grown[fsz] = 0u;
    sc.buf = grown; sc.len = fsz + 1u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] trailing-byte stream opened\n"); free(grown); return 1;
    }
    free(grown);

    /* Non-regular FIFO path must fail immediately without blocking (O_NONBLOCK before fstat). */
    char fifo_path[256];
    snprintf(fifo_path, sizeof(fifo_path), "%s.fifo", good_path);
    unlink(fifo_path);
    if (mkfifo(fifo_path, 0600) != 0) {
        fprintf(stderr, "[FAIL] mkfifo setup failed\n");
        return 1;
    }
    int frc = ampk_open_path(fifo_path, &opts, &m, &err);
    unlink(fifo_path);
    if (frc != AMPK_ERR_FORMAT || m != NULL) { fprintf(stderr, "[FAIL] fifo path did not fail AMPK_ERR_FORMAT\n"); return 1; }

    /* Forcing an unsupported CPU tier ("dotprod" on non-DotProd host, or bogus name) returns AMPK_ERR_UNSUPPORTED. */
    opts.force_tier = "nonexistent_tier";
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED) {
        fprintf(stderr, "[FAIL] bogus force_tier allowed\n"); return 1;
    }
    if (!ampk_cpu_detect().dotprod) {
        opts.force_tier = "dotprod";
        if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED) {
            fprintf(stderr, "[FAIL] force_tier=dotprod allowed without DotProd CPU support\n"); return 1;
        }
    }
    opts.force_tier = NULL;

    /* Unknown backend enum and e==NULL disable_avail_check must return AMPK_ERR_ARG. */
    opts.backend = 99u;
    if (ampk_open_path(good_path, &opts, &m, NULL) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] unknown backend allowed\n"); return 1; }
    opts.backend = AMPK_BACKEND_CPU;
    opts.memory_ceiling = 0u;
    if (ampk_open_path(good_path, &opts, &m, NULL) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] e==NULL disable_avail_check returned wrong code\n"); return 1; }
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    /* AMPK_WEIGHTS_MAP on reader rejected; Metal required rejected. */
    opts.weights = AMPK_WEIGHTS_MAP;
    sc.buf = raw; sc.len = fsz; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] map on reader allowed\n"); return 1; }
    opts.weights = AMPK_WEIGHTS_COPY;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED) { fprintf(stderr, "[FAIL] metal req allowed\n"); return 1; }
    opts.backend = AMPK_BACKEND_CPU;

    /* Valid open: verify EMPTY/NO_LOGITS/arg checks/stubs. */
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_OK) return 1;
    int32_t vocab = 99, tok = 0;
    ampk_sampling sp = {0.0, 0, 1.0, 0.0, 1.0, 1u};
    if (ampk_logits(m, &vocab) != NULL || vocab != 0) return 1;
    if (ampk_sample(m, &sp, &tok, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_decode(m, &sp, &tok, &err) != AMPK_ERR_ARG) return 1;
    int32_t bad_tok = 9999;
    if (ampk_prefill(m, &bad_tok, 1, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_reset(m, 1, &err) != AMPK_ERR_ARG || ampk_reset(m, -1, &err) != AMPK_ERR_ARG) return 1;
    int32_t tk_out[4] = {0, 0, 0, 0}, tk_n = 0;
    if (ampk_tokenize(m, (const uint8_t *)"hi", 2, 0, tk_out, 1, &tk_n, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_tokenize(m, (const uint8_t *)"hi", 2, 0, tk_out, 4, &tk_n, &err) != AMPK_OK ||
        tk_n != 2 || tk_out[0] != 'h' || tk_out[1] != 'i') return 1;
    if (ampk_audio_encode(m, NULL, 0, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_vad_step(m, NULL, NULL, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_vad_reset(m, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_image_embed(m, NULL, 0, 0, 0, 0, NULL, NULL, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    ampk_close(m);

    /* Non-finite injection package: test multi-chunk prefill failing in chunk 2 (committed_pos > 0 preserved!),
     * poisoning model, recovering via reset(keep_pos > 0), and also fresh failure + reset(0). */
    if (ampk_open_path(nan_path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] could not open nan package: %d %s\n", err.code, err.message ? err.message : "");
        return 1;
    }
    int32_t ok_toks[4] = {1, 2, 3, 4};
    if (ampk_prefill(m, ok_toks, 4, &err) != AMPK_OK) { ampk_close(m); return 1; }
    int32_t bad_batch[10] = {1, 2, 3, 4, 5, 6, 7, 8, 0, 1}; /* chunk 1 ok (8 toks), chunk 2 hits NaN at tok 0! */
    if (ampk_prefill(m, bad_batch, 10, &err) != AMPK_ERR_NONFINITE) {
        fprintf(stderr, "[FAIL] multi-chunk NaN prefill did not return AMPK_ERR_NONFINITE (got %d)\n", err.code);
        ampk_close(m); return 1;
    }
    if (ampk_logits(m, &vocab) != NULL || ampk_append(m, 1, &err) != AMPK_ERR_ARG || ampk_sample(m, &sp, &tok, &err) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] model not poisoned after STEP failure\n");
        ampk_close(m); return 1;
    }
    /* committed_pos must still be 4 (so reset(5) fails, reset(4) clears POISONED -> NO_LOGITS!). */
    if (ampk_reset(m, 5, &err) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] committed_pos changed on failed prefill\n"); ampk_close(m); return 1; }
    if (ampk_reset(m, 4, &err) != AMPK_OK) { fprintf(stderr, "[FAIL] reset(4) failed on poisoned model\n"); ampk_close(m); return 1; }
    if (ampk_logits(m, &vocab) != NULL || ampk_append(m, 1, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] post-reset(4) append(1) failed\n"); ampk_close(m); return 1;
    }
    if (ampk_reset(m, 0, &err) != AMPK_OK || ampk_append(m, 1, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] post-reset(0) append(1) failed\n"); ampk_close(m); return 1;
    }
    ampk_close(m);
    free(raw);
    printf("[PASS] state machine: transitions, poisoning, partial-chunk reset(keep_pos) + reset(0) recovery, verify_hash tamper, seek/seq/FIFO framing\n");
    return 0;
}

/* ---- Subcommand 5: Admission ledger, ceiling, double-subtraction, cgroup headroom ---- */

typedef struct { uint64_t val; int valid; } hook_val;
static uint64_t read_hook(void *ctx, int *valid) {
    hook_val *h = (hook_val *)ctx;
    *valid = h->valid;
    return h->val;
}

static int cmd_admission(const char *pkg_path) {
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) return 1;
    if (bi.total_bytes != bi.owned_bytes + bi.measured_bytes || bi.margin_bytes < AMPK_MARGIN_FLOOR) return 1;

    /* disable_avail_check without ceiling must return AMPK_ERR_ARG. */
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 0u;
    ampk_model *m1 = NULL, *m2 = NULL;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_ARG) return 1;

    /* Ceiling 1 byte below B fails with AMPK_ERR_MEMORY; ledger stays 0. */
    opts.memory_ceiling = bi.total_bytes - 1u;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_MEMORY) return 1;
    uint64_t r0 = 1u, rcg0 = 1u;
    ampk_test_ledger_totals(&r0, &rcg0);
    if (r0 != 0u || rcg0 != 0u) return 1;

    /* Injected available just below B + margin(B) fails; exact B + margin(B) succeeds. */
    opts.disable_avail_check = 0u;
    opts.memory_ceiling = 0u;
    hook_val av = {bi.total_bytes + bi.margin_bytes - 1u, 1};
    hook_val cg = {0u, 0};
    ampk_test_set_avail_hook(read_hook, &av);
    ampk_test_set_cgroup_hook(read_hook, &cg);
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_MEMORY) return 1;

    av.val = bi.total_bytes + bi.margin_bytes;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_OK) return 1;
    ampk_test_ledger_totals(&r0, &rcg0);
    if (r0 != bi.total_bytes || rcg0 != bi.cgroup_bytes) { ampk_close(m1); return 1; }

    /* Second open with double-subtraction conservatism: needs 2*B + margin(B), so 2*B + margin(B) - 1 fails! */
    av.val = 2u * bi.total_bytes + bi.margin_bytes - 1u;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_ERR_MEMORY) { ampk_close(m1); return 1; }

    /* Cgroup limit appears between open 1 and open 2 (Section 7.3 step 4): map mode B_cg includes mapped weights! */
    av.val = 1024ull * 1024ull * 1024ull;
    opts.weights = AMPK_WEIGHTS_MAP;
    sc.pos = 0u;
    ampk_budget_info bi_map;
    if (ampk_budget(&rd, &opts, &bi_map, &err) != AMPK_OK) { ampk_close(m1); return 1; }
    uint64_t m_cg = bi_map.cgroup_bytes / 20u;
    if (m_cg < AMPK_MARGIN_FLOOR) m_cg = AMPK_MARGIN_FLOOR;
    cg.valid = 1;
    cg.val = bi.cgroup_bytes + bi_map.cgroup_bytes + m_cg - 1u;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_ERR_MEMORY) { ampk_close(m1); return 1; }
    cg.val = bi.cgroup_bytes + bi_map.cgroup_bytes + m_cg;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_OK) { ampk_close(m1); return 1; }

    ampk_close(m2);
    ampk_close(m1);
    ampk_test_set_avail_hook(NULL, NULL);
    ampk_test_set_cgroup_hook(NULL, NULL);
    ampk_test_ledger_totals(&r0, &rcg0);
    free(raw);
    if (r0 != 0u || rcg0 != 0u) return 1;
#if defined(__linux__)
    /* Regression: mountinfo cgroup2 line straddling a 4096-byte read() boundary and EOF without LF. */
    {
        int pfd[2];
        if (pipe(pfd) != 0) return 1;
        const char *dummy = "22 1 0:21 / /proc rw,nosuid - proc proc rw\n";
        size_t dlen = strlen(dummy);
        size_t written = 0u;
        while (written + dlen <= 4070u) {
            if (write(pfd[1], dummy, dlen) != (ssize_t)dlen) { close(pfd[0]); close(pfd[1]); return 1; }
            written += dlen;
        }
        const char *cg_line = "35 28 0:30 /sub /sys/fs/cgroup/ rw,nosuid - cgroup2 cgroup2 rw";
        if (write(pfd[1], cg_line, strlen(cg_line)) != (ssize_t)strlen(cg_line)) {
            close(pfd[0]); close(pfd[1]); return 1;
        }
        close(pfd[1]);
        char mnt[256] = {0}, root[256] = {0};
        int found = ampk_test_find_cgroup2_mount_fd(pfd[0], mnt, sizeof(mnt), root, sizeof(root));
        close(pfd[0]);
        if (found != 1 || strcmp(mnt, "/sys/fs/cgroup") != 0 || strcmp(root, "/sub") != 0) return 1;
    }
#endif
    printf("[PASS] admission: budget, ceiling, double-subtraction, mid-flight cgroup limit, mapped B_cg, clean ledger\n");
    return 0;
}

/* ---- Subcommand 6: Zero-allocation hot interval + canary ---- */

static int cmd_hot_alloc(const char *pkg_path) {
#ifdef AMPK_HAVE_INTERPOSE
    /* First verify interposer canary catches a real malloc/free pair (opaque function ptr defeats elision)! */
    ampk_interpose_arm(1);
    void *(*volatile do_malloc)(size_t) = malloc;
    void (*volatile do_free)(void *) = free;
    void *canary = do_malloc(32u);
    do_free(canary);
    ampk_interpose_arm(0);
    uint64_t ca = 0u, cm = 0u, ct = 0u;
    if (ampk_interpose_total(&ca, &cm, &ct) < 2u) {
        fprintf(stderr, "[FAIL] alloc interposer canary failed to detect malloc/free\n");
        return 1;
    }

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 4u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) { free(raw); return 1; }
    free(raw);

    /* Measure open-time exact owned bound (Section 7.4): peak anon slab reservation + spawned stacks == owned_bytes! */
    ampk_model *m = NULL;
    ampk_interpose_open_track(1);
    int orc = ampk_open_path(pkg_path, &opts, &m, &err);
    ampk_interpose_open_track(0);
    if (orc != AMPK_OK) return 1;
    uint64_t o_peak = 0u, o_anon = 0u, o_fmap = 0u, o_thr = 0u, o_stk = 0u;
    int o_fprot = 0;
    ampk_interpose_open_stats(&o_peak, &o_anon, &o_fmap, &o_fprot, &o_thr, &o_stk);
    if (o_anon != bi.slab_bytes || o_peak + o_stk != bi.owned_bytes || o_fmap != 0u ||
        o_thr != 3u || o_stk != 3u * bi.worker_stack_bytes) {
        fprintf(stderr, "[FAIL] COPY open-time owned bound mismatch: peak=%llu anon=%llu stk=%llu owned=%llu thr=%llu\n",
                (unsigned long long)o_peak, (unsigned long long)o_anon, (unsigned long long)o_stk,
                (unsigned long long)bi.owned_bytes, (unsigned long long)o_thr);
        ampk_close(m); return 1;
    }

    /* ARM AFTER OPEN RETURNS -> HOT INTERVAL (Section 7.5). */
    ampk_interpose_arm(1);
    int32_t toks[66];
    for (int i = 0; i < 66; i++) toks[i] = i % 256;
    int rc = ampk_prefill(m, toks, 66, &err);
    ampk_sampling sp = {0.8, 32, 0.9, 0.05, 1.1, 42u};
    int32_t dt = -1;
    if (rc == AMPK_OK) rc = ampk_decode(m, &sp, &dt, &err);
    if (rc == AMPK_OK) rc = ampk_decode(m, &sp, &dt, &err);
    const uint8_t *tb = NULL; size_t tl = 0u;
    if (rc == AMPK_OK) rc = ampk_token_bytes(m, dt, &tb, &tl);
    if (rc == AMPK_OK) rc = ampk_reset(m, 32, &err);
    if (rc == AMPK_OK) rc = ampk_append(m, 5, &err);
    if (rc == AMPK_OK) rc = ampk_reset(m, 0, &err);
    if (rc == AMPK_OK) rc = ampk_prefill(m, toks, 8, &err);
    ampk_interpose_arm(0);
    /* DISARMED BEFORE ampk_close. */
    uint64_t a = 0u, mp = 0u, th = 0u;
    uint64_t tot = ampk_interpose_total(&a, &mp, &th);
    ampk_close(m);
    if (rc != AMPK_OK || tot != 0u) {
        fprintf(stderr, "[FAIL] hot-interval allocations detected: rc=%d alloc=%llu map=%llu thread=%llu\n",
                rc, (unsigned long long)a, (unsigned long long)mp, (unsigned long long)th);
        return 1;
    }

    /* Also verify AMPK_WEIGHTS_MAP open-time owned bound + exact read-only file mapping extent! */
    opts.weights = AMPK_WEIGHTS_MAP;
    opts.threads = 2u;
    raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    sc.buf = raw; sc.len = fsz; sc.pos = 0u; sc.declared_len = fsz;
    ampk_budget_info bi_map;
    if (ampk_budget(&rd, &opts, &bi_map, &err) != AMPK_OK) { free(raw); return 1; }
    free(raw);
    ampk_interpose_open_track(1);
    orc = ampk_open_path(pkg_path, &opts, &m, &err);
    ampk_interpose_open_track(0);
    if (orc != AMPK_OK) return 1;
    ampk_interpose_open_stats(&o_peak, &o_anon, &o_fmap, &o_fprot, &o_thr, &o_stk);
    ampk_close(m);
    if (o_anon != bi_map.slab_bytes || o_peak + o_stk != bi_map.owned_bytes ||
        o_fmap != bi_map.mapped_weights_bytes || o_fprot != PROT_READ || o_thr != 1u) {
        fprintf(stderr, "[FAIL] MAP open-time owned bound mismatch: peak=%llu stk=%llu owned=%llu fmap=%llu (want %llu) prot=%d\n",
                (unsigned long long)o_peak, (unsigned long long)o_stk, (unsigned long long)bi_map.owned_bytes,
                (unsigned long long)o_fmap, (unsigned long long)bi_map.mapped_weights_bytes, o_fprot);
        return 1;
    }
    printf("[PASS] hot-interval zero-alloc: exact COPY+MAP owned_bytes (%llu/%llu) + 0 alloc, 0 map, 0 thread-create across 4-thread prefill/decode/sample/reset (canary caught %llu)\n",
           (unsigned long long)bi.owned_bytes, (unsigned long long)bi_map.owned_bytes, (unsigned long long)ca);
    return 0;
#else
    (void)pkg_path;
    fprintf(stderr, "[FAIL] built without AMPK_HAVE_INTERPOSE\n");
    return 1;
#endif
}

/* ---- Subcommand 7: Worker real kernel stack depth & Linux RssAnon+VmSwap memory evidence ---- */

static int read_proc_status_kb(const char *key, uint64_t *out_bytes) {
    FILE *fp = fopen("/proc/self/status", "r");
    if (!fp) return 0;
    char line[256];
    size_t klen = strlen(key);
    int found = 0;
    while (fgets(line, sizeof(line), fp)) {
        if (strncmp(line, key, klen) == 0) {
            unsigned long long v = 0;
            if (sscanf(line + klen, "%llu", &v) == 1) { *out_bytes = (uint64_t)v * 1024u; found = 1; }
            break;
        }
    }
    fclose(fp);
    return found;
}

static int cmd_evidence(const char *pkg_path) {
    uint64_t pre_a = 0u, pre_s = 0u;
    int has_proc = read_proc_status_kb("RssAnon:", &pre_a) && read_proc_status_kb("VmSwap:", &pre_s);
    uint64_t pre_anon = pre_a + pre_s;
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 4u;
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) { free(raw); return 1; }
    free(raw);

    /* Section 7.4: set application byte ceiling equal to exact B with available-memory check disabled. */
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = bi.total_bytes;
    ampk_model *m = NULL;
    if (ampk_open_path(pkg_path, &opts, &m, &err) != AMPK_OK) return 1;
    uint64_t peak_anon = pre_anon;
    int32_t toks[8];
    for (uint32_t done = 0u; done < bi.eff_ctx; done += 8u) {
        uint32_t ch = (bi.eff_ctx - done < 8u) ? (bi.eff_ctx - done) : 8u;
        for (uint32_t i = 0; i < ch; i++) toks[i] = (int32_t)((done + i) % 256u);
        if (ampk_prefill(m, toks, (int32_t)ch, &err) != AMPK_OK) { ampk_close(m); return 1; }
        uint64_t ca = 0u, cs = 0u;
        if (has_proc && read_proc_status_kb("RssAnon:", &ca) && read_proc_status_kb("VmSwap:", &cs)) {
            if (ca + cs > peak_anon) peak_anon = ca + cs;
        }
    }
    uint32_t stack_used = ampk_test_model_stack_bytes(m);
    ampk_close(m);
    /* Deepest real worker kernel frame (attn_worker) must stay strictly below startup touch depth (16 KiB)! */
    if (stack_used == 0u || stack_used >= AMPK_STACK_TOUCH_BYTES) {
        fprintf(stderr, "[FAIL] deepest worker kernel stack %u outside (0, %u)\n", stack_used, AMPK_STACK_TOUCH_BYTES);
        return 1;
    }
    if (!has_proc) {
        printf("[SKIP] Linux RssAnon+VmSwap evidence: /proc/self/status unavailable (worker kernel stack=%u B < touched=%u B)\n",
               stack_used, AMPK_STACK_TOUCH_BYTES);
        return 0;
    }
    uint64_t delta = (peak_anon > pre_anon) ? (peak_anon - pre_anon) : 0u;
    printf("[PASS] stack-and-memory evidence: worker_kernel_stack=%u B < touched=%u B (budget=%llu B); full eff_ctx=%u ceiling=B Linux RssAnon+VmSwap delta=%llu B vs B=%llu B\n",
           stack_used, AMPK_STACK_TOUCH_BYTES, (unsigned long long)bi.worker_stack_bytes, bi.eff_ctx,
           (unsigned long long)delta, (unsigned long long)bi.total_bytes);
    return 0;
}

/* ---- Subcommand 8: Direct negative checks (bad-tok, bad-meta-tail, norm-ovf, gelu-ovf) ---- */

static int cmd_negatives(const char *bad_tok_p, const char *bad_tail_p, const char *norm_ovf_p, const char *gelu_ovf_p,
                         const char *wkey_tail_p) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    if (ampk_open_path(bad_tok_p, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] arch/tokenizer-family mismatch opened (rc=%d)\n", err.code); return 1;
    }
    if (ampk_open_path(bad_tail_p, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] invalid META variable tail opened (rc=%d)\n", err.code); return 1;
    }
    if (wkey_tail_p && (ampk_open_path(wkey_tail_p, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL)) {
        fprintf(stderr, "[FAIL] text package with a Whisper META tail key opened (rc=%d)\n", err.code); return 1;
    }
    if (ampk_open_path(norm_ovf_p, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] norm_ovf fixture open failed: %d %s\n", err.code, err.message ? err.message : ""); return 1;
    }
    if (ampk_append(m, 0, &err) != AMPK_ERR_NONFINITE) {
        fprintf(stderr, "[FAIL] RMSNORM overflow to +inf did not fail AMPK_ERR_NONFINITE (got %d)\n", err.code);
        ampk_close(m); return 1;
    }
    ampk_close(m);
    if (ampk_open_path(gelu_ovf_p, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] gelu_ovf fixture open failed: %d %s\n", err.code, err.message ? err.message : ""); return 1;
    }
    if (ampk_append(m, 0, &err) != AMPK_ERR_NONFINITE) {
        fprintf(stderr, "[FAIL] GELU tanh cube overflow did not fail AMPK_ERR_NONFINITE (got %d)\n", err.code);
        ampk_close(m); return 1;
    }
    ampk_close(m);
    printf("[PASS] runtime negatives: arch/tok mismatch, META tail token>=vocab%s, RMSNORM +inf overflow, GELU tanh cube overflow rejected\n",
           wkey_tail_p ? ", Whisper tail key in a text package" : "");
    return 0;
}

/* ---- Subcommand 9: FFI handle-table ABA, atomic prefill, error state & concurrent-close race stress ---- */

extern int32_t ampk_ffi_open(const char *path, uint32_t wmode, uint32_t max_ctx, uint32_t threads,
                             uint64_t ceil, uint32_t no_avail);
extern int32_t ampk_ffi_close(int32_t h);
extern int32_t ampk_ffi_prefill_hex(int32_t h, const char *hex, int32_t cnt);
extern int32_t ampk_ffi_append(int32_t h, int32_t tok);
extern int32_t ampk_ffi_sample_bits(int32_t h, uint32_t tb, int32_t top_k, uint32_t tpb, uint32_t mpb,
                                    uint32_t rpb, uint32_t slo, uint32_t shi);
extern int32_t ampk_ffi_decode_bits(int32_t h, uint32_t tb, int32_t top_k, uint32_t tpb, uint32_t mpb,
                                    uint32_t rpb, uint32_t slo, uint32_t shi);
extern int32_t ampk_ffi_reset(int32_t h, int32_t keep_pos);
extern int32_t ampk_ffi_vocab(int32_t h);
extern int64_t ampk_ffi_logit_bits(int32_t h, int32_t idx);
extern int32_t ampk_ffi_token_len(int32_t h, int32_t tok);
extern int32_t ampk_ffi_token_byte(int32_t h, int32_t tok, int32_t idx);
extern int32_t ampk_ffi_last_err(void);
extern int32_t ampk_ffi_last_err_len(void);
extern int32_t ampk_ffi_last_err_byte(int32_t idx);

typedef struct { int32_t h; _Atomic int go; _Atomic int done; } ffi_race_ctx;

static void *ffi_race_closer(void *arg) {
    ffi_race_ctx *c = (ffi_race_ctx *)arg;
    while (!atomic_load(&c->go)) {}
    while (!atomic_load(&c->done)) {
        if (ampk_ffi_close(c->h) == 0) break;
    }
    return NULL;
}

static int cmd_ffi(const char *path) {
    if (ampk_ffi_open(NULL, 0u, 0u, 1u, 0u, 1u) >= 0 || ampk_ffi_last_err() == 0 || ampk_ffi_last_err_len() <= 0) {
        fprintf(stderr, "[FAIL] ffi NULL path did not set error\n"); return 1;
    }
    if (ampk_ffi_append(0, 1) >= 0 || ampk_ffi_close(0) >= 0 || ampk_ffi_logit_bits(0, 0) >= 0) {
        fprintf(stderr, "[FAIL] ffi handle 0 accepted\n"); return 1;
    }
    /* sNaN in ampk_ffi_sample_bits must NOT touch MXCSR/FPCR before ampk_fenv_call! */
    uint64_t fc0 = 0u, fs0 = 0u, fc1 = 0u, fs1 = 0u;
    ampk_fenv_read(&fc0, &fs0);
    if (ampk_ffi_sample_bits(0, 0x7f800001u, 0, 0x3f800000u, 0u, 0x3f800000u, 1u, 0u) >= 0) {
        fprintf(stderr, "[FAIL] ffi sNaN handle 0 accepted\n"); return 1;
    }
    ampk_fenv_read(&fc1, &fs1);
    if (fc0 != fc1 || fs0 != fs1) {
        fprintf(stderr, "[FAIL] ffi sample_bits sNaN mutated FP env (%llx/%llx -> %llx/%llx)\n",
                (unsigned long long)fc0, (unsigned long long)fs0, (unsigned long long)fc1, (unsigned long long)fs1);
        return 1;
    }
    int32_t h1 = ampk_ffi_open(path, 0u, 0u, 2u, 256ull * 1024ull * 1024ull, 1u);
    if (h1 <= 0) { fprintf(stderr, "[FAIL] ffi open1 failed (%d)\n", h1); return 1; }
    /* Atomic prefill rejection: bad 2nd token, short hex, overlong hex must not commit partial state. */
    if (ampk_ffi_prefill_hex(h1, "000000037fffffff", 2) >= 0 ||
        ampk_ffi_prefill_hex(h1, "0000", 1) >= 0 ||
        ampk_ffi_prefill_hex(h1, "00000003deadbeef00", 2) >= 0 ||
        ampk_ffi_vocab(h1) != 0) {
        fprintf(stderr, "[FAIL] ffi atomic prefill committed partial state\n"); return 1;
    }
    if (ampk_ffi_prefill_hex(h1, "0000000300000007", 2) != 0 || ampk_ffi_vocab(h1) <= 0 || ampk_ffi_logit_bits(h1, 0) < 0) {
        fprintf(stderr, "[FAIL] ffi good prefill failed\n"); return 1;
    }
    if (ampk_ffi_token_len(h1, 3) <= 0 || ampk_ffi_token_byte(h1, 3, 0) < 0 || ampk_ffi_token_len(h1, -1) >= 0) {
        fprintf(stderr, "[FAIL] ffi token lookup check failed\n"); return 1;
    }
    if (ampk_ffi_last_err() == 0) { fprintf(stderr, "[FAIL] ffi token_len(-1) did not record error\n"); return 1; }
    int32_t st = ampk_ffi_sample_bits(h1, 0x3f4ccccdu, 40, 0x3f666666u, 0x3d4ccccdu, 0x3f8ccccdu, 1u, 0u);
    int32_t dt = ampk_ffi_decode_bits(h1, 0x3f4ccccdu, 40, 0x3f666666u, 0x3d4ccccdu, 0x3f8ccccdu, 1u, 0u);
    if (st < 0 || dt != st || ampk_ffi_last_err() != 0) {
        fprintf(stderr, "[FAIL] ffi sample_bits/decode_bits mismatch (%d vs %d)\n", st, dt); return 1;
    }
    /* ABA test: close h1, open h2 (reuses slot 0 with bumped gen), stale h1 must fail append & close! */
    if (ampk_ffi_close(h1) != 0) { fprintf(stderr, "[FAIL] ffi close h1 failed\n"); return 1; }
    int32_t h2 = ampk_ffi_open(path, 0u, 0u, 2u, 256ull * 1024ull * 1024ull, 1u);
    if (h2 <= 0 || h2 == h1) { fprintf(stderr, "[FAIL] ffi ABA generation did not advance (%d vs %d)\n", h1, h2); return 1; }
    if (ampk_ffi_append(h1, 1) >= 0 || ampk_ffi_close(h1) >= 0 || ampk_ffi_reset(h1, 0) >= 0) {
        fprintf(stderr, "[FAIL] ffi stale ABA handle succeeded on h2!\n"); return 1;
    }
    if (ampk_ffi_append(h2, 1) != 0 || ampk_ffi_close(h2) != 0) {
        fprintf(stderr, "[FAIL] ffi h2 damaged by stale h1\n"); return 1;
    }
    /* Concurrent close vs append stress (24 rounds): zero UAF / SIGSEGV. */
    for (int r = 0; r < 24; r++) {
        int32_t hr = ampk_ffi_open(path, 0u, 0u, 1u, 256ull * 1024ull * 1024ull, 1u);
        if (hr <= 0) { fprintf(stderr, "[FAIL] ffi race open %d failed\n", r); return 1; }
        ffi_race_ctx rc;
        rc.h = hr;
        atomic_init(&rc.go, 0);
        atomic_init(&rc.done, 0);
        pthread_t th;
        if (pthread_create(&th, NULL, ffi_race_closer, &rc) != 0) return 1;
        atomic_store(&rc.go, 1);
        for (int k = 0; k < 4; k++) {
            if (ampk_ffi_append(hr, k + 1) < 0) break;
        }
        atomic_store(&rc.done, 1);
        pthread_join(th, NULL);
        (void)ampk_ffi_close(hr);
    }
    /* Single-transaction >1024-token prefill test when model supports eff_ctx >= 1025 (optional 2nd arg). */
    printf("[PASS] ffi handle-table: generation ABA, atomic prefill, sNaN FP-env clean, error clearing, and 24-round concurrent close/append stress passed\n");
    return 0;
}

static int cmd_ffi_long(const char *path) {
    int32_t h = ampk_ffi_open(path, 0u, 0u, 2u, 256ull * 1024ull * 1024ull, 1u);
    if (h <= 0) { fprintf(stderr, "[FAIL] ffi-long open failed (%d)\n", h); return 1; }
    /* Build 1025-token hex string (crosses former 1024-chunk boundary!) with bad final token -> atomic 0 commit! */
    char *hex = (char *)malloc(1025u * 8u + 1u);
    if (!hex) { ampk_ffi_close(h); return 1; }
    for (int i = 0; i < 1025; i++) snprintf(hex + i * 8, 9u, "%08x", (unsigned)((i * 13 + 1) % 256));
    memcpy(hex + 1024 * 8, "7fffffff", 8u);
    hex[1025 * 8] = '\0';
    if (ampk_ffi_prefill_hex(h, hex, 1025) >= 0 || ampk_ffi_vocab(h) != 0) {
        fprintf(stderr, "[FAIL] ffi-long bad 1025th token committed partial state\n");
        free(hex); ampk_ffi_close(h); return 1;
    }
    /* Fix 1025th token and prefill all 1025 tokens in ONE single-transaction ampk_prefill_iter! */
    memcpy(hex + 1024 * 8, "00000005", 8u);
    if (ampk_ffi_prefill_hex(h, hex, 1025) != 0 || ampk_ffi_vocab(h) <= 0) {
        fprintf(stderr, "[FAIL] ffi-long 1025-token prefill failed (%d)\n", ampk_ffi_last_err());
        free(hex); ampk_ffi_close(h); return 1;
    }
    int64_t l0 = ampk_ffi_logit_bits(h, 0);
    /* Verify reset(0) + two-part prefill(1024) + append(1) produces identical logit[0]! */
    if (ampk_ffi_reset(h, 0) != 0) { free(hex); ampk_ffi_close(h); return 1; }
    hex[1024 * 8] = '\0';
    if (ampk_ffi_prefill_hex(h, hex, 1024) != 0 || ampk_ffi_append(h, 5) != 0) {
        fprintf(stderr, "[FAIL] ffi-long 1024+1 comparison failed\n");
        free(hex); ampk_ffi_close(h); return 1;
    }
    int64_t l1 = ampk_ffi_logit_bits(h, 0);
    free(hex);
    ampk_ffi_close(h);
    if (l0 < 0 || l0 != l1) {
        fprintf(stderr, "[FAIL] ffi-long 1025-token logit mismatch (%lld vs %lld)\n", (long long)l0, (long long)l1);
        return 1;
    }
    printf("[PASS] ffi-long: single-transaction 1025-token prefill atomic + bit-exact with 1024+1 (logit0=%08llx)\n",
           (unsigned long long)l0);
    return 0;
}

static int cmd_w2_checks(const char *q4k_emb_path, const char *q6k_emb_path,
                         const char *pad_l0_path, const char *pad_l2_path) {
    /* 1. Layout-2 non-multiple-of-8 padding-row parity (rows = 1..17, poisoned pad lanes, m=1,3). */
    uint32_t rng = 0xCAFEBABEu;
    const uint32_t rcs[6] = {1, 3, 7, 9, 13, 17};
    float x[3][3u * 32u];
    uint8_t a8[3][3u * AMPK_A8_32_BYTES];
    const uint8_t *ap[3] = {a8[0], a8[1], a8[2]};
    for (int t = 0; t < 3; t++) {
        for (uint32_t j = 0; j < 96u; j++) {
            rng = rng * 1664525u + 1013904223u;
            x[t][j] = ((float)((int32_t)(rng >> 16) - 32768)) * 0.001f;
        }
        if (ampk_quant_a8_32_scalar(x[t], 96u, a8[t]) != AMPK_OK) return 1;
    }
    for (size_t ri = 0; ri < 6u; ri++) {
        uint32_t rows = rcs[ri], nb = 3u, nrg = (rows + 7u) / 8u;
        uint8_t w0[24u * 3u * AMPK_Q4_0_BYTES], wq[3u * 3u * 128u], ws[3u * 3u * 16u];
        memset(wq, 0xA5, sizeof(wq)); memset(ws, 0x3C, sizeof(ws));
        for (uint32_t r = 0; r < rows; r++) {
            for (uint32_t b = 0; b < nb; b++) {
                uint8_t *blk = w0 + (r * nb + b) * AMPK_Q4_0_BYTES;
                rng = rng * 1664525u + 1013904223u;
                uint16_t h = ampk_f32_to_f16(((float)(rng & 255u) - 128.0f) * 0.02f);
                ampk_store_u16(blk, h);
                uint32_t rg = r / 8u, ln = r % 8u;
                ampk_store_u16(ws + ((rg * nb + b) * 8u + ln) * 2u, h);
                for (uint32_t i = 0; i < 16u; i++) {
                    rng = rng * 1664525u + 1013904223u;
                    uint8_t v = (uint8_t)(rng >> 24);
                    blk[2u + i] = v;
                    wq[(rg * nb + b) * 128u + ((i / 8u) * 8u + ln) * 8u + (i % 8u)] = (uint8_t)(v ^ 0x88u);
                }
            }
        }
        for (uint32_t rg = 0; rg < nrg; rg++) {
            float y[24];
            ampk_dot_q4_0_l2_a8_32_scalar(wq + rg * nb * 128u, ws + rg * nb * 16u, ap, 3u, nb, y);
            for (uint32_t t = 0; t < 3u; t++) {
                for (uint32_t l = 0; l < 8u && rg * 8u + l < rows; l++) {
                    float ref = ampk_dot_q4_0_a8_32_scalar(w0 + (rg * 8u + l) * nb * AMPK_Q4_0_BYTES, a8[t], nb);
                    if (ampk_f32_bits(y[t * 8u + l]) != ampk_f32_bits(ref)) {
                        fprintf(stderr, "[FAIL] layout2 pad mismatch rows=%u r=%u t=%u\n", rows, rg * 8u + l, t);
                        return 1;
                    }
                }
            }
        }
    }
    /* 2. Golden GGML Q4_K & Q6_K EMBED dequantization oracle via 2-op EMBED -> F32 identity LOGITS packages. */
    ampk_open_opts opts; memset(&opts, 0, sizeof(opts));
    opts.threads = 2u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_err err = {0, NULL};
    ampk_model *m4 = NULL, *m6 = NULL, *mp0 = NULL, *mp2 = NULL;
    int32_t tok0 = 0;
    if (ampk_open_path(q4k_emb_path, &opts, &m4, &err) != AMPK_OK || ampk_prefill(m4, &tok0, 1, &err) != AMPK_OK) return 1;
    int32_t v4 = 0; const float *lg4 = ampk_logits(m4, &v4);
    static const float q4_sc[8] = {1, 2, 3, 4, 21, 38, 55, 24};
    static const float q4_mn[8] = {5, 6, 7, 8, 33, 50, 19, 36};
    for (int i = 0; i < 8; i++) {
        for (int j = 0; j < 32; j++) {
            float want = (j == 0) ? (q4_sc[i] * (float)(i + 1) - 0.5f * q4_mn[i]) : (-0.5f * q4_mn[i]);
            if (ampk_f32_bits(lg4[32 * i + j]) != ampk_f32_bits(want)) {
                fprintf(stderr, "[FAIL] Q4_K EMBED oracle idx=%d got=%g want=%g\n", 32 * i + j, lg4[32 * i + j], want);
                ampk_close(m4); return 1;
            }
        }
    }
    ampk_close(m4);
    if (ampk_open_path(q6k_emb_path, &opts, &m6, &err) != AMPK_OK || ampk_prefill(m6, &tok0, 1, &err) != AMPK_OK) return 1;
    int32_t v6 = 0; const float *lg6 = ampk_logits(m6, &v6);
    float want6[256]; memset(want6, 0, sizeof(want6));
    static const int q6_pos[16] = {0, 16, 32, 48, 64, 80, 96, 112, 129, 145, 161, 177, 193, 209, 225, 241};
    static const float q6_val[16] = {-31, -42, -42, -24, 15, 54, 140, 192, -63, -130, -242, -360, 351, 238, 180, 256};
    for (int k = 0; k < 16; k++) want6[q6_pos[k]] = q6_val[k];
    for (int i = 0; i < 256; i++) {
        if (ampk_f32_bits(lg6[i]) != ampk_f32_bits(want6[i])) {
            fprintf(stderr, "[FAIL] Q6_K EMBED oracle idx=%d got=%g want=%g\n", i, lg6[i], want6[i]);
            ampk_close(m6); return 1;
        }
    }
    ampk_close(m6);
    /* 3. Non-multiple-of-8 vocab=261 (261%8=5 -> 3 padding rows) Layout-2 LOGITS vs Layout-0 E2E bit-exact parity. */
    int32_t ptoks[5] = {1, 7, 13, 255, 260};
    if (ampk_open_path(pad_l0_path, &opts, &mp0, &err) != AMPK_OK || ampk_prefill(mp0, ptoks, 5, &err) != AMPK_OK) return 1;
    if (ampk_open_path(pad_l2_path, &opts, &mp2, &err) != AMPK_OK || ampk_prefill(mp2, ptoks, 5, &err) != AMPK_OK) return 1;
    int32_t vp0 = 0, vp2 = 0;
    const float *lp0 = ampk_logits(mp0, &vp0), *lp2 = ampk_logits(mp2, &vp2);
    if (vp0 != 261 || vp2 != 261) { fprintf(stderr, "[FAIL] pad vocab mismatch\n"); return 1; }
    for (int i = 0; i < 261; i++) {
        if (ampk_f32_bits(lp0[i]) != ampk_f32_bits(lp2[i])) {
            fprintf(stderr, "[FAIL] vocab=261 L2!=L0 at %d\n", i);
            ampk_close(mp0); ampk_close(mp2); return 1;
        }
    }
    ampk_close(mp0); ampk_close(mp2);
    printf("[PASS] w2-checks: Layout-2 padding rows (1..17 & vocab=261 E2E) + golden GGML Q4_K/Q6_K L3 EMBED dequant exact\n");
    return 0;
}

/* IEEE-754 binary64 finiteness predicate without libm. */
static int f64_is_finite(double x) {
    uint64_t u = 0u;
    memcpy(&u, &x, sizeof(u));
    return (u & 0x7ff0000000000000ull) != 0x7ff0000000000000ull;
}

/* Paired F16 vs Q8_0 KV smoke comparison: verifies Q8_0 KV shrinks Region 3 KV bytes and produces
 * finite, non-zero, closely aligned logits (real-model Section 8.3 PPL/top-1 gate runs on real weights). */
static int cmd_kv_pair(const char *f16_path, const char *q8_path) {
    ampk_open_opts opts; memset(&opts, 0, sizeof(opts));
    opts.threads = 2u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_err err = {0, NULL};
    ampk_model *m16 = NULL, *m8 = NULL;
    if (ampk_open_path(f16_path, &opts, &m16, &err) != AMPK_OK) return 1;
    if (ampk_open_path(q8_path, &opts, &m8, &err) != AMPK_OK) { ampk_close(m16); return 1; }
    int32_t toks[68];
    for (int i = 0; i < 68; i++) toks[i] = (i * 13 + 5) % 256;
    if (ampk_prefill(m16, toks, 68, &err) != AMPK_OK || ampk_prefill(m8, toks, 68, &err) != AMPK_OK) {
        ampk_close(m16); ampk_close(m8); return 1;
    }
    int32_t v16 = 0, v8 = 0;
    const float *l16 = ampk_logits(m16, &v16), *l8 = ampk_logits(m8, &v8);
    if (!l16 || !l8 || v16 != v8 || v16 <= 0) { ampk_close(m16); ampk_close(m8); return 1; }
    double dot = 0.0, n16 = 0.0, n8 = 0.0, maxd = 0.0;
    int all_fin = 1, arg16 = 0, arg8 = 0;
    for (int32_t i = 0; i < v16; i++) {
        double a = (double)l16[i], b = (double)l8[i];
        if (!f64_is_finite(a) || !f64_is_finite(b)) { all_fin = 0; break; }
        double d = a > b ? (a - b) : (b - a);
        dot += a * b; n16 += a * a; n8 += b * b;
        if (d > maxd) maxd = d;
        if (a > (double)l16[arg16]) arg16 = i;
        if (b > (double)l8[arg8]) arg8 = i;
    }
    int ok_mem = (m8->lay.r3_size < m16->lay.r3_size);
    int ok_cos = all_fin && f64_is_finite(dot) && f64_is_finite(n16) && f64_is_finite(n8)
                 && n16 > 0.0 && n8 > 0.0 && dot > 0.0 && (dot * dot) >= 0.9801 * n16 * n8;
    uint64_t r3_16 = m16->lay.r3_size, r3_8 = m8->lay.r3_size;
    ampk_close(m16); ampk_close(m8);
    if (!ok_mem || !ok_cos) {
        fprintf(stderr, "[FAIL] kv-pair r3_f16=%llu r3_q8=%llu fin=%d dot=%.6f maxd=%.6f\n",
                (unsigned long long)r3_16, (unsigned long long)r3_8, all_fin, dot, maxd);
        return 1;
    }
    double cos2 = (dot * dot) / (n16 * n8);
    printf("[PASS] kv-pair F16 vs Q8_0 smoke: kv_bytes %llu -> %llu (saved %llu B), cos^2=%.6f max_diff=%.6f argmax=%d/%d\n",
           (unsigned long long)r3_16, (unsigned long long)r3_8,
           (unsigned long long)(r3_16 - r3_8), cos2, maxd, arg16, arg8);
    return 0;
}

/* Open a packed AMPK model and run ampk_tokenize on text with flags; prints distinct open_ok/tok_rc
 * so decode-only negatives can assert open succeeded and ampk_tokenize returned AMPK_ERR_UNSUPPORTED. */
static int cmd_tok_open(const char *path, const char *text, int flags) {
    ampk_open_opts opts; memset(&opts, 0, sizeof(opts));
    opts.threads = 1u; opts.disable_avail_check = 1u; opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_err err = {0, NULL};
    ampk_model *m = NULL;
    if (ampk_open_path(path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] tok-open open_ok=0 msg=%s\n", err.message ? err.message : "");
        return 2;
    }
    int32_t out[256], n = 0;
    int rc = ampk_tokenize(m, (const uint8_t *)text, strlen(text), (uint32_t)flags, out, 256, &n, &err);
    ampk_close(m);
    if (rc != AMPK_OK) {
        printf("open_ok=1 tok_rc=%d\n", rc);
        return 1;
    }
    printf("[PASS] tok-open open_ok=1 tok_rc=0 ids=");
    for (int32_t i = 0; i < n; i++) printf("%s%d", i ? "," : "", out[i]);
    printf("\n");
    return 0;
}

typedef struct {
    _Atomic uint64_t total_count;
    _Atomic uint64_t calls;
    uint32_t expected_total;
} pool_huge_ctx;

static int pool_huge_task_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_huge_ctx *hc = (pool_huge_ctx *)ctx;
    if (atomic_fetch_add_explicit(&hc->calls, 1u, memory_order_relaxed) > 2000u) return AMPK_ERR_ARG;
    if (end < begin || end > hc->expected_total) return AMPK_ERR_ARG;
    atomic_fetch_add_explicit(&hc->total_count, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

static int pool_noop_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    _Atomic uint64_t *acc = (_Atomic uint64_t *)ctx;
    if (acc) atomic_fetch_add_explicit(acc, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

typedef struct {
    _Atomic uint32_t seen[64];
    uint32_t total;
    uint32_t fail_item;
} pool_exact_ctx;

static int pool_exact_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_exact_ctx *ec = (pool_exact_ctx *)ctx;
    if (end < begin || end > ec->total) return AMPK_ERR_ARG;
    for (uint32_t i = begin; i < end; i++) {
        if (i == ec->fail_item) return AMPK_ERR_NONFINITE;
        atomic_fetch_add_explicit(&ec->seen[i], 1u, memory_order_relaxed);
    }
    return AMPK_OK;
}

/* Regression checks for ampk_pool.c: 64-bit dynamic cursor (no u32 wrap near UINT32_MAX),
 * minimum stack size / alignment / NULL fn validation, idempotent destroy, and post-destroy run. */
static int cmd_pool_audit(void) {
    size_t sz = ampk_pool_struct_bytes(8u);
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, sz + 64u) != 0 || !mem) return 1;
    if (ampk_pool_init((uint8_t *)mem + 8u, 2u, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: misaligned mem accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_init(mem, 2u, 16384u, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: undersized stack accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: NULL fn accepted\n");
        free(mem);
        return 1;
    }
    static const uint32_t nts[3] = {2u, 4u, 8u};
    static const uint32_t totals[3] = {0xFFFFFFFFu, 0xFFFFFFFEu, 0xFFFFFF01u};
    for (size_t ni = 0u; ni < 3u; ni++) {
        uint32_t nt = nts[ni];
        if (ampk_pool_init(mem, nt, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_OK) {
            fprintf(stderr, "[FAIL] pool-audit: init nt=%u failed\n", nt);
            free(mem);
            return 1;
        }
        if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG ||
            ampk_pool_run_dyn(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
            fprintf(stderr, "[FAIL] pool-audit: NULL fn on active pool accepted\n");
            ampk_pool_destroy(mem);
            free(mem);
            return 1;
        }
        for (size_t ti = 0u; ti < 3u; ti++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_huge_ctx hc = {0u, 0u, totals[ti]};
                int rc = dyn ? ampk_pool_run_dyn(mem, totals[ti], pool_huge_task_fn, &hc)
                             : ampk_pool_run(mem, totals[ti], pool_huge_task_fn, &hc);
                uint64_t got = atomic_load_explicit(&hc.total_count, memory_order_relaxed);
                if (rc != AMPK_OK || got != (uint64_t)totals[ti]) {
                    fprintf(stderr, "[FAIL] pool-audit: dyn=%d nt=%u total=0x%X rc=%d got=%llu\n",
                            dyn, nt, totals[ti], rc, (unsigned long long)got);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        static const uint32_t smalls[6] = {1u, 2u, 3u, 5u, 9u, 37u};
        for (size_t si = 0u; si < 6u; si++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_exact_ctx ec;
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = UINT32_MAX;
                int rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                             : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_OK) {
                    fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
                for (uint32_t k = 0u; k < ec.total; k++) {
                    if (atomic_load_explicit(&ec.seen[k], memory_order_relaxed) != 1u) {
                        fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u slot=%u\n", dyn, nt, ec.total, k);
                        ampk_pool_destroy(mem);
                        free(mem);
                        return 1;
                    }
                }
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = ec.total - 1u;
                rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                         : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_ERR_NONFINITE) {
                    fprintf(stderr, "[FAIL] pool-audit: err prop dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        ampk_pool_destroy(mem);
        ampk_pool_destroy(mem);
        _Atomic uint64_t post = 0u;
        if (ampk_pool_run(mem, 37u, pool_noop_fn, &post) != AMPK_OK ||
            atomic_load_explicit(&post, memory_order_relaxed) != 37u) {
            fprintf(stderr, "[FAIL] pool-audit: post-destroy fallback failed\n");
            free(mem);
            return 1;
        }
    }
    free(mem);
    printf("[PASS] pool-audit: u64 cursor, stack/align/fn guards, idempotent destroy\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    if (strcmp(argv[1], "pool-audit") == 0) return cmd_pool_audit();
    if (strcmp(argv[1], "sample") == 0 && argc == 3) return cmd_sample(argv[2]);
    if (strcmp(argv[1], "layout1") == 0) return cmd_layout1();
    if (strcmp(argv[1], "e2e") == 0 && argc == 6) return cmd_e2e(argv[2], atoi(argv[3]), atoi(argv[4]), argv[5]);
    if (strcmp(argv[1], "state") == 0 && argc == 4) return cmd_state(argv[2], argv[3]);
    if (strcmp(argv[1], "admission") == 0 && argc == 3) return cmd_admission(argv[2]);
    if (strcmp(argv[1], "hot-alloc") == 0 && argc == 3) return cmd_hot_alloc(argv[2]);
    if (strcmp(argv[1], "evidence") == 0 && argc == 3) return cmd_evidence(argv[2]);
    if (strcmp(argv[1], "negatives") == 0 && (argc == 6 || argc == 7)) {
        return cmd_negatives(argv[2], argv[3], argv[4], argv[5], argc == 7 ? argv[6] : NULL);
    }
    if (strcmp(argv[1], "ffi") == 0 && argc == 3) return cmd_ffi(argv[2]);
    if (strcmp(argv[1], "ffi-long") == 0 && argc == 3) return cmd_ffi_long(argv[2]);
    if (strcmp(argv[1], "w2-checks") == 0 && argc == 6) return cmd_w2_checks(argv[2], argv[3], argv[4], argv[5]);
    if (strcmp(argv[1], "kv-pair") == 0 && argc == 4) return cmd_kv_pair(argv[2], argv[3]);
    if (strcmp(argv[1], "tok-open") == 0 && argc == 5) return cmd_tok_open(argv[2], argv[3], atoi(argv[4]));
    return 2;
}
