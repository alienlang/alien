#ifndef ALIEN_ML_RT_CUDA_RECSYS_H
#define ALIEN_ML_RT_CUDA_RECSYS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 Fused GPU RecSys & Optimizer Kernels (sm_80 / sm_90, 0 spills)
 *
 * All kernels are 100% stream-ordered and CUDA-Graph-capturable:
 *   1. TBE_FWD: Table-Batched EmbeddingBag Forward (T tables x B bags in 1 launch)
 *   2. TBE_BWD_ADAGRAD: sparse active-row dedup, CSR-ordered gradient sums,
 *      and RowWiseAdagrad updates without a [V, D] dense gradient buffer
 *   3. DLRM_INTERACT_FWD / BWD: Fused upper-triangular dot interaction (zero [B, F, F])
 *   4. BIAS_RELU_FWD / RELU_BIAS_BWD: Fused MLP bias+ReLU forward and grad+dbias reduce
 *   5. BCE_FWD_BWD / HINGE_FWD_BWD: Fused weighted BCEWithLogits + within-session hinge
 *   6. ADAM_ADVANCE / ADAM_STEP: Fused in-place Adam / AdamW (CUDA-Graph-safe!)
 *   7. SLICE_2D_TO_3D / SLICE_3D_TO_2D: Dense embedding insert/extract into [B, F, D]
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_recsys_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_recsys*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_recsys_ptx.h"
#endif

static bool rt_cuda_ensure_recsys_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.recsys_mod) return true;
    if (!st->is_cuda || !st->cu.loaded) {
        if (errcode) strcpy(errcode, "ERR_NO_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA not initialized");
        return false;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errcode) strcpy(errcode, "ERR_NO_CUDA");
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "recsys: built without generated PTX overlay");
    return false;
#else
    CUmodule mod = NULL;
    const size_t scalar_len = sizeof(RT_CUDA_RECSYS_PTX) - 1;
    size_t preamble_len = 0;
    int nl_seen = 0;
    while (preamble_len + 1 < sizeof(RT_CUDA_TBE_D64_PTX) && nl_seen < 3) {
        if (RT_CUDA_TBE_D64_PTX[preamble_len++] == '\n') nl_seen++;
    }
    const size_t vec_len = sizeof(RT_CUDA_TBE_D64_PTX) - preamble_len;
    char *ptx = malloc(scalar_len + vec_len);
    if (!ptx) {
        if (errcode) strcpy(errcode, "ERR_OOM");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cannot assemble RecSys PTX module");
        return false;
    }
    memcpy(ptx, RT_CUDA_RECSYS_PTX, scalar_len);
    memcpy(ptx + scalar_len, RT_CUDA_TBE_D64_PTX + preamble_len, vec_len);
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, ptx, 0, NULL, NULL);
    free(ptx);
    if (r != CUDA_SUCCESS || !mod) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(recsys) failed: %d", r);
        return false;
    }
    bool ok = true;
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_fwd,          mod, "alien_tbe_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_fwd_d64, mod, "alien_tbe_fwd_f32_d64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_ht_clear,     mod, "alien_tbe_ht_clear") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_insert, mod, "alien_tbe_dedup_insert") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_lookup, mod, "alien_tbe_dedup_lookup") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_zero_grads,   mod, "alien_tbe_bwd_zero_grads") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_bwd_accum,    mod, "alien_tbe_bwd_accum") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_insert_det, mod, "alien_tbe_dedup_insert_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_dedup_link_det,   mod, "alien_tbe_dedup_link_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_bwd_accum_det,    mod, "alien_tbe_bwd_accum_det") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_adagrad_apply,mod, "alien_tbe_rowwise_adagrad_apply") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_zero_grads_d64, mod, "alien_tbe_bwd_zero_grads_d64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_tbe_adagrad_d64, mod, "alien_tbe_rowwise_adagrad_d64") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_interact_fwd,     mod, "alien_dlrm_interact_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_interact_bwd,     mod, "alien_dlrm_interact_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bias_relu_fwd,    mod, "alien_bias_relu_fwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_relu_bias_bwd,    mod, "alien_relu_bias_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_bce_fwd_bwd,      mod, "alien_bce_logits_fwd_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_hinge_fwd_bwd,    mod, "alien_pairwise_hinge_fwd_bwd_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_adam_advance,     mod, "alien_adam_step_advance") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_adam_step,        mod, "alien_adam_step_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_2d_to_3d,    mod, "alien_copy_2d_to_3d_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_3d_to_2d,    mod, "alien_copy_3d_to_2d_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_copy_2d_slice,    mod, "alien_copy_2d_slice_f32") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&st->cu.fn_fill_u64,         mod, "alien_fill_u64") == CUDA_SUCCESS);
    if (!ok) {
        st->cu.cuModuleUnload(mod);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(recsys) failed");
        return false;
    }
    st->cu.recsys_mod = mod;
    return true;
#endif
}

static unsigned int rt_next_pow2_u32(unsigned int x) {
    unsigned int p = 32u;
    while (p < x && p < 256u) p <<= 1u;
    return p;
}

/* Overflow-checked a*b*c for non-negative operands; -1 on overflow or negative input. */
static int64_t rt_rs_mul3(int64_t a, int64_t b, int64_t c) {
    int64_t t = 0;
    if (a < 0 || b < 0 || c < 0 || __builtin_mul_overflow(a, b, &t) || __builtin_mul_overflow(t, c, &t)) return -1;
    return t;
}

/* A RecSys operand must be a live CUDA slot of the kernel's dtype holding at least `need`
 * elements: the PTX kernels index raw device pointers with caller-supplied dims, so an
 * undersized or mistyped slot would read or write past its allocation on the GPU. */
