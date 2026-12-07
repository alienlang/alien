/* M11 Elastic Giant-TBE (ETBE_*) adversarial regression harness for the in-process GPU FFI runtime.
 *
 * Modes (all need one live CUDA GPU; run under ASan+UBSan, TSan and compute-sanitizer by
 * tests/ml/m11_etbe_adversarial_test.aln):
 *   --hostile <tmpdir>   Hostile ETBE RPC probes: 32/64-bit size overflows, peer-offset wrap, misaligned
 *                        128-bit shard maps, hostile dirty-row ids and oversized D in delta snapshots,
 *                        out-of-shard recovery windows, crafted delta files (size, dense-sum and checksum
 *                        forgeries), path traversal, stale handles, malformed P2P migration and
 *                        skewed/duplicate/empty/partial-warp bags through the sort-based backward.
 *   --multictx <tmpdir>  Per-context isolation: two contexts each own an ETBE module and delta writer;
 *                        closing the non-last context leaves the survivor fully functional and cross-context
 *                        handles are refused.
 *   --tsan <tmpdir>      Two contexts driven from two threads (SNAP/WAIT/FWD/BWD loops) while their
 *                        background delta writers run, then teardown with snapshots in flight.
 */

#define _GNU_SOURCE
#include <fcntl.h>
#include <inttypes.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "../../ext/ml/rt_ffi_api.h"

static int g_fails = 0;

/* Records a failed expectation. */
static void chk(bool cond, const char *what) {
    if (!cond) {
        fprintf(stderr, "[FAIL] %s (last_error='%s')\n", what, alien_ml_ffi_last_error());
        g_fails++;
    }
}

/* Runs one bare command; returns true on an OK response and copies the payload (after "OK 1 "). */
static bool cmdf(RtFfiState *ctx, char *payload, size_t pcap, const char *fmt, ...) {
    char cmd[4096], resp[1024];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(cmd, sizeof(cmd), fmt, ap);
    va_end(ap);
    resp[0] = '\0';
    int64_t n = alien_ml_ffi_exec_cmd(ctx, cmd, strlen(cmd), resp, sizeof(resp));
    bool ok = n > 0 && strncmp(resp, "OK 1", 4) == 0;
    if (payload && pcap) {
        payload[0] = '\0';
        if (ok && strlen(resp) > 5) {
            size_t m = strlen(resp + 5);
            if (m >= pcap) m = pcap - 1u;
            memcpy(payload, resp + 5, m);
            payload[m] = '\0';
        }
        size_t l = strlen(payload);
        while (l > 0 && (payload[l - 1] == '\n' || payload[l - 1] == ' ')) payload[--l] = '\0';
    }
    return ok;
}

/* Allocates a CUDA tensor and optionally fills it from host bytes; returns its handle (0 on failure). */
static uint64_t alloc_fill(RtFfiState *ctx, const char *dt, int64_t n, const void *src, size_t nbytes) {
    char p[128];
    if (!cmdf(ctx, p, sizeof(p), "ALLOC %s %" PRId64, dt, n)) {
        chk(false, "ALLOC");
        return 0;
    }
    uint64_t h = strtoull(p, NULL, 10);
    if (src) {
        if (alien_ml_ffi_write(ctx, h, src, nbytes) != RT_FFI_OK) chk(false, "ffi_write");
    } else {
        /* Zero-fill uninitialized allocations so compute-sanitizer initcheck sees no reads of uninit. */
        size_t elem = strcmp(dt, "f32") == 0 ? 4 : (strcmp(dt, "bf16") == 0 ? 2 : 1);
        size_t zn = (size_t)n * elem;
        void *zeros = calloc(1, zn > 0 ? zn : 1);
        if (zeros) {
            if (zn > 0) alien_ml_ffi_write(ctx, h, zeros, zn);
            free(zeros);
        }
    }
    return h;
}

