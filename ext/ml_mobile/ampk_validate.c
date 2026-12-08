/* AMPK structural validation: the prefix (Section 7.3, step 2) and the TENSORS section (step 6). Every range
 * check is in subtraction form before any sum is formed, and every product is checked against 2^48 before it
 * is computed (Section 4.1). The order of the checks is part of the contract with lib/ml_mobile/ampk_check.aln:
 * for a package with one defect both report the same AMPK_CHK_* id. */
#include "ampk_validate.h"

static int reject(ampk_diag *d, uint32_t check, uint64_t where) {
    d->check = check;
    d->where = where;
    return AMPK_ERR_FORMAT;
}

static int all_zero(const uint8_t *p, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (p[i] != 0) return 0;
    }
    return 1;
}

/* a * b when it stays below 2^48, else UINT64_MAX (operands below 2^48 too). */
static uint64_t mul48(uint64_t a, uint64_t b) {
    if (a >= AMPK_VALUE_LIMIT || b >= AMPK_VALUE_LIMIT) return UINT64_MAX;
    if (a != 0 && b > (AMPK_VALUE_LIMIT - 1) / a) return UINT64_MAX;
    return a * b;
}

/* Header (Appendix A.1). */
static int check_header(const uint8_t *p, uint64_t observed, int wasm32, ampk_diag *d) {
    if (ampk_le32(p + AMPK_H_MAGIC) != AMPK_MAGIC) return reject(d, AMPK_CHK_MAGIC, AMPK_H_MAGIC);
    if (ampk_le16(p + AMPK_H_MAJOR) != AMPK_MAJOR) return reject(d, AMPK_CHK_VERSION, AMPK_H_MAJOR);
    if (ampk_le32(p + AMPK_H_HEADER_SIZE) != AMPK_HEADER_BYTES) return reject(d, AMPK_CHK_HEADER_SIZE, AMPK_H_HEADER_SIZE);
    uint32_t count = ampk_le32(p + AMPK_H_SECTION_COUNT);
    if (count < 5 || count > AMPK_SLOTS) return reject(d, AMPK_CHK_SECTION_COUNT, AMPK_H_SECTION_COUNT);
    uint64_t fsize = ampk_le64(p + AMPK_H_FILE_SIZE);
    if (fsize != observed || fsize < AMPK_PREFIX_BYTES) return reject(d, AMPK_CHK_FILE_SIZE, AMPK_H_FILE_SIZE);
    if (fsize >= (wasm32 ? AMPK_FILE_LIMIT_WASM32 : AMPK_FILE_LIMIT)) return reject(d, AMPK_CHK_FILE_LIMIT, AMPK_H_FILE_SIZE);
    if (ampk_le32(p + AMPK_H_FLAGS) != 0) return reject(d, AMPK_CHK_HEADER_FLAGS, AMPK_H_FLAGS);
    uint32_t i = 0;
    while (i < AMPK_H_PACKER_BYTES && p[AMPK_H_PACKER + i] != 0) {
        uint8_t c = p[AMPK_H_PACKER + i];
        if (c > 0x7F) return reject(d, AMPK_CHK_PACKER_ID, AMPK_H_PACKER + i);
        i++;
    }
    if (!all_zero(p + AMPK_H_PACKER + i, AMPK_H_PACKER_BYTES - i)) return reject(d, AMPK_CHK_PACKER_ID, AMPK_H_PACKER + i);
    if (ampk_le32(p + AMPK_H_RESERVED0) != 0) return reject(d, AMPK_CHK_HEADER_RESERVED, AMPK_H_RESERVED0);
    if (!all_zero(p + AMPK_H_RESERVED1, AMPK_HEADER_BYTES - AMPK_H_RESERVED1)) {
        return reject(d, AMPK_CHK_HEADER_RESERVED, AMPK_H_RESERVED1);
    }
    return AMPK_OK;
}

