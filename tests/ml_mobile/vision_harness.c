/* Wave 6 vision (SigLIP + CLIP) differential, E2E, negative and AArch64 test harness
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.4 and 10.2).
 * Built hosted (Clang/GCC/UBSan/ASan + optional alloc_interpose) and freestanding on AArch64
 * (-DAMPK_VISION_A64_FREESTANDING with nolibc_start.c under qemu-aarch64). */
#ifndef AMPK_VISION_A64_FREESTANDING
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

#ifdef AMPK_VISION_A64_FREESTANDING
#include "harness_io.h"
#endif

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

/* Deterministic RGB8 image shared with test_vision.aln, rt_ffi_e2e.aln and the wasm driver: every pixel byte in
 * row-major order is the top byte of s = s * 1664525 + 1013904223 (s starts at seed); row padding bytes are 0xEE. */
static void det_rgb(uint8_t *dst, uint32_t w, uint32_t h, uint32_t stride, uint32_t seed) {
    uint32_t s = seed;
    for (uint32_t y = 0u; y < h; y++) {
        for (uint32_t x = 0u; x < stride; x++) {
            if (x < 3u * w) {
                s = s * 1664525u + 1013904223u;
                dst[(uint64_t)y * stride + x] = (uint8_t)(s >> 24);
            } else {
                dst[(uint64_t)y * stride + x] = 0xEEu;
            }
        }
    }
}

/* The E2E image set: A 97 x 61 (5 padding bytes per row), B image_size x image_size (identity resize), C 5 x 3,
 * D 400 x 7 (2 padding bytes per row). Width 0 means image_size. */
static const uint32_t k_imgs[4][4] = {{97u, 61u, 5u, 1u}, {0u, 0u, 0u, 2u}, {5u, 3u, 0u, 3u}, {400u, 7u, 2u, 4u}};
static uint8_t g_img[65536];

static uint64_t fnv_bits(const float *p, uint32_t n) {
    uint64_t h = 14695981039346656037ull;
    for (uint32_t i = 0u; i < n; i++) h = (h ^ (uint64_t)ampk_f32_bits(p[i])) * 1099511628211ull;
    return h;
}

/* Embed image k of the set; fills its geometry. */
static int embed_img(ampk_model *m, uint32_t k, const float **emb, int32_t *dim, uint32_t *ow, uint32_t *oh,
                     uint32_t *ostride) {
    uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    uint32_t w = k_imgs[k][0] ? k_imgs[k][0] : s, h = k_imgs[k][1] ? k_imgs[k][1] : s;
    uint32_t stride = 3u * w + k_imgs[k][2];
    if ((uint64_t)stride * h > sizeof(g_img)) return AMPK_ERR_ARG;
    det_rgb(g_img, w, h, stride, k_imgs[k][3]);
    ampk_err e = {0, NULL};
    *ow = w; *oh = h; *ostride = stride;
    return ampk_image_embed(m, g_img, (size_t)stride * h, (int32_t)w, (int32_t)h, (int32_t)stride, emb, dim, &e);
}

/* Embed the whole set: xxh64 over every embedding's bytes (sig), plus xxh64 and FNV of image A's embedding. */
static int embed_set(ampk_model *m, uint64_t *sig, uint64_t *xa, uint64_t *fa, int32_t *odim) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    for (uint32_t k = 0u; k < 4u; k++) {
        const float *emb = NULL;
        int32_t dim = 0;
        uint32_t w, h, stride;
        int rc = embed_img(m, k, &emb, &dim, &w, &h, &stride);
        if (rc != AMPK_OK) return rc;
        ampk_xxh64_update(&st, (const uint8_t *)emb, (size_t)dim * 4u);
        if (k == 0u) {
            ampk_xxh64_state sa;
            ampk_xxh64_init(&sa);
            ampk_xxh64_update(&sa, (const uint8_t *)emb, (size_t)dim * 4u);
            *xa = ampk_xxh64_final(&sa);
            *fa = fnv_bits(emb, (uint32_t)dim);
        }
        *odim = dim;
    }
    *sig = ampk_xxh64_final(&st);
    return AMPK_OK;
}

#ifndef AMPK_VISION_A64_FREESTANDING

/* ---- Minimal in-memory ampk_model builder for single-op differential testing ---- */

typedef struct {
    ampk_model m;
    uint8_t meta[256];
    uint8_t tensors[16 + 8 * 64];
    uint8_t plan[16 + 16 + 16 * 32 + 64];
    uint8_t memplan[16 + 8 * 32];
    uint8_t r2[1u << 20];
    uint8_t r4[1u << 16];
    uint8_t weights[1u << 20];
    uint32_t n_ten, n_buf, n_view;
    uint64_t r2_cur, w_cur;
} mini_env;

static void w_u16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)(v >> 8); }
static void w_u32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu); p[3] = (uint8_t)((v >> 24) & 0xFFu);
}
static void w_u64(uint8_t *p, uint64_t v) { w_u32(p, (uint32_t)v); w_u32(p + 4, (uint32_t)(v >> 32)); }

/* Fresh environment with the vision META fields the ops read. */
static void mini_init(mini_env *e, uint32_t arch, uint32_t s, uint32_t ps, uint32_t emb, uint32_t tsrc,
                      uint32_t heads, uint32_t hd, uint32_t out_d) {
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
    w_u32(e->meta + AMPK_M_MODEL_KIND, AMPK_KIND_VISION);
    w_u32(e->meta + AMPK_M_ARCH, arch);
    w_u32(e->meta + AMPK_M_IMAGE_SIZE, s);
    w_u32(e->meta + AMPK_M_PATCH_SIZE, ps);
    w_u32(e->meta + AMPK_M_EMBED, emb);
    w_u32(e->meta + AMPK_M_T_SRC, tsrc);
    w_u32(e->meta + AMPK_M_HEADS, heads);
    w_u32(e->meta + AMPK_M_KV_HEADS, heads);
    w_u32(e->meta + AMPK_M_HEAD_DIM, hd);
    w_u32(e->meta + AMPK_M_EMBEDDING_OUT, out_d);
    w_u32(e->plan + AMPK_P_PROGRAMS, 1u);
}