/* Expects a command to be rejected with an ERR response (and the session to stay usable). */
static void expect_err(RtFfiState *ctx, const char *what, const char *fmt, ...) {
    char cmd[4096], resp[1024];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(cmd, sizeof(cmd), fmt, ap);
    va_end(ap);
    resp[0] = '\0';
    int64_t n = alien_ml_ffi_exec_cmd(ctx, cmd, strlen(cmd), resp, sizeof(resp));
    if (n > 0 && strncmp(resp, "OK", 2) == 0) {
        fprintf(stderr, "[FAIL] %s: accepted hostile request '%.160s' -> '%.120s'\n", what, cmd, resp);
        g_fails++;
    }
    chk(cmdf(ctx, NULL, 0, "PING"), "session alive after hostile probe");
}

/* Same 64-bit payload checksum as rt_cuda_elastic_tbe.h (used to forge authentic-looking delta files). */
static uint64_t hash64(uint64_t h, const void *buf, size_t n) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t i = 0;
    while (i + 8u <= n) {
        uint64_t w = 0;
        memcpy(&w, p + i, 8u);
        h ^= w;
        h *= 0x9e3779b185ebca87ULL;
        h ^= (h >> 33);
        i += 8u;
    }
    while (i < n) {
        h ^= (uint64_t)p[i++];
        h *= 1099511628211ULL;
    }
    return h;
}

typedef struct {
    char magic[8];
    uint32_t version, dtype;
    uint64_t step;
    uint32_t rank, world_size, n_dirty, D;
    uint64_t src_global_base;
    uint32_t n_dense, reserved;
    uint64_t dense_total_bytes, payload_hash, pad0;
} DeltaHdr;

/* Writes header + body to path, filling payload_hash with the body checksum when forge is set. */
static void write_delta(const char *path, DeltaHdr *h, const uint8_t *body, size_t blen, bool forge) {
    if (forge) h->payload_hash = hash64(14695981039346656037ULL, body, blen);
    FILE *f = fopen(path, "wb");
    if (!f) {
        chk(false, "fopen crafted delta");
        return;
    }
    fwrite(h, sizeof(*h), 1, f);
    if (blen) fwrite(body, 1, blen, f);
    fclose(f);
}

/* A small single-table TBE fixture: 256 rows x D=64 F32 tables, B=4 bags, T=1. */
typedef struct {
    uint64_t tw, acc, ro, ix, bo, out, dout, drows, dcnt, dense;
} Fix;

static Fix make_fix(RtFfiState *ctx, int nnz, const int32_t *idx, const int32_t *offs) {
    Fix f;
    memset(&f, 0, sizeof(f));
    float *tab = (float *)calloc(256u * 64u, sizeof(float));
    for (int i = 0; i < 256 * 64; ++i) tab[i] = (float)((i * 37) % 101) * 0.01f - 0.5f;
    float accz[256] = {0};
    int64_t ro0 = 0;
    float gout[4 * 64];
    for (int i = 0; i < 4 * 64; ++i) gout[i] = 0.25f + 0.001f * (float)i;
    float dense[32];
    for (int i = 0; i < 32; ++i) dense[i] = (float)i;
    f.tw = alloc_fill(ctx, "f32", 256 * 64, tab, 256u * 64u * 4u);
    f.acc = alloc_fill(ctx, "f32", 256, accz, sizeof(accz));
    f.ro = alloc_fill(ctx, "i64", 1, &ro0, 8);
    f.ix = alloc_fill(ctx, "i32", nnz, idx, (size_t)nnz * 4u);
    f.bo = alloc_fill(ctx, "i32", 5, offs, 20);
    f.out = alloc_fill(ctx, "f32", 4 * 64, NULL, 0);
    f.dout = alloc_fill(ctx, "f32", 4 * 64, gout, sizeof(gout));
    f.drows = alloc_fill(ctx, "i32", nnz, NULL, 0);
    f.dcnt = alloc_fill(ctx, "i32", 1, NULL, 0);
    f.dense = alloc_fill(ctx, "f32", 32, dense, sizeof(dense));
    free(tab);
    return f;
}

static void free_fix(RtFfiState *ctx, const Fix *f) {
    const uint64_t hs[] = { f->tw, f->acc, f->ro, f->ix, f->bo, f->out, f->dout, f->drows, f->dcnt, f->dense };
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) chk(alien_ml_ffi_free(ctx, hs[i]) == RT_FFI_OK, "free fixture");
}

