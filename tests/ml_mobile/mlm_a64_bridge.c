/* Minimal freestanding zero-libc AArch64 mapped-slab and C ABI bridge for Pure-Alien E2E binaries:
 *   - `-DAMPK_A64_BRIDGE_RUNTIME`: rt_runtime_a64.aln (text Llama / Q8_0 KV / K-quant / GQA5)
 *   - `-DAMPK_A64_BRIDGE_SPEECH`:  rt_speech_a64.aln  (Whisper en+multi / Silero VAD v5)
 *   - (no domain define needed):   rt_vision_a64.aln  (SigLIP / CLIP; calls ampk_image_embed directly)
 * Linked with tests/ml_mobile/nolibc_start.c under qemu-aarch64. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "ampk_meta_tail.h"
#include "harness_io.h"

_Static_assert(AMPK_OK == 0, "AMPK_OK must remain 0 for rt_*_a64.aln");
_Static_assert(AMPK_M_VOCAB == 64u && AMPK_M_AUDIO_WINDOW == 92u && AMPK_M_IMAGE_SIZE == 96u &&
               AMPK_META_PREFIX_BYTES == 512u && AMPK_A8_32_BYTES == 36u && AMPK_ROLE_MAX == 13u &&
               AMPK_ROLE_LOGIT_MASK == 13u && sizeof(void *) == 8u && sizeof(uintptr_t) == 8u &&
               __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(ampk_xxh64_state) <= 128u &&
               _Alignof(ampk_xxh64_state) <= 8u,
               "a64 META, role, XXH64, and LP64 little-endian ABI pin");
_Static_assert(sizeof(ampk_sampling) == 48u && offsetof(ampk_sampling, temperature) == 0u &&
               offsetof(ampk_sampling, top_k) == 8u && offsetof(ampk_sampling, top_p) == 16u &&
               offsetof(ampk_sampling, min_p) == 24u && offsetof(ampk_sampling, repetition_penalty) == 32u &&
               offsetof(ampk_sampling, seed) == 40u,
               "ampk_sampling ABI pin");
/* ampk_tier 22-slot LP64 vtable ABI and block-byte constants are _Static_assert-pinned in harness_io.h. */

#ifndef MLM_A64_SLAB_BYTES
#define MLM_A64_SLAB_BYTES (4u * 1024u * 1024u)
#endif

#define MLM_A64_MAP_BYTES ((size_t)MLM_A64_SLAB_BYTES + 65536u)

/* The one live model mapping. Each open replaces it with fresh anonymous storage, which has no declared type
 * (C11 6.5p6), unlike a static uint8_t array; the validators may therefore store ampk_model, trie nodes and the
 * uint32_t vocabulary index in it. A pointer from an earlier open is invalid once the next open allocates. */
static void *g_a64_map;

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

const void *a64_tier_canon(int32_t kind);
uint32_t a64_fpcr_get(void);
void a64_fpcr_set(uint32_t v);
uint32_t a64_scale_f32(int32_t v, uint32_t scale_bits);
void *a64_open_pkg(const char *path, const void *tier);
uint32_t a64_meta32(const void *m, uint32_t key);

const void *a64_tier_canon(int32_t kind) {
    if (kind == 0) return (const void *)&ampk_tier_scalar;
#if defined(__aarch64__)
    if (kind == 1) return (const void *)&ampk_tier_neon;
    if (kind == 2) return (const void *)&ampk_tier_dotprod;
    if (kind == 3) return (const void *)&ampk_tier_i8mm;
#endif
    return NULL;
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
    void *map = hx_alloc_untyped(MLM_A64_MAP_BYTES);
    if (!map) return NULL;
    hx_guarded_free(g_a64_map, MLM_A64_MAP_BYTES, 0);
    g_a64_map = map;
    uintptr_t p = (uintptr_t)map;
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
    if (pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        const ampk_section *stk = &pi.sec[pi.idx[AMPK_SEC_TOKENIZER]];
        AMPK_MEMCPY(r1 + lay.tok_off, pkg + stk->offset, (size_t)stk->size);
    }
    /* Use the same META, tensor, plan, tokenizer and Whisper validators as the hosted loader. */
    uint64_t meta_end = sm->offset + sm->size;
    if (meta_end > AMPK_PREFIX_BYTES &&
        ampk_validate_meta_tail(m->meta_sec + AMPK_META_PREFIX_BYTES, meta_end - AMPK_PREFIX_BYTES,
                                ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND),
                                &err) != AMPK_OK) return NULL;
    if (ampk_validate_loaded_sections(m, r1, meta_end, &err) != AMPK_OK) return NULL;
    if (ampk_init_roles(m, &err) != AMPK_OK) return NULL;
    return m;
}

