#ifndef ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H
#define ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H

/* rt_cuda_cluster_migrate.h -- Live Zero-Downtime Mid-Generation KV-Cache Request Migration
 * and Dynamic Active-Batch Rebalancing for 8-GPU DP=2 x TP=4 Llama-3 Serving.
 * Thin C11 CUDA/NCCL driver wrappers; pure-CPU KV geometry, alignment/bounds validation,
 * segment-table construction, active-page accounting, verb/arg parsing, header encoding,
 * state accounting and SET_BATCH preflight planning live in freestanding Typed Alien-S:
 * ext/ml/kernels/rt_w4c_mig_recsysv2_leaves.aln (w4c_mg_*) and
 * ext/ml/kernels/rt_w10b_path_cluster_leaves_b.aln (w10b_mig_*).
 */

#include "rt_cuda_kv_xfer.h"

#define RT_MIG_OP_SET_BATCH 75

#ifndef ALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES
#error "rt_cuda_cluster_migrate.h requires -DALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES + rt_w10b_path_cluster_leaves_b.o"
#endif

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4C_LEAVES)
#error "rt_cuda_cluster_migrate.h requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o on PTX builds"
#endif

typedef struct {
    int64_t seq, max_seqs, n_blocks, model_blocks, wire_kv, local_kv, world, shape_kv;
    int64_t shape_heads, shape_dim, shape_dh, shape_layers;
    uint64_t keys_nbytes, vals_nbytes, ksc_nbytes, vsc_nbytes;
} W4cMigGeomReq;
typedef struct {
    uint64_t seq_kv_off, seq_sc_off, local_kv_bytes, local_sc_bytes;
    uint64_t wire_kv_bytes, wire_sc_bytes, layer_wire_bytes, payload_wire_bytes;
    uint64_t spl, nsegs, kv_words, sc_words;
} W4cMigGeomOut;

typedef struct {
    const RtLlama3Model *model;
    int max_batch;
    uint32_t active_pages[LLAMA3_MAX_BATCH];
    uint32_t seq_pos[LLAMA3_MAX_BATCH];
    uint32_t last_tok[LLAMA3_MAX_BATCH];
    uint64_t mig_out_count, mig_in_count, pages_reclaimed, total_mig_bytes, total_mig_us, batch_switches;
} RtMigState;

_Static_assert(sizeof(W4cMigGeomReq) == 128 && offsetof(W4cMigGeomReq, seq) == 0 &&
                   offsetof(W4cMigGeomReq, wire_kv) == 32 && offsetof(W4cMigGeomReq, shape_heads) == 64 &&
                   offsetof(W4cMigGeomReq, keys_nbytes) == 96 && offsetof(W4cMigGeomReq, vsc_nbytes) == 120,
               "W4cMigGeomReq");
_Static_assert(sizeof(W4cMigGeomOut) == 96 && offsetof(W4cMigGeomOut, seq_kv_off) == 0 &&
                   offsetof(W4cMigGeomOut, wire_kv_bytes) == 32 && offsetof(W4cMigGeomOut, spl) == 64 &&
                   offsetof(W4cMigGeomOut, sc_words) == 88,
               "W4cMigGeomOut");
_Static_assert(sizeof(RtMigState) == 832 && offsetof(RtMigState, model) == 0 &&
                   offsetof(RtMigState, max_batch) == 8 && offsetof(RtMigState, active_pages) == 12 &&
                   offsetof(RtMigState, seq_pos) == 268 && offsetof(RtMigState, last_tok) == 524 &&
                   offsetof(RtMigState, mig_out_count) == 784 && offsetof(RtMigState, mig_in_count) == 792 &&
                   offsetof(RtMigState, pages_reclaimed) == 800 && offsetof(RtMigState, total_mig_bytes) == 808 &&
                   offsetof(RtMigState, total_mig_us) == 816 && offsetof(RtMigState, batch_switches) == 824,
               "RtMigState");
_Static_assert(sizeof(RtKvXferHdr) == 32 && offsetof(RtKvXferHdr, magic) == 0 &&
                   offsetof(RtKvXferHdr, layers) == 4 && offsetof(RtKvXferHdr, n_blocks) == 8 &&
                   offsetof(RtKvXferHdr, n_tokens) == 12 && offsetof(RtKvXferHdr, first_tok) == 16 &&
                   offsetof(RtKvXferHdr, wire_kv) == 20 && offsetof(RtKvXferHdr, hkv_local) == 24 &&
                   offsetof(RtKvXferHdr, dh) == 28 && RT_KVX_HDR_MAGIC == 0x4B565831u && RT_MIG_OP_SET_BATCH == 75,
               "RtKvXferHdr");
