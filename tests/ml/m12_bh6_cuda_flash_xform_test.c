/* White-box CUDA launch regression using ext/ml/mock_libcuda.c (no GPU).
 * Build from repo root:
 *   cc -std=c11 -shared -fPIC ext/ml/mock_libcuda.c -o "$TMPDIR/libcuda-bh6.so" -lm
 *   cc -std=c11 -O2 -Werror -Iext/ml tests/ml/m12_bh6_cuda_flash_xform_test.c \
 *      -o "$TMPDIR/bh6" -ldl -lm -pthread
 *   "$TMPDIR/bh6" "$TMPDIR/libcuda-bh6.so"
 */
#define main bh6_daemon_main
#include "alien_ml_rt.c"
#undef main

static int failures;
static unsigned launches, fail_on;
static char code[64], message[256];
static CUresult (*launch_saved)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned,
                                unsigned, unsigned, CUstream, void **, void **);

#define CHECK(expr) do { if (!(expr)) { \
    fprintf(stderr, "FAIL line %d: %s (%s: %s)\n", __LINE__, #expr, code, message); ++failures; \
} } while (0)

/* Preserve real mock behavior, but allow one precise failure after prior work is queued. */
static CUresult launch_probe(CUfunction f, unsigned gx, unsigned gy, unsigned gz,
                             unsigned bx, unsigned by, unsigned bz, unsigned smem,
                             CUstream stream, void **params, void **extra) {
    if (++launches == fail_on) return (CUresult)1;
    CHECK(gx > 0 && gx <= INT_MAX && gy > 0 && gy <= 65535 && gz == 1);
    CHECK(bx * by * bz <= 1024);
    return launch_saved(f, gx, gy, gz, bx, by, bz, smem, stream, params, extra);
}

static int dispatch(RtState *st, const char *command) {
    char line[512], *toks[32], *save = NULL;
    int n = 0;
    snprintf(line, sizeof(line), "REQ 1 %s", command);
    for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save))
        toks[n++] = p;
    code[0] = message[0] = '\0';
    if (strncmp(toks[2], "FLASH_", 6) == 0)
        return rt_cuda_flash_try_dispatch(st, toks[2], toks, n, code, message, sizeof(message));
    return rt_cuda_xform_try_dispatch(st, toks[2], toks, n, NULL, 0, code, message, sizeof(message));
}

static uint64_t allocate(RtState *st, RtDtype dt, int64_t n) {
    uint64_t h = 0;
    if (rt_alloc_slot(st, dt, n, &h, message, sizeof(message)) < 0) {
        fprintf(stderr, "alloc: %s\n", message);
        exit(2);
    }
    return h;
}

/* Failed validation must happen before any launch, and never poison the session. */
static void reject(RtState *st, const char *want, const char *command) {
    unsigned prev = launches;
    CHECK(dispatch(st, command) == -1 && strcmp(code, want) == 0);
    CHECK(launches == prev && !st->poisoned);
}

