/* White-box CUDA launch regression using ext/ml/mock_libcuda.c (no GPU).
 * Build from repo root:
 *   cc -std=c11 -shared -fPIC ext/ml/mock_libcuda.c -o "$TMPDIR/libcuda-bh6.so" -lm
 *   cc -std=c11 -O2 -Werror -Iext/ml tests/ml/m12_bh6_cuda_flash_xform_test.c \
 *      -o "$TMPDIR/bh6" -ldl -lm -pthread
 *   "$TMPDIR/bh6" "$TMPDIR/libcuda-bh6.so"
 *   "$TMPDIR/bh6" --gpu  # run numerical witnesses on an SM80+ device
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

/* An earlier successful node must not replay after a direct single-op error. */
static void captured_initial_failure(RtState *st, const char *cmd) {
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    CHECK(dispatch(st, cmd) == 1);
    fail_on = launches + 1;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0);
    CHECK(st->cu.is_capturing && !st->poisoned);
    fail_on = 0;
    int id = rt_cgraph_end(st, code, message, sizeof(message));
    CHECK(id == -1 && !st->cu.is_capturing && !st->poisoned);
    if (id > 0) CHECK(rt_cgraph_discard(st, rt_cgraph_lookup_slot(st, id)));
}

static void single_capture_cases(RtState *st, const uint64_t *h) {
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_FWD %llu %llu 2 2 1 0 1 0 0", H(0), H(1));
    captured_initial_failure(st, cmd);
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_ZERO %llu 4", H(1));
    CUresult (*saved)(CUdeviceptr, unsigned int, size_t, CUstream) = st->cu.cuMemsetD32Async;
    st->cu.cuMemsetD32Async = fail_memset;
    CHECK(dispatch(st, cmd) == -1 && strcmp(code, "ERR_CUDA") == 0);
    st->cu.cuMemsetD32Async = saved;
    int id = rt_cgraph_end(st, code, message, sizeof(message));
    CHECK(id == -1 && !st->cu.is_capturing && !st->poisoned);
    if (id > 0) CHECK(rt_cgraph_discard(st, rt_cgraph_lookup_slot(st, id)));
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
    captured_initial_failure(st, cmd);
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
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 1 1 1 1 1 32 1 0",
             (unsigned long long)a, (unsigned long long)b, (unsigned long long)c,
             (unsigned long long)d, (unsigned long long)delta);
    captured_initial_failure(st, cmd);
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

/* Model two lanes of the online-softmax reduction with the actual PTX max
 * opcode. A NaN with no finite score in its lane used to look like an empty
 * lane, discarding even the NaN denominator in the empty-state merge. */
static bool entry_has(const char *ptx, const char *name, const char *op, const char *operand) {
    char signature[112];
    int n = snprintf(signature, sizeof(signature), ".entry %s(", name);
    if (n < 0 || (size_t)n >= sizeof(signature)) return false;
    const char *begin = strstr(ptx, signature);
    if (!begin) return false;
    const char *end = strstr(begin + strlen(signature), ".entry ");
    size_t n_op = strlen(op);
    for (const char *hit = strstr(begin, op); hit && (!end || hit < end);
         hit = strstr(hit + n_op, op)) {
        if (!operand) return true;
        const char *arg = strstr(hit + n_op, operand);
        const char *line_end = strchr(hit, '\n');
        if (arg && (!line_end || arg < line_end)) return true;
    }
    return false;
}

static void ptx_oracles(void) {
    const char *xf[] = {"alien_xf_softmax_fwd", "alien_xf_xent_fwd_bwd"};
    for (size_t i = 0; i < sizeof(xf) / sizeof(xf[0]); ++i) {
        bool propagates = entry_has(RT_CUDA_XFORM_PTX, xf[i], "max.NaN.f32", NULL);
        /* For logits [NaN, 1] and target 1, NaN must reach both merged statistics. */
        float m0 = propagates ? NAN : -INFINITY;
        float m1 = 1.0f;
        float m = propagates ? NAN : fmaxf(m0, m1);
        float s = (m0 == -INFINITY ? 0.0f : NAN * expf(m0 - m)) + expf(m1 - m);
        CHECK(isnan(m + logf(s) - 1.0f));
        CHECK(isnan(expf(1.0f - m) / s));
    }
    /* Weight zero has two meanings. The exceptional contraction skips a
     * structural -0, but must not confuse it with a valid exp underflow. */
    const char *kinds[] = {"fwd", "decode"};
    const char *types[] = {"f32", "bf16"};
    const int dims[] = {32, 64, 128};
    for (size_t k = 0; k < sizeof(kinds) / sizeof(kinds[0]); ++k) {
        for (size_t t = 0; t < sizeof(types) / sizeof(types[0]); ++t) {
            for (size_t d = 0; d < sizeof(dims) / sizeof(dims[0]); ++d) {
                char name[96];
                snprintf(name, sizeof(name), "flash_%s_%s_d%d", kinds[k], types[t], dims[d]);
                float p = entry_has(RT_CUDA_FLASH_PTX, name, "0f80000000", NULL) ? -0.0f : 0.0f;
                CHECK(entry_has(RT_CUDA_FLASH_PTX, name, "max.NaN.f32", NULL));
                CHECK((signbit(p) ? 2.0f : fmaf(p, NAN, 2.0f)) == 2.0f);
                CHECK((signbit(p) ? 3.0f : fmaf(p, INFINITY, 3.0f)) == 3.0f);
            }
        }
    }
    const char *grad[] = {"dq", "dkv"};
    for (size_t g = 0; g < sizeof(grad) / sizeof(grad[0]); ++g) {
        for (size_t t = 0; t < sizeof(types) / sizeof(types[0]); ++t) {
            for (size_t d = 0; d < sizeof(dims) / sizeof(dims[0]); ++d) {
                char name[96];
                snprintf(name, sizeof(name), "s3_flash_%s_%s_%d", grad[g], types[t], dims[d]);
                CHECK(entry_has(RT_CUDA_FLASH_PTX, name, "0f80000000", NULL));
                CHECK(entry_has(RT_CUDA_FLASH_PTX, name, "add.rn.f32", NULL));
                CHECK(!entry_has(RT_CUDA_FLASH_PTX, name, "fma.rn.f32", ", 0f00000000;"));
            }
        }
    }
    CHECK(isnan(fmaf(0.0f, NAN, 0.0f)));
    /* Fusing the two operations would round a negative underflow to the
     * excluded -0 sentinel. An independently rounded add must yield +0. */
    volatile float rounded = -0x1p-149f * 0.125f;
    CHECK(signbit(rounded) && !signbit(rounded + 0.0f));
}

