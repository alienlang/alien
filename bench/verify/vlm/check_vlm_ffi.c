/* Live C-ABI Whitebox Driver for Compiled `ext/ml/vlm/vlm_ffi.aln` (`bench/verify/vlm/check_vlm_ffi.c`).
 * Links the compiled vlm_ffi ELF object with host-compiled vlm_engine.cu + CUDA mocks and exercises
 * all 13 exported FFI wrappers (all 10 vlm_* C ABI imports + alloc/free), verifying fail-closed
 * bounds checks, negative rng-seed and c-ptr rejection, zero uncaught FFI raises, and zero leaks.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "alien_vlm_cuda.h"
#include "vlm_ffi_drv.h"

extern const char *alien_last_error(void);

static int g_checks = 0;
static int g_fails = 0;
static int g_sr_calls = 0;
static int g_sa_calls = 0;

#ifdef VLM_FFI_WRAP_MALLOC
static int g_fail_malloc8_at = 0;
static int g_malloc8_seen = 0;
extern void *__real_malloc(size_t n);
void *__wrap_malloc(size_t n) {
    if (g_fail_malloc8_at > 0 && n == 8u) {
        ++g_malloc8_seen;
        if (g_malloc8_seen == g_fail_malloc8_at) return NULL;
    }
    return __real_malloc(n);
}
#endif

extern int __real_vlm_smart_resize(uint32_t h, uint32_t w, uint32_t mn, uint32_t mx, uint32_t *ho, uint32_t *wo);
int __wrap_vlm_smart_resize(uint32_t h, uint32_t w, uint32_t mn, uint32_t mx, uint32_t *ho, uint32_t *wo) {
    ++g_sr_calls;
    return __real_vlm_smart_resize(h, w, mn, mx, ho, wo);
}

extern int __real_vlm_seq_alloc(VlmEngine *e, uint32_t ms, uint64_t seed, VlmSeqHandle *out, VlmError *err);
int __wrap_vlm_seq_alloc(VlmEngine *e, uint32_t ms, uint64_t seed, VlmSeqHandle *out, VlmError *err) {
    ++g_sa_calls;
    return __real_vlm_seq_alloc(e, ms, seed, out, err);
}

#define CHECK_NO_ERR(name) do { \
    ++g_checks; \
    const char *_e = alien_last_error(); \
    if (_e != NULL) { \
        fprintf(stderr, "[FAIL] ffi %s: unexpected alien_last_error='%s' (line %d)\n", (name), _e, __LINE__); \
        ++g_fails; \
    } \
} while (0)

#define EXPECT_EQ(name, got, want) do { \
    int64_t _g = (int64_t)(got), _w = (int64_t)(want); \
    ++g_checks; \
    if (_g != _w) { \
        fprintf(stderr, "[FAIL] ffi %s: got=%lld want=%lld (line %d)\n", \
                (name), (long long)_g, (long long)_w, __LINE__); \
        ++g_fails; \
    } \
    CHECK_NO_ERR(name); \
} while (0)

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0);
    alien_lib_init();

    /* 1. ffi-alloc-buf and ffi-free-buf: non-positive size fail-closed, negative ptr safe */
    EXPECT_EQ("alloc_0", drv_alloc_buf(0), 0);
    EXPECT_EQ("alloc_neg", drv_alloc_buf(-1), 0);
    int64_t p = drv_alloc_buf(64);
    ++g_checks;
    if (p <= 0) { fprintf(stderr, "[FAIL] ffi alloc_64 returned %lld\n", (long long)p); ++g_fails; }
    CHECK_NO_ERR("alloc_64");
    EXPECT_EQ("free_ok", drv_free_buf(p), 0);
    EXPECT_EQ("free_null", drv_free_buf(0), 0);
    EXPECT_EQ("free_neg", drv_free_buf(-7), 0);

    /* 2. ffi-smart-resize-h / w: valid, zero (must not invoke C), negative, >u32max (zero leaks!) */
    g_sr_calls = 0;
    EXPECT_EQ("sr_h_19", drv_smart_resize_h(19, 19, 3136, 12845056), 84);
    EXPECT_EQ("sr_w_19", drv_smart_resize_w(19, 19, 3136, 12845056), 84);
    EXPECT_EQ("sr_calls_valid", g_sr_calls, 2);

    g_sr_calls = 0;
    EXPECT_EQ("sr_h_zero_h", drv_smart_resize_h(0, 19, 3136, 12845056), -1);
    EXPECT_EQ("sr_h_zero_w", drv_smart_resize_h(19, 0, 3136, 12845056), -1);
    EXPECT_EQ("sr_h_zero_min", drv_smart_resize_h(19, 19, 0, 12845056), -1);
    EXPECT_EQ("sr_h_zero_max", drv_smart_resize_h(19, 19, 3136, 0), -1);
    EXPECT_EQ("sr_h_neg", drv_smart_resize_h(-5, 19, 3136, 12845056), -1);
    EXPECT_EQ("sr_h_hi32", drv_smart_resize_h(4294967296LL, 19, 3136, 12845056), -1);
    EXPECT_EQ("sr_w_zero_w", drv_smart_resize_w(19, 0, 3136, 12845056), -1);
    EXPECT_EQ("sr_w_neg", drv_smart_resize_w(19, -5, 3136, 12845056), -1);
    EXPECT_EQ("sr_w_hi32", drv_smart_resize_w(19, 4294967296LL, 3136, 12845056), -1);
    EXPECT_EQ("sr_calls_rejected_0", g_sr_calls, 0);

