#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_H

#include "rt_cuda_llama3_tp4_kernels.h"
#include "rt_path_guard.h"
#include <pwd.h>
#include <stddef.h>

/* -------------------------------------------------------------------------
 * TP=2/4/8 Llama-3 Decode, Speculative Verify & Pipeline Prefill thin shell.
 *
 * Pure-CPU shape/sharding/matrix/concat/HF-chunking/L3-splitK/RoPE planning,
 * IEEE-754 F32/F16/BF16 -> BF16 norm gain conversion & finite verification,
 * binary checkpoint header check, page-table build, FNV-1a signature/run
 * fingerprinting, nccl.conf line matching, strtoll/oneshot policy, and
 * LLAMA3_* verb classification live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_llama3_tp4_leaves.aln).
 *
 * Safety invariants:
 * - C5 whole-step graph teardown destroys graphs before referenced buffers;
 *   rt_cgraph_discard retains a record engine-owned and non-replayable whenever
 *   cuGraphExecDestroy or capture-mode restore fails (is_capturing ||
 *   capture_stuck), preventing premature cuMemFree_v2 from poisoning the session.
 * - No unconfined stat(): index and checkpoint paths are resolved strictly
 *   through rt_path_guard.h (allowed roots, no "..", no symlinks below root;
 *   use ALIEN_ML_PATH_ROOTS for external checkpoint directories).
 * - Eager warmup pre-resolves every lazy S12/S14/transformer/W4T module and
 *   workspace before capture begins so graph capture never allocates lazily.
 * ------------------------------------------------------------------------- */

enum {
    LLAMA3_MAX_WORLD = 8, LLAMA3_MAX_LAYERS = 80, LLAMA3_MAX_BATCH = 64,
    LLAMA3_MAX_CONTEXT = 131072, LLAMA3_GROUP = 128, LLAMA3_MAX_RUN = 128
};
enum { L3_Q, L3_K, L3_V, L3_O, L3_GATE, L3_UP, L3_DOWN, L3_MATRICES };
enum { L3_ATTN, L3_FFN, L3_PHASES };
enum { L3_MODE_EAGER, L3_MODE_LAYER, L3_MODE_STEP };
#define RT_LLAMA3_OP_AGREE 71
#define RT_LLAMA3_OP_COMMIT 72

/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_llama3_tp4_leaves.aln. */
typedef struct {
    int64_t layers, dim, heads, kv, ffn, vocab, dh;
} RtL3tpShapeDesc;
typedef struct {
    int64_t hq, kv_dim, ff, local_vocab, blocks, q_len, kv_len, max_rows, max_pk, raw_bytes, codes_bytes, qkv_bytes,
        gu_bytes;
} RtL3tpShardDims;
typedef struct {
    int64_t padded_k, words, scales, raw_bytes, pack_gx;
} RtL3tpMatLayout;
typedef struct {
    int64_t words, scales, n, k;
} RtL3tpPartDesc;
typedef struct {
    int64_t n, k, padded_k, groups, tot_wb, tot_sb, wb[3], sb[3], wo[3], so[3];
} RtL3tpConcatPlan;
typedef struct {
    int64_t rank, world, n, k, row_sharded, embedding, t_rank, t_sh0, t_sh1, sdt, es_and_raw;
} RtL3tpHfReq;
typedef struct {
    int64_t padded_k, words, scales, dst_row_bytes, chunk_rows, src_row_bytes, col_off, err;
} RtL3tpHfPlan;
typedef struct {
    int64_t present, n, k, force_sp, default_sp;
} RtL3tpSplitItem;
typedef struct {
    int64_t use_l3, batch, batch_inv, fuse_qkv, fuse_gu, fast_norm, micro, pad;
} RtL3tpPlanReq;
typedef struct {
    int64_t split[10], ws_elems, sem_elems;
} RtL3tpPlanOut;

#define _L3O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtL3tpShapeDesc) == 56 && _L3O(RtL3tpShapeDesc, layers, 0) && _L3O(RtL3tpShapeDesc, dim, 8) &&
                   _L3O(RtL3tpShapeDesc, heads, 16) && _L3O(RtL3tpShapeDesc, kv, 24) &&
                   _L3O(RtL3tpShapeDesc, ffn, 32) && _L3O(RtL3tpShapeDesc, vocab, 40) && _L3O(RtL3tpShapeDesc, dh, 48) &&
                   sizeof(RtL3tpShardDims) == 104 && _L3O(RtL3tpShardDims, hq, 0) && _L3O(RtL3tpShardDims, kv_dim, 8) &&
                   _L3O(RtL3tpShardDims, ff, 16) && _L3O(RtL3tpShardDims, local_vocab, 24) &&
                   _L3O(RtL3tpShardDims, blocks, 32) && _L3O(RtL3tpShardDims, q_len, 40) &&
                   _L3O(RtL3tpShardDims, kv_len, 48) && _L3O(RtL3tpShardDims, max_rows, 56) &&
                   _L3O(RtL3tpShardDims, max_pk, 64) && _L3O(RtL3tpShardDims, raw_bytes, 72) &&
                   _L3O(RtL3tpShardDims, codes_bytes, 80) && _L3O(RtL3tpShardDims, qkv_bytes, 88) &&
                   _L3O(RtL3tpShardDims, gu_bytes, 96) && sizeof(RtL3tpMatLayout) == 40 &&
                   _L3O(RtL3tpMatLayout, padded_k, 0) && _L3O(RtL3tpMatLayout, words, 8) &&
                   _L3O(RtL3tpMatLayout, scales, 16) && _L3O(RtL3tpMatLayout, raw_bytes, 24) &&
                   _L3O(RtL3tpMatLayout, pack_gx, 32) && sizeof(RtL3tpPartDesc) == 32 &&
                   _L3O(RtL3tpPartDesc, words, 0) && _L3O(RtL3tpPartDesc, scales, 8) && _L3O(RtL3tpPartDesc, n, 16) &&
                   _L3O(RtL3tpPartDesc, k, 24) && sizeof(RtL3tpConcatPlan) == 144 && _L3O(RtL3tpConcatPlan, n, 0) &&
                   _L3O(RtL3tpConcatPlan, k, 8) && _L3O(RtL3tpConcatPlan, padded_k, 16) &&
                   _L3O(RtL3tpConcatPlan, groups, 24) && _L3O(RtL3tpConcatPlan, tot_wb, 32) &&
                   _L3O(RtL3tpConcatPlan, tot_sb, 40) && _L3O(RtL3tpConcatPlan, wb, 48) &&
                   _L3O(RtL3tpConcatPlan, sb, 72) && _L3O(RtL3tpConcatPlan, wo, 96) && _L3O(RtL3tpConcatPlan, so, 120) &&
                   sizeof(RtL3tpHfReq) == 88 && _L3O(RtL3tpHfReq, rank, 0) && _L3O(RtL3tpHfReq, world, 8) &&
                   _L3O(RtL3tpHfReq, n, 16) && _L3O(RtL3tpHfReq, k, 24) && _L3O(RtL3tpHfReq, row_sharded, 32) &&
                   _L3O(RtL3tpHfReq, embedding, 40) && _L3O(RtL3tpHfReq, t_rank, 48) && _L3O(RtL3tpHfReq, t_sh0, 56) &&
                   _L3O(RtL3tpHfReq, t_sh1, 64) && _L3O(RtL3tpHfReq, sdt, 72) && _L3O(RtL3tpHfReq, es_and_raw, 80) &&
                   sizeof(RtL3tpHfPlan) == 64 && _L3O(RtL3tpHfPlan, padded_k, 0) && _L3O(RtL3tpHfPlan, words, 8) &&
                   _L3O(RtL3tpHfPlan, scales, 16) && _L3O(RtL3tpHfPlan, dst_row_bytes, 24) &&
                   _L3O(RtL3tpHfPlan, chunk_rows, 32) && _L3O(RtL3tpHfPlan, src_row_bytes, 40) &&
                   _L3O(RtL3tpHfPlan, col_off, 48) && _L3O(RtL3tpHfPlan, err, 56) && sizeof(RtL3tpSplitItem) == 40 &&
                   _L3O(RtL3tpSplitItem, present, 0) && _L3O(RtL3tpSplitItem, n, 8) && _L3O(RtL3tpSplitItem, k, 16) &&
                   _L3O(RtL3tpSplitItem, force_sp, 24) && _L3O(RtL3tpSplitItem, default_sp, 32) &&
                   sizeof(RtL3tpPlanReq) == 64 && _L3O(RtL3tpPlanReq, use_l3, 0) && _L3O(RtL3tpPlanReq, batch, 8) &&
                   _L3O(RtL3tpPlanReq, batch_inv, 16) && _L3O(RtL3tpPlanReq, fuse_qkv, 24) &&
                   _L3O(RtL3tpPlanReq, fuse_gu, 32) && _L3O(RtL3tpPlanReq, fast_norm, 40) &&
                   _L3O(RtL3tpPlanReq, micro, 48) && _L3O(RtL3tpPlanReq, pad, 56) && sizeof(RtL3tpPlanOut) == 96 &&
                   _L3O(RtL3tpPlanOut, split, 0) && _L3O(RtL3tpPlanOut, ws_elems, 80) &&
                   _L3O(RtL3tpPlanOut, sem_elems, 88),
               "RtL3tp flat descriptor layout mismatch");
_Static_assert(RT_PA_BLOCK == 16 && LLAMA3_MAX_WORLD == 8 && LLAMA3_MAX_LAYERS == 80 && LLAMA3_MAX_BATCH == 64 &&
                   LLAMA3_MAX_CONTEXT == 131072 && LLAMA3_GROUP == 128 && LLAMA3_MAX_RUN == 128 &&
                   L3_MODE_EAGER == 0 && L3_MODE_LAYER == 1 && L3_MODE_STEP == 2 && L3_ATTN == 0 && L3_FFN == 1 &&
                   L3_PHASES == 2 && L3_MATRICES == 7 && DT_I32 == 2 && DT_BF16 == 8 && sizeof(RtSlot) == 224 &&
                   offsetof(RtSlot, dev_ptr) == 104,
               "L3TP leaf constants and RtSlot mismatch");

#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "ext/ml/rt_cuda_llama3_tp4.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_b.o"
#endif

typedef struct {
    int64_t n_graphs, n_evs, n_ptrs;
    uint64_t graphs[162], evs[335], ptrs[1856];
} RtW8dL3Close;
typedef struct {
    int64_t n[7], k[7], rs[7], roff[7], coff[7];
    uint32_t expect_hdr[10];
    int64_t max_rows, tmp_bytes, scale_bits;
} RtW8dL3WtTbl;
typedef struct {
    int64_t kind;
    uint64_t p0, p1, p2, p3;
    int64_t u0, u1, u2;
} RtW8dL3Op;
_Static_assert(sizeof(RtW8dL3Close) == 18848 && _L3O(RtW8dL3Close, n_graphs, 0) && _L3O(RtW8dL3Close, n_evs, 8) &&
                   _L3O(RtW8dL3Close, n_ptrs, 16) && _L3O(RtW8dL3Close, graphs, 24) && _L3O(RtW8dL3Close, evs, 1320) &&
                   _L3O(RtW8dL3Close, ptrs, 4000) && sizeof(RtW8dL3WtTbl) == 344 && _L3O(RtW8dL3WtTbl, n, 0) &&
                   _L3O(RtW8dL3WtTbl, k, 56) && _L3O(RtW8dL3WtTbl, rs, 112) && _L3O(RtW8dL3WtTbl, roff, 168) &&
                   _L3O(RtW8dL3WtTbl, coff, 224) && _L3O(RtW8dL3WtTbl, expect_hdr, 280) &&
                   _L3O(RtW8dL3WtTbl, max_rows, 320) && _L3O(RtW8dL3WtTbl, tmp_bytes, 328) &&
                   _L3O(RtW8dL3WtTbl, scale_bits, 336) && sizeof(RtW8dL3Op) == 64 && _L3O(RtW8dL3Op, kind, 0) &&
                   _L3O(RtW8dL3Op, p0, 8) && _L3O(RtW8dL3Op, p1, 16) && _L3O(RtW8dL3Op, p2, 24) &&
                   _L3O(RtW8dL3Op, p3, 32) && _L3O(RtW8dL3Op, u0, 40) && _L3O(RtW8dL3Op, u1, 48) &&
                   _L3O(RtW8dL3Op, u2, 56),
               "W8D L3 flat struct layout mismatch");

extern int64_t w8d_l3_collect_close(uint8_t *m, int64_t mlen, uint8_t *out, int64_t olen);
extern int64_t w8d_l3_plan_buffers(uint8_t *m, int64_t mlen, const uint8_t *sd, int64_t sdlen, uint8_t *out,
                                   int64_t olen);
extern int64_t w8d_l3_build_split_items(const uint8_t *m, int64_t mlen, const uint8_t *force, int64_t flen,
                                        uint8_t *items, int64_t ilen);
extern int64_t w8d_l3_apply_l3_plan(uint8_t *m, int64_t mlen, const uint8_t *items, int64_t ilen, const uint8_t *po,
                                    int64_t plen);
extern int64_t w8d_l3_weight_table(const uint8_t *m, int64_t mlen, const uint8_t *sd, int64_t sdlen, uint8_t *out,
                                   int64_t olen);
extern int64_t w8d_l3_hf_tensor_name(int64_t kind, int64_t g_layer, int64_t w_idx, uint8_t *out, int64_t olen);
extern int64_t w8d_l3_hf_chunk_step(const uint8_t *req, int64_t rlen, int64_t r0, uint8_t *out, int64_t olen);
extern int64_t w8d_l3_init_model_fields(uint8_t *m, int64_t mlen, const uint8_t *sd, int64_t sdlen, const uint8_t *cfg,
                                        int64_t clen);
extern int64_t w8d_l3_compute_plan(const uint8_t *m, int64_t mlen, int64_t layer_idx, int64_t phase, uint8_t *ops,
                                   int64_t olen);
extern int64_t w8d_l3_step_epilogue_plan(const uint8_t *m, int64_t mlen, int64_t flags, uint8_t *out, int64_t olen);
extern int64_t w8d_l3_linear_w4t_plan(int64_t batch, int64_t n_k, int64_t x_ptr, int64_t out_ptr, uint8_t *out,
                                      int64_t olen);
extern int64_t w8d_l3_agree_and_graph_plan(uint8_t *m, int64_t mlen, const uint8_t *req, int64_t rlen, uint8_t *out,
                                           int64_t olen);
extern int64_t w8d_l3_dispatch_check(int64_t vid_argc, int64_t flags, const uint8_t *m, int64_t mlen,
                                     const uint8_t *tok0, int64_t t0len, const uint8_t *tok1, int64_t t1len,
                                     uint8_t *out, int64_t olen);
extern int64_t w8d_l3_fmt_run_reply(int64_t kind, const uint8_t *hdr, int64_t hlen, const uint8_t *tokens, int64_t tlen,
                                    uint8_t *out, int64_t olen);
extern int64_t w8d_l3_init_signature(uint8_t *m, int64_t mlen, int64_t sig, int64_t step, int64_t pp_w,
                                     const uint8_t *data, int64_t dlen);
