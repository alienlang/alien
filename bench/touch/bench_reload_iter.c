/*
 * bench/touch/bench_reload_iter.c -- Timing shim for the Alien dev hot
 * reload path (docs/TOUCH.md section 7.2 C3 row `alien-dev-hot-reload`).
 *
 * Boots a persistent AmApp and persistent AmIosHost ONCE from the AMBC at
 * argv[1], applies the initial viewport patch through the host (committed),
 * then runs N trials in-process timing the REAL end-to-end:
 *     mutual-HMAC sign ->
 *     am_app_hot_reload_authenticated (schema-equal AMBC swap) ->
 *     am_ios_host_apply_patch (checked == AM_OK + !need_reset) ->
 *     am_app_commit
 *
 * CLI:  bench_reload_iter <new_app.ambc> [--trials N]
 *
 * Exits 0 on success, prints a terse diagnostic to stderr and exits non-zero
 * on any failure (invalid key, replay, tampered payload, non-OK host apply,
 * requested reset mid-run, unexpected rc from any engine entrypoint).
 *
 * Note: Functional authentication coverage lives in
 * tests/touch/test_wave2_aot_reload.aln + test_wave2_aot_harness.c
 * (invalid-key / replay / tamper / prebody-cap). This binary is a timing
 * shim ONLY; it uses the host-side mutual-HMAC helpers to produce a valid
 * request every trial so the timing reflects the actual work.
 * Build:
 *   Compile the am_ios, am_core, am_core_aot, am_core_reload, am_anim, am_codec, am_layout, am_reload,
 *   am_reconcile and am_vm leaves with `build/alien --alien-s --hidden --target x86-64-linux -O2 --verify-ir`.
 *   clang -std=c11 -O2 -Wall -Wextra -Werror \
 *     -Iext/touch/core -Iext/touch/ios \
 *     bench/touch/bench_reload_iter.c ext/touch/core/am_*.c \
 *     ext/touch/ios/am_ios_reconciler.c ext/touch/ios/AMUIKitMockRuntime.c \
 *     am_ios_leaf_s.o am_core_leaf_s.o am_core_aot_leaf_s.o am_core_reload_leaf_s.o \
 *     am_anim_leaf_s.o am_codec_leaf_s.o am_layout_leaf_s.o am_reload_leaf_s.o \
 *     am_reconcile_leaf_s.o am_vm_leaf_s.o -o bench-reload-iter
 */
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "am_mem.h"
#include "am_runtime.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"

static int die(const char *msg) {
    fprintf(stderr, "bench_reload_iter: %s\n", msg);
    return EXIT_FAILURE;
}

/* Read the full file at `path` into a fresh heap allocation; caller frees. */
static uint8_t *slurp(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (n < 0) { fclose(f); return NULL; }
    uint8_t *b = (uint8_t *)malloc((size_t)n ? (size_t)n : 1);
    if (!b) { fclose(f); return NULL; }
    if (n > 0 && fread(b, 1, (size_t)n, f) != (size_t)n) {
        fclose(f); free(b); return NULL;
    }
    fclose(f);
    *out_len = (size_t)n;
    return b;
}

static void prand_bytes(uint8_t *out, size_t n, uint64_t seed) {
    uint64_t s = seed ? seed : UINT64_C(0xDEADBEEFCAFEBABE);
    for (size_t i = 0; i < n; ++i) {
        s ^= s << 13; s ^= s >> 7; s ^= s << 17;
        out[i] = (uint8_t)(s & 0xFF);
    }
}

static int build_viewport_amev(uint8_t *buf, size_t cap,
                               uint32_t view_epoch, uint32_t frame_seq,
                               uint32_t env_gen) {
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 16;
    r.arg1 = 1024 * AM_Q4_UNIT;
    r.arg2 = 768 * AM_Q4_UNIT;
    r.aux_seq = env_gen;
    int h = am_amev_write_header(buf, cap, 0, view_epoch, frame_seq, 1);
    if (h < 0) return h;
    int rc = am_amev_write_record(buf + h, cap - (size_t)h, &r);
    return rc < 0 ? rc : h + rc;
}

/* Decode a canonical AMMQ measure-request buffer and emit the matching
 * canonical AMMR measure response. Uses the shared `am_rd_*` helpers so
 * every u32/i32/u16 load avoids signed-shift UB (Neon R2 L-3) and bounds-
 * checks `pos + 20 <= ammq_len` and `pos + 20 + text_len <= ammq_len` on
 * every record so a truncated AMMQ never reads past the buffer. */
