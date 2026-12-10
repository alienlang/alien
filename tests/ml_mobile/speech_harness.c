/* Wave 5 speech (Whisper + Silero VAD v5) differential, E2E, negative, and AArch64 test harness
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2, 9.3 and 10.2).
 * Built hosted (Clang/GCC/UBSan/ASan + optional alloc_interpose) and freestanding on AArch64
 * (-DAMPK_SPEECH_A64_FREESTANDING with nolibc_start.c under qemu-aarch64). */
#ifndef AMPK_SPEECH_A64_FREESTANDING
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#endif

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#ifdef AMPK_SPEECH_A64_FREESTANDING
#include "harness_io.h"
#endif

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

/* Deterministic PCM generator shared by hosted, AArch64, and Wasm E2E tests. */
static void fill_det_pcm(float *dst, uint32_t n, uint32_t seed) {
    uint32_t s = seed;
    for (uint32_t i = 0u; i < n; i++) {
        s = s * 1664525u + 1013904223u;
        int32_t v = (int32_t)((s >> 16) & 1023u) - 512;
        dst[i] = (float)v * 0.00125f;
    }
}

static uint64_t hash_bytes(const void *p, size_t n) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)p, n);
    return ampk_xxh64_final(&st);
}

static uint64_t hash_f32s(const float *p, uint32_t n) {
    return hash_bytes(p, (size_t)n * 4u);
}

static uint32_t whisper_mask_bytes(const ampk_model *m) {
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    return (vocab + 7u) / 8u;
}

static uint64_t whisper_mask_hash(const ampk_model *m) {
    const uint8_t *mk = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    return mk ? hash_bytes(mk, whisper_mask_bytes(m)) : 0u;
}

/* Build standard Whisper header tokens for synthetic models: [sot] (en) or [sot, lang0, transcribe] (multi). */
static int build_whisper_hdr(const ampk_model *m, int use_prev, int use_nots, int32_t *out) {
    int k = 0;
    if (use_prev) {
        out[k++] = (int32_t)m->wm.prev;
        out[k++] = 1;
        out[k++] = 2;
    }
    out[k++] = (int32_t)m->wm.sot;
    if (m->wm.multilingual) {
        out[k++] = (int32_t)m->wm.langs[0];
        out[k++] = (int32_t)m->wm.transcribe;
    }
    if (use_nots) out[k++] = (int32_t)m->wm.nots;
    return k;
}

#ifndef AMPK_SPEECH_A64_FREESTANDING

static uint64_t fnv_u32(uint64_t h, uint32_t u) {
    return (h ^ (uint64_t)u) * 1099511628211ull;
}

static uint64_t fnv_f32s(const float *p, uint32_t n) {
    uint64_t h = 14695981039346656037ull;
    for (uint32_t i = 0u; i < n; i++) h = fnv_u32(h, ampk_f32_bits(p[i]));
    return h;
}

static uint64_t whisper_enc_kv_hash(const ampk_model *m) {
    const uint8_t *ekv = m->role_ptr[AMPK_ROLE_ENCODER_KV];
    return (ekv && m->role_size[AMPK_ROLE_ENCODER_KV] > 0u)
               ? hash_bytes(ekv, (size_t)m->role_size[AMPK_ROLE_ENCODER_KV])
               : 0u;
}

/* ---- Minimal in-memory ampk_model builder for single-op differential testing ---- */

typedef struct {
    ampk_model m;
    uint8_t meta[256];
    uint8_t tensors[16 + 8 * 64];
    uint8_t plan[16 + 16 + 16 * 32 + 64];
    uint8_t memplan[16 + 8 * 32];
    uint8_t r2[256 * 1024];
    uint8_t r4[128 * 1024];
    uint8_t weights[256 * 1024];
    uint32_t n_ten;
    uint32_t n_buf;
    uint32_t n_view;
    uint64_t r2_cur;
    uint64_t w_cur;
} mini_env;

static void w_u16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)(v >> 8); }
static void w_u32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu); p[3] = (uint8_t)((v >> 24) & 0xFFu);
}
static void w_u64(uint8_t *p, uint64_t v) { w_u32(p, (uint32_t)v); w_u32(p + 4, (uint32_t)(v >> 32)); }

static void mini_init(mini_env *e) {
    memset(e, 0, sizeof(*e));
    e->m.meta_sec = e->meta;
    e->m.pi.meta = e->meta;
    e->m.tensors_sec = e->tensors;
    e->m.plan_sec = e->plan;
    e->m.memplan_sec = e->memplan;
    e->m.r2_static = e->r2;
    e->m.r4_scratch = e->r4;
    e->m.lay.per_thread_scratch = sizeof(e->r4);
    e->m.weights_base = e->weights;
    e->m.weights_size = sizeof(e->weights);
    e->m.tier = ampk_find_tier("scalar");
    e->m.eff_threads = 1u;
    w_u32(e->plan + AMPK_P_PROGRAMS, 1u);
}

static uint32_t mini_add_buf(mini_env *e, uint64_t bytes, uint8_t **out_ptr) {
    uint64_t off = (e->r2_cur + 63u) & ~(uint64_t)63u;
    uint64_t sz = (bytes + 63u) & ~(uint64_t)63u;
    uint32_t bid = e->n_buf++;
    uint8_t *b = e->memplan + AMPK_MEMPLAN_HEADER + 32u * bid;
    w_u64(b + AMPK_B_OFFSET, off);
    w_u64(b + AMPK_B_SIZE, sz);
    e->r2_cur = off + sz;
    if (out_ptr) *out_ptr = e->r2 + off;
    return bid;
}

static uint32_t mini_add_ten(mini_env *e, uint32_t dt, uint32_t d0, uint32_t rows,
                             const void *src, uint64_t bytes) {
    uint64_t off = (e->w_cur + 63u) & ~(uint64_t)63u;
    uint32_t tid = e->n_ten++;
    uint8_t *t = e->tensors + AMPK_TENSORS_HEADER + 64u * tid;
    w_u32(t + 0u, tid);
    w_u16(t + 4u, (uint16_t)dt);
    w_u16(t + 6u, 0u);
    w_u16(t + 8u, rows > 1u ? 2u : 1u);
    w_u32(t + 16u, d0);
    w_u32(t + 20u, rows);
    w_u64(t + 32u, off);
    w_u64(t + 40u, bytes);
    if (src && bytes > 0u) memcpy(e->weights + off, src, (size_t)bytes);
    e->w_cur = off + ((bytes + 63u) & ~(uint64_t)63u);
    return tid;
}

static uint32_t mini_add_bview(mini_env *e, uint32_t bid, uint32_t rows, uint32_t stride, uint32_t rb) {
    uint32_t vid = e->n_view++;
    uint8_t *v = e->plan + AMPK_PLAN_HEADER + 16u + 32u * vid;
    w_u32(v + AMPK_V_TARGET, bid);
    w_u32(v + AMPK_V_MODE, rows == 1u ? AMPK_ROWS_ONE : AMPK_ROWS_CONST);
    w_u64(v + AMPK_V_OFFSET, 0u);
    w_u32(v + AMPK_V_STRIDE, stride);
    w_u32(v + AMPK_V_ROW_BYTES, rb);
    w_u32(v + AMPK_V_ROWS, rows);
    return vid;
}

static uint32_t mini_add_tview(mini_env *e, uint32_t tid, uint32_t rows, uint32_t rb) {
    uint32_t vid = e->n_view++;
    uint8_t *v = e->plan + AMPK_PLAN_HEADER + 16u + 32u * vid;
    w_u32(v + AMPK_V_TARGET, tid | 0x80000000u);
    w_u32(v + AMPK_V_MODE, AMPK_ROWS_CONST);
    w_u64(v + AMPK_V_OFFSET, 0u);
    w_u32(v + AMPK_V_STRIDE, rb);
    w_u32(v + AMPK_V_ROW_BYTES, rb);
    w_u32(v + AMPK_V_ROWS, rows);
    return vid;
}

static void mini_set_op(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs,
                        const uint32_t *ints, float f0, int is_audio) {
    w_u32(e->plan + AMPK_P_VIEWS, e->n_view);
    w_u32(e->plan + AMPK_P_OPS, 1u);
    uint8_t *o = e->plan + AMPK_PLAN_HEADER + 16u + 32u * e->n_view;
    memset(o, 0, 64u);
    w_u16(o + AMPK_O_OPCODE, op);
    w_u16(o + AMPK_O_FLAGS, fl);
    o[AMPK_O_OPERANDS] = n_ops;
    for (uint8_t k = 0u; k < n_ops; k++) w_u32(o + AMPK_O_VIEWS + 4u * k, vs[k]);
    if (ints) {
        for (uint32_t k = 0u; k < 6u; k++) w_u32(o + AMPK_O_INTS + 4u * k, ints[k]);
    }
    w_u32(o + AMPK_O_F32, ampk_f32_bits(f0));
    if (is_audio) { e->m.audio_first_op = 0u; e->m.audio_op_count = 1u; }
    else { e->m.vad_first_op = 0u; e->m.vad_op_count = 1u; }
}

static int read_hex_f32s(FILE *fp, float *dst, uint32_t n) {
    for (uint32_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = ampk_bits_f32(u);
    }
    return 1;
}

static int read_hex_u8s(FILE *fp, uint8_t *dst, uint32_t n) {
    for (uint32_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = (uint8_t)(u & 0xFFu);
    }
    return 1;
}

