#ifndef ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H
#define ALIEN_ML_RT_CUDA_CLUSTER_MIGRATE_H

/* rt_cuda_cluster_migrate.h -- Live Zero-Downtime Mid-Generation KV-Cache Request Migration
 * and Dynamic Active-Batch Rebalancing for 8-GPU DP=2 x TP=4 Llama-3 Serving.
 * Thin C11 CUDA/NCCL driver wrappers; pure-CPU KV geometry, alignment/bounds validation,
 * segment-table construction, active-page accounting and control planning live in
 * ext/ml/kernels/rt_w4c_mig_recsysv2_leaves.aln (w4c_mg_*).
 */

#include "rt_cuda_kv_xfer.h"

#define RT_MIG_OP_SET_BATCH 75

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
_Static_assert(sizeof(W4cMigGeomReq) == 128 && offsetof(W4cMigGeomReq, seq) == 0 &&
                   offsetof(W4cMigGeomReq, wire_kv) == 32 && offsetof(W4cMigGeomReq, shape_heads) == 64 &&
                   offsetof(W4cMigGeomReq, keys_nbytes) == 96 && offsetof(W4cMigGeomReq, vsc_nbytes) == 120,
               "W4cMigGeomReq");
_Static_assert(sizeof(W4cMigGeomOut) == 96 && offsetof(W4cMigGeomOut, seq_kv_off) == 0 &&
                   offsetof(W4cMigGeomOut, wire_kv_bytes) == 32 && offsetof(W4cMigGeomOut, spl) == 64 &&
                   offsetof(W4cMigGeomOut, sc_words) == 88,
               "W4cMigGeomOut");
_Static_assert(L3T_KV_BF16 == 0 && L3T_KV_INT8 == 1 && L3T_KV_FP8 == 2 && L3_MODE_STEP == 2 && RT_PA_BLOCK == 16 &&
                   RT_KVX_MAX_SEGS == 320 && LLAMA3_MAX_BATCH == 64,
               "MigConsts");

#ifdef ALIEN_ML_HAVE_W4C_LEAVES
extern int64_t w4c_mg_active_pages_sum(const uint8_t *pages, int64_t pages_len, int64_t cnt);
extern int64_t w4c_mg_geom(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t w4c_mg_build_tables(const uint8_t *req, int64_t req_len, const uint8_t *lptrs, int64_t lptrs_len,
                                   uint8_t *out_tbl, int64_t out_tbl_len);
extern int64_t w4c_mg_plan_op(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
#endif

typedef struct {
    const RtLlama3Model *model;
    int max_batch;
    uint32_t active_pages[LLAMA3_MAX_BATCH];
    uint32_t seq_pos[LLAMA3_MAX_BATCH];
    uint32_t last_tok[LLAMA3_MAX_BATCH];
    uint64_t mig_out_count, mig_in_count, pages_reclaimed, total_mig_bytes, total_mig_us, batch_switches;
} RtMigState;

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
static RtMigState *rt_mig_sync_model(RtState *st, const RtLlama3Model *m) {
    RtMigState *mg = rt_mig_state(st, m != NULL);
    if (!mg) return NULL;
    if (!m) {
        memset(mg, 0, sizeof(*mg));
        return mg;
    }
    if (mg->model != m) {
        memset(mg, 0, sizeof(*mg));
        mg->model = m;
        mg->max_batch = m->batch;
    }
    return mg;
}

static int rt_mig_max_seqs(const RtState *st, const RtLlama3Model *m) {
    if (m->spec) return 1;
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    return (mg && mg->model == m && mg->max_batch > 0) ? mg->max_batch : m->batch;
}

static uint64_t rt_mig_active_pages_sum(const RtState *st) {
    const RtMigState *mg = st ? (const RtMigState *)st->mig_state : NULL;
    if (!mg) return 0;
    return (uint64_t)w4c_mg_active_pages_sum((const uint8_t *)mg->active_pages, (int64_t)sizeof(mg->active_pages),
                                             LLAMA3_MAX_BATCH);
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
    if (rc < 0 && errcode && errbuf) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s", msg);
    }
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
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration segment table build failed");
        return false;
    }
    size_t mb = (size_t)nsegs * sizeof(uint64_t);
    if (st->cu.cuMemcpyHtoD_v2(g_kvx.dev_ptrs, tbl, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_offs, tbl + nsegs, mb) != CUDA_SUCCESS ||
        st->cu.cuMemcpyHtoD_v2(g_kvx.dev_lens, tbl + nsegs * 2, mb) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration metadata table upload failed");
        return false;
    }
    *out_spl = (uint32_t)go.spl;
    *out_payload = go.payload_wire_bytes;
    return true;
}