_Static_assert(L3T_KV_BF16 == 0 && L3T_KV_INT8 == 1 && L3T_KV_FP8 == 2 && L3_MODE_STEP == 2 && RT_PA_BLOCK == 16 &&
                   RT_KVX_MAX_SEGS == 320 && LLAMA3_MAX_BATCH == 64,
               "MigConsts");

extern int64_t w10b_mig_classify_verb(const uint8_t *verb, int64_t vlen, int64_t ntoks, int64_t is_capturing);
extern int64_t w10b_mig_parse_args(int64_t verb_id, const uint8_t *buf, int64_t blen, const uint8_t *spans,
                                   int64_t slen, const uint8_t *ctx, int64_t clen, uint8_t *out, int64_t olen);
extern int64_t w10b_mig_fill_hdr(const uint8_t *in, int64_t ilen, uint8_t *out_hdr, int64_t olen);
extern int64_t w10b_mig_check_async_hdr(const uint8_t *hdr, int64_t hlen, int64_t expect_nblocks,
                                        int64_t expect_wire_kv);
extern int64_t w10b_mig_state_op(uint8_t *mg, int64_t mlen, int64_t op, const uint8_t *args, int64_t alen);
extern int64_t w10b_mig_set_batch_prep(const uint8_t *in, int64_t ilen, uint8_t *pf_out, int64_t plen);

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_mg_active_pages_sum(const uint8_t *pages, int64_t pages_len, int64_t cnt);
extern int64_t w4c_mg_geom(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t w4c_mg_build_tables(const uint8_t *req, int64_t req_len, const uint8_t *lptrs, int64_t lptrs_len,
                                   uint8_t *out_tbl, int64_t out_tbl_len);
extern int64_t w4c_mg_plan_op(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
#endif

static inline RtMigState *rt_mig_state(RtState *st, bool create) {
    RtMigState *mg = st ? (RtMigState *)st->mig_state : NULL;
    if (mg || !create || !st) return mg;
    mg = (RtMigState *)calloc(1, sizeof(*mg));
    if (mg) st->mig_state = mg;
    return mg;
}

static void rt_mig_cleanup(RtState *st) {
    if (!st || !st->mig_state) return;
    free(st->mig_state);
    st->mig_state = NULL;
}

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
static bool rt_mig_fail(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static int64_t rt_mig_st_op(RtMigState *mg, int64_t op, int64_t a0, int64_t a1, int64_t a2, int64_t a3, int64_t a4,
                            int64_t a5) {
    uint8_t z = 0;
    int64_t a[6] = {a0, a1, a2, a3, a4, a5};
    return w10b_mig_state_op(mg ? (uint8_t *)mg : &z, mg ? (int64_t)sizeof(*mg) : 0, op, (const uint8_t *)a,
                             (int64_t)sizeof(a));
}

static RtMigState *rt_mig_sync_model(RtState *st, const RtLlama3Model *m) {
    RtMigState *mg = rt_mig_state(st, m != NULL);
    if (!mg) return NULL;
    (void)rt_mig_st_op(mg, 0, (int64_t)(uintptr_t)m, m ? m->batch : 0, 0, 0, 0, 0);
    return mg;
}

static int rt_mig_max_seqs(const RtState *st, const RtLlama3Model *m) {
    return (int)rt_mig_st_op(st ? (RtMigState *)st->mig_state : NULL, 1, (int64_t)(uintptr_t)m, m->spec ? 1 : 0,
                             m->batch, 0, 0, 0);
}

static uint64_t rt_mig_active_pages_sum(const RtState *st) {
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    return mg ? (uint64_t)w4c_mg_active_pages_sum((const uint8_t *)mg->active_pages, (int64_t)sizeof(mg->active_pages),
                                                  LLAMA3_MAX_BATCH)
              : UINT64_C(0);
}

/* Reports its own failures (ERR_OOM or ERR_INVALID_ARG). */
static bool rt_mig_parse_cmd(const RtState *st, const RtLlama3Model *m, int64_t vid, char **args, int argc,
                             int64_t out[8], char *errcode, char *errbuf, size_t errsz) {
    char sbuf[512];
    uint32_t spans[16] = {0};
    size_t need = 0, pos = 0;
    for (int i = 0; i < argc && i < 8; ++i) need += args[i] ? strlen(args[i]) : 0u;
    char *pbuf = need <= sizeof(sbuf) ? sbuf : (char *)malloc(need ? need : 1u);
    if (!pbuf) return rt_mig_fail(errcode, errbuf, errsz, "ERR_OOM", "LLAMA3_MIG argument buffer allocation failed");
    for (int i = 0; i < argc && i < 8; ++i) {
        size_t l = args[i] ? strlen(args[i]) : 0u;
        spans[i * 2] = (uint32_t)pos;
        spans[i * 2 + 1] = (uint32_t)l;
        if (l) memcpy(pbuf + pos, args[i], l);
        pos += l;
    }
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    int64_t ctx[10] = {RT_MAX_DIST_GROUPS,
                       RT_DIST_MAX_WORLD,
                       rt_mig_max_seqs(st, m),
                       m->capacity,
                       m->shape.vocab,
                       (mg && mg->max_batch > 0) ? mg->max_batch : m->batch,
                       m->spec ? 1 : 0,
                       g_kvx.async_pending ? 1 : 0,
                       0,
                       0};
    int64_t rc = w10b_mig_parse_args(vid, (const uint8_t *)pbuf, (int64_t)pos, (const uint8_t *)spans,
                                     (int64_t)sizeof(spans), (const uint8_t *)ctx, (int64_t)sizeof(ctx),
                                     (uint8_t *)out, 64);
    if (pbuf != sbuf) free(pbuf);
    if (rc >= 0) return true;
    static const char *const k_why[6][2] = { /* verb ids 3..8: {async_pending mismatch, invalid arguments} */
        {"migration cannot send while an async receive is pending", "invalid LLAMA3_MIG_SEND arguments"},
        {"migration cannot recv while an async receive is pending", "invalid LLAMA3_MIG_RECV arguments"},
        {"no pending async KV receive to commit", "invalid LLAMA3_MIG_RECV_COMMIT arguments"},
        {"", ""},
        {"", "invalid LLAMA3_MIG_SET_STEP argument"},
        {"migration cannot reclaim while an async receive is pending", "invalid LLAMA3_MIG_RECLAIM arguments"}};
    char range[64];
    snprintf(range, sizeof(range), "LLAMA3_MIG_SET_BATCH new_batch must be in 1..%d", (int)ctx[5]);
    return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                       rc == -3 ? "LLAMA3_MIG_SEND mode must be bulk or bulk_fp8"
                       : vid == 6 ? range : k_why[vid - 3][rc != -1]);
}

static bool rt_mig_nccl_xfer(RtDistGroup *pg, bool is_recv, CUdeviceptr ptr, size_t nbytes, int peer, const char *what,
                             char *errcode, char *errbuf, size_t errsz) {
    ncclResult_t nr = g_nccl_p2p.ncclGroupStart();
    if (nr == ncclSuccess) {
        ncclResult_t fe = is_recv ? g_nccl_p2p.ncclRecv((void *)(uintptr_t)ptr, nbytes, ncclUint8, peer, pg->nccl_comm,
                                                        g_kvx.kv_stream)
                                  : g_nccl_p2p.ncclSend((const void *)(uintptr_t)ptr, nbytes, ncclUint8, peer,
                                                        pg->nccl_comm, g_kvx.kv_stream);
        ncclResult_t ee = g_nccl_p2p.ncclGroupEnd(); /* close an opened group even on failure */
        nr = fe != ncclSuccess ? fe : ee;
    }
    if (nr == ncclSuccess) return true;
    rt_nccl_abort_comm(pg);
    return rt_mig_fail(errcode, errbuf, errsz, "ERR_DIST_NCCL", what);
}

static bool rt_mig_fence(RtState *st, const char *what, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) == CUDA_SUCCESS &&
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) == CUDA_SUCCESS)
        return true;
    return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", what);
}