static int check_f32_bits(const char *tag, const float *got, const float *want, uint32_t n) {
    for (uint32_t i = 0u; i < n; i++) {
        uint32_t g = ampk_f32_bits(got[i]), w = ampk_f32_bits(want[i]);
        if (g != w) {
            fprintf(stderr, "[FAIL] diff-op %s[%u]: got 0x%08x want 0x%08x\n", tag, i, g, w);
            return 0;
        }
    }
    return 1;
}

static int check_u8_exact(const char *tag, const uint8_t *got, const uint8_t *want, uint32_t n) {
    for (uint32_t i = 0u; i < n; i++) {
        if (got[i] != want[i]) {
            fprintf(stderr, "[FAIL] diff-op %s[%u]: got 0x%02x want 0x%02x\n", tag, i, got[i], want[i]);
            return 0;
        }
    }
    return 1;
}

/* Differential op cases: REFLECT_PAD, RELU, SIGMOID, MAGNITUDE, CONCAT, COPY. */
static int run_diff_elem(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "REFLECT_PAD") == 0) {
        uint32_t n = 0, pl = 0, pr = 0, zr = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %d", &n, &pl, &pr, &zr, &exp_rc) != 5) return 0;
        uint32_t out_n = n + pl + pr;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &p_in), b1 = mini_add_buf(e, 4u * out_n, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, n)) return 0;
        float want[1024];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, out_n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * out_n, 4u * out_n)};
        uint32_t ints[6] = {n, pl, pr, 0, 0, 0};
        mini_set_op(e, AMPK_OP_REFLECT_PAD, zr ? AMPK_OPF_PAD_ZERO_R : 0u, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] REFLECT_PAD rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("REFLECT_PAD", (const float *)(const void *)p_out, want, out_n);
    }
    if (strcmp(op, "RELU") == 0 || strcmp(op, "SIGMOID") == 0) {
        uint32_t n = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %d", &n, &exp_rc) != 2) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &p_in), b1 = mini_add_buf(e, 4u * n, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, n)) return 0;
        float want[512];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * n, 4u * n)};
        uint32_t ints[6] = {n, 0, 0, 0, 0, 0};
        uint16_t opc = (op[0] == 'R') ? AMPK_OP_RELU : AMPK_OP_SIGMOID;
        mini_set_op(e, opc, 0, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] %s rc=%d want=%d\n", op, rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits(op, (const float *)(const void *)p_out, want, n);
    }
    if (strcmp(op, "MAGNITUDE") == 0) {
        uint32_t bins = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %d", &bins, &exp_rc) != 2) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 8u * bins, &p_in), b1 = mini_add_buf(e, 4u * bins, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, 2u * bins)) return 0;
        float want[512];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, bins)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 8u * bins, 8u * bins),
                          mini_add_bview(e, b1, 1u, 4u * bins, 4u * bins)};
        uint32_t ints[6] = {bins, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_MAGNITUDE, 0, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] MAGNITUDE rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("MAGNITUDE", (const float *)(const void *)p_out, want, bins);
    }
    if (strcmp(op, "CONCAT") == 0) {
        uint32_t na = 0, nb = 0;
        if (fscanf(fp, "%u %u", &na, &nb) != 2) return 0;
        mini_init(e);
        uint8_t *pa = NULL, *pb = NULL, *po = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * na, &pa), b1 = mini_add_buf(e, 4u * nb, &pb);
        uint32_t b2 = mini_add_buf(e, 4u * (na + nb), &po);
        float want[512];
        if (!read_hex_f32s(fp, (float *)(void *)pa, na) || !read_hex_f32s(fp, (float *)(void *)pb, nb) ||
            !read_hex_f32s(fp, want, na + nb)) return 0;
        uint32_t vs[3] = {mini_add_bview(e, b0, 1u, 4u * na, 4u * na),
                          mini_add_bview(e, b1, 1u, 4u * nb, 4u * nb),
                          mini_add_bview(e, b2, 1u, 4u * (na + nb), 4u * (na + nb))};
        uint32_t ints[6] = {4u * na, 4u * nb, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_CONCAT, 0, 3, vs, ints, 0.0f, 0);
        return ampk_exec_vad_step(&e->m) == AMPK_OK &&
               check_f32_bits("CONCAT", (const float *)(const void *)po, want, na + nb);
    }
    if (strcmp(op, "COPY") == 0) {
        uint32_t n = 0;
        if (fscanf(fp, "%u", &n) != 1) return 0;
        mini_init(e);
        uint8_t *pa = NULL, *po = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &pa), b1 = mini_add_buf(e, 4u * n, &po);
        float want[512];
        if (!read_hex_f32s(fp, (float *)(void *)pa, n) || !read_hex_f32s(fp, want, n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * n, 4u * n)};
        uint32_t ints[6] = {4u * n, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_COPY, 0, 2, vs, ints, 0.0f, 0);
        return ampk_exec_vad_step(&e->m) == AMPK_OK &&
               check_f32_bits("COPY", (const float *)(const void *)po, want, n);
    }
    return 0;
}

/* Differential cases: STFT_POWER (n=3 static AND n=4 packed twiddles), MEL_LOG, CONV1D, LSTM. */
static int run_diff_dsp(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "STFT_POWER") == 0) {
        uint32_t n_frames = 0, n_ops = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %d", &n_frames, &n_ops, &exp_rc) != 3) return 0;
        uint32_t need = (n_frames - 1u) * 160u + 400u;
        mini_init(e);
        w_u32(e->meta + AMPK_M_FFT_BINS, 201u);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * need, &p_in);
        uint32_t b1 = mini_add_buf(e, 4u * 201u * n_frames, &p_out);
        float hann[400], tw[800], want[2048];
        if (!read_hex_f32s(fp, (float *)(void *)p_in, need) || !read_hex_f32s(fp, hann, 400u)) return 0;
        if (n_ops == 4u && !read_hex_f32s(fp, tw, 800u)) return 0;
        if (exp_rc == 0 && !read_hex_f32s(fp, want, n_frames * 201u)) return 0;
        uint32_t th = mini_add_ten(e, AMPK_DT_F32, 400u, 1u, hann, sizeof(hann));
        uint32_t vs[4] = {mini_add_bview(e, b0, 1u, 4u * need, 4u * need),
                          mini_add_tview(e, th, 1u, 4u * 400u),
                          mini_add_bview(e, b1, n_frames, 4u * 201u, 4u * 201u), 0u};
        if (n_ops == 4u) {
            uint32_t ttw = mini_add_ten(e, AMPK_DT_F32, 400u, 2u, tw, sizeof(tw));
            vs[3] = mini_add_tview(e, ttw, 2u, 4u * 400u);
        }
        uint32_t ints[6] = {n_frames, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_STFT_POWER, 0, (uint8_t)n_ops, vs, ints, 0.0f, 1);
        int rc = ampk_exec_audio_encode(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] STFT_POWER(n=%u) rc=%d want=%d\n", n_ops, rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("STFT_POWER", (const float *)(const void *)p_out, want, n_frames * 201u);
    }
    if (strcmp(op, "MEL_LOG") == 0) {
        uint32_t nf = 0, fft = 0, mel = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %d", &nf, &fft, &mel, &exp_rc) != 4) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_FFT_BINS, fft);
        w_u32(e->meta + AMPK_M_MEL_BINS, mel);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * nf * fft, &p_in), b1 = mini_add_buf(e, 4u * nf * mel, &p_out);
        float *mw = (float *)malloc((size_t)fft * mel * 4u);
        float *want = (float *)malloc((size_t)nf * mel * 4u);
        if (!mw || !want) { free(mw); free(want); return 0; }
        int rd_ok = read_hex_f32s(fp, (float *)(void *)p_in, nf * fft) && read_hex_f32s(fp, mw, fft * mel) &&
                    (exp_rc != 0 || read_hex_f32s(fp, want, nf * mel));
        uint32_t tm = mini_add_ten(e, AMPK_DT_F32, fft, mel, mw, 4ull * fft * mel);
        uint32_t vs[3] = {mini_add_bview(e, b0, nf, 4u * fft, 4u * fft),
                          mini_add_tview(e, tm, mel, 4u * fft),
                          mini_add_bview(e, b1, nf, 4u * mel, 4u * mel)};
        uint32_t ints[6] = {nf, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_MEL_LOG, 0, 3, vs, ints, 0.0f, 1);
        int rc = rd_ok ? ampk_exec_audio_encode(&e->m) : -1;
        int ok = rd_ok && (rc == exp_rc) &&
                 (exp_rc != 0 || check_f32_bits("MEL_LOG", (const float *)(const void *)p_out, want, nf * mel));
        if (rd_ok && rc != exp_rc) fprintf(stderr, "[FAIL] MEL_LOG rc=%d want=%d\n", rc, exp_rc);
        free(mw); free(want);
        return ok;
    }
    if (strcmp(op, "CONV1D") == 0) {
        uint32_t ci = 0, co = 0, kw = 0, st = 0, il = 0, ol = 0, has_b = 0, pad = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %d", &ci, &co, &kw, &st, &il, &ol, &has_b, &pad, &exp_rc) != 9) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * il * ci, &p_in), b1 = mini_add_buf(e, 4u * ol * co, &p_out);
        float w[2048], bias[256], want[2048];
        if (!read_hex_f32s(fp, (float *)(void *)p_in, il * ci) || !read_hex_f32s(fp, w, co * kw * ci)) return 0;
        if (has_b && !read_hex_f32s(fp, bias, co)) return 0;
        if (exp_rc == 0 && !read_hex_f32s(fp, want, ol * co)) return 0;
        uint32_t tw = mini_add_ten(e, AMPK_DT_F32, ci * kw, co, w, 4ull * co * kw * ci);
        uint32_t vs[4] = {mini_add_bview(e, b0, il, 4u * ci, 4u * ci),
                          mini_add_tview(e, tw, co, 4u * ci * kw),
                          mini_add_bview(e, b1, ol, 4u * co, 4u * co), 0u};
        if (has_b) {
            uint32_t tb = mini_add_ten(e, AMPK_DT_F32, co, 1u, bias, 4ull * co);
            vs[3] = mini_add_tview(e, tb, 1u, 4u * co);
        }
        uint32_t ints[6] = {ci, co, kw, st, il, ol};
        uint16_t cfl = (uint16_t)((has_b ? AMPK_OPF_BIAS : 0u) | (pad ? AMPK_OPF_CONV_PAD1 : 0u));
        mini_set_op(e, AMPK_OP_CONV1D, cfl, has_b ? 4u : 3u, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] CONV1D rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("CONV1D", (const float *)(const void *)p_out, want, ol * co);
    }
    if (strcmp(op, "LSTM") == 0) {
        uint32_t id = 0, hid = 0, has_b = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %d", &id, &hid, &has_b, &exp_rc) != 4) return 0;
        mini_init(e);
        uint8_t *px = NULL, *psi = NULL, *ph = NULL, *pso = NULL;
        uint32_t bx = mini_add_buf(e, 4u * id, &px), bsi = mini_add_buf(e, 8u * hid, &psi);
        uint32_t bh = mini_add_buf(e, 4u * hid, &ph), bso = mini_add_buf(e, 8u * hid, &pso);
        float w[4096], bias[256], want_h[64], want_c[64];
        if (!read_hex_f32s(fp, (float *)(void *)px, id) || !read_hex_f32s(fp, (float *)(void *)psi, 2u * hid) ||
            !read_hex_f32s(fp, w, 4u * hid * (id + hid))) return 0;
        if (has_b && !read_hex_f32s(fp, bias, 4u * hid)) return 0;
        if (exp_rc == 0 && (!read_hex_f32s(fp, want_h, hid) || !read_hex_f32s(fp, want_c, hid))) return 0;
        uint32_t tw = mini_add_ten(e, AMPK_DT_F32, id + hid, 4u * hid, w, 4ull * 4u * hid * (id + hid));
        uint32_t vs[6] = {mini_add_bview(e, bx, 1u, 4u * id, 4u * id),
                          mini_add_bview(e, bsi, 1u, 8u * hid, 8u * hid),
                          mini_add_tview(e, tw, 4u * hid, 4u * (id + hid)),
                          mini_add_bview(e, bh, 1u, 4u * hid, 4u * hid),
                          mini_add_bview(e, bso, 1u, 8u * hid, 8u * hid), 0u};
        if (has_b) {
            uint32_t tb = mini_add_ten(e, AMPK_DT_F32, 4u * hid, 1u, bias, 4ull * 4u * hid);
            vs[5] = mini_add_tview(e, tb, 1u, 4u * 4u * hid);
        }
        uint32_t ints[6] = {id, hid, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_LSTM, has_b ? AMPK_OPF_BIAS : 0u, has_b ? 6u : 5u, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] LSTM rc=%d want=%d\n", rc, exp_rc); return 0; }
        if (exp_rc != 0) return 1;
        return check_f32_bits("LSTM.h", (const float *)(const void *)ph, want_h, hid) &&
               check_f32_bits("LSTM.stage_h", (const float *)(const void *)pso, want_h, hid) &&
               check_f32_bits("LSTM.stage_c", ((const float *)(const void *)pso) + hid, want_c, hid);
    }
    return 0;
}

