/* Mock engine of c_store_conformance_suite.aln. The shell runs an engine on a thread of its own, which is foreign to the suite's
 * Alien runtime. mock_serve_loop therefore lends its context to a suite thread and returns when that thread is done with it. */
#include "adm_core.h"
#include <pthread.h>

/* A cell of adm_test_threads.aln. Words: 0 context offered to a suite thread (0: none), 1 index of the last error, 2 finished
 * context (0: none), 3 serve loops in progress. All are read and written under the mutex. */
typedef struct HostCell {
    union { pthread_mutex_t mu; char room[64]; } m;
    union { pthread_cond_t cv; char room[64]; } c;
    int64_t w[8];
} HostCell;
static HostCell *g_cell;

static int32_t mock_ok(void) { return 0; }
static int64_t mock_profile(void) { return 1; }
static int32_t mock_init(void) {
    pthread_mutex_lock(&g_cell->m.mu); g_cell->w[1] = 0; pthread_mutex_unlock(&g_cell->m.mu);
    return 0;
}
static const char *mock_last_error(void) {
    static const char *const text[] = {NULL, "simulated alien trap", "mock resp missing"};
    pthread_mutex_lock(&g_cell->m.mu); int64_t e = g_cell->w[1]; pthread_mutex_unlock(&g_cell->m.mu);
    return e >= 0 && e < 3 ? text[e] : "unknown mock error";
}
static void await_word(int i, int64_t v) { while (g_cell->w[i] != v) pthread_cond_wait(&g_cell->c.cv, &g_cell->m.mu); }
static int64_t mock_serve_loop(void *ctx) {
    pthread_mutex_lock(&g_cell->m.mu);
    g_cell->w[3]++;
    await_word(0, 0);
    g_cell->w[0] = (int64_t)(intptr_t)ctx;
    pthread_cond_broadcast(&g_cell->c.cv);
    await_word(2, (int64_t)(intptr_t)ctx);
    g_cell->w[2] = 0; g_cell->w[3]--;
    pthread_cond_broadcast(&g_cell->c.cv);
    pthread_mutex_unlock(&g_cell->m.mu);
    return 0;
}
/* Called once, before any shell exists. */
const AdmEngineOps *conf_mock_ops(HostCell *cell) {
    static const AdmEngineOps ops = {mock_init, mock_ok, mock_ok, mock_last_error, mock_profile, mock_serve_loop};
    g_cell = cell;
    return &ops;
}