static bool rt_mig_reclaim_pages(RtState *st, const RtLlama3Model *m, int seq, int n_blocks, CUstream stream,
                                 char *errcode, char *errbuf, size_t errsz) {
    W4cMigGeomOut go;
    if (!rt_mig_geom(st, m, seq, n_blocks, m->kv_dtype, &go, errcode, errbuf, errsz)) return false;
    for (int i = 0; i < m->shape.layers; ++i) {
        const RtLlama3Layer *ly = &m->layer[i];
        if (st->cu.cuMemsetD32Async(ly->keys.dev_ptr + go.seq_kv_off, 0u, (size_t)go.kv_words, stream) !=
                CUDA_SUCCESS ||
            st->cu.cuMemsetD32Async(ly->values.dev_ptr + go.seq_kv_off, 0u, (size_t)go.kv_words, stream) !=
                CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "migration KV page scrub failed at layer %d", i);
            return false;
        }
        if (m->kv_dtype != L3T_KV_BF16 && go.sc_words > 0) {
            if (st->cu.cuMemsetD32Async(ly->kscale.dev_ptr + go.seq_sc_off, 0u, (size_t)go.sc_words, stream) !=
                    CUDA_SUCCESS ||
                st->cu.cuMemsetD32Async(ly->vscale.dev_ptr + go.seq_sc_off, 0u, (size_t)go.sc_words, stream) !=
                    CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA");
                snprintf(errbuf, errsz, "migration scale page scrub failed at layer %d", i);
                return false;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(stream) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration page scrub sync failed");
        return false;
    }
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[seq] = 0u;
        mg->seq_pos[seq] = 0u;
        mg->last_tok[seq] = 0u;
        mg->pages_reclaimed += (uint64_t)n_blocks;
    }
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
        if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)pl.v[0]) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "migration token upload failed");
            return false;
        }
        m->step = n_tokens;
        m->ready = true;
        m->have_logits = false;
        m->control_due = false;
        return true;
    }
    int32_t v = (int32_t)last_tok;
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr + pl.v[1], &v, sizeof(v)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration single-slot token upload failed");
        return false;
    }
    return true;
}