static uint32_t mini_add_buf(mini_env *e, uint64_t bytes, uint8_t **out_ptr) {
    uint64_t off = (e->r2_cur + 63u) & ~(uint64_t)63u, sz = (bytes + 63u) & ~(uint64_t)63u;
    uint32_t bid = e->n_buf++;
    uint8_t *b = e->memplan + AMPK_MEMPLAN_HEADER + 32u * bid;
    w_u64(b + AMPK_B_OFFSET, off);
    w_u64(b + AMPK_B_SIZE, sz);
    e->r2_cur = off + sz;
    if (out_ptr) *out_ptr = e->r2 + off;
    return bid;
}

static uint32_t mini_add_ten(mini_env *e, uint32_t d0, uint32_t rows, uint8_t **out_ptr) {
    uint64_t off = (e->w_cur + 63u) & ~(uint64_t)63u, bytes = 4ull * d0 * rows;
    uint32_t tid = e->n_ten++;
    uint8_t *t = e->tensors + AMPK_TENSORS_HEADER + 64u * tid;
    w_u32(t + 0u, tid);
    w_u16(t + 4u, AMPK_DT_F32);
    w_u32(t + 16u, d0);
    w_u32(t + 20u, rows);
    w_u64(t + 32u, off);
    w_u64(t + 40u, bytes);
    e->w_cur = off + ((bytes + 63u) & ~(uint64_t)63u);
    *out_ptr = e->weights + off;
    return tid;
}

static uint32_t mini_view(mini_env *e, uint32_t target, uint32_t rows, uint32_t rb) {
    uint32_t vid = e->n_view++;
    uint8_t *v = e->plan + AMPK_PLAN_HEADER + 16u + 32u * vid;
    w_u32(v + AMPK_V_TARGET, target);
    w_u32(v + AMPK_V_MODE, (rows == 1u && !(target & AMPK_VIEW_TENSOR)) ? AMPK_ROWS_ONE : AMPK_ROWS_CONST);
    w_u32(v + AMPK_V_STRIDE, rb);
    w_u32(v + AMPK_V_ROW_BYTES, rb);
    w_u32(v + AMPK_V_ROWS, rows);
    return vid;
}

/* Run a one-op IMAGE_ENCODE program. */
static int mini_run(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs, const uint32_t *ints,
                    uint32_t f0_bits) {
    w_u32(e->plan + AMPK_P_VIEWS, e->n_view);
    w_u32(e->plan + AMPK_P_OPS, 1u);
    uint8_t *o = e->plan + AMPK_PLAN_HEADER + 16u + 32u * e->n_view;
    memset(o, 0, 64u);
    w_u16(o + AMPK_O_OPCODE, op);
    w_u16(o + AMPK_O_FLAGS, fl);
    o[AMPK_O_OPERANDS] = n_ops;
    for (uint8_t k = 0u; k < n_ops; k++) w_u32(o + AMPK_O_VIEWS + 4u * k, vs[k]);
    for (uint32_t k = 0u; k < 6u; k++) w_u32(o + AMPK_O_INTS + 4u * k, ints[k]);
    w_u32(o + AMPK_O_F32, f0_bits);
    e->m.image_first_op = 0u;
    e->m.image_op_count = 1u;
    return ampk_exec_image_encode(&e->m);
}

static int read_f32s(FILE *fp, float *dst, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = ampk_bits_f32(u);
    }
    return 1;
}

static int read_u8s(FILE *fp, uint8_t *dst, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        unsigned int u = 0u;
        if (fscanf(fp, "%x", &u) != 1) return 0;
        dst[i] = (uint8_t)u;
    }
    return 1;
}

static int same_f32(const char *tag, const float *got, const float *want, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        if (ampk_f32_bits(got[i]) != ampk_f32_bits(want[i])) {
            fprintf(stderr, "[FAIL] vision diff %s[%llu]: got 0x%08x want 0x%08x\n", tag, (unsigned long long)i,
                    ampk_f32_bits(got[i]), ampk_f32_bits(want[i]));
            return 0;
        }
    }
    return 1;
}

static int same_u8(const char *tag, const uint8_t *got, const uint8_t *want, uint64_t n) {
    for (uint64_t i = 0u; i < n; i++) {
        if (got[i] != want[i]) {
            fprintf(stderr, "[FAIL] vision diff %s[%llu]: got %u want %u\n", tag, (unsigned long long)i, got[i], want[i]);
            return 0;
        }
    }
    return 1;
}

typedef struct {
    const uint8_t *base;
    uint64_t stride;
} h_rows;

static const uint8_t *h_row(void *ctx, uint32_t y, uint8_t *scratch) {
    (void)scratch;
    const h_rows *r = (const h_rows *)ctx;
    return r->base + (uint64_t)y * r->stride;
}

static float g_want[1u << 18];

