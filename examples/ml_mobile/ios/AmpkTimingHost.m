/* Apple (macOS & iOS) Section 7.4 charged-bound host runner (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 7.3, 7.4 and 11.2). Fills the model's full effective context (eff_ctx), keeps admission
 * enabled on physical iOS, validates pre-open peak and post-close baseline stability, and reports
 * explicit PASS / FAIL / INCONCLUSIVE outcomes. */
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#include <malloc/malloc.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"

extern int ampk_apple_is_ios_on_mac(void);
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);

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
    *got = fread(dst, 1u, n, f);
    return 0;
}

static int is_physical_ios(void) {
#if defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
    return 1;
#else
    return 0;
#endif
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: ampk_apple_host <model.ampk> [threads]\n");
        return 2;
    }
    const char *path = argv[1];
    uint32_t threads = (argc >= 3) ? (uint32_t)strtoul(argv[2], NULL, 10) : 2u;

    @autoreleasepool {
        int on_mac = ampk_apple_is_ios_on_mac();
        ampk_open_opts opts;
        memset(&opts, 0, sizeof(opts));
        opts.threads = threads;
        opts.weights = AMPK_WEIGHTS_COPY;
        opts.memory_ceiling = 256ull * 1024ull * 1024ull;
        /* Section 7.3 step 4: available-memory check stays ON on physical iOS. */
        opts.disable_avail_check = is_physical_ios() ? 0u : 1u;

        FILE *bf = fopen(path, "rb");
        if (!bf) { fprintf(stderr, "[FAIL] cannot open %s\n", path); return 1; }
        ampk_reader rd;
        rd.read_at = file_reader_at;
        rd.read_seq = NULL;
        rd.size = file_reader_size;
        rd.ctx = bf;
        ampk_budget_info bi;
        ampk_err err = {0, NULL};
        if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] ampk_budget: %s\n", err.message ? err.message : "");
            fclose(bf);
            return 1;
        }
        fclose(bf);

        /* Pre-open baseline settlement (Section 7.4 Apple charged bound). */
        malloc_zone_pressure_relief(NULL, 0);
        uint64_t pre_cur = 0u, pre_peak = 0u;
        int pre_peak_ok = 0;
        int pre_cur_ok = ampk_apple_phys_footprint(&pre_cur, &pre_peak, &pre_peak_ok);
        if (!pre_cur_ok || !pre_peak_ok) {
            printf("[INCONCLUSIVE] apple-charged-bound: missing kernel phys_footprint peak counter\n");
            return 3;
        }
        if (pre_peak > pre_cur && (pre_peak - pre_cur) > bi.total_bytes) {
            printf("[INCONCLUSIVE] apple-charged-bound: pre-open peak (%llu) already exceeds cur (%llu) + B (%llu)\n",
                   (unsigned long long)pre_peak, (unsigned long long)pre_cur, (unsigned long long)bi.total_bytes);
            return 3;
        }

        ampk_model *m = NULL;
        if (ampk_open_path(path, &opts, &m, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] ampk_open_path: %s\n", err.message ? err.message : "");
            return 1;
        }

        /* Fill full effective context bi.eff_ctx (Section 7.4 workload requirement). */
        uint32_t eff_ctx = bi.eff_ctx > 0u ? bi.eff_ctx : 16u;
        uint32_t n_pre = eff_ctx >= 8u ? 8u : 1u;
        int32_t prompt[8] = {1, 2, 3, 4, 5, 6, 7, 8};
        if (ampk_prefill(m, prompt, (int32_t)n_pre, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] prefill: %s\n", err.message ? err.message : "");
            ampk_close(m);
            return 1;
        }
        ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};
        int32_t tok = -1;
        uint32_t dec_steps = (eff_ctx > n_pre) ? (eff_ctx - n_pre) : 0u;
        for (uint32_t i = 0u; i < dec_steps; i++) {
            if (ampk_decode(m, &samp, &tok, &err) != AMPK_OK) {
                fprintf(stderr, "[FAIL] decode %u/%u: %s\n", i, dec_steps, err.message ? err.message : "");
                ampk_close(m);
                return 1;
            }
        }
        uint64_t mid_cur = 0u, mid_peak = 0u;
        int mid_peak_ok = 0;
        int mid_ok = ampk_apple_phys_footprint(&mid_cur, &mid_peak, &mid_peak_ok);
        ampk_close(m);
        uint64_t post_cur = 0u, post_peak = 0u;
        int post_peak_ok = 0;
        int post_ok = ampk_apple_phys_footprint(&post_cur, &post_peak, &post_peak_ok);
        (void)post_peak;
        (void)post_peak_ok;

        if (!mid_ok || !mid_peak_ok || !post_ok) {
            printf("[INCONCLUSIVE] apple-charged-bound: failed mid/post footprint query\n");
            return 3;
        }
        /* Section 7.4 baseline diagnostic: reject runs where pre-existing charges disappeared (> 1 MiB). */
        const uint64_t baseline_tol = 1048576ull;
        if (post_cur + baseline_tol < pre_cur) {
            printf("[INCONCLUSIVE] apple-charged-bound: baseline dropped pre_cur=%llu post_cur=%llu\n",
                   (unsigned long long)pre_cur, (unsigned long long)post_cur);
            return 3;
        }
        uint64_t excursion = (mid_peak > pre_cur) ? (mid_peak - pre_cur) : 0u;
        int ok_bound = (excursion <= bi.total_bytes);
        printf("[%s] apple-charged-bound: ios_on_mac=%d eff_ctx=%u pre_cur=%llu mid_cur=%llu peak=%llu post_cur=%llu excursion=%llu B=%llu owned=%llu last_tok=%d\n",
               ok_bound ? "PASS" : "FAIL", on_mac, eff_ctx,
               (unsigned long long)pre_cur, (unsigned long long)mid_cur, (unsigned long long)mid_peak,
               (unsigned long long)post_cur, (unsigned long long)excursion,
               (unsigned long long)bi.total_bytes, (unsigned long long)bi.owned_bytes, (int)tok);
        return ok_bound ? 0 : 1;
    }
}