extern int64_t w8d_l3_norm_check(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_llama3_tp4.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_llama3_tp4_leaves.o"
#endif
extern int64_t l3tp_as_classify_verb(const uint8_t *v, int64_t n);
extern int64_t l3tp_as_shape_select(const uint8_t *s, int64_t n, uint8_t *out, int64_t olen);
extern int64_t l3tp_as_shape_fits(const uint8_t *sh, int64_t slen, int64_t world);
extern int64_t l3tp_as_shard_dims(const uint8_t *sh, int64_t slen, int64_t w_b_cap, uint8_t *out, int64_t olen);
extern int64_t l3tp_as_matrix_layout(int64_t n, int64_t k, int64_t embedding, uint8_t *out, int64_t olen);
extern int64_t l3tp_as_concat_plan(const uint8_t *parts, int64_t plen, int64_t count, uint8_t *out, int64_t olen);
extern int64_t l3tp_as_convert_norm_bf16(const uint8_t *raw, int64_t rlen, uint8_t *dst, int64_t dlen, int64_t count,
                                         int64_t fc);
extern int64_t l3tp_as_check_bin_hdr(const uint8_t *hdr, int64_t hlen, const uint8_t *expect, int64_t elen);
extern int64_t l3tp_as_hf_matrix_plan(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t l3tp_as_fill_page_table(uint8_t *out, int64_t olen, int64_t batch, int64_t blocks, int64_t spec);
extern int64_t l3tp_as_fnv1a_bytes(int64_t seed, const uint8_t *data, int64_t n);
extern int64_t l3tp_as_fnv1a_u32s(int64_t seed, const uint8_t *vals, int64_t vlen, int64_t count);
extern int64_t l3tp_as_agree_meta3(int64_t sig, int64_t graphs);
extern int64_t l3tp_as_wants_all_one(const uint8_t *wants, int64_t wlen, int64_t w);
extern int64_t l3tp_as_conf_match_line(const uint8_t *line, int64_t llen, const uint8_t *key, int64_t klen,
                                       uint8_t *out_val, int64_t vsz);
extern int64_t l3tp_as_strtoll_nz(const uint8_t *s, int64_t n);
extern int64_t l3tp_as_oneshot_policy(const uint8_t *env_s, int64_t n, int64_t world, int64_t shm_off, uint8_t *out_b,
                                      int64_t olen);
extern int64_t l3tp_as_parse_splits(const uint8_t *s, int64_t n, uint8_t *out_i32, int64_t olen);
extern int64_t l3tp_as_plan_l3(const uint8_t *req, int64_t rlen, const uint8_t *items, int64_t ilen, uint8_t *out,
                               int64_t olen);
extern int64_t l3tp_as_rope_params(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

typedef struct {
    int layers, dim, heads, kv, ffn, vocab, dh;
} RtLlama3Shape;

/* Wave 6: true when every sharded dimension of `s` splits evenly over `world` ranks (TP = 2, 4 or 8). */
static inline bool rt_llama3_shape_fits(const RtLlama3Shape *s, int world) {
    RtL3tpShapeDesc sd = {s->layers, s->dim, s->heads, s->kv, s->ffn, s->vocab, s->dh};
    return l3tp_as_shape_fits((const uint8_t *)&sd, (int64_t)sizeof(sd), world) != 0;
}

typedef struct {
    CUdeviceptr words, scales;
    uint32_t n, k, l3_splits;
} RtLlama3Matrix;

typedef struct {
    RtLlama3Matrix weight[L3_MATRICES], qkv, gu;
    CUdeviceptr norm[L3_PHASES];
    RtSlot keys, values, kscale, vscale;
    CUgraphExec compute[L3_PHASES];
} RtLlama3Layer;

typedef struct RtLlama3Model {
    RtLlama3Shape shape;
    int pg_id, rank, world, batch, capacity, blocks, step, graph_count;
    bool fixture, use_graphs, ready, have_logits;
    uint64_t next_run, input_signature;
    int32_t input_tokens[LLAMA3_MAX_BATCH];
    size_t weight_bytes, cache_bytes, peak_vram;
    RtLlama3Kernels kernels;
    void *paged_state;
    RtLlama3Matrix embed, head;
    RtLlama3Layer layer[LLAMA3_MAX_LAYERS];
    CUdeviceptr final_norm, cos, sin, pos;
    CUdeviceptr x, attn, resid, down, normed, gate, up, local_logits, gathered;
    RtSlot q, k, v, attention, block_table, lengths, slots, tokens;
    uint64_t logits_handle;
    CUevent timing[LLAMA3_MAX_LAYERS * L3_PHASES + 3][2];
    double gpu_ms, allreduce_ms, other_nccl_ms;
    int mode, step_graph;
    CUdeviceptr dstep;
    CUgraphExec control;
    RtSlot ctl_tokens;
    CUevent control_ev[2];
    bool control_due;
    double control_ms;
    uint64_t step_replays;
    char mode_reason[96];
    int64_t oneshot_req;
    char oneshot_reason[128];
    bool use_l3;
    CUdeviceptr l3_ws, l3_sem;
    bool fast_norm, fuse_qkv, fuse_gu, qkv_alias;
    CUdeviceptr qkv_out, gu_out;
    char gemm_name[96];
    bool hf_ckpt;
    double rope_theta;
    float rms_eps;
    bool rope_llama3;
    double rope_factor, rope_low_freq, rope_high_freq;
    int rope_orig_max_pos;
    double load_ms;
    char rope_desc[64];
    int kv_dtype;
    void *kvq_state;
    int spec;
    bool batch_inv;
    int pa_pb;
    CUdeviceptr spec_in, spec_bc;
    RtSlot spec_out;
    bool shared;
    const struct RtLlama3Model *lender;
    bool local_am;
    CUdeviceptr am_rec;
    int micro, row0, ov_blocks;
    CUstream ov_stream;
    CUevent ov_ev[5];
    bool pp_req;
    int layer0, pp_world;
    struct RtL3pp *pp;
} RtLlama3Model;
_Static_assert(sizeof(RtLlama3Matrix) == 32 && _L3O(RtLlama3Matrix, words, 0) && _L3O(RtLlama3Matrix, scales, 8) &&
                   _L3O(RtLlama3Matrix, n, 16) && _L3O(RtLlama3Matrix, k, 20) && _L3O(RtLlama3Matrix, l3_splits, 24) &&
                   sizeof(RtLlama3Layer) == 1216 && _L3O(RtLlama3Layer, weight, 0) && _L3O(RtLlama3Layer, qkv, 224) &&
                   _L3O(RtLlama3Layer, gu, 256) && _L3O(RtLlama3Layer, norm, 288) && _L3O(RtLlama3Layer, keys, 304) &&
                   offsetof(RtLlama3Layer, keys) + offsetof(RtSlot, dev_ptr) == 408 &&
                   _L3O(RtLlama3Layer, values, 528) &&
                   offsetof(RtLlama3Layer, values) + offsetof(RtSlot, dev_ptr) == 632 &&
                   _L3O(RtLlama3Layer, compute, 1200) && sizeof(RtLlama3Model) == 103512 &&
                   _L3O(RtLlama3Model, shape.layers, 0) && _L3O(RtLlama3Model, shape.dim, 4) &&
                   _L3O(RtLlama3Model, shape.heads, 8) && _L3O(RtLlama3Model, shape.kv, 12) &&
                   _L3O(RtLlama3Model, shape.ffn, 16) && _L3O(RtLlama3Model, shape.vocab, 20) &&
                   _L3O(RtLlama3Model, shape.dh, 24) && _L3O(RtLlama3Model, pg_id, 28) &&
                   _L3O(RtLlama3Model, rank, 32) && _L3O(RtLlama3Model, world, 36) && _L3O(RtLlama3Model, batch, 40) &&
                   _L3O(RtLlama3Model, capacity, 44) && _L3O(RtLlama3Model, blocks, 48) &&
                   _L3O(RtLlama3Model, fixture, 60) && _L3O(RtLlama3Model, use_graphs, 61) &&
                   _L3O(RtLlama3Model, ready, 62) && _L3O(RtLlama3Model, have_logits, 63) &&
                   _L3O(RtLlama3Model, input_signature, 72) && _L3O(RtLlama3Model, embed, 448) &&
                   _L3O(RtLlama3Model, head, 480) && _L3O(RtLlama3Model, layer, 512) &&
                   _L3O(RtLlama3Model, final_norm, 97792) && _L3O(RtLlama3Model, pos, 97816) &&
                   _L3O(RtLlama3Model, x, 97824) && _L3O(RtLlama3Model, attn, 97832) &&
                   _L3O(RtLlama3Model, resid, 97840) && _L3O(RtLlama3Model, down, 97848) &&
                   _L3O(RtLlama3Model, normed, 97856) && _L3O(RtLlama3Model, gate, 97864) &&
                   _L3O(RtLlama3Model, up, 97872) && _L3O(RtLlama3Model, local_logits, 97880) &&
                   _L3O(RtLlama3Model, gathered, 97888) && _L3O(RtLlama3Model, q, 97896) &&
                   _L3O(RtLlama3Model, k, 98120) && _L3O(RtLlama3Model, v, 98344) &&
                   _L3O(RtLlama3Model, attention, 98568) && _L3O(RtLlama3Model, block_table, 98792) &&
                   _L3O(RtLlama3Model, lengths, 99016) && _L3O(RtLlama3Model, slots, 99240) &&
                   _L3O(RtLlama3Model, tokens, 99464) && _L3O(RtLlama3Model, timing, 99696) &&
                   _L3O(RtLlama3Model, mode, 102328) && _L3O(RtLlama3Model, dstep, 102336) &&
                   _L3O(RtLlama3Model, control, 102344) && _L3O(RtLlama3Model, ctl_tokens, 102352) &&
                   _L3O(RtLlama3Model, control_ev, 102576) && _L3O(RtLlama3Model, mode_reason, 102616) &&
                   _L3O(RtLlama3Model, use_l3, 102848) && _L3O(RtLlama3Model, l3_ws, 102856) &&
                   _L3O(RtLlama3Model, l3_sem, 102864) && _L3O(RtLlama3Model, fast_norm, 102872) &&
                   _L3O(RtLlama3Model, fuse_qkv, 102873) && _L3O(RtLlama3Model, fuse_gu, 102874) &&
                   _L3O(RtLlama3Model, qkv_alias, 102875) && _L3O(RtLlama3Model, qkv_out, 102880) &&
                   _L3O(RtLlama3Model, gu_out, 102888) && _L3O(RtLlama3Model, gemm_name, 102896) &&
                   _L3O(RtLlama3Model, rope_theta, 103000) && _L3O(RtLlama3Model, rms_eps, 103008) &&
                   _L3O(RtLlama3Model, rope_desc, 103056) && _L3O(RtLlama3Model, kv_dtype, 103120) &&
                   _L3O(RtLlama3Model, spec, 103136) && _L3O(RtLlama3Model, batch_inv, 103140) &&
                   _L3O(RtLlama3Model, shared, 103392) && _L3O(RtLlama3Model, local_am, 103408) &&
                   _L3O(RtLlama3Model, am_rec, 103416) && _L3O(RtLlama3Model, micro, 103424) &&
                   _L3O(RtLlama3Model, layer0, 103492) && _L3O(RtLlama3Model, pp, 103504),
               "W8D RtLlama3Model layout mismatch");
#undef _L3O

typedef struct {
    RtState *st;
    char *code, *message;
    size_t capacity;
} RtLlama3Call;

static bool rt_llama3_error(RtLlama3Call call, const char *code, const char *message) {
    strcpy(call.code, code);
    snprintf(call.message, call.capacity, "%s", message);
    return false;
}

static bool rt_llama3_cuda(RtLlama3Call call, CUresult result, const char *operation) {
    if (result == CUDA_SUCCESS) return true;
    strcpy(call.code, "ERR_CUDA");
    snprintf(call.message, call.capacity, "Llama-3 %s failed: %d", operation, result);
    return false;
}

static bool rt_llama3_alloc(RtLlama3Call c, CUdeviceptr *dst, size_t bytes) {
    CUresult r = c.st->cu.cuMemAlloc_v2(dst, bytes);
    if (r == CUDA_SUCCESS) return true;
    *dst = 0;
    return rt_llama3_cuda(c, r, "device allocation");
}

static bool rt_llama3_buffer(RtLlama3Call c, RtSlot *s, RtDtype type, int64_t elements) {
    s->is_cuda = true;
    s->dtype = type;
    s->numel = elements;
    s->nbytes = (size_t)elements * rt_dtype_size(type);
    return rt_llama3_alloc(c, &s->dev_ptr, s->nbytes);
}

static void rt_llama3_free(RtState *st, CUdeviceptr p) {
    if (p && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(p);
}

static void rt_llama3_free_matrix(RtState *st, const RtLlama3Matrix *w) {
    rt_llama3_free(st, w->words);
    rt_llama3_free(st, w->scales);
}

static void rt_llama3_compute_shard_dims(const RtLlama3Model *m, RtL3tpShardDims *out) {
    RtL3tpShapeDesc sd = {m->shape.layers, m->shape.dim,   m->shape.heads, m->shape.kv,
                          m->shape.ffn,    m->shape.vocab, m->shape.dh};
    int64_t wbc =
        ((int64_t)m->world & 255) | (((int64_t)m->batch & 255) << 8) | (((int64_t)(uint32_t)m->capacity) << 16);
    memset(out, 0, sizeof(*out));
    (void)l3tp_as_shard_dims((const uint8_t *)&sd, (int64_t)sizeof(sd), wbc, (uint8_t *)out, (int64_t)sizeof(*out));
}

#include "rt_cuda_llama3_tp4_turbo.h"
#include "rt_cuda_llama3_argmax.h"
#include "rt_cuda_llama3_overlap.h"

/* W7 R2 pipeline prefill (rt_cuda_llama3_pp.h, included before rt_llama3_init). */
static bool rt_l3pp_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, CUdeviceptr x, CUdeviceptr out);
static bool rt_l3pp_hf_rowpar(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f, const char *name, int i,
                              int w, CUdeviceptr raw_dev, size_t raw_bytes, CUdeviceptr codes_dev, CUdeviceptr err_dev);
static bool rt_l3pp_fixture_rowpar(RtLlama3Call c, RtLlama3Model *m, int i, int w, float scale, CUdeviceptr tmp, int fd,
                                   uint8_t *io);
static void rt_l3pp_close(RtState *st, RtLlama3Model *m);

static void rt_llama3_close(RtState *st) {
    RtLlama3Model *m = st->llama3_model;
    if (!m) return;
    st->llama3_model = NULL;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!cap_blocked && st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(st->cu.stream);
    if (m->step_graph) {
        int gid = rt_cgraph_lookup(st, m->step_graph);
        if (!cap_blocked && gid) (void)rt_cgraph_discard(st, gid);
        m->step_graph = 0;
    }
    RtW8dL3Close cl;
    if (w8d_l3_collect_close((uint8_t *)m, (int64_t)sizeof(*m), (uint8_t *)&cl, (int64_t)sizeof(cl)) == 0) {
        bool cu_ok = st->cu.loaded && !st->poisoned && !cap_blocked;
        for (int64_t i = 0; i < cl.n_graphs; ++i) {
            if (!cap_blocked && st->cu.cuGraphExecDestroy)
                (void)st->cu.cuGraphExecDestroy((CUgraphExec)(uintptr_t)cl.graphs[i]);
            else if (cap_blocked)
                (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)cl.graphs[i]);
        }
        for (int64_t i = 0; i < cl.n_evs; ++i) {
            if (cu_ok && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)cl.evs[i]);
            else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)cl.evs[i]);
        }
        for (int64_t i = 0; i < cl.n_ptrs; ++i) rt_llama3_free(st, (CUdeviceptr)cl.ptrs[i]);
    }
    if (rt_lookup_handle(st, m->logits_handle)) rt_free_slot_idx(st, rt_handle_slot(m->logits_handle));
    void *outer_paged_state = st->cu.paged_attn;
    st->cu.paged_attn = m->paged_state;
    rt_cuda_paged_attn_teardown(st);
    st->cu.paged_attn = outer_paged_state;
    rt_l3t_close(st, m);
    rt_l3ov_close(st, m);
    rt_l3pp_close(st, m);
    rt_llama3_kernels_destroy(st, &m->kernels);
    free(m);
}