/* Differential cases: FULL_ATTN, CROSS_KV_ATTN (F16 & Q8_0), LOGIT_RULES, GRAMMAR. */
static int run_diff_attn_whisper(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "FULL_ATTN") == 0) {
        uint32_t tsrc = 0, heads = 0, kvh = 0, hd = 0; unsigned int sc_u = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %x %d", &tsrc, &heads, &kvh, &hd, &sc_u, &exp_rc) != 6) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_T_SRC, tsrc); w_u32(e->meta + AMPK_M_HEADS, heads);
        w_u32(e->meta + AMPK_M_KV_HEADS, kvh); w_u32(e->meta + AMPK_M_HEAD_DIM, hd);
        uint32_t qrb = 4u * heads * hd, kvrb = 4u * kvh * hd;
        uint8_t *pq = NULL, *pk = NULL, *pv = NULL, *po = NULL;
        uint32_t bq = mini_add_buf(e, tsrc * qrb, &pq), bk = mini_add_buf(e, tsrc * kvrb, &pk);
        uint32_t bv = mini_add_buf(e, tsrc * kvrb, &pv), bo = mini_add_buf(e, tsrc * qrb, &po);
        float *want = (float *)malloc((size_t)tsrc * qrb);
        if (!want) return 0;
        int ok = read_hex_f32s(fp, (float *)(void *)pq, tsrc * heads * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pk, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pv, tsrc * kvh * hd) &&
                 (exp_rc != 0 || read_hex_f32s(fp, want, tsrc * heads * hd));
        uint32_t vs[4] = {mini_add_bview(e, bq, tsrc, qrb, qrb), mini_add_bview(e, bk, tsrc, kvrb, kvrb),
                          mini_add_bview(e, bv, tsrc, kvrb, kvrb), mini_add_bview(e, bo, tsrc, qrb, qrb)};
        uint32_t ints[6] = {0u, 1u, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_ATTN, 0, 4, vs, ints, ampk_bits_f32(sc_u), 1);
        int rc = ok ? ampk_exec_audio_encode(&e->m) : -1;
        if (ok && rc != exp_rc) fprintf(stderr, "[FAIL] FULL_ATTN rc=%d want=%d\n", rc, exp_rc);
        ok = ok && rc == exp_rc &&
             (exp_rc != 0 || check_f32_bits("FULL_ATTN", (const float *)(const void *)po, want, tsrc * heads * hd));
        free(want);
        return ok;
    }
    if (strcmp(op, "CROSS_KV_ATTN") == 0) {
        uint32_t nq = 0, tsrc = 0, heads = 0, kvh = 0, hd = 0, kv_fmt = 0; unsigned int sc_u = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %x", &nq, &tsrc, &heads, &kvh, &hd, &kv_fmt, &sc_u) != 7) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_T_SRC, tsrc); w_u32(e->meta + AMPK_M_HEADS, heads);
        w_u32(e->meta + AMPK_M_KV_HEADS, kvh); w_u32(e->meta + AMPK_M_HEAD_DIM, hd);
        w_u32(e->meta + AMPK_M_KV_FORMAT, kv_fmt);
        /* lay.kv_row_bytes stays 0: CROSS_ATTN must address ENCODER_KV with its own row stride. */
        uint32_t row_b = (kv_fmt == AMPK_DT_F16) ? (2u * hd) : (34u * (hd / 32u));
        uint32_t ekv_sz = 2u * kvh * tsrc * row_b;
        uint32_t qrb = 4u * heads * hd, kvrb = 4u * kvh * hd;
        uint8_t *pk = NULL, *pv = NULL, *pq = NULL, *po = NULL, *pekv = NULL;
        uint32_t bk = mini_add_buf(e, tsrc * kvrb, &pk), bv = mini_add_buf(e, tsrc * kvrb, &pv);
        uint32_t bq = mini_add_buf(e, nq * qrb, &pq), bo = mini_add_buf(e, nq * qrb, &po);
        mini_add_buf(e, ekv_sz, &pekv);
        e->m.role_ptr[AMPK_ROLE_ENCODER_KV] = pekv;
        e->m.role_size[AMPK_ROLE_ENCODER_KV] = ekv_sz;
        uint8_t *want_kv = (uint8_t *)malloc(ekv_sz);
        float *want_o = (float *)malloc((size_t)nq * qrb);
        if (!want_kv || !want_o) { free(want_kv); free(want_o); return 0; }
        int ok = read_hex_f32s(fp, (float *)(void *)pk, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pv, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pq, nq * heads * hd) &&
                 read_hex_u8s(fp, want_kv, ekv_sz) &&
                 read_hex_f32s(fp, want_o, nq * heads * hd);
        uint32_t vkv[2] = {mini_add_bview(e, bk, tsrc, kvrb, kvrb), mini_add_bview(e, bv, tsrc, kvrb, kvrb)};
        uint32_t vca[2] = {mini_add_bview(e, bq, nq, qrb, qrb), mini_add_bview(e, bo, nq, qrb, qrb)};
        uint32_t ints[6] = {0u, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_CROSS_KV, 0, 2, vkv, ints, 0.0f, 1);
        ok = ok && ampk_exec_audio_encode(&e->m) == AMPK_OK &&
             check_u8_exact("CROSS_KV", pekv, want_kv, ekv_sz) &&
             ampk_exec_cross_attn(&e->m, vca, 0u, ampk_bits_f32(sc_u), nq) == AMPK_OK &&
             check_f32_bits("CROSS_ATTN", (const float *)(const void *)po, want_o, nq * heads * hd);
        free(want_kv); free(want_o);
        return ok;
    }
    if (strcmp(op, "LOGIT_RULES") == 0) {
        uint32_t vocab = 0, multi = 0, eot = 0, sot = 0, prev = 0, nots = 0, blank = 0, fts = 0;
        uint32_t tr = 0, tl = 0, sb = 0, sn = 0, mit = 0, nlang = 0, hlen = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %u %u %u %u %u %u %u %d",
                   &vocab, &multi, &eot, &sot, &prev, &nots, &blank, &fts,
                   &tr, &tl, &sb, &sn, &mit, &nlang, &hlen, &exp_rc) != 16) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_VOCAB, vocab);
        ampk_whisper_meta *wm = &e->m.wm;
        wm->valid = 1u; wm->multilingual = multi; wm->eot = eot; wm->sot = sot;
        wm->prev = prev; wm->nots = nots; wm->blank = blank; wm->first_ts = fts;
        wm->transcribe = tr; wm->translate = tl; wm->suppress_blank = sb;
        wm->suppress_nst = sn; wm->max_init_ts_ticks = mit; wm->lang_count = nlang;
        for (uint32_t i = 0u; i < nlang; i++) {
            if (fscanf(fp, "%u", &wm->langs[i]) != 1) return 0;
        }
        float logits[512]; int32_t hist[64]; uint8_t mask[64], want[64];
        for (uint32_t i = 0u; i < hlen; i++) {
            if (fscanf(fp, "%d", &hist[i]) != 1) return 0;
        }
        if (!read_hex_f32s(fp, logits, vocab)) return 0;
        uint32_t mb = (vocab + 7u) / 8u;
        if (exp_rc == 0 && !read_hex_u8s(fp, want, mb)) return 0;
        e->m.role_ptr[AMPK_ROLE_LOGITS_OUT] = (uint8_t *)(void *)logits;
        e->m.role_ptr[AMPK_ROLE_TOKEN_HISTORY] = (uint8_t *)(void *)hist;
        e->m.role_ptr[AMPK_ROLE_LOGIT_MASK] = mask;
        int rc = ampk_exec_logit_rules(&e->m, hlen);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] LOGIT_RULES rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_u8_exact("LOGIT_RULES", mask, want, mb);
    }
    if (strcmp(op, "GRAMMAR") == 0) {
        uint32_t vocab = 0, multi = 0, eot = 0, sot = 0, prev = 0, nots = 0, blank = 0, fts = 0;
        uint32_t tr = 0, tl = 0, nlang = 0, hlen = 0; int exp_ok = 0, exp_st = 0, exp_nots = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %u %u %u %u %d %d %d",
                   &vocab, &multi, &eot, &sot, &prev, &nots, &blank, &fts,
                   &tr, &tl, &nlang, &hlen, &exp_ok, &exp_st, &exp_nots) != 15) return 0;
        ampk_whisper_meta wm;
        memset(&wm, 0, sizeof(wm));
        wm.valid = 1u; wm.multilingual = multi; wm.eot = eot; wm.sot = sot;
        wm.prev = prev; wm.nots = nots; wm.blank = blank; wm.first_ts = fts;
        wm.transcribe = tr; wm.translate = tl; wm.lang_count = nlang;
        for (uint32_t i = 0u; i < nlang; i++) {
            if (fscanf(fp, "%u", &wm.langs[i]) != 1) return 0;
        }
        int32_t hist[64];
        for (uint32_t i = 0u; i < hlen; i++) {
            if (fscanf(fp, "%d", &hist[i]) != 1) return 0;
        }
        uint32_t hdr_len = 0u; int has_nots = 0;
        uint32_t st = ampk_whisper_grammar_state(&wm, hist, hlen, &hdr_len, &has_nots);
        int ok_got = (st != UINT32_MAX) ? 1 : 0;
        int acc_got = ampk_whisper_grammar_accept(&wm, hist, 0u, hist, hlen);
        if (ok_got != exp_ok || acc_got != exp_ok ||
            (exp_ok && ((int)st != exp_st || has_nots != exp_nots))) {
            fprintf(stderr, "[FAIL] GRAMMAR got ok=%d st=%u nots=%d want ok=%d st=%d nots=%d\n",
                    ok_got, st, has_nots, exp_ok, exp_st, exp_nots);
            return 0;
        }
        return 1;
    }
    return 0;
}

