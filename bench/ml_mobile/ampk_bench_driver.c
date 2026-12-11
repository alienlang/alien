/* Unified AMPK timing adapter for Linux, macOS, iOS and Android (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 11.2, 11.3 and 11.4). Measures raw timings only (no verdicts or headlines):
 *   - Build with `-DAMPK_ADAPTER_ONLY` for an engine-free baseline executable.
 *   - Cold vs warm TTFT (warm runs warm-up + reset + empty-cache parity probe BEFORE the timed run,
 *     so zero verification work leaks into bridge or decode).
 *   - Separate prefill_ns (prefill_tok_s emitted in warm mode only, null in cold mode).
 *   - Per-interval paging counters (prefill, ttft, bridge, decode: minflt/majflt/inblock + Apple
 *     pageins/faults/decompressions/compressed_delta), 10 ms sampled RssAnon+VmSwap peak on Linux/
 *     Android with explicit counter source labels, prefill_chunks/logits counters, and pass trace. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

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

#if !defined(AMPK_ADAPTER_ONLY)
#include "ampk.h"
#endif

typedef struct {
    int ru_ok;
    int64_t minflt;
    int64_t majflt;
    int64_t inblock;
    int ap_ok;
    uint64_t ap_pageins;
    uint64_t ap_faults;
    uint64_t ap_decomp;
    uint64_t ap_comp_bytes;
} paging_snap;

typedef struct {
    int hwm_ok;
    int anon_ok;
    int file_ok;
    int phys_ok;
    int peak_ok;
    uint64_t vm_hwm;
    uint64_t rss_anon_swap;
    uint64_t rss_file;
    uint64_t phys_cur;
    uint64_t phys_peak;
} mem_snap;

typedef struct {
    int32_t pos;
    const char *interval;
    uint64_t start_ns;
    uint64_t end_ns;
} pass_rec;

typedef struct {
    const char *model_path;
    const char *mode;
    const char *weights_str;
    const char *backend_str;
    const char *metal_policy_str;
    const char *force_tier;
    int adapter_only;
    int disable_pinning;
    uint32_t threads;
    uint64_t ceiling;
    int32_t gen_tokens;
    int32_t eos_id;
    int32_t prompt[1024];
    int32_t n_prompt;
    int32_t fixed[1024];
    int32_t n_fixed;
} bench_cfg;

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
    if (parse_status_kb(buf, "RssAnon:", &anon) && parse_status_kb(buf, "VmSwap:", &swp)) {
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

static void anon_sampler_start(anon_sampler *s) {
    memset(s, 0, sizeof(*s));
    uint64_t v = 0u;
    if (read_linux_anon_swap(&v)) { atomic_store(&s->ok, 1); atomic_store(&s->peak, v); }
    if (pthread_create(&s->th, NULL, anon_sampler_fn, s) == 0) s->started = 1;
}

static void anon_sampler_stop(anon_sampler *s, uint64_t *out_peak, int *out_ok) {
    atomic_store_explicit(&s->stop, 1, memory_order_relaxed);
    if (s->started) pthread_join(s->th, NULL);
    uint64_t v = 0u;
    if (read_linux_anon_swap(&v)) {
        atomic_store(&s->ok, 1);
        if (v > atomic_load(&s->peak)) atomic_store(&s->peak, v);
    }
    *out_ok = atomic_load(&s->ok);
    *out_peak = atomic_load(&s->peak);
}
#endif
#endif

static mem_snap snap_mem(void) {
    mem_snap ms;
    memset(&ms, 0, sizeof(ms));
#if defined(__APPLE__)
    ms.phys_ok = ampk_apple_phys_footprint(&ms.phys_cur, &ms.phys_peak, &ms.peak_ok);
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) { ms.hwm_ok = 1; ms.vm_hwm = (uint64_t)ru.ru_maxrss; }
#elif defined(__linux__)
    FILE *f = fopen("/proc/self/status", "r");
    if (f) {
        char buf[8192];
        size_t n = fread(buf, 1u, sizeof(buf) - 1u, f);
        fclose(f);
        buf[n] = '\0';
        uint64_t anon = 0u, swp = 0u;
        ms.hwm_ok = parse_status_kb(buf, "VmHWM:", &ms.vm_hwm);
        if (parse_status_kb(buf, "RssAnon:", &anon) && parse_status_kb(buf, "VmSwap:", &swp)) {
            ms.anon_ok = 1;
            ms.rss_anon_swap = anon + swp;
        }
        ms.file_ok = parse_status_kb(buf, "RssFile:", &ms.rss_file);
    }
#endif
    return ms;
}

static void print_u64_opt(int ok, uint64_t v) {
    if (ok) printf("%llu", (unsigned long long)v);
    else printf("null");
}

static void print_mem_json(const mem_snap *ms, const char *anon_src) {
    printf("{\"vm_hwm\":"); print_u64_opt(ms->hwm_ok, ms->vm_hwm);
    printf(",\"vm_hwm_source\":%s", ms->hwm_ok ? "\"kernel_hwm\"" : "null");
    printf(",\"rss_anon_swap\":"); print_u64_opt(ms->anon_ok, ms->rss_anon_swap);
    printf(",\"rss_anon_swap_peak_source\":%s", (ms->anon_ok && anon_src) ? anon_src : "null");
    printf(",\"rss_file\":"); print_u64_opt(ms->file_ok, ms->rss_file);
    printf(",\"phys_cur\":"); print_u64_opt(ms->phys_ok, ms->phys_cur);
    printf(",\"phys_peak\":"); print_u64_opt(ms->peak_ok, ms->phys_peak);
    printf(",\"phys_peak_source\":%s}", ms->peak_ok ? "\"kernel_hwm\"" : "null");
}

#if !defined(AMPK_ADAPTER_ONLY)
static uint64_t mono_ns(void) {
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

static paging_snap snap_paging(void) {
    paging_snap p;
    memset(&p, 0, sizeof(p));
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        p.ru_ok = 1;
        p.minflt = (int64_t)ru.ru_minflt;
        p.majflt = (int64_t)ru.ru_majflt;
        p.inblock = (int64_t)ru.ru_inblock;
    }
#if defined(__APPLE__)
    p.ap_ok = ampk_apple_paging_counters(&p.ap_pageins, &p.ap_faults, &p.ap_decomp, &p.ap_comp_bytes);
#endif
    return p;
}

static uint32_t read_pkg_p_cap(const char *path) {
#ifdef O_CLOEXEC
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
#else
    int fd = open(path, O_RDONLY | O_NONBLOCK);
#endif
    if (fd < 0) return 0u;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) { close(fd); return 0u; }
    FILE *f = fdopen(fd, "rb");
    if (!f) { close(fd); return 0u; }
    uint8_t b[4] = {0u, 0u, 0u, 0u};
    int ok = (fseek(f, 640L + 72L, SEEK_SET) == 0 && fread(b, 1u, 4u, f) == 4u);
    fclose(f);
    if (!ok) return 0u;
    return (uint32_t)b[0] | ((uint32_t)b[1] << 8) | ((uint32_t)b[2] << 16) | ((uint32_t)b[3] << 24);
}

static int parse_u64_strict(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
    if (!s || *s < '0' || *s > '9') return 0;
    errno = 0;
    char *end = NULL;
    unsigned long long v = strtoull(s, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v < lo || v > hi) return 0;
    *out = (uint64_t)v;
    return 1;
}

static int parse_csv_i32(const char *s, int32_t *out, int32_t cap) {
    int32_t n = 0;
    const char *p = s;
    if (!p || *p < '0' || *p > '9') return -1;
    while (*p) {
        if (n >= cap || *p < '0' || *p > '9') return -1;
        errno = 0;
        char *end = NULL;
        long v = strtol(p, &end, 10);
        if (errno != 0 || end == p || v < 0 || v > INT32_MAX) return -1;
        out[n++] = (int32_t)v;
        p = end;
        if (*p == ',') { p++; if (*p < '0' || *p > '9') return -1; }
        else if (*p != '\0') return -1;
    }
    return n;
}

static int parse_args(int argc, char **argv, bench_cfg *c) {
    memset(c, 0, sizeof(*c));
    c->mode = "warm";
    c->weights_str = "copy";
    c->backend_str = "auto";
    c->metal_policy_str = "any";
    c->force_tier = NULL;
    c->threads = 2u;
    c->ceiling = 512ull * 1024ull * 1024ull;
    c->gen_tokens = 8;
    c->eos_id = -1;
    for (int i = 1; i < argc; i++) {
        uint64_t uv = 0u;
        if (strcmp(argv[i], "--adapter-only") == 0) c->adapter_only = 1;
        else if (strcmp(argv[i], "--disable-pinning") == 0) c->disable_pinning = 1;
        else if (strcmp(argv[i], "--model") == 0 && i + 1 < argc) c->model_path = argv[++i];
        else if (strcmp(argv[i], "--mode") == 0 && i + 1 < argc) {
            c->mode = argv[++i];
            if (strcmp(c->mode, "warm") != 0 && strcmp(c->mode, "cold") != 0) return -1;
        } else if (strcmp(argv[i], "--weights") == 0 && i + 1 < argc) {
            c->weights_str = argv[++i];
            if (strcmp(c->weights_str, "copy") != 0 && strcmp(c->weights_str, "map") != 0) return -1;
        } else if (strcmp(argv[i], "--backend") == 0 && i + 1 < argc) {
            c->backend_str = argv[++i];
            if (strcmp(c->backend_str, "auto") != 0 && strcmp(c->backend_str, "cpu") != 0 &&
                strcmp(c->backend_str, "metal") != 0 && strcmp(c->backend_str, "metal-required") != 0) return -1;
        } else if (strcmp(argv[i], "--metal-policy") == 0 && i + 1 < argc) {
            c->metal_policy_str = argv[++i];
            if (strcmp(c->metal_policy_str, "any") != 0 && strcmp(c->metal_policy_str, "strict") != 0) return -1;
        } else if (strcmp(argv[i], "--force-tier") == 0 && i + 1 < argc) {
            c->force_tier = argv[++i];
            if (strcmp(c->force_tier, "scalar") != 0 && strcmp(c->force_tier, "neon") != 0 &&
                strcmp(c->force_tier, "dotprod") != 0 && strcmp(c->force_tier, "i8mm") != 0 &&
                strcmp(c->force_tier, "wasm_simd128") != 0 && strcmp(c->force_tier, "wasm_relaxed") != 0)
                return -1;
        } else if (strcmp(argv[i], "--threads") == 0 && i + 1 < argc) {
            if (!parse_u64_strict(argv[++i], 1u, 64u, &uv)) return -1;
            c->threads = (uint32_t)uv;
        } else if (strcmp(argv[i], "--ceiling") == 0 && i + 1 < argc) {
            if (!parse_u64_strict(argv[++i], 1u, UINT64_MAX, &uv)) return -1;
            c->ceiling = uv;
        } else if (strcmp(argv[i], "--gen") == 0 && i + 1 < argc) {
            if (!parse_u64_strict(argv[++i], 3u, 1024u, &uv)) return -1;
            c->gen_tokens = (int32_t)uv;
        } else if (strcmp(argv[i], "--eos") == 0 && i + 1 < argc) {
            if (!parse_u64_strict(argv[++i], 0u, (uint64_t)INT32_MAX, &uv)) return -1;
            c->eos_id = (int32_t)uv;
        } else if (strcmp(argv[i], "--prompt") == 0 && i + 1 < argc) {
            c->n_prompt = parse_csv_i32(argv[++i], c->prompt, 1024);
            if (c->n_prompt <= 0) return -1;
        } else if (strcmp(argv[i], "--fixed") == 0 && i + 1 < argc) {
            c->n_fixed = parse_csv_i32(argv[++i], c->fixed, 1024);
            if (c->n_fixed <= 0) return -1;
        } else {
            return -1;
        }
    }
    if (!c->adapter_only) {
        if (!c->model_path) return -1;
        if (c->n_prompt == 0) { c->prompt[0] = 1; c->prompt[1] = 2; c->prompt[2] = 3; c->n_prompt = 3; }
        if (c->n_fixed > 0 && c->n_fixed < c->gen_tokens) return -1;
    }
    return 0;
}

static uint64_t hash_logits_f32(const float *p, int32_t n) {
    uint64_t h = 14695981039346656037ull;
    for (int32_t i = 0; i < n; i++) {
        uint32_t u = 0u;
        memcpy(&u, p + i, 4u);
        h ^= (uint64_t)u;
        h *= 1099511628211ull;
    }
    return h;
}

static int32_t deliver_token_cb(const bench_cfg *c, int32_t step, int32_t sampled, int32_t *delivered_out) {
    int32_t out = (c->n_fixed > 0) ? c->fixed[step] : sampled;
    delivered_out[step] = out;
    return out;
}

static void print_i32_arr(const int32_t *a, int32_t n) {
    putchar('[');
    for (int32_t i = 0; i < n; i++) printf("%s%d", i ? "," : "", a[i]);
    putchar(']');
}

static void print_interval_pg(const char *name, const paging_snap *a, const paging_snap *b, int comma) {
    printf("%s\"%s\":", comma ? "," : "", name);
    if (!a->ru_ok || !b->ru_ok) { printf("null"); return; }
    printf("{\"minflt\":%lld,\"majflt\":%lld,\"inblock\":%lld",
           (long long)(b->minflt - a->minflt), (long long)(b->majflt - a->majflt),
           (long long)(b->inblock - a->inblock));
    if (a->ap_ok && b->ap_ok) {
        printf(",\"apple_pageins\":%llu,\"apple_faults\":%llu,\"apple_decomp\":%llu,\"apple_comp_delta\":%lld}",
               (unsigned long long)(b->ap_pageins - a->ap_pageins),
               (unsigned long long)(b->ap_faults - a->ap_faults),
               (unsigned long long)(b->ap_decomp - a->ap_decomp),
               (long long)((int64_t)b->ap_comp_bytes - (int64_t)a->ap_comp_bytes));
    } else {
        printf(",\"apple_pageins\":null,\"apple_faults\":null,\"apple_decomp\":null,\"apple_comp_delta\":null}");
    }
}

typedef struct {
    int warm;
    int reset_verified;
    uint32_t metal_profile;
    int32_t prefill_chunks;
    int32_t dec_passes;
    int32_t n_appended;
    int eos_sampled;
    int32_t first_eos_pos;
    uint64_t open_ns;
    uint64_t prefill_ns;
    uint64_t ttft_ns;
    uint64_t bridge_ns;
    uint64_t decode_ns;
    paging_snap pg0, pg_pre, pg1, pg2, pg3;
    mem_snap ms;
    const char *anon_src;
    const int32_t *sampled;
    const int32_t *delivered;
    const int32_t *appended;
    const pass_rec *passes;
} bench_out;

static const char *metal_profile_json(uint32_t prof) {
    if (prof == AMPK_MTL_PROF_STRICT) return "\"metal-strict-v1\"";
    if (prof == AMPK_MTL_PROF_FTZ_V1) return "\"metal-ftz-v1\"";
    return "null";
}

static void emit_measured_json(const bench_cfg *c, const bench_out *o) {
    double dec_tps = (o->decode_ns > 0u) ? ((double)o->dec_passes * 1e9 / (double)o->decode_ns) : 0.0;
    double pre_tps = (o->prefill_ns > 0u) ? ((double)c->n_prompt * 1e9 / (double)o->prefill_ns) : 0.0;
    printf("{\"adapter\":\"ampk\",\"mode\":\"%s\",\"schedule\":\"%s\",\"weights\":\"%s\","
           "\"req_backend\":\"%s\",\"req_metal_policy\":\"%s\",\"req_force_tier\":%s%s%s,"
           "\"metal_profile\":%s,\"requested_threads\":%u,\"disable_pinning\":%d,\"reset_verified\":%d,"
           "\"prompt_tokens\":%d,\"logical_prefill_calls\":1,\"prefill_chunks\":%d,"
           "\"logits_projected\":%d,\"logits_consumed\":%d,"
           "\"gen_tokens\":%d,\"consumed_decode_passes\":%d,\"displaced_work_ns\":0,\"uncertainty\":0.0,"
           "\"open_ns\":%llu,\"prefill_ns\":%llu,\"ttft_ns\":%llu,\"bridge_ns\":%llu,\"decode_ns\":%llu,",
           c->mode, (c->n_fixed > 0) ? "fixed" : "free", c->weights_str,
           c->backend_str, c->metal_policy_str,
           c->force_tier ? "\"" : "", c->force_tier ? c->force_tier : "null", c->force_tier ? "\"" : "",
           metal_profile_json(o->metal_profile), c->threads, c->disable_pinning, o->reset_verified,
           (int)c->n_prompt, (int)o->prefill_chunks, (int)c->gen_tokens, (int)c->gen_tokens,
           (int)c->gen_tokens, (int)o->dec_passes,
           (unsigned long long)o->open_ns, (unsigned long long)o->prefill_ns,
           (unsigned long long)o->ttft_ns, (unsigned long long)o->bridge_ns, (unsigned long long)o->decode_ns);
    if (o->warm) printf("\"prefill_tok_s\":%.2f,", pre_tps);
    else printf("\"prefill_tok_s\":null,");
    printf("\"decode_tok_s\":%.2f,\"eos_sampled\":%s,\"first_eos_pos\":%d,\"paging\":{",
           dec_tps, o->eos_sampled ? "true" : "false", (int)o->first_eos_pos);
    print_interval_pg("prefill", &o->pg0, &o->pg_pre, 0);
    print_interval_pg("ttft", &o->pg0, &o->pg1, 1);
    print_interval_pg("bridge", &o->pg1, &o->pg2, 1);
    print_interval_pg("decode", &o->pg2, &o->pg3, 1);
    printf("},\"mem\":"); print_mem_json(&o->ms, o->anon_src);
    printf(",\"sampled\":"); print_i32_arr(o->sampled, c->gen_tokens);
    printf(",\"delivered\":"); print_i32_arr(o->delivered, c->gen_tokens);
    printf(",\"appended\":"); print_i32_arr(o->appended, o->n_appended);
    printf(",\"passes\":[");
    for (int32_t i = 0; i < c->gen_tokens; i++) {
        printf("%s{\"pos\":%d,\"interval\":\"%s\",\"start_ns\":%llu,\"end_ns\":%llu}",
               i ? "," : "", (int)o->passes[i].pos, o->passes[i].interval,
               (unsigned long long)o->passes[i].start_ns, (unsigned long long)o->passes[i].end_ns);
    }
    printf("]}\n");
}

static int verify_warm_reset(ampk_model *m, const bench_cfg *c, const ampk_sampling *samp) {
    ampk_err err = {0, NULL};
    int32_t t1 = -1, t2 = -1, v1 = 0, v2 = 0, v0 = 99;
    if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK ||
        ampk_sample(m, samp, &t1, &err) != AMPK_OK) return 0;
    const float *l1 = ampk_logits(m, &v1);
    if (!l1 || v1 <= 0) return 0;
    uint64_t h1 = hash_logits_f32(l1, v1);
    if (ampk_reset(m, 0, &err) != AMPK_OK) return 0;
    if (ampk_logits(m, &v0) != NULL || v0 != 0) return 0;
    /* Re-run prompt outside the timed window to verify exact empty-cache parity, then reset(0) again. */
    if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK ||
        ampk_sample(m, samp, &t2, &err) != AMPK_OK) return 0;
    const float *l2 = ampk_logits(m, &v2);
    if (!l2 || v2 != v1 || t2 != t1 || hash_logits_f32(l2, v2) != h1) return 0;
    return ampk_reset(m, 0, &err) == AMPK_OK;
}