static int fill_measures_canonical(uint8_t *ammr_buf, size_t cap,
                                   const uint8_t *ammq_buf, uint32_t ammq_len,
                                   uint64_t token, uint32_t env_gen) {
    if (ammq_len < 24U) return AM_ERR_INVALID;
    uint32_t req_count = am_rd_u32(ammq_buf + 20);
    uint16_t round = am_rd_u16(ammq_buf + 4);
    int hdr = am_ammr_write_header(ammr_buf, cap, round, token, env_gen, req_count);
    if (hdr < 0) return hdr;
    size_t off = (size_t)hdr;
    size_t pos = 24U; /* cursor into ammq_buf for the next record */
    for (uint32_t i = 0; i < req_count; ++i) {
        /* Per-record header is 20 bytes: req_id(4) size_q4(4) ... text_len@18(2). */
        if (pos + 20U > ammq_len) return AM_ERR_INVALID;
        uint32_t req_id = am_rd_u32(ammq_buf + pos);
        int32_t size_q4 = am_rd_i32(ammq_buf + pos + 8);
        uint16_t text_len = am_rd_u16(ammq_buf + pos + 18);
        if (pos + 20U + (size_t)text_len > ammq_len) return AM_ERR_INVALID;
        int32_t w = (int32_t)(text_len == 0 ? 0 : (uint32_t)text_len * 128U);
        int32_t h_q4 = size_q4 > 0 ? size_q4 : 224;
        if (off + 12U > cap) return AM_ERR_INVALID;
        for (int k = 0; k < 4; ++k) ammr_buf[off + k] = (uint8_t)((req_id >> (k*8)) & 0xFF);
        for (int k = 0; k < 4; ++k) ammr_buf[off + 4 + k] = (uint8_t)(((uint32_t)w >> (k*8)) & 0xFF);
        for (int k = 0; k < 4; ++k) ammr_buf[off + 8 + k] = (uint8_t)(((uint32_t)h_q4 >> (k*8)) & 0xFF);
        off += 12U;
        pos += 20U + (size_t)text_len;
    }
    return (int)off;
}

/* Build the mutual-HMAC authenticated reload request packet into out. */
static size_t build_request(const uint8_t key[32],
                            const uint8_t nonce_h[16],
                            const uint8_t nonce_c[16],
                            uint64_t reload_seq,
                            const uint8_t *ambc, uint32_t ambc_len,
                            uint8_t *out, size_t out_cap) {
    const size_t hdr = AM_RELOAD_REQ_HDR;
    if (out_cap < hdr + ambc_len) return 0;
    memcpy(out, nonce_c, 16);
    for (int i = 0; i < 8; ++i) out[16 + i] = (uint8_t)((reload_seq >> (i * 8)) & 0xFF);
    for (int i = 0; i < 4; ++i) out[24 + i] = (uint8_t)((ambc_len >> (i * 8)) & 0xFF);
    uint8_t mac[32];
    am_reload_client_mac(key, nonce_h, nonce_c, reload_seq, ambc, ambc_len, mac);
    memcpy(out + 28, mac, 32);
    memcpy(out + hdr, ambc, ambc_len);
    return hdr + ambc_len;
}

/* Drain any MEASURE_PENDING rounds with a canonical responder. */
static int drain_measures(AmApp *app, AmPatchEnvelope *pe, AmMeasureEnvelope *me,
                          int rc, const char *where) {
    for (int round = 0; rc == AM_STATUS_MEASURE_PENDING && round < 4; ++round) {
        static uint8_t ammr[64 * 1024];
        int alen = fill_measures_canonical(ammr, sizeof(ammr), me->ammq_bytes,
                                           me->ammq_len, me->pending_token,
                                           me->measure_env_gen);
        if (alen < 0) {
            fprintf(stderr, "bench_reload_iter: %s measures encode rc=%d\n", where, alen);
            return alen;
        }
        rc = am_app_provide_measures(app, me->pending_token, ammr, (size_t)alen, pe, me);
    }
    return rc;
}