static bool rt_mig_geom(const RtState *st, const RtLlama3Model *m, int seq, int n_blocks, int wire_kv,
                        W4cMigGeomOut *go, char *errcode, char *errbuf, size_t errsz) {
    memset(go, 0, sizeof(*go));
    W4cMigGeomReq gr = {seq,
                        rt_mig_max_seqs(st, m),
                        n_blocks,
                        m->blocks,
                        wire_kv,
                        m->kv_dtype,
                        m->world,
                        m->shape.kv,
                        m->shape.heads,
                        m->shape.dim,
                        m->shape.dh,
                        m->shape.layers,
                        (uint64_t)m->layer[0].keys.nbytes,
                        (uint64_t)m->layer[0].values.nbytes,
                        (uint64_t)m->layer[0].kscale.nbytes,
                        (uint64_t)m->layer[0].vscale.nbytes};
    int64_t rc = w4c_mg_geom((const uint8_t *)&gr, (int64_t)sizeof(gr), (uint8_t *)go, (int64_t)sizeof(*go));
    if (rc == 0) return true;
    strcpy(errcode, rc == -3 ? "ERR_INTERNAL" : "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "migration geometry rejected (rc=%d, seq=%d, n_blocks=%d, wire=%d)", (int)rc, seq, n_blocks,
             wire_kv);
    return false;
}