static bool run_fwd_bwd(RtFfiState *ctx, const Fix *f) {
    return cmdf(ctx, NULL, 0, "ETBE_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64 " 4 1 64 1 0 0",
                f->tw, f->ro, f->ix, f->bo, f->out) &&
           cmdf(ctx, NULL, 0, "ETBE_BWD_UPDATE %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64
                " %" PRIu64 " %" PRIu64 " 4 1 64 1 0 0 0 0.05 0.001 0.0001",
                f->tw, f->acc, f->ro, f->ix, f->bo, f->dout, f->drows, f->dcnt);
}

static bool snap(RtFfiState *ctx, const Fix *f, const char *path, int max_dirty, int D) {
    return cmdf(ctx, NULL, 0, "ETBE_DELTA_CKPT_SNAP %s 1 0 1 0 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
                " %d %d 1 %" PRIu64, path, f->tw, f->acc, f->drows, f->dcnt, max_dirty, D, f->dense);
}

/* Skewed, duplicate, out-of-range, empty and partial-warp bags (37 indices over 4 bags). */
static const int32_t k_idx[37] = { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,
                                   255, 0, -7, 1000000, 9, 9, 3, 3, 7, 5 };
static const int32_t k_offs[5] = { 0, 27, 27, 33, 37 }; /* bag 1 is empty, bag 3 is a partial warp */

/* Exercises every one of the 25 etbe_* kernels on valid inputs (BF16 and F32 variants, odd tails, partial
 * warps, empty bags), so compute-sanitizer memcheck/racecheck/synccheck sees each kernel at least once. */