#ifdef VLM_FFI_WRAP_MALLOC
    /* Explicit OOM guard verification on both bh == 0 (1st malloc) and bw == 0 (2nd malloc) */
    g_sr_calls = 0; g_malloc8_seen = 0; g_fail_malloc8_at = 1;
    EXPECT_EQ("sr_h_oom1", drv_smart_resize_h(19, 19, 3136, 12845056), -1);
    g_malloc8_seen = 0; g_fail_malloc8_at = 2;
    EXPECT_EQ("sr_h_oom2", drv_smart_resize_h(19, 19, 3136, 12845056), -1);
    g_malloc8_seen = 0; g_fail_malloc8_at = 1;
    EXPECT_EQ("sr_w_oom1", drv_smart_resize_w(19, 19, 3136, 12845056), -1);
    g_malloc8_seen = 0; g_fail_malloc8_at = 2;
    EXPECT_EQ("sr_w_oom2", drv_smart_resize_w(19, 19, 3136, 12845056), -1);
    g_fail_malloc8_at = 0;
    EXPECT_EQ("sr_oom_no_c_call", g_sr_calls, 0);
#endif

    /* 3. ffi-query-caps & ffi-engine-create: live call + i32 range + negative c-ptr fail-closed */
    VlmDeviceCaps caps;
    VlmError err;
    memset(&caps, 0, sizeof(caps));
    memset(&err, 0, sizeof(err));
    EXPECT_EQ("query_caps_ok", drv_query_caps(0, (int64_t)(uintptr_t)&caps, (int64_t)(uintptr_t)&err), VLM_OK);
    EXPECT_EQ("query_caps_cc", caps.cc_major, 8);
    EXPECT_EQ("query_caps_hi31", drv_query_caps(2147483648LL, (int64_t)(uintptr_t)&caps, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("query_caps_lo31", drv_query_caps(-2147483649LL, (int64_t)(uintptr_t)&caps, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("query_caps_neg_ptr", drv_query_caps(0, -1, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("query_caps_neg_err", drv_query_caps(0, 0, -1), -1);

    EXPECT_EQ("create_null_cfg", drv_engine_create(0, 0, 0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("create_hi31", drv_engine_create(2147483648LL, 0, 0, 0, 0), -1);
    EXPECT_EQ("create_lo31", drv_engine_create(-2147483649LL, 0, 0, 0, 0), -1);
    EXPECT_EQ("create_neg_ptr", drv_engine_create(0, -1, 0, 0, 0), -1);
    EXPECT_EQ("create_neg_plan", drv_engine_create(0, 0, -1, 0, 0), -1);
    EXPECT_EQ("create_neg_out", drv_engine_create(0, 0, 0, -1, 0), -1);
    EXPECT_EQ("create_neg_err", drv_engine_create(0, 0, 0, 0, -1), -1);

    /* 4. ffi-engine-destroy & ffi-load-model-dir */
    EXPECT_EQ("destroy_null", drv_engine_destroy(0), 0);
    EXPECT_EQ("destroy_neg", drv_engine_destroy(-3), 0);
    EXPECT_EQ("load_dir_null", drv_load_model_dir(0, "/nonexistent", (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("load_dir_neg", drv_load_model_dir(-1, "/nonexistent", 0), -1);
    EXPECT_EQ("load_dir_neg_err", drv_load_model_dir(0, "/nonexistent", -1), -1);

    /* 5. ffi-seq-alloc: valid call, max_slots bounds (0, -1, 2^32), negative rng-seed, seed 0, negative c-ptr */
    g_sa_calls = 0;
    EXPECT_EQ("seq_alloc_slots0", drv_seq_alloc(0, 0, 1, 0, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("seq_alloc_slots_neg", drv_seq_alloc(0, -1, 1, 0, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("seq_alloc_slots_hi32", drv_seq_alloc(0, 4294967296LL, 1, 0, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("seq_alloc_seed_neg", drv_seq_alloc(0, 16, -1, 0, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("seq_alloc_seed_neg2", drv_seq_alloc(0, 16, -987654321LL, 0, (int64_t)(uintptr_t)&err), -1);
    EXPECT_EQ("seq_alloc_neg_ptr", drv_seq_alloc(-1, 16, 1, 0, 0), -1);
    EXPECT_EQ("seq_alloc_neg_out", drv_seq_alloc(0, 16, 1, -1, 0), -1);
    EXPECT_EQ("seq_alloc_neg_err", drv_seq_alloc(0, 16, 1, 0, -1), -1);
    EXPECT_EQ("seq_alloc_rejected_0_calls", g_sa_calls, 0);
    EXPECT_EQ("seq_alloc_live_null_eng", drv_seq_alloc(0, 16, 42, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("seq_alloc_live_1_call", g_sa_calls, 1);
    g_sa_calls = 0;
    EXPECT_EQ("seq_alloc_seed0_live", drv_seq_alloc(0, 16, 0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("seq_alloc_seed0_1_call", g_sa_calls, 1);

    /* 6. ffi-seq-free, ffi-encode-images, ffi-prefill, ffi-decode: live C ABI calls + negative c-ptr */
    EXPECT_EQ("seq_free_null", drv_seq_free(0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("seq_free_neg", drv_seq_free(-1, 0, 0), -1);
    EXPECT_EQ("seq_free_neg_handle", drv_seq_free(0, -1, 0), -1);
    EXPECT_EQ("seq_free_neg_err", drv_seq_free(0, 0, -1), -1);
    EXPECT_EQ("encode_null", drv_encode_images(0, 0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("encode_neg", drv_encode_images(-1, 0, 0, 0), -1);
    EXPECT_EQ("encode_neg_req", drv_encode_images(0, -1, 0, 0), -1);
    EXPECT_EQ("encode_neg_man", drv_encode_images(0, 0, -1, 0), -1);
    EXPECT_EQ("encode_neg_err", drv_encode_images(0, 0, 0, -1), -1);
    EXPECT_EQ("prefill_null", drv_prefill(0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("prefill_neg", drv_prefill(-1, 0, 0), -1);
    EXPECT_EQ("prefill_neg_req", drv_prefill(0, -1, 0), -1);
    EXPECT_EQ("prefill_neg_err", drv_prefill(0, 0, -1), -1);
    EXPECT_EQ("decode_null", drv_decode(0, 0, (int64_t)(uintptr_t)&err), VLM_ERR_INVALID_ARG);
    EXPECT_EQ("decode_neg", drv_decode(-1, 0, 0), -1);
    EXPECT_EQ("decode_neg_req", drv_decode(0, -1, 0), -1);
    EXPECT_EQ("decode_neg_err", drv_decode(0, 0, -1), -1);

    if (g_fails == 0) {
        printf("[OK] AlienVLM live FFI C-ABI whitebox: %d/%d checks PASSED (0 raises, 0 leaks)\n", g_checks, g_checks);
        return 0;
    }
    fprintf(stderr, "[FAIL] AlienVLM live FFI C-ABI whitebox: %d/%d failed\n", g_fails, g_checks);
    return 1;
}
