/* tests/ml/cpu_fuzz_harness.c -- Adversarial CPU kernel correctness harness (W11-L6)
 *
 * Tests GEMM (f32/f64), QGEMM (q8_0), LayerNorm, Softmax (CPU_SOFTMAX_FWD),
 * GEMM_EPI, EW unary/binary, and GEMV across hostile edge shapes with:
 *   1. Guard-page OOB detection (mmap + mprotect PROT_NONE after every upload buffer)
 *   2. Pure f64 reference comparison for numerical correctness
 *   3. Multi-thread stress (1T, 2T, 4T, 8T, 16T) with f64 parity
 *   4. Zero active_handles leak check
 *   5. Deterministic output digest for cross-ISA parity checking
 *
 * Note on guard pages: guard_alloc() protects the caller-side data preparation
 * buffers that are uploaded via the FFI. The runtime's internal kernel buffers
 * (host_ptr in RtSlot) use the runtime's own allocator in rt_common.h. Adding
 * guard pages to the runtime's internal allocator would require modifying
 * rt_common.h (owned by another lane). The upload-side guard pages still catch
 * OOB reads during data preparation and any memcpy overrun in the FFI layer.
 *
 * Compile:
 *   cc -std=c11 -O2 -Wall -Wextra -Werror -I ext/ml \
 *      -DALIEN_ML_CPU_FUZZ_HARNESS tests/ml/cpu_fuzz_harness.c \
 *      -o /tmp/cpu_fuzz_harness -ldl -lm -lpthread
 *
 * Run:
 *   /tmp/cpu_fuzz_harness <path/to/libalien_ml_rt.so> [threads]
 */

#define _GNU_SOURCE

/* Detect sanitizer builds to skip the fork()+SIGSEGV guard-page self-test. */
#if defined(__SANITIZE_ADDRESS__) || defined(__SANITIZE_THREAD__)
#  define HARNESS_HAS_SANITIZER 1
#elif defined(__has_feature)
#  if __has_feature(address_sanitizer) || __has_feature(thread_sanitizer)
#    define HARNESS_HAS_SANITIZER 1
#  endif
#endif
#ifndef HARNESS_HAS_SANITIZER
#  define HARNESS_HAS_SANITIZER 0
#endif

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <dlfcn.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <signal.h>
#include <unistd.h>
#include <stdint.h>
#include <stdbool.h>
#include <pthread.h>
#include <errno.h>
#include <stdatomic.h>

/* FFI type/status codes (must match rt_ffi_api.h). */
#define FFI_OK            0
#define FFI_E_RPC       (-5)
#define FFI_F32           0
#define FFI_F64           1
#define FFI_U8            9

/* Function pointer types for the FFI API. */
typedef struct RtFfiState RtFfiState;
typedef RtFfiState *(*ffi_create_fn)(const char *, int32_t);
typedef int32_t (*ffi_destroy_fn)(RtFfiState *);
typedef int32_t (*ffi_rpc_fn)(RtFfiState *, const char *, uint64_t, char *, uint64_t, uint64_t *);
typedef int32_t (*ffi_upload_f32_fn)(RtFfiState *, const float *, int64_t, uint64_t *);
typedef int32_t (*ffi_upload_fn)(RtFfiState *, int32_t, const void *, int64_t, uint64_t *);
typedef int32_t (*ffi_download_f32_fn)(RtFfiState *, uint64_t, float *, int64_t, int64_t *);
typedef int32_t (*ffi_download_fn)(RtFfiState *, uint64_t, void *, uint64_t, uint64_t *);
typedef int32_t (*ffi_free_fn)(RtFfiState *, uint64_t);
typedef int32_t (*ffi_stats_fn)(RtFfiState *, int64_t *, int64_t *, int64_t *);
typedef const char *(*ffi_last_error_fn)(void);

static ffi_create_fn       g_create;
static ffi_destroy_fn      g_destroy;
static ffi_rpc_fn          g_rpc;
static ffi_upload_f32_fn   g_upload_f32;
static ffi_upload_fn       g_upload;
static ffi_download_f32_fn g_download_f32;
static ffi_download_fn     g_download;
static ffi_free_fn         g_free;
static ffi_stats_fn        g_stats;
static ffi_last_error_fn   g_last_error;

static int g_pass = 0, g_fail = 0, g_total = 0;
static int g_threads = 4;

/* Cross-ISA output digest: FNV-1a over all test outputs for parity checking. */
static uint64_t g_digest = 14695981039346656037ULL;

static void digest_bytes(const void *p, size_t n) {
    const uint8_t *b = p;
    for (size_t i = 0; i < n; i++) {
        g_digest ^= b[i];
        g_digest *= 1099511628211ULL;
    }
}

/* ---------------------------------------------------------------------------
 * Guard-page allocator: returns a buffer of `size` bytes whose last byte is
 * immediately before an unmapped page. Any OOB read/write triggers SIGSEGV.
 * ---------------------------------------------------------------------------*/
typedef struct {
    void *base;
    size_t map_len;
    void *user_ptr;
    size_t user_len;
} GuardBuf;

static long g_page_size;

static GuardBuf guard_alloc(size_t size) {
    GuardBuf gb = {0};
    if (g_page_size == 0) g_page_size = sysconf(_SC_PAGESIZE);
    size_t ps = (size_t)g_page_size;
    size_t data_pages = (size + ps - 1) / ps;
    if (data_pages == 0) data_pages = 1;
    size_t total = (data_pages + 1) * ps;
    void *p = mmap(NULL, total, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED) { perror("mmap"); abort(); }
    void *guard = (char *)p + data_pages * ps;
    if (mprotect(guard, ps, PROT_NONE) != 0) { perror("mprotect"); abort(); }
    gb.base = p;
    gb.map_len = total;
    gb.user_ptr = (char *)guard - size;
    gb.user_len = size;
    return gb;
}

static void guard_free(GuardBuf *gb) {
    if (gb->base) { munmap(gb->base, gb->map_len); gb->base = NULL; }
}

/* Guard-page SIGSEGV self-test: fork a child that reads 1 byte past
 * the guard boundary and verify it dies with SIGSEGV. */
#if !HARNESS_HAS_SANITIZER
static bool test_guard_page_sigsegv(void) {
    GuardBuf gb = guard_alloc(16);
    volatile char *ptr = (volatile char *)gb.user_ptr;
    ptr[15] = 'X'; /* last valid byte */
    pid_t pid = fork();
    if (pid < 0) { guard_free(&gb); return false; }
    if (pid == 0) {
        /* Child: read 1 byte past the buffer (into guard page). */
        volatile char c = ptr[16];
        (void)c;
        _exit(0); /* should not reach here */
    }
    int status = 0;
    waitpid(pid, &status, 0);
    guard_free(&gb);
    return WIFSIGNALED(status) && WTERMSIG(status) == SIGSEGV;
}
#endif