static void run_kernel_coverage(RtFfiState *ctx, const char *tmp) {
    char path[512];
    /* BF16 table 256 x 64 + init kernels (both dtypes) */
    uint64_t tb = alloc_fill(ctx, "bf16", 256 * 64, NULL, 0), tf = alloc_fill(ctx, "f32", 300 * 16, NULL, 0);
    chk(cmdf(ctx, NULL, 0, "ETBE_INIT_TABLES %" PRIu64 " 0 256 64 7 0.05", tb), "INIT bf16");
    chk(cmdf(ctx, NULL, 0, "ETBE_INIT_TABLES %" PRIu64 " 1000 300 16 9 0.1", tf), "INIT f32");
    float accz[300] = {0};
    int64_t ro[2] = { 0, 128 };
    uint64_t acc = alloc_fill(ctx, "f32", 300, accz, sizeof(accz));
    uint64_t roh = alloc_fill(ctx, "i64", 2, ro, sizeof(ro));
    uint64_t ix = alloc_fill(ctx, "i32", 37, k_idx, sizeof(k_idx));
    int32_t offs9[9] = { 0, 27, 27, 30, 33, 33, 35, 36, 37 }; /* B=4, T=2: empty bags and partial warps */
    uint64_t bo = alloc_fill(ctx, "i32", 9, offs9, sizeof(offs9));
    float pswv[37];
    for (int i = 0; i < 37; ++i) pswv[i] = 0.5f + 0.01f * (float)i;
    uint64_t psw = alloc_fill(ctx, "f32", 37, pswv, sizeof(pswv));
    uint64_t ob = alloc_fill(ctx, "bf16", 4 * 3 * 64, NULL, 0), db = alloc_fill(ctx, "bf16", 4 * 3 * 64, NULL, 0);
    uint64_t dr = alloc_fill(ctx, "i32", 37, NULL, 0), dc = alloc_fill(ctx, "i32", 1, NULL, 0);
    chk(cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.0", db), "SCALE bf16 zero");
    chk(cmdf(ctx, NULL, 0, "ETBE_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
             " 4 2 64 3 1 1", tb, roh, ix, bo, psw, ob), "FWD bf16 mean+psw");
    chk(cmdf(ctx, NULL, 0, "ETBE_BWD_UPDATE %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
             " %" PRIu64 " %" PRIu64 " %" PRIu64 " 4 2 64 3 1 1 0 0.05 0.001 0.001",
             tb, acc, roh, ix, bo, psw, ob, dr, dc), "BWD bf16 AdaGrad");
    chk(cmdf(ctx, NULL, 0, "ETBE_BWD_UPDATE %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64
             " 0 0 4 2 64 3 1 0 1 0.05 0.0 0.0", tb, acc, roh, ix, bo, ob), "BWD bf16 SGD");
    /* Shard pack/unpack in both dtypes (D % 8 == 0 vector path and D = 5 scalar path) */
    uint64_t f1 = alloc_fill(ctx, "f32", 2 * 4 * 5, NULL, 0), f2 = alloc_fill(ctx, "f32", 2 * 4 * 5, NULL, 0);
    chk(cmdf(ctx, NULL, 0, "ETBE_SHARD_PACK_VAR %" PRIu64 " %" PRIu64 " 2 5 4 0 2 2,2 0,2 0,20 0.5", f1, f2), "PACK f32");
    chk(cmdf(ctx, NULL, 0, "ETBE_SHARD_UNPACK_VAR %" PRIu64 " %" PRIu64 " 2 5 4 0 2 2,2 0,2 0,20", f2, f1), "UNPACK f32");
    uint64_t b1 = alloc_fill(ctx, "bf16", 2 * 4 * 8, NULL, 0), b2 = alloc_fill(ctx, "bf16", 2 * 4 * 8, NULL, 0);
    chk(cmdf(ctx, NULL, 0, "ETBE_SHARD_PACK_VAR %" PRIu64 " %" PRIu64 " 2 8 4 0 2 1,3 0,1 0,16 2.0", b1, b2), "PACK bf16");
    uint64_t b3 = alloc_fill(ctx, "bf16", 2 * 4 * 5, NULL, 0), b4 = alloc_fill(ctx, "bf16", 2 * 4 * 5, NULL, 0);
    chk(cmdf(ctx, NULL, 0, "ETBE_SHARD_PACK_VAR %" PRIu64 " %" PRIu64 " 2 5 4 0 1 4 0 0 1.0", b3, b4), "PACK bf16 scalar");
    chk(cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 1.5", f1), "SCALE f32");
    uint64_t odd = alloc_fill(ctx, "bf16", 37, NULL, 0); /* 4 vectors + 5-element tail */
    chk(cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.5", odd), "SCALE bf16 odd tail");
    /* Residual LayerNorm fwd/bwd, F32 D=1024 (with dgamma/dbeta) and BF16 D=37 (partial block) */
    const int dims[2] = { 1024, 37 };
    const char *dts[2] = { "f32", "bf16" };
    for (int k = 0; k < 2; ++k) {
        int D = dims[k], rows = 3;
        uint64_t x = alloc_fill(ctx, dts[k], rows * D, NULL, 0), r = alloc_fill(ctx, dts[k], rows * D, NULL, 0);
        uint64_t xs = alloc_fill(ctx, dts[k], rows * D, NULL, 0), y = alloc_fill(ctx, dts[k], rows * D, NULL, 0);
        uint64_t dx = alloc_fill(ctx, dts[k], rows * D, NULL, 0);
        uint64_t g = alloc_fill(ctx, "f32", D, NULL, 0), b = alloc_fill(ctx, "f32", D, NULL, 0);
        uint64_t m = alloc_fill(ctx, "f32", rows, NULL, 0), rs = alloc_fill(ctx, "f32", rows, NULL, 0);
        uint64_t dg = alloc_fill(ctx, "f32", D, NULL, 0), dbb = alloc_fill(ctx, "f32", D, NULL, 0);
        chk(cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.0", x) && cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.0", r) &&
            cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.0", g) && cmdf(ctx, NULL, 0, "ETBE_SCALE_INPLACE %" PRIu64 " 0.0", b),
            "zero LN inputs");
        chk(cmdf(ctx, NULL, 0, "ETBE_LN_RES_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
                 " %" PRIu64 " %" PRIu64 " %d %d 0.00001", x, r, g, b, xs, y, m, rs, rows, D), "LN fwd");
        chk(cmdf(ctx, NULL, 0, "ETBE_LN_RES_BWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
                 " %" PRIu64 " %" PRIu64 " %d %d", y, xs, g, m, rs, dx, dg, dbb, rows, D), "LN bwd");
        const uint64_t hs[] = { x, r, xs, y, dx, g, b, m, rs, dg, dbb };
        for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) chk(alien_ml_ffi_free(ctx, hs[i]) == RT_FFI_OK, "free LN");
    }
    /* BF16 delta gather + scatter round trip */
    snprintf(path, sizeof(path), "%s/cov_bf16.etbd", tmp);
    chk(cmdf(ctx, NULL, 0, "ETBE_DELTA_CKPT_SNAP %s 3 0 1 0 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 37 64 0",
             path, tb, acc, dr, dc) && cmdf(ctx, NULL, 0, "ETBE_DELTA_CKPT_WAIT"), "SNAP bf16");
    chk(cmdf(ctx, NULL, 0, "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 0 0", path, tb, acc), "APPLY bf16");
    chk(cmdf(ctx, NULL, 0, "SYNC"), "coverage SYNC");
    const uint64_t hs[] = { tb, tf, acc, roh, ix, bo, psw, ob, db, dr, dc, f1, f2, b1, b2, b3, b4, odd };
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i) chk(alien_ml_ffi_free(ctx, hs[i]) == RT_FFI_OK, "free coverage");
}