/* BF16 witnesses use values whose high half is exactly representable. */
static void put_floats(RtState *st, uint64_t h, const float *x, size_t n) {
    RtSlot *s = rt_lookup_handle(st, h);
    uint16_t bf[256];
    if (s->dtype == DT_BF16) {
        if (n > sizeof(bf) / sizeof(bf[0])) { CHECK(false); return; }
        for (size_t i = 0; i < n; ++i) {
            uint32_t bits;
            memcpy(&bits, &x[i], sizeof(bits));
            bf[i] = (uint16_t)(bits >> 16);
        }
    }
    CHECK(st->cu.cuMemcpyHtoD_v2(s->dev_ptr, s->dtype == DT_BF16 ? (void *)bf : (const void *)x,
                                  n * rt_dtype_size(s->dtype)) == CUDA_SUCCESS);
}

static void read_floats(RtState *st, uint64_t h, float *x, size_t n) {
    RtSlot *s = rt_lookup_handle(st, h);
    uint16_t bf[256] = {0};
    if (s->dtype == DT_BF16 && n > sizeof(bf) / sizeof(bf[0])) { CHECK(false); return; }
    CHECK(st->cu.cuStreamSynchronize(st->cu.stream) == CUDA_SUCCESS);
    CHECK(st->cu.cuMemcpyDtoH_v2(s->dtype == DT_BF16 ? (void *)bf : (void *)x, s->dev_ptr,
                                  n * rt_dtype_size(s->dtype)) == CUDA_SUCCESS);
    if (s->dtype == DT_BF16) {
        for (size_t i = 0; i < n; ++i) {
            uint32_t bits = (uint32_t)bf[i] << 16;
            memcpy(&x[i], &bits, sizeof(bits));
        }
    }
}