/* ---------------------------------------------------------------------------
 * Deterministic PRNG (xoshiro128+)
 * ---------------------------------------------------------------------------*/
static uint32_t s_rng[4] = {0x12345678u, 0x9abcdef0u, 0xdeadbeeful, 0xcafebabeul};

static uint32_t rng_next(void) {
    uint32_t r = s_rng[0] + s_rng[3];
    uint32_t t = s_rng[1] << 9;
    s_rng[2] ^= s_rng[0]; s_rng[3] ^= s_rng[1];
    s_rng[1] ^= s_rng[2]; s_rng[0] ^= s_rng[3];
    s_rng[2] ^= t;
    s_rng[3] = (s_rng[3] << 11) | (s_rng[3] >> 21);
    return r;
}

static float rand_f32(void) {
    return (float)((int32_t)(rng_next() & 0xFFFFu) - 32768) / 32768.0f;
}

static void fill_rand_f32(float *buf, int64_t n) {
    for (int64_t i = 0; i < n; i++) buf[i] = rand_f32();
}

/* ---------------------------------------------------------------------------
 * f64 reference implementations
 * ---------------------------------------------------------------------------*/
static void ref_gemm_f64(const double *A, const double *B, double *C,
                         int64_t M, int64_t N, int64_t K) {
    for (int64_t i = 0; i < M; i++)
        for (int64_t j = 0; j < N; j++) {
            double s = 0.0;
            for (int64_t k = 0; k < K; k++) s += A[i * K + k] * B[k * N + j];
            C[i * N + j] = s;
        }
}

static void ref_gemm_transb_f64(const double *A, const double *B, double *C,
                                int64_t M, int64_t N, int64_t K) {
    for (int64_t i = 0; i < M; i++)
        for (int64_t j = 0; j < N; j++) {
            double s = 0.0;
            for (int64_t k = 0; k < K; k++) s += A[i * K + k] * B[j * K + k];
            C[i * N + j] = s;
        }
}

static void ref_layernorm_f64(const double *x, const double *w, const double *b,
                              double *out, int64_t M, int64_t D, double eps) {
    for (int64_t r = 0; r < M; r++) {
        double mean = 0.0;
        for (int64_t j = 0; j < D; j++) mean += x[r * D + j];
        mean /= (double)D;
        double var = 0.0;
        for (int64_t j = 0; j < D; j++) { double d = x[r * D + j] - mean; var += d * d; }
        var /= (double)D;
        double inv = 1.0 / sqrt(var + eps);
        for (int64_t j = 0; j < D; j++) {
            double xh = (x[r * D + j] - mean) * inv;
            out[r * D + j] = xh * w[j] + (b ? b[j] : 0.0);
        }
    }
}

static void ref_softmax_f64(const double *x, double *out, int64_t M, int64_t D) {
    for (int64_t r = 0; r < M; r++) {
        double mx = -1e308;
        for (int64_t j = 0; j < D; j++) if (x[r * D + j] > mx) mx = x[r * D + j];
        double sum = 0.0;
        for (int64_t j = 0; j < D; j++) { out[r * D + j] = exp(x[r * D + j] - mx); sum += out[r * D + j]; }
        for (int64_t j = 0; j < D; j++) out[r * D + j] /= sum;
    }
}

/* ---------------------------------------------------------------------------
 * RPC helper
 * ---------------------------------------------------------------------------*/
static char g_rpc_buf[1 << 20];
static int g_req_id = 1;

static const char *rpc(RtFfiState *st, const char *cmd) {
    uint64_t out_len = 0;
    char full_cmd[8192];
    int n = snprintf(full_cmd, sizeof(full_cmd), "V1 %d %s", g_req_id++, cmd);
    int32_t rc = g_rpc(st, full_cmd, (uint64_t)n, g_rpc_buf, sizeof(g_rpc_buf), &out_len);
    if (rc < 0 && rc != FFI_E_RPC) {
        fprintf(stderr, "  RPC FAIL rc=%d cmd='%.60s' err='%s'\n", rc, cmd, g_last_error());
        return NULL;
    }
    g_rpc_buf[out_len < sizeof(g_rpc_buf) ? out_len : sizeof(g_rpc_buf) - 1] = '\0';
    return g_rpc_buf;
}

static uint64_t parse_ok_handle(const char *resp) {
    if (!resp) return 0;
    uint64_t h = 0;
    if (sscanf(resp, "OK %*d %lu", &h) == 1) return h;
    return 0;
}

static uint64_t upload_f32(RtFfiState *st, const float *data, int64_t n) {
    uint64_t h = 0;
    int32_t rc = g_upload_f32(st, data, n, &h);
    if (rc != 0) { fprintf(stderr, "  upload_f32 fail rc=%d err='%s'\n", rc, g_last_error()); return 0; }
    return h;
}

static uint64_t upload_raw(RtFfiState *st, int32_t dt, const void *data, int64_t n) {
    uint64_t h = 0;
    int32_t rc = g_upload(st, dt, data, n, &h);
    if (rc != 0) { fprintf(stderr, "  upload fail rc=%d err='%s'\n", rc, g_last_error()); return 0; }
    return h;
}

static bool download_f32(RtFfiState *st, uint64_t h, float *out, int64_t n) {
    int64_t got = 0;
    int32_t rc = g_download_f32(st, h, out, n, &got);
    if (rc != 0) { fprintf(stderr, "  download_f32 fail rc=%d err='%s'\n", rc, g_last_error()); return false; }
    return true;
}

static void free_h(RtFfiState *st, uint64_t h) { if (h) g_free(st, h); }

static int64_t active_handles(RtFfiState *st) {
    int64_t ah = 0; g_stats(st, &ah, NULL, NULL); return ah;
}

/* ---------------------------------------------------------------------------
 * Test framework
 * ---------------------------------------------------------------------------*/
static void check(const char *name, bool cond) {
    g_total++;
    if (cond) { g_pass++; } else { g_fail++; fprintf(stderr, "  FAIL: %s\n", name); }
}

static bool f32_close(float a, float b, float tol) {
    if (isnan(b)) return isnan(a);
    if (isinf(b)) return a == b;
    if (!isfinite(a)) return false;
    float scale = fabsf(b) > 1.0f ? fabsf(b) : 1.0f;
    return fabsf(a - b) <= tol * scale;
}

static bool arr_close(const float *got, const double *ref, int64_t n, float tol, const char *name) {
    for (int64_t i = 0; i < n; i++) {
        float r = (float)ref[i];
        if (!f32_close(got[i], r, tol)) {
            fprintf(stderr, "  %s mismatch at [%ld]: got %.8g expected %.8g (tol %.1e)\n",
                    name, (long)i, got[i], r, tol);
            return false;
        }
    }
    return true;
}

