#ifndef ALIEN_ML_RT_PLAN_H
#define ALIEN_ML_RT_PLAN_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Daemon-Side Pre-Parsed Compiled Plans (PLAN_CREATE / PLAN_RUN / PLAN_FREE)
 *
 * Eliminates per-step ASCII serialization, socket bandwidth, and daemon-side
 * string tokenization/parsing by compiling an op sequence once into flat C
 * structs with precomputed last-use expiry lists.
 * ------------------------------------------------------------------------- */

#define RT_PLAN_MAX_OPS 8192
#define RT_PLAN_MAX_IO  1024

typedef enum {
    POP_FILL = 1,
    POP_ARANGE,
    POP_EW_UNARY,
    POP_EW_BINARY,
    POP_EW_TERNARY,
    POP_CAST,
    POP_COPY_STRIDED,
    POP_CONCAT2,
    POP_GEMM,
    POP_BMM,
    POP_REDUCE_AXIS,
    POP_GATHER,
    POP_SCATTER_ADD,
    POP_EMBEDDING_BAG,
    POP_EMBEDDING_BAG_BWD,
    POP_ROWWISE_ADAGRAD_STATE,
    POP_ROWWISE_ADAGRAD_PARAM,
    POP_JAGGED_TO_PADDED,
    POP_PADDED_TO_JAGGED,
    POP_ARGSORT,
    POP_BUCKETIZE,
    POP_UNIQUE_CONSECUTIVE,
    POP_HSTU_ATTN_FWD,
    POP_HSTU_ATTN_BWD,
    POP_TBE_FWD,
    POP_TBE_BWD_ADAGRAD,
    POP_TBE_QUANT_FWD,
    POP_KERNEL_LAUNCH
} RtPlanOpKind;

typedef enum {
    REF_NONE = 0,
    REF_REG = 1,
    REF_INPUT = 2,
    REF_HANDLE = 3
} RtRefKind;

typedef struct {
    uint8_t kind;
    int32_t idx;
    uint64_t handle;
} RtPlanRef;

typedef struct {
    uint8_t arg_kind; /* 'r'=1, 'w'=2, 's'=3 */
    RtDtype dtype;
    RtPlanRef ref;    /* for 'r' / 'w' */
    AlienArg scalar;  /* for 's' */
    bool writes_ext;
} RtPlanKernelArg;

typedef struct {
    int kid;
    uint32_t gx, gy, gz, bx, by, bz;
    bool checked;
    int nargs;
    RtPlanKernelArg args[48];
} RtPlanKernelLaunch;

typedef struct {
    RtPlanOpKind kind;
    RtDtype dtype;
    char sub_op[24];
    RtPlanRef refs[8];
    AlienArg scalar;
    int64_t dims[8];
    int64_t shape[8];
    int64_t in_st[8];
    int64_t out_st[8];
    double fparams[4];
    RtPlanKernelLaunch *klaunch;
} RtPlanOp;

struct RtCompiledPlan {
    int id;
    int n_inputs;
    int n_outputs;
    int n_ops;
    int *out_regs;
    int *expire_head;
    int *expire_next;
    RtPlanOp *ops;
};

static void rt_plan_free_struct(RtCompiledPlan *pl) {
    if (!pl) return;
    if (pl->ops) {
        for (int i = 0; i < pl->n_ops; ++i) {
            free(pl->ops[i].klaunch);
        }
        free(pl->ops);
    }
    free(pl->out_regs);
    free(pl->expire_head);
    free(pl->expire_next);
    free(pl);
}

static void rt_plans_free_all(RtState *st) {
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        if (st->plans[i]) {
            rt_plan_free_struct(st->plans[i]);
            st->plans[i] = NULL;
        }
    }
}

/* Plan ids are (generation << RT_PLAN_SLOT_BITS) | slot, like slot handles: the
 * 23-bit generation keeps every id a positive int, and a stale or double-freed
 * id is refused instead of naming a plan created later in the same slot. */
#define RT_PLAN_SLOT_BITS 8
_Static_assert(RT_MAX_PLANS == (1 << RT_PLAN_SLOT_BITS), "plan id slot bits must cover RT_MAX_PLANS");

static int rt_plan_make_id(RtState *st, int slot) {
    st->plan_seq = (st->plan_seq + 1u) & 0x7FFFFFu;
    if (st->plan_seq == 0u) st->plan_seq = 1u;
    return (int)((st->plan_seq << RT_PLAN_SLOT_BITS) | (uint32_t)slot);
}

static RtCompiledPlan *rt_plan_lookup(RtState *st, int plan_id) {
    if (plan_id <= 0) return NULL;
    int slot = plan_id & (RT_MAX_PLANS - 1);
    if (slot <= 0) return NULL;
    RtCompiledPlan *pl = st->plans[slot];
    return (pl && pl->id == plan_id) ? pl : NULL;
}

static bool rt_plan_parse_ref(const char *tok, int n_inputs, int cur_op,
                              int *last_use, RtPlanRef *out,
                              char *errbuf, size_t errsz) {
    memset(out, 0, sizeof(*out));
    if (strncmp(tok, "r:", 2) == 0) {
        uint64_t r = 0;
        if (!rt_parse_u64(tok + 2, &r) || r >= (uint64_t)cur_op) {
            snprintf(errbuf, errsz, "invalid plan reg ref: %s", tok);
            return false;
        }
        out->kind = REF_REG;
        out->idx = (int32_t)r;
        if (last_use && cur_op > last_use[r]) last_use[r] = cur_op;
        return true;
    }
    if (strncmp(tok, "p:", 2) == 0) {
        uint64_t p = 0;
        if (!rt_parse_u64(tok + 2, &p) || p >= (uint64_t)n_inputs) {
            snprintf(errbuf, errsz, "invalid plan input ref: %s", tok);
            return false;
        }
        out->kind = REF_INPUT;
        out->idx = (int32_t)p;
        return true;
    }
    if (strncmp(tok, "h:", 2) == 0) {
        uint64_t h = 0;
        if (!rt_parse_u64(tok + 2, &h)) {
            snprintf(errbuf, errsz, "invalid plan handle ref: %s", tok);
            return false;
        }
        out->kind = REF_HANDLE;
        out->handle = h;
        return true;
    }
    snprintf(errbuf, errsz, "plan ref must start with r:, p:, or h:");
    return false;
}

