/* AMPK vision executors: thin target-uniform C11 orchestration forwarding AMPK-RS1 resize,
 * IMAGE_NORM, PATCH_EMBED gather, POOL_MEAN, and L2_NORM to lib/ml_mobile_vision_native.aln. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#define VI_META(m, k) ampk_meta32(&(m)->pi, (k))
#define VI_F32(m, v, r) ampk_view_f32_row((m), (v), (r))
#define VI_TEN(m, v) ampk_view_ten_f32((m), (v))

AMPK_INTERNAL int64_t ampk_vis_e10_axis_coefs(int64_t n, int64_t big_n, int64_t o, int64_t kmax, AMPK_RW, AMPK_RW);
AMPK_INTERNAL int64_t ampk_vis_e10_hrow(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, int64_t s, int64_t km);
AMPK_INTERNAL int64_t ampk_vis_e10_vrow(AMPK_RO, AMPK_RO, AMPK_RW, int64_t rb, int64_t sl0, int64_t km, int64_t ylen);
AMPK_INTERNAL int64_t ampk_vis_e10_image_norm(AMPK_RO, AMPK_RW, AMPK_RW, int64_t s, int64_t is_clip);
AMPK_INTERNAL int64_t ampk_vis_e10_patch_gather(AMPK_RO, AMPK_RW, int64_t s, int64_t ps, int64_t p0);
AMPK_INTERNAL int64_t ampk_vis_e10_pool_mean(AMPK_RO, AMPK_RW, int64_t emb, int64_t tsrc, int64_t stride);
AMPK_INTERNAL int64_t ampk_vis_e10_l2_norm(AMPK_RO, AMPK_RW);

#if defined(__aarch64__) || defined(__wasm_simd128__)
/* 4-byte SIMD vertical bicubic tap accumulate + Q22 clip8 store (bit-exact with vi_clip8). */
static inline void vi_vrow4_simd(const uint8_t *ring, size_t rb, size_t b, uint32_t sl0, uint32_t km, const int32_t *yk, uint32_t ylen, uint8_t *dst) {
#if defined(__aarch64__)
    int64x2_t a0 = vdupq_n_s64(1ll << 21), a1 = a0;
#else
    v128_t a0 = wasm_i64x2_splat(1ll << 21), a1 = a0;
#endif
    for (uint32_t i = 0u, sl = sl0; i < ylen; i++) {
        const uint8_t *rp = ring + (size_t)sl * rb + b;
#if defined(__aarch64__)
        uint32_t w4; AMPK_MEMCPY(&w4, rp, 4); int32x2_t vk = vdup_n_s32(yk[i]);
        int32x4_t s32 = vreinterpretq_s32_u32(vmovl_u16(vget_low_u16(vmovl_u8(vreinterpret_u8_u32(vdup_n_u32(w4))))));
        a0 = vmlal_s32(a0, vget_low_s32(s32), vk); a1 = vmlal_s32(a1, vget_high_s32(s32), vk);
#else
        v128_t s32 = wasm_u32x4_extend_low_u16x8(wasm_u16x8_extend_low_u8x16(wasm_v128_load32_zero(rp))), vk = wasm_i32x4_splat(yk[i]);
        a0 = wasm_i64x2_add(a0, wasm_i64x2_extmul_low_i32x4(s32, vk)); a1 = wasm_i64x2_add(a1, wasm_i64x2_extmul_high_i32x4(s32, vk));
#endif
        sl = (sl + 1u == km) ? 0u : sl + 1u;
    }
#if defined(__aarch64__)
    int32x4_t v32 = vcombine_s32(vqshrn_n_s64(a0, AMPK_VIS_COEF_BITS), vqshrn_n_s64(a1, AMPK_VIS_COEF_BITS));
    uint32_t out4 = vget_lane_u32(vreinterpret_u32_u8(vqmovun_s16(vcombine_s16(vqmovn_s32(v32), vqmovn_s32(v32)))), 0);
    AMPK_MEMCPY(dst + b, &out4, 4);
#else
    v128_t v32 = wasm_i32x4_shuffle(wasm_i64x2_shr(a0, AMPK_VIS_COEF_BITS), wasm_i64x2_shr(a1, AMPK_VIS_COEF_BITS), 0, 2, 4, 6);
    v128_t v16 = wasm_i16x8_narrow_i32x4(v32, v32); wasm_v128_store32_lane(dst + b, wasm_u8x16_narrow_i16x8(v16, v16), 0);
#endif
}
#endif