/* ---------------------------------------------------------------------------
 * Test: GEMM f32 (no transpose)
 * ---------------------------------------------------------------------------*/
static void test_gemm_f32(RtFfiState *st, int64_t M, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "GEMM f32 M=%ld N=%ld K=%ld", (long)M, (long)N, (long)K);

    if (M == 0 || N == 0 || K == 0) {
        /* Zero-size: verify no crash and OK response for valid zero-output. */
        uint64_t ha = upload_f32(st, (float[]){0.0f}, M * K > 0 ? M * K : 0);
        uint64_t hb = upload_f32(st, (float[]){0.0f}, K * N > 0 ? K * N : 0);
        char cmd[512];
        snprintf(cmd, sizeof(cmd), "GEMM %lu %lu %ld %ld %ld 0 0", ha, hb, (long)M, (long)N, (long)K);
        const char *resp = rpc(st, cmd);
        uint64_t hc = parse_ok_handle(resp);
        check(label, hc != 0 || M * N == 0);
        free_h(st, ha); free_h(st, hb); free_h(st, hc);
        return;
    }

    GuardBuf ga = guard_alloc((size_t)(M * K) * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)(K * N) * sizeof(float));
    float *A = ga.user_ptr, *B = gb.user_ptr;
    fill_rand_f32(A, M * K); fill_rand_f32(B, K * N);

    uint64_t ha = upload_f32(st, A, M * K);
    uint64_t hb = upload_f32(st, B, K * N);
    if (!ha || !hb) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "GEMM %lu %lu %ld %ld %ld 0 0", ha, hb, (long)M, (long)N, (long)K);
    uint64_t hc = parse_ok_handle(rpc(st, cmd));
    if (!hc) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    float *C = malloc((size_t)(M * N) * sizeof(float));
    if (!download_f32(st, hc, C, M * N)) { free(C); free_h(st, ha); free_h(st, hb); free_h(st, hc); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *Ad = malloc((size_t)(M * K) * sizeof(double));
    double *Bd = malloc((size_t)(K * N) * sizeof(double));
    double *Cd = malloc((size_t)(M * N) * sizeof(double));
    for (int64_t i = 0; i < M * K; i++) Ad[i] = (double)A[i];
    for (int64_t i = 0; i < K * N; i++) Bd[i] = (double)B[i];
    ref_gemm_f64(Ad, Bd, Cd, M, N, K);

    bool ok = arr_close(C, Cd, M * N, 1e-4f, label);
    if (ok) digest_bytes(C, (size_t)(M * N) * sizeof(float));
    check(label, ok);

    free(C); free(Ad); free(Bd); free(Cd);
    free_h(st, ha); free_h(st, hb); free_h(st, hc);
    guard_free(&ga); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Test: GEMM f32 transB
 * ---------------------------------------------------------------------------*/
static void test_gemm_f32_transb(RtFfiState *st, int64_t M, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "GEMM f32 transB M=%ld N=%ld K=%ld", (long)M, (long)N, (long)K);
    if (M <= 0 || N <= 0 || K <= 0) { check(label, false); return; }

    GuardBuf ga = guard_alloc((size_t)(M * K) * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)(N * K) * sizeof(float));
    float *A = ga.user_ptr, *B = gb.user_ptr;
    fill_rand_f32(A, M * K); fill_rand_f32(B, N * K);

    uint64_t ha = upload_f32(st, A, M * K);
    uint64_t hb = upload_f32(st, B, N * K);
    if (!ha || !hb) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "GEMM %lu %lu %ld %ld %ld 0 1", ha, hb, (long)M, (long)N, (long)K);
    uint64_t hc = parse_ok_handle(rpc(st, cmd));
    if (!hc) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    float *C = malloc((size_t)(M * N) * sizeof(float));
    if (!download_f32(st, hc, C, M * N)) { free(C); free_h(st, ha); free_h(st, hb); free_h(st, hc); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *Ad = malloc((size_t)(M * K) * sizeof(double));
    double *Bd = malloc((size_t)(N * K) * sizeof(double));
    double *Cd = malloc((size_t)(M * N) * sizeof(double));
    for (int64_t i = 0; i < M * K; i++) Ad[i] = (double)A[i];
    for (int64_t i = 0; i < N * K; i++) Bd[i] = (double)B[i];
    ref_gemm_transb_f64(Ad, Bd, Cd, M, N, K);

    bool ok = arr_close(C, Cd, M * N, 1e-4f, label);
    if (ok) digest_bytes(C, (size_t)(M * N) * sizeof(float));
    check(label, ok);

    free(C); free(Ad); free(Bd); free(Cd);
    free_h(st, ha); free_h(st, hb); free_h(st, hc);
    guard_free(&ga); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Test: QGEMM q8_0 with real f64 reference parity
 * ---------------------------------------------------------------------------*/
static void test_qgemm_q8(RtFfiState *st, int64_t M, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "QGEMM q8_0 M=%ld N=%ld K=%ld", (long)M, (long)N, (long)K);
    if (M <= 0 || N <= 0 || K <= 0) { check(label, false); return; }

    /* Generate f32 source weights [N, K], upload, quantize via QUANT_PACK. */
    GuardBuf ga = guard_alloc((size_t)(M * K) * sizeof(float));
    GuardBuf gw = guard_alloc((size_t)(N * K) * sizeof(float));
    float *A = ga.user_ptr, *Wf = gw.user_ptr;
    fill_rand_f32(A, M * K);
    fill_rand_f32(Wf, N * K);

    uint64_t ha = upload_f32(st, A, M * K);
    uint64_t hwf = upload_f32(st, Wf, N * K);
    if (!ha || !hwf) { free_h(st, ha); free_h(st, hwf); guard_free(&ga); guard_free(&gw); check(label, false); return; }

    char cmd[512];
    /* Pack weights: int8 quantized. */
    snprintf(cmd, sizeof(cmd), "QUANT_PACK_W q8_0 %lu %ld %ld 0", hwf, (long)N, (long)K);
    uint64_t hqw = parse_ok_handle(rpc(st, cmd));
    /* Pack scales: per-row f32 scales. */
    snprintf(cmd, sizeof(cmd), "QUANT_PACK_S q8_0 %lu %ld %ld 0", hwf, (long)N, (long)K);
    uint64_t hqs = parse_ok_handle(rpc(st, cmd));
    if (!hqw || !hqs) {
        free_h(st, ha); free_h(st, hwf); free_h(st, hqw); free_h(st, hqs);
        guard_free(&ga); guard_free(&gw); check(label, false); return;
    }

    /* Run QGEMM. */
    snprintf(cmd, sizeof(cmd), "QGEMM q8_0 %lu %lu %lu %ld %ld %ld", ha, hqw, hqs, (long)M, (long)N, (long)K);
    uint64_t hc = parse_ok_handle(rpc(st, cmd));
    if (!hc) {
        free_h(st, ha); free_h(st, hwf); free_h(st, hqw); free_h(st, hqs);
        guard_free(&ga); guard_free(&gw); check(label, false); return;
    }

    /* Download result C[M,N] and packed scales[N]. */
    float *C = malloc((size_t)(M * N) * sizeof(float));
    float *scales = malloc((size_t)N * sizeof(float));
    if (!download_f32(st, hc, C, M * N) || !download_f32(st, hqs, scales, N)) {
        free(C); free(scales);
        free_h(st, ha); free_h(st, hwf); free_h(st, hqw); free_h(st, hqs); free_h(st, hc);
        guard_free(&ga); guard_free(&gw); check(label, false); return;
    }

    /* Download packed int8 weights to compute exact dequantized reference. */
    int8_t *qw = malloc((size_t)(N * K));
    uint64_t nbytes = 0;
    int32_t dlrc = g_download(st, hqw, qw, (uint64_t)(N * K), &nbytes);

    /* f64 reference: C_ref[i,j] = sum_k A[i,k] * qw[j,k] * scales[j]. */
    double *Cd = calloc((size_t)(M * N), sizeof(double));
    if (dlrc == 0 && nbytes == (uint64_t)(N * K)) {
        for (int64_t i = 0; i < M; i++)
            for (int64_t j = 0; j < N; j++) {
                double s = 0.0;
                for (int64_t k = 0; k < K; k++)
                    s += (double)A[i * K + k] * (double)qw[j * K + k];
                Cd[i * N + j] = s * (double)scales[j];
            }
    }

    bool ok;
    if (dlrc == 0 && nbytes == (uint64_t)(N * K)) {
        ok = arr_close(C, Cd, M * N, 1e-4f, label);
    } else {
        /* Download of packed weights failed: cannot verify parity. */
        ok = false;
    }
    if (ok) digest_bytes(C, (size_t)(M * N) * sizeof(float));
    check(label, ok);

    free(C); free(scales); free(qw); free(Cd);
    free_h(st, ha); free_h(st, hwf); free_h(st, hqw); free_h(st, hqs); free_h(st, hc);
    guard_free(&ga); guard_free(&gw);
}

