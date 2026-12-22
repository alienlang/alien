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
#include "rt_cuda_llama3_argmax_ptx.h"
#endif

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

/* Exposes sharded greedy argmax verbs (L3_ARGMAX_PREPARE, L3_ARGMAX_SHARD, L3_ARGMAX_MERGE) to
 * Alien-composed TP serving graphs without allocating a full-vocabulary logits all-gather. */
static int rt_l3am_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "L3_ARGMAX_", 10) != 0) return 0;
    if (!st->is_cuda || !st->cu.loaded) {
        strcpy(errcode, "ERR_NO_CUDA");
        snprintf(errbuf, errsz, "%s requires a CUDA session", verb);
        return -1;
    }
    if (strcmp(verb, "L3_ARGMAX_PREPARE") == 0) {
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
    if (strcmp(verb, "L3_ARGMAX_SHARD") == 0) {
        /* L3_ARGMAX_SHARD logits_h rec_h B V rank vocab_off */
        uint64_t lh = 0, rh = 0;
        int B = 0, V = 0, rank = 0, off = 0;
        if (ntoks != 9 || !rt_parse_u64(toks[3], &lh) || !rt_parse_u64(toks[4], &rh) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V) ||
            !rt_parse_int(toks[7], &rank) || !rt_parse_int(toks[8], &off) ||
            B < 1 || V < 1 || rank < 0 || off < 0) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD expects logits rec B V rank vocab_off");
            return -1;
        }
        if ((uint64_t)(uint32_t)off + (uint64_t)(uint32_t)V > (1ULL << 24)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD requires vocab_off + V <= 16777216");
            return -1;
        }
        RtSlot *ls = rt_lookup_handle(st, lh), *rs = rt_lookup_handle(st, rh);
        if (!ls || !rs || !ls->is_cuda || !rs->is_cuda || !ls->dev_ptr || !rs->dev_ptr ||
            ls->dtype != DT_BF16 || rs->dtype != DT_F32 ||
            (((uint64_t)ls->dev_ptr & 1ULL) != 0ULL) || (((uint64_t)rs->dev_ptr & 3ULL) != 0ULL)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD requires aligned CUDA bf16 logits and f32 rec slots");
            return -1;
        }
        uint64_t need_l = 0, rb_rows = 0, need_r = 0;
        if (__builtin_mul_overflow((uint64_t)(uint32_t)B, (uint64_t)(uint32_t)V, &need_l) ||
            __builtin_mul_overflow((uint64_t)(uint32_t)rank + 1u, (uint64_t)(uint32_t)B, &rb_rows) ||
            __builtin_mul_overflow(rb_rows, 4ULL, &need_r) ||
            (uint64_t)ls->numel < need_l || (uint64_t)rs->numel < need_r) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD slot size too small");
            return -1;
        }
        if ((ls->dev_ptr <= rs->dev_ptr) ? ((uint64_t)(rs->dev_ptr - ls->dev_ptr) < ls->nbytes)
                                         : ((uint64_t)(ls->dev_ptr - rs->dev_ptr) < rs->nbytes)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD logits and rec slots must not overlap");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        CUresult cr = rt_l3am_shard(st, ls->dev_ptr, rs->dev_ptr, (unsigned)B, (unsigned)V,
                                    (unsigned)rank, (unsigned)off);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "L3_ARGMAX_SHARD launch failed: %d", cr);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    if (strcmp(verb, "L3_ARGMAX_MERGE") == 0) {
        /* L3_ARGMAX_MERGE rec_h tokens_h B W */
        uint64_t rh = 0, th = 0;
        int B = 0, W = 0;
        if (ntoks != 7 || !rt_parse_u64(toks[3], &rh) || !rt_parse_u64(toks[4], &th) ||
            !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &W) || B < 1 || W < 1 || W > 8) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE expects rec tokens B W");
            return -1;
        }
        RtSlot *rs = rt_lookup_handle(st, rh), *ts = rt_lookup_handle(st, th);
        if (!rs || !ts || !rs->is_cuda || !ts->is_cuda || !rs->dev_ptr || !ts->dev_ptr ||
            rs->dtype != DT_F32 || ts->dtype != DT_I32 ||
            (((uint64_t)rs->dev_ptr & 3ULL) != 0ULL) || (((uint64_t)ts->dev_ptr & 3ULL) != 0ULL)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE requires aligned CUDA f32 rec and i32 tokens slots");
            return -1;
        }
        uint64_t wb_rows = 0, need_r = 0;
        if (__builtin_mul_overflow((uint64_t)(uint32_t)W, (uint64_t)(uint32_t)B, &wb_rows) ||
            __builtin_mul_overflow(wb_rows, 4ULL, &need_r) ||
            (uint64_t)rs->numel < need_r || (uint64_t)ts->numel < (uint64_t)(uint32_t)B) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE slot size too small");
            return -1;
        }
        if ((rs->dev_ptr <= ts->dev_ptr) ? ((uint64_t)(ts->dev_ptr - rs->dev_ptr) < rs->nbytes)
                                         : ((uint64_t)(rs->dev_ptr - ts->dev_ptr) < ts->nbytes)) {
            strcpy(errcode, "ERR_INVALID_ARG");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE rec and tokens slots must not overlap");
            return -1;
        }
        if (!rt_l3am_ensure(st)) {
            strcpy(errcode, "ERR_UNSUPPORTED");
            snprintf(errbuf, errsz, "L3_ARGMAX kernels unavailable");
            return -1;
        }
        CUresult cr = rt_l3am_merge(st, rs->dev_ptr, ts->dev_ptr, (unsigned)B, (unsigned)W);
        if (cr != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "L3_ARGMAX_MERGE launch failed: %d", cr);
            return -1;
        }
        st->cuda_launches++;
        return 1;
    }
    strcpy(errcode, "ERR_PARSE");
    snprintf(errbuf, errsz, "unknown L3_ARGMAX verb: %s", verb);
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_ARGMAX_H */
