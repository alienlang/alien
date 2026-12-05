/* tests/ml/fixtures/m10_ml_pool_stress.c -- Unit, race, wakeup, idle-CPU, and shutdown stress harness for RtPool.
 *
 * Build and run from the repo root (tests/ml/m10_ml_pool_stress_test.aln drives native, ASan+UBSan, and TSan):
 *   clang.par -std=c11 -O1 -g -fsanitize=thread -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
 *     -Iext/ml tests/ml/fixtures/m10_ml_pool_stress.c -o /tmp/pool_tsan -pthread -ldl -lm
 *   TSAN_OPTIONS=halt_on_error=1 /tmp/pool_tsan
 */
#define main alien_ml_rt_daemon_main
#include "alien_ml_rt.c"
#undef main

static int g_failures = 0;

#define CHECK(cond, msg)                                                              \
    do {                                                                              \
        if (!(cond)) {                                                                \
            fprintf(stderr, "[pool-stress] FAIL %s:%d: %s\n", __FILE__, __LINE__, msg); \
            g_failures++;                                                             \
        }                                                                             \
    } while (0)

static int64_t now_mono_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

static int64_t now_cpu_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

static void sleep_us(int64_t us) {
    if (us <= 0) return;
    struct timespec ts;
    ts.tv_sec = (time_t)(us / 1000000LL);
    ts.tv_nsec = (long)((us % 1000000LL) * 1000LL);
    nanosleep(&ts, NULL);
}

static void busy_us(int64_t us) {
    if (us <= 0) return;
    int64_t end = now_mono_ns() + us * 1000LL;
    while (now_mono_ns() < end) rt_cpu_relax();
}

typedef struct {
    uint64_t gen_seed;
    int expected_nt;
    int slow_tid;
    int64_t slow_us;
    uint64_t out[RT_POOL_MAX_THREADS];
    _Atomic int seen_count[RT_POOL_MAX_THREADS];
    _Atomic int bad_tid;
    _Atomic int bad_nt;
} VerifyCtx;

static uint64_t mix_u64(uint64_t seed, int tid, int nt) {
    uint64_t x = seed ^ ((uint64_t)(unsigned)tid * UINT64_C(0x9e3779b97f4a7c15)) ^
                 ((uint64_t)(unsigned)nt * UINT64_C(0xbf58476d1ce4e5b9));
    x ^= x >> 30;
    x *= UINT64_C(0xbf58476d1ce4e5b9);
    x ^= x >> 27;
    x *= UINT64_C(0x94d049bb133111eb);
    return x ^ (x >> 31);
}

static void verify_worker_fn(void *vctx, int tid, int nthreads) {
    VerifyCtx *c = (VerifyCtx *)vctx;
    if (tid < 0 || tid >= nthreads || nthreads > RT_POOL_MAX_THREADS) {
        atomic_fetch_add_explicit(&c->bad_tid, 1, memory_order_relaxed);
        return;
    }
    if (c->expected_nt > 0 && nthreads != c->expected_nt) {
        atomic_fetch_add_explicit(&c->bad_nt, 1, memory_order_relaxed);
    }
    if (c->slow_tid == tid && c->slow_us > 0) {
        sleep_us(c->slow_us);
    }
    /* Non-atomic write into tid's own output slot: proves release/acquire happens-before under TSan. */
    c->out[tid] = mix_u64(c->gen_seed, tid, nthreads);
    atomic_fetch_add_explicit(&c->seen_count[tid], 1, memory_order_relaxed);
}

static void check_dispatch(RtPool *p, int req_nt, int expected_nt, uint64_t seed,
                           int slow_tid, int64_t slow_us, const char *label) {
    VerifyCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.gen_seed = seed;
    ctx.expected_nt = expected_nt;
    ctx.slow_tid = slow_tid;
    ctx.slow_us = slow_us;

    rt_pool_run(p, req_nt, verify_worker_fn, &ctx);

    CHECK(atomic_load_explicit(&ctx.bad_tid, memory_order_relaxed) == 0, label);
    CHECK(atomic_load_explicit(&ctx.bad_nt, memory_order_relaxed) == 0, label);
    for (int t = 0; t < RT_POOL_MAX_THREADS; ++t) {
        int cnt = atomic_load_explicit(&ctx.seen_count[t], memory_order_relaxed);
        if (t < expected_nt) {
            CHECK(cnt == 1, label);
            CHECK(ctx.out[t] == mix_u64(seed, t, expected_nt), label);
        } else {
            CHECK(cnt == 0, label);
            CHECK(ctx.out[t] == 0u, label);
        }
    }
}

