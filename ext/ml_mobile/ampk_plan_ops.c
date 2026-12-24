/* AMPK PLAN/MEMPLAN op-signature, dataflow, liveness, init, alias, scratch, region & canonical validation. */
#include "ampk_internal.h"
#include "ampk_plan.h"
#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if defined(__GNUC__) || defined(__clang__)
#define PLAN_NOINLINE static __attribute__((noinline))
#else
#define PLAN_NOINLINE static
#endif
#define M32(f) ampk_meta32(pi, (f))
#define REJ(k, w) ampk_reject(d, AMPK_CHK_##k, (w))
enum { ACC_TENSOR = 0, ACC_R = 1, ACC_W = 2, ACC_RW = 3 };
enum { F_B = AMPK_OPF_BIAS, F_R = AMPK_OPF_FUSED_ROPE, F_C = AMPK_OPF_CONV_PAD1, F_P = AMPK_OPF_PAD_ZERO_R };
enum { NM_E = 0, NM_B = 1, NM_R = 2, NM_34 = 3, NM_AT = 4, NM_PL = 5, DK_C = 0, DK_E = 1, DK_N = 2, DK_Q = 3 };
enum { HI_N = 0, HI_K = 1, HI_FFN = 2, HI_64K = 3, HI_256K = 4, HI_1K = 5, HI_EO = 6 };
typedef struct { uint32_t rows1, rowsN, row_bytes; uint8_t acc, rep, req_role; int8_t inplace; } slot_spec;
typedef struct { uint32_t n, v[AMPK_OP_SLOTS]; slot_spec s[AMPK_OP_SLOTS]; uint64_t scratch; } op_desc;
typedef struct { uint64_t lo, hi; uint32_t tag, pad; } span_rec;
typedef struct { uint64_t off; uint32_t tgt, st, rb, r1, rN; } vinfo;
typedef struct { const uint8_t *v0, *ts; const uint32_t *v; } op_views;
typedef struct { uint8_t ok_fl, base_n, n_mode, max_i, f0_mode, dkind, hi_id, dflags; } op_rule;
/* A program only tracks one kind of KV: STEP advances empty -> written -> attended, audio stops at written. */
typedef struct { uint8_t layer[256], logits; } prog_df;
typedef struct {
    int32_t first_op, last_op; uint32_t ref_count, stride, max_row_end, wcount;
    uint64_t prog_max_end, global_max_end; uint8_t rep, used_ever, role, has_subrow, row_end_ovf;
} buf_state;
typedef struct {
    buf_state *bufs; uint32_t *writes, *vhead, *vnext; span_rec *spans; uint8_t *vused;
    const uint8_t *o0, *v0, *m, *ts; const ampk_prefix_info *pi; ampk_diag *d;
    uint64_t per_thread; uint32_t nb, nv, prog, p_max;
} work_ctx;
_Static_assert(AMPK_OP_SLOTS <= 8u && ACC_RW <= 3u && AMPK_REP_A8_256 < 8u &&
               AMPK_ROLE_MAX < 32u && AMPK_VIEW_COUNT_MAX <= 65536u &&
               (uint64_t)AMPK_BUF_MAX_OPS_PER_PROG * AMPK_OP_SLOTS <= 16384u, "packed bitfield bounds");
static inline uint64_t align_up64(uint64_t v, uint64_t a) { return (v + a - 1u) & ~(a - 1u); }
#if !defined(__wasm__)
#define PLAN_STAGE PLAN_NOINLINE
static inline uint64_t max_u64(uint64_t a, uint64_t b) { return a > b ? a : b; }
#else
#define PLAN_STAGE static
PLAN_NOINLINE uint64_t max_u64(uint64_t a, uint64_t b) { return a > b ? a : b; }
#endif
static inline int f32_finite_pos(uint32_t bits) { return bits != 0u && bits < 0x7F800000u; }
static inline int view_is_tensor(const uint8_t *v) { return (ampk_le32(v + AMPK_V_TARGET) & AMPK_VIEW_TENSOR) != 0u; }
static inline uint32_t a8_bytes(uint32_t k, uint8_t r) { return r == AMPK_REP_A8_32 ? (k / 32u) * 36u : (k / 256u) * 276u; }
static inline uint32_t rep_unit(uint8_t rep) { static const uint16_t k_u[7] = {0u, 4u, 2u, 4u, 1u, 36u, 276u}; return rep <= AMPK_REP_A8_256 ? (uint32_t)k_u[rep] : 0u; }
/* META caps attention width and FFN at 65536. Both projection bounds fit u32. */
static uint32_t meta_width(const ampk_prefix_info *pi, int output) {
    uint32_t heads = M32(AMPK_M_HEADS) * M32(AMPK_M_HEAD_DIM), ffn = M32(AMPK_M_FFN);
    uint32_t extra = M32(output ? AMPK_M_EMBEDDING_OUT : AMPK_M_MEL_BINS);
    return max_u64(max_u64(extra, M32(AMPK_M_EMBED)), max_u64(output ? 3 * heads : heads, output ? 2 * ffn : ffn));
}
int64_t ampk_view_scratch(const uint8_t *a_base, int64_t a_len, int64_t validate);
uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi) {
    return ampk_view_scratch(pi->meta, AMPK_META_PREFIX_BYTES, 0);
}
static size_t work_layout(uint32_t nb, uint32_t nv, size_t off[5]) {
    size_t nsp = (size_t)2u * nb > (size_t)nv ? (size_t)2u * nb : (size_t)nv, ws_need = ((size_t)26u * nv + 31u) & ~(size_t)7u;
    off[0] = (size_t)nb * sizeof(buf_state); off[1] = off[0] + (size_t)nb * AMPK_INIT_RECENT_WRITES * sizeof(uint32_t);
    off[2] = off[1] + nsp * sizeof(span_rec); if (off[2] - off[0] < ws_need) off[2] = off[0] + ws_need;
    off[3] = off[2] + (size_t)nb * sizeof(uint32_t); off[4] = off[3] + (size_t)nv * sizeof(uint32_t);
    return 7u + off[4] + (size_t)nv;
}
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi) { uint32_t nb = M32(AMPK_M_BUFFER_COUNT); size_t off[5]; return nb == 0u ? 8u : work_layout(nb, M32(AMPK_M_VIEW_COUNT), off); }
static const uint64_t prog_allowlist[] = {0, 0x107E0FFE, 0x0B9308E8, 0x2601F000, 0x7C01208E8};
static uint8_t role_rep(uint8_t role) { static const uint8_t k_rep[AMPK_ROLE_MAX + 1u] = {0, 3, 1, 4, 1, 1, 1, 3, 0, 1, 1, 0, 0, 4}; return role <= AMPK_ROLE_MAX ? k_rep[role] : AMPK_REP_NONE; }
static int role_read_allowed(uint8_t role, uint32_t op) {
    static const uint32_t k_mask[AMPK_ROLE_MAX + 1u] = {
        [AMPK_ROLE_TOKENS_IN] = 1u << AMPK_OP_EMBED, [AMPK_ROLE_RGB_IN] = 1u << AMPK_OP_IMAGE_NORM,
        [AMPK_ROLE_PCM_IN] = (1u << AMPK_OP_REFLECT_PAD) | (1u << AMPK_OP_STFT_POWER) | (1u << AMPK_OP_CONCAT),
        [AMPK_ROLE_VAD_STATE] = (1u << AMPK_OP_CONCAT) | (1u << AMPK_OP_LSTM),
    };
    return role <= AMPK_ROLE_MAX && op < 32u && (k_mask[role] & (1u << op)) != 0u;
}
/* MEMPLAN and PLAN bind these outputs exclusively to the vision and VAD programs. */
#define WRITABLE_ROLES ((1u << AMPK_ROLE_EMBEDDING_OUT) | (1u << AMPK_ROLE_VAD_PROB_OUT) | (1u << AMPK_ROLE_VAD_STAGE))
static uint32_t view_rN(const uint8_t *v, uint32_t p_max) { uint32_t m = ampk_le32(v + AMPK_V_MODE); return m == AMPK_ROWS_N ? p_max : m == AMPK_ROWS_CONST ? ampk_le32(v + AMPK_V_ROWS) : 1u; }
static void view_rows_minmax(const uint8_t *v, uint32_t p_max, uint32_t *r1, uint32_t *rN) {
    uint32_t mode = ampk_le32(v + AMPK_V_MODE); *r1 = (mode == AMPK_ROWS_CONST) ? ampk_le32(v + AMPK_V_ROWS) : 1u; *rN = (mode == AMPK_ROWS_N) ? p_max : *r1;
}
static void load_view(const uint8_t *v, uint32_t p_max, vinfo *vi) {
    vi->tgt = ampk_le32(v + AMPK_V_TARGET); vi->off = ampk_le64(v + AMPK_V_OFFSET);
    vi->st = ampk_le32(v + AMPK_V_STRIDE); vi->rb = ampk_le32(v + AMPK_V_ROW_BYTES); view_rows_minmax(v, p_max, &vi->r1, &vi->rN);
}
/* PLAN already checked the slice. Only MATMUL may take fewer than all rows, and only for F32/F16. */
static int ten_info_at(const op_views *ov, uint32_t slot, int matmul, uint32_t *d0, uint32_t *rows) {
    const uint8_t *v = ov->v0 + 32u * ov->v[slot];
    if (!view_is_tensor(v)) return -1;
    const uint8_t *e = ov->ts + AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY * (ampk_le32(v) & ~AMPK_VIEW_TENSOR);
    int dt = ampk_le16(e + 4);
    *d0 = ampk_le32(e + 16);
    *rows = ampk_le32(v + AMPK_V_ROWS);
    if (matmul && dt <= AMPK_DT_F16) return dt;
    return *rows == (uint64_t)ampk_le32(e + 20) * ampk_le32(e + 24) * ampk_le32(e + 28) ? dt : -1;
}
static int ten_f32(const op_views *ov, uint32_t slot, uint32_t w, uint32_t h, int exact) {
    uint32_t d0, rows;
    return ten_info_at(ov, slot, 0, &d0, &rows) == AMPK_DT_F32 && d0 == w && (exact ? rows == h : rows >= h);
}
static inline int ten_vec(const op_views *ov, uint32_t slot, uint32_t w) { return ten_f32(ov, slot, w, 1u, 1); }
/* Tensor shapes are checked during decode. Only buffer slots need footprint and access metadata. */
PLAN_NOINLINE void set_slot_p(op_desc *d, uint32_t r1, uint32_t rN, uint32_t rb, uint32_t meta) {
    d->s[meta & 7u] = (slot_spec){r1, rN, rb, (meta >> 3) & 3u, (meta >> 5) & 7u, meta >> 16,
                                  (int)((meta >> 8) & 255u) - 1};
}
#define set_slot(d, idx, acc, rep, inpl, r1, rN, rb, rr) set_slot_p((d), (r1), (rN), (rb), \
    (idx) | ((acc) << 3) | ((rep) << 5) | (((inpl) + 1u) << 8) | ((rr) << 16))