static int cmd_diff_ops(const char *path) {
    FILE *fp = fopen(path, "r");
    if (!fp) { fprintf(stderr, "[FAIL] cannot open %s\n", path); return 1; }
    int count = 0;
    if (fscanf(fp, "COUNT %d", &count) != 1 || count <= 0) { fclose(fp); return 1; }
    mini_env *env = (mini_env *)malloc(sizeof(mini_env));
    if (!env) { fclose(fp); return 1; }
    for (int i = 0; i < count; i++) {
        char op[32];
        if (fscanf(fp, "%31s", op) != 1) { free(env); fclose(fp); return 1; }
        int ok = 0;
        if (strcmp(op, "REFLECT_PAD") == 0 || strcmp(op, "RELU") == 0 || strcmp(op, "SIGMOID") == 0 ||
            strcmp(op, "MAGNITUDE") == 0 || strcmp(op, "CONCAT") == 0 || strcmp(op, "COPY") == 0) {
            ok = run_diff_elem(fp, op, env);
        } else if (strcmp(op, "STFT_POWER") == 0 || strcmp(op, "MEL_LOG") == 0 ||
                   strcmp(op, "CONV1D") == 0 || strcmp(op, "LSTM") == 0) {
            ok = run_diff_dsp(fp, op, env);
        } else {
            ok = run_diff_attn_whisper(fp, op, env);
        }
        if (!ok) {
            fprintf(stderr, "[FAIL] diff-ops failed at case %d (%s)\n", i, op);
            free(env); fclose(fp);
            return 1;
        }
    }
    free(env); fclose(fp);
    printf("[PASS] speech diff-ops: %d cases bit-exact with ref_speech.aln\n", count);
    return 0;
}

/* Open a package with hosted defaults (disable_avail_check=1, 256 MiB ceiling). */
static int open_hosted(const char *path, uint32_t threads, ampk_model **out, ampk_err *e) {
    ampk_open_opts o;
    memset(&o, 0, sizeof(o));
    o.threads = threads;
    o.disable_avail_check = 1u;
    o.memory_ceiling = 256ull << 20;
    return ampk_open_path(path, &o, out, e);
}

/* Verify P > 1 prefill(n) == n sequential append calls (logits, KV, LOGIT_MASK bit-identical). */
static int check_whisper_prefill_vs_append(ampk_model *m, const int32_t *toks, int n, int reset_mid) {
    ampk_err e = {0, NULL};
    if (ampk_reset(m, 0, &e) != AMPK_OK) return 0;
    if (ampk_prefill(m, toks, n, &e) != AMPK_OK) return 0;
    int32_t vocab = 0;
    const float *lg1 = ampk_logits(m, &vocab);
    if (!lg1) return 0;
    uint64_t hl1 = hash_f32s(lg1, (uint32_t)vocab);
    uint64_t hk1 = ampk_test_model_kv_hash(m);
    uint64_t hm1 = whisper_mask_hash(m);

    if (reset_mid > 0 && reset_mid < n) {
        if (ampk_reset(m, reset_mid, &e) != AMPK_OK) return 0;
        if (ampk_prefill(m, toks + reset_mid, n - reset_mid, &e) != AMPK_OK) return 0;
        const float *lgr = ampk_logits(m, &vocab);
        if (!lgr || hash_f32s(lgr, (uint32_t)vocab) != hl1 || ampk_test_model_kv_hash(m) != hk1 ||
            whisper_mask_hash(m) != hm1) return 0;
    }

    if (ampk_reset(m, 0, &e) != AMPK_OK) return 0;
    for (int i = 0; i < n; i++) {
        if (ampk_append(m, toks[i], &e) != AMPK_OK) return 0;
    }
    const float *lg2 = ampk_logits(m, &vocab);
    if (!lg2) return 0;
    return hash_f32s(lg2, (uint32_t)vocab) == hl1 && ampk_test_model_kv_hash(m) == hk1 &&
           whisper_mask_hash(m) == hm1;
}

#ifdef AMPK_HAVE_INTERPOSE
#define WHISPER_HOT_TAG "0"
#else
#define WHISPER_HOT_TAG "unchecked"
#endif

/* Run audio_encode + header prefill + 4 greedy decodes; with the allocation interposer linked, arm it around
 * exactly that interval (after a positive malloc/free canary) and fail AMPK_ERR_MEMORY on any allocation,
 * mapping or thread creation. */
static int whisper_hot_interval(ampk_model *m, const float *pcm, uint32_t aw, const int32_t *hdr, int nh,
                                const ampk_sampling *greedy, int32_t *dec) {
    ampk_err e = {0, NULL};
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(1);
    void *(*volatile do_malloc)(size_t) = malloc;
    void (*volatile do_free)(void *) = free;
    void *canary = do_malloc(32u);
    do_free(canary);
    uint64_t ca = 0u, cm = 0u, ct = 0u;
    uint64_t ctot = ampk_interpose_total(&ca, &cm, &ct);
    ampk_interpose_arm(0);
    if (ctot < 2u || ca < 2u) return AMPK_ERR_BACKEND;
    ampk_interpose_arm(1);
#endif
    int rc = ampk_audio_encode(m, pcm, (int32_t)aw, &e);
    if (rc == AMPK_OK) rc = ampk_prefill(m, hdr, nh, &e);
    for (int i = 0; i < 4 && rc == AMPK_OK; i++) rc = ampk_decode(m, greedy, &dec[i], &e);
#ifdef AMPK_HAVE_INTERPOSE
    uint64_t a = 0u, mp = 0u, th = 0u;
    uint64_t tot = ampk_interpose_total(&a, &mp, &th);
    ampk_interpose_arm(0);
    if (rc == AMPK_OK && tot != 0u) {
        fprintf(stderr, "[FAIL] whisper hot interval allocated: alloc=%llu map=%llu thread=%llu\n",
                (unsigned long long)a, (unsigned long long)mp, (unsigned long long)th);
        rc = AMPK_ERR_MEMORY;
    }
#endif
    return rc;
}

