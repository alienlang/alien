/*
 * tests/mobile/test_r72_mcache_thrash.c -- R72 regression: a frame whose text
 * measurement working set exceeds the slab tier's measurement cache fails
 * closed with AM_ERR_OOM instead of thrashing the cache.
 *
 * am_layout_run() restarts every measurement round from scratch, so the final
 * round needs all of the turn's measurements in the cache at once. With
 * AM_SLAB_COMPACT (256 cache entries) the 288-label fixture needs 576 entries:
 * each am_app_provide_measures() batch flushed the cache and evicted the
 * results the previous round had just inserted, so every restarted round asked
 * the host to measure them again. The turn only ended after 15 rounds and 3,872
 * wasted host measurements with AM_ERR_MEASURE_LIMIT. A second capacity flush
 * inside one turn now returns AM_ERR_OOM (the documented tier capacity error)
 * at round 2. AM_SLAB_MAX and AM_SLAB_FEED, which hold the working set, still
 * converge in 2 rounds with byte-identical AMBP output.
 *
 * Usage: test_r72_mcache_thrash R72_MCACHE_THRASH.ambc (built by
 * run_mobile_tests.aln from tests/mobile/r72_mcache_thrash.aln).
 */
#define _POSIX_C_SOURCE 200809L
#include "am_runtime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void need(bool ok, const char *what) {
    if (!ok) {
        fprintf(stderr, "[FAIL] R72 mcache thrash: %s\n", what);
        exit(1);
    }
}

static size_t read_file(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open fixture");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f), "read fixture");
    need(fclose(f) == 0, "close fixture");
    return n;
}

/* Outcome of one viewport turn driven through every measurement round. */
typedef struct {
    int      rc;            /* final status: AM_STATUS_PATCH_PENDING or an error */
    uint32_t rounds;        /* am_app_provide_measures() calls */
    uint32_t measured;      /* host text measurements answered */
    uint32_t patch_len;
    uint8_t  digest[32];    /* SHA-256 of the committed AMBP patch */
} TurnOut;

/* Answer one AMMQ batch with fixed 100x20 pt measurements into ammr; returns its length. */
static size_t answer_batch(const AmMeasureEnvelope *me, uint8_t *ammr, size_t cap, uint32_t *count) {
    uint32_t req_count = 0;
    need(me->ammq_len >= AM_AMMQ_HDR_SIZE, "AMMQ header present");
    memcpy(&req_count, me->ammq_bytes + 20, 4);
    need(req_count > 0U && req_count <= AM_MAX_MEASURE_BATCH, "AMMQ request count in range");
    int hdr = am_ammr_write_header(ammr, cap, (uint16_t)me->round, me->pending_token,
                                   me->measure_env_gen, req_count);
    need(hdr > 0, "AMMR header");
    size_t pos = AM_AMMQ_HDR_SIZE;
    size_t out = (size_t)hdr;
    for (uint32_t i = 0; i < req_count; ++i) {
        uint32_t req_id = 0;
        uint16_t text_len = 0;
        need(pos + 20U <= me->ammq_len, "AMMQ record in bounds");
        memcpy(&req_id, me->ammq_bytes + pos, 4);
        memcpy(&text_len, me->ammq_bytes + pos + 18, 2);
        pos += 20U + text_len;
        int32_t w = 100 * 16, h = 20 * 16;
        need(out + 12U <= cap, "AMMR record fits");
        memcpy(ammr + out, &req_id, 4);
        memcpy(ammr + out + 4, &w, 4);
        memcpy(ammr + out + 8, &h, 4);
        out += 12U;
    }
    *count = req_count;
    return out;
}

/* Run the first viewport turn of the fixture on cfg and commit it when it stages a patch. */
static TurnOut run_viewport_turn(const uint8_t *bc, size_t nbc, const AmSlabConfig *cfg) {
    TurnOut t;
    memset(&t, 0, sizeof(t));
    AmApp *app = am_app_create_with_config(0U, cfg);
    need(app != NULL, "create app");
    need(am_app_load_bytecode(app, bc, nbc) == AM_OK, "load fixture");
    uint8_t amev[256];
    AmEvRec r;
    memset(&r, 0, sizeof(r));
    r.kind = AM_EV_VIEWPORT;
    r.arg0 = 48;
    r.arg1 = 390 * 16;
    r.arg2 = 844 * 16;
    r.aux_seq = 1;
    int h = am_amev_write_header(amev, sizeof(amev), 0U, 0U, 0U, 1U);
    need(h > 0, "AMEV header");
    int w = am_amev_write_record(amev + h, sizeof(amev) - (size_t)h, &r);
    need(w > 0, "AMEV record");
    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    memset(&pe, 0, sizeof(pe));
    memset(&me, 0, sizeof(me));
    int rc = am_app_step(app, amev, (size_t)h + (size_t)w, &pe, &me);
    static uint8_t ammr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    /* The host adapters stop after 16 rounds; 64 bounds this loop well above that. */
    while (rc == AM_STATUS_MEASURE_PENDING && t.rounds < 64U) {
        uint32_t count = 0;
        size_t len = answer_batch(&me, ammr, sizeof(ammr), &count);
        uint64_t tok = me.pending_token;
        t.rounds += 1U;
        t.measured += count;
        memset(&pe, 0, sizeof(pe));
        memset(&me, 0, sizeof(me));
        rc = am_app_provide_measures(app, tok, ammr, len, &pe, &me);
    }
    t.rc = rc;
    if (rc == AM_STATUS_PATCH_PENDING) {
        t.patch_len = pe.patch_len;
        am_sha256(pe.patch_bytes, pe.patch_len, t.digest);
        need(am_app_commit(app, pe.pending_token) >= 0, "commit");
    } else {
        need(app->turn_state == AM_TURN_IDLE, "failed turn rolled back to IDLE");
    }
    am_app_destroy(app);
    return t;
}

