/* tests/db/fixtures/embed_c_abi_harness.c -- C-ABI contract checks for lib/exp/db/embed_c.aln
 *
 * Built by tests/db/embed_c_abi_test.aln against the --lib object and its --emit-header header (alndb.h):
 *   - size validation (R61-1): row / node counts above 33,554,432 return 0 at once with no error (unchecked, the
 *     PK, index and AlienGraph builders grew the heap for about 20 s and failed out of memory, and every later
 *     allocating call on that thread then failed too), non-positive sizes return 0, and the smallest valid
 *     requests still compute;
 *   - probe-key exactness (R61-2): 434,337,700 PK lookups over 3 rows match the closed-form C checksum (the key
 *     product i * 2654435761 used to wrap the 61-bit fixnum range from i = 434,337,693 on); skipped by "quick";
 *   - the 61-bit boundary of the i64 parameters: a value outside [-2^60, 2^60 - 1] returns 0 with an
 *     "i64 overflow" error, and the next successful call clears it;
 *   - alndb_validate_transfer edges (funds, negative balances, destination overflow);
 *   - alndb_wal_crc32c against an independent bitwise CRC32C (Castagnoli, reflected);
 *   - the SQLite3-verified W1 / W2 / W3 checksums of bench/db/bench_embed_c.c and the W7 AlienGraph checksum;
 *   - 8 threads calling every export concurrently, each detaching before it exits.
 * Prints EMBED_C_ABI_HARNESS_OK and exits 0 when every check passes.
 */
#define _POSIX_C_SOURCE 200809L
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "alndb.h"

enum { N_THREADS = 8, THREAD_ITERS = 3 };

static const int64_t EMBED_MAX_ROWS = INT64_C(33554432);
static const int64_t I61_MAX = (INT64_C(1) << 60) - 1;

static int g_fail = 0;

/* Records a failure unless got == want and the call left no error. */
static void expect_ok(int64_t got, int64_t want, const char *what) {
    const char *e = alien_last_error();
    if (got != want || e != NULL) {
        fprintf(stderr, "FAIL %s: got %lld want %lld err=%s\n", what, (long long)got, (long long)want,
                e ? e : "(null)");
        g_fail++;
    }
}

/* Records a failure unless the call returned 0 with an error message containing needle. */
static void expect_err(int64_t got, const char *needle, const char *what) {
    const char *e = alien_last_error();
    if (got != 0 || e == NULL || strstr(e, needle) == NULL) {
        fprintf(stderr, "FAIL %s: got %lld err=%s (want 0 and \"%s\")\n", what, (long long)got,
                e ? e : "(null)", needle);
        g_fail++;
    }
}

/* Bitwise CRC32C of the synthetic bytes 0, 1, ..., 255, 0, 1, ... (len bytes). */
static int64_t crc32c_ref(int64_t len) {
    uint32_t crc = 0xFFFFFFFFu;
    for (int64_t i = 0; i < len; ++i) {
        crc ^= (uint32_t)(i % 256);
        for (int k = 0; k < 8; ++k) crc = (crc & 1u) ? (crc >> 1) ^ 0x82F63B78u : (crc >> 1);
    }
    return (int64_t)(crc ^ 0xFFFFFFFFu);
}