#define set_f32(d, idx, acc, inpl, r1, rN, rb) set_slot(d, idx, acc, AMPK_REP_F32, inpl, r1, rN, rb, 0u)
PLAN_NOINLINE int set_f32_seq_p(op_desc *d, uint32_t spec, uint32_t r1, uint32_t rN, uint32_t rb0, uint32_t rb1) {
    uint32_t base = spec & 7u, n = (spec >> 3) & 7u, wmask = (spec >> 6) & 15u;
    for (uint32_t k = 0; k < n; k++) {
        int write = (wmask >> k) & 1u;
        set_f32(d, base + k, write ? ACC_W : ACC_R, write ? (int)(spec >> 10) - 1 : -1, r1, rN, k ? rb1 : rb0);
    }
    return 1;
}
#define set_f32_seq(d, base, n, wm, inpl, r1, rN, rb0, rb1) set_f32_seq_p((d), \
    (base) | ((n) << 3) | ((wm) << 6) | (((inpl) + 1u) << 10), (r1), (rN), (rb0), (rb1))
PLAN_NOINLINE int tpipe_ok(op_desc *d, const op_views *ov, uint32_t r0_1, uint32_t r0_N, uint32_t rb0,
                           uint32_t td1, uint32_t tr1, uint32_t r2_1, uint32_t r2_N, uint32_t rb2, uint32_t fl) {
    uint32_t tr3 = fl & 3u, ex = (fl >> 2) & 1u, td3 = (fl & 8u) ? td1 : tr1; uint8_t orep = (uint8_t)((fl >> 4) & 7u);
    if (!ten_f32(ov, 1u, td1, tr1, (int)ex) || (tr3 != 0u && !ten_f32(ov, 3u, td3, tr3, (int)ex))) return 0;
    set_f32(d, 0, ACC_R, -1, r0_1, r0_N, rb0);
    set_slot(d, 2, ACC_W, orep, (fl & 128u) ? 0 : -1, r2_1, r2_N, rb2, 0u);
    return 1;
}
static uint32_t out_rep_bytes(uint32_t fl, uint32_t k, int req_quant, uint8_t *orep) {
    uint32_t qf = fl & 3u; if (qf == 3u || (req_quant && qf == 0u)) return 0u;
    *orep = (qf & 1u) ? AMPK_REP_A8_32 : (qf & 2u) ? AMPK_REP_A8_256 : AMPK_REP_F32;
    return *orep == AMPK_REP_F32 ? 4u * k : (k % (*orep == AMPK_REP_A8_32 ? 32u : 256u) == 0u) ? a8_bytes(k, *orep) : 0u;
}
static const op_rule k_op_rules[AMPK_OP_MAX + 1u] = {
    {0, 0, 0, 0, 0, 0, 0, 0},
    {0, 3, NM_E, 0, 0, DK_C, 0, 0}, {3, 3, NM_E, 1, 1, DK_N, HI_N, 0}, {3 | F_B, 3, NM_B, 1, 1, DK_N, HI_N, 0}, {0, 2, NM_E, 1, 1, DK_C, 0, 0},
    {3, 2, NM_E, 1, 0, DK_Q, HI_K, 1}, {F_B, 3, NM_B, 0, 0, DK_C, 0, 0}, {0, 3, NM_E, 1, 0, DK_E, HI_N, 5}, {0, 3, NM_E, 1, 0, DK_E, HI_N, 5},
    {0, 2, NM_E, 1, 0, DK_E, HI_N, 5}, {3, 2, NM_E, 1, 0, DK_Q, HI_FFN, 0}, {0, 2, NM_E, 2, 0, DK_E, HI_N, 5}, {0, 2, NM_E, 1, 0, DK_E, HI_64K, 4},
    {0, 2, NM_E, 1, 0, DK_E, HI_64K, 4}, {0, 2, NM_E, 1, 0, DK_E, HI_256K, 8}, {0, 3, NM_E, 2, 0, DK_C, 0, 0}, {F_P, 2, NM_E, 3, 0, DK_C, 0, 0},
    {0, 3, NM_E, 0, 0, DK_C, 0, 0}, {0, 3, NM_E, 2, 0, DK_C, 0, 0}, {F_R, 2, NM_R, 1, 0, DK_C, 0, 0}, {0, 2, NM_AT, 2, 2, DK_C, 0, 0},
    {0, 2, NM_E, 0, 0, DK_C, 0, 0}, {0, 0, NM_E, 0, 0, DK_C, 0, 0}, {0, 3, NM_34, 1, 0, DK_C, 0, 0}, {0, 3, NM_E, 1, 0, DK_C, 0, 0},
    {F_B | F_C, 3, NM_B, 6, 0, DK_C, 0, 0}, {0, 2, NM_E, 1, 0, DK_E, HI_1K, 16}, {0, 2, NM_E, 1, 0, DK_C, 0, 0}, {0, 2, NM_E, 1, 2, DK_C, 0, 0},
    {F_B, 5, NM_B, 2, 0, DK_C, 0, 0}, {0, 2, NM_E, 0, 0, DK_C, 0, 0}, {F_B, 3, NM_B, 1, 0, DK_C, 0, 0}, {0, 3, NM_E, 1, 0, DK_C, 0, 0},
    {0, 2, NM_PL, 1, 0, DK_C, 0, 0}, {0, 2, NM_E, 1, 0, DK_E, HI_EO, 38},
};
static int decode_op_rule(const op_rule *hr, const op_views *ov, const ampk_prefix_info *pi, uint32_t op,
                          uint32_t fl, uint32_t n, uint32_t i0, uint32_t i1, uint32_t p_max, int bias, op_desc *out) {
    static const uint32_t k_fix[5] = {AMPK_M_FFN, 65536u, 262144u, 1024u, AMPK_M_EMBEDDING_OUT};
    uint8_t id = hr->hi_id, df = hr->dflags, orep = AMPK_REP_NONE;
    uint32_t r1 = 1u, rN = 1u;
    uint32_t hi = id <= HI_K ? meta_width(pi, id == HI_N) :
                  (id == HI_FFN || id == HI_EO) ? M32(k_fix[id - 2u]) : k_fix[id - 2u];
    if (hr->dkind == DK_E) {
        if ((op == AMPK_OP_GELU && i1 > 2u) || i0 < ((df & 8u) ? 4u : 1u) || (uint64_t)i0 > hi || ((df & 8u) && i0 % 4u != 0u) || ((df & 32u) && i0 != hi)) return 0;
        if ((df & 2u) == 0u) view_rows_minmax(ov->v0 + 32u * ov->v[0], (df & 1u) ? p_max : 1u, &r1, &rN);
        uint32_t rb1 = (df & 8u) ? i0 : 4u * i0, rb0 = (df & 16u) ? 8u * i0 : rb1;
        return set_f32_seq(out, 0u, n, 1u << (n - 1u), (df & 4u) ? 0 : -1, r1, rN, rb0, rb1);
    }
    uint32_t orb = out_rep_bytes(fl, i0, hr->dkind == DK_Q && df != 0u, &orep);
    if (i0 < 1u || (uint64_t)i0 > hi || orb == 0u) return 0;
    if (hr->dkind == DK_N) {
        view_rows_minmax(ov->v0 + 32u * ov->v[0], p_max, &r1, &rN);
        return tpipe_ok(out, ov, r1, rN, 4u * i0, i0, 1u, r1, rN, orb, (bias ? 9u : 0u) | 4u | ((uint32_t)orep << 4) | (orep == AMPK_REP_F32 ? 128u : 0u));
    }
    if (df) view_rows_minmax(ov->v0 + 32u * ov->v[0], p_max, &r1, &rN); else rN = p_max;
    set_f32(out, 0, ACC_R, -1, r1, rN, (df ? 4u : 8u) * i0);
    set_slot(out, 1, ACC_W, orep, -1, r1, rN, orb, 0u);
    return 1;
}
static int rope_tens(const op_views *ov, uint32_t s, uint32_t hd, uint32_t tmax) {
    return ten_f32(ov, s, hd / 2u, tmax, 0) && ten_f32(ov, s + 1, hd / 2u, tmax, 0);
}
PLAN_STAGE int decode_op(const uint8_t *o, const uint8_t *v0, const uint8_t *ts,
                         const ampk_prefix_info *pi, uint32_t prog, op_desc *out) {
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), n = o[AMPK_O_OPERANDS];
    uint32_t f0 = ampk_le32(o + AMPK_O_F32), f1 = ampk_le32(o + AMPK_O_F32 + 4u), p_max = prog == AMPK_PROG_STEP ? M32(AMPK_M_P) : 1u, iv[6];
    op_views ov = {v0, ts, out->v};
    for (uint32_t k = 0; k < AMPK_OP_SLOTS; k++) {
        out->v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
        iv[k] = ampk_le32(o + AMPK_O_INTS + 4u * k);
    }
    out->n = n; out->scratch = 0u; if (op - 1u >= AMPK_OP_MAX) return 0;
    const op_rule *hr = &k_op_rules[op]; uint32_t wn = hr->base_n, f0m = hr->f0_mode, i0 = iv[0], i1 = iv[1], r1 = 1u, rN = 1u; int bias = (fl & F_B) != 0u;
    if (hr->n_mode == NM_B && bias) wn++;
    else if (hr->n_mode == NM_R && (fl & F_R)) wn += 2u;
    else if (hr->n_mode == NM_34 && n == 4u) wn = 4u;
    else if (hr->n_mode == NM_AT) { if (i1 > 1u) return 0; wn = i1 ? 4u : 2u; }
    else if (hr->n_mode == NM_PL) { if (i0 > 2u) return 0; if (i0 == 2u) { wn = 4u; f0m = 2u; } }
    if ((fl & ~(uint32_t)hr->ok_fl) != 0u || n != wn || f1 != 0u) return 0;
    for (uint32_t k = hr->max_i; k < 6u; k++) if (iv[k] != 0u) return 0;
    if (!(f0m == 0u ? f0 == 0u : f0m == 1u ? f0 == M32(AMPK_M_NORM_EPS) : f32_finite_pos(f0))) return 0;
    if (hr->dkind != DK_C) return decode_op_rule(hr, &ov, pi, op, fl, n, i0, i1, p_max, bias, out);
    uint32_t emb = M32(AMPK_M_EMBED), heads = M32(AMPK_M_HEADS), kvh = M32(AMPK_M_KV_HEADS), hd = M32(AMPK_M_HEAD_DIM), tsrc = M32(AMPK_M_T_SRC), tmax = M32(AMPK_M_T_MAX), krb = 4u * kvh * hd;
    uint32_t k, nr, im, ps, fft, mel, hid, d, rb0, td1, tr1, r2_1, r2_N, rb2, tfl = 4u;
    switch (op) {
        case AMPK_OP_EMBED: case AMPK_OP_LOGITS: {
            int e = (op == AMPK_OP_EMBED);
            int dt = ten_info_at(&ov, !e, 0, &k, &nr);
            if (dt < 0 || k != emb || nr != M32(AMPK_M_VOCAB)) return 0;
            if (e && ampk_le64(v0 + 32u * ov.v[1] + AMPK_V_OFFSET) != 0u) return 0;
            if (e) set_slot(out, 1, ACC_R, AMPK_REP_I32, -1, 1u, p_max, 4u, AMPK_ROLE_TOKENS_IN);
            else if (dt >= AMPK_DT_Q4_0) out->scratch = a8_bytes(emb, dt <= AMPK_DT_Q8_0 ? AMPK_REP_A8_32 : AMPK_REP_A8_256);
            set_f32(out, e ? 2 : 0, e ? ACC_W : ACC_R, -1, 1u, p_max, 4u * emb);
            return 1;
        }
        case AMPK_OP_HEAD_RMSNORM: case AMPK_OP_ROPE:
            if (i0 != heads && i0 != kvh) return 0;
            set_f32(out, 0, ACC_RW, -1, 1u, p_max, 4u * i0 * hd);
            if (op == AMPK_OP_HEAD_RMSNORM) return ten_vec(&ov, 1, hd);
            return i1 == M32(AMPK_M_ROPE_MODE) && rope_tens(&ov, 1u, hd, tmax);
        case AMPK_OP_MATMUL: {
            int dt = ten_info_at(&ov, 0, 1, &k, &nr);
            if (dt < 0 || k > meta_width(pi, 0) || nr > meta_width(pi, 1)) return 0;
            if (bias && !ten_vec(&ov, 3, (uint32_t)nr)) return 0;
            uint8_t irep = dt < AMPK_DT_Q4_0 ? AMPK_REP_F32 : dt <= AMPK_DT_Q8_0 ? AMPK_REP_A8_32 : AMPK_REP_A8_256;
            view_rows_minmax(v0 + 32u * ov.v[1], p_max, &r1, &rN);
            if (prog != AMPK_PROG_STEP && (r1 != rN || (r1 != 1u && r1 != tsrc))) return 0;
            set_slot(out, 1, ACC_R, irep, -1, r1, rN, irep == AMPK_REP_F32 ? 4u * k : a8_bytes(k, irep), 0u);
            set_f32(out, 2, ACC_W, -1, r1, rN, 4u * (uint32_t)nr);
            return 1;
        }
        case AMPK_OP_CONCAT:
            if (i0 - 4u > 262140u || i1 - 4u > 262140u || ((i0 | i1) & 3u) != 0u) return 0;
            view_rows_minmax(v0 + 32u * ov.v[0], 1u, &r1, &rN);
            set_f32(out, 2, ACC_W, -1, r1, rN, i0 + i1);
            return set_f32_seq(out, 0u, 2u, 0u, -1, r1, rN, i0, i1);
        case AMPK_OP_REFLECT_PAD:
            if (i0 - 1u >= 480000u || i1 >= i0 || iv[2] >= ((fl & F_P) ? 480001u : i0)) return 0;
            view_rows_minmax(v0 + 32u * ov.v[0], 1u, &r1, &rN);
            return set_f32_seq(out, 0u, 2u, 2u, -1, r1, rN, 4u * i0, 4u * (i0 + i1 + iv[2]));
        case AMPK_OP_POS_EMBED:
            tr1 = prog == AMPK_PROG_STEP ? tmax : tsrc; r1 = r2_1 = prog == AMPK_PROG_STEP ? 1u : tsrc; rN = r2_N = prog == AMPK_PROG_STEP ? p_max : tsrc;
            rb0 = rb2 = 4u * emb; td1 = emb; tfl = 128u; goto do_tpipe;
        case AMPK_OP_KV_WRITE: case AMPK_OP_CROSS_KV: {
            int kv = (op == AMPK_OP_KV_WRITE);
            if (i0 >= M32(AMPK_M_LAYERS) || (!kv && tsrc < 1u)) return 0;
            if (kv && (fl & F_R) && !rope_tens(&ov, 2u, hd, tmax)) return 0;
            return set_f32_seq(out, 0u, 2u, 0u, -1, kv ? 1u : tsrc, kv ? p_max : tsrc, krb, krb);
        }
        case AMPK_OP_ATTN: case AMPK_OP_CROSS_ATTN:
            d = 4u * heads * hd; out->scratch = (uint64_t)(heads / kvh) * (264u + 4u * (uint64_t)hd);
            if (op == AMPK_OP_CROSS_ATTN || i1 == 0u)
                return i0 < M32(AMPK_M_LAYERS) && (op == AMPK_OP_ATTN || tsrc >= 1u) &&
                       set_f32_seq(out, 0u, 2u, 2u, 0, 1u, p_max, d, d);
            if (i0 != 0u || tsrc < 1u) return 0;
            set_f32(out, 3, ACC_W, -1, tsrc, tsrc, d);
            return set_f32_seq(out, 0u, 3u, 0u, -1, tsrc, tsrc, d, krb);
        case AMPK_OP_LOGIT_RULES: return 1;
        case AMPK_OP_STFT_POWER: {
            if (i0 - 1u >= 4096u) return 0;
            uint32_t need_samples = (i0 - 1u) * 160u + 400u; out->scratch = 4u * 400u;
            r1 = rN = 1u; rb0 = 4u * need_samples; td1 = 400u; tr1 = 1u; r2_1 = r2_N = i0; rb2 = 4u * M32(AMPK_M_FFT_BINS); tfl = n == 4u ? 10u : 0u; goto do_tpipe;
        }
        case AMPK_OP_MEL_LOG:
            if (i0 - 1u >= 4096u) return 0;
            fft = M32(AMPK_M_FFT_BINS); mel = M32(AMPK_M_MEL_BINS); r1 = rN = r2_1 = r2_N = i0; rb0 = 4u * fft; td1 = fft; tr1 = mel; rb2 = 4u * mel; goto do_tpipe;
        case AMPK_OP_CONV1D:
            k = (fl & F_C) ? 2u : 0u;
            if (i0 - 1u >= 2048u || i1 - 1u >= 2048u || iv[2] - 1u >= 1024u || !iv[3] || iv[4] - 1u >= 4096u || iv[4] + k < iv[2] || iv[5] != (iv[4] + k - iv[2]) / iv[3] + 1u) return 0;
            out->scratch = 4u * (uint64_t)i0 * iv[2]; r1 = rN = iv[4]; rb0 = 4u * i0; td1 = i0 * iv[2]; tr1 = i1; r2_1 = r2_N = iv[5]; rb2 = 4u * i1; tfl = 4u | (bias ? 1u : 0u); goto do_tpipe;
        case AMPK_OP_LSTM:
            hid = M32(AMPK_M_VAD_LSTM_HIDDEN);
            if (i0 - 1u >= 1024u || i1 != hid || !ten_f32(&ov, 2, i0 + hid, 4u * hid, 1) || (bias && !ten_vec(&ov, 5, 4u * hid))) return 0;
            set_f32_seq(out, 0u, 2u, 0u, -1, 1u, 1u, 4u * i0, 8u * hid);
            set_f32_seq(out, 3u, 2u, 3u, -1, 1u, 1u, 4u * hid, 8u * hid);
            out->s[1].req_role = AMPK_ROLE_VAD_STATE;
            out->s[4].req_role = AMPK_ROLE_VAD_STAGE;
            return 1;
        case AMPK_OP_IMAGE_NORM:
            im = M32(AMPK_M_IMAGE_SIZE);
            d = 3u * im * im;
            set_slot(out, 0, ACC_R, AMPK_REP_U8, -1, 1u, 1u, d, AMPK_ROLE_RGB_IN);
            set_f32(out, 1, ACC_W, -1, 1u, 1u, 4u * d);
            return 1;
        case AMPK_OP_PATCH_EMBED: {
            im = M32(AMPK_M_IMAGE_SIZE); ps = M32(AMPK_M_PATCH_SIZE); uint32_t side = im / ps, grid = side * side;
            if (im < ps || i0 < 1u || i0 > grid || (i0 != tsrc && i0 + 1u != tsrc)) return 0;
            out->scratch = 12u * (uint64_t)ps * ps; r1 = rN = 1u; rb0 = 12u * im * im; td1 = 3u * ps * ps; tr1 = emb; r2_1 = r2_N = i0; rb2 = 4u * emb; tfl = 4u | (bias ? 1u : 0u); goto do_tpipe;
        }
        case AMPK_OP_CLS_PREPEND:
            if (i0 < 1u || i0 + 1u != tsrc) return 0;
            r1 = rN = i0; r2_1 = r2_N = tsrc; rb0 = rb2 = 4u * emb; td1 = emb; tr1 = 1u; goto do_tpipe;
        case AMPK_OP_POOL: {
            uint32_t p2 = i0 == 2u; d = p2 ? heads * hd : emb;
            if (p2 && !ten_vec(&ov, 0, d)) return 0;
            if (p2) out->scratch = 264u + 4u * (uint64_t)hd;
            set_f32(out, 1u + 2u * p2, ACC_W, -1, 1u, 1u, 4u * d);
            return set_f32_seq(out, p2, p2 + 1u, 0u, -1, tsrc, tsrc, 4u * d, 4u * d);
        }
        default: return 0;
    }
