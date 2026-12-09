/* AMPK PLAN and MEMPLAN structural validation (Sections 6.1 to 6.3, Appendix A.5 and A.6). Every count comes from
 * the accepted prefix, whose caps keep every product below 2^48. The order of the checks is part of the contract
 * with lib/ml_mobile/ampk_plan_check.aln: for a package with one defect both report the same AMPK_CHK_* id. */
#include "ampk_internal.h"
#include "ampk_plan.h"

/* The PLAN header: counts equal to META's, the reserved word zero and the exact length (which the prefix check
 * also requires of the descriptor, so a section shorter or longer than its descriptor fails here). */
static int check_plan_header(const uint8_t *p, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    if (len < 16) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, 16);
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), nv = ampk_le32(p + AMPK_P_VIEWS);
    if (np != ampk_meta32(pi, AMPK_M_PROGRAM_COUNT)) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, AMPK_P_PROGRAMS);
    if (no != ampk_meta32(pi, AMPK_M_OP_COUNT)) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, AMPK_P_OPS);
    if (nv != ampk_meta32(pi, AMPK_M_VIEW_COUNT)) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, AMPK_P_VIEWS);
    if (ampk_le32(p + AMPK_P_RESERVED) != 0) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, AMPK_P_RESERVED);
    if (len != 16u + 16u * (uint64_t)np + 32u * (uint64_t)nv + 64u * (uint64_t)no) return ampk_reject(d, AMPK_CHK_PLAN_HEADER, 16);
    return AMPK_OK;
}

/* The programs of each model kind (bit k - 1 for program kind k): text STEP; Whisper STEP and AUDIO_ENCODE; VAD
 * VAD_STEP; vision IMAGE_ENCODE. */
static uint32_t kind_programs(uint32_t kind) {
    switch (kind) {
        case AMPK_KIND_TEXT: return 1u;
        case AMPK_KIND_WHISPER: return 3u;
        case AMPK_KIND_VAD: return 4u;
        case AMPK_KIND_VISION: return 8u;
        default: return 0;
    }
}

/* Program descriptors (Appendix A.5): kinds 1..4 each at most once, nonempty op ranges inside the op table and
 * disjoint from every earlier descriptor's (in any order), together covering every op (an op outside every program
 * could not be checked against a program's allowlist), and exactly the model kind's program set. */
static int check_programs(const uint8_t *p, const ampk_prefix_info *pi, ampk_diag *d) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), total = 0, seen = 0;
    for (uint32_t i = 0; i < np; i++) {
        const uint8_t *e = p + 16 + 16u * i;
        uint32_t k = ampk_le32(e + AMPK_PG_KIND), first = ampk_le32(e + AMPK_PG_FIRST), count = ampk_le32(e + AMPK_PG_COUNT);
        if (k < AMPK_PROG_STEP || k > AMPK_PROG_IMAGE_ENCODE || ampk_le32(e + AMPK_PG_RESERVED) != 0 || count == 0) {
            return ampk_reject(d, AMPK_CHK_PROGRAM, i);
        }
        if (first > no || count > no - first) return ampk_reject(d, AMPK_CHK_PROGRAM_COVER, i);
        for (uint32_t j = 0; j < i; j++) {
            const uint8_t *f = p + 16 + 16u * j;
            uint32_t f0 = ampk_le32(f + AMPK_PG_FIRST), fc = ampk_le32(f + AMPK_PG_COUNT);
            if (first < f0 + fc && f0 < first + count) return ampk_reject(d, AMPK_CHK_PROGRAM_COVER, i);
        }
        if ((seen & (1u << (k - 1))) != 0) return ampk_reject(d, AMPK_CHK_PROGRAM_SET, k);
        seen |= 1u << (k - 1);
        total += count;
    }
    if (total != no) return ampk_reject(d, AMPK_CHK_PROGRAM_COVER, np);
    uint32_t want = kind_programs(ampk_meta32(pi, AMPK_M_MODEL_KIND));
    for (uint32_t k = 1; k <= 4; k++) {
        if (((seen ^ want) & (1u << (k - 1))) != 0) return ampk_reject(d, AMPK_CHK_PROGRAM_SET, k);
    }
    return AMPK_OK;
}