static bool rt_plan_parse_opt_ref(const char *tok, int n_inputs, int cur_op,
                                  int *last_use, RtPlanRef *out,
                                  char *errbuf, size_t errsz) {
    if (strcmp(tok, "none") == 0) {
        memset(out, 0, sizeof(*out));
        out->kind = REF_NONE;
        return true;
    }
    return rt_plan_parse_ref(tok, n_inputs, cur_op, last_use, out, errbuf, errsz);
}

/* Successful ops publish a fresh slot. A register only refers backwards and
 * remains live through its last use; inputs are pinned by delaying donation
 * until commit. Literal handles, unlike those two, need a generation check. */
static inline RtSlot *rt_plan_resolve_slot(RtState *st, const RtPlanRef *ref,
                                           const uint64_t *reg_h, RtSlot *const *in_slots) {
    switch (ref->kind) {
        case REF_REG: return &st->slots[rt_handle_slot(reg_h[ref->idx])];
        case REF_INPUT: return in_slots[ref->idx];
        case REF_HANDLE: return rt_lookup_handle(st, ref->handle);
        default: return NULL;
    }
}

static bool rt_plan_parse_f64_tok(const char *tok, double *out) {
    AlienArg a;
    if (!rt_parse_scalar_val(DT_F64, tok, &a)) return false;
    *out = a.val.f64;
    return true;
}

