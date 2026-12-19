/* Minimal host-side C-ABI stub for libalien_embed_cuda.so so Pure-Alien embed tests
 * and binaries (test_embed_aln, embed_serve, embed_vision, bench_text_stock) compile,
 * link, and execute deterministic host tests without a GPU. */

#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "../../alien_embed_cuda.h"

typedef struct StubSlot {
    int in_use;
    uint64_t gen;
    uint32_t nseq;
    int32_t *token_ids;
    int32_t *cu_seqlens;
    int32_t *pos_ids;
    int32_t *pos_3d;
    int32_t *out_dims;
    uint8_t *rgb_u8;
    AeImgDesc *img_descs;
    float *out_embeds;
    uint8_t *item_status;
} StubSlot;

typedef struct StubEngine {
    uint32_t max_tokens;
    uint32_t max_seqs;
    uint32_t out_dim;
    int query_err;
    uint8_t item_status_val;
    uint8_t item_status_pat[64];
    uint32_t item_status_pat_len;
    int submit_delay_ms;
    uint32_t submit_count;
    uint32_t expect_batch1_min_seqs;
    uint64_t hbm_tag;
    StubSlot slots[AE_NUM_SLOTS];
} StubEngine;

static uint32_t g_buckets[AE_NUM_LM_BUCKETS] = {
    16, 32, 64, 128, 256, 512, 1024, 1536, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 32768
};

uint32_t ae_pick_lm_bucket(uint32_t n_tokens) {
    for (uint32_t i = 0; i < AE_NUM_LM_BUCKETS; ++i) {
        if (n_tokens <= g_buckets[i]) return g_buckets[i];
    }
    return 0u;
}

int32_t ae_ffi_create_preset(uint32_t profile_id, uint32_t precision,
                             uint32_t max_tokens, uint32_t max_seqs, uint32_t max_images,
                             uint32_t flags, void **out_eng) {
    if (!out_eng) return AE_ERR_INVALID_ARG;
    const char *chk = getenv("AE_STUB_CHECK_PRESET");
    if (chk && chk[0]) {
        unsigned ep = 0, epr = 0, emt = 0, ems = 0, emi = 0, efl = 0;
        if (sscanf(chk, "%u,%u,%u,%u,%u,%u", &ep, &epr, &emt, &ems, &emi, &efl) == 6) {
            if (profile_id != ep || precision != epr || max_tokens != emt ||
                max_seqs != ems || max_images != emi || flags != efl) {
                return AE_ERR_INVALID_ARG;
            }
        }
    }
    const char *cerr = getenv("AE_STUB_CREATE_ERR");
    if (cerr && atoi(cerr) != 0) return atoi(cerr);
    if (profile_id < 1u || profile_id > 4u) return AE_ERR_INVALID_ARG;
    StubEngine *eng = (StubEngine *)calloc(1u, sizeof(StubEngine));
    if (!eng) return AE_ERR_OOM;
    eng->max_tokens = max_tokens > 0u ? max_tokens : 1024u;
    eng->max_seqs = max_seqs > 0u ? max_seqs : 64u;
    eng->out_dim = (profile_id == 4u) ? 4096u : 1024u;
    const char *qerr = getenv("AE_STUB_QUERY_ERR");
    if (qerr) eng->query_err = atoi(qerr);
    const char *ist = getenv("AE_STUB_ITEM_STATUS");
    if (ist) eng->item_status_val = (uint8_t)atoi(ist);
    const char *pat = getenv("AE_STUB_ITEM_STATUS_PAT");
    if (pat && pat[0]) {
        uint32_t plen = 0u;
        for (const char *p = pat; *p && plen < 64u; ++p) {
            if (*p >= '0' && *p <= '2') eng->item_status_pat[plen++] = (uint8_t)(*p - '0');
        }
        eng->item_status_pat_len = plen;
    }
    const char *dly = getenv("AE_STUB_SUBMIT_DELAY_MS");
    if (dly) eng->submit_delay_ms = atoi(dly);
    const char *eb1 = getenv("AE_STUB_EXPECT_BATCH1_MIN_SEQS");
    if (eb1) eng->expect_batch1_min_seqs = (uint32_t)atoi(eb1);
    const char *htag = getenv("AE_STUB_HBM_TAG");
    if (htag && htag[0]) eng->hbm_tag = strtoull(htag, NULL, 10);
    size_t rgb_cap = max_images > 0u ? (size_t)max_images * 576u * 576u * 3u : 4096u;
    size_t img_cap = max_images > 0u ? (size_t)max_images : 16u;
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s) {
        StubSlot *sl = &eng->slots[s];
        sl->token_ids = (int32_t *)calloc(eng->max_tokens, sizeof(int32_t));
        sl->cu_seqlens = (int32_t *)calloc(eng->max_seqs + 1u, sizeof(int32_t));
        sl->pos_ids = (int32_t *)calloc(eng->max_tokens, sizeof(int32_t));
        sl->pos_3d = (int32_t *)calloc((size_t)eng->max_tokens * 3u, sizeof(int32_t));
        sl->out_dims = (int32_t *)calloc(eng->max_seqs, sizeof(int32_t));
        sl->rgb_u8 = (uint8_t *)calloc(rgb_cap, 1u);
        sl->img_descs = (AeImgDesc *)calloc(img_cap, sizeof(AeImgDesc));
        sl->out_embeds = (float *)calloc((size_t)eng->max_seqs * eng->out_dim, sizeof(float));
        sl->item_status = (uint8_t *)calloc(eng->max_seqs, 1u);
    }
    *out_eng = eng;
    return AE_OK;
}

int32_t ae_ffi_load_safetensors(void *eng, const char *dir_path) {
    (void)dir_path;
    return eng ? AE_OK : AE_ERR_INVALID_ARG;
}