static void live_xform(RtState *st) {
    enum { width = 257 };
    uint64_t h[] = {allocate(st, DT_F32, width), allocate(st, DT_F32, width),
                    allocate(st, DT_F32, 1), allocate(st, DT_I32, 1)};
    float logits[width], out[width], loss = 0.0f;
    int32_t target = 1;
    CHECK(st->cu.cuMemcpyHtoD_v2(rt_lookup_handle(st, h[3])->dev_ptr, &target, sizeof(target)) == CUDA_SUCCESS);
    for (int i = 0; i < width; ++i) logits[i] = -INFINITY;
    logits[0] = NAN;
    logits[1] = 1.0f;
    put_floats(st, h[0], logits, width);
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "XFORM_SOFTMAX_FWD %llu %llu 1 %d 1 0 1 0 0", H(0), H(1), width);
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[1], out, width);
    CHECK(isnan(out[0]) && isnan(out[1]));
    snprintf(cmd, sizeof(cmd), "XFORM_XENT_FWD_BWD %llu %llu %llu %llu 1 %d -100 1", H(0), H(3), H(2), H(1), width);
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[2], &loss, 1);
    read_floats(st, h[1], out, width);
    CHECK(isnan(loss) && isnan(out[0]) && isnan(out[1]) && isnan(out[width - 1]));
    for (size_t i = 0; i < sizeof(h) / sizeof(h[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

/* An excluded XForm attention row must contribute nothing, even with nonfinite V/dO. */
static void live_xform_attention(RtState *st) {
    uint64_t h[11];
    for (int i = 0; i < 10; ++i) h[i] = allocate(st, DT_F32,
                                                (i == 5 || i == 6) ? 1 : (i == 1 || i == 2) ? 64 : 32);
    h[10] = allocate(st, DT_I32, 1);
    float q[32], k[32], other[32], out[32], lse = 0.0f;
    for (int i = 0; i < 32; ++i) {
        q[i] = 0x1p70f;
        k[i] = -0x1p70f;
        other[i] = INFINITY;
    }
    put_floats(st, h[0], q, 32);
    put_floats(st, h[1], k, 32);
    put_floats(st, h[2], other, 32);
    put_floats(st, h[4], other, 32);
    char cmd[384];
    snprintf(cmd, sizeof(cmd), "XFORM_POS_SET %llu 0", H(10));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_DECODE_ATTN %llu %llu %llu %llu %llu 1 1 1 1 32 1 1",
             H(0), H(1), H(2), H(3), H(10));
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[3], out, 32);
    for (int i = 0; i < 32; ++i) CHECK(out[i] == 0.0f);
    snprintf(cmd, sizeof(cmd), "XFORM_ATTN_FWD %llu %llu %llu %llu %llu 1 1 1 32 1 0",
             H(0), H(1), H(2), H(3), H(5));
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[3], out, 32);
    read_floats(st, h[5], &lse, 1);
    CHECK(lse == -INFINITY);
    for (int i = 0; i < 32; ++i) CHECK(out[i] == 0.0f);
    snprintf(cmd, sizeof(cmd), "XFORM_ATTN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 1 1 32 1 0",
             H(0), H(1), H(2), H(3), H(4), H(5), H(6), H(7), H(8), H(9));
    CHECK(dispatch(st, cmd) == 1);
    for (int i = 7; i < 10; ++i) {
        read_floats(st, h[i], out, 32);
        for (int j = 0; j < 32; ++j) CHECK(out[j] == 0.0f);
    }
    float keys[64] = {0}, vals[64];
    for (int i = 0; i < 32; ++i) {
        keys[i] = k[i];
        vals[i] = INFINITY;
        vals[i + 32] = 2.0f;
    }
    put_floats(st, h[1], keys, 64);
    put_floats(st, h[2], vals, 64);
    snprintf(cmd, sizeof(cmd), "XFORM_POS_SET %llu 1", H(10));
    CHECK(dispatch(st, cmd) == 1);
    snprintf(cmd, sizeof(cmd), "XFORM_DECODE_ATTN %llu %llu %llu %llu %llu 1 1 1 1 32 2 1",
             H(0), H(1), H(2), H(3), H(10));
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[3], out, 32);
    for (int i = 0; i < 32; ++i) CHECK(out[i] == 2.0f);
    /* A finite score of -1024 underflows, but must not masquerade as exclusion. */
    memset(keys, 0, sizeof(keys));
    keys[0] = -0x1p-60f;
    put_floats(st, h[1], keys, 64);
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[3], out, 32);
    for (int i = 0; i < 32; ++i) CHECK(isnan(out[i]));
    for (int i = 0; i < 11; ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

static void live_flash(RtState *st, RtDtype dtype, int d) {
    uint64_t h[RT_FLASH_NSLOTS];
    for (int i = 0; i < RT_FLASH_NSLOTS; ++i) {
        bool tape = i == RT_FLASH_LSE || i == RT_FLASH_DELTA || i == RT_FLASH_NORM;
        int n = i == RT_FLASH_NORM ? 4 : (tape ? 2 : 2 * d);
        h[i] = allocate(st, tape || i >= RT_FLASH_DQ ? DT_F32 : dtype, n);
    }
    float q[256], k[256], v[256], dout[256], out[256], norm[4], lse[2];
    char fwd[384], bwd[384], decode[384];
    snprintf(fwd, sizeof(fwd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu %llu 1 1 1 2 2 %d 1 1",
             H(RT_FLASH_Q), H(RT_FLASH_K), H(RT_FLASH_V), H(RT_FLASH_O), H(RT_FLASH_LSE), H(RT_FLASH_NORM), d);
    snprintf(bwd, sizeof(bwd), "FLASH_ATTN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 1 1 2 2 %d 1 1",
             H(RT_FLASH_Q), H(RT_FLASH_K), H(RT_FLASH_V), H(RT_FLASH_O), H(RT_FLASH_DO), H(RT_FLASH_NORM),
             H(RT_FLASH_DELTA), H(RT_FLASH_DQ), H(RT_FLASH_DK), H(RT_FLASH_DV), d);

    for (int i = 0; i < 2 * d; ++i) {
        q[i] = 1.0f;
        k[i] = i < d ? 0.0f : (i == d ? NAN : INFINITY);
        v[i] = i < d ? 2.0f : (i == d ? INFINITY : NAN);
        dout[i] = 1.0f;
    }
    put_floats(st, h[RT_FLASH_Q], q, 2 * d);
    put_floats(st, h[RT_FLASH_K], k, 2 * d);
    put_floats(st, h[RT_FLASH_V], v, 2 * d);
    put_floats(st, h[RT_FLASH_DO], dout, 2 * d);
    CHECK(dispatch(st, fwd) == 1);
    read_floats(st, h[RT_FLASH_O], out, 2 * d);
    read_floats(st, h[RT_FLASH_LSE], lse, 2);
    CHECK(lse[0] == 0.0f && isnan(lse[1]));
    for (int i = 0; i < d; ++i) CHECK(out[i] == 2.0f && isnan(out[d + i]));
    CHECK(dispatch(st, bwd) == 1);
    read_floats(st, h[RT_FLASH_DQ], out, 2 * d);
    for (int i = 0; i < d; ++i) CHECK(out[i] == 0.0f);

    /* Unmasked V remains observable, even at an underflowed probability. */
    for (int i = d; i < 2 * d; ++i) k[i] = -100.0f;
    put_floats(st, h[RT_FLASH_K], k, 2 * d);
    CHECK(dispatch(st, fwd) == 1);
    read_floats(st, h[RT_FLASH_O], out, 2 * d);
    for (int i = 0; i < d; ++i) CHECK(out[i] == 2.0f && isnan(out[d + i]));

    /* In the transposed gradient, key 1 must exclude nonfinite Q/dO of row 0. */
    for (int i = 0; i < 2 * d; ++i) {
        q[i] = i < d ? NAN : 1.0f;
        k[i] = 0.0f;
        v[i] = i < d ? 2.0f : 4.0f;
        dout[i] = i < d ? INFINITY : 1.0f;
    }
    put_floats(st, h[RT_FLASH_Q], q, 2 * d);
    put_floats(st, h[RT_FLASH_K], k, 2 * d);
    put_floats(st, h[RT_FLASH_V], v, 2 * d);
    put_floats(st, h[RT_FLASH_DO], dout, 2 * d);
    CHECK(dispatch(st, fwd) == 1);
    CHECK(dispatch(st, bwd) == 1);
    read_floats(st, h[RT_FLASH_DK], out, 2 * d);
    for (int i = d; i < 2 * d; ++i) CHECK(fabsf(out[i] - d * 0.5f) < 0.01f);
    read_floats(st, h[RT_FLASH_DV], out, 2 * d);
    for (int i = d; i < 2 * d; ++i) CHECK(fabsf(out[i] - 0.5f) < 0.001f);

    /* Finite, exactly representable Q/K overflow to -Inf scores in both
     * Tensor Core and decode reductions. The empty row ignores nonfinite V. */
    for (int i = 0; i < 2 * d; ++i) {
        q[i] = 0x1p70f; k[i] = -0x1p70f;
        v[i] = i < d ? INFINITY : NAN;
    }
    put_floats(st, h[RT_FLASH_Q], q, 2 * d);
    put_floats(st, h[RT_FLASH_K], k, 2 * d);
    put_floats(st, h[RT_FLASH_V], v, 2 * d);
    CHECK(dispatch(st, fwd) == 1);
    read_floats(st, h[RT_FLASH_O], out, 2 * d);
    read_floats(st, h[RT_FLASH_LSE], lse, 2);
    read_floats(st, h[RT_FLASH_NORM], norm, 4);
    CHECK(lse[0] == -INFINITY && lse[1] == -INFINITY);
    CHECK(norm[0] == -INFINITY && norm[1] == 0.0f && norm[2] == -INFINITY && norm[3] == 0.0f);
    for (int i = 0; i < 2 * d; ++i) CHECK(out[i] == 0.0f);
    CHECK(dispatch(st, bwd) == 1);
    for (int idx = RT_FLASH_DQ; idx <= RT_FLASH_DV; ++idx) {
        read_floats(st, h[idx], out, 2 * d);
        for (int i = 0; i < 2 * d; ++i) CHECK(out[i] == 0.0f);
    }

    /* Decode requires exact-sized slots and omits the training tape. */
    uint64_t q1 = allocate(st, dtype, d), o1 = allocate(st, dtype, d), lse1 = allocate(st, DT_F32, 1);
    put_floats(st, q1, q, d);
    snprintf(decode, sizeof(decode), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 1 1 1 1 2 %d 1 1",
             (unsigned long long)q1, H(RT_FLASH_K), H(RT_FLASH_V), (unsigned long long)o1, (unsigned long long)lse1, d);
    CHECK(dispatch(st, decode) == 1);
    read_floats(st, o1, out, d);
    read_floats(st, lse1, lse, 1);
    CHECK(lse[0] == -INFINITY);
    for (int i = 0; i < d; ++i) CHECK(out[i] == 0.0f);
    rt_free_slot_idx(st, rt_handle_slot(q1));
    rt_free_slot_idx(st, rt_handle_slot(o1));
    rt_free_slot_idx(st, rt_handle_slot(lse1));
    for (int i = 0; i < RT_FLASH_NSLOTS; ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

/* Exercise an interior finite tile followed by a causal tile with infinities.
 * Previously masked V became NaN even in rows before its causal position. */
static void live_flash_interior(RtState *st) {
    enum { seq = 64, d = 32, elems = seq * d };
    uint64_t h[] = {allocate(st, DT_F32, elems), allocate(st, DT_F32, elems),
                    allocate(st, DT_F32, elems), allocate(st, DT_F32, seq)};
    float values[elems] = {0};
    put_floats(st, h[0], values, elems); /* Q and K share the same zero-score matrix. */
    for (int i = 0; i < elems; ++i) values[i] = 2.0f;
    values[d * 40] = INFINITY;
    values[d * 40 + 1] = -INFINITY;
    values[d * 40 + 2] = NAN;
    put_floats(st, h[1], values, elems);
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "FLASH_ATTN_FWD %llu %llu %llu %llu %llu 0 1 1 1 %d %d %d 1 1",
             H(0), H(0), H(1), H(2), H(3), seq, seq, d);
    CHECK(dispatch(st, cmd) == 1);
    read_floats(st, h[2], values, elems);
    for (int i = 0; i < elems; i += d) {
        int ordinary = 0;
        if (i / d >= 40) {
            CHECK(values[i] == INFINITY && values[i + 1] == -INFINITY && isnan(values[i + 2]));
            ordinary = 3;
        }
        for (int j = ordinary; j < d; ++j) CHECK(fabsf(values[i + j] - 2.0f) < 1e-6f);
    }
    for (size_t i = 0; i < sizeof(h) / sizeof(h[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

/* DIST_ALLTOALLV_QUANT must honor dist_reject_capture during CUDA Graph capture. */
static void qcomms_capture_case(RtState *st, const uint64_t *h) {
    int64_t ss[1] = {16}, rs[1] = {16};
    uint64_t out_h = 0, wire_b = 0;
    CHECK(rt_cgraph_begin(st, code, message, sizeof(message)));
    code[0] = message[0] = '\0';
    CHECK(!rt_dist_all_to_all_v_quant(st, 99, 1, h[0], RT_DIST_Q_BF16, 4, 1, ss, rs,
                                      &out_h, &wire_b, code, message, sizeof(message)));
    CHECK(strcmp(code, "ERR_CAPTURE") == 0 && strstr(message, "CUDA Graph capture") != NULL);
    CHECK(out_h == 0 && wire_b == 0 && !st->poisoned);
    CHECK(rt_cgraph_abort_capture(st));
}
#undef H

/* Counts accepted launches without entering the mock driver (the fixtures below use fake CUfunction handles). */
static CUresult guard_launch_count(CUfunction f, unsigned gx, unsigned gy, unsigned gz, unsigned bx, unsigned by,
                                   unsigned bz, unsigned smem, CUstream s, void **p, void **e) {
    (void)f; (void)gx; (void)gy; (void)gz; (void)bx; (void)by; (void)bz; (void)smem; (void)s; (void)p; (void)e;
    ++launches;
    return CUDA_SUCCESS;
}

/* Multimodal FA2 scale/alignment validation (VLM_FLASH_FWD_D80, FX_ATTN_TOK) and L3 spec record bounds. */
static void multimodal_and_spec_guard_cases(RtState *st) {
    char line[512], *toks[32], *save = NULL, pay[64];
    int n = 0;
    uint64_t q = allocate(st, DT_BF16, 1 * 2 * 16 * 128), k = allocate(st, DT_BF16, 1 * 2 * 16 * 128);
    uint64_t v = allocate(st, DT_BF16, 1 * 2 * 16 * 128), o = allocate(st, DT_BF16, 1 * 2 * 16 * 256);
    uint64_t lse = allocate(st, DT_F32, 1 * 2 * 16);
    bool saved_mock = st->cu.is_mock;
    CUfunction saved_vlm_fn = st->cu.vlm_flash_d80_fn;
    void *saved_flux = st->cu.flux;
    struct RtCublasLt *saved_lt = st->cublaslt;
    st->cu.is_mock = false;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    st->cu.vlm_flash_d80_fn = (CUfunction)(uintptr_t)0x1234;
    RtFlxState fx;
    memset(&fx, 0, sizeof(fx));
    fx.mod = (CUmodule)(uintptr_t)0x1;
    fx.attn_fn_bm128 = (CUfunction)(uintptr_t)0x5678;
    fx.attn_fn_bm64 = (CUfunction)(uintptr_t)0x5679;
    fx.fn[RT_FLX_SOFTMAX] = (CUfunction)(uintptr_t)0x9abc;
    st->cu.flux = &fx;
    struct RtCublasLt dummy_lt;
    memset(&dummy_lt, 0, sizeof(dummy_lt));
    st->cublaslt = &dummy_lt;
    CUresult (*saved_launch)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream,
                             void **, void **) = st->cu.cuLaunchKernel;
    st->cu.cuLaunchKernel = guard_launch_count;

    const char *bad_vlm[] = {"0.0", "-0.1118", "3.0e38", " 0.1118", "nan", "inf"};
    for (size_t i = 0; i < sizeof(bad_vlm) / sizeof(bad_vlm[0]); ++i) {
        unsigned prev = launches;
        n = 0;
        snprintf(line, sizeof(line), "REQ 1 VLM_FLASH_FWD_D80 %llu %llu %llu %llu %llu 0 1 2 2 16 16 PLACEHOLDER 0",
                 (unsigned long long)q, (unsigned long long)k, (unsigned long long)v,
                 (unsigned long long)o, (unsigned long long)lse);
        for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save)) toks[n++] = p;
        toks[14] = (char *)bad_vlm[i];
        code[0] = message[0] = pay[0] = '\0';
        CHECK(rt_cuda_vlm_try_dispatch(st, toks[2], toks, n, pay, sizeof(pay), code, message, sizeof(message)) == -1);
        CHECK(strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
    }
    const char *bad_fx[] = {"0.0", "-0.0884", "1e39", "3.0e38", "1e-46", "nan", "inf"};
    for (size_t i = 0; i < sizeof(bad_fx) / sizeof(bad_fx[0]); ++i) {
        unsigned prev = launches;
        n = 0;
        snprintf(line, sizeof(line), "REQ 1 FX_ATTN_TOK %llu %llu %llu %llu 256 2 16 %s",
                 (unsigned long long)q, (unsigned long long)k, (unsigned long long)v,
                 (unsigned long long)o, bad_fx[i]);
        for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save)) toks[n++] = p;
        code[0] = message[0] = pay[0] = '\0';
        CHECK(rt_cuda_flux_try_dispatch(st, toks[2], toks, n, pay, sizeof(pay), code, message, sizeof(message)) == -1);
        CHECK(strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
    }
    /* FX_SOFTMAX mirrors the FX_ATTN_TOK fp32 scale * log2(e) guard: bad scales reject, positive finite scale launches. */
    {
        uint64_t sm_s = allocate(st, DT_F32, 4 * 8), sm_p = allocate(st, DT_BF16, 4 * 8);
        for (size_t i = 0; i < sizeof(bad_fx) / sizeof(bad_fx[0]); ++i) {
            unsigned prev = launches;
            n = 0;
            snprintf(line, sizeof(line), "REQ 1 FX_SOFTMAX %llu %llu 4 8 %s",
                     (unsigned long long)sm_s, (unsigned long long)sm_p, bad_fx[i]);
            for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save)) toks[n++] = p;
            code[0] = message[0] = pay[0] = '\0';
            CHECK(rt_cuda_flux_try_dispatch(st, toks[2], toks, n, pay, sizeof(pay), code, message, sizeof(message)) == -1);
            CHECK(strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        {
            unsigned prev = launches;
            n = 0;
            snprintf(line, sizeof(line), "REQ 1 FX_SOFTMAX %llu %llu 4 8 0.125",
                     (unsigned long long)sm_s, (unsigned long long)sm_p);
            for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save)) toks[n++] = p;
            code[0] = message[0] = pay[0] = '\0';
            CHECK(rt_cuda_flux_try_dispatch(st, toks[2], toks, n, pay, sizeof(pay), code, message, sizeof(message)) == 1);
            CHECK(launches == prev + 1);
        }
        rt_free_slot_idx(st, rt_handle_slot(sm_s));
        rt_free_slot_idx(st, rt_handle_slot(sm_p));
    }
    /* lse and norm are written with 4-byte f32 stores: +2 B bases fail closed, +4 B bases launch. */
    {
        uint64_t nrm = allocate(st, DT_F32, 2 * 1 * 2 * 16);
        struct { uint64_t h; unsigned delta; bool ok; } al[] = {{lse, 2, false}, {nrm, 2, false}, {lse, 4, true}, {nrm, 4, true}};
        for (size_t i = 0; i < sizeof(al) / sizeof(al[0]); ++i) {
            RtSlot *s = rt_lookup_handle(st, al[i].h);
            CUdeviceptr keep = s->dev_ptr;
            unsigned prev = launches;
            s->dev_ptr += al[i].delta;
            n = 0;
            snprintf(line, sizeof(line), "REQ 1 VLM_FLASH_FWD_D80 %llu %llu %llu %llu %llu %llu 1 2 2 16 16 0.1118 0",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)lse, (unsigned long long)nrm);
            for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save)) toks[n++] = p;
            code[0] = message[0] = pay[0] = '\0';
            int rc = rt_cuda_vlm_try_dispatch(st, toks[2], toks, n, pay, sizeof(pay), code, message, sizeof(message));
            CHECK(al[i].ok ? (rc == 1 && launches == prev + 1) : (rc == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev));
            s->dev_ptr = keep;
        }
        rt_free_slot_idx(st, rt_handle_slot(nrm));
    }
    /* The real post-download record guard: 2^31 (== 2147483647.0f), fractions, p > capacity - R, tokens >= vocab. */
    {
        int cap = 128, R = 5, vocab = 128256;
        float good[6] = {(float)(cap - R), 0.0f, 1.0f, 2.0f, (float)(vocab - 1), 7.0f};
        CHECK(rt_l3t_spec_record_ok(good, R, cap, vocab));
        float bad_p[] = {2147483648.0f, -1.0f, 1.5f, (float)(cap - R + 1), NAN, INFINITY};
        for (size_t i = 0; i < sizeof(bad_p) / sizeof(bad_p[0]); ++i) {
            float rec[6] = {bad_p[i], 0.0f, 1.0f, 2.0f, 3.0f, 4.0f};
            CHECK(!rt_l3t_spec_record_ok(rec, R, cap, vocab));
        }
        float bad_t[] = {(float)vocab, 2147483648.0f, 0.5f, -1.0f, NAN};
        for (size_t i = 0; i < sizeof(bad_t) / sizeof(bad_t[0]); ++i) {
            float rec[6] = {0.0f, 0.0f, 1.0f, bad_t[i], 3.0f, 4.0f};
            CHECK(!rt_l3t_spec_record_ok(rec, R, cap, vocab));
        }
    }

    st->cu.cuLaunchKernel = saved_launch;
    st->cu.is_mock = saved_mock;
    st->cu.vlm_flash_d80_fn = saved_vlm_fn;
    st->cu.flux = saved_flux;
    st->cublaslt = saved_lt;
    rt_free_slot_idx(st, rt_handle_slot(q));
    rt_free_slot_idx(st, rt_handle_slot(k));
    rt_free_slot_idx(st, rt_handle_slot(v));
    rt_free_slot_idx(st, rt_handle_slot(o));
    rt_free_slot_idx(st, rt_handle_slot(lse));
}