/* RESIZE arch s w h stride <rgb h*stride> <want 3ss>. */
static int diff_resize(FILE *fp) {
    unsigned arch = 0, s = 0, w = 0, h = 0, stride = 0;
    if (fscanf(fp, "%u %u %u %u %u", &arch, &s, &w, &h, &stride) != 5) return 0;
    uint8_t *rgb = (uint8_t *)malloc((size_t)stride * h), *want = (uint8_t *)malloc(3u * s * s);
    uint8_t *out = (uint8_t *)malloc(3u * s * s);
    ampk_vis_ws_layout wl;
    ampk_vis_ws(s, &wl);
    uint8_t *ws = (uint8_t *)malloc((size_t)wl.size);
    int ok = rgb && want && out && ws && read_u8s(fp, rgb, (uint64_t)stride * h) && read_u8s(fp, want, 3ull * s * s);
    if (ok) {
        h_rows hr = {rgb, stride};
        int rc = ampk_vis_resize(arch, s, ws, wl.size, h_row, &hr, w, h, out);
        ok = (rc == AMPK_OK) && same_u8("RESIZE", out, want, 3ull * s * s);
        if (rc != AMPK_OK) fprintf(stderr, "[FAIL] RESIZE rc=%d\n", rc);
    }
    free(rgb); free(want); free(out); free(ws);
    return ok;
}

/* IMAGE_NORM arch s <rgb 3ss> <want 3ss floats>. */
static int diff_image_norm(FILE *fp, mini_env *e) {
    unsigned arch = 0, s = 0;
    if (fscanf(fp, "%u %u", &arch, &s) != 2) return 0;
    mini_init(e, arch, s, 1u, 32u, 1u, 1u, 32u, 32u);
    uint8_t *pi = NULL, *po = NULL;
    uint32_t b0 = mini_add_buf(e, 3u * s * s, &pi), b1 = mini_add_buf(e, 12u * s * s, &po);
    if (!read_u8s(fp, pi, 3ull * s * s) || !read_f32s(fp, g_want, 3ull * s * s)) return 0;
    uint32_t vs[2] = {mini_view(e, b0, 1u, 3u * s * s), mini_view(e, b1, 1u, 12u * s * s)};
    uint32_t ints[6] = {0};
    return mini_run(e, AMPK_OP_IMAGE_NORM, 0u, 2u, vs, ints, 0u) == AMPK_OK &&
           same_f32("IMAGE_NORM", (const float *)(const void *)po, g_want, 3ull * s * s);
}

/* PATCH_EMBED s ps n emb bias exp_rc <img> <w> [<bias>] [<want>]. */
static int diff_patch_embed(FILE *fp, mini_env *e) {
    unsigned s = 0, ps = 0, n = 0, emb = 0, bias = 0; int exp_rc = 0;
    if (fscanf(fp, "%u %u %u %u %u %d", &s, &ps, &n, &emb, &bias, &exp_rc) != 6) return 0;
    mini_init(e, 7u, s, ps, emb, n, 1u, 32u, emb);
    uint8_t *pi = NULL, *po = NULL, *pw = NULL, *pb = NULL;
    uint32_t b0 = mini_add_buf(e, 12u * s * s, &pi), b1 = mini_add_buf(e, 4u * n * emb, &po);
    uint32_t k = 3u * ps * ps;
    uint32_t tw = mini_add_ten(e, k, emb, &pw), tb = bias ? mini_add_ten(e, emb, 1u, &pb) : 0u;
    if (!read_f32s(fp, (float *)(void *)pi, 3ull * s * s) || !read_f32s(fp, (float *)(void *)pw, (uint64_t)k * emb)) return 0;
    if (bias && !read_f32s(fp, (float *)(void *)pb, emb)) return 0;
    if (exp_rc == 0 && !read_f32s(fp, g_want, (uint64_t)n * emb)) return 0;
    uint32_t vs[4] = {mini_view(e, b0, 1u, 12u * s * s), mini_view(e, tw | AMPK_VIEW_TENSOR, emb, 4u * k),
                      mini_view(e, b1, n, 4u * emb), bias ? mini_view(e, tb | AMPK_VIEW_TENSOR, 1u, 4u * emb) : 0u};
    uint32_t ints[6] = {n, 0, 0, 0, 0, 0};
    int rc = mini_run(e, AMPK_OP_PATCH_EMBED, bias ? AMPK_OPF_BIAS : 0u, bias ? 4u : 3u, vs, ints, 0u);
    if (rc != exp_rc) { fprintf(stderr, "[FAIL] PATCH_EMBED rc=%d want=%d\n", rc, exp_rc); return 0; }
    return exp_rc != 0 || same_f32("PATCH_EMBED", (const float *)(const void *)po, g_want, (uint64_t)n * emb);
}

/* CLS_PREPEND n emb <in n*emb> <cls emb> <want (n + 1) * emb>. */
static int diff_cls(FILE *fp, mini_env *e) {
    unsigned n = 0, emb = 0;
    if (fscanf(fp, "%u %u", &n, &emb) != 2) return 0;
    mini_init(e, 8u, 32u, 8u, emb, n + 1u, 1u, 32u, emb);
    uint8_t *pi = NULL, *po = NULL, *pc = NULL;
    uint32_t b0 = mini_add_buf(e, 4u * n * emb, &pi), b1 = mini_add_buf(e, 4u * (n + 1u) * emb, &po);
    uint32_t tc = mini_add_ten(e, emb, 1u, &pc);
    if (!read_f32s(fp, (float *)(void *)pi, (uint64_t)n * emb) || !read_f32s(fp, (float *)(void *)pc, emb) ||
        !read_f32s(fp, g_want, (uint64_t)(n + 1u) * emb)) return 0;
    uint32_t vs[3] = {mini_view(e, b0, n, 4u * emb), mini_view(e, tc | AMPK_VIEW_TENSOR, 1u, 4u * emb),
                      mini_view(e, b1, n + 1u, 4u * emb)};
    uint32_t ints[6] = {n, 0, 0, 0, 0, 0};
    return mini_run(e, AMPK_OP_CLS_PREPEND, 0u, 3u, vs, ints, 0u) == AMPK_OK &&
           same_f32("CLS_PREPEND", (const float *)(const void *)po, g_want, (uint64_t)(n + 1u) * emb);
}