uint32_t a64_meta32(const void *m, uint32_t key) {
    if (!m) return 0u;
    const ampk_model *mm = (const ampk_model *)m;
    if (!mm->pi.meta || key > AMPK_META_PREFIX_BYTES - 4u) return 0u;
    return ampk_meta32(&mm->pi, key);
}

#if defined(AMPK_A64_BRIDGE_RUNTIME)
_Static_assert(sizeof(ampk_fenv_saved) == 16u, "ampk_fenv_saved ABI pin");
uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n);
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b);
uint32_t a64_dot_f16_f32(const void *w, const void *x, uint64_t n) {
    return ampk_f32_bits(ampk_dot_f16_f32((const uint8_t *)w, (const float *)x, (size_t)n));
}
uint32_t a64_expdiff_f32(uint32_t a, uint32_t b) {
    return ampk_f32_bits(ampk_expdiff_f32(ampk_bits_f32(a), ampk_bits_f32(b)));
}
#endif

#if defined(AMPK_A64_BRIDGE_SPEECH)
_Static_assert(offsetof(ampk_whisper_meta, valid) == 0u && offsetof(ampk_whisper_meta, multilingual) == 8u &&
               offsetof(ampk_whisper_meta, sot) == 16u && offsetof(ampk_whisper_meta, prev) == 20u &&
               offsetof(ampk_whisper_meta, nots) == 24u && offsetof(ampk_whisper_meta, transcribe) == 36u &&
               offsetof(ampk_whisper_meta, lang_count) == 64u && offsetof(ampk_whisper_meta, langs) == 72u &&
               sizeof(((ampk_whisper_meta *)0)->valid) == 4u && sizeof(((ampk_whisper_meta *)0)->multilingual) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->sot) == 4u && sizeof(((ampk_whisper_meta *)0)->prev) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->nots) == 4u && sizeof(((ampk_whisper_meta *)0)->transcribe) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->lang_count) == 4u && sizeof(((ampk_whisper_meta *)0)->langs[0]) == 4u &&
               sizeof(((ampk_model *)0)->role_ptr) / sizeof(((ampk_model *)0)->role_ptr[0]) == AMPK_ROLE_MAX + 1u &&
               sizeof(((ampk_model *)0)->role_size) / sizeof(((ampk_model *)0)->role_size[0]) == AMPK_ROLE_MAX + 1u,
               "a64 speech ampk_whisper_meta and role-table ABI pin");

const void *a64_whisper_wm(const void *vp);
const uint8_t *a64_role_ptr(const void *vp, uint32_t role);
uint64_t a64_role_size(const void *vp, uint32_t role);

const void *a64_whisper_wm(const void *vp) { return vp ? (const void *)&((const ampk_model *)vp)->wm : NULL; }
const uint8_t *a64_role_ptr(const void *vp, uint32_t role) {
    return (vp && role <= AMPK_ROLE_MAX) ? ((const ampk_model *)vp)->role_ptr[role] : NULL;
}
uint64_t a64_role_size(const void *vp, uint32_t role) {
    return (vp && role <= AMPK_ROLE_MAX) ? ((const ampk_model *)vp)->role_size[role] : 0u;
}
#endif