static int dispatch_aux(RtState *st, const char *command, char *pay, size_t psz) {
    char line[512], *toks[32], *save = NULL;
    int n = 0;
    snprintf(line, sizeof(line), "REQ 1 %s", command);
    for (char *p = strtok_r(line, " ", &save); p && n < 32; p = strtok_r(NULL, " ", &save))
        toks[n++] = p;
    code[0] = message[0] = '\0';
    if (pay && psz) pay[0] = '\0';
    if (strncmp(toks[2], "FLASH_", 6) == 0)
        return rt_cuda_flash_try_dispatch(st, toks[2], toks, n, code, message, sizeof(message));
    if (strncmp(toks[2], "MXFP4_", 6) == 0)
        return rt_cuda_mxfp4_try_dispatch(st, toks[2], toks, n, pay, psz, code, message, sizeof(message));
    if (strncmp(toks[2], "NVFP4_", 6) == 0 || strncmp(toks[2], "G4_", 3) == 0)
        return rt_cuda_nvfp4_try_dispatch(st, toks[2], toks, n, pay, psz, code, message, sizeof(message));
    return rt_cuda_8gpu_scale_try_dispatch(st, toks[2], toks, n, pay, psz, code, message, sizeof(message));
}

static CUresult mock_dev_attr_sm80(int *val, int attr, CUdevice dev) {
    (void)dev;
    if (attr == 75) { *val = 8; return CUDA_SUCCESS; }
    *val = 0;
    return CUDA_SUCCESS;
}

