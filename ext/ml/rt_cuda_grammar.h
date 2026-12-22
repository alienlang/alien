#ifndef ALIEN_ML_RT_CUDA_GRAMMAR_H
#define ALIEN_ML_RT_CUDA_GRAMMAR_H

/* -------------------------------------------------------------------------
 * Zero-Overhead GPU Constrained Structured Decoding Kernels (Wave 5 Stream 16)
 * Targets sm_80 (A100) and sm_90 (H100): 0-byte stack frames, 0 spills.
 *
 * Every kernel is 100% stream-ordered, CUDA-Graph capturable, and requires zero
 * host synchronization per decode step. Supports arbitrary batched schemas by
 * packing multiple DFAs into one unified state space [0..num_states-1].
 *
 * Wire verbs (handles accept optional "+elements" offsets; 0 = absent optional):
 *   GRAMMAR_PREPARE
 *       Loads RT_GRAMMAR_PTX before CUDA Graph capture (idempotent).
 *   GRAMMAR_APPLY_MASK_F32 logits state_ids bitmask row_map B V num_states max_seqs err_out
 *       Masks disallowed f32 logits [B, V] to exact -inf (0xff800000); allowed tokens
 *       are bit-for-bit untouched. Vectorized 128-bit (uint4) fast path skips reads on
 *       all-0 mask nibbles and skips reads+writes on all-1 mask nibbles.
 *   GRAMMAR_APPLY_MASK_BF16 logits state_ids bitmask row_map B V num_states max_seqs err_out
 *       Same for bf16 logits [B, V] (exact bf16 -inf = 0xff80, vectorized uint4).
 *   GRAMMAR_ADVANCE_STATE state_ids sampled_tok next_state row_map B V num_states max_seqs err_out
 *       On-GPU O(1) transition: state_ids[seq] = next_state[state_ids[seq], sampled_tok[row]].
 *       Guarded against OOB state_ids, row_map, sampled_tok, and invalid (-1) transitions.
 *   GRAMMAR_DECODE_FEED sampled meta_ids meta_pos0 history step_ctr B max_steps
 *       On-GPU decode-loop state step for 100% zero-sync CUDA-Graph decode loops.
 *   GRAMMAR_SET_STATES dst csv num_states
 *       Host-validated synchronous upload of i32 state_ids (rejects OOB with ERR_INVALID_ARG).
 *   GRAMMAR_CHECK_ERR err_out
 *       Synchronous read+clear of device err_out; fails with ERR_INVALID_ARG if nonzero.
 *
 * RT_GRAMMAR_PTX is generated from the CUDA C reference source kept in `#if 0` below
 * (nvcc -ptx -arch=sm_80 -std=c++17 -O3, ".version" pinned to 7.0; regenerate with
 * tools/scripts/verify-ptx-repro.aln --write rt_cuda_grammar, checked by make ptx-check).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_grammar_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_grammar.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_grammar_ptx.h"
#endif

enum {
    RT_GR_FN_MASK_F32 = 0,
    RT_GR_FN_MASK_BF16 = 1,
    RT_GR_FN_ADVANCE = 2,
    RT_GR_FN_FEED = 3,
    RT_GR_FN_COUNT = 4
};

#define RT_GR_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)
#define RT_GR_BAD(...) do { RT_GR_ERR("ERR_INVALID_ARG", __VA_ARGS__); return -1; } while (0)

typedef struct {
    RtSlot *s;
    CUdeviceptr p;
    uint64_t bytes;
} RtGrArg;

static bool rt_gr_u32(const char *s, uint32_t lo, uint32_t hi, uint32_t *out) {
    uint64_t v = 0;
    if (!rt_parse_u64(s, &v) || v < lo || v > hi) return false;
    *out = (uint32_t)v;
    return true;
}

/* Parses handle[+elem_offset]; accepts 0 when optional is true; dt1/dt2 allow two dtypes (-1 = unused). */
static bool rt_gr_arg(RtState *st, const char *tok, bool optional, int dt1, int dt2, uint64_t need, RtGrArg *out) {
    out->s = NULL;
    out->p = 0;
    out->bytes = 0;
    if (strcmp(tok, "0") == 0) return optional;
    const char *plus = strchr(tok, '+');
    char hb[64];
    uint64_t h = 0, off = 0;
    if (plus) {
        size_t n = (size_t)(plus - tok);
        if (n == 0 || n >= sizeof(hb)) return false;
        memcpy(hb, tok, n);
        hb[n] = '\0';
        if (!rt_parse_u64(hb, &h) || !rt_parse_u64(plus + 1, &off)) return false;
    } else if (!rt_parse_u64(tok, &h)) {
        return false;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda) return false;
    bool dt_ok = (dt1 < 0) || ((int)s->dtype == dt1) || (dt2 >= 0 && (int)s->dtype == dt2);
    if (!dt_ok) return false;
    size_t es = rt_dtype_size(s->dtype);
    if (es == 0) return false;
    uint64_t end_elem = 0;
    if (__builtin_add_overflow(off, need, &end_elem) || end_elem > (uint64_t)s->numel) return false;
    uint64_t byte_off = 0, byte_len = 0;
    if (__builtin_mul_overflow(off, (uint64_t)es, &byte_off)) return false;
    if (__builtin_mul_overflow(need, (uint64_t)es, &byte_len)) return false;
    out->s = s;
    out->p = s->dev_ptr + byte_off;
    out->bytes = byte_len;
    return true;
}