static bool rt_rs_slot_ok(const RtSlot *s, RtDtype dt, int64_t need, const char *op, const char *what,
                          char *errcode, char *errbuf, size_t errsz) {
    if (s && s->is_cuda && s->dtype == dt && need >= 0 && s->numel >= need &&
        (!need || (s->dev_ptr && (uint64_t)need <= s->nbytes / rt_dtype_size(dt)))) return true;
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s: operand %s must be a CUDA %s slot with >= %lld elements",
             op, what, dt == DT_F32 ? "f32" : (dt == DT_I32 ? "i32" : "i64"), (long long)need);
    return false;
}

static bool rt_rs_fail(const char *msg, char *errcode, char *errbuf, size_t errsz) {
    strcpy(errcode, "ERR_INVALID_ARG");
    snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static bool rt_recsys_distinct(RtSlot *const *slots, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        for (size_t j = 0; j < i; ++j) {
            if (slots[i] == slots[j] || slots[i]->dev_ptr == slots[j]->dev_ptr) return false;
        }
    }
    return true;
}

/* Shared TBE operand checks; yields the total table rows and the indices capacity the
 * kernels clamp bag offsets and per-table index ranges against. */
static bool rt_rs_tbe_check(const char *op, RtSlot *tables, RtSlot *row_offs, RtSlot *indices,
                            RtSlot *offsets, RtSlot *out, int32_t B, int32_t T, int32_t D, int32_t d_max,
                            int32_t out_F, int32_t out_f_off, uint64_t *total_rows, int32_t *nnz_cap,
                            char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || T <= 0 || T > 65535 || D <= 0 || D > d_max || out_F <= 0 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: bad dims (need B>0, 0<T<=65535, 0<D<=%d, 0<=out_f_off, out_f_off+T<=out_F)", op, d_max);
        return false;
    }
    int64_t bags = (int64_t)B * (int64_t)T;
    if (!rt_rs_slot_ok(tables, DT_F32, D, op, "tables", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(row_offs, DT_I64, T, op, "row_offs", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(indices, DT_I32, 0, op, "indices", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(offsets, DT_I32, bags + 1, op, "offsets", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, out_F, D), op, "out/dout", errcode, errbuf, errsz)) {
        return false;
    }
    if (tables->numel % D) return rt_rs_fail("TBE: partial table row", errcode, errbuf, errsz);
    if (indices->numel > (int64_t)INT32_MAX) return rt_rs_fail("TBE: indices must have <= 2^31-1 elements", errcode, errbuf, errsz);
    if (!rt_rs_slot_ok(tables, DT_F32, tables->numel, op, "tables", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(indices, DT_I32, indices->numel, op, "indices", errcode, errbuf, errsz)) return false;
    *total_rows = (uint64_t)(tables->numel / D);
    *nnz_cap = (int32_t)indices->numel;
    return true;
}

static bool rt_recsys_tbe_fwd(RtState *st, RtSlot *tables, RtSlot *row_offs,
                              RtSlot *indices, RtSlot *offsets, RtSlot *out,
                              int32_t B, int32_t T, int32_t D, int32_t out_F,
                              int32_t out_f_off, int32_t mode_mean,
                              char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs_tbe_check("TBE_FWD", tables, row_offs, indices, offsets, out, B, T, D, 1024,
                         out_F, out_f_off, &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* After the operand checks, so two stale handles report the operand instead of an alias. */
    RtSlot *fwd_slots[] = { tables, out };
    if (!rt_recsys_distinct(fwd_slots, sizeof(fwd_slots) / sizeof(*fwd_slots))) {
        return rt_rs_fail("TBE_FWD: output aliases tables", errcode, errbuf, errsz);
    }
    CUdeviceptr p0 = tables->dev_ptr, p1 = row_offs->dev_ptr, p2 = indices->dev_ptr,
                p3 = offsets->dev_ptr, p4 = out->dev_ptr;
    if (((p0 | p2 | p3 | p4) & 3u) || (p1 & 7u)) {
        return rt_rs_fail("TBE_FWD: operands must be naturally aligned", errcode, errbuf, errsz);
    }
    void *params[13] = { &p0, &p1, &p2, &p3, &p4, &B, &T, &D, &out_F, &out_f_off, &mode_mean,
                         &total_rows, &nnz_cap };
    /* rt_rs_tbe_check bounded out_f_off + T by out_F. Both offsets are in
     * whole features, so at D=64 even an odd feature index preserves alignment. */
    const bool vector = D == 64 && B >= 8 && ((p0 | p4) & 15u) == 0;
    const unsigned int batch = (unsigned int)B;
    CUresult r = st->cu.cuLaunchKernel(vector ? st->cu.fn_tbe_fwd_d64 : st->cu.fn_tbe_fwd,
                                      vector ? (batch + 7u) / 8u : batch, (unsigned int)T, 1u,
                                      vector ? 128u : (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "TBE_FWD launch failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_tbe_bwd_adagrad(RtState *st, RtSlot *tables, RtSlot *row_acc,
                                      RtSlot *row_offs, RtSlot *indices, RtSlot *offsets,
                                      RtSlot *dout,
                                      RtSlot *ht_keys, RtSlot *ht_slots,
                                      RtSlot *active_rows, RtSlot *active_cnt,
                                      RtSlot *nnz_slot, RtSlot *active_grads,
                                      int32_t B, int32_t T, int32_t D,
                                      int32_t out_F, int32_t out_f_off, int32_t mode_mean,
                                      int32_t ht_cap, int32_t max_active,
                                      float lr, float eps,
                                      char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "TBE_BWD_ADAGRAD";
    uint64_t total_rows = 0;
    int32_t nnz_cap = 0;
    if (!rt_rs_tbe_check(op, tables, row_offs, indices, offsets, dout, B, T, D, 256,
                         out_F, out_f_off, &total_rows, &nnz_cap, errcode, errbuf, errsz)) {
        return false;
    }
    /* Deterministic CSR reverse lookup still stores bag ordinals in s32. */
    if (st->deterministic && (int64_t)B * T >= INT32_MAX) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: deterministic B*T must be < 2^31-1", errcode, errbuf, errsz);
    }
    /* Hash keys and active rows are 32-bit global row ids. */
    if (total_rows > (uint64_t)INT32_MAX) return rt_rs_fail("TBE_BWD_ADAGRAD: total table rows must be <= 2^31-1", errcode, errbuf, errsz);
    /* Unique active rows are bounded by min(nnz, total_rows). The open-addressing insert only
     * terminates while an empty bucket remains, and every active row needs an active_rows /
     * active_grads slot, so both capacities must cover that bound (else GPU hang / OOB write). */
    int64_t uniq = indices->numel < (int64_t)total_rows ? indices->numel : (int64_t)total_rows;
    if (ht_cap < 2 || (ht_cap & (ht_cap - 1)) != 0 || (int64_t)ht_cap <= uniq || max_active <= 0 || (int64_t)max_active < uniq) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "%s: need power-of-2 ht_cap > %lld and max_active >= %lld (min(nnz, total_rows))",
                 op, (long long)uniq, (long long)uniq);
        return false;
    }
    if (!rt_rs_slot_ok(row_acc, DT_F32, (int64_t)total_rows, op, "row_acc", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(ht_keys, DT_I32, ht_cap, op, "ht_keys", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(ht_slots, DT_I32, ht_cap, op, "ht_slots", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_rows, DT_I32, max_active, op, "active_rows", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_cnt, DT_I32, 1, op, "active_cnt", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(nnz_slot, DT_I32, indices->numel, op, "nnz_slot", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(active_grads, DT_F32, rt_rs_mul3(max_active, D, 1), op, "active_grads", errcode, errbuf, errsz)) {
        return false;
    }
    /* #168 also required finite coefficients (its parser rejected inf and nan; the current one
     * accepts both, and 1e39 rounds to inf): an infinite lr turns every touched row into inf/NaN. */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !isfinite(lr) || !isfinite(eps)) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: need finite lr >= 0 and eps > 0", errcode, errbuf, errsz);
    }
    /* Hash/work buffers and input/output tensors have distinct roles across the five kernels. */
    RtSlot *slots[] = { tables, row_acc, row_offs, indices, offsets, dout, ht_keys, ht_slots,
                        active_rows, active_cnt, nnz_slot, active_grads };
    if (!rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_rs_fail("TBE_BWD_ADAGRAD scratch or operand slots must be distinct", errcode, errbuf, errsz);
    }
    int32_t mask = ht_cap - 1;
    CUdeviceptr pt = tables->dev_ptr, pa = row_acc->dev_ptr, pro = row_offs->dev_ptr,
                pi = indices->dev_ptr, po = offsets->dev_ptr, pdo = dout->dev_ptr,
                phk = ht_keys->dev_ptr, phs = ht_slots->dev_ptr, par = active_rows->dev_ptr,
                pac = active_cnt->dev_ptr, pns = nnz_slot->dev_ptr, pag = active_grads->dev_ptr;
    if (((pt | pa | pi | po | pdo | phk | phs | par | pac | pns | pag) & 3u) || (pro & 7u)) {
        return rt_rs_fail("TBE_BWD_ADAGRAD: operands must be naturally aligned", errcode, errbuf, errsz);
    }
    unsigned int bag_blocks = rt_cuda_grid_1d((uint64_t)B * (uint64_t)T, 128u);
    CUresult r;
    /* 1. Clear hash table + active_cnt */
    {
        void *p[4] = { &phk, &phs, &pac, &ht_cap };
        unsigned int gx = rt_cuda_grid_1d((uint64_t)ht_cap, 256u);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_ht_clear, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* Default: S8 fast path (slot lookup + atomic red.add accumulation). Deterministic mode
     * (ALIEN_ML_DETERMINISTIC=1 / SET_DETERMINISTIC 1): S16 linked occurrence lists summed per
     * active row in fixed CSR order, so CUDA Graph replays are bitwise identical. */
    const bool det = st->deterministic;
    const unsigned int active = (unsigned int)max_active;
    const bool vec_zero = D == 64 && active >= 8 && (pag & 15u) == 0;
    const bool vec_apply = vec_zero && (pt & 15u) == 0;
    const unsigned int vec_grid = (active + 7u) / 8u;
    /* 2. Pass 1: CAS-insert unique active global rows (deadlock-free, invalid indices skipped) */
    {
        /* Device-side caps (S7 follow-up): probe count <= ht_cap and active slot < max_active keep
         * malformed or overlapping offsets from hanging the probe or writing past active_rows. */
        void *p[13] = { &pro, &pi, &po, &phk, &phs, &par, &pac, &B, &T, &mask, &total_rows, &nnz_cap, &max_active };
        r = st->cu.cuLaunchKernel(det ? st->cu.fn_tbe_dedup_insert_det : st->cu.fn_tbe_dedup_insert,
                                  bag_blocks, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 3. Pass 2: the fast path looks up nnz_slot[k] (-1 for invalid indices); the deterministic
     * path links occurrence k into its row list (ht_slots = list heads, nnz_slot = next links),
     * claiming each k once from the -2 "unclaimed" state so overlapping bags cannot form cycles. */
    if (det && indices->numel > 0) {
        r = st->cu.cuMemsetD32Async(pns, 0xFFFFFFFEu, (size_t)indices->numel, st->cu.stream);
        if (r != CUDA_SUCCESS) goto fail;
    }
    {
        void *p[11] = { &pro, &pi, &po, &phk, &phs, &pns, &B, &T, &mask, &total_rows, &nnz_cap };
        r = st->cu.cuLaunchKernel(det ? st->cu.fn_tbe_dedup_link_det : st->cu.fn_tbe_dedup_lookup,
                                  bag_blocks, 1u, 1u, 128u, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    if (det) {
        /* 4. Sum each active row in fixed CSR order (writes every active_grads row in full). */
        void *p[16] = { &pdo, &po, &pns, &pag, &phk, &phs, &par, &pac,
                        &B, &T, &D, &out_F, &out_f_off, &mode_mean, &mask, &nnz_cap };
        unsigned int bx = rt_next_pow2_u32((unsigned int)D);
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_bwd_accum_det, (unsigned int)max_active, 1u, 1u,
                                  bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    } else {
        /* 4a. Zero active_grads[0..active_cnt * D) */
        void *pz[3] = { &pag, &pac, vec_zero ? &max_active : &D };
        CUfunction zero = vec_zero ? st->cu.fn_tbe_zero_grads_d64 : st->cu.fn_tbe_zero_grads;
        r = st->cu.cuLaunchKernel(zero, vec_zero ? vec_grid : active, 1u, 1u,
                                  vec_zero ? 128u : (unsigned int)D, 1u, 1u, 0, st->cu.stream, pz, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
        /* 4b. Accumulate bag grads into active_grads */
        void *p[11] = { &pdo, &po, &pns, &pag, &B, &T, &D, &out_F, &out_f_off, &mode_mean, &nnz_cap };
        r = st->cu.cuLaunchKernel(st->cu.fn_tbe_bwd_accum, (unsigned int)B, (unsigned int)T, 1u,
                                  (unsigned int)D, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    /* 5. Sparse active-row-only RowWiseAdagrad update */
    {
        void *p[8] = { &pt, &pa, &par, &pag, &pac, vec_apply ? &max_active : &D, &lr, &eps };
        CUfunction apply = vec_apply ? st->cu.fn_tbe_adagrad_d64 : st->cu.fn_tbe_adagrad_apply;
        unsigned int bx = vec_apply ? 128u : rt_next_pow2_u32((unsigned int)D);
        r = st->cu.cuLaunchKernel(apply, vec_apply ? vec_grid : active, 1u, 1u,
                                  bx, 1u, 1u, 0, st->cu.stream, p, NULL);
        if (r != CUDA_SUCCESS) goto fail;
        st->cuda_launches++;
    }
    return true;
fail:
    strcpy(errcode, "ERR_CUDA");
    snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD launch failed: %d", r);
    return false;
}

static bool rt_recsys_interact_fwd(RtState *st, RtSlot *all_f, RtSlot *pair_i, RtSlot *pair_j, RtSlot *out,
                                   int32_t B, int32_t F, int32_t D, int32_t P,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_FWD";
    if (B <= 0 || F <= 0 || D <= 0 || P < 0 || out == all_f) {
        return rt_rs_fail("bad DLRM_INTERACT_FWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(all_f, DT_F32, rt_rs_mul3(B, F, D), op, "all_f", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(pair_i, DT_I32, P, op, "pair_i", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(pair_j, DT_I32, P, op, "pair_j", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, (int64_t)D + P, 1), op, "out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = all_f->dev_ptr, p1 = pair_i->dev_ptr, p2 = pair_j->dev_ptr, p3 = out->dev_ptr;
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_interact_fwd, (unsigned int)B, 1u, 1u,
                                       256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_FWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_interact_bwd(RtState *st, RtSlot *all_f, RtSlot *dout, RtSlot *d_all_f,
                                   int32_t B, int32_t F, int32_t D, int32_t P,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "DLRM_INTERACT_BWD";
    /* The backward kernel addresses dout with the full upper-triangular pair layout. */
    if (B <= 0 || F <= 0 || F > 65535 || D <= 0 || D > 1024 ||
        (int64_t)P < (int64_t)F * (F - 1) / 2 || d_all_f == all_f || d_all_f == dout) {
        return rt_rs_fail("bad DLRM_INTERACT_BWD args (need P >= F*(F-1)/2, D <= 1024)", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(all_f, DT_F32, rt_rs_mul3(B, F, D), op, "all_f", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dout, DT_F32, rt_rs_mul3(B, (int64_t)D + P, 1), op, "dout", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(d_all_f, DT_F32, rt_rs_mul3(B, F, D), op, "d_all_f", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = all_f->dev_ptr, p1 = dout->dev_ptr, p2 = d_all_f->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &B, &F, &D, &P };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_interact_bwd, (unsigned int)B, (unsigned int)F, 1u,
                                       (unsigned int)D, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "DLRM_INTERACT_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_bias_relu_fwd(RtState *st, RtSlot *x, RtSlot *bias, RtSlot *out,
                                    int32_t B, int32_t C, int32_t do_relu,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BIAS_RELU_FWD";
    if (B <= 0 || C <= 0 || (B > 1 && out == bias)) return rt_rs_fail("bad BIAS_RELU_FWD args", errcode, errbuf, errsz);
    if (!rt_rs_slot_ok(x, DT_F32, rt_rs_mul3(B, C, 1), op, "x", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(bias, DT_F32, C, op, "bias", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(out, DT_F32, rt_rs_mul3(B, C, 1), op, "out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = x->dev_ptr, p1 = bias->dev_ptr, p2 = out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &B, &C, &do_relu };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)B * (uint64_t)C, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bias_relu_fwd, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BIAS_RELU_FWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_relu_bias_bwd(RtState *st, RtSlot *y, RtSlot *dy, RtSlot *dx, RtSlot *dbias,
                                    int32_t B, int32_t C, int32_t do_relu,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "RELU_BIAS_BWD";
    if (B <= 0 || C <= 0 || dbias == dy || dbias == dx || (do_relu && dbias == y)) {
        return rt_rs_fail("bad RELU_BIAS_BWD args", errcode, errbuf, errsz);
    }
    int64_t bc = rt_rs_mul3(B, C, 1);
    if (!rt_rs_slot_ok(y, DT_F32, do_relu ? bc : 0, op, "y", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dy, DT_F32, bc, op, "dy", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dx, DT_F32, bc, op, "dx", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dbias, DT_F32, C, op, "dbias", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = y->dev_ptr, p1 = dy->dev_ptr, p2 = dx->dev_ptr, p3 = dbias->dev_ptr;
    unsigned int gx = rt_cuda_grid_1d((uint64_t)C, 32u);
    unsigned int gy = 1u;
    int32_t use_atomic = 0;
    /* The grid.y batch split accumulates dbias with atomics; deterministic mode keeps one
     * block row per column tile so the reduction order is fixed. */
    if (B > 64 && !st->deterministic) {
        gy = rt_cuda_grid_1d((uint64_t)B, 64u);
        if (gy > 16u) gy = 16u;
        if (gy > 1u) {
            if (st->cu.cuMemsetD32Async(dbias->dev_ptr, 0, (size_t)C, st->cu.stream) != CUDA_SUCCESS) {
                strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD zero dbias failed"); return false;
            }
            use_atomic = 1;
        }
    }
    void *params[8] = { &p0, &p1, &p2, &p3, &B, &C, &do_relu, &use_atomic };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_relu_bias_bwd, gx, gy, 1u,
                                       32u, 8u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "RELU_BIAS_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static unsigned int rt_recsys_loss_block_size(int32_t batch) {
    if (batch > 512) return 1024u;
    if (batch > 256) return 512u;
    return rt_next_pow2_u32((unsigned int)batch);
}

static bool rt_recsys_bce_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels,
                                  RtSlot *dlogits, RtSlot *loss_out,
                                  int32_t B, float pos_weight,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "BCE_FWD_BWD";
    /* A non-finite weight turns every label-0 term into inf * 0 = NaN (#168 rejected it). */
    if (B <= 0 || !(pos_weight >= 0.0f) || !isfinite(pos_weight) ||
        loss_out == logits || loss_out == labels || loss_out == dlogits) {
        return rt_rs_fail("bad BCE_FWD_BWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(logits, DT_F32, B, op, "logits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(labels, DT_F32, B, op, "labels", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dlogits, DT_F32, B, op, "dlogits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(loss_out, DT_F32, 1, op, "loss_out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = dlogits->dev_ptr, p3 = loss_out->dev_ptr;
    void *params[6] = { &p0, &p1, &p2, &p3, &B, &pos_weight };
    unsigned int bx = rt_recsys_loss_block_size(B);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_bce_fwd_bwd, 1u, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "BCE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_hinge_fwd_bwd(RtState *st, RtSlot *logits, RtSlot *labels, RtSlot *sess_ids,
                                    RtSlot *dlogits, RtSlot *loss_out,
                                    int32_t B, float inv_pairs,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "HINGE_FWD_BWD";
    /* Each sample scans logits and labels for its partners while updating dlogits. */
    if (B <= 0 || !(inv_pairs >= 0.0f) || loss_out == logits || loss_out == labels ||
        loss_out == dlogits || dlogits == logits || dlogits == labels) {
        return rt_rs_fail("bad HINGE_FWD_BWD args", errcode, errbuf, errsz);
    }
    if (!rt_rs_slot_ok(logits, DT_F32, B, op, "logits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(labels, DT_F32, B, op, "labels", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(sess_ids, DT_I32, B, op, "sess_ids", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dlogits, DT_F32, B, op, "dlogits", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(loss_out, DT_F32, 1, op, "loss_out", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = logits->dev_ptr, p1 = labels->dev_ptr, p2 = sess_ids->dev_ptr,
                p3 = dlogits->dev_ptr, p4 = loss_out->dev_ptr;
    void *params[7] = { &p0, &p1, &p2, &p3, &p4, &B, &inv_pairs };
    unsigned int bx = rt_recsys_loss_block_size(B);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_hinge_fwd_bwd, 1u, 1u, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "HINGE_FWD_BWD failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_adam_advance(RtState *st, RtSlot *step_buf, float beta1, float beta2,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    if (!rt_rs_slot_ok(step_buf, DT_F32, 4, "ADAM_ADVANCE", "step_buf", errcode, errbuf, errsz)) return false;
    if (!(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad ADAM_ADVANCE args"); return false;
    }
    CUdeviceptr p0 = step_buf->dev_ptr;
    void *params[3] = { &p0, &beta1, &beta2 };
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_adam_advance, 1u, 1u, 1u, 1u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_ADVANCE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_adam_step(RtState *st, RtSlot *param, RtSlot *grad, RtSlot *m, RtSlot *v,
                                RtSlot *step_buf, float lr, float beta1, float beta2,
                                float eps, float wd, int32_t coupled,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "ADAM_STEP";
    if (!param || !rt_rs_slot_ok(param, DT_F32, param->numel, op, "param", errcode, errbuf, errsz)) return false;
    if (!rt_rs_slot_ok(grad, DT_F32, param->numel, op, "grad", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(m, DT_F32, param->numel, op, "m", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(v, DT_F32, param->numel, op, "v", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(step_buf, DT_F32, 4, op, "step_buf", errcode, errbuf, errsz)) {
        return false;
    }
    /* Check scalar args and aliases only after operand validation so a bad step_buf retains its diagnostic.
     * As in #168, the coefficients must be finite and grad, m and v must have exactly param's numel. */
    if (!(lr >= 0.0f) || !(eps > 0.0f) || !(wd >= 0.0f) || !isfinite(lr) || !isfinite(eps) || !isfinite(wd) ||
        !(beta1 >= 0.0f && beta1 < 1.0f && beta2 >= 0.0f && beta2 < 1.0f)) {
        return rt_rs_fail("bad ADAM_STEP args", errcode, errbuf, errsz);
    }
    if (grad->numel != param->numel || m->numel != param->numel || v->numel != param->numel) {
        return rt_rs_fail("ADAM_STEP: grad, m and v must have param's element count", errcode, errbuf, errsz);
    }
    RtSlot *slots[] = { param, grad, m, v, step_buf };
    if (!rt_recsys_distinct(slots, sizeof(slots) / sizeof(*slots))) {
        return rt_rs_fail("ADAM_STEP slots must be distinct", errcode, errbuf, errsz);
    }
    if (param->numel == 0) return true;
    uint64_t n = (uint64_t)param->numel;
    CUdeviceptr p0 = param->dev_ptr, p1 = grad->dev_ptr, p2 = m->dev_ptr, p3 = v->dev_ptr, p4 = step_buf->dev_ptr;
    void *params[12] = { &p0, &p1, &p2, &p3, &p4, &n, &lr, &beta1, &beta2, &eps, &wd, &coupled };
    unsigned int gx = rt_cuda_grid_1d_capped(n, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_adam_step, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "ADAM_STEP failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

static bool rt_recsys_copy_slice(RtState *st, bool to_3d, RtSlot *src, RtSlot *dst,
                                 int32_t B, int32_t F, int32_t D, int32_t fidx,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = to_3d ? "COPY_2D_TO_3D" : "COPY_3D_TO_2D";
    if (B <= 0 || F <= 0 || D <= 0 || fidx < 0 || fidx >= F || (F > 1 && src == dst)) return rt_rs_fail("bad COPY_SLICE args", errcode, errbuf, errsz);
    int64_t n2 = rt_rs_mul3(B, D, 1), n3 = rt_rs_mul3(B, F, D);
    if (!rt_rs_slot_ok(src, DT_F32, to_3d ? n2 : n3, op, "src", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dst, DT_F32, to_3d ? n3 : n2, op, "dst", errcode, errbuf, errsz)) {
        return false;
    }
    if (src == dst || src->dev_ptr == dst->dev_ptr) {
        return rt_rs_fail("COPY_SLICE src and dst must be distinct", errcode, errbuf, errsz);
    }
    CUfunction fn = to_3d ? st->cu.fn_copy_2d_to_3d : st->cu.fn_copy_3d_to_2d;
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    void *params[6] = { &p0, &p1, &B, &F, &D, &fidx };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)n2, 256u);
    CUresult r = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_SLICE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

/* dst[b, doff + c] = scale * src[b, soff + c] for c < w over B rows with row strides ss / ds. */
static bool rt_recsys_copy_2d_slice(RtState *st, RtSlot *src, RtSlot *dst, int32_t B, int32_t ss, int32_t so,
                                    int32_t ds, int32_t doff, int32_t w, float scale, bool scaled,
                                    char *errcode, char *errbuf, size_t errsz) {
    if (!rt_cuda_ensure_recsys_mod(st, errcode, errbuf, errsz)) return false;
    const char *op = "COPY_2D_SLICE";
    /* Overlapping destination rows (B > 1, ds < w) are deterministic only for an unscaled copy with
     * matching row strides, where every writer of a dst element stores the same src element
     * (ss == ds == 0 broadcasts one row); #168's ds >= doff + w rejected every overlap. */
    if (B <= 0 || w <= 0 || ss < 0 || so < 0 || ds < 0 || doff < 0 || !isfinite(scale) ||
        (int64_t)so + w > INT32_MAX || (int64_t)doff + w > INT32_MAX ||
        (!scaled && B > 1 && ds < w && ss != ds) ||
        (!scaled && src && dst && (src == dst || src->dev_ptr == dst->dev_ptr)) ||
        (scaled && ((B > 1 && ds < w) || (src && dst && (src == dst || src->dev_ptr == dst->dev_ptr) && (ss != ds || so != doff))))) {
        return rt_rs_fail("bad COPY_2D_SLICE args", errcode, errbuf, errsz);
    }
    int64_t sneed = rt_rs_mul3(B - 1, ss, 1), dneed = rt_rs_mul3(B - 1, ds, 1);
    if (!rt_rs_slot_ok(src, DT_F32, sneed < 0 ? -1 : sneed + so + w, op, "src", errcode, errbuf, errsz) ||
        !rt_rs_slot_ok(dst, DT_F32, dneed < 0 ? -1 : dneed + doff + w, op, "dst", errcode, errbuf, errsz)) {
        return false;
    }
    CUdeviceptr p0 = src->dev_ptr, p1 = dst->dev_ptr;
    void *params[9] = { &p0, &p1, &B, &ss, &so, &ds, &doff, &w, &scale };
    unsigned int gx = rt_cuda_grid_1d((uint64_t)B * (uint64_t)w, 256u);
    CUresult r = st->cu.cuLaunchKernel(st->cu.fn_copy_2d_slice, gx, 1u, 1u, 256u, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) { strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "COPY_2D_SLICE failed: %d", r); return false; }
    st->cuda_launches++;
    return true;
}

/* -------------------------------------------------------------------------
 * Unified RPC Dispatcher for CUDA Graphs + In-Place GEMM/Copy + Fused RecSys
 * Returns: 1 = handled OK (payload filled), -1 = handled ERROR, 0 = unknown verb
 * ------------------------------------------------------------------------- */

static RtSlot *rt_ext_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return NULL;
    return rt_lookup_handle(st, h);
}

static bool rt_ext_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

static int rt_cuda_ext_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                char *payload, size_t payload_sz,
                                char *errcode, char *errbuf, size_t errsz) {
    payload[0] = '\0';
    if (strcmp(verb, "CGRAPH_BEGIN") == 0) {
        int pg_id = -1;
        if (ntoks == 4) {
            if (!rt_parse_int(toks[3], &pg_id) || pg_id < 0) {
                strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_BEGIN expects optional pg_id"); return -1;
            }
        } else if (ntoks != 3) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_BEGIN takes 0 or 1 args"); return -1;
        }
        return rt_cgraph_begin_decl(st, pg_id, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "CGRAPH_END") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_END takes no args"); return -1; }
        int gid = rt_cgraph_end(st, errcode, errbuf, errsz);
        if (gid < 0) return -1;
        snprintf(payload, payload_sz, "%d", gid);
        return 1;
    }
    if (strcmp(verb, "CGRAPH_RUN") == 0 || strcmp(verb, "CGRAPH_RUN_MANY") == 0) {
        bool many = (strcmp(verb, "CGRAPH_RUN_MANY") == 0);
        int gid = 0, do_sync = 1, repeat = 1;
        if (ntoks < 4 || ntoks > 6 || !rt_parse_int(toks[3], &gid)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_RUN expects gid [sync] [repeat]"); return -1;
        }
        if (ntoks >= 5 && (!rt_parse_int(toks[4], &do_sync) || (do_sync != 0 && do_sync != 1))) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "CGRAPH_RUN sync must be 0 or 1"); return -1;
        }
        if (ntoks >= 6 && !rt_parse_int(toks[5], &repeat)) { strcpy(errcode, "ERR_PARSE"); return -1; }
        if (!rt_p2p_ar_check_poison(st, errcode, errbuf, errsz)) return -1;
        if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return -1;
        if (!rt_p2p_ar_order_before_graph(st, st->cu.stream, errcode, errbuf, errsz)) return -1;
        if (!rt_cgraph_run(st, gid, do_sync != 0, repeat, !many, errcode, errbuf, errsz)) return -1;
        if (do_sync != 0) rt_p2p_ar_on_stream_sync(st->cu.stream);
        if (!rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz)) return -1;
        return rt_p2p_ar_check_poison(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "CGRAPH_FREE") == 0) {
        int gid = 0;
        if (ntoks != 4 || !rt_parse_int(toks[3], &gid)) { strcpy(errcode, "ERR_PARSE"); return -1; }
        return rt_cgraph_free(st, gid, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_INTO") == 0) {
        if (ntoks != 5) { strcpy(errcode, "ERR_PARSE"); return -1; }
        RtSlot *src = rt_ext_slot(st, toks[3]);
        RtSlot *dst = rt_ext_slot(st, toks[4]);
        return rt_cuda_copy_into(st, src, dst, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "GEMM_INTO") == 0) {
        int64_t M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 11 ||
            !rt_parse_i64(toks[6], &M) || !rt_parse_i64(toks[7], &N) || !rt_parse_i64(toks[8], &K) ||
            !rt_parse_i64(toks[9], &ta) || !rt_parse_i64(toks[10], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "GEMM_INTO expects A B C M N K ta tb"); return -1;
        }
        RtSlot *sa = rt_ext_slot(st, toks[3]);
        RtSlot *sb = rt_ext_slot(st, toks[4]);
        RtSlot *sc = rt_ext_slot(st, toks[5]);
        if (sc && ((sa && (sc == sa || sc->dev_ptr == sa->dev_ptr)) ||
                   (sb && (sc == sb || sc->dev_ptr == sb->dev_ptr))) && M > 0 && N > 0 && K > 0) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "GEMM output aliases input"); return -1;
        }
        if (!rt_cublas_gemm(st, sa, sb, sc, M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return -1;
        }
        return 1;
    }
    if (strcmp(verb, "BMM_INTO") == 0) {
        int64_t B = 0, M = 0, N = 0, K = 0, ta = 0, tb = 0;
        if (ntoks != 12 ||
            !rt_parse_i64(toks[6], &B) || !rt_parse_i64(toks[7], &M) ||
            !rt_parse_i64(toks[8], &N) || !rt_parse_i64(toks[9], &K) ||
            !rt_parse_i64(toks[10], &ta) || !rt_parse_i64(toks[11], &tb)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "BMM_INTO expects A B C B M N K ta tb"); return -1;
        }
        RtSlot *sa = rt_ext_slot(st, toks[3]);
        RtSlot *sb = rt_ext_slot(st, toks[4]);
        RtSlot *sc = rt_ext_slot(st, toks[5]);
        if (sc && ((sa && (sc == sa || sc->dev_ptr == sa->dev_ptr)) ||
                   (sb && (sc == sb || sc->dev_ptr == sb->dev_ptr))) && B > 0 && M > 0 && N > 0 && K > 0) {
            strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "BMM output aliases input"); return -1;
        }
        if (!rt_cublas_bmm(st, sa, sb, sc, B, M, N, K, ta != 0, tb != 0, errbuf, errsz)) {
            strcpy(errcode, "ERR_CUDA");
            return -1;
        }
        return 1;
    }
    if (strcmp(verb, "TBE_FWD") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
        if (ntoks != 14 ||
            !rt_parse_int(toks[8], &B) || !rt_parse_int(toks[9], &T) || !rt_parse_int(toks[10], &D) ||
            !rt_parse_int(toks[11], &out_F) || !rt_parse_int(toks[12], &out_f_off) || !rt_parse_int(toks[13], &mode_mean)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "TBE_FWD expects 11 args"); return -1;
        }
        return rt_recsys_tbe_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                 rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]), rt_ext_slot(st, toks[7]),
                                 B, T, D, out_F, out_f_off, mode_mean, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "TBE_BWD_ADAGRAD") == 0) {
        int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0, ht_cap = 0, max_active = 0;
        float lr = 0.0f, eps = 0.0f;
        if (ntoks != 25 ||
            !rt_parse_int(toks[15], &B) || !rt_parse_int(toks[16], &T) || !rt_parse_int(toks[17], &D) ||
            !rt_parse_int(toks[18], &out_F) || !rt_parse_int(toks[19], &out_f_off) || !rt_parse_int(toks[20], &mode_mean) ||
            !rt_parse_int(toks[21], &ht_cap) || !rt_parse_int(toks[22], &max_active) ||
            !rt_ext_parse_f32(toks[23], &lr) || !rt_ext_parse_f32(toks[24], &eps)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "TBE_BWD_ADAGRAD expects 22 args"); return -1;
        }
        return rt_recsys_tbe_bwd_adagrad(st,
            rt_ext_slot(st, toks[3]),  rt_ext_slot(st, toks[4]),  rt_ext_slot(st, toks[5]),
            rt_ext_slot(st, toks[6]),  rt_ext_slot(st, toks[7]),  rt_ext_slot(st, toks[8]),
            rt_ext_slot(st, toks[9]),  rt_ext_slot(st, toks[10]), rt_ext_slot(st, toks[11]),
            rt_ext_slot(st, toks[12]), rt_ext_slot(st, toks[13]), rt_ext_slot(st, toks[14]),
            B, T, D, out_F, out_f_off, mode_mean, ht_cap, max_active, lr, eps,
            errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_FWD") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 11 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &F) ||
            !rt_parse_int(toks[9], &D) || !rt_parse_int(toks[10], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_interact_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                      rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                      B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "DLRM_INTERACT_BWD") == 0) {
        int B = 0, F = 0, D = 0, P = 0;
        if (ntoks != 10 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &F) ||
            !rt_parse_int(toks[8], &D) || !rt_parse_int(toks[9], &P)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_interact_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                      rt_ext_slot(st, toks[5]), B, F, D, P, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BIAS_RELU_FWD") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 9 || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &C) || !rt_parse_int(toks[8], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_bias_relu_fwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RELU_BIAS_BWD") == 0) {
        int B = 0, C = 0, do_relu = 1;
        if (ntoks != 10 || !rt_parse_int(toks[7], &B) || !rt_parse_int(toks[8], &C) || !rt_parse_int(toks[9], &do_relu)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_relu_bias_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                       B, C, do_relu, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "BCE_FWD_BWD") == 0) {
        int B = 0; float pw = 1.0f;
        if (ntoks != 9 || !rt_parse_int(toks[7], &B) || !rt_ext_parse_f32(toks[8], &pw)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_bce_fwd_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                     rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                     B, pw, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "HINGE_FWD_BWD") == 0) {
        int B = 0; float inv_p = 1.0f;
        if (ntoks != 10 || !rt_parse_int(toks[8], &B) || !rt_ext_parse_f32(toks[9], &inv_p)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_hinge_fwd_bwd(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                       rt_ext_slot(st, toks[7]), B, inv_p, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_ADVANCE") == 0) {
        float b1 = 0.9f, b2 = 0.999f;
        if (ntoks != 6 || !rt_ext_parse_f32(toks[4], &b1) || !rt_ext_parse_f32(toks[5], &b2)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_adam_advance(st, rt_ext_slot(st, toks[3]), b1, b2, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "ADAM_STEP") == 0) {
        float lr = 0.0f, b1 = 0.0f, b2 = 0.0f, eps = 0.0f, wd = 0.0f;
        int coupled = 0;
        if (ntoks != 14 ||
            !rt_ext_parse_f32(toks[8], &lr) || !rt_ext_parse_f32(toks[9], &b1) ||
            !rt_ext_parse_f32(toks[10], &b2) || !rt_ext_parse_f32(toks[11], &eps) ||
            !rt_ext_parse_f32(toks[12], &wd) || !rt_parse_int(toks[13], &coupled)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_adam_step(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                   rt_ext_slot(st, toks[5]), rt_ext_slot(st, toks[6]),
                                   rt_ext_slot(st, toks[7]), lr, b1, b2, eps, wd, coupled,
                                   errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_TO_3D") == 0 || strcmp(verb, "COPY_3D_TO_2D") == 0) {
        int B = 0, F = 0, D = 0, fidx = 0;
        if (ntoks != 9 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &F) ||
            !rt_parse_int(toks[7], &D) || !rt_parse_int(toks[8], &fidx)) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        bool to_3d = (strcmp(verb, "COPY_2D_TO_3D") == 0);
        return rt_recsys_copy_slice(st, to_3d, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                    B, F, D, fidx, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "COPY_2D_SLICE") == 0) {
        int B = 0, ss = 0, so = 0, ds = 0, doff = 0, w = 0;
        float scale = 1.0f;
        if ((ntoks != 11 && ntoks != 12) || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &ss) ||
            !rt_parse_int(toks[7], &so) || !rt_parse_int(toks[8], &ds) ||
            !rt_parse_int(toks[9], &doff) || !rt_parse_int(toks[10], &w) ||
            (ntoks == 12 && (!rt_ext_parse_f32(toks[11], &scale) || !isfinite(scale)))) {
            strcpy(errcode, "ERR_PARSE"); return -1;
        }
        return rt_recsys_copy_2d_slice(st, rt_ext_slot(st, toks[3]), rt_ext_slot(st, toks[4]),
                                       B, ss, so, ds, doff, w, scale, ntoks == 12, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

static int rt_cuda_ext_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t payload_sz,
                                    char *errcode, char *errbuf, size_t errsz) {
    int result = rt_cuda_ext_dispatch(st, verb, toks, ntoks, payload, payload_sz, errcode, errbuf, errsz);
    /* A capture can contain a prefix of a failed multi-node op. Never publish it. */
    if (result < 0 && st->cu.is_capturing && strncmp(verb, "CGRAPH_", 7) != 0) rt_cgraph_mark_failed(st);
    return result;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_H */