static bool rt_mig_send(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                        char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot send while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, src_seq = -1, n_tokens = 0, last_tok = 0, reclaim = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, rt_mig_max_seqs(st, m) - 1, &src_seq) ||
        !rt_xf_int(args[3], 1, m->capacity, &n_tokens) || !rt_xf_int(args[4], 0, m->shape.vocab - 1, &last_tok) ||
        !rt_xf_int(args[6], 0, 1, &reclaim)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_SEND arguments");
        return false;
    }
    bool wire_fp8 = strcmp(args[5], "bulk_fp8") == 0;
    if (!wire_fp8 && strcmp(args[5], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SEND mode must be bulk or bulk_fp8");
        return false;
    }
    W4cReq sreq = {.op = 1, .p = {n_tokens, wire_fp8 ? 1 : 0, m->kv_dtype}};
    W4cPlan spl_p;
    if (rt_mig_plan(&sreq, &spl_p, errcode, errbuf, errsz, "LLAMA3_MIG_SEND bulk_fp8 requires bf16 or fp8 local KV") <
        0)
        return false;
    int wire_kv = (int)spl_p.v[0], n_blocks = (int)spl_p.v[1];
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, src_seq, n_blocks, wire_kv, &spl, &payload_bytes, errcode, errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz))
        return false;
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration send stream fence failed");
        return false;
    }
    uint64_t t0 = rt_llama3_time_us();
    g_kvx.host_hdr = (RtKvXferHdr){RT_KVX_HDR_MAGIC,
                                   (uint32_t)m->shape.layers,
                                   (uint32_t)n_blocks,
                                   (uint32_t)n_tokens,
                                   (uint32_t)last_tok,
                                   (uint32_t)wire_kv,
                                   (uint32_t)(m->shape.kv / m->world),
                                   (uint32_t)m->shape.dh};
    if (st->cu.cuMemcpyHtoDAsync_v2(g_kvx.dev_hdr, &g_kvx.host_hdr, sizeof(g_kvx.host_hdr), g_kvx.kv_stream) !=
        CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration send header HtoD failed");
        return false;
    }
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.dev_hdr, sizeof(g_kvx.host_hdr), ncclUint8, peer,
                                  pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration header ncclSend failed");
        return false;
    }
    if (!rt_kvx_launch_layers(st, m, n_blocks, 0, m->shape.layers, spl, wire_kv, false, g_kvx.stage_buf,
                              g_kvx.kv_stream, errcode, errbuf, errsz))
        return false;
    ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
         g_nccl_p2p.ncclSend((const void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8, peer,
                             pg->nccl_comm, g_kvx.kv_stream) == ncclSuccess &&
         g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration payload ncclSend failed");
        return false;
    }
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_SEND", errcode, errbuf, errsz)) return false;
    uint64_t xfer_us = rt_llama3_time_us() - t0, reclaim_us = 0;
    if (reclaim) {
        uint64_t tr0 = rt_llama3_time_us();
        if (!rt_mig_reclaim_pages(st, m, src_seq, n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz)) return false;
        reclaim_us = rt_llama3_time_us() - tr0;
    }
    uint64_t total_sent = payload_bytes + sizeof(g_kvx.host_hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_sent;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->mig_out_count++;
        mg->total_mig_bytes += total_sent;
        mg->total_mig_us += xfer_us;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %d %d %" PRIu64, xfer_us, reclaim_us, total_sent,
             n_blocks, wire_kv, mg ? mg->pages_reclaimed : UINT64_C(0));
    return true;
}

static bool rt_mig_recv(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                        char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot recv while an async receive is pending");
        return false;
    }
    int pg_id = -1, peer = -1, dst_seq = -1, set_step_mode = 0;
    if (!rt_xf_int(args[0], 0, RT_MAX_DIST_GROUPS - 1, &pg_id) ||
        !rt_xf_int(args[1], 0, RT_DIST_MAX_WORLD - 1, &peer) ||
        !rt_xf_int(args[2], 0, rt_mig_max_seqs(st, m) - 1, &dst_seq) || !rt_xf_int(args[3], 0, 2, &set_step_mode) ||
        strcmp(args[4], "bulk") != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECV arguments");
        return false;
    }
    RtDistGroup *pg = rt_kvx_group(st, pg_id, peer, errcode, errbuf, errsz);
    if (!pg || !rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    uint64_t t0 = rt_llama3_time_us();
    bool ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
              g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.dev_hdr, sizeof(RtKvXferHdr), ncclUint8, peer, pg->nccl_comm,
                                  g_kvx.kv_stream) == ncclSuccess &&
              g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration recv header ncclRecv failed");
        return false;
    }
    RtKvXferHdr hdr = {0};
    if (!rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV(hdr)", errcode, errbuf, errsz)) return false;
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration recv header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;
    uint32_t spl = 0;
    uint64_t payload_bytes = 0;
    if (!rt_mig_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &spl, &payload_bytes, errcode,
                              errbuf, errsz) ||
        !rt_kvx_ensure_stage(st, (size_t)payload_bytes, errcode, errbuf, errsz))
        return false;
    ok = g_nccl_p2p.ncclGroupStart() == ncclSuccess &&
         g_nccl_p2p.ncclRecv((void *)(uintptr_t)g_kvx.stage_buf, (size_t)payload_bytes, ncclUint8, peer, pg->nccl_comm,
                             g_kvx.kv_stream) == ncclSuccess &&
         g_nccl_p2p.ncclGroupEnd() == ncclSuccess;
    if (!ok) {
        rt_nccl_abort_comm(pg);
        strcpy(errcode, "ERR_DIST_NCCL");
        snprintf(errbuf, errsz, "migration payload ncclRecv failed");
        return false;
    }
    if (!rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv, true,
                              g_kvx.stage_buf, g_kvx.kv_stream, errcode, errbuf, errsz) ||
        !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV", errcode, errbuf, errsz) ||
        !rt_mig_apply_slot(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, set_step_mode, errcode, errbuf,
                           errsz))
        return false;
    uint64_t elapsed = rt_llama3_time_us() - t0, total_recv = payload_bytes + sizeof(hdr);
    g_kvx.xfer_count++;
    g_kvx.total_bytes += total_recv;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[dst_seq] = hdr.n_blocks;
        mg->seq_pos[dst_seq] = hdr.n_tokens;
        mg->last_tok[dst_seq] = hdr.first_tok;
        mg->mig_in_count++;
        mg->total_mig_bytes += total_recv;
        mg->total_mig_us += elapsed;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %u %u %u %u", elapsed, total_recv, hdr.n_tokens, hdr.first_tok,
             hdr.wire_kv, hdr.n_blocks);
    return true;
}