/* Subcommand 2: Whisper E2E parity (encode, P>1 prefill == append, startofprev, mid-header reset,
 * greedy decode, token_bytes ok, ampk_tokenize -> AMPK_ERR_UNSUPPORTED). */
static int cmd_whisper_e2e(const char *path, uint32_t threads) {
    ampk_model *m = NULL;
    ampk_err e = {0, NULL};
    if (open_hosted(path, threads, &m, &e) != AMPK_OK) {
        fprintf(stderr, "[FAIL] whisper-e2e open: %s\n", e.message ? e.message : "?");
        return 1;
    }
    /* ampk_tokenize must fail with AMPK_ERR_UNSUPPORTED on Whisper. */
    int32_t tid_tmp[8], tn_tmp = 0;
    const uint8_t sample_txt[] = "hello";
    if (ampk_tokenize(m, sample_txt, 5u, 0u, tid_tmp, 8, &tn_tmp, &e) != AMPK_ERR_UNSUPPORTED) {
        fprintf(stderr, "[FAIL] whisper ampk_tokenize did not return UNSUPPORTED\n");
        ampk_close(m);
        return 1;
    }
    /* ampk_vad_step / ampk_vad_reset on a Whisper package must fail AMPK_ERR_UNSUPPORTED. */
    float vad_pcm[512] = {0.0f};
    float vad_prob = 0.5f;
    if (ampk_vad_step(m, vad_pcm, &vad_prob, &e) != AMPK_ERR_UNSUPPORTED || ampk_f32_bits(vad_prob) != ampk_f32_bits(0.5f) ||
        ampk_vad_reset(m, &e) != AMPK_ERR_UNSUPPORTED) {
        fprintf(stderr, "[FAIL] whisper ampk_vad_step/ampk_vad_reset did not return UNSUPPORTED\n");
        ampk_close(m);
        return 1;
    }
    uint32_t aw = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    float *pcm = (float *)malloc((size_t)aw * sizeof(float));
    if (!pcm) { ampk_close(m); return 1; }
    fill_det_pcm(pcm, aw, 0x13579BDFu);
    int32_t hdr[16];
    int nh = build_whisper_hdr(m, 0, 0, hdr);
    ampk_sampling greedy = {0.0, 0, 1.0, 0.0, 1.0, 0u};
    int32_t dec[4] = {-1, -1, -1, -1};
    /* Hot interval (Section 7.5): encode + header prefill + 4 greedy decodes allocate nothing. */
    int hot_rc = whisper_hot_interval(m, pcm, aw, hdr, nh, &greedy, dec);
    if (hot_rc != AMPK_OK) {
        fprintf(stderr, "[FAIL] whisper hot interval rc=%d\n", hot_rc);
        free(pcm); ampk_close(m);
        return 1;
    }
    if (ampk_reset(m, 0, &e) != AMPK_OK || ampk_audio_encode(m, pcm, (int32_t)aw, &e) != AMPK_OK) {
        fprintf(stderr, "[FAIL] whisper audio_encode: %s\n", e.message ? e.message : "?");
        free(pcm); ampk_close(m);
        return 1;
    }
    if (ampk_prefill(m, hdr, nh, &e) != AMPK_OK) {
        fprintf(stderr, "[FAIL] whisper prefill hdr: %s\n", e.message ? e.message : "?");
        free(pcm); ampk_close(m);
        return 1;
    }
    int32_t vocab = 0;
    const float *lg = ampk_logits(m, &vocab);
    uint64_t h_lg = hash_f32s(lg, (uint32_t)vocab);
    uint64_t h_fnv = fnv_f32s(lg, (uint32_t)vocab);
    uint64_t h_kv = ampk_test_model_kv_hash(m);
    uint64_t h_mk = whisper_mask_hash(m);

    int32_t dec_hot[4] = {dec[0], dec[1], dec[2], dec[3]};
    for (int i = 0; i < 4; i++) {
        if (ampk_decode(m, &greedy, &dec[i], &e) != AMPK_OK || dec[i] != dec_hot[i]) {
            fprintf(stderr, "[FAIL] whisper decode[%d]: %s\n", i, e.message ? e.message : "?");
            free(pcm); ampk_close(m);
            return 1;
        }
        const uint8_t *tb = NULL; size_t tl = 0u;
        if (ampk_token_bytes(m, dec[i], &tb, &tl) != AMPK_OK || !tb || tl == 0u) {
            fprintf(stderr, "[FAIL] whisper token_bytes(%d) failed\n", dec[i]);
            free(pcm); ampk_close(m);
            return 1;
        }
    }
    /* Verify P>1 prefill == append on normal prompt + sampled tokens, startofprev + mid-header reset, and a
     * sampled segment with forced timestamps (open pair, text, repeated close) so LOGIT_RULES' timestamp
     * branches run under both batchings. */
    int32_t seq1[16], seq2[16], seq3[16];
    memcpy(seq1, hdr, (size_t)nh * sizeof(int32_t));
    seq1[nh] = dec[0]; seq1[nh + 1] = dec[1];
    int n2 = build_whisper_hdr(m, 1, 1, seq2);
    seq2[n2++] = 5; seq2[n2++] = 6;
    int32_t fts = (int32_t)m->wm.first_ts;
    memcpy(seq3, hdr, (size_t)nh * sizeof(int32_t));
    int n3 = nh;
    seq3[n3++] = fts + 3; seq3[n3++] = 5; seq3[n3++] = fts + 7; seq3[n3++] = fts + 7;
    if (!check_whisper_prefill_vs_append(m, seq1, nh + 2, 1) ||
        !check_whisper_prefill_vs_append(m, seq2, n2, 2) ||
        !check_whisper_prefill_vs_append(m, seq3, n3, nh + 1)) {
        fprintf(stderr, "[FAIL] whisper prefill != append or mid-header reset mismatch\n");
        free(pcm); ampk_close(m);
        return 1;
    }
    free(pcm);
    ampk_close(m);
    printf("[PASS] whisper-e2e sig=%016llx:%016llx:%016llx:%d,%d,%d,%d fnv=%016llx hot_allocs=%s\n",
           (unsigned long long)h_lg, (unsigned long long)h_kv, (unsigned long long)h_mk,
           dec[0], dec[1], dec[2], dec[3], (unsigned long long)h_fnv, WHISPER_HOT_TAG);
    return 0;
}

/* Helper: verify rejected prefill/append leaves Whisper committed_pos, state, logits & KV unchanged. */
static int check_reject_preserves(ampk_model *m, const int32_t *toks, int n) {
    uint32_t pos0 = m->committed_pos, st0 = m->state;
    uint64_t kv0 = ampk_test_model_kv_hash(m), mk0 = whisper_mask_hash(m);
    ampk_err e = {0, NULL};
    int rc = ampk_prefill(m, toks, n, &e);
    if (rc != AMPK_ERR_ARG) return 0;
    return m->committed_pos == pos0 && m->state == st0 &&
           ampk_test_model_kv_hash(m) == kv0 && whisper_mask_hash(m) == mk0;
}