/* Descriptor fields, unused slots, kinds and their uniqueness (Appendix A.2). */
static int check_slots(const uint8_t *p, ampk_prefix_info *pi, ampk_diag *d) {
    for (uint32_t i = pi->count; i < AMPK_SLOTS; i++) {
        if (!all_zero(p + AMPK_TABLE_OFFSET + AMPK_SLOT_BYTES * i, AMPK_SLOT_BYTES)) return reject(d, AMPK_CHK_SLOT_UNUSED, i);
    }
    for (uint32_t i = 0; i < pi->count; i++) {
        const uint8_t *s = p + AMPK_TABLE_OFFSET + AMPK_SLOT_BYTES * i;
        ampk_section *sec = &pi->sec[i];
        sec->kind = ampk_le32(s + AMPK_S_KIND);
        sec->flags = ampk_le32(s + AMPK_S_FLAGS);
        sec->offset = ampk_le64(s + AMPK_S_OFFSET);
        sec->size = ampk_le64(s + AMPK_S_SIZE);
        sec->align = ampk_le32(s + AMPK_S_ALIGN);
        int known = sec->kind >= AMPK_SEC_META && sec->kind <= AMPK_SEC_TOKENIZER;
        int required = sec->kind >= AMPK_SEC_META && sec->kind <= AMPK_SEC_MEMPLAN;
        if (ampk_le32(s + AMPK_S_RESERVED) != 0) return reject(d, AMPK_CHK_SLOT_RESERVED, i);
        if ((sec->flags & ~AMPK_SEC_FLAG_OPTIONAL) != 0 || (required && sec->flags != 0)) return reject(d, AMPK_CHK_SLOT_FLAGS, i);
        if (sec->align < AMPK_ALIGN_MIN || sec->align > AMPK_ALIGN_MAX ||
            (sec->kind == AMPK_SEC_META && sec->align > 7) || (sec->kind == AMPK_SEC_WEIGHTS && sec->align != 16)) {
            return reject(d, AMPK_CHK_SLOT_ALIGN, i);
        }
        /* Kind 0 marks an unused slot and is never a section; another unknown kind needs the optional flag. */
        if (sec->kind == 0 || (!known && (sec->flags & AMPK_SEC_FLAG_OPTIONAL) == 0)) return reject(d, AMPK_CHK_KIND_UNKNOWN, i);
        for (uint32_t j = 0; j < i; j++) {
            if (pi->sec[j].kind == sec->kind) return reject(d, AMPK_CHK_KIND_DUPLICATE, i); /* every kind at most once */
        }
        if (known) pi->idx[sec->kind] = (int)i;
    }
    for (uint32_t k = AMPK_SEC_META; k <= AMPK_SEC_MEMPLAN; k++) {
        if (pi->idx[k] < 0) return reject(d, AMPK_CHK_KIND_MISSING, k);
    }
    return AMPK_OK;
}

/* Placement (Section 4.1): META first at 640, each section at align_up(previous end), WEIGHTS after every known
 * section, the last section ending at the file size, and unknown optional sections within their cap. */
static int check_placement(ampk_prefix_info *pi, ampk_diag *d) {
    if (pi->idx[AMPK_SEC_META] != 0 || pi->sec[0].offset != AMPK_META_OFFSET) return reject(d, AMPK_CHK_META_FIRST, 0);
    uint64_t prev_end = 0;
    for (uint32_t i = 0; i < pi->count; i++) {
        const ampk_section *s = &pi->sec[i];
        if (s->size > pi->file_size || s->offset > pi->file_size - s->size) return reject(d, AMPK_CHK_SPAN, i);
        if (i > 0) {
            uint64_t a = (uint64_t)1 << s->align;
            uint64_t want = (prev_end + a - 1) & ~(a - 1);
            if (s->offset != want) return reject(d, AMPK_CHK_PLACEMENT, i);
        }
        prev_end = s->offset + s->size;
    }
    for (uint32_t i = (uint32_t)pi->idx[AMPK_SEC_WEIGHTS] + 1; i < pi->count; i++) {
        if (pi->sec[i].kind >= AMPK_SEC_META && pi->sec[i].kind <= AMPK_SEC_TOKENIZER) return reject(d, AMPK_CHK_WEIGHTS_LAST, i);
    }
    if (prev_end != pi->file_size) return reject(d, AMPK_CHK_FILE_END, pi->count - 1);
    uint64_t unknown = 0;
    for (uint32_t i = 0; i < pi->count; i++) {
        if (pi->sec[i].kind < AMPK_SEC_META || pi->sec[i].kind > AMPK_SEC_TOKENIZER) {
            if (pi->sec[i].size > AMPK_UNKNOWN_OPTIONAL_CAP - unknown) return reject(d, AMPK_CHK_UNKNOWN_OPTIONAL_CAP, i);
            unknown += pi->sec[i].size;
        }
    }
    pi->unknown_optional = unknown;
    return AMPK_OK;
}