static bool rt_llama3_peak(RtLlama3Call c, RtLlama3Model *m) {
    size_t available, total;
    if (!rt_llama3_cuda(c, c.st->cu.cuMemGetInfo_v2(&available, &total), "memory accounting")) return false;
    if (m->peak_vram < total - available) m->peak_vram = total - available;
    return true;
}

/* A checked checkpoint stream. All fields are little-endian. Matrices come in
 * the order below as row-major INT4 codes (zero point 8) and FP32 group scales.
 * Normalize gains are BF16. The input is read in bounded chunks. */
static bool rt_llama3_read(RtLlama3Call c, int fd, void *dst, size_t bytes) {
    for (size_t off = 0; off < bytes;) {
        ssize_t n = read(fd, (uint8_t *)dst + off, bytes - off);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return rt_llama3_error(c, "ERR_IO", "incomplete Llama-3 checkpoint");
        off += (size_t)n;
    }
    return true;
}

static bool rt_llama3_load(RtLlama3Call c, int fd, CUdeviceptr dst, size_t bytes, uint8_t *io) {
    const size_t chunk = 4u * 1024u * 1024u;
    for (size_t off = 0; off < bytes;) {
        size_t n = bytes - off < chunk ? bytes - off : chunk;
        if (!rt_llama3_read(c, fd, io, n) ||
            !rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(dst + off, io, n), "checkpoint upload")) return false;
        off += n;
    }
    return true;
}

static bool rt_llama3_matrix(RtLlama3Call c, RtLlama3Model *m, RtLlama3Matrix *w, int n, int k, unsigned row_off,
                             unsigned col_off, uint32_t seed, float scale, bool embedding, CUdeviceptr temporary,
                             int fd, uint8_t *io) {
    RtL3tpMatLayout ml = {0};
    if (!l3tp_as_matrix_layout(n, k, embedding ? 1 : 0, (uint8_t *)&ml, (int64_t)sizeof(ml)))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 matrix dimensions");
    w->n = (uint32_t)n;
    w->k = (uint32_t)k;
    uint32_t padded_k = (uint32_t)ml.padded_k;
    size_t words = (size_t)ml.words, scales = (size_t)ml.scales;
    if (!rt_llama3_alloc(c, &w->words, words * 4) || !rt_llama3_alloc(c, &w->scales, scales * 4)) return false;
    m->weight_bytes += (words + scales) * 4;
    CUdeviceptr src = embedding ? w->words : temporary;
    if (fd >= 0) {
        if (!rt_llama3_load(c, fd, src, (size_t)ml.raw_bytes, io) || !rt_llama3_load(c, fd, w->scales, scales * 4, io))
            return false;
    } else {
        uint32_t bits;
        memcpy(&bits, &scale, sizeof(bits));
        if (!rt_llama3_fill_words(c.st, &m->kernels, src, w->n, w->k / 8u, row_off, col_off / 8u, seed, c.code,
                                  c.message, c.capacity) ||
            !rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(w->scales, bits, scales, c.st->cu.stream),
                            "scale initialization"))
            return false;
    }
    if (embedding) return true;
    void *params[] = {&src, &w->words, &w->n, &w->k, &padded_k};
    if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_pack, (uint32_t)ml.pack_gx, 1, 0, params, c.code, c.message, c.capacity) <
        0)
        return false;
    return fd < 0 || rt_llama3_cuda(c, rt_cuda_sync(c.st), "checkpoint packing");
}

/* persist-dist C6: row-concatenates W4T matrices that read the same activation into one GEMM. The W4T layout stores
 * 8-row tiles (padded to 16 rows) tile-major and the scales row-major [N, K/128], so for parts with N % 16 == 0 and
 * the same K the fused words / scales are the parts' bytes back to back. The parts are freed (words = 0). */
static bool rt_llama3_concat(RtLlama3Call c, RtLlama3Matrix *dst, RtLlama3Matrix *parts, const int *which, int count) {
    RtL3tpPartDesc pd[3];
    for (int i = 0; i < count && i < 3; ++i) {
        const RtLlama3Matrix *w = &parts[which[i]];
        pd[i] =
            (RtL3tpPartDesc){(int64_t)(uint64_t)w->words, (int64_t)(uint64_t)w->scales, (int64_t)w->n, (int64_t)w->k};
    }
    RtL3tpConcatPlan cp = {0};
    if (!l3tp_as_concat_plan((const uint8_t *)pd, (int64_t)((size_t)count * sizeof(RtL3tpPartDesc)), count,
                             (uint8_t *)&cp, (int64_t)sizeof(cp)))
        return true;
    RtLlama3Matrix f = {.n = (uint32_t)cp.n, .k = (uint32_t)cp.k};
    if (!rt_llama3_alloc(c, &f.words, (size_t)cp.tot_wb) || !rt_llama3_alloc(c, &f.scales, (size_t)cp.tot_sb)) {
        rt_llama3_free_matrix(c.st, &f);
        return false;
    }
    for (int i = 0; i < count; i++) {
        const RtLlama3Matrix *w = &parts[which[i]];
        if (!rt_llama3_cuda(
                c,
                c.st->cu.cuMemcpyDtoDAsync_v2(f.words + (size_t)cp.wo[i], w->words, (size_t)cp.wb[i], c.st->cu.stream),
                "fused weight copy") ||
            !rt_llama3_cuda(c,
                            c.st->cu.cuMemcpyDtoDAsync_v2(f.scales + (size_t)cp.so[i], w->scales, (size_t)cp.sb[i],
                                                          c.st->cu.stream),
                            "fused scale copy")) {
            rt_llama3_free_matrix(c.st, &f);
            return false;
        }
    }
    if (!rt_llama3_cuda(c, rt_cuda_sync(c.st), "fused weight copy")) {
        rt_llama3_free_matrix(c.st, &f);
        return false;
    }
    for (int i = 0; i < count; i++) {
        RtLlama3Matrix *w = &parts[which[i]];
        rt_llama3_free_matrix(c.st, w);
        w->words = w->scales = 0;
    }
    *dst = f;
    return true;
}

/* C6 fusions, decided from the shape and the environment only (the knobs are part of the agreed INIT signature):
 * ALIEN_ML_LLAMA3_FUSE=0 keeps the C5 matrices (separate q, k, v, gate, up GEMMs), ALIEN_ML_LLAMA3_FAST_NORM=0 keeps
 * the generic XFORM residual RMSNorm. */
static bool rt_llama3_env_off(const char *name) {
    const char *e = getenv(name);
    return e && strcmp(e, "0") == 0;
}

static bool rt_llama3_fuse(RtLlama3Call c, RtLlama3Model *m) {
    static const int qkv[] = {L3_Q, L3_K, L3_V}, gu[] = {L3_GATE, L3_UP};
    m->fast_norm = !rt_llama3_env_off("ALIEN_ML_LLAMA3_FAST_NORM") && m->shape.dim % 256 == 0 && m->shape.dim <= 8192;
    if (rt_llama3_env_off("ALIEN_ML_LLAMA3_FUSE")) return true;
    for (int i = 0; i < m->shape.layers; i++) {
        if (!rt_llama3_concat(c, &m->layer[i].qkv, m->layer[i].weight, qkv, 3) ||
            !rt_llama3_concat(c, &m->layer[i].gu, m->layer[i].weight, gu, 2))
            return false;
    }
    m->fuse_qkv = m->layer[0].qkv.words != 0;
    m->fuse_gu = m->layer[0].gu.words != 0;
    return true;
}

static bool rt_llama3_bf16_ones(RtLlama3Call c, CUdeviceptr dst, size_t count, const char *what) {
    return rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(dst, 0x3f80, count, c.st->cu.stream), what);
}

static bool rt_llama3_gain(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr *w, int fd, uint8_t *io) {
    size_t count = (size_t)m->shape.dim;
    if (!rt_llama3_alloc(c, w, count * 2)) return false;
    m->weight_bytes += count * 2;
    return fd >= 0 ? rt_llama3_load(c, fd, *w, count * 2, io)
                   : rt_llama3_bf16_ones(c, *w, count, "norm gain initialization");
}

#include "rt_cuda_llama3_tp4_hf.h"

static const RtStTensor *rt_llama3_hf_find(RtLlama3Call c, const RtStFile *f, const char *name, int *out_fc) {
    int ti = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, strlen(name));
    if (ti < 0) {
        strcpy(c.code, "ERR_NOT_FOUND");
        snprintf(c.message, c.capacity, "HF checkpoint missing tensor %.160s", name);
        return NULL;
    }
    const RtStTensor *t = &f->tensors[ti];
    int rt = rt_st_dtypes[t->dtype].rt;
    *out_fc = rt >= 0 ? rt_st_float_code((RtDtype)rt) : -1;
    return t;
}

static bool rt_llama3_hf_norm(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f, const char *name,
                              CUdeviceptr *dst) {
    int fc = -1;
    const RtStTensor *t = rt_llama3_hf_find(c, f, name, &fc);
    if (!t) return false;
    const RtStShard *sh = &f->shards[t->shard];
    if (!rt_st_check_size(sh, c.code, c.message, c.capacity)) return false;
    int64_t nreq[8] = {t->rank, (int64_t)t->shape[0], m->shape.dim, fc, (int64_t)sh->data_off, (int64_t)t->begin,
                       (int64_t)t->end, (int64_t)sh->map_len};
    uint64_t rng[2] = {0, 0};
    int64_t nrc = w8d_l3_norm_check((const uint8_t *)nreq, 64, (uint8_t *)rng, 16);
    if (nrc != 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG",
                               nrc == -2 ? "HF norm tensor range outside mapping" : "HF norm tensor bad shape/dtype");
    size_t count = (size_t)m->shape.dim;
    uint8_t *raw = (uint8_t *)malloc((size_t)rng[1]);
    uint16_t *bf16 = (uint16_t *)malloc(count * sizeof(uint16_t));
    if (!raw || !bf16) {
        free(raw);
        free(bf16);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate norm staging");
    }
    bool ok = rt_st_guarded_copy(raw, sh->map + rng[0], (size_t)rng[1]);
    if (!ok)
        rt_llama3_error(c, "ERR_IO", "HF checkpoint pages vanished while reading norm");
    else if (l3tp_as_convert_norm_bf16(raw, (int64_t)rng[1], (uint8_t *)bf16, (int64_t)(count * 2u), (int64_t)count,
                                       fc) != 0)
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite norm gain in HF checkpoint");
    free(raw);
    if (ok && (ok = rt_llama3_alloc(c, dst, count * 2) &&
                    rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(*dst, bf16, count * 2), "HF norm upload"))) {
        m->weight_bytes += count * 2;
        s->bytes_loaded += rng[1];
        s->tensors_loaded++;
    }
    free(bf16);
    return ok;
}

static bool rt_llama3_hf_is_bf16(const RtStFile *f, const char *name) {
    int ti = rt_st_bsearch_name(f->tensors, f->by_name, f->n, name, strlen(name));
    return ti >= 0 && rt_st_dtypes[f->tensors[ti].dtype].rt == DT_BF16;
}

static bool rt_llama3_hf_matrix(RtLlama3Call c, RtLlama3Model *m, RtStState *s, const RtStFile *f,
                                const char *name, RtLlama3Matrix *w, int n, int k, bool row_sharded,
                                bool embedding, CUdeviceptr fold_gain, CUdeviceptr raw_dev, size_t raw_bytes,
                                CUdeviceptr codes_dev, CUdeviceptr err_dev) {
    int sdt = -1;
    const RtStTensor *t = rt_llama3_hf_find(c, f, name, &sdt);
    if (!t) return false;
    uint64_t es = (uint64_t)rt_st_dtypes[t->dtype].size;
    RtL3tpHfReq hr = {m->rank, m->world, n, k, row_sharded ? 1 : 0, embedding ? 1 : 0, t->rank, (int64_t)t->shape[0],
                      (int64_t)t->shape[1], sdt, (int64_t)((es & 255u) | ((uint64_t)raw_bytes << 8))};
    RtL3tpHfPlan hp = {0};
    int64_t hrc =
        l3tp_as_hf_matrix_plan((const uint8_t *)&hr, (int64_t)sizeof(hr), (uint8_t *)&hp, (int64_t)sizeof(hp));
    if (hrc == -2) return rt_llama3_error(c, "ERR_OOM", "HF quantization staging buffer smaller than one row");
    if (hrc != 0) return rt_llama3_error(c, "ERR_INVALID_ARG", "HF tensor bad rank/shape/dtype");
    w->n = (uint32_t)n;
    w->k = (uint32_t)k;
    uint32_t padded_k = (uint32_t)hp.padded_k, chunk_rows = (uint32_t)hp.chunk_rows, g32 = LLAMA3_GROUP;
    size_t words = (size_t)hp.words, scales = (size_t)hp.scales;
    if (!rt_llama3_alloc(c, &w->words, words * 4) || !rt_llama3_alloc(c, &w->scales, scales * 4)) return false;
    m->weight_bytes += (words + scales) * 4;
    CUdeviceptr codes_dst = embedding ? w->words : codes_dev;
    const RtStShard *sh = &f->shards[t->shard];
    int64_t creq[12] = {m->rank,          n,         k,         hp.padded_k,      row_sharded ? 1 : 0, hp.chunk_rows,
                        (int64_t)es,      (int64_t)sh->data_off, (int64_t)t->begin, hp.src_row_bytes,  hp.col_off,
                        hp.dst_row_bytes};
    for (uint32_t r0 = 0; r0 < (uint32_t)n; r0 += chunk_rows) {
        int64_t cs[8] = {0};
        if (w8d_l3_hf_chunk_step((const uint8_t *)creq, 96, (int64_t)r0, (uint8_t *)cs, 64) != 0)
            return rt_llama3_error(c, "ERR_INVALID_ARG", "HF chunk offset overflow");
        uint32_t take = (uint32_t)cs[0];
        bool uok = cs[1] ? rt_st_upload(c.st, s, sh, (uint64_t)cs[2], (uint64_t)cs[3], raw_dev, NULL, c.code, c.message,
                                        c.capacity)
                         : rt_st_upload_strided_rows(c.st, s, sh, (uint64_t)cs[2], take, (uint64_t)hp.src_row_bytes,
                                                     (uint64_t)hp.col_off, (uint64_t)cs[4], (uint64_t)hp.dst_row_bytes,
                                                     raw_dev, c.code, c.message, c.capacity);
        if (!uok || (fold_gain && sdt == 1 &&
                     !rt_llama3_fold_gain_bf16(c.st, &m->kernels, raw_dev, fold_gain, take, padded_k, c.code, c.message,
                                               c.capacity)))
            return false;
        void *qparams[] = {&raw_dev, &sdt, &codes_dst, &w->scales, &take, &padded_k, &g32, &r0, &err_dev};
        if (rt_st_launch(c.st, s->fn_quant, (uint64_t)cs[5], qparams, c.code, c.message, c.capacity) <= 0) return false;
    }
    if (!embedding) {
        void *pparams[] = {&codes_dev, &w->words, &w->n, &padded_k, &padded_k};
        if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_pack, rt_w4t_ceil_div((uint32_t)words, 256u), 1u, 0u, pparams, c.code,
                          c.message, c.capacity) < 0)
            return false;
    }
    s->tensors_loaded++;
    return true;
}