static void empty_fn(void *ctx, int tid, int nthreads) {
    (void)ctx; (void)tid; (void)nthreads;
}

static void test_edge_cases_and_lifecycle(void) {
    /* NULL pool, max_threads <= 1, NULL fn, destroy on uninitialized pool */
    VerifyCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.gen_seed = 0x12345u;
    ctx.expected_nt = 1;
    rt_pool_run(NULL, 8, verify_worker_fn, &ctx);
    CHECK(ctx.out[0] == mix_u64(0x12345u, 0, 1), "NULL pool runs inline");

    RtPool zero_pool;
    memset(&zero_pool, 0, sizeof(zero_pool));
    rt_pool_destroy(NULL);
    rt_pool_destroy(&zero_pool);
    rt_pool_run(&zero_pool, 8, NULL, NULL);
    CHECK(!zero_pool.initialized, "NULL fn does not initialize pool");

    check_dispatch(&zero_pool, 0, 1, 100u, -1, 0, "max_threads=0 inline");
    check_dispatch(&zero_pool, 1, 1, 101u, -1, 0, "max_threads=1 inline");
    CHECK(!zero_pool.initialized, "max_threads<=1 keeps pool lazy");

    /* Rapid init -> immediate destroy with 0 dispatches (verifies zero startup/shutdown hangs) */
    for (int r = 0; r < 30; ++r) {
        RtPool p;
        memset(&p, 0, sizeof(p));
        rt_pool_init(&p);
        CHECK(p.initialized && p.nthreads >= 1, "init sets initialized and nthreads");
        if (p.nworkers > 0) {
            CHECK(p.core != NULL && (((uintptr_t)p.core) % 64u) == 0u, "RtPoolCore is 64-byte aligned");
        }
        rt_pool_destroy(&p);
        CHECK(!p.initialized && p.core == NULL && p.nworkers == 0 && p.nthreads == 0, "destroy resets state");
        /* Idempotent double destroy */
        rt_pool_destroy(&p);
    }

    /* Re-init after destroy on the same RtPool struct */
    RtPool reuse;
    memset(&reuse, 0, sizeof(reuse));
    for (int cycle = 0; cycle < 8; ++cycle) {
        rt_pool_init(&reuse);
        int nt = reuse.nthreads;
        for (int i = 0; i < 20; ++i) {
            check_dispatch(&reuse, nt, nt, (uint64_t)(cycle * 100 + i + 1), -1, 0, "re-init cycle");
        }
        rt_pool_destroy(&reuse);
    }
}

/* Exercise the 56-bit packed generation boundary without 2^56 dispatches. */
static void test_generation_wrap(void) {
    RtPool p = {0};
    rt_pool_init(&p);
    if (p.nworkers > 0) {
        const int nt = p.nthreads;
        const uint64_t last_gen = UINT64_MAX >> 8;
        check_dispatch(&p, nt, nt, 70u, -1, 0, "generation 1 before rollover");
        p.core->cur_gen = last_gen - 1;
        check_dispatch(&p, 2, 2, 71u, -1, 0, "last packed generation");
        /* Fail promptly if workers report a truncated generation and the owner waits forever. */
        alarm(10);
        check_dispatch(&p, nt, nt, 72u, 1, 600, "first job after generation rollover");
        check_dispatch(&p, nt, nt, 73u, -1, 0, "second job after generation rollover");
        alarm(0);
    }
    rt_pool_destroy(&p);
}

