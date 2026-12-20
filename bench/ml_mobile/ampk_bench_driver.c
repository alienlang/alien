/* Platform & ABI shim for the unified AMPK timing adapter (bench/ml_mobile/ampk_bench_driver.aln,
 * bench/ml_mobile/ampk_adapter_only.aln; docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 11.2-11.4).
 * Retains only OS-header primitives (clock_gettime/mach_absolute_time, getrusage, /proc/self/status,
 * Linux 10 ms pthread sampler, Apple Mach footprint/paging, O_NONBLOCK/fstat/pread, and ampk.h ABI).
 * Build with `-DAMPK_ADAPTER_ONLY` for an engine-free baseline linked with ampk_adapter_only.aln. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#if defined(__linux__) && !defined(__APPLE__)
#include <pthread.h>
#endif

#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <mach/mach_time.h>
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
extern int ampk_apple_paging_counters(uint64_t *pageins, uint64_t *faults, uint64_t *decomp, uint64_t *comp_bytes);
#endif

/* Exported shim prototypes (satisfy -Wmissing-prototypes / -Wstrict-prototypes). */
void ampk_bench_snap_mem(uint64_t *out10);

#if !defined(AMPK_ADAPTER_ONLY)
#include "ampk.h"
void *ampk_bench_sampler_start(void);
int ampk_bench_sampler_stop(void *h, uint64_t *out_peak);
uint64_t ampk_bench_mono_ns(void);
void ampk_bench_snap_paging(int64_t *out_ru4, uint64_t *out_ap5);
uint32_t ampk_bench_read_p_cap(const char *path);
int ampk_bench_open(const char *path, uint32_t threads, uint32_t weights, uint32_t backend, uint32_t metal_policy,
                    const char *force_tier, uint64_t ceiling, uint32_t disable_pinning, void **out_m, char *err_buf,
                    size_t err_cap);
int ampk_bench_sample_greedy(void *m, int32_t *out_tok);

_Static_assert(AMPK_OK == 0, "AMPK_OK ABI pin");
_Static_assert(sizeof(ampk_err) <= 32u, "ampk_err size pin");
_Static_assert(AMPK_WEIGHTS_COPY == 0 && AMPK_WEIGHTS_MAP == 1, "AMPK_WEIGHTS ABI pin");
_Static_assert(AMPK_BACKEND_AUTO == 0 && AMPK_BACKEND_CPU == 1 && AMPK_BACKEND_METAL_PREFERRED == 2 &&
                   AMPK_BACKEND_METAL_REQUIRED == 3,
               "AMPK_BACKEND ABI pin");
_Static_assert(AMPK_METAL_POLICY_ANY == 0 && AMPK_METAL_POLICY_STRICT_ONLY == 1, "AMPK_METAL_POLICY ABI pin");
_Static_assert(AMPK_MTL_PROF_NONE == 0 && AMPK_MTL_PROF_STRICT == 1 && AMPK_MTL_PROF_FTZ_V1 == 2,
               "AMPK_MTL_PROF ABI pin");

/* Compile-time signature pins matching the direct extern-c declarations in ampk_bench_driver.aln. */
static void ampk_bench_abi_pins(void) {
    int (*p_pre)(ampk_model *, const int32_t *, int32_t, ampk_err *) = ampk_prefill;
    int (*p_app)(ampk_model *, int32_t, ampk_err *) = ampk_append;
    int (*p_rst)(ampk_model *, int32_t, ampk_err *) = ampk_reset;
    const float *(*p_log)(const ampk_model *, int32_t *) = ampk_logits;
    uint32_t (*p_prf)(const ampk_model *) = ampk_metal_active_profile;
    void (*p_cls)(ampk_model *) = ampk_close;
    (void)p_pre; (void)p_app; (void)p_rst; (void)p_log; (void)p_prf; (void)p_cls;
}
#endif

#if defined(__linux__) && !defined(__APPLE__)
static int parse_status_kb(const char *buf, const char *key, uint64_t *out) {
    size_t kl = strlen(key);
    const char *p = buf;
    while (*p) {
        if (strncmp(p, key, kl) == 0) {
            p += kl;
            while (*p == ' ' || *p == '\t') p++;
            if (*p < '0' || *p > '9') return 0;
            uint64_t kb = 0u;
            while (*p >= '0' && *p <= '9') {
                uint64_t d = (uint64_t)(*p - '0');
                if (kb > (UINT64_MAX - d) / 10u) return 0;
                kb = kb * 10u + d;
                p++;
            }
            if (kb > UINT64_MAX / 1024ull) return 0;
            *out = kb * 1024ull;
            return 1;
        }
        while (*p && *p != '\n') p++;
        if (*p == '\n') p++;
    }
    return 0;
}

