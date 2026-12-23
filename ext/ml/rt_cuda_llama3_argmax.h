#ifndef ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H
#define ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H

/* -------------------------------------------------------------------------
 * Wave 7: vocabulary-sharded greedy argmax for the TP Llama-3 whole-step graph (INIT option am=local).
 *
 * The default step gathers every rank's [B, V / W] logits shard ([W][B][V / W] bf16: 16 MiB at B = 64, V = 128256;
 * an NCCL all-gather over sockets on PCIe-only hosts) and transposes it before the argmax. A greedy engine needs only
 * the winner: each rank reduces its shard to one (key, global index) per row, the W x B records ride one tiny
 * all-reduce of a zeroed buffer (every rank fills only its own slice, so the sum equals an all-gather bit for bit and
 * takes the host one-shot path), and a merge kernel picks the winner. Same tie rule as SAMPLE_ARGMAX: the order-
 * preserving key of the bf16 value (NaN counts as the max) and, on equal keys, the lowest global index (shards are
 * contiguous and ascending in rank order), so the tokens equal the full-logits argmax.
 *   l3am_shard  grid B x 256 threads: rec[(rank * B + row) * 4 + {0, 1, 2}] = {key >> 16, key & 0xffff, index} as
 *               exact f32 integers (index < 2^24), element 3 = 0
 *   l3am_merge  one thread per row: tokens[row] = the best record over the W slices
 * RT_L3AM_PTX is generated from the CUDA C reference source below (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.0; tools/scripts/verify-ptx-repro.aln reproduces it).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_llama3_argmax_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_llama3_argmax.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#ifndef ALIEN_ML_HAVE_C9B_DIST_LEAVES
#error "L3 argmax requires ALIEN_ML_HAVE_C9B_DIST_LEAVES"
#endif
#include "rt_cuda_llama3_argmax_ptx.h"
#endif
_Static_assert(sizeof(CUdeviceptr) == 8 && sizeof(size_t) == 8 && INT_MAX == 2147483647, "C9B argmax ABI");
extern int64_t c9b_verb(const char *, int64_t, int64_t, int64_t);
extern int64_t c9b_arg_shape(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c9b_arg_slots(int64_t, int64_t, int64_t, int64_t, uint64_t, int64_t, uint64_t, uint64_t, int64_t, uint64_t);

/* Loads the two kernels once per session (false: the engine keeps the full-logits gather). */
static bool rt_l3am_ensure(RtState *st) {
    if (st->cu.l3am_mod) return true;
    if (st->cu.l3am_tried) return false;
    st->cu.l3am_tried = true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    CUmodule mod = NULL;
    if (!st->cu.cuModuleLoadDataEx || st->cu.cuModuleLoadDataEx(&mod, RT_L3AM_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return false;
    if (st->cu.cuModuleGetFunction(&st->cu.l3am_shard, mod, "l3am_shard") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&st->cu.l3am_merge, mod, "l3am_merge") != CUDA_SUCCESS) {
        if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    st->cu.l3am_mod = mod;
    return true;
#endif
}

/* Rank `rank`'s shard records of logits [B, V] (global indices off + i) into rec [W][B][4] f32 (only this rank's slice). */
static CUresult rt_l3am_shard(RtState *st, CUdeviceptr logits, CUdeviceptr rec, unsigned B, unsigned V, unsigned rank,
                              unsigned off) {
    void *a[] = {&logits, &rec, &B, &V, &rank, &off};
    return st->cu.cuLaunchKernel(st->cu.l3am_shard, B, 1, 1, 256, 1, 1, 0, st->cu.stream, a, NULL);
}

/* tokens [B] i32 = the winning global index of every row over the W gathered slices of rec. */
static CUresult rt_l3am_merge(RtState *st, CUdeviceptr rec, CUdeviceptr tokens, unsigned B, unsigned W) {
    void *a[] = {&rec, &tokens, &B, &W};
    return st->cu.cuLaunchKernel(st->cu.l3am_merge, (B + 255u) / 256u, 1, 1, 256, 1, 1, 0, st->cu.stream, a, NULL);
}

/* Bound even diagnostic reads to what fits, with the same truncation as snprintf("%s%s"). */
static void rt_l3am_message(char *dst, size_t size, const char *first, const char *second) {
    if (!size) return;
    size_t n = strnlen(first, size - 1);
    size_t m = strnlen(second, size - 1 - n);
    memcpy(dst, first, n);
    memcpy(dst + n, second, m);
    dst[n + m] = '\0';
}

/* Exposes sharded greedy argmax verbs (L3_ARGMAX_PREPARE, L3_ARGMAX_SHARD, L3_ARGMAX_MERGE) to
 * Alien-composed TP serving graphs without allocating a full-vocabulary logits all-gather. */
static int rt_l3am_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "L3_ARGMAX_", 10) != 0) return 0;
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        rt_l3am_message(errbuf, errsz, verb, " requires a CUDA session");
        return -1;
    }
    int64_t op = c9b_verb(verb + 10, strnlen(verb + 10, 8), 0, 0);
    if (op == 1) {
        if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_PREPARE takes no args");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        return 1;
    }
    if (op == 0) {
        strcpy(errcode, "ERR_PARSE");
        rt_l3am_message(errbuf, errsz, "unknown L3_ARGMAX verb: ", verb);
        return -1;
    }
    /* L3_ARGMAX_SHARD logits_h rec_h B V rank vocab_off */
    /* L3_ARGMAX_MERGE rec_h tokens_h B W */
    bool shard = op == 2;
    uint64_t in = 0, out = 0;
    int B = 0, width = 0, rank = 0, off = 0;
    int64_t rc;
    if (ntoks != (shard ? 9 : 7) || !rt_parse_u64(toks[3], &in) || !rt_parse_u64(toks[4], &out) ||
        !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &width) ||
        (shard && (!rt_parse_int(toks[7], &rank) || !rt_parse_int(toks[8], &off))) ||
        (rc = c9b_arg_shape(shard, B, width, rank, off)) == -1) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "%s expects %s", verb, shard ? "logits rec B V rank vocab_off" : "rec tokens B W");
        return -1;
    }
    if (rc == -2) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "L3_ARGMAX_SHARD requires vocab_off + V <= 16777216");
        return -1;
    }
    RtSlot *a = rt_lookup_handle(st, in), *z = rt_lookup_handle(st, out);
    rc = -1;
    if (a && z && a->is_cuda && z->is_cuda && a->dtype == (shard ? DT_BF16 : DT_F32) && z->dtype == (shard ? DT_F32 : DT_I32))
        rc = c9b_arg_slots(shard, B, width, rank, a->dev_ptr, a->numel, a->nbytes, z->dev_ptr, z->numel, z->nbytes);
    if (rc) {
        strcpy(errcode, "ERR_INVALID_ARG");
        if (rc == -1)
            snprintf(errbuf, errsz, "%s requires aligned CUDA %s slots", verb, shard ? "bf16 logits and f32 rec" : "f32 rec and i32 tokens");
        else if (rc == -2)
            snprintf(errbuf, errsz, "%s slot size too small", verb);
        else
            snprintf(errbuf, errsz, "%s %s slots must not overlap", verb, shard ? "logits and rec" : "rec and tokens");
        return -1;
    }
    if (!rt_l3am_ensure(st)) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
        return -1;
    }
    CUresult cr = shard ? rt_l3am_shard(st, a->dev_ptr, z->dev_ptr, B, width, rank, off)
                        : rt_l3am_merge(st, a->dev_ptr, z->dev_ptr, B, width);
    if (cr != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "%s launch failed: %d", verb, cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H */