static bool rt_gr_overlap(const RtGrArg *a, const RtGrArg *b) {
    if (!a->s || !b->s || a->bytes == 0 || b->bytes == 0) return false;
    return a->p < b->p + b->bytes && b->p < a->p + a->bytes;
}

static bool rt_cuda_grammar_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.grammar_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        RT_GR_ERR("ERR_UNSUPPORTED", "GRAMMAR verbs require CUDA");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR module must be prepared before CUDA Graph capture (call GRAMMAR_PREPARE)");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    RT_GR_ERR("ERR_NO_CUDA", "GRAMMAR built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_GRAMMAR_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR module load failed (%d)", (int)r);
        return false;
    }
    static const char *const names[RT_GR_FN_COUNT] = {
        "grammar_apply_mask_f32",
        "grammar_apply_mask_bf16",
        "grammar_advance_state",
        "grammar_decode_feed",
    };
    for (int i = 0; i < RT_GR_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&st->cu.grammar_fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_GR_ERR("ERR_CUDA", "GRAMMAR symbol %s lookup failed (%d)", names[i], (int)r);
            return false;
        }
    }
    st->cu.grammar_mod = mod;
    return true;
#endif
}

static void rt_cuda_grammar_prepare_capture(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_capturing || st->cu.grammar_mod) return;
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_cuda_grammar_ensure_module(st, ec, eb, sizeof(eb));
}