static int is_physical_ios(void) {
#if defined(__APPLE__) && defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && \
    !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    return 1;
#else
    return 0;
#endif
}

static int run_measured(const bench_cfg *c) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = c->threads;
    opts.weights = (strcmp(c->weights_str, "map") == 0) ? AMPK_WEIGHTS_MAP : AMPK_WEIGHTS_COPY;
    if (strcmp(c->backend_str, "cpu") == 0) opts.backend = AMPK_BACKEND_CPU;
    else if (strcmp(c->backend_str, "metal") == 0) opts.backend = AMPK_BACKEND_METAL_PREFERRED;
    else if (strcmp(c->backend_str, "metal-required") == 0) opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    else opts.backend = AMPK_BACKEND_AUTO;
    opts.metal_profile_policy = (strcmp(c->metal_policy_str, "strict") == 0)
        ? AMPK_METAL_POLICY_STRICT_ONLY : AMPK_METAL_POLICY_ANY;
    opts.force_tier = c->force_tier;
    opts.memory_ceiling = c->ceiling;
    opts.disable_thread_pinning = c->disable_pinning ? 1u : 0u;
    opts.disable_avail_check = is_physical_ios() ? 0u : 1u;

    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    int warm = (strcmp(c->mode, "warm") == 0);
    int32_t sampled[1024], delivered[1024], appended[1024];
    pass_rec passes[1024];
    ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};