#define H(n) (unsigned long long)h[n]
static void xform_cases(RtState *st, const uint64_t *h) {
    char cmd[384];
    RtSlot *slot = rt_lookup_handle(st, h[0]);
    float marker = 123.0f, got = 0.0f;
    CHECK(st->cu.cuMemcpyHtoD_v2(slot->dev_ptr, &marker, sizeof(marker)) == CUDA_SUCCESS);
    snprintf(cmd, sizeof(cmd), "XFORM_XENT_FWD_BWD %llu %llu %llu 0 2 2 -100 1", H(0), H(4), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    CHECK(st->cu.cuMemcpyDtoH_v2(&got, slot->dev_ptr, sizeof(got)) == CUDA_SUCCESS && got == marker);
    snprintf(cmd, sizeof(cmd), "XFORM_XENT_FWD_BWD %llu %llu %llu+8 %llu 2 2 -100 1", H(0), H(4), H(0), H(0));
    CHECK(dispatch(st, cmd) == 1); /* in-place gradients, disjoint loss subview */

    snprintf(cmd, sizeof(cmd), "XFORM_RMSNORM_BWD %llu %llu %llu %llu 0 %llu 0 %llu 2 2 0",
             H(1), H(2), H(0), H(3), H(1), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    CHECK(st->cu.cuMemcpyDtoH_v2(&got, slot->dev_ptr, sizeof(got)) == CUDA_SUCCESS && got == marker);
    snprintf(cmd, sizeof(cmd), "XFORM_RMSNORM_BWD %llu %llu %llu %llu 0 %llu 0 %llu+8 2 2 0",
             H(1), H(2), H(0), H(3), H(1), H(0));
    CHECK(dispatch(st, cmd) == 1);

    snprintf(cmd, sizeof(cmd), "XFORM_ACT_BWD %llu %llu %llu %llu %llu 2 2 1 0",
             H(2), H(0), H(1), H(1), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    CHECK(st->cu.cuMemcpyDtoH_v2(&got, slot->dev_ptr, sizeof(got)) == CUDA_SUCCESS && got == marker);
    snprintf(cmd, sizeof(cmd), "XFORM_ACT_BWD %llu %llu %llu %llu %llu+8 2 2 1 0",
             H(2), H(0), H(1), H(1), H(0));
    CHECK(dispatch(st, cmd) == 1);

    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_FWD %llu %llu+1 2 2 1 0 1 0 0", H(0), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_FWD %llu %llu 2 2 1 0 1 0 0", H(0), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_BWD %llu %llu %llu+1 2 2 1", H(1), H(0), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_BWD %llu %llu %llu 2 2 1", H(1), H(0), H(0));
    CHECK(dispatch(st, cmd) == 1);

    snprintf(cmd, sizeof(cmd), "XFORM_SWIGLU_BWD %llu %llu+2 %llu %llu %llu+1 2 2 4 4",
             H(0), H(0), H(1), H(0), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_SWIGLU_BWD %llu %llu+2 %llu %llu %llu+2 2 2 4 4",
             H(0), H(0), H(1), H(0), H(0));
    CHECK(dispatch(st, cmd) == 1); /* disjoint interleaved views of a fused buffer */

    snprintf(cmd, sizeof(cmd), "XFORM_DECODE_ATTN %llu %llu %llu %llu 0 1 2 1 1 3 4 1",
             H(0), H(1), H(2), H(2));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_DECODE_ATTN %llu %llu %llu %llu 0 1 2 1 1 3 4 1",
             H(0), H(1), H(2), H(0));
    CHECK(dispatch(st, cmd) == 1); /* each block consumes its own query before writing */
    snprintf(cmd, sizeof(cmd), "XFORM_DECODE_ATTN %llu %llu %llu %llu 0 1 1 1 1 3 4 1",
             H(4), H(1), H(2), H(0));
    reject(st, "ERR_DTYPE", cmd);

    snprintf(cmd, sizeof(cmd), "XFORM_ROPE_FWD %llu %llu+4 0 %llu %llu+4 0 0 0 1 1 1 2 0 0 4 0 4 0 0",
             H(0), H(0), H(2), H(2));
    CHECK(dispatch(st, cmd) == 1); /* a one-row strided view does not touch a second row */

    for (unsigned i = 0; i < 128; ++i) {
        /* Small, deterministic shape/offset sweep without allocating according to bad inputs. */
        snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_FWD %llu+%u %llu %u %u 1 0 1 0 0",
                 H(0), 16u + i % 7u, H(1), 1u + i % 11u, 1u + i % 13u);
        reject(st, "ERR_INVALID_ARG", cmd);
    }
}

/* Exercise writable forward verbs and optimizer state, including packed disjoint views. */
static void xform_more_aliases(RtState *st, const uint64_t *h) {
    char cmd[384];
    snprintf(cmd, sizeof(cmd), "XFORM_RMSNORM_FWD %llu %llu %llu+1 0 2 4 1e-5", H(0), H(1), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_RMSNORM_FWD %llu %llu %llu 0 2 4 1e-5", H(0), H(1), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_RESIDUAL_RMSNORM_FWD %llu %llu 0 %llu %llu %llu 0 2 4 1e-5",
             H(0), H(1), H(2), H(2), H(3));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_LAYERNORM_FWD %llu 0 0 %llu 0 %llu %llu 2 4 1e-5",
             H(0), H(1), H(2), H(2));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_BIAS_ACT %llu %llu 0 %llu 2 4 1", H(0), H(1), H(1));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_GELU_FWD %llu %llu %llu+1 2 4 0", H(0), H(1), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_GELU_FWD %llu %llu %llu 2 4 0", H(0), H(1), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_CAST %llu %llu+1 8", H(0), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_CAST %llu %llu+8 8", H(0), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_GRAD_SUMSQ %llu 8 %llu", H(0), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_GRAD_SUMSQ %llu 8 %llu+8", H(0), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_ADAMW %llu %llu %llu+1 %llu 0 8 %llu 0.1 0.9 0.99 1e-8 0 0",
             H(0), H(1), H(0), H(2), H(3));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_ADAMW %llu %llu %llu %llu 0 8 %llu 0.1 0.9 0.99 1e-8 0 0",
             H(0), H(1), H(3), H(2), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_ADAMW %llu %llu %llu %llu 0 8 %llu+8 0.1 0.9 0.99 1e-8 0 0",
             H(0), H(1), H(3), H(2), H(0));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_ARGMAX %llu %llu 2 2 2 %llu 0", H(0), H(4), H(4));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_ARGMAX %llu %llu 2 2 2 0 0", H(0), H(4));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_GEMM %llu %llu %llu 1 2 2 2 0 0 -1 -1 -1 -1 -1 -1 1 0",
             H(0), H(1), H(0));
    reject(st, "ERR_INVALID_ARG", cmd);
}