static void wave19_r2_audit_cases(RtState *st) {
    char cmd[512], pay[128];
    bool saved_mock = st->cu.is_mock;
    char saved_arch[sizeof(st->sm_arch)];
    memcpy(saved_arch, st->sm_arch, sizeof(saved_arch));
    CUresult (*saved_attr)(int *, int, CUdevice) = st->cu.cuDeviceGetAttribute;
    CUresult (*saved_launch)(CUfunction, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, CUstream,
                             void **, void **) = st->cu.cuLaunchKernel;
    st->cu.is_mock = false;
    snprintf(st->sm_arch, sizeof(st->sm_arch), "sm_80");
    st->cu.cuDeviceGetAttribute = mock_dev_attr_sm80;
    st->cu.cuLaunchKernel = guard_launch_count;

    /* 1. FlashAttention bwd_v2 / accum / alignment / byte-range overlap guards. */
    {
        int64_t rows = 1 * 4 * 256, nq = rows * 128, nkv = 1 * 2 * 256 * 128;
        uint64_t q = allocate(st, DT_BF16, nq), k = allocate(st, DT_BF16, nkv), v = allocate(st, DT_BF16, nkv);
        uint64_t o = allocate(st, DT_BF16, nq), o2 = allocate(st, DT_BF16, nq), g = allocate(st, DT_BF16, nq);
        uint64_t nrm = allocate(st, DT_F32, 2 * rows), dl = allocate(st, DT_F32, rows);
        uint64_t dq = allocate(st, DT_F32, nq), dk = allocate(st, DT_F32, nkv), dv = allocate(st, DT_F32, nkv);
        /* Initialize delta in BHSD layout, then verify cross-layout/shape/O/dO accum all reject. */
        snprintf(cmd, sizeof(cmd),
                 "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0",
                 (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                 (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                 (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
        CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1);
        /* Matching BHSD accum succeeds. */
        snprintf(cmd, sizeof(cmd),
                 "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 accum",
                 (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                 (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                 (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
        CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1);
        /* Cross-layout BHSD -> bshd_accum must fail closed! */
        {
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 bshd_accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        /* Re-init delta in BSHD layout: matching bshd_accum succeeds, cross-layout BHSD accum fails closed! */
        {
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 bshd",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1);
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 bshd_accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1);
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            /* Restore BHSD delta for the remaining shape/O/failure checks below. */
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1);
        }
        /* Same total rows (2*2*256 == 1*4*256) with different (B, Hq) must fail closed! */
        {
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 2 2 1 256 256 128 0.0883883476 0 accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        /* Different O buffer with same delta slot must fail closed! */
        {
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o2,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        /* Misaligned q (+2 B) and dk (+4 B) must fail closed before launching bwd_v2 / prep! */
        {
            RtSlot *sq = rt_lookup_handle(st, q);
            CUdeviceptr keep = sq->dev_ptr;
            unsigned prev = launches;
            sq->dev_ptr += 2;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sq->dev_ptr = keep;
        }
        /* Distinct slots with overlapping dev_ptr ranges must fail closed! */
        {
            RtSlot *sdk = rt_lookup_handle(st, dk), *sdv = rt_lookup_handle(st, dv);
            CUdeviceptr keep = sdv->dev_ptr;
            unsigned prev = launches;
            sdv->dev_ptr = sdk->dev_ptr + 16;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sdv->dev_ptr = keep;
        }
        /* Failed non-accum backward must clear flash_delta_ready so subsequent accum rejects! */
        {
            st->cu.cuLaunchKernel = launch_probe;
            fail_on = launches + 1;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1);
            fail_on = 0;
            st->poisoned = false;
            st->cu.cuLaunchKernel = guard_launch_count;
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "FLASH_ATTN_TRAIN_BWD %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 256 256 128 0.0883883476 0 accum",
                     (unsigned long long)q, (unsigned long long)k, (unsigned long long)v, (unsigned long long)o,
                     (unsigned long long)g, (unsigned long long)nrm, (unsigned long long)dl,
                     (unsigned long long)dq, (unsigned long long)dk, (unsigned long long)dv);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        uint64_t fhs[] = {q, k, v, o, o2, g, nrm, dl, dq, dk, dv};
        for (size_t i = 0; i < sizeof(fhs) / sizeof(fhs[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(fhs[i]));
    }

    /* 2. 8-GPU scale partial overlap & alignment guards (SCALE8_ADD_INPLACE / RING_ATTN_*). */
    {
        uint64_t a = allocate(st, DT_F32, 64), b = allocate(st, DT_F32, 64);
        uint64_t la = allocate(st, DT_F32, 16), lb = allocate(st, DT_F32, 16), ob = allocate(st, DT_BF16, 64);
        uint64_t nrm = allocate(st, DT_F32, 32);
        RtSlot *sa = rt_lookup_handle(st, a), *sb = rt_lookup_handle(st, b);
        RtSlot *sla = rt_lookup_handle(st, la), *snrm = rt_lookup_handle(st, nrm);
        /* Partial byte-range overlap on SCALE8_ADD_INPLACE must fail closed! */
        {
            CUdeviceptr keep = sb->dev_ptr;
            unsigned prev = launches;
            sb->dev_ptr = sa->dev_ptr + 16;
            snprintf(cmd, sizeof(cmd), "SCALE8_ADD_INPLACE %llu %llu 16",
                     (unsigned long long)a, (unsigned long long)b);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sb->dev_ptr = keep;
        }
        /* Misaligned F32 pointer (+2 B) on SCALE8_ADD_INPLACE must fail closed! */
        {
            CUdeviceptr keep = sb->dev_ptr;
            unsigned prev = launches;
            sb->dev_ptr += 2;
            snprintf(cmd, sizeof(cmd), "SCALE8_ADD_INPLACE %llu %llu 16",
                     (unsigned long long)a, (unsigned long long)b);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sb->dev_ptr = keep;
        }
        /* Distinct-slot dev_ptr overlap on RING_ATTN_MERGE must fail closed! */
        {
            RtSlot *sob = rt_lookup_handle(st, ob);
            CUdeviceptr keep = sob->dev_ptr;
            unsigned prev = launches;
            sob->dev_ptr = sa->dev_ptr + 8;
            snprintf(cmd, sizeof(cmd), "RING_ATTN_MERGE %llu %llu %llu %llu 16 4",
                     (unsigned long long)a, (unsigned long long)la, (unsigned long long)ob, (unsigned long long)lb);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sob->dev_ptr = keep;
        }
        /* Misaligned norm (+4 B, non-8B aligned for st.global.v2.f32) on RING_ATTN_LSE_TO_NORM must fail closed! */
        {
            CUdeviceptr keep = snrm->dev_ptr;
            unsigned prev = launches;
            snrm->dev_ptr += 4;
            snprintf(cmd, sizeof(cmd), "RING_ATTN_LSE_TO_NORM %llu %llu 16 1",
                     (unsigned long long)la, (unsigned long long)nrm);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            snrm->dev_ptr = keep;
        }
        /* Distinct-slot dev_ptr overlap on RING_ATTN_LSE_TO_NORM must fail closed! */
        {
            CUdeviceptr keep = snrm->dev_ptr;
            unsigned prev = launches;
            snrm->dev_ptr = sla->dev_ptr + 8;
            snprintf(cmd, sizeof(cmd), "RING_ATTN_LSE_TO_NORM %llu %llu 16 1",
                     (unsigned long long)la, (unsigned long long)nrm);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            snrm->dev_ptr = keep;
        }
        /* Misaligned (+2 B) and distinct-slot overlap on RING_ATTN_SLICE_SEQ must fail closed! */
        {
            CUdeviceptr keep = sb->dev_ptr;
            unsigned prev = launches;
            sb->dev_ptr += 2;
            snprintf(cmd, sizeof(cmd), "RING_ATTN_SLICE_SEQ %llu %llu 1 4 4 0 0 4 4",
                     (unsigned long long)a, (unsigned long long)b);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sb->dev_ptr = sa->dev_ptr + 16;
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sb->dev_ptr = keep;
        }
        uint64_t shs[] = {a, b, la, lb, ob, nrm};
        for (size_t i = 0; i < sizeof(shs) / sizeof(shs[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(shs[i]));
    }

    /* 3. MXFP4 D=64 sink decode 4B alignment, add_rmsnorm h/w overlap, and route logits alignment guards. */
    {
        uint64_t q = allocate(st, DT_BF16, 64), kc = allocate(st, DT_BF16, 4 * 64), vc = allocate(st, DT_BF16, 4 * 64);
        uint64_t sk = allocate(st, DT_BF16, 1), sl = allocate(st, DT_I32, 1), out = allocate(st, DT_BF16, 64);
        /* D=64 fast path uses u32 loads/stores: +2 B q or out must fail closed; +4 B succeeds. */
        {
            RtSlot *sq = rt_lookup_handle(st, q), *so = rt_lookup_handle(st, out);
            CUdeviceptr kq = sq->dev_ptr, ko = so->dev_ptr;
            unsigned prev = launches;
            sq->dev_ptr += 2;
            snprintf(cmd, sizeof(cmd), "MXFP4_SINK_ATTN_DECODE %llu %llu %llu %llu %llu %llu 0 0 1 4 1 1 64 0 1",
                     (unsigned long long)q, (unsigned long long)kc, (unsigned long long)vc,
                     (unsigned long long)sk, (unsigned long long)sl, (unsigned long long)out);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sq->dev_ptr = kq;
            so->dev_ptr += 2;
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            so->dev_ptr = ko + 4;
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1 && launches == prev + 1);
            so->dev_ptr = ko;
        }
        /* MXFP4_ADD_RMSNORM with delta != 0 and h overlapping w must fail closed! */
        {
            uint64_t h = allocate(st, DT_BF16, 64), dlt = allocate(st, DT_BF16, 64);
            uint64_t w = allocate(st, DT_BF16, 64), y = allocate(st, DT_BF16, 64);
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd), "MXFP4_ADD_RMSNORM %llu %llu %llu %llu 1 64 1e-5",
                     (unsigned long long)h, (unsigned long long)dlt, (unsigned long long)h, (unsigned long long)y);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            snprintf(cmd, sizeof(cmd), "MXFP4_ADD_RMSNORM %llu %llu %llu %llu 1 64 1e-5",
                     (unsigned long long)h, (unsigned long long)dlt, (unsigned long long)w, (unsigned long long)y);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == 1 && launches == prev + 1);
            uint64_t rhs[] = {h, dlt, w, y};
            for (size_t i = 0; i < 4; ++i) rt_free_slot_idx(st, rt_handle_slot(rhs[i]));
        }
        /* MXFP4_MOE_ROUTE_GROUP with +2 B misaligned F32 logits must fail closed! */
        {
            uint64_t lg = allocate(st, DT_F32, 4), tke = allocate(st, DT_I32, 2), tkw = allocate(st, DT_F32, 2);
            uint64_t tids = allocate(st, DT_I32, 2), sids = allocate(st, DT_I32, 2), wts = allocate(st, DT_F32, 2);
            uint64_t texp = allocate(st, DT_I32, 2), tst = allocate(st, DT_I32, 2), tcnt = allocate(st, DT_I32, 2);
            uint64_t nt = allocate(st, DT_I32, 1);
            RtSlot *slg = rt_lookup_handle(st, lg);
            CUdeviceptr keep = slg->dev_ptr;
            unsigned prev = launches;
            slg->dev_ptr += 2;
            snprintf(cmd, sizeof(cmd), "MXFP4_MOE_ROUTE_GROUP %llu %llu %llu %llu %llu %llu %llu %llu %llu %llu 1 4 2 4",
                     (unsigned long long)lg, (unsigned long long)tke, (unsigned long long)tkw,
                     (unsigned long long)tids, (unsigned long long)sids, (unsigned long long)wts,
                     (unsigned long long)texp, (unsigned long long)tst, (unsigned long long)tcnt,
                     (unsigned long long)nt);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            slg->dev_ptr = keep;
            uint64_t mhs[] = {lg, tke, tkw, tids, sids, wts, texp, tst, tcnt, nt};
            for (size_t i = 0; i < 10; ++i) rt_free_slot_idx(st, rt_handle_slot(mhs[i]));
        }
        uint64_t dhs[] = {q, kc, vc, sk, sl, out};
        for (size_t i = 0; i < 6; ++i) rt_free_slot_idx(st, rt_handle_slot(dhs[i]));
    }

    /* 4. NVFP4 / Gemma-4 float narrowing, alignment, and overlap guards. */
    {
        uint64_t qkv = allocate(st, DT_BF16, 768), qo = allocate(st, DT_BF16, 256);
        uint64_t qn = allocate(st, DT_BF16, 256), kn = allocate(st, DT_BF16, 256);
        uint64_t ct = allocate(st, DT_BF16, 4 * 256), st_t = allocate(st, DT_BF16, 4 * 256);
        uint64_t kc = allocate(st, DT_BF16, 4 * 256), vc = allocate(st, DT_BF16, 4 * 256);
        uint64_t ao = allocate(st, DT_BF16, 256), pb = allocate(st, DT_I32, 1);
        /* eps = 1e-100 underflows to 0.0f -> must reject! */
        {
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd),
                     "G4_QK_NORM_ROPE_KV %llu %llu %llu %llu %llu %llu %llu %llu 0 1 1 1 1 256 0 256 512 768 4 0 1e-100",
                     (unsigned long long)qkv, (unsigned long long)qo, (unsigned long long)qn, (unsigned long long)kn,
                     (unsigned long long)ct, (unsigned long long)st_t, (unsigned long long)kc, (unsigned long long)vc);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        /* +1 B misaligned cos_tab must reject! */
        {
            RtSlot *sct = rt_lookup_handle(st, ct);
            CUdeviceptr keep = sct->dev_ptr;
            unsigned prev = launches;
            sct->dev_ptr += 1;
            snprintf(cmd, sizeof(cmd),
                     "G4_QK_NORM_ROPE_KV %llu %llu %llu %llu %llu %llu %llu %llu 0 1 1 1 1 256 0 256 512 768 4 0 1e-6",
                     (unsigned long long)qkv, (unsigned long long)qo, (unsigned long long)qn, (unsigned long long)kn,
                     (unsigned long long)ct, (unsigned long long)st_t, (unsigned long long)kc, (unsigned long long)vc);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            sct->dev_ptr = keep;
        }
        /* scale = 1e300 overflows to +inf in float on G4_ATTN_PREFILL and G4_ATTN_DECODE -> must reject! */
        {
            unsigned prev = launches;
            snprintf(cmd, sizeof(cmd), "G4_ATTN_PREFILL %llu %llu %llu %llu 1 1 1 1 256 4 0 0 1e300",
                     (unsigned long long)qo, (unsigned long long)kc, (unsigned long long)vc, (unsigned long long)ao);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            snprintf(cmd, sizeof(cmd), "G4_ATTN_DECODE %llu %llu %llu %llu 0 0 %llu 1 1 1 256 4 0 0 1 1e300",
                     (unsigned long long)qo, (unsigned long long)kc, (unsigned long long)vc,
                     (unsigned long long)pb, (unsigned long long)ao);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
        }
        /* Odd H=7 G4_EMBED_SCALE with +1 B misaligned emb must reject! */
        {
            uint64_t emb = allocate(st, DT_BF16, 14), out = allocate(st, DT_BF16, 7);
            RtSlot *se = rt_lookup_handle(st, emb);
            CUdeviceptr keep = se->dev_ptr;
            unsigned prev = launches;
            se->dev_ptr += 1;
            snprintf(cmd, sizeof(cmd), "G4_EMBED_SCALE %llu %llu %llu 1 7 1.0",
                     (unsigned long long)pb, (unsigned long long)emb, (unsigned long long)out);
            CHECK(dispatch_aux(st, cmd, pay, sizeof(pay)) == -1 && strcmp(code, "ERR_INVALID_ARG") == 0 && launches == prev);
            se->dev_ptr = keep;
            rt_free_slot_idx(st, rt_handle_slot(emb));
            rt_free_slot_idx(st, rt_handle_slot(out));
        }
        /* rt_nvfp4_overlap must return true for a == b even when nbytes/alloc_bytes are 0. */
        {
            RtSlot z;
            memset(&z, 0, sizeof(z));
            z.dtype = DT_BF16;
            z.numel = 8;
            z.dev_ptr = 0x1000;
            CHECK(rt_nvfp4_overlap(&z, &z));
        }
        uint64_t ghs[] = {qkv, qo, qn, kn, ct, st_t, kc, vc, ao, pb};
        for (size_t i = 0; i < 10; ++i) rt_free_slot_idx(st, rt_handle_slot(ghs[i]));
    }

    rt_cuda_mxfp4_shutdown(st);
    rt_scale8_shutdown(st);
    st->cu.cuLaunchKernel = saved_launch;
    st->cu.cuDeviceGetAttribute = saved_attr;
    memcpy(st->sm_arch, saved_arch, sizeof(saved_arch));
    st->cu.is_mock = saved_mock;
}

static void mock_cases(RtState *st) {
    ptx_oracles();
    launch_saved = st->cu.cuLaunchKernel;
    st->cu.cuLaunchKernel = launch_probe;
    uint64_t h[] = {allocate(st, DT_F32, 16), allocate(st, DT_F32, 16), allocate(st, DT_F32, 16),
                    allocate(st, DT_F32, 16), allocate(st, DT_I32, 4)};
    xform_cases(st, h);
    xform_more_aliases(st, h);
    flash_cases(st);
    partial_cases(st, h);
    single_capture_cases(st, h);
    gemm_restore_case(st, h);
    qcomms_capture_case(st, h);
    multimodal_and_spec_guard_cases(st);
    wave19_r2_audit_cases(st);
    for (unsigned i = 0; i < sizeof(h) / sizeof(h[0]); ++i) rt_free_slot_idx(st, rt_handle_slot(h[i]));
}

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    bool live = strcmp(argv[1], "--gpu") == 0;
    if (!live && (setenv("ALIEN_ML_ALLOW_MOCK", "1", 1) != 0 ||
                  setenv("ALIEN_ML_CUDA_LIB", argv[1], 1) != 0)) return 2;
    RtState *st = calloc(1, sizeof(*st));
    if (!st || !rt_cuda_init(st, true, 0, message, sizeof(message))) {
        fprintf(stderr, "CUDA init: %s\n", message);
        free(st);
        return 2;
    }
    if (live) {
        CHECK(!st->cu.is_mock);
        live_xform(st);
        live_xform_attention(st);
        live_flash_interior(st);
        for (int d = 32; d <= 128; d *= 2) {
            live_flash(st, DT_F32, d);
            live_flash(st, DT_BF16, d);
        }
    } else {
        mock_cases(st);
    }
    CHECK(st->active_handles == 0 && st->active_bytes == 0);
    rt_cuda_shutdown(st);
    free(st);
    if (!failures) printf("PASS: FlashAttention/XForm %s; active_handles=0\n", live ? "live numerics" : "mock and PTX oracles");
    return failures != 0;
}
