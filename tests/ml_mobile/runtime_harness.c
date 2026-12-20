/* Native hosted test harness for Wave 1 Track 5 core text runtime (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 7.2 to 7.7 and 10.2). Exercises state machine & poisoning, admission ledger & cgroup
 * hooks, zero-allocation hot interval (--wrap interposition), and thread-pool audit.
 * Note: sampler/layout1/l2-pad live in tests/ml_mobile/rt_kernel_unit.aln; E2E parity, stack/RSS
 * evidence, and FFI handle-table checks live in tests/ml_mobile/rt_runtime_alien.aln. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <fcntl.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
extern void ampk_interpose_open_track(int on);
extern void ampk_interpose_open_stats(uint64_t *anon_peak, uint64_t *anon_net, uint64_t *file_map,
                                      int *file_prot, uint64_t *threads, uint64_t *stack_sum);
#endif

static uint8_t *slurp_file(const char *path, size_t *out_len) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) return NULL;
    struct stat st;
    if (fstat(fd, &st) != 0 || st.st_size < 0) { close(fd); return NULL; }
    size_t sz = (size_t)st.st_size;
    uint8_t *buf = (uint8_t *)malloc(sz > 0u ? sz : 1u);
    if (!buf) { close(fd); return NULL; }
    size_t done = 0u;
    while (done < sz) {
        ssize_t n = read(fd, buf + done, sz - done);
        if (n <= 0) { free(buf); close(fd); return NULL; }
        done += (size_t)n;
    }
    close(fd);
    *out_len = sz;
    return buf;
}

typedef struct {
    const uint8_t *buf;
    size_t len;
    size_t pos;
    uint64_t declared_len;
} seq_ctx;

static int seq_read(void *ctx, uint8_t *dst, size_t n, size_t *out_n) {
    seq_ctx *c = (seq_ctx *)ctx;
    if (c->pos >= c->len) { *out_n = 0u; return 0; }
    size_t avail = c->len - c->pos;
    size_t take = avail < n ? avail : n;
    if (take > 997u) take = 997u; /* stress partial forward-only chunk reads */
    memcpy(dst, c->buf + c->pos, take);
    c->pos += take;
    *out_n = take;
    return 0;
}

static int seek_read_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n) {
    seq_ctx *c = (seq_ctx *)ctx;
    if (off >= c->len) { *out_n = 0u; return 0; }
    size_t avail = c->len - (size_t)off;
    size_t take = avail < n ? avail : n;
    memcpy(dst, c->buf + off, take);
    *out_n = take;
    return 0;
}

static int seq_size(void *ctx, uint64_t *out_size) {
    *out_size = ((seq_ctx *)ctx)->declared_len;
    return 0;
}

/* ---- Subcommand 1: State machine, poisoning, verify_hash tamper, stream framing negatives ---- */

/* Verify public ampk_open_path force_tier accepts supported tiers and rejects unsupported ones. */
static int check_force_tier_open(const char *good_path, const ampk_open_opts *base_opts) {
    ampk_cpu_features feats = ampk_cpu_detect();
    ampk_err err = {0, NULL};
    static const char *const k_tiers[5] = {"scalar", "neon", "dotprod", "i8mm", "bogus_tier"};
    for (int ti = 0; ti < 5; ti++) {
        ampk_open_opts to = *base_opts;
        to.force_tier = k_tiers[ti];
        const ampk_tier *found = ampk_find_tier(k_tiers[ti]);
        int want_ok = (found != NULL) && ampk_tier_supported(found, feats);
        ampk_model *tm = NULL;
        int rc = ampk_open_path(good_path, &to, &tm, &err);
        if (want_ok) {
            if (rc != AMPK_OK || !tm) {
                fprintf(stderr, "[FAIL] force_tier=%s unexpectedly failed rc=%d\n", k_tiers[ti], rc);
                return 0;
            }
            ampk_close(tm);
        } else {
            if (rc != AMPK_ERR_UNSUPPORTED || tm != NULL) {
                fprintf(stderr, "[FAIL] unsupported force_tier=%s returned rc=%d (want UNSUPPORTED)\n", k_tiers[ti], rc);
                if (tm) ampk_close(tm);
                return 0;
            }
        }
    }
    return 1;
}