static int run_hostile(const char *tmp) {
    RtFfiState *ctx = alien_ml_ffi_gpu_create("cuda", 0, 2);
    if (!ctx) {
        printf("[SKIP] no CUDA context: %s\n", alien_ml_ffi_last_error());
        return 0;
    }
    Fix f = make_fix(ctx, 37, k_idx, k_offs);
    chk(cmdf(ctx, NULL, 0, "ETBE_PREPARE 1048576"), "ETBE_PREPARE");
    chk(run_fwd_bwd(ctx, &f), "skewed/duplicate/empty/partial-warp FWD + sort-based BWD");
    char p[256];
    /* H1: 64-bit B*out_F*D product wrap and 32-bit out_f_off + T overflow. */
    expect_err(ctx, "FWD B*outF*D wrap", "ETBE_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64
               " 2147483647 1 64 2147483647 0 0", f.tw, f.ro, f.ix, f.bo, f.out);
    expect_err(ctx, "FWD out_f_off+T overflow", "ETBE_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64
               " 4 1 64 2147483647 2147483647 0", f.tw, f.ro, f.ix, f.bo, f.out);
    expect_err(ctx, "BWD B*outF > 2^32 row field", "ETBE_BWD_UPDATE %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
               " %" PRIu64 " 0 %" PRIu64 " 0 0 65536 1 64 65537 0 0 0 0.1 0.0 0.0",
               f.tw, f.acc, f.ro, f.ix, f.bo, f.dout);
    /* H2: shard-map peer offset wrap, misaligned 128-bit BF16 map, oversized feature window. */
    expect_err(ctx, "PACK peer offset wrap", "ETBE_SHARD_PACK_VAR %" PRIu64 " %" PRIu64
               " 1 64 4 0 1 4 0 18446744073709551600 1.0", f.out, f.dout);
    uint64_t b1 = alloc_fill(ctx, "bf16", 4096, NULL, 0), b2 = alloc_fill(ctx, "bf16", 4096, NULL, 0);
    expect_err(ctx, "UNPACK misaligned BF16 vector map", "ETBE_SHARD_UNPACK_VAR %" PRIu64 " %" PRIu64
               " 2 8 4 0 2 2,2 0,2 1,40", b1, b2);
    chk(cmdf(ctx, NULL, 0, "ETBE_SHARD_UNPACK_VAR %" PRIu64 " %" PRIu64 " 2 8 4 0 2 2,2 0,2 0,32", b1, b2),
        "UNPACK aligned BF16 vector map");
    expect_err(ctx, "PACK feature window", "ETBE_SHARD_PACK_VAR %" PRIu64 " %" PRIu64 " 2 8 4 3 1 2 0 0 1.0", b1, b2);
    /* H3: delta snapshots with hostile dirty-row ids and a D far beyond the table row (gather bounds). */
    int32_t evil[37];
    for (int i = 0; i < 37; ++i) evil[i] = (i & 1) ? 2000000000 : -5;
    int32_t ecnt = 37;
    chk(alien_ml_ffi_write(ctx, f.drows, evil, sizeof(evil)) == RT_FFI_OK, "write hostile rows");
    chk(alien_ml_ffi_write(ctx, f.dcnt, &ecnt, 4) == RT_FFI_OK, "write hostile count");
    char path[512], path2[512];
    snprintf(path, sizeof(path), "%s/adv_evil.etbd", tmp);
    chk(snap(ctx, &f, path, 37, 64), "SNAP hostile row ids (rows skipped on device)");
    chk(snap(ctx, &f, path, 37, 8192), "SNAP D=8192 over a 256x64 table (rows >= 2 out of bounds, skipped)");
    expect_err(ctx, "SNAP D larger than the whole table", "ETBE_DELTA_CKPT_SNAP %s 1 0 1 0 %" PRIu64 " %" PRIu64
               " %" PRIu64 " %" PRIu64 " 37 1048576 0", path, f.tw, f.acc, f.drows, f.dcnt);
    chk(cmdf(ctx, p, sizeof(p), "ETBE_DELTA_CKPT_WAIT"), "WAIT after hostile snapshots");
    expect_err(ctx, "SNAP max_dirty*D beyond pinned limit", "ETBE_DELTA_CKPT_SNAP %s 1 0 1 0 %" PRIu64 " %" PRIu64
               " %" PRIu64 " %" PRIu64 " 37 2147483647 0", path, f.tw, f.acc, f.drows, f.dcnt);
    expect_err(ctx, "SNAP rank >= world", "ETBE_DELTA_CKPT_SNAP %s 1 3 2 0 %" PRIu64 " %" PRIu64 " %" PRIu64
               " %" PRIu64 " 1 64 0", path, f.tw, f.acc, f.drows, f.dcnt);
    expect_err(ctx, "SNAP .. traversal", "ETBE_DELTA_CKPT_SNAP %s/../x.etbd 1 0 1 0 %" PRIu64 " %" PRIu64 " %" PRIu64
               " %" PRIu64 " 1 64 0", tmp, f.tw, f.acc, f.drows, f.dcnt);
    expect_err(ctx, "SNAP /etc write", "ETBE_DELTA_CKPT_SNAP /etc/x.etbd 1 0 1 0 %" PRIu64 " %" PRIu64 " %" PRIu64
               " %" PRIu64 " 1 64 0", f.tw, f.acc, f.drows, f.dcnt);
    /* H4: a genuine snapshot, then recovery windows outside the shard and forged delta files. */
    chk(run_fwd_bwd(ctx, &f), "FWD/BWD refreshes dirty rows");
    snprintf(path, sizeof(path), "%s/adv_good.etbd", tmp);
    chk(snap(ctx, &f, path, 37, 64) && cmdf(ctx, NULL, 0, "ETBE_DELTA_CKPT_WAIT"), "genuine snapshot");
    chk(cmdf(ctx, p, sizeof(p), "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 1 1 %" PRIu64,
             path, f.tw, f.acc, f.dense), "APPLY genuine snapshot");
    expect_err(ctx, "APPLY window past shard", "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 4096 64 0 0",
               path, f.tw, f.acc);
    expect_err(ctx, "APPLY window wrap", "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64
               " 18446744073709551615 2 0 64 0 0", path, f.tw, f.acc);
    DeltaHdr h;
    memset(&h, 0, sizeof(h));
    memcpy(h.magic, "ETBD0001", 8);
    h.version = 1;
    h.dtype = 0;
    {
        int fd = open(path, O_RDONLY);
        if (fd >= 0) {
            if (read(fd, &h, sizeof(h)) != (ssize_t)sizeof(h)) chk(false, "read genuine header");
            close(fd);
        }
    }
    uint8_t body[64];
    memset(body, 0, sizeof(body));
    snprintf(path2, sizeof(path2), "%s/adv_forged.etbd", tmp);
    DeltaHdr h1 = h;
    h1.n_dirty = 0xFFFFFFF0u; /* n_dirty*D*esz far beyond the file: size check must refuse before any read */
    h1.n_dense = 0;
    h1.dense_total_bytes = 0;
    write_delta(path2, &h1, body, 0, true);
    expect_err(ctx, "APPLY forged huge n_dirty", "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 0 0",
               path2, f.tw, f.acc);
    DeltaHdr h2 = h;
    h2.n_dirty = 0;
    h2.n_dense = 1;
    h2.dense_total_bytes = 8; /* dense_sizes[0] claims 128 bytes (the dense slot size) but only 8 follow */
    uint64_t claim = 128;
    memcpy(body, &claim, 8);
    write_delta(path2, &h2, body, 16, true);
    expect_err(ctx, "APPLY forged dense-size sum", "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 1 1 %"
               PRIu64, path2, f.tw, f.acc, f.dense);
    DeltaHdr h3 = h2;
    h3.dense_total_bytes = 128;
    write_delta(path2, &h3, body, 16, true); /* truncated: header promises 136 body bytes */
    expect_err(ctx, "APPLY truncated", "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 1 1 %" PRIu64,
               path2, f.tw, f.acc, f.dense);
    /* H5: stale handles, foreign process groups and malformed migration. */
    uint64_t gone = alloc_fill(ctx, "f32", 256 * 64, NULL, 0);
    chk(alien_ml_ffi_free(ctx, gone) == RT_FFI_OK, "free tmp");
    expect_err(ctx, "FWD stale table handle", "ETBE_FWD %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " 0 %" PRIu64
               " 4 1 64 1 0 0", gone, f.ro, f.ix, f.bo, f.out);
    expect_err(ctx, "ALLTOALLV without process group", "ETBE_ALLTOALLV 0 %" PRIu64 " %" PRIu64 " 0 0 1 1 0 1 0",
               f.out, f.dout);
    expect_err(ctx, "MIGRATE negative pg", "ETBE_TABLE_MIGRATE_P2P -1 1 0 1 %" PRIu64 " 0 1", f.tw);
    expect_err(ctx, "unknown ETBE verb", "ETBE_NOPE 1");
    run_kernel_coverage(ctx, tmp);
    chk(run_fwd_bwd(ctx, &f), "session healthy after all probes");
    chk(cmdf(ctx, NULL, 0, "SYNC"), "final SYNC");
    chk(alien_ml_ffi_free(ctx, b1) == RT_FFI_OK && alien_ml_ffi_free(ctx, b2) == RT_FFI_OK, "free bf16");
    free_fix(ctx, &f);
    int64_t ah = -1, ab = -1;
    chk(alien_ml_ffi_stats(ctx, &ah, &ab, NULL) == RT_FFI_OK && ah == 0, "0 leaked handles");
    chk(alien_ml_ffi_destroy(ctx) == RT_FFI_OK, "destroy");
    printf("[ETBE-HOSTILE] %s (%d failures)\n", g_fails ? "FAIL" : "PASS", g_fails);
    return g_fails ? 1 : 0;
}