/* One nonzero product per depth chunk avoids any assumption about the
 * Tensor Core's internal product-reduction order. Chunk 0 is 65536*65536;
 * chunk 1 uses Q=4096.25 and K=1023.84375, with exact TF32 splits. */
static float flash_witness_score(bool qlo_first) {
    float c = 4294967296.0f;
    if (qlo_first) {
        c = fmaf(0.25f, 1024.0f, c);
        c = fmaf(4096.0f, -0.15625f, c);
    } else {
        c = fmaf(4096.0f, -0.15625f, c);
        c = fmaf(0.25f, 1024.0f, c);
    }
    return fmaf(4096.0f, 1024.0f, c);
}

/* Pull A/B operand tuples from the first score MMA triplet. The last MMA
 * multiplies hi*hi, so its operands identify which term each prior MMA adds. */
static void flash_tf32_order(const char *name, bool key_owner) {
    char entry[96];
    snprintf(entry, sizeof(entry), ".entry %s(", name);
    const char *p = strstr(RT_CUDA_FLASH_PTX, entry);
    const char *next = p ? strstr(p + strlen(entry), ".entry ") : NULL;
    const char *ops[3][2], *ends[3][2];
    for (int i = 0; i < 3; ++i) {
        p = p ? strstr(p, "mma.sync.aligned.m16n8k8.row.col.f32.tf32.tf32.f32") : NULL;
        if (!p || (next && p >= next)) { CHECK(false); return; }
        p = strchr(p, '}'); /* skip the destination tuple */
        for (int j = 0; j < 2; ++j) {
            p = p ? strchr(p + 1, '{') : NULL;
            if (!p || !(ends[i][j] = strchr(p + 1, '}'))) { CHECK(false); return; }
            ops[i][j] = p;
            p = ends[i][j];
        }
    }
    bool first_a_hi = false;
    for (int term = 0; term < 2; ++term) {
        for (int operand = 0; operand < 2; ++operand) {
            size_t n = (size_t)(ends[term][operand] - ops[term][operand]);
            bool hi = n == (size_t)(ends[2][operand] - ops[2][operand]) &&
                      memcmp(ops[term][operand], ops[2][operand], n) == 0;
            if (term == 0 && operand == 0) first_a_hi = hi;
            if (hi != ((term != operand) != key_owner)) {
                fprintf(stderr, "TF32 score term order mismatch: %s\n", name);
                ++failures;
            }
        }
    }
    /* For a single key, P and dV must be 1. The old dKV order adds
     * 512 to the logit difference and overflows the exponential instead. */
    CHECK(flash_witness_score(false) - flash_witness_score(true) == 512.0f);
    CHECK(expf(flash_witness_score(first_a_hi == key_owner) - flash_witness_score(true)) == 1.0f);
}