/* Verify stream framing, FIFO, post-prefix format corruption, and tier/backend errors keep *out == NULL. */
static int check_state_open_errors(const char *good_path, uint8_t *raw, size_t fsz, ampk_open_opts opts) {
    ampk_err err = {0, NULL};
    ampk_model *m = NULL;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_reader rd_seek = {seek_read_at, NULL, seq_size, &sc};
    sc.len = fsz - 1u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] truncated seq stream opened\n"); return 0;
    }
    sc.len = fsz - 5u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd_seek, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] seekable read_at truncated trailing optional opened\n"); return 0;
    }
    uint8_t *grown = (uint8_t *)malloc(fsz + 1u);
    if (!grown) return 0;
    memcpy(grown, raw, fsz); grown[fsz] = 0u;
    sc.buf = grown; sc.len = fsz + 1u; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] trailing-byte stream opened\n"); free(grown); return 0;
    }
    free(grown);
    char fifo_path[256];
    snprintf(fifo_path, sizeof(fifo_path), "%s.fifo", good_path);
    unlink(fifo_path);
    if (mkfifo(fifo_path, 0600) != 0) { fprintf(stderr, "[FAIL] mkfifo setup failed\n"); return 0; }
    int frc = ampk_open_path(fifo_path, &opts, &m, &err);
    unlink(fifo_path);
    if (frc != AMPK_ERR_FORMAT || m != NULL) { fprintf(stderr, "[FAIL] fifo path did not fail AMPK_ERR_FORMAT\n"); return 0; }
    char bad_path[256];
    snprintf(bad_path, sizeof(bad_path), "%s.badfmt", good_path);
    raw[AMPK_PREFIX_BYTES] ^= 0xFFu;
    FILE *bf = fopen(bad_path, "wb");
    int wok = 0;
    if (bf) {
        wok = (fwrite(raw, 1u, fsz, bf) == fsz);
        if (fclose(bf) != 0) wok = 0;
    }
    raw[AMPK_PREFIX_BYTES] ^= 0xFFu;
    if (!wok) { unlink(bad_path); fprintf(stderr, "[FAIL] badfmt setup failed\n"); return 0; }
    int brc = ampk_open_path(bad_path, &opts, &m, &err);
    unlink(bad_path);
    if (brc != AMPK_ERR_FORMAT || m != NULL) {
        fprintf(stderr, "[FAIL] post-prefix corrupt path did not fail AMPK_ERR_FORMAT with m==NULL\n"); return 0;
    }
    opts.force_tier = "nonexistent_tier";
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED || m != NULL) {
        fprintf(stderr, "[FAIL] bogus force_tier allowed\n"); return 0;
    }
    if (!ampk_cpu_detect().dotprod) {
        opts.force_tier = "dotprod";
        if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED || m != NULL) {
            fprintf(stderr, "[FAIL] force_tier=dotprod allowed without DotProd CPU support\n"); return 0;
        }
    }
    return 1;
}