#if defined(__linux__) && !defined(__APPLE__)
    anon_sampler smpl;
    int smpl_active = 1;
    anon_sampler_start(&smpl);
#endif
    paging_snap pg_open = snap_paging();
    uint64_t t_open_start = mono_ns();
    if (ampk_open_path(c->model_path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] ampk_bench_driver open: %s\n", err.message ? err.message : "unknown");
        goto fail;
    }
    uint64_t t_open_end = mono_ns();
    uint32_t p_cap = read_pkg_p_cap(c->model_path);
    int32_t prefill_chunks =
        (p_cap > 0u) ? (int32_t)(((uint64_t)c->n_prompt + (uint64_t)p_cap - 1ull) / (uint64_t)p_cap) : 1;

    int reset_verified = 0;
    if (warm) {
        reset_verified = verify_warm_reset(m, c, &samp);
        if (!reset_verified) {
            fprintf(stderr, "[FAIL] warm-trial reset parity failed\n");
            goto fail;
        }
    }

    paging_snap pg0 = warm ? snap_paging() : pg_open;
    uint64_t t_pre_start = mono_ns();
    uint64_t t_ttft_start = warm ? t_pre_start : t_open_start;
    if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK) goto fail;
    uint64_t t_pre_end = mono_ns();
    paging_snap pg_pre = snap_paging();
    int32_t tok0 = -1;
    if (ampk_sample(m, &samp, &tok0, &err) != AMPK_OK) goto fail;
    int32_t del0 = deliver_token_cb(c, 0, tok0, delivered);
    uint64_t t_ttft_end = mono_ns();
    paging_snap pg1 = snap_paging();
    sampled[0] = tok0;
    passes[0] = (pass_rec){1, "ttft", t_ttft_start, t_ttft_end};

    uint64_t t_br_start = t_ttft_end;
    appended[0] = del0;
    int32_t tok1 = -1;
    if (ampk_append(m, appended[0], &err) != AMPK_OK || ampk_sample(m, &samp, &tok1, &err) != AMPK_OK) goto fail;
    int32_t del1 = deliver_token_cb(c, 1, tok1, delivered);
    uint64_t t_br_end = mono_ns();
    paging_snap pg2 = snap_paging();
    sampled[1] = tok1;
    passes[1] = (pass_rec){2, "bridge", t_br_start, t_br_end};

    uint64_t t_dec_start = t_br_end;
    int32_t dec_passes = 0, n_appended = 1, prev_del = del1;
    for (int32_t step = 2; step < c->gen_tokens; step++) {
        uint64_t ps = mono_ns();
        int32_t st = -1;
        appended[n_appended] = prev_del;
        if (ampk_append(m, appended[n_appended], &err) != AMPK_OK ||
            ampk_sample(m, &samp, &st, &err) != AMPK_OK) goto fail;
        n_appended++;
        prev_del = deliver_token_cb(c, step, st, delivered);
        uint64_t pe = mono_ns();
        sampled[step] = st;
        passes[step] = (pass_rec){step + 1, "decode", ps, pe};
        dec_passes++;
    }
    uint64_t t_dec_end = passes[c->gen_tokens - 1].end_ns;
    paging_snap pg3 = snap_paging();
    mem_snap ms = snap_mem();
    const char *anon_src = "\"point_sample_end\"";
