/* Shared freestanding AArch64 static-slab package loader and output helpers for
 * runtime_a64_test.c, speech_harness.c, and vision_harness.c (nolibc under qemu-aarch64). */
#ifndef MLM_A64_SLAB_H
#define MLM_A64_SLAB_H

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "harness_io.h"

#ifndef MLM_A64_SLAB_BYTES
#define MLM_A64_SLAB_BYTES (4u * 1024u * 1024u)
#endif

static uint8_t g_a64_slab[MLM_A64_SLAB_BYTES + 65536u];

static inline void a64_hex64(uint64_t v) {
    static const char hx[] = "0123456789abcdef";
    char s[17];
    for (int i = 15; i >= 0; i--) {
        s[i] = hx[v & 15u];
        v >>= 4;
    }
    s[16] = '\0';
    hx_puts(1, s);
}

static inline void a64_i32(int32_t v) {
    char buf[16], out[16];
    uint32_t u = (v < 0) ? (hx_puts(1, "-"), (uint32_t)(-(int64_t)v)) : (uint32_t)v;
    int n = 0;
    do {
        buf[n++] = (char)('0' + (u % 10u));
        u /= 10u;
    } while (u > 0u);
    for (int i = 0; i < n; i++) out[i] = buf[n - 1 - i];
    out[n] = '\0';
    hx_puts(1, out);
}

/* Load and validate an AMPK package into g_a64_slab for single-thread freestanding AArch64 runs. */
static inline ampk_model *a64_open_pkg(const char *path, const ampk_tier *tier) {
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
    if (ampk_compute_layout(&pi, &opts, r0s, AMPK_MIN_WORKER_STACK, &lay, NULL, &err) != AMPK_OK) return NULL;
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
    m->tier = tier;
    m->r2_static = slab + lay.r2_off;
    m->r3_kv = (lay.r3_size > 0u) ? (slab + lay.r3_off) : NULL;
    m->r4_scratch = slab + lay.r4_off;
    const ampk_section *sm = &pi.sec[0], *st = &pi.sec[pi.idx[AMPK_SEC_TENSORS]];
    const ampk_section *sp = &pi.sec[pi.idx[AMPK_SEC_PLAN]], *smp = &pi.sec[pi.idx[AMPK_SEC_MEMPLAN]];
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
        if (ampk_whisper_parse_meta(m, m->meta_sec + AMPK_META_PREFIX_BYTES, tlen, &err) != AMPK_OK) return NULL;
    }
    if (ampk_init_roles(m, &err) != AMPK_OK) return NULL;
    return m;
}

#endif