static bool rt_mig_recv_commit(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                               char *errbuf, size_t errsz) {
    if (!rt_kvx_check_owner(st, errcode, errbuf, errsz)) return false;
    if (!g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "no pending async KV receive to commit");
        return false;
    }
    int dst_seq = -1, set_step_mode = 0;
    if (!rt_xf_int(args[0], 0, rt_mig_max_seqs(st, m) - 1, &dst_seq) || !rt_xf_int(args[1], 0, 2, &set_step_mode)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECV_COMMIT arguments");
        return false;
    }
    RtDistGroup *pg = rt_dist_get_group(g_kvx.async_pg, errcode, errbuf, errsz);
    g_kvx.async_pending = false;
    if (!pg || !rt_kvx_wait_stream(st, pg, g_kvx.kv_stream, "LLAMA3_MIG_RECV_COMMIT", errcode, errbuf, errsz))
        return false;
    RtKvXferHdr hdr = {0};
    if (st->cu.cuMemcpyDtoH_v2(&hdr, g_kvx.dev_hdr, sizeof(hdr)) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration async commit header DtoH failed");
        return false;
    }
    if (!rt_kvx_check_hdr(m, &hdr, false, errcode, errbuf, errsz)) return false;
    if ((int)hdr.n_blocks != g_kvx.async_nblocks || (int)hdr.wire_kv != g_kvx.async_wire_kv) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration async commit header differs from posted");
        return false;
    }
    uint64_t u0 = rt_llama3_time_us(), payload_bytes = 0;
    uint32_t spl = 0;
    if (!rt_mig_upload_tables(st, m, dst_seq, (int)hdr.n_blocks, (int)hdr.wire_kv, &spl, &payload_bytes, errcode,
                              errbuf, errsz) ||
        !rt_kvx_launch_layers(st, m, (int)hdr.n_blocks, 0, m->shape.layers, spl, (int)hdr.wire_kv, true,
                              g_kvx.stage_buf, st->cu.stream, errcode, errbuf, errsz))
        return false;
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration async commit unpack sync failed");
        return false;
    }
    uint64_t unpack_us = rt_llama3_time_us() - u0;
    if (!rt_mig_apply_slot(st, m, dst_seq, (int)hdr.n_tokens, (int)hdr.first_tok, set_step_mode, errcode, errbuf,
                           errsz))
        return false;
    uint64_t total_us = rt_llama3_time_us() - g_kvx.async_start_us;
    g_kvx.xfer_count++;
    g_kvx.total_bytes += g_kvx.async_bytes;
    RtMigState *mg = rt_mig_state(st, false);
    if (mg) {
        mg->active_pages[dst_seq] = hdr.n_blocks;
        mg->seq_pos[dst_seq] = hdr.n_tokens;
        mg->last_tok[dst_seq] = hdr.first_tok;
        mg->mig_in_count++;
        mg->total_mig_bytes += g_kvx.async_bytes;
        mg->total_mig_us += unpack_us;
    }
    snprintf(reply, rsz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %u %u %u", total_us, unpack_us, g_kvx.async_bytes,
             hdr.n_tokens, hdr.first_tok, hdr.wire_kv);
    return true;
}