/* POOL mode tsrc heads hd exp_rc scale_bits; mode 0/1: <in tsrc*W>; mode 2: <q W> <k tsrc*W> <v tsrc*W>; then
 * <want W> (W = heads * hd = emb). */
static int diff_pool(FILE *fp, mini_env *e) {
    unsigned mode = 0, tsrc = 0, heads = 0, hd = 0, sc = 0; int exp_rc = 0;
    if (fscanf(fp, "%u %u %u %u %d %x", &mode, &tsrc, &heads, &hd, &exp_rc, &sc) != 6) return 0;
    uint32_t wd = heads * hd;
    mini_init(e, 7u, 32u, 8u, wd, tsrc, heads, hd, wd);
    uint8_t *pa = NULL, *pk = NULL, *pv = NULL, *po = NULL, *pq = NULL;
    uint32_t vs[4], ints[6] = {mode, 0, 0, 0, 0, 0};
    int rc;
    if (mode == 2u) {
        uint32_t tq = mini_add_ten(e, wd, 1u, &pq);
        uint32_t bk = mini_add_buf(e, 4u * tsrc * wd, &pk), bv = mini_add_buf(e, 4u * tsrc * wd, &pv);
        uint32_t bo = mini_add_buf(e, 4u * wd, &po);
        if (!read_f32s(fp, (float *)(void *)pq, wd) || !read_f32s(fp, (float *)(void *)pk, (uint64_t)tsrc * wd) ||
            !read_f32s(fp, (float *)(void *)pv, (uint64_t)tsrc * wd)) return 0;
        vs[0] = mini_view(e, tq | AMPK_VIEW_TENSOR, 1u, 4u * wd);
        vs[1] = mini_view(e, bk, tsrc, 4u * wd);
        vs[2] = mini_view(e, bv, tsrc, 4u * wd);
        vs[3] = mini_view(e, bo, 1u, 4u * wd);
        if (exp_rc == 0 && !read_f32s(fp, g_want, wd)) return 0;
        rc = mini_run(e, AMPK_OP_POOL, 0u, 4u, vs, ints, sc);
    } else {
        uint32_t ba = mini_add_buf(e, 4u * tsrc * wd, &pa), bo = mini_add_buf(e, 4u * wd, &po);
        if (!read_f32s(fp, (float *)(void *)pa, (uint64_t)tsrc * wd)) return 0;
        vs[0] = mini_view(e, ba, tsrc, 4u * wd);
        vs[1] = mini_view(e, bo, 1u, 4u * wd);
        if (exp_rc == 0 && !read_f32s(fp, g_want, wd)) return 0;
        rc = mini_run(e, AMPK_OP_POOL, 0u, 2u, vs, ints, 0u);
    }
    if (rc != exp_rc) { fprintf(stderr, "[FAIL] POOL mode %u rc=%d want=%d\n", mode, rc, exp_rc); return 0; }
    return exp_rc != 0 || same_f32("POOL", (const float *)(const void *)po, g_want, wd);
}

/* L2_NORM n exp_rc inplace <in n> [<want n>]. */
static int diff_l2(FILE *fp, mini_env *e) {
    unsigned n = 0, inpl = 0; int exp_rc = 0;
    if (fscanf(fp, "%u %d %u", &n, &exp_rc, &inpl) != 3) return 0;
    mini_init(e, 7u, 32u, 8u, n, 1u, 1u, 32u, n);
    uint8_t *pi = NULL, *po = NULL;
    uint32_t b0 = mini_add_buf(e, 4u * n, &pi), b1 = inpl ? b0 : mini_add_buf(e, 4u * n, &po);
    if (inpl) po = pi;
    if (!read_f32s(fp, (float *)(void *)pi, n) || (exp_rc == 0 && !read_f32s(fp, g_want, n))) return 0;
    uint32_t v0 = mini_view(e, b0, 1u, 4u * n), v1 = inpl ? v0 : mini_view(e, b1, 1u, 4u * n);
    uint32_t vs[2] = {v0, v1}, ints[6] = {n, 0, 0, 0, 0, 0};
    int rc = mini_run(e, AMPK_OP_L2_NORM, 0u, 2u, vs, ints, 0u);
    if (rc != exp_rc) { fprintf(stderr, "[FAIL] L2_NORM rc=%d want=%d\n", rc, exp_rc); return 0; }
    return exp_rc != 0 || same_f32("L2_NORM", (const float *)(const void *)po, g_want, n);
}

/* GELU variant rows n exp_rc <in rows*n> [<want rows*n>]. */
static int diff_gelu(FILE *fp, mini_env *e) {
    unsigned var = 0, rows = 0, n = 0; int exp_rc = 0;
    if (fscanf(fp, "%u %u %u %d", &var, &rows, &n, &exp_rc) != 4) return 0;
    mini_init(e, 7u, 32u, 8u, n, rows, 1u, 32u, n);
    uint8_t *pi = NULL, *po = NULL;
    uint32_t b0 = mini_add_buf(e, 4u * rows * n, &pi), b1 = mini_add_buf(e, 4u * rows * n, &po);
    if (!read_f32s(fp, (float *)(void *)pi, (uint64_t)rows * n) ||
        (exp_rc == 0 && !read_f32s(fp, g_want, (uint64_t)rows * n))) return 0;
    uint32_t vs[2] = {mini_view(e, b0, rows, 4u * n), mini_view(e, b1, rows, 4u * n)};
    uint32_t ints[6] = {n, var, 0, 0, 0, 0};
    int rc = mini_run(e, AMPK_OP_GELU, 0u, 2u, vs, ints, 0u);
    if (rc != exp_rc) { fprintf(stderr, "[FAIL] GELU rc=%d want=%d\n", rc, exp_rc); return 0; }
    return exp_rc != 0 || same_f32("GELU", (const float *)(const void *)po, g_want, (uint64_t)rows * n);
}

