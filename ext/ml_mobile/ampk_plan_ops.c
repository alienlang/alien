/* AMPK PLAN and MEMPLAN op-signature, dataflow, liveness, initialization, aliasing, scratch, region and
 * canonical-layout validation (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1 to 6.3, Section 7.3 step 6,
 * Appendix A.5, A.6 and A.9). Mirrors lib/ml_mobile/ampk_plan_ops_check.aln rule for rule. */
#include "ampk_internal.h"
#include "ampk_plan.h"

#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

enum { ACC_R = 1, ACC_W = 2, ACC_RW = 3 };
enum { SRC_BUF = 0, SRC_TEN = 1, SRC_TEN_SLICE = 2 };

typedef struct {
    uint32_t vid;
    uint8_t acc;
    uint8_t src;
    uint8_t rep;
    int8_t inplace;
    uint32_t rows1;
    uint32_t rowsN;
    uint32_t row_bytes;
    uint8_t req_role; /* nonzero when slot must target this specific role buffer */
} slot_spec;

typedef struct {
    uint32_t n;
    slot_spec s[AMPK_OP_SLOTS];
    uint64_t scratch;
} op_desc;

typedef struct {
    uint64_t lo;
    uint64_t hi;
    uint32_t tag; /* buffer id during canonical view pass, or alignment exponent during tight-region pass */
    uint32_t pad;
} span_rec;

typedef struct {
    int32_t first_op;
    int32_t last_op;
    uint32_t ref_count;
    uint32_t stride;
    uint32_t max_row_end;
    uint32_t wcount;
    uint64_t prog_max_end;
    uint64_t global_max_end;
    uint8_t rep;
    uint8_t used_ever;
    uint8_t role;
    uint8_t has_subrow;
    uint8_t row_end_ovf;
} buf_state;

typedef struct {
    buf_state *bufs;
    uint32_t *writes; /* nb * AMPK_INIT_RECENT_WRITES view ids */
    span_rec *spans;  /* max(nb, nv) entries */
    uint8_t *vused;   /* nv bytes: bit 0 = used in current prog; bit 1 = written in current prog */
    uint32_t nb;
    uint32_t nv;
    uint32_t nsp;
} work_ctx;

static uint64_t align_up64(uint64_t v, uint64_t a) {
    return (v + a - 1u) & ~(a - 1u);
}

static uint32_t rep_unit(uint8_t rep) {
    switch (rep) {
        case AMPK_REP_F32:
        case AMPK_REP_I32: return 4u;
        case AMPK_REP_F16: return 2u;
        case AMPK_REP_U8: return 1u;
        case AMPK_REP_A8_32: return 36u;
        case AMPK_REP_A8_256: return 276u;
        default: return 0u;
    }
}

static uint32_t a8_bytes(uint32_t k, uint8_t rep) {
    return rep == AMPK_REP_A8_32 ? (k / 32u) * 36u : (k / 256u) * 276u;
}

static int f32_finite_pos(uint32_t bits) {
    return bits != 0u && bits < 0x7F800000u;
}

static uint64_t max_u64(uint64_t a, uint64_t b) {
    return a > b ? a : b;
}

static uint64_t meta_max_k(const ampk_prefix_info *pi) {
    uint64_t e = ampk_meta32(pi, AMPK_M_EMBED), f = ampk_meta32(pi, AMPK_M_FFN);
    uint64_t hd = (uint64_t)ampk_meta32(pi, AMPK_M_HEADS) * ampk_meta32(pi, AMPK_M_HEAD_DIM);
    return max_u64(max_u64(e, max_u64(f, hd)), ampk_meta32(pi, AMPK_M_MEL_BINS));
}

static uint64_t meta_max_n(const ampk_prefix_info *pi) {
    uint64_t e = ampk_meta32(pi, AMPK_M_EMBED), f2 = 2u * (uint64_t)ampk_meta32(pi, AMPK_M_FFN);
    uint64_t qkv = 3u * (uint64_t)ampk_meta32(pi, AMPK_M_HEADS) * ampk_meta32(pi, AMPK_M_HEAD_DIM);
    return max_u64(max_u64(e, f2), max_u64(qkv, ampk_meta32(pi, AMPK_M_EMBEDDING_OUT)));
}

uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi) {
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND);
    uint64_t need = 64u;
    if (kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER || kind == AMPK_KIND_VISION) {
        uint64_t qpk = ampk_meta32(pi, AMPK_M_HEADS) / ampk_meta32(pi, AMPK_M_KV_HEADS);
        uint64_t attn = qpk * (264u + 4u * (uint64_t)ampk_meta32(pi, AMPK_M_HEAD_DIM));
        uint64_t emb = ampk_meta32(pi, AMPK_M_EMBED);
        need = max_u64(need, max_u64(attn, ((emb + 31u) / 32u) * 36u));
    }
    if (kind == AMPK_KIND_WHISPER) {
        uint64_t fft = max_u64(ampk_meta32(pi, AMPK_M_FFT_BINS), 400u);
        uint64_t conv_ch = max_u64(ampk_meta32(pi, AMPK_M_EMBED), ampk_meta32(pi, AMPK_M_MEL_BINS));
        need = max_u64(need, max_u64(4u * fft, 12u * conv_ch)); /* STFT + 2 encoder conv1d (kernel 3) */
    }
    if (kind == AMPK_KIND_VISION) {
        uint64_t ps = ampk_meta32(pi, AMPK_M_PATCH_SIZE);
        need = max_u64(need, 12u * ps * ps); /* PATCH_EMBED gathered 3 x ps x ps patch */
    }
    if (kind == AMPK_KIND_VAD) {
        need = max_u64(need, 4u * max_u64(ampk_meta32(pi, AMPK_M_VAD_STFT), 256u));
        for (uint32_t j = 0; j < 4u; j++) {
            uint64_t ch = ampk_meta32(pi, AMPK_M_VAD_CONV_CHANNELS + 4u * j);
            uint64_t kw = ampk_meta32(pi, AMPK_M_VAD_KERNEL_WIDTHS + 4u * j);
            need = max_u64(need, 4u * ch * kw);
        }
    }
    return align_up64(need, 64u);
}

/* Always strictly within Section 6.3's Region 1 formula 8 * programs * buffers + 256 * buffers + 32 * views,
 * including 7 bytes of leading alignment slack so any non-null caller buffer is alignment-safe. */
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi) {
    size_t nb = (size_t)ampk_meta32(pi, AMPK_M_BUFFER_COUNT);
    size_t nv = (size_t)ampk_meta32(pi, AMPK_M_VIEW_COUNT);
    if (nb == 0u) return 8u;
    size_t nsp = nb > nv ? nb : nv;
    size_t b_sz = (nb * sizeof(buf_state) + 7u) & ~(size_t)7u;
    size_t w_sz = (nb * AMPK_INIT_RECENT_WRITES * sizeof(uint32_t) + 7u) & ~(size_t)7u;
    size_t s_sz = (nsp * sizeof(span_rec) + 7u) & ~(size_t)7u;
    return 7u + b_sz + w_sz + s_sz + nv;
}

static void init_work(work_ctx *wc, void *work, uint32_t nb, uint32_t nv) {
    uintptr_t raw = (uintptr_t)work;
    uint8_t *p = (uint8_t *)((raw + 7u) & ~(uintptr_t)7u);
    size_t nsp = nb > nv ? (size_t)nb : (size_t)nv;
    size_t b_sz = ((size_t)nb * sizeof(buf_state) + 7u) & ~(size_t)7u;
    size_t w_sz = ((size_t)nb * AMPK_INIT_RECENT_WRITES * sizeof(uint32_t) + 7u) & ~(size_t)7u;
    size_t s_sz = (nsp * sizeof(span_rec) + 7u) & ~(size_t)7u;
    wc->bufs = (buf_state *)p;
    wc->writes = (uint32_t *)(p + b_sz);
    wc->spans = (span_rec *)(p + b_sz + w_sz);
    wc->vused = p + b_sz + w_sz + s_sz;
    wc->nb = nb;
    wc->nv = nv;
    wc->nsp = (uint32_t)nsp;
    for (uint32_t i = 0; i < nb; i++) {
        wc->bufs[i].global_max_end = 0u;
        wc->bufs[i].used_ever = 0u;
        wc->bufs[i].role = 0u;
    }
}

/* Predicate 6: Region 3 (KV) and Region 4 (scratch) overflow-checked fit. */
static int check_regions(const ampk_prefix_info *pi, ampk_diag *d) {
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND);
    if (kind == AMPK_KIND_TEXT || kind == AMPK_KIND_WHISPER) {
        uint64_t hd = ampk_meta32(pi, AMPK_M_HEAD_DIM);
        uint64_t kv_row = ampk_meta32(pi, AMPK_M_KV_FORMAT) == AMPK_DT_Q8_0 ? 34u * hd / 32u : 2u * hd;
        uint64_t a = ampk_mul48(2u * (uint64_t)ampk_meta32(pi, AMPK_M_LAYERS), ampk_meta32(pi, AMPK_M_KV_HEADS));
        uint64_t b = ampk_mul48(ampk_meta32(pi, AMPK_M_T_MAX), kv_row);
        if (ampk_mul48(a, b) == UINT64_MAX) return ampk_reject(d, AMPK_CHK_REGIONS, 3u);
    }
    if ((kind == AMPK_KIND_WHISPER || kind == AMPK_KIND_VISION) && ampk_meta32(pi, AMPK_M_T_SRC) < 1u) {
        return ampk_reject(d, AMPK_CHK_REGIONS, 3u);
    }
    if (ampk_mul48(ampk_meta32(pi, AMPK_M_MAX_THREADS), ampk_per_thread_scratch(pi)) == UINT64_MAX) {
        return ampk_reject(d, AMPK_CHK_REGIONS, 4u);
    }
    return AMPK_OK;
}

