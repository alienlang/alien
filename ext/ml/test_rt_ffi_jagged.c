/* Host-only driver stub for the V1 Tensor Core jagged bindings. The PTX is
 * not executed here; inspect the actual typed kernel arguments at enqueue. */
#define RT_STANDALONE_TEST_NO_CUBLAS_DEFER 1
#include "rt_common.h"
#include "rt_ffi_jagged.h"

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "%d: %s\n", __LINE__, #x); exit(1); } } while (0)

static RtState state;
static int context, other_context, selected_stream, sm80_module, sm89_module;
static CUcontext current;
static int loads, unloads, allocs, frees, drains, launches, pending, fail_launch, sm_minor;
static bool fail_sync;
static int mode_expected, phase_expected, fmt_expected;
static int64_t bmm_k, bmm_n;
static int32_t off_q[] = {0, 1, 3};
static int32_t off_k[] = {0, 2, 2};
static bool change_source;
static char errcode[64], errbuf[256];

enum { FWD = 1, DELTA, DQ, DKV, BMM };

static bool rt_streams_drain_all(RtState *s, bool teardown) {
    CHECK(!teardown && s == &state && !pending);
    ++drains;
    return true;
}

static CUresult mock_get_context(CUcontext *out) {
    *out = current;
    return CUDA_SUCCESS;
}

static CUresult mock_attribute(int *out, int attr, CUdevice dev) {
    (void)dev;
    CHECK(attr == 75 || attr == 76);
    *out = attr == 75 ? 8 : sm_minor;
    return CUDA_SUCCESS;
}

static CUresult mock_load(CUmodule *out, const void *ptx, unsigned n, CUjit_option *opts, void **vals) {
    CHECK(!n && !opts && !vals && current == state.cu.ctx);
    CHECK(ptx == RT_CUDA_JAG_BMM_ATTN_SM80_PTX || ptx == RT_CUDA_JAG_BMM_ATTN_SM89_PTX);
    *out = (CUmodule)(void *)(ptx == RT_CUDA_JAG_BMM_ATTN_SM80_PTX ? &sm80_module : &sm89_module);
    ++loads;
    return CUDA_SUCCESS;
}

static CUresult mock_unload(CUmodule m) {
    CHECK(m && current == state.cu.ctx && !pending);
    ++unloads;
    return CUDA_SUCCESS;
}

static CUresult mock_function(CUfunction *out, CUmodule mod, const char *name) {
    CHECK(mod && name);
    const char *ptx = mod == (CUmodule)(void *)&sm80_module ? RT_CUDA_JAG_BMM_ATTN_SM80_PTX : RT_CUDA_JAG_BMM_ATTN_SM89_PTX;
    char entry[160];
    CHECK(snprintf(entry, sizeof(entry), ".entry %s(", name) < (int)sizeof(entry));
    CHECK(strstr(ptx, entry));
    int phase = strstr(name, "_attn_fwd_") ? FWD : strstr(name, "_bwd_delta_") ? DELTA :
                strstr(name, "_bwd_dq_") ? DQ : strstr(name, "_bwd_dkv_") ? DKV :
                strstr(name, "_dense_bmm_") ? BMM : 0;
    int fmt = strstr(name, "_e4m3_") || strstr(name, "_e5m2_") ? 1 : 0;
    *out = (CUfunction)(uintptr_t)(1 + phase * 2 + fmt);
    return CUDA_SUCCESS;
}

static CUdeviceptr last_alloc;

static CUresult mock_alloc(CUdeviceptr *out, size_t n) {
    CHECK(n && !pending && current == state.cu.ctx);
    *out = (CUdeviceptr)(uintptr_t)malloc(n);
    CHECK(*out);
    last_alloc = *out;
    ++allocs;
    return CUDA_SUCCESS;
}