#if defined(__linux__) && !defined(__APPLE__)
    uint64_t spk = 0u;
    int sok = 0;
    anon_sampler_stop(&smpl, &spk, &sok);
    smpl_active = 0;
    if (sok) {
        if (!ms.anon_ok || spk > ms.rss_anon_swap) ms.rss_anon_swap = spk;
        ms.anon_ok = 1;
        anon_src = "\"sampled_10ms\"";
    }
#endif
    uint32_t mprof = ampk_metal_active_profile(m);
    ampk_close(m);
    m = NULL;

    if (dec_passes != c->gen_tokens - 2 || n_appended != c->gen_tokens - 1) return 1;
    if (c->n_fixed > 0) {
        for (int32_t i = 0; i < n_appended; i++) {
            if (appended[i] != c->fixed[i]) return 1;
        }
    }
    int eos_sampled = 0, first_eos_pos = -1;
    if (c->eos_id >= 0) {
        for (int32_t i = 0; i < c->gen_tokens; i++) {
            if (sampled[i] == c->eos_id) { eos_sampled = 1; first_eos_pos = i; break; }
        }
    }
    bench_out out = {
        warm, reset_verified, mprof, prefill_chunks, dec_passes, n_appended, eos_sampled, first_eos_pos,
        t_open_end - t_open_start, t_pre_end - t_pre_start, t_ttft_end - t_ttft_start,
        t_br_end - t_br_start, t_dec_end - t_dec_start,
        pg0, pg_pre, pg1, pg2, pg3, ms, anon_src, sampled, delivered, appended, passes
    };
    emit_measured_json(c, &out);
    return 0;