static uint64_t prog_allowlist(uint32_t prog) {
    uint64_t b = 1u;
    switch (prog) {
        case AMPK_PROG_STEP:
            return (b << 1) | (b << 2) | (b << 3) | (b << 4) | (b << 5) | (b << 6) | (b << 7) | (b << 8) | (b << 9) |
                   (b << 10) | (b << 11) | (b << 17) | (b << 18) | (b << 19) | (b << 20) | (b << 21) | (b << 22) | (b << 28);
        case AMPK_PROG_AUDIO_ENCODE:
            return (b << 3) | (b << 5) | (b << 6) | (b << 7) | (b << 11) | (b << 16) | (b << 17) | (b << 20) |
                   (b << 23) | (b << 24) | (b << 25) | (b << 27);
        case AMPK_PROG_VAD_STEP:
            return (b << 12) | (b << 13) | (b << 14) | (b << 15) | (b << 16) | (b << 25) | (b << 26) | (b << 29);
        case AMPK_PROG_IMAGE_ENCODE:
            return (b << 3) | (b << 5) | (b << 6) | (b << 7) | (b << 11) | (b << 17) | (b << 20) | (b << 30) |
                   (b << 31) | (b << 32) | (b << 33) | (b << 34);
        default: return 0u;
    }
}

static uint8_t role_rep(uint8_t role) {
    switch (role) {
        case AMPK_ROLE_TOKENS_IN:
        case AMPK_ROLE_TOKEN_HISTORY: return AMPK_REP_I32;
        case AMPK_ROLE_RGB_IN:
        case AMPK_ROLE_LOGIT_MASK: return AMPK_REP_U8;
        case AMPK_ROLE_PCM_IN:
        case AMPK_ROLE_LOGITS_OUT:
        case AMPK_ROLE_EMBEDDING_OUT:
        case AMPK_ROLE_VAD_PROB_OUT:
        case AMPK_ROLE_VAD_STATE:
        case AMPK_ROLE_VAD_STAGE: return AMPK_REP_F32;
        default: return AMPK_REP_NONE;
    }
}

static int role_read_allowed(uint8_t role, uint32_t opcode) {
    switch (role) {
        case AMPK_ROLE_TOKENS_IN: return opcode == AMPK_OP_EMBED;
        case AMPK_ROLE_PCM_IN: return opcode == AMPK_OP_REFLECT_PAD || opcode == AMPK_OP_STFT_POWER || opcode == AMPK_OP_CONCAT;
        case AMPK_ROLE_RGB_IN: return opcode == AMPK_OP_IMAGE_NORM;
        case AMPK_ROLE_VAD_STATE: return opcode == AMPK_OP_CONCAT || opcode == AMPK_OP_LSTM;
        default: return 0;
    }
}

static int role_write_allowed(uint8_t role, uint32_t prog) {
    if (prog == AMPK_PROG_IMAGE_ENCODE && role == AMPK_ROLE_EMBEDDING_OUT) return 1;
    if (prog == AMPK_PROG_VAD_STEP && (role == AMPK_ROLE_VAD_PROB_OUT || role == AMPK_ROLE_VAD_STAGE)) return 1;
    return 0;
}

static int ints_zero_from(const uint8_t *o, uint32_t from) {
    for (uint32_t k = from; k < 6u; k++) {
        if (ampk_le32(o + AMPK_O_INTS + 4u * k) != 0u) return 0;
    }
    return 1;
}

static void view_rows_minmax(const uint8_t *v, uint32_t p_max, uint32_t *r1, uint32_t *rN) {
    uint32_t mode = ampk_le32(v + AMPK_V_MODE);
    if (mode == AMPK_ROWS_N) {
        *r1 = 1u;
        *rN = p_max;
    } else if (mode == AMPK_ROWS_ONE) {
        *r1 = 1u;
        *rN = 1u;
    } else {
        uint32_t r = ampk_le32(v + AMPK_V_ROWS);
        *r1 = r;
        *rN = r;
    }
}

static int view_is_tensor(const uint8_t *v) {
    return (ampk_le32(v + AMPK_V_TARGET) & AMPK_VIEW_TENSOR) != 0u;
}

static void tensor_view_info(const uint8_t *v, const uint8_t *ts, uint32_t *dt, uint32_t *layout, uint32_t *d0,
                             uint64_t *vrows, int *is_whole) {
    uint32_t id = ampk_le32(v + AMPK_V_TARGET) & ~AMPK_VIEW_TENSOR;
    const uint8_t *e = ts + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * id;
    *dt = ampk_le16(e + 4);
    *layout = ampk_le16(e + 6);
    *d0 = ampk_le32(e + 16);
    uint64_t trows = (uint64_t)ampk_le32(e + 20) * ampk_le32(e + 24) * ampk_le32(e + 28);
    *vrows = ampk_le32(v + AMPK_V_ROWS);
    *is_whole = (*layout != AMPK_LAYOUT_GGUF) || (ampk_le64(v + AMPK_V_OFFSET) == 0u && *vrows == trows);
}

_Static_assert(AMPK_OP_SLOTS <= 8u && ACC_RW <= 3u && SRC_TEN_SLICE <= 3u &&
               AMPK_REP_A8_256 < 16u && AMPK_ROLE_MAX < 32u,
               "set_slot_p packed metadata bitfield bounds");

#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static void set_slot_p(op_desc *d, uint32_t vid, uint32_t r1, uint32_t rN, uint32_t rb, uint32_t meta) {
    slot_spec *sp = &d->s[meta & 7u];
    sp->vid = vid;
    sp->acc = (uint8_t)((meta >> 3) & 3u);
    sp->src = (uint8_t)((meta >> 5) & 3u);
    sp->rep = (uint8_t)((meta >> 7) & 15u);
    sp->inplace = (int8_t)((int)((meta >> 11) & 15u) - 1);
    sp->req_role = (uint8_t)((meta >> 15) & 31u);
    sp->rows1 = r1;
    sp->rowsN = rN;
    sp->row_bytes = rb;
}
#define set_slot(d, idx, vid, acc, src, rep, inpl, r1, rN, rb, req_role) \
    set_slot_p((d), (vid), (r1), (rN), (rb), \
               ((uint32_t)(idx) & 7u) | (((uint32_t)(acc) & 3u) << 3) | (((uint32_t)(src) & 3u) << 5) | \
               (((uint32_t)(rep) & 15u) << 7) | (((uint32_t)((int)(inpl) + 1) & 15u) << 11) | \
               (((uint32_t)(req_role) & 31u) << 15))

static int check_f32_vec_ten(const uint8_t *v, const uint8_t *ts, uint32_t w) {
    if (!view_is_tensor(v)) return 0;
    uint32_t dt, lay, d0;
    uint64_t vr;
    int whole;
    tensor_view_info(v, ts, &dt, &lay, &d0, &vr, &whole);
    return whole && dt == AMPK_DT_F32 && lay == AMPK_LAYOUT_GGUF && vr == 1u && d0 == w;
}

static int check_f32_mat_ten(const uint8_t *v, const uint8_t *ts, uint32_t d0_want, uint64_t rows_want, int exact) {
    if (!view_is_tensor(v)) return 0;
    uint32_t dt, lay, d0;
    uint64_t vr;
    int whole;
    tensor_view_info(v, ts, &dt, &lay, &d0, &vr, &whole);
    return whole && dt == AMPK_DT_F32 && lay == AMPK_LAYOUT_GGUF && d0 == d0_want && (exact ? vr == rows_want : vr >= rows_want);
}