static void flash_cases(RtState *st) {
    const unsigned dims[] = {32, 64, 128};
    char entry[64];
    for (unsigned i = 0; i < sizeof(dims) / sizeof(dims[0]); ++i) {
        snprintf(entry, sizeof(entry), "flash_fwd_f32_d%u", dims[i]);
        flash_tf32_order(entry, false);
        snprintf(entry, sizeof(entry), "s3_flash_dq_f32_%u", dims[i]);
        flash_tf32_order(entry, false);
        snprintf(entry, sizeof(entry), "s3_flash_dkv_f32_%u", dims[i]);
        flash_tf32_order(entry, true);
    }
    uint64_t h[] = {allocate(st, DT_F32, 32), allocate(st, DT_F32, 32),
                    allocate(st, DT_F32, 1)};
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 1 1 1 1 1 32 1 1",
             H(0), H(0), H(0), H(1), H(2));
    reject(st, "ERR_UNSUPPORTED", cmd);
    /* Mock the driver's function registrations/launches, not the kernel arithmetic. */
    st->cu.is_mock = false;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    reject(st, "ERR_INVALID_ARG", "FLASH_ATTN_PREPARE");
    CHECK(rt_cgraph_abort_capture(st));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 65536 1 1 1 1 32 1 1",
             H(0), H(0), H(0), H(1), H(2));
    reject(st, "ERR_INVALID_ARG", cmd);
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 1 1 1 1 1 32 1 1",
             H(0), H(0), H(0), H(0), H(2));
    reject(st, "ERR_INVALID_ARG", cmd);
    for (unsigned i = 0; i < sizeof(h) / sizeof(h[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
    reject(st, "ERR_STALE_HANDLE", cmd);
}

/* Outside capture a successful memset or first kernel cannot be rolled back. */
static void partial_case(RtState *st, const char *cmd, unsigned failing_launch) {
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    fail_on = launches + failing_launch;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0 && !st->poisoned);
    int id = rt_cgraph_end(st, code, message, sizeof(message));
    CHECK(id == -1 && !st->poisoned && !st->cu.is_capturing);
    if (id > 0) { /* Let baseline failures proceed without leaving a mock graph live. */
        st->poisoned = false;
        CHECK(rt_cgraph_discard(st, rt_cgraph_lookup_slot(st, id)));
    }
    fail_on = launches + failing_launch;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0 && st->poisoned);
    st->poisoned = false; /* harness-only: allow cleanup after injected driver failure */
    fail_on = 0;
}

/* Driver rejection before recording any writes should leave eager state usable. */
static void initial_failure(RtState *st, const char *cmd) {
    fail_on = launches + 1;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0 && !st->poisoned);
    fail_on = 0;
}

static CUresult fail_memset(CUdeviceptr dst, unsigned int word, size_t count, CUstream stream) {
    (void)dst; (void)word; (void)count; (void)stream;
    return (CUresult)1;
}

