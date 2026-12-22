#ifndef ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H
#define ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H

/* -------------------------------------------------------------------------
 * Wave 6: fused-expert W4 loader for the Qwen3-VL-MoE TP x EP engine (lib/ml/qwen3_vl_235b_tp8.aln).
 *
 * Qwen3-VL-MoE checkpoints store each layer's experts as two fused, input-major 3-D tensors:
 *   ...mlp.experts.gate_up_proj [E_all, D, 2 * I_full]   (columns [0, I_full) gate, [I_full, 2 * I_full) up)
 *   ...mlp.experts.down_proj    [E_all, I_full, D]
 * i.e. the transposes of the per-expert nn.Linear weights. Q3VL_LOAD_MOE_FUSED_W4 streams experts [e0, e0 + E) and
 * intermediate rows [i0, i0 + I) of each (the expert-TP slice), transposes every window on the GPU and quantizes it
 * with the safetensors st_quant_w4 kernel and the W4T packer into the exact layout Q3_LOAD_MOE_LAYER_W4 produces from
 * per-expert tensors (gate rows then up rows of [2I, D]; down [D, I]; symmetric INT4, f32 group-128 scales). The
 * quantized weights therefore equal the unfused loader's bit for bit, and the Q3 MoE kernels consume them unchanged.
 *
 * RPC verbs (never during CUDA Graph capture):
 *   Q3VL_PREPARE
 *   Q3VL_LOAD_MOE_FUSED_W4 fid gate_up_name down_name E I D gu_packed gu_scales dn_packed dn_scales e0 i0
 * Names are percent-encoded safetensors tokens; both tensors must be 16-bit floats (bf16 / f16). I_full and E_all
 * come from the tensor shapes, which are checked against D, e0 + E <= E_all and i0 + I <= I_full.
 *
 * RT_Q3VL_PTX is generated from the CUDA C reference source below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces it; 0 stack, 0 spills on sm_80 / sm_90).
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_qwen3_vl_tp8_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_qwen3_vl_tp8.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_qwen3_vl_tp8_ptx.h"
#endif

typedef struct {
    CUmodule mod;
    CUfunction transpose;
} RtQ3VlState;

#define RT_Q3VL_ERR(code, ...) do { strcpy(errcode, code); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

/* Loads the transpose module once per session (never during a capture). */
static bool rt_q3vl_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtQ3VlState *q = (RtQ3VlState *)st->q3vl_state;
    if (q && q->mod) return true;
    if (st->cu.is_capturing) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL module must be loaded outside CUDA Graph capture");
        return false;
    }
    if (!q) {
        q = (RtQ3VlState *)calloc(1, sizeof(*q));
        if (!q) {
            RT_Q3VL_ERR("ERR_OOM", "Q3VL state allocation failed");
            return false;
        }
        st->q3vl_state = q;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_Q3VL_ERR("ERR_NO_CUDA", "Q3VL built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_Q3VL_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod ||
        st->cu.cuModuleGetFunction(&q->transpose, mod, "q3vl_transpose_b16") != CUDA_SUCCESS) {
        if (mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL module load failed");
        return false;
    }
    q->mod = mod;
    return true;
#endif
}

/* Stream-ordered transpose of a 16-bit [rows, cols] device matrix into dst [cols, rows]. */
static bool rt_q3vl_transpose(RtState *st, CUdeviceptr src, CUdeviceptr dst, uint32_t rows, uint32_t cols,
                              char *errcode, char *errbuf, size_t errsz) {
    unsigned gx = (cols + 31u) / 32u, gy = (rows + 31u) / 32u;
    if (gy > 65535u) gy = 65535u;
    void *params[] = {&src, &dst, &rows, &cols};
    RtQ3VlState *q = (RtQ3VlState *)st->q3vl_state;
    if (st->cu.cuLaunchKernel(q->transpose, gx, gy, 1, 32, 8, 1, 0, st->cu.stream, params, NULL) != CUDA_SUCCESS) {
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL transpose launch failed");
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Geometry of one fused-expert load, validated against the checkpoint shapes. */
typedef struct {
    const RtStTensor *gu, *dn;
    const RtStShard *gu_sh, *dn_sh;
    int gu_dt, dn_dt;              /* st_quant_w4 source codes (1 = bf16, 2 = f16) */
    uint32_t E, I, D, e0, i0, I_full;
    uint64_t gu_words, dn_words, gu_sc, dn_sc;   /* per local expert */
} RtQ3VlGeom;

/* Resolves and checks both fused tensors and the destination slots. */
static bool rt_q3vl_geom(RtStFile *f, char **a, RtSlot *const *dst, RtQ3VlGeom *g, char *errcode, char *errbuf,
                         size_t errsz) {
    int E = 0, I = 0, D = 0, e0 = 0, i0 = 0;
    if (!rt_parse_int(a[3], &E) || !rt_parse_int(a[4], &I) || !rt_parse_int(a[5], &D) ||
        !rt_parse_int(a[10], &e0) || !rt_parse_int(a[11], &i0) || E < 1 || E > 256 || I < 128 || (I & 127) ||
        I > (1 << 20) || D < 128 || (D & 127) || D > (1 << 20) || e0 < 0 || e0 > 65536 || i0 < 0 || i0 > (1 << 20)) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4 expects fid gu_name dn_name E(1..256) I(%%128) D(%%128) "
                    "pgu sgu pdn sdn e0 i0");
        return false;
    }
    int igu = rt_st_lookup(f, a[1]), idn = rt_st_lookup(f, a[2]);
    if (igu < 0 || idn < 0) {
        RT_Q3VL_ERR("ERR_NOT_FOUND", "Q3VL_LOAD_MOE_FUSED_W4: fused expert tensor not found");
        return false;
    }
    const RtStTensor *tg = &f->tensors[igu], *td = &f->tensors[idn];
    int rg = rt_st_dtypes[tg->dtype].rt, rd = rt_st_dtypes[td->dtype].rt;
    g->gu_dt = (rg == DT_BF16 || rg == DT_F16) ? rt_st_float_code((RtDtype)rg) : -1;
    g->dn_dt = (rd == DT_BF16 || rd == DT_F16) ? rt_st_float_code((RtDtype)rd) : -1;
    uint64_t ea = tg->rank == 3 ? tg->shape[0] : 0, ifull = tg->rank == 3 ? tg->shape[2] / 2u : 0;
    if (tg->rank != 3 || td->rank != 3 || g->gu_dt < 0 || g->dn_dt < 0 || (tg->shape[2] & 1u) ||
        tg->shape[1] != (uint64_t)D || td->shape[0] != ea || td->shape[1] != ifull || td->shape[2] != (uint64_t)D ||
        ifull > (1u << 20) || (uint64_t)e0 + (uint64_t)E > ea || (uint64_t)i0 + (uint64_t)I > ifull) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: need 16-bit gate_up [E_all, D, 2I_full] and down "
                    "[E_all, I_full, D] covering experts [e0, e0 + E) and rows [i0, i0 + I)");
        return false;
    }
    g->gu = tg, g->dn = td, g->gu_sh = &f->shards[tg->shard], g->dn_sh = &f->shards[td->shard];
    g->E = (uint32_t)E, g->I = (uint32_t)I, g->D = (uint32_t)D, g->e0 = (uint32_t)e0, g->i0 = (uint32_t)i0;
    g->I_full = (uint32_t)ifull;
    g->gu_words = rt_w4t_packed_words(2u * g->I, g->D);
    g->dn_words = rt_w4t_packed_words(g->D, g->I);
    g->gu_sc = (uint64_t)(2u * g->I) * (uint64_t)(g->D / 128u);
    g->dn_sc = (uint64_t)g->D * (uint64_t)(g->I / 128u);
    uint64_t need[4];
    if (__builtin_mul_overflow((uint64_t)g->E, g->gu_words, &need[0]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->gu_sc, &need[1]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->dn_words, &need[2]) ||
        __builtin_mul_overflow((uint64_t)g->E, g->dn_sc, &need[3]) ||
        !rt_l3_fits(dst[0], DT_U32, need[0]) || !rt_l3_fits(dst[1], DT_F32, need[1]) ||
        !rt_l3_fits(dst[2], DT_U32, need[2]) || !rt_l3_fits(dst[3], DT_F32, need[3]) ||
        rt_l3_overlap(dst[0], dst[1]) || rt_l3_overlap(dst[0], dst[2]) || rt_l3_overlap(dst[0], dst[3]) ||
        rt_l3_overlap(dst[1], dst[2]) || rt_l3_overlap(dst[1], dst[3]) || rt_l3_overlap(dst[2], dst[3])) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: destination buffers too small or aliased");
        return false;
    }
    return true;
}