static bool rt_plan_parse_op(RtState *st, char **toks, int ntoks,
                             int n_inputs, int cur_op, int *last_use,
                             RtPlanOp *op, char *errbuf, size_t errsz) {
    memset(op, 0, sizeof(*op));
    const char *v = toks[0];
    if (strcmp(v, "FILL") == 0) {
        if (ntoks != 4 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_parse_i64(toks[2], &op->dims[0]) ||
            !rt_parse_scalar_val(op->dtype, toks[3], &op->scalar)) {
            snprintf(errbuf, errsz, "bad plan FILL");
            return false;
        }
        op->kind = POP_FILL;
        return true;
    }
    if (strcmp(v, "ARANGE") == 0) {
        if (ntoks != 3 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_parse_i64(toks[2], &op->dims[0])) {
            snprintf(errbuf, errsz, "bad plan ARANGE");
            return false;
        }
        op->kind = POP_ARANGE;
        return true;
    }
    if (strcmp(v, "EW_UNARY") == 0) {
        if (ntoks != 3 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_UNARY");
            return false;
        }
        op->kind = POP_EW_UNARY;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "EW_BINARY") == 0) {
        if (ntoks != 4 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_BINARY");
            return false;
        }
        op->kind = POP_EW_BINARY;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "EW_TERNARY") == 0) {
        if (ntoks != 5 || strcmp(toks[1], "where") != 0 ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EW_TERNARY");
            return false;
        }
        op->kind = POP_EW_TERNARY;
        return true;
    }
    if (strcmp(v, "CAST") == 0) {
        if (ntoks != 3 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan CAST");
            return false;
        }
        op->kind = POP_CAST;
        return true;
    }
    if (strcmp(v, "COPY_STRIDED") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[2], &op->dims[0]) || op->dims[0] < 1 || op->dims[0] > 8 ||
            !rt_parse_i64(toks[3], &op->dims[1]) ||
            !rt_parse_i64(toks[6], &op->dims[2]) ||
            !rt_parse_i64(toks[7], &op->dims[3]) ||
            !parse_i64_csv(toks[4], (int)op->dims[0], op->shape) ||
            !parse_i64_csv(toks[5], (int)op->dims[0], op->in_st) ||
            !parse_i64_csv(toks[8], (int)op->dims[0], op->out_st)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan COPY_STRIDED");
            return false;
        }
        op->kind = POP_COPY_STRIDED;
        return true;
    }
    if (strcmp(v, "CONCAT2") == 0) {
        if (ntoks != 6 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) ||
            !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan CONCAT2");
            return false;
        }
        op->kind = POP_CONCAT2;
        return true;
    }
    if (strcmp(v, "GEMM") == 0) {
        if (ntoks != 8 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3]) ||
            !rt_parse_i64(toks[7], &op->dims[4])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan GEMM");
            return false;
        }
        op->kind = POP_GEMM;
        return true;
    }
    if (strcmp(v, "BMM") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3]) ||
            !rt_parse_i64(toks[7], &op->dims[4]) || !rt_parse_i64(toks[8], &op->dims[5])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan BMM");
            return false;
        }
        op->kind = POP_BMM;
        return true;
    }
    if (strcmp(v, "REDUCE_AXIS") == 0) {
        if (ntoks != 6 || strlen(toks[1]) >= sizeof(op->sub_op) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan REDUCE_AXIS");
            return false;
        }
        op->kind = POP_REDUCE_AXIS;
        strcpy(op->sub_op, toks[1]);
        return true;
    }
    if (strcmp(v, "GATHER") == 0) {
        if (ntoks != 5 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan GATHER");
            return false;
        }
        op->kind = POP_GATHER;
        return true;
    }
    if (strcmp(v, "SCATTER_ADD") == 0) {
        if (ntoks != 5 ||
            !rt_parse_i64(toks[1], &op->dims[0]) || !rt_parse_i64(toks[2], &op->dims[1]) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan SCATTER_ADD");
            return false;
        }
        op->kind = POP_SCATTER_ADD;
        return true;
    }
    if (strcmp(v, "EMBEDDING_BAG") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) || !rt_parse_i64(toks[6], &op->dims[1]) ||
            !rt_parse_i64(toks[7], &op->dims[2]) || !rt_parse_i64(toks[8], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EMBEDDING_BAG");
            return false;
        }
        op->kind = POP_EMBEDDING_BAG;
        return true;
    }
    if (strcmp(v, "EMBEDDING_BAG_BWD") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_parse_i64(toks[5], &op->dims[0]) || !rt_parse_i64(toks[6], &op->dims[1]) ||
            !rt_parse_i64(toks[7], &op->dims[2]) || !rt_parse_i64(toks[8], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan EMBEDDING_BAG_BWD");
            return false;
        }
        op->kind = POP_EMBEDDING_BAG_BWD;
        return true;
    }
    if (strcmp(v, "ROWWISE_ADAGRAD_STATE") == 0) {
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_plan_parse_f64_tok(toks[6], &op->fparams[0])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ROWWISE_ADAGRAD_STATE");
            return false;
        }
        op->kind = POP_ROWWISE_ADAGRAD_STATE;
        return true;
    }
    if (strcmp(v, "ROWWISE_ADAGRAD_PARAM") == 0) {
        if (ntoks != 9 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_plan_parse_f64_tok(toks[6], &op->fparams[0]) ||
            !rt_plan_parse_f64_tok(toks[7], &op->fparams[1]) ||
            !rt_plan_parse_f64_tok(toks[8], &op->fparams[2])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ROWWISE_ADAGRAD_PARAM");
            return false;
        }
        op->kind = POP_ROWWISE_ADAGRAD_PARAM;
        return true;
    }
    if (strcmp(v, "JAGGED_TO_PADDED") == 0) {
        if (ntoks != 8 || !rt_parse_dtype(toks[1], &op->dtype) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[4], &op->dims[0]) || !rt_parse_i64(toks[5], &op->dims[1]) ||
            !rt_parse_i64(toks[6], &op->dims[2]) ||
            !rt_parse_scalar_val(op->dtype, toks[7], &op->scalar)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan JAGGED_TO_PADDED");
            return false;
        }
        op->kind = POP_JAGGED_TO_PADDED;
        return true;
    }
    if (strcmp(v, "PADDED_TO_JAGGED") == 0) {
        if (ntoks != 7 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) || !rt_parse_i64(toks[4], &op->dims[1]) ||
            !rt_parse_i64(toks[5], &op->dims[2]) || !rt_parse_i64(toks[6], &op->dims[3])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan PADDED_TO_JAGGED");
            return false;
        }
        op->kind = POP_PADDED_TO_JAGGED;
        return true;
    }
    if (strcmp(v, "ARGSORT") == 0) {
        if (ntoks != 6 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_parse_i64(toks[2], &op->dims[0]) || !rt_parse_i64(toks[3], &op->dims[1]) ||
            !rt_parse_i64(toks[4], &op->dims[2]) || !rt_parse_i64(toks[5], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan ARGSORT");
            return false;
        }
        op->kind = POP_ARGSORT;
        return true;
    }
    if (strcmp(v, "BUCKETIZE") == 0) {
        if (ntoks != 4 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_parse_i64(toks[3], &op->dims[0]) ||
            (op->dims[0] != 0 && op->dims[0] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan BUCKETIZE");
            return false;
        }
        op->kind = POP_BUCKETIZE;
        return true;
    }
    if (strcmp(v, "UNIQUE_CONSECUTIVE") == 0) {
        if (ntoks != 2 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan UNIQUE_CONSECUTIVE");
            return false;
        }
        op->kind = POP_UNIQUE_CONSECUTIVE;
        return true;
    }
    if (strcmp(v, "HSTU_ATTN_FWD") == 0) {
        if (ntoks != 15 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_parse_i64(toks[6], &op->dims[0]) || !rt_parse_i64(toks[7], &op->dims[1]) ||
            !rt_parse_i64(toks[8], &op->dims[2]) || !rt_parse_i64(toks[9], &op->dims[3]) ||
            !rt_parse_i64(toks[10], &op->dims[4]) || !rt_parse_i64(toks[11], &op->dims[5]) ||
            !rt_plan_parse_f64_tok(toks[12], &op->fparams[0]) ||
            !rt_parse_i64(toks[13], &op->dims[6]) || !rt_parse_i64(toks[14], &op->dims[7])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan HSTU_ATTN_FWD");
            return false;
        }
        op->kind = POP_HSTU_ATTN_FWD;
        return true;
    }
    if (strcmp(v, "HSTU_ATTN_BWD") == 0) {
        if (ntoks != 16 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_parse_i64(toks[7], &op->dims[0]) || !rt_parse_i64(toks[8], &op->dims[1]) ||
            !rt_parse_i64(toks[9], &op->dims[2]) || !rt_parse_i64(toks[10], &op->dims[3]) ||
            !rt_parse_i64(toks[11], &op->dims[4]) || !rt_parse_i64(toks[12], &op->dims[5]) ||
            !rt_plan_parse_f64_tok(toks[13], &op->fparams[0]) ||
            !rt_parse_i64(toks[14], &op->dims[6]) || !rt_parse_i64(toks[15], &op->dims[7])) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan HSTU_ATTN_BWD");
            return false;
        }
        op->kind = POP_HSTU_ATTN_BWD;
        return true;
    }
    if (strcmp(v, "TBE_FWD") == 0) {
        if (ntoks != 10 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_parse_i64(toks[6], &op->dims[0]) || !rt_parse_i64(toks[7], &op->dims[1]) ||
            !rt_parse_i64(toks[8], &op->dims[2]) || !rt_parse_i64(toks[9], &op->dims[3]) ||
            (op->dims[3] != 0 && op->dims[3] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_FWD");
            return false;
        }
        op->kind = POP_TBE_FWD;
        return true;
    }
    if (strcmp(v, "TBE_BWD_ADAGRAD") == 0) {
        if (ntoks != 16 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[7], n_inputs, cur_op, last_use, &op->refs[6], errbuf, errsz) ||
            !rt_parse_i64(toks[8], &op->dims[0]) || !rt_parse_i64(toks[9], &op->dims[1]) ||
            !rt_parse_i64(toks[10], &op->dims[2]) ||
            !rt_plan_parse_f64_tok(toks[11], &op->fparams[0]) ||
            !rt_plan_parse_f64_tok(toks[12], &op->fparams[1]) ||
            !rt_plan_parse_f64_tok(toks[13], &op->fparams[2]) ||
            !rt_parse_i64(toks[14], &op->dims[3]) || !rt_parse_i64(toks[15], &op->dims[4]) ||
            (op->dims[3] != 0 && op->dims[3] != 1) || op->dims[4] != 1) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_BWD_ADAGRAD (plan mode requires in_place=1)");
            return false;
        }
        op->kind = POP_TBE_BWD_ADAGRAD;
        return true;
    }
    if (strcmp(v, "TBE_QUANT_FWD") == 0) {
        if (ntoks != 12 ||
            !rt_plan_parse_ref(toks[1], n_inputs, cur_op, last_use, &op->refs[0], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[2], n_inputs, cur_op, last_use, &op->refs[1], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[3], n_inputs, cur_op, last_use, &op->refs[2], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[4], n_inputs, cur_op, last_use, &op->refs[3], errbuf, errsz) ||
            !rt_plan_parse_ref(toks[5], n_inputs, cur_op, last_use, &op->refs[4], errbuf, errsz) ||
            !rt_plan_parse_opt_ref(toks[6], n_inputs, cur_op, last_use, &op->refs[5], errbuf, errsz) ||
            !rt_parse_i64(toks[7], &op->dims[0]) || !rt_parse_i64(toks[8], &op->dims[1]) ||
            !rt_parse_i64(toks[9], &op->dims[2]) || !rt_parse_i64(toks[10], &op->dims[3]) ||
            !rt_parse_i64(toks[11], &op->dims[4]) ||
            (op->dims[3] != 4 && op->dims[3] != 8) || (op->dims[4] != 0 && op->dims[4] != 1)) {
            if (!errbuf[0]) snprintf(errbuf, errsz, "bad plan TBE_QUANT_FWD");
            return false;
        }
        op->kind = POP_TBE_QUANT_FWD;
        return true;
    }
    if (strcmp(v, "KERNEL_LAUNCH") == 0) {
        if (ntoks < 10) {
            snprintf(errbuf, errsz, "bad plan KERNEL_LAUNCH");
            return false;
        }
        int64_t kid = 0, gx = 0, gy = 0, gz = 0, bx = 0, by = 0, bz = 0, chk = 0, nargs = 0;
        if (!rt_parse_i64(toks[1], &kid) || !rt_parse_i64(toks[2], &gx) ||
            !rt_parse_i64(toks[3], &gy) || !rt_parse_i64(toks[4], &gz) ||
            !rt_parse_i64(toks[5], &bx) || !rt_parse_i64(toks[6], &by) ||
            !rt_parse_i64(toks[7], &bz) || !rt_parse_i64(toks[8], &chk) ||
            !rt_parse_i64(toks[9], &nargs) ||
            kid <= 0 || kid >= RT_MAX_KERNELS || !st->kernels[kid].in_use ||
            (chk != 0 && chk != 1) || nargs < 0 || nargs > 48 ||
            ntoks != 10 + (int)nargs ||
            gx < 1 || gx > (int64_t)UINT32_MAX || gy < 1 || gy > (int64_t)UINT32_MAX ||
            gz < 1 || gz > (int64_t)UINT32_MAX || bx < 1 || bx > (int64_t)UINT32_MAX ||
            by < 1 || by > (int64_t)UINT32_MAX || bz < 1 || bz > (int64_t)UINT32_MAX) {
            snprintf(errbuf, errsz, "bad plan KERNEL_LAUNCH header");
            return false;
        }
        RtPlanKernelLaunch *kl = (RtPlanKernelLaunch *)calloc(1, sizeof(RtPlanKernelLaunch));
        if (!kl) { snprintf(errbuf, errsz, "OOM"); return false; }
        kl->kid = (int)kid;
        kl->gx = (uint32_t)gx; kl->gy = (uint32_t)gy; kl->gz = (uint32_t)gz;
        kl->bx = (uint32_t)bx; kl->by = (uint32_t)by; kl->bz = (uint32_t)bz;
        kl->checked = (chk != 0);
        kl->nargs = (int)nargs;
        for (int a = 0; a < (int)nargs; ++a) {
            const char *sp = toks[10 + a];
            if (!sp || sp[0] == '\0' || sp[1] != ':') {
                free(kl); snprintf(errbuf, errsz, "bad plan kernel arg"); return false;
            }
            const char *c2 = strchr(sp + 2, ':');
            if (!c2) { free(kl); snprintf(errbuf, errsz, "bad plan kernel arg dtype"); return false; }
            char dts[16];
            size_t dl = (size_t)(c2 - (sp + 2));
            if (dl == 0 || dl >= sizeof(dts)) { free(kl); snprintf(errbuf, errsz, "bad dtype"); return false; }
            memcpy(dts, sp + 2, dl); dts[dl] = '\0';
            RtDtype dt;
            if (!rt_parse_dtype(dts, &dt)) { free(kl); snprintf(errbuf, errsz, "bad dtype"); return false; }
            kl->args[a].dtype = dt;
            if (sp[0] == 's') {
                kl->args[a].arg_kind = 3;
                if (!rt_parse_scalar_val(dt, c2 + 1, &kl->args[a].scalar)) {
                    free(kl); snprintf(errbuf, errsz, "bad plan kernel scalar"); return false;
                }
            } else if (sp[0] == 'r' || sp[0] == 'w') {
                kl->args[a].arg_kind = (sp[0] == 'r') ? 1 : 2;
                if (!rt_plan_parse_ref(c2 + 1, n_inputs, cur_op, last_use, &kl->args[a].ref, errbuf, errsz)) {
                    free(kl); return false;
                }
                if (sp[0] == 'w' && kl->args[a].ref.kind != REF_REG) {
                    kl->args[a].writes_ext = true;
                }
            } else {
                free(kl); snprintf(errbuf, errsz, "bad plan kernel arg kind"); return false;
            }
        }
        op->kind = POP_KERNEL_LAUNCH;
        op->klaunch = kl;
        return true;
    }
    snprintf(errbuf, errsz, "unsupported plan op: %s", v);
    return false;
}

