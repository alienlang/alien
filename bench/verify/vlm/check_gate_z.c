/* GPU-Free Whitebox Verification for `bench/ml/vlm/gate_z_preload.c`.
 * Build modes:
 *  -DVLM_GATE_Z_MOCK_NEXT : builds shared library providing the 8 "next" CUDA allocation symbols.
 *  -DVLM_GATE_Z_NO_NEXT   : runs without any next library and asserts all 8 hooks fail closed with rc=3.
 *  (default)              : runs 8 threads x 2000 iterations across all 8 hooks (TSan-clean, 128,000 counts)
 *                           plus disarm/re-arm reset verification.
 */
#include <stddef.h>
#include <stdint.h>

#ifdef VLM_GATE_Z_MOCK_NEXT

int cudaMalloc(void **p, size_t sz) { (void)sz; if (p) *p = (void *)0x1000; return 0; }
int cudaMallocAsync(void **p, size_t sz, void *st) { (void)sz; (void)st; if (p) *p = (void *)0x1000; return 0; }
int cudaMallocManaged(void **p, size_t sz, unsigned int fl) { (void)sz; (void)fl; if (p) *p = (void *)0x1000; return 0; }
int cudaHostAlloc(void **p, size_t sz, unsigned int fl) { (void)sz; (void)fl; if (p) *p = (void *)0x1000; return 0; }
int cudaMallocHost(void **p, size_t sz) { (void)sz; if (p) *p = (void *)0x1000; return 0; }
int cuMemAlloc_v2(unsigned long long *p, size_t sz) { (void)sz; if (p) *p = 0x1000ULL; return 0; }
int cuMemCreate(unsigned long long *h, size_t sz, const void *prop, unsigned long long fl) {
    (void)sz; (void)prop; (void)fl; if (h) *h = 1ULL; return 0;
}
int cuMemMap(unsigned long long ptr, size_t sz, size_t off, unsigned long long h, unsigned long long fl) {
    (void)ptr; (void)sz; (void)off; (void)h; (void)fl; return 0;
}

#else

#include <pthread.h>
#include <stdio.h>

extern void vlm_gate_z_arm(int on);
extern void vlm_gate_z_hook_counts(uint64_t out[8]);
extern uint64_t vlm_gate_z_counts(uint64_t *dev, uint64_t *pin, uint64_t *drv);

extern int cudaMalloc(void **p, size_t sz);
extern int cudaMallocAsync(void **p, size_t sz, void *st);
extern int cudaMallocManaged(void **p, size_t sz, unsigned int fl);
extern int cudaHostAlloc(void **p, size_t sz, unsigned int fl);
extern int cudaMallocHost(void **p, size_t sz);
extern int cuMemAlloc_v2(unsigned long long *p, size_t sz);
extern int cuMemCreate(unsigned long long *h, size_t sz, const void *prop, unsigned long long fl);
extern int cuMemMap(unsigned long long ptr, size_t sz, size_t off, unsigned long long h, unsigned long long fl);

#ifdef VLM_GATE_Z_NO_NEXT

int main(void) {
    void *p = NULL;
    unsigned long long u = 0ULL;
    vlm_gate_z_arm(1);
    int rcs[8] = {
        cudaMalloc(&p, 16u),
        cudaMallocAsync(&p, 16u, NULL),
        cudaMallocManaged(&p, 16u, 0u),
        cudaHostAlloc(&p, 16u, 0u),
        cudaMallocHost(&p, 16u),
        cuMemAlloc_v2(&u, 16u),
        cuMemCreate(&u, 16u, NULL, 0ULL),
        cuMemMap(0ULL, 16u, 0u, 0ULL, 0ULL)
    };
    for (int i = 0; i < 8; ++i) {
        if (rcs[i] != 3) {
            fprintf(stderr, "[FAIL] gate_z no-next hook[%d]: got=%d want=3\n", i, rcs[i]);
            return 1;
        }
    }
    uint64_t dev = 99, pin = 99, drv = 99;
    if (vlm_gate_z_counts(&dev, &pin, &drv) != 0ULL) {
        fprintf(stderr, "[FAIL] gate_z no-next counts non-zero\n");
        return 1;
    }
    printf("[OK] AlienVLM gate_z_preload NULL-next fail-closed: 8/8 hooks returned rc=3\n");
    return 0;
}