static int64_t rt_mig_plan(const W4cReq *req, W4cPlan *pl, char *errcode, char *errbuf, size_t errsz, const char *msg) {
    memset(pl, 0, sizeof(*pl));
    int64_t rc = w4c_mg_plan_op((const uint8_t *)req, (int64_t)sizeof(*req), (uint8_t *)pl, (int64_t)sizeof(*pl));
    if (rc < 0 && errcode && errbuf) (void)rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", msg);
    return rc;
}

static bool rt_mig_upload_tables(RtState *st, const RtLlama3Model *m, int seq, int n_blocks, int wire_kv,
                                 uint32_t *out_spl, uint64_t *out_payload, char *errcode, char *errbuf, size_t errsz) {
    W4cMigGeomOut go;
    if (!rt_mig_geom(st, m, seq, n_blocks, wire_kv, &go, errcode, errbuf, errsz)) return false;
    uint64_t lptrs[LLAMA3_MAX_LAYERS * 4], tbl[RT_KVX_MAX_SEGS * 3];
    for (int i = 0; i < m->shape.layers; ++i) {
        const RtLlama3Layer *ly = &m->layer[i];
        lptrs[i * 4 + 0] = ly->keys.dev_ptr;
        lptrs[i * 4 + 1] = ly->values.dev_ptr;
        lptrs[i * 4 + 2] = ly->kscale.dev_ptr;
        lptrs[i * 4 + 3] = ly->vscale.dev_ptr;
    }
    W4cReq treq = {.op = 0,
                   .p = {m->shape.layers, m->kv_dtype, wire_kv, (int64_t)go.seq_kv_off, (int64_t)go.seq_sc_off,
                         (int64_t)go.wire_kv_bytes, (int64_t)go.wire_sc_bytes, (int64_t)go.spl}};
    int64_t nsegs = w4c_mg_build_tables((const uint8_t *)&treq, (int64_t)sizeof(treq), (const uint8_t *)lptrs,
                                        (int64_t)((size_t)m->shape.layers * 32u), (uint8_t *)tbl, (int64_t)sizeof(tbl));
    if (nsegs <= 0) {
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "migration segment table build failed");
    }
    size_t mb = (size_t)nsegs * sizeof(uint64_t);
    if (st->cu.cuMemcpyHtoD_v2(g_kvx.dev_ptrs, tbl, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_offs, tbl + nsegs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_lens, tbl + nsegs * 2, mb) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration metadata table upload failed");
    *out_spl = (uint32_t)go.spl;
    *out_payload = go.payload_wire_bytes;
    return true;
}

static bool rt_mig_zero_pair(RtState *st, CUdeviceptr a, CUdeviceptr b, size_t words, CUstream s) {
    return st->cu.cuMemsetD32Async(a, 0u, words, s) == CUDA_SUCCESS &&
           st->cu.cuMemsetD32Async(b, 0u, words, s) == CUDA_SUCCESS;
}

static bool rt_mig_reclaim_pages(RtState *st, const RtLlama3Model *m, int seq, int n_blocks, CUstream stream,
                                 char *errcode, char *errbuf, size_t errsz) {
    W4cMigGeomOut go;
    if (!rt_mig_geom(st, m, seq, n_blocks, m->kv_dtype, &go, errcode, errbuf, errsz)) return false;
    for (int i = 0; i < m->shape.layers; ++i) {
        const RtLlama3Layer *ly = &m->layer[i];
        if (!rt_mig_zero_pair(st, ly->keys.dev_ptr + go.seq_kv_off, ly->values.dev_ptr + go.seq_kv_off,
                              (size_t)go.kv_words, stream) ||
            (m->kv_dtype != L3T_KV_BF16 && go.sc_words > 0 &&
             !rt_mig_zero_pair(st, ly->kscale.dev_ptr + go.seq_sc_off, ly->vscale.dev_ptr + go.seq_sc_off,
                               (size_t)go.sc_words, stream))) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "migration page scrub failed at layer %d", i);
            return false;
        }
    }
    if (st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration page scrub sync failed");
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) (void)rt_mig_st_op(mg, 2, seq, n_blocks, 0, 0, 0, 0);
    return true;
}