static int cmd_state(const char *good_path, const char *nan_path) {
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(good_path, &fsz);
    if (!raw) return 1;
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    ampk_err err = {0, NULL};

    if (!check_force_tier_open(good_path, &opts)) { free(raw); return 1; }

    ampk_open_opts to_pin = opts;
    to_pin.threads = 4u;
    to_pin.disable_thread_pinning = 1u;
    ampk_model *mpin = NULL;
    if (ampk_open_path(good_path, &to_pin, &mpin, &err) != AMPK_OK || !mpin) {
        fprintf(stderr, "[FAIL] disable_thread_pinning=1 open failed\n");
        free(raw); return 1;
    }
    int32_t pin_toks[4] = {1, 2, 3, 4};
    if (ampk_prefill(mpin, pin_toks, 4, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] disable_thread_pinning=1 prefill failed\n");
        ampk_close(mpin); free(raw); return 1;
    }
    ampk_close(mpin);

    /* 1-bit flip fails ampk_verify_hash. */
    raw[fsz - 1u] ^= 1u;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    if (ampk_verify_hash(&rd, &err) != AMPK_ERR_FORMAT) { fprintf(stderr, "[FAIL] 1-bit flip passed verify_hash\n"); return 1; }
    raw[fsz - 1u] ^= 1u;

    /* Truncated/oversized streams, FIFO, post-prefix format corruption, and bogus force_tier keep *out NULL. */
    ampk_model *m = NULL;
    if (!check_state_open_errors(good_path, raw, fsz, opts)) { free(raw); return 1; }

    /* Unknown backend enum and e==NULL disable_avail_check must return AMPK_ERR_ARG. */
    opts.backend = 99u;
    if (ampk_open_path(good_path, &opts, &m, NULL) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] unknown backend allowed\n"); return 1; }
    opts.backend = AMPK_BACKEND_CPU;
    opts.memory_ceiling = 0u;
    if (ampk_open_path(good_path, &opts, &m, NULL) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] e==NULL disable_avail_check returned wrong code\n"); return 1; }
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;

    /* AMPK_WEIGHTS_MAP on reader rejected; Metal required rejected. */
    opts.weights = AMPK_WEIGHTS_MAP;
    sc.buf = raw; sc.len = fsz; sc.pos = 0u; sc.declared_len = fsz;
    if (ampk_open_reader(&rd, &opts, &m, &err) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] map on reader allowed\n"); return 1; }
    opts.weights = AMPK_WEIGHTS_COPY;
    opts.backend = AMPK_BACKEND_METAL_REQUIRED;
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_ERR_UNSUPPORTED) { fprintf(stderr, "[FAIL] metal req allowed\n"); return 1; }
    opts.backend = AMPK_BACKEND_CPU;

    /* Valid open: verify EMPTY/NO_LOGITS/arg checks/stubs. */
    if (ampk_open_path(good_path, &opts, &m, &err) != AMPK_OK) return 1;
    int32_t vocab = 99, tok = 0;
    ampk_sampling sp = {0.0, 0, 1.0, 0.0, 1.0, 1u};
    if (ampk_logits(m, &vocab) != NULL || vocab != 0) return 1;
    if (ampk_sample(m, &sp, &tok, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_decode(m, &sp, &tok, &err) != AMPK_ERR_ARG) return 1;
    int32_t bad_tok = 9999;
    if (ampk_prefill(m, &bad_tok, 1, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_reset(m, 1, &err) != AMPK_ERR_ARG || ampk_reset(m, -1, &err) != AMPK_ERR_ARG) return 1;
    int32_t tk_out[4] = {0, 0, 0, 0}, tk_n = 0;
    if (ampk_tokenize(m, (const uint8_t *)"hi", 2, 0, tk_out, 1, &tk_n, &err) != AMPK_ERR_ARG) return 1;
    if (ampk_tokenize(m, (const uint8_t *)"hi", 2, 0, tk_out, 4, &tk_n, &err) != AMPK_OK ||
        tk_n != 2 || tk_out[0] != 'h' || tk_out[1] != 'i') return 1;
    if (ampk_audio_encode(m, NULL, 0, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_vad_step(m, NULL, NULL, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_vad_reset(m, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    if (ampk_image_embed(m, NULL, 0, 0, 0, 0, NULL, NULL, &err) != AMPK_ERR_UNSUPPORTED) return 1;
    ampk_close(m);

    /* Non-finite injection package: test multi-chunk prefill failing in chunk 2 (committed_pos > 0 preserved!),
     * poisoning model, recovering via reset(keep_pos > 0), and also fresh failure + reset(0). */
    if (ampk_open_path(nan_path, &opts, &m, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] could not open nan package: %d %s\n", err.code, err.message ? err.message : "");
        return 1;
    }
    int32_t ok_toks[4] = {1, 2, 3, 4};
    if (ampk_prefill(m, ok_toks, 4, &err) != AMPK_OK) { ampk_close(m); return 1; }
    int32_t bad_batch[10] = {1, 2, 3, 4, 5, 6, 7, 8, 0, 1}; /* chunk 1 ok (8 toks), chunk 2 hits NaN at tok 0! */
    if (ampk_prefill(m, bad_batch, 10, &err) != AMPK_ERR_NONFINITE) {
        fprintf(stderr, "[FAIL] multi-chunk NaN prefill did not return AMPK_ERR_NONFINITE (got %d)\n", err.code);
        ampk_close(m); return 1;
    }
    if (ampk_logits(m, &vocab) != NULL || ampk_append(m, 1, &err) != AMPK_ERR_ARG || ampk_sample(m, &sp, &tok, &err) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] model not poisoned after STEP failure\n");
        ampk_close(m); return 1;
    }
    /* committed_pos must still be 4 (so reset(5) fails, reset(4) clears POISONED -> NO_LOGITS!). */
    if (ampk_reset(m, 5, &err) != AMPK_ERR_ARG) { fprintf(stderr, "[FAIL] committed_pos changed on failed prefill\n"); ampk_close(m); return 1; }
    if (ampk_reset(m, 4, &err) != AMPK_OK) { fprintf(stderr, "[FAIL] reset(4) failed on poisoned model\n"); ampk_close(m); return 1; }
    if (ampk_logits(m, &vocab) != NULL || ampk_append(m, 1, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] post-reset(4) append(1) failed\n"); ampk_close(m); return 1;
    }
    if (ampk_reset(m, 0, &err) != AMPK_OK || ampk_append(m, 1, &err) != AMPK_OK) {
        fprintf(stderr, "[FAIL] post-reset(0) append(1) failed\n"); ampk_close(m); return 1;
    }
    ampk_close(m);
    free(raw);
    printf("[PASS] state machine: transitions, poisoning, partial-chunk reset(keep_pos) + reset(0) recovery, verify_hash tamper, seek/seq/FIFO framing\n");
    return 0;
}

/* ---- Subcommand 2: Admission ledger, ceiling, double-subtraction, cgroup headroom ---- */

typedef struct { uint64_t val; int valid; } hook_val;
static uint64_t read_hook(void *ctx, int *valid) {
    hook_val *h = (hook_val *)ctx;
    *valid = h->valid;
    return h->val;
}

static int cmd_admission(const char *pkg_path) {
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 2u;
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) return 1;
    if (bi.total_bytes != bi.owned_bytes + bi.measured_bytes || bi.margin_bytes < AMPK_MARGIN_FLOOR) return 1;

    /* disable_avail_check without ceiling must return AMPK_ERR_ARG. */
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 0u;
    ampk_model *m1 = NULL, *m2 = NULL;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_ARG) return 1;

    /* Ceiling 1 byte below B fails with AMPK_ERR_MEMORY; ledger stays 0. */
    opts.memory_ceiling = bi.total_bytes - 1u;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_MEMORY) return 1;
    uint64_t r0 = 1u, rcg0 = 1u;
    ampk_test_ledger_totals(&r0, &rcg0);
    if (r0 != 0u || rcg0 != 0u) return 1;

    /* Injected available just below B + margin(B) fails; exact B + margin(B) succeeds. */
    opts.disable_avail_check = 0u;
    opts.memory_ceiling = 0u;
    hook_val av = {bi.total_bytes + bi.margin_bytes - 1u, 1};
    hook_val cg = {0u, 0};
    ampk_test_set_avail_hook(read_hook, &av);
    ampk_test_set_cgroup_hook(read_hook, &cg);
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_ERR_MEMORY) return 1;

    av.val = bi.total_bytes + bi.margin_bytes;
    if (ampk_open_path(pkg_path, &opts, &m1, &err) != AMPK_OK) return 1;
    ampk_test_ledger_totals(&r0, &rcg0);
    if (r0 != bi.total_bytes || rcg0 != bi.cgroup_bytes) { ampk_close(m1); return 1; }

    /* Second open with double-subtraction conservatism: needs 2*B + margin(B), so 2*B + margin(B) - 1 fails! */
    av.val = 2u * bi.total_bytes + bi.margin_bytes - 1u;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_ERR_MEMORY) { ampk_close(m1); return 1; }

    /* Cgroup limit appears between open 1 and open 2 (Section 7.3 step 4): map mode B_cg includes mapped weights! */
    av.val = 1024ull * 1024ull * 1024ull;
    opts.weights = AMPK_WEIGHTS_MAP;
    sc.pos = 0u;
    ampk_budget_info bi_map;
    if (ampk_budget(&rd, &opts, &bi_map, &err) != AMPK_OK) { ampk_close(m1); return 1; }
    uint64_t m_cg = bi_map.cgroup_bytes / 20u;
    if (m_cg < AMPK_MARGIN_FLOOR) m_cg = AMPK_MARGIN_FLOOR;
    cg.valid = 1;
    cg.val = bi.cgroup_bytes + bi_map.cgroup_bytes + m_cg - 1u;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_ERR_MEMORY) { ampk_close(m1); return 1; }
    cg.val = bi.cgroup_bytes + bi_map.cgroup_bytes + m_cg;
    if (ampk_open_path(pkg_path, &opts, &m2, &err) != AMPK_OK) { ampk_close(m1); return 1; }

    ampk_close(m2);
    ampk_close(m1);
    ampk_test_set_avail_hook(NULL, NULL);
    ampk_test_set_cgroup_hook(NULL, NULL);
    ampk_test_ledger_totals(&r0, &rcg0);
    free(raw);
    if (r0 != 0u || rcg0 != 0u) return 1;