static CUresult mock_free(CUdeviceptr p) {
    CHECK(p && !pending && current == state.cu.ctx);
    if (p == last_alloc) last_alloc = 0;
    free((void *)(uintptr_t)p);
    ++frees;
    return CUDA_SUCCESS;
}

static CUresult mock_dtod(CUdeviceptr dest, CUdeviceptr src, size_t n, CUstream stream) {
    CHECK(stream == (CUstream)(void *)&selected_stream);
    memcpy((void *)(uintptr_t)dest, (const void *)(uintptr_t)src, n);
    if (change_source && src == (CUdeviceptr)(uintptr_t)off_q) off_q[1] = -100;
    ++pending;
    return CUDA_SUCCESS;
}

static CUresult mock_dtoh(void *dest, CUdeviceptr src, size_t n) {
    CHECK(!pending);
    memcpy(dest, (const void *)(uintptr_t)src, n);
    return CUDA_SUCCESS;
}

static CUresult mock_sync(CUstream stream) {
    CHECK(stream == (CUstream)(void *)&selected_stream);
    pending = 0;
    return fail_sync ? (CUresult)719 : CUDA_SUCCESS;
}

static void check_offsets(CUdeviceptr copy, const int32_t *orig, int middle, int last) {
    CHECK(copy != (CUdeviceptr)(uintptr_t)orig);
    const int32_t *values = (const int32_t *)(uintptr_t)copy;
    CHECK(values[0] == 0 && values[1] == middle && values[2] == last);
}

static CUresult mock_launch(CUfunction f, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned by, unsigned bz, unsigned smem,
                            CUstream stream, void **a, void **extra) {
    CHECK(current == state.cu.ctx && stream == (CUstream)(void *)&selected_stream);
    CHECK(gy == 1 && gz == 1 && by == 1 && bz == 1 && !smem && !extra);
    int key = (int)(uintptr_t)f - 1;
    int phase = key / 2;
    CHECK(phase == phase_expected && key % 2 == fmt_expected);
    switch (phase) {
        case FWD:
            CHECK(gx == 4 && bx == 128 && *(int32_t *)a[14] == mode_expected);
            CHECK(*(int64_t *)a[7] == 2 && *(int64_t *)a[8] == 3 && *(int64_t *)a[9] == 2);
            CHECK(*(int64_t *)a[10] == 2 && *(int64_t *)a[11] == 1);
            CHECK(*(float *)a[12] == 0.25f && *(float *)a[13] == 0.5f);
            check_offsets(*(CUdeviceptr *)a[3], off_q, 1, 3);
            check_offsets(*(CUdeviceptr *)a[4], off_k, 2, 2);
            break;
        case DELTA:
            CHECK(gx == 1 && bx == 256 && mode_expected < 2);
            CHECK(*(CUdeviceptr *)a[0] == state.slots[6].dev_ptr && *(CUdeviceptr *)a[2] == state.slots[9].dev_ptr);
            CHECK(*(float *)a[5] == 6.0f);
            phase_expected = DQ;
            break;
        case DQ:
        case DKV: {
            int shift = phase == DKV;
            CHECK(gx == (shift ? 2u : 4u) && bx == 128);
            CHECK(*(int32_t *)a[17 + 2 * shift] == mode_expected);
            CHECK(*(float *)a[14 + shift] == 1.0f && *(float *)a[15 + shift] == 2.0f);
            CHECK(*(float *)a[16 + shift] == (shift ? 4.0f : 3.0f));
            if (shift) CHECK(*(float *)a[18] == 5.0f);
            if (mode_expected >= 2) CHECK(!*(CUdeviceptr *)a[4] && !*(CUdeviceptr *)a[5]);
            check_offsets(*(CUdeviceptr *)a[6], off_q, 1, 3);
            check_offsets(*(CUdeviceptr *)a[7], off_k, 2, 2);
            phase_expected = DKV;
            break;
        }
        case BMM:
            CHECK(gx == 2 && bx == 128 && *(int64_t *)a[6] == bmm_k && *(int64_t *)a[7] == bmm_n);
            CHECK(*(int64_t *)a[4] == 2 && *(int64_t *)a[5] == 3);
            check_offsets(*(CUdeviceptr *)a[2], off_q, 1, 3);
            break;
        default: CHECK(false);
    }
    if (++launches == fail_launch) return (CUresult)1;
    ++pending;
    return CUDA_SUCCESS;
}