/* Opens a regular file strictly through rt_path_guard; returns fd >= 0 or -1 (sets err when report=true). */
static int rt_llama3_open_reg(RtLlama3Call c, const char *path, bool report) {
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(c.st, path, false, &ref, &pcode, &pmsg)) {
        if (report) rt_llama3_error(c, pcode, pmsg);
        return -1;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    struct stat sb;
    if (fd >= 0 && fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode)) return fd;
    if (fd >= 0) close(fd);
    if (report) rt_llama3_error(c, "ERR_IO", RT_PG_MSG_OPEN);
    return -1;
}

static bool rt_llama3_weights_hf(RtLlama3Call c, RtLlama3Model *m, const char *dir) {
    bool tied = false;
    if (!rt_llama3_parse_hf_config(c, m, dir, &tied)) return false;
    RtStState *s = rt_st_state(c.st);
    if (!s) return rt_llama3_error(c, "ERR_OOM", "cannot initialize safetensors state");
    if (!rt_st_ensure_module(c.st, s, c.code, c.message, c.capacity)) return false;
    char idx_path[PATH_MAX], one_path[PATH_MAX];
    int li = snprintf(idx_path, sizeof(idx_path), "%s/model.safetensors.index.json", dir);
    int lo = snprintf(one_path, sizeof(one_path), "%s/model.safetensors", dir);
    if (li < 0 || (size_t)li >= sizeof(idx_path) || lo < 0 || (size_t)lo >= sizeof(one_path))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF checkpoint path too long");
    int ifd = rt_llama3_open_reg(c, idx_path, false);
    if (ifd >= 0) close(ifd);
    RtStFile f = {0};
    if (!(ifd >= 0 ? rt_st_open_index_into(c.st, idx_path, &f, c.code, c.message, c.capacity)
                   : rt_st_open_single_into(c.st, one_path, &f, c.code, c.message, c.capacity)))
        return false;
    RtLlama3Shape sh = m->shape;
    RtL3tpShardDims sd;
    rt_llama3_compute_shard_dims(m, &sd);
    RtW8dL3WtTbl wt;
    if (w8d_l3_weight_table((const uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)&sd, (int64_t)sizeof(sd),
                            (uint8_t *)&wt, (int64_t)sizeof(wt)) < 0) {
        rt_st_close_file(&f);
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 weight table");
    }
    size_t raw_bytes = (size_t)sd.raw_bytes, codes_bytes = (size_t)sd.codes_bytes;
    CUdeviceptr raw_dev = 0, codes_dev = 0, err_dev = 0;
    bool fold_norm = !rt_llama3_env_off("ALIEN_ML_LLAMA3_FOLD_NORM");
    bool ok = rt_llama3_alloc(c, &raw_dev, raw_bytes) && rt_llama3_alloc(c, &codes_dev, codes_bytes) &&
              rt_llama3_alloc(c, &err_dev, 4u) &&
              rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(err_dev, 0u, 1u, c.st->cu.stream), "quant error reset") &&
              rt_llama3_hf_matrix(c, m, s, &f, "model.embed_tokens.weight", &m->embed, (int)sd.local_vocab, sh.dim,
                                  true, true, 0, raw_dev, raw_bytes, codes_dev, err_dev);
    char tname[128], wnames[L3_MATRICES][128];
    for (int i = 0; i < sh.layers && ok; ++i) {
        RtLlama3Layer *layer = &m->layer[i];
        int g = m->layer0 + i;
        for (int p = 0; p < 2 && ok; ++p) {
            (void)w8d_l3_hf_tensor_name(p, g, 0, (uint8_t *)tname, 128);
            ok = rt_llama3_hf_norm(c, m, s, &f, tname, &layer->norm[p]);
        }
        for (int w = 0; w < L3_MATRICES; ++w) (void)w8d_l3_hf_tensor_name(2, g, w, (uint8_t *)wnames[w], 128);
        bool fa = fold_norm && rt_llama3_hf_is_bf16(&f, wnames[L3_Q]) && rt_llama3_hf_is_bf16(&f, wnames[L3_K]) &&
                  rt_llama3_hf_is_bf16(&f, wnames[L3_V]);
        bool ff = fold_norm && rt_llama3_hf_is_bf16(&f, wnames[L3_GATE]) && rt_llama3_hf_is_bf16(&f, wnames[L3_UP]);
        for (int w = 0; w < L3_MATRICES && ok; ++w) {
            CUdeviceptr fg = (fa && w <= L3_V) ? layer->norm[0] : ((ff && (w == L3_GATE || w == L3_UP)) ? layer->norm[1] : 0);
            ok = m->pp && !wt.rs[w]
                     ? rt_l3pp_hf_rowpar(c, m, s, &f, wnames[w], i, w, raw_dev, raw_bytes, codes_dev, err_dev)
                     : rt_llama3_hf_matrix(c, m, s, &f, wnames[w], &layer->weight[w], (int)wt.n[w], (int)wt.k[w],
                                           wt.rs[w] != 0, false, fg, raw_dev, raw_bytes, codes_dev, err_dev);
        }
        if (ok && fa) ok = rt_llama3_bf16_ones(c, layer->norm[0], (size_t)sh.dim, "folded attn norm ones");
        if (ok && ff) ok = rt_llama3_bf16_ones(c, layer->norm[1], (size_t)sh.dim, "folded ffn norm ones");
    }
    if (ok && (ok = rt_llama3_hf_norm(c, m, s, &f, "model.norm.weight", &m->final_norm))) {
        const char *hn = (tied && rt_st_bsearch_name(f.tensors, f.by_name, f.n, "lm_head.weight", 14) < 0)
                             ? "model.embed_tokens.weight"
                             : "lm_head.weight";
        bool fh = fold_norm && rt_llama3_hf_is_bf16(&f, hn);
        ok = rt_llama3_hf_matrix(c, m, s, &f, hn, &m->head, (int)sd.local_vocab, sh.dim, true, false,
                                 fh ? m->final_norm : 0, raw_dev, raw_bytes, codes_dev, err_dev) &&
             (!fh || rt_llama3_bf16_ones(c, m->final_norm, (size_t)sh.dim, "folded final norm ones"));
    }
    uint32_t err_flag = 0;
    if (ok) {
        if (!c.st->cu.cuMemcpyDtoHAsync_v2 ||
            c.st->cu.cuMemcpyDtoHAsync_v2(&err_flag, err_dev, 4u, c.st->cu.stream) != CUDA_SUCCESS ||
            rt_cuda_sync(c.st) != CUDA_SUCCESS)
            ok = rt_llama3_error(c, "ERR_CUDA", "HF quantization sync / error readback failed");
        else if (err_flag)
            ok = rt_llama3_error(c, "ERR_INVALID_ARG", "non-finite weights found while quantizing HF checkpoint");
        else
            ok = rt_llama3_peak(c, m);
    } else
        (void)rt_cuda_sync(c.st);
    rt_llama3_free(c.st, raw_dev);
    rt_llama3_free(c.st, codes_dev);
    rt_llama3_free(c.st, err_dev);
    rt_st_close_file(&f);
    return ok;
}

static bool rt_llama3_weights(RtLlama3Call c, RtLlama3Model *m, const char *source) {
    if (m->hf_ckpt) return rt_llama3_weights_hf(c, m, source);
    RtLlama3Shape s = m->shape;
    RtL3tpShardDims sd;
    rt_llama3_compute_shard_dims(m, &sd);
    RtW8dL3WtTbl wt;
    if (w8d_l3_weight_table((const uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)&sd, (int64_t)sizeof(sd),
                            (uint8_t *)&wt, (int64_t)sizeof(wt)) < 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 weight table");
    int fd = -1;
    uint8_t *io = NULL;
    if (!m->fixture) {
        char path[PATH_MAX];
        int len = snprintf(path, sizeof(path), "%s.%d.bin", source, m->rank);
        if (source[0] != '/' || len < 0 || (size_t)len >= sizeof(path))
            return rt_llama3_error(c, "ERR_INVALID_ARG", "checkpoint prefix must be an absolute path");
        fd = rt_llama3_open_reg(c, path, true);
        if (fd < 0) return false;
        uint32_t header[10];
        if (!rt_llama3_read(c, fd, header, sizeof(header)) ||
            !l3tp_as_check_bin_hdr((const uint8_t *)header, (int64_t)sizeof(header), (const uint8_t *)wt.expect_hdr,
                                   (int64_t)sizeof(wt.expect_hdr))) {
            close(fd);
            return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 checkpoint header, shape or rank mismatch");
        }
        io = malloc(4u * 1024u * 1024u);
        if (!io) {
            close(fd);
            return rt_llama3_error(c, "ERR_OOM", "cannot allocate checkpoint staging");
        }
    }
    CUdeviceptr tmp = 0;
    float scale = 0.0f;
    uint32_t sbits = (uint32_t)wt.scale_bits;
    memcpy(&scale, &sbits, sizeof(scale));
    bool ok = rt_llama3_alloc(c, &tmp, (size_t)wt.tmp_bytes) &&
              rt_llama3_matrix(c, m, &m->embed, (int)sd.local_vocab, s.dim, (unsigned)(m->rank * (int)sd.local_vocab),
                               0, 101, 1.0f / 64, true, tmp, fd, io);
    for (int i = 0; i < s.layers && ok; i++) {
        RtLlama3Layer *layer = &m->layer[i];
        ok = rt_llama3_gain(c, m, &layer->norm[L3_ATTN], fd, io) && rt_llama3_gain(c, m, &layer->norm[L3_FFN], fd, io);
        for (int w = 0; w < L3_MATRICES && ok; w++) {
            ok = m->pp && !wt.rs[w]
                     ? rt_l3pp_fixture_rowpar(c, m, i, w, scale, tmp, fd, io)
                     : rt_llama3_matrix(c, m, &layer->weight[w], (int)wt.n[w], (int)wt.k[w], (unsigned)wt.roff[w],
                                        (unsigned)wt.coff[w], (uint32_t)(1000 + 7 * (m->layer0 + i) + w), scale, false,
                                        tmp, fd, io);
        }
    }
    ok = ok && rt_llama3_gain(c, m, &m->final_norm, fd, io) &&
         rt_llama3_matrix(c, m, &m->head, (int)sd.local_vocab, s.dim, (unsigned)(m->rank * (int)sd.local_vocab), 0, 102,
                          1.0f / 1024, false, tmp, fd, io) &&
         rt_llama3_cuda(c, rt_cuda_sync(c.st), "weight setup") && rt_llama3_peak(c, m);
    if (fd >= 0) {
        if (ok) {
            uint8_t extra;
            ssize_t sz;
            do {
                sz = read(fd, &extra, 1);
            } while (sz < 0 && errno == EINTR);
            if (sz != 0) ok = rt_llama3_error(c, "ERR_IO", "unexpected trailing data in Llama-3 shard");
        }
        close(fd);
    }
    free(io);
    rt_llama3_free(c.st, tmp);
    return ok;
}

static bool rt_llama3_tables(RtLlama3Call c, RtLlama3Model *m) {
    int half = m->shape.dh / 2, n = m->capacity * half;
    float *trig = malloc((size_t)n * 2 * sizeof(*trig));
    if (!trig) return rt_llama3_error(c, "ERR_OOM", "cannot allocate RoPE table staging");
    const double two_pi = 6.283185307179586476925286766559005768;
    double theta = m->rope_theta > 1.0 ? m->rope_theta : 500000.0;
    double low_wl = m->rope_llama3 ? (double)m->rope_orig_max_pos / m->rope_low_freq : 0.0;
    double high_wl = m->rope_llama3 ? (double)m->rope_orig_max_pos / m->rope_high_freq : 0.0;
    for (int d = 0; d < half; d++) {
        double freq = pow(theta, -(double)d / half);
        if (m->rope_llama3 && m->rope_factor > 1.0) {
            double wl = two_pi / freq;
            if (wl > low_wl)
                freq /= m->rope_factor;
            else if (wl >= high_wl) {
                double sm =
                    ((double)m->rope_orig_max_pos / wl - m->rope_low_freq) / (m->rope_high_freq - m->rope_low_freq);
                freq = (1.0 - sm) * (freq / m->rope_factor) + sm * freq;
            }
        }
        for (int p = 0; p < m->capacity; p++) {
            trig[p * half + d] = (float)cos((double)p * freq);
            trig[n + p * half + d] = (float)sin((double)p * freq);
        }
    }
    int count = m->batch * m->blocks;
    int32_t *blocks = malloc((size_t)count * sizeof(*blocks));
    if (!blocks) {
        free(trig);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate page table staging");
    }
    (void)l3tp_as_fill_page_table((uint8_t *)blocks, (int64_t)((size_t)count * 4u), m->batch, m->blocks,
                                  m->spec ? 1 : 0);
    CudaApi *cu = &c.st->cu;
    size_t bytes = (size_t)n * sizeof(*trig);
    bool ok =
        rt_llama3_alloc(c, &m->cos, bytes) && rt_llama3_alloc(c, &m->sin, bytes) &&
        rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->cos, trig, bytes), "cosine upload") &&
        rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->sin, trig + n, bytes), "sine upload") &&
        rt_llama3_cuda(c, cu->cuMemcpyHtoD_v2(m->block_table.dev_ptr, blocks, (size_t)count * 4), "page table upload");
    free(blocks);
    free(trig);
    return ok;
}