static bool rt_mig_set_batch(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                             char *errbuf, size_t errsz) {
    RtDistGroup *pg = rt_dist_get_group(m->pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || pg->rank != m->rank || m->world < 1 || pg->world_size != m->world) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "Llama-3 process group mismatch in LLAMA3_MIG_SET_BATCH");
        return false;
    }
    RtMigState *mg = rt_mig_state(st, false);
    int max_b = (mg && mg->max_batch > 0) ? mg->max_batch : m->batch, new_batch = 0;
    char lc[64] = {0}, lb[256] = {0};
    W4cPlan bpl;
    if (!rt_xf_int(args[0], 1, max_b, &new_batch)) {
        strcpy(lc, "ERR_INVALID_ARG");
        snprintf(lb, sizeof(lb), "LLAMA3_MIG_SET_BATCH new_batch must be in 1..%d", max_b);
    } else {
        W4cReq breq = {.op = 2,
                       .p = {m->spec ? 1 : 0, m->mode, g_kvx.async_pending ? 1 : 0, new_batch, max_b, m->shape.dim,
                             m->shape.kv, m->shape.dh, m->world}};
        (void)rt_mig_plan(&breq, &bpl, lc, lb, sizeof(lb),
                          "LLAMA3_MIG_SET_BATCH requires non-spec step mode and idle kv_stream");
    }
    DistPreflight pf = {m->pg_id,
                        lc[0] ? -1 : RT_MIG_OP_SET_BATCH,
                        (int64_t)m->next_run,
                        (int64_t)(m->input_signature & INT64_MAX),
                        new_batch,
                        max_b};
    bool pre =
        (lc[0] && !rt_llama3_reject_together()) || dist_nccl_preflight(st, pg, &pf, true, NULL, errcode, errbuf, errsz);
    if (lc[0]) {
        strcpy(errcode, lc);
        snprintf(errbuf, errsz, "%s", lb);
        return false;
    }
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
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_BATCH stream sync failed");
        return false;
    }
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
    m->q.numel = (int64_t)bpl.v[0];
    m->attention.numel = (int64_t)bpl.v[0];
    m->k.numel = (int64_t)bpl.v[1];
    m->v.numel = (int64_t)bpl.v[1];
    RtLlama3Call c = {st, errcode, errbuf, errsz};
    if (!rt_llama3_capture_step(c, m)) {
        m->ready = false;
        return false;
    }
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)new_batch * sizeof(int32_t)) !=
        CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_BATCH token upload failed");
        return false;
    }
    m->have_logits = false;
    if (mg) mg->batch_switches++;
    snprintf(reply, rsz, "%" PRIu64 " %d %d", rt_llama3_time_us() - t0, m->batch, m->pa_pb);
    return true;
}

static bool rt_mig_set_step(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                            char *errbuf, size_t errsz) {
    int step = 0;
    if (m->spec || !rt_xf_int(args[0], 0, m->capacity - 1, &step)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_SET_STEP argument");
        return false;
    }
    if (st->cu.cuMemcpyHtoD_v2(m->tokens.dev_ptr, m->input_tokens, (size_t)m->batch * sizeof(int32_t)) !=
        CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "LLAMA3_MIG_SET_STEP token upload failed");
        return false;
    }
    m->step = step;
    m->ready = true;
    m->have_logits = false;
    m->control_due = false;
    snprintf(reply, rsz, "%d %d", m->step, m->batch);
    return true;
}