#else

#define NTHREADS 8
#define NITERS 2000

static void *worker(void *arg) {
    int *fail = (int *)arg;
    void *p = NULL;
    unsigned long long u = 0ULL;
    for (int i = 0; i < NITERS; ++i) {
        if (cudaMalloc(&p, 16u) != 0 ||
            cudaMallocAsync(&p, 16u, NULL) != 0 ||
            cudaMallocManaged(&p, 16u, 0u) != 0 ||
            cudaHostAlloc(&p, 16u, 0u) != 0 ||
            cudaMallocHost(&p, 16u) != 0 ||
            cuMemAlloc_v2(&u, 16u) != 0 ||
            cuMemCreate(&u, 16u, NULL, 0ULL) != 0 ||
            cuMemMap(0ULL, 16u, 0u, 0ULL, 0ULL) != 0) {
            *fail = 1;
            return NULL;
        }
    }
    return NULL;
}

int main(void) {
    vlm_gate_z_arm(1);
    pthread_t th[NTHREADS];
    int fails[NTHREADS] = {0};
    for (int t = 0; t < NTHREADS; ++t) {
        if (pthread_create(&th[t], NULL, worker, &fails[t]) != 0) {
            fprintf(stderr, "[FAIL] gate_z pthread_create\n");
            return 1;
        }
    }
    for (int t = 0; t < NTHREADS; ++t) {
        pthread_join(th[t], NULL);
        if (fails[t]) {
            fprintf(stderr, "[FAIL] gate_z worker[%d] saw non-zero rc\n", t);
            return 1;
        }
    }
    uint64_t h[8] = {0};
    vlm_gate_z_hook_counts(h);
    const uint64_t want_each = (uint64_t)NTHREADS * (uint64_t)NITERS;
    for (int i = 0; i < 8; ++i) {
        if (h[i] != want_each) {
            fprintf(stderr, "[FAIL] gate_z hook[%d]: got=%llu want=%llu\n",
                    i, (unsigned long long)h[i], (unsigned long long)want_each);
            return 1;
        }
    }
    uint64_t dev = 0, pin = 0, drv = 0;
    uint64_t tot = vlm_gate_z_counts(&dev, &pin, &drv);
    if (tot != 8ULL * want_each || dev != 3ULL * want_each ||
        pin != 2ULL * want_each || drv != 3ULL * want_each) {
        fprintf(stderr, "[FAIL] gate_z totals mismatch: tot=%llu dev=%llu pin=%llu drv=%llu\n",
                (unsigned long long)tot, (unsigned long long)dev,
                (unsigned long long)pin, (unsigned long long)drv);
        return 1;
    }

    /* Disarm stops counting; re-arm resets all counters to 0 */
    vlm_gate_z_arm(0);
    void *p = NULL;
    if (cudaMalloc(&p, 32u) != 0) return 1;
    if (vlm_gate_z_counts(NULL, NULL, NULL) != 8ULL * want_each) {
        fprintf(stderr, "[FAIL] gate_z counted while disarmed\n");
        return 1;
    }
    vlm_gate_z_arm(1);
    if (vlm_gate_z_counts(NULL, NULL, NULL) != 0ULL) {
        fprintf(stderr, "[FAIL] gate_z re-arm did not reset counts\n");
        return 1;
    }
    printf("[OK] AlienVLM gate_z_preload MT stress: 8/8 hooks x %llu calls = %llu (disarm/re-arm OK)\n",
           (unsigned long long)want_each, (unsigned long long)tot);
    return 0;
}

#endif
#endif
