/*
 * bench/db_mobile/bench_w3_durable.c -- The timed loops of the W3 durable benchmark (w3_durable.aln).
 *
 * They stay in C because Typed Alien-S cannot call C and hosted Alien is too slow here: a hosted version of SQLite's
 * range scans, which make five calls per row, took 40% longer, and one of AlienDB Mobile's point reads did 9% fewer
 * reads per second. Keys, rows, reply decoding and digests come from w3_leaf_s.als, everything else is in
 * w3_durable.aln.
 *
 * Each read loop runs n operations, stores each latency in lat[], extends *hash by every row it read and returns the
 * total time in ns, or 0 if the engine failed or returned a wrong row.
 */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include "adm_core.h"
#include "w3_leaf_s.h"

#include <sqlite3.h>
#include <time.h>

#define SEED_ROWS 10000
#define RANGE_WIDTH 50

/* The structs that w3_leaf_s.als fills in must be those of adm_core.h, field by field. */
#define SAME_FIELD(own, api, f) \
    _Static_assert(offsetof(own, f) == offsetof(api, f) && sizeof(((own *)0)->f) == sizeof(((api *)0)->f), #api "." #f)
_Static_assert(sizeof(w3config) == sizeof(AdmConfig) && sizeof(w3openopts) == sizeof(AdmOpenOptsV2), "struct sizes");
SAME_FIELD(w3config, AdmConfig, root_dir);
SAME_FIELD(w3config, AdmConfig, container_dir);
SAME_FIELD(w3config, AdmConfig, process_budget_bytes);
SAME_FIELD(w3config, AdmConfig, max_open_slots);
SAME_FIELD(w3config, AdmConfig, reserved);
SAME_FIELD(w3openopts, AdmOpenOptsV2, struct_size);
SAME_FIELD(w3openopts, AdmOpenOptsV2, abi_version);
SAME_FIELD(w3openopts, AdmOpenOptsV2, require_writable);
SAME_FIELD(w3openopts, AdmOpenOptsV2, mmap_override);
SAME_FIELD(w3openopts, AdmOpenOptsV2, open_defs_mv);
SAME_FIELD(w3openopts, AdmOpenOptsV2, open_defs_mv_len);
SAME_FIELD(w3openopts, AdmOpenOptsV2, open_verify);
SAME_FIELD(w3openopts, AdmOpenOptsV2, seg_format_override);
_Static_assert(ADM_OPEN_OPTS_V2_VERSION == 2 && ADM_OPEN_VERIFY_FULL == 1 &&
               ADM_OPEN_VERIFY_LAZY_BLOCK == 2, "options");

int64_t w3_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (int64_t)ts.tv_sec * 1000000000 + (int64_t)ts.tv_nsec;
}

/* Make the store flush with at least the terminal durability class, whatever the file system; returns the class. */
int32_t w3_force_class(AdmShell *sh) {
    uint8_t cls = adm_store_detect_class(adm_shell_store(sh));
    if (cls < ADM_DUR_CLASS_TERM) cls = ADM_DUR_CLASS_TERM;
    adm_shell_store(sh)->faults.override_class = (int)cls;
    return cls;
}

int64_t w3_alien_points(AdmDbHandle *db, uint8_t *resp, size_t cap, int64_t n, int64_t *lat, int64_t *hash) {
    uint32_t rng = 0xCAFEBABEu;
    w3row row;
    int64_t start = w3_now_ns();
    for (int64_t i = 0; i < n; i++) {
        int64_t pk = w3_pick(&rng, SEED_ROWS), t0 = w3_now_ns();
        size_t len = 0u;
        if (adm_db_get_pk(db, 1, pk, resp, cap, &len) != ADM_OK || len > cap ||
            !w3_point_row(resp, (int64_t)len, pk, (uint8_t *)&row, sizeof(row))) return 0;
        lat[i] = w3_now_ns() - t0;
        *hash = w3_hash_row(*hash, pk, row.val, resp + row.body, row.len);
    }
    return w3_now_ns() - start;
}

int64_t w3_sqlite_points(sqlite3_stmt *st, int64_t n, int64_t *lat, int64_t *hash) {
    uint32_t rng = 0xCAFEBABEu;
    int64_t start = w3_now_ns();
    for (int64_t i = 0; i < n; i++) {
        int64_t pk = w3_pick(&rng, SEED_ROWS), t0 = w3_now_ns();
        if (sqlite3_reset(st) != SQLITE_OK || sqlite3_bind_int64(st, 1, pk) != SQLITE_OK ||
            sqlite3_step(st) != SQLITE_ROW) return 0;
        int64_t key = sqlite3_column_int64(st, 0), val = sqlite3_column_int64(st, 1);
        const uint8_t *body = sqlite3_column_text(st, 2);
        int len = sqlite3_column_bytes(st, 2);
        if (key != pk || body == NULL || len < 0) return 0;
        lat[i] = w3_now_ns() - t0;
        *hash = w3_hash_row(*hash, key, val, body, len);
    }
    return w3_now_ns() - start;
}

int64_t w3_sqlite_ranges(sqlite3_stmt *st, int64_t n, int64_t *lat, int64_t *hash) {
    uint32_t rng = 0xDEADBEEFu;
    int64_t start = w3_now_ns();
    for (int64_t i = 0; i < n; i++) {
        int64_t lo = w3_pick(&rng, SEED_ROWS - RANGE_WIDTH), hi = lo + RANGE_WIDTH - 1, next = lo, t0 = w3_now_ns();
        int rc;
        if (sqlite3_reset(st) != SQLITE_OK || sqlite3_bind_int64(st, 1, lo) != SQLITE_OK ||
            sqlite3_bind_int64(st, 2, hi) != SQLITE_OK) return 0;
        while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
            int64_t key = sqlite3_column_int64(st, 0), val = sqlite3_column_int64(st, 1);
            const uint8_t *body = sqlite3_column_text(st, 2);
            int len = sqlite3_column_bytes(st, 2);
            if (key != next++ || body == NULL || len < 0) return 0;
            *hash = w3_hash_row(*hash, key, val, body, len);
        }
        if (rc != SQLITE_DONE) return 0;
        lat[i] = w3_now_ns() - t0;
        if (next != hi + 1) return 0;
    }
    return w3_now_ns() - start;
}

/* Insert row pk with this text, which stays bound, through the prepared statement st; returns 1, or 0 on failure. */
int32_t w3_sqlite_insert_row(sqlite3_stmt *st, int64_t pk, const char *text) {
    return sqlite3_reset(st) == SQLITE_OK && sqlite3_bind_int64(st, 1, pk) == SQLITE_OK &&
           sqlite3_bind_int64(st, 2, w3_row_val(pk)) == SQLITE_OK &&
           sqlite3_bind_text(st, 3, text, -1, SQLITE_STATIC) == SQLITE_OK && sqlite3_step(st) == SQLITE_DONE;
}

/* Insert rows pk..pk+n-1, whose texts are made in text, 96 zero bytes. */
int32_t w3_sqlite_insert(sqlite3_stmt *st, int64_t pk, int64_t n, char *text) {
    for (int64_t end = pk + n; pk < end; pk++) {
        if (w3_row_body((uint8_t *)text, 96, 0, pk) < 0 || !w3_sqlite_insert_row(st, pk, text)) return 0;
    }
    return 1;
}