/* Scratch for one expert: raw window, its transpose, quantized codes and the non-finite flag. */
typedef struct {
    CUdeviceptr raw, tr, codes, err;
} RtQ3VlScratch;

/* Quantizes `rows` rows of the transposed window tr [rows, k] into codes / scales starting at row roff. */
static bool rt_q3vl_quant(RtState *st, RtStState *s, const RtQ3VlScratch *w, int sdt, CUdeviceptr scales,
                          uint32_t rows, uint32_t k, uint32_t roff, char *errcode, char *errbuf, size_t errsz) {
    uint32_t g128 = 128u;
    CUdeviceptr src = w->tr, codes = w->codes, err = w->err;
    void *qp[] = {&src, &sdt, &codes, &scales, &rows, &k, &g128, &roff, &err};
    return rt_st_launch(st, s->fn_quant, (uint64_t)rows * (k / g128) * 32u, qp, errcode, errbuf, errsz) > 0;
}

/* Packs the quantized codes [n, k] into dst. */
static bool rt_q3vl_pack(RtState *st, const RtQ3VlScratch *w, CUdeviceptr dst, uint32_t n, uint32_t k,
                         uint64_t words, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr codes = w->codes;
    void *pp[] = {&codes, &dst, &n, &k, &k};
    return rt_st_launch(st, st->cu.fn_w4t_pack, words, pp, errcode, errbuf, errsz) > 0;
}