#if defined(__linux__)
    /* Regression: mountinfo cgroup2 line straddling a 4096-byte read() boundary and EOF without LF. */
    {
        int pfd[2];
        if (pipe(pfd) != 0) return 1;
        const char *dummy = "22 1 0:21 / /proc rw,nosuid - proc proc rw\n";
        size_t dlen = strlen(dummy);
        size_t written = 0u;
        while (written + dlen <= 4070u) {
            if (write(pfd[1], dummy, dlen) != (ssize_t)dlen) { close(pfd[0]); close(pfd[1]); return 1; }
            written += dlen;
        }
        const char *cg_line = "35 28 0:30 /sub /sys/fs/cgroup/ rw,nosuid - cgroup2 cgroup2 rw";
        if (write(pfd[1], cg_line, strlen(cg_line)) != (ssize_t)strlen(cg_line)) {
            close(pfd[0]); close(pfd[1]); return 1;
        }
        close(pfd[1]);
        char mnt[256] = {0}, root[256] = {0};
        int found = ampk_test_find_cgroup2_mount_fd(pfd[0], mnt, sizeof(mnt), root, sizeof(root));
        close(pfd[0]);
        if (found != 1 || strcmp(mnt, "/sys/fs/cgroup") != 0 || strcmp(root, "/sub") != 0) return 1;
    }
