#ifndef ALIEN_ML_RT_CUDA_SERVE_EXT_H
#define ALIEN_ML_RT_CUDA_SERVE_EXT_H

/* -------------------------------------------------------------------------
 * Production serving runtime kernels (Wave 4 stream 2): batch-invariant ragged paged attention,
 * unified-step metadata, fused RoPE + paged KV write, RMSNorm, sampling, lossless speculative
 * acceptance (greedy + Leviathan/Chen rejection sampling), Llama-3 scaled RoPE tables and an
 * M-unbounded batch-invariant front end for the W3 W4A16 GEMM kernels; Wave 5 adds batch-invariant
 * tiled prefill GEMM kernels and the single-rounding epilogue of multi-LoRA steps.
 *
 * Batch invariance is the contract of every verb here: the bits produced for one token (or one
 * logits row) depend only on that token's own inputs and KV history, never on how many other
 * tokens share the launch, how a prompt was chunked, which request computed a shared KV block,
 * or whether the token is a decode step or one of K+1 speculative verification positions. This
 * makes prefix-cache reuse, chunked prefill, continuous batching and greedy speculative decoding
 * produce bit-identical logits and tokens to standalone sequential execution by construction.
 *
 *   SV_PREPARE                         load this module and the W3 L3 module (before graph capture)
 *   SV_PREP mode T nseg R K step seg_row seg_pos0 seg_n seg_tok0 sp_pos sp_prev sp_cur sp_draft ids lidx
 *           bt mbps nblocks cos_tab sin_tab half P tpos slots cos_rows sin_rows rseq rpos tiles maxtiles err
 *       per-step token metadata (positions, slot mapping, RoPE rows, logits-row bookkeeping, attention tile
 *       table); mode 0 = host segments, 1/2/3 = device-resident speculative draft-first / draft-j / verify
 *   SV_RMSNORM x rowidx w y R D eps    y[r] = rmsnorm(x[rowidx ? rowidx[r] : r]) * w   (bf16, f32 math)
 *   SV_ROPE_KV qkv T Hq Hkv D cos_rows sin_rows slots q kc vc knew vnew
 *       fused QKV epilogue: RoPE(q) -> q, RoPE(k) and v -> bf16 paged caches (slot < 0 skipped) and/or
 *       knew/vnew [T, Hkv, D] (quantized-KV path, followed by PAGED_KV_WRITE_INT8 / _FP8)
 *   SV_ATTN bf16|int8|fp8 q kc vc ksc vsc bt mbps tiles tpos Hq Hkv D scale cb nchunk maxtiles ws sem out
 *       ragged paged attention over [nblk, Hkv, 16, D] caches (int8/fp8 codes with f16 per-token scales);
 *       fixed key chunks of cb*16 positions merged in order by the last CTA (sem u32[maxtiles*Hkv], zeroed
 *       once; ws f32[maxtiles*Hq*nchunk*16*(D+2)])
 *   SV_SAMPLE logits R V rseq temp topp seeds rpos purpose probs pstride poff out ostride ooff
 *       per row: greedy argmax (temp <= 0) or top-p(softmax(logits/temp)) -> probs row + Philox inverse-CDF
 *   SV_SPEC_ACCEPT mode B K V sp_pos sp_prev sp_cur draft ytok pprob qprob seeds active cap out nout stats
 *       verifies K drafts per sequence (mode 0 greedy, 1 exact rejection sampling) and advances the state
 *   SV_W4_GEMM x packed scales residual out ws sem M N K splits
 *       out[M,N] = x @ W4^T (+ residual) for any M >= 1 with one K split for every M (splits 0 = SV_W4_PLAN) and the
 *       same per-row arithmetic on every path, so rows are bit-identical for every M: M <= 2, N <= 4096 runs
 *       sv_w4_gemv (one CTA per 8-row tile, one warp per split); prefill-sized M (>= 256, deep S > 8 splits >= 384,
 *       N <= 32768) runs the tiled sv_w4_gemm_tc / _tcf kernels (128 x 128 tiles, mbarrier-pipelined); everything else runs
 *       64-row slices of the W3 l3_w4_gemm_m16/m32/m64 kernels
 *   SV_W4_MODE gemv|l3|tc|tcall|slice route small M through sv_w4_gemv (default) or the W3 kernels; tc (default) /
 *       slice enable / disable the tiled prefill kernels; tcall forces them for every M (bit-identity checks)
 *   SV_LORA_FIN src residual out n    out bf16 = rn(src f32 + residual bf16 | 0): the single rounding of a LoRA step
 *   SV_LORA_PLAN ids T A tab maxch    groups the T rows of a multi-LoRA step by adapter id into chunks of <= 16 rows
 *       (tab i32[2 + 4 maxch + T], maxch >= T/16 + min(A + 1, T) + 1), once per step
 *   SV_LORA_SGMV x apool bpool rank tab lf residual out ws ctr T N K R nseg n1 n2 maxch
 *       adapter-grouped multi-LoRA of one fused projection (shrink + expand launches): out bf16 = rn((lf + x A_a^T B_a^T) + residual)
 *       per row of adapter a (base rows: rn(lf + residual)), split-K MMA shrink then expand with each adapter's A / B
 *       read once per step; ws f32[(min(32, ceil(K/128)) + 1) T nseg R], ctr u32[2 + 2 maxch] zeroed once (self-resetting)
 *   SV_ARGMAX logits R V pv pi sem out ostride ooff C   greedy argmax rows split over C CTAs (exact, lowest index)
 *   SV_W4_PLAN N K                    -> "splits ws_elems_per_row" (ws f32 >= splits * min(M,64) * N)
 *   SV_ROPE_TABLE cos sin P half theta factor low_ff high_ff orig_ctx
 *       f64 RoPE tables rounded once to f32 with Llama-3 frequency scaling (factor <= 1: plain RoPE)
 *   SV_SET_I32 dst[+off] csv / SV_SET_F32 dst[+off] csv   synchronous host -> device upload (outside capture)
 *   SV_GET_I32 src[+off] n            -> comma separated i32 values (synchronous, outside capture)
 *   SV_COPY dst[+off] src[+off] n     stream-ordered device copy of n elements (equal element sizes)
 *   SV_ZERO dst[+off] n               stream-ordered zero fill of n elements (any dtype)
 * Tensor arguments are handles with an optional "+elements" offset; 0 marks an absent optional tensor.
 *
 * Pure-Alien PTX overlay (rt_cuda_serve_ext_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_serve_ext.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_serve_ext_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_serve_ext.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_serve_ext_ptx.h"
#endif

#define RT_SV_ERR(code, ...) do { \
        if (errcode) snprintf(errcode, 64, "%s", code); \
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, __VA_ARGS__); \
    } while (0)

enum {
    RT_SV_FN_PREP = 0, RT_SV_FN_RMSNORM, RT_SV_FN_ROPE_KV,
    RT_SV_FN_ATTN_BF16_D64, RT_SV_FN_ATTN_BF16_D128, RT_SV_FN_ATTN_INT8_D64, RT_SV_FN_ATTN_INT8_D128,
    RT_SV_FN_ATTN_FP8_D64, RT_SV_FN_ATTN_FP8_D128, RT_SV_FN_SAMPLE, RT_SV_FN_ACCEPT, RT_SV_FN_W4_GEMV, RT_SV_FN_ARGMAX,
    RT_SV_FN_W4_TC, RT_SV_FN_W4_TCF, RT_SV_FN_LORA_FIN, RT_SV_FN_LORA_PLAN, RT_SV_FN_LORA_SHRINK, RT_SV_FN_LORA_EXPAND, RT_SV_NFN
};

/* sv_w4_gemm_tc / _tcf routing (SV_W4_MODE tc|slice): prefill-sized M runs the tiled kernels (bit-identical to the
 * 64-row slices of the W3 kernels they replace, see rt_sv_w4_use_tc). They need the dynamic shared memory opt-in
 * (tc: 6 x 23,040 B half-group stages + 12 mbarriers; tcf: 4 stages + 64 KB of split running sums + 8 mbarriers), so
 * they are disabled when cuFuncSetAttribute is unavailable or refuses the size. */
#define RT_SV_TC_STAGE 23040u
#define RT_SV_TC_SMEM (6u * RT_SV_TC_STAGE + 96u)
#define RT_SV_TC_SMEM_FOLD (4u * RT_SV_TC_STAGE + 65536u + 64u)
typedef char rt_sv_fn_table_fits[(RT_SV_NFN <= 19) ? 1 : -1];