fail:
#if defined(__linux__) && !defined(__APPLE__)
    if (smpl_active) { uint64_t dp = 0u; int dok = 0; anon_sampler_stop(&smpl, &dp, &dok); }
#endif
    if (m) ampk_close(m);
    return 1;
}
#endif

int main(int argc, char **argv) {
#if defined(AMPK_ADAPTER_ONLY)
    (void)argc; (void)argv;
    mem_snap ms = snap_mem();
    printf("{\"adapter\":\"ampk\",\"mode\":\"adapter_only\",\"engine_linked\":false,\"mem\":");
    print_mem_json(&ms, "\"point_sample_end\"");
    printf("}\n");
    return 0;
#else
    bench_cfg cfg;
    if (parse_args(argc, argv, &cfg) != 0) {
        fprintf(stderr, "usage: ampk_bench_driver [--adapter-only] --model <path> [--mode cold|warm] "
                        "[--weights copy|map] [--backend auto|cpu|metal|metal-required] "
                        "[--metal-policy any|strict] [--force-tier scalar|neon|dotprod|i8mm|wasm_simd128|wasm_relaxed] "
                        "[--threads N] [--ceiling bytes] [--prompt csv] [--gen N] [--fixed csv] "
                        "[--eos id] [--disable-pinning]\n");
        return 2;
    }
    if (cfg.adapter_only) {
        mem_snap ms = snap_mem();
        printf("{\"adapter\":\"ampk\",\"mode\":\"adapter_only\",\"engine_linked\":true,\"mem\":");
        print_mem_json(&ms, "\"point_sample_end\"");
        printf("}\n");
        return 0;
    }
    return run_measured(&cfg);
#endif
}