/* Decode shared elementwise/norm/matmul opcodes 1..11. */
static int decode_core_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts, const ampk_prefix_info *pi,
                          uint32_t prog, op_desc *out) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), n = o[AMPK_O_OPERANDS];
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS), i1 = ampk_le32(o + AMPK_O_INTS + 4u);
    uint32_t f0 = ampk_le32(o + AMPK_O_F32), f1 = ampk_le32(o + AMPK_O_F32 + 4u);
    uint32_t p_max = prog == AMPK_PROG_STEP ? ampk_meta32(pi, AMPK_M_P) : 1u;
    uint32_t emb = ampk_meta32(pi, AMPK_M_EMBED), ffn = ampk_meta32(pi, AMPK_M_FFN);
    uint32_t heads = ampk_meta32(pi, AMPK_M_HEADS), kvh = ampk_meta32(pi, AMPK_M_KV_HEADS), hd = ampk_meta32(pi, AMPK_M_HEAD_DIM);
    uint32_t vocab = ampk_meta32(pi, AMPK_M_VOCAB), tsrc = ampk_meta32(pi, AMPK_M_T_SRC), eps = ampk_meta32(pi, AMPK_M_NORM_EPS);
    uint32_t v[6];
    for (uint32_t k = 0; k < n; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);

    if (op == AMPK_OP_EMBED) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 0u) || f0 != 0u || f1 != 0u || !view_is_tensor(v0 + 32u * v[0])) return 0;
        uint32_t dt, lay, d0; uint64_t vr; int whole;
        tensor_view_info(v0 + 32u * v[0], ts, &dt, &lay, &d0, &vr, &whole);
        if (!whole || d0 != emb || vr != vocab || ampk_le64(v0 + 32u * v[1] + AMPK_V_OFFSET) != 0u) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, (uint32_t)vr, (uint32_t)vr, 0u, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_I32, -1, 1u, p_max, 4u, AMPK_ROLE_TOKENS_IN);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * emb, 0u);
        return 1;
    }
    if (op == AMPK_OP_RMSNORM || op == AMPK_OP_LAYERNORM) {
        int bias = (op == AMPK_OP_LAYERNORM && (fl & AMPK_OPF_BIAS) != 0u);
        uint32_t okf = (op == AMPK_OP_LAYERNORM ? (AMPK_OPF_QUANT_A8_32 | AMPK_OPF_QUANT_A8_256 | AMPK_OPF_BIAS)
                                                : (AMPK_OPF_QUANT_A8_32 | AMPK_OPF_QUANT_A8_256));
        if ((fl & ~okf) != 0u || (fl & 3u) == 3u || n != (bias ? 4u : 3u) || !ints_zero_from(o, 1u) || f0 != eps || f1 != 0u) return 0;
        if (i0 < 1u || (uint64_t)i0 > meta_max_n(pi)) return 0;
        uint8_t orep = (fl & 1u) ? AMPK_REP_A8_32 : (fl & 2u) ? AMPK_REP_A8_256 : AMPK_REP_F32;
        if ((orep == AMPK_REP_A8_32 && i0 % 32u != 0u) || (orep == AMPK_REP_A8_256 && i0 % 256u != 0u)) return 0;
        if (!check_f32_vec_ten(v0 + 32u * v[1], ts, i0) || (bias && !check_f32_vec_ten(v0 + 32u * v[3], ts, i0))) return 0;
        uint32_t r1, rN;
        view_rows_minmax(v0 + 32u * v[0], p_max, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, orep, orep == AMPK_REP_F32 ? 0 : -1, r1, rN, orep == AMPK_REP_F32 ? 4u * i0 : a8_bytes(i0, orep), 0u);
        if (bias) set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_HEAD_RMSNORM) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != eps || f1 != 0u || (i0 != heads && i0 != kvh)) return 0;
        if (!check_f32_vec_ten(v0 + 32u * v[1], ts, hd)) return 0;
        set_slot(out, 0, v[0], ACC_RW, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * i0 * hd, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_QUANT_A8) {
        if ((fl & ~3u) != 0u || fl == 0u || fl == 3u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u) return 0;
        uint8_t orep = (fl & 1u) ? AMPK_REP_A8_32 : AMPK_REP_A8_256;
        if (i0 < 1u || (uint64_t)i0 > meta_max_k(pi) || i0 % (orep == AMPK_REP_A8_32 ? 32u : 256u) != 0u) return 0;
        uint32_t r1, rN;
        view_rows_minmax(v0 + 32u * v[0], p_max, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, orep, -1, r1, rN, a8_bytes(i0, orep), 0u);
        return 1;
    }
    if (op == AMPK_OP_MATMUL) {
        int bias = (fl & AMPK_OPF_BIAS) != 0u;
        if ((fl & ~AMPK_OPF_BIAS) != 0u || n != (bias ? 4u : 3u) || !ints_zero_from(o, 0u) || f0 != 0u || f1 != 0u) return 0;
        if (!view_is_tensor(v0 + 32u * v[0])) return 0;
        uint32_t dt, lay, k; uint64_t nr; int whole;
        tensor_view_info(v0 + 32u * v[0], ts, &dt, &lay, &k, &nr, &whole);
        if (k < 1u || (uint64_t)k > meta_max_k(pi) || nr < 1u || nr > meta_max_n(pi)) return 0;
        /* Section 6.2: row slices are allowed only for layout-0 F32 and F16 tensors. */
        if (!whole && !(lay == AMPK_LAYOUT_GGUF && (dt == AMPK_DT_F32 || dt == AMPK_DT_F16))) return 0;
        if (bias && !check_f32_vec_ten(v0 + 32u * v[3], ts, (uint32_t)nr)) return 0;
        uint8_t irep = (dt == AMPK_DT_F32 || dt == AMPK_DT_F16) ? AMPK_REP_F32
                       : (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) ? AMPK_REP_A8_32 : AMPK_REP_A8_256;
        uint32_t r1, rN;
        view_rows_minmax(v0 + 32u * v[1], p_max, &r1, &rN);
        /* Section 6.1: outside STEP, MATMUL rows must be 1 or META's T_src. */
        if (prog != AMPK_PROG_STEP && (r1 != rN || (r1 != 1u && r1 != tsrc))) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_TEN_SLICE, AMPK_REP_NONE, -1, (uint32_t)nr, (uint32_t)nr, 0u, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, irep, -1, r1, rN, irep == AMPK_REP_F32 ? 4u * k : a8_bytes(k, irep), 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * (uint32_t)nr, 0u);
        if (bias) set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_ADD || op == AMPK_OP_MUL) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || (uint64_t)i0 > meta_max_n(pi)) return 0;
        uint32_t r1, rN;
        view_rows_minmax(v0 + 32u * v[0], p_max, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, 0, r1, rN, 4u * i0, 0u);
        return 1;
    }
    if (op == AMPK_OP_SILU || op == AMPK_OP_GELU) {
        int gelu = (op == AMPK_OP_GELU);
        if (fl != 0u || n != 2u || !ints_zero_from(o, gelu ? 2u : 1u) || f0 != 0u || f1 != 0u) return 0;
        if (i0 < 1u || (uint64_t)i0 > meta_max_n(pi) || (gelu && i1 > 2u)) return 0;
        uint32_t r1, rN;
        view_rows_minmax(v0 + 32u * v[0], p_max, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, 0, r1, rN, 4u * i0, 0u);
        return 1;
    }
    if (op == AMPK_OP_SWIGLU) {
        if ((fl & ~3u) != 0u || fl == 3u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > ffn) return 0;
        uint8_t orep = (fl & 1u) ? AMPK_REP_A8_32 : (fl & 2u) ? AMPK_REP_A8_256 : AMPK_REP_F32;
        if ((orep == AMPK_REP_A8_32 && i0 % 32u != 0u) || (orep == AMPK_REP_A8_256 && i0 % 256u != 0u)) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 8u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, orep, -1, 1u, p_max, orep == AMPK_REP_F32 ? 4u * i0 : a8_bytes(i0, orep), 0u);
        return 1;
    }
    return 0;
}

/* Decode sequence/attention/logits opcodes 17..22 and 28. */
static int decode_seq_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts, const ampk_prefix_info *pi,
                         uint32_t prog, op_desc *out) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), n = o[AMPK_O_OPERANDS];
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS), i1 = ampk_le32(o + AMPK_O_INTS + 4u);
    uint32_t f0 = ampk_le32(o + AMPK_O_F32), f1 = ampk_le32(o + AMPK_O_F32 + 4u);
    uint32_t p_max = prog == AMPK_PROG_STEP ? ampk_meta32(pi, AMPK_M_P) : 1u;
    uint32_t emb = ampk_meta32(pi, AMPK_M_EMBED), heads = ampk_meta32(pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(pi, AMPK_M_KV_HEADS), hd = ampk_meta32(pi, AMPK_M_HEAD_DIM);
    uint32_t vocab = ampk_meta32(pi, AMPK_M_VOCAB), tmax = ampk_meta32(pi, AMPK_M_T_MAX), tsrc = ampk_meta32(pi, AMPK_M_T_SRC);
    uint32_t v[6];
    for (uint32_t k = 0; k < n; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);

    if (op == AMPK_OP_POS_EMBED) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 0u) || f0 != 0u || f1 != 0u) return 0;
        uint64_t nr = prog == AMPK_PROG_STEP ? tmax : tsrc;
        if (!check_f32_mat_ten(v0 + 32u * v[1], ts, emb, nr, 0)) return 0;
        /* In STEP rows are mode n (1..P <= T_max); outside STEP rows are exactly T_src (<= table rows). */
        uint32_t r1 = prog == AMPK_PROG_STEP ? 1u : tsrc;
        uint32_t rN = prog == AMPK_PROG_STEP ? p_max : tsrc;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * emb, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, (uint32_t)nr, (uint32_t)nr, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, 0, r1, rN, 4u * emb, 0u);
        return 1;
    }
    if (op == AMPK_OP_ROPE) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 2u) || f0 != 0u || f1 != 0u) return 0;
        if ((i0 != heads && i0 != kvh) || i1 != ampk_meta32(pi, AMPK_M_ROPE_MODE)) return 0;
        if (!check_f32_mat_ten(v0 + 32u * v[1], ts, hd / 2u, tmax, 0) || !check_f32_mat_ten(v0 + 32u * v[2], ts, hd / 2u, tmax, 0)) return 0;
        set_slot(out, 0, v[0], ACC_RW, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * i0 * hd, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, tmax, tmax, 0u, 0u);
        set_slot(out, 2, v[2], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, tmax, tmax, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_KV_WRITE) {
        int fused = (fl & AMPK_OPF_FUSED_ROPE) != 0u;
        if ((fl & ~AMPK_OPF_FUSED_ROPE) != 0u || n != (fused ? 4u : 2u) || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u) return 0;
        if (i0 >= ampk_meta32(pi, AMPK_M_LAYERS)) return 0;
        if (fused && (!check_f32_mat_ten(v0 + 32u * v[2], ts, hd / 2u, tmax, 0) || !check_f32_mat_ten(v0 + 32u * v[3], ts, hd / 2u, tmax, 0))) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * kvh * hd, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * kvh * hd, 0u);
        if (fused) {
            set_slot(out, 2, v[2], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, tmax, tmax, 0u, 0u);
            set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, tmax, tmax, 0u, 0u);
        }
        return 1;
    }
    if (op == AMPK_OP_ATTN) {
        if (fl != 0u || !ints_zero_from(o, 2u) || !f32_finite_pos(f0) || f1 != 0u) return 0;
        out->scratch = (uint64_t)(heads / kvh) * (264u + 4u * (uint64_t)hd);
        if (i1 == 0u) {
            if (n != 2u || i0 >= ampk_meta32(pi, AMPK_M_LAYERS)) return 0;
            set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * heads * hd, 0u);
            set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, 0, 1u, p_max, 4u * heads * hd, 0u);
            return 1;
        }
        if (i1 == 1u) {
            if (n != 4u || i0 != 0u || tsrc < 1u) return 0;
            set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * heads * hd, 0u);
            set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * kvh * hd, 0u);
            set_slot(out, 2, v[2], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * kvh * hd, 0u);
            set_slot(out, 3, v[3], ACC_W, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * heads * hd, 0u);
            return 1;
        }
        return 0;
    }
    if (op == AMPK_OP_LOGITS) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 0u) || f0 != 0u || f1 != 0u || !view_is_tensor(v0 + 32u * v[1])) return 0;
        uint32_t dt, lay, d0; uint64_t vr; int whole;
        tensor_view_info(v0 + 32u * v[1], ts, &dt, &lay, &d0, &vr, &whole);
        if (!whole || d0 != emb || vr != vocab) return 0;
        if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) out->scratch = a8_bytes(emb, AMPK_REP_A8_32);
        else if (dt == AMPK_DT_Q4_K || dt == AMPK_DT_Q6_K) out->scratch = a8_bytes(emb, AMPK_REP_A8_256);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * emb, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, vocab, vocab, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_LOGIT_RULES) return fl == 0u && n == 0u && ints_zero_from(o, 0u) && f0 == 0u && f1 == 0u;
    if (op == AMPK_OP_CROSS_ATTN) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || !f32_finite_pos(f0) || f1 != 0u) return 0;
        if (i0 >= ampk_meta32(pi, AMPK_M_LAYERS) || tsrc < 1u) return 0;
        out->scratch = (uint64_t)(heads / kvh) * (264u + 4u * (uint64_t)hd);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, p_max, 4u * heads * hd, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, 0, 1u, p_max, 4u * heads * hd, 0u);
        return 1;
    }
    return 0;
}

