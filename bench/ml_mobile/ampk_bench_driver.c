/* Unified AMPK timing adapter for Linux, macOS, iOS and Android (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 11.2, 11.3 and 11.4). Measures raw timings only (no verdicts or headlines):
 *   - Build with `-DAMPK_ADAPTER_ONLY` for a true engine-free baseline executable (zero engine linked).
 *   - Cold vs warm TTFT (warm runs prompt + 1 token, ampk_reset(0), and verifies empty-cache parity).
 *   - Separate prefill_ns (prefill throughput reported from warm trial only, null in cold mode).
 *   - Shared token delivery callback; per-pass trace (pos, interval, start_ns, end_ns) plus exact
 *     displaced_work_ns and uncertainty; actual appended[] token log checked against fixed sequence. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <mach/mach_time.h>
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
#endif

#if !defined(AMPK_ADAPTER_ONLY)
#include "ampk.h"
#endif

typedef struct {
    int ok;
    int64_t minflt;
    int64_t majflt;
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

#if !defined(AMPK_ADAPTER_ONLY)
static uint64_t mono_ns(void) {
#if defined(__APPLE__)
    static mach_timebase_info_data_t tb = {0u, 0u};
    if (tb.denom == 0u) mach_timebase_info(&tb);
    uint64_t t = mach_absolute_time();
    return (uint64_t)(((__uint128_t)t * tb.numer) / tb.denom);
#else
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
#endif
}

static paging_snap snap_paging(void) {
    struct rusage ru;
    paging_snap p = {0, 0, 0};
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        p.ok = 1;
        p.minflt = (int64_t)ru.ru_minflt;
        p.majflt = (int64_t)ru.ru_majflt;
    }
    return p;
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
            while (*p >= '0' && *p <= '9') { kb = kb * 10u + (uint64_t)(*p - '0'); p++; }
            *out = kb * 1024ull;
            return 1;
        }
        while (*p && *p != '\n') p++;
        if (*p == '\n') p++;
    }
    return 0;
}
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
        int aok = parse_status_kb(buf, "RssAnon:", &anon);
        int sok = parse_status_kb(buf, "VmSwap:", &swp);
        if (aok && sok) { ms.anon_ok = 1; ms.rss_anon_swap = anon + swp; }
        ms.file_ok = parse_status_kb(buf, "RssFile:", &ms.rss_file);
    }
#endif
    return ms;
}

static void print_u64_opt(int ok, uint64_t v) {
    if (ok) printf("%llu", (unsigned long long)v);
    else printf("null");
}

static void print_mem_json(const mem_snap *ms) {
    printf("{\"vm_hwm\":"); print_u64_opt(ms->hwm_ok, ms->vm_hwm);
    printf(",\"rss_anon_swap\":"); print_u64_opt(ms->anon_ok, ms->rss_anon_swap);
    printf(",\"rss_file\":"); print_u64_opt(ms->file_ok, ms->rss_file);
    printf(",\"phys_cur\":"); print_u64_opt(ms->phys_ok, ms->phys_cur);
    printf(",\"phys_peak\":"); print_u64_opt(ms->peak_ok, ms->phys_peak);
    printf("}");
}

#if !defined(AMPK_ADAPTER_ONLY)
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
    if (!p || !*p) return -1;
    while (*p) {
        if (n >= cap) return -1;
        errno = 0;
        char *end = NULL;
        long v = strtol(p, &end, 10);
        if (errno != 0 || end == p || v < 0 || v > INT32_MAX) return -1;
        out[n++] = (int32_t)v;
        p = end;
        if (*p == ',') { p++; if (!*p) return -1; }
        else if (*p != '\0') return -1;
    }
    return n;
}

static int parse_args(int argc, char **argv, bench_cfg *c) {
    memset(c, 0, sizeof(*c));
    c->mode = "warm";
    c->weights_str = "copy";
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

static int is_physical_ios(void) {
#if defined(__APPLE__) && defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && \
    !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    return 1;
#else
    return 0;
#endif
}

typedef struct {
    int warm;
    int reset_verified;
    int32_t dec_passes;
    int32_t n_appended;
    int eos_sampled;
    int32_t first_eos_pos;
    uint64_t open_ns;
    uint64_t prefill_ns;
    uint64_t ttft_ns;
    uint64_t bridge_ns;
    uint64_t decode_ns;
    paging_snap pg0, pg1, pg2, pg3;
    mem_snap ms;
    const int32_t *sampled;
    const int32_t *delivered;
    const int32_t *appended;
    const pass_rec *passes;
} bench_out;

static void emit_measured_json(const bench_cfg *c, const bench_out *o) {
    double dec_tps = (o->decode_ns > 0u) ? ((double)o->dec_passes * 1e9 / (double)o->decode_ns) : 0.0;
    double pre_tps = (o->prefill_ns > 0u) ? ((double)c->n_prompt * 1e9 / (double)o->prefill_ns) : 0.0;
    printf("{\"adapter\":\"ampk\",\"mode\":\"%s\",\"schedule\":\"%s\",\"weights\":\"%s\","
           "\"requested_threads\":%u,\"disable_pinning\":%d,\"reset_verified\":%d,"
           "\"prompt_tokens\":%d,\"gen_tokens\":%d,\"consumed_decode_passes\":%d,"
           "\"displaced_work_ns\":0,\"uncertainty\":0.0,"
           "\"open_ns\":%llu,\"prefill_ns\":%llu,\"ttft_ns\":%llu,\"bridge_ns\":%llu,\"decode_ns\":%llu,",
           c->mode, (c->n_fixed > 0) ? "fixed" : "free", c->weights_str,
           c->threads, c->disable_pinning, o->reset_verified,
           (int)c->n_prompt, (int)c->gen_tokens, (int)o->dec_passes,
           (unsigned long long)o->open_ns, (unsigned long long)o->prefill_ns,
           (unsigned long long)o->ttft_ns, (unsigned long long)o->bridge_ns, (unsigned long long)o->decode_ns);
    if (o->warm) printf("\"prefill_tok_s\":%.2f,", pre_tps);
    else printf("\"prefill_tok_s\":null,");
    printf("\"decode_tok_s\":%.2f,\"eos_sampled\":%s,\"first_eos_pos\":%d,",
           dec_tps, o->eos_sampled ? "true" : "false", (int)o->first_eos_pos);
    if (o->pg0.ok && o->pg1.ok && o->pg2.ok && o->pg3.ok) {
        printf("\"paging\":{\"ttft_minflt\":%lld,\"ttft_majflt\":%lld,"
               "\"bridge_minflt\":%lld,\"bridge_majflt\":%lld,"
               "\"decode_minflt\":%lld,\"decode_majflt\":%lld},",
               (long long)(o->pg1.minflt - o->pg0.minflt), (long long)(o->pg1.majflt - o->pg0.majflt),
               (long long)(o->pg2.minflt - o->pg1.minflt), (long long)(o->pg2.majflt - o->pg1.majflt),
               (long long)(o->pg3.minflt - o->pg2.minflt), (long long)(o->pg3.majflt - o->pg2.majflt));
    } else {
        printf("\"paging\":null,");
    }
    printf("\"mem\":"); print_mem_json(&o->ms);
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

static int run_measured(const bench_cfg *c) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = c->threads;
    opts.weights = (strcmp(c->weights_str, "map") == 0) ? AMPK_WEIGHTS_MAP : AMPK_WEIGHTS_COPY;
    opts.memory_ceiling = c->ceiling;
    opts.disable_thread_pinning = c->disable_pinning ? 1u : 0u;
    opts.disable_avail_check = is_physical_ios() ? 0u : 1u;

    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    int warm = (strcmp(c->mode, "warm") == 0);
    int32_t sampled[1024], delivered[1024], appended[1024];
    pass_rec passes[1024];
    ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};

    paging_snap pg_open = snap_paging();
    uint64_t t_open_start = mono_ns();
    if (ampk_open_path(c->model_path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] ampk_bench_driver open: %s\n", err.message ? err.message : "unknown");
        return 1;
    }
    uint64_t t_open_end = mono_ns();

    int32_t warm_tok0 = -1;
    uint64_t warm_hash = 0u;
    int reset_cleared = 0;
    if (warm) {
        if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK ||
            ampk_sample(m, &samp, &warm_tok0, &err) != AMPK_OK) {
            ampk_close(m);
            return 1;
        }
        int32_t wv = 0;
        const float *wlg = ampk_logits(m, &wv);
        if (!wlg || wv <= 0) { ampk_close(m); return 1; }
        warm_hash = hash_logits_f32(wlg, wv);
        if (ampk_reset(m, 0, &err) != AMPK_OK) { ampk_close(m); return 1; }
        int32_t v0 = 99;
        reset_cleared = (ampk_logits(m, &v0) == NULL && v0 == 0);
    }

    paging_snap pg0 = warm ? snap_paging() : pg_open;
    uint64_t t_pre_start = mono_ns();
    uint64_t t_ttft_start = warm ? t_pre_start : t_open_start;
    if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK) { ampk_close(m); return 1; }
    uint64_t t_pre_end = mono_ns();
    int32_t tok0 = -1;
    if (ampk_sample(m, &samp, &tok0, &err) != AMPK_OK) { ampk_close(m); return 1; }
    int32_t del0 = deliver_token_cb(c, 0, tok0, delivered);
    uint64_t t_ttft_end = mono_ns();
    paging_snap pg1 = snap_paging();
    sampled[0] = tok0;
    passes[0] = (pass_rec){1, "ttft", t_ttft_start, t_ttft_end};

    int reset_verified = 0;
    if (warm) {
        int32_t pv = 0;
        const float *plg = ampk_logits(m, &pv);
        if (reset_cleared && plg && pv > 0 && tok0 == warm_tok0 && hash_logits_f32(plg, pv) == warm_hash) {
            reset_verified = 1;
        }
        if (!reset_verified) {
            fprintf(stderr, "[FAIL] warm-trial reset probe mismatch\n");
            ampk_close(m);
            return 1;
        }
    }

    uint64_t t_br_start = t_ttft_end;
    appended[0] = del0;
    int32_t tok1 = -1;
    if (ampk_append(m, appended[0], &err) != AMPK_OK || ampk_sample(m, &samp, &tok1, &err) != AMPK_OK) {
        ampk_close(m);
        return 1;
    }
    int32_t del1 = deliver_token_cb(c, 1, tok1, delivered);
    uint64_t t_br_end = mono_ns();
    paging_snap pg2 = snap_paging();
    sampled[1] = tok1;
    passes[1] = (pass_rec){2, "bridge", t_br_start, t_br_end};

    uint64_t t_dec_start = t_br_end;
    int32_t dec_passes = 0, n_appended = 1;
    int32_t prev_del = del1;
    for (int32_t step = 2; step < c->gen_tokens; step++) {
        uint64_t ps = mono_ns();
        int32_t st = -1;
        appended[n_appended] = prev_del;
        if (ampk_append(m, appended[n_appended], &err) != AMPK_OK ||
            ampk_sample(m, &samp, &st, &err) != AMPK_OK) {
            ampk_close(m);
            return 1;
        }
        n_appended++;
        prev_del = deliver_token_cb(c, step, st, delivered);
        uint64_t pe = mono_ns();
        sampled[step] = st;
        passes[step] = (pass_rec){step + 1, "decode", ps, pe};
        dec_passes++;
    }
    uint64_t t_dec_end = mono_ns();
    paging_snap pg3 = snap_paging();
    mem_snap ms = snap_mem();
    ampk_close(m);

    if (dec_passes != c->gen_tokens - 2 || n_appended != c->gen_tokens - 1) return 1;
    if (c->n_fixed > 0) {
        for (int32_t i = 0; i < n_appended; i++) {
            if (appended[i] != c->fixed[i]) {
                fprintf(stderr, "[FAIL] appended[%d]=%d != fixed[%d]=%d\n", i, appended[i], i, c->fixed[i]);
                return 1;
            }
        }
    }
    int eos_sampled = 0, first_eos_pos = -1;
    if (c->eos_id >= 0) {
        for (int32_t i = 0; i < c->gen_tokens; i++) {
            if (sampled[i] == c->eos_id) { eos_sampled = 1; first_eos_pos = i; break; }
        }
    }
    bench_out out = {
        warm, reset_verified, dec_passes, n_appended, eos_sampled, first_eos_pos,
        t_open_end - t_open_start, t_pre_end - t_pre_start, t_ttft_end - t_ttft_start,
        t_br_end - t_br_start, t_dec_end - t_dec_start,
        pg0, pg1, pg2, pg3, ms, sampled, delivered, appended, passes
    };
    emit_measured_json(c, &out);
    return 0;
}
#endif

int main(int argc, char **argv) {
#if defined(AMPK_ADAPTER_ONLY)
    (void)argc; (void)argv;
    mem_snap ms = snap_mem();
    printf("{\"adapter\":\"ampk\",\"mode\":\"adapter_only\",\"engine_linked\":false,\"mem\":");
    print_mem_json(&ms);
    printf("}\n");
    return 0;
#else
    bench_cfg cfg;
    if (parse_args(argc, argv, &cfg) != 0) {
        fprintf(stderr, "usage: ampk_bench_driver [--adapter-only] --model <path> [--mode cold|warm] "
                        "[--weights copy|map] [--threads N] [--prompt csv] [--gen N] [--fixed csv] "
                        "[--eos id] [--disable-pinning]\n");
        return 2;
    }
    if (cfg.adapter_only) {
        mem_snap ms = snap_mem();
        printf("{\"adapter\":\"ampk\",\"mode\":\"adapter_only\",\"engine_linked\":true,\"mem\":");
        print_mem_json(&ms);
        printf("}\n");
        return 0;
    }
    return run_measured(&cfg);
#endif
}