/* Verify all Whisper prompt grammar negative cases on en or multilingual model. */
static int check_whisper_grammar_negs(ampk_model *m) {
    ampk_err e = {0, NULL};
    ampk_sampling gr = {0.0, 0, 1.0, 0.0, 1.0, 0u};
    int32_t tok = -1;
    uint32_t aw = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    float *pcm = (float *)malloc((size_t)aw * sizeof(float));
    if (!pcm) return 0;
    fill_det_pcm(pcm, aw, 0x2468ACE0u);

    /* Before audio_encode (ENC_NONE): prefill/append/sample/decode/reset must all fail AMPK_ERR_ARG. */
    int32_t sot = (int32_t)m->wm.sot;
    if (ampk_prefill(m, &sot, 1, &e) != AMPK_ERR_ARG || ampk_append(m, sot, &e) != AMPK_ERR_ARG ||
        ampk_sample(m, &gr, &tok, &e) != AMPK_ERR_ARG || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG ||
        ampk_reset(m, 0, &e) != AMPK_ERR_ARG) {
        free(pcm); return 0;
    }
    if (ampk_audio_encode(m, pcm, (int32_t)aw, &e) != AMPK_OK) { free(pcm); return 0; }
    free(pcm);

    /* Invalid first token (text, eot, nots, negative, >= vocab) leaves EMPTY state unchanged. */
    int32_t bad_first[] = {0, (int32_t)m->wm.eot, (int32_t)m->wm.nots, -1, (int32_t)ampk_meta32(&m->pi, AMPK_M_VOCAB)};
    for (size_t i = 0; i < sizeof(bad_first) / sizeof(bad_first[0]); i++) {
        if (!check_reject_preserves(m, &bad_first[i], 1)) return 0;
    }
    /* Incomplete header via [prev]: sample & decode must fail AMPK_ERR_ARG BEFORE AMPK_ERR_MASKED! */
    int32_t prev_t = (int32_t)m->wm.prev;
    if (ampk_append(m, prev_t, &e) != AMPK_OK) return 0;
    if (ampk_sample(m, &gr, &tok, &e) != AMPK_ERR_ARG || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG) return 0;
    /* Control token (duplicate prev, eot, nots) inside prev* rejected leaving state unchanged. */
    int32_t bad_in_prev[] = {prev_t, (int32_t)m->wm.eot, (int32_t)m->wm.nots};
    for (size_t i = 0; i < 3u; i++) {
        if (!check_reject_preserves(m, &bad_in_prev[i], 1)) return 0;
    }
    if (ampk_append(m, 5, &e) != AMPK_OK) return 0; /* valid text in prev* */
    if (ampk_sample(m, &gr, &tok, &e) != AMPK_ERR_ARG) return 0;

    if (m->wm.multilingual) {
        /* After sot: incomplete header, non-lang rejected, sample/decode fail ARG before MASKED. */
        if (ampk_append(m, sot, &e) != AMPK_OK) return 0;
        if (ampk_sample(m, &gr, &tok, &e) != AMPK_ERR_ARG || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG) return 0;
        int32_t bad_lang = (int32_t)m->wm.transcribe;
        if (!check_reject_preserves(m, &bad_lang, 1)) return 0;
        if (ampk_append(m, (int32_t)m->wm.langs[0], &e) != AMPK_OK) return 0;
        if (ampk_sample(m, &gr, &tok, &e) != AMPK_ERR_ARG || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG) return 0;
        int32_t bad_task = (int32_t)m->wm.nots;
        if (!check_reject_preserves(m, &bad_task, 1)) return 0;
        if (ampk_append(m, (int32_t)m->wm.transcribe, &e) != AMPK_OK) return 0;
    } else {
        if (ampk_append(m, sot, &e) != AMPK_OK) return 0;
    }
    /* Complete header: control token like sot/prev rejected; after first sampled token, nots rejected; after eot, all rejected. */
    if (!check_reject_preserves(m, &sot, 1) || !check_reject_preserves(m, &prev_t, 1)) return 0;
    if (ampk_append(m, 7, &e) != AMPK_OK) return 0;
    int32_t nots_t = (int32_t)m->wm.nots;
    if (!check_reject_preserves(m, &nots_t, 1)) return 0;
    int32_t eot_t = (int32_t)m->wm.eot;
    if (ampk_append(m, eot_t, &e) != AMPK_OK) return 0;
    int32_t after_eot = 1;
    if (!check_reject_preserves(m, &after_eot, 1) || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG) return 0;
    /* Direct grammar automaton boundary check: tok >= vocab (e.g. vocab or INT32_MAX) MUST be rejected. */
    {
        uint32_t hl = 0u;
        int hn = 0;
        int32_t oob_tok = (int32_t)m->wm.vocab;
        int32_t max_tok = 2147483647;
        if (m->wm.vocab == 0u) return 0;
        if (ampk_whisper_grammar_step(&m->wm, AMPK_WPG_IN_PREV, oob_tok, 1u, &hl, &hn) != UINT32_MAX ||
            ampk_whisper_grammar_step(&m->wm, AMPK_WPG_HDR_DONE, oob_tok, 1u, &hl, &hn) != UINT32_MAX ||
            ampk_whisper_grammar_step(&m->wm, AMPK_WPG_SAMPLED, max_tok, 2u, &hl, &hn) != UINT32_MAX) {
            return 0;
        }
        int32_t oob_seq[2] = {prev_t, oob_tok};
        if (ampk_whisper_grammar_state(&m->wm, oob_seq, 2u, &hl, &hn) != UINT32_MAX ||
            ampk_whisper_grammar_accept(&m->wm, &prev_t, 1u, &oob_tok, 1u) != 0) {
            return 0;
        }
    }
    return 1;
}

/* Verify 30s -> 5s encode equality (long followed by short == fresh short) and invalid sample counts. */
static int check_whisper_30s_to_5s(const char *path, uint32_t n_long, uint32_t n_short) {
    ampk_model *m1 = NULL, *m2 = NULL;
    ampk_err e = {0, NULL};
    if (open_hosted(path, 2u, &m1, &e) != AMPK_OK || open_hosted(path, 2u, &m2, &e) != AMPK_OK) return 0;
    float *pl = (float *)malloc((size_t)n_long * sizeof(float));
    float *ps = (float *)malloc((size_t)n_short * sizeof(float));
    if (!pl || !ps) { free(pl); free(ps); ampk_close(m1); ampk_close(m2); return 0; }
    fill_det_pcm(pl, n_long, 0xCAFEBABEu);
    fill_det_pcm(ps, n_short, 0x0BADF00Du);
    int ok = 1;
    if (ampk_audio_encode(m1, pl, 0, &e) != AMPK_ERR_ARG ||
        ampk_audio_encode(m1, pl, (int32_t)(n_long + 1u), &e) != AMPK_ERR_ARG) ok = 0;
    if (ok && ampk_audio_encode(m1, pl, (int32_t)n_long, &e) != AMPK_OK) ok = 0;
    if (ok && ampk_audio_encode(m1, ps, (int32_t)n_short, &e) != AMPK_OK) ok = 0;
    if (ok && ampk_audio_encode(m2, ps, (int32_t)n_short, &e) != AMPK_OK) ok = 0;
    if (ok && whisper_enc_kv_hash(m1) != whisper_enc_kv_hash(m2)) ok = 0;
    int32_t hdr[8];
    int nh = build_whisper_hdr(m1, 0, 0, hdr);
    if (ok && (ampk_prefill(m1, hdr, nh, &e) != AMPK_OK || ampk_prefill(m2, hdr, nh, &e) != AMPK_OK)) ok = 0;
    int32_t v1 = 0, v2 = 0;
    const float *l1 = ok ? ampk_logits(m1, &v1) : NULL;
    const float *l2 = ok ? ampk_logits(m2, &v2) : NULL;
    if (!l1 || !l2 || v1 != v2 || hash_f32s(l1, (uint32_t)v1) != hash_f32s(l2, (uint32_t)v2)) ok = 0;
    free(pl); free(ps); ampk_close(m1); ampk_close(m2);
    return ok;
}

/* Verify failed encode (NaN PCM + injected mid-encode fault) restores initial zero ENCODER_KV,
 * sets ENC_NONE, rejects subsequent decode/prefill/reset, and recovers on next valid encode. */
static int check_whisper_failed_encode(const char *en_path, const char *fault_path) {
    ampk_model *m = NULL, *mf = NULL;
    ampk_err e = {0, NULL};
    if (open_hosted(en_path, 2u, &m, &e) != AMPK_OK || open_hosted(fault_path, 1u, &mf, &e) != AMPK_OK) return 0;
    uint32_t aw = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
    uint64_t zero_ekv = whisper_enc_kv_hash(m);
    float *pcm = (float *)malloc((size_t)aw * sizeof(float));
    if (!pcm) { ampk_close(m); ampk_close(mf); return 0; }
    fill_det_pcm(pcm, aw, 0x31415926u);
    int ok = 1;
    int32_t sot = (int32_t)m->wm.sot;
    ampk_sampling gr = {0.0, 0, 1.0, 0.0, 1.0, 0u};
    int32_t tok = -1;

    /* Valid encode -> verify non-zero ENCODER_KV, then fail with NaN PCM. */
    if (ampk_audio_encode(m, pcm, (int32_t)aw, &e) != AMPK_OK) ok = 0;
    uint64_t good_ekv = whisper_enc_kv_hash(m);
    float saved = pcm[aw / 2u];
    pcm[aw / 2u] = ampk_bits_f32(0x7FC00000u);
    if (ok && ampk_audio_encode(m, pcm, (int32_t)aw, &e) != AMPK_ERR_NONFINITE) ok = 0;
    if (ok && (m->enc_state != AMPK_ENC_NONE || whisper_enc_kv_hash(m) != zero_ekv)) ok = 0;
    if (ok && (ampk_prefill(m, &sot, 1, &e) != AMPK_ERR_ARG || ampk_decode(m, &gr, &tok, &e) != AMPK_ERR_ARG ||
               ampk_reset(m, 0, &e) != AMPK_ERR_ARG)) ok = 0;
    /* Recover with clean PCM -> identical ENCODER_KV. */
    pcm[aw / 2u] = saved;
    if (ok && (ampk_audio_encode(m, pcm, (int32_t)aw, &e) != AMPK_OK || whisper_enc_kv_hash(m) != good_ekv)) ok = 0;

    /* Injected mid-encode fault (NaN mel filter weight in fault_path): fails NONFINITE, resets ENCODER_KV & ENC_NONE. */
    uint32_t awf = ampk_meta32(&mf->pi, AMPK_M_AUDIO_WINDOW);
    uint64_t zero_f = whisper_enc_kv_hash(mf);
    if (ok && ampk_audio_encode(mf, pcm, (int32_t)(awf < aw ? awf : aw), &e) != AMPK_ERR_NONFINITE) ok = 0;
    if (ok && (mf->enc_state != AMPK_ENC_NONE || whisper_enc_kv_hash(mf) != zero_f)) ok = 0;
    if (ok && ampk_prefill(mf, &sot, 1, &e) != AMPK_ERR_ARG) ok = 0;

    free(pcm); ampk_close(m); ampk_close(mf);
    return ok;
}