/* Decode speech/VAD opcodes 12..16, 23..27, 29. */
static int decode_speech_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts, const ampk_prefix_info *pi, op_desc *out) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), n = o[AMPK_O_OPERANDS];
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS), i1 = ampk_le32(o + AMPK_O_INTS + 4u), i2 = ampk_le32(o + AMPK_O_INTS + 8u);
    uint32_t i3 = ampk_le32(o + AMPK_O_INTS + 12u), i4 = ampk_le32(o + AMPK_O_INTS + 16u), i5 = ampk_le32(o + AMPK_O_INTS + 20u);
    uint32_t f0 = ampk_le32(o + AMPK_O_F32), f1 = ampk_le32(o + AMPK_O_F32 + 4u);
    uint32_t v[6];
    for (uint32_t k = 0; k < n; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);

    if (op == AMPK_OP_RELU || op == AMPK_OP_SIGMOID) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > 65536u) return 0;
        uint32_t r1, rN; view_rows_minmax(v0 + 32u * v[0], 1u, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, 0, r1, rN, 4u * i0, 0u);
        return 1;
    }
    if (op == AMPK_OP_COPY) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 4u || i0 > 262144u || i0 % 4u != 0u) return 0;
        uint32_t r1, rN; view_rows_minmax(v0 + 32u * v[0], 1u, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, -1, r1, rN, i0, 0u);
        return 1;
    }
    if (op == AMPK_OP_CONCAT) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 2u) || f0 != 0u || f1 != 0u) return 0;
        if (i0 < 4u || i1 < 4u || i0 > 262144u || i1 > 262144u || i0 % 4u != 0u || i1 % 4u != 0u) return 0;
        uint32_t r1, rN; view_rows_minmax(v0 + 32u * v[0], 1u, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, i0, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, i1, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, r1, rN, i0 + i1, 0u);
        return 1;
    }
    if (op == AMPK_OP_REFLECT_PAD) {
        int zero_r = (fl & AMPK_OPF_PAD_ZERO_R) != 0u;
        if ((fl & ~AMPK_OPF_PAD_ZERO_R) != 0u || n != 2u || !ints_zero_from(o, 3u) || f0 != 0u || f1 != 0u) return 0;
        if (i0 < 1u || i0 > 480000u || i1 >= i0 || (zero_r ? i2 > 480000u : i2 >= i0)) return 0;
        uint32_t r1, rN; view_rows_minmax(v0 + 32u * v[0], 1u, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * (i0 + i1 + i2), 0u);
        return 1;
    }
    if (op == AMPK_OP_STFT_POWER) {
        uint32_t fft = ampk_meta32(pi, AMPK_M_FFT_BINS);
        if (fl != 0u || (n != 3u && n != 4u) || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > 4096u) return 0;
        if (!check_f32_mat_ten(v0 + 32u * v[1], ts, 400u, 1u, 0)) return 0;
        if (n == 4u && !check_f32_mat_ten(v0 + 32u * v[3], ts, 400u, 2u, 0)) return 0;
        uint32_t need_samples = (i0 - 1u) * 160u + 400u; /* 400-sample FFT window, hop 160 */
        out->scratch = 4u * 400u;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * need_samples, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, i0, i0, 4u * fft, 0u);
        if (n == 4u) set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 2u, 2u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_MEL_LOG) {
        uint32_t fft = ampk_meta32(pi, AMPK_M_FFT_BINS), mel = ampk_meta32(pi, AMPK_M_MEL_BINS);
        if (fl != 0u || n != 3u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > 4096u) return 0;
        if (!check_f32_mat_ten(v0 + 32u * v[1], ts, fft, mel, 1)) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, i0, i0, 4u * fft, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, mel, mel, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, i0, i0, 4u * mel, 0u);
        return 1;
    }
    if (op == AMPK_OP_CONV1D) {
        int bias = (fl & AMPK_OPF_BIAS) != 0u;
        uint32_t pad = (fl & AMPK_OPF_CONV_PAD1) != 0u ? 2u : 0u; /* total zero frames, one per side */
        if ((fl & ~(AMPK_OPF_BIAS | AMPK_OPF_CONV_PAD1)) != 0u || n != (bias ? 4u : 3u) || f0 != 0u || f1 != 0u) return 0;
        if (i0 < 1u || i1 < 1u || i2 < 1u || i3 < 1u || i4 < 1u || i4 + pad < i2 || i5 < 1u || i0 > 2048u || i1 > 2048u || i2 > 1024u || i4 > 4096u) return 0;
        if (i5 != (i4 + pad - i2) / i3 + 1u || !check_f32_mat_ten(v0 + 32u * v[1], ts, i0 * i2, i1, 1)) return 0;
        if (bias && !check_f32_vec_ten(v0 + 32u * v[3], ts, i1)) return 0;
        out->scratch = 4u * (uint64_t)i0 * i2;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, i4, i4, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, i1, i1, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, i5, i5, 4u * i1, 0u);
        if (bias) set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_MAGNITUDE) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > 1024u) return 0;
        uint32_t r1, rN; view_rows_minmax(v0 + 32u * v[0], 1u, &r1, &rN);
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 8u * i0, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, -1, r1, rN, 4u * i0, 0u);
        return 1;
    }
    if (op == AMPK_OP_CROSS_KV) {
        uint32_t kvh = ampk_meta32(pi, AMPK_M_KV_HEADS), hd = ampk_meta32(pi, AMPK_M_HEAD_DIM), tsrc = ampk_meta32(pi, AMPK_M_T_SRC);
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 >= ampk_meta32(pi, AMPK_M_LAYERS) || tsrc < 1u) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * kvh * hd, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * kvh * hd, 0u);
        return 1;
    }
    if (op == AMPK_OP_LSTM) {
        uint32_t hid = ampk_meta32(pi, AMPK_M_VAD_LSTM_HIDDEN);
        int bias = (fl & AMPK_OPF_BIAS) != 0u;
        if ((fl & ~AMPK_OPF_BIAS) != 0u || n != (bias ? 6u : 5u) || !ints_zero_from(o, 2u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 > 1024u || i1 != hid) return 0;
        if (!check_f32_mat_ten(v0 + 32u * v[2], ts, i0 + hid, 4u * hid, 1)) return 0;
        if (bias && !check_f32_vec_ten(v0 + 32u * v[5], ts, 4u * hid)) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * i0, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 8u * hid, AMPK_ROLE_VAD_STATE);
        set_slot(out, 2, v[2], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 4u * hid, 4u * hid, 0u, 0u);
        set_slot(out, 3, v[3], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * hid, 0u);
        set_slot(out, 4, v[4], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 8u * hid, AMPK_ROLE_VAD_STAGE);
        if (bias) set_slot(out, 5, v[5], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    return 0;
}

/* Decode vision opcodes 30..34. */
static int decode_vision_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts, const ampk_prefix_info *pi, op_desc *out) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), n = o[AMPK_O_OPERANDS];
    uint32_t i0 = ampk_le32(o + AMPK_O_INTS), f0 = ampk_le32(o + AMPK_O_F32), f1 = ampk_le32(o + AMPK_O_F32 + 4u);
    uint32_t im = ampk_meta32(pi, AMPK_M_IMAGE_SIZE), ps = ampk_meta32(pi, AMPK_M_PATCH_SIZE);
    uint32_t emb = ampk_meta32(pi, AMPK_M_EMBED), tsrc = ampk_meta32(pi, AMPK_M_T_SRC);
    uint32_t heads = ampk_meta32(pi, AMPK_M_HEADS), hd = ampk_meta32(pi, AMPK_M_HEAD_DIM), out_d = ampk_meta32(pi, AMPK_M_EMBEDDING_OUT);
    uint32_t v[6];
    for (uint32_t k = 0; k < n; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);

    if (op == AMPK_OP_IMAGE_NORM) {
        uint32_t pix = 3u * im * im;
        if (fl != 0u || n != 2u || !ints_zero_from(o, 0u) || f0 != 0u || f1 != 0u) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_U8, -1, 1u, 1u, pix, AMPK_ROLE_RGB_IN);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * pix, 0u);
        return 1;
    }
    if (op == AMPK_OP_PATCH_EMBED) {
        int bias = (fl & AMPK_OPF_BIAS) != 0u;
        uint32_t side = im / ps, grid = side * side;
        if ((fl & ~AMPK_OPF_BIAS) != 0u || n != (bias ? 4u : 3u) || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u) return 0;
        if (im < ps || i0 < 1u || i0 > grid || (i0 != tsrc && i0 + 1u != tsrc)) return 0;
        if (!check_f32_mat_ten(v0 + 32u * v[1], ts, 3u * ps * ps, emb, 1)) return 0;
        if (bias && !check_f32_vec_ten(v0 + 32u * v[3], ts, emb)) return 0;
        out->scratch = 12u * (uint64_t)ps * ps;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * 3u * im * im, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, emb, emb, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, i0, i0, 4u * emb, 0u);
        if (bias) set_slot(out, 3, v[3], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        return 1;
    }
    if (op == AMPK_OP_CLS_PREPEND) {
        if (fl != 0u || n != 3u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 < 1u || i0 + 1u != tsrc) return 0;
        if (!check_f32_vec_ten(v0 + 32u * v[1], ts, emb)) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, i0, i0, 4u * emb, 0u);
        set_slot(out, 1, v[1], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
        set_slot(out, 2, v[2], ACC_W, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * emb, 0u);
        return 1;
    }
    if (op == AMPK_OP_POOL) {
        if (fl != 0u || !ints_zero_from(o, 1u) || f1 != 0u) return 0;
        if (i0 <= 1u) {
            if (n != 2u || f0 != 0u) return 0;
            set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * emb, 0u);
            set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * emb, 0u);
            return 1;
        }
        if (i0 == 2u) {
            if (n != 4u || !f32_finite_pos(f0) || !check_f32_vec_ten(v0 + 32u * v[0], ts, heads * hd)) return 0;
            out->scratch = 264u + 4u * (uint64_t)hd;
            set_slot(out, 0, v[0], ACC_R, SRC_TEN, AMPK_REP_NONE, -1, 1u, 1u, 0u, 0u);
            set_slot(out, 1, v[1], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * heads * hd, 0u);
            set_slot(out, 2, v[2], ACC_R, SRC_BUF, AMPK_REP_F32, -1, tsrc, tsrc, 4u * heads * hd, 0u);
            set_slot(out, 3, v[3], ACC_W, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * heads * hd, 0u);
            return 1;
        }
        return 0;
    }
    if (op == AMPK_OP_L2_NORM) {
        if (fl != 0u || n != 2u || !ints_zero_from(o, 1u) || f0 != 0u || f1 != 0u || i0 != out_d) return 0;
        set_slot(out, 0, v[0], ACC_R, SRC_BUF, AMPK_REP_F32, -1, 1u, 1u, 4u * out_d, 0u);
        set_slot(out, 1, v[1], ACC_W, SRC_BUF, AMPK_REP_F32, 0, 1u, 1u, 4u * out_d, 0u);
        return 1;
    }
    return 0;
}