static bool rt_llama3_buffers(RtLlama3Call c, RtLlama3Model *m) {
    RtL3tpShardDims sd;
    rt_llama3_compute_shard_dims(m, &sd);
    int64_t specs[26][5];
    int64_t n = w8d_l3_plan_buffers((uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)&sd, (int64_t)sizeof(sd),
                                    (uint8_t *)specs, (int64_t)sizeof(specs));
    if (n < 0) return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 buffer dimensions");
    if (m->local_am && !rt_l3am_ensure(c.st))
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "am=local kernels unavailable");
    for (int64_t i = 0; i < n; ++i) {
        if (specs[i][0] == 0) {
            if (!rt_llama3_alloc(c, (CUdeviceptr *)((uint8_t *)m + specs[i][1]), (size_t)specs[i][2])) return false;
        } else if (specs[i][0] == 1) {
            if (!rt_llama3_buffer(c, (RtSlot *)((uint8_t *)m + specs[i][1]), (RtDtype)specs[i][3], specs[i][4]))
                return false;
        } else {
            size_t qb = (size_t)specs[i][2] * 2u, kb = (size_t)specs[i][4] * 2u;
            m->q = (RtSlot){.is_cuda = true, .dtype = DT_BF16, .numel = specs[i][2], .nbytes = qb, .dev_ptr = m->qkv_out};
            m->k = (RtSlot){.is_cuda = true, .dtype = DT_BF16, .numel = specs[i][4], .nbytes = kb, .dev_ptr = m->qkv_out + qb};
            m->v = m->k;
            m->v.dev_ptr = m->k.dev_ptr + kb;
            m->qkv_alias = true;
        }
    }
    if (!rt_llama3_cuda(c, c.st->cu.cuMemsetD16Async(m->gathered, 0, (size_t)m->batch * m->shape.vocab, c.st->cu.stream),
                        "gathered logits zero") ||
        !rt_llama3_tables(c, m) || !rt_l3t_cache(c, m) || !rt_l3t_spec_buffers(c, m))
        return false;
    if (rt_alloc_slot_ex(c.st, DT_BF16, (int64_t)m->batch * m->shape.vocab, false, &m->logits_handle, c.message,
                         c.capacity) < 0) {
        strcpy(c.code, "ERR_OOM");
        return false;
    }
    return true;
}

/* persist-dist C6: picks the GEMM of every decode linear and allocates the shared split-K workspace. The plan depends
 * only on the shape, the batch, the SM count and the environment; the environment knobs are folded into the INIT
 * agreement signature (rt_llama3_init), so ranks configured differently fail INIT together.
 *  - ALIEN_ML_LLAMA3_GEMM=w4t: every linear on the S18 W4T GEMV (the C5 path).
 *  - ALIEN_ML_LLAMA3_L3_SPLITS=q,k,v,o,gate,up,down,head,qkv,gu (tuning): per-matrix K split, 0 = rt_l3_default_splits,
 *    -1 = W4T GEMV for that matrix (fused-away parts are skipped). Matrices with K % 128 != 0 (the scaled test model's
 *    down projection) stay on W4T.
 * INFO llama3_gemm reports the plan, e.g. "l3:o1,d6,h1,qkv16,gu1|fuse=qkv+gu|norm=fast" (full shape, B = 1, 108 SMs). */
static bool rt_llama3_l3_plan(RtLlama3Call c, RtLlama3Model *m) {
    enum { KINDS = L3_MATRICES + 3 };
    int32_t force[KINDS] = {0};
    const char *e = getenv("ALIEN_ML_LLAMA3_GEMM"), *sp_env = getenv("ALIEN_ML_LLAMA3_L3_SPLITS");
    if (sp_env && *sp_env &&
        l3tp_as_parse_splits((const uint8_t *)sp_env, (int64_t)strlen(sp_env), (uint8_t *)force,
                             (int64_t)sizeof(force)) != 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "ALIEN_ML_LLAMA3_L3_SPLITS expects up to 10 integers in -1..64");
    m->use_l3 = !(e && strcmp(e, "w4t") == 0) && rt_l3_supported(c.st);
    if (m->use_l3) {
        char ec[64] = "", eb[160] = "";
        m->use_l3 = rt_l3_ensure_module(c.st, ec, eb, sizeof(eb));
    }
    RtL3tpSplitItem items[KINDS];
    int64_t dmask = w8d_l3_build_split_items((const uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)force,
                                             (int64_t)sizeof(force), (uint8_t *)items, (int64_t)sizeof(items));
    if (dmask < 0) return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 split items");
    for (int i = 0; i < KINDS; i++) {
        if ((dmask & (1LL << i)) != 0)
            items[i].default_sp = (int64_t)rt_l3_default_splits(c.st, m->spec ? 1u : (uint32_t)m->batch,
                                                                (uint32_t)items[i].n, (uint32_t)items[i].k);
    }
    RtL3tpPlanReq pr = {m->use_l3 ? 1 : 0, m->batch, m->batch_inv ? 1 : 0, m->fuse_qkv ? 1 : 0, m->fuse_gu ? 1 : 0,
                        m->fast_norm ? 1 : 0, m->micro, 0};
    RtL3tpPlanOut po = {0};
    (void)l3tp_as_plan_l3((const uint8_t *)&pr, (int64_t)sizeof(pr), (const uint8_t *)items, (int64_t)sizeof(items),
                          (uint8_t *)&po, (int64_t)sizeof(po));
    if (w8d_l3_apply_l3_plan((uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)items, (int64_t)sizeof(items),
                             (const uint8_t *)&po, (int64_t)sizeof(po)) < 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 L3 plan");
    if (!po.ws_elems) return true;
    return rt_llama3_alloc(c, &m->l3_ws, (size_t)po.ws_elems * 4) &&
           rt_llama3_alloc(c, &m->l3_sem, (size_t)po.sem_elems * 4) &&
           rt_llama3_cuda(c, c.st->cu.cuMemsetD32Async(m->l3_sem, 0, (size_t)po.sem_elems, c.st->cu.stream),
                          "L3 semaphore reset");
}

/* S2 kernels use the same BF16 word layout as the W4T activations. Reuse them
 * directly so the graph can bind the model-owned buffers without RPC slots. */
static bool rt_llama3_norm(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr x, CUdeviceptr r, CUdeviceptr w,
                           CUdeviceptr xsum) {
    float eps = m->rms_eps > 0.0f ? m->rms_eps : 1e-5f;
    if (m->fast_norm && (r || !xsum))
        return rt_llama3_add_rmsnorm(c.st, &m->kernels, x, r, w, xsum, m->normed, (unsigned)m->batch,
                                     (unsigned)m->shape.dim, eps, c.code, c.message, c.capacity);
    CUdeviceptr absent = 0;
    int b = m->batch, d = m->shape.dim, ln = 0, dtype = (1 << 0) | (1 << 1) | (1 << 3) | (1 << 5) | (1 << 6);
    unsigned tpr, rpb;
    if (d > 8192 || !rt_xf_norm_geom(d, b, &tpr, &rpb))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 RMSNorm shape unsupported");
    void *params[] = {&x, &r, &absent, &w, &absent, &xsum, &m->normed, &absent, &b, &d, &eps, &dtype, &ln};
    return rt_xf_launch(c.st, XF_FN_NORM_FWD, ((unsigned)b + rpb - 1u) / rpb, 1, tpr, rpb, 0, params, "Llama-3 RMSNorm",
                        c.code, c.message, c.capacity);
}

static bool rt_llama3_linear(RtLlama3Call c, const RtLlama3Model *m, const RtLlama3Matrix *w, CUdeviceptr x,
                             CUdeviceptr out) {
    if (w->l3_splits && m->batch_inv) return rt_l3t_linear_bi(c, m, w, x, out);
    if (w->l3_splits)
        return rt_l3_w4_linear_ptr(c.st, x, w->words, w->scales, 0, out, m->l3_ws, m->l3_sem, (uint32_t)m->batch, w->n,
                                   w->k, w->l3_splits, c.code, c.message, c.capacity) >= 0;
    int64_t wp[42] = {0};
    int64_t nc = w8d_l3_linear_w4t_plan(m->batch, (int64_t)((uint64_t)w->n | ((uint64_t)w->k << 32)), (int64_t)x,
                                        (int64_t)out, (uint8_t *)wp, (int64_t)sizeof(wp));
    if (nc < 0) return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid W4T linear dimensions");
    uint32_t n = w->n, k = w->k, group = LLAMA3_GROUP, dtype = DT_BF16, padded_k = (uint32_t)wp[40];
    CUdeviceptr absent = 0, packed = w->words, scales = w->scales;
    for (int64_t i = 0; i < nc; ++i) {
        CUdeviceptr a = (CUdeviceptr)wp[5 * i], y = (CUdeviceptr)wp[5 * i + 1];
        uint32_t b = (uint32_t)wp[5 * i + 2];
        void *params[] = {&a, &packed, &scales, &absent, &absent, &absent, &y, &b, &n, &k, &padded_k, &group, &dtype};
        if (rt_w4t_launch(c.st, c.st->cu.fn_w4t_gemv[wp[41] ? 1 : 2], (uint32_t)wp[5 * i + 3], (uint32_t)wp[5 * i + 4],
                          0, params, c.code, c.message, c.capacity) < 0)
            return false;
    }
    return true;
}

static bool rt_llama3_rope(RtLlama3Call c, RtLlama3Model *m, CUdeviceptr x, int h, int ld) {
    int64_t rq[6] = {m->batch, m->spec, m->shape.dh, h, ld, m->row0}, ro[5] = {0};
    (void)l3tp_as_rope_params((const uint8_t *)rq, (int64_t)sizeof(rq), (uint8_t *)ro, (int64_t)sizeof(ro));
    CUdeviceptr absent = 0;
    int b = (int)ro[0], s = (int)ro[1], d = m->shape.dh, rotate = 1, layout = 0, stride = (int)ro[2];
    int offset = (int)ro[3], rows = m->capacity, dtype = 3;
    float sign = 1.0f;
    void *params[] = {&x, &absent, &absent, &x,      &absent, &absent, &m->cos, &m->sin, &b,    &s,    &h,
                      &d, &rotate, &layout, &stride, &layout, &stride, &m->pos, &offset, &rows, &sign, &dtype};
    return rt_xf_launch(c.st, XF_FN_ROPE, (unsigned)ro[4], 1, 256, 1, 0, params, "Llama-3 RoPE", c.code, c.message,
                        c.capacity);
}

static bool rt_llama3_compute(RtLlama3Call c, RtLlama3Model *m, int i, int phase) {
    RtW8dL3Op ops[10];
    int64_t n = w8d_l3_compute_plan((const uint8_t *)m, (int64_t)sizeof(*m), i, phase, (uint8_t *)ops,
                                    (int64_t)sizeof(ops));
    if (n < 0) return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 compute plan");
    for (int64_t k = 0; k < n; ++k) {
        const RtW8dL3Op *op = &ops[k];
        bool ok = false;
        if (op->kind == 1)
            ok = rt_llama3_norm(c, m, (CUdeviceptr)op->p0, (CUdeviceptr)op->p1, (CUdeviceptr)op->p2,
                                (CUdeviceptr)op->p3);
        else if (op->kind == 2)
            ok = rt_llama3_linear(c, m, (const RtLlama3Matrix *)((const uint8_t *)m + op->u0), (CUdeviceptr)op->p0,
                                  (CUdeviceptr)op->p1);
        else if (op->kind == 3)
            ok = rt_llama3_rope(c, m, (CUdeviceptr)op->p0, (int)op->u0, (int)op->u1);
        else if (op->kind == 4)
            ok = rt_llama3_qkv_split(c.st, &m->kernels, (CUdeviceptr)op->p0, (CUdeviceptr)op->p1, (CUdeviceptr)op->p2,
                                     (CUdeviceptr)op->p3, (unsigned)m->batch, (unsigned)op->u0, (unsigned)op->u1,
                                     c.code, c.message, c.capacity);
        else if (op->kind == 5)
            ok = rt_l3t_paged(c, m, &m->layer[i], (int)op->u0, (int)op->u1, (int)op->u2);
        else if (op->kind == 6) {
            int b = m->batch, f = (int)op->u0, ld = (int)op->u1, dtype = 7;
            CUdeviceptr gp = (CUdeviceptr)op->p0, up = (CUdeviceptr)op->p1, outp = (CUdeviceptr)op->p2;
            void *params[] = {&gp, &up, &outp, &b, &f, &ld, &dtype};
            unsigned gx, gy;
            rt_xf_ew_grid(c.st, b, f, &gx, &gy);
            ok = rt_xf_launch(c.st, XF_FN_SWIGLU_FWD, gx, gy, 128, 1, 0, params, "Llama-3 SwiGLU", c.code, c.message,
                              c.capacity);
        } else if (op->kind == 7)
            ok = rt_l3pp_rowpar(c, m, i, (int)op->u0, (CUdeviceptr)op->p0, (CUdeviceptr)op->p1);
        if (!ok) return false;
    }
    return true;
}

static bool rt_llama3_metadata_step(RtLlama3Call c, RtLlama3Model *m, unsigned step) {
    if (m->spec) return rt_l3t_spec_metadata(c, m);
    return rt_llama3_metadata(c.st, &m->kernels, m->pos, m->lengths.dev_ptr, m->slots.dev_ptr, step, (unsigned)m->batch,
                              (unsigned)m->blocks * RT_PA_BLOCK, c.code, c.message, c.capacity);
}

/* C5: one bf16 sum all-reduce of the whole-step graph, in place, through the verified capture path. */
static bool rt_llama3_capture_ar(RtLlama3Call c, RtLlama3Model *m, int64_t *seq, CUdeviceptr buf, size_t count) {
    return rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, (*seq)++, 0, buf, buf, (int64_t)count, DT_BF16, c.code,
                                               c.message, c.capacity);
}

static bool rt_llama3_collective(RtLlama3Call c, RtDistGroup *pg, int kind, CUdeviceptr in, CUdeviceptr out,
                                 size_t count) {
    return rt_dist_nccl_launch_on_stream(pg, kind, (const void *)(uintptr_t)in, (void *)(uintptr_t)out, count,
                                         ncclBfloat16, ncclSum, 0, c.st->cu.stream, c.code, c.message, c.capacity);
}

static bool rt_llama3_timed_collective(RtLlama3Call c, RtDistGroup *pg, int kind, CUdeviceptr in, CUdeviceptr out,
                                       size_t count, CUevent stamp[2]) {
    CudaApi *cu = &c.st->cu;
    return rt_llama3_cuda(c, cu->cuEventRecord(stamp[0], cu->stream), "collective start event") &&
           rt_llama3_collective(c, pg, kind, in, out, count) &&
           rt_llama3_cuda(c, cu->cuEventRecord(stamp[1], cu->stream), "collective end event");
}

/* C5: everything of one decode step after the metadata: embedding, the layers, head, logits and argmax.
 * dmode 0 = compute-only control (tokens = ctl_tokens), 1 = whole-step graph capture (collectives captured),
 * 2 = timed eager/per-layer forward. */
