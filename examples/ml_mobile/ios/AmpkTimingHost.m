/* Apple (macOS & iOS) Section 7.4 charged-bound host runner (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 7.3, 7.4 and 11.2). Fills full eff_ctx, supports arbitrary ceilings & copy/map modes
 * (including 1B+ models), keeps admission enabled on physical iOS, resets interval peak where
 * supported, verifies R1 + spread + 1 MiB baseline stability, supports negative baseline-drop
 * fixtures (--drop-free-mb / --drop-discard-mb -> INCONCLUSIVE), and reports PASS/FAIL/INCONCLUSIVE. */
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#include <errno.h>
#include <malloc/malloc.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include "ampk.h"

extern int ampk_apple_is_ios_on_mac(void);
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);

typedef struct {
    const char *path;
    uint32_t threads;
    uint32_t weights;
    uint64_t ceiling;
    uint64_t r1_bytes;
    uint64_t r1_spread;
    uint64_t drop_free_mb;
    uint64_t drop_discard_mb;
} host_cfg;

static int parse_u64(const char *s, uint64_t lo, uint64_t hi, uint64_t *out) {
    if (!s || *s < '0' || *s > '9') return 0;
    errno = 0;
    char *end = NULL;
    unsigned long long v = strtoull(s, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v < lo || v > hi) return 0;
    *out = (uint64_t)v;
    return 1;
}

static int parse_host_args(int argc, char **argv, host_cfg *c) {
    memset(c, 0, sizeof(*c));
    c->threads = 2u;
    c->weights = AMPK_WEIGHTS_COPY;
    c->ceiling = 4096ull * 1024ull * 1024ull;
    if (argc < 2) return -1;
    c->path = argv[1];
    for (int i = 2; i < argc; i++) {
        uint64_t v = 0u;
        if (strcmp(argv[i], "--threads") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 1u, 64u, &v)) return -1;
            c->threads = (uint32_t)v;
        } else if (strcmp(argv[i], "--weights") == 0 && i + 1 < argc) {
            const char *w = argv[++i];
            if (strcmp(w, "copy") == 0) c->weights = AMPK_WEIGHTS_COPY;
            else if (strcmp(w, "map") == 0) c->weights = AMPK_WEIGHTS_MAP;
            else return -1;
        } else if (strcmp(argv[i], "--ceiling") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 1u, UINT64_MAX, &v)) return -1;
            c->ceiling = v;
        } else if (strcmp(argv[i], "--r1") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 0u, UINT64_MAX, &c->r1_bytes)) return -1;
        } else if (strcmp(argv[i], "--r1-spread") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 0u, UINT64_MAX, &c->r1_spread)) return -1;
        } else if (strcmp(argv[i], "--drop-free-mb") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 0u, 1024u, &c->drop_free_mb)) return -1;
        } else if (strcmp(argv[i], "--drop-discard-mb") == 0 && i + 1 < argc) {
            if (!parse_u64(argv[++i], 0u, 1024u, &c->drop_discard_mb)) return -1;
        } else if (i == 2 && parse_u64(argv[i], 1u, 64u, &v)) {
            c->threads = (uint32_t)v;
        } else {
            return -1;
        }
    }
    return 0;
}

static int file_reader_size(void *ctx, uint64_t *out) {
    FILE *f = (FILE *)ctx;
    if (fseek(f, 0, SEEK_END) != 0) return -1;
    long sz = ftell(f);
    if (sz < 0) return -1;
    *out = (uint64_t)sz;
    return 0;
}

static int file_reader_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    FILE *f = (FILE *)ctx;
    if (fseek(f, (long)off, SEEK_SET) != 0) return -1;
    size_t r = fread(dst, 1u, n, f);
    if (r < n && ferror(f)) return -1;
    *got = r;
    return 0;
}

static int is_physical_ios(void) {
#if defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    return 1;
#else
    return 0;
#endif
}

static uint64_t add_u64_sat(uint64_t a, uint64_t b) {
    return (a > UINT64_MAX - b) ? UINT64_MAX : (a + b);
}