static bool rt_sv_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.sv_mod) return true;
    if (st->cu.is_capturing) {
        RT_SV_ERR("ERR_CAPTURE", "run SV_PREPARE before CUDA Graph capture");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_SV_ERR("ERR_NO_CUDA", "serve_ext built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_SV_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "cuModuleLoadDataEx(serve) failed: %d", r);
        return false;
    }
    static const char *const names[RT_SV_NFN] = {
        "sv_prep", "sv_rmsnorm", "sv_rope_kv", "sv_attn_bf16_d64", "sv_attn_bf16_d128", "sv_attn_int8_d64",
        "sv_attn_int8_d128", "sv_attn_fp8_d64", "sv_attn_fp8_d128", "sv_sample", "sv_spec_accept", "sv_w4_gemv", "sv_argmax",
        "sv_w4_gemm_tc", "sv_w4_gemm_tcf", "sv_lora_fin", "sv_lora_plan", "sv_lora_shrink", "sv_lora_expand"
    };
    CUfunction fn[RT_SV_NFN];
    for (int i = 0; i < RT_SV_NFN; ++i) {
        if (st->cu.cuModuleGetFunction(&fn[i], mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_SV_ERR("ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
            return false;
        }
    }
    typedef CUresult (*RtSvSetAttrFn)(CUfunction, int, int);
    RtSvSetAttrFn set_attr = NULL;
    void *sym = st->cu.dl_handle ? dlsym(st->cu.dl_handle, "cuFuncSetAttribute") : NULL;
    memcpy(&set_attr, &sym, sizeof(set_attr));
    /* 8 = CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES. */
    st->cu.sv_tc_ok = set_attr && set_attr(fn[RT_SV_FN_W4_TC], 8, (int)RT_SV_TC_SMEM) == CUDA_SUCCESS &&
                      set_attr(fn[RT_SV_FN_W4_TCF], 8, (int)RT_SV_TC_SMEM_FOLD) == CUDA_SUCCESS;
    memcpy(st->cu.sv_fn, fn, sizeof(fn));
    st->cu.sv_mod = mod;
    return true;
#endif
}

/* Resolved tensor argument: device pointer at the element offset and the elements available after it. */
typedef struct {
    RtSlot *s;
    CUdeviceptr p;
    uint64_t avail;
} RtSvArg;

/* Parses "h" or "h+off"; "0" yields an absent tensor when optional. dt < 0 accepts any dtype; i32 also
 * accepts u32 slots. need is the element count that must fit after the offset. */
static bool rt_sv_arg(RtState *st, const char *tok, bool optional, int dt, uint64_t need, RtSvArg *out) {
    out->s = NULL; out->p = 0; out->avail = 0;
    char buf[64];
    size_t n = strlen(tok);
    if (n == 0 || n >= sizeof(buf)) return false;
    memcpy(buf, tok, n + 1);
    uint64_t off = 0, h = 0;
    char *plus = strchr(buf, '+');
    if (plus) {
        *plus = '\0';
        if (!rt_parse_u64(plus + 1, &off)) return false;
    }
    if (!rt_parse_u64(buf, &h)) return false;
    if (h == 0) return optional && off == 0;
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->dev_ptr) return false;
    if (dt >= 0 && (int)s->dtype != dt && !(dt == DT_I32 && s->dtype == DT_U32) && !(dt == DT_U32 && s->dtype == DT_I32))
        return false;
    if (s->numel < 0 || off > (uint64_t)s->numel || need > (uint64_t)s->numel - off) return false;
    out->s = s;
    out->p = s->dev_ptr + (CUdeviceptr)(off * rt_dtype_size(s->dtype));
    out->avail = (uint64_t)s->numel - off;
    return true;
}

static int rt_sv_launch_smem(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned smem,
                             void **params, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.sv_fn[fn], gx, gy, gz, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "serve kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_sv_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned gz, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    return rt_sv_launch_smem(st, fn, gx, gy, gz, bx, 0u, params, errcode, errbuf, errsz);
}

static bool rt_sv_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v) || v < lo || v > hi) return false;
    *out = (uint32_t)v;
    return true;
}

static bool rt_sv_f64(const char *s, double *out) {
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || end == s || *end || !isfinite(v)) return false;
    *out = v;
    return true;
}

#define RT_SV_BAD(...) do { RT_SV_ERR("ERR_INVALID_ARG", __VA_ARGS__); return -1; } while (0)