static void test_spin_env_parsing(void) {
    char saved[64] = {0};
    bool had = false;
    const char *orig = getenv("ALIEN_ML_POOL_SPIN_US");
    if (orig) {
        snprintf(saved, sizeof(saved), "%s", orig);
        had = true;
    }

    setenv("ALIEN_ML_POOL_SPIN_US", "0", 1);
    CHECK(rt_pool_spin_us() == 0u, "ALIEN_ML_POOL_SPIN_US=0 disables spinning");
    CHECK(rt_pool_calibrate_spin_iters(0u) == 0, "0 us calibrates to 0 iters");

    setenv("ALIEN_ML_POOL_SPIN_US", "150", 1);
    CHECK(rt_pool_spin_us() == 150u, "ALIEN_ML_POOL_SPIN_US=150 parsed");
    CHECK(rt_pool_calibrate_spin_iters(150u) >= 1, "150 us calibrates >= 1 iter");

    setenv("ALIEN_ML_POOL_SPIN_US", "999999999999", 1);
    CHECK(rt_pool_spin_us() == RT_POOL_MAX_SPIN_US, "large spin_us clamped");

    setenv("ALIEN_ML_POOL_SPIN_US", "-5", 1);
    CHECK(rt_pool_spin_us() > 0u, "negative spin_us falls back to default");

    setenv("ALIEN_ML_POOL_SPIN_US", "notanumber", 1);
    CHECK(rt_pool_spin_us() > 0u, "non-numeric spin_us falls back to default");

    setenv("ALIEN_ML_POOL_SPIN_US", "", 1);
    CHECK(rt_pool_spin_us() > 0u, "empty spin_us falls back to default");

    if (had) setenv("ALIEN_ML_POOL_SPIN_US", saved, 1);
    else unsetenv("ALIEN_ML_POOL_SPIN_US");
}

static void test_burst_mixed_and_wakeup_torture(int burst_iters) {
    /* Allocate via calloc (like alien_ml_rt.c) to prove UBSan alignment cleanliness. */
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    CHECK(st != NULL, "calloc RtState");
    if (!st) return;

    rt_pool_init(&st->pool);
    int max_nt = st->pool.nthreads;
    CHECK(max_nt >= 1, "pool nthreads >= 1");

    /* 1. Every thread count 1..max_nt and oversized max_threads */
    for (int req = 1; req <= max_nt + 4; ++req) {
        int exp = req < max_nt ? req : max_nt;
        check_dispatch(&st->pool, req, exp, (uint64_t)(1000 + req), -1, 0, "all thread counts");
    }
    check_dispatch(&st->pool, 1000, max_nt, 1999u, -1, 0, "oversized max_threads");

    /* 2. High-frequency warm burst */
    for (int i = 0; i < burst_iters; ++i) {
        check_dispatch(&st->pool, max_nt, max_nt, (uint64_t)(2000 + i), -1, 0, "warm burst");
    }

    /* 3. Mixed nt sweep: sustained nt=2 lets workers 2..nt-1 park, then nt=max_nt wakes all */
    if (max_nt >= 3) {
        for (int i = 0; i < 40; ++i) {
            check_dispatch(&st->pool, 2, 2, (uint64_t)(10000 + i), -1, 0, "sustained nt=2");
            busy_us(20);
        }
        /* All higher workers have likely parked by now (800 us > 220 us). Wake them all! */
        for (int i = 0; i < 20; ++i) {
            int req = (i % 2 == 0) ? max_nt : (2 + (i % (max_nt - 1)));
            check_dispatch(&st->pool, req, req, (uint64_t)(11000 + i), -1, 0, "mixed nt wake");
        }
    }

    /* 4. Spin-to-park boundary torture: sweep gaps across 0..2000 us */
    const int64_t gaps[] = {0, 10, 50, 150, 200, 220, 250, 400, 1000, 2500};
    for (size_t g = 0; g < sizeof(gaps) / sizeof(gaps[0]); ++g) {
        int reps = gaps[g] >= 1000 ? 6 : 15;
        for (int r = 0; r < reps; ++r) {
            if (gaps[g] >= 400) sleep_us(gaps[g]);
            else busy_us(gaps[g]);
            check_dispatch(&st->pool, max_nt, max_nt, (uint64_t)(20000 + g * 100 + (size_t)r), -1, 0,
                           "spin-park boundary");
        }
    }

    /* 5. Main-thread barrier park torture: one slow worker forces main to exhaust spin+yield and park */
    if (max_nt >= 2) {
        for (int w = 1; w < max_nt; ++w) {
            check_dispatch(&st->pool, max_nt, max_nt, (uint64_t)(30000 + w), w, 600,
                           "slow worker forces main park");
        }
        /* Slow main chunk 0 while workers finish fast */
        check_dispatch(&st->pool, max_nt, max_nt, 30999u, 0, 600, "slow main chunk 0");
    }

    /* 6. Shutdown race torture across different post-burst gaps */
    rt_pool_destroy(&st->pool);
    const int64_t stop_gaps[] = {0, 20, 150, 220, 500, 2000};
    for (int round = 0; round < 36; ++round) {
        rt_pool_init(&st->pool);
        int n = round % 5;
        for (int j = 0; j < n; ++j) {
            check_dispatch(&st->pool, st->pool.nthreads, st->pool.nthreads,
                           (uint64_t)(40000 + round * 10 + j), -1, 0, "pre-shutdown dispatch");
        }
        int64_t gap = stop_gaps[(size_t)round % (sizeof(stop_gaps) / sizeof(stop_gaps[0]))];
        if (gap >= 500) sleep_us(gap);
        else busy_us(gap);
        rt_pool_destroy(&st->pool);
    }

    free(st);
}