static bool rt_mig_apply_slot(RtState *st, RtLlama3Model *m, int dst_seq, int n_tokens, int last_tok, int set_step_mode,
                              char *errcode, char *errbuf, size_t errsz) {
    W4cReq req = {.op = 0,
                  .p = {dst_seq, rt_mig_max_seqs(st, m), m->batch, n_tokens, m->capacity, last_tok, m->shape.vocab,
                        set_step_mode}};
    W4cPlan pl;
    int64_t rc =
        rt_mig_plan(&req, &pl, errcode, errbuf, errsz, "migration apply_slot invalid dst_seq/n_tokens/last_tok");
    if (rc < 0) return false;
    if (rc > 0) return true;
    m->input_tokens[dst_seq] = (int32_t)last_tok;
    if (set_step_mode == 1) {
        if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)pl.v[0]) != CUDA_SUCCESS)
            return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration token upload failed");
        m->step = n_tokens;
        m->ready = true;
        m->have_logits = false;
        m->control_due = false;
        return true;
    }
    int32_t v = (int32_t)last_tok;
    return st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr + pl.v[1], &v, sizeof(v)) == CUDA_SUCCESS ||
           rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration single-slot token upload failed");
}

static bool rt_mig_send(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                        char *errbuf, size_t errsz) {
    int64_t c[8];
    if (!rt_mig_parse_cmd(st, m, 3, args, 7, c, errcode, errbuf, errsz)) return false;
    W4cReq sreq = {.op = 1, .p = {c[3], c[5], m->kv_dtype}};
    W4cPlan spl_p;
    if (rt_mig_plan(&sreq, &spl_p, errcode, errbuf, errsz,
                    "LLAMA3_MIG_SEND bulk_fp8 requires bf16 or fp8 local KV") < 0)
        return false;
    int wire_kv = (int)spl_p.v[0], n_blocks = (int)spl_p.v[1];
    RtDistGroup *pg = rt_kvx_group(st, (int)c[0], (int)c[1], errcode, errbuf, errsz);
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz) ||
        !rt_mig_upload_tables(st, m, (int)c[2], n_blocks, wire_kv, &spl, &payload_bytes, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz) ||
        !rt_mig_fence(st, "migration send stream fence failed", errcode, errbuf, errsz))
        return false;
    uint64_t t0 = rt_llama3_time_us();
    int64_t hi[8] = {m->shape.layers, n_blocks, c[3], c[4], wire_kv, m->shape.kv, m->world, m->shape.dh};
    if (w10b_mig_fill_hdr((const uint8_t *)hi, 64, (uint8_t *)&g_kvx.host_hdr, 32) != 0)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "migration send header build failed");
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), g_kvx.kv_stream) !=
        CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration send header HtoD failed");
    if (!rt_mig_nccl_xfer(pg, false, g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), (int)c[1],
                          "migration header ncclSend failed", errcode, errbuf, errsz) ||
        !rt_kvx_launch_layers(st, m, n_blocks, 0, m->shape.layers, spl, wire_kv, false, g_kvx.stage_buf,
                              g_kvx.kv_stream, errcode, errbuf, errsz) ||
        !rt_mig_nccl_xfer(pg, false, g_kvx.stage_buf, (size_t)payload_bytes, (int)c[1],
                          "migration payload ncclSend failed", errcode, errbuf, errsz) ||
        !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_SEND", errcode, errbuf, errsz))
        return false;
    uint64_t xfer_us = rt_llama3_time_us() - t0, reclaim_us = 0;
    if (c[6]) {
        uint64_t tr0 = rt_llama3_time_us();
        if (!rt_mig_reclaim_pages(st, m, (int)c[2], n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz)) return false;
        reclaim_us = rt_llama3_time_us() - tr0;
    }
    uint64_t total_sent = payload_bytes + sizeof(g_kvx.host_hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_sent;
    RtMigState *mg = rt_mig_state(st, false);
    uint64_t precl =
        mg ? (uint64_t)rt_mig_st_op(mg, 3, (int64_t)total_sent, (int64_t)xfer_us, 0, 0, 0, 0) : UINT64_C(0);
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d %" PRIu64, xfer_us, reclaim_us, total_sent,
             n_blocks, wire_kv, precl);
    return true;
}