/* LAYERNORM dim rows quant exp_rc eps_bits <in rows*dim> <w dim> <b dim> [<want floats or A8 bytes>]. */
static int diff_layernorm(FILE *fp, mini_env *e) {
    unsigned dim = 0, rows = 0, q = 0, eps = 0; int exp_rc = 0;
    if (fscanf(fp, "%u %u %u %d %x", &dim, &rows, &q, &exp_rc, &eps) != 5) return 0;
    mini_init(e, 7u, 32u, 8u, dim, rows, 1u, 32u, dim);
    uint32_t orb = q ? (dim / 32u) * AMPK_A8_32_BYTES : 4u * dim;
    uint8_t *pi = NULL, *po = NULL, *pw = NULL, *pb = NULL;
    uint32_t b0 = mini_add_buf(e, 4u * rows * dim, &pi), b1 = mini_add_buf(e, (uint64_t)orb * rows, &po);
    uint32_t tw = mini_add_ten(e, dim, 1u, &pw), tb = mini_add_ten(e, dim, 1u, &pb);
    if (!read_f32s(fp, (float *)(void *)pi, (uint64_t)rows * dim) || !read_f32s(fp, (float *)(void *)pw, dim) ||
        !read_f32s(fp, (float *)(void *)pb, dim)) return 0;
    static uint8_t want_b[1u << 16];
    if (exp_rc == 0 && !(q ? read_u8s(fp, want_b, (uint64_t)orb * rows) : read_f32s(fp, g_want, (uint64_t)rows * dim))) return 0;
    uint32_t vs[4] = {mini_view(e, b0, rows, 4u * dim), mini_view(e, tw | AMPK_VIEW_TENSOR, 1u, 4u * dim),
                      mini_view(e, b1, rows, orb), mini_view(e, tb | AMPK_VIEW_TENSOR, 1u, 4u * dim)};
    uint32_t ints[6] = {dim, 0, 0, 0, 0, 0};
    int rc = mini_run(e, AMPK_OP_LAYERNORM, (uint16_t)(AMPK_OPF_BIAS | (q ? AMPK_OPF_QUANT_A8_32 : 0u)), 4u, vs, ints, eps);
    if (rc != exp_rc) { fprintf(stderr, "[FAIL] LAYERNORM rc=%d want=%d\n", rc, exp_rc); return 0; }
    if (exp_rc != 0) return 1;
    return q ? same_u8("LAYERNORM_A8", po, want_b, (uint64_t)orb * rows)
             : same_f32("LAYERNORM", (const float *)(const void *)po, g_want, (uint64_t)rows * dim);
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
        int ok = 0;
        if (fscanf(fp, "%31s", op) != 1) break;
        if (strcmp(op, "RESIZE") == 0) ok = diff_resize(fp);
        else if (strcmp(op, "IMAGE_NORM") == 0) ok = diff_image_norm(fp, env);
        else if (strcmp(op, "PATCH_EMBED") == 0) ok = diff_patch_embed(fp, env);
        else if (strcmp(op, "CLS_PREPEND") == 0) ok = diff_cls(fp, env);
        else if (strcmp(op, "POOL") == 0) ok = diff_pool(fp, env);
        else if (strcmp(op, "L2_NORM") == 0) ok = diff_l2(fp, env);
        else if (strcmp(op, "GELU") == 0) ok = diff_gelu(fp, env);
        else if (strcmp(op, "LAYERNORM") == 0) ok = diff_layernorm(fp, env);
        if (!ok) {
            fprintf(stderr, "[FAIL] vision diff-ops failed at case %d (%s)\n", i, op);
            free(env); fclose(fp);
            return 1;
        }
    }
    free(env); fclose(fp);
    printf("[PASS] vision diff-ops: %d cases bit-exact with ref_vision.aln\n", count);
    return 0;
}

/* ---- E2E, argument and state checks ---- */

static int open_hosted(const char *path, uint32_t threads, ampk_model **out) {
    ampk_open_opts o;
    memset(&o, 0, sizeof(o));
    o.threads = threads;
    o.disable_avail_check = 1u;
    o.memory_ceiling = 512ull * 1024ull * 1024ull;
    ampk_err e = {0, NULL};
    int rc = ampk_open_path(path, &o, out, &e);
    if (rc != AMPK_OK) fprintf(stderr, "[FAIL] open %s rc=%d %s\n", path, rc, e.message ? e.message : "");
    return rc;
}