static void test_gemm_bit_identical_and_idle_cpu(bool check_idle_cpu) {
    RtState *st = (RtState *)calloc(1, sizeof(RtState));
    CHECK(st != NULL, "calloc RtState gemm");
    if (!st) return;

    const int64_t M = 256, N = 256, K = 256;
    const size_t elems = (size_t)(M * N);
    float *A = (float *)malloc(elems * sizeof(float));
    float *B = (float *)malloc(elems * sizeof(float));
    float *C1 = (float *)calloc(elems, sizeof(float));
    float *C8 = (float *)calloc(elems, sizeof(float));
    CHECK(A && B && C1 && C8, "alloc GEMM buffers");
    if (A && B && C1 && C8) {
        for (size_t i = 0; i < elems; ++i) {
            A[i] = (float)((int)(i % 19u) - 9) * 0.05f;
            B[i] = (float)((int)((i * 7u + 3u) % 19u) - 9) * 0.05f;
        }
        /* Reference 1-thread GEMM */
        rt_gemm_block(DT_F32, A, B, C1, M, N, K, false, false, 0, M, 0, N, NULL);
        /* Multi-threaded RtPool GEMM */
        CHECK(rt_gemm_run(st, DT_F32, A, B, C8, M, N, K, false, false), "rt_gemm_run ok");
        CHECK(memcmp(C1, C8, elems * sizeof(float)) == 0, "GEMM 256^3 MT == 1T bitwise");
    }

    if (check_idle_cpu) {
        /* Warm burst, then wait 5 ms (> 0.25 ms default spin) and verify 0.0% idle CPU over 200 ms. */
        for (int i = 0; i < 300; ++i) rt_pool_run(&st->pool, st->pool.nthreads, empty_fn, NULL);
        sleep_us(5000);
        int64_t c0 = now_cpu_ns(), w0 = now_mono_ns();
        sleep_us(200000);
        int64_t c1 = now_cpu_ns(), w1 = now_mono_ns();
        double wall_ms = (double)(w1 - w0) / 1e6;
        double cpu_ms = (double)(c1 - c0) / 1e6;
        double pct = wall_ms > 0.0 ? (100.0 * cpu_ms / wall_ms) : 0.0;
        printf("[pool-stress] idle CPU over %.1f ms: %.3f ms (%.3f%%)\n", wall_ms, cpu_ms, pct);
        CHECK(pct < 2.0, "idle CPU drops to ~0% after spin window");
    }

    free(A);
    free(B);
    free(C1);
    free(C8);
    rt_pool_destroy(&st->pool);
    free(st);
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "--generation-wrap") == 0) {
        test_generation_wrap();
        if (g_failures != 0) return 1;
        printf("[pool-stress] PASS generation wrap\n");
        return 0;
    }
    int burst_iters = argc > 1 ? atoi(argv[1]) : 1500;
    if (burst_iters < 50) burst_iters = 50;
    bool check_idle = !(argc > 2 && strcmp(argv[2], "--no-idle") == 0);

    test_spin_env_parsing();
    test_edge_cases_and_lifecycle();
    test_generation_wrap();
    test_burst_mixed_and_wakeup_torture(burst_iters);
    test_gemm_bit_identical_and_idle_cpu(check_idle);

    if (g_failures != 0) {
        fprintf(stderr, "[pool-stress] FAILED (%d failure(s))\n", g_failures);
        return 1;
    }
    printf("[pool-stress] PASS m10_ml_pool_stress (burst=%d, spin_us=%llu)\n",
           burst_iters, (unsigned long long)rt_pool_spin_us());
    return 0;
}