/* ---------------------------------------------------------------------------
 * Test: LayerNorm
 * ---------------------------------------------------------------------------*/
static void test_layernorm(RtFfiState *st, int64_t M, int64_t D) {
    char label[256];
    snprintf(label, sizeof(label), "LayerNorm M=%ld D=%ld", (long)M, (long)D);
    if (M <= 0 || D <= 0) { check(label, false); return; }

    GuardBuf gx = guard_alloc((size_t)(M * D) * sizeof(float));
    GuardBuf gw = guard_alloc((size_t)D * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)D * sizeof(float));
    float *X = gx.user_ptr, *W = gw.user_ptr, *B = gb.user_ptr;
    fill_rand_f32(X, M * D);
    for (int64_t j = 0; j < D; j++) { W[j] = 0.5f + rand_f32() * 0.5f; B[j] = rand_f32() * 0.1f; }

    uint64_t hx = upload_f32(st, X, M * D);
    uint64_t hw = upload_f32(st, W, D);
    uint64_t hb = upload_f32(st, B, D);
    if (!hx || !hw || !hb) {
        free_h(st, hx); free_h(st, hw); free_h(st, hb);
        guard_free(&gx); guard_free(&gw); guard_free(&gb); check(label, false); return;
    }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "LAYERNORM_FWD %lu %lu %lu %ld %ld 1e-5", hx, hw, hb, (long)M, (long)D);
    uint64_t ho = parse_ok_handle(rpc(st, cmd));
    if (!ho) {
        free_h(st, hx); free_h(st, hw); free_h(st, hb);
        guard_free(&gx); guard_free(&gw); guard_free(&gb); check(label, false); return;
    }

    float *out = malloc((size_t)(M * D) * sizeof(float));
    if (!download_f32(st, ho, out, M * D)) {
        free(out); free_h(st, hx); free_h(st, hw); free_h(st, hb); free_h(st, ho);
        guard_free(&gx); guard_free(&gw); guard_free(&gb); check(label, false); return;
    }

    double *Xd = malloc((size_t)(M * D) * sizeof(double));
    double *Wd = malloc((size_t)D * sizeof(double));
    double *Bd = malloc((size_t)D * sizeof(double));
    double *Rd = malloc((size_t)(M * D) * sizeof(double));
    for (int64_t i = 0; i < M * D; i++) Xd[i] = (double)X[i];
    for (int64_t i = 0; i < D; i++) { Wd[i] = (double)W[i]; Bd[i] = (double)B[i]; }
    ref_layernorm_f64(Xd, Wd, Bd, Rd, M, D, 1e-5);

    bool ok = arr_close(out, Rd, M * D, 1e-4f, label);
    if (ok) digest_bytes(out, (size_t)(M * D) * sizeof(float));
    check(label, ok);

    free(out); free(Xd); free(Wd); free(Bd); free(Rd);
    free_h(st, hx); free_h(st, hw); free_h(st, hb); free_h(st, ho);
    guard_free(&gx); guard_free(&gw); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Test: Softmax via CPU_SOFTMAX_FWD (BATCH_INLINE fused verb)
 * Format: BATCH_INLINE CPU_SOFTMAX_FWD f32 <rows> <cols> <handle>
 * ---------------------------------------------------------------------------*/
static void test_softmax(RtFfiState *st, int64_t M, int64_t D) {
    char label[256];
    snprintf(label, sizeof(label), "Softmax M=%ld D=%ld", (long)M, (long)D);
    if (M <= 0 || D <= 0) { check(label, false); return; }

    GuardBuf gx = guard_alloc((size_t)(M * D) * sizeof(float));
    float *X = gx.user_ptr;
    fill_rand_f32(X, M * D);

    uint64_t hx = upload_f32(st, X, M * D);
    if (!hx) { guard_free(&gx); check(label, false); return; }

    char cmd[1024];
    snprintf(cmd, sizeof(cmd),
             "BATCH_INLINE DONATE 0;OUTPUTS 1 0;NOPS 1;CPU_SOFTMAX_FWD h:%lu %ld %ld",
             hx, (long)M, (long)D);
    uint64_t ho = parse_ok_handle(rpc(st, cmd));
    if (!ho) {
        /* Verb genuinely unavailable: fail hard, do not false-PASS. */
        free_h(st, hx); guard_free(&gx); check(label, false); return;
    }

    float *out = malloc((size_t)(M * D) * sizeof(float));
    if (!download_f32(st, ho, out, M * D)) {
        free(out); free_h(st, hx); free_h(st, ho); guard_free(&gx); check(label, false); return;
    }

    double *Xd = malloc((size_t)(M * D) * sizeof(double));
    double *Rd = malloc((size_t)(M * D) * sizeof(double));
    for (int64_t i = 0; i < M * D; i++) Xd[i] = (double)X[i];
    ref_softmax_f64(Xd, Rd, M, D);

    bool ok = arr_close(out, Rd, M * D, 1e-5f, label);
    if (ok) digest_bytes(out, (size_t)(M * D) * sizeof(float));
    check(label, ok);

    free(out); free(Xd); free(Rd);
    free_h(st, hx); free_h(st, ho);
    guard_free(&gx);
}