/* The logical row count (dimensions 1 to 3) and, for layout 0, the row size in bytes of tensor id. */
static void tensor_rows(const uint8_t *ts, uint32_t id, uint64_t *rows, uint64_t *row_bytes) {
    const uint8_t *e = ts + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * id;
    uint32_t elems = 1, bytes = 1;
    ampk_block_geometry(ampk_le16(e + 4), &elems, &bytes);
    *rows = (uint64_t)ampk_le32(e + 20) * ampk_le32(e + 24) * ampk_le32(e + 28);
    *row_bytes = (uint64_t)(ampk_le32(e + 16) / elems) * bytes;
}

/* The byte geometry of view v (Section 6.2): a buffer view has 1 <= row bytes <= stride and an offset below 2^48;
 * a view of a layout 1 to 3 tensor names the whole tensor (offset, stride and row bytes zero, the tensor's row
 * count); a layout 0 view has stride and row bytes equal to the tensor's row size and a row range inside it. */
static int view_bytes_ok(const uint8_t *v, const uint8_t *ts, int tensor, uint32_t id, uint32_t rows) {
    uint32_t stride = ampk_le32(v + AMPK_V_STRIDE), rb = ampk_le32(v + AMPK_V_ROW_BYTES);
    uint64_t off = ampk_le64(v + AMPK_V_OFFSET), trows, row_size;
    if (!tensor) return rb != 0 && rb <= stride && off < AMPK_VALUE_LIMIT;
    tensor_rows(ts, id, &trows, &row_size);
    if (ampk_le16(ts + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * id + 6) != AMPK_LAYOUT_GGUF) {
        return off == 0 && stride == 0 && rb == 0 && rows == trows;
    }
    return stride == row_size && rb == row_size && off % row_size == 0 && off / row_size <= trows && rows <= trows - off / row_size;
}

/* View records: reserved zero and a known row mode; the target a tensor below the tensor count or a buffer below
 * the buffer count; the row mode and count (a constant count exactly in constant mode, row mode n only in a
 * package with a STEP program, tensor views in constant mode); and the byte geometry of view_bytes_ok. */
static int check_views(const uint8_t *p, const uint8_t *ts, const ampk_prefix_info *pi, ampk_diag *d) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), nv = ampk_le32(p + AMPK_P_VIEWS);
    uint32_t nt = ampk_le32(ts), nbuf = ampk_meta32(pi, AMPK_M_BUFFER_COUNT);
    int has_step = (kind_programs(ampk_meta32(pi, AMPK_M_MODEL_KIND)) & 1u) != 0;
    const uint8_t *v0 = p + 16 + 16u * np;
    for (uint32_t i = 0; i < nv; i++) {
        const uint8_t *v = v0 + 32u * i;
        uint32_t target = ampk_le32(v + AMPK_V_TARGET), mode = ampk_le32(v + AMPK_V_MODE), rows = ampk_le32(v + AMPK_V_ROWS);
        if (ampk_le32(v + AMPK_V_RESERVED) != 0 || mode > AMPK_ROWS_ONE) return ampk_reject(d, AMPK_CHK_VIEW, i);
        int tensor = (target & AMPK_VIEW_TENSOR) != 0;
        uint32_t id = target & ~AMPK_VIEW_TENSOR;
        if (tensor ? id >= nt : id >= nbuf) return ampk_reject(d, AMPK_CHK_VIEW_TARGET, i);
        if ((mode == AMPK_ROWS_CONST ? rows == 0 : rows != 0) || (mode == AMPK_ROWS_N && !has_step) ||
            (tensor && mode != AMPK_ROWS_CONST)) {
            return ampk_reject(d, AMPK_CHK_VIEW_ROWS, i);
        }
        if (!view_bytes_ok(v, ts, tensor, id, rows)) return ampk_reject(d, AMPK_CHK_VIEW_BYTES, i);
    }
    return AMPK_OK;
}

/* The program kind owning op i (one exists once check_programs passed). */
static uint32_t op_program(const uint8_t *p, uint32_t i) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS);
    for (uint32_t j = 0; j < np; j++) {
        const uint8_t *e = p + 16 + 16u * j;
        uint32_t first = ampk_le32(e + AMPK_PG_FIRST), count = ampk_le32(e + AMPK_PG_COUNT);
        if (i >= first && i - first < count) return ampk_le32(e + AMPK_PG_KIND);
    }
    return 0;
}