static int decode_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts, const ampk_prefix_info *pi,
                     uint32_t prog, op_desc *out) {
    out->n = o[AMPK_O_OPERANDS];
    out->scratch = 0u;
    return decode_core_op(o, v0, ts, pi, prog, out) || decode_seq_op(o, v0, ts, pi, prog, out) ||
           decode_speech_op(o, v0, ts, pi, out) || decode_vision_op(o, v0, ts, pi, out);
}

static int views_identical(const uint8_t *va, const uint8_t *vb) {
    return ampk_le32(va + AMPK_V_TARGET) == ampk_le32(vb + AMPK_V_TARGET) &&
           ampk_le32(va + AMPK_V_MODE) == ampk_le32(vb + AMPK_V_MODE) &&
           ampk_le64(va + AMPK_V_OFFSET) == ampk_le64(vb + AMPK_V_OFFSET) &&
           ampk_le32(va + AMPK_V_STRIDE) == ampk_le32(vb + AMPK_V_STRIDE) &&
           ampk_le32(va + AMPK_V_ROW_BYTES) == ampk_le32(vb + AMPK_V_ROW_BYTES) &&
           ampk_le32(va + AMPK_V_ROWS) == ampk_le32(vb + AMPK_V_ROWS);
}

static uint64_t view_end_at(uint64_t off, uint32_t stride, uint32_t rb, uint32_t rows) {
    uint64_t span = ampk_mul48((uint64_t)(rows - 1u), stride);
    if (span == UINT64_MAX || off >= AMPK_VALUE_LIMIT) return UINT64_MAX;
    uint64_t end = off + span;
    if (end >= AMPK_VALUE_LIMIT || (uint64_t)rb > AMPK_VALUE_LIMIT - 1u - end) return UINT64_MAX;
    return end + rb;
}

/* Split an equal-stride view into 1 or 2 (row_lo, row_hi, col_lo, col_hi) rectangles on the stride grid. */
static uint32_t split_view_rects(uint64_t off, uint32_t st, uint32_t rb, uint32_t rows,
                                 uint64_t rlo[2], uint64_t rhi[2], uint32_t clo[2], uint32_t chi[2]) {
    uint64_t r0 = off / st;
    uint32_t c0 = (uint32_t)(off % st);
    uint64_t cend = (uint64_t)c0 + (uint64_t)rb;
    if (cend <= (uint64_t)st) {
        rlo[0] = r0; rhi[0] = r0 + rows; clo[0] = c0; chi[0] = (uint32_t)cend;
        return 1u;
    }
    rlo[0] = r0; rhi[0] = r0 + rows; clo[0] = c0; chi[0] = st;
    rlo[1] = r0 + 1u; rhi[1] = r0 + 1u + rows; clo[1] = 0u; chi[1] = (uint32_t)(cend - (uint64_t)st);
    return 2u;
}

/* Exact byte-overlap check for two views on one buffer (exact 2D stride grid when strides match). */
static int view_bytes_overlap(uint64_t oa, uint32_t sa, uint32_t rba, uint32_t rows_a,
                              uint64_t ob, uint32_t sb, uint32_t rbb, uint32_t rows_b) {
    if (sa == sb && sa != 0u) {
        uint64_t ar0[2], ar1[2], br0[2], br1[2];
        uint32_t ac0[2], ac1[2], bc0[2], bc1[2];
        uint32_t na = split_view_rects(oa, sa, rba, rows_a, ar0, ar1, ac0, ac1);
        uint32_t nb = split_view_rects(ob, sb, rbb, rows_b, br0, br1, bc0, bc1);
        for (uint32_t i = 0; i < na; i++) {
            for (uint32_t j = 0; j < nb; j++) {
                if (ar0[i] < br1[j] && br0[j] < ar1[i] && ac0[i] < bc1[j] && bc0[j] < ac1[i]) return 1;
            }
        }
        return 0;
    }
    uint64_t ea = view_end_at(oa, sa, rba, rows_a), eb = view_end_at(ob, sb, rbb, rows_b);
    return oa < eb && ob < ea;
}

/* Sort spans by (tag, lo, hi) in-place with O(1) stack. */
static int span_gt(const span_rec *a, const span_rec *b, int by_tag) {
    if (by_tag && a->tag != b->tag) return a->tag > b->tag;
    return a->lo > b->lo || (a->lo == b->lo && a->hi > b->hi);
}

static void sift_down(span_rec *a, uint32_t root, uint32_t n, int by_tag) {
    while (2u * root + 1u < n) {
        uint32_t ch = 2u * root + 1u;
        if (ch + 1u < n && span_gt(&a[ch + 1u], &a[ch], by_tag)) ch++;
        if (!span_gt(&a[ch], &a[root], by_tag)) break;
        span_rec t = a[root];
        a[root] = a[ch];
        a[ch] = t;
        root = ch;
    }
}

static void sort_spans(span_rec *a, uint32_t n, int by_tag) {
    if (n < 2u) return;
    for (uint32_t i = n / 2u; i > 0u; i--) sift_down(a, i - 1u, n, by_tag);
    for (uint32_t end = n - 1u; end > 0u; end--) {
        span_rec t = a[0];
        a[0] = a[end];
        a[end] = t;
        sift_down(a, 0u, end, by_tag);
    }
}

static int spans_cover_range(span_rec *a, uint32_t n, uint64_t start, uint64_t target_end) {
    if (start >= target_end) return 1;
    sort_spans(a, n, 0);
    uint64_t reach = start;
    for (uint32_t i = 0; i < n; i++) {
        if (a[i].lo > reach) return 0;
        if (a[i].hi > reach) reach = a[i].hi;
        if (reach >= target_end) return 1;
    }
    return reach >= target_end;
}

static int spans_cover_all(span_rec *a, uint32_t n, uint64_t target_end) {
    return spans_cover_range(a, n, 0u, target_end);
}

/* Exact 2D sweep-line coverage of [0, target_end) by equal-stride views of buffer b matching mask_bit in vused.
 * Handles complementary strided writes and valid partial final rows without expanding row counts. */