/* ---------------------------------------------------------------------------
 * Test: EW unary with guard pages
 * ---------------------------------------------------------------------------*/
static void test_ew_unary(RtFfiState *st, int64_t N, const char *op) {
    char label[256];
    snprintf(label, sizeof(label), "EW_UNARY %s N=%ld", op, (long)N);
    if (N <= 0) { check(label, false); return; }

    GuardBuf gx = guard_alloc((size_t)N * sizeof(float));
    float *X = gx.user_ptr;
    fill_rand_f32(X, N);
    if (strcmp(op, "sqrt") == 0 || strcmp(op, "log") == 0)
        for (int64_t i = 0; i < N; i++) X[i] = fabsf(X[i]) + 0.01f;

    uint64_t hx = upload_f32(st, X, N);
    if (!hx) { guard_free(&gx); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "EW_UNARY %s %lu", op, hx);
    uint64_t ho = parse_ok_handle(rpc(st, cmd));
    if (!ho) { free_h(st, hx); guard_free(&gx); check(label, false); return; }

    double *ref = malloc((size_t)N * sizeof(double));
    for (int64_t i = 0; i < N; i++) {
        double v = (double)X[i];
        if (strcmp(op, "neg") == 0) ref[i] = -v;
        else if (strcmp(op, "abs") == 0) ref[i] = fabs(v);
        else if (strcmp(op, "sqrt") == 0) ref[i] = sqrt(v);
        else if (strcmp(op, "exp") == 0) ref[i] = exp(v);
        else if (strcmp(op, "log") == 0) ref[i] = log(v);
        else if (strcmp(op, "tanh") == 0) ref[i] = tanh(v);
        else if (strcmp(op, "relu") == 0) ref[i] = v > 0.0 ? v : 0.0;
        else if (strcmp(op, "sigmoid") == 0) ref[i] = 1.0 / (1.0 + exp(-v));
        else if (strcmp(op, "silu") == 0) ref[i] = v / (1.0 + exp(-v));
        else ref[i] = v;
    }

    float *out = malloc((size_t)N * sizeof(float));
    if (!download_f32(st, ho, out, N)) { free(out); free(ref); free_h(st, hx); free_h(st, ho); guard_free(&gx); check(label, false); return; }
    bool ok = arr_close(out, ref, N, 1e-5f, label);
    if (ok) digest_bytes(out, (size_t)N * sizeof(float));
    check(label, ok);

    free(out); free(ref); free_h(st, hx); free_h(st, ho); guard_free(&gx);
}

/* ---------------------------------------------------------------------------
 * Test: GEMM f64 correctness
 * ---------------------------------------------------------------------------*/
static void test_gemm_f64(RtFfiState *st, int64_t M, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "GEMM f64 M=%ld N=%ld K=%ld", (long)M, (long)N, (long)K);
    if (M <= 0 || N <= 0 || K <= 0) { check(label, false); return; }

    GuardBuf ga = guard_alloc((size_t)(M * K) * sizeof(double));
    GuardBuf gb = guard_alloc((size_t)(K * N) * sizeof(double));
    double *A = ga.user_ptr, *B = gb.user_ptr;
    for (int64_t i = 0; i < M * K; i++) A[i] = (double)rand_f32();
    for (int64_t i = 0; i < K * N; i++) B[i] = (double)rand_f32();

    uint64_t ha = upload_raw(st, FFI_F64, A, M * K);
    uint64_t hb = upload_raw(st, FFI_F64, B, K * N);
    if (!ha || !hb) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "GEMM %lu %lu %ld %ld %ld 0 0", ha, hb, (long)M, (long)N, (long)K);
    uint64_t hc = parse_ok_handle(rpc(st, cmd));
    if (!hc) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *C = malloc((size_t)(M * N) * sizeof(double));
    uint64_t nbytes = 0;
    int32_t dlrc = g_download(st, hc, C, (uint64_t)(M * N * (int64_t)sizeof(double)), &nbytes);
    if (dlrc != 0) { free(C); free_h(st, ha); free_h(st, hb); free_h(st, hc); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *Cd = malloc((size_t)(M * N) * sizeof(double));
    ref_gemm_f64(A, B, Cd, M, N, K);

    bool ok = true;
    for (int64_t i = 0; i < M * N; i++) {
        double sc = fabs(Cd[i]) > 1.0 ? fabs(Cd[i]) : 1.0;
        if (fabs(C[i] - Cd[i]) > 1e-10 * sc) {
            fprintf(stderr, "  %s mismatch at [%ld]: got %.15g expected %.15g\n", label, (long)i, C[i], Cd[i]);
            ok = false; break;
        }
    }
    if (ok) digest_bytes(C, (size_t)(M * N) * sizeof(double));
    check(label, ok);

    free(C); free(Cd);
    free_h(st, ha); free_h(st, hb); free_h(st, hc);
    guard_free(&ga); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Test: GEMM_EPI (fused GEMM + activation)
 * ---------------------------------------------------------------------------*/
static void test_gemm_epi(RtFfiState *st, int64_t M, int64_t N, int64_t K, const char *act) {
    char label[256];
    snprintf(label, sizeof(label), "GEMM_EPI %s M=%ld N=%ld K=%ld", act, (long)M, (long)N, (long)K);
    if (M <= 0 || N <= 0 || K <= 0) { check(label, false); return; }

    GuardBuf ga = guard_alloc((size_t)(M * K) * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)(K * N) * sizeof(float));
    GuardBuf gc_bias = guard_alloc((size_t)N * sizeof(float));
    float *A = ga.user_ptr, *B = gb.user_ptr, *bias = gc_bias.user_ptr;
    fill_rand_f32(A, M * K); fill_rand_f32(B, K * N); fill_rand_f32(bias, N);

    uint64_t ha = upload_f32(st, A, M * K);
    uint64_t hb = upload_f32(st, B, K * N);
    uint64_t hbias = upload_f32(st, bias, N);
    if (!ha || !hb || !hbias) {
        free_h(st, ha); free_h(st, hb); free_h(st, hbias);
        guard_free(&ga); guard_free(&gb); guard_free(&gc_bias); check(label, false); return;
    }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "GEMM_EPI %s %lu %lu %lu none %ld %ld %ld 0 0",
             act, ha, hb, hbias, (long)M, (long)N, (long)K);
    uint64_t ho = parse_ok_handle(rpc(st, cmd));
    if (!ho) {
        free_h(st, ha); free_h(st, hb); free_h(st, hbias);
        guard_free(&ga); guard_free(&gb); guard_free(&gc_bias); check(label, false); return;
    }

    float *out = malloc((size_t)(M * N) * sizeof(float));
    if (!download_f32(st, ho, out, M * N)) {
        free(out); free_h(st, ha); free_h(st, hb); free_h(st, hbias); free_h(st, ho);
        guard_free(&ga); guard_free(&gb); guard_free(&gc_bias); check(label, false); return;
    }

    double *Cd = malloc((size_t)(M * N) * sizeof(double));
    double *Ad = malloc((size_t)(M * K) * sizeof(double));
    double *Bd = malloc((size_t)(K * N) * sizeof(double));
    for (int64_t i = 0; i < M * K; i++) Ad[i] = (double)A[i];
    for (int64_t i = 0; i < K * N; i++) Bd[i] = (double)B[i];
    ref_gemm_f64(Ad, Bd, Cd, M, N, K);
    for (int64_t i = 0; i < M; i++)
        for (int64_t j = 0; j < N; j++) {
            Cd[i * N + j] += (double)bias[j];
            if (strcmp(act, "relu") == 0 && Cd[i * N + j] < 0.0) Cd[i * N + j] = 0.0;
            else if (strcmp(act, "silu") == 0) Cd[i * N + j] = Cd[i * N + j] / (1.0 + exp(-Cd[i * N + j]));
            else if (strcmp(act, "gelu") == 0) {
                double v = Cd[i * N + j];
                Cd[i * N + j] = 0.5 * v * (1.0 + tanh(sqrt(2.0 / 3.14159265358979323846) * (v + 0.044715 * v * v * v)));
            }
        }

    bool ok = arr_close(out, Cd, M * N, 1e-3f, label);
    if (ok) digest_bytes(out, (size_t)(M * N) * sizeof(float));
    check(label, ok);

    free(out); free(Cd); free(Ad); free(Bd);
    free_h(st, ha); free_h(st, hb); free_h(st, hbias); free_h(st, ho);
    guard_free(&ga); guard_free(&gb); guard_free(&gc_bias);
}