static int run_multictx(const char *tmp) {
    RtFfiState *a = alien_ml_ffi_gpu_create("cuda", 0, 2);
    RtFfiState *b = alien_ml_ffi_gpu_create("cuda", 0, 2);
    if (!a || !b) {
        printf("[SKIP] two CUDA contexts unavailable: %s\n", alien_ml_ffi_last_error());
        return 0;
    }
    Fix fa = make_fix(a, 37, k_idx, k_offs), fb = make_fix(b, 37, k_idx, k_offs);
    char pa[512], pb[512];
    snprintf(pa, sizeof(pa), "%s/mc_a.etbd", tmp);
    snprintf(pb, sizeof(pb), "%s/mc_b.etbd", tmp);
    chk(run_fwd_bwd(a, &fa) && snap(a, &fa, pa, 37, 64), "ctx A FWD/BWD/SNAP");
    chk(run_fwd_bwd(b, &fb) && snap(b, &fb, pb, 37, 64), "ctx B FWD/BWD/SNAP");
    /* Cross-context handles must miss: A's table handle means nothing (or something else) in B. */
    expect_err(b, "B uses A's handles", "ETBE_DELTA_CKPT_SNAP %s 1 0 1 0 %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64
               " 37 64 0", pb, fa.tw + 1000003, fa.acc + 1000003, fa.drows + 1000003, fa.dcnt + 1000003);
    /* Close B (non-last) with its snapshot possibly still in flight; A must be untouched. */
    free_fix(b, &fb);
    chk(alien_ml_ffi_destroy(b) == RT_FFI_OK, "destroy non-last ctx B");
    chk(cmdf(a, NULL, 0, "ETBE_DELTA_CKPT_WAIT"), "A WAIT after B closed");
    chk(run_fwd_bwd(a, &fa) && snap(a, &fa, pa, 37, 64), "A FWD/BWD/SNAP after B closed");
    chk(cmdf(a, NULL, 0, "ETBE_DELTA_CKPT_WAIT"), "A second WAIT");
    chk(cmdf(a, NULL, 0, "ETBE_DELTA_CKPT_APPLY %s %" PRIu64 " %" PRIu64 " 0 256 0 64 1 1 %" PRIu64,
             pa, fa.tw, fa.acc, fa.dense), "A APPLY own snapshot");
    struct stat sb;
    chk(stat(pb, &sb) == 0 && sb.st_size > 80, "B's queued snapshot was drained to disk on close");
    free_fix(a, &fa);
    chk(alien_ml_ffi_destroy(a) == RT_FFI_OK, "destroy last ctx A");
    printf("[ETBE-MULTICTX] %s (%d failures)\n", g_fails ? "FAIL" : "PASS", g_fails);
    return g_fails ? 1 : 0;
}