/* Byte caps checked from the descriptors before admission, and the WEIGHTS size rule. */
static int check_caps(const ampk_prefix_info *pi, ampk_diag *d) {
    const ampk_section *meta = &pi->sec[pi->idx[AMPK_SEC_META]];
    const ampk_section *ten = &pi->sec[pi->idx[AMPK_SEC_TENSORS]];
    uint64_t ten_max = AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * AMPK_TENSOR_COUNT_MAX +
                       (uint64_t)AMPK_SPAN_ENTRY * AMPK_SPAN_COUNT_MAX;
    if (meta->size < AMPK_META_PREFIX_BYTES || meta->size > AMPK_META_CAP) return reject(d, AMPK_CHK_SECTION_CAP, AMPK_SEC_META);
    if (ten->size < AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY + AMPK_SPAN_ENTRY || ten->size > ten_max) {
        return reject(d, AMPK_CHK_SECTION_CAP, AMPK_SEC_TENSORS);
    }
    if (pi->idx[AMPK_SEC_TOKENIZER] >= 0) {
        const ampk_section *tok = &pi->sec[pi->idx[AMPK_SEC_TOKENIZER]];
        if (tok->size < 32 || tok->size > AMPK_TOKENIZER_CAP) return reject(d, AMPK_CHK_SECTION_CAP, AMPK_SEC_TOKENIZER);
    }
    uint64_t w = pi->sec[pi->idx[AMPK_SEC_WEIGHTS]].size;
    if (w == 0 || (w & 0xFFFFu) != 0) return reject(d, AMPK_CHK_WEIGHTS_SIZE, AMPK_SEC_WEIGHTS);
    return AMPK_OK;
}

/* META kind, architecture and the repeated PLAN and MEMPLAN counts with their length equations. */
static int check_meta_counts(const ampk_prefix_info *pi, ampk_diag *d) {
    const uint8_t *m = pi->meta;
    uint32_t kind = ampk_le32(m + AMPK_M_MODEL_KIND), arch = ampk_le32(m + AMPK_M_ARCH);
    if (kind < AMPK_KIND_TEXT || kind > AMPK_KIND_VISION) return reject(d, AMPK_CHK_META_KIND, AMPK_M_MODEL_KIND);
    int arch_ok = (kind == AMPK_KIND_TEXT && arch >= AMPK_ARCH_LLAMA && arch <= AMPK_ARCH_SMOLLM2) ||
                  (kind == AMPK_KIND_WHISPER && arch == AMPK_ARCH_WHISPER) ||
                  (kind == AMPK_KIND_VAD && arch == AMPK_ARCH_SILERO) ||
                  (kind == AMPK_KIND_VISION && (arch == AMPK_ARCH_SIGLIP || arch == AMPK_ARCH_CLIP));
    if (!arch_ok) return reject(d, AMPK_CHK_META_ARCH, AMPK_M_ARCH);
    uint64_t region = ampk_le64(m + AMPK_M_STATIC_REGION);
    uint32_t buffers = ampk_le32(m + AMPK_M_BUFFER_COUNT), roles = ampk_le32(m + AMPK_M_ROLE_COUNT);
    uint32_t programs = ampk_le32(m + AMPK_M_PROGRAM_COUNT), ops = ampk_le32(m + AMPK_M_OP_COUNT);
    uint32_t views = ampk_le32(m + AMPK_M_VIEW_COUNT);
    if (region > AMPK_STATIC_REGION_MAX || buffers > AMPK_BUFFER_COUNT_MAX || roles > AMPK_ROLE_COUNT_MAX ||
        programs < 1 || programs > AMPK_PROGRAM_COUNT_MAX || ops < 1 || ops > AMPK_OP_COUNT_MAX || views < 1 ||
        views > AMPK_VIEW_COUNT_MAX) {
        return reject(d, AMPK_CHK_META_COUNTS, AMPK_M_STATIC_REGION);
    }
    uint64_t plan = AMPK_PLAN_HEADER + (uint64_t)AMPK_PROGRAM_ENTRY * programs + (uint64_t)AMPK_VIEW_ENTRY * views +
                    (uint64_t)AMPK_OP_ENTRY * ops;
    if (pi->sec[pi->idx[AMPK_SEC_PLAN]].size != plan) return reject(d, AMPK_CHK_PLAN_LENGTH, AMPK_SEC_PLAN);
    uint64_t memplan = AMPK_MEMPLAN_HEADER + (uint64_t)AMPK_BUFFER_ENTRY * buffers + (uint64_t)AMPK_ROLE_ENTRY * roles;
    if (pi->sec[pi->idx[AMPK_SEC_MEMPLAN]].size != memplan) return reject(d, AMPK_CHK_MEMPLAN_LENGTH, AMPK_SEC_MEMPLAN);
    return AMPK_OK;
}

