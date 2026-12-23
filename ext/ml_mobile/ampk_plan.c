/* AMPK PLAN and MEMPLAN structural validation (Sections 6.1-6.3, Appendix A.5/A.6; mirrors ampk_plan_check.aln). */
#include "ampk_internal.h"
#include "ampk_plan.h"
#define REJ(k, w) ampk_reject(d, AMPK_CHK_##k, (w))
static int check_plan_header(const uint8_t *p, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    if (len < 16) return REJ(PLAN_HEADER, 16);
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), nv = ampk_le32(p + AMPK_P_VIEWS);
    if (np != ampk_meta32(pi, AMPK_M_PROGRAM_COUNT)) return REJ(PLAN_HEADER, AMPK_P_PROGRAMS);
    if (no != ampk_meta32(pi, AMPK_M_OP_COUNT)) return REJ(PLAN_HEADER, AMPK_P_OPS);
    if (nv != ampk_meta32(pi, AMPK_M_VIEW_COUNT)) return REJ(PLAN_HEADER, AMPK_P_VIEWS);
    if (ampk_le32(p + AMPK_P_RESERVED) != 0) return REJ(PLAN_HEADER, AMPK_P_RESERVED);
    return len != 16u + 16u * (uint64_t)np + 32u * (uint64_t)nv + 64u * (uint64_t)no ? REJ(PLAN_HEADER, 16) : AMPK_OK;
}
static uint32_t kind_programs(uint32_t kind) {
    switch (kind) { case AMPK_KIND_TEXT: return 1u; case AMPK_KIND_WHISPER: return 3u; case AMPK_KIND_VAD: return 4u; case AMPK_KIND_VISION: return 8u; default: return 0; }
}
typedef struct { uint32_t first, count; } step_range;
static int check_programs(const uint8_t *p, const ampk_prefix_info *pi, ampk_diag *d, step_range *step) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), total = 0, seen = 0;
    for (uint32_t i = 0; i < np; i++) {
        const uint8_t *e = p + 16 + 16u * i; uint32_t k = ampk_le32(e + AMPK_PG_KIND), first = ampk_le32(e + AMPK_PG_FIRST), count = ampk_le32(e + AMPK_PG_COUNT);
        if (k < AMPK_PROG_STEP || k > AMPK_PROG_IMAGE_ENCODE || ampk_le32(e + AMPK_PG_RESERVED) != 0 || count == 0) { return REJ(PROGRAM, i); }
        if (first > no || count > no - first) return REJ(PROGRAM_COVER, i);
        for (uint32_t j = 0; j < i; j++) { const uint8_t *f = p + 16 + 16u * j; uint32_t f0 = ampk_le32(f + AMPK_PG_FIRST), fc = ampk_le32(f + AMPK_PG_COUNT); if (first < f0 + fc && f0 < first + count) return REJ(PROGRAM_COVER, i); }
        if ((seen & (1u << (k - 1))) != 0) return REJ(PROGRAM_SET, k);
        if (k == AMPK_PROG_STEP) *step = (step_range){first, count};
        seen |= 1u << (k - 1); total += count;
    }
    if (total != no) return REJ(PROGRAM_COVER, np);
    uint32_t want = kind_programs(ampk_meta32(pi, AMPK_M_MODEL_KIND)); for (uint32_t k = 1; k <= 4; k++) if (((seen ^ want) & (1u << (k - 1))) != 0) return REJ(PROGRAM_SET, k);
    return AMPK_OK;
}
static int check_views(const uint8_t *p, const uint8_t *ts, const ampk_prefix_info *pi, ampk_diag *d, int has_step) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), nv = ampk_le32(p + AMPK_P_VIEWS), nt = ampk_le32(ts), nbuf = ampk_meta32(pi, AMPK_M_BUFFER_COUNT);
    const uint8_t *v0 = p + 16 + 16u * np;
    for (uint32_t i = 0; i < nv; i++) {
        const uint8_t *v = v0 + 32u * i; uint32_t target = ampk_le32(v + AMPK_V_TARGET), mode = ampk_le32(v + AMPK_V_MODE), rows = ampk_le32(v + AMPK_V_ROWS);
        if (ampk_le32(v + AMPK_V_RESERVED) != 0 || mode > AMPK_ROWS_ONE) return REJ(VIEW, i);
        int tensor = (target & AMPK_VIEW_TENSOR) != 0; uint32_t id = target & ~AMPK_VIEW_TENSOR;
        if (tensor ? id >= nt : id >= nbuf) return REJ(VIEW_TARGET, i);
        if ((mode == AMPK_ROWS_CONST ? rows == 0 : rows != 0) || (mode == AMPK_ROWS_N && !has_step) || (tensor && mode != AMPK_ROWS_CONST)) { return REJ(VIEW_ROWS, i); }
        const uint8_t *e = tensor ? ts + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * id : NULL;
        if (ampk_view_check(e, tensor ? AMPK_TENSOR_ENTRY : 0, v, AMPK_VIEW_ENTRY)) return REJ(VIEW_BYTES, i);
    }
    return AMPK_OK;
}
/* The unique STEP interval cannot wrap. Test membership without rescanning programs for every op. */
static int check_op_records(const uint8_t *p, ampk_diag *d, step_range step) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), nv = ampk_le32(p + AMPK_P_VIEWS); const uint8_t *v0 = p + 16 + 16u * np, *o0 = v0 + 32u * (uint64_t)nv;
    for (uint32_t i = 0; i < no; i++) {
        const uint8_t *o = o0 + 64u * i; uint32_t opcode = ampk_le16(o + AMPK_O_OPCODE), n = o[AMPK_O_OPERANDS];
        if (opcode < AMPK_OP_EMBED || opcode > AMPK_OP_MAX || n > AMPK_OP_SLOTS || o[AMPK_O_RESERVED8] != 0 || ampk_le16(o + AMPK_O_RESERVED16) != 0) { return REJ(OP_RECORD, i); }
        int outside = i - step.first >= step.count;
        for (uint32_t s = 0; s < n; s++) {
            uint32_t vid = ampk_le32(o + AMPK_O_VIEWS + 4u * s); if (vid >= nv) return ampk_reject(d, AMPK_CHK_OP_RECORD, i);
            if (outside && ampk_le32(v0 + 32u * vid + AMPK_V_MODE) == AMPK_ROWS_N) return REJ(VIEW_ROWS, vid);
        }
    }
    return AMPK_OK;
}
int64_t ampk_view_memory(const uint8_t *m_base, int64_t m_len, const uint8_t *a_base, int64_t a_len,
                         uint8_t *bound_base, int64_t bound_len, int64_t tok);
int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, ampk_diag *d) {
    d->check = AMPK_CHK_OK; d->where = 0;
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_PLAN] < 0 || pi->idx[AMPK_SEC_MEMPLAN] < 0 || tensors_len < 16 || ampk_meta32(pi, AMPK_M_BUFFER_COUNT) > AMPK_BUFFER_COUNT_MAX ||
        tensors_len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size || tensors_len != 16u + 64u * (uint64_t)ampk_le32(tensors) + 16u * (uint64_t)ampk_le32(tensors + 4)) return AMPK_ERR_ARG;
    int rc; step_range step = {0};
    if ((rc = check_plan_header(plan, plan_len, pi, d)) || (rc = check_programs(plan, pi, d, &step)) ||
        (rc = check_views(plan, tensors, pi, d, step.count != 0)) || (rc = check_op_records(plan, d, step))) return rc;
    uint8_t bound[AMPK_BUFFER_COUNT_MAX / 8] = {0};
    int64_t result = ampk_view_memory(memplan, memplan_len, pi->meta, AMPK_META_PREFIX_BYTES,
                                      bound, sizeof bound, pi->idx[AMPK_SEC_TOKENIZER] >= 0);
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