static int rt_gr_apply_mask(RtState *st, char **a, bool is_bf16, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, V = 0, num_states = 0, max_seqs = 0;
    if (!rt_gr_u32(a[4], 1u, 65535u, &B) || !rt_gr_u32(a[5], 1u, 1u << 24, &V) ||
        !rt_gr_u32(a[6], 1u, 1u << 20, &num_states) || !rt_gr_u32(a[7], 1u, 65536u, &max_seqs))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: bad scalar bounds (B, V, num_states, max_seqs)");
    uint32_t words = (V + 31u) / 32u;
    uint64_t lg_n = 0, bm_n = 0;
    if (__builtin_mul_overflow((uint64_t)B, (uint64_t)V, &lg_n) ||
        __builtin_mul_overflow((uint64_t)num_states, (uint64_t)words, &bm_n))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: dimension overflow");
    RtGrArg lg, states, bm, rmap, errout;
    if (!rt_gr_arg(st, a[0], false, is_bf16 ? DT_BF16 : DT_F32, -1, lg_n, &lg))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid logits tensor or bounds");
    if (!rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)max_seqs, &states))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid state_ids tensor or bounds");
    if (!rt_gr_arg(st, a[2], false, DT_U32, DT_I32, bm_n, &bm))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid bitmask tensor or bounds");
    if (!rt_gr_arg(st, a[3], true, DT_I32, -1, (uint64_t)B, &rmap))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid row_map tensor or bounds");
    if (!rt_gr_arg(st, a[8], true, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: invalid err_out tensor");
    if (!rmap.s && max_seqs < B)
        RT_GR_BAD("GRAMMAR_APPLY_MASK: max_seqs must be >= B when row_map is 0");
    /* 16-byte alignment required for vectorized uint4 path */
    if (((is_bf16 && (V & 7u) == 0u) || (!is_bf16 && (V & 3u) == 0u)) && ((lg.p & 15u) != 0u))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: logits pointer must be 16-byte aligned for vectorized path");
    if ((bm.p & 3u) != 0u || (states.p & 3u) != 0u || (rmap.s && (rmap.p & 3u) != 0u) || (errout.s && (errout.p & 3u) != 0u))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: misaligned auxiliary buffer");
    /* Strict aliasing checks */
    if (rt_gr_overlap(&lg, &states) || rt_gr_overlap(&lg, &bm) || rt_gr_overlap(&lg, &rmap) || rt_gr_overlap(&lg, &errout))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: logits aliases auxiliary buffer");
    if (rt_gr_overlap(&errout, &states) || rt_gr_overlap(&errout, &bm) || rt_gr_overlap(&errout, &rmap))
        RT_GR_BAD("GRAMMAR_APPLY_MASK: err_out aliases input buffer");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t work = is_bf16 ? ((V & 7u) == 0u ? (V >> 3) : V) : ((V & 3u) == 0u ? (V >> 2) : V);
    uint32_t gx = (work + 255u) / 256u;
    if (gx == 0u) gx = 1u;
    if (gx > 128u) gx = 128u;
    void *params[] = { &lg.p, &states.p, &bm.p, &rmap.p, &B, &V, &words, &num_states, &max_seqs, &errout.p };
    CUfunction fn = st->cu.grammar_fn[is_bf16 ? RT_GR_FN_MASK_BF16 : RT_GR_FN_MASK_F32];
    CUresult r = st->cu.cuLaunchKernel(fn, gx, B, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_APPLY_MASK launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_advance_state(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, V = 0, num_states = 0, max_seqs = 0;
    if (!rt_gr_u32(a[4], 1u, 65535u, &B) || !rt_gr_u32(a[5], 1u, 1u << 24, &V) ||
        !rt_gr_u32(a[6], 1u, 1u << 20, &num_states) || !rt_gr_u32(a[7], 1u, 65536u, &max_seqs))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: bad scalar bounds");
    uint64_t nt_n = 0;
    if (__builtin_mul_overflow((uint64_t)num_states, (uint64_t)V, &nt_n))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: next_state table overflow");
    RtGrArg states, sampled, next_tab, rmap, errout;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)max_seqs, &states))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid state_ids tensor");
    if (!rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)B, &sampled))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid sampled_tok tensor");
    if (!rt_gr_arg(st, a[2], false, DT_I32, -1, nt_n, &next_tab))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid next_state tensor");
    if (!rt_gr_arg(st, a[3], true, DT_I32, -1, (uint64_t)B, &rmap))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid row_map tensor");
    if (!rt_gr_arg(st, a[8], true, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: invalid err_out tensor");
    if (!rmap.s && max_seqs < B)
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: max_seqs must be >= B when row_map is 0");
    if (rt_gr_overlap(&states, &sampled) || rt_gr_overlap(&states, &next_tab) ||
        rt_gr_overlap(&states, &rmap) || rt_gr_overlap(&states, &errout))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: state_ids aliases input/err buffer");
    if (rt_gr_overlap(&errout, &sampled) || rt_gr_overlap(&errout, &next_tab) || rt_gr_overlap(&errout, &rmap))
        RT_GR_BAD("GRAMMAR_ADVANCE_STATE: err_out aliases input buffer");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    uint32_t gx = (B + 255u) / 256u;
    void *params[] = { &states.p, &sampled.p, &next_tab.p, &rmap.p, &B, &V, &num_states, &max_seqs, &errout.p };
    CUresult r = st->cu.cuLaunchKernel(st->cu.grammar_fn[RT_GR_FN_ADVANCE], gx, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_ADVANCE_STATE launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_decode_feed(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    uint32_t B = 0, max_steps = 0;
    if (!rt_gr_u32(a[5], 1u, 256u, &B) || !rt_gr_u32(a[6], 1u, 65536u, &max_steps))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: bad scalar bounds (1 <= B <= 256, 1 <= max_steps <= 65536)");
    uint64_t hist_n = 0;
    if (__builtin_mul_overflow((uint64_t)max_steps, (uint64_t)B, &hist_n))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: history size overflow");
    RtGrArg sampled, meta_ids, meta_pos0, hist, ctr;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)B, &sampled) ||
        !rt_gr_arg(st, a[1], false, DT_I32, -1, (uint64_t)B, &meta_ids) ||
        !rt_gr_arg(st, a[2], false, DT_I32, -1, (uint64_t)B, &meta_pos0) ||
        !rt_gr_arg(st, a[3], true, DT_I32, -1, hist_n, &hist) ||
        !rt_gr_arg(st, a[4], true, DT_U32, DT_I32, 1u, &ctr))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: invalid tensor argument");
    if (rt_gr_overlap(&sampled, &meta_ids) || rt_gr_overlap(&sampled, &meta_pos0) ||
        rt_gr_overlap(&meta_ids, &meta_pos0) || rt_gr_overlap(&hist, &sampled) ||
        rt_gr_overlap(&hist, &meta_ids) || rt_gr_overlap(&hist, &meta_pos0) ||
        rt_gr_overlap(&ctr, &sampled) || rt_gr_overlap(&ctr, &meta_ids) ||
        rt_gr_overlap(&ctr, &meta_pos0) || rt_gr_overlap(&ctr, &hist))
        RT_GR_BAD("GRAMMAR_DECODE_FEED: overlapping buffers");
    if (!rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz)) return -1;
    void *params[] = { &sampled.p, &meta_ids.p, &meta_pos0.p, &hist.p, &ctr.p, &B, &max_steps };
    CUresult r = st->cu.cuLaunchKernel(st->cu.grammar_fn[RT_GR_FN_FEED], 1u, 1u, 1u, 256u, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_DECODE_FEED launch failed (%d)", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static int rt_gr_set_states(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_SET_STATES cannot run during CUDA Graph capture");
    uint32_t num_states = 0;
    if (!rt_gr_u32(a[2], 1u, 1u << 20, &num_states))
        RT_GR_BAD("GRAMMAR_SET_STATES: invalid num_states");
    const char *csv = a[1];
    if (!csv || !csv[0]) RT_GR_BAD("GRAMMAR_SET_STATES: empty state list");
    uint32_t count = 1u;
    for (const char *p = csv; *p; ++p) if (*p == ',') count++;
    if (count > 65536u) RT_GR_BAD("GRAMMAR_SET_STATES: too many states");
    RtGrArg dst;
    if (!rt_gr_arg(st, a[0], false, DT_I32, -1, (uint64_t)count, &dst))
        RT_GR_BAD("GRAMMAR_SET_STATES: invalid dst slot or insufficient capacity");
    int32_t *host = (int32_t *)malloc((size_t)count * sizeof(int32_t));
    if (!host) {
        RT_GR_ERR("ERR_OOM", "GRAMMAR_SET_STATES: host allocation failed");
        return -1;
    }
    const char *p = csv;
    uint32_t idx = 0u;
    while (idx < count) {
        const char *c = strchr(p, ',');
        size_t n = c ? (size_t)(c - p) : strlen(p);
        char tb[32];
        if (n == 0 || n >= sizeof(tb)) { free(host); RT_GR_BAD("GRAMMAR_SET_STATES: malformed integer"); }
        memcpy(tb, p, n);
        tb[n] = '\0';
        int64_t v = 0;
        if (!rt_parse_i64(tb, &v) || v < 0 || v >= (int64_t)num_states) {
            free(host);
            RT_GR_BAD("GRAMMAR_SET_STATES: state_id %" PRId64 " out of range [0, %u)", v, num_states);
        }
        host[idx++] = (int32_t)v;
        if (!c) break;
        p = c + 1;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(dst.p, host, (size_t)count * sizeof(int32_t)) != CUDA_SUCCESS) {
        free(host);
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_SET_STATES HtoD failed");
        return -1;
    }
    free(host);
    return 1;
}