static bool rt_plan_create_buf(RtState *st, const char *raw, size_t raw_len,
                               int *out_plan_id, char *errcode, char *errbuf, size_t errsz) {
    if (!raw || raw_len == 0 || raw_len > RT_MAX_BLOB_READ_BYTES) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "invalid plan buffer length");
        return false;
    }
    if (memchr(raw, '\0', raw_len) || memchr(raw, '\r', raw_len)) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "NUL/CR not allowed in plan");
        return false;
    }
    int slot_id = -1;
    for (int i = 1; i < RT_MAX_PLANS; ++i) {
        if (!st->plans[i]) { slot_id = i; break; }
    }
    if (slot_id < 0) {
        strcpy(errcode, "ERR_OOM");
        snprintf(errbuf, errsz, "plan table full (max %d)", RT_MAX_PLANS - 1);
        return false;
    }
    char *copy = (char *)malloc(raw_len + 1);
    if (!copy) { strcpy(errcode, "ERR_OOM"); return false; }
    memcpy(copy, raw, raw_len);
    copy[raw_len] = '\0';

    static char *lines[RT_PLAN_MAX_OPS + 8];
    int nlines = 0;
    char *p = copy;
    char *end = copy + raw_len;
    while (p < end) {
        char *nl = (char *)memchr(p, '\n', (size_t)(end - p));
        if (nl) *nl = '\0';
        if (*p != '\0') {
            if (nlines >= RT_PLAN_MAX_OPS + 4) {
                free(copy);
                strcpy(errcode, "ERR_PARSE");
                snprintf(errbuf, errsz, "plan exceeds max line limit");
                return false;
            }
            lines[nlines++] = p;
        }
        if (!nl) break;
        p = nl + 1;
    }
    if (nlines < 3) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "plan too short");
        return false;
    }
    static char *toks[RT_PLAN_MAX_IO + 16];
    int nt = split_ws(lines[0], toks, 8);
    uint64_t ni = 0;
    if (nt != 2 || strcmp(toks[0], "INPUTS") != 0 || !rt_parse_u64(toks[1], &ni) || ni > RT_PLAN_MAX_IO) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "malformed INPUTS line");
        return false;
    }
    nt = split_ws(lines[1], toks, RT_PLAN_MAX_IO + 8);
    uint64_t no = 0;
    if (nt < 2 || strcmp(toks[0], "OUTPUTS") != 0 || !rt_parse_u64(toks[1], &no) ||
        no > RT_PLAN_MAX_IO || nt != (int)no + 2) {
        free(copy);
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "malformed OUTPUTS line");
        return false;
    }
    int *out_regs = (int *)malloc((no > 0 ? no : 1) * sizeof(int));
    if (!out_regs) { free(copy); strcpy(errcode, "ERR_OOM"); return false; }
    for (uint64_t i = 0; i < no; ++i) {
        uint64_t rv = 0;
        if (!rt_parse_u64(toks[2 + i], &rv) || rv >= RT_PLAN_MAX_OPS) {
            free(out_regs); free(copy); strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "bad output reg"); return false;
        }
        for (uint64_t j = 0; j < i; ++j) {
            if (out_regs[j] == (int)rv) {
                free(out_regs); free(copy); strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "duplicate output reg"); return false;
            }
        }
        out_regs[i] = (int)rv;
    }
    nt = split_ws(lines[2], toks, 8);
    uint64_t k = 0;
    if (nt != 2 || strcmp(toks[0], "NOPS") != 0 || !rt_parse_u64(toks[1], &k) ||
        k > RT_PLAN_MAX_OPS || (uint64_t)(nlines - 3) != k) {
        free(out_regs); free(copy); strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "malformed NOPS line"); return false;
    }
    for (uint64_t i = 0; i < no; ++i) {
        if ((uint64_t)out_regs[i] >= k) {
            free(out_regs); free(copy); strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "output reg out of range"); return false;
        }
    }

    RtCompiledPlan *pl = (RtCompiledPlan *)calloc(1, sizeof(RtCompiledPlan));
    RtPlanOp *ops = (RtPlanOp *)calloc(k > 0 ? k : 1, sizeof(RtPlanOp));
    int *expire_head = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    int *expire_next = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    int *last_use = (int *)malloc((k > 0 ? k : 1) * sizeof(int));
    bool *is_out = (bool *)calloc(k > 0 ? k : 1, sizeof(bool));
    if (!pl || !ops || !expire_head || !expire_next || !last_use || !is_out) {
        free(out_regs); free(copy); free(pl); free(ops); free(expire_head); free(expire_next); free(last_use); free(is_out);
        strcpy(errcode, "ERR_OOM"); return false;
    }
    pl->n_inputs = (int)ni;
    pl->n_outputs = (int)no;
    pl->n_ops = (int)k;
    pl->out_regs = out_regs;
    pl->ops = ops;
    pl->expire_head = expire_head;
    pl->expire_next = expire_next;
    for (uint64_t i = 0; i < k; ++i) { last_use[i] = (int)i; expire_head[i] = -1; expire_next[i] = -1; }
    for (uint64_t i = 0; i < no; ++i) is_out[out_regs[i]] = true;

    for (uint64_t i = 0; i < k; ++i) {
        int ont = split_ws(lines[3 + i], toks, 64);
        if (ont <= 0) {
            free(last_use); free(is_out); free(copy); rt_plan_free_struct(pl);
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "empty plan op at %llu", (unsigned long long)i);
            return false;
        }
        errbuf[0] = '\0';
        if (!rt_plan_parse_op(st, toks, ont, (int)ni, (int)i, last_use, &ops[i], errbuf, errsz)) {
            free(last_use); free(is_out); free(copy); rt_plan_free_struct(pl);
            strcpy(errcode, "ERR_PARSE");
            return false;
        }
    }
    free(copy);
    for (int i = (int)k - 1; i >= 0; --i) {
        if (!is_out[i]) {
            int lu = last_use[i];
            expire_next[i] = expire_head[lu];
            expire_head[lu] = i;
        }
    }
    free(last_use);
    free(is_out);
    pl->id = rt_plan_make_id(st, slot_id);
    st->plans[slot_id] = pl;
    *out_plan_id = pl->id;
    return true;
}

