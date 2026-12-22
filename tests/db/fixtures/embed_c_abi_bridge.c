/* tests/db/fixtures/embed_c_abi_bridge.c -- thin C boundary for tests/db/fixtures/embed_c_abi_harness.aln
 * Alien extern-c may not import the alien_* lifecycle names (they collide with the caller's own runtime) and
 * Alien callbacks fail closed on foreign pthreads, so this file only forwards the lifecycle calls and runs the
 * pthread fan-out, storing raw results that the Alien harness checks. */
#define _POSIX_C_SOURCE 200809L
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

#include "alndb.h"

enum { ECH_ITERS = 3, ECH_FIELDS = 7, ECH_STRIDE = ECH_ITERS * ECH_FIELDS + 1, ECH_MAX_THREADS = 16 };

uint32_t ech_abi_version(void) { return alien_abi_version(); }
int32_t ech_lib_init(void) { return alien_lib_init(); }
int32_t ech_thread_detach(void) { return alien_lib_thread_detach(); }
int32_t ech_lib_shutdown(void) { return alien_lib_shutdown(); }
const char *ech_last_error(void) { return alien_last_error(); }
int64_t ech_result_at(const int64_t *out, size_t i) { return out[i]; }

/* Calls every export ECH_ITERS times, storing each result and an error-present flag, then the detach status. */
static void *ech_worker(void *arg) {
    int64_t *o = arg;
    for (int k = 0; k < ECH_ITERS; ++k, o += ECH_FIELDS) {
        o[0] = alndb_bench_pk_500k(5000, 20000);
        o[1] = alndb_bench_idx_50k(5000, 5000);
        o[2] = alndb_bench_graph_200k(1000, 4000);
        o[3] = alndb_bench_agg_ge(5000, 50000, 3);
        o[4] = alndb_wal_crc32c(4096);
        o[5] = alndb_validate_transfer(1000, 500, 300);
        o[6] = alien_last_error() != NULL;
    }
    *o = alien_lib_thread_detach();
    return NULL;
}

/* Starts up to n workers (each owning ECH_STRIDE slots of out), joins them and returns how many started. */
int32_t ech_run_threads(int32_t n, int64_t *out) {
    pthread_t th[ECH_MAX_THREADS];
    int32_t started = 0;
    if (n < 1 || n > ECH_MAX_THREADS || out == NULL) return -1;
    while (started < n && pthread_create(&th[started], NULL, ech_worker, out + (ptrdiff_t)started * ECH_STRIDE) == 0)
        started++;
    /* On join failure the caller cannot safely free the shared result buffer. */
    for (int32_t i = 0; i < started; ++i) if (pthread_join(th[i], NULL) != 0) abort();
    return started;
}