/* Oversized and non-positive sizes are rejected before any table is built. */
static void check_sizes(void) {
    const int64_t big = INT64_C(1) << 40;
    expect_ok(alndb_bench_pk_500k(EMBED_MAX_ROWS + 1, 1), 0, "pk rejects 33,554,433 rows");
    expect_ok(alndb_bench_pk_500k(big, 1), 0, "pk rejects 2^40 rows");
    expect_ok(alndb_bench_pk_500k(I61_MAX, 1), 0, "pk rejects 2^60 - 1 rows");
    expect_ok(alndb_bench_idx_50k(EMBED_MAX_ROWS + 1, 1), 0, "idx rejects 33,554,433 rows");
    expect_ok(alndb_bench_idx_50k(big, 1), 0, "idx rejects 2^40 rows");
    expect_ok(alndb_bench_graph_200k(EMBED_MAX_ROWS + 1, 1), 0, "graph rejects 33,554,433 nodes");
    expect_ok(alndb_bench_graph_200k(big, 1), 0, "graph rejects 2^40 nodes");
    expect_ok(alndb_query_sum_ge(EMBED_MAX_ROWS + 1, 0), 0, "sum_ge rejects 33,554,433 rows");
    expect_ok(alndb_bench_agg_ge(EMBED_MAX_ROWS + 1, 0, 1), 0, "agg rejects 33,554,433 rows");
    expect_ok(alndb_bench_pk_500k(0, 1), 0, "pk rejects 0 rows");
    expect_ok(alndb_bench_pk_500k(1, -1), 0, "pk rejects -1 lookups");
    expect_ok(alndb_bench_idx_50k(-5, 1), 0, "idx rejects -5 rows");
    expect_ok(alndb_bench_graph_200k(1, 0), 0, "graph rejects 0 edges");
    expect_ok(alndb_bench_agg_ge(1, 0, 0), 0, "agg rejects 0 iterations");
    /* Smallest valid requests: balance(0) = 13; one AlienGraph node holds 20 edges (G1 13 + G3 20). */
    expect_ok(alndb_bench_pk_500k(1, 1), 13, "pk 1 row x 1 lookup");
    expect_ok(alndb_bench_graph_200k(1, 1), 33, "graph 1 node x 1 edge");
    expect_ok(alndb_query_sum_ge(1, 0), 13, "sum_ge 1 row");
    expect_ok(alndb_bench_agg_ge(1, 0, 2), 26, "agg 1 row x 2 scans");
}

/* 2654435761 = 1 (mod 3), so PK lookup i over 3 rows reads row i mod 3 (balances 13, 7932 and 15851): the
 * checksum of n lookups has a closed form. n = 434,337,700 runs 7 lookups past the old 61-bit wrap point. */
static void check_probe_exact(void) {
    const int64_t n = INT64_C(434337700);
    const int64_t want = ((n + 2) / 3) * 13 + ((n + 1) / 3) * 7932 + (n / 3) * 15851;
    expect_ok(alndb_bench_pk_500k(3, n), want, "434,337,700 PK lookups over 3 rows match the exact checksum");
}

/* i64 parameters outside the 61-bit fixnum range fail cleanly; the next call clears the error. */
static void check_i61_boundary(void) {
    expect_err(alndb_validate_transfer(INT64_MAX, 0, 1), "i64 overflow", "transfer src INT64_MAX");
    expect_ok(alndb_validate_transfer(1000, 500, 300), 1, "transfer after an error clears it");
    expect_err(alndb_validate_transfer(I61_MAX + 1, 0, 1), "i64 overflow", "transfer src 2^60");
    expect_err(alndb_validate_transfer(10, 0, (INT64_C(1) << 61) + 5), "i64 overflow", "transfer amount 2^61 + 5");
    expect_err(alndb_bench_pk_500k(INT64_MIN, 1), "i64 overflow", "pk n_rows INT64_MIN");
    expect_err(alndb_wal_crc32c(INT64_MAX), "i64 overflow", "crc len INT64_MAX");
    expect_ok(alndb_validate_transfer(I61_MAX, 0, 1), 1, "transfer src 2^60 - 1");
    expect_ok(alndb_validate_transfer(0, I61_MAX, 0), 1, "transfer dst 2^60 - 1, amount 0");
    expect_ok(alndb_validate_transfer(5, I61_MAX, 1), 0, "transfer dst overflow");
    expect_ok(alndb_validate_transfer(-I61_MAX - 1, 0, 0), 0, "transfer src -2^60");
    expect_ok(alndb_validate_transfer(100, -50, 50), 0, "transfer negative dst");
    expect_ok(alndb_validate_transfer(100, 500, 300), 0, "transfer insufficient funds");
    expect_ok(alndb_validate_transfer(100, 0, -1), 0, "transfer negative amount");
}

/* alndb_wal_crc32c matches the reference up to DB-MAX-STR-BYTES and rejects longer or empty inputs. */
static void check_crc(void) {
    static const int64_t lens[] = {1, 2, 255, 256, 257, 1024, 65536, 4194304};
    for (size_t i = 0; i < sizeof(lens) / sizeof(lens[0]); ++i) {
        char what[64];
        snprintf(what, sizeof(what), "crc32c(%lld)", (long long)lens[i]);
        expect_ok(alndb_wal_crc32c(lens[i]), crc32c_ref(lens[i]), what);
    }
    expect_ok(alndb_wal_crc32c(4194305), 0, "crc rejects 4,194,305 bytes");
    expect_ok(alndb_wal_crc32c(0), 0, "crc rejects 0 bytes");
    expect_ok(alndb_wal_crc32c(-1), 0, "crc rejects -1 bytes");
}