/* SV_PREP (31 args, see header). */
static int rt_sv_prep(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t mode, T, nseg, R, K, step, mbps, nblocks, half, P, maxtiles;
    if (!rt_sv_u32(a[0], 0, 3, &mode) || !rt_sv_u32(a[1], 1, 1024, &T) || !rt_sv_u32(a[2], 0, 256, &nseg) ||
        !rt_sv_u32(a[3], 0, 4096, &R) || !rt_sv_u32(a[4], 0, 64, &K) || !rt_sv_u32(a[5], 0, 65, &step) ||
        !rt_sv_u32(a[17], 1, 1u << 20, &mbps) || !rt_sv_u32(a[18], 1, 1u << 26, &nblocks) ||
        !rt_sv_u32(a[21], 1, 4096, &half) || !rt_sv_u32(a[22], 1, 1u << 24, &P) ||
        !rt_sv_u32(a[30], 1, 1u << 16, &maxtiles))
        RT_SV_BAD("SV_PREP: bad scalar argument");
    if (mode == 1 && 2u * nseg > T) RT_SV_BAD("SV_PREP: draft-first needs T >= 2*B");
    if (mode == 2 && (nseg > T || step < 2 || step > K + 1u)) RT_SV_BAD("SV_PREP: draft step needs 2 <= step <= K+1");
    if (mode == 3 && nseg * (K + 1u) > T) RT_SV_BAD("SV_PREP: verify needs T >= B*(K+1)");
    bool host = mode == 0;
    bool spec = !host;
    RtSvArg sr, sp0, sn, st0, spos, sprev, scur, sdr, ids, lidx, bt, ct, stb, tpos, slots, cr, srow, rseq, rpos, tiles, err;
    if (!rt_sv_arg(st, a[6], !host, DT_I32, host ? nseg : 0, &sr) || !rt_sv_arg(st, a[7], !host, DT_I32, host ? nseg : 0, &sp0) ||
        !rt_sv_arg(st, a[8], !host, DT_I32, host ? nseg : 0, &sn) || !rt_sv_arg(st, a[9], !host, DT_I32, host ? nseg : 0, &st0) ||
        !rt_sv_arg(st, a[10], !spec, DT_I32, spec ? nseg : 0, &spos) ||
        !rt_sv_arg(st, a[11], mode != 1, DT_I32, mode == 1 ? nseg : 0, &sprev) ||
        !rt_sv_arg(st, a[12], mode == 2 || host, DT_I32, (mode == 1 || mode == 3) ? nseg : 0, &scur) ||
        !rt_sv_arg(st, a[13], mode < 2, DT_I32, mode >= 2 ? (uint64_t)nseg * K : 0, &sdr) ||
        !rt_sv_arg(st, a[14], false, DT_I32, T, &ids) || !rt_sv_arg(st, a[15], false, DT_I32, R, &lidx) ||
        !rt_sv_arg(st, a[16], false, DT_I32, (uint64_t)(host || nseg == 0 ? 1u : nseg) * mbps, &bt) ||
        !rt_sv_arg(st, a[19], false, DT_F32, (uint64_t)P * half, &ct) ||
        !rt_sv_arg(st, a[20], false, DT_F32, (uint64_t)P * half, &stb) ||
        !rt_sv_arg(st, a[23], false, DT_I32, T, &tpos) || !rt_sv_arg(st, a[24], false, DT_I32, T, &slots) ||
        !rt_sv_arg(st, a[25], false, DT_F32, (uint64_t)T * half, &cr) ||
        !rt_sv_arg(st, a[26], false, DT_F32, (uint64_t)T * half, &srow) ||
        !rt_sv_arg(st, a[27], false, DT_I32, R, &rseq) || !rt_sv_arg(st, a[28], false, DT_I32, R, &rpos) ||
        !rt_sv_arg(st, a[29], false, DT_I32, 1u + 4u * (uint64_t)maxtiles, &tiles) ||
        !rt_sv_arg(st, a[31], false, DT_I32, 1, &err))
        RT_SV_BAD("SV_PREP: invalid or too small tensor argument");
    if (mode == 3 && R < nseg * (K + 1u)) RT_SV_BAD("SV_PREP: verify needs R >= B*(K+1)");
    if ((mode == 1 || mode == 2) && R < nseg) RT_SV_BAD("SV_PREP: draft step needs R >= B");
    /* Block-table rows are referenced by segment rows: in host mode they are checked on the device. */
    if (host && bt.avail < (uint64_t)mbps) RT_SV_BAD("SV_PREP: block table too small");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t btrows = (uint32_t)(bt.avail / mbps);
    uint64_t tc = tpos.avail < slots.avail ? tpos.avail : slots.avail;
    uint32_t tcap = (uint32_t)(tc > (1u << 20) ? (1u << 20) : tc);
    if (spec && btrows < nseg) RT_SV_BAD("SV_PREP: block table needs one row per speculative sequence");
    void *params[] = {&mode, &T, &nseg, &R, &K, &step, &sr.p, &sp0.p, &sn.p, &st0.p, &spos.p, &sprev.p, &scur.p,
                      &sdr.p, &ids.p, &lidx.p, &bt.p, &btrows, &mbps, &nblocks, &ct.p, &stb.p, &half, &P, &tpos.p, &slots.p,
                      &cr.p, &srow.p, &rseq.p, &rpos.p, &tiles.p, &maxtiles, &err.p, &tcap};
    return rt_sv_launch(st, RT_SV_FN_PREP, 1u, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* SV_RMSNORM x rowidx w y R D eps */
static int rt_sv_rmsnorm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t R, D;
    double eps;
    if (!rt_sv_u32(a[4], 1, 1u << 20, &R) || !rt_sv_u32(a[5], 8, 8192, &D) || D % 8u || !rt_sv_f64(a[6], &eps) ||
        !(eps >= 0.0))
        RT_SV_BAD("SV_RMSNORM expects R >= 1, D %% 8 == 0 (<= 8192), eps >= 0");
    RtSvArg x, ri, w, y;
    if (!rt_sv_arg(st, a[0], false, DT_BF16, D, &x) || !rt_sv_arg(st, a[1], true, DT_I32, R, &ri) ||
        !rt_sv_arg(st, a[2], false, DT_BF16, D, &w) || !rt_sv_arg(st, a[3], false, DT_BF16, (uint64_t)R * D, &y))
        RT_SV_BAD("SV_RMSNORM: x bf16[rows*D], rowidx i32[R]|0, w bf16[D], y bf16[R*D]");
    if (!ri.s && x.avail < (uint64_t)R * D) RT_SV_BAD("SV_RMSNORM: x smaller than R*D");
    if ((x.p & 15u) || (w.p & 15u) || (y.p & 15u)) RT_SV_BAD("SV_RMSNORM: 16-byte aligned operands required");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t rows_avail = (uint32_t)(x.avail / D);
    (void)rows_avail;
    float fe = (float)eps;
    CUdeviceptr pr = ri.s ? ri.p : 0;
    void *params[] = {&x.p, &pr, &w.p, &y.p, &D, &fe};
    return rt_sv_launch(st, RT_SV_FN_RMSNORM, R, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* SV_ROPE_KV qkv T Hq Hkv D cos_rows sin_rows slots q kc vc knew vnew */
static int rt_sv_rope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t T, Hq, Hkv, D;
    if (!rt_sv_u32(a[1], 1, 1u << 20, &T) || !rt_sv_u32(a[2], 1, 256, &Hq) || !rt_sv_u32(a[3], 1, 256, &Hkv) ||
        !rt_sv_u32(a[4], 2, 512, &D) || D % 2u)
        RT_SV_BAD("SV_ROPE_KV expects T Hq Hkv D (D even)");
    uint64_t W = (uint64_t)(Hq + 2u * Hkv) * D;
    RtSvArg qkv, cr, sr, sl, q, kc, vc, kn, vn;
    if (!rt_sv_arg(st, a[0], false, DT_BF16, (uint64_t)T * W, &qkv) ||
        !rt_sv_arg(st, a[5], false, DT_F32, (uint64_t)T * (D / 2u), &cr) ||
        !rt_sv_arg(st, a[6], false, DT_F32, (uint64_t)T * (D / 2u), &sr) ||
        !rt_sv_arg(st, a[7], false, DT_I32, T, &sl) || !rt_sv_arg(st, a[8], false, DT_BF16, (uint64_t)T * Hq * D, &q) ||
        !rt_sv_arg(st, a[9], true, DT_BF16, 0, &kc) || !rt_sv_arg(st, a[10], true, DT_BF16, 0, &vc) ||
        !rt_sv_arg(st, a[11], true, DT_BF16, (uint64_t)T * Hkv * D, &kn) ||
        !rt_sv_arg(st, a[12], true, DT_BF16, (uint64_t)T * Hkv * D, &vn))
        RT_SV_BAD("SV_ROPE_KV: invalid tensor argument");
    if (!kc.s != !vc.s || !kn.s != !vn.s || (!kc.s && !kn.s)) RT_SV_BAD("SV_ROPE_KV: give caches and/or knew/vnew pairs");
    if (kc.s && (kc.avail != vc.avail || kc.avail % ((uint64_t)Hkv * 16u * D)))
        RT_SV_BAD("SV_ROPE_KV: caches must be bf16[nblk*Hkv*16*D] of equal size");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pkc = kc.s ? kc.p : 0, pvc = vc.s ? vc.p : 0, pkn = kn.s ? kn.p : 0, pvn = vn.s ? vn.p : 0;
    uint32_t nblk = kc.s ? (uint32_t)(kc.avail / ((uint64_t)Hkv * 16u * D)) : 0u;
    void *params[] = {&qkv.p, &Hq, &Hkv, &D, &cr.p, &sr.p, &sl.p, &q.p, &pkc, &pvc, &pkn, &pvn, &nblk};
    return rt_sv_launch(st, RT_SV_FN_ROPE_KV, T, (Hq + 2u * Hkv + 7u) / 8u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* SV_ATTN kvdt q kc vc ksc vsc bt mbps tiles tpos Hq Hkv D scale cb nchunk maxtiles ws sem out (T implied by q) */
static int rt_sv_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    int kvm = strcmp(a[0], "bf16") == 0 ? 0 : (strcmp(a[0], "int8") == 0 ? 1 : (strcmp(a[0], "fp8") == 0 ? 2 : -1));
    uint32_t mbps, Hq, Hkv, D, cb, nchunk, maxtiles;
    double scale;
    if (kvm < 0 || !rt_sv_u32(a[7], 1, 1u << 20, &mbps) || !rt_sv_u32(a[10], 1, 256, &Hq) ||
        !rt_sv_u32(a[11], 1, 256, &Hkv) || !rt_sv_u32(a[12], 64, 128, &D) || (D != 64u && D != 128u) ||
        !rt_sv_f64(a[13], &scale) || !rt_sv_u32(a[14], 1, 4096, &cb) || !rt_sv_u32(a[15], 1, 1u << 16, &nchunk) ||
        !rt_sv_u32(a[16], 1, 1u << 16, &maxtiles) || Hq % Hkv || Hq / Hkv > 16u)
        RT_SV_BAD("SV_ATTN expects bf16|int8|fp8 ... D in {64,128}, Hq %% Hkv == 0, Hq/Hkv <= 16");
    if ((uint64_t)nchunk * cb < mbps) RT_SV_BAD("SV_ATTN: nchunk * cb must cover the block table width");
    int cdt = kvm ? DT_U8 : DT_BF16;
    RtSvArg q, kc, vc, ks, vs, bt, tiles, tpos, ws, sem, out;
    uint64_t blk = (uint64_t)Hkv * 16u * D;
    if (!rt_sv_arg(st, a[1], false, DT_BF16, (uint64_t)Hq * D, &q) || !rt_sv_arg(st, a[2], false, cdt, blk, &kc) ||
        !rt_sv_arg(st, a[3], false, cdt, blk, &vc) || !rt_sv_arg(st, a[4], !kvm, DT_F16, kvm ? (uint64_t)Hkv * 16u : 0, &ks) ||
        !rt_sv_arg(st, a[5], !kvm, DT_F16, kvm ? (uint64_t)Hkv * 16u : 0, &vs) ||
        !rt_sv_arg(st, a[6], false, DT_I32, mbps, &bt) || !rt_sv_arg(st, a[8], false, DT_I32, 1u + 4u * (uint64_t)maxtiles, &tiles) ||
        !rt_sv_arg(st, a[9], false, DT_I32, 1, &tpos) ||
        !rt_sv_arg(st, a[17], false, DT_F32, (uint64_t)maxtiles * Hq * nchunk * 16u * (D + 2u), &ws) ||
        !rt_sv_arg(st, a[18], false, DT_I32, (uint64_t)maxtiles * Hkv, &sem) ||
        !rt_sv_arg(st, a[19], false, DT_BF16, (uint64_t)Hq * D, &out))
        RT_SV_BAD("SV_ATTN: invalid or too small tensor argument");
    if (kc.avail != vc.avail || kc.avail % blk) RT_SV_BAD("SV_ATTN: K/V caches must be [nblk, Hkv, 16, D] of equal size");
    if (kvm && (ks.avail * D != kc.avail || vs.avail * D != vc.avail)) RT_SV_BAD("SV_ATTN: scales must be f16[nblk*Hkv*16]");
    if (q.avail != out.avail || tpos.avail * (uint64_t)Hq * D < q.avail) RT_SV_BAD("SV_ATTN: q/out/tpos sizes disagree");
    if (rt_l3_overlap(out.s, q.s) || rt_l3_overlap(ws.s, out.s) || rt_l3_overlap(sem.s, ws.s))
        RT_SV_BAD("SV_ATTN: out/ws/sem must not alias inputs");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    float sl2 = (float)(scale * 1.4426950408889634);
    CUdeviceptr pks = ks.s ? ks.p : 0, pvs = vs.s ? vs.p : 0;
    uint32_t nblk = (uint32_t)(kc.avail / blk);
    void *params[] = {&q.p, &kc.p, &vc.p, &pks, &pvs, &bt.p, &mbps, &tiles.p, &tpos.p, &Hq, &Hkv, &sl2, &cb,
                      &nchunk, &nblk, &ws.p, &sem.p, &out.p};
    int fn = RT_SV_FN_ATTN_BF16_D64 + 2 * kvm + (D == 128u ? 1 : 0);
    return rt_sv_launch(st, fn, maxtiles, Hkv, nchunk, 32u * (Hq / Hkv), params, errcode, errbuf, errsz);
}

/* SV_SAMPLE logits R V rseq temp topp seeds rpos purpose probs pstride poff out ostride ooff */
static int rt_sv_sample(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t R, V, purpose, ostride, ooff;
    uint64_t pstride = 0, poff = 0;
    if (!rt_sv_u32(a[1], 1, 1u << 16, &R) || !rt_sv_u32(a[2], 2, 1u << 24, &V) || !rt_sv_u32(a[8], 0, 255, &purpose) ||
        !rt_parse_u64(a[10], &pstride) || !rt_parse_u64(a[11], &poff) || !rt_sv_u32(a[13], 0, 1u << 24, &ostride) ||
        !rt_sv_u32(a[14], 0, 1u << 24, &ooff))
        RT_SV_BAD("SV_SAMPLE: bad scalar argument");
    RtSvArg lg, rseq, temp, topp, seeds, rpos, probs, out;
    if (!rt_sv_arg(st, a[0], false, DT_F32, (uint64_t)R * V, &lg) || !rt_sv_arg(st, a[3], true, DT_I32, R, &rseq) ||
        !rt_sv_arg(st, a[4], true, DT_F32, 1, &temp) || !rt_sv_arg(st, a[5], true, DT_F32, 1, &topp) ||
        !rt_sv_arg(st, a[6], true, DT_U32, 2, &seeds) || !rt_sv_arg(st, a[7], true, DT_I32, R, &rpos) ||
        !rt_sv_arg(st, a[9], true, DT_F32, 0, &probs) ||
        !rt_sv_arg(st, a[12], false, DT_I32, (uint64_t)(R - 1u) * ostride + ooff + 1u, &out))
        RT_SV_BAD("SV_SAMPLE: invalid tensor argument");
    if (probs.s) {
        uint64_t pneed = 0;
        if (pstride < V || __builtin_mul_overflow((uint64_t)(R - 1u), pstride, &pneed) ||
            __builtin_add_overflow(pneed, poff, &pneed) || __builtin_add_overflow(pneed, (uint64_t)V, &pneed) ||
            probs.avail < pneed)
            RT_SV_BAD("SV_SAMPLE: probs too small for R rows of stride pstride");
    }
    if (temp.s && !probs.s) RT_SV_BAD("SV_SAMPLE: stochastic rows need a probs buffer");
    /* Per-sequence parameters are indexed by rseq: require them to cover the largest row index we can see. */
    if (temp.s && (topp.s ? topp.avail : 1u) < temp.avail) RT_SV_BAD("SV_SAMPLE: topp must cover temp");
    if (temp.s && seeds.s && seeds.avail < 2u * temp.avail) RT_SV_BAD("SV_SAMPLE: seeds must be u32[2*nseq]");
    if (temp.s && !rseq.s && temp.avail < R) RT_SV_BAD("SV_SAMPLE: temp must cover R rows without rseq");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr prs = rseq.s ? rseq.p : 0, pt = temp.s ? temp.p : 0, ptp = topp.s ? topp.p : 0,
                psd = seeds.s ? seeds.p : 0, prp = rpos.s ? rpos.p : 0, ppr = probs.s ? probs.p : 0;
    uint32_t nseq = temp.s ? (uint32_t)(temp.avail < (seeds.s ? seeds.avail / 2u : temp.avail) ? temp.avail
                                          : (seeds.s ? seeds.avail / 2u : temp.avail)) : 0u;
    void *params[] = {&lg.p, &V, &prs, &nseq, &pt, &ptp, &psd, &prp, &purpose, &ppr, &pstride, &poff, &out.p, &ostride,
                      &ooff};
    return rt_sv_launch(st, RT_SV_FN_SAMPLE, R, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* SV_SPEC_ACCEPT mode B K V sp_pos sp_prev sp_cur draft ytok pprob qprob seeds active cap out nout stats */
static int rt_sv_accept(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t mode, B, K, V;
    int cap = 0;
    if (!rt_sv_u32(a[0], 0, 1, &mode) || !rt_sv_u32(a[1], 1, 1024, &B) || !rt_sv_u32(a[2], 1, 64, &K) ||
        !rt_sv_u32(a[3], 2, 1u << 24, &V) || !rt_parse_int(a[13], &cap))
        RT_SV_BAD("SV_SPEC_ACCEPT: bad scalar argument");
    RtSvArg pos, prev, cur, dr, y, pp, qp, sd, act, out, nout, stats;
    bool sto = mode == 1u;
    if (!rt_sv_arg(st, a[4], false, DT_I32, B, &pos) || !rt_sv_arg(st, a[5], false, DT_I32, B, &prev) ||
        !rt_sv_arg(st, a[6], false, DT_I32, B, &cur) || !rt_sv_arg(st, a[7], false, DT_I32, (uint64_t)B * K, &dr) ||
        !rt_sv_arg(st, a[8], sto, DT_I32, sto ? 0 : (uint64_t)B * (K + 1u), &y) ||
        !rt_sv_arg(st, a[9], !sto, DT_F32, sto ? (uint64_t)B * (K + 1u) * V : 0, &pp) ||
        !rt_sv_arg(st, a[10], !sto, DT_F32, sto ? (uint64_t)B * K * V : 0, &qp) ||
        !rt_sv_arg(st, a[11], !sto, DT_U32, sto ? 2u * (uint64_t)B : 0, &sd) ||
        !rt_sv_arg(st, a[12], false, DT_I32, B, &act) || !rt_sv_arg(st, a[14], false, DT_I32, (uint64_t)B * (K + 2u), &out) ||
        !rt_sv_arg(st, a[15], false, DT_I32, B, &nout) || !rt_sv_arg(st, a[16], false, DT_I32, 2u * (uint64_t)B, &stats))
        RT_SV_BAD("SV_SPEC_ACCEPT: invalid tensor argument");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr py = y.s ? y.p : 0, ppp = pp.s ? pp.p : 0, pqp = qp.s ? qp.p : 0, psd = sd.s ? sd.p : 0;
    void *params[] = {&mode, &K, &V, &pos.p, &prev.p, &cur.p, &dr.p, &py, &ppp, &pqp, &psd, &act.p, &cap, &out.p,
                      &nout.p, &stats.p};
    return rt_sv_launch(st, RT_SV_FN_ACCEPT, B, 1u, 1u, 1024u, params, errcode, errbuf, errsz);
}

/* Fixed K split for SV_W4_GEMM: the W3 M<=16 plan, independent of the actual M (batch invariance). */
static uint32_t rt_sv_w4_splits(RtState *st, uint32_t N, uint32_t K) {
    uint32_t sp = rt_l3_default_splits(st, 16u, N, K);
    /* Wide projections just past two waves of CTAs (Llama-3 8B gate+up, N = 28672): 3 splits balance the wave
     * tail better than 2 at every M <= 64 (measured on A100). */
    uint32_t ctas = (N + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS, sms = (uint32_t)rt_pa_query_sms(st);
    if (sp == 2u && ctas > 2u * sms && ctas < 3u * sms && K / 128u >= 24u) sp = 3u;
    return sp ? sp : 1u;
}

/* Tiled prefill launch: 128 x 128 tiles, CTAs walking the M tiles of an N tile first; sv_w4_gemm_tcf folds S > 1
 * splits in order inside each CTA. */
static int rt_sv_w4_tc(RtState *st, CUdeviceptr px, CUdeviceptr pp, CUdeviceptr ps, CUdeviceptr pr, CUdeviceptr po,
                       uint32_t M, uint32_t N, uint32_t K, uint32_t of, uint32_t splits, char *errcode, char *errbuf, size_t errsz) {
    void *params[] = {&px, &pp, &ps, &pr, &po, &M, &N, &K, &of, &splits};
    bool fold = splits > 1u;
    return rt_sv_launch_smem(st, fold ? RT_SV_FN_W4_TCF : RT_SV_FN_W4_TC, (N + 127u) / 128u, (M + 127u) / 128u, 1u, 256u,
                             fold ? RT_SV_TC_SMEM_FOLD : RT_SV_TC_SMEM, params, errcode, errbuf, errsz);
}

/* Measured A100 crossover against the 64-row slices (both bit-identical, Llama-3 8B/1B shapes): the tiled kernel wins
 * from M >= 256 (deep many-split projections, S > 8, from M >= 384); the 128K-row LM head stays on the slices. */
static bool rt_sv_w4_use_tc(const RtState *st, uint32_t M, uint32_t N, uint32_t splits) {
    return st->cu.sv_tc_all || (!st->cu.sv_tc_off && N <= 32768u && M >= (splits > 8u ? 384u : 256u));
}

/* SV_W4_GEMM x packed scales residual out ws sem M N K splits */
static int rt_sv_w4_gemm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t M, N, K, sp;
    if (!rt_sv_u32(a[7], 1, 1u << 20, &M) || !rt_sv_u32(a[8], 8, 1u << 24, &N) || N % 8u ||
        !rt_sv_u32(a[9], 128, 1u << 20, &K) || K % 128u || !rt_sv_u32(a[10], 0, K / 128u, &sp))
        RT_SV_BAD("SV_W4_GEMM requires M >= 1, N %% 8 == 0, K %% 128 == 0, 0 <= splits <= K/128");
    uint32_t splits = sp ? sp : rt_sv_w4_splits(st, N, K);
    uint32_t m64 = M < 64u ? M : 64u;
    RtSvArg x, pk, sc, res, out, ws, sem;
    uint64_t ctas = (N + RT_L3_CTA_ROWS - 1u) / RT_L3_CTA_ROWS;
    bool sem_dirty0 = g_rt_l3_sem_dirty; /* our own sem lookup does not dirty it (rt_l3_sem_zero) */
    if (!rt_sv_arg(st, a[0], false, DT_BF16, (uint64_t)M * K, &x) || !rt_sv_arg(st, a[1], false, DT_U32, 0, &pk) ||
        !rt_sv_arg(st, a[2], false, DT_F32, (uint64_t)N * (K / 128u), &sc) ||
        !rt_sv_arg(st, a[3], true, DT_BF16, (uint64_t)M * N, &res) || !rt_sv_arg(st, a[4], false, -1, (uint64_t)M * N, &out) ||
        !rt_sv_arg(st, a[5], splits <= 1u, DT_F32, splits > 1u ? (uint64_t)splits * m64 * N : 0, &ws) ||
        !rt_sv_arg(st, a[6], splits <= 1u, DT_I32, splits > 1u ? ctas : 0, &sem))
        RT_SV_BAD("SV_W4_GEMM: x bf16[M*K], packed u32, scales f32[N*K/128], residual bf16[M*N]|0, out bf16|f32[M*N], "
                  "ws f32[splits*min(M,64)*N] + sem i32[ceil(N/128)] when splits > 1");
    if (sem.s && sem.s == g_rt_l3_sem_slot && x.s != sem.s && pk.s != sem.s && sc.s != sem.s && res.s != sem.s &&
        out.s != sem.s && ws.s != sem.s)
        g_rt_l3_sem_dirty = sem_dirty0;
    if (pk.avail != rt_w4t_packed_words(N, K) || sc.avail != (uint64_t)N * (K / 128u))
        RT_SV_BAD("SV_W4_GEMM: packed/scales must be exactly the W4T [N, K] layout");
    if (out.s->dtype != DT_BF16 && out.s->dtype != DT_F32) RT_SV_BAD("SV_W4_GEMM: out must be bf16 or f32");
    bool of32 = out.s->dtype == DT_F32;
    /* out may equal residual exactly (in-place residual add); every other overlap is rejected. */
    if (rt_l3_overlap(out.s, x.s) || rt_l3_overlap(out.s, pk.s) || rt_l3_overlap(out.s, sc.s) ||
        (ws.s && (rt_l3_overlap(out.s, ws.s) || rt_l3_overlap(ws.s, x.s) || rt_l3_overlap(ws.s, sem.s))) ||
        (sem.s && rt_l3_overlap(out.s, sem.s)) || (res.s && res.p != out.p && rt_l3_overlap(res.s, out.s)))
        RT_SV_BAD("SV_W4_GEMM: aliasing between out, inputs and workspace is not allowed");
    if ((x.p & 15u) || (pk.p & 15u) || (res.s && (res.p & 3u)) || (out.p & 3u))
        RT_SV_BAD("SV_W4_GEMM: 16-byte aligned x/packed and 4-byte aligned out/residual required");
    uint32_t of = of32 ? 1u : 0u;
    size_t osz = of32 ? 4u : 2u;
    if (M <= 2u && N <= 4096u && K <= 8192u && splits <= 16u && !st->cu.sv_gemv_off && !st->cu.sv_tc_all) {
        /* Decode / verification rows: latency-optimized kernel with bit-identical arithmetic. */
        if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
        CUdeviceptr pr = res.s ? res.p : 0, px = x.p, pp = pk.p, ps = sc.p, po = out.p;
        void *params[] = {&px, &pp, &ps, &pr, &po, &M, &N, &K, &of, &splits};
        return rt_sv_launch(st, RT_SV_FN_W4_GEMV, N / 8u, 1u, 1u, 32u * splits, params, errcode, errbuf, errsz);
    }
    uint32_t mt = 0; /* rows [0, mt) run on the tiled kernels, rows [mt, M) on the W3 slices (same bits per row) */
    if (rt_sv_w4_use_tc(st, M, N, splits)) {
        /* Prefill rows: whole 128-row tiles on the tiled tensor-core kernel (a remainder of >= 96 rows rides along as a
         * padded tile, smaller ones go to the slices); without the dynamic shared memory opt-in everything stays on the
         * slices. */
        if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
        mt = st->cu.sv_tc_all || M % 128u >= 96u ? M : M / 128u * 128u;
        if (st->cu.sv_tc_ok &&
            rt_sv_w4_tc(st, x.p, pk.p, sc.p, res.s ? res.p : 0, out.p, mt, N, K, of, splits, errcode, errbuf, errsz) < 0)
            return -1;
        if (!st->cu.sv_tc_ok) mt = 0;
        if (mt == M) return 1;
    }
    if (!rt_l3_ensure_module(st, errcode, errbuf, errsz)) return -1;
    for (uint32_t m0 = mt; m0 < M; m0 += 64u) {
        uint32_t mm = (M - m0) < 64u ? (M - m0) : 64u;
        CUdeviceptr px = x.p + (CUdeviceptr)((uint64_t)m0 * K * 2u);
        CUdeviceptr pr = res.s ? res.p + (CUdeviceptr)((uint64_t)m0 * N * 2u) : 0;
        CUdeviceptr po = out.p + (CUdeviceptr)((uint64_t)m0 * N * osz);
        CUdeviceptr pw = splits > 1u ? ws.p : 0, pm = splits > 1u ? sem.p : 0;
        CUdeviceptr pp = pk.p, ps = sc.p;
        int fn = (mm <= 16u) ? RT_L3_FN_GEMM_M16 : (mm <= 32u ? RT_L3_FN_GEMM_M32 : RT_L3_FN_GEMM_M64);
        /* Same contract as L3_W4_GEMM (persist-asan C5 [L3]): the reducing CTA is elected by counting arrivals in sem,
         * so recycled/garbage sem memory would leave out stale. Zero the ctas counters on the launch stream first
         * (ordered before the kernel, captured as a graph node). */
        if (splits > 1u && !rt_l3_sem_zero(st, pm, (size_t)ctas)) {
            RT_SV_ERR("ERR_CUDA", "SV_W4_GEMM: zeroing the split-K counters failed");
            return -1;
        }
        void *params[] = {&px, &pp, &ps, &pr, &po, &pw, &pm, &mm, &N, &K, &of, &splits};
        if (rt_l3_launch(st, fn, (unsigned)ctas, splits, 256u, params, errcode, errbuf, errsz) < 0) return -1;
    }
    return 1;
}

/* SV_LORA_FIN src residual out n: out bf16[n] = rn(src f32[n] + residual bf16[n] | 0); out may equal residual. */
static int rt_sv_lora_fin(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint64_t n = 0;
    if (!rt_parse_u64(a[3], &n) || n == 0 || n % 4u || n > (1ull << 36)) RT_SV_BAD("SV_LORA_FIN expects n > 0, n %% 4 == 0");
    RtSvArg src, res, out;
    if (!rt_sv_arg(st, a[0], false, DT_F32, n, &src) || !rt_sv_arg(st, a[1], true, DT_BF16, n, &res) ||
        !rt_sv_arg(st, a[2], false, DT_BF16, n, &out))
        RT_SV_BAD("SV_LORA_FIN: src f32[n], residual bf16[n]|0, out bf16[n]");
    if ((src.p & 15u) || ((out.p | (res.s ? res.p : 0)) & 7u) || rt_l3_overlap(out.s, src.s) ||
        (res.s && rt_l3_overlap(res.s, src.s)) || (res.s && res.p != out.p && rt_l3_overlap(res.s, out.s)))
        RT_SV_BAD("SV_LORA_FIN: 16-byte aligned src, 8-byte aligned out/residual, non-overlapping operands (out may equal residual)");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr ps = src.p, pr = res.s ? res.p : 0, po = out.p;
    void *params[] = {&ps, &pr, &po, &n};
    uint64_t blocks = (n / 4u + 255u) / 256u;
    if (blocks > 0x7fffffffu) RT_SV_BAD("SV_LORA_FIN: n too large");
    return rt_sv_launch(st, RT_SV_FN_LORA_FIN, (unsigned)blocks, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* Chunk bound of a multi-LoRA step of T rows over A adapter slots (sv_lora_plan's table size): every adapter present
 * contributes ceil(rows / 16) chunks, so T / 16 + min(A + 1, T) + 1 always suffices. */
static uint32_t rt_sv_lora_maxch(uint32_t T, uint32_t A) {
    return T / 16u + (A + 1u < T ? A + 1u : T) + 1u;
}

/* SV_LORA_PLAN ids T A tab maxch: groups the T rows of a step by adapter id (one CTA). tab i32[2 + 4 maxch + T]. */
static int rt_sv_lora_plan(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t T, A, maxch;
    if (!rt_sv_u32(a[1], 1, 65536, &T) || !rt_sv_u32(a[2], 1, 4096, &A) || !rt_sv_u32(a[4], 1, 8191, &maxch) ||
        maxch < rt_sv_lora_maxch(T, A))
        RT_SV_BAD("SV_LORA_PLAN expects 1 <= T <= 65536, 1 <= A <= 4096, maxch >= T/16 + min(A+1, T) + 1 (<= 8191)");
    RtSvArg ids, tab;
    if (!rt_sv_arg(st, a[0], false, DT_I32, T, &ids) || !rt_sv_arg(st, a[3], false, DT_I32, 2ull + 4ull * maxch + T, &tab))
        RT_SV_BAD("SV_LORA_PLAN: ids i32[T], tab i32[2 + 4 maxch + T]");
    if (rt_l3_overlap(ids.s, tab.s)) RT_SV_BAD("SV_LORA_PLAN: ids and tab must not overlap");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pi = ids.p, pt = tab.p;
    void *params[] = {&pi, &T, &A, &pt, &maxch};
    return rt_sv_launch_smem(st, RT_SV_FN_LORA_PLAN, 1u, 1u, 1u, 256u, 8u * (A + 1u), params, errcode, errbuf, errsz);
}

/* SV_LORA_SGMV x apool bpool rank tab lf residual out ws ctr T N K R nseg n1 n2 maxch (see sv_lora_sgmv). */
static int rt_sv_lora_sgmv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t T, N, K, R, nseg, n1, n2, maxch;
    if (!rt_sv_u32(a[10], 1, 65536, &T) || !rt_sv_u32(a[11], 8, 1u << 20, &N) || !rt_sv_u32(a[12], 32, 1u << 20, &K) ||
        K % 32u || !rt_sv_u32(a[13], 8, 32, &R) || (R != 8u && R != 16u && R != 32u) || !rt_sv_u32(a[14], 1, 3, &nseg) ||
        !rt_sv_u32(a[15], 0, N, &n1) || !rt_sv_u32(a[16], n1, N, &n2) || !rt_sv_u32(a[17], 1, 8191, &maxch))
        RT_SV_BAD("SV_LORA_SGMV expects T 1..65536, N >= 8, K %% 32 == 0, R 8|16|32, nseg 1..3, n1 <= n2 <= N, maxch 1..8191");
    /* K plan (a function of K only): NS = min(32, ceil(K / 128)) splits of KC = ceil(K / NS) rounded up to 32. */
    uint32_t NS = (K + 127u) / 128u < 32u ? (K + 127u) / 128u : 32u, KC = ((K + NS - 1u) / NS + 31u) / 32u * 32u;
    NS = (K + KC - 1u) / KC;
    uint32_t NT = (N + 1023u) / 1024u;
    uint64_t RS = (uint64_t)nseg * R;
    RtSvArg x, ap, bp, rk, tab, lf, res, out, ws, ctr;
    if (!rt_sv_arg(st, a[0], false, DT_BF16, (uint64_t)T * K, &x) || !rt_sv_arg(st, a[1], false, DT_BF16, RS * K, &ap) ||
        !rt_sv_arg(st, a[2], false, -1, 0, &bp) || !rt_sv_arg(st, a[3], false, DT_I32, 1, &rk) ||
        !rt_sv_arg(st, a[4], false, DT_I32, 2ull + 4ull * maxch + T, &tab) || !rt_sv_arg(st, a[5], false, DT_F32, (uint64_t)T * N, &lf) ||
        !rt_sv_arg(st, a[6], true, DT_BF16, (uint64_t)T * N, &res) || !rt_sv_arg(st, a[7], false, DT_BF16, (uint64_t)T * N, &out) ||
        !rt_sv_arg(st, a[8], false, DT_F32, (uint64_t)(NS + 1u) * T * RS, &ws) || !rt_sv_arg(st, a[9], false, -1, 2ull + 2ull * maxch, &ctr))
        RT_SV_BAD("SV_LORA_SGMV: x bf16[T*K], apool bf16[slots*nseg*R*K], bpool bf16|f32[slots*N*R], rank i32[slots], "
                  "tab i32[2+4*maxch+T], lf f32[T*N], residual bf16[T*N]|0, out bf16[T*N], ws f32[(min(32,ceil(K/128))+1)*T*nseg*R], "
                  "ctr u32[2+2*maxch]");
    uint64_t slots = ap.avail / (RS * K);
    if (slots == 0 || slots > 4096u || ap.avail != slots * RS * K || (bp.s->dtype != DT_BF16 && bp.s->dtype != DT_F32) ||
        bp.avail < slots * N * R || rk.avail < slots || (ctr.s->dtype != DT_I32 && ctr.s->dtype != DT_U32))
        RT_SV_BAD("SV_LORA_SGMV: pools must hold the same slot count (A exactly slots*nseg*R*K), B bf16|f32, ctr i32|u32");
    if (rt_l3_overlap(out.s, lf.s) || rt_l3_overlap(out.s, x.s) || rt_l3_overlap(out.s, ws.s) || rt_l3_overlap(out.s, ap.s) ||
        rt_l3_overlap(out.s, bp.s) || rt_l3_overlap(out.s, rk.s) || rt_l3_overlap(out.s, tab.s) || rt_l3_overlap(out.s, ctr.s) ||
        rt_l3_overlap(ws.s, lf.s) || rt_l3_overlap(ws.s, x.s) || rt_l3_overlap(ws.s, ap.s) || rt_l3_overlap(ws.s, bp.s) ||
        rt_l3_overlap(ws.s, rk.s) || rt_l3_overlap(ws.s, tab.s) || (res.s && rt_l3_overlap(ws.s, res.s)) ||
        rt_l3_overlap(ctr.s, ws.s) || rt_l3_overlap(ctr.s, tab.s) || rt_l3_overlap(ctr.s, x.s) || rt_l3_overlap(ctr.s, lf.s) ||
        rt_l3_overlap(ctr.s, ap.s) || rt_l3_overlap(ctr.s, bp.s) || rt_l3_overlap(ctr.s, rk.s) ||
        (res.s && rt_l3_overlap(ctr.s, res.s)) || (res.s && res.p != out.p && rt_l3_overlap(res.s, out.s)))
        RT_SV_BAD("SV_LORA_SGMV: aliasing between out, inputs and workspace is not allowed (out may equal residual)");
    if (((x.p | ap.p | bp.p | lf.p) & 15u) || ((out.p | (res.s ? res.p : 0)) & 7u))
        RT_SV_BAD("SV_LORA_SGMV: 16-byte aligned x/apool/bpool/lf and 8-byte aligned out/residual required");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint64_t gs = (uint64_t)maxch * NS, ge = (uint64_t)maxch * NT;
    if (gs > 0x7fffffffu || ge > 0x7fffffffu) RT_SV_BAD("SV_LORA_SGMV: grid too large");
    CUdeviceptr px = x.p, pa = ap.p, pb = bp.p, pr = rk.p, pt = tab.p, pl = lf.p, pres = res.s ? res.p : 0, po = out.p, pw = ws.p,
                pc = ctr.p;
    uint32_t bf16b = bp.s->dtype == DT_BF16 ? 1u : 0u, A = (uint32_t)slots;
    void *params[] = {&px, &pa, &pb, &pr, &pt, &pl, &pres, &po, &pw, &pc, &T, &N, &K, &R, &nseg, &n1, &n2, &maxch, &bf16b, &NS, &NT, &A, &KC};
    if (rt_sv_launch(st, RT_SV_FN_LORA_SHRINK, (unsigned)gs, 1u, 1u, 256u, params, errcode, errbuf, errsz) < 0) return -1;
    return rt_sv_launch(st, RT_SV_FN_LORA_EXPAND, (unsigned)ge, 1u, 1u, 256u, params, errcode, errbuf, errsz);
}

/* SV_ROPE_TABLE cos sin P half theta factor low_ff high_ff orig_ctx */
static int rt_sv_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t P, half;
    double theta, factor, lowf, highf, orig;
    if (!rt_sv_u32(a[2], 1, 1u << 24, &P) || !rt_sv_u32(a[3], 1, 4096, &half) || !rt_sv_f64(a[4], &theta) ||
        !(theta > 1.0) || !rt_sv_f64(a[5], &factor) || !rt_sv_f64(a[6], &lowf) || !rt_sv_f64(a[7], &highf) ||
        !rt_sv_f64(a[8], &orig) || (factor > 1.0 && !(highf > lowf && lowf > 0.0 && orig > 0.0)))
        RT_SV_BAD("SV_ROPE_TABLE expects cos sin P half theta>1 factor low_ff high_ff orig_ctx");
    RtSvArg c, s;
    uint64_t n = (uint64_t)P * half;
    if (!rt_sv_arg(st, a[0], false, DT_F32, n, &c) || !rt_sv_arg(st, a[1], false, DT_F32, n, &s) || c.s == s.s)
        RT_SV_BAD("SV_ROPE_TABLE: distinct cos sin f32[P*half]");
    if (st->cu.is_capturing) {
        RT_SV_ERR("ERR_CAPTURE", "SV_ROPE_TABLE uploads synchronously; build tables before capture");
        return -1;
    }
    float *hc = (float *)malloc(n * sizeof(float)), *hs = (float *)malloc(n * sizeof(float));
    double *inv = (double *)malloc((size_t)half * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_SV_ERR("ERR_OOM", "SV_ROPE_TABLE host buffers");
        return -1;
    }
    const double pi2 = 6.283185307179586476925286766559;
    for (uint32_t j = 0; j < half; ++j) {
        double f = pow(theta, -(double)(2u * j) / (double)(2u * half));
        if (factor > 1.0) {
            double wl = pi2 / f, low_wl = orig / lowf, high_wl = orig / highf;
            if (wl > low_wl) {
                f = f / factor;
            } else if (wl >= high_wl) {
                double sm = (orig / wl - lowf) / (highf - lowf);
                f = (1.0 - sm) * f / factor + sm * f;
            }
        }
        inv[j] = f;
    }
    for (uint32_t p = 0; p < P; ++p) {
        for (uint32_t j = 0; j < half; ++j) {
            double ang = (double)p * inv[j];
            hc[(size_t)p * half + j] = (float)cos(ang);
            hs[(size_t)p * half + j] = (float)sin(ang);
        }
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(c.p, hc, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 &&
               st->cu.cuMemcpyHtoDAsync_v2(s.p, hs, n * 4u, st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_SV_ERR("ERR_SESSION_POISONED", "SV_ROPE_TABLE upload failed");
        return -1;
    }
    return 1;
}

/* SV_SET_I32 / SV_SET_F32 dst[+off] csv: synchronous upload of comma separated values. */
static int rt_sv_set(RtState *st, char **a, bool is_f32, char *errcode, char *errbuf, size_t errsz) {
    const char *csv = a[1];
    uint64_t n = 1;
    for (const char *p = csv; *p; ++p) n += (*p == ',');
    if (!*csv) RT_SV_BAD("SV_SET: empty value list");
    RtSvArg d;
    if (!rt_sv_arg(st, a[0], false, -1, n, &d) || rt_dtype_size(d.s->dtype) != 4u ||
        (is_f32 ? d.s->dtype != DT_F32 : (d.s->dtype != DT_I32 && d.s->dtype != DT_U32)))
        RT_SV_BAD("SV_SET: destination must be a %s slot with room for %" PRIu64 " values", is_f32 ? "f32" : "i32|u32", n);
    if (st->cu.is_capturing) {
        RT_SV_ERR("ERR_CAPTURE", "SV_SET uploads synchronously; not allowed during capture");
        return -1;
    }
    uint32_t *buf = (uint32_t *)malloc(n * 4u);
    if (!buf) { RT_SV_ERR("ERR_OOM", "SV_SET host buffer"); return -1; }
    const char *p = csv;
    for (uint64_t i = 0; i < n; ++i) {
        char *end = NULL;
        errno = 0;
        if (is_f32) {
            float f = strtof(p, &end);
            memcpy(&buf[i], &f, 4);
        } else {
            long long v = strtoll(p, &end, 10);
            if (errno || v < INT32_MIN || v > (long long)UINT32_MAX) end = NULL;
            buf[i] = (uint32_t)v;
        }
        if (!end || end == p || (*end != ',' && *end != '\0') || (*end == '\0' && i + 1 != n)) {
            free(buf);
            RT_SV_BAD("SV_SET: malformed value %" PRIu64, i);
        }
        p = end + (*end == ',' ? 1 : 0);
    }
    bool ok = st->cu.cuMemcpyHtoDAsync_v2 &&
              st->cu.cuMemcpyHtoDAsync_v2(d.p, buf, n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    free(buf);
    if (!ok) {
        st->poisoned = true;
        RT_SV_ERR("ERR_SESSION_POISONED", "SV_SET upload failed");
        return -1;
    }
    return 1;
}

/* SV_GET_I32 src[+off] n -> "v0,v1,..." */
static int rt_sv_get(RtState *st, char **a, char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    if (!rt_sv_u32(a[1], 1, 4096, &n)) RT_SV_BAD("SV_GET_I32: 1 <= n <= 4096");
    RtSvArg s;
    if (!rt_sv_arg(st, a[0], false, DT_I32, n, &s)) RT_SV_BAD("SV_GET_I32: source must be i32|u32 with n values");
    if (st->cu.is_capturing) {
        RT_SV_ERR("ERR_CAPTURE", "SV_GET_I32 is synchronous; not allowed during capture");
        return -1;
    }
    int32_t buf[4096];
    bool ok = st->cu.cuMemcpyDtoHAsync_v2 &&
              st->cu.cuMemcpyDtoHAsync_v2(buf, s.p, (size_t)n * 4u, st->cu.stream) == CUDA_SUCCESS &&
              rt_cuda_sync(st) == CUDA_SUCCESS;
    if (!ok) {
        st->poisoned = true;
        RT_SV_ERR("ERR_SESSION_POISONED", "SV_GET_I32 download failed");
        return -1;
    }
    size_t used = 0;
    payload[0] = '\0';
    for (uint32_t i = 0; i < n; ++i) {
        int w = snprintf(payload + used, psz - used, i ? ",%d" : "%d", buf[i]);
        if (w < 0 || (size_t)w >= psz - used) RT_SV_BAD("SV_GET_I32: reply too large");
        used += (size_t)w;
    }
    return 1;
}

/* SV_COPY dst[+off] src[+off] n: stream-ordered device copy of n elements (equal element sizes, no overlap). */
static int rt_sv_copy(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    if (!rt_sv_u32(a[2], 1, 0x7fffffffu, &n)) RT_SV_BAD("SV_COPY: 1 <= n");
    RtSvArg d, s;
    if (!rt_sv_arg(st, a[0], false, -1, n, &d) || !rt_sv_arg(st, a[1], false, -1, n, &s) ||
        rt_dtype_size(d.s->dtype) != rt_dtype_size(s.s->dtype) || rt_dtype_size(d.s->dtype) == 0)
        RT_SV_BAD("SV_COPY: slots with equal element size and n elements after each offset");
    size_t bytes = (size_t)n * rt_dtype_size(d.s->dtype);
    if (d.p < s.p + bytes && s.p < d.p + bytes) RT_SV_BAD("SV_COPY: overlapping ranges");
    if (!st->cu.cuMemcpyDtoDAsync_v2 || st->cu.cuMemcpyDtoDAsync_v2(d.p, s.p, bytes, st->cu.stream) != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "SV_COPY failed");
        return -1;
    }
    return 1;
}

/* SV_ZERO dst[+off] n: stream-ordered zero fill of n elements of any dtype. */
static int rt_sv_zero(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t n;
    if (!rt_sv_u32(a[1], 1, 0x7fffffffu, &n)) RT_SV_BAD("SV_ZERO: 1 <= n");
    RtSvArg d;
    if (!rt_sv_arg(st, a[0], false, -1, n, &d) || rt_dtype_size(d.s->dtype) == 0) RT_SV_BAD("SV_ZERO: slot with n elements after the offset");
    if (!st->cu.cuMemsetD8Async ||
        st->cu.cuMemsetD8Async(d.p, 0, (size_t)n * rt_dtype_size(d.s->dtype), st->cu.stream) != CUDA_SUCCESS) {
        RT_SV_ERR("ERR_CUDA", "SV_ZERO failed");
        return -1;
    }
    return 1;
}

/* SV_ARGMAX logits R V pv pi sem out ostride ooff C: greedy rows, C CTAs per row (pv f32 / pi i32 [R*C] partials,
 * sem u32|i32[R] zeroed once). */
static int rt_sv_argmax(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t R, V, ostride, ooff, C;
    if (!rt_sv_u32(a[1], 1, 1u << 16, &R) || !rt_sv_u32(a[2], 1, 1u << 24, &V) || !rt_sv_u32(a[7], 0, 1u << 24, &ostride) ||
        !rt_sv_u32(a[8], 0, 1u << 24, &ooff) || !rt_sv_u32(a[9], 1, 1024, &C))
        RT_SV_BAD("SV_ARGMAX: bad scalar argument");
    RtSvArg lg, pv, pi, sem, out;
    if (!rt_sv_arg(st, a[0], false, DT_F32, (uint64_t)R * V, &lg) || !rt_sv_arg(st, a[3], false, DT_F32, (uint64_t)R * C, &pv) ||
        !rt_sv_arg(st, a[4], false, DT_I32, (uint64_t)R * C, &pi) || !rt_sv_arg(st, a[5], false, DT_I32, R, &sem) ||
        !rt_sv_arg(st, a[6], false, DT_I32, (uint64_t)(R - 1u) * ostride + ooff + 1u, &out))
        RT_SV_BAD("SV_ARGMAX: invalid tensor argument");
    if (rt_l3_overlap(pv.s, pi.s) || rt_l3_overlap(sem.s, pv.s) || rt_l3_overlap(sem.s, pi.s) ||
        rt_l3_overlap(out.s, lg.s) || rt_l3_overlap(out.s, pv.s) || rt_l3_overlap(out.s, pi.s) || rt_l3_overlap(out.s, sem.s) ||
        rt_l3_overlap(lg.s, pv.s) || rt_l3_overlap(lg.s, pi.s) || rt_l3_overlap(lg.s, sem.s))
        RT_SV_BAD("SV_ARGMAX: aliasing workspaces or output");
    if (!rt_sv_ensure_module(st, errcode, errbuf, errsz)) return -1;
    void *params[] = {&lg.p, &V, &pv.p, &pi.p, &sem.p, &out.p, &ostride, &ooff};
    return rt_sv_launch(st, RT_SV_FN_ARGMAX, R, C, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_cuda_serve_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                      char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "SV_", 3) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"SV_PREPARE", 0}, {"SV_PREP", 32}, {"SV_RMSNORM", 7}, {"SV_ROPE_KV", 13}, {"SV_ATTN", 20},
        {"SV_SAMPLE", 15}, {"SV_SPEC_ACCEPT", 17}, {"SV_W4_GEMM", 11}, {"SV_W4_PLAN", 2}, {"SV_ROPE_TABLE", 9},
        {"SV_SET_I32", 2}, {"SV_SET_F32", 2}, {"SV_GET_I32", 2}, {"SV_COPY", 3}, {"SV_ZERO", 2}, {"SV_W4_MODE", 1}, {"SV_ARGMAX", 10},
        {"SV_LORA_FIN", 4}, {"SV_LORA_PLAN", 5}, {"SV_LORA_SGMV", 18},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_SV_ERR("ERR_PARSE", "unknown SV verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_SV_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_SV_ERR("ERR_UNSUPPORTED", "SV kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_sv_ensure_module(st, errcode, errbuf, errsz) && rt_l3_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_sv_prep(st, a, errcode, errbuf, errsz);
        case 2: return rt_sv_rmsnorm(st, a, errcode, errbuf, errsz);
        case 3: return rt_sv_rope_kv(st, a, errcode, errbuf, errsz);
        case 4: return rt_sv_attn(st, a, errcode, errbuf, errsz);
        case 5: return rt_sv_sample(st, a, errcode, errbuf, errsz);
        case 6: return rt_sv_accept(st, a, errcode, errbuf, errsz);
        case 7: return rt_sv_w4_gemm(st, a, errcode, errbuf, errsz);
        case 8: {
            uint32_t N, K;
            if (!rt_sv_u32(a[0], 8, 1u << 24, &N) || N % 8u || !rt_sv_u32(a[1], 128, 1u << 20, &K) || K % 128u)
                RT_SV_BAD("SV_W4_PLAN expects N K (N %% 8 == 0, K %% 128 == 0)");
            uint32_t sp = rt_sv_w4_splits(st, N, K);
            snprintf(payload, psz, "%u %" PRIu64, sp, sp > 1u ? (uint64_t)sp * (uint64_t)N : 0u);
            return 1;
        }
        case 9: return rt_sv_rope_table(st, a, errcode, errbuf, errsz);
        case 10: return rt_sv_set(st, a, false, errcode, errbuf, errsz);
        case 11: return rt_sv_set(st, a, true, errcode, errbuf, errsz);
        case 12: return rt_sv_get(st, a, payload, psz, errcode, errbuf, errsz);
        case 13: return rt_sv_copy(st, a, errcode, errbuf, errsz);
        case 14: return rt_sv_zero(st, a, errcode, errbuf, errsz);
        case 16: return rt_sv_argmax(st, a, errcode, errbuf, errsz);
        case 17: return rt_sv_lora_fin(st, a, errcode, errbuf, errsz);
        case 18: return rt_sv_lora_plan(st, a, errcode, errbuf, errsz);
        case 19: return rt_sv_lora_sgmv(st, a, errcode, errbuf, errsz);
        default:
            if (strcmp(a[0], "gemv") == 0) st->cu.sv_gemv_off = false;
            else if (strcmp(a[0], "l3") == 0) st->cu.sv_gemv_off = true;
            else if (strcmp(a[0], "tc") == 0) st->cu.sv_tc_off = false, st->cu.sv_tc_all = false;
            else if (strcmp(a[0], "tcall") == 0) st->cu.sv_tc_all = true;
            else if (strcmp(a[0], "slice") == 0) st->cu.sv_tc_off = true, st->cu.sv_tc_all = false;
            else RT_SV_BAD("SV_W4_MODE expects gemv|l3|tc|tcall|slice");
            return 1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_SERVE_EXT_H */