/* One rule of the META field table (Appendix A.7): the field's offset, the model kinds that use it (bit
 * kind - 1), its kind of rule and bounds. A field a kind does not use must be zero. */
enum { R_RANGE, R_KV_HEADS, R_HEAD_DIM, R_KV_FORMAT, R_F32_POS, R_AUDIO, R_MERGES, R_SPECIAL, R_F32_EPS };
#define K_T 1u
#define K_W 2u
#define K_V 4u
#define K_I 8u

typedef struct {
    uint16_t off;
    uint8_t kinds;
    uint8_t rule;
    uint32_t lo;
    uint32_t hi;
} meta_rule;

static const meta_rule k_meta_rules[] = {
    {AMPK_M_LAYERS, K_T | K_W | K_I, R_RANGE, 1, 256},
    {AMPK_M_ENCODER_LAYERS, K_W, R_RANGE, 1, 256},
    {AMPK_M_EMBED, K_T | K_W | K_I, R_RANGE, 1, 16384},
    {AMPK_M_FFN, K_T | K_W | K_I, R_RANGE, 1, 65536},
    {AMPK_M_HEADS, K_T | K_W | K_I, R_RANGE, 1, 256},
    {AMPK_M_KV_HEADS, K_T | K_W | K_I, R_KV_HEADS, 1, 256},
    {AMPK_M_HEAD_DIM, K_T | K_W | K_I, R_HEAD_DIM, 32, 256},
    {AMPK_M_VOCAB, K_T | K_W, R_RANGE, 256, 262144},
    {AMPK_M_T_MAX, K_T | K_W, R_RANGE, 1, 131072},
    {AMPK_M_P, K_T | K_W, R_RANGE, 1, 512},
    {AMPK_M_KV_FORMAT, K_T | K_W, R_KV_FORMAT, 0, 0},
    {AMPK_M_ROPE_MODE, K_T, R_RANGE, AMPK_ROPE_NORMAL, AMPK_ROPE_NEOX},
    {AMPK_M_ROPE_BASE, K_T, R_F32_POS, 0, 0},
    {AMPK_M_T_SRC, K_W | K_I, R_RANGE, 1, 4096},
    {AMPK_M_AUDIO_WINDOW, K_W | K_V, R_AUDIO, 1, 480000},
    {AMPK_M_IMAGE_SIZE, K_I, R_RANGE, 1, 1024},
    {AMPK_M_EMBEDDING_OUT, K_I, R_RANGE, 1, 4096},
    {AMPK_M_VAD_STFT, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_CONV_CHANNELS, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_CONV_CHANNELS + 4, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_CONV_CHANNELS + 8, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_CONV_CHANNELS + 12, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_KERNEL_WIDTHS, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_KERNEL_WIDTHS + 4, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_KERNEL_WIDTHS + 8, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_KERNEL_WIDTHS + 12, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_LSTM_HIDDEN, K_V, R_RANGE, 1, 1024},
    {AMPK_M_VAD_STATE, K_V, R_RANGE, 1, 65536},
    {AMPK_M_MEL_BINS, K_W, R_RANGE, 1, 128},
    {AMPK_M_FFT_BINS, K_W, R_RANGE, 201, 201},
    {AMPK_M_PATCH_SIZE, K_I, R_RANGE, 1, 32},
    {AMPK_M_INPUT_CHANNELS, K_I, R_RANGE, 3, 3},
    {AMPK_M_MERGES, K_T | K_W, R_MERGES, 0, 1000000},
    {AMPK_M_SPECIAL_BYTES, K_T | K_W, R_SPECIAL, 0, 262144},
    {AMPK_M_MAX_THREADS, K_T | K_W | K_V | K_I, R_RANGE, 1, 64},
    {AMPK_M_NORM_EPS, K_T | K_W | K_I, R_F32_EPS, 0, 0},
};