/* Exercise the eager/captured failure transitions for memset and multi-kernel verbs. */
static void partial_cases(RtState *st, const uint64_t *h) {
    char cmd[384];
    snprintf(cmd, sizeof(cmd), "XFORM_XENT_FWD_BWD %llu %llu %llu 0 2 2 -100 1", H(0), H(4), H(1));
    partial_case(st, cmd, 1);
    CUresult (*memset_saved)(CUdeviceptr, unsigned int, size_t, CUstream) = st->cu.cuMemsetD32Async;
    unsigned prev = launches;
    st->cu.cuMemsetD32Async = fail_memset;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0 && !st->poisoned && launches == prev);
    st->cu.cuMemsetD32Async = memset_saved;
    snprintf(cmd, sizeof(cmd), "XFORM_RMSNORM_BWD %llu %llu %llu %llu 0 %llu 0 %llu+8 2 2 0",
             H(1), H(2), H(0), H(3), H(1), H(0));
    partial_case(st, cmd, 1);
    cmd[strlen(cmd) - 1] = '1';
    initial_failure(st, cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_ACT_BWD %llu %llu %llu %llu %llu+8 2 2 1 0",
             H(2), H(0), H(1), H(1), H(0));
    partial_case(st, cmd, 1);
    cmd[strlen(cmd) - 1] = '1';
    initial_failure(st, cmd);
    snprintf(cmd, sizeof(cmd), "XFORM_EMBED_BWD %llu %llu %llu 2 2 2 2 0", H(0), H(4), H(1));
    partial_case(st, cmd, 1);
    cmd[strlen(cmd) - 1] = '1';
    initial_failure(st, cmd);

    uint64_t a = allocate(st, DT_F32, 32), b = allocate(st, DT_F32, 32);
    uint64_t c = allocate(st, DT_F32, 32), d = allocate(st, DT_F32, 32);
    uint64_t norm = allocate(st, DT_F32, 2), delta = allocate(st, DT_F32, 1);
    uint64_t dq = allocate(st, DT_F32, 32), dk = allocate(st, DT_F32, 32), dv = allocate(st, DT_F32, 32);
    snprintf(cmd, sizeof(cmd), "XFORM_ATTN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 1 1 32 1 0",
             (unsigned long long)a, (unsigned long long)b, (unsigned long long)c,
             (unsigned long long)d, (unsigned long long)d, H(3), (unsigned long long)delta,
             (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
    partial_case(st, cmd, 2);
    initial_failure(st, cmd);
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 1 1 1 1 32 1 0",
             (unsigned long long)a, (unsigned long long)b, (unsigned long long)c,
             (unsigned long long)d, (unsigned long long)d, (unsigned long long)norm, (unsigned long long)delta,
             (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
    partial_case(st, cmd, 2);
    partial_case(st, cmd, 3);
    initial_failure(st, cmd);
    CHECK(setenv("ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE", "1", 1) == 0);
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    CHECK(dispatch(st, cmd) == -1 && !st->poisoned);
    CHECK(rt_cgraph_end(st, code, message, sizeof(message)) == -1 && !st->poisoned);
    CHECK(unsetenv("ALIEN_ML_MOCK_CUDA_FAIL_CAPTURE_NODE") == 0);
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 1 1 1 1 32 1 0",
             (unsigned long long)a, (unsigned long long)b, (unsigned long long)c,
             (unsigned long long)d, (unsigned long long)d, (unsigned long long)norm, (unsigned long long)delta,
             (unsigned long long)a, (unsigned long long)dk, (unsigned long long)dv);
    reject(st, "ERR_INVALID_ARG", cmd);
    const uint64_t temps[] = {a, b, c, d, norm, delta, dq, dk, dv};
    for (unsigned i = 0; i < sizeof(temps) / sizeof(temps[0]); ++i)
        rt_free_slot_idx(st, rt_handle_slot(temps[i]));
}

/* Model a successful GEMM enqueue followed by failure to restore handle-wide math state. */
static cublasStatus_t math_restore_failure(cublasHandle_t handle, cublasMath_t mode) {
    (void)handle;
    return mode == CUBLAS_DEFAULT_MATH ? CUBLAS_STATUS_SUCCESS : 1;
}

static cublasStatus_t gemm_success(cublasHandle_t handle, cublasOperation_t ta, cublasOperation_t tb,
                                    int m, int n, int k, const float *alpha, const float *a, int lda,
                                    const float *b, int ldb, const float *beta, float *c, int ldc) {
    (void)handle; (void)ta; (void)tb; (void)m; (void)n; (void)k; (void)alpha; (void)a; (void)lda;
    (void)b; (void)ldb; (void)beta; (void)c; (void)ldc;
    return CUBLAS_STATUS_SUCCESS;
}

static void gemm_restore_case(RtState *st, const uint64_t *h) {
    char cmd[384];
    snprintf(cmd, sizeof(cmd), "XFORM_GEMM %llu %llu %llu 1 2 2 2 0 0 -1 -1 -1 -1 -1 -1 1 0",
             H(0), H(1), H(2));
    CublasApi saved = st->cublas;
    st->cublas.loaded = true;
    st->cublas.cublasSetMathMode = math_restore_failure;
    st->cublas.cublasSgemm_v2 = gemm_success;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0 && st->poisoned);
    st->poisoned = false;
    st->cublas = saved;
}
#undef H

int main(int argc, char **argv) {
    if (argc != 2 || setenv("ALIEN_ML_ALLOW_MOCK", "1", 1) != 0 ||
        setenv("ALIEN_ML_CUDA_LIB", argv[1], 1) != 0) return 2;
    RtState *st = calloc(1, sizeof(*st));
    if (!st || !rt_cuda_init(st, true, 0, message, sizeof(message))) {
        fprintf(stderr, "mock CUDA init: %s\n", message);
        free(st);
        return 2;
    }
    launch_saved = st->cu.cuLaunchKernel;
    st->cu.cuLaunchKernel = launch_probe;
    uint64_t h[] = {allocate(st, DT_F32, 16), allocate(st, DT_F32, 16), allocate(st, DT_F32, 16),
                    allocate(st, DT_F32, 16), allocate(st, DT_I32, 4)};
    xform_cases(st, h);
    xform_more_aliases(st, h);
    flash_cases(st);
    partial_cases(st, h);
    gemm_restore_case(st, h);
    for (unsigned i = 0; i < sizeof(h) / sizeof(h[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
    CHECK(st->active_handles == 0 && st->active_bytes == 0);
    rt_cuda_shutdown(st);
    free(st);
    if (!failures) puts("PASS: FlashAttention/XForm mock validation and rollback; active_handles=0");
    return failures != 0;
}