static int cmd_whisper_state(int argc, char **argv) {
    if (argc < 12) return 2;
    ampk_model *men = NULL, *mmu = NULL;
    ampk_err e = {0, NULL};
    if (open_hosted(argv[2], 2u, &men, &e) != AMPK_OK || open_hosted(argv[3], 2u, &mmu, &e) != AMPK_OK) {
        fprintf(stderr, "[FAIL] whisper-state open failed\n");
        return 1;
    }
    int ok = check_whisper_grammar_negs(men) && check_whisper_grammar_negs(mmu);
    uint32_t aw_en = ampk_meta32(&men->pi, AMPK_M_AUDIO_WINDOW);
    ampk_close(men); ampk_close(mmu);
    if (!ok) { fprintf(stderr, "[FAIL] whisper prompt grammar negatives failed\n"); return 1; }
    if (!check_whisper_30s_to_5s(argv[2], aw_en, aw_en / 6u) ||
        !check_whisper_30s_to_5s(argv[4], 480000u, 80000u)) {
        fprintf(stderr, "[FAIL] whisper 30s -> 5s encode equality failed\n");
        return 1;
    }
    if (!check_whisper_failed_encode(argv[2], argv[5])) {
        fprintf(stderr, "[FAIL] whisper failed-encode recovery failed\n");
        return 1;
    }
    for (int i = 6; i < argc; i++) {
        ampk_model *bad = NULL;
        int rc = open_hosted(argv[i], 1u, &bad, &e);
        if (rc != AMPK_ERR_FORMAT || bad != NULL) {
            fprintf(stderr, "[FAIL] malformed Whisper META %s returned rc=%d (want FORMAT)\n", argv[i], rc);
            if (bad) ampk_close(bad);
            return 1;
        }
    }
    printf("[PASS] whisper-state: grammar negatives, 30s->5s equality, failed-encode recovery, and %d malformed META tails verified\n",
           argc - 6);
    return 0;
}

/* Run `steps` consecutive VAD steps; outputs full XXH64 hash and first-100-step XXH64 & FNV-1a hashes. */
static int run_vad_seq(ampk_model *m, uint32_t steps, uint64_t *out_hash, uint64_t *out_h100, uint64_t *out_fnv100) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    uint64_t f100 = 14695981039346656037ull;
    uint64_t h100 = 0u;
    float pcm[512];
    ampk_err e = {0, NULL};
    for (uint32_t i = 0u; i < steps; i++) {
        fill_det_pcm(pcm, 512u, 0x9E3779B9u + i * 7919u);
        float prob = -1.0f;
        if (ampk_vad_step(m, pcm, &prob, &e) != AMPK_OK) return 0;
        if (!ampk_is_finite(prob) || prob < 0.0f || prob > 1.0f) return 0;
        uint32_t bits = ampk_f32_bits(prob);
        ampk_xxh64_update(&st, (const uint8_t *)&bits, 4u);
        if (i < 100u) f100 = fnv_u32(f100, bits);
        if (i == 99u) h100 = ampk_xxh64_final(&st);
    }
    *out_hash = ampk_xxh64_final(&st);
    if (out_h100) *out_h100 = (steps >= 100u) ? h100 : *out_hash;
    if (out_fnv100) *out_fnv100 = f100;
    return 1;
}

/* Subcommand 4: Silero VAD v5 E2E (1,000 steps + reset repeatability, zero hot allocs,
 * biased + unbiased LSTM, failed step leaving VAD_STATE completely unchanged). */
static int cmd_vad_e2e(const char *biased_p, const char *unbiased_p, const char *ovf_p,
                       uint32_t steps, int check_alloc) {
    ampk_model *mb = NULL, *mu = NULL, *mo = NULL;
    ampk_err e = {0, NULL};
    if (open_hosted(biased_p, 1u, &mb, &e) != AMPK_OK ||
        open_hosted(unbiased_p, 1u, &mu, &e) != AMPK_OK ||
        open_hosted(ovf_p, 1u, &mo, &e) != AMPK_OK) {
        fprintf(stderr, "[FAIL] vad-e2e open: %s\n", e.message ? e.message : "?");
        if (mb) ampk_close(mb);
        if (mu) ampk_close(mu);
        if (mo) ampk_close(mo);
        return 1;
    }
    /* Negative: calling ampk_vad_step on Whisper / ampk_audio_encode on VAD -> UNSUPPORTED. */
    float z512[512]; memset(z512, 0, sizeof(z512));
    if (ampk_audio_encode(mb, z512, 512, &e) != AMPK_ERR_UNSUPPORTED) {
        fprintf(stderr, "[FAIL] audio_encode on VAD did not return UNSUPPORTED\n");
        ampk_close(mb); ampk_close(mu); ampk_close(mo);
        return 1;
    }
    uint64_t hb1 = 0u, hb2 = 0u, hb100 = 0u, hbfnv100 = 0u, hu1 = 0u, hu2 = 0u;
    int hot_ok = 1;
#ifdef AMPK_HAVE_INTERPOSE
    if (check_alloc) {
        /* Positive canary: opaque function pointers prevent -O2 dead-allocation elision. */
        ampk_interpose_arm(1);
        void *(*volatile do_malloc)(size_t) = malloc;
        void (*volatile do_free)(void *) = free;
        void *canary = do_malloc(32u);
        do_free(canary);
        uint64_t ca = 0u, cm = 0u, ct = 0u;
        uint64_t ctot = ampk_interpose_total(&ca, &cm, &ct);
        ampk_interpose_arm(0);
        if (ctot < 2u || ca < 2u) hot_ok = 0;
        ampk_interpose_arm(1);
    }
#else
    (void)check_alloc;
#endif
    int ok = run_vad_seq(mb, steps, &hb1, &hb100, &hbfnv100) && (ampk_vad_reset(mb, &e) == AMPK_OK) &&
             run_vad_seq(mb, steps, &hb2, NULL, NULL) && (hb1 == hb2);
#ifdef AMPK_HAVE_INTERPOSE
    if (check_alloc) {
        uint64_t a = 0u, mp = 0u, th = 0u;
        uint64_t tot = ampk_interpose_total(&a, &mp, &th);
        ampk_interpose_arm(0);
        if (tot != 0u) {
            fprintf(stderr, "[FAIL] vad hot interval allocated: alloc=%llu map=%llu thread=%llu\n",
                    (unsigned long long)a, (unsigned long long)mp, (unsigned long long)th);
            hot_ok = 0;
        }
    }
#endif
    ok = ok && hot_ok && run_vad_seq(mu, 100u, &hu1, NULL, NULL) && (ampk_vad_reset(mu, &e) == AMPK_OK) &&
         run_vad_seq(mu, 100u, &hu2, NULL, NULL) && (hu1 == hu2);

    /* Failed VAD step #1 (NaN PCM on biased model after 10 steps) must leave VAD_STATE unchanged. */
    if (ok) {
        uint64_t dummy = 0u;
        ok = (ampk_vad_reset(mb, &e) == AMPK_OK) && run_vad_seq(mb, 10u, &dummy, NULL, NULL);
        uint64_t st_before = hash_bytes(mb->role_ptr[AMPK_ROLE_VAD_STATE], (size_t)mb->role_size[AMPK_ROLE_VAD_STATE]);
        float bad_pcm[512]; fill_det_pcm(bad_pcm, 512u, 77u);
        bad_pcm[123] = ampk_bits_f32(0x7FC00000u);
        float p_out = 0.25f;
        if (ampk_vad_step(mb, bad_pcm, &p_out, &e) != AMPK_ERR_NONFINITE) ok = 0;
        uint64_t st_after = hash_bytes(mb->role_ptr[AMPK_ROLE_VAD_STATE], (size_t)mb->role_size[AMPK_ROLE_VAD_STATE]);
        if (st_after != st_before || ampk_f32_bits(p_out) != ampk_f32_bits(0.25f)) ok = 0;
    }

    /* Failed VAD step #2 (LSTM gate overflow on ovf_p after step 1 writes non-zero VAD_STATE) leaves VAD_STATE unchanged. */
    if (ok) {
        float p1 = -1.0f, p2 = 0.5f, p3 = -1.0f, p3_clean = -1.0f;
        if (ampk_vad_step(mo, z512, &p1, &e) != AMPK_OK) ok = 0;
        uint64_t st_before = hash_bytes(mo->role_ptr[AMPK_ROLE_VAD_STATE], (size_t)mo->role_size[AMPK_ROLE_VAD_STATE]);
        float hot_pcm[512]; fill_det_pcm(hot_pcm, 512u, 42u);
        if (ok && ampk_vad_step(mo, hot_pcm, &p2, &e) != AMPK_ERR_NONFINITE) ok = 0;
        uint64_t st_after = hash_bytes(mo->role_ptr[AMPK_ROLE_VAD_STATE], (size_t)mo->role_size[AMPK_ROLE_VAD_STATE]);
        if (st_after != st_before || ampk_f32_bits(p2) != ampk_f32_bits(0.5f)) ok = 0;
        if (ok && ampk_vad_step(mo, z512, &p3, &e) != AMPK_OK) ok = 0;
        /* Compare against clean run without failed step 2. */
        if (ok && (ampk_vad_reset(mo, &e) != AMPK_OK || ampk_vad_step(mo, z512, &p1, &e) != AMPK_OK ||
                   ampk_vad_step(mo, z512, &p3_clean, &e) != AMPK_OK ||
                   ampk_f32_bits(p3) != ampk_f32_bits(p3_clean))) ok = 0;
    }

    ampk_close(mb); ampk_close(mu); ampk_close(mo);
    if (!ok) { fprintf(stderr, "[FAIL] vad-e2e failed\n"); return 1; }
    printf("[PASS] vad-e2e sig=%016llx:%016llx v100=%016llx fnv100=%016llx steps=%u\n",
           (unsigned long long)hb1, (unsigned long long)hu1, (unsigned long long)hb100,
           (unsigned long long)hbfnv100, steps);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: speech_harness <diff-ops|whisper-e2e|whisper-state|vad-e2e> ...\n"); return 2; }
    if (strcmp(argv[1], "diff-ops") == 0 && argc == 3) return cmd_diff_ops(argv[2]);
    if (strcmp(argv[1], "whisper-e2e") == 0 && argc == 4) return cmd_whisper_e2e(argv[2], (uint32_t)atoi(argv[3]));
    if (strcmp(argv[1], "whisper-state") == 0) return cmd_whisper_state(argc, argv);
    if (strcmp(argv[1], "vad-e2e") == 0 && argc == 7) {
        return cmd_vad_e2e(argv[2], argv[3], argv[4], (uint32_t)atoi(argv[5]), atoi(argv[6]));
    }
    fprintf(stderr, "unknown or malformed subcommand\n");
    return 2;
}