/* Whether value v satisfies a used field's rule. */
static int rule_ok(const meta_rule *r, uint32_t v, uint32_t kind, const uint8_t *m, int has_tok) {
    uint32_t heads = ampk_le32(m + AMPK_M_HEADS);
    switch (r->rule) {
        case R_RANGE:
            return v >= r->lo && v <= r->hi;
        case R_KV_HEADS:
            return v >= 1 && v <= heads && heads % v == 0 && (kind != AMPK_KIND_VISION || v == heads);
        case R_HEAD_DIM:
            if (v != 32 && v != 64 && v != 80 && v != 96 && v != 128 && v != 256) return 0;
            return kind == AMPK_KIND_VISION || ampk_le32(m + AMPK_M_KV_FORMAT) != AMPK_DT_Q8_0 || v % 32 == 0;
        case R_KV_FORMAT:
            return v == AMPK_DT_F16 || v == AMPK_DT_Q8_0;
        case R_F32_POS:
            return v != 0 && v < 0x7F800000u;
        case R_AUDIO:
            return kind == AMPK_KIND_VAD ? v == 512 : (v >= r->lo && v <= r->hi);
        case R_MERGES:
            if (!has_tok) return v == 0;
            return kind == AMPK_KIND_WHISPER ? v == 0 : v <= r->hi;
        case R_SPECIAL:
            return has_tok ? v <= r->hi : v == 0;
        case R_F32_EPS:
            return v >= 0x2B800000u && v <= 0x3F800000u; /* [2^-40, 1], compared on the bits */
        default:
            return 0;
    }
}

/* The META field table in offset order, then the reserved tail. */
static int check_meta_fields(const ampk_prefix_info *pi, ampk_diag *d) {
    const uint8_t *m = pi->meta;
    uint32_t kind = ampk_le32(m + AMPK_M_MODEL_KIND);
    int has_tok = pi->idx[AMPK_SEC_TOKENIZER] >= 0;
    if (has_tok && kind != AMPK_KIND_TEXT && kind != AMPK_KIND_WHISPER) return reject(d, AMPK_CHK_META_FIELD, AMPK_M_MERGES);
    for (size_t i = 0; i < sizeof k_meta_rules / sizeof k_meta_rules[0]; i++) {
        const meta_rule *r = &k_meta_rules[i];
        uint32_t v = ampk_le32(m + r->off);
        if ((r->kinds & (1u << (kind - 1))) == 0) {
            if (v != 0) return reject(d, AMPK_CHK_META_UNUSED, r->off);
        } else if (!rule_ok(r, v, kind, m, has_tok)) {
            return reject(d, AMPK_CHK_META_FIELD, r->off);
        }
    }
    if (!all_zero(m + AMPK_M_RESERVED, AMPK_META_PREFIX_BYTES - AMPK_M_RESERVED)) {
        return reject(d, AMPK_CHK_META_RESERVED, AMPK_M_RESERVED);
    }
    return AMPK_OK;
}

int ampk_validate_prefix(const uint8_t *prefix, uint64_t observed_size, int wasm32, ampk_prefix_info *out,
                         ampk_diag *diag) {
    diag->check = AMPK_CHK_OK;
    diag->where = 0;
    for (int k = 0; k < 7; k++) out->idx[k] = -1;
    out->unknown_optional = 0;
    out->meta = prefix + AMPK_META_OFFSET;
    int rc = check_header(prefix, observed_size, wasm32, diag);
    if (rc != AMPK_OK) return rc;
    out->file_size = observed_size;
    out->count = ampk_le32(prefix + AMPK_H_SECTION_COUNT);
    if ((rc = check_slots(prefix, out, diag)) != AMPK_OK) return rc;
    if ((rc = check_placement(out, diag)) != AMPK_OK) return rc;
    if ((rc = check_caps(out, diag)) != AMPK_OK) return rc;
    if ((rc = check_meta_counts(out, diag)) != AMPK_OK) return rc;
    return check_meta_fields(out, diag);
}