/* Loads local expert e (checkpoint expert e0 + e): gate / up column windows and down row window. */
static bool rt_q3vl_load_expert(RtState *st, RtStState *s, const RtQ3VlGeom *g, const RtQ3VlScratch *w,
                                RtSlot *const *dst, uint32_t e, char *errcode, char *errbuf, size_t errsz) {
    const uint64_t es = 2u, ge = (uint64_t)g->e0 + e, I = g->I, D = g->D, If = g->I_full;
    const uint64_t gu_row = 2u * If * es;                       /* one [D] row of the [D, 2I_full] expert slab */
    const uint64_t gu_off = g->gu_sh->data_off + g->gu->begin + ge * D * gu_row;
    const uint64_t dn_off = g->dn_sh->data_off + g->dn->begin + (ge * If + g->i0) * D * es;
    CUdeviceptr pgu = dst[0]->dev_ptr + (uint64_t)e * g->gu_words * 4u, sgu = dst[1]->dev_ptr + (uint64_t)e * g->gu_sc * 4u;
    CUdeviceptr pdn = dst[2]->dev_ptr + (uint64_t)e * g->dn_words * 4u, sdn = dst[3]->dev_ptr + (uint64_t)e * g->dn_sc * 4u;
    for (uint32_t half = 0; half < 2u; ++half) {                /* 0: gate columns, 1: up columns */
        uint64_t col = ((uint64_t)half * If + g->i0) * es;
        if (!rt_st_upload_strided_rows(st, s, g->gu_sh, gu_off, D, gu_row, col, I * es, I * es, w->raw, errcode, errbuf,
                                       errsz) ||
            !rt_q3vl_transpose(st, w->raw, w->tr, (uint32_t)D, (uint32_t)I, errcode, errbuf, errsz) ||
            !rt_q3vl_quant(st, s, w, g->gu_dt, sgu, (uint32_t)I, (uint32_t)D, half * (uint32_t)I, errcode, errbuf, errsz))
            return false;
    }
    if (!rt_q3vl_pack(st, w, pgu, 2u * (uint32_t)I, (uint32_t)D, g->gu_words, errcode, errbuf, errsz)) return false;
    return rt_st_upload(st, s, g->dn_sh, dn_off, I * D * es, w->raw, NULL, errcode, errbuf, errsz) &&
           rt_q3vl_transpose(st, w->raw, w->tr, (uint32_t)I, (uint32_t)D, errcode, errbuf, errsz) &&
           rt_q3vl_quant(st, s, w, g->dn_dt, sdn, (uint32_t)D, (uint32_t)I, 0u, errcode, errbuf, errsz) &&
           rt_q3vl_pack(st, w, pdn, (uint32_t)D, (uint32_t)I, g->dn_words, errcode, errbuf, errsz);
}

/* Reads back the non-finite flag after the whole layer (one sync per call). */
static bool rt_q3vl_check_flag(RtState *st, CUdeviceptr err, char *errcode, char *errbuf, size_t errsz) {
    uint32_t flag = 0;
    bool cp = st->cu.cuMemcpyDtoHAsync_v2 && st->cu.cuMemcpyDtoHAsync_v2(&flag, err, 4, st->cu.stream) == CUDA_SUCCESS;
    if (!cp || rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_Q3VL_ERR("ERR_SESSION_POISONED", "Q3VL_LOAD_MOE_FUSED_W4: error-flag readback failed");
        return false;
    }
    if (flag) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: non-finite expert weights");
        return false;
    }
    return true;
}