static void setup_driver(void) {
    current = (CUcontext)(void *)&context;
    state.is_cuda = true;
    state.cu = (CudaApi){.loaded = true, .ctx = current, .stream = (CUstream)(void *)&selected_stream,
        .cuCtxGetCurrent = mock_get_context, .cuDeviceGetAttribute = mock_attribute,
        .cuModuleLoadDataEx = mock_load, .cuModuleGetFunction = mock_function, .cuModuleUnload = mock_unload,
        .cuMemAlloc_v2 = mock_alloc, .cuMemFree_v2 = mock_free, .cuMemcpyDtoDAsync_v2 = mock_dtod,
        .cuMemcpyDtoH_v2 = mock_dtoh, .cuStreamSynchronize = mock_sync, .cuLaunchKernel = mock_launch};
}

static void slot(int idx, RtDtype dt, int64_t n, void *ptr) {
    size_t nbytes = (size_t)n * rt_dtype_size(dt);
    state.slots[idx] = (RtSlot){.dtype = dt, .numel = n, .nbytes = nbytes, .alloc_bytes = nbytes,
        .in_use = true, .gen = 1, .is_cuda = true, .dev_ptr = (CUdeviceptr)(uintptr_t)ptr};
}

static int call(const char *verb, const char *args) {
    char cmd[512];
    CHECK(snprintf(cmd, sizeof(cmd), "%s", args) < (int)sizeof(cmd));
    char *tokens[64];
    int n = 3;
    for (char *t = strtok(cmd, " "); t; t = strtok(NULL, " ")) {
        CHECK(n < 64);
        tokens[n++] = t;
    }
    char payload[16] = "sentinel";
    errcode[0] = errbuf[0] = 0;
    int rc = rt_jba_try_dispatch(&state, verb, tokens, n, payload, sizeof(payload), errcode, errbuf, sizeof(errbuf));
    if (rc) CHECK(!payload[0]);
    if (rc < 0) CHECK(errcode[0] && errbuf[0]);
    return rc;
}

static void reject(const char *verb, const char *args, const char *code) {
    int before = launches;
    CHECK(call(verb, args) == -1 && strcmp(errcode, code) == 0);
    CHECK(launches == before && !pending);
}

#define FWD_ARGS "32769 32770 32771 32772 32773 32774 32775 bf16 bf16 2 1 32 0 0.25 0.5"
#define BWD_ARGS "32769 32770 32771 32772 32773 32774 32775 32776 32777 32778 32779 32780 bf16 2 1 32 0 1 2 3 4 5 6"
#define BMM_ARGS "32781 32782 32772 32783 bf16 bf16 0 3 0 0 1 1"

static _Alignas(16) uint8_t data[16][384];