static int run_charged_bound(const host_cfg *c) {
    int on_mac = ampk_apple_is_ios_on_mac();
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = c->threads;
    opts.weights = c->weights;
    opts.memory_ceiling = c->ceiling;
    opts.disable_avail_check = is_physical_ios() ? 0u : 1u;

    FILE *bf = fopen(c->path, "rb");
    if (!bf) { fprintf(stderr, "[ERROR] cannot open %s\n", c->path); return 2; }
    ampk_reader rd = {file_reader_at, NULL, file_reader_size, bf};
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) {
        fprintf(stderr, "[ERROR] ampk_budget: %s\n", err.message ? err.message : "");
        fclose(bf);
        return 2;
    }
    fclose(bf);

    /* Optional negative baseline-drop fixtures (Section 7.4: 40 MiB free or discard -> INCONCLUSIVE). */
    void *drop_free = NULL, *drop_disc = NULL;
    size_t df_sz = (size_t)c->drop_free_mb * 1024u * 1024u;
    size_t dd_sz = (size_t)c->drop_discard_mb * 1024u * 1024u;
    if (df_sz > 0u) {
        drop_free = mmap(NULL, df_sz, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
        if (drop_free == MAP_FAILED) return 2;
        memset(drop_free, 0xA5, df_sz);
    }
    if (dd_sz > 0u) {
        drop_disc = mmap(NULL, dd_sz, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
        if (drop_disc == MAP_FAILED) { if (drop_free) munmap(drop_free, df_sz); return 2; }
        memset(drop_disc, 0x5A, dd_sz);
    }

    malloc_zone_pressure_relief(NULL, 0);
    usleep(20000);
    uint64_t pre_cur = 0u, pre_peak = 0u;
    int pre_peak_ok = 0;
    int pre_cur_ok = ampk_apple_phys_footprint(&pre_cur, &pre_peak, &pre_peak_ok);
    if (!pre_cur_ok || !pre_peak_ok || (pre_peak > pre_cur && (pre_peak - pre_cur) > bi.total_bytes)) {
        printf("[INCONCLUSIVE] apple-charged-bound: pre_ok=%d peak_ok=%d pre_cur=%llu pre_peak=%llu B=%llu\n",
               pre_cur_ok, pre_peak_ok, (unsigned long long)pre_cur, (unsigned long long)pre_peak,
               (unsigned long long)bi.total_bytes);
        if (drop_free) munmap(drop_free, df_sz);
        if (drop_disc) munmap(drop_disc, dd_sz);
        return 3;
    }

    ampk_model *m = NULL;
    if (ampk_open_path(c->path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[ERROR] ampk_open_path: %s\n", err.message ? err.message : "");
        if (drop_free) munmap(drop_free, df_sz);
        if (drop_disc) munmap(drop_disc, dd_sz);
        return 2;
    }
    if (drop_free) { munmap(drop_free, df_sz); drop_free = NULL; }
    if (drop_disc) {
#if defined(MADV_FREE_REUSABLE)
        madvise(drop_disc, dd_sz, MADV_FREE_REUSABLE);
#else
        madvise(drop_disc, dd_sz, MADV_DONTNEED);
#endif
    }

    uint32_t eff_ctx = bi.eff_ctx > 0u ? bi.eff_ctx : 16u;
    uint32_t n_pre = eff_ctx >= 8u ? 8u : 1u;
    int32_t prompt[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    if (ampk_prefill(m, prompt, (int32_t)n_pre, &err) != AMPK_OK) {
        ampk_close(m);
        if (drop_disc) munmap(drop_disc, dd_sz);
        return 2;
    }
    ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};
    int32_t tok = -1;
    for (uint32_t i = 0u; i + n_pre < eff_ctx; i++) {
        if (ampk_decode(m, &samp, &tok, &err) != AMPK_OK) {
            ampk_close(m);
            if (drop_disc) munmap(drop_disc, dd_sz);
            return 2;
        }
    }
    uint64_t mid_cur = 0u, mid_peak = 0u, post_cur = 0u, post_peak = 0u;
    int mid_peak_ok = 0, post_peak_ok = 0;
    int mid_ok = ampk_apple_phys_footprint(&mid_cur, &mid_peak, &mid_peak_ok);
    uint32_t mprof = ampk_metal_active_profile(m);
    const char *mprof_s = (mprof == AMPK_MTL_PROF_STRICT) ? "metal-strict-v1"
                        : (mprof == AMPK_MTL_PROF_FTZ_V1) ? "metal-ftz-v1" : "none";
    ampk_close(m);
    int post_ok = ampk_apple_phys_footprint(&post_cur, &post_peak, &post_peak_ok);
    if (drop_disc) munmap(drop_disc, dd_sz);
    (void)post_peak; (void)post_peak_ok;

    uint64_t tol = add_u64_sat(c->r1_spread, 1048576ull);
    uint64_t lhs = add_u64_sat(post_cur, tol);
    uint64_t rhs = add_u64_sat(pre_cur, c->r1_bytes);
    if (!mid_ok || !mid_peak_ok || !post_ok || (lhs < rhs)) {
        printf("[INCONCLUSIVE] apple-charged-bound: baseline drift pre_cur=%llu r1=%llu post_cur=%llu tol=%llu\n",
               (unsigned long long)pre_cur, (unsigned long long)c->r1_bytes,
               (unsigned long long)post_cur, (unsigned long long)tol);
        return 3;
    }
    uint64_t excursion = (mid_peak > pre_cur) ? (mid_peak - pre_cur) : 0u;
    int ok_bound = (excursion <= bi.total_bytes);
    printf("[%s] apple-charged-bound: ios_on_mac=%d metal_profile=%s eff_ctx=%u pre_cur=%llu mid_cur=%llu peak=%llu post_cur=%llu r1=%llu excursion=%llu B=%llu owned=%llu last_tok=%d\n",
           ok_bound ? "PASS" : "FAIL", on_mac, mprof_s, eff_ctx,
           (unsigned long long)pre_cur, (unsigned long long)mid_cur, (unsigned long long)mid_peak,
           (unsigned long long)post_cur, (unsigned long long)c->r1_bytes,
           (unsigned long long)excursion, (unsigned long long)bi.total_bytes,
           (unsigned long long)bi.owned_bytes, (int)tok);
    return ok_bound ? 0 : 1;
}

int main(int argc, char **argv) {
    host_cfg cfg;
    if (parse_host_args(argc, argv, &cfg) != 0) {
        fprintf(stderr, "usage: ampk_apple_host <model.ampk> [--threads N] [--weights copy|map] "
                        "[--ceiling B] [--r1 B] [--r1-spread B] [--drop-free-mb N] [--drop-discard-mb N]\n");
        return 2;
    }
    @autoreleasepool {
        return run_charged_bound(&cfg);
    }
}