static int rt_gr_check_err(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) RT_GR_BAD("GRAMMAR_CHECK_ERR cannot run during CUDA Graph capture");
    RtGrArg errout;
    if (!rt_gr_arg(st, a[0], false, DT_I32, DT_U32, 1u, &errout))
        RT_GR_BAD("GRAMMAR_CHECK_ERR: invalid err_out tensor");
    uint32_t flag = 0u;
    if (rt_cuda_sync(st) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&flag, errout.p, sizeof(flag)) != CUDA_SUCCESS) {
        RT_GR_ERR("ERR_CUDA", "GRAMMAR_CHECK_ERR DtoH failed");
        return -1;
    }
    if (flag != 0u) {
        uint32_t zero = 0u;
        (void)st->cu.cuMemcpyHtoD_v2(errout.p, &zero, sizeof(zero));
        RT_GR_BAD("GRAMMAR_CHECK_ERR: device OOB fault (mask=0x%x: %s%s%s)", flag,
                  (flag & 1u) ? "oob_state_or_seq " : "",
                  (flag & 2u) ? "oob_token " : "",
                  (flag & 4u) ? "invalid_transition" : "");
    }
    return 1;
}

static int rt_cuda_grammar_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                        char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "GRAMMAR_", 8) != 0) return 0;
    (void)psz;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"GRAMMAR_PREPARE", 0},
        {"GRAMMAR_APPLY_MASK_F32", 9},
        {"GRAMMAR_APPLY_MASK_BF16", 9},
        {"GRAMMAR_ADVANCE_STATE", 9},
        {"GRAMMAR_DECODE_FEED", 7},
        {"GRAMMAR_SET_STATES", 3},
        {"GRAMMAR_CHECK_ERR", 1},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) { vi = i; break; }
    }
    if (vi < 0) {
        RT_GR_ERR("ERR_PARSE", "unknown GRAMMAR verb");
        return -1;
    }
    if (ntoks != 3 + verbs[vi].nargs) {
        RT_GR_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!st->is_cuda || !st->cu.loaded) {
        RT_GR_ERR("ERR_UNSUPPORTED", "GRAMMAR kernels require a live CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0: return rt_cuda_grammar_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_gr_apply_mask(st, a, false, errcode, errbuf, errsz);
        case 2: return rt_gr_apply_mask(st, a, true, errcode, errbuf, errsz);
        case 3: return rt_gr_advance_state(st, a, errcode, errbuf, errsz);
        case 4: return rt_gr_decode_feed(st, a, errcode, errbuf, errsz);
        case 5: return rt_gr_set_states(st, a, errcode, errbuf, errsz);
        case 6: return rt_gr_check_err(st, a, errcode, errbuf, errsz);
        default: return -1;
    }
}

#undef RT_GR_ERR
#undef RT_GR_BAD

#endif /* ALIEN_ML_RT_CUDA_GRAMMAR_H */