/* Resize and crop w x h source into out (s x s x 3 HWC) using AMPK-RS1 inside workspace ws. */
AMPK_COLD_OP int ampk_vis_resize(uint32_t arch, uint32_t s, uint8_t *ws, uint64_t ws_size,
                                 ampk_img_row_fn row, void *ctx, uint32_t w, uint32_t h, uint8_t *out) {
    uint32_t km = ampk_vis_kmax(s); ampk_vis_ws_layout wl; ampk_vis_ws(s, &wl);
    if (ws_size < wl.size) return AMPK_ERR_BACKEND;
    uint8_t *xmin_b = ws + wl.xmin_off, *xlen_b = ws + wl.xlen_off, *xk_b = ws + wl.xk_off, *yk_b = ws + wl.yk_off;
    uint8_t *ring = ws + wl.ring_off, *rowbuf = ws + wl.row_off;
    uint32_t *xlen = (uint32_t *)(void *)xlen_b;
    uint64_t fw, fh, x0, y0; ampk_vis_geometry(arch, s, w, h, &fw, &fh, &x0, &y0);
    int64_t km4 = (int64_t)(4ull * km), s4 = (int64_t)(4ull * s), xk_len = (int64_t)(4ull * s * km);
    for (uint32_t j = 0u; j < s; j++) {
        xlen[j] = (uint32_t)ampk_vis_e10_axis_coefs(w, (int64_t)fw, (int64_t)(x0 + j), km,
                                                    xmin_b + (size_t)j * 4u, 4, xk_b + (size_t)j * (size_t)km4, km4);
        if (xlen[j] == 0u) return AMPK_ERR_BACKEND;
    }
    size_t rb = 3u * (size_t)s; int64_t ring_len = (int64_t)(rb * km), src_len = (int64_t)(3ull * w);
    for (uint32_t r = 0u, next_y = 0u; r < s; r++) {
        uint32_t ymin = 0u;
        uint32_t ylen = (uint32_t)ampk_vis_e10_axis_coefs(h, (int64_t)fh, (int64_t)(y0 + r), km,
                                                          (uint8_t *)(void *)&ymin, 4, yk_b, km4);
        if (ylen == 0u) return AMPK_ERR_BACKEND;
        if (next_y < ymin) next_y = ymin;
        for (; next_y < ymin + ylen; next_y++) {
            const uint8_t *src = row(ctx, next_y, rowbuf); if (!src) return AMPK_ERR_ARG;
            if (!ampk_vis_e10_hrow(xmin_b, s4, xlen_b, s4, xk_b, xk_len, src, src_len,
                                   ring + (size_t)(next_y % km) * rb, (int64_t)rb, s, km)) return AMPK_ERR_BACKEND;
        }
#if defined(__aarch64__) || defined(__wasm_simd128__)
        /* Widening Q22 taps and saturating narrows are not portable v128 operations. */
        if (rb >= 4u) {
            /* Overlap the final store for odd widths. The input ring never aliases the output. */
            for (size_t b = 0; b < rb; b += 4u)
                vi_vrow4_simd(ring, rb, b + 4u > rb ? rb - 4u : b, ymin % km, km,
                              (const int32_t *)(const void *)yk_b, ylen, out + r * rb);
            continue;
        }
#endif
        if (!ampk_vis_e10_vrow(ring, ring_len, yk_b, km4, out + (size_t)r * rb, (int64_t)rb,
                               (int64_t)rb, ymin % km, km, ylen)) return AMPK_ERR_BACKEND;
    }
    return AMPK_OK;
}