/* The checksums bench/db/bench_embed_c.c verifies against SQLite3 (W1, W2, W3) and its W7 AlienGraph checksum. */
static void check_golden(void) {
    expect_ok(alndb_bench_pk_500k(50000, 500000), INT64_C(24997750000), "W1 pk 50k rows x 500k lookups");
    expect_ok(alndb_bench_idx_50k(50000, 50000), INT64_C(2499075000), "W2 idx 50k rows x 50k queries");
    expect_ok(alndb_bench_agg_ge(50000, 50000, 20), INT64_C(37493998820), "W3 agg 50k rows x 20 scans");
    expect_ok(alndb_bench_graph_200k(10000, 200000), INT64_C(12500450000), "W7 graph 10k nodes x 200k edges");
}

typedef struct {
    int64_t pk, idx, graph, agg, crc;
} Refs;

static Refs g_refs;

/* Thread body: every export THREAD_ITERS times against the main thread's results, then detach. */
static void *worker(void *arg) {
    int *bad = (int *)arg;
    for (int k = 0; k < THREAD_ITERS; ++k) {
        if (alndb_bench_pk_500k(5000, 20000) != g_refs.pk) (*bad)++;
        if (alndb_bench_idx_50k(5000, 5000) != g_refs.idx) (*bad)++;
        if (alndb_bench_graph_200k(1000, 4000) != g_refs.graph) (*bad)++;
        if (alndb_bench_agg_ge(5000, 50000, 3) != g_refs.agg) (*bad)++;
        if (alndb_wal_crc32c(4096) != g_refs.crc) (*bad)++;
        if (alndb_validate_transfer(1000, 500, 300) != 1) (*bad)++;
        if (alien_last_error() != NULL) (*bad)++;
    }
    if (alien_lib_thread_detach() != 0) (*bad)++;
    return NULL;
}

/* Runs N_THREADS concurrent workers; every result must equal the single-threaded one. */
static void check_threads(void) {
    g_refs.pk = alndb_bench_pk_500k(5000, 20000);
    g_refs.idx = alndb_bench_idx_50k(5000, 5000);
    g_refs.graph = alndb_bench_graph_200k(1000, 4000);
    g_refs.agg = alndb_bench_agg_ge(5000, 50000, 3);
    g_refs.crc = alndb_wal_crc32c(4096);
    pthread_t th[N_THREADS];
    int bad[N_THREADS];
    int started = 0;
    for (int i = 0; i < N_THREADS; ++i) {
        bad[i] = 0;
        if (pthread_create(&th[i], NULL, worker, &bad[i]) != 0) break;
        started++;
    }
    int total = 0;
    for (int i = 0; i < started; ++i) {
        pthread_join(th[i], NULL);
        total += bad[i];
    }
    if (started != N_THREADS || total != 0) {
        fprintf(stderr, "FAIL threads: started=%d mismatches=%d\n", started, total);
        g_fail++;
    }
}

int main(int argc, char **argv) {
    int quick = argc > 1 && strcmp(argv[1], "quick") == 0;
    if (alien_abi_version() != 1u) {
        fprintf(stderr, "FAIL alien_abi_version=%u\n", alien_abi_version());
        return 1;
    }
    if (alien_lib_init() != 0) {
        fprintf(stderr, "FAIL alien_lib_init: %s\n", alien_last_error() ? alien_last_error() : "(null)");
        return 1;
    }
    if (!quick) check_probe_exact();
    check_sizes();
    check_i61_boundary();
    check_crc();
    check_golden();
    check_threads();
    int det = alien_lib_thread_detach();
    int shut = alien_lib_shutdown();
    if (det != 0 || shut != 0) {
        fprintf(stderr, "FAIL detach=%d shutdown=%d\n", det, shut);
        g_fail++;
    }
    if (g_fail != 0) {
        fprintf(stderr, "embed_c ABI harness: %d failure(s)\n", g_fail);
        return 1;
    }
    printf("EMBED_C_ABI_HARNESS_OK\n");
    return 0;
}