/* Op record framing: a known opcode, reserved bytes zero, at most six operands, each operand's view id below the
 * view count (the view slots past the operand count are not read), and no row mode n view in an op of a program
 * other than STEP (Section 6.2). */
static int check_op_records(const uint8_t *p, ampk_diag *d) {
    uint32_t np = ampk_le32(p + AMPK_P_PROGRAMS), no = ampk_le32(p + AMPK_P_OPS), nv = ampk_le32(p + AMPK_P_VIEWS);
    const uint8_t *v0 = p + 16 + 16u * np, *o0 = v0 + 32u * (uint64_t)nv;
    for (uint32_t i = 0; i < no; i++) {
        const uint8_t *o = o0 + 64u * i;
        uint32_t opcode = ampk_le16(o + AMPK_O_OPCODE), n = o[AMPK_O_OPERANDS];
        if (opcode < AMPK_OP_EMBED || opcode > AMPK_OP_MAX || n > AMPK_OP_SLOTS || o[AMPK_O_RESERVED8] != 0 ||
            ampk_le16(o + AMPK_O_RESERVED16) != 0) {
            return ampk_reject(d, AMPK_CHK_OP_RECORD, i);
        }
        uint32_t kind = op_program(p, i);
        for (uint32_t s = 0; s < n; s++) {
            uint32_t vid = ampk_le32(o + AMPK_O_VIEWS + 4u * s);
            if (vid >= nv) return ampk_reject(d, AMPK_CHK_OP_RECORD, i);
            if (kind != AMPK_PROG_STEP && ampk_le32(v0 + 32u * vid + AMPK_V_MODE) == AMPK_ROWS_N) return ampk_reject(d, AMPK_CHK_VIEW_ROWS, vid);
        }
    }
    return AMPK_OK;
}

/* The MEMPLAN header: the static region and the counts equal to META's, reserved zero and the exact length (as
 * for PLAN, this also catches a section unlike its descriptor). */
static int check_memplan_header(const uint8_t *m, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    if (len < 16) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, 16);
    uint32_t nb = ampk_le16(m + AMPK_MP_BUFFERS), nr = ampk_le16(m + AMPK_MP_ROLES);
    if (ampk_le64(m + AMPK_MP_REGION) != ampk_le64(pi->meta + AMPK_M_STATIC_REGION)) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, AMPK_MP_REGION);
    if (nb != ampk_meta32(pi, AMPK_M_BUFFER_COUNT)) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, AMPK_MP_BUFFERS);
    if (nr != ampk_meta32(pi, AMPK_M_ROLE_COUNT)) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, AMPK_MP_ROLES);
    if (ampk_le32(m + AMPK_MP_RESERVED) != 0) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, AMPK_MP_RESERVED);
    if (len != 16u + 32u * (uint64_t)nb + 8u * (uint64_t)nr) return ampk_reject(d, AMPK_CHK_MEMPLAN_HEADER, 16);
    return AMPK_OK;
}

/* Buffer entries (predicate 1): ids equal to the index, only the persistent flag, reserved zero, an alignment
 * exponent of 6..14, and a range inside the static region (checked in subtraction form) at an offset its
 * alignment divides. */
static int check_buffers(const uint8_t *m, ampk_diag *d) {
    uint32_t nb = ampk_le16(m + AMPK_MP_BUFFERS);
    uint64_t region = ampk_le64(m + AMPK_MP_REGION);
    for (uint32_t i = 0; i < nb; i++) {
        const uint8_t *b = m + 16 + 32u * i;
        uint32_t align = ampk_le32(b + AMPK_B_ALIGN);
        uint64_t off = ampk_le64(b + AMPK_B_OFFSET), size = ampk_le64(b + AMPK_B_SIZE);
        if (ampk_le32(b + AMPK_B_ID) != i) return ampk_reject(d, AMPK_CHK_BUFFER_ID, i);
        if ((ampk_le32(b + AMPK_B_FLAGS) & ~AMPK_BUF_PERSISTENT) != 0 || ampk_le32(b + AMPK_B_RESERVED) != 0) {
            return ampk_reject(d, AMPK_CHK_BUFFER_FLAGS, i);
        }
        if (align < AMPK_BUF_ALIGN_MIN || align > AMPK_BUF_ALIGN_MAX) return ampk_reject(d, AMPK_CHK_BUFFER_ALIGN, i);
        if (size > region || off > region - size || (off & (((uint64_t)1 << align) - 1)) != 0) {
            return ampk_reject(d, AMPK_CHK_BUFFER_PLACE, i);
        }
    }
    return AMPK_OK;
}