#endif
    printf("[PASS] admission: budget, ceiling, double-subtraction, mid-flight cgroup limit, mapped B_cg, clean ledger\n");
    return 0;
}

/* ---- Subcommand 3: Zero-allocation hot interval + canary ---- */

static int cmd_hot_alloc(const char *pkg_path) {
#ifdef AMPK_HAVE_INTERPOSE
    /* First verify interposer canary catches a real malloc/free pair (opaque function ptr defeats elision)! */
    ampk_interpose_arm(1);
    void *(*volatile do_malloc)(size_t) = malloc;
    void (*volatile do_free)(void *) = free;
    void *canary = do_malloc(32u);
    do_free(canary);
    ampk_interpose_arm(0);
    uint64_t ca = 0u, cm = 0u, ct = 0u;
    if (ampk_interpose_total(&ca, &cm, &ct) < 2u) {
        fprintf(stderr, "[FAIL] alloc interposer canary failed to detect malloc/free\n");
        return 1;
    }

    ampk_open_opts opts;
    memset(&opts, 0, sizeof(opts));
    opts.threads = 4u;
    opts.disable_avail_check = 1u;
    opts.memory_ceiling = 256ull * 1024ull * 1024ull;
    size_t fsz = 0u;
    uint8_t *raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    seq_ctx sc = {raw, fsz, 0u, fsz};
    ampk_reader rd = {NULL, seq_read, seq_size, &sc};
    ampk_budget_info bi;
    ampk_err err = {0, NULL};
    if (ampk_budget(&rd, &opts, &bi, &err) != AMPK_OK) { free(raw); return 1; }
    free(raw);

    /* Measure open-time exact owned bound (Section 7.4): peak anon slab reservation + spawned stacks == owned_bytes! */
    ampk_model *m = NULL;
    ampk_interpose_open_track(1);
    int orc = ampk_open_path(pkg_path, &opts, &m, &err);
    ampk_interpose_open_track(0);
    if (orc != AMPK_OK) return 1;
    uint64_t o_peak = 0u, o_anon = 0u, o_fmap = 0u, o_thr = 0u, o_stk = 0u;
    int o_fprot = 0;
    ampk_interpose_open_stats(&o_peak, &o_anon, &o_fmap, &o_fprot, &o_thr, &o_stk);
    if (o_anon != bi.slab_bytes || o_peak + o_stk != bi.owned_bytes || o_fmap != 0u ||
        o_thr != 3u || o_stk != 3u * bi.worker_stack_bytes) {
        fprintf(stderr, "[FAIL] COPY open-time owned bound mismatch: peak=%llu anon=%llu stk=%llu owned=%llu thr=%llu\n",
                (unsigned long long)o_peak, (unsigned long long)o_anon, (unsigned long long)o_stk,
                (unsigned long long)bi.owned_bytes, (unsigned long long)o_thr);
        ampk_close(m); return 1;
    }

    /* ARM AFTER OPEN RETURNS -> HOT INTERVAL (Section 7.5). */
    ampk_interpose_arm(1);
    int32_t toks[66];
    for (int i = 0; i < 66; i++) toks[i] = i % 256;
    int rc = ampk_prefill(m, toks, 66, &err);
    ampk_sampling sp = {0.8, 32, 0.9, 0.05, 1.1, 42u};
    int32_t dt = -1;
    if (rc == AMPK_OK) rc = ampk_decode(m, &sp, &dt, &err);
    if (rc == AMPK_OK) rc = ampk_decode(m, &sp, &dt, &err);
    const uint8_t *tb = NULL; size_t tl = 0u;
    if (rc == AMPK_OK) rc = ampk_token_bytes(m, dt, &tb, &tl);
    if (rc == AMPK_OK) rc = ampk_reset(m, 32, &err);
    if (rc == AMPK_OK) rc = ampk_append(m, 5, &err);
    if (rc == AMPK_OK) rc = ampk_reset(m, 0, &err);
    if (rc == AMPK_OK) rc = ampk_prefill(m, toks, 8, &err);
    ampk_interpose_arm(0);
    /* DISARMED BEFORE ampk_close. */
    uint64_t a = 0u, mp = 0u, th = 0u;
    uint64_t tot = ampk_interpose_total(&a, &mp, &th);
    ampk_close(m);
    if (rc != AMPK_OK || tot != 0u) {
        fprintf(stderr, "[FAIL] hot-interval allocations detected: rc=%d alloc=%llu map=%llu thread=%llu\n",
                rc, (unsigned long long)a, (unsigned long long)mp, (unsigned long long)th);
        return 1;
    }

    /* Also verify AMPK_WEIGHTS_MAP open-time owned bound + exact read-only file mapping extent! */
    opts.weights = AMPK_WEIGHTS_MAP;
    opts.threads = 2u;
    raw = slurp_file(pkg_path, &fsz);
    if (!raw) return 1;
    sc.buf = raw; sc.len = fsz; sc.pos = 0u; sc.declared_len = fsz;
    ampk_budget_info bi_map;
    if (ampk_budget(&rd, &opts, &bi_map, &err) != AMPK_OK) { free(raw); return 1; }
    free(raw);
    ampk_interpose_open_track(1);
    orc = ampk_open_path(pkg_path, &opts, &m, &err);
    ampk_interpose_open_track(0);
    if (orc != AMPK_OK) return 1;
    ampk_interpose_open_stats(&o_peak, &o_anon, &o_fmap, &o_fprot, &o_thr, &o_stk);
    ampk_close(m);
    if (o_anon != bi_map.slab_bytes || o_peak + o_stk != bi_map.owned_bytes ||
        o_fmap != bi_map.mapped_weights_bytes || o_fprot != PROT_READ || o_thr != 1u) {
        fprintf(stderr, "[FAIL] MAP open-time owned bound mismatch: peak=%llu stk=%llu owned=%llu fmap=%llu (want %llu) prot=%d\n",
                (unsigned long long)o_peak, (unsigned long long)o_stk, (unsigned long long)bi_map.owned_bytes,
                (unsigned long long)o_fmap, (unsigned long long)bi_map.mapped_weights_bytes, o_fprot);
        return 1;
    }
    printf("[PASS] hot-interval zero-alloc: exact COPY+MAP owned_bytes (%llu/%llu) + 0 alloc, 0 map, 0 thread-create across 4-thread prefill/decode/sample/reset (canary caught %llu)\n",
           (unsigned long long)bi.owned_bytes, (unsigned long long)bi_map.owned_bytes, (unsigned long long)ca);
    return 0;
#else
    (void)pkg_path;
    fprintf(stderr, "[FAIL] built without AMPK_HAVE_INTERPOSE\n");
    return 1;
#endif
}