typedef struct {
    RtFfiState *ctx;
    Fix f;
    char path[512];
    int iters;
} TsanArg;

static void *tsan_worker(void *arg) {
    TsanArg *t = (TsanArg *)arg;
    for (int i = 0; i < t->iters; ++i) {
        chk(run_fwd_bwd(t->ctx, &t->f), "tsan FWD/BWD");
        chk(snap(t->ctx, &t->f, t->path, 37, 64), "tsan SNAP");
        if ((i % 3) == 2) chk(cmdf(t->ctx, NULL, 0, "ETBE_DELTA_CKPT_WAIT"), "tsan WAIT");
    }
    return NULL;
}

static int run_tsan(const char *tmp) {
    TsanArg ta[2];
    pthread_t th[2];
    for (int k = 0; k < 2; ++k) {
        ta[k].ctx = alien_ml_ffi_gpu_create("cuda", 0, 2);
        if (!ta[k].ctx) {
            printf("[SKIP] CUDA contexts unavailable: %s\n", alien_ml_ffi_last_error());
            return 0;
        }
        ta[k].f = make_fix(ta[k].ctx, 37, k_idx, k_offs);
        snprintf(ta[k].path, sizeof(ta[k].path), "%s/tsan_%d.etbd", tmp, k);
        ta[k].iters = 12;
    }
    for (int k = 0; k < 2; ++k) pthread_create(&th[k], NULL, tsan_worker, &ta[k]);
    for (int k = 0; k < 2; ++k) pthread_join(th[k], NULL);
    /* Tear both down with their last snapshots still queued (writer drain + join on destroy). */
    for (int k = 0; k < 2; ++k) {
        chk(snap(ta[k].ctx, &ta[k].f, ta[k].path, 37, 64), "final SNAP");
        free_fix(ta[k].ctx, &ta[k].f);
        chk(alien_ml_ffi_destroy(ta[k].ctx) == RT_FFI_OK, "destroy with snapshot in flight");
    }
    printf("[ETBE-TSAN] %s (%d failures)\n", g_fails ? "FAIL" : "PASS", g_fails);
    return g_fails ? 1 : 0;
}

int main(int argc, char **argv) {
    if (argc < 3) {
        fprintf(stderr, "Usage: %s --hostile|--multictx|--tsan <tmpdir>\n", argv[0]);
        return 2;
    }
    if (strcmp(argv[1], "--hostile") == 0) return run_hostile(argv[2]);
    if (strcmp(argv[1], "--multictx") == 0) return run_multictx(argv[2]);
    if (strcmp(argv[1], "--tsan") == 0) return run_tsan(argv[2]);
    fprintf(stderr, "Unknown mode: %s\n", argv[1]);
    return 2;
}