#else /* AMPK_SPEECH_A64_FREESTANDING */

/* Static 4 MiB BSS slab for freestanding AArch64 execution under qemu-aarch64 (no libc/malloc). */
static uint8_t g_a64_slab[4u * 1024u * 1024u + 65536u];
static float g_a64_pcm[4096];

static void a64_hex64(uint64_t v) {
    static const char hx[] = "0123456789abcdef";
    char s[17];
    for (int i = 15; i >= 0; i--) { s[i] = hx[v & 15u]; v >>= 4; }
    s[16] = '\0';
    hx_puts(1, s);
}

static void a64_i32(int32_t v) {
    char buf[16], out[16];
    if (v < 0) { hx_puts(1, "-"); v = -v; }
    int n = 0; uint32_t u = (uint32_t)v;
    do { buf[n++] = (char)('0' + (u % 10u)); u /= 10u; } while (u > 0u);
    for (int i = 0; i < n; i++) out[i] = buf[n - 1 - i];
    out[n] = '\0';
    hx_puts(1, out);
}

static ampk_model *a64_open_pkg(const char *path, const ampk_tier *tier) {
    char *raw = NULL;
    long n = hx_read_file(path, &raw);
    if (n < (long)AMPK_PREFIX_BYTES || !raw) return NULL;
    const uint8_t *pkg = (const uint8_t *)raw;
    ampk_prefix_info pi; ampk_diag diag; ampk_err err = {0, NULL};
    if (ampk_validate_prefix(pkg, (size_t)n, 0, &pi, &diag) != AMPK_OK) return NULL;
    ampk_open_opts opts; AMPK_MEMSET(&opts, 0, sizeof(opts)); opts.threads = 1u;
    ampk_layout lay;
    uint64_t r0s = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    if (ampk_compute_layout(&pi, &opts, r0s, AMPK_MIN_WORKER_STACK, &lay, NULL, &err) != AMPK_OK) return NULL;
    if (lay.slab_size > 4u * 1024u * 1024u) return NULL;
    uintptr_t p = (uintptr_t)g_a64_slab;
    uint8_t *slab = (uint8_t *)((p + 65535u) & ~(uintptr_t)65535u);
    AMPK_MEMSET(slab, 0, (size_t)lay.slab_size);
    ampk_model *m = (ampk_model *)(void *)slab;
    uint8_t *r1 = slab + lay.r1_off;
    m->slab_base = slab; m->slab_size = lay.slab_size; m->eff_ctx = lay.eff_ctx;
    m->eff_threads = 1u; m->lay = lay; m->pi = pi; m->tier = tier;
    m->r2_static = slab + lay.r2_off;
    m->r3_kv = (lay.r3_size > 0u) ? (slab + lay.r3_off) : NULL;
    m->r4_scratch = slab + lay.r4_off;
    const ampk_section *sm = &pi.sec[0], *st = &pi.sec[pi.idx[AMPK_SEC_TENSORS]];
    const ampk_section *sp = &pi.sec[pi.idx[AMPK_SEC_PLAN]], *smp = &pi.sec[pi.idx[AMPK_SEC_MEMPLAN]];
    const ampk_section *sw = &pi.sec[pi.idx[AMPK_SEC_WEIGHTS]];
    AMPK_MEMCPY(r1 + lay.meta_off, pkg + sm->offset, (size_t)sm->size);
    AMPK_MEMCPY(r1 + lay.tensors_off, pkg + st->offset, (size_t)st->size);
    AMPK_MEMCPY(r1 + lay.plan_off, pkg + sp->offset, (size_t)sp->size);
    AMPK_MEMCPY(r1 + lay.memplan_off, pkg + smp->offset, (size_t)smp->size);
    AMPK_MEMCPY(slab + lay.r5_off, pkg + sw->offset, (size_t)sw->size);
    m->pi.meta = r1 + lay.meta_off; m->meta_sec = m->pi.meta;
    m->tensors_sec = r1 + lay.tensors_off; m->plan_sec = r1 + lay.plan_off;
    m->memplan_sec = r1 + lay.memplan_off; m->weights_base = slab + lay.r5_off; m->weights_size = sw->size;
    if (ampk_validate_tensors(m->tensors_sec, st->size, &m->pi, &diag) != AMPK_OK) return NULL;
    if (ampk_validate_plan_full(m->plan_sec, sp->size, m->memplan_sec, smp->size, m->tensors_sec, st->size,
                                &m->pi, r1 + lay.plan_work_off, (size_t)lay.plan_work_size, &diag) != AMPK_OK) return NULL;
    if (pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        const ampk_section *stk = &pi.sec[pi.idx[AMPK_SEC_TOKENIZER]];
        AMPK_MEMCPY(r1 + lay.tok_off, pkg + stk->offset, (size_t)stk->size);
        if (ampk_validate_tokenizer(&m->pi, r1 + lay.tok_off, stk->size, r1 + lay.rank_bmp_off, lay.rank_bmp_size,
                                    r1 + lay.trie_off, lay.trie_size, &m->tok, &err) != AMPK_OK) return NULL;
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) {
        uint64_t tlen = (sm->size > AMPK_META_PREFIX_BYTES) ? (sm->size - AMPK_META_PREFIX_BYTES) : 0u;
        if (ampk_whisper_parse_meta(m, m->meta_sec + AMPK_META_PREFIX_BYTES, tlen, &err) != AMPK_OK) return NULL;
    }
    if (ampk_init_roles(m, &err) != AMPK_OK) return NULL;
    return m;
}

int hx_main(int argc, char **argv) {
    if (argc != 4) { hx_puts(2, "usage: speech_a64 <whisper|vad> <pkg> <tier>\n"); return 2; }
    const ampk_tier *tier = ampk_find_tier(argv[3]);
    if (!tier) { hx_puts(2, "[FAIL] unknown tier\n"); return 1; }
    ampk_model *m = a64_open_pkg(argv[2], tier);
    if (!m) { hx_puts(2, "[FAIL] a64 open\n"); return 1; }
    ampk_err e = {0, NULL};
    if (argv[1][0] == 'w') {
        uint32_t aw = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
        if (aw > 4096u) { hx_puts(2, "[FAIL] aw > 4096\n"); return 1; }
        fill_det_pcm(g_a64_pcm, aw, 0x13579BDFu);
        if (ampk_audio_encode(m, g_a64_pcm, (int32_t)aw, &e) != AMPK_OK) { hx_puts(2, "[FAIL] enc\n"); return 1; }
        int32_t hdr[8];
        int nh = build_whisper_hdr(m, 0, 0, hdr);
        if (ampk_prefill(m, hdr, nh, &e) != AMPK_OK) { hx_puts(2, "[FAIL] prefill\n"); return 1; }
        int32_t vocab = 0;
        const float *lg = ampk_logits(m, &vocab);
        uint64_t h_lg = hash_f32s(lg, (uint32_t)vocab);
        uint64_t h_kv = ampk_test_model_kv_hash(m);
        uint64_t h_mk = whisper_mask_hash(m);
        ampk_sampling gr = {0.0, 0, 1.0, 0.0, 1.0, 0u};
        int32_t dec[4];
        for (int i = 0; i < 4; i++) {
            if (ampk_decode(m, &gr, &dec[i], &e) != AMPK_OK) { hx_puts(2, "[FAIL] dec\n"); return 1; }
        }
        hx_puts(1, "[PASS] a64-whisper sig="); a64_hex64(h_lg); hx_puts(1, ":");
        a64_hex64(h_kv); hx_puts(1, ":"); a64_hex64(h_mk); hx_puts(1, ":");
        a64_i32(dec[0]); hx_puts(1, ","); a64_i32(dec[1]); hx_puts(1, ",");
        a64_i32(dec[2]); hx_puts(1, ","); a64_i32(dec[3]); hx_puts(1, "\n");
        return 0;
    }
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    for (uint32_t i = 0u; i < 100u; i++) {
        fill_det_pcm(g_a64_pcm, 512u, 0x9E3779B9u + i * 7919u);
        float prob = -1.0f;
        if (ampk_vad_step(m, g_a64_pcm, &prob, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad\n"); return 1; }
        uint32_t bits = ampk_f32_bits(prob);
        ampk_xxh64_update(&st, (const uint8_t *)&bits, 4u);
    }
    uint64_t h1 = ampk_xxh64_final(&st);
    if (ampk_vad_reset(m, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad reset\n"); return 1; }
    ampk_xxh64_init(&st);
    for (uint32_t i = 0u; i < 100u; i++) {
        fill_det_pcm(g_a64_pcm, 512u, 0x9E3779B9u + i * 7919u);
        float prob = -1.0f;
        if (ampk_vad_step(m, g_a64_pcm, &prob, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad2\n"); return 1; }
        uint32_t bits = ampk_f32_bits(prob);
        ampk_xxh64_update(&st, (const uint8_t *)&bits, 4u);
    }
    if (ampk_xxh64_final(&st) != h1) { hx_puts(2, "[FAIL] vad repeat\n"); return 1; }
    hx_puts(1, "[PASS] a64-vad sig="); a64_hex64(h1); hx_puts(1, "\n");
    return 0;
}
#endif