static bool rt_mig_unpack_finish(RtState *st, RtLlama3Model *m, RtDistGroup *pg, int dst_seq, int set_step_mode,
                                 bool is_async, uint64_t t0, int peer, RtKvXferHdr *hdr, uint64_t *out_bytes,
                                 uint64_t *out_us, char *errcode, char *errbuf, size_t errsz) {
    memset(hdr, 0, sizeof(*hdr));
    if (st->cu.cuMemcpyDtoH_v2(hdr, g_kvx.dev_hdr, sizeof(*hdr)) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration header DtoH failed");
    if (!rt_kvx_check_hdr(m, hdr, false, errcode, errbuf, errsz)) return false;
    if (is_async && w10b_mig_check_async_hdr((const uint8_t *)hdr, 32, g_kvx.async_nblocks, g_kvx.async_wire_kv) == 0) {
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           "migration async commit header differs from posted");
    }
    if (is_async) t0 = rt_llama3_time_us();
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, dst_seq, (int)hdr->n_blocks, (int)hdr->wire_kv, &spl, &payload_bytes, errcode,
                              errbuf, errsz))
        return false;
    if (!is_async &&
        (!rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz) ||
         !rt_mig_nccl_xfer(pg, true, g_kvx.stage_buf, (size_t)payload_bytes, peer,
                           "migration payload ncclRecv failed", errcode, errbuf, errsz)))
        return false;
    if (!rt_kvx_launch_layers(st, m, (int)hdr->n_blocks, 0, m->shape.layers, spl, (int)hdr->wire_kv, true,
                              g_kvx.stage_buf, is_async ? st->cu.stream : g_kvx.kv_stream, errcode, errbuf, errsz))
        return false;
    if (is_async) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS)
            return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "migration async commit unpack sync failed");
    } else if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV", errcode, errbuf, errsz)) {
        return false;
    }
    uint64_t elapsed = is_async ? (rt_llama3_time_us() - t0) : UINT64_C(0);
    if (!rt_mig_apply_slot(st, m, dst_seq, (int)hdr->n_tokens, (int)hdr->first_tok, set_step_mode, errcode, errbuf,
                           errsz))
        return false;
    if (!is_async) elapsed = rt_llama3_time_us() - t0;
    uint64_t total_bytes = is_async ? g_kvx.async_bytes : (payload_bytes + sizeof(*hdr));
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_bytes;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        (void)rt_mig_st_op(mg, 4, dst_seq, hdr->n_blocks, hdr->n_tokens, hdr->first_tok, (int64_t)total_bytes,
                           (int64_t)elapsed);
    }
    *out_bytes = total_bytes;
    *out_us = elapsed;
    return true;
}