int32_t ae_ffi_load_synthetic(void *eng, uint64_t seed) {
    (void)seed;
    return eng ? AE_OK : AE_ERR_INVALID_ARG;
}

int32_t ae_ffi_warmup(void *eng) {
    if (!eng) return AE_ERR_INVALID_ARG;
    const char *werr = getenv("AE_STUB_WARMUP_ERR");
    if (werr && atoi(werr) != 0) return atoi(werr);
    return AE_OK;
}

int32_t ae_ffi_acquire_slot(void *eng_v, uint64_t *out_slot_and_gen, void **out_ptrs_9) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || !out_slot_and_gen || !out_ptrs_9) return AE_ERR_INVALID_ARG;
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s) {
        StubSlot *sl = &eng->slots[s];
        if (!sl->in_use) {
            sl->in_use = 1;
            sl->gen += 1u;
            out_slot_and_gen[0] = (uint64_t)s;
            out_slot_and_gen[1] = sl->gen;
            out_ptrs_9[0] = sl->token_ids;
            out_ptrs_9[1] = sl->cu_seqlens;
            out_ptrs_9[2] = sl->pos_ids;
            out_ptrs_9[3] = sl->pos_3d;
            out_ptrs_9[4] = sl->out_dims;
            out_ptrs_9[5] = sl->rgb_u8;
            out_ptrs_9[6] = sl->img_descs;
            out_ptrs_9[7] = sl->out_embeds;
            out_ptrs_9[8] = sl->item_status;
            return AE_OK;
        }
    }
    return AE_ERR_NO_FREE_SLOT;
}

int32_t ae_ffi_abort_slot(void *eng_v, uint32_t slot_id, uint64_t gen) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    if (eng->slots[slot_id].gen != gen) return AE_ERR_INVALID_LEASE;
    eng->slots[slot_id].in_use = 0;
    return AE_OK;
}

int32_t ae_ffi_submit_slot(void *eng_v, uint32_t slot_id, uint64_t gen,
                           uint32_t num_seqs, uint32_t num_tokens, uint32_t num_images,
                           uint32_t flags, uint64_t rgb_used_bytes) {
    (void)num_tokens;
    (void)num_images;
    (void)flags;
    (void)rgb_used_bytes;
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    StubSlot *sl = &eng->slots[slot_id];
    if (!sl->in_use || sl->gen != gen) return AE_ERR_INVALID_LEASE;
    sl->nseq = num_seqs < eng->max_seqs ? num_seqs : eng->max_seqs;
    uint32_t bidx = eng->submit_count++;
    if (bidx == 0u && eng->submit_delay_ms > 0) {
        const char *mpath = getenv("AE_STUB_BATCH0_MARKER");
        if (mpath && mpath[0]) {
            FILE *mf = fopen(mpath, "wb");
            if (mf) { fputc('1', mf); fclose(mf); }
        }
        struct timespec ts;
        ts.tv_sec = eng->submit_delay_ms / 1000;
        ts.tv_nsec = (long)(eng->submit_delay_ms % 1000) * 1000000L;
        nanosleep(&ts, NULL);
    }
    if (bidx == 1u && eng->expect_batch1_min_seqs > 0u && sl->nseq < eng->expect_batch1_min_seqs) {
        return AE_ERR_INVALID_ARG;
    }
    for (uint32_t i = 0; i < sl->nseq; ++i) {
        uint8_t st = eng->item_status_val;
        if (eng->item_status_pat_len > 0u && (eng->submit_delay_ms <= 0 || bidx >= 1u)) {
            st = eng->item_status_pat[i % eng->item_status_pat_len];
        }
        sl->item_status[i] = st;
        sl->out_embeds[(size_t)i * eng->out_dim] = (float)(i + 1u);
    }
    return AE_OK;
}

int32_t ae_ffi_query_slot(void *eng_v, uint32_t slot_id, uint64_t gen, float *out_stats_4) {
    (void)out_stats_4;
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    if (eng->slots[slot_id].gen != gen) return AE_ERR_INVALID_LEASE;
    if (eng->query_err != 0) {
        eng->slots[slot_id].in_use = 0;
        return eng->query_err;
    }
    return AE_OK;
}

int32_t ae_ffi_wait_slot(void *eng_v, uint32_t slot_id, uint64_t gen, float *out_stats_4) {
    return ae_ffi_query_slot(eng_v, slot_id, gen, out_stats_4);
}

int32_t ae_ffi_release_slot(void *eng_v, uint32_t slot_id, uint64_t gen) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || slot_id >= AE_NUM_SLOTS) return AE_ERR_INVALID_LEASE;
    if (eng->slots[slot_id].gen != gen) return AE_ERR_INVALID_LEASE;
    eng->slots[slot_id].in_use = 0;
    return AE_OK;
}

int32_t ae_ffi_get_hbm_stats(void *eng_v, uint64_t *out_10_u64) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng || !out_10_u64) return AE_ERR_INVALID_ARG;
    memset(out_10_u64, 0, 10u * sizeof(uint64_t));
    out_10_u64[7] = eng->hbm_tag;
    return AE_OK;
}

void ae_ffi_destroy(void *eng_v) {
    StubEngine *eng = (StubEngine *)eng_v;
    if (!eng) return;
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s) {
        StubSlot *sl = &eng->slots[s];
        free(sl->token_ids);
        free(sl->cu_seqlens);
        free(sl->pos_ids);
        free(sl->pos_3d);
        free(sl->out_dims);
        free(sl->rgb_u8);
        free(sl->img_descs);
        free(sl->out_embeds);
        free(sl->item_status);
    }
    free(eng);
}