#if !defined(AMPK_ADAPTER_ONLY)
static int read_linux_anon_swap(uint64_t *out_anon_swap) {
    FILE *f = fopen("/proc/self/status", "r");
    if (!f) return 0;
    char buf[8192];
    size_t n = fread(buf, 1u, sizeof(buf) - 1u, f);
    fclose(f);
    buf[n] = '\0';
    uint64_t anon = 0u, swp = 0u;
    if (parse_status_kb(buf, "RssAnon:", &anon) && parse_status_kb(buf, "VmSwap:", &swp) &&
        anon <= UINT64_MAX - swp) {
        *out_anon_swap = anon + swp;
        return 1;
    }
    return 0;
}

typedef struct {
    _Atomic int stop;
    _Atomic int ok;
    _Atomic uint64_t peak;
    pthread_t th;
    int started;
} anon_sampler;

static void *anon_sampler_fn(void *arg) {
    anon_sampler *s = (anon_sampler *)arg;
    struct timespec ts = {0, 10000000L}; /* 10 ms sampling cadence (Section 7.4 / 11.3) */
    while (!atomic_load_explicit(&s->stop, memory_order_relaxed)) {
        uint64_t v = 0u;
        if (read_linux_anon_swap(&v)) {
            atomic_store_explicit(&s->ok, 1, memory_order_relaxed);
            uint64_t cur = atomic_load_explicit(&s->peak, memory_order_relaxed);
            if (v > cur) atomic_store_explicit(&s->peak, v, memory_order_relaxed);
        }
        nanosleep(&ts, NULL);
    }
    return NULL;
}
#endif
#endif

/* Fill out10[0..9]: hwm_ok, anon_ok, file_ok, phys_ok, peak_ok, vm_hwm, rss_anon_swap, rss_file, phys_cur, phys_peak. */
void ampk_bench_snap_mem(uint64_t *out10) {
    if (!out10) return;
    memset(out10, 0, 10u * sizeof(uint64_t));
#if defined(__APPLE__)
    int pk = 0;
    out10[3] = (uint64_t)(ampk_apple_phys_footprint(&out10[8], &out10[9], &pk) != 0);
    out10[4] = (uint64_t)(pk != 0);
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0 && ru.ru_maxrss >= 0) {
        out10[0] = 1u;
        out10[5] = (uint64_t)ru.ru_maxrss;
    }
#elif defined(__linux__)
    FILE *f = fopen("/proc/self/status", "r");
    if (f) {
        char buf[8192];
        size_t n = fread(buf, 1u, sizeof(buf) - 1u, f);
        fclose(f);
        buf[n] = '\0';
        uint64_t anon = 0u, swp = 0u;
        out10[0] = (uint64_t)parse_status_kb(buf, "VmHWM:", &out10[5]);
        if (parse_status_kb(buf, "RssAnon:", &anon) && parse_status_kb(buf, "VmSwap:", &swp) &&
            anon <= UINT64_MAX - swp) {
            out10[1] = 1u;
            out10[6] = anon + swp;
        }
        out10[2] = (uint64_t)parse_status_kb(buf, "RssFile:", &out10[7]);
    }
#endif
}

#if !defined(AMPK_ADAPTER_ONLY)
void *ampk_bench_sampler_start(void) {
    (void)ampk_bench_abi_pins;
#if defined(__linux__) && !defined(__APPLE__)
    anon_sampler *s = (anon_sampler *)calloc(1u, sizeof(*s));
    if (!s) return NULL;
    uint64_t v = 0u;
    if (read_linux_anon_swap(&v)) { atomic_store(&s->ok, 1); atomic_store(&s->peak, v); }
    if (pthread_create(&s->th, NULL, anon_sampler_fn, s) == 0) s->started = 1;
    return s;
#else
    return NULL;
#endif
}

int ampk_bench_sampler_stop(void *h, uint64_t *out_peak) {
    if (out_peak) *out_peak = 0u;
#if defined(__linux__) && !defined(__APPLE__)
    anon_sampler *s = (anon_sampler *)h;
    if (!s) return 0;
    atomic_store_explicit(&s->stop, 1, memory_order_relaxed);
    if (s->started) pthread_join(s->th, NULL);
    uint64_t v = 0u;
    if (read_linux_anon_swap(&v)) {
        atomic_store(&s->ok, 1);
        if (v > atomic_load(&s->peak)) atomic_store(&s->peak, v);
    }
    int ok = s->started ? atomic_load(&s->ok) : 0;
    if (out_peak) *out_peak = atomic_load(&s->peak);
    free(s);
    return ok;
#else
    (void)h;
    return 0;
#endif
}