/* ---------------------------------------------------------------------------
 * Test: GEMV f32 (M=1 specialization)
 * ---------------------------------------------------------------------------*/
static void test_gemv_f32(RtFfiState *st, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "GEMV f32 N=%ld K=%ld", (long)N, (long)K);
    if (N <= 0 || K <= 0) { check(label, false); return; }

    GuardBuf ga = guard_alloc((size_t)K * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)(K * N) * sizeof(float));
    float *A = ga.user_ptr, *B = gb.user_ptr;
    fill_rand_f32(A, K); fill_rand_f32(B, K * N);

    uint64_t ha = upload_f32(st, A, K);
    uint64_t hb = upload_f32(st, B, K * N);
    if (!ha || !hb) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "GEMM %lu %lu 1 %ld %ld 0 0", ha, hb, (long)N, (long)K);
    uint64_t hc = parse_ok_handle(rpc(st, cmd));
    if (!hc) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    float *C = malloc((size_t)N * sizeof(float));
    if (!download_f32(st, hc, C, N)) { free(C); free_h(st, ha); free_h(st, hb); free_h(st, hc); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *Ad = malloc((size_t)K * sizeof(double));
    double *Bd = malloc((size_t)(K * N) * sizeof(double));
    double *Cd = malloc((size_t)N * sizeof(double));
    for (int64_t i = 0; i < K; i++) Ad[i] = (double)A[i];
    for (int64_t i = 0; i < K * N; i++) Bd[i] = (double)B[i];
    ref_gemm_f64(Ad, Bd, Cd, 1, N, K);

    bool ok = arr_close(C, Cd, N, 1e-4f, label);
    if (ok) digest_bytes(C, (size_t)N * sizeof(float));
    check(label, ok);

    free(C); free(Ad); free(Bd); free(Cd);
    free_h(st, ha); free_h(st, hb); free_h(st, hc);
    guard_free(&ga); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Test: EW_BINARY
 * ---------------------------------------------------------------------------*/
static void test_ew_binary(RtFfiState *st, int64_t N, const char *op) {
    char label[256];
    snprintf(label, sizeof(label), "EW_BINARY %s N=%ld", op, (long)N);
    if (N <= 0) { check(label, false); return; }

    GuardBuf ga = guard_alloc((size_t)N * sizeof(float));
    GuardBuf gb = guard_alloc((size_t)N * sizeof(float));
    float *A = ga.user_ptr, *B = gb.user_ptr;
    fill_rand_f32(A, N); fill_rand_f32(B, N);
    if (strcmp(op, "div") == 0) for (int64_t i = 0; i < N; i++) B[i] = B[i] == 0.0f ? 1.0f : B[i];

    uint64_t ha = upload_f32(st, A, N);
    uint64_t hb = upload_f32(st, B, N);
    if (!ha || !hb) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    char cmd[512];
    snprintf(cmd, sizeof(cmd), "EW_BINARY %s %lu %lu", op, ha, hb);
    uint64_t ho = parse_ok_handle(rpc(st, cmd));
    if (!ho) { free_h(st, ha); free_h(st, hb); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    float *out = malloc((size_t)N * sizeof(float));
    if (!download_f32(st, ho, out, N)) { free(out); free_h(st, ha); free_h(st, hb); free_h(st, ho); guard_free(&ga); guard_free(&gb); check(label, false); return; }

    double *ref = malloc((size_t)N * sizeof(double));
    for (int64_t i = 0; i < N; i++) {
        double a = (double)A[i], b = (double)B[i];
        if (strcmp(op, "add") == 0) ref[i] = a + b;
        else if (strcmp(op, "sub") == 0) ref[i] = a - b;
        else if (strcmp(op, "mul") == 0) ref[i] = a * b;
        else if (strcmp(op, "div") == 0) ref[i] = a / b;
        else if (strcmp(op, "max") == 0) ref[i] = a > b ? a : b;
        else if (strcmp(op, "min") == 0) ref[i] = a < b ? a : b;
        else ref[i] = a;
    }

    bool ok = arr_close(out, ref, N, 1e-5f, label);
    if (ok) digest_bytes(out, (size_t)N * sizeof(float));
    check(label, ok);

    free(out); free(ref); free_h(st, ha); free_h(st, hb); free_h(st, ho);
    guard_free(&ga); guard_free(&gb);
}

/* ---------------------------------------------------------------------------
 * Multi-thread stress: concurrent GEMM with f64 parity check per thread
 * ---------------------------------------------------------------------------*/
typedef struct { RtFfiState *st; int64_t M, N, K; int thread_id; bool ok; } MtArg;

static void *mt_gemm_worker(void *arg) {
    MtArg *a = arg;
    int64_t M = a->M, N = a->N, K = a->K;
    if (M <= 0 || N <= 0 || K <= 0) { a->ok = true; return NULL; }

    float *A = malloc((size_t)(M * K) * sizeof(float));
    float *B = malloc((size_t)(K * N) * sizeof(float));
    for (int64_t i = 0; i < M * K; i++) A[i] = (float)(i * 0.001 + a->thread_id * 0.1);
    for (int64_t i = 0; i < K * N; i++) B[i] = (float)(i * 0.0007 - a->thread_id * 0.05);

    uint64_t ha = 0, hb = 0;
    if (g_upload_f32(a->st, A, M * K, &ha) != 0 || g_upload_f32(a->st, B, K * N, &hb) != 0) {
        if (ha) g_free(a->st, ha);
        if (hb) g_free(a->st, hb);
        free(A); free(B); a->ok = false; return NULL;
    }

    char resp[4096]; uint64_t out_len = 0; char full_cmd[8192];
    static _Atomic int mt_req_id = 10000;
    int rid = atomic_fetch_add(&mt_req_id, 1);
    int n = snprintf(full_cmd, sizeof(full_cmd), "V1 %d GEMM %lu %lu %ld %ld %ld 0 0",
                     rid, ha, hb, (long)M, (long)N, (long)K);
    int32_t rc = g_rpc(a->st, full_cmd, (uint64_t)n, resp, sizeof(resp), &out_len);
    resp[out_len < sizeof(resp) ? out_len : sizeof(resp) - 1] = '\0';

    uint64_t hc = 0;
    if (rc >= 0) sscanf(resp, "OK %*d %lu", &hc);

    a->ok = false;
    if (hc) {
        float *C = malloc((size_t)(M * N) * sizeof(float));
        int64_t got = 0;
        if (g_download_f32(a->st, hc, C, M * N, &got) == 0) {
            /* Full f64 reference parity check. */
            double *Ad = malloc((size_t)(M * K) * sizeof(double));
            double *Bd = malloc((size_t)(K * N) * sizeof(double));
            double *Cd = malloc((size_t)(M * N) * sizeof(double));
            for (int64_t i = 0; i < M * K; i++) Ad[i] = (double)A[i];
            for (int64_t i = 0; i < K * N; i++) Bd[i] = (double)B[i];
            ref_gemm_f64(Ad, Bd, Cd, M, N, K);
            a->ok = true;
            for (int64_t i = 0; i < M * N; i++) {
                float r = (float)Cd[i];
                float sc = fabsf(r) > 1.0f ? fabsf(r) : 1.0f;
                if (fabsf(C[i] - r) > 1e-4f * sc) { a->ok = false; break; }
            }
            free(Ad); free(Bd); free(Cd);
        }
        free(C); g_free(a->st, hc);
    }
    if (ha) g_free(a->st, ha);
    if (hb) g_free(a->st, hb);
    free(A); free(B);
    return NULL;
}

static void test_mt_gemm(RtFfiState *st, int n_threads, int64_t M, int64_t N, int64_t K) {
    char label[256];
    snprintf(label, sizeof(label), "MT-GEMM %dT M=%ld N=%ld K=%ld", n_threads, (long)M, (long)N, (long)K);

    pthread_t *tids = malloc((size_t)n_threads * sizeof(pthread_t));
    MtArg *args = malloc((size_t)n_threads * sizeof(MtArg));
    for (int i = 0; i < n_threads; i++) {
        args[i] = (MtArg){st, M, N, K, i, false};
        pthread_create(&tids[i], NULL, mt_gemm_worker, &args[i]);
    }
    bool all_ok = true;
    for (int i = 0; i < n_threads; i++) { pthread_join(tids[i], NULL); if (!args[i].ok) all_ok = false; }
    check(label, all_ok);
    free(tids); free(args);
}

/* ---------------------------------------------------------------------------
 * Main
 * ---------------------------------------------------------------------------*/
int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "Usage: %s <libalien_ml_rt.so> [threads]\n", argv[0]); return 1; }
    const char *so_path = argv[1];
    if (argc >= 3) g_threads = atoi(argv[2]);
    if (g_threads < 1) g_threads = 4;

    printf("=== W11-L6 CPU Fuzz Harness ===\n");
    printf("Library: %s\nThreads: %d\n", so_path, g_threads);

    /* Guard-page SIGSEGV self-test (skipped under ASan/TSan: sanitizers intercept SIGSEGV). */
    printf("\n--- Guard-page SIGSEGV self-test ---\n");