do_tpipe:
    return tpipe_ok(out, &ov, r1, rN, rb0, td1, tr1, r2_1, r2_N, rb2, tfl | ((uint32_t)AMPK_REP_F32 << 4));
}
static int views_identical(const uint8_t *va, const uint8_t *vb) { for (uint32_t k = 0u; k < 32u; k++) if (va[k] != vb[k]) return 0; return 1; }
/* Structural validation guarantees positive u32 rows, 0 < width <= stride and 48-bit offsets. */
_Static_assert(AMPK_VALUE_LIMIT == (UINT64_C(1) << 48), "ampk_view_s limit");
int64_t ampk_view_end(int64_t off, int64_t st, int64_t w, int64_t n);
int64_t ampk_view_hit(int64_t d, int64_t st, int64_t w, int64_t n, int64_t other);
typedef struct { const uint8_t *v0; const uint16_t *vids; uint32_t *xs; int16_t *tr; uint32_t st, p_max, nc; } sweep_ctx;
/* Same buffer implies identical stride. Since rows1 <= rowsN, testing the maximal extent covers both. */
static int view_bytes_overlap(const vinfo *a, const vinfo *b) {
    if (a->off > b->off) return ampk_view_hit(a->off - b->off, b->st, b->rb, b->rN, a->rb);
    return ampk_view_hit(b->off - a->off, a->st, a->rb, a->rN, b->rb);
}
PLAN_NOINLINE uint64_t ev_row(const sweep_ctx *sc, uint16_t e) {
    const uint8_t *v = sc->v0 + 32u * sc->vids[e >> 2];
    return ampk_le64(v + AMPK_V_OFFSET) / sc->st + ((e >> 1) & 1u) + ((e & 1u) ? view_rN(v, sc->p_max) : 0u);
}
static int sort_gt_at(const void *base, uint32_t mode, const sweep_ctx *sc, uint32_t i, uint32_t j) {
    if (mode < 2u) {
        const span_rec *a = &((const span_rec *)base)[i], *b = &((const span_rec *)base)[j];
        return a->lo != b->lo ? a->lo > b->lo : a->hi > b->hi;
    }
    if (mode == 2u) return ((const uint32_t *)base)[i] > ((const uint32_t *)base)[j];
    const uint16_t *ev = (const uint16_t *)base; return ev_row(sc, ev[i]) > ev_row(sc, ev[j]);
}
static void sort_swap_at(void *base, uint32_t esz, uint32_t i, uint32_t j) {
    uint8_t *p = (uint8_t *)base + (size_t)i * esz, *q = (uint8_t *)base + (size_t)j * esz;
    for (uint32_t k = 0u; k < esz; k++) { uint8_t t = p[k]; p[k] = q[k]; q[k] = t; }
}
static void heap_sort(void *base, uint32_t n, uint32_t mode, const sweep_ctx *sc) {
    uint32_t esz = mode < 2u ? (uint32_t)sizeof(span_rec) : mode == 2u ? 4u : 2u;
    for (uint32_t start = n / 2u, end = n; end > 1u;) {
        uint32_t root = start > 0u ? --start : (sort_swap_at(base, esz, 0u, --end), 0u);
        for (uint32_t ch; (ch = 2u * root + 1u) < end; root = ch) {
            if (ch + 1u < end && sort_gt_at(base, mode, sc, ch + 1u, ch)) ch++;
            if (!sort_gt_at(base, mode, sc, ch, root)) break;
            sort_swap_at(base, esz, root, ch);
        }
    }
}
#define sort_spans(a, n) heap_sort((a), (n), 0, 0)
static uint32_t lb_u32(const uint32_t *a, uint32_t n, uint32_t x) {
    uint32_t lo = 0u, hi = n; while (lo < hi) { uint32_t mid = (lo + hi) >> 1; if (a[mid] < x) lo = mid + 1u; else hi = mid; } return lo;
}
/* Iterative non-power-of-2 2*m zero-lazy relative segment tree: min(tr[2*p], tr[2*p+1]) == 0, tr[1] == global min. */
PLAN_NOINLINE void seg_add_col(const sweep_ctx *sc, uint32_t cl, uint32_t ch, int d) {
    uint32_t m = sc->nc - 1u, l = lb_u32(sc->xs, sc->nc, cl), r = lb_u32(sc->xs, sc->nc, ch);
    if (l >= r) return;
    int16_t *tr = sc->tr; uint32_t l0 = l + m, r0 = r + m;
    for (uint32_t a = l0, b = r0; a < b; a >>= 1, b >>= 1) {
        if (a & 1u) { tr[a] = (int16_t)(tr[a] + d); a++; }
        if (b & 1u) { --b; tr[b] = (int16_t)(tr[b] + d); }
    }
    for (uint32_t q = 0u; q < 2u; q++) for (uint32_t p = (q ? r0 - 1u : l0) >> 1; p > 0u; p >>= 1) {
        uint32_t c = 2u * p; int x = tr[c], y = tr[c + 1u], mn = x < y ? x : y;
        tr[c] = (int16_t)(x - mn); tr[c + 1u] = (int16_t)(y - mn); tr[p] = (int16_t)(tr[p] + mn);
    }
}
/* O(V log V) 2D sweep-line + segment-tree coverage of [0, target_end) by equal-stride views in a bucket list. */
PLAN_NOINLINE int check_strided_cover(work_ctx *wc, uint32_t st, uint64_t target_end, uint32_t head) {
    if (target_end == 0u) return 1;
    if (st == 0u || head == UINT32_MAX) return 0;
    uint64_t full = target_end / st, tail = target_end - full * st, end_row = full + (tail > 0u ? 1u : 0u);
    uint32_t *xs = wc->writes, nx = 3u, ne = 0u, idx = 0u;
    uint16_t *vids = (uint16_t *)(xs + (2u * wc->nv + 3u)), *ev = vids + wc->nv;
    sweep_ctx sc = {wc->v0, vids, xs, 0, st, wc->p_max, 0u}; xs[0] = 0u; xs[1] = st; xs[2] = (uint32_t)tail;
    for (uint32_t vid = head; vid != UINT32_MAX; vid = wc->vnext[vid], idx++) {
        if (idx >= 16384u) return 0;
        vids[idx] = (uint16_t)vid; const uint8_t *v = wc->v0 + 32u * vid;
        uint64_t off = ampk_le64(v + AMPK_V_OFFSET), r0 = off / st;
        uint32_t c0 = (uint32_t)(off - r0 * st), rb = ampk_le32(v + AMPK_V_ROW_BYTES), rN = view_rN(v, wc->p_max);
        uint64_t ce = (uint64_t)c0 + rb; uint32_t nr = ce > st ? 2u : 1u;
        xs[nx++] = c0; xs[nx++] = nr > 1u ? (uint32_t)(ce - st) : (uint32_t)ce;
        for (uint32_t k = 0u; rN && k < nr && r0 + k < end_row; k++) {
            uint16_t base = (uint16_t)((idx << 2) | (k << 1)); ev[ne++] = base;
            if (r0 + k + rN < end_row) ev[ne++] = (uint16_t)(base | 1u);
        }
    }
    heap_sort(xs, nx, 2u, 0); uint32_t nc = 1u; for (uint32_t i = 1u; i < nx; i++) if (xs[i] != xs[nc - 1u]) xs[nc++] = xs[i];
    heap_sort(ev, ne, 3u, &sc); sc.tr = (int16_t *)(ev + ne); sc.nc = nc; AMPK_MEMSET(sc.tr, 0, (size_t)2u * (nc - 1u) * sizeof(int16_t));
    uint32_t ei = 0u;
    for (uint64_t cur = 0u, next; cur < end_row; cur = next) {
        if (tail > 0u && cur == full) seg_add_col(&sc, (uint32_t)tail, st, 1);
        next = cur < full ? full : end_row;
        for (; ei < ne; ei++) {
            uint16_t e = ev[ei]; uint64_t er = ev_row(&sc, e); if (er != cur) { if (er < next) next = er; break; }
            const uint8_t *v = wc->v0 + 32u * vids[e >> 2]; uint32_t c0 = (uint32_t)(ampk_le64(v + AMPK_V_OFFSET) % st), rb = ampk_le32(v + AMPK_V_ROW_BYTES);
            uint64_t ce = (uint64_t)c0 + rb;
            seg_add_col(&sc, (e & 2u) ? 0u : c0, (e & 2u) ? (uint32_t)(ce - st) : (ce <= st ? (uint32_t)ce : st), (e & 1u) ? -1 : 1);
        }
        if (sc.tr[1] < 1) return 0;
    }
    return 1;
}
/* Bucket each used view once. Persistent output coverage counts only writes, never reads. */
static int covers_buffer(work_ctx *wc, uint32_t b, uint64_t target) {
    uint32_t head = wc->vhead[b], n = 0;
    if (wc->bufs[b].has_subrow) return check_strided_cover(wc, wc->bufs[b].stride, target, head);
    for (uint32_t id = head; id != UINT32_MAX; id = wc->vnext[id]) {
        vinfo v;
        load_view(wc->v0 + 32u * id, wc->p_max, &v);
        uint64_t end = wc->prog == AMPK_PROG_STEP ? v.off + v.rb : (uint64_t)ampk_view_end(v.off, v.st, v.rb, v.rN);
        wc->spans[n++] = (span_rec){v.off, end, 0, 0};
    }
    sort_spans(wc->spans, n);
    uint64_t reach = 0;
    for (uint32_t i = 0; i < n && wc->spans[i].lo <= reach; i++) reach = max_u64(reach, wc->spans[i].hi);
    return reach >= target;
}
static int check_canonical_prog(uint32_t prog, work_ctx *wc, ampk_diag *d) {
    /* Preserve diagnostic priority: row ends, contiguous coverage, then strided coverage. */
    for (int pass = -1; pass <= 1; pass++) for (uint32_t b = 0; b < wc->nb; b++) {
        const buf_state *bs = &wc->bufs[b];
        if (bs->role || bs->first_op < 0) continue;
        if (pass < 0 && (bs->row_end_ovf || bs->stride != bs->max_row_end)) return REJ(CANONICAL, b);
        uint64_t target = prog == AMPK_PROG_STEP ? bs->stride : bs->prog_max_end;
        if (pass == bs->has_subrow && !covers_buffer(wc, b, target)) return REJ(CANONICAL, b);
    }
    return AMPK_OK;
}
static int check_role_written(uint8_t role, work_ctx *wc) {
    for (uint32_t b = 0; b < wc->nb; b++)
        if (wc->bufs[b].role == role) return covers_buffer(wc, b, ampk_le64(wc->m + 16u + 32u * b + AMPK_B_SIZE));
    return 0;
}
/* Both operands already passed the same buffer's stride, representation and unit-alignment checks. */
static int check_init_read(const vinfo *r, const work_ctx *wc) {
    const buf_state *bs = &wc->bufs[r->tgt];
    if (bs->role) return 1;
    uint32_t avail = bs->wcount < AMPK_INIT_RECENT_WRITES ? bs->wcount : AMPK_INIT_RECENT_WRITES;
    const uint32_t *base = wc->writes + r->tgt * AMPK_INIT_RECENT_WRITES;
    for (uint32_t k = 0; k < avail; k++) {
        vinfo w;
        load_view(wc->v0 + 32u * base[(bs->wcount - 1u - k) % AMPK_INIT_RECENT_WRITES], wc->p_max, &w);
        if (!view_bytes_overlap(&w, r)) continue;
        return w.off <= r->off && r->off + r->rb <= w.off + w.rb && w.r1 >= r->r1 && w.rN >= r->rN;
    }
    return 0;
}
static int check_op_operands(uint32_t i, uint32_t op, const op_desc *desc, work_ctx *wc, vinfo *views) {
    ampk_diag *d = wc->d;
    const uint8_t *v0 = wc->v0, *m = wc->m;
    uint32_t prog = wc->prog, p_max = wc->p_max;
    for (uint32_t s = 0; s < desc->n; s++) {
        const slot_spec *sl = &desc->s[s];
        if (sl->acc == ACC_TENSOR) continue;
        wc->vused[desc->v[s]] |= sl->acc == ACC_R ? 1u : 3u;
        const uint8_t *v = v0 + 32u * desc->v[s];
        vinfo *vi = &views[s];
        load_view(v, p_max, vi);
        uint32_t b = vi->tgt, mode = ampk_le32(v + AMPK_V_MODE), st = vi->st, rb = vi->rb;
        uint32_t vr1 = vi->r1, vrN = vi->rN;
        uint64_t off = vi->off, bsize = ampk_le64(m + 16u + 32u * b + AMPK_B_SIZE);
        uint64_t endN = (uint64_t)ampk_view_end(off, st, rb, vrN);
        if (prog == AMPK_PROG_STEP && (mode != AMPK_ROWS_N || rb > st || off > st - rb)) return REJ(DATAFLOW, i);
        if (vr1 != sl->rows1 || vrN != sl->rowsN || (sl->acc == ACC_R ? rb < sl->row_bytes : rb != sl->row_bytes)) return REJ(OP_FOOTPRINT, i);
        if (endN == UINT64_MAX || endN > bsize) return REJ(OP_FOOTPRINT, i);
        uint32_t unit = rep_unit(sl->rep); if (unit == 0u || off % unit != 0u || st % unit != 0u || rb % unit != 0u) return REJ(OP_REP_ALIGN, i);
        buf_state *bs = &wc->bufs[b]; if (sl->req_role != 0u && bs->role != sl->req_role) return REJ(OP_ROLE, i);
        if (bs->role != 0u) {
            if (sl->rep != role_rep(bs->role)) return REJ(OP_REP_ALIGN, i);
            if (sl->acc != ACC_R && !(WRITABLE_ROLES & (1u << bs->role))) return REJ(OP_ROLE, i);
            if (sl->acc != ACC_W && !role_read_allowed(bs->role, op)) return REJ(OP_ROLE, i);
        }
        if (bs->rep != 0u && bs->rep != sl->rep) return REJ(OP_REP_ALIGN, i);
        if (bs->stride != 0u && bs->stride != st) return ampk_reject(d, prog == AMPK_PROG_STEP ? AMPK_CHK_DATAFLOW : AMPK_CHK_CANONICAL, i);
        bs->rep = sl->rep; bs->stride = st; if (prog != AMPK_PROG_STEP && vrN > 1u && rb < st) bs->has_subrow = 1u;
        uint64_t row_end = prog == AMPK_PROG_STEP ? off + rb : (vrN == 1u ? (uint64_t)rb : (off % st) + rb);
        if (row_end > 0xFFFFFFFFull) bs->row_end_ovf = 1u; else if ((uint32_t)row_end > bs->max_row_end) bs->max_row_end = (uint32_t)row_end;
        bs->prog_max_end = max_u64(bs->prog_max_end, endN); bs->global_max_end = max_u64(bs->global_max_end, endN);
    }
    /* At most six slots. Only buffer views have decoded geometry. */
    for (uint32_t a = 0; a < desc->n; a++) {
        if (desc->s[a].acc < ACC_W) continue;
        for (uint32_t b = 0; b < desc->n; b++) {
            if (b == a || !desc->s[b].acc || views[b].tgt != views[a].tgt) continue;
            if (!view_bytes_overlap(&views[a], &views[b])) continue;
            const uint8_t *va = v0 + 32u * desc->v[a], *vb = v0 + 32u * desc->v[b];
            if (desc->s[b].acc != ACC_R) return REJ(OP_ALIAS, i);
            int allowed = (desc->s[a].inplace == (int8_t)b) || ((op == AMPK_OP_ADD || op == AMPK_OP_MUL) && b <= 1u);
            if (!allowed || !views_identical(va, vb)) return REJ(OP_ALIAS, i);
        }
    }
    return AMPK_OK;
}
PLAN_STAGE int check_one_op(uint32_t i, work_ctx *wc, prog_df *df) {
    ampk_diag *d = wc->d; const ampk_prefix_info *pi = wc->pi; const uint8_t *o = wc->o0 + 64u * i, *v0 = wc->v0, *ts = wc->ts;
    uint32_t op = ampk_le16(o + AMPK_O_OPCODE), fl = ampk_le16(o + AMPK_O_FLAGS), prog = wc->prog;
    uint32_t kind = M32(AMPK_M_MODEL_KIND);
    uint64_t per_thread = wc->per_thread;
    if (prog > AMPK_PROG_IMAGE_ENCODE || !(prog_allowlist[prog] & (UINT64_C(1) << op))) return REJ(OP_ALLOWLIST, i);
    if ((op == AMPK_OP_CROSS_ATTN || op == AMPK_OP_CROSS_KV || op == AMPK_OP_LOGIT_RULES) && kind != AMPK_KIND_WHISPER) return REJ(OP_ALLOWLIST, i);
    if ((op == AMPK_OP_ROPE || (op == AMPK_OP_KV_WRITE && (fl & F_R) != 0u)) && kind != AMPK_KIND_TEXT) return REJ(OP_ALLOWLIST, i);
    if (op == AMPK_OP_ATTN) { uint32_t amode = ampk_le32(o + AMPK_O_INTS + 4u); if ((prog == AMPK_PROG_STEP && amode == 1u) || (prog != AMPK_PROG_STEP && amode == 0u)) return REJ(OP_ALLOWLIST, i); }
    op_desc desc = {0}; if (!decode_op(o, v0, ts, pi, prog, &desc)) return REJ(OP_SIG, i);
    for (uint32_t s = 0; s < desc.n; s++)
        if (view_is_tensor(v0 + 32u * desc.v[s]) != (desc.s[s].acc == ACC_TENSOR)) return REJ(OP_SIG, i);
    if (desc.scratch > per_thread) return REJ(OP_SCRATCH, i);
    vinfo views[AMPK_OP_SLOTS];
    int rc = check_op_operands(i, op, &desc, wc, views);
    if (rc != AMPK_OK) return rc;
    for (uint32_t s = 0; s < desc.n; s++) {
        if (!desc.s[s].acc) continue;
        buf_state *bs = &wc->bufs[views[s].tgt];
        if (bs->last_op == (int32_t)i) continue;
        if (++bs->ref_count > AMPK_BUF_MAX_OPS_PER_PROG) return REJ(BUF_REFS, views[s].tgt);
        if (bs->first_op < 0) bs->first_op = (int32_t)i;
        bs->last_op = (int32_t)i;
        bs->used_ever = 1u;
    }
    for (uint32_t s = 0; s < desc.n; s++)
        if ((desc.s[s].acc & ACC_R) && !check_init_read(&views[s], wc)) return REJ(INIT, i);
    for (uint32_t s = 0; s < desc.n; s++) {
        if (desc.s[s].acc < ACC_W) continue;
        uint32_t b = views[s].tgt;
        if (wc->bufs[b].role == 0u)
            wc->writes[b * AMPK_INIT_RECENT_WRITES + wc->bufs[b].wcount++ % AMPK_INIT_RECENT_WRITES] = desc.v[s];
    }
    uint32_t l = ampk_le32(o + AMPK_O_INTS);
    if (prog == AMPK_PROG_STEP) {
        if (df->logits != (op == AMPK_OP_LOGIT_RULES)) return REJ(DATAFLOW, i);
        if (op == AMPK_OP_LOGITS || op == AMPK_OP_LOGIT_RULES) df->logits++;
        if (op != AMPK_OP_KV_WRITE && op != AMPK_OP_ATTN) return AMPK_OK;
    } else if (op != AMPK_OP_CROSS_KV) return AMPK_OK;
    if (df->layer[l] != (op == AMPK_OP_ATTN)) return REJ(DATAFLOW, i);
    df->layer[l]++;
    return AMPK_OK;
}
static int buf_live(const buf_state *b, int32_t lo, int32_t hi, int32_t *f, int32_t *l) { if (b->role == 0u && b->first_op < 0) return 0; *f = b->role ? lo : b->first_op; *l = b->role ? hi : b->last_op; return 1; }
static void bit_add(uint32_t *bit, uint32_t m, uint32_t i, uint32_t delta) { for (; i <= m; i += i & (~i + 1u)) bit[i] += delta; }
static void bit_pair(uint32_t *base, uint32_t m, uint32_t l, uint32_t r, uint32_t d) { bit_add(base, m, l, d); bit_add(base + m + 1u, m, r, d); }
static uint32_t bit_sum(const uint32_t *bit, uint32_t i) { uint32_t s = 0u; for (; i > 0u; i &= i - 1u) s += bit[i]; return s; }
static uint32_t bit_ov(const uint32_t *base, uint32_t m, uint32_t l, uint32_t r) { return bit_sum(base, r) - bit_sum(base + m + 1u, l - 1u); }
/* Predicate 4: O(nb log nb) worst-case 2D sweep over [off, off+sz) x [first_op, last_op] using dual BITs. */
PLAN_NOINLINE int check_liveness(work_ctx *wc, int32_t p_lo, int32_t p_hi) {
    const uint8_t *m = wc->m; ampk_diag *d = wc->d; uint32_t *id = wc->writes, nl = 0u; int32_t af, al, bf, bl;
    for (uint32_t b = 0u; b < wc->nb; b++) {
        uint64_t sz = ampk_le64(m + 16u + 32u * b + AMPK_B_SIZE); if (sz == 0u || !buf_live(&wc->bufs[b], p_lo, p_hi, &af, &al)) continue;
        wc->spans[2u * nl] = (span_rec){(uint64_t)(uint32_t)af, 0u, nl << 1, 0u};
        wc->spans[2u * nl + 1u] = (span_rec){(uint64_t)(uint32_t)al, 0u, (nl << 1) | 1u, 0u}; id[nl++] = b;
    }
    if (nl < 2u) return AMPK_OK;
    uint32_t ne = 2u * nl, m_rk = 0u;
    sort_spans(wc->spans, ne);
    uint32_t *L = id + nl, *R = L + nl, *snap = R + nl;
    for (uint32_t i = 0u; i < ne; i++) {
        if (i == 0u || wc->spans[i].lo != wc->spans[i - 1u].lo) m_rk++;
        uint32_t t = wc->spans[i].tag; if (t & 1u) R[t >> 1] = m_rk; else L[t >> 1] = m_rk;
    }
    uint32_t bsz_u = m_rk + 1u, *act = snap + nl, *cum = act + 2u * bsz_u; AMPK_MEMSET(act, 0, (size_t)4u * bsz_u * sizeof(uint32_t));
    for (uint32_t s = 0u; s < nl; s++) {
        const uint8_t *be = m + 16u + 32u * id[s]; uint64_t off = ampk_le64(be + AMPK_B_OFFSET), sz = ampk_le64(be + AMPK_B_SIZE);
        wc->spans[2u * s] = (span_rec){off + sz, 0u, s, 0u}; wc->spans[2u * s + 1u] = (span_rec){off, 1u, s, 0u};
    }
    sort_spans(wc->spans, ne);
    uint32_t a_min = UINT32_MAX;
    for (uint32_t i = 0u; i < ne; i++) {
        uint32_t s = wc->spans[i].tag, b = id[s], ls = L[s], rs = R[s], st_ev = (uint32_t)wc->spans[i].hi;
        if (st_ev) snap[s] = bit_ov(cum, m_rk, ls, rs);
        uint32_t ov = bit_ov(st_ev ? act : cum, m_rk, ls, rs); if ((st_ev ? ov > 0u : ov - snap[s] > 1u) && b < a_min) a_min = b;
        bit_pair(act, m_rk, ls, rs, st_ev ? 1u : (uint32_t)-1); if (st_ev) bit_pair(cum, m_rk, ls, rs, 1u);
    }
    if (a_min == UINT32_MAX) return AMPK_OK;
    const uint8_t *ba = m + 16u + 32u * a_min; uint64_t aoff = ampk_le64(ba + AMPK_B_OFFSET), asz = ampk_le64(ba + AMPK_B_SIZE);
    buf_live(&wc->bufs[a_min], p_lo, p_hi, &af, &al);
    for (uint32_t b = a_min + 1u; b < wc->nb; b++) {
        if (!buf_live(&wc->bufs[b], p_lo, p_hi, &bf, &bl) || af > bl || bf > al) continue;
        const uint8_t *be = m + 16u + 32u * b; uint64_t boff = ampk_le64(be + AMPK_B_OFFSET), bsz = ampk_le64(be + AMPK_B_SIZE);
        if (bsz != 0u && aoff < boff + bsz && boff < aoff + asz) return REJ(LIVE_OVERLAP, b);
    }
    return AMPK_OK;
}
PLAN_STAGE int check_one_program(work_ctx *wc, uint32_t prog, uint32_t first, uint32_t count) {
    const ampk_prefix_info *pi = wc->pi;
    ampk_diag *d = wc->d;
    uint32_t kind = M32(AMPK_M_MODEL_KIND), layers = M32(AMPK_M_LAYERS), p_max = prog == AMPK_PROG_STEP ? M32(AMPK_M_P) : 1u;
    wc->prog = prog; wc->p_max = p_max;
    for (uint32_t b = 0; b < wc->nb; b++)
        wc->bufs[b] = (buf_state){.first_op = -1, .last_op = -1, .global_max_end = wc->bufs[b].global_max_end, .used_ever = wc->bufs[b].used_ever, .role = wc->bufs[b].role};
    AMPK_MEMSET(wc->vused, 0, wc->nv); prog_df df = {0}; int rc;
    for (uint32_t i = first; i < first + count; i++) if ((rc = check_one_op(i, wc, &df)) != AMPK_OK) return rc;
    AMPK_MEMSET(wc->vhead, 0xff, wc->nb * sizeof(uint32_t));
    for (uint32_t id = 0; id < wc->nv; id++) {
        if (!wc->vused[id]) continue;
        uint32_t b = ampk_le32(wc->v0 + 32u * id + AMPK_V_TARGET);
        if (wc->bufs[b].role && !(wc->vused[id] & 2u)) continue;
        wc->vnext[id] = wc->vhead[b];
        wc->vhead[b] = id;
    }
    if (prog == AMPK_PROG_STEP) {
        for (uint32_t l = 0; l < layers; l++) if (df.layer[l] != 2) return REJ(DATAFLOW, l);
        if (!df.logits) return REJ(OP_ROLE, AMPK_ROLE_LOGITS_OUT);
        if (kind == AMPK_KIND_WHISPER && df.logits != 2) return REJ(OP_ROLE, AMPK_ROLE_LOGIT_MASK);
    } else if (prog == AMPK_PROG_AUDIO_ENCODE) {
        for (uint32_t l = 0; l < layers; l++) if (!df.layer[l]) return REJ(OP_ROLE, AMPK_ROLE_ENCODER_KV);
    } else {
        uint8_t role = prog == AMPK_PROG_IMAGE_ENCODE ? AMPK_ROLE_EMBEDDING_OUT : AMPK_ROLE_VAD_PROB_OUT;
        if (!check_role_written(role, wc)) return REJ(OP_ROLE, role);
        if (prog == AMPK_PROG_VAD_STEP && !check_role_written(AMPK_ROLE_VAD_STAGE, wc))
            return REJ(OP_ROLE, AMPK_ROLE_VAD_STAGE);
    }
    if ((rc = check_liveness(wc, (int32_t)first, (int32_t)(first + count - 1u))) != AMPK_OK) return rc;
    return check_canonical_prog(prog, wc, d);
}
static int check_tight_memplan(const uint8_t *m, work_ctx *wc, ampk_diag *d) {
    uint64_t region = ampk_le64(m + AMPK_MP_REGION), max_end = 0u, reach = 0u; uint32_t ns = 0u;
    for (uint32_t b = 0; b < wc->nb; b++) {
        const uint8_t *be = m + 16u + 32u * b; uint64_t off = ampk_le64(be + AMPK_B_OFFSET), sz = ampk_le64(be + AMPK_B_SIZE);
        uint32_t aexp = ampk_le32(be + AMPK_B_ALIGN); uint64_t al = (uint64_t)1u << aexp;
        if (wc->bufs[b].role == 0u) { if (!wc->bufs[b].used_ever) return REJ(CANONICAL, b); if (sz != align_up64(wc->bufs[b].global_max_end, al)) return REJ(CANONICAL, b); }
        max_end = max_u64(max_end, align_up64(off + sz, al)); if (sz > 0u) wc->spans[ns++] = (span_rec){off, off + sz, aexp, 0u};
    }
    if (region != max_end) return REJ(CANONICAL, wc->nb);
    sort_spans(wc->spans, ns);
    for (uint32_t i = 0; i < ns; i++) {
        if (wc->spans[i].lo > reach) {
            uint64_t next_lo = wc->spans[i].lo, max_al = 0u;
            for (uint32_t j = i; j < ns && wc->spans[j].lo == next_lo; j++) max_al = max_u64(max_al, (uint64_t)1u << wc->spans[j].tag);
            if (next_lo - reach >= max_al) return REJ(CANONICAL, wc->nb);
        }
        reach = max_u64(reach, wc->spans[i].hi);
    }
    return AMPK_OK;
}
int ampk_validate_plan_ops(const uint8_t *plan, const uint8_t *memplan, const uint8_t *tensors,
                           const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *d) {
    if (work == 0 || work_bytes < ampk_plan_work_bytes(pi)) return AMPK_ERR_ARG;
    int64_t scratch = ampk_view_scratch(pi->meta, AMPK_META_PREFIX_BYTES, 1);
    if (scratch < 0) return REJ(REGIONS, -scratch);
    uint32_t np = ampk_le32(plan + AMPK_P_PROGRAMS), nv = ampk_le32(plan + AMPK_P_VIEWS);
    uint32_t nb = ampk_le16(memplan + AMPK_MP_BUFFERS), nr = ampk_le16(memplan + AMPK_MP_ROLES);
    const uint8_t *v0 = plan + 16u + 16u * np, *o0 = v0 + 32u * (uint64_t)nv;
    size_t off[5]; work_layout(nb, nv, off); uint8_t *p = (uint8_t *)(((uintptr_t)work + 7u) & ~(uintptr_t)7u);
    work_ctx wc = {(buf_state *)p, (uint32_t *)(p + off[0]), (uint32_t *)(p + off[2]), (uint32_t *)(p + off[3]), (span_rec *)(p + off[1]), p + off[4],
                   o0, v0, memplan, tensors, pi, d, (uint64_t)scratch, nb, nv, 0u, 1u};
    AMPK_MEMSET(wc.bufs, 0, (size_t)nb * sizeof(buf_state));
    for (uint32_t j = 0; j < nr; j++)
        wc.bufs[ampk_le32(memplan + 16u + 32u * nb + 8u * j + AMPK_R_BUFFER)].role = (uint8_t)ampk_le16(memplan + 16u + 32u * nb + 8u * j + AMPK_R_ROLE);
    for (uint32_t pg = 0; pg < np; pg++) {
        const uint8_t *e = plan + 16u + 16u * pg;
        int rc = check_one_program(&wc, ampk_le32(e), ampk_le32(e + AMPK_PG_FIRST), ampk_le32(e + AMPK_PG_COUNT));
        if (rc != AMPK_OK) return rc;
    }
    return check_tight_memplan(memplan, &wc, d);
}
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                            const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *d) {
    if (!work || work_bytes < ampk_plan_work_bytes(pi)) { d->check = AMPK_CHK_OK; d->where = 0; return AMPK_ERR_ARG; }
    int rc = ampk_validate_plan(plan, plan_len, memplan, memplan_len, tensors, tensors_len, pi, d);
    return rc != AMPK_OK ? rc : ampk_validate_plan_ops(plan, memplan, tensors, pi, work, work_bytes, d);
}
#if defined(__clang__)
#pragma clang attribute pop
#endif
