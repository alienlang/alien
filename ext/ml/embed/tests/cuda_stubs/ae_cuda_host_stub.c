/* Thin libc-boundary shim for libalien_embed_cuda_stub.so; all pure stub logic and
 * 9 of 13 ae_* exports live in zero-UND --lib --freestanding ae_cuda_host_stub_fs.aln. */
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "../../alien_embed_cuda.h"

typedef struct StubSlot {
    uint32_t in_use, nseq;
    uint64_t gen;
    void *bufs[9];
    uint64_t pad_;
} StubSlot;

typedef struct StubEngine {
    uint32_t max_tokens, max_seqs, out_dim;
    int32_t query_err;
    uint32_t item_status_val, item_status_pat_len;
    int32_t submit_delay_ms;
    uint32_t submit_count, expect_b1_min, pad0_;
    uint64_t hbm_tag;
    uint8_t item_status_pat[64];
    uint64_t pad1_[2];
    StubSlot slots[AE_NUM_SLOTS];
} StubEngine;

_Static_assert(sizeof(StubSlot) == 96 && offsetof(StubSlot, gen) == 8 && offsetof(StubSlot, bufs) == 16 &&
               sizeof(StubEngine) == 416 && offsetof(StubEngine, hbm_tag) == 40 &&
               offsetof(StubEngine, item_status_pat) == 48 && offsetof(StubEngine, slots) == 128,
               "StubEngine layout must match ae_cuda_host_stub_fs.aln");

extern int32_t ae_stub_fs_check_preset(const char *, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
extern uint32_t ae_stub_fs_load_pat(void *, const char *);
extern int32_t ae_stub_fs_submit_begin(void *, uint32_t, uint64_t, uint32_t, int32_t *);
extern int32_t ae_stub_fs_submit_finish(void *, uint32_t, uint32_t);

void ae_ffi_destroy(void *eng_v) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng) return;
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s)
        for (uint32_t k = 0; k < 9u; ++k) free(eng->slots[s].bufs[k]);
    free(eng);
}

int32_t ae_ffi_create_preset(uint32_t profile_id, uint32_t precision, uint32_t max_tokens,
                             uint32_t max_seqs, uint32_t max_images, uint32_t flags, void **out_eng) {
    if (!out_eng || !ae_stub_fs_check_preset(getenv("AE_STUB_CHECK_PRESET"),
                                             profile_id, precision, max_tokens, max_seqs, max_images, flags))
        return AE_ERR_INVALID_ARG;
    const char *v = getenv("AE_STUB_CREATE_ERR");
    if (v && atoi(v) != 0) return atoi(v);
    if (profile_id < 1u || profile_id > 4u) return AE_ERR_INVALID_ARG;
    StubEngine *eng = (StubEngine *)calloc(1u, sizeof(StubEngine));
    if (!eng) return AE_ERR_OOM;
    eng->max_tokens = max_tokens ? max_tokens : 1024u;
    eng->max_seqs = max_seqs ? max_seqs : 64u;
    eng->out_dim = (profile_id == 4u) ? 4096u : 1024u;
    if ((v = getenv("AE_STUB_QUERY_ERR"))) eng->query_err = atoi(v);
    if ((v = getenv("AE_STUB_ITEM_STATUS"))) eng->item_status_val = (uint8_t)atoi(v);
    ae_stub_fs_load_pat(eng, getenv("AE_STUB_ITEM_STATUS_PAT"));
    if ((v = getenv("AE_STUB_SUBMIT_DELAY_MS"))) eng->submit_delay_ms = atoi(v);
    if ((v = getenv("AE_STUB_EXPECT_BATCH1_MIN_SEQS"))) eng->expect_b1_min = (uint32_t)atoi(v);
    if ((v = getenv("AE_STUB_HBM_TAG")) && v[0]) eng->hbm_tag = strtoull(v, NULL, 10);
    const size_t rgb_cap = max_images ? (size_t)max_images * 576u * 576u * 3u : 4096u;
    const size_t img_cap = max_images ? (size_t)max_images : 16u;
    const size_t cnts[9] = {eng->max_tokens, eng->max_seqs + 1u, eng->max_tokens, (size_t)eng->max_tokens * 3u,
                            eng->max_seqs, rgb_cap, img_cap, (size_t)eng->max_seqs * eng->out_dim, eng->max_seqs};
    const size_t esz[9] = {4u, 4u, 4u, 4u, 4u, 1u, sizeof(AeImgDesc), 4u, 1u};
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s) {
        for (uint32_t k = 0; k < 9u; ++k) {
            if (!(eng->slots[s].bufs[k] = calloc(cnts[k], esz[k]))) { ae_ffi_destroy(eng); return AE_ERR_OOM; }
        }
    }
    *out_eng = eng;
    return AE_OK;
}

int32_t ae_ffi_warmup(void *eng) {
    if (!eng) return AE_ERR_INVALID_ARG;
    const char *v = getenv("AE_STUB_WARMUP_ERR");
    return (v && atoi(v) != 0) ? atoi(v) : AE_OK;
}

int32_t ae_ffi_submit_slot(void *eng_v, uint32_t slot_id, uint64_t gen, uint32_t num_seqs,
                           uint32_t num_tokens, uint32_t num_images, uint32_t flags, uint64_t rgb_used_bytes) {
    (void)num_tokens; (void)num_images; (void)flags; (void)rgb_used_bytes;
    int32_t bd[2] = {0, 0};
    int32_t rc = ae_stub_fs_submit_begin(eng_v, slot_id, gen, num_seqs, bd);
    if (rc != AE_OK) return rc;
    if (bd[1] > 0) {
        const char *mp = getenv("AE_STUB_BATCH0_MARKER");
        if (mp && mp[0]) { FILE *mf = fopen(mp, "wb"); if (mf) { fputc('1', mf); fclose(mf); } }
        struct timespec ts = {bd[1] / 1000, (long)(bd[1] % 1000) * 1000000L};
        nanosleep(&ts, NULL);
    }
    return ae_stub_fs_submit_finish(eng_v, slot_id, (uint32_t)bd[0]);
}