int main(int argc, char **argv) {
    need(argc == 2, "usage: test_r72_mcache_thrash r72_mcache_thrash.ambc");
    static uint8_t bc[65536];
    size_t nbc = read_file(argv[1], bc, sizeof(bc));

    TurnOut max = run_viewport_turn(bc, nbc, &AM_SLAB_MAX);
    printf("[INFO] MAX     rc=%d rounds=%u measured=%u patch=%u\n", max.rc, max.rounds,
           max.measured, max.patch_len);
    need(max.rc == AM_STATUS_PATCH_PENDING, "MAX tier converges");
    need(max.rounds <= 3U, "MAX tier needs at most 3 measurement rounds");

    TurnOut feed = run_viewport_turn(bc, nbc, &AM_SLAB_FEED);
    printf("[INFO] FEED    rc=%d rounds=%u measured=%u patch=%u\n", feed.rc, feed.rounds,
           feed.measured, feed.patch_len);
    need(feed.rc == AM_STATUS_PATCH_PENDING, "FEED tier (1024 entries) converges");
    need(feed.rounds == max.rounds && feed.measured == max.measured, "FEED matches MAX rounds");
    need(feed.patch_len == max.patch_len && memcmp(feed.digest, max.digest, 32) == 0,
         "FEED AMBP byte-identical to MAX");
    puts("[PASS] MAX and FEED hold the 576-entry working set and converge identically");

    TurnOut compact = run_viewport_turn(bc, nbc, &AM_SLAB_COMPACT);
    printf("[INFO] COMPACT rc=%d rounds=%u measured=%u\n", compact.rc, compact.rounds,
           compact.measured);
    need(compact.rc == AM_ERR_OOM, "COMPACT fails closed with AM_ERR_OOM (not MEASURE_LIMIT)");
    need(compact.rounds <= 3U, "COMPACT stops thrashing within 3 measurement rounds");
    need(compact.measured <= 2U * max.measured, "COMPACT wastes at most one extra working set");
    puts("[PASS] COMPACT working set over 256 entries fails closed with AM_ERR_OOM without thrashing");

    /* The detector is scoped to one turn: a second capacity flush in the same turn fails, but the
     * first capacity flush of the next turn is an ordinary eviction of older frames' entries. */
    AmApp *app = am_app_create_with_config(0U, &AM_SLAB_COMPACT);
    need(app != NULL, "create compact app");
    static const uint8_t txt[1] = {'a'};
    AmMKey k;
    memset(&k, 0, sizeof(k));
    k.text = txt;
    k.text_len = 1;
    uint32_t cap = AM_SLAB_COMPACT.mcache_max_entries;
    int32_t next_w = 16;
    need(am_turn_begin(app, AM_TK_STEP) == AM_OK, "turn A begin");
    for (uint32_t i = 0; i < 2U * cap; ++i) {
        k.max_w_q4 = next_w;
        next_w += 16;
        need(am_mcache_insert(app, &k, 16, 16) == AM_OK, "turn A: first capacity flush is an eviction");
    }
    need(app->mcache_count == cap, "turn A refilled the cache after one flush");
    k.max_w_q4 = next_w;
    next_w += 16;
    need(am_mcache_insert(app, &k, 16, 16) == AM_ERR_OOM, "turn A: second capacity flush fails closed");
    am_turn_rollback(app);
    need(am_turn_begin(app, AM_TK_STEP) == AM_OK, "turn B begin");
    k.max_w_q4 = next_w;
    need(am_mcache_insert(app, &k, 16, 16) == AM_OK, "turn B: its first capacity flush is allowed");
    need(app->mcache_count == 1U, "turn B evicted the older entries");
    am_turn_rollback(app);
    am_app_destroy(app);
    puts("[PASS] capacity-flush detector is scoped to one turn");

    puts("\n[PASS] R72 mcache thrash regression suite");
    return 0;
}