/* Every violated precondition fails AMPK_ERR_ARG, leaves the outputs and the previous embedding untouched. */
static int check_arg_errors(ampk_model *m) {
    uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    const float *emb = NULL;
    int32_t dim = 0;
    uint32_t w, h, st;
    if (embed_img(m, 0u, &emb, &dim, &w, &h, &st) != AMPK_OK) return 0;
    static float snap[4096];
    memcpy(snap, emb, (size_t)dim * 4u);
    const float *sent = (const float *)(uintptr_t)0x10;
    struct { const uint8_t *p; size_t len; int32_t w, h, st; int null_out, null_dim; } c[] = {
        {NULL, (size_t)st * h, (int32_t)w, (int32_t)h, (int32_t)st, 0, 0},
        {g_img, (size_t)st * h, 0, (int32_t)h, (int32_t)st, 0, 0},
        {g_img, (size_t)st * h, (int32_t)w, 0, (int32_t)st, 0, 0},
        {g_img, (size_t)st * h, -3, (int32_t)h, (int32_t)st, 0, 0},
        {g_img, (size_t)st * h, 4097, 1, 3 * 4097, 0, 0},
        {g_img, (size_t)st * h, 1, 4097, 3, 0, 0},
        {g_img, (size_t)st * h, (int32_t)w, (int32_t)h, (int32_t)(3u * w - 1u), 0, 0},
        {g_img, (size_t)st * h, 1, 1, (int32_t)(1u << 20) + 1, 0, 0},
        {g_img, (size_t)(h - 1u) * st + 3u * w - 1u, (int32_t)w, (int32_t)h, (int32_t)st, 0, 0},
        {g_img, (size_t)st * h, (int32_t)w, (int32_t)h, (int32_t)st, 1, 0},
        {g_img, (size_t)st * h, (int32_t)w, (int32_t)h, (int32_t)st, 0, 1},
    };
    for (size_t i = 0u; i < sizeof(c) / sizeof(c[0]); i++) {
        const float *o = sent;
        int32_t d = -7;
        ampk_err e = {0, NULL};
        int rc = ampk_image_embed(m, c[i].p, c[i].len, c[i].w, c[i].h, c[i].st, c[i].null_out ? NULL : &o,
                                  c[i].null_dim ? NULL : &d, &e);
        if (rc != AMPK_ERR_ARG || o != sent || d != -7 || memcmp(snap, emb, (size_t)dim * 4u) != 0) {
            fprintf(stderr, "[FAIL] vision arg case %zu: rc=%d (want ARG) or outputs/embedding changed\n", i, rc);
            return 0;
        }
    }
    (void)s;
    if (ampk_image_embed(NULL, g_img, 1u, 1, 1, 3, &emb, &dim, NULL) != AMPK_ERR_ARG) return 0;
    return 1;
}

/* FNV of the embedding of a w x h det_rgb image (stride bytes per row, seed) in a heap buffer, or 0 on failure:
 * the largest advertised WebAssembly inputs (2,048 by default, 4,096 opt-in) checked against the wasm builds. */
static uint64_t big_fnv(ampk_model *m, uint32_t w, uint32_t h, uint32_t stride, uint32_t seed) {
    uint8_t *img = (uint8_t *)malloc((size_t)stride * h);
    if (!img) return 0u;
    det_rgb(img, w, h, stride, seed);
    const float *emb = NULL;
    int32_t dim = 0;
    ampk_err e = {0, NULL};
    int rc = ampk_image_embed(m, img, (size_t)stride * h, (int32_t)w, (int32_t)h, (int32_t)stride, &emb, &dim, &e);
    uint64_t f = (rc == AMPK_OK) ? fnv_bits(emb, (uint32_t)dim) : 0u;
    free(img);
    return f;
}

/* vision-e2e PKG THREADS [OTHER_PKG]: embedding set signature, statelessness, argument errors, UNSUPPORTED on a
 * non-vision model, the hot-interval allocation count, and the FNVs of the largest WebAssembly inputs. */
static int cmd_vision_e2e(int argc, char **argv) {
    uint32_t threads = (uint32_t)atoi(argv[3]);
    ampk_model *m = NULL;
    if (open_hosted(argv[2], threads, &m) != AMPK_OK) return 1;
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(1);
#endif
    uint64_t sig = 0u, xa = 0u, fa = 0u, sig2 = 0u, xa2 = 0u, fa2 = 0u;
    int32_t dim = 0;
    int rc = embed_set(m, &sig, &xa, &fa, &dim);
    int rc2 = (rc == AMPK_OK) ? embed_set(m, &sig2, &xa2, &fa2, &dim) : rc;
    int args_ok = (rc == AMPK_OK) && check_arg_errors(m);
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(0);
    uint64_t na = 0u, nm = 0u, nt = 0u;
    uint64_t hot = ampk_interpose_total(&na, &nm, &nt);
#else
    uint64_t hot = 0u;
#endif
    if (rc != AMPK_OK || rc2 != AMPK_OK || sig != sig2 || !args_ok) {
        fprintf(stderr, "[FAIL] vision-e2e %s: rc=%d/%d stateless=%d args=%d\n", argv[2], rc, rc2, sig == sig2, args_ok);
        ampk_close(m);
        return 1;
    }
    if (argc == 5) {
        ampk_model *o = NULL;
        const float *emb = NULL;
        int32_t d = 0;
        ampk_err e = {0, NULL};
        if (open_hosted(argv[4], 1u, &o) != AMPK_OK) { ampk_close(m); return 1; }
        det_rgb(g_img, 4u, 4u, 12u, 9u);
        int urc = ampk_image_embed(o, g_img, 48u, 4, 4, 12, &emb, &d, &e);
        ampk_close(o);
        if (urc != AMPK_ERR_UNSUPPORTED) {
            fprintf(stderr, "[FAIL] vision-e2e: ampk_image_embed on a non-vision model rc=%d (want UNSUPPORTED)\n", urc);
            ampk_close(m);
            return 1;
        }
    }
    uint64_t fe = big_fnv(m, 2048u, 2048u, 3u * 2048u + 3u, 5u), ff = big_fnv(m, 4096u, 4096u, 3u * 4096u, 6u);
    ampk_close(m);
    if (fe == 0u || ff == 0u) { fprintf(stderr, "[FAIL] vision-e2e: largest-input embedding failed\n"); return 1; }
    printf("[PASS] vision-e2e sig=%016llx xa=%016llx fa=%016llx fe=%016llx ff=%016llx dim=%d hot_allocs=%llu\n",
           (unsigned long long)sig, (unsigned long long)xa, (unsigned long long)fa, (unsigned long long)fe,
           (unsigned long long)ff, dim, (unsigned long long)hot);
    return 0;
}