typedef struct {
    _Atomic uint64_t total_count;
    _Atomic uint64_t calls;
    uint32_t expected_total;
} pool_huge_ctx;

static int pool_huge_task_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_huge_ctx *hc = (pool_huge_ctx *)ctx;
    if (atomic_fetch_add_explicit(&hc->calls, 1u, memory_order_relaxed) > 2000u) return AMPK_ERR_ARG;
    if (end < begin || end > hc->expected_total) return AMPK_ERR_ARG;
    atomic_fetch_add_explicit(&hc->total_count, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

static int pool_noop_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    _Atomic uint64_t *acc = (_Atomic uint64_t *)ctx;
    if (acc) atomic_fetch_add_explicit(acc, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

typedef struct {
    _Atomic uint32_t seen[64];
    uint32_t total;
    uint32_t fail_item;
} pool_exact_ctx;

static int pool_exact_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_exact_ctx *ec = (pool_exact_ctx *)ctx;
    if (end < begin || end > ec->total) return AMPK_ERR_ARG;
    for (uint32_t i = begin; i < end; i++) {
        if (i == ec->fail_item) return AMPK_ERR_NONFINITE;
        atomic_fetch_add_explicit(&ec->seen[i], 1u, memory_order_relaxed);
    }
    return AMPK_OK;
}

/* Regression checks for ampk_pool.c: 64-bit dynamic cursor (no u32 wrap near UINT32_MAX),
 * minimum stack size / alignment / NULL fn validation, idempotent destroy, and post-destroy run. */
static int cmd_pool_audit(void) {
    size_t sz = ampk_pool_struct_bytes(8u);
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, sz + 64u) != 0 || !mem) return 1;
    if (ampk_pool_init((uint8_t *)mem + 8u, 2u, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: misaligned mem accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_init(mem, 2u, 16384u, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: undersized stack accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: NULL fn accepted\n");
        free(mem);
        return 1;
    }
    static const uint32_t nts[3] = {2u, 4u, 8u};
    static const uint32_t totals[3] = {0xFFFFFFFFu, 0xFFFFFFFEu, 0xFFFFFF01u};
    for (size_t ni = 0u; ni < 3u; ni++) {
        uint32_t nt = nts[ni];
        if (ampk_pool_init(mem, nt, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_OK) {
            fprintf(stderr, "[FAIL] pool-audit: init nt=%u failed\n", nt);
            free(mem);
            return 1;
        }
        if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG ||
            ampk_pool_run_dyn(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
            fprintf(stderr, "[FAIL] pool-audit: NULL fn on active pool accepted\n");
            ampk_pool_destroy(mem);
            free(mem);
            return 1;
        }
        for (size_t ti = 0u; ti < 3u; ti++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_huge_ctx hc = {0u, 0u, totals[ti]};
                int rc = dyn ? ampk_pool_run_dyn(mem, totals[ti], pool_huge_task_fn, &hc)
                             : ampk_pool_run(mem, totals[ti], pool_huge_task_fn, &hc);
                uint64_t got = atomic_load_explicit(&hc.total_count, memory_order_relaxed);
                if (rc != AMPK_OK || got != (uint64_t)totals[ti]) {
                    fprintf(stderr, "[FAIL] pool-audit: dyn=%d nt=%u total=0x%X rc=%d got=%llu\n",
                            dyn, nt, totals[ti], rc, (unsigned long long)got);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        static const uint32_t smalls[6] = {1u, 2u, 3u, 5u, 9u, 37u};
        for (size_t si = 0u; si < 6u; si++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_exact_ctx ec;
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = UINT32_MAX;
                int rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                             : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_OK) {
                    fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
                for (uint32_t k = 0u; k < ec.total; k++) {
                    if (atomic_load_explicit(&ec.seen[k], memory_order_relaxed) != 1u) {
                        fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u slot=%u\n", dyn, nt, ec.total, k);
                        ampk_pool_destroy(mem);
                        free(mem);
                        return 1;
                    }
                }
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = ec.total - 1u;
                rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                         : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_ERR_NONFINITE) {
                    fprintf(stderr, "[FAIL] pool-audit: err prop dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        ampk_pool_destroy(mem);
        ampk_pool_destroy(mem);
        _Atomic uint64_t post = 0u;
        if (ampk_pool_run(mem, 37u, pool_noop_fn, &post) != AMPK_OK ||
            atomic_load_explicit(&post, memory_order_relaxed) != 37u) {
            fprintf(stderr, "[FAIL] pool-audit: post-destroy fallback failed\n");
            free(mem);
            return 1;
        }
    }
    free(mem);
    printf("[PASS] pool-audit: u64 cursor, stack/align/fn guards, idempotent destroy\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    if (strcmp(argv[1], "pool-audit") == 0) return cmd_pool_audit();
    if (strcmp(argv[1], "state") == 0 && argc == 4) return cmd_state(argv[2], argv[3]);
    if (strcmp(argv[1], "admission") == 0 && argc == 3) return cmd_admission(argv[2]);
    if (strcmp(argv[1], "hot-alloc") == 0 && argc == 3) return cmd_hot_alloc(argv[2]);
    return 2;
}