static bool rt_mig_recv(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                        char *errbuf, size_t errsz) {
    int64_t c[8];
    if (!rt_mig_parse_cmd(st, m, 4, args, 5, c, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_kvx_group(st, (int)c[0], (int)c[1], errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    uint64_t t0 = rt_llama3_time_us(), total_recv = 0, elapsed = 0;
    RtKvXferHdr hdr;
    if (!rt_mig_nccl_xfer(pg, true, g_kvx.dev_hdr, sizeof(hdr), (int)c[1], "migration recv header ncclRecv failed",
                          errcode, errbuf, errsz) ||
        !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV(hdr)", errcode, errbuf, errsz) ||
        !rt_mig_unpack_finish(st, m, pg, (int)c[2], (int)c[3], false, t0, (int)c[1], &hdr, &total_recv, &elapsed,
                              errcode, errbuf, errsz))
        return false;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %u %u %u %u", elapsed, total_recv, hdr.n_tokens, hdr.first_tok,
             hdr.wire_kv, hdr.n_blocks);
    return true;
}

static bool rt_mig_recv_commit(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                               char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    int64_t c[8];
    if (!rt_mig_parse_cmd(st, m, 5, args, 2, c, errcode, errbuf, errsz)) return false;
    RtDistGroup *pg = rt_dist_get_group(g_kvx.async_pg, errcode, errbuf, errsz);
    g_kvx.async_pending = false;
    if (!pg || !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV_COMMIT", errcode, errbuf, errsz))
        return false;
    RtKvXferHdr hdr;
    uint64_t total_bytes = 0, unpack_us = 0;
    if (!rt_mig_unpack_finish(st, m, pg, (int)c[0], (int)c[1], true, 0, 0, &hdr, &total_bytes, &unpack_us, errcode,
                              errbuf, errsz))
        return false;
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %u %u %u", rt_llama3_time_us() - g_kvx.async_start_us,
             unpack_us, total_bytes, hdr.n_tokens, hdr.first_tok, hdr.wire_kv);
    return true;
}

static bool rt_mig_set_batch(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                             char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    RtMigState *mg = rt_mig_state(st, false);
    int max_b = (mg && mg->max_batch > 0) ? mg->max_batch : m->batch, new_batch = 0;
    char lc[64] = {0}, lb[256] = {0};
    W4cPlan bpl;
    int64_t c[8];
    if (rt_mig_parse_cmd(st, m, 6, args, 1, c, lc, lb, sizeof(lb))) {
        new_batch = (int)c[0];
        W4cReq breq = {.op = 2,
                       .p = {m->spec ? 1 : 0, m->mode, g_kvx.async_pending ? 1 : 0, new_batch, max_b, m->shape.dim,
                             m->shape.kv, m->shape.dh, m->world}};
        (void)rt_mig_plan(&breq, &bpl, lc, lb, sizeof(lb),
                          "LLAMA3_MIG_SET_BATCH requires non-spec step mode and idle kv_stream");
    }
    DistPreflight pf;
    int64_t bi[12] = {m->pg_id, pg->is_nccl ? 1 : 0, pg->rank, pg->world_size, m->rank, m->world,
                      (int64_t)m->next_run, (int64_t)m->input_signature, new_batch, max_b, lc[0] ? 1 : 0, 0};
    if (w10b_mig_set_batch_prep((const uint8_t *)bi, 96, (uint8_t *)&pf, 32) != 0)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           "Llama-3 process group mismatch in LLAMA3_MIG_SET_BATCH");
    bool pre =
        (lc[0] && !rt_llama3_reject_together()) || dist_nccl_preflight(st, pg, &pf, true, NULL, errcode, errbuf, errsz);
    if (lc[0]) return rt_mig_fail(errcode, errbuf, errsz, lc, lb);
    if (!pre) return false;
    m->next_run++;
    uint64_t t0 = rt_llama3_time_us();
    if (m->batch_inv && m->pa_pb == 0) {
        int hq = m->shape.heads / m->world, hkv = m->shape.kv / m->world, sms = rt_pa_query_sms(st);
        if (m->kv_dtype == L3T_KV_BF16) {
            RtPagedAttnPlan pl;
            if (rt_pa_make_plan(1, max_b, hq, hkv, m->shape.dh, m->blocks, sms, 0, &pl)) m->pa_pb = pl.PB;
        } else {
            RtKvqPlan kp;
            if (rt_kvq_make_plan(1, max_b, hq, hkv, m->shape.dh, m->blocks, sms, 0, &kp)) m->pa_pb = kp.PB;
        }
    }
    if (new_batch == m->batch) {
        snprintf(reply, rsz, "0 %d %d", m->batch, m->pa_pb);
        return true;
    }
    if (rt_cuda_sync(st) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "LLAMA3_MIG_SET_BATCH stream sync failed");
    if (m->step_graph) {
        int gid = rt_cgraph_lookup(st, m->step_graph);
        if (gid) (void)rt_cgraph_discard(st, gid);
        m->step_graph = 0;
        m->graph_count = 0;
    }
    if (m->control) {
        (void)st->cu.cuGraphExecDestroy(m->control);
        m->control = NULL;
    }
    m->control_due = false;
    m->control_ms = 0.0;
    m->batch = new_batch;
    m->q.numel = m->attention.numel = (int64_t)bpl.v[0];
    m->k.numel = m->v.numel = (int64_t)bpl.v[1];
    RtLlama3Call ccall = {st, errcode, errbuf, errsz};
    if (!rt_llama3_capture_step(ccall, m)) {
        m->ready = false;
        return false;
    }
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)new_batch * sizeof(int32_t)) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "LLAMA3_MIG_SET_BATCH token upload failed");
    m->have_logits = false;
    if (mg) (void)rt_mig_st_op(mg, 5, 0, 0, 0, 0, 0, 0);
    snprintf(reply, rsz, "%" PRIu64 " %d %d", rt_llama3_time_us() - t0, m->batch, m->pa_pb);
    return true;
}