/* vision-fault FAULT_PKG GOOD_PKG: a NaN weight fails NONFINITE with outputs untouched and EMBEDDING_OUT zeroed, a
 * second call fails the same way, and an independent good model still embeds. */
static int cmd_vision_fault(const char *fault, const char *good) {
    ampk_model *fm = NULL, *gm = NULL;
    if (open_hosted(fault, 2u, &fm) != AMPK_OK) return 1;
    for (int pass = 0; pass < 2; pass++) {
        const float *o = (const float *)(uintptr_t)0x10;
        int32_t d = -7;
        ampk_err e = {0, NULL};
        det_rgb(g_img, 7u, 5u, 21u, 5u);
        int rc = ampk_image_embed(fm, g_img, 105u, 7, 5, 21, &o, &d, &e);
        const float *eo = (const float *)(const void *)fm->role_ptr[AMPK_ROLE_EMBEDDING_OUT];
        uint32_t n = ampk_meta32(&fm->pi, AMPK_M_EMBEDDING_OUT);
        int zero = 1;
        for (uint32_t i = 0u; i < n; i++) zero = zero && ampk_f32_bits(eo[i]) == 0u;
        if (rc != AMPK_ERR_NONFINITE || o != (const float *)(uintptr_t)0x10 || d != -7 || !zero) {
            fprintf(stderr, "[FAIL] vision-fault pass %d: rc=%d zero=%d\n", pass, rc, zero);
            ampk_close(fm);
            return 1;
        }
    }
    ampk_close(fm);
    if (open_hosted(good, 1u, &gm) != AMPK_OK) return 1;
    uint64_t sig = 0u, xa = 0u, fa = 0u;
    int32_t dim = 0;
    int rc = embed_set(gm, &sig, &xa, &fa, &dim);
    ampk_close(gm);
    if (rc != AMPK_OK) { fprintf(stderr, "[FAIL] vision-fault: good model rc=%d\n", rc); return 1; }
    printf("[PASS] vision-fault: NaN weight -> NONFINITE twice, outputs untouched, EMBEDDING_OUT zeroed\n");
    return 0;
}

/* The FFI hex entry points (ampk_ffi.c exports them for language bindings, outside the public header). */
extern int32_t ampk_ffi_open(const char *path, uint32_t weights_mode, uint32_t max_ctx, uint32_t threads,
                             uint64_t memory_ceiling, uint32_t disable_avail);
extern int32_t ampk_ffi_close(int32_t handle);
extern int32_t ampk_ffi_image_embed_hex(int32_t handle, const char *hex, int32_t w, int32_t h);
extern int32_t ampk_ffi_image_embed_raw(int32_t handle, const uint8_t *rgb, int64_t byte_len, int32_t w, int32_t h);
extern int64_t ampk_ffi_embed_bits(int32_t handle, int32_t idx);

/* vision-ffi PKG NON_VISION_PKG: rejected ampk_ffi_image_embed_hex / ampk_ffi_image_embed_raw calls return
 * -AMPK_ERR_ARG and keep the previous embedding readable bit for bit; raw RGB8 with embedded 0x00 bytes matches
 * hex bit for bit; a non-vision handle returns -AMPK_ERR_UNSUPPORTED before any argument check. */
