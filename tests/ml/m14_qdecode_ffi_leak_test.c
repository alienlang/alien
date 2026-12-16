/* tests/ml/m14_qdecode_ffi_leak_test.c -- the GGUF QGEMM activation scratch is session-owned.
 *
 * Built by tests/ml/m14_qdecode_hardening_test.aln with AddressSanitizer (LeakSanitizer on) against the
 * in-process runtime:
 *   cc -std=c11 -O1 -g -Iext/ml -fsanitize=address,undefined -fno-sanitize-recover=all \
 *      tests/ml/m14_qdecode_ffi_leak_test.c -o T -pthread -ldl -lm
 * It quantizes and packs a weight on the main thread, runs QGEMM ggml_q8_0 through alien_ml_ffi_rpc on a
 * short-lived pthread, joins it, and destroys the session: the scratch QGEMM grew must belong to the
 * session (freed by alien_ml_ffi_destroy), never to the exited thread, so LeakSanitizer reports nothing.
 * Prints M14_QD_FFI_LEAK_OK on success. */
#include "alien_ml_rt_lib.c"
#include <pthread.h>

/* One RPC to run on a worker thread. */
typedef struct {
    RtFfiState *h;
    char cmd[256];
    char out[512];
    int32_t rc;
} RpcJob;

/* Thread entry: performs the job's RPC. */
static void *run_rpc(void *arg) {
    RpcJob *j = (RpcJob *)arg;
    uint64_t n = 0;
    j->rc = alien_ml_ffi_rpc(j->h, j->cmd, strlen(j->cmd), j->out, sizeof(j->out) - 1, &n);
    j->out[n < sizeof(j->out) ? n : sizeof(j->out) - 1] = '\0';
    return NULL;
}

/* Runs cmd on the calling thread and returns the handle of its "OK <id> <h>" reply, or 0. */
static uint64_t rpc_handle(RtFfiState *h, const char *cmd) {
    char out[512];
    uint64_t n = 0, hv = 0;
    if (alien_ml_ffi_rpc(h, cmd, strlen(cmd), out, sizeof(out) - 1, &n) != RT_FFI_OK) return 0;
    out[n < sizeof(out) ? n : sizeof(out) - 1] = '\0';
    if (strncmp(out, "OK ", 3) != 0) return 0;
    char *sp = strchr(out + 3, ' ');
    if (!sp || sscanf(sp + 1, "%" SCNu64, &hv) != 1) return 0;
    return hv;
}

/* Exercises one cross-thread QGEMM and tears the session down. */
int main(void) {
    RtFfiState *h = alien_ml_ffi_create("cpu", 2);
    if (!h) return 2;
    float w[16 * 64], x[64];
    for (int i = 0; i < 16 * 64; ++i) w[i] = (float)((i * 37) % 23 - 11) * 0.03f;
    for (int i = 0; i < 64; ++i) x[i] = (float)((i * 11) % 17 - 8) * 0.1f;
    uint64_t hw = 0, hx = 0;
    if (alien_ml_ffi_upload(h, RT_FFI_F32, w, 16 * 64, &hw) != RT_FFI_OK ||
        alien_ml_ffi_upload(h, RT_FFI_F32, x, 64, &hx) != RT_FFI_OK) return 3;
    char cmd[256];
    snprintf(cmd, sizeof(cmd), "V1 1 QD_QUANTIZE ggml_q8_0 %" PRIu64 " 16 64", hw);
    uint64_t raw = rpc_handle(h, cmd);
    snprintf(cmd, sizeof(cmd), "V1 2 QD_PACK_W ggml_q8_0 %" PRIu64 " 16 64 0", raw);
    uint64_t qw = rpc_handle(h, cmd);
    snprintf(cmd, sizeof(cmd), "V1 3 QD_PACK_S ggml_q8_0 %" PRIu64 " 16 64 0", raw);
    uint64_t qs = rpc_handle(h, cmd);
    if (!raw || !qw || !qs) return 4;
    RpcJob job;
    memset(&job, 0, sizeof(job));
    job.h = h;
    snprintf(job.cmd, sizeof(job.cmd), "V1 4 QGEMM ggml_q8_0 %" PRIu64 " %" PRIu64 " %" PRIu64 " 1 16 64", hx, qw, qs);
    pthread_t th;
    if (pthread_create(&th, NULL, run_rpc, &job) != 0) return 5;
    pthread_join(th, NULL);
    if (job.rc != RT_FFI_OK || strncmp(job.out, "OK 4 ", 5) != 0) {
        fprintf(stderr, "QGEMM on the worker thread failed: %s\n", job.out);
        return 6;
    }
    if (alien_ml_ffi_destroy(h) != RT_FFI_OK) return 7;
    printf("M14_QD_FFI_LEAK_OK\n");
    return 0;
}