static int check_strided_cover(uint32_t b, uint32_t st, uint64_t target_end, uint8_t mask_bit,
                               const uint8_t *v0, uint32_t p_max, work_ctx *wc) {
    if (target_end == 0u) return 1;
    if (st == 0u) return 0;
    uint64_t full_rows = target_end / st, tail = target_end % st;
    uint64_t end_row = full_rows + (tail > 0u ? 1u : 0u);
    uint64_t cur_row = 0u;
    while (cur_row < end_row) {
        uint64_t next_row = (cur_row < full_rows) ? full_rows : end_row;
        uint64_t need_cols = (cur_row < full_rows) ? (uint64_t)st : tail;
        uint64_t prefix_hi = 0u, suffix_lo = need_cols;
        uint32_t ns = 0u;
        for (uint32_t vid = 0; vid < wc->nv; vid++) {
            if ((wc->vused[vid] & mask_bit) == 0u) continue;
            const uint8_t *v = v0 + 32u * vid;
            if (view_is_tensor(v) || ampk_le32(v + AMPK_V_TARGET) != b) continue;
            uint64_t off = ampk_le64(v + AMPK_V_OFFSET);
            uint32_t rb = ampk_le32(v + AMPK_V_ROW_BYTES), r1, rN;
            view_rows_minmax(v, p_max, &r1, &rN);
            uint64_t rlo[2], rhi[2]; uint32_t clo[2], chi[2];
            uint32_t nr = split_view_rects(off, st, rb, rN, rlo, rhi, clo, chi);
            for (uint32_t k = 0; k < nr; k++) {
                if (rlo[k] > cur_row && rlo[k] < next_row) next_row = rlo[k];
                if (rlo[k] <= cur_row && rhi[k] > cur_row) {
                    if (rhi[k] < next_row) next_row = rhi[k];
                    if (nr == 2u) {
                        /* Split rects are suffix [clo[0], st) and prefix [0, chi[1]); collapse directly
                         * so wc->spans stores at most one interior rect per view (ns <= nv <= wc->nsp). */
                        if (k == 0u) {
                            if ((uint64_t)clo[0] < suffix_lo) suffix_lo = (uint64_t)clo[0];
                        } else if ((uint64_t)chi[1] > prefix_hi) {
                            prefix_hi = (uint64_t)chi[1];
                        }
                    } else {
                        wc->spans[ns].lo = clo[0];
                        wc->spans[ns].hi = chi[0];
                        ns++;
                    }
                }
            }
        }
        if (!spans_cover_range(wc->spans, ns, prefix_hi, suffix_lo)) return 0;
        cur_row = next_row;
    }
    return 1;
}

/* One-pass O(nv log nv) canonical-views check for all non-persistent buffers referenced in a program (Section 7.3
 * step 6); buffers with sub-row strided views outside STEP use exact 2D sweep-line coverage so partial final rows
 * without holes are accepted and any row hole is rejected. */
static int check_canonical_prog(uint32_t prog, const uint8_t *v0, uint32_t p_max, work_ctx *wc, ampk_diag *d) {
    for (uint32_t b = 0; b < wc->nb; b++) {
        buf_state *bs = &wc->bufs[b];
        if (bs->role == 0u && bs->first_op >= 0 && bs->stride != 0u && bs->prog_max_end != 0u && (bs->row_end_ovf || bs->stride != bs->max_row_end)) {
            return ampk_reject(d, AMPK_CHK_CANONICAL, b);
        }
    }
    uint32_t ns = 0u;
    for (uint32_t vid = 0; vid < wc->nv; vid++) {
        if ((wc->vused[vid] & 1u) == 0u) continue;
        const uint8_t *v = v0 + 32u * vid;
        if (view_is_tensor(v)) continue;
        uint32_t b = ampk_le32(v + AMPK_V_TARGET);
        buf_state *bs = &wc->bufs[b];
        if (bs->role != 0u || bs->first_op < 0 || bs->stride == 0u || bs->prog_max_end == 0u || bs->has_subrow) continue;
        uint64_t off = ampk_le64(v + AMPK_V_OFFSET);
        uint32_t st = ampk_le32(v + AMPK_V_STRIDE), rb = ampk_le32(v + AMPK_V_ROW_BYTES), r1, rN;
        view_rows_minmax(v, p_max, &r1, &rN);
        wc->spans[ns].lo = off;
        wc->spans[ns].hi = prog == AMPK_PROG_STEP ? off + rb : view_end_at(off, st, rb, rN);
        wc->spans[ns].tag = b;
        ns++;
    }
    sort_spans(wc->spans, ns, 1);
    uint32_t idx = 0u;
    for (uint32_t b = 0; b < wc->nb; b++) {
        buf_state *bs = &wc->bufs[b];
        if (bs->role != 0u || bs->first_op < 0 || bs->stride == 0u || bs->prog_max_end == 0u || bs->has_subrow) continue;
        uint64_t target = prog == AMPK_PROG_STEP ? (uint64_t)bs->stride : bs->prog_max_end;
        uint64_t reach = 0u;
        while (idx < ns && wc->spans[idx].tag < b) idx++;
        while (idx < ns && wc->spans[idx].tag == b) {
            if (wc->spans[idx].lo > reach) return ampk_reject(d, AMPK_CHK_CANONICAL, b);
            if (wc->spans[idx].hi > reach) reach = wc->spans[idx].hi;
            idx++;
        }
        if (reach < target) return ampk_reject(d, AMPK_CHK_CANONICAL, b);
    }
    for (uint32_t b = 0; b < wc->nb; b++) {
        buf_state *bs = &wc->bufs[b];
        if (bs->role == 0u && bs->first_op >= 0 && bs->has_subrow) {
            if (!check_strided_cover(b, bs->stride, bs->prog_max_end, 1u, v0, p_max, wc)) {
                return ampk_reject(d, AMPK_CHK_CANONICAL, b);
            }
        }
    }
    return AMPK_OK;
}

/* Check complete write of a view-written output role in a program (Predicate 2) using exact 2D coverage so
 * complementary strided writes pass while any untouched gap fails. */
static int check_role_written(uint8_t role, const uint8_t *m, const uint8_t *v0, uint32_t p_max, work_ctx *wc) {
    uint32_t target_buf = UINT32_MAX;
    for (uint32_t b = 0; b < wc->nb; b++) {
        if (wc->bufs[b].role == role) {
            target_buf = b;
            break;
        }
    }
    if (target_buf == UINT32_MAX) return 0;
    uint64_t bsize = ampk_le64(m + 16u + 32u * target_buf + AMPK_B_SIZE);
    if (wc->bufs[target_buf].has_subrow) {
        return check_strided_cover(target_buf, wc->bufs[target_buf].stride, bsize, 2u, v0, p_max, wc);
    }
    uint32_t ns = 0u;
    for (uint32_t vid = 0; vid < wc->nv; vid++) {
        if ((wc->vused[vid] & 2u) == 0u) continue;
        const uint8_t *v = v0 + 32u * vid;
        if (view_is_tensor(v) || ampk_le32(v + AMPK_V_TARGET) != target_buf) continue;
        uint64_t off = ampk_le64(v + AMPK_V_OFFSET);
        uint32_t st = ampk_le32(v + AMPK_V_STRIDE), rb = ampk_le32(v + AMPK_V_ROW_BYTES), r1, rN;
        view_rows_minmax(v, p_max, &r1, &rN);
        wc->spans[ns].lo = off;
        wc->spans[ns].hi = view_end_at(off, st, rb, rN);
        ns++;
    }
    return spans_cover_all(wc->spans, ns, bsize);
}

/* Predicate 3: check read slot against latest overlapping write in buffer b's 16-write view-id ring. */
static int check_init_read(uint32_t b, const uint8_t *v, const slot_spec *sl, const uint8_t *v0, uint32_t p_max,
                           const work_ctx *wc) {
    const buf_state *bs = &wc->bufs[b];
    if (bs->role != 0u) return 1;
    uint32_t avail = bs->wcount < AMPK_INIT_RECENT_WRITES ? bs->wcount : AMPK_INIT_RECENT_WRITES;
    uint64_t roff = ampk_le64(v + AMPK_V_OFFSET);
    uint32_t rstr = ampk_le32(v + AMPK_V_STRIDE), rrb = ampk_le32(v + AMPK_V_ROW_BYTES);
    uint32_t unit = rep_unit(sl->rep);
    const uint32_t *base = wc->writes + (size_t)b * AMPK_INIT_RECENT_WRITES;
    for (uint32_t k = 0; k < avail; k++) {
        uint32_t idx = (bs->wcount - 1u - k) % AMPK_INIT_RECENT_WRITES;
        const uint8_t *wv = v0 + 32u * base[idx];
        uint64_t woff = ampk_le64(wv + AMPK_V_OFFSET);
        uint32_t wstr = ampk_le32(wv + AMPK_V_STRIDE), wrb = ampk_le32(wv + AMPK_V_ROW_BYTES), wr1, wrN;
        view_rows_minmax(wv, p_max, &wr1, &wrN);
        if (!view_bytes_overlap(woff, wstr, wrb, wrN, roff, rstr, rrb, sl->rowsN) &&
            !view_bytes_overlap(woff, wstr, wrb, wr1, roff, rstr, rrb, sl->rows1)) {
            continue;
        }
        return wstr == rstr && woff <= roff && (roff - woff) % unit == 0u &&
               rrb <= wrb && roff - woff <= wrb - rrb && wr1 >= sl->rows1 && wrN >= sl->rowsN;
    }
    return 0;
}

static void record_write(uint32_t b, uint32_t vid, work_ctx *wc) {
    buf_state *bs = &wc->bufs[b];
    if (bs->role != 0u) return;
    wc->writes[(size_t)b * AMPK_INIT_RECENT_WRITES + (bs->wcount % AMPK_INIT_RECENT_WRITES)] = vid;
    bs->wcount++;
}