/* The roles each model kind binds (bit r for role r, Appendix A.6): its programs' required roles, plus
 * TOKENIZER_SCRATCH for a text package with a TOKENIZER (whose family is 1, 2 or 3; Whisper's is 4). */
static uint32_t kind_roles(uint32_t kind, int has_tok) {
    uint32_t text = (1u << AMPK_ROLE_TOKENS_IN) | (1u << AMPK_ROLE_LOGITS_OUT) | (1u << AMPK_ROLE_TOKEN_HISTORY) |
                    (1u << AMPK_ROLE_SAMPLER_SCRATCH);
    switch (kind) {
        case AMPK_KIND_TEXT: return text | (has_tok ? 1u << AMPK_ROLE_TOKENIZER_SCRATCH : 0u);
        case AMPK_KIND_WHISPER:
            return text | (1u << AMPK_ROLE_LOGIT_MASK) | (1u << AMPK_ROLE_ENCODER_KV) | (1u << AMPK_ROLE_PCM_IN);
        case AMPK_KIND_VAD:
            return (1u << AMPK_ROLE_PCM_IN) | (1u << AMPK_ROLE_VAD_PROB_OUT) | (1u << AMPK_ROLE_VAD_STATE) |
                   (1u << AMPK_ROLE_VAD_STAGE);
        case AMPK_KIND_VISION: return (1u << AMPK_ROLE_RGB_IN) | (1u << AMPK_ROLE_EMBEDDING_OUT);
        default: return 0;
    }
}

/* The exact size of a role over META (Appendix A.6). */
static uint64_t role_size(uint32_t role, const ampk_prefix_info *pi) {
    uint64_t vocab = ampk_meta32(pi, AMPK_M_VOCAB), head = ampk_meta32(pi, AMPK_M_HEAD_DIM);
    uint64_t kv_row = ampk_meta32(pi, AMPK_M_KV_FORMAT) == AMPK_DT_Q8_0 ? 34u * head / 32u : 2u * head;
    uint64_t image = ampk_meta32(pi, AMPK_M_IMAGE_SIZE);
    switch (role) {
        case AMPK_ROLE_TOKENS_IN: return 4u * (uint64_t)ampk_meta32(pi, AMPK_M_P);
        case AMPK_ROLE_PCM_IN: return 4u * (uint64_t)ampk_meta32(pi, AMPK_M_AUDIO_WINDOW);
        case AMPK_ROLE_RGB_IN: return 3u * image * image;
        case AMPK_ROLE_LOGITS_OUT: return 4u * vocab;
        case AMPK_ROLE_EMBEDDING_OUT: return 4u * (uint64_t)ampk_meta32(pi, AMPK_M_EMBEDDING_OUT);
        case AMPK_ROLE_VAD_PROB_OUT: return 4u;
        case AMPK_ROLE_TOKEN_HISTORY: return 4u * (uint64_t)ampk_meta32(pi, AMPK_M_T_MAX);
        case AMPK_ROLE_ENCODER_KV:
            return 2u * (uint64_t)ampk_meta32(pi, AMPK_M_LAYERS) * ampk_meta32(pi, AMPK_M_KV_HEADS) * ampk_meta32(pi, AMPK_M_T_SRC) * kv_row;
        case AMPK_ROLE_VAD_STATE:
        case AMPK_ROLE_VAD_STAGE: return 4u * (uint64_t)ampk_meta32(pi, AMPK_M_VAD_STATE);
        case AMPK_ROLE_SAMPLER_SCRATCH: return 12u * vocab + (vocab + 7u) / 8u;
        case AMPK_ROLE_TOKENIZER_SCRATCH: return AMPK_TOKENIZER_SCRATCH_BYTES;
        case AMPK_ROLE_LOGIT_MASK: return (vocab + 7u) / 8u;
        default: return 0;
    }
}