static void attention_matrix(void) {
    char args[256];
    for (int fp8 = 0; fp8 < 2; ++fp8) {
        RtDtype dt = fp8 ? DT_U8 : DT_BF16;
        const char *fmt = fp8 ? "e4m3" : "bf16";
        slot(1, dt, 192, data[1]);
        slot(2, dt, 64, data[2]);
        slot(3, dt, 64, data[3]);
        slot(8, dt, 192, data[8]);
        fmt_expected = fp8;
        for (int mode = 0; mode < 4; ++mode) {
            mode_expected = mode;
            phase_expected = FWD;
            snprintf(args, sizeof(args), "32769 32770 32771 32772 32773 32774 32775 %s bf16 2 1 32 %d 0.25 0.5", fmt, mode);
            int before = launches;
            CHECK(call("JBA_ATTN_FWD", args) == 1 && launches == before + 1 && !pending);
            phase_expected = mode < 2 ? DELTA : DQ;
            const char *saved = mode < 2 ? "32774 32775 32776 32777" : "0 0 32776 0";
            snprintf(args, sizeof(args), "32769 32770 32771 32772 32773 %s 32778 32779 32780 %s 2 1 32 %d 1 2 3 4 5 6", saved, fmt, mode);
            before = launches;
            CHECK(call("JBA_ATTN_BWD", args) == 1 && launches == before + (mode < 2 ? 3 : 2) && !pending);
        }
    }
    slot(1, DT_BF16, 192, data[1]);
    slot(2, DT_BF16, 64, data[2]);
    slot(3, DT_BF16, 64, data[3]);
    slot(8, DT_BF16, 192, data[8]);
    fmt_expected = 0;
}

