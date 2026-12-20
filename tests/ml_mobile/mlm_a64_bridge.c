/* Minimal freestanding zero-libc AArch64 static-slab and C ABI bridge for Pure-Alien E2E binaries:
 *   - `-DAMPK_A64_BRIDGE_RUNTIME`: rt_runtime_a64.aln (text Llama / Q8_0 KV / K-quant / GQA5)
 *   - `-DAMPK_A64_BRIDGE_SPEECH`:  rt_speech_a64.aln  (Whisper en+multi / Silero VAD v5)
 *   - (no domain define needed):   rt_vision_a64.aln  (SigLIP / CLIP; calls ampk_image_embed directly)
 * Linked with tests/ml_mobile/nolibc_start.c (-DAMPK_NOLIBC_ALIEN_MAIN) under qemu-aarch64. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "harness_io.h"

_Static_assert(AMPK_OK == 0, "AMPK_OK must remain 0 for rt_*_a64.aln");
_Static_assert(AMPK_M_VOCAB == 64u, "AMPK_M_VOCAB offset mismatch");
_Static_assert(AMPK_M_AUDIO_WINDOW == 92u, "AMPK_M_AUDIO_WINDOW offset mismatch");
_Static_assert(AMPK_M_IMAGE_SIZE == 96u, "AMPK_M_IMAGE_SIZE offset mismatch");
_Static_assert(AMPK_A8_32_BYTES == 36u, "AMPK_A8_32_BYTES size mismatch");
_Static_assert(sizeof(ampk_xxh64_state) <= 128u, "ampk_xxh64_state exceeds Alien 128-byte buffer");
_Static_assert(sizeof(ampk_sampling) == 48u, "ampk_sampling size mismatch");
_Static_assert(offsetof(ampk_sampling, temperature) == 0u, "temperature offset");
_Static_assert(offsetof(ampk_sampling, top_k) == 8u, "top_k offset");
_Static_assert(offsetof(ampk_sampling, top_p) == 16u, "top_p offset");
_Static_assert(offsetof(ampk_sampling, min_p) == 24u, "min_p offset");
_Static_assert(offsetof(ampk_sampling, repetition_penalty) == 32u, "repetition_penalty offset");
_Static_assert(offsetof(ampk_sampling, seed) == 40u, "seed offset");

#ifndef MLM_A64_SLAB_BYTES
#define MLM_A64_SLAB_BYTES (4u * 1024u * 1024u)
#endif

static uint8_t g_a64_slab[MLM_A64_SLAB_BYTES + 65536u];

static void store_u64_le(void *out8, uint64_t v) {
    uint8_t *p = (uint8_t *)out8;
    for (unsigned i = 0u; i < 8u; i++) {
        p[i] = (uint8_t)(v >> (i * 8u));
    }
}

static int str_eq(const char *a, const char *b) {
    if (!a || !b) return 0;
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

typedef struct {
    int32_t v;
    uint32_t scale_bits;
    uint32_t out_bits;
} a64_scale_req;

static int a64_scale_cb(void *arg) {
    a64_scale_req *r = (a64_scale_req *)arg;
    r->out_bits = ampk_f32_bits((float)r->v * ampk_bits_f32(r->scale_bits));
    return AMPK_OK;
}

int32_t a64_tier_valid(const void *vp, const char *want);
int32_t a64_tier_self_check(void);
uint32_t a64_fpcr_get(void);
void a64_fpcr_set(uint32_t v);
uint32_t a64_scale_f32(int32_t v, uint32_t scale_bits);
void *a64_open_pkg(const char *path, const void *tier);
uint32_t a64_meta32(const void *m, uint32_t key);
void a64_xxh_final(const void *st, void *out8);
void a64_kv_hash(const void *m, void *out8);

static int tier_diff_all_l12(const ampk_tier *t, const ampk_tier *lo) {
    return t != lo
        && t->dot_q8_0 != lo->dot_q8_0 && t->dot_q4_0 != lo->dot_q4_0
        && t->dot_q8_0_l1 != lo->dot_q8_0_l1 && t->dot_q8_0_l1_mt != lo->dot_q8_0_l1_mt
        && t->dot_q4_0_l1 != lo->dot_q4_0_l1 && t->dot_q4_0_l1_mt != lo->dot_q4_0_l1_mt
        && t->dot_q8_0_l2 != lo->dot_q8_0_l2 && t->dot_q4_0_l2 != lo->dot_q4_0_l2
        && t->dot_q4_k != lo->dot_q4_k && t->dot_q4_k_l3 != lo->dot_q4_k_l3
        && t->dot_q4_k_mt != lo->dot_q4_k_mt && t->dot_q6_k != lo->dot_q6_k
        && t->dot_q6_k_l3 != lo->dot_q6_k_l3 && t->dot_q6_k_mt != lo->dot_q6_k_mt;
}

int32_t a64_tier_valid(const void *vp, const char *want) {
    const ampk_tier *t = (const ampk_tier *)vp;
    if (!t || !t->name || !want || t->name[0] == '\0' || !str_eq(t->name, want)) {
        return 0;
    }
    if (!t->quant_a8_32 || !t->quant_a8_256 || !t->dot_q8_0 || !t->dot_q4_0
        || !t->dot_q8_0_l1 || !t->dot_q8_0_l1_mt || !t->dot_q4_0_l1 || !t->dot_q4_0_l1_mt
        || !t->dot_q8_0_l2 || !t->dot_q4_0_l2 || !t->dot_q4_k || !t->dot_q4_k_l3
        || !t->dot_q4_k_mt || !t->dot_q6_k || !t->dot_q6_k_l3 || !t->dot_q6_k_mt
        || !t->dot_f32) {
        return 0;
    }
    if (str_eq(want, "scalar")) return 1;
    const ampk_tier *sc = &ampk_tier_scalar;
    if (t->quant_a8_32 == sc->quant_a8_32 || t->quant_a8_256 == sc->quant_a8_256
        || t->dot_f32 == sc->dot_f32 || !tier_diff_all_l12(t, sc)) {
        return 0;
    }
#if defined(__aarch64__)
    if (str_eq(want, "dotprod") || str_eq(want, "i8mm")) {
        if (!t->dot_q8_0_4r || !tier_diff_all_l12(t, &ampk_tier_neon)) return 0;
    }
    if (str_eq(want, "i8mm")) {
        const ampk_tier *dp = &ampk_tier_dotprod;
        if (t == dp || t->dot_q8_0_l2 == dp->dot_q8_0_l2 || t->dot_q4_0_l2 == dp->dot_q4_0_l2
            || !t->dot_q8_0_l2_rg || t->dot_q8_0_l2_rg == dp->dot_q8_0_l2_rg
            || !t->dot_q4_k_4r || t->dot_q4_k_4r == dp->dot_q4_k_4r
            || !t->dot_q6_k_4r || t->dot_q6_k_4r == dp->dot_q6_k_4r) {
            return 0;
        }
    }
#endif
    return 1;
}

int32_t a64_tier_self_check(void) {
    if (!a64_tier_valid(&ampk_tier_scalar, "scalar")) return 0;
#if defined(__aarch64__)
    if (!a64_tier_valid(&ampk_tier_neon, "neon")
        || !a64_tier_valid(&ampk_tier_dotprod, "dotprod")
        || !a64_tier_valid(&ampk_tier_i8mm, "i8mm")) {
        return 0;
    }
    ampk_tier f1 = ampk_tier_neon;
    f1.dot_q8_0_l1_mt = ampk_tier_scalar.dot_q8_0_l1_mt;
    ampk_tier f2 = ampk_tier_dotprod;
    f2.dot_q4_0_l1_mt = ampk_tier_scalar.dot_q4_0_l1_mt;
    f2.dot_q8_0_l1_mt = ampk_tier_scalar.dot_q8_0_l1_mt;
    ampk_tier f3 = ampk_tier_i8mm;
    f3.dot_q8_0_l2 = ampk_tier_neon.dot_q8_0_l2;
    ampk_tier f4 = ampk_tier_i8mm;
    f4.dot_q8_0_l2_rg = ampk_tier_dotprod.dot_q8_0_l2_rg;
    ampk_tier f5 = ampk_tier_i8mm;
    f5.dot_q4_0_l2 = ampk_tier_dotprod.dot_q4_0_l2;
    if (a64_tier_valid(&f1, "neon") || a64_tier_valid(&f2, "dotprod")
        || a64_tier_valid(&f3, "i8mm") || a64_tier_valid(&f4, "i8mm")
        || a64_tier_valid(&f5, "i8mm")) {
        return 0;
    }
#endif
    return 1;
}

uint32_t a64_fpcr_get(void) {
#if defined(__aarch64__)
    uint64_t v = 0u;
    __asm__ volatile("mrs %0, fpcr" : "=r"(v) :: "memory");
    return (uint32_t)v;
#else
    return 0u;
#endif
}

void a64_fpcr_set(uint32_t v) {
#if defined(__aarch64__)
    uint64_t w = (uint64_t)v;
    __asm__ volatile("msr fpcr, %0" :: "r"(w) : "memory");
#else
    (void)v;
#endif
}

uint32_t a64_scale_f32(int32_t v, uint32_t scale_bits) {
    a64_scale_req req = {v, scale_bits, 0u};
    (void)ampk_fenv_call(a64_scale_cb, &req);
    return req.out_bits;
}

void *a64_open_pkg(const char *path, const void *tier) {
    if (!path || !tier) return NULL;
    char *raw = NULL;
    long n = hx_read_file(path, &raw);
    if (n < (long)AMPK_PREFIX_BYTES || !raw) return NULL;
    const uint8_t *pkg = (const uint8_t *)raw;
    ampk_prefix_info pi;
    ampk_diag diag;
    ampk_err err = {0, NULL};
    if (ampk_validate_prefix(pkg, (size_t)n, 0, &pi, &diag) != AMPK_OK) return NULL;
    ampk_open_opts opts;
    AMPK_MEMSET(&opts, 0, sizeof(opts));
    opts.threads = 1u;
    ampk_layout lay;
    uint64_t r0s = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    if (ampk_compute_layout(&pi, &opts, r0s, AMPK_MIN_WORKER_STACK, &lay, NULL, &err) != AMPK_OK) {
        return NULL;
    }
    if (lay.slab_size > MLM_A64_SLAB_BYTES) return NULL;
    uintptr_t p = (uintptr_t)g_a64_slab;
    uint8_t *slab = (uint8_t *)((p + 65535u) & ~(uintptr_t)65535u);
    AMPK_MEMSET(slab, 0, (size_t)lay.slab_size);
    ampk_model *m = (ampk_model *)(void *)slab;
    uint8_t *r1 = slab + lay.r1_off;
    m->slab_base = slab;
    m->slab_size = lay.slab_size;
    m->eff_ctx = lay.eff_ctx;
    m->eff_threads = 1u;
    m->lay = lay;
    m->pi = pi;
    m->tier = (const ampk_tier *)tier;
    m->r2_static = slab + lay.r2_off;
    m->r3_kv = (lay.r3_size > 0u) ? (slab + lay.r3_off) : NULL;
    m->r4_scratch = slab + lay.r4_off;
    const ampk_section *sm = &pi.sec[0];
    const ampk_section *st = &pi.sec[pi.idx[AMPK_SEC_TENSORS]];
    const ampk_section *sp = &pi.sec[pi.idx[AMPK_SEC_PLAN]];
    const ampk_section *smp = &pi.sec[pi.idx[AMPK_SEC_MEMPLAN]];
    const ampk_section *sw = &pi.sec[pi.idx[AMPK_SEC_WEIGHTS]];
    AMPK_MEMCPY(r1 + lay.meta_off, pkg + sm->offset, (size_t)sm->size);
    AMPK_MEMCPY(r1 + lay.tensors_off, pkg + st->offset, (size_t)st->size);
    AMPK_MEMCPY(r1 + lay.plan_off, pkg + sp->offset, (size_t)sp->size);
    AMPK_MEMCPY(r1 + lay.memplan_off, pkg + smp->offset, (size_t)smp->size);
    AMPK_MEMCPY(slab + lay.r5_off, pkg + sw->offset, (size_t)sw->size);
    m->pi.meta = r1 + lay.meta_off;
    m->meta_sec = m->pi.meta;
    m->tensors_sec = r1 + lay.tensors_off;
    m->plan_sec = r1 + lay.plan_off;
    m->memplan_sec = r1 + lay.memplan_off;
    m->weights_base = slab + lay.r5_off;
    m->weights_size = sw->size;
    if (ampk_validate_tensors(m->tensors_sec, st->size, &m->pi, &diag) != AMPK_OK) return NULL;
    if (ampk_validate_plan_full(m->plan_sec, sp->size, m->memplan_sec, smp->size, m->tensors_sec, st->size,
                                &m->pi, r1 + lay.plan_work_off, (size_t)lay.plan_work_size, &diag) != AMPK_OK) {
        return NULL;
    }
    if (pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        const ampk_section *stk = &pi.sec[pi.idx[AMPK_SEC_TOKENIZER]];
        AMPK_MEMCPY(r1 + lay.tok_off, pkg + stk->offset, (size_t)stk->size);
        if (ampk_validate_tokenizer(&m->pi, r1 + lay.tok_off, stk->size, r1 + lay.rank_bmp_off, lay.rank_bmp_size,
                                    r1 + lay.trie_off, lay.trie_size, &m->tok, &err) != AMPK_OK) {
            return NULL;
        }
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) {
        uint64_t tlen = (sm->size > AMPK_META_PREFIX_BYTES) ? (sm->size - AMPK_META_PREFIX_BYTES) : 0u;
        if (ampk_whisper_parse_meta(m, m->meta_sec + AMPK_META_PREFIX_BYTES, tlen, &err) != AMPK_OK) {
            return NULL;
        }
    }
    if (ampk_init_roles(m, &err) != AMPK_OK) return NULL;
    return m;
}

uint32_t a64_meta32(const void *m, uint32_t key) {
    if (!m) return 0u;
    const ampk_model *mm = (const ampk_model *)m;
    if (!mm->pi.meta || key > AMPK_META_PREFIX_BYTES - 4u) return 0u;
    return ampk_meta32(&mm->pi, key);
}

void a64_xxh_final(const void *st, void *out8) {
    if (st && out8) store_u64_le(out8, ampk_xxh64_final((const ampk_xxh64_state *)st));
}

void a64_kv_hash(const void *m, void *out8) {
    if (m && out8) store_u64_le(out8, ampk_test_model_kv_hash((const ampk_model *)m));
}

#if defined(AMPK_A64_BRIDGE_RUNTIME)
enum a64_rt_op_id {
    A64_OP_QUANT_A8_32 = 0,
    A64_OP_Q4_0_L1_TIER = 1,
    A64_OP_Q4_0_L1_SCALAR = 2,
    A64_OP_Q8_0_L1_TIER = 3,
    A64_OP_Q8_0_L1_SCALAR = 4,
    A64_OP_Q4_0_L1_MT_TIER = 5,
    A64_OP_Q4_0_L1_MT_SCALAR = 6,
    A64_OP_Q8_0_L1_MT_TIER = 7,
    A64_OP_Q8_0_L1_MT_SCALAR = 8,
    A64_OP_DOT_F16_F32_4X3 = 9,
    A64_OP_DOT_F16_F32 = 10,
    A64_OP_EXPDIFF_F32 = 11,
    A64_OP_EXPDIFF_ROW = 12
};

typedef struct {
    int32_t op;
    const ampk_tier *t;
    const void *p0;
    const void *p1;
    const void *p2;
    void *out;
    uint64_t n0;
    uint64_t n1;
    uint32_t u0;
    uint32_t u1;
    uint32_t uret;
    int32_t iret;
    int has_uret;
} rt_fenv_req;

static int rt_fenv_cb(void *arg) {
    rt_fenv_req *r = (rt_fenv_req *)arg;
    if (r->op == A64_OP_QUANT_A8_32) {
        if (!r->t || !r->t->quant_a8_32) return AMPK_ERR_BACKEND;
        if (!r->p0 || !r->out) return AMPK_ERR_ARG;
        r->iret = (int32_t)r->t->quant_a8_32((const float *)r->p0, (size_t)r->n0, (uint8_t *)r->out);
    } else if (r->op >= A64_OP_Q4_0_L1_TIER && r->op <= A64_OP_Q8_0_L1_SCALAR) {
        if (!r->p0 || !r->p1 || !r->p2 || !r->out) return AMPK_ERR_ARG;
        ampk_dot_qa8_l1_fn fn = NULL;
        if (r->op == A64_OP_Q4_0_L1_TIER) fn = r->t ? r->t->dot_q4_0_l1 : NULL;
        else if (r->op == A64_OP_Q4_0_L1_SCALAR) fn = ampk_dot_q4_0_l1_a8_32_scalar;
        else if (r->op == A64_OP_Q8_0_L1_TIER) fn = r->t ? r->t->dot_q8_0_l1 : NULL;
        else fn = ampk_dot_q8_0_l1_a8_32_scalar;
        if (!fn) return AMPK_ERR_BACKEND;
        fn((const uint8_t *)r->p0, (const uint8_t *)r->p1, (const uint8_t *)r->p2, (size_t)r->n0, (float *)r->out);
    } else if (r->op >= A64_OP_Q4_0_L1_MT_TIER && r->op <= A64_OP_Q8_0_L1_MT_SCALAR) {
        if (!r->p0 || !r->p1 || !r->p2 || !r->out) return AMPK_ERR_ARG;
        ampk_dot_qa8_l1_mt_fn fn = NULL;
        if (r->op == A64_OP_Q4_0_L1_MT_TIER) fn = r->t ? r->t->dot_q4_0_l1_mt : NULL;
        else if (r->op == A64_OP_Q4_0_L1_MT_SCALAR) fn = ampk_dot_q4_0_l1_mt_a8_32_scalar;
        else if (r->op == A64_OP_Q8_0_L1_MT_TIER) fn = r->t ? r->t->dot_q8_0_l1_mt : NULL;
        else fn = ampk_dot_q8_0_l1_mt_a8_32_scalar;
        if (!fn) return AMPK_ERR_BACKEND;
        fn((const uint8_t *)r->p0, (const uint8_t *)r->p1, (const uint8_t *const *)r->p2, (size_t)r->n0, (size_t)r->n1, (float *)r->out);
    } else if (r->op == A64_OP_DOT_F16_F32_4X3) {
        if (!r->p0 || !r->p1 || !r->out) return AMPK_ERR_ARG;
        ampk_dot_f16_f32_4x3((const uint8_t *)r->p0, (size_t)r->n0, (const float *const *)r->p1, (size_t)r->n1, (float *)r->out);
    } else if (r->op == A64_OP_DOT_F16_F32) {
        if (!r->p0 || !r->p1 || !r->has_uret) return AMPK_ERR_ARG;
        r->uret = ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)r->p0, (const float *)r->p1, (size_t)r->n0));
    } else if (r->op == A64_OP_EXPDIFF_F32) {
        if (!r->has_uret) return AMPK_ERR_ARG;
        r->uret = ampk_f32_bits(ampk_expdiff_f32(ampk_bits_f32(r->u0), ampk_bits_f32(r->u1)));
    } else if (r->op == A64_OP_EXPDIFF_ROW) {
        if (!r->out || r->n0 > UINT32_MAX) return AMPK_ERR_ARG;
        ampk_expdiff_row_f32((float *)r->out, ampk_bits_f32(r->u0), (uint32_t)r->n0);
    } else {
        return AMPK_ERR_ARG;
    }
    return AMPK_OK;
}

uint32_t a64_f32_to_f16(uint32_t bits);
int32_t a64_rt_op(int32_t op, const void *t, const void *p0, const void *p1, const void *p2,
                  void *out, uint64_t n0, uint64_t n1, uint32_t u0, uint32_t u1, void *uret_out);

uint32_t a64_f32_to_f16(uint32_t bits) { return (uint32_t)ampk_f32_to_f16(ampk_bits_f32(bits)); }

int32_t a64_rt_op(int32_t op, const void *t, const void *p0, const void *p1, const void *p2,
                  void *out, uint64_t n0, uint64_t n1, uint32_t u0, uint32_t u1, void *uret_out) {
    rt_fenv_req req = {
        op, (const ampk_tier *)t, p0, p1, p2, out, n0, n1, u0, u1, 0u, 0, uret_out != NULL
    };
    int rc = ampk_fenv_call(rt_fenv_cb, &req);
    if (uret_out) *(uint32_t *)uret_out = req.uret;
    return rc != AMPK_OK ? (int32_t)rc : req.iret;
}
#endif

#if defined(AMPK_A64_BRIDGE_SPEECH)
int32_t a64_whisper_hdr(const void *vp, int32_t use_prev, int32_t use_nots,
                        void *out_p, int32_t out_cap);
void a64_whisper_mask_hash(const void *vp, void *out8);

int32_t a64_whisper_hdr(const void *vp, int32_t use_prev, int32_t use_nots,
                        void *out_p, int32_t out_cap) {
    const ampk_model *m = (const ampk_model *)vp;
    int32_t *out = (int32_t *)out_p;
    if (!m || !out || out_cap < 7 || !m->wm.valid) return -1;
    int32_t k = 0;
    if (use_prev) {
        out[k++] = (int32_t)m->wm.prev;
        out[k++] = 1;
        out[k++] = 2;
    }
    out[k++] = (int32_t)m->wm.sot;
    if (m->wm.multilingual) {
        if (m->wm.lang_count == 0u) return -1;
        out[k++] = (int32_t)m->wm.langs[0];
        out[k++] = (int32_t)m->wm.transcribe;
    }
    if (use_nots) out[k++] = (int32_t)m->wm.nots;
    return k;
}

void a64_whisper_mask_hash(const void *vp, void *out8) {
    const ampk_model *m = (const ampk_model *)vp;
    if (!out8) return;
    store_u64_le(out8, 0u);
    if (!m) return;
    const uint8_t *mask = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    size_t sz = (size_t)m->role_size[AMPK_ROLE_LOGIT_MASK];
    if (!mask || sz == 0u) return;
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, mask, sz);
    store_u64_le(out8, ampk_xxh64_final(&st));
}
#endif