static bool rt_mig_set_step(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                            char *errbuf, size_t errsz) {
    int64_t c[8];
    if (!rt_mig_parse_cmd(st, m, 7, args, 1, c, errcode, errbuf, errsz)) return false;
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)m->batch * sizeof(int32_t)) != CUDA_SUCCESS)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_CUDA", "LLAMA3_MIG_SET_STEP token upload failed");
    m->step = (int)c[0];
    m->ready = true;
    m->have_logits = false;
    m->control_due = false;
    snprintf(reply, rsz, "%d %d", m->step, m->batch);
    return true;
}

static bool rt_mig_reclaim(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                           char *errbuf, size_t errsz) {
    int64_t c[8];
    if (!rt_mig_parse_cmd(st, m, 8, args, 2, c, errcode, errbuf, errsz)) return false;
    W4cReq rreq = {.op = 3, .p = {c[1]}};
    W4cPlan rpl;
    if (rt_mig_plan(&rreq, &rpl, errcode, errbuf, errsz, "invalid LLAMA3_MIG_RECLAIM n_tokens") < 0 ||
        !rt_kvx_ensure_init(st, errcode, errbuf, errsz) ||
        !rt_mig_fence(st, "migration reclaim stream fence failed", errcode, errbuf, errsz))
        return false;
    int n_blocks = (int)rpl.v[0];
    uint64_t t0 = rt_llama3_time_us();
    if (!rt_mig_reclaim_pages(st, m, (int)c[0], n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz)) return false;
    RtMigState *mg = rt_mig_state(st, false);
    snprintf(reply, rsz, "%" PRIu64 " %d %" PRIu64 " %" PRIu64, rt_llama3_time_us() - t0, n_blocks,
             mg ? mg->pages_reclaimed : UINT64_C(0), rt_mig_active_pages_sum(st));
    return true;
}
#endif

static int rt_mig_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *reply, size_t rsz,
                               char *errcode, char *errbuf, size_t errsz) {
    int64_t vid = w10b_mig_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), ntoks,
                                         st->cu.is_capturing ? 1 : 0);
    if (vid == 0) return 0;
    if (vid == 1) {
        rt_mig_cleanup(st);
        return 0;
    }
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)toks;
    (void)reply;
    (void)rsz;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "cluster_migrate requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o");
    return -1;
#else
    if (vid == -1)
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           "LLAMA3_MIG_* verbs are not allowed during CUDA Graph capture")
                   ? 1
                   : -1;
    RtLlama3Model *m = st->llama3_model;
    if (vid == 2) {
        RtMigState *mg = rt_mig_sync_model(st, m);
        snprintf(
            reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d",
            mg ? mg->mig_out_count : UINT64_C(0), mg ? mg->mig_in_count : UINT64_C(0),
            mg ? mg->pages_reclaimed : UINT64_C(0), rt_mig_active_pages_sum(st), mg ? mg->total_mig_bytes : UINT64_C(0),
            mg ? mg->total_mig_us : UINT64_C(0), mg ? mg->batch_switches : UINT64_C(0), m ? m->batch : 0,
            (m && mg) ? mg->max_batch : (m ? m->batch : 0));
        return 1;
    }
    if (!m) {
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           "LLAMA3_MIG_* requires an active Llama-3 model")
                   ? 1
                   : -1;
    }
    if (!rt_mig_sync_model(st, m)) {
        return rt_mig_fail(errcode, errbuf, errsz, "ERR_OOM", "LLAMA3_MIG state allocation failed") ? 1 : -1;
    }
    char **args = toks + 3;
    if (vid == 3) return rt_mig_send(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 4) return rt_mig_recv(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 5) return rt_mig_recv_commit(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 6) return rt_mig_set_batch(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 7) return rt_mig_set_step(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (vid == 8) return rt_mig_reclaim(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    return rt_mig_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid LLAMA3_MIG_* verb or argument count") ? 1
                                                                                                                 : -1;
#endif
}

#ifndef ALIEN_ML_HAVE_W4C_LEAVES
static inline bool rt_mig_recv_commit(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz,
                                      char *errcode, char *errbuf, size_t errsz) {
    (void)st;
    (void)m;
    (void)args;
    (void)rsz;
    if (reply) reply[0] = '\0';
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0)
        snprintf(errbuf, errsz, "cluster_migrate requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o");
    return false;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H */