static int cmd_vision_ffi(const char *pkg, const char *other) {
    int32_t hv = ampk_ffi_open(pkg, 0u, 0u, 1u, 512ull << 20, 1u), ho = ampk_ffi_open(other, 0u, 0u, 1u, 512ull << 20, 1u);
    if (hv < 0 || ho < 0) { fprintf(stderr, "[FAIL] vision-ffi: open rc=%d/%d\n", hv, ho); return 1; }
    static const uint8_t nul_rgb[12] = {0x00, 0x11, 0x22, 0x00, 0x00, 0x55, 0xaa, 0x00, 0xcc, 0x00, 0xee, 0x00};
    int32_t dim_h = ampk_ffi_image_embed_hex(hv, "001122000055aa00cc00ee00", 2, 2);
    int64_t bh0 = dim_h > 0 ? ampk_ffi_embed_bits(hv, 0) : -1;
    int64_t bhl = dim_h > 0 ? ampk_ffi_embed_bits(hv, dim_h - 1) : -1;
    int32_t dim_r = ampk_ffi_image_embed_raw(hv, nul_rgb, 12, 2, 2);
    if (dim_h <= 0 || dim_r != dim_h || ampk_ffi_embed_bits(hv, 0) != bh0 || ampk_ffi_embed_bits(hv, dim_r - 1) != bhl) {
        fprintf(stderr, "[FAIL] vision-ffi raw/hex 0x00 parity: dim=%d/%d\n", dim_h, dim_r);
        ampk_ffi_close(hv);
        ampk_ffi_close(ho);
        return 1;
    }
    int32_t dim = ampk_ffi_image_embed_hex(hv, "112233", 1, 1);
    int64_t b0 = dim > 0 ? ampk_ffi_embed_bits(hv, 0) : -1, bl = dim > 0 ? ampk_ffi_embed_bits(hv, dim - 1) : -1;
    static const struct { const char *hex; int32_t w, h; } bad[] = {
        {"112233", 0, 1}, {"112233", 1, 0}, {"112233", -1, 1}, {"112233", 4097, 1}, {NULL, 1, 1},
        {"11223g", 1, 1}, {"11223", 1, 1}, {"1122334", 1, 1}, {"112233", 2, 1},
    };
    int ok = dim > 0 && b0 >= 0 && bl >= 0;
    for (size_t i = 0u; ok && i < sizeof(bad) / sizeof(bad[0]); i++) {
        int32_t rc = ampk_ffi_image_embed_hex(hv, bad[i].hex, bad[i].w, bad[i].h);
        if (rc != -AMPK_ERR_ARG || ampk_ffi_embed_bits(hv, 0) != b0 || ampk_ffi_embed_bits(hv, dim - 1) != bl) {
            fprintf(stderr, "[FAIL] vision-ffi ARG case %zu: rc=%d or the previous embedding changed\n", i, rc);
            ok = 0;
        }
    }
    static const struct { const uint8_t *p; int64_t n; int32_t w, h; } bad_raw[] = {
        {nul_rgb, 3, 0, 1}, {nul_rgb, 3, 1, 0}, {nul_rgb, 3, -1, 1}, {nul_rgb, 3, 4097, 1},
        {NULL, 3, 1, 1}, {nul_rgb, 2, 1, 1}, {nul_rgb, 4, 1, 1}, {nul_rgb, -3, 1, 1},
    };
    for (size_t i = 0u; ok && i < sizeof(bad_raw) / sizeof(bad_raw[0]); i++) {
        int32_t rc = ampk_ffi_image_embed_raw(hv, bad_raw[i].p, bad_raw[i].n, bad_raw[i].w, bad_raw[i].h);
        if (rc != -AMPK_ERR_ARG || ampk_ffi_embed_bits(hv, 0) != b0 || ampk_ffi_embed_bits(hv, dim - 1) != bl) {
            fprintf(stderr, "[FAIL] vision-ffi raw ARG case %zu: rc=%d or the previous embedding changed\n", i, rc);
            ok = 0;
        }
    }
    int32_t u1 = ampk_ffi_image_embed_hex(ho, "112233", 1, 1), u2 = ampk_ffi_image_embed_hex(ho, "112233", 0, 1);
    int32_t u3 = ampk_ffi_image_embed_hex(ho, NULL, 0, 0);
    int32_t ur1 = ampk_ffi_image_embed_raw(ho, nul_rgb, 12, 2, 2), ur2 = ampk_ffi_image_embed_raw(ho, NULL, 0, 0, 0);
    int64_t ub = ampk_ffi_embed_bits(ho, 0);
    if (ok && (u1 != -AMPK_ERR_UNSUPPORTED || u2 != -AMPK_ERR_UNSUPPORTED || u3 != -AMPK_ERR_UNSUPPORTED ||
               ur1 != -AMPK_ERR_UNSUPPORTED || ur2 != -AMPK_ERR_UNSUPPORTED || ub != -AMPK_ERR_ARG)) {
        fprintf(stderr, "[FAIL] vision-ffi wrong kind: rc=%d/%d/%d/%d/%d bits=%lld\n", u1, u2, u3, ur1, ur2, (long long)ub);
        ok = 0;
    }
    ampk_ffi_close(hv);
    ampk_ffi_close(ho);
    if (!ok) return 1;
    printf("[PASS] vision-ffi: %zu hex + %zu raw rejected requests -> ARG with previous embedding intact (bits %08llx), "
           "raw 0x00 parity exact, non-vision -> UNSUPPORTED before argument checks\n",
           sizeof(bad) / sizeof(bad[0]), sizeof(bad_raw) / sizeof(bad_raw[0]), (unsigned long long)b0);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: vision_harness <diff-ops|vision-e2e|vision-fault|vision-ffi> ...\n"); return 2; }
    if (strcmp(argv[1], "diff-ops") == 0 && argc == 3) return cmd_diff_ops(argv[2]);
    if (strcmp(argv[1], "vision-e2e") == 0 && (argc == 4 || argc == 5)) return cmd_vision_e2e(argc, argv);
    if (strcmp(argv[1], "vision-fault") == 0 && argc == 4) return cmd_vision_fault(argv[2], argv[3]);
    if (strcmp(argv[1], "vision-ffi") == 0 && argc == 4) return cmd_vision_ffi(argv[2], argv[3]);
    fprintf(stderr, "unknown or malformed subcommand\n");
    return 2;
}

#else /* AMPK_VISION_A64_FREESTANDING */

/* Static 4 MiB BSS slab for freestanding AArch64 execution under qemu-aarch64 (no libc/malloc). */
static uint8_t g_a64_slab[4u * 1024u * 1024u + 65536u];

static void a64_hex64(uint64_t v) {
    static const char hx[] = "0123456789abcdef";
    char s[17];
    for (int i = 15; i >= 0; i--) { s[i] = hx[v & 15u]; v >>= 4; }
    s[16] = '\0';
    hx_puts(1, s);
}

/* Copy the validated sections of a package into a single-thread slab, as speech_harness.c does. */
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
    m->slab_base = slab; m->slab_size = lay.slab_size; m->eff_threads = 1u; m->lay = lay; m->pi = pi; m->tier = tier;
    m->r2_static = slab + lay.r2_off;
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
    if (ampk_init_roles(m, &err) != AMPK_OK) return NULL;
    return m;
}

int hx_main(int argc, char **argv) {
    if (argc != 3) { hx_puts(2, "usage: vision_a64 <pkg> <tier>\n"); return 2; }
    const ampk_tier *tier = ampk_find_tier(argv[2]);
    if (!tier) { hx_puts(2, "[FAIL] unknown tier\n"); return 1; }
    ampk_model *m = a64_open_pkg(argv[1], tier);
    if (!m) { hx_puts(2, "[FAIL] a64 open\n"); return 1; }
    uint64_t sig = 0u, xa = 0u, fa = 0u;
    int32_t dim = 0;
    if (embed_set(m, &sig, &xa, &fa, &dim) != AMPK_OK) { hx_puts(2, "[FAIL] a64 embed\n"); return 1; }
    hx_puts(1, "[PASS] a64-vision sig="); a64_hex64(sig); hx_puts(1, "\n");
    return 0;
}
#endif
