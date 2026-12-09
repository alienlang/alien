/* Unified AMPK timing adapter for Linux, macOS, iOS and Android (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 11.2, 11.3 and 11.4). Measures raw timings only (no verdicts or headlines):
 *   - Cold vs warm TTFT (warm runs prompt + 1 token, ampk_reset(0), and verifies empty-cache state).
 *   - Exact intervals: ttft (prompt prefill + first sample), bridge (position 2), steady-state decode
 *     (positions 3..gen, exactly gen - 2 passes, zero lookahead).
 *   - Free-running (EOS fed back, never early-stopped) and fixed-continuation (still times greedy
 *     ampk_sample, feeds pinned token, records and verifies exact fed token sequence).
 *   - Adapter-only baseline (--adapter-only) and per-interval paging + memory counters. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <time.h>

#if defined(__APPLE__)
#include <mach/mach_time.h>
extern uint64_t ampk_apple_phys_footprint(uint64_t *out_peak);
#endif

#include "ampk.h"

typedef struct {
    int64_t minflt;
    int64_t majflt;
} paging_snap;

typedef struct {
    uint64_t vm_hwm;
    uint64_t rss_anon_swap;
    uint64_t phys_cur;
    uint64_t phys_peak;
} mem_snap;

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
    paging_snap p = {0, 0};
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        p.minflt = (int64_t)ru.ru_minflt;
        p.majflt = (int64_t)ru.ru_majflt;
    }
    return p;
}

#if defined(__linux__) && !defined(__APPLE__)
static uint64_t parse_status_kb(const char *buf, const char *key) {
    size_t kl = strlen(key);
    const char *p = buf;
    while (*p) {
        if (strncmp(p, key, kl) == 0) {
            p += kl;
            while (*p == ' ' || *p == '\t') p++;
            uint64_t kb = 0u;
            while (*p >= '0' && *p <= '9') { kb = kb * 10u + (uint64_t)(*p - '0'); p++; }
            return kb * 1024ull;
        }
        while (*p && *p != '\n') p++;
        if (*p == '\n') p++;
    }
    return 0u;
}
#endif

static mem_snap snap_mem(void) {
    mem_snap ms = {0u, 0u, 0u, 0u};
#if defined(__APPLE__)
    ms.phys_cur = ampk_apple_phys_footprint(&ms.phys_peak);
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) ms.vm_hwm = (uint64_t)ru.ru_maxrss;
#elif defined(__linux__)
    FILE *f = fopen("/proc/self/status", "r");
    if (f) {
        char buf[8192];
        size_t n = fread(buf, 1u, sizeof(buf) - 1u, f);
        fclose(f);
        buf[n] = '\0';
        ms.vm_hwm = parse_status_kb(buf, "VmHWM:");
        ms.rss_anon_swap = parse_status_kb(buf, "RssAnon:") + parse_status_kb(buf, "VmSwap:");
    }
#endif
    return ms;
}

static int parse_csv_i32(const char *s, int32_t *out, int32_t cap) {
    int32_t n = 0;
    const char *p = s;
    while (*p) {
        if (n >= cap) return -1;
        char *end = NULL;
        long v = strtol(p, &end, 10);
        if (end == p) return -1;
        out[n++] = (int32_t)v;
        p = end;
        if (*p == ',') p++;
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
        if (strcmp(argv[i], "--adapter-only") == 0) c->adapter_only = 1;
        else if (strcmp(argv[i], "--disable-pinning") == 0) c->disable_pinning = 1;
        else if (strcmp(argv[i], "--model") == 0 && i + 1 < argc) c->model_path = argv[++i];
        else if (strcmp(argv[i], "--mode") == 0 && i + 1 < argc) c->mode = argv[++i];
        else if (strcmp(argv[i], "--weights") == 0 && i + 1 < argc) c->weights_str = argv[++i];
        else if (strcmp(argv[i], "--threads") == 0 && i + 1 < argc) c->threads = (uint32_t)strtoul(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--ceiling") == 0 && i + 1 < argc) c->ceiling = strtoull(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--gen") == 0 && i + 1 < argc) c->gen_tokens = (int32_t)strtol(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--eos") == 0 && i + 1 < argc) c->eos_id = (int32_t)strtol(argv[++i], NULL, 10);
        else if (strcmp(argv[i], "--prompt") == 0 && i + 1 < argc) {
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
        if (!c->model_path || c->gen_tokens < 3 || c->gen_tokens > 1024) return -1;
        if (c->n_prompt == 0) { c->prompt[0] = 1; c->prompt[1] = 2; c->prompt[2] = 3; c->n_prompt = 3; }
        if (c->n_fixed > 0 && c->n_fixed < c->gen_tokens) return -1;
    }
    return 0;
}

static void print_i32_arr(const int32_t *a, int32_t n) {
    putchar('[');
    for (int32_t i = 0; i < n; i++) printf("%s%d", i ? "," : "", a[i]);
    putchar(']');
}

static int run_measured(const bench_cfg *c) {
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = c->threads;
    opts.weights = (strcmp(c->weights_str, "map") == 0) ? AMPK_WEIGHTS_MAP : AMPK_WEIGHTS_COPY;
    opts.memory_ceiling = c->ceiling;
    opts.disable_thread_pinning = c->disable_pinning ? 1u : 0u;
    opts.disable_avail_check = 1u;

    ampk_model *m = NULL;
    ampk_err err = {0, NULL};
    int warm = (strcmp(c->mode, "warm") == 0);
    int32_t sampled[1024], fed[1024];
    ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};

    uint64_t t_open_start = mono_ns();
    if (ampk_open_path(c->model_path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] ampk_bench_driver open: %s\n", err.message ? err.message : "unknown");
        return 1;
    }
    uint64_t t_open_end = mono_ns();

    int reset_verified = 0;
    if (warm) {
        int32_t wtok = -1;
        if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK ||
            ampk_sample(m, &samp, &wtok, &err) != AMPK_OK ||
            ampk_reset(m, 0, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] ampk_bench_driver warm-up/reset failed\n");
            ampk_close(m);
            return 1;
        }
        int32_t v0 = 99;
        if (ampk_logits(m, &v0) == NULL && v0 == 0) reset_verified = 1;
        if (!reset_verified) {
            fprintf(stderr, "[FAIL] warm-trial reset did not clear READY state\n");
            ampk_close(m);
            return 1;
        }
    }

    /* Interval 1: TTFT (cold includes open; warm starts at prompt submission -> first token delivery). */
    paging_snap pg0 = snap_paging();
    uint64_t t_ttft_start = warm ? mono_ns() : t_open_start;
    if (ampk_prefill(m, c->prompt, c->n_prompt, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] prefill failed: %s\n", err.message ? err.message : "");
        ampk_close(m);
        return 1;
    }
    int32_t tok0 = -1;
    if (ampk_sample(m, &samp, &tok0, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] sample(0) failed\n");
        ampk_close(m);
        return 1;
    }
    uint64_t t_ttft_end = mono_ns();
    paging_snap pg1 = snap_paging();
    sampled[0] = tok0;
    fed[0] = (c->n_fixed > 0) ? c->fixed[0] : tok0;

    /* Interval 2: bridge (position 2: append token 0 -> sample token 1). */
    uint64_t t_br_start = t_ttft_end;
    int32_t tok1 = -1;
    if (ampk_append(m, fed[0], &err) != AMPK_OK || ampk_sample(m, &samp, &tok1, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] bridge step failed\n");
        ampk_close(m);
        return 1;
    }
    uint64_t t_br_end = mono_ns();
    paging_snap pg2 = snap_paging();
    sampled[1] = tok1;
    fed[1] = (c->n_fixed > 0) ? c->fixed[1] : tok1;

    /* Interval 3: steady-state decode (positions 3..gen_tokens = gen_tokens - 2 passes). */
    uint64_t t_dec_start = t_br_end;
    int32_t dec_passes = 0;
    for (int32_t step = 2; step < c->gen_tokens; step++) {
        int32_t st = -1;
        if (ampk_append(m, fed[step - 1], &err) != AMPK_OK || ampk_sample(m, &samp, &st, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] decode step %d failed\n", (int)step);
            ampk_close(m);
            return 1;
        }
        sampled[step] = st;
        fed[step] = (c->n_fixed > 0) ? c->fixed[step] : st;
        dec_passes++;
    }
    uint64_t t_dec_end = mono_ns();
    paging_snap pg3 = snap_paging();
    mem_snap ms = snap_mem();
    ampk_close(m);

    if (dec_passes != c->gen_tokens - 2) return 1;
    int fixed_ok = 1;
    if (c->n_fixed > 0) {
        for (int32_t i = 0; i < c->gen_tokens; i++) if (fed[i] != c->fixed[i]) fixed_ok = 0;
        if (!fixed_ok) { fprintf(stderr, "[FAIL] fixed-continuation fed mismatch\n"); return 1; }
    }
    int eos_sampled = 0, first_eos_pos = -1;
    if (c->eos_id >= 0) {
        for (int32_t i = 0; i < c->gen_tokens; i++) {
            if (sampled[i] == c->eos_id) { eos_sampled = 1; first_eos_pos = i; break; }
        }
    }
    uint64_t ttft_ns = t_ttft_end - t_ttft_start;
    uint64_t bridge_ns = t_br_end - t_br_start;
    uint64_t decode_ns = t_dec_end - t_dec_start;
    double dec_tps = (decode_ns > 0u) ? ((double)dec_passes * 1e9 / (double)decode_ns) : 0.0;
    double pre_tps = (ttft_ns > 0u) ? ((double)c->n_prompt * 1e9 / (double)ttft_ns) : 0.0;

    printf("{\"adapter\":\"ampk\",\"mode\":\"%s\",\"schedule\":\"%s\",\"weights\":\"%s\","
           "\"threads\":%u,\"disable_pinning\":%d,\"reset_verified\":%d,"
           "\"prompt_tokens\":%d,\"gen_tokens\":%d,\"consumed_decode_passes\":%d,"
           "\"displaced_work_ns\":0,\"uncertainty\":0.0,"
           "\"open_ns\":%llu,\"ttft_ns\":%llu,\"bridge_ns\":%llu,\"decode_ns\":%llu,"
           "\"prefill_tok_s\":%.2f,\"decode_tok_s\":%.2f,"
           "\"eos_sampled\":%s,\"first_eos_pos\":%d,"
           "\"paging\":{\"ttft_minflt\":%lld,\"ttft_majflt\":%lld,"
           "\"bridge_minflt\":%lld,\"bridge_majflt\":%lld,"
           "\"decode_minflt\":%lld,\"decode_majflt\":%lld},"
           "\"mem\":{\"vm_hwm\":%llu,\"rss_anon_swap\":%llu,\"phys_cur\":%llu,\"phys_peak\":%llu},"
           "\"sampled\":",
           c->mode, (c->n_fixed > 0) ? "fixed" : "free", c->weights_str,
           c->threads, c->disable_pinning, reset_verified,
           (int)c->n_prompt, (int)c->gen_tokens, (int)dec_passes,
           (unsigned long long)(t_open_end - t_open_start),
           (unsigned long long)ttft_ns, (unsigned long long)bridge_ns, (unsigned long long)decode_ns,
           pre_tps, dec_tps, eos_sampled ? "true" : "false", (int)first_eos_pos,
           (long long)(pg1.minflt - pg0.minflt), (long long)(pg1.majflt - pg0.majflt),
           (long long)(pg2.minflt - pg1.minflt), (long long)(pg2.majflt - pg1.majflt),
           (long long)(pg3.minflt - pg2.minflt), (long long)(pg3.majflt - pg2.majflt),
           (unsigned long long)ms.vm_hwm, (unsigned long long)ms.rss_anon_swap,
           (unsigned long long)ms.phys_cur, (unsigned long long)ms.phys_peak);
    print_i32_arr(sampled, c->gen_tokens);
    printf(",\"fed\":");
    print_i32_arr(fed, c->gen_tokens);
    printf("}\n");
    return 0;
}

int main(int argc, char **argv) {
    bench_cfg cfg;
    if (parse_args(argc, argv, &cfg) != 0) {
        fprintf(stderr, "usage: ampk_bench_driver [--adapter-only] --model <path> [--mode cold|warm] "
                        "[--weights copy|map] [--threads N] [--prompt csv] [--gen N] [--fixed csv] "
                        "[--eos id] [--disable-pinning]\n");
        return 2;
    }
    if (cfg.adapter_only) {
        mem_snap ms = snap_mem();
        printf("{\"adapter\":\"ampk\",\"mode\":\"adapter_only\","
               "\"mem\":{\"vm_hwm\":%llu,\"rss_anon_swap\":%llu,\"phys_cur\":%llu,\"phys_peak\":%llu}}\n",
               (unsigned long long)ms.vm_hwm, (unsigned long long)ms.rss_anon_swap,
               (unsigned long long)ms.phys_cur, (unsigned long long)ms.phys_peak);
        return 0;
    }
    return run_measured(&cfg);
}
