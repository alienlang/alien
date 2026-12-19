#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "rt_device_abi.h"
#include "rt_ffi_api.h"

extern int32_t alien_ml_dlpack_set_stream(RtFfiState *handle, uint64_t cu_stream);
extern int32_t alien_ml_dlpack_get_stream(RtFfiState *handle, uint64_t *out_cu_stream);

static int g_fails = 0;

static void check(int cond, const char *msg) {
    if (!cond) {
        fprintf(stderr, "[FAIL] %s (last_err=%s)\n", msg, alien_ml_ffi_last_error());
        g_fails++;
    } else {
        printf("[PASS] %s\n", msg);
    }
}

static int count_log_matches(const char *path, const char *needle) {
    FILE *f = fopen(path, "r");
    if (!f) return 0;
    int n = 0;
    char line[256];
    while (fgets(line, sizeof(line), f)) {
        if (strstr(line, needle)) n++;
    }
    fclose(f);
    return n;
}

static void run_cmd(RtFfiState *st, const char *cmd, char *resp, size_t cap) {
    memset(resp, 0, cap);
    (void)alien_ml_ffi_exec_cmd(st, cmd, (uint64_t)strlen(cmd), resp, (uint64_t)cap);
}

int main(int argc, char **argv) {
    if (argc < 4) {
        fprintf(stderr, "usage: %s <mock_libcuda.so> <mock_libcublas.so> <cuda.log>\n", argv[0]);
        return 2;
    }
    const char *mock_cu = argv[1];
    const char *mock_cb = argv[2];
    const char *log_path = argv[3];

    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", mock_cu, 1);
    setenv("ALIEN_ML_CUBLAS_LIB", mock_cb, 1);
    setenv("ALIEN_ML_MOCK_CUDA_LOG", log_path, 1);
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
    unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH");
    unsetenv("ALIEN_ML_MOCK_CUDA_DEFER_ASYNC_DMA");

    void *dl = dlopen(mock_cu, RTLD_NOW | RTLD_GLOBAL);
    check(dl != NULL, "dlopen mock_libcuda.so");
    if (!dl) return 1;

    CUresult (*fn_create)(CUstream *, unsigned int) = NULL;
    CUresult (*fn_destroy_stream)(CUstream) = NULL;
    CUresult (*fn_begin)(CUstream, CUstreamCaptureMode) = NULL;
    CUresult (*fn_end)(CUstream, CUgraph *) = NULL;
    CUresult (*fn_destroy_graph)(CUgraph) = NULL;
    CUresult (*fn_sync)(CUstream) = NULL;
    void *s1 = dlsym(dl, "cuStreamCreate");
    void *s2 = dlsym(dl, "cuStreamDestroy_v2");
    void *s3 = dlsym(dl, "cuStreamBeginCapture_v2");
    void *s4 = dlsym(dl, "cuStreamEndCapture");
    void *s5 = dlsym(dl, "cuGraphDestroy");
    void *s6 = dlsym(dl, "cuStreamSynchronize");
    memcpy(&fn_create, &s1, sizeof(fn_create));
    memcpy(&fn_destroy_stream, &s2, sizeof(fn_destroy_stream));
    memcpy(&fn_begin, &s3, sizeof(fn_begin));
    memcpy(&fn_end, &s4, sizeof(fn_end));
    memcpy(&fn_destroy_graph, &s5, sizeof(fn_destroy_graph));
    memcpy(&fn_sync, &s6, sizeof(fn_sync));
    check(fn_create && fn_destroy_stream && fn_begin && fn_end && fn_destroy_graph && fn_sync,
          "resolved mock stream/graph capture symbols");

    /* 1. External stream capture must reject pinned_alloc and pinned_free BEFORE touching CUDA driver */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        check(st != NULL, "C1: create mock cuda session");
        void *pin = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 128, &pin) == RT_FFI_OK && pin != NULL, "C1: initial pinned_alloc");

        CUstream ext_s = NULL;
        check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C1: create external stream");
        check(alien_ml_dlpack_set_stream(st, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK, "C1: adopt external stream");
        check(fn_begin(ext_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C1: begin external stream capture");

        int allocs_before = count_log_matches(log_path, "cuMemHostAlloc");
        void *pin2 = NULL;
        int32_t rc_pa = alien_ml_ffi_pinned_alloc(st, 64, &pin2);
        int allocs_after = count_log_matches(log_path, "cuMemHostAlloc");
        check(rc_pa == RT_FFI_E_UNSUPPORTED && strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL &&
                  pin2 == NULL && allocs_after == allocs_before,
              "C1: pinned_alloc during external capture fails closed with ERR_CAPTURE and 0 cuMemHostAlloc calls");

        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        int32_t rc_pf = alien_ml_ffi_pinned_free(st, pin);
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(rc_pf == RT_FFI_E_UNSUPPORTED && strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL &&
                  frees_after == frees_before,
              "C1: pinned_free during external capture fails closed with ERR_CAPTURE and 0 cuMemFreeHost calls");

        CUgraph g = NULL;
        if (fn_end(ext_s, &g) == 0 && g != NULL) (void)fn_destroy_graph(g);
        check(alien_ml_dlpack_set_stream(st, 0) == RT_FFI_OK, "C1: restore default stream");
        check(fn_destroy_stream(ext_s) == 0, "C1: destroy external stream");
        check(alien_ml_ffi_pinned_free(st, pin) == RT_FFI_OK, "C1: pinned_free succeeds after external capture ends");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C1: destroy session");
    }

    /* 2. Failed cuStreamSynchronize in pinned_free must poison session and NEVER call cuMemFreeHost */
    {
        remove(log_path);
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin1 = NULL, *pin2 = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 64, &pin1) == RT_FFI_OK && pin1 != NULL, "C2: alloc pin1");
        check(alien_ml_ffi_pinned_alloc(st, 64, &pin2) == RT_FFI_OK && pin2 != NULL, "C2: alloc pin2");

        setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        int32_t rc_pf1 = alien_ml_ffi_pinned_free(st, pin1);
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(rc_pf1 == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                  frees_after == frees_before,
              "C2: failed sync in pinned_free returns ERR_SESSION_POISONED with 0 cuMemFreeHost calls (no UAF)");

        /* Even after clearing transient sync failure injection, already-poisoned session MUST refuse pinned_free */
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
        frees_before = count_log_matches(log_path, "cuMemFreeHost");
        int32_t rc_pf2 = alien_ml_ffi_pinned_free(st, pin2);
        frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(rc_pf2 == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                  frees_after == frees_before,
              "C2: pinned_free on already-poisoned session returns ERR_SESSION_POISONED with 0 cuMemFreeHost calls");

        /* Teardown of poisoned session must quarantine pinned host buffers instead of calling cuMemFreeHost */
        frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C2: destroy poisoned session");
        frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before,
              "C2: ffi_pinned_cleanup_session on poisoned session performs 0 cuMemFreeHost calls (quarantined)");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    }

    /* 3. Session poisoned by alien_ml_ffi_cuda_sync must also quarantine pinned buffers on destroy */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 64, &pin) == RT_FFI_OK && pin != NULL, "C3: alloc pin");
        setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
        check(alien_ml_ffi_cuda_sync(st) == RT_FFI_E_POISONED, "C3: cuda_sync poisons session");
        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C3: destroy poisoned session");
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before,
              "C3: destroy after cuda_sync poison performs 0 cuMemFreeHost calls");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
    }

    /* 4. Async DMA FFI edge cases + LT_GEMM <handle>+<elem_off> syntax validation */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin_in = NULL, *pin_out = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 1024, &pin_in) == RT_FFI_OK, "C4: alloc pin_in");
        check(alien_ml_ffi_pinned_alloc(st, 1024, &pin_out) == RT_FFI_OK, "C4: alloc pin_out");
        memset(pin_in, 0x5a, 1024);
        memset(pin_out, 0, 1024);

        uint64_t h = 0;
        check(alien_ml_ffi_upload(st, RT_FFI_BF16, pin_in, 512, &h) == RT_FFI_OK && h > 0, "C4: upload bf16 slot");
        check(alien_ml_ffi_upload_async(st, h, pin_in, 1024) == RT_FFI_OK, "C4: upload_async valid");
        uint64_t out_n = 0;
        check(alien_ml_ffi_download_async(st, h, pin_out, 1024, &out_n) == RT_FFI_OK && out_n == 1024,
              "C4: download_async valid");
        check(alien_ml_ffi_cuda_sync(st) == RT_FFI_OK && memcmp(pin_in, pin_out, 1024) == 0,
              "C4: cuda_sync drains async DMA with exact payload match");

        /* Invalid arguments */
        check(alien_ml_ffi_upload_async(st, h, NULL, 1024) == RT_FFI_E_INVAL, "C4: upload_async NULL src rejected");
        check(alien_ml_ffi_upload_async(st, h, pin_in, 512) == RT_FFI_E_INVAL, "C4: upload_async size mismatch rejected");
        check(alien_ml_ffi_upload_async(st, 999999, pin_in, 1024) == RT_FFI_E_STALE, "C4: upload_async stale handle rejected");
        check(alien_ml_ffi_download_async(st, h, pin_out, 512, &out_n) == RT_FFI_E_OVERFLOW && out_n == 1024,
              "C4: download_async small dst_cap returns RT_FFI_E_OVERFLOW with required nbytes");
        check(alien_ml_ffi_download_async(st, h, NULL, 1024, &out_n) == RT_FFI_E_INVAL,
              "C4: download_async NULL dst rejected");
        check(alien_ml_ffi_download_async(st, 999999, pin_out, 1024, &out_n) == RT_FFI_E_STALE,
              "C4: download_async stale handle rejected");

        /* Zero-byte slot edge case */
        uint64_t hz = 0;
        check(alien_ml_ffi_upload(st, RT_FFI_F32, NULL, 0, &hz) == RT_FFI_OK && hz > 0, "C4: upload 0-elem slot");
        check(alien_ml_ffi_upload_async(st, hz, NULL, 0) == RT_FFI_OK, "C4: upload_async 0 bytes succeeds");
        out_n = 99;
        check(alien_ml_ffi_download_async(st, hz, NULL, 0, &out_n) == RT_FFI_OK && out_n == 0,
              "C4: download_async 0 bytes succeeds");
        check(alien_ml_ffi_free(st, hz) == RT_FFI_OK, "C4: free 0-elem slot");

        /* Async DMA rejected when adopted DLPack stream is active */
        CUstream ext_s = NULL;
        check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C4: create ext_s");
        check(alien_ml_dlpack_set_stream(st, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK, "C4: adopt ext_s");
        check(alien_ml_ffi_upload_async(st, h, pin_in, 1024) == RT_FFI_E_UNSUPPORTED,
              "C4: upload_async rejected on adopted DLPack stream");
        check(alien_ml_ffi_download_async(st, h, pin_out, 1024, &out_n) == RT_FFI_E_UNSUPPORTED,
              "C4: download_async rejected on adopted DLPack stream");
        check(alien_ml_dlpack_set_stream(st, 0) == RT_FFI_OK, "C4: restore default stream");
        check(fn_destroy_stream(ext_s) == 0, "C4: destroy ext_s");

        /* Malformed <handle>+<elem_off> syntax rejected with ERR_PARSE */
        char resp[512];
        const char *bad_parse[] = {
            "LT_GEMM none 1+-1 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 1+ 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none +1 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 1+2+3 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 1+abc 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 0+0 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 0+128 1 1 4 4 4 0 0 0 0",
            "LT_GEMM none 1+99999999999999999999 1 1 4 4 4 0 0 0 0",
            "LT_GEMM_ACC none 1 1 1+-5 1 4 4 4 0 0 0",
            "LT_GEMM_ACC none 1 1 0+64 1 4 4 4 0 0 0",
        };
        int parse_ok = 1;
        for (size_t i = 0; i < sizeof(bad_parse) / sizeof(bad_parse[0]); ++i) {
            run_cmd(st, bad_parse[i], resp, sizeof(resp));
            if (strstr(resp, "ERR_PARSE") == NULL) {
                fprintf(stderr, "  unexpected resp for '%s': %s\n", bad_parse[i], resp);
                parse_ok = 0;
            }
        }
        check(parse_ok, "C4: all 10 malformed LT_GEMM[_ACC] <handle>+<off> inputs rejected with ERR_PARSE");

        check(alien_ml_ffi_free(st, h) == RT_FFI_OK, "C4: free slot");
        check(alien_ml_ffi_pinned_free(st, pin_in) == RT_FFI_OK, "C4: free pin_in");
        check(alien_ml_ffi_pinned_free(st, pin_out) == RT_FFI_OK, "C4: free pin_out");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C4: destroy session");
    }

    /* 5. Healthy destroy frees an outstanding pinned buffer exactly once (no over-quarantine leak) */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 256, &pin) == RT_FFI_OK && pin != NULL, "C5: alloc pin");
        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C5: healthy destroy");
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before + 1,
              "C5: healthy destroy with outstanding pinned buffer logs exactly 1 cuMemFreeHost");
    }

    /* 6. Destroy under external capture on the session's own stream quarantines pinned buffer */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 256, &pin) == RT_FFI_OK && pin != NULL, "C6: alloc pin");
        uint64_t own_s_u64 = 0;
        check(alien_ml_dlpack_get_stream(st, &own_s_u64) == RT_FFI_OK && own_s_u64 != 0, "C6: get own stream");
        CUstream own_s = (CUstream)(uintptr_t)own_s_u64;
        check(fn_begin(own_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C6: begin external capture on own stream");
        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C6: destroy under external capture");
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before,
              "C6: destroy under external capture on own stream performs 0 cuMemFreeHost calls");
    }

    /* 7. cuStreamIsCapturing fault in pinned_alloc and pinned_free fails closed and poisons session */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
        int allocs_before = count_log_matches(log_path, "cuMemHostAlloc");
        void *pin = NULL;
        int32_t rc = alien_ml_ffi_pinned_alloc(st, 64, &pin);
        int allocs_after = count_log_matches(log_path, "cuMemHostAlloc");
        check(rc == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                  pin == NULL && allocs_after == allocs_before,
              "C7a: cap-query fault in pinned_alloc returns ERR_SESSION_POISONED with 0 cuMemHostAlloc calls");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
        check(alien_ml_ffi_pinned_alloc(st, 64, &pin) == RT_FFI_E_POISONED && pin == NULL,
              "C7a: session remains poisoned after cap-query fault in pinned_alloc");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C7a: destroy poisoned session");

        remove(log_path);
        st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *p1 = NULL, *p2 = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 64, &p1) == RT_FFI_OK && p1 != NULL, "C7b: alloc p1");
        check(alien_ml_ffi_pinned_alloc(st, 64, &p2) == RT_FFI_OK && p2 != NULL, "C7b: alloc p2");
        setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        rc = alien_ml_ffi_pinned_free(st, p1);
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(rc == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "cuStreamIsCapturing") != NULL &&
                  frees_after == frees_before,
              "C7b: cap-query fault in pinned_free returns ERR_SESSION_POISONED with 0 cuMemFreeHost calls");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
        frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_pinned_free(st, p2) == RT_FFI_E_POISONED,
              "C7b: session remains poisoned after cap-query fault in pinned_free");
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C7b: destroy poisoned session");
        frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before, "C7b: quarantined buffers perform 0 cuMemFreeHost calls");
    }

    /* 8. Unjoined async plan join failure before pinned_free blocks cuMemFreeHost and poisons session */
    {
        remove(log_path);
        RtFfiState *st = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin = NULL;
        check(alien_ml_ffi_pinned_alloc(st, 64, &pin) == RT_FFI_OK && pin != NULL, "C8: alloc pin");
        float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
        uint64_t ha = 0, hb = 0, ho = 0;
        check(alien_ml_ffi_upload_f32(st, va, 4, &ha) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(st, vb, 4, &hb) == RT_FFI_OK &&
                  alien_ml_ffi_upload_f32(st, vo, 4, &ho) == RT_FFI_OK,
              "C8: upload plan operands");
        char resp[256];
        uint64_t rn = 0;
        const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
        check(alien_ml_ffi_rpc(st, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
              "C8: rpc PLAN_CREATE_INLINE");
        int32_t pid = 0;
        check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C8: create inline plan");
        int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
        int64_t outs[1] = {(int64_t)ho};
        void *out_ptrs[1] = {pin};
        uint64_t out_caps[1] = {64};
        uint64_t out_nbytes[1] = {0};
        int32_t nout = 0;
        /* Queue an async plan D2H on S0 with event creation failing so join must sync S0. */
        setenv("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH", "1", 1);
        check(alien_ml_ffi_plan_sync_io(st, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1, &nout,
                                        RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                  nout == 1,
              "C8: async plan_sync_io marks pl->cg_async_pending on S0 without event");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH");

        uint64_t s0_u64 = 0;
        check(alien_ml_dlpack_get_stream(st, &s0_u64) == RT_FFI_OK && s0_u64 != 0, "C8: get default stream S0");
        CUstream s0 = (CUstream)(uintptr_t)s0_u64;
        CUstream ext_s = NULL;
        check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C8: create healthy external stream");
        check(alien_ml_dlpack_set_stream(st, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK, "C8: adopt healthy ext_s");
        /* Put S0 (the plan's async stream) into external capture while active stream ext_s is healthy. */
        check(fn_begin(s0, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C8: capture S0 while ext_s is active");

        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        int32_t rc = alien_ml_ffi_pinned_free(st, pin);
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(rc == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                  frees_after == frees_before,
              "C8: failed async plan join on S0 blocks pinned_free with 0 cuMemFreeHost calls");

        CUgraph g = NULL;
        if (fn_end(s0, &g) == 0 && g != NULL) (void)fn_destroy_graph(g);
        check(alien_ml_ffi_destroy(st) == RT_FFI_OK, "C8: destroy poisoned session");
        check(fn_destroy_stream(ext_s) == 0, "C8: destroy ext_s");
    }

    /* 9. Cross-session pinned-memory ASan UAF regression suite (deferred async DMA completions) */
    {
        setenv("ALIEN_ML_MOCK_CUDA_DEFER_ASYNC_DMA", "1", 1);

        /* C9a: Session A upload_async from B's pinned buffer, then B pinned_free, then A sync (READ UAF witness) */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9a: B alloc pin_b");
            memset(pin_b, 0x3c, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9a: A upload slot");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9a: A upload_async from B pin_b");
            /* B pinned_free MUST drain A's deferred copy before freeing pin_b (0 ASan READ UAF). */
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C9a: B pinned_free drains peer A first");
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_OK, "C9a: A cuda_sync clean after B pinned_free");
            uint8_t got[1024] = {0};
            uint64_t out_n = 0;
            check(alien_ml_ffi_download(sa, ha, got, 1024, &out_n) == RT_FFI_OK && out_n == 1024, "C9a: A download");
            int match = 1;
            for (int i = 0; i < 1024; ++i) {
                if (got[i] != 0x3c) match = 0;
            }
            check(match, "C9a: A device tensor received exact 0x3c bytes before B freed pin_b");
            check(alien_ml_ffi_free(sa, ha) == RT_FFI_OK, "C9a: A free slot");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9a: destroy B");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9a: destroy A");
        }

        /* C9b: Session A download_async into B's pinned buffer, then B pinned_free, then A sync (WRITE UAF witness) */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9b: B alloc pin_b");
            memset(pin_b, 0, 1024);
            uint8_t pat[1024];
            memset(pat, 0x7e, 1024);
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, pat, 512, &ha) == RT_FFI_OK && ha > 0, "C9b: A upload slot");
            uint64_t out_n = 0;
            check(alien_ml_ffi_download_async(sa, ha, pin_b, 1024, &out_n) == RT_FFI_OK && out_n == 1024,
                  "C9b: A download_async into B pin_b");
            /* B pinned_free MUST drain A's deferred D2H copy before freeing pin_b (0 ASan WRITE UAF). */
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C9b: B pinned_free drains peer A D2H first");
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_OK, "C9b: A cuda_sync clean after B pinned_free");
            check(alien_ml_ffi_free(sa, ha) == RT_FFI_OK, "C9b: A free slot");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9b: destroy B");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9b: destroy A");
        }

        /* C9c: Session A upload_async from B's pinned buffer, then B destroy (cleanup READ UAF witness) */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9c: B alloc pin_b");
            memset(pin_b, 0xa5, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9c: A upload slot");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9c: A upload_async from B pin_b");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            /* B destroy MUST drain A's deferred copy before freeing pin_b (0 ASan READ UAF). */
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9c: B destroy drains peer A before cleanup");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1, "C9c: B destroy freed pin_b once after draining peer A");
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_OK, "C9c: A cuda_sync clean after B destroy");
            uint8_t got[1024] = {0};
            uint64_t out_n = 0;
            check(alien_ml_ffi_download(sa, ha, got, 1024, &out_n) == RT_FFI_OK && out_n == 1024, "C9c: A download");
            int match = 1;
            for (int i = 0; i < 1024; ++i) {
                if (got[i] != 0xa5) match = 0;
            }
            check(match, "C9c: A device tensor received exact 0xa5 bytes before B destroy freed pin_b");
            check(alien_ml_ffi_free(sa, ha) == RT_FFI_OK, "C9c: A free slot");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9c: destroy A");
        }

        /* C9d: Peer A capturing or poisoned blocks B pinned_free and quarantines on B destroy */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9d: B alloc pin_b");
            memset(pin_b, 0x55, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9d: A upload slot");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9d: A upload_async from B pin_b");

            uint64_t sa_s_u64 = 0;
            check(alien_ml_dlpack_get_stream(sa, &sa_s_u64) == RT_FFI_OK && sa_s_u64 != 0, "C9d: get A stream");
            CUstream sa_s = (CUstream)(uintptr_t)sa_s_u64;
            check(fn_begin(sa_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C9d: capture A stream");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            int32_t rc = alien_ml_ffi_pinned_free(sb, pin_b);
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(rc == RT_FFI_E_UNSUPPORTED && strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL &&
                      frees_after == frees_before,
                  "C9d: B pinned_free fails closed when peer A has capturing async DMA");
            CUgraph g = NULL;
            if (fn_end(sa_s, &g) == 0 && g != NULL) (void)fn_destroy_graph(g);

            /* Poison A via sync failure while deferred DMA is still pending -> B pinned_free refuses & destroy quarantines. */
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_E_POISONED, "C9d: poison peer A");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");

            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            rc = alien_ml_ffi_pinned_free(sb, pin_b);
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(rc == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                      frees_after == frees_before,
                  "C9d: B pinned_free fails closed when peer A is poisoned");

            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9d: B destroy while peer A poisoned");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C9d: B destroy quarantines pin_b (0 cuMemFreeHost calls) while peer A is poisoned");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9d: destroy poisoned peer A");
            check(fn_sync(NULL) == 0, "C9d: device-wide flush completes orphaned copy cleanly");
        }

        /* C9e: Copying session A destroyed FIRST under external capture (no fault injection) -> READ UAF witness */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C9e: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C9e: B alloc pin_b2");
            memset(pin_b1, 0x42, 1024);
            memset(pin_b2, 0x43, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha1 = 0, ha2 = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha1) == RT_FFI_OK && ha1 > 0, "C9e: A upload ha1");
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha2) == RT_FFI_OK && ha2 > 0, "C9e: A upload ha2");
            check(alien_ml_ffi_upload_async(sa, ha1, pin_b1, 1024) == RT_FFI_OK, "C9e: A upload_async pin_b1");
            check(alien_ml_ffi_upload_async(sa, ha2, pin_b2, 1024) == RT_FFI_OK, "C9e: A upload_async pin_b2");

            uint64_t sa_s_u64 = 0;
            check(alien_ml_dlpack_get_stream(sa, &sa_s_u64) == RT_FFI_OK && sa_s_u64 != 0, "C9e: get A stream");
            CUstream sa_s = (CUstream)(uintptr_t)sa_s_u64;
            check(fn_begin(sa_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C9e: begin external capture on A stream");
            /* Destroy A FIRST while its queued H2D copies remain unconfirmed past cuStreamDestroy. */
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9e: destroy A first under external capture");

            /* A fresh buffer allocated on B AFTER A died must NOT be over-quarantined. */
            void *pin_b3 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 256, &pin_b3) == RT_FFI_OK && pin_b3 != NULL,
                  "C9e: B alloc post-destroy pin_b3");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK, "C9e: B pinned_free orphaned pin_b1");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C9e: orphaned pin_b1 quarantined on pinned_free (0 cuMemFreeHost calls)");

            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b3) == RT_FFI_OK, "C9e: B pinned_free post-destroy pin_b3");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C9e: post-destroy pin_b3 freed normally (1 cuMemFreeHost call)");

            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9e: destroy B with orphaned pin_b2");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C9e: orphaned pin_b2 quarantined on B destroy (0 cuMemFreeHost calls)");

            /* Trigger delayed completion of A's destroyed-stream H2D copies: 0 ASan READ UAF. */
            check(fn_sync(NULL) == 0, "C9e: delayed H2D copies complete after B free/destroy with 0 ASan READ UAF");
        }

        /* C9f: Copying session A poisoned by failed sync, then destroyed FIRST -> READ UAF witness */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9f: B alloc pin_b");
            memset(pin_b, 0x6b, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9f: A upload ha");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9f: A upload_async from B pin_b");

            setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_E_POISONED, "C9f: A cuda_sync fails and poisons A");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9f: destroy poisoned A first");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C9f: B pinned_free orphaned pin_b");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C9f: orphaned pin_b quarantined after failed-sync peer destroy (0 cuMemFreeHost calls)");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9f: destroy B");
            check(fn_sync(NULL) == 0, "C9f: delayed H2D copy completes after B pinned_free with 0 ASan READ UAF");
        }

        /* C9g: Session A download_async into B's pinned buffers, destroyed FIRST (failed sync + capture) -> WRITE UAF */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C9g: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C9g: B alloc pin_b2");
            memset(pin_b1, 0, 1024);
            memset(pin_b2, 0, 1024);
            uint8_t pat[1024];
            memset(pat, 0x9d, 1024);
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, pat, 512, &ha) == RT_FFI_OK && ha > 0, "C9g: A upload ha");
            uint64_t out_n = 0;
            check(alien_ml_ffi_download_async(sa, ha, pin_b1, 1024, &out_n) == RT_FFI_OK && out_n == 1024,
                  "C9g: A download_async into B pin_b1");
            check(alien_ml_ffi_download_async(sa, ha, pin_b2, 1024, &out_n) == RT_FFI_OK && out_n == 1024,
                  "C9g: A download_async into B pin_b2");

            setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_E_POISONED, "C9g: poison A on sync failure");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9g: destroy poisoned A first");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");

            /* Verify mock truly deferred completion past cuStreamDestroy (dst bytes still untouched). */
            check(((uint8_t *)pin_b1)[0] == 0 && ((uint8_t *)pin_b2)[0] == 0,
                  "C9g: mock deferred D2H copies stayed pending past cuStreamDestroy_v2");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK, "C9g: B pinned_free orphaned pin_b1");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9g: destroy B with orphaned pin_b2");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C9g: both pin_b1 (pinned_free) and pin_b2 (destroy) quarantined with 0 cuMemFreeHost calls");
            /* Device-wide flush writes 1024 B into both quarantined buffers: 0 ASan WRITE UAF. */
            check(fn_sync(NULL) == 0, "C9g: delayed D2H writes complete after B free/destroy with 0 ASan WRITE UAF");

            /* Also exercise external-capture download_async witness whose orphaned copy flushes at dlclose/exit. */
            RtFfiState *sa2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb2 = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_exit = NULL;
            check(alien_ml_ffi_pinned_alloc(sb2, 1024, &pin_exit) == RT_FFI_OK && pin_exit != NULL,
                  "C9g2: B2 alloc pin_exit");
            memset(pin_exit, 0, 1024);
            uint64_t ha2 = 0;
            check(alien_ml_ffi_upload(sa2, RT_FFI_BF16, pat, 512, &ha2) == RT_FFI_OK && ha2 > 0, "C9g2: A2 upload ha2");
            check(alien_ml_ffi_download_async(sa2, ha2, pin_exit, 1024, &out_n) == RT_FFI_OK && out_n == 1024,
                  "C9g2: A2 download_async into B2 pin_exit");
            uint64_t sa2_s_u64 = 0;
            check(alien_ml_dlpack_get_stream(sa2, &sa2_s_u64) == RT_FFI_OK && sa2_s_u64 != 0, "C9g2: get A2 stream");
            check(fn_begin((CUstream)(uintptr_t)sa2_s_u64, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0,
                  "C9g2: external capture on A2 stream");
            check(alien_ml_ffi_destroy(sa2) == RT_FFI_OK, "C9g2: destroy A2 first under external capture");
            check(((uint8_t *)pin_exit)[0] == 0, "C9g2: D2H copy still pending past cuStreamDestroy_v2");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb2, pin_exit) == RT_FFI_OK, "C9g2: B2 pinned_free orphaned pin_exit");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before, "C9g2: pin_exit quarantined (0 cuMemFreeHost; flushes at exit)");
            check(alien_ml_ffi_destroy(sb2) == RT_FFI_OK, "C9g2: destroy B2");
        }

        /* C9h: Controls -- healthy destroy and destroy after external capture ends do NOT over-quarantine B */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9h1: B alloc pin_b");
            memset(pin_b, 0x11, 1024);
            uint8_t zeros[1024] = {0};
            uint64_t ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9h1: A upload ha");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9h1: A upload_async");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9h1: healthy destroy A first drains async DMA");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C9h1: B pinned_free after healthy A destroy");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C9h1: healthy A destroy frees B pin_b normally (1 cuMemFreeHost call)");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9h1: destroy B");

            remove(log_path);
            sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 1024, &pin_b) == RT_FFI_OK && pin_b != NULL, "C9h2: B alloc pin_b");
            memset(pin_b, 0x22, 1024);
            ha = 0;
            check(alien_ml_ffi_upload(sa, RT_FFI_BF16, zeros, 512, &ha) == RT_FFI_OK && ha > 0, "C9h2: A upload ha");
            check(alien_ml_ffi_upload_async(sa, ha, pin_b, 1024) == RT_FFI_OK, "C9h2: A upload_async");
            uint64_t sa_s_u64 = 0;
            check(alien_ml_dlpack_get_stream(sa, &sa_s_u64) == RT_FFI_OK && sa_s_u64 != 0, "C9h2: get A stream");
            CUstream sa_s = (CUstream)(uintptr_t)sa_s_u64;
            check(fn_begin(sa_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C9h2: begin external capture on A");
            CUgraph g = NULL;
            check(fn_end(sa_s, &g) == 0, "C9h2: end external capture cleanly before destroy");
            if (g != NULL) (void)fn_destroy_graph(g);
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C9h2: destroy A after capture ends");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C9h2: B pinned_free after A capture ended");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C9h2: destroy after capture ends frees B pin_b normally (1 cuMemFreeHost call)");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C9h2: destroy B");
        }

        unsetenv("ALIEN_ML_MOCK_CUDA_DEFER_ASYNC_DMA");
    }

    /* 10. Idle poisoned peer must NOT block healthy sessions' pinned_free or leak buffers on destroy */
    {
        remove(log_path);
        RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
        RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
        RtFfiState *sc = alien_ml_ffi_gpu_create("cuda", 0, 1);
        void *pin_b1 = NULL, *pin_b2 = NULL, *pin_c = NULL;
        check(alien_ml_ffi_pinned_alloc(sb, 256, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C10: B alloc pin_b1");
        check(alien_ml_ffi_pinned_alloc(sb, 256, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C10: B alloc pin_b2");
        check(alien_ml_ffi_pinned_alloc(sc, 256, &pin_c) == RT_FFI_OK && pin_c != NULL, "C10: C alloc pin_c");

        /* Poison A with ZERO pending async DMA and ZERO pending async plans. */
        setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
        check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_E_POISONED, "C10: poison idle session A");
        unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");

        int frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK,
              "C10: healthy B pinned_free succeeds while idle peer A is poisoned");
        int frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before + 1,
              "C10: healthy B pinned_free executes 1 cuMemFreeHost while idle peer A is poisoned");

        frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(sc) == RT_FFI_OK,
              "C10: healthy C destroy succeeds while idle peer A is poisoned");
        frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before + 1,
              "C10: healthy C destroy frees pin_c (1 cuMemFreeHost, no leak from idle poisoned peer A)");

        /* Destroying idle poisoned A must NOT orphan B's remaining buffer either. */
        check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C10: destroy idle poisoned A");
        frees_before = count_log_matches(log_path, "cuMemFreeHost");
        check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C10: destroy healthy B after idle poisoned A");
        frees_after = count_log_matches(log_path, "cuMemFreeHost");
        check(frees_after == frees_before + 1,
              "C10: healthy B destroy frees pin_b2 (1 cuMemFreeHost, no orphan leak)");
    }

    /* 11. Cross-session async-plan drain pins (peer plan capture + peer plan join failure) */
    {
        /* C11a: Peer A has pending async plan (DMA already drained by stream switch), A active stream captured.
         * B pinned_free must return ERR_CAPTURE with 0 cuMemFreeHost calls and leave peer A healthy. */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b) == RT_FFI_OK && pin_b != NULL, "C11a: B alloc pin_b");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C11a: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C11a: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C11a: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C11a: A async plan_sync_io marks plan_async_maybe");

            /* Adopting ext_s drains A's async_dma_pending while leaving plan_async_maybe set. */
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C11a: create ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C11a: A adopts ext_s (drains DMA, keeps plan_async_maybe)");
            check(fn_begin(ext_s, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C11a: externally capture A active stream ext_s");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            int32_t rc = alien_ml_ffi_pinned_free(sb, pin_b);
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(rc == RT_FFI_E_UNSUPPORTED && strstr(alien_ml_ffi_last_error(), "ERR_CAPTURE") != NULL &&
                      frees_after == frees_before,
                  "C11a: B pinned_free returns ERR_CAPTURE with 0 cuMemFreeHost when peer A captures active stream");

            CUgraph g = NULL;
            if (fn_end(ext_s, &g) == 0 && g != NULL) (void)fn_destroy_graph(g);
            check(alien_ml_dlpack_set_stream(sa, 0) == RT_FFI_OK, "C11a: restore A default stream");
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_OK, "C11a: peer A remains healthy (not poisoned)");
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C11a: B pinned_free succeeds after capture ends");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C11a: destroy B");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C11a: destroy A");
            check(fn_destroy_stream(ext_s) == 0, "C11a: destroy ext_s");
        }

        /* C11b: Cross-session twin of C8 -- A's plan sits on S0 with no event, A adopts healthy ext_s, S0 captured.
         * B pinned_free must return ERR_SESSION_POISONED with 0 cuMemFreeHost calls and poison peer A. */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b) == RT_FFI_OK && pin_b != NULL, "C11b: B alloc pin_b");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C11b: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C11b: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C11b: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH", "2", 1);
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C11b: A async plan_sync_io queued on S0 without event");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_EVENT_CREATE_NTH");

            uint64_t s0_u64 = 0;
            check(alien_ml_dlpack_get_stream(sa, &s0_u64) == RT_FFI_OK && s0_u64 != 0, "C11b: get A default stream S0");
            CUstream s0 = (CUstream)(uintptr_t)s0_u64;
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C11b: create healthy ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C11b: A adopts healthy ext_s (drains DMA, keeps plan on S0)");
            check(fn_begin(s0, CU_STREAM_CAPTURE_MODE_GLOBAL) == 0, "C11b: capture S0 while A active stream is ext_s");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            int32_t rc = alien_ml_ffi_pinned_free(sb, pin_b);
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(rc == RT_FFI_E_POISONED && strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL &&
                      frees_after == frees_before,
                  "C11b: B pinned_free returns ERR_SESSION_POISONED with 0 cuMemFreeHost when peer plan join fails");

            CUgraph g = NULL;
            if (fn_end(s0, &g) == 0 && g != NULL) (void)fn_destroy_graph(g);
            check(alien_ml_ffi_cuda_sync(sa) == RT_FFI_E_POISONED, "C11b: peer A ended up poisoned after failed join");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C11b: destroy B while poisoned peer A still has plan_async");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before, "C11b: B destroy quarantines pin_b (0 cuMemFreeHost)");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C11b: destroy poisoned peer A");
            check(fn_destroy_stream(ext_s) == 0, "C11b: destroy ext_s");
        }
    }

    /* 12. Stale plan_async_maybe hint on idle poisoned session vs sticky dropped-replay quarantine */
    {
        /* C12a: Idle poisoned peer with stale plan_async_maybe after switching to external DLPack stream
         * and running a second async plan without host outputs must NOT block healthy B pinned_free or
         * orphan B's pinned buffers on destroy. */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C12a: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C12a: B alloc pin_b2");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C12a: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C12a: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C12a: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b1};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            /* Step 1: async plan_sync_io with host D2H output marks cg_async_pending + plan_async_maybe. */
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12a: step 1 async plan_sync_io with D2H output");
            /* Step 2: adopt external DLPack stream (drains DMA only; plan stays pending). */
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C12a: create ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C12a: step 2 adopt external DLPack stream");
            /* Step 3: second async run on ext_s with no host outputs joins the single plan and leaves
             * plan_async_maybe stale while A is actually idle. */
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, NULL, NULL, NULL, 1, &nout,
                                            RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12a: step 3 second async run on ext_s with no host outputs");
            /* Step 4: simulated CUDA fault poisons idle session A. */
            void *pin_a_fail = NULL;
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
            check(alien_ml_ffi_pinned_alloc(sa, 64, &pin_a_fail) == RT_FFI_E_POISONED && pin_a_fail == NULL,
                  "C12a: step 4 capture-query fault poisons idle session A");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK,
                  "C12a: healthy B pinned_free succeeds despite idle poisoned peer A with stale hint");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C12a: healthy B pinned_free performs 1 cuMemFreeHost call");

            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C12a: destroy idle poisoned A");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C12a: destroy healthy B");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C12a: healthy B destroy frees pin_b2 (1 cuMemFreeHost; 2 total for B, 0 leaks)");
            check(fn_destroy_stream(ext_s) == 0, "C12a: destroy ext_s");
        }

        /* C12a2: Same 4-step stale-hint sequence, but destroy idle poisoned A FIRST before B calls
         * pinned_free, directly exercising ffi_pinned_cleanup_session's liveness check. */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C12a2: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C12a2: B alloc pin_b2");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C12a2: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C12a2: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C12a2: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b1};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12a2: step 1 async plan_sync_io with D2H output");
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C12a2: create ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C12a2: step 2 adopt external DLPack stream");
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, NULL, NULL, NULL, 1, &nout,
                                            RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12a2: step 3 second async run on ext_s with no host outputs");
            void *pin_a_fail = NULL;
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
            check(alien_ml_ffi_pinned_alloc(sa, 64, &pin_a_fail) == RT_FFI_E_POISONED && pin_a_fail == NULL,
                  "C12a2: step 4 capture-query fault poisons idle session A");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");

            /* Destroy A FIRST while plan_async_maybe is still stale. */
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C12a2: destroy idle poisoned A first");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK, "C12a2: B pinned_free pin_b1 after A destroy");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C12a2: destroy B with pin_b2");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 2,
                  "C12a2: destroying idle poisoned A first with stale hint does not orphan B (2 cuMemFreeHost calls)");
            check(fn_destroy_stream(ext_s) == 0, "C12a2: destroy ext_s");
        }

        /* C12b: Poisoned session A drops an unconfirmed async graph replay inside rt_plan_cg_destroy
         * (clearing pl->cg_async_pending while setting sticky plan_async_lost). Healthy peer B's
         * pinned_free must fail with E_POISONED, and A's destroy must orphan both of B's buffers. */
        {
            remove(log_path);
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C12b: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C12b: B alloc pin_b2");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C12b: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C12b: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C12b: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            int32_t nout = 0;
            /* Warmup + capture plan CUDA Graph on A (no async DMA queued). */
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK &&
                      nout == 1,
                  "C12b: A plan warmup run 1");
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK &&
                      nout == 1,
                  "C12b: A plan capture run 2");
            /* Launch captured graph asynchronously: marks pl->cg_async_pending with async_dma_pending == false. */
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout,
                                                RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12b: A async captured graph replay");
            /* Fail sync on same-stream replay: cg_fail poisons A and calls rt_plan_cg_destroy, which
             * clears pl->cg_async_pending while recording sticky plan_async_lost. */
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER", "0", 1);
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) ==
                      RT_FFI_E_POISONED,
                  "C12b: sync failure during replay poisons A and drops unconfirmed replay via rt_plan_cg_destroy");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_SYNC_AFTER");
            unsetenv("ALIEN_ML_PLAN_CGRAPH");

            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_E_POISONED &&
                      strstr(alien_ml_ffi_last_error(), "ERR_SESSION_POISONED") != NULL,
                  "C12b: B pinned_free refused with E_POISONED while peer A has dropped unconfirmed replay");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before, "C12b: refused B pinned_free makes 0 cuMemFreeHost calls");

            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C12b: destroy poisoned A with dropped unconfirmed replay");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK, "C12b: B pinned_free orphaned pin_b1");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C12b: destroy B with orphaned pin_b2");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C12b: both pin_b1 and pin_b2 quarantined after dropped-replay peer destroy (0 cuMemFreeHost calls)");
        }

        /* C12c: Clean rt_plan_cg_destroy on a pending plan (via RT_FFI_PLAN_CG_PATCH upgrade) joins
         * the async replay cleanly and must NOT falsely set plan_async_lost. */
        {
            remove(log_path);
            setenv("ALIEN_ML_PLAN_CGRAPH", "1", 1);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C12c: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C12c: B alloc pin_b2");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C12c: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C12c: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C12c: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            int32_t nout = 0;
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK &&
                      nout == 1,
                  "C12c: A plan warmup");
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout, RT_FFI_PLAN_REUSE_OUTS) == RT_FFI_OK &&
                      nout == 1,
                  "C12c: A plan capture");
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout,
                                                RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C12c: A async captured graph replay");
            /* Enabling RT_FFI_PLAN_CG_PATCH on a captured non-patch plan triggers rt_plan_cg_destroy
             * cleanly while pl->cg_async_pending == true (must NOT set plan_async_lost). */
            check(alien_ml_ffi_plan_run_handles(sa, pid, ins, 2, outs, 1, &nout,
                                                RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_CG_PATCH) == RT_FFI_OK &&
                      nout == 1,
                  "C12c: clean rt_plan_cg_destroy via CG_PATCH upgrade joins pending async plan cleanly");
            unsetenv("ALIEN_ML_PLAN_CGRAPH");
            void *pin_a_fail = NULL;
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
            check(alien_ml_ffi_pinned_alloc(sa, 64, &pin_a_fail) == RT_FFI_E_POISONED,
                  "C12c: poison now-idle A");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK,
                  "C12c: healthy B pinned_free succeeds after clean rt_plan_cg_destroy");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1, "C12c: 1 cuMemFreeHost for pin_b1");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C12c: destroy idle poisoned A");
            frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C12c: destroy healthy B");
            frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1, "C12c: 1 cuMemFreeHost for pin_b2 (plan_async_lost stayed false)");
        }
    }

    /* 13. Teardown pins: async-plan-only poisoned destroy orphaning + adopted-stream healthy DMA drain */
    {
        /* C13a: Poisoned destroy with ONLY a pending async plan (async_dma_pending already drained by
         * adopting ext_s) must still orphan healthy peer B's pinned buffers (0 cuMemFreeHost calls). */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b1 = NULL, *pin_b2 = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b1) == RT_FFI_OK && pin_b1 != NULL, "C13a: B alloc pin_b1");
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b2) == RT_FFI_OK && pin_b2 != NULL, "C13a: B alloc pin_b2");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C13a: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C13a: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C13a: A create inline plan");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b1};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C13a: A async plan_sync_io with D2H");
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C13a: create ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C13a: A adopts ext_s (drains DMA, leaves async plan pending)");
            void *pin_a_fail = NULL;
            setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY", "1", 1);
            check(alien_ml_ffi_pinned_alloc(sa, 64, &pin_a_fail) == RT_FFI_E_POISONED && pin_a_fail == NULL,
                  "C13a: capture-query fault poisons A while async plan is pending");
            unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAP_QUERY");

            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C13a: destroy poisoned A with pending async plan");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b1) == RT_FFI_OK, "C13a: B pinned_free orphaned pin_b1");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C13a: destroy B with orphaned pin_b2");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before,
                  "C13a: poisoned destroy with pending async plan orphans both B buffers (0 cuMemFreeHost calls)");
            check(fn_destroy_stream(ext_s) == 0, "C13a: destroy ext_s");
        }

        /* C13b: Healthy destroy after async plan_sync_io D2H on an adopted external DLPack stream must
         * explicitly drain async DMA before pinned cleanup so B's buffer is freed normally (1 call). */
        {
            remove(log_path);
            RtFfiState *sa = alien_ml_ffi_gpu_create("cuda", 0, 1);
            RtFfiState *sb = alien_ml_ffi_gpu_create("cuda", 0, 1);
            void *pin_b = NULL;
            check(alien_ml_ffi_pinned_alloc(sb, 64, &pin_b) == RT_FFI_OK && pin_b != NULL, "C13b: B alloc pin_b");
            float va[4] = {1.0f, 2.0f, 3.0f, 4.0f}, vb[4] = {5.0f, 6.0f, 7.0f, 8.0f}, vo[4] = {0};
            uint64_t ha = 0, hb = 0, ho = 0;
            check(alien_ml_ffi_upload_f32(sa, va, 4, &ha) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vb, 4, &hb) == RT_FFI_OK &&
                      alien_ml_ffi_upload_f32(sa, vo, 4, &ho) == RT_FFI_OK,
                  "C13b: A upload plan operands");
            char resp[256];
            uint64_t rn = 0;
            const char *plan_cmd = "V1 1 PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 1 0;NOPS 1;EW_BINARY add p:0 p:1";
            check(alien_ml_ffi_rpc(sa, plan_cmd, (uint64_t)strlen(plan_cmd), resp, sizeof(resp), &rn) == RT_FFI_OK,
                  "C13b: A rpc PLAN_CREATE_INLINE");
            int32_t pid = 0;
            check(sscanf(resp, "OK %*u %d", &pid) == 1 && pid > 0, "C13b: A create inline plan");
            CUstream ext_s = NULL;
            check(fn_create(&ext_s, 1u) == 0 && ext_s != NULL, "C13b: create ext_s");
            check(alien_ml_dlpack_set_stream(sa, (uint64_t)(uintptr_t)ext_s) == RT_FFI_OK,
                  "C13b: A adopts ext_s before async D2H");
            int64_t ins[2] = {(int64_t)ha, (int64_t)hb};
            int64_t outs[1] = {(int64_t)ho};
            void *out_ptrs[1] = {pin_b};
            uint64_t out_caps[1] = {64};
            uint64_t out_nbytes[1] = {0};
            int32_t nout = 0;
            check(alien_ml_ffi_plan_sync_io(sa, pid, ins, NULL, NULL, 2, outs, out_ptrs, out_caps, out_nbytes, 1,
                                            &nout, RT_FFI_PLAN_REUSE_OUTS | RT_FFI_PLAN_ASYNC) == RT_FFI_OK &&
                      nout == 1,
                  "C13b: A async plan_sync_io D2H on adopted ext_s");
            check(alien_ml_ffi_destroy(sa) == RT_FFI_OK, "C13b: healthy destroy A drains adopted-stream async DMA");
            int frees_before = count_log_matches(log_path, "cuMemFreeHost");
            check(alien_ml_ffi_pinned_free(sb, pin_b) == RT_FFI_OK, "C13b: B pinned_free after healthy A destroy");
            int frees_after = count_log_matches(log_path, "cuMemFreeHost");
            check(frees_after == frees_before + 1,
                  "C13b: healthy destroy after adopted-stream async D2H frees B buffer normally (1 cuMemFreeHost)");
            check(alien_ml_ffi_destroy(sb) == RT_FFI_OK, "C13b: destroy B");
            check(fn_destroy_stream(ext_s) == 0, "C13b: destroy ext_s");
        }
    }

    dlclose(dl);

    if (g_fails != 0) {
        fprintf(stderr, "[FAILED] %d checks failed\n", g_fails);
        return 1;
    }
    printf("[ALL PASS] ext/ml pinned async DMA & cublasLt sub-slice guard tests passed.\n");
    return 0;
}