static bool rt_llama3_decode_body(RtLlama3Call c, RtLlama3Model *m, RtDistGroup *pg, int dmode, RtSlot *logits,
                                  RtSlot *tokens) {
    bool comm = dmode == 1, timed = dmode == 2;
    RtDistGroup *gpg = comm ? rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity) : pg;
    if ((comm || timed) && !gpg) return false;
    bool ar_gather = comm && rt_os_eligible(gpg, (size_t)m->batch * (size_t)m->shape.vocab * 2u, (int)DT_BF16, 0,
                                            m->gathered, m->gathered);
    int64_t ep[11] = {0};
    if (w8d_l3_step_epilogue_plan((const uint8_t *)m, (int64_t)sizeof(*m), (comm ? 1 : 0) | (ar_gather ? 2 : 0),
                                  (uint8_t *)ep, 88) < 0)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 epilogue dimensions");
    int64_t seq = 0;
    int edge = m->shape.layers * L3_PHASES;
    CudaApi *cu = &c.st->cu;
    if (timed && (!rt_llama3_cuda(c, cu->cuEventRecord(m->timing[edge + 2][0], cu->stream), "step start event") ||
                  !rt_llama3_metadata_step(c, m, (unsigned)m->step)))
        return false;
    if (!rt_llama3_embed(c.st, &m->kernels, m->x, m->embed.words, m->embed.scales, m->tokens.dev_ptr,
                         (unsigned)m->batch, (unsigned)m->shape.dim, (unsigned)ep[0],
                         (unsigned)m->rank * (unsigned)ep[0], c.code, c.message, c.capacity) ||
        (comm && !rt_llama3_capture_ar(c, m, &seq, m->x, (size_t)ep[1])) ||
        (timed && !rt_llama3_timed_collective(c, gpg, 1, m->x, m->x, (size_t)ep[1], m->timing[edge])))
        return false;
    if (comm && m->micro) {
        if (!rt_l3ov_layers(c, m, &seq)) return false;
    } else {
        for (int i = 0; i < m->shape.layers; i++) {
            for (int p = 0; p < L3_PHASES; p++) {
                bool cok = (timed && m->use_graphs)
                               ? rt_llama3_cuda(c, cu->cuGraphLaunch(m->layer[i].compute[p], cu->stream),
                                                "compute graph launch")
                               : rt_llama3_compute(c, m, i, p);
                CUdeviceptr buf = p == L3_ATTN ? m->attn : m->down;
                if (!cok || (comm && !rt_llama3_capture_ar(c, m, &seq, buf, (size_t)ep[1])) ||
                    (timed &&
                     !rt_llama3_timed_collective(c, gpg, 1, buf, buf, (size_t)ep[1], m->timing[i * L3_PHASES + p])))
                    return false;
            }
        }
    }
    if (!rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0)) return false;
    if (!timed && ep[10]) {
        return rt_llama3_linear(c, m, &m->head, m->normed, (CUdeviceptr)ep[4]) &&
               rt_llama3_cuda(c, cu->cuMemsetD32Async(m->am_rec, 0u, (size_t)ep[5], cu->stream), "argmax record zero") &&
               rt_llama3_cuda(c,
                              rt_l3am_shard(c.st, m->local_logits, m->am_rec, (unsigned)m->batch, (unsigned)ep[0],
                                            (unsigned)m->rank, (unsigned)m->rank * (unsigned)ep[0]),
                              "sharded argmax") &&
               (!ep[6] || rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, seq++, 0, (CUdeviceptr)ep[7],
                                                              (CUdeviceptr)ep[8], ep[9], DT_F32, c.code, c.message,
                                                              c.capacity)) &&
               rt_llama3_cuda(c, rt_l3am_merge(c.st, m->am_rec, tokens->dev_ptr, (unsigned)m->batch, (unsigned)m->world),
                              "argmax merge");
    }
    CUdeviceptr hout = timed ? m->local_logits : (CUdeviceptr)ep[4];
    bool ok = (timed || !ep[5] ||
               rt_llama3_cuda(c, cu->cuMemsetD16Async(m->gathered, 0, (size_t)ep[5], cu->stream), "logits gather zero")) &&
              rt_llama3_linear(c, m, &m->head, m->normed, hout) &&
              (timed ? rt_llama3_timed_collective(c, gpg, 2, m->local_logits, m->gathered, (size_t)m->batch * (size_t)ep[0],
                                                  m->timing[edge + 1])
                     : (!ep[6] || (ep[6] == 2 ? rt_dist_graph_capture_allreduce_ptr(c.st, m->pg_id, seq++, 0,
                                                                                    (CUdeviceptr)ep[7], (CUdeviceptr)ep[8],
                                                                                    ep[9], DT_BF16, c.code, c.message,
                                                                                    c.capacity)
                                              : rt_dist_graph_capture_allgather_ptr(c.st, m->pg_id, seq++, (CUdeviceptr)ep[7],
                                                                                    (CUdeviceptr)ep[8], ep[9], DT_BF16,
                                                                                    c.code, c.message, c.capacity)))) &&
              rt_llama3_transpose_logits(c.st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                         (unsigned)m->batch, (unsigned)ep[0], c.code, c.message, c.capacity) &&
              rt_sampling_argmax(c.st, logits, tokens, m->batch, m->shape.vocab, c.code, c.message, c.capacity);
    return ok && (!timed || rt_llama3_cuda(c, cu->cuEventRecord(m->timing[edge + 2][1], cu->stream), "step end event"));
}

static bool rt_llama3_capture_local(RtLlama3Call c, RtLlama3Model *m, bool is_ctrl, int i, int phase,
                                    CUgraphExec *dst) {
    CudaApi *cu = &c.st->cu;
    CUgraph graph = NULL;
    CUstream cap_s = cu->stream;
    RtSlot *logits = is_ctrl ? rt_lookup_handle(c.st, m->logits_handle) : NULL;
    if (is_ctrl && !logits) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
    if (!rt_llama3_cuda(c, cu->cuStreamBeginCapture_v2(cap_s, CU_STREAM_CAPTURE_MODE_THREAD_LOCAL),
                        is_ctrl ? "control capture" : "graph capture"))
        return false;
    cu->is_capturing = true;
    cu->cap_origin_stream = cap_s;
    cu->cap_origin_sid = rt_streams_get_active_sid(c.st);
    bool ok = is_ctrl ? rt_llama3_decode_body(c, m, NULL, 0, logits, &m->ctl_tokens) : rt_llama3_compute(c, m, i, phase);
    CUresult result = cu->cuStreamEndCapture(cap_s, &graph);
    bool unjoined_clean = false;
    if (!rt_cgraph_confirm_capture_ended(c.st, cap_s, result, &unjoined_clean)) {
        if (graph) (void)cu->cuGraphDestroy(graph);
        c.st->poisoned = true;
        cu->capture_stuck = true;
        return rt_llama3_error(c, "ERR_SESSION_POISONED", "graph end capture failed without confirmed exit");
    }
    cu->is_capturing = false;
    cu->capture_stuck = false;
    cu->cap_origin_stream = NULL;
    cu->cap_origin_sid = 0;
    if (ok) ok = rt_llama3_cuda(c, result, is_ctrl ? "control end capture" : "graph end capture");
    if (ok)
        ok = rt_llama3_cuda(c, cu->cuGraphInstantiateWithFlags(dst, graph, 0),
                            is_ctrl ? "control instantiate" : "graph instantiate");
    if (graph) (void)cu->cuGraphDestroy(graph);
    return ok;
}

static bool rt_llama3_capture(RtLlama3Call c, RtLlama3Model *m, int i, int phase) {
    bool ok = rt_llama3_capture_local(c, m, false, i, phase, &m->layer[i].compute[phase]);
    if (ok) m->graph_count++;
    return ok;
}

/* C5: the rank-local compute-only control (the step body without collectives), timed once per INIT / RESET to split
 * the step graph's GPU span into compute and communication. It writes the KV slot of the step it runs at, which the
 * real decode step rewrites before any attention reads it, and ctl_tokens instead of the decode ids. */
static bool rt_llama3_capture_control(RtLlama3Call c, RtLlama3Model *m) {
    bool ok = rt_llama3_capture_local(c, m, true, 0, 0, &m->control);
    for (int e = 0; ok && e < 2; e++)
        ok = rt_llama3_cuda(c, c.st->cu.cuEventCreate(&m->control_ev[e], 0), "control event creation");
    return ok;
}

/* Resolves every lazy module and workspace a capture uses (S12 paged attention, S14 sampling, transformer, W4T)
 * by running each captured operation once eagerly. The argmax writes ctl_tokens, never the decode ids. */
static bool rt_llama3_warmup(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    RtSlot *logits = rt_lookup_handle(c.st, m->logits_handle);
    if (!logits) return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
    unsigned lv = (unsigned)m->shape.vocab / m->world;
    return rt_llama3_cuda(c, cu->cuMemsetD16Async(m->x, 0, (size_t)m->batch * m->shape.dim, cu->stream),
                          "activation initialization") &&
           rt_llama3_metadata_step(c, m, 0) && rt_llama3_compute(c, m, 0, L3_ATTN) &&
           rt_llama3_compute(c, m, 0, L3_FFN) && rt_llama3_norm(c, m, m->resid, m->down, m->final_norm, 0) &&
           rt_llama3_linear(c, m, &m->head, m->normed, m->local_logits) &&
           rt_llama3_transpose_logits(c.st, &m->kernels, logits->dev_ptr, m->gathered, (unsigned)m->world,
                                      (unsigned)m->batch, lv, c.code, c.message, c.capacity) &&
           rt_sampling_argmax(c.st, logits, &m->ctl_tokens, m->batch, m->shape.vocab, c.code, c.message, c.capacity) &&
           rt_llama3_cuda(c, rt_cuda_sync(c.st), "graph warmup");
}

/* C5: KEY's value in an NCCL config file, parsed like NCCL's setEnvFile: "KEY=VALUE" lines, '#' comment lines, the
 * value runs to the end of the line. Returns true if the file sets KEY. */
static bool rt_llama3_conf_value(const char *path, const char *key, char *val, size_t vsz) {
    char line[1024];
    size_t kl = key ? strlen(key) : 0;
    if (!path || !path[0] || !val || vsz == 0 || kl == 0 || kl >= sizeof(line) - 1) return false;
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    struct stat sb;
    FILE *f = (fd >= 0 && fstat(fd, &sb) == 0 && S_ISREG(sb.st_mode)) ? fdopen(fd, "r") : NULL;
    if (!f) {
        if (fd >= 0) close(fd);
        return false;
    }
    bool found = false;
    while (!found && fgets(line, sizeof(line), f)) {
        size_t ll = strlen(line);
        bool full = (ll > 0 && line[ll - 1] == '\n') || feof(f);
        if (l3tp_as_conf_match_line((const uint8_t *)line, (int64_t)ll, (const uint8_t *)key, (int64_t)kl,
                                    (uint8_t *)val, (int64_t)vsz) != 0)
            found = true;
        else
            while (!full) {
                int ch = fgetc(f);
                if (ch == '\n' || ch == EOF) full = true;
            }
    }
    fclose(f);
    return found;
}

/* C5: is NCCL's shared-memory transport disabled for this process, resolved the way NCCL resolves NCCL_SHM_DISABLE: the
 * environment wins (NCCL loads its config files with setenv(..., 0), so after its init the environment also carries a
 * file's value), then NCCL_CONF_FILE (newer NCCL releases), ~/.nccl.conf (home from getpwuid, as NCCL), /etc/nccl.conf;
 * the first that sets the key decides; unset = SHM enabled (NCCL's default 0). *src names the deciding source. */
static bool rt_llama3_nccl_shm_off(char *src, size_t srcsz) {
    char val[256] = {0}, home[PATH_MAX] = {0};
    const char *e = getenv("NCCL_SHM_DISABLE"), *from = NULL;
    if (e) {
        snprintf(val, sizeof(val), "%s", e);
        from = "env";
    } else {
        const struct passwd *pw = getpwuid(getuid());
        if (pw && pw->pw_dir) (void)snprintf(home, sizeof(home), "%s/.nccl.conf", pw->pw_dir);
        const char *paths[3] = {getenv("NCCL_CONF_FILE"), home[0] ? home : NULL, "/etc/nccl.conf"};
        static const char *const srcs[3] = {"NCCL_CONF_FILE", "~/.nccl.conf", "/etc/nccl.conf"};
        for (int i = 0; i < 3 && !from; ++i)
            if (rt_llama3_conf_value(paths[i], "NCCL_SHM_DISABLE", val, sizeof(val))) from = srcs[i];
    }
    bool off = from && l3tp_as_strtoll_nz((const uint8_t *)val, (int64_t)strlen(val)) != 0;
    snprintf(src, srcsz, "%s", from ? from : "default");
    return off;
}

/* C5: the one-shot threshold this engine asks for on its group. Measured interleaved on this 4x A100 PCIe box (70B, 80
 * layers, ctx 512, 2 rounds): batch 8 (128 KiB all-reduces) one-shot vs captured NCCL 199.9 vs 189.0 tok/s on SHM and
 * 198.0 vs 75.3 on NET/Socket; batch 16 (256 KiB) wins on NET/Socket (213.3 vs 112.7) but loses on SHM (215.4 vs 226.4).
 * So (C5): ALIEN_ML_LLAMA3_ONESHOT_BYTES when set (0 = leave the group default); else 262144 when NCCL's SHM transport
 * is disabled (NCCL_SHM_DISABLE != 0 from the environment or NCCL's config files: NET/Socket on this PCIe box), else
 * 131072. W5: 1 MiB on both, see the return. Assumes no NVLink: on a P2P / NVLink box NCCL is fast, so set the knob
 * there. Only applied while the group has no configured
 * threshold and no channel yet (rt_os_engine_default), and agreed as the minimum over ranks like DIST_ONESHOT, so an
 * asymmetric detection stays consistent. *why: the reason reported in INFO llama3_oneshot_reason. */
static int64_t rt_llama3_oneshot_bytes(int world, char *why, size_t whysz) {
    const char *e = getenv("ALIEN_ML_LLAMA3_ONESHOT_BYTES");
    char src[32] = "default";
    bool off = (e && *e) ? false : rt_llama3_nccl_shm_off(src, sizeof(src));
    int64_t bytes = 0;
    int64_t kind = l3tp_as_oneshot_policy((const uint8_t *)(e ? e : ""), e ? (int64_t)strlen(e) : 0, world, off ? 1 : 0,
                                          (uint8_t *)&bytes, 8);
    if (kind == 1) snprintf(why, whysz, "ALIEN_ML_LLAMA3_ONESHOT_BYTES");
    else if (kind == 2) snprintf(why, whysz, "twoshot_1mib,tp%d,nccl_shm_%s(%s)", world, off ? "off" : "on", src);
    else snprintf(why, whysz, "nccl_shm_%s(%s)", off ? "off" : "on", src);
    return bytes;
}

/* C5: ALIEN_ML_DIST_REJECT_TOGETHER=0 (C1 behavior, like dist_end_collective / rt_dist_graph_join_pending): a local
 * rejection returns without joining the pending exchange. */
static bool rt_llama3_reject_together(void) { return !rt_llama3_env_off("ALIEN_ML_DIST_REJECT_TOGETHER"); }

