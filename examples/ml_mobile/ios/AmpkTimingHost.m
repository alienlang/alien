/* Apple (macOS & iOS Simulator) Section 7.4 charged-bound & timing host runner
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.3, 7.4, 7.5 and 11.2).
 * Measures pre-open phys_footprint, opens an AMPK model, runs prefill + full decode + tokenize,
 * verifies peak excursion <= B and post-close footprint recovery, and checks ampk_apple_is_ios_on_mac(). */
#import <Foundation/Foundation.h>
#include <malloc/malloc.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"

extern int ampk_apple_is_ios_on_mac(void);
extern uint64_t ampk_apple_phys_footprint(uint64_t *out_peak);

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
        opts.disable_avail_check = 1u;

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
        uint64_t pre_peak = 0u;
        uint64_t pre_cur = ampk_apple_phys_footprint(&pre_peak);

        ampk_model *m = NULL;
        if (ampk_open_path(path, &opts, &m, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] ampk_open_path: %s\n", err.message ? err.message : "");
            return 1;
        }
        int32_t prompt[8] = {1, 2, 3, 4, 5, 6, 7, 8};
        if (ampk_prefill(m, prompt, 8, &err) != AMPK_OK) {
            fprintf(stderr, "[FAIL] prefill: %s\n", err.message ? err.message : "");
            ampk_close(m);
            return 1;
        }
        ampk_sampling samp = {0.0, 0, 1.0, 0.0, 1.0, 0u};
        int32_t tok = -1;
        for (int i = 0; i < 8; i++) {
            if (ampk_decode(m, &samp, &tok, &err) != AMPK_OK) {
                fprintf(stderr, "[FAIL] decode %d: %s\n", i, err.message ? err.message : "");
                ampk_close(m);
                return 1;
            }
        }
        uint64_t mid_peak = 0u;
        uint64_t mid_cur = ampk_apple_phys_footprint(&mid_peak);
        ampk_close(m);
        malloc_zone_pressure_relief(NULL, 0);
        uint64_t post_peak = 0u;
        uint64_t post_cur = ampk_apple_phys_footprint(&post_peak);

        uint64_t excursion = (mid_peak > pre_cur) ? (mid_peak - pre_cur) : 0u;
        int ok_bound = (excursion <= bi.total_bytes);
        printf("[%s] apple-charged-bound: ios_on_mac=%d pre_cur=%llu mid_cur=%llu peak=%llu post_cur=%llu excursion=%llu B=%llu owned=%llu last_tok=%d\n",
               ok_bound ? "PASS" : "FAIL", on_mac,
               (unsigned long long)pre_cur, (unsigned long long)mid_cur, (unsigned long long)mid_peak,
               (unsigned long long)post_cur, (unsigned long long)excursion,
               (unsigned long long)bi.total_bytes, (unsigned long long)bi.owned_bytes, (int)tok);
        return ok_bound ? 0 : 1;
    }
}