/* Block geometry of a data type: elements per block and bytes per block (layout 0). */
static int block_geometry(uint32_t dt, uint32_t *elems, uint32_t *bytes) {
    switch (dt) {
        case AMPK_DT_F32: *elems = 1; *bytes = 4; return 1;
        case AMPK_DT_F16: *elems = 1; *bytes = 2; return 1;
        case AMPK_DT_Q4_0: *elems = 32; *bytes = 18; return 1;
        case AMPK_DT_Q8_0: *elems = 32; *bytes = 34; return 1;
        case AMPK_DT_Q4_K: *elems = 256; *bytes = 144; return 1;
        case AMPK_DT_Q6_K: *elems = 256; *bytes = 210; return 1;
        default: return 0;
    }
}

static int layout_allowed(uint32_t dt, uint32_t layout) {
    if (dt == AMPK_DT_F32 || dt == AMPK_DT_F16) return layout == AMPK_LAYOUT_GGUF;
    if (dt == AMPK_DT_Q4_0 || dt == AMPK_DT_Q8_0) return layout <= AMPK_LAYOUT_I8;
    return layout == AMPK_LAYOUT_GGUF || layout == AMPK_LAYOUT_SPLIT;
}

/* The expected (quant bytes, scale bytes) of a tensor (Section 4.3, Appendix A.4); UINT64_MAX on overflow. */
static void tensor_sizes(uint32_t dt, uint32_t layout, uint64_t d0, uint64_t rows, uint64_t *q, uint64_t *sc) {
    uint32_t elems = 1, bytes = 1;
    block_geometry(dt, &elems, &bytes);
    uint64_t nb = d0 / elems;
    *sc = 0;
    if (layout == AMPK_LAYOUT_GGUF) {
        *q = mul48(rows, mul48(nb, bytes));
    } else if (layout == AMPK_LAYOUT_I4 || layout == AMPK_LAYOUT_I8) {
        uint64_t r = layout == AMPK_LAYOUT_I4 ? 4 : 8, bq = dt == AMPK_DT_Q4_0 ? 16 : 32;
        uint64_t padded = rows > AMPK_VALUE_LIMIT ? UINT64_MAX : ((rows + r - 1) / r) * r;
        uint64_t blocks = mul48(padded, nb);
        *q = mul48(blocks, bq);
        *sc = mul48(blocks, 2);
    } else {
        uint64_t head = dt == AMPK_DT_Q4_K ? 16 : 18, quant = dt == AMPK_DT_Q4_K ? 128 : 192;
        uint64_t blocks = mul48(rows, nb);
        *q = mul48(blocks, quant);
        *sc = mul48(blocks, head);
    }
}

/* The span table divides WEIGHTS (Section 4.3): spans are 16 KiB multiples of 1..1 GiB, the first at offset 0 and
 * each next one at the previous end (so every span starts on a 16 KiB boundary), inside WEIGHTS, and the tail
 * after the last span (the padding that makes the WEIGHTS size a multiple of 64 KiB) is shorter than 64 KiB. */
static int check_spans(const uint8_t *sec, uint32_t ntensors, uint32_t nspans, uint64_t wsize, ampk_diag *d) {
    uint64_t prev_end = 0;
    for (uint32_t i = 0; i < nspans; i++) {
        const uint8_t *e = sec + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * ntensors + (uint64_t)AMPK_SPAN_ENTRY * i;
        uint64_t off = ampk_le64(e), size = ampk_le64(e + 8);
        if (size % AMPK_SPAN_ALIGN != 0 || size == 0 || size > AMPK_SPAN_SIZE_MAX ||
            size > wsize || off > wsize - size || off != prev_end) {
            return reject(d, AMPK_CHK_SPAN_TABLE, i);
        }
        prev_end = off + size;
    }
    if (wsize - prev_end >= 65536u) return reject(d, AMPK_CHK_SPAN_TABLE, nspans);
    return AMPK_OK;
}

/* Whether [off, off + size) lies inside the span [s_off, s_off + s_size). */
static int inside(uint64_t off, uint64_t size, uint64_t s_off, uint64_t s_size) {
    return off >= s_off && size <= s_size && off - s_off <= s_size - size;
}