int main(void) {
    CHECK(call("FLASH_ATTN_VARLEN_FWD", "") == 0); /* belongs to the other engine */
    reject("JBA_ATTN_FWD", "0", "ERR_PARSE");
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_UNSUPPORTED");
    setup_driver();
    current = (CUcontext)(void *)&other_context;
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_CUDA");
    current = state.cu.ctx;
    state.cu.is_capturing = true;
    reject("JBA_ATTN_BWD", BWD_ARGS, "ERR_INVALID_ARG");
    state.cu.is_capturing = false;
    state.dlpack_stream_active = true;
    reject("JBA_DENSE_BMM", BMM_ARGS, "ERR_INVALID_ARG");
    state.dlpack_stream_active = false;
    CHECK(!drains && !loads && !allocs);
    slot(4, DT_I32, 3, off_q);
    slot(5, DT_I32, 3, off_k);
    slot(6, DT_BF16, 192, data[6]);
    slot(7, DT_F32, 6, data[7]);
    slot(9, DT_F32, 6, data[9]);
    slot(10, DT_BF16, 192, data[10]);
    slot(11, DT_BF16, 64, data[11]);
    slot(12, DT_BF16, 64, data[12]);
    attention_matrix();
    CHECK(loads == 1 && allocs == 1);

    const int32_t bad[][3] = {{-1, 1, 3}, {1, 1, 3}, {0, -1, 3}, {0, 3, 2}, {0, 1, 4}, {0, 1, 2}};
    for (size_t i = 0; i < sizeof(bad) / sizeof(*bad); ++i) {
        memcpy(off_q, bad[i], sizeof(off_q));
        reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_INVALID_ARG");
    }
    off_q[0] = 0; off_q[1] = 1; off_q[2] = 3;
    off_k[2] = 1;
    reject("JBA_ATTN_BWD", BWD_ARGS, "ERR_INVALID_ARG");
    off_k[2] = 2;
    state.slots[1].gen++;
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_STALE_HANDLE");
    state.slots[1].gen--;
    state.slots[1].is_external = true;
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_INVALID_ARG");
    state.slots[1].is_external = false;
    reject("JBA_ATTN_FWD", "32769 32770 32771 32772 32773 32774 32775 e4m3 bf16 2 1 32 0 1 1", "ERR_DTYPE");
    reject("JBA_ATTN_FWD", "32769 32770 32771 32772 32773 32774 32775 bf16 bf16 2 1 32 4 1 1", "ERR_INVALID_ARG");
    reject("JBA_ATTN_FWD", "32769 32770 32771 32772 32773 32774 32775 bf16 bf16 3 2 32 0 1 1", "ERR_INVALID_ARG");
    reject("JBA_ATTN_FWD", "32769 32770 32771 32772 32773 32774 32775 bf16 bf16 2 1 32 0 1e400 1", "ERR_INVALID_ARG");
    reject("JBA_ATTN_FWD", "32769 32770 32771 32772 32773 32769 32775 bf16 bf16 2 1 32 0 1 1", "ERR_INVALID_ARG");
    slot(12, DT_BF16, 64, data[11] + 2);
    reject("JBA_ATTN_BWD", BWD_ARGS, "ERR_INVALID_ARG");
    slot(12, DT_BF16, 64, data[12]);
    --state.slots[6].alloc_bytes;
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_INVALID_ARG");
    ++state.slots[6].alloc_bytes;
    slot(7, DT_F32, 5, data[7]);
    reject("JBA_ATTN_FWD", FWD_ARGS, "ERR_INVALID_ARG");
    slot(7, DT_F32, 6, data[7]);

    mode_expected = 0;
    phase_expected = FWD;
    change_source = true;
    CHECK(call("JBA_ATTN_FWD", FWD_ARGS) == 1 && off_q[1] == -100);
    change_source = false;
    off_q[1] = 1;
    phase_expected = DELTA;
    fail_launch = launches + 2; /* delta enqueued, dQ launch fails */
    CHECK(call("JBA_ATTN_BWD", BWD_ARGS) == -1 && launches == fail_launch && !pending);
    CHECK(strcmp(errcode, "ERR_CUDA") == 0);
    fail_launch = 0;

    slot(13, DT_BF16, 0, data[13]);
    slot(14, DT_BF16, 0, data[14]);
    slot(15, DT_BF16, 9, data[15]);
    phase_expected = BMM;
    bmm_n = 3;
    CHECK(call("JBA_DENSE_BMM", BMM_ARGS) == 1 && !pending); /* K=0, odd N */
    reject("JBA_DENSE_BMM", "32781 32782 32772 32783 bf16 bf16 0 3 1 1 1 1", "ERR_DTYPE");
    reject("JBA_DENSE_BMM", "32781 32782 32772 32783 bf16 bf16 1 3 0 0 1 1", "ERR_INVALID_ARG");
    slot(13, DT_U8, 6, data[13]);
    slot(14, DT_U8, 12, data[14]);
    slot(15, DT_U8, 9, data[15]);
    const char *fp8_bmm = "32781 32782 32772 32783 e4m3 e4m3 2 3 0 0 1 1";
    reject("JBA_DENSE_BMM", fp8_bmm, "ERR_UNSUPPORTED");
    rt_jba_shutdown(&state);
    CHECK(!state.jba_state && frees == allocs && loads == unloads);
    sm_minor = 9;
    fmt_expected = 1;
    bmm_k = 2;
    CHECK(call("JBA_DENSE_BMM", fp8_bmm) == 1 && !pending);
    CHECK(loads == 3);
    slot(1, DT_U8, 192, data[1]);
    slot(2, DT_U8, 64, data[2]);
    slot(6, DT_U8, 192, data[6]);
    phase_expected = FWD;
    CHECK(call("JBA_ATTN_FWD", "32769 32770 32770 32772 32773 32774 0 e4m3 e4m3 2 1 32 0 0.25 0.5") == 1);
    CHECK(loads == 3 && !pending); /* reuse the module; grow scratch for distinct Q/K offsets */
    fail_sync = true;
    int frees_before_poison = frees;
    int unloads_before_poison = unloads;
    reject("JBA_DENSE_BMM", fp8_bmm, "ERR_SESSION_POISONED");
    CHECK(state.poisoned);
    rt_jba_shutdown(&state);
    rt_jba_shutdown(&state);
    CHECK(!state.jba_state && frees == frees_before_poison && unloads == unloads_before_poison);
    /* Release the mock-allocated device backing intentionally left unfreed on poisoned teardown. */
    if (last_alloc) {
        free((void *)(uintptr_t)last_alloc);
        last_alloc = 0;
    }
    puts("PASS: handle-based Tensor Core jagged RPC dispatch, bounds and lifecycle (mock CUDA)");
    return 0;
}