static bool rt_llama3_stuck_abort(RtState *st, RtDistGroup *pg) {
    if (!st->cu.is_capturing && !st->cu.capture_stuck) return false;
    if (pg && pg->pg_id >= 0 && pg->pg_id < RT_MAX_DIST_GROUPS)
        rt_dist_graph_abort_pg_stuck(pg->pg_id, g_dist_close_gen[pg->pg_id]);
    return true;
}

/* C5 INIT commit (collective, every graph mode) & agreement preflight helper: the local work after the agreement
 * (per-layer captures, memory accounting) can still fail on one rank; this exchange (op 71 agreement / op 72 commit,
 * poisoned on a local failure) makes INIT all-or-nothing, so no rank keeps a model whose peers closed theirs. */
static bool rt_llama3_preflight_sync(RtLlama3Call c, RtDistGroup *pg, int op, bool local_ok, int64_t meta1,
                                     int32_t meta3, bool check_all, int64_t *wants, const char *what) {
    if (rt_llama3_stuck_abort(c.st, pg)) return false;
    DistPreflight pf = {pg->pg_id, local_ok ? op : -1, 0, meta1, -1, meta3};
    if (!local_ok && rt_llama3_env_off("ALIEN_ML_DIST_REJECT_TOGETHER")) return false;
    char ec[64] = {0}, eb[256] = {0};
    bool ok = dist_nccl_preflight(c.st, pg, &pf, check_all, wants, ec, eb, sizeof(eb));
    if (!local_ok) return false;
    if (!ok) {
        strcpy(c.code, ec[0] ? ec : "ERR_INTERNAL");
        snprintf(c.message, c.capacity, "Llama-3 INIT %s on pg %d: %s", what, pg->pg_id, eb);
    }
    return ok;
}

/* C5 INIT agreement (collective, one verified exchange on the model's group, every graph mode): every rank posts
 * whether it can and wants to run the whole-step graph (meta1, gathered) plus a hash of the static model signature and
 * the graph mode (meta3: a rank given another shape, batch, capacity, weights or mode fails the group together with
 * ERR_DIST_SCHEDULE_MISMATCH). Before posting, a rank that wants the step graph opts its group in to graph-captured
 * collectives (as DIST_GRAPH_ENABLE pg 1 would, unless the group was explicitly opted out) and asks for its one-shot
 * threshold, so this same exchange negotiates fx_graph_ok and, at its end, sets up the C4 one-shot channel collectively
 * (rt_os_after_exchange): the channel is ready (or agreed off) on every rank before the step graph is captured. A rank
 * whose INIT already failed locally (m may be NULL) joins poisoned, so every rank fails together and the group stays
 * healthy. *step = every rank wants it and the group agreed on graph collectives: identical everywhere. */
static bool rt_llama3_agree(RtLlama3Call c, RtLlama3Model *m, RtDistGroup *pg, int graphs, bool local_ok, bool want,
                            bool *step) {
    *step = false;
    if (local_ok && want && m) {
        if (pg->graph_req == 0) pg->graph_req = 1;
        char why[64];
        m->oneshot_req = rt_llama3_oneshot_bytes(m->world, why, sizeof(why));
        bool applied = rt_os_engine_default(c.st, pg, m->oneshot_req);
        snprintf(m->oneshot_reason, sizeof(m->oneshot_reason), "%s%s", why,
                 applied ? "" : (m->oneshot_req > 0 ? ",group_configured_or_channel_exists" : ",group_default"));
    }
    int64_t wants[RT_DIST_MAX_WORLD] = {0};
    int32_t meta3 = (int32_t)l3tp_as_agree_meta3((int64_t)(m ? m->input_signature : 0), graphs);
    if (!rt_llama3_preflight_sync(c, pg, RT_LLAMA3_OP_AGREE, local_ok, (local_ok && want) ? 1 : 0, meta3, false, wants,
                                  "agreement"))
        return false;
    bool all = l3tp_as_wants_all_one((const uint8_t *)wants, (int64_t)sizeof(wants), pg->world_size) != 0;
    if (m) {
        int64_t mr[8] = {0, graphs, all ? 1 : 0, (int64_t)pg->fx_graph_ok, 0, 1, pg->pg_id, 0}, mo[6] = {0};
        (void)w8d_l3_agree_and_graph_plan((uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)mr, 64, (uint8_t *)mo, 48);
        *step = mo[0] != 0;
    } else
        *step = graphs == 1 && all && pg->fx_graph_ok == 1u;
    return true;
}

static bool rt_llama3_commit(RtLlama3Call c, RtDistGroup *pg, bool local_ok) {
    return rt_llama3_preflight_sync(c, pg, RT_LLAMA3_OP_COMMIT, local_ok, 0, 0, true, NULL, "commit");
}

/* C5: captures the whole-step graph through the daemon's own graph path (CGRAPH_BEGIN <pg> semantics: declared
 * verification group = the model's group). Collective: CGRAPH_END verifies the capture hash on every rank. Every local
 * failure after the declaration still joins that verification poisoned (rt_cgraph_abort_capture + rt_cgraph_end, or
 * the pending rejection of a failed begin), so the peers fail together. */
static bool rt_llama3_capture_step(RtLlama3Call c, RtLlama3Model *m) {
    RtState *st = c.st;
    char tc[64] = {0}, tb[512] = {0};
    if (!rt_cgraph_begin_decl(st, m->pg_id, c.code, c.message, c.capacity)) {
        (void)rt_cgraph_end(st, tc, tb, sizeof(tb));
        return false;
    }
    RtSlot *logits = rt_lookup_handle(st, m->logits_handle);
    bool ok = logits != NULL &&
              (m->spec ? rt_l3t_spec_prologue(c, m)
                       : rt_llama3_metadata_dev(st, &m->kernels, m->pos, m->lengths.dev_ptr, m->slots.dev_ptr, m->dstep,
                                                (unsigned)m->batch, (unsigned)m->blocks * RT_PA_BLOCK, c.code,
                                                c.message, c.capacity)) &&
              rt_llama3_decode_body(c, m, NULL, 1, logits, m->spec ? &m->spec_out : &m->tokens);
    if (!ok) {
        if (!logits) rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 logits buffer missing");
        (void)rt_cgraph_abort_capture(st);
        (void)rt_cgraph_end(st, tc, tb, sizeof(tb));
        return false;
    }
    int rpc = rt_cgraph_end(st, c.code, c.message, c.capacity);
    int gid = rpc >= 0 ? rt_cgraph_lookup(st, rpc) : 0;
    if (!gid) return rpc < 0 ? false : rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 step graph vanished after capture");
    st->cgraphs[gid].engine_owned = true;
    m->step_graph = rpc;
    m->graph_count = 1;
    return true;
}

/* Timing events of the per-layer path (also used by eager mode). */
static bool rt_llama3_events(RtLlama3Call c, RtLlama3Model *m) {
    for (int j = 0; j < m->shape.layers * L3_PHASES + 3; j++)
        for (int e = 0; e < 2; e++)
            if (!rt_llama3_cuda(c, c.st->cu.cuEventCreate(&m->timing[j][e], 0), "timing event creation")) return false;
    return true;
}

/* Graph setup after the INIT agreement (every rank agreed and succeeded so far). Returns false with the error set;
 * *collective = the failure was already seen by every rank (the step capture's CGRAPH_END verification), so the INIT
 * commit must not run. */
static bool rt_llama3_graphs(RtLlama3Call c, RtLlama3Model *m, int graphs, bool step, bool *collective) {
    *collective = false;
    int64_t mr[8] = {1, graphs, 0, 0, step ? 1 : 0, 1, m->pg_id, 0}, mo[6] = {0};
    int64_t rc = w8d_l3_agree_and_graph_plan((uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)mr, 64, (uint8_t *)mo, 48);
    if (rc < 0)
        return rt_llama3_error(c, "ERR_UNSUPPORTED",
                               rc == -1 ? "Llama-3 spec mode requires the whole-step graph"
                                        : "Llama-3 mb=2 requires the whole-step graph");
    if (mo[1] == L3_MODE_EAGER) return true;
    if (mo[1] == L3_MODE_STEP) {
        *collective = true;
        return rt_llama3_capture_step(c, m);
    }
    if (m->control) {
        (void)c.st->cu.cuGraphExecDestroy(m->control);
        m->control = NULL;
    }
    for (int i = 0; i < m->shape.layers; i++)
        for (int p = 0; p < L3_PHASES; p++)
            if (!rt_llama3_capture(c, m, i, p)) return false;
    return true;
}

static uint64_t rt_llama3_time_us(void) {
    struct timespec t;
    (void)clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000000u + (uint64_t)t.tv_nsec / 1000u;
}

/* C5: times the compute-only control at the current step (rank-local, before the run's preflight). One untimed
 * launch first: a single cold launch after the idle RESET reads up to ~15% high (GPU clocks), the second matches the
 * per-layer path's steady-state compute. */
static bool rt_llama3_run_control(RtLlama3Call c, RtLlama3Model *m) {
    CudaApi *cu = &c.st->cu;
    float ms = 0.0f;
    if (!rt_llama3_metadata_step(c, m, (unsigned)m->step) ||
        !rt_llama3_cuda(c, cu->cuGraphLaunch(m->control, cu->stream), "control warm launch") ||
        !rt_llama3_cuda(c, cu->cuEventRecord(m->control_ev[0], cu->stream), "control start event") ||
        !rt_llama3_cuda(c, cu->cuGraphLaunch(m->control, cu->stream), "control graph launch") ||
        !rt_llama3_cuda(c, cu->cuEventRecord(m->control_ev[1], cu->stream), "control end event") ||
        !rt_llama3_cuda(c, rt_cuda_sync(c.st), "control sync") ||
        !rt_llama3_cuda(c, cu->cuEventElapsedTime(&ms, m->control_ev[0], m->control_ev[1]), "control interval"))
        return false;
    m->control_ms = ms;
    m->control_due = false;
    return true;
}

/* C5: LLAMA3_RUN steps on the whole-step graph: the device step is set, then ONE rt_dist_graph_run with repeat = steps
 * (one verified header exchange, then each replay launched and waited with the C3 / C4 bounded wait, final one-shot
 * barrier per replay). A local failure before the header joins it poisoned. On a failed replay rt_dist_graph_run has
 * already aborted (and drains) what it must; nothing else is aborted here. */
static bool rt_llama3_run_step(RtLlama3Call c, RtLlama3Model *m, int steps, uint64_t *elapsed) {
    RtState *st = c.st;
    int gid = rt_cgraph_lookup(st, m->step_graph);
    if (!gid || !st->cgraphs[gid].exec || !rt_dist_graph_has(gid))
        return rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 step graph missing");
    uint64_t start = rt_llama3_time_us();
    st->last_batch_ms = 0.0;
    if (!rt_llama3_cuda(c, st->cu.cuMemsetD32Async(m->dstep, (unsigned)m->step, 1, st->cu.stream), "device step upload")) {
        char lc[64], lb[256];
        snprintf(lc, sizeof(lc), "%s", c.code);
        snprintf(lb, sizeof(lb), "%s", c.message);
        (void)rt_dist_graph_run(st, gid, steps, false, lc, lb, c.code, c.message, c.capacity);
        return false;
    }
    st->cgraphs[gid].last_run = ++st->cgraph_clock;
    if (!rt_dist_graph_run(st, gid, steps, true, NULL, NULL, c.code, c.message, c.capacity)) return false;
    *elapsed = rt_llama3_time_us() - start;
    m->step_replays += (uint64_t)steps;
    m->gpu_ms = st->last_batch_ms * steps;
    if (m->control && m->control_ms > 0.0) m->allreduce_ms = m->gpu_ms - fmin(m->gpu_ms, m->control_ms * steps);
    return true;
}

static bool rt_llama3_run(RtLlama3Call c, RtLlama3Model *m, int steps, char *reply, size_t size) {
    RtSlot *logits = rt_lookup_handle(c.st, m->logits_handle);
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    char lc[64] = {0}, lb[256] = {0};
    if (!pg->is_nccl || pg->rank != m->rank || pg->world_size != m->world)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 process group changed");
    if (!logits || !m->ready || m->step + steps > m->capacity) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "Llama-3 session not ready or context capacity exceeded");
    } else if (m->mode == L3_MODE_STEP) {
        int gid = rt_cgraph_lookup(c.st, m->step_graph);
        char gc[64] = {0}, gb[256] = {0};
        if (!gid || !c.st->cgraphs[gid].exec || !rt_dist_graph_has(gid) || !rt_dg_group(gid, gc, gb, sizeof(gb)) ||
            !rt_dg_used_live(gid, gc, gb, sizeof(gb)) ||
            !rt_sk_cgraph_validate(c.st, &c.st->cgraphs[gid], gc, gb, sizeof(gb))) {
            strcpy(lc, gc[0] ? gc : "ERR_INTERNAL");
            snprintf(lb, sizeof(lb), "Llama-3 step graph unusable (close and re-open the model): %.180s",
                     gb[0] ? gb : "graph missing");
        } else if (m->control && m->control_due && !rt_llama3_env_off("ALIEN_ML_LLAMA3_CONTROL")) {
            char tc[64] = {0}, tb[256] = {0};
            RtLlama3Call t = {c.st, tc, tb, sizeof(tb)};
            if (!rt_llama3_run_control(t, m)) {
                m->control_due = false;
                m->control_ms = 0.0;
            }
        }
    }
    uint64_t fp = (uint64_t)l3tp_as_fnv1a_u32s((int64_t)m->input_signature, (const uint8_t *)m->input_tokens,
                                               (int64_t)sizeof(m->input_tokens), m->batch);
    DistPreflight pf = {m->pg_id, lc[0] ? -1 : 70, (int64_t)m->next_run, (int64_t)(fp & INT64_MAX), steps, m->step};
    bool pre = (lc[0] && rt_llama3_env_off("ALIEN_ML_DIST_REJECT_TOGETHER")) ||
               dist_nccl_preflight(c.st, pg, &pf, true, NULL, c.code, c.message, c.capacity);
    if (lc[0]) {
        strcpy(c.code, lc);
        snprintf(c.message, c.capacity, "%s", lb);
        return false;
    }
    if (!pre) return false;
    m->next_run++;
    m->allreduce_ms = m->other_nccl_ms = m->gpu_ms = 0;
    m->have_logits = false;
    int reductions = m->shape.layers * L3_PHASES;
    uint64_t elapsed = 0;
    if (m->mode == L3_MODE_STEP) {
        if (!rt_llama3_run_step(c, m, steps, &elapsed)) {
            m->ready = false;
            return false;
        }
        m->step += steps;
    } else {
        for (int i = 0; i < steps; i++) {
            uint64_t start = rt_llama3_time_us();
            if (!rt_llama3_decode_body(c, m, pg, 2, logits, &m->tokens) ||
                !dist_nccl_wait(c.st, pg, "Llama-3 decode", c.code, c.message, c.capacity))
                goto failed;
            elapsed += rt_llama3_time_us() - start;
            m->step++;
            for (int j = 0; j < reductions + 3; j++) {
                float ms;
                if (!rt_llama3_cuda(c, c.st->cu.cuEventElapsedTime(&ms, m->timing[j][0], m->timing[j][1]),
                                    "timing interval"))
                    goto failed;
                if (j < reductions)
                    m->allreduce_ms += ms;
                else if (j < reductions + 2)
                    m->other_nccl_ms += ms;
                else
                    m->gpu_ms += ms;
            }
        }
    }
    int32_t tokens[LLAMA3_MAX_BATCH];
    if (!rt_llama3_cuda(c, c.st->cu.cuMemcpyDtoH_v2(tokens, m->tokens.dev_ptr, (size_t)m->batch * 4),
                        "token download") ||
        !rt_llama3_peak(c, m))
        goto failed;
    memcpy(m->input_tokens, tokens, (size_t)m->batch * sizeof(*tokens));
    double ar_us_d = m->allreduce_ms * 1000.0;
    int64_t ar_us = (isfinite(ar_us_d) && ar_us_d >= -9.0e18 && ar_us_d <= 9.0e18) ? (int64_t)llrint(ar_us_d) : 0;
    int64_t rhdr[5] = {(int64_t)elapsed, ar_us, (int64_t)m->peak_vram, m->graph_count, m->batch};
    if (w8d_l3_fmt_run_reply(0, (const uint8_t *)rhdr, (int64_t)sizeof(rhdr), (const uint8_t *)tokens,
                             (int64_t)sizeof(tokens), (uint8_t *)reply, (int64_t)size) < 0) {
        rt_llama3_error(c, "ERR_INTERNAL", "Llama-3 reply overflow");
        goto failed;
    }
    m->have_logits = true;
    return true;