/* Validate per-operand footprints, buffer bounds, representation, alignment, role permissions and aliasing. */
static int check_op_operands(uint32_t i, uint32_t op, uint32_t prog, const op_desc *desc, const uint8_t *v0,
                             const uint8_t *m, uint32_t p_max, work_ctx *wc, uint32_t *touched, uint32_t *nt, ampk_diag *d) {
    *nt = 0u;
    for (uint32_t s = 0; s < desc->n; s++) {
        const slot_spec *sl = &desc->s[s];
        wc->vused[sl->vid] |= (uint8_t)(sl->acc != ACC_R ? 3u : 1u);
        if (sl->src != SRC_BUF) continue;
        const uint8_t *v = v0 + 32u * sl->vid;
        uint32_t b = ampk_le32(v + AMPK_V_TARGET);
        uint32_t mode = ampk_le32(v + AMPK_V_MODE), st = ampk_le32(v + AMPK_V_STRIDE), rb = ampk_le32(v + AMPK_V_ROW_BYTES);
        uint64_t off = ampk_le64(v + AMPK_V_OFFSET), bsize = ampk_le64(m + 16u + 32u * b + AMPK_B_SIZE);
        uint32_t vr1, vrN;
        view_rows_minmax(v, p_max, &vr1, &vrN);

        if (prog == AMPK_PROG_STEP && (mode != AMPK_ROWS_N || rb > st || off > st - rb)) {
            return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
        }
        if (vr1 != sl->rows1 || vrN != sl->rowsN || (sl->acc == ACC_R ? rb < sl->row_bytes : rb != sl->row_bytes)) {
            return ampk_reject(d, AMPK_CHK_OP_FOOTPRINT, i);
        }
        uint64_t endN = view_end_at(off, st, rb, vrN);
        if (endN == UINT64_MAX || endN > bsize) return ampk_reject(d, AMPK_CHK_OP_FOOTPRINT, i);

        uint32_t unit = rep_unit(sl->rep);
        if (unit == 0u || off % unit != 0u || st % unit != 0u || rb % unit != 0u) return ampk_reject(d, AMPK_CHK_OP_REP_ALIGN, i);
        buf_state *bs = &wc->bufs[b];
        if (sl->req_role != 0u && bs->role != sl->req_role) return ampk_reject(d, AMPK_CHK_OP_ROLE, i);
        if (bs->role != 0u) {
            if (sl->rep != role_rep(bs->role)) return ampk_reject(d, AMPK_CHK_OP_REP_ALIGN, i);
            if (sl->acc != ACC_R && !role_write_allowed(bs->role, prog)) return ampk_reject(d, AMPK_CHK_OP_ROLE, i);
            if (sl->acc != ACC_W && !role_read_allowed(bs->role, op)) return ampk_reject(d, AMPK_CHK_OP_ROLE, i);
        }
        if (bs->rep != 0u && bs->rep != sl->rep) return ampk_reject(d, AMPK_CHK_OP_REP_ALIGN, i);
        if (bs->stride != 0u && bs->stride != st) {
            return ampk_reject(d, prog == AMPK_PROG_STEP ? AMPK_CHK_DATAFLOW : AMPK_CHK_CANONICAL, i);
        }
        bs->rep = sl->rep;
        bs->stride = st;
        if (prog != AMPK_PROG_STEP && vrN > 1u && rb < st) bs->has_subrow = 1u;
        uint64_t row_end = prog == AMPK_PROG_STEP ? off + (uint64_t)rb : (vrN == 1u ? (uint64_t)rb : (off % st) + (uint64_t)rb);
        if (row_end > 0xFFFFFFFFull) {
            bs->row_end_ovf = 1u;
        } else if ((uint32_t)row_end > bs->max_row_end) {
            bs->max_row_end = (uint32_t)row_end;
        }
        bs->prog_max_end = max_u64(bs->prog_max_end, endN);
        bs->global_max_end = max_u64(bs->global_max_end, endN);

        int seen = 0;
        for (uint32_t t = 0; t < *nt; t++) {
            if (touched[t] == b) seen = 1;
        }
        if (!seen) touched[(*nt)++] = b;
    }

    for (uint32_t a = 0; a < desc->n; a++) {
        if (desc->s[a].src != SRC_BUF || desc->s[a].acc == ACC_R) continue;
        const uint8_t *va = v0 + 32u * desc->s[a].vid;
        uint32_t ba = ampk_le32(va + AMPK_V_TARGET);
        for (uint32_t b = 0; b < desc->n; b++) {
            if (b == a || desc->s[b].src != SRC_BUF) continue;
            const uint8_t *vb = v0 + 32u * desc->s[b].vid;
            if (ampk_le32(vb + AMPK_V_TARGET) != ba) continue;
            if (!view_bytes_overlap(ampk_le64(va + AMPK_V_OFFSET), ampk_le32(va + AMPK_V_STRIDE),
                                    ampk_le32(va + AMPK_V_ROW_BYTES), desc->s[a].rowsN,
                                    ampk_le64(vb + AMPK_V_OFFSET), ampk_le32(vb + AMPK_V_STRIDE),
                                    ampk_le32(vb + AMPK_V_ROW_BYTES), desc->s[b].rowsN)) continue;
            if (desc->s[b].acc != ACC_R) return ampk_reject(d, AMPK_CHK_OP_ALIAS, i);
            int allowed = (desc->s[a].inplace == (int8_t)b) || ((op == AMPK_OP_ADD || op == AMPK_OP_MUL) && b <= 1u);
            if (!allowed || !views_identical(va, vb)) return ampk_reject(d, AMPK_CHK_OP_ALIAS, i);
        }
    }
    return AMPK_OK;
}

static int check_one_op(uint32_t i, uint32_t prog, const uint8_t *o0, const uint8_t *v0, const uint8_t *m,
                        const uint8_t *ts, const ampk_prefix_info *pi, uint64_t per_thread, work_ctx *wc,
                        uint8_t *kv_w, uint8_t *attn_s, uint8_t *ckv_s, int *logits_s, int *rules_s, ampk_diag *d) {
    const uint8_t *o = o0 + 64u * i;
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS);
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND);
    uint32_t p_max = prog == AMPK_PROG_STEP ? ampk_meta32(pi, AMPK_M_P) : 1u;

    if ((prog_allowlist(prog) & ((uint64_t)1u << op)) == 0u) return ampk_reject(d, AMPK_CHK_OP_ALLOWLIST, i);
    if ((op == AMPK_OP_CROSS_ATTN || op == AMPK_OP_CROSS_KV || op == AMPK_OP_LOGIT_RULES) && kind != AMPK_KIND_WHISPER) {
        return ampk_reject(d, AMPK_CHK_OP_ALLOWLIST, i);
    }
    if ((op == AMPK_OP_ROPE || (op == AMPK_OP_KV_WRITE && (fl & AMPK_OPF_FUSED_ROPE) != 0u)) && kind != AMPK_KIND_TEXT) {
        return ampk_reject(d, AMPK_CHK_OP_ALLOWLIST, i);
    }
    if (op == AMPK_OP_ATTN) {
        uint32_t amode = ampk_le32(o + AMPK_O_INTS + 4u);
        if ((prog == AMPK_PROG_STEP && amode == 1u) || (prog != AMPK_PROG_STEP && amode == 0u)) {
            return ampk_reject(d, AMPK_CHK_OP_ALLOWLIST, i);
        }
    }

    op_desc desc = {0};
    if (!decode_op(o, v0, ts, pi, prog, &desc)) return ampk_reject(d, AMPK_CHK_OP_SIG, i);
    for (uint32_t s = 0; s < desc.n; s++) {
        int is_t = view_is_tensor(v0 + 32u * desc.s[s].vid);
        if (desc.s[s].src == SRC_BUF ? is_t : !is_t) return ampk_reject(d, AMPK_CHK_OP_SIG, i);
    }
    if (desc.scratch > per_thread) return ampk_reject(d, AMPK_CHK_OP_SCRATCH, i);

    uint32_t touched[AMPK_OP_SLOTS], nt = 0u;
    int rc = check_op_operands(i, op, prog, &desc, v0, m, p_max, wc, touched, &nt, d);
    if (rc != AMPK_OK) return rc;

    for (uint32_t t = 0; t < nt; t++) {
        buf_state *bs = &wc->bufs[touched[t]];
        bs->ref_count++;
        if (bs->ref_count > AMPK_BUF_MAX_OPS_PER_PROG) return ampk_reject(d, AMPK_CHK_BUF_REFS, touched[t]);
        if (bs->first_op < 0) bs->first_op = (int32_t)i;
        bs->last_op = (int32_t)i;
        bs->used_ever = 1u;
    }

    for (uint32_t s = 0; s < desc.n; s++) {
        if (desc.s[s].src == SRC_BUF && desc.s[s].acc != ACC_W) {
            const uint8_t *v = v0 + 32u * desc.s[s].vid;
            if (!check_init_read(ampk_le32(v + AMPK_V_TARGET), v, &desc.s[s], v0, p_max, wc)) return ampk_reject(d, AMPK_CHK_INIT, i);
        }
    }
    for (uint32_t s = 0; s < desc.n; s++) {
        if (desc.s[s].src == SRC_BUF && desc.s[s].acc != ACC_R) {
            const uint8_t *v = v0 + 32u * desc.s[s].vid;
            record_write(ampk_le32(v + AMPK_V_TARGET), desc.s[s].vid, wc);
        }
    }

    if (prog == AMPK_PROG_STEP) {
        if (*logits_s && op != AMPK_OP_LOGIT_RULES) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
        if (*rules_s) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
        if (op == AMPK_OP_KV_WRITE) {
            uint32_t l = ampk_le32(o + AMPK_O_INTS);
            if (kv_w[l] || attn_s[l]) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
            kv_w[l] = 1u;
        } else if (op == AMPK_OP_ATTN) {
            uint32_t l = ampk_le32(o + AMPK_O_INTS);
            if (!kv_w[l] || attn_s[l]) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
            attn_s[l] = 1u;
        } else if (op == AMPK_OP_LOGITS) {
            *logits_s = 1;
        } else if (op == AMPK_OP_LOGIT_RULES) {
            if (!*logits_s) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
            *rules_s = 1;
        }
    } else if (prog == AMPK_PROG_AUDIO_ENCODE && op == AMPK_OP_CROSS_KV) {
        uint32_t l = ampk_le32(o + AMPK_O_INTS);
        if (ckv_s[l]) return ampk_reject(d, AMPK_CHK_DATAFLOW, i);
        ckv_s[l] = 1u;
    }
    return AMPK_OK;
}