/* Q3VL_LOAD_MOE_FUSED_W4 fid gate_up_name down_name E I D gu_packed gu_scales dn_packed dn_scales e0 i0 */
static int rt_q3vl_load_moe_fused_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4 is not allowed during CUDA Graph capture");
        return -1;
    }
    if (!rt_st_cuda_ok(st) || !rt_w4t_supported(st)) {
        RT_Q3VL_ERR("ERR_UNSUPPORTED", "Q3VL_LOAD_MOE_FUSED_W4 requires an sm_80+ CUDA device");
        return -1;
    }
    RtStState *s = rt_st_state(st);
    RtStFile *f = s ? rt_st_file(s, a[0]) : NULL;
    RtSlot *dst[4] = {NULL, NULL, NULL, NULL};
    if (!f || !rt_l3_slot(st, a[6], false, &dst[0]) || !rt_l3_slot(st, a[7], false, &dst[1]) ||
        !rt_l3_slot(st, a[8], false, &dst[2]) || !rt_l3_slot(st, a[9], false, &dst[3])) {
        RT_Q3VL_ERR("ERR_INVALID_ARG", "Q3VL_LOAD_MOE_FUSED_W4: invalid fid or destination handle");
        return -1;
    }
    RtQ3VlGeom g = {0};
    if (!rt_q3vl_geom(f, a, dst, &g, errcode, errbuf, errsz)) return -1;
    if (!rt_st_ensure_module(st, s, errcode, errbuf, errsz) || !rt_w4t_ensure_module(st, errcode, errbuf, errsz) ||
        !rt_q3vl_ensure_module(st, errcode, errbuf, errsz))
        return -1;
    const uint64_t win = (uint64_t)g.I * g.D * 2u;                     /* bytes of one 16-bit [I, D] window */
    const uint64_t code_words = (uint64_t)(2u * g.I) * (uint64_t)(g.D / 8u);
    RtQ3VlScratch w = {0, 0, 0, 0};
    size_t raw_a = 0, tr_a = 0, codes_a = 0, err_a = 0;
    bool ok = rt_cuda_alloc_dev(st, (size_t)win, &w.raw, &raw_a) && rt_cuda_alloc_dev(st, (size_t)win, &w.tr, &tr_a) &&
              rt_cuda_alloc_dev(st, (size_t)(code_words * 4u), &w.codes, &codes_a) &&
              rt_cuda_alloc_dev(st, 4, &w.err, &err_a);
    if (!ok) RT_Q3VL_ERR("ERR_OOM", "Q3VL_LOAD_MOE_FUSED_W4: temporary device buffer allocation failed");
    if (ok && st->cu.cuMemsetD32Async(w.err, 0u, 1, st->cu.stream) != CUDA_SUCCESS) {
        RT_Q3VL_ERR("ERR_CUDA", "Q3VL_LOAD_MOE_FUSED_W4: cuMemsetD32Async failed");
        ok = false;
    }
    for (uint32_t e = 0; ok && e < g.E; ++e) ok = rt_q3vl_load_expert(st, s, &g, &w, dst, e, errcode, errbuf, errsz);
    if (ok) {
        ok = rt_q3vl_check_flag(st, w.err, errcode, errbuf, errsz);
    } else if (!st->poisoned && (w.raw || w.tr || w.codes || w.err)) {
        (void)rt_cuda_sync(st);
    }
    if (w.raw) rt_cuda_free_dev(st, w.raw, raw_a);
    if (w.tr) rt_cuda_free_dev(st, w.tr, tr_a);
    if (w.codes) rt_cuda_free_dev(st, w.codes, codes_a);
    if (w.err) rt_cuda_free_dev(st, w.err, err_a);
    if (ok) s->tensors_loaded += 2u;
    return ok ? 1 : -1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a Q3VL_ verb. */
static int rt_cuda_qwen3_vl_tp8_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *payload,
                                             size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "Q3VL_", 5) != 0) return 0;
    payload[0] = '\0';
    if (!rt_l3_supported(st)) {
        RT_Q3VL_ERR("ERR_UNSUPPORTED", "Q3VL verbs require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    if (strcmp(verb, "Q3VL_PREPARE") == 0 && ntoks == 3) return rt_q3vl_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "Q3VL_LOAD_MOE_FUSED_W4") == 0 && ntoks == 3 + 12)
        return rt_q3vl_load_moe_fused_w4(st, toks + 3, errcode, errbuf, errsz);
    RT_Q3VL_ERR("ERR_PARSE", "unknown Q3VL verb or wrong argument count");
    return -1;
}

/* Session teardown: unloads the transpose module. */
static void rt_q3vl_cleanup(RtState *st) {
    RtQ3VlState *q = st ? (RtQ3VlState *)st->q3vl_state : NULL;
    if (!q) return;
    if (q->mod && st->cu.loaded && st->cu.cuModuleUnload && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck) {
        (void)st->cu.cuModuleUnload(q->mod);
    } else if (q->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)q->mod);
    }
    free(q);
    st->q3vl_state = NULL;
}

#endif /* ALIEN_ML_RT_CUDA_QWEN3_VL_TP8_H */