#if HARNESS_HAS_SANITIZER
    printf("  [SKIP] guard_alloc SIGSEGV test: sanitizer active\n");
#else
    check("guard_alloc OOB triggers SIGSEGV", test_guard_page_sigsegv());
#endif

    void *dl = dlopen(so_path, RTLD_NOW | RTLD_LOCAL);
    if (!dl) { fprintf(stderr, "dlopen failed: %s\n", dlerror()); return 1; }

    g_create       = (ffi_create_fn)dlsym(dl, "alien_ml_ffi_create");
    g_destroy      = (ffi_destroy_fn)dlsym(dl, "alien_ml_ffi_destroy");
    g_rpc          = (ffi_rpc_fn)dlsym(dl, "alien_ml_ffi_rpc");
    g_upload_f32   = (ffi_upload_f32_fn)dlsym(dl, "alien_ml_ffi_upload_f32");
    g_upload       = (ffi_upload_fn)dlsym(dl, "alien_ml_ffi_upload");
    g_download_f32 = (ffi_download_f32_fn)dlsym(dl, "alien_ml_ffi_download_f32");
    g_download     = (ffi_download_fn)dlsym(dl, "alien_ml_ffi_download");
    g_free         = (ffi_free_fn)dlsym(dl, "alien_ml_ffi_free");
    g_stats        = (ffi_stats_fn)dlsym(dl, "alien_ml_ffi_stats");
    g_last_error   = (ffi_last_error_fn)dlsym(dl, "alien_ml_ffi_last_error");

    if (!g_create || !g_destroy || !g_rpc || !g_upload_f32 || !g_download_f32 ||
        !g_free || !g_stats || !g_last_error || !g_upload || !g_download) {
        fprintf(stderr, "Missing FFI symbols\n"); dlclose(dl); return 1;
    }

    RtFfiState *st = g_create("cpu", (int32_t)g_threads);
    if (!st) { fprintf(stderr, "alien_ml_ffi_create failed: %s\n", g_last_error()); dlclose(dl); return 1; }
    printf("Runtime created\n");
    int64_t h0 = active_handles(st);

    static const int64_t Ms[] = {1, 2, 3, 5, 6, 7, 13, 33};
    static const int64_t Ns[] = {1, 3, 4, 7, 15, 16, 17, 31, 33, 65};
    static const int64_t Ks[] = {1, 3, 15, 16, 31, 32, 33, 64, 96, 256, 288};

    printf("\n--- GEMM f32 (no transpose) ---\n");
    /* Include M=0, N=0 zero-size tests. */
    test_gemm_f32(st, 0, 0, 0); test_gemm_f32(st, 0, 1, 1); test_gemm_f32(st, 1, 0, 1);
    for (size_t mi = 0; mi < sizeof(Ms)/sizeof(Ms[0]); mi++)
        for (size_t ni = 0; ni < sizeof(Ns)/sizeof(Ns[0]); ni++)
            for (size_t ki = 0; ki < sizeof(Ks)/sizeof(Ks[0]); ki++)
                test_gemm_f32(st, Ms[mi], Ns[ni], Ks[ki]);

    printf("\n--- GEMM f32 (transB) ---\n");
    for (size_t mi = 0; mi < 5; mi++)
        for (size_t ni = 0; ni < 5; ni++)
            for (size_t ki = 0; ki < 6; ki++)
                test_gemm_f32_transb(st, Ms[mi], Ns[ni], Ks[ki]);

    printf("\n--- GEMM f64 ---\n");
    static const int64_t f64Ms[] = {1, 2, 5, 7, 13};
    static const int64_t f64Ns[] = {1, 3, 7, 16, 33};
    static const int64_t f64Ks[] = {1, 3, 16, 32, 64};
    for (size_t mi = 0; mi < sizeof(f64Ms)/sizeof(f64Ms[0]); mi++)
        for (size_t ni = 0; ni < sizeof(f64Ns)/sizeof(f64Ns[0]); ni++)
            for (size_t ki = 0; ki < sizeof(f64Ks)/sizeof(f64Ks[0]); ki++)
                test_gemm_f64(st, f64Ms[mi], f64Ns[ni], f64Ks[ki]);

    printf("\n--- GEMV f32 (M=1) ---\n");
    for (size_t ni = 0; ni < sizeof(Ns)/sizeof(Ns[0]); ni++)
        for (size_t ki = 0; ki < sizeof(Ks)/sizeof(Ks[0]); ki++)
            test_gemv_f32(st, Ns[ni], Ks[ki]);

    printf("\n--- QGEMM q8_0 ---\n");
    for (size_t mi = 0; mi < sizeof(Ms)/sizeof(Ms[0]); mi++)
        for (size_t ni = 0; ni < sizeof(Ns)/sizeof(Ns[0]); ni++)
            for (size_t ki = 0; ki < sizeof(Ks)/sizeof(Ks[0]); ki++)
                test_qgemm_q8(st, Ms[mi], Ns[ni], Ks[ki]);

    printf("\n--- LayerNorm ---\n");
    static const int64_t lnMs[] = {1, 2, 3, 7, 13, 33};
    static const int64_t lnDs[] = {1, 3, 7, 15, 16, 17, 31, 33, 64, 128, 256};
    for (size_t mi = 0; mi < sizeof(lnMs)/sizeof(lnMs[0]); mi++)
        for (size_t di = 0; di < sizeof(lnDs)/sizeof(lnDs[0]); di++)
            test_layernorm(st, lnMs[mi], lnDs[di]);

    printf("\n--- EW_UNARY ---\n");
    static const char *unary_ops[] = {"neg", "abs", "sqrt", "exp", "tanh", "relu", "sigmoid", "silu"};
    static const int64_t ew_Ns[] = {1, 3, 7, 15, 16, 17, 31, 33, 65, 256};
    for (size_t oi = 0; oi < sizeof(unary_ops)/sizeof(unary_ops[0]); oi++)
        for (size_t ni = 0; ni < sizeof(ew_Ns)/sizeof(ew_Ns[0]); ni++)
            test_ew_unary(st, ew_Ns[ni], unary_ops[oi]);

    printf("\n--- Softmax ---\n");
    for (size_t mi = 0; mi < sizeof(lnMs)/sizeof(lnMs[0]); mi++)
        for (size_t di = 0; di < sizeof(lnDs)/sizeof(lnDs[0]); di++)
            test_softmax(st, lnMs[mi], lnDs[di]);

    printf("\n--- EW_BINARY ---\n");
    static const char *binary_ops[] = {"add", "sub", "mul", "div", "max", "min"};
    for (size_t oi = 0; oi < sizeof(binary_ops)/sizeof(binary_ops[0]); oi++)
        for (size_t ni = 0; ni < sizeof(ew_Ns)/sizeof(ew_Ns[0]); ni++)
            test_ew_binary(st, ew_Ns[ni], binary_ops[oi]);

    printf("\n--- GEMM_EPI (fused GEMM + activation) ---\n");
    static const char *epi_acts[] = {"none", "relu", "silu", "gelu"};
    for (size_t ai = 0; ai < sizeof(epi_acts)/sizeof(epi_acts[0]); ai++)
        for (size_t mi = 0; mi < 4; mi++)
            for (size_t ni = 0; ni < 5; ni++)
                for (size_t ki = 0; ki < 4; ki++)
                    test_gemm_epi(st, Ms[mi], Ns[ni], Ks[ki], epi_acts[ai]);

    printf("\n--- Multi-thread stress (f64 parity) ---\n");
    static const int thread_counts[] = {1, 2, 4, 8, 16};
    for (size_t ti = 0; ti < sizeof(thread_counts)/sizeof(thread_counts[0]); ti++)
        test_mt_gemm(st, thread_counts[ti], 33, 65, 96);

    printf("\n--- Handle leak check ---\n");
    int64_t h1 = active_handles(st);
    char leak_label[256];
    snprintf(leak_label, sizeof(leak_label), "active_handles %ld -> %ld (zero leaked)", (long)h0, (long)h1);
    check(leak_label, h0 == h1);

    g_destroy(st);
    dlclose(dl);

    printf("\n=== RESULTS: %d/%d passed, %d failed ===\n", g_pass, g_total, g_fail);
    printf("DIGEST: %016lx\n", (unsigned long)g_digest);
    return g_fail > 0 ? 1 : 0;
}