/* The role table (predicate 2): entries with a role the kind binds, reserved zero and a buffer below the buffer
 * count, each role once, each buffer bound once, the bound buffer exactly the role's size; then persistence
 * exactly for the bound buffers, and every role the kind requires present. */
static int check_roles(const uint8_t *m, const ampk_prefix_info *pi, ampk_diag *d) {
    uint32_t nb = ampk_le16(m + AMPK_MP_BUFFERS), nr = ampk_le16(m + AMPK_MP_ROLES), seen = 0;
    uint32_t want = kind_roles(ampk_meta32(pi, AMPK_M_MODEL_KIND), pi->idx[AMPK_SEC_TOKENIZER] >= 0);
    uint8_t bound[AMPK_BUFFER_COUNT_MAX / 8] = {0};
    for (uint32_t j = 0; j < nr; j++) {
        const uint8_t *r = m + 16 + 32u * nb + 8u * j;
        uint32_t role = ampk_le16(r + AMPK_R_ROLE), buf = ampk_le32(r + AMPK_R_BUFFER);
        if (role < AMPK_ROLE_TOKENS_IN || role > AMPK_ROLE_MAX || ampk_le16(r + AMPK_R_RESERVED) != 0 || buf >= nb) {
            return ampk_reject(d, AMPK_CHK_ROLE_ENTRY, j);
        }
        if ((want & (1u << role)) == 0) return ampk_reject(d, AMPK_CHK_ROLE_SET, role);
        if ((seen & (1u << role)) != 0) return ampk_reject(d, AMPK_CHK_ROLE_DUPLICATE, j);
        if ((bound[buf / 8] & (1u << (buf % 8))) != 0) return ampk_reject(d, AMPK_CHK_ROLE_SHARED, j);
        seen |= 1u << role;
        bound[buf / 8] |= (uint8_t)(1u << (buf % 8));
        if (ampk_le64(m + 16 + 32u * buf + AMPK_B_SIZE) != role_size(role, pi)) return ampk_reject(d, AMPK_CHK_ROLE_SIZE, j);
    }
    for (uint32_t i = 0; i < nb; i++) {
        uint32_t persistent = ampk_le32(m + 16 + 32u * i + AMPK_B_FLAGS) & AMPK_BUF_PERSISTENT;
        if (persistent != ((bound[i / 8] >> (i % 8)) & 1u)) return ampk_reject(d, AMPK_CHK_ROLE_PERSISTENT, i);
    }
    for (uint32_t role = AMPK_ROLE_TOKENS_IN; role <= AMPK_ROLE_MAX; role++) {
        if ((want & ~seen & (1u << role)) != 0) return ampk_reject(d, AMPK_CHK_ROLE_SET, role);
    }
    return AMPK_OK;
}

int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi,
                       void *work, size_t work_bytes, ampk_diag *d) {
    d->check = AMPK_CHK_OK;
    d->where = 0;
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_PLAN] < 0 || pi->idx[AMPK_SEC_MEMPLAN] < 0 || tensors_len < 16 ||
        ampk_meta32(pi, AMPK_M_BUFFER_COUNT) > AMPK_BUFFER_COUNT_MAX ||
        tensors_len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size ||
        tensors_len != 16u + 64u * (uint64_t)ampk_le32(tensors) + 16u * (uint64_t)ampk_le32(tensors + 4) ||
        work == 0 || work_bytes < ampk_plan_work_bytes(pi)) {
        return AMPK_ERR_ARG; /* not an accepted prefix/TENSORS or insufficient workspace */
    }
    int rc;
    if ((rc = check_plan_header(plan, plan_len, pi, d)) != AMPK_OK) return rc;
    if ((rc = check_programs(plan, pi, d)) != AMPK_OK) return rc;
    if ((rc = check_views(plan, tensors, pi, d)) != AMPK_OK) return rc;
    if ((rc = check_op_records(plan, d)) != AMPK_OK) return rc;
    if ((rc = check_memplan_header(memplan, memplan_len, pi, d)) != AMPK_OK) return rc;
    if ((rc = check_buffers(memplan, d)) != AMPK_OK) return rc;
    if ((rc = check_roles(memplan, pi, d)) != AMPK_OK) return rc;
    return ampk_validate_plan_ops(plan, memplan, tensors, pi, work, work_bytes, d);
}