static bool rt_plan_exec_op(RtState *st, const RtPlanOp *op,
                            const uint64_t *reg_h, RtSlot *const *in_slots,
                            uint64_t *out_h, bool *mutated_ext,
                            char *errcode, char *errbuf, size_t errsz) {
    switch (op->kind) {
        case POP_FILL:
            if (st->is_cuda) return rt_cuda_fill(st, op->dtype, op->dims[0], &op->scalar, out_h, errcode, errbuf, errsz);
            return rt_op_fill(st, op->dtype, op->dims[0], &op->scalar, out_h, errcode, errbuf, errsz);
        case POP_ARANGE:
            return rt_op_arange(st, op->dtype, op->dims[0], out_h, errcode, errbuf, errsz);
        case POP_EW_UNARY: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_ew_unary(st, op->sub_op, s, out_h, errcode, errbuf, errsz);
        }
        case POP_EW_BINARY: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_ew_binary(st, op->sub_op, sa, sb, out_h, errcode, errbuf, errsz);
        }
        case POP_EW_TERNARY: {
            RtSlot *sc = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sc || !sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_ew_ternary_where(st, sc, sa, sb, out_h, errcode, errbuf, errsz);
        }
        case POP_CAST: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_cast(st, op->dtype, s, out_h, errcode, errbuf, errsz);
        }
        case POP_COPY_STRIDED: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_copy_strided(st, s, (int)op->dims[0], op->dims[1], op->shape, op->in_st,
                                      op->dims[2], op->dims[3], op->out_st, out_h, errcode, errbuf, errsz);
        }
        case POP_CONCAT2: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_concat2(st, sa, sb, op->dims[0], op->dims[1], op->dims[2], out_h, errcode, errbuf, errsz);
        }
        case POP_GEMM: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda) {
                int64_t M = op->dims[0], N = op->dims[1], K = op->dims[2], mn = 0;
                if (!st->cublas.loaded || M < 0 || N < 0 || K < 0 || __builtin_mul_overflow(M, N, &mn)) {
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "CUDA plan GEMM error"); return false;
                }
                int oslot = rt_alloc_slot(st, sa->dtype, mn, out_h, errbuf, errsz);
                if (oslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
                if (!rt_cublas_gemm(st, sa, sb, &st->slots[oslot], M, N, K, op->dims[3] != 0, op->dims[4] != 0, errbuf, errsz)) {
                    rt_free_slot_idx(st, oslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
                return true;
            }
            return rt_op_gemm(st, sa, sb, op->dims[0], op->dims[1], op->dims[2],
                              op->dims[3] != 0, op->dims[4] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_BMM: {
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sa || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (st->is_cuda) {
                int64_t B = op->dims[0], M = op->dims[1], N = op->dims[2], K = op->dims[3], mn = 0, bmn = 0;
                if (!st->cublas.loaded || B < 0 || M < 0 || N < 0 || K < 0 ||
                    __builtin_mul_overflow(M, N, &mn) || __builtin_mul_overflow(B, mn, &bmn)) {
                    strcpy(errcode, "ERR_CUDA"); snprintf(errbuf, errsz, "CUDA plan BMM error"); return false;
                }
                int oslot = rt_alloc_slot(st, sa->dtype, bmn, out_h, errbuf, errsz);
                if (oslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
                if (!rt_cublas_bmm(st, sa, sb, &st->slots[oslot], B, M, N, K, op->dims[4] != 0, op->dims[5] != 0, errbuf, errsz)) {
                    rt_free_slot_idx(st, oslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
                return true;
            }
            return rt_op_bmm(st, sa, sb, op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                             op->dims[4] != 0, op->dims[5] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_REDUCE_AXIS: {
            RtSlot *s = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!s) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_reduce_axis(st, op->sub_op, s, op->dims[0], op->dims[1], op->dims[2],
                                     out_h, errcode, errbuf, errsz);
        }
        case POP_GATHER: {
            RtSlot *stbl = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sidx = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!stbl || !sidx) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_gather(st, stbl, sidx, op->dims[0], op->dims[1], out_h, errcode, errbuf, errsz);
        }
        case POP_SCATTER_ADD: {
            RtSlot *sidx = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *ssrc = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sidx || !ssrc) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_scatter_add(st, op->dims[0], op->dims[1], sidx, ssrc, out_h, errcode, errbuf, errsz);
        }
        case POP_EMBEDDING_BAG: {
            RtSlot *stbl = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sval = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *soff = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sw = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            if (!stbl || !sval || !soff || (op->refs[3].kind != REF_NONE && !sw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_embedding_bag(st, stbl, sval, soff, sw,
                                       op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_EMBEDDING_BAG_BWD: {
            RtSlot *sgo = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sval = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *soff = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sw = (op->refs[3].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            if (!sgo || !sval || !soff || (op->refs[3].kind != REF_NONE && !sw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_embedding_bag_bwd(st, sgo, sval, soff, sw,
                                           op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                           out_h, errcode, errbuf, errsz);
        }
        case POP_ROWWISE_ADAGRAD_STATE: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sg = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sw || !sg || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_rowwise_adagrad_state(st, sw, sg, ss, op->dims[0], op->dims[1], op->fparams[0],
                                               out_h, errcode, errbuf, errsz);
        }
        case POP_ROWWISE_ADAGRAD_PARAM: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sg = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *ss = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            if (!sw || !sg || !ss) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_rowwise_adagrad_param(st, sw, sg, ss, op->dims[0], op->dims[1],
                                               op->fparams[0], op->fparams[1], op->fparams[2],
                                               out_h, errcode, errbuf, errsz);
        }
        case POP_JAGGED_TO_PADDED: {
            RtSlot *sv = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sv || !so) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            if (sv->dtype != op->dtype) {
                strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "jagged pad dtype mismatch"); return false;
            }
            return rt_op_jagged_to_padded(st, sv, so, op->dims[0], op->dims[1], op->dims[2],
                                          &op->scalar, out_h, errcode, errbuf, errsz);
        }
        case POP_PADDED_TO_JAGGED: {
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!sd || !so) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_padded_to_jagged(st, sd, so, op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                          out_h, errcode, errbuf, errsz);
        }
        case POP_ARGSORT: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!si) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_argsort(st, si, op->dims[0], op->dims[1], op->dims[2], op->dims[3] != 0,
                                 out_h, errcode, errbuf, errsz);
        }
        case POP_BUCKETIZE: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sb = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            if (!si || !sb) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_bucketize(st, si, sb, op->dims[0] != 0, out_h, errcode, errbuf, errsz);
        }
        case POP_UNIQUE_CONSECUTIVE: {
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            if (!si) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false; }
            return rt_op_unique_consecutive(st, si, out_h, errcode, errbuf, errsz);
        }
        case POP_HSTU_ATTN_FWD: {
            RtSlot *sq = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sk = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sv = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *so = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *sb = (op->refs[4].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            if (!sq || !sk || !sv || !so || (op->refs[4].kind != REF_NONE && !sb)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_hstu_attn_fwd(st, sq, sk, sv, so, sb,
                                       op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                       op->dims[4], op->dims[5], op->fparams[0],
                                       op->dims[6], op->dims[7],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_HSTU_ATTN_BWD: {
            RtSlot *sdo = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sq  = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sk  = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sv  = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *so  = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *sb  = (op->refs[5].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            if (!sdo || !sq || !sk || !sv || !so || (op->refs[5].kind != REF_NONE && !sb)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_hstu_attn_bwd(st, sdo, sq, sk, sv, so, sb,
                                       op->dims[0], op->dims[1], op->dims[2], op->dims[3],
                                       op->dims[4], op->dims[5], op->fparams[0],
                                       op->dims[6], op->dims[7],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_TBE_FWD: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *spsw = (op->refs[4].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            if (!sw || !sro || !si || !sbo || (op->refs[4].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_tbe_fwd(st, sw, sro, si, sbo, spsw,
                                 op->dims[0], op->dims[1], op->dims[2], (int)op->dims[3],
                                 out_h, errcode, errbuf, errsz);
        }
        case POP_TBE_BWD_ADAGRAD: {
            RtSlot *sw = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sa = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sd = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            RtSlot *spsw = (op->refs[6].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[6], reg_h, in_slots);
            if (!sw || !sa || !sd || !sro || !si || !sbo || (op->refs[6].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            int64_t active_rows = 0;
            if (!rt_op_tbe_bwd_adagrad_core(st, sw, sa, sd, sro, si, sbo, spsw,
                                            op->dims[0], op->dims[1], op->dims[2],
                                            op->fparams[0], op->fparams[1], op->fparams[2],
                                            (int)op->dims[3], true, NULL, NULL, &active_rows,
                                            errcode, errbuf, errsz)) {
                return false;
            }
            if ((op->refs[0].kind != REF_REG || op->refs[1].kind != REF_REG) && mutated_ext) {
                *mutated_ext = true;
            }
            int cslot = rt_alloc_slot(st, DT_I64, 1, out_h, errbuf, errsz);
            if (cslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
            *(int64_t *)st->slots[cslot].host_ptr = active_rows;
            return true;
        }
        case POP_TBE_QUANT_FWD: {
            RtSlot *sq = rt_plan_resolve_slot(st, &op->refs[0], reg_h, in_slots);
            RtSlot *sp = rt_plan_resolve_slot(st, &op->refs[1], reg_h, in_slots);
            RtSlot *sro = rt_plan_resolve_slot(st, &op->refs[2], reg_h, in_slots);
            RtSlot *si = rt_plan_resolve_slot(st, &op->refs[3], reg_h, in_slots);
            RtSlot *sbo = rt_plan_resolve_slot(st, &op->refs[4], reg_h, in_slots);
            RtSlot *spsw = (op->refs[5].kind == REF_NONE) ? NULL : rt_plan_resolve_slot(st, &op->refs[5], reg_h, in_slots);
            if (!sq || !sp || !sro || !si || !sbo || (op->refs[5].kind != REF_NONE && !spsw)) {
                strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale handle"); return false;
            }
            return rt_op_tbe_quant_fwd(st, sq, sp, sro, si, sbo, spsw,
                                       op->dims[0], op->dims[1], op->dims[2],
                                       (int)op->dims[3], (int)op->dims[4],
                                       out_h, errcode, errbuf, errsz);
        }
        case POP_KERNEL_LAUNCH: {
            const RtPlanKernelLaunch *kl = op->klaunch;
            if (!kl || kl->kid <= 0 || kl->kid >= RT_MAX_KERNELS || !st->kernels[kl->kid].in_use) {
                strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "plan kernel no longer loaded"); return false;
            }
            AlienArg kargs[48];
            int kslots[48];
            memset(kargs, 0, sizeof(kargs));
            memset(kslots, 0, sizeof(kslots));
            bool writes_ext = false;
            for (int a = 0; a < kl->nargs; ++a) {
                const RtPlanKernelArg *pa = &kl->args[a];
                if (pa->arg_kind == 3) {
                    kargs[a] = pa->scalar;
                    kslots[a] = 0;
                } else {
                    RtSlot *sl = rt_plan_resolve_slot(st, &pa->ref, reg_h, in_slots);
                    if (!sl) { strcpy(errcode, "ERR_STALE_HANDLE"); snprintf(errbuf, errsz, "stale kernel arg handle"); return false; }
                    if (sl->dtype != pa->dtype) {
                        strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "kernel arg dtype mismatch"); return false;
                    }
                    kargs[a].kind = pa->arg_kind;
                    kargs[a].dtype = (int32_t)pa->dtype;
                    kargs[a].ptr = sl->is_cuda ? (void *)(uintptr_t)sl->dev_ptr : sl->host_ptr;
                    kargs[a].len = sl->numel;
                    kslots[a] = (int)(sl - st->slots);
                    if (pa->writes_ext) writes_ext = true;
                }
            }
            uint32_t eflag = 0;
            bool submitted = false;
            bool ok = rt_kernel_launch(st, kl->kid, kl->gx, kl->gy, kl->gz, kl->bx, kl->by, kl->bz,
                                       kl->checked, false, kl->nargs, kargs, kslots, &eflag, &submitted,
                                       errcode, errbuf, errsz);
            if (submitted && writes_ext && mutated_ext) *mutated_ext = true;
            if (!ok) return false;
            int eslot = rt_alloc_slot(st, DT_U32, 1, out_h, errbuf, errsz);
            if (eslot < 0) { strcpy(errcode, "ERR_OOM"); return false; }
            if (st->is_cuda) {
                if (st->cu.cuMemsetD32Async(st->slots[eslot].dev_ptr, eflag, 1, st->cu.stream) != CUDA_SUCCESS) {
                    rt_free_slot_idx(st, eslot); *out_h = 0; strcpy(errcode, "ERR_CUDA"); return false;
                }
            } else {
                *(uint32_t *)st->slots[eslot].host_ptr = eflag;
            }
            return true;
        }
    }
    strcpy(errcode, "ERR_INTERNAL");
    snprintf(errbuf, errsz, "unknown plan op kind");
    return false;
}

static void handle_plan_run(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    /* V1 <req_id> PLAN_RUN <plan_id> <ni> [in_h...] <nd> [don_h...] */
    if (ntoks < 6) {
        send_err(fd, req_id, 0, "ERR_PARSE", "PLAN_RUN expects plan_id ni ... nd ...");
        return;
    }
    int plan_id = 0;
    uint64_t ni = 0;
    RtCompiledPlan *pl = NULL;
    if (!rt_parse_int(toks[3], &plan_id) || !(pl = rt_plan_lookup(st, plan_id))) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "unknown plan_id");
        return;
    }
    if (!rt_parse_u64(toks[4], &ni) || ni > RT_PLAN_MAX_IO ||
        ni != (uint64_t)pl->n_inputs || ntoks < 6 + (int)ni) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_RUN input count mismatch");
        return;
    }
    /* The daemon's dispatcher serializes invocations; no worker reads scratch outside this call. */
    static RtSlot *in_slots[RT_PLAN_MAX_IO];
    for (uint64_t i = 0; i < ni; ++i) {
        uint64_t h;
        if (!rt_parse_u64(toks[5 + i], &h) || !(in_slots[i] = rt_lookup_handle(st, h))) {
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "invalid PLAN_RUN input handle");
            return;
        }
    }
    uint64_t nd = 0;
    int don_pos = 5 + (int)ni;
    if (!rt_parse_u64(toks[don_pos], &nd) || nd > RT_PLAN_MAX_IO || ntoks != don_pos + 1 + (int)nd) {
        send_err(fd, req_id, 0, "ERR_PARSE", "malformed PLAN_RUN donate handles");
        return;
    }
    uint64_t donate_bits[(RT_MAX_SLOTS + 63) / 64];
    int donate_slots[RT_PLAN_MAX_IO];
    if (nd) memset(donate_bits, 0, sizeof(donate_bits));
    for (uint64_t i = 0; i < nd; ++i) {
        uint64_t h;
        if (!rt_parse_u64(toks[don_pos + 1 + i], &h) || !rt_lookup_handle(st, h)) {
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "invalid PLAN_RUN donate handle");
            return;
        }
        int slot = rt_handle_slot(h);
        uint64_t bit = UINT64_C(1) << (slot % 64);
        if (donate_bits[slot / 64] & bit) {
            send_err(fd, req_id, 0, "ERR_INVALID_ARG", "duplicate donate handle");
            return;
        }
        donate_bits[slot / 64] |= bit;
        donate_slots[i] = slot;
    }

    static uint64_t reg_h[RT_PLAN_MAX_OPS];
    char errcode[64] = {0}, errbuf[256] = {0};
    bool mutated_ext = false;
    int failed_at = 0, n_written = 0;

    for (int i = 0; i < pl->n_ops; ++i) {
        failed_at = i;
        uint64_t out_h = 0;
        errcode[0] = '\0';
        errbuf[0] = '\0';
        bool ok = rt_plan_exec_op(st, &pl->ops[i], reg_h, in_slots, &out_h, &mutated_ext, errcode, errbuf, sizeof(errbuf));
        /* Error paths in delegated ops may already have released their result. */
        reg_h[i] = (ok || rt_lookup_handle(st, out_h)) ? out_h : 0;
        n_written = i + 1;
        if (!ok || !out_h || st->poisoned) goto plan_failed;
        /* On synchronous CPU backend, expire dead intermediates immediately; on async CUDA,
         * defer freeing until after rt_cuda_sync so in-flight device ops never see recycled memory. */
        if (!st->is_cuda) {
            for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) {
                rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                reg_h[j] = 0;
            }
            if (st->poisoned) goto plan_failed;
        }
    }

    if (st->is_cuda && st->cu.loaded) {
        if (rt_cuda_sync(st) != CUDA_SUCCESS) {
            failed_at = pl->n_ops;
            strcpy(errcode, "ERR_CUDA");
            strcpy(errbuf, "CUDA plan commit sync failed");
            goto plan_failed;
        }
        for (int i = 0; i < pl->n_ops; ++i) {
            for (int j = pl->expire_head[i]; j >= 0; j = pl->expire_next[j]) {
                if (reg_h[j]) {
                    rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
                    reg_h[j] = 0;
                }
            }
        }
    }

    if (st->poisoned) {
        failed_at = pl->n_ops;
        goto plan_failed;
    }
    /* Only live slots can alias: both sets were validated in this invocation. */
    if (nd) {
        for (int i = 0; i < pl->n_outputs; ++i) {
            int slot = rt_handle_slot(reg_h[pl->out_regs[i]]);
            if (donate_bits[slot / 64] & (UINT64_C(1) << (slot % 64))) {
                failed_at = pl->n_ops;
                strcpy(errcode, "ERR_INVALID_ARG");
                strcpy(errbuf, "donate handle aliases plan output");
                goto plan_failed;
            }
        }
    }

    for (uint64_t d = 0; d < nd; ++d) {
        rt_free_slot_idx(st, donate_slots[d]);
    }
    if (st->poisoned) {
        failed_at = pl->n_ops;
        strcpy(errcode, "ERR_SESSION_POISONED");
        goto plan_failed;
    }

    static char out_buf[RT_PLAN_MAX_IO * 22 + 16];
    size_t pos = 0;
    out_buf[0] = '\0';
    for (int i = 0; i < pl->n_outputs; ++i) {
        uint64_t oh = reg_h[pl->out_regs[i]];
        RtSlot *os = rt_lookup_handle(st, oh);
        if (os) os->epoch = st->epoch_depth;
        int w = snprintf(out_buf + pos, sizeof(out_buf) - pos, "%s%" PRIu64, i == 0 ? "" : " ", oh);
        if (w > 0 && pos + (size_t)w < sizeof(out_buf)) pos += (size_t)w;
    }
    send_ok(fd, req_id, out_buf);
    return;

plan_failed:
    if (st->is_cuda && st->cu.loaded && !st->poisoned) (void)rt_cuda_sync(st);
    for (int j = 0; j < n_written; ++j) {
        if (reg_h[j]) rt_free_slot_idx(st, rt_handle_slot(reg_h[j]));
    }
    if (mutated_ext || st->poisoned) {
        st->poisoned = true;
        send_err(fd, req_id, failed_at, "ERR_SESSION_POISONED", errbuf[0] ? errbuf : "plan failure");
    } else {
        send_err(fd, req_id, failed_at, errcode[0] ? errcode : "ERR_INTERNAL", errbuf);
    }
}

#endif /* ALIEN_ML_RT_PLAN_H */