int main(int argc, char **argv) {
    int trials = 1;
    if (argc < 2) {
        fprintf(stderr, "usage: bench_reload_iter <new_app.ambc> [--trials N]\n");
        return EXIT_FAILURE;
    }
    for (int i = 2; i + 1 < argc; ++i) {
        if (strcmp(argv[i], "--trials") == 0) {
            trials = atoi(argv[i + 1]);
            if (trials <= 0) trials = 1;
        }
    }
    size_t new_len = 0;
    uint8_t *new_ambc = slurp(argv[1], &new_len);
    if (!new_ambc || new_len == 0) return die("cannot read new AMBC");

    /* Persistent AmApp booted ONCE before the trial loop (Neon H6 C3). */
    AmApp *app = am_app_create(0);
    if (!app) { free(new_ambc); return die("am_app_create"); }
    int rc = am_app_load_bytecode(app, new_ambc, new_len);
    if (rc != AM_OK) {
        am_app_destroy(app); free(new_ambc);
        fprintf(stderr, "am_app_load_bytecode rc=%d\n", rc);
        return EXIT_FAILURE;
    }

    /* Persistent iOS mock host booted ONCE: accumulates the shadow tree
     * across every reload so applies are byte-clean (Neon H3 end-to-end). */
    AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0, &ops, &mock);
    if (!host) { am_app_destroy(app); free(new_ambc); return die("am_ios_host_create"); }
    if (am_ios_host_load_bytecode(host, new_ambc, new_len) != AM_OK) {
        am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
        return die("am_ios_host_load_bytecode");
    }

    /* Boot the app with a VIEWPORT so the subsequent hot reload has a tree. */
    uint8_t vp[256];
    int n = build_viewport_amev(vp, sizeof(vp), 0, 0, 1);
    if (n < 0) {
        am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
        return die("viewport encode");
    }
    AmPatchEnvelope boot_pe;
    AmMeasureEnvelope boot_me;
    rc = am_app_step(app, vp, (size_t)n, &boot_pe, &boot_me);
    rc = drain_measures(app, &boot_pe, &boot_me, rc, "boot");
    if (rc != AM_STATUS_PATCH_PENDING) {
        am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
        fprintf(stderr, "boot step rc=%d\n", rc);
        return EXIT_FAILURE;
    }
    bool boot_reset = false;
    int boot_apply = am_ios_host_apply_patch(host, &boot_pe, &boot_reset);
    if (boot_apply != AM_OK || boot_reset) {
        am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
        fprintf(stderr, "boot host apply rc=%d need_reset=%d\n", boot_apply, (int)boot_reset);
        return EXIT_FAILURE;
    }
    rc = am_app_commit(app, boot_pe.pending_token);
    if (rc != AM_OK) {
        am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
        return die("boot commit");
    }

    /* Build HMAC key + host/client nonces deterministically ONCE. */
    uint8_t key[32], nonce_h[16];
    prand_bytes(key, sizeof(key), (uint64_t)time(NULL));
    prand_bytes(nonce_h, sizeof(nonce_h), 0x1111);

    AmReloadAuth auth;
    am_reload_auth_init(&auth, key);

    /* Run N trials in-process so the timing reflects the REAL end-to-end
     * mutual-HMAC reload + apply + commit cost (persistent AmApp + persistent
     * AmIosHost, zero process-startup overhead). Prints one
     * `trial_ns=<ns>` line per trial so callers can median across trials
     * (Neon R2 M-3 C3 Alien hot-reload). */
    static uint8_t req[AM_RELOAD_REQ_HDR + AM_BC_MAX_BYTES];
    for (int t = 0; t < trials; ++t) {
        uint8_t nonce_c[16];
        prand_bytes(nonce_c, sizeof(nonce_c), 0x2222u + (uint64_t)t);
        am_reload_challenge(&auth, nonce_h);
        size_t req_len = build_request(key, nonce_h, nonce_c, (uint64_t)(t + 1),
                                       new_ambc, (uint32_t)new_len,
                                       req, sizeof(req));
        if (req_len == 0) {
            am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
            return die("build_request");
        }

        struct timespec ts0, ts1;
        clock_gettime(CLOCK_MONOTONIC, &ts0);

        AmPatchEnvelope pe;
        AmMeasureEnvelope me;
        uint8_t host_mac[32];
        rc = am_app_hot_reload_authenticated(app, &auth, req, req_len,
                                             NULL, 0, &pe, &me, host_mac);
        rc = drain_measures(app, &pe, &me, rc, "reload");
        if (rc != AM_STATUS_PATCH_PENDING) {
            am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
            fprintf(stderr, "trial %d am_app_hot_reload_authenticated rc=%d\n", t, rc);
            return EXIT_FAILURE;
        }

        bool need_reset = false;
        int apply_rc = am_ios_host_apply_patch(host, &pe, &need_reset);
        if (apply_rc != AM_OK || need_reset) {
            am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
            fprintf(stderr, "trial %d host apply rc=%d need_reset=%d\n",
                    t, apply_rc, (int)need_reset);
            return EXIT_FAILURE;
        }

        rc = am_app_commit(app, pe.pending_token);
        if (rc != AM_OK) {
            am_ios_host_destroy(host); am_app_destroy(app); free(new_ambc);
            fprintf(stderr, "trial %d post-reload commit rc=%d\n", t, rc);
            return EXIT_FAILURE;
        }

        clock_gettime(CLOCK_MONOTONIC, &ts1);
        long long dns = (long long)(ts1.tv_sec - ts0.tv_sec) * 1000000000LL
                        + (long long)(ts1.tv_nsec - ts0.tv_nsec);
        if (dns < 0) dns = 0;
        printf("trial_ns=%lld\n", dns);
    }

    am_ios_host_destroy(host);
    am_app_destroy(app);
    free(new_ambc);
    return EXIT_SUCCESS;
}
