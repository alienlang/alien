/* Thin libc-boundary shim for libalien_embed_cuda_stub.so (getenv/calloc/free/fopen/nanosleep only), and it must stay C:
 * --freestanding forbids extern-c, a hosted --lib build returns its -1 sentinel on --acr clone() workers (verified), and
 * /proc/self/environ would miss setenv. All parsing and slot logic live in zero-UND --freestanding ae_cuda_host_stub_fs.aln,
 * which owns the StubEngine layout (416 B; slots[3] at +128, 96 B each, 9 buffer pointers at slot+16). */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "../../alien_embed_cuda.h"

extern int32_t ae_stub_fs_check_preset(const char *, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
extern int32_t ae_stub_fs_atoi(const char *);
extern int32_t ae_stub_fs_init(void *, uint32_t, uint32_t, uint32_t, const char *, const char *, const char *,
                               const char *, const char *, const char *);
extern uint64_t ae_stub_fs_buf_bytes(const void *, uint32_t, uint32_t);
extern int32_t ae_stub_fs_submit_begin(void *, uint32_t, uint64_t, uint32_t, int32_t *);
extern int32_t ae_stub_fs_submit_finish(void *, uint32_t, uint32_t);

#define E(n) getenv("AE_STUB_" n)
/* Buffer pointer k of slot s in the 416-byte StubEngine: slots start at +128, 96 B each, bufs at slot+16. */
#define BUF(e, s, k) (((void **)((char *)(e) + 128 + 96 * (s) + 16))[k])

void ae_ffi_destroy(void *eng) {
    if (!eng)
        return;
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s)
        for (uint32_t k = 0; k < 9u; ++k)
            free(BUF(eng, s, k));
    free(eng);
}

int32_t ae_ffi_create_preset(uint32_t profile_id, uint32_t precision, uint32_t max_tokens, uint32_t max_seqs,
                             uint32_t max_images, uint32_t flags, void **out_eng) {
    if (!out_eng ||
        !ae_stub_fs_check_preset(E("CHECK_PRESET"), profile_id, precision, max_tokens, max_seqs, max_images, flags))
        return AE_ERR_INVALID_ARG;
    int32_t err = ae_stub_fs_atoi(E("CREATE_ERR"));
    if (err != 0)
        return err;
    if (profile_id < 1u || profile_id > 4u)
        return AE_ERR_INVALID_ARG;
    void *eng = calloc(1u, 416u);
    if (!eng)
        return AE_ERR_OOM;
    ae_stub_fs_init(eng, profile_id, max_tokens, max_seqs, E("QUERY_ERR"), E("ITEM_STATUS"), E("ITEM_STATUS_PAT"),
                    E("SUBMIT_DELAY_MS"), E("EXPECT_BATCH1_MIN_SEQS"), E("HBM_TAG"));
    for (uint32_t s = 0; s < AE_NUM_SLOTS; ++s) {
        for (uint32_t k = 0; k < 9u; ++k) {
            BUF(eng, s, k) = calloc(1u, ae_stub_fs_buf_bytes(eng, k, max_images));
            if (!BUF(eng, s, k)) {
                ae_ffi_destroy(eng);
                return AE_ERR_OOM;
            }
        }
    }
    *out_eng = eng;
    return AE_OK;
}

int32_t ae_ffi_warmup(void *eng) { return eng ? ae_stub_fs_atoi(E("WARMUP_ERR")) : AE_ERR_INVALID_ARG; }

int32_t ae_ffi_submit_slot(void *eng, uint32_t slot_id, uint64_t gen, uint32_t num_seqs, uint32_t num_tokens,
                           uint32_t num_images, uint32_t flags, uint64_t rgb_used_bytes) {
    (void)num_tokens;
    (void)num_images;
    (void)flags;
    (void)rgb_used_bytes;
    int32_t bd[2] = {0, 0};
    int32_t rc = ae_stub_fs_submit_begin(eng, slot_id, gen, num_seqs, bd);
    if (rc != AE_OK)
        return rc;
    if (bd[1] > 0) {
        const char *mp = E("BATCH0_MARKER");
        FILE *mf = (mp && mp[0]) ? fopen(mp, "wb") : NULL;
        if (mf) {
            fputc('1', mf);
            fclose(mf);
        }
        struct timespec ts = {bd[1] / 1000, (long)(bd[1] % 1000) * 1000000L};
        nanosleep(&ts, NULL);
    }
    return ae_stub_fs_submit_finish(eng, slot_id, (uint32_t)bd[0]);
}