/* One tensor entry (Appendix A.3). */
static int check_tensor(const uint8_t *sec, uint32_t i, uint32_t nt, uint32_t ns, ampk_diag *d) {
    const uint8_t *e = sec + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * i;
    uint32_t dt = ampk_le16(e + 4), layout = ampk_le16(e + 6), ndims = ampk_le32(e + 8), span = ampk_le32(e + 12);
    uint64_t qoff = ampk_le64(e + 32), qsize = ampk_le64(e + 40), soff = ampk_le64(e + 48), ssize = ampk_le64(e + 56);
    uint32_t elems, bytes;
    if (ampk_le32(e) != i) return reject(d, AMPK_CHK_TENSOR_ID, i);
    if (!block_geometry(dt, &elems, &bytes) || !layout_allowed(dt, layout)) return reject(d, AMPK_CHK_TENSOR_TYPE, i);
    if (ndims < 1 || ndims > 4) return reject(d, AMPK_CHK_TENSOR_DIMS, i);
    uint64_t rows = 1;
    for (uint32_t k = 0; k < 4; k++) {
        uint32_t dim = ampk_le32(e + 16 + 4 * k);
        if (dim < 1 || dim > AMPK_DIM_MAX || (k >= ndims && dim != 1) || (k == 0 && dim % elems != 0)) {
            return reject(d, AMPK_CHK_TENSOR_DIMS, i);
        }
        if (k > 0) rows = mul48(rows, dim);
    }
    uint64_t d0 = ampk_le32(e + 16), want_q, want_s;
    if (mul48(rows, d0) == UINT64_MAX) return reject(d, AMPK_CHK_TENSOR_DIMS, i); /* rows at 2^48 or more too */
    tensor_sizes(dt, layout, d0, rows, &want_q, &want_s);
    if (want_q == UINT64_MAX || want_s == UINT64_MAX || qsize != want_q || ssize != want_s ||
        (want_s == 0 && soff != 0)) {
        return reject(d, AMPK_CHK_TENSOR_SIZE, i);
    }
    if (qoff % AMPK_ARRAY_ALIGN != 0 || soff % AMPK_ARRAY_ALIGN != 0) return reject(d, AMPK_CHK_TENSOR_ALIGN, i);
    if (span >= ns) return reject(d, AMPK_CHK_TENSOR_SPAN, i);
    const uint8_t *s = sec + AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * nt + (uint64_t)AMPK_SPAN_ENTRY * span;
    uint64_t s_off = ampk_le64(s), s_size = ampk_le64(s + 8);
    if (!inside(qoff, qsize, s_off, s_size) || (ssize != 0 && !inside(soff, ssize, s_off, s_size))) {
        return reject(d, AMPK_CHK_TENSOR_SPAN, i);
    }
    /* A tensor's two arrays are separate (Section 4.3): nonempty ranges must not overlap. */
    if (ssize != 0 && qoff < soff + ssize && soff < qoff + qsize) return reject(d, AMPK_CHK_TENSOR_OVERLAP, i);
    return AMPK_OK;
}

int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    d->check = AMPK_CHK_OK;
    d->where = 0;
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_WEIGHTS] < 0) return AMPK_ERR_ARG; /* not an accepted prefix */
    if (len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size || len < AMPK_TENSORS_HEADER) {
        return reject(d, AMPK_CHK_TENSORS_LENGTH, 0);
    }
    uint32_t nt = ampk_le32(sec), ns = ampk_le32(sec + 4);
    if (nt < 1 || nt > AMPK_TENSOR_COUNT_MAX || ns < 1 || ns > AMPK_SPAN_COUNT_MAX ||
        len != AMPK_TENSORS_HEADER + (uint64_t)AMPK_TENSOR_ENTRY * nt + (uint64_t)AMPK_SPAN_ENTRY * ns) {
        return reject(d, AMPK_CHK_TENSORS_LENGTH, 0);
    }
    if (ampk_le64(sec + 8) != 0) return reject(d, AMPK_CHK_TENSOR_RESERVED, 0);
    int rc = check_spans(sec, nt, ns, pi->sec[pi->idx[AMPK_SEC_WEIGHTS]].size, d);
    if (rc != AMPK_OK) return rc;
    for (uint32_t i = 0; i < nt; i++) {
        if ((rc = check_tensor(sec, i, nt, ns, d)) != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
