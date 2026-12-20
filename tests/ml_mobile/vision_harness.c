/* Wave 6 vision (SigLIP + CLIP) single-op differential, white-box bridge, and AArch64 test harness
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.4 and 10.2).
 * Built in three modes:
 *   - Default hosted: single-op white-box `diff-ops` tester (using mlm_mini_env.h).
 *   - `-DAMPK_VISION_WB_BRIDGE`: minimal white-box getters + LP64 _Static_assert pins linked with
 *     pure-Alien `tests/ml_mobile/rt_vision_e2e.aln` (which owns all hosted E2E, negative, zero-alloc,
 *     and fault checks).
 *   - `-DAMPK_VISION_A64_FREESTANDING`: zero-libc AArch64 `hx_main` under qemu-aarch64. */
#if defined(AMPK_VISION_WB_BRIDGE)
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_rt_internal.h"

/* Compile-time LP64 ABI & enum pins verified against tests/ml_mobile/rt_vision_e2e.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5,
               "ampk status enum ABI pin");
_Static_assert(AMPK_WEIGHTS_COPY == 0 && AMPK_VIS_MAX_EDGE == 4096u && AMPK_VIS_MAX_STRIDE == 1048576u &&
               sizeof(void *) == 8 && sizeof(size_t) == 8, "vision ABI and image limit pin");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8,
               "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

uint32_t ampk_wb_vis_image_size(const ampk_model *m) {
    return m ? ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE) : 0u;
}

int ampk_wb_vis_emb_zero(const ampk_model *m) {
    if (!m || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]) return 0;
    const float *eo = (const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT];
    uint32_t n = ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT);
    if (n == 0u) return 0;
    for (uint32_t i = 0u; i < n; i++) {
        if (ampk_f32_bits(eo[i]) != 0u) return 0;
    }
    return 1;
}

int ampk_wb_vis_emb_poison(ampk_model *m) {
    if (!m || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]) return 0;
    float *eo = (float *)(void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT];
    uint32_t n = ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT);
    if (n == 0u) return 0;
    for (uint32_t i = 0u; i < n; i++) eo[i] = 1.0f;
    return 1;
}

int ampk_wb_interpose_enabled(void) {
#ifdef AMPK_HAVE_INTERPOSE
    return 1;
#else
    return 0;
#endif
}

void ampk_wb_interpose_arm(int on) {
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(on);
#else
    (void)on;
#endif
}

uint64_t ampk_wb_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread) {
#ifdef AMPK_HAVE_INTERPOSE
    return ampk_interpose_total(out_alloc, out_map, out_thread);
#else
    if (out_alloc) *out_alloc = 0u;
    if (out_map) *out_map = 0u;
    if (out_thread) *out_thread = 0u;
    return 0u;
#endif
}

#elif !defined(AMPK_VISION_A64_FREESTANDING)

#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

/* ---- Minimal in-memory ampk_model builder for single-op differential testing ---- */

#define MLM_MINI_R2_BYTES (1u << 20)
#define MLM_MINI_R4_BYTES (1u << 16)
#define MLM_MINI_W_BYTES  (1u << 20)
#include "mlm_mini_env.h"

/* Fresh environment with the vision META fields the ops read. */
static void mini_init(mini_env *e, uint32_t arch, uint32_t s, uint32_t ps, uint32_t emb, uint32_t tsrc,
                      uint32_t heads, uint32_t hd, uint32_t out_d) {
    mini_init_base(e);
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
}

static uint32_t mini_add_ten(mini_env *e, uint32_t d0, uint32_t rows, uint8_t **out_ptr) {
    return mini_add_ten_raw(e, AMPK_DT_F32, d0, rows, NULL, 4ull * d0 * rows, out_ptr);
}

static uint32_t mini_view(mini_env *e, uint32_t target, uint32_t rows, uint32_t rb) {
    return mini_add_view(e, target, rows, rb, rb);
}

/* Run a one-op IMAGE_ENCODE program. */
static int mini_run(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs, const uint32_t *ints,
                    uint32_t f0_bits) {
    mini_write_op(e, op, fl, n_ops, vs, ints, f0_bits);
    e->m.image_first_op = 0u;
    e->m.image_op_count = 1u;
    return ampk_exec_image_encode(&e->m);
}

#define read_f32s mini_read_f32s
#define read_u8s mini_read_u8s
#define same_f32 mini_check_f32
#define same_u8 mini_check_u8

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
        if (fscanf(fp, "%31s", op) != 1) {
            fprintf(stderr, "[FAIL] vision diff-ops truncated at case %d/%d\n", i, count);
            free(env); fclose(fp);
            return 1;
        }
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

int main(int argc, char **argv) {
    if (argc == 3 && strcmp(argv[1], "diff-ops") == 0) return cmd_diff_ops(argv[2]);
    fprintf(stderr, "usage: vision_harness diff-ops <vectors.txt>\n");
    return 2;
}

#else /* AMPK_VISION_A64_FREESTANDING */

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "harness_io.h"
#include "mlm_a64_slab.h"

static const uint32_t k_imgs[4][4] = {{97u, 61u, 5u, 1u}, {0u, 0u, 0u, 2u}, {5u, 3u, 0u, 3u}, {400u, 7u, 2u, 4u}};
static uint8_t g_img[65536];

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

static int embed_set(ampk_model *m, uint64_t *sig) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    for (uint32_t k = 0u; k < 4u; k++) {
        uint32_t w = k_imgs[k][0] ? k_imgs[k][0] : s, h = k_imgs[k][1] ? k_imgs[k][1] : s;
        uint32_t stride = 3u * w + k_imgs[k][2];
        if ((uint64_t)stride * h > sizeof(g_img)) return AMPK_ERR_ARG;
        det_rgb(g_img, w, h, stride, k_imgs[k][3]);
        const float *emb = NULL;
        int32_t dim = 0;
        ampk_err e = {0, NULL};
        int rc = ampk_image_embed(m, g_img, (size_t)stride * h, (int32_t)w, (int32_t)h, (int32_t)stride, &emb, &dim, &e);
        if (rc != AMPK_OK) return rc;
        ampk_xxh64_update(&st, (const uint8_t *)emb, (size_t)dim * 4u);
    }
    *sig = ampk_xxh64_final(&st);
    return AMPK_OK;
}

int hx_main(int argc, char **argv) {
    if (argc != 3) { hx_puts(2, "usage: vision_a64 <pkg> <tier>\n"); return 2; }
    const ampk_tier *tier = ampk_find_tier(argv[2]);
    if (!tier) { hx_puts(2, "[FAIL] unknown tier\n"); return 1; }
    ampk_model *m = a64_open_pkg(argv[1], tier);
    if (!m) { hx_puts(2, "[FAIL] a64 open\n"); return 1; }
    uint64_t sig = 0u;
    if (embed_set(m, &sig) != AMPK_OK) { hx_puts(2, "[FAIL] a64 embed\n"); return 1; }
    hx_puts(1, "[PASS] a64-vision sig="); a64_hex64(sig); hx_puts(1, "\n");
    return 0;
}
#endif
