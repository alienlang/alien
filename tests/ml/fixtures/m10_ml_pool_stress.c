/* tests/ml/fixtures/m10_ml_pool_stress.c -- Razor-thin C11 ABI bridge for m10_ml_pool_stress.aln.
 * Provides RtPool/RtState lifecycle, TSan-visible atomic worker callback, and GEMM entrypoints. */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

typedef struct {
    uint64_t gen_seed; int expected_nt; int slow_tid; int64_t slow_us;
    uint64_t out[RT_POOL_MAX_THREADS];
    _Atomic int seen[RT_POOL_MAX_THREADS];
    _Atomic int bad_tid, bad_nt;
} VerifyCtx;

int64_t ps_now_mono_ns(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000000000LL + t.tv_nsec; }
int64_t ps_now_cpu_ns(void) { struct timespec t; clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t); return (int64_t)t.tv_sec * 1000000000LL + t.tv_nsec; }
void ps_sleep_us(int64_t us) { if (us <= 0) return; struct timespec t = {(time_t)(us / 1000000LL), (long)((us % 1000000LL) * 1000LL)}; nanosleep(&t, NULL); }
void ps_busy_us(int64_t us) { if (us <= 0) return; int64_t end = ps_now_mono_ns() + us * 1000LL; while (ps_now_mono_ns() < end) rt_cpu_relax(); }

uint64_t ps_mix_u64(uint64_t seed, int tid, int nt) {
    uint64_t x = seed ^ ((uint64_t)(unsigned)tid * UINT64_C(0x9e3779b97f4a7c15)) ^ ((uint64_t)(unsigned)nt * UINT64_C(0xbf58476d1ce4e5b9));
    x = (x ^ (x >> 30)) * UINT64_C(0xbf58476d1ce4e5b9);
    x = (x ^ (x >> 27)) * UINT64_C(0x94d049bb133111eb);
    return x ^ (x >> 31);
}

static void verify_worker_fn(void *v, int tid, int nt) {
    VerifyCtx *c = (VerifyCtx *)v;
    if (tid < 0 || tid >= nt || nt > RT_POOL_MAX_THREADS) { atomic_fetch_add_explicit(&c->bad_tid, 1, memory_order_relaxed); return; }
    if (c->expected_nt > 0 && nt != c->expected_nt) atomic_fetch_add_explicit(&c->bad_nt, 1, memory_order_relaxed);
    if (c->slow_tid == tid && c->slow_us > 0) ps_sleep_us(c->slow_us);
    c->out[tid] = ps_mix_u64(c->gen_seed, tid, nt);
    atomic_fetch_add_explicit(&c->seen[tid], 1, memory_order_relaxed);
}
static void empty_fn(void *ctx, int tid, int nt) { (void)ctx; (void)tid; (void)nt; }

int ps_max_threads(void) { return RT_POOL_MAX_THREADS; }
uint64_t ps_max_spin_us(void) { return RT_POOL_MAX_SPIN_US; }
uint64_t ps_spin_us(void) { return rt_pool_spin_us(); }
int64_t ps_cal_spin(uint64_t us) { return (int64_t)rt_pool_calibrate_spin_iters(us); }
void *ps_pool_alloc(void) { return calloc(1, sizeof(RtPool)); }
void *ps_state_alloc(void) { return calloc(1, sizeof(RtState)); }
void *ps_state_pool(void *st) { return &((RtState *)st)->pool; }
void ps_pool_init(void *p) { rt_pool_init((RtPool *)p); }
void ps_pool_destroy(void *p) { rt_pool_destroy((RtPool *)p); }
void ps_pool_run_null(void *p, int req) { rt_pool_run((RtPool *)p, req, NULL, NULL); }
void ps_pool_run_empty(void *p, int req) { rt_pool_run((RtPool *)p, req, empty_fn, NULL); }
void ps_pool_set_gen(void *p, uint64_t g) { ((RtPool *)p)->core->cur_gen = g; }

void ps_pool_info(void *vp, int *out4, uint64_t *core_addr) {
    RtPool *p = (RtPool *)vp;
    out4[0] = p->initialized ? 1 : 0; out4[1] = p->nthreads; out4[2] = p->nworkers; out4[3] = p->core ? 1 : 0;
    *core_addr = (uint64_t)(uintptr_t)p->core;
}

void ps_dispatch(void *vp, int req, int exp, uint64_t seed, int stid, int64_t sus, uint64_t *ov, int *sc, int *bad2) {
    VerifyCtx ctx; memset(&ctx, 0, sizeof(ctx));
    ctx.gen_seed = seed; ctx.expected_nt = exp; ctx.slow_tid = stid; ctx.slow_us = sus;
    rt_pool_run((RtPool *)vp, req, verify_worker_fn, &ctx);
    bad2[0] = atomic_load_explicit(&ctx.bad_tid, memory_order_relaxed);
    bad2[1] = atomic_load_explicit(&ctx.bad_nt, memory_order_relaxed);
    for (int t = 0; t < RT_POOL_MAX_THREADS; ++t) {
        sc[t] = atomic_load_explicit(&ctx.seen[t], memory_order_relaxed);
        ov[t] = ctx.out[t];
    }
}

void ps_gemm_ref(const float *a, const float *b, float *c, int64_t m, int64_t n, int64_t k) {
    rt_gemm_block(DT_F32, a, b, c, m, n, k, false, false, 0, m, 0, n, NULL);
}
int ps_gemm_run(void *st, const float *a, const float *b, float *c, int64_t m, int64_t n, int64_t k) {
    return rt_gemm_run((RtState *)st, DT_F32, a, b, c, m, n, k, false, false) ? 1 : 0;
}