static bool rt_mig_reclaim(RtState *st, RtLlama3Model *m, char **args, char *reply, size_t rsz, char *errcode,
                           char *errbuf, size_t errsz) {
    if (g_kvx.async_pending) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "migration cannot reclaim while an async receive is pending");
        return false;
    }
    int seq = -1, n_tokens = 0;
    if (!rt_xf_int(args[0], 0, rt_mig_max_seqs(st, m) - 1, &seq) || !rt_xf_int(args[1], 1, m->capacity, &n_tokens)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "invalid LLAMA3_MIG_RECLAIM arguments");
        return false;
    }
    W4cReq rreq = {.op = 3, .p = {n_tokens}};
    W4cPlan rpl;
    if (rt_mig_plan(&rreq, &rpl, errcode, errbuf, errsz, "invalid LLAMA3_MIG_RECLAIM n_tokens") < 0) return false;
    if (!rt_kvx_ensure_init(st, errcode, errbuf, errsz)) return false;
    if (st->cu.cuEventRecord(g_kvx.layer_ev[0], st->cu.stream) != CUDA_SUCCESS ||
        g_kvx.cuStreamWaitEvent(g_kvx.kv_stream, g_kvx.layer_ev[0], 0) != CUDA_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "migration reclaim stream fence failed");
        return false;
    }
    int n_blocks = (int)rpl.v[0];
    uint64_t t0 = rt_llama3_time_us();
    if (!rt_mig_reclaim_pages(st, m, seq, n_blocks, g_kvx.kv_stream, errcode, errbuf, errsz)) return false;
    RtMigState *mg = rt_mig_state(st, false);
    snprintf(reply, rsz, "%" PRIu64 " %d %" PRIu64 " %" PRIu64, rt_llama3_time_us() - t0, n_blocks,
             mg ? mg->pages_reclaimed : UINT64_C(0), rt_mig_active_pages_sum(st));
    return true;
}
#endif

static int rt_mig_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *reply, size_t rsz,
                               char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "LLAMA3_CLOSE") == 0 && ntoks == 3 && !st->cu.is_capturing) {
        rt_mig_cleanup(st);
        return 0;
    }
    if (strncmp(verb, "LLAMA3_MIG_", 11) != 0) return 0;
#ifndef ALIEN_ML_HAVE_W4C_LEAVES
    (void)toks;
    (void)reply;
    (void)rsz;
    strcpy(errcode, "ERR_NO_CUDA");
    snprintf(errbuf, errsz, "cluster_migrate requires -DALIEN_ML_HAVE_W4C_LEAVES + rt_w4c_mig_recsysv2_leaves.o");
    return -1;
#else
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_* verbs are not allowed during CUDA Graph capture");
        return -1;
    }
    char **args = toks + 3;
    int argc = ntoks - 3;
    RtLlama3Model *m = st->llama3_model;
    if (strcmp(verb, "LLAMA3_MIG_INFO") == 0 && argc == 0) {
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
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LLAMA3_MIG_* requires an active Llama-3 model");
        return -1;
    }
    if (!rt_mig_sync_model(st, m)) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "LLAMA3_MIG state allocation failed");
        return -1;
    }
    if (strcmp(verb, "LLAMA3_MIG_SEND") == 0 && argc == 7)
        return rt_mig_send(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECV") == 0 && argc == 5)
        return rt_mig_recv(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECV_COMMIT") == 0 && argc == 2)
        return rt_mig_recv_commit(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_SET_BATCH") == 0 && argc == 1)
        return rt_mig_set_batch(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_SET_STEP") == 0 && argc == 1)
        return rt_mig_set_step(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    if (strcmp(verb, "LLAMA3_MIG_RECLAIM") == 0 && argc == 2)
        return rt_mig_reclaim(st, m, args, reply, rsz, errcode, errbuf, errsz) ? 1 : -1;
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "invalid LLAMA3_MIG_* verb or argument count");
    return -1;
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