failed:
    m->ready = false;
    if (m->mode != L3_MODE_STEP) rt_nccl_abort_comm(pg);
    return false;
}

static bool rt_llama3_input(RtLlama3Call c, RtLlama3Model *m, char **args) {
    int32_t tokens[LLAMA3_MAX_BATCH];
    for (int i = 0; i < m->batch; i++) {
        int t;
        if (!rt_xf_int(args[i], 0, m->shape.vocab - 1, &t))
            return rt_llama3_error(c, "ERR_INVALID_ARG", "input token outside vocabulary");
        tokens[i] = t;
    }
    size_t bytes = (size_t)m->batch * sizeof(*tokens);
    if (!rt_llama3_cuda(c, c.st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, tokens, bytes), "token upload"))
        return false;
    memcpy(m->input_tokens, tokens, bytes);
    return true;
}

static bool rt_llama3_reset(RtLlama3Call c, RtLlama3Model *m, int start, char **tokens) {
    if (!rt_llama3_input(c, m, tokens)) return false;
    m->ready = false;
    m->have_logits = false;
    if (start > 0 &&
        (!rt_l3t_fixture_fill(c, m) || !rt_llama3_cuda(c, rt_cuda_sync(c.st), "fixture cache initialization")))
        return false;
    m->step = start;
    m->ready = true;
    m->control_due = true;
    return true;
}

#include "rt_cuda_llama3_pp.h"

static bool rt_llama3_init(RtLlama3Call c, char **args, const char *opts) {
    int pg_id = -1, batch = 0, capacity = 0, graphs = 0;
    if (!rt_xf_int(args[1], 0, RT_MAX_DIST_GROUPS - 1, &pg_id))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 rank group");
    if (c.st->cu.is_capturing)
        return rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 requires no outer capture");
    RtDistGroup *pg = rt_dist_get_group(pg_id, c.code, c.message, c.capacity);
    if (!pg) return false;
    if (!pg->is_nccl || (pg->world_size != 2 && pg->world_size != 4 && pg->world_size != 8))
        return rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 requires a TP=2, 4 or 8 real NCCL group");
    RtL3tpShapeDesc sd = {0};
    bool ok = true;
    if (!l3tp_as_shape_select((const uint8_t *)args[0], (int64_t)strlen(args[0]), (uint8_t *)&sd,
                              (int64_t)sizeof(sd)) ||
        !rt_xf_int(args[2], 1, LLAMA3_MAX_BATCH, &batch) || !rt_xf_int(args[3], 1, LLAMA3_MAX_CONTEXT, &capacity) ||
        !rt_xf_int(args[4], 0, 2, &graphs))
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 model, batch, context or graph mode");
    else if (!l3tp_as_shape_fits((const uint8_t *)&sd, (int64_t)sizeof(sd), pg->world_size))
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 shape does not shard evenly over the group's ranks");
    else if (c.st->llama3_model || c.st->epoch_depth)
        ok = rt_llama3_error(c, "ERR_INVALID_ARG", "Llama-3 requires an unopened model and no outer epoch");
    else if (!rt_w4t_supported(c.st) || !c.st->cu.cuEventElapsedTime || !c.st->cu.cuMemGetInfo_v2 ||
             !c.st->cu.cuMemsetD16Async || !c.st->cu.cuMemsetD32Async || (graphs && !rt_cgraph_supported(c.st)))
        ok = rt_llama3_error(c, "ERR_UNSUPPORTED", "Llama-3 requires real NCCL TP and sm_80+ CUDA");
    RtLlama3Model *m = ok ? calloc(1, sizeof(*m)) : NULL;
    if (ok && !m) ok = rt_llama3_error(c, "ERR_OOM", "cannot allocate Llama-3 model state");
    if (ok) {
        c.st->llama3_model = m;
        const char *bi = getenv("ALIEN_ML_LLAMA3_BATCH_INVARIANT");
        bool bi_env = bi && strcmp(bi, "1") == 0;
        int64_t icfg[8] = {pg_id,   pg->rank, pg->world_size, batch, capacity, graphs,
                           strcmp(args[5], "fixture") == 0 ? 1 : 0, bi_env ? 1 : 0};
        int64_t seed = w8d_l3_init_model_fields((uint8_t *)m, (int64_t)sizeof(*m), (const uint8_t *)&sd,
                                                (int64_t)sizeof(sd), (const uint8_t *)icfg, 64);
        ok = (seed < 0) ? rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 model dimensions or config")
                        : rt_l3t_parse_opts(c, m, opts);
        m->batch_inv = m->batch_inv || bi_env || m->spec;
        m->pa_pb = ok ? rt_l3t_pa_pb(c.st, m) : 0;
        ok = ok && rt_l3pp_setup(c, m, pg, graphs);
        if (!m->fixture && args[5][0] == '/') {
            struct stat sb;
            if (stat(args[5], &sb) == 0 && S_ISDIR(sb.st_mode)) m->hf_ckpt = true;
        }
        static const char *const knobs[7] = {"ALIEN_ML_LLAMA3_GEMM",     "ALIEN_ML_LLAMA3_FUSE",
                                             "ALIEN_ML_LLAMA3_FAST_NORM", "ALIEN_ML_LLAMA3_L3_SPLITS",
                                             "ALIEN_ML_LLAMA3_FOLD_NORM", "ALIEN_ML_LLAMA3_BATCH_INVARIANT",
                                             "ALIEN_ML_LLAMA3_OV_BLOCKS"};
        for (int k = 0; k < 9; ++k) {
            const char *v = (k == 0) ? args[5] : (k <= 7 ? getenv(knobs[k - 1]) : "");
            seed = w8d_l3_init_signature((uint8_t *)m, (int64_t)sizeof(*m), seed, k, (k == 8 && m->pp) ? m->pp->W : 0,
                                         (const uint8_t *)(v ? v : ""), v ? (int64_t)strlen(v) : 0);
        }
        ok = ok && rt_l3ov_check(c, m);
        m->use_graphs = graphs != 0;
        uint64_t load_t0 = rt_llama3_time_us();
        ok = ok && rt_llama3_kernels_init(c.st, &m->kernels, c.code, c.message, c.capacity) &&
             rt_w4t_ensure_module(c.st, c.code, c.message, c.capacity) &&
             rt_cuda_ensure_xform_mod(c.st, c.code, c.message, c.capacity) &&
             (m->shared ? rt_l3t_borrow(c, m) : rt_llama3_weights(c, m, args[5]) && rt_llama3_fuse(c, m));
        m->load_ms = (double)(rt_llama3_time_us() - load_t0) / 1000.0;
        if (ok) {
            m->input_signature = (uint64_t)l3tp_as_fnv1a_bytes(
                (int64_t)m->input_signature, (const uint8_t *)m->rope_desc, (int64_t)strlen(m->rope_desc));
            ok = rt_llama3_buffers(c, m) && rt_llama3_l3_plan(c, m) && (!m->pp || rt_l3pp_plan(c, m)) &&
                 rt_l3ov_setup(c, m) && rt_llama3_events(c, m) && (graphs == 0 || rt_llama3_warmup(c, m));
        }
    }
    bool want = ok && graphs == 1 && !rt_llama3_env_off("ALIEN_ML_LLAMA3_STEP_GRAPH") && rt_fx_enabled(c.st) &&
                rt_dist_graph_req_capable(c.st, pg);
    if (want && !m->spec) ok = rt_llama3_capture_control(c, m);
    bool step = false, collective = false;
    if (rt_llama3_stuck_abort(c.st, pg))
        ok = false;
    else if (rt_llama3_agree(c, m, pg, graphs, ok, want, &step)) {
        ok = rt_llama3_graphs(c, m, graphs, step, &collective);
        if (rt_llama3_stuck_abort(c.st, pg))
            ok = false;
        else if (!collective || ok)
            ok = rt_llama3_commit(c, pg, ok && rt_llama3_peak(c, m));
        if (ok && m->pp) ok = rt_l3pp_warm(c, m);
    } else
        ok = false;
    if (!ok && m && c.st->llama3_model == m) rt_llama3_close(c.st);
    return ok;
}

/* W7: closes the current and the parked engine, a share twin before its lender (daemon shutdown). */
static void rt_llama3_close_all(RtState *st) {
    RtLlama3Model *cur = st->llama3_model, *aux = st->llama3_aux;
    st->llama3_aux = NULL;
    RtLlama3Model *first = cur && cur->shared ? cur : aux, *second = first == cur ? aux : cur;
    st->llama3_model = first;
    rt_llama3_close(st);
    st->llama3_model = second;
    rt_llama3_close(st);
}

/* INFO llama3_mode: none (no model), eager, layer (per-layer graphs + eager NCCL) or step (whole-step graph). */
static const char *rt_llama3_mode_name(const RtState *st) {
    const RtLlama3Model *m = st->llama3_model;
    return !m ? "none" : (m->mode == L3_MODE_STEP ? "step" : (m->mode == L3_MODE_LAYER ? "layer" : "eager"));
}

static int rt_llama3_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                  char *reply, size_t size, char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = l3tp_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb));
    if (vid == 0) return 0;
    RtLlama3Call c = {st, errcode, errbuf, errsz};
    char **args = toks + 3;
    int argc = ntoks - 3;
    RtLlama3Model *m = st->llama3_model;
    bool allow_preseed = false;
    if (vid == 4 && m) {
        if (m->fixture) allow_preseed = true;
        else {
            const char *ps = getenv("ALIEN_ML_LLAMA3_ALLOW_PRESEED");
            allow_preseed = ps && strcmp(ps, "1") == 0;
        }
    }
    int64_t dflags = (st->cu.is_capturing ? 1 : 0) | (m ? 2 : 0) |
                     ((m && st->llama3_aux && st->llama3_aux->lender == m) ? 4 : 0) | (allow_preseed ? 8 : 0) |
                     ((m && rt_lookup_handle(st, m->logits_handle)) ? 16 : 0);
    bool need_t0 = argc >= 1 && (vid == 4 || vid == 6 || vid == 7 || vid == 9 || vid == 12);
    bool need_t1 = argc >= 2 && vid == 12;
    size_t l0 = need_t0 ? strnlen(args[0], 33) : 0, l1 = need_t1 ? strnlen(args[1], 33) : 0;
    const char *t0 = (need_t0 && l0 <= 32) ? args[0] : "", *t1 = (need_t1 && l1 <= 32) ? args[1] : "";
    if (l0 > 32) l0 = 0;
    if (l1 > 32) l1 = 0;
    int64_t dout[4] = {0};
    int64_t va = (vid & 65535) | (int64_t)((uint64_t)(argc < 0 ? -1 : argc) << 16);
    int64_t act = w8d_l3_dispatch_check(va, dflags, (const uint8_t *)m, m ? (int64_t)sizeof(*m) : 0,
                                        (const uint8_t *)t0, (int64_t)l0, (const uint8_t *)t1, (int64_t)l1,
                                        (uint8_t *)dout, 32);
    if (act == -3) {
        rt_llama3_error(c, "ERR_INVALID_ARG", "close the parked share twin before its lender");
        return -1;
    }
    if (act == -2) {
        rt_llama3_error(c, "ERR_INVALID_ARG", "no active Llama-3 model or external capture in progress");
        return -1;
    }
    switch ((int)act) {
    case 1:
        return rt_llama3_init(c, args, argc == 7 ? args[6] : NULL) ? 1 : -1;
    case 2:
        rt_llama3_close(st);
        return 1;
    case 3: {
        RtLlama3Model *cur = st->llama3_model;
        st->llama3_model = st->llama3_aux;
        st->llama3_aux = cur;
        snprintf(reply, size, "%d %d", st->llama3_model ? 1 : 0, st->llama3_aux ? 1 : 0);
        return 1;
    }
    case 4:
        return rt_llama3_reset(c, m, (int)dout[1], args + 1) ? 1 : -1;
    case 5:
        return rt_l3t_spec_run(c, m, args, 0, reply, size) ? 1 : -1;
    case 6:
        return rt_l3t_spec_run(c, m, args + 1, (int)dout[1], reply, size) ? 1 : -1;
    case 7:
        return rt_l3t_resume(c, m, (int)dout[1], args + 1) ? 1 : -1;
    case 8:
        return rt_llama3_input(c, m, args) ? 1 : -1;
    case 9:
        return rt_llama3_run(c, m, (int)dout[1], reply, size) ? 1 : -1;
    case 10:
        snprintf(reply, size, "%" PRIu64, m->logits_handle);
        return 1;
    case 11:
        snprintf(reply, size, "%.0f %.0f %.0f %.0f", m->gpu_ms * 1000.0, m->allreduce_ms * 1000.0,
                 m->other_nccl_ms * 1000.0, fmax(0.0, m->gpu_ms - m->allreduce_ms - m->other_nccl_ms) * 1000.0);
        return 1;
    case 12:
        return rt_l3pp_fill(c, m, (uint64_t)dout[2], (int)dout[1], reply, size) ? 1 : -1;
    case 13: {
        int64_t ihdr[5] = {(int64_t)m->weight_bytes, (int64_t)m->cache_bytes, m->graph_count, 0, 0};
        (void)w8d_l3_fmt_run_reply(1, (const uint8_t *)ihdr, (int64_t)sizeof(ihdr), NULL, 0, (uint8_t *)reply,
                                   (int64_t)size);
        return 1;
    }
    default:
        rt_llama3_error(c, "ERR_INVALID_ARG", "invalid Llama-3 request or arguments");
        return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_H */