uint64_t ampk_bench_mono_ns(void) {
#if defined(__APPLE__)
    static mach_timebase_info_data_t tb = {0u, 0u};
    if (tb.denom == 0u) mach_timebase_info(&tb);
    return (uint64_t)(((__uint128_t)mach_absolute_time() * tb.numer) / tb.denom);
#else
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
#endif
}

void ampk_bench_snap_paging(int64_t *out_ru4, uint64_t *out_ap5) {
    if (!out_ru4 || !out_ap5) return;
    memset(out_ru4, 0, 4u * sizeof(int64_t));
    memset(out_ap5, 0, 5u * sizeof(uint64_t));
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        out_ru4[0] = 1;
        out_ru4[1] = (int64_t)ru.ru_minflt;
        out_ru4[2] = (int64_t)ru.ru_majflt;
        out_ru4[3] = (int64_t)ru.ru_inblock;
    }
#if defined(__APPLE__)
    out_ap5[0] = (uint64_t)(ampk_apple_paging_counters(&out_ap5[1], &out_ap5[2], &out_ap5[3], &out_ap5[4]) != 0);
#endif
}

uint32_t ampk_bench_read_p_cap(const char *path) {
    if (!path) return 0u;
#ifdef O_CLOEXEC
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
#else
    int fd = open(path, O_RDONLY | O_NONBLOCK);
#endif
    if (fd < 0) return 0u;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { close(fd); return 0u; }
    uint8_t b[4] = {0u, 0u, 0u, 0u};
    size_t got = 0u;
    while (got < 4u) {
        ssize_t r = pread(fd, b + got, 4u - got, (off_t)(640L + 72L + (long)got));
        if (r < 0) { if (errno == EINTR) continue; close(fd); return 0u; }
        if (r == 0) { close(fd); return 0u; }
        got += (size_t)r;
    }
    close(fd);
    return (uint32_t)b[0] | ((uint32_t)b[1] << 8) | ((uint32_t)b[2] << 16) | ((uint32_t)b[3] << 24);
}

static int is_physical_ios(void) {
#if defined(__APPLE__) && defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && \
    !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    return 1;
#else
    return 0;
#endif
}

int ampk_bench_open(const char *path, uint32_t threads, uint32_t weights, uint32_t backend, uint32_t metal_policy,
                    const char *force_tier, uint64_t ceiling, uint32_t disable_pinning, void **out_m, char *err_buf,
                    size_t err_cap) {
    if (out_m) *out_m = NULL;
    if (!path || !out_m) return AMPK_ERR_ARG;
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = threads;
    opts.weights = weights;
    opts.backend = backend;
    opts.metal_profile_policy = metal_policy;
    opts.force_tier = (force_tier && force_tier[0] != '\0') ? force_tier : NULL;
    opts.memory_ceiling = ceiling;
    opts.disable_thread_pinning = disable_pinning ? 1u : 0u;
    opts.disable_avail_check = is_physical_ios() ? 0u : 1u;
    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    int rc = ampk_open_path(path, &opts, &m, &err);
    *out_m = (void *)m;
    if (rc != AMPK_OK && err_buf && err_cap > 0u) {
        const char *msg = err.message ? err.message : "unknown";
        size_t n = strlen(msg);
        if (n >= err_cap) n = err_cap - 1u;
        memcpy(err_buf, msg, n);
        err_buf[n] = '\0';
    }
    return rc;
}

int ampk_bench_sample_greedy(void *m, int32_t *out_tok) {
    if (!m || !out_tok) return AMPK_ERR_ARG;
    ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};
    ampk_err err = {0, NULL};
    return ampk_sample((ampk_model *)m, &samp, out_tok, &err);
}
#endif

/* iOS library-mode targets omit Alien _main; bridge to the exported Pure-Alien C entrypoint. */
#if (defined(__APPLE__) && defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(AMPK_BENCH_LIB_MAIN)
extern int32_t alien_lib_init(void);
extern int32_t alien_lib_shutdown(void);
#if defined(AMPK_ADAPTER_ONLY)
extern int32_t ampk_bench_adapter_only_run(void);
int main(int argc, char **argv) {
    (void)argc; (void)argv;
    if (alien_lib_init() != 0) return 1;
    int rc = (int)ampk_bench_adapter_only_run();
    (void)alien_lib_shutdown();
    return rc;
}
#else
extern int32_t ampk_bench_driver_run(int32_t argc, void *argv);
int main(int argc, char **argv) {
    if (alien_lib_init() != 0) return 1;
    int rc = (int)ampk_bench_driver_run((int32_t)argc, (void *)argv);
    (void)alien_lib_shutdown();
    return rc;
}
#endif
#endif