/* Op 30: IMAGE_NORM of RGB_IN (HWC u8) into CHW planar F32 with pinned arch mean/std. */
AMPK_COLD_OP static int exec_image_norm(const ampk_model *m, const uint32_t *v) {
    uint32_t s = VI_META(m, AMPK_M_IMAGE_SIZE); int clip = VI_META(m, AMPK_M_ARCH) == AMPK_ARCH_CLIP;
    int64_t n3 = (int64_t)(3ull * (uint64_t)s * s);
    float lut[256];
    return (int)ampk_vis_e10_image_norm(ampk_view_buf_row(m, v[0], 0u), n3, VI_F32(m, v[1], 0u), n3, lut, 256, s, clip);
}

typedef struct { const ampk_model *m; const float *w, *bias; const float *const *pptrs; float *const *outs; uint32_t mt, kdim, emb; } patch_ctx;
AMPK_COLD_OP static int patch_o_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const patch_ctx *c = (const patch_ctx *)p; uint32_t o_end = (end * 4u > c->emb) ? c->emb : (end * 4u);
    return ampk_gemm_f32_4x4_tile(c->m, c->w, c->bias, c->pptrs, c->outs, c->mt, begin * 4u, o_end, c->kdim, 0.0f);
}

/* Op 31: PATCH_EMBED (weight [3*ps*ps, emb] F32, optional bias, up to 32 gathered patches in R4 scratch). */
AMPK_COLD_OP static int exec_patch_embed(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n_patches) {
    uint32_t s = VI_META(m, AMPK_M_IMAGE_SIZE), ps = VI_META(m, AMPK_M_PATCH_SIZE), emb = VI_META(m, AMPK_M_EMBED), kdim = 3u * ps * ps;
    const float *img = VI_F32(m, v[0], 0u), *pptrs[32]; float *outs[32];
    patch_ctx c = {m, VI_TEN(m, v[1]), (fl & AMPK_OPF_BIAS) ? VI_TEN(m, v[3]) : NULL, pptrs, outs, 0u, kdim, emb};
    int use_ws = m->lay.vis_ws_size > m->lay.per_thread_scratch;
    float *pbuf = (float *)(void *)(use_ws ? (m->r4_scratch + m->lay.vis_ws_off) : m->r4_scratch);
    uint64_t pcap = use_ws ? m->lay.vis_ws_size : m->lay.per_thread_scratch, pbytes = (uint64_t)kdim * sizeof(float);
    uint32_t max_b = (pbytes > 0u) ? (uint32_t)(pcap / pbytes) : 1u;
    if (max_b < 1u) max_b = 1u; else if (max_b > 32u) max_b = 32u;
    int64_t img_len = (int64_t)(3ull * (uint64_t)s * s);
    for (uint32_t p0 = 0u; p0 < n_patches; p0 += max_b) {
        uint32_t mt = (n_patches - p0 < max_b) ? (n_patches - p0) : max_b;
        for (uint32_t pk = 0u; pk < mt; pk++) {
            float *pt = pbuf + (size_t)pk * kdim;
            if (!ampk_vis_e10_patch_gather(img, img_len, pt, kdim, s, ps, p0 + pk)) return AMPK_ERR_BACKEND;
            pptrs[pk] = pt; outs[pk] = VI_F32(m, v[2], p0 + pk);
        }
        c.mt = mt; int rc = ampk_run_par(m, (emb + 3u) / 4u, patch_o_worker, &c); if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Ops 32/33/34: CLS_PREPEND, POOL (CLS / 8-partial mean / attention probe), and L2_NORM. */
AMPK_COLD_OP static int exec_cls_prepend(const ampk_model *m, const uint32_t *v, uint32_t n) {
    size_t row_b = (size_t)VI_META(m, AMPK_M_EMBED) * sizeof(float);
    AMPK_MEMCPY(ampk_view_buf_row(m, v[2], 0u), VI_TEN(m, v[1]), row_b);
    for (uint32_t r = 0u; r < n; r++) AMPK_MEMCPY(ampk_view_buf_row(m, v[2], r + 1u), ampk_view_buf_row(m, v[0], r), row_b);
    return AMPK_OK;
}
AMPK_COLD_OP static int exec_pool(const ampk_model *m, const uint32_t *v, uint32_t mode, float scale) {
    uint32_t emb = VI_META(m, AMPK_M_EMBED), tsrc = VI_META(m, AMPK_M_T_SRC);
    if (mode == AMPK_POOL_PROBE) return ampk_full_attn(m, 0u, VI_TEN(m, v[0]), v[1], v[2], v[3], 1u, scale);
    float *out = VI_F32(m, v[1], 0u); const uint8_t *base = ampk_view_buf_row(m, v[0], 0u);
    if (mode == AMPK_POOL_CLS) { AMPK_MEMCPY(out, base, (size_t)emb * sizeof(float)); return AMPK_OK; }
    size_t stride = (tsrc > 1u) ? (size_t)(ampk_view_buf_row(m, v[0], 1u) - base) : 0u;
    int64_t blen = (int64_t)((tsrc > 1u ? (uint64_t)(tsrc - 1u) * stride : 0ull) + (uint64_t)emb * sizeof(float));
    return (int)ampk_vis_e10_pool_mean(base, blen, out, (int64_t)emb, emb, tsrc, (int64_t)stride);
}
AMPK_COLD_OP static int exec_l2_norm(const ampk_model *m, const uint32_t *v, uint32_t dim) {
    return (int)ampk_vis_e10_l2_norm(VI_F32(m, v[0], 0u), (int64_t)dim, VI_F32(m, v[1], 0u), (int64_t)dim);
}

/* Execute the IMAGE_ENCODE program over RGB_IN. */
AMPK_COLD_OP int ampk_exec_image_encode(ampk_model *m) {
    const uint8_t *ops_base = ampk_plan_ops_base(m);
    for (uint32_t idx = 0u; idx < m->image_op_count; idx++) {
        ampk_op_rec r; ampk_decode_op_rec(ops_base + 64ull * (m->image_first_op + idx), &r); int rc;
        switch (r.op) {
            case AMPK_OP_IMAGE_NORM:  rc = exec_image_norm(m, r.v); break;
            case AMPK_OP_PATCH_EMBED: rc = exec_patch_embed(m, r.fl, r.v, r.i[0]); break;
            case AMPK_OP_CLS_PREPEND: rc = exec_cls_prepend(m, r.v, r.i[0]); break;
            case AMPK_OP_POOL:        rc = exec_pool(m, r.v, r.i[0], r.f0); break;
            case AMPK_OP_L2_NORM:     rc = exec_l2_norm(m, r.v, r.i[0]); break;
            default:                  rc = ampk_exec_encoder_common_op(m, &r); break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

typedef struct { ampk_model *m; ampk_img_row_fn row; void *ctx; uint32_t w, h; } embed_fenv_ctx;
AMPK_COLD_OP static int embed_fenv_body(void *p) {
    embed_fenv_ctx *c = (embed_fenv_ctx *)p; ampk_model *m = c->m;
    int rc = ampk_vis_resize(VI_META(m, AMPK_M_ARCH), VI_META(m, AMPK_M_IMAGE_SIZE), m->r4_scratch + m->lay.vis_ws_off,
                             m->lay.vis_ws_size, c->row, c->ctx, c->w, c->h, m->role_ptr[AMPK_ROLE_RGB_IN]);
    if (rc == AMPK_OK) rc = ampk_exec_image_encode(m);
    return (rc != AMPK_OK) ? rc : ampk_check_finite_f32((const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT], VI_META(m, AMPK_M_EMBEDDING_OUT));
}
AMPK_COLD_OP static int embed_run(ampk_model *m, ampk_img_row_fn row, void *ctx, uint32_t w, uint32_t h, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    embed_fenv_ctx c = {m, row, ctx, w, h}; int rc = ampk_fenv_call(embed_fenv_body, &c);
    if (rc != AMPK_OK) { AMPK_MEMSET(m->role_ptr[AMPK_ROLE_EMBEDDING_OUT], 0, (size_t)m->role_size[AMPK_ROLE_EMBEDDING_OUT]); return ampk_set_err(e, rc, "IMAGE_ENCODE execution failed"); }
    *out_emb = (const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]; *out_dim = (int32_t)VI_META(m, AMPK_M_EMBEDDING_OUT);
    return AMPK_OK;
}
AMPK_COLD_OP static int embed_precheck(const ampk_model *m, int32_t w, int32_t h, const float **out_emb, const int32_t *out_dim, ampk_err *e) {
    if (VI_META(m, AMPK_M_MODEL_KIND) != AMPK_KIND_VISION || m->image_op_count == 0u ||
        !m->role_ptr[AMPK_ROLE_RGB_IN] || !m->role_ptr[AMPK_ROLE_EMBEDDING_OUT] || m->lay.vis_ws_size == 0u)
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "model lacks vision IMAGE_ENCODE program");
    if (!out_emb || !out_dim || w < 1 || h < 1 || (uint32_t)w > AMPK_VIS_MAX_EDGE || (uint32_t)h > AMPK_VIS_MAX_EDGE)
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid image size or null output");
#if defined(__wasm__)
    uint32_t mi = m->wasm_max_input > 0u ? m->wasm_max_input : 2048u;
    if ((uint32_t)w > mi || (uint32_t)h > mi) return ampk_set_err(e, AMPK_ERR_ARG, "image exceeds max_input");
#endif
    return AMPK_OK;
}

typedef struct { const uint8_t *base; uint64_t stride; } ptr_rows;
static const uint8_t *ptr_row(void *ctx, uint32_t y, uint8_t *scratch) { (void)scratch; const ptr_rows *p = (const ptr_rows *)ctx; return p->base + (uint64_t)y * p->stride; }

AMPK_COLD_OP int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride,
                                       const float **out_emb, int32_t *out_dim, ampk_err *e) {
    int rc = embed_precheck(m, w, h, out_emb, out_dim, e); if (rc != AMPK_OK) return rc;
    if (!rgb8 || stride < 3 * w || (uint32_t)stride > AMPK_VIS_MAX_STRIDE) return ampk_set_err(e, AMPK_ERR_ARG, "null image or invalid row stride");
    uint64_t extent = (uint64_t)(uint32_t)(h - 1) * (uint32_t)stride + 3ull * (uint32_t)w;
    if ((uint64_t)len < extent) return ampk_set_err(e, AMPK_ERR_ARG, "image buffer shorter than its extent");
#if defined(__wasm__)
    uintptr_t pa = (uintptr_t)rgb8, pb = (uintptr_t)m->wasm_ingress_ptr; uint64_t cap = m->wasm_ingress_cap;
    if (pb == 0u || pa < pb || (uint64_t)(pa - pb) > cap || extent > cap - (uint64_t)(pa - pb))
        return ampk_set_err(e, AMPK_ERR_ARG, "image span outside the WebAssembly ingress buffer");
#endif
    ptr_rows pr = {rgb8, (uint32_t)stride}; return embed_run(m, ptr_row, &pr, (uint32_t)w, (uint32_t)h, out_emb, out_dim, e);
}
AMPK_COLD_OP int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h,
                                       const float **out_emb, int32_t *out_dim, ampk_err *e) {
    if (!m || !row) return ampk_set_err(e, AMPK_ERR_ARG, "null model or row provider");
    int rc = embed_precheck(m, w, h, out_emb, out_dim, e); return (rc != AMPK_OK) ? rc : embed_run(m, row, ctx, (uint32_t)w, (uint32_t)h, out_emb, out_dim, e);
}