static int check_one_program(uint32_t prog, uint32_t first, uint32_t count, const uint8_t *o0, const uint8_t *v0,
                             const uint8_t *m, const uint8_t *ts, const ampk_prefix_info *pi, uint64_t per_thread,
                             work_ctx *wc, ampk_diag *d) {
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND), layers = ampk_meta32(pi, AMPK_M_LAYERS);
    uint32_t p_max = prog == AMPK_PROG_STEP ? ampk_meta32(pi, AMPK_M_P) : 1u;
    for (uint32_t b = 0; b < wc->nb; b++) {
        wc->bufs[b].first_op = -1;
        wc->bufs[b].last_op = -1;
        wc->bufs[b].ref_count = 0u;
        wc->bufs[b].stride = 0u;
        wc->bufs[b].max_row_end = 0u;
        wc->bufs[b].row_end_ovf = 0u;
        wc->bufs[b].prog_max_end = 0u;
        wc->bufs[b].wcount = 0u;
        wc->bufs[b].rep = 0u;
        wc->bufs[b].has_subrow = 0u;
    }
    for (uint32_t vid = 0; vid < wc->nv; vid++) wc->vused[vid] = 0u;

    uint8_t kv_w[256] = {0}, attn_s[256] = {0}, ckv_s[256] = {0};
    int logits_s = 0, rules_s = 0;
    for (uint32_t i = first; i < first + count; i++) {
        int rc = check_one_op(i, prog, o0, v0, m, ts, pi, per_thread, wc, kv_w, attn_s, ckv_s, &logits_s, &rules_s, d);
        if (rc != AMPK_OK) return rc;
    }

    if (prog == AMPK_PROG_STEP) {
        for (uint32_t l = 0; l < layers; l++) {
            if (!kv_w[l] || !attn_s[l]) return ampk_reject(d, AMPK_CHK_DATAFLOW, l);
        }
        if (!logits_s) return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_LOGITS_OUT);
        if (kind == AMPK_KIND_WHISPER && !rules_s) return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_LOGIT_MASK);
    } else if (prog == AMPK_PROG_AUDIO_ENCODE) {
        for (uint32_t l = 0; l < layers; l++) {
            if (!ckv_s[l]) return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_ENCODER_KV);
        }
    } else if (prog == AMPK_PROG_IMAGE_ENCODE) {
        if (!check_role_written(AMPK_ROLE_EMBEDDING_OUT, m, v0, p_max, wc)) {
            return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_EMBEDDING_OUT);
        }
    } else if (prog == AMPK_PROG_VAD_STEP) {
        if (!check_role_written(AMPK_ROLE_VAD_PROB_OUT, m, v0, p_max, wc)) {
            return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_VAD_PROB_OUT);
        }
        if (!check_role_written(AMPK_ROLE_VAD_STAGE, m, v0, p_max, wc)) {
            return ampk_reject(d, AMPK_CHK_OP_ROLE, AMPK_ROLE_VAD_STAGE);
        }
    }

    /* Predicate 4: pairwise non-overlap of buffers whose live intervals intersect in this program. */
    for (uint32_t a = 0; a < wc->nb; a++) {
        if (wc->bufs[a].role == 0u && wc->bufs[a].first_op < 0) continue;
        int32_t af = wc->bufs[a].role != 0u ? (int32_t)first : wc->bufs[a].first_op;
        int32_t al = wc->bufs[a].role != 0u ? (int32_t)(first + count - 1u) : wc->bufs[a].last_op;
        uint64_t aoff = ampk_le64(m + 16u + 32u * a + AMPK_B_OFFSET);
        uint64_t asz = ampk_le64(m + 16u + 32u * a + AMPK_B_SIZE);
        if (asz == 0u) continue;
        for (uint32_t b = a + 1u; b < wc->nb; b++) {
            if (wc->bufs[b].role == 0u && wc->bufs[b].first_op < 0) continue;
            int32_t bf = wc->bufs[b].role != 0u ? (int32_t)first : wc->bufs[b].first_op;
            int32_t bl = wc->bufs[b].role != 0u ? (int32_t)(first + count - 1u) : wc->bufs[b].last_op;
            if (af > bl || bf > al) continue;
            uint64_t boff = ampk_le64(m + 16u + 32u * b + AMPK_B_OFFSET);
            uint64_t bsz = ampk_le64(m + 16u + 32u * b + AMPK_B_SIZE);
            if (bsz != 0u && aoff < boff + bsz && boff < aoff + asz) return ampk_reject(d, AMPK_CHK_LIVE_OVERLAP, b);
        }
    }

    return check_canonical_prog(prog, v0, p_max, wc, d);
}

static int check_tight_memplan(const uint8_t *m, work_ctx *wc, ampk_diag *d) {
    uint64_t region = ampk_le64(m + AMPK_MP_REGION), max_end = 0u;
    uint32_t ns = 0u;
    for (uint32_t b = 0; b < wc->nb; b++) {
        const uint8_t *be = m + 16u + 32u * b;
        uint64_t off = ampk_le64(be + AMPK_B_OFFSET), sz = ampk_le64(be + AMPK_B_SIZE);
        uint32_t aexp = ampk_le32(be + AMPK_B_ALIGN);
        uint64_t al = (uint64_t)1u << aexp;
        if (wc->bufs[b].role == 0u) {
            if (!wc->bufs[b].used_ever) return ampk_reject(d, AMPK_CHK_CANONICAL, b);
            if (sz != align_up64(wc->bufs[b].global_max_end, al)) return ampk_reject(d, AMPK_CHK_CANONICAL, b);
        }
        max_end = max_u64(max_end, align_up64(off + sz, al));
        if (sz > 0u) {
            wc->spans[ns].lo = off;
            wc->spans[ns].hi = off + sz;
            wc->spans[ns].tag = aexp;
            ns++;
        }
    }
    if (region != max_end) return ampk_reject(d, AMPK_CHK_CANONICAL, wc->nb);
    if (ns == 0u) return AMPK_OK;
    sort_spans(wc->spans, ns, 0);
    uint64_t reach = 0u;
    for (uint32_t i = 0; i < ns; i++) {
        if (wc->spans[i].lo > reach) {
            uint64_t next_lo = wc->spans[i].lo, max_al = 0u;
            for (uint32_t j = i; j < ns && wc->spans[j].lo == next_lo; j++) {
                max_al = max_u64(max_al, (uint64_t)1u << wc->spans[j].tag);
            }
            if (next_lo - reach >= max_al) return ampk_reject(d, AMPK_CHK_CANONICAL, wc->nb);
        }
        if (wc->spans[i].hi > reach) reach = wc->spans[i].hi;
    }
    return AMPK_OK;
}

int ampk_validate_plan_ops(const uint8_t *plan, const uint8_t *memplan, const uint8_t *tensors,
                           const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *d) {
    if (work == 0 || work_bytes < ampk_plan_work_bytes(pi)) return AMPK_ERR_ARG;
    int rc = check_regions(pi, d);
    if (rc != AMPK_OK) return rc;

    uint32_t np = ampk_le32(plan + AMPK_P_PROGRAMS), nv = ampk_le32(plan + AMPK_P_VIEWS);
    uint32_t nb = ampk_le16(memplan + AMPK_MP_BUFFERS), nr = ampk_le16(memplan + AMPK_MP_ROLES);
    const uint8_t *v0 = plan + 16u + 16u * np, *o0 = v0 + 32u * (uint64_t)nv;
    uint64_t per_thread = ampk_per_thread_scratch(pi);

    work_ctx wc;
    init_work(&wc, work, nb, nv);
    for (uint32_t j = 0; j < nr; j++) {
        const uint8_t *r = memplan + 16u + 32u * nb + 8u * j;
        wc.bufs[ampk_le32(r + AMPK_R_BUFFER)].role = (uint8_t)ampk_le16(r + AMPK_R_ROLE);
    }

    for (uint32_t pg = 0; pg < np; pg++) {
        const uint8_t *e = plan + 16u + 16u * pg;
        rc = check_one_program(ampk_le32(e + AMPK_PG_KIND), ampk_le32(e + AMPK_PG_FIRST), ampk_le32(e + AMPK_PG_COUNT),
                               o0, v0, memplan, tensors, pi, per_thread, &wc, d);
        if (rc != AMPK_OK) return rc;
    }
    return check_tight_memplan(memplan, &wc, d);
}

int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                            const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi,
                            void *work, size_t work_bytes, ampk_diag *d) {
    if (work == 0 || work_bytes < ampk_plan_work_bytes(pi)) {
        d->check = AMPK_CHK_OK;
        d->where = 0;
        return AMPK_ERR_ARG;
    }
    int rc = ampk_validate_plan(plan, plan_len, memplan, memplan_len, tensors, tensors_len, pi, d);
    if (rc != AMPK_OK) return rc;
    return ampk_validate_plan_ops(plan, memplan, tensors, pi, work, work_bytes, d);
}

#if defined(__clang__)
#pragma clang attribute pop
#endif
