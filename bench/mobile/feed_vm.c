/* Headless benchmark: AMBC VM + C11 layout/diff and deterministic text metrics.
 * No device renderer, native SDK, RN proxy or cross-framework claims. */
#define _POSIX_C_SOURCE 200809L
#include "am_runtime.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { WARM = 64, SAMPLES = 500, RUNS = 30, ROW_H = 640, VIEW_ROWS = 16 };

static void check(bool ok, const char *what) {
    if (ok) return;
    fprintf(stderr, "feed VM: %s\n", what);
    exit(EXIT_FAILURE);
}

static uint64_t ns_now(void) {
    struct timespec ts;
    check(clock_gettime(CLOCK_MONOTONIC, &ts) == 0, "read monotonic clock");
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *pa, const void *pb) {
    uint64_t a = *(const uint64_t *)pa, b = *(const uint64_t *)pb;
    return (a > b) - (a < b);
}

/* Test-only measurer for the feed's ASCII labels; it does not measure a real font. */
static int respond(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *m) {
    const uint8_t *q = m->ammq_bytes;
    uint8_t reply[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    size_t pos = AM_AMMQ_HDR_SIZE;
    check(m->ammq_len >= pos && memcmp(q, "AMMQ", 4) == 0, "measurement header");
    uint32_t count = am_rd_u32(q + 20);
    check(count > 0 && count <= AM_MAX_MEASURE_BATCH, "measurement count");
    check(am_ammr_write_header(reply, sizeof(reply), m->round, m->pending_token,
                              m->measure_env_gen, count) == AM_AMMR_HDR_SIZE, "response header");
    for (uint32_t i = 0; i < count; ++i) {
        check(m->ammq_len - pos >= 20, "measurement record header");
        uint16_t n = am_rd_u16(q + pos + 18);
        check(m->ammq_len - pos - 20 >= n, "measurement record extent");
        int32_t font = am_rd_i32(q + pos + 8);
        uint8_t *out = reply + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(out, am_rd_u32(q + pos));
        am_wr_i32(out + 4, (int32_t)((int64_t)n * font / 2));
        am_wr_i32(out + 8, font * 5 / 4);
        pos += 20 + n;
    }
    check(pos == m->ammq_len, "measurement trailing bytes");
    return am_app_provide_measures(app, m->pending_token, reply, AM_AMMR_HDR_SIZE + 12U * count, patch, m);
}

static uint64_t run(const uint8_t *bc, size_t n, uint64_t samples[SAMPLES], uint32_t *peak) {
    AmApp *app = am_app_create(0);
    check(app != NULL && am_app_load_bytecode(app, bc, n) == AM_OK, "load feed AMBC");
    uint32_t list = 0, gen = 0;
    uint64_t trace = UINT64_C(14695981039346656037);
    for (uint32_t turn = 0; turn <= WARM + SAMPLES; ++turn) {
        uint8_t msg[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
        uint32_t epoch = am_app_committed_view_epoch(app);
        check(am_amev_write_header(msg, sizeof(msg), 0, epoch, am_app_committed_frame_seq(app),
                                   1) == AM_AMEV_HDR_SIZE, "event header");
        AmEvRec event = {0};
        uint32_t first_vis = turn * 11U;
        if (turn == 0) {
            event.kind = AM_EV_VIEWPORT;
            event.arg0 = 16;
            event.arg1 = 320 * 16;
            event.arg2 = VIEW_ROWS * ROW_H;
            event.aux_seq = 1;
        } else {
            event.kind = AM_EV_SCROLL;
            event.target_node_id = list;
            event.arg0 = (int64_t)first_vis * ROW_H;
            event.arg3 = (int32_t)epoch;
            event.arg4 = (int32_t)gen;
            event.aux_seq = turn;
        }
        check(am_amev_write_record(msg + AM_AMEV_HDR_SIZE, AM_AMEV_REC_HDR_SIZE,
                                   &event) == AM_AMEV_REC_HDR_SIZE, "encode event");
        AmPatchEnvelope patch;
        AmMeasureEnvelope measure;
        uint64_t start = ns_now();
        int rc = am_app_step(app, msg, sizeof(msg), &patch, &measure);
        for (unsigned rounds = 0; rc == AM_STATUS_MEASURE_PENDING && rounds < 16; ++rounds) {
            rc = respond(app, &patch, &measure);
        }
        uint64_t step_ns = ns_now() - start;
        check(rc == AM_STATUS_PATCH_PENDING, "staged patch");

        /* Validate the visible window and hash the exact patch bytes outside the timed interval. */
        uint16_t flags;
        uint32_t emitted_epoch, seq, ops;
        check(am_ambp_parse_header(patch.patch_bytes, patch.patch_len, &flags, &emitted_epoch,
                                  &seq, &ops) == AM_OK && seq == turn + 1, "patch sequence");
        size_t pos = AM_AMBP_HDR_SIZE;
        bool saw_window = false;
        for (uint32_t j = 0; j < ops; ++j) {
            AmBpOp op;
            check(am_ambp_next_op(patch.patch_bytes, patch.patch_len, &pos, &op) == AM_OK, "patch op");
            if (op.op == AM_BP_LIST_WINDOW) {
                check(!saw_window && op.list_id == 42 && op.total == 10000 && op.item_h == ROW_H &&
                      op.first <= first_vis && op.end >= first_vis + VIEW_ROWS &&
                      op.end - op.first <= VIEW_ROWS + 8, "incorrect visible window");
                list = op.node_id;
                gen = op.scroll_gen;
                saw_window = true;
            }
        }
        check(saw_window && pos == patch.patch_len, "missing list window or extra bytes");
        for (uint32_t j = 0; j < patch.patch_len; ++j) {
            trace = (trace ^ patch.patch_bytes[j]) * UINT64_C(1099511628211);
        }
        start = ns_now();
        int committed = am_app_commit(app, patch.pending_token);
        uint64_t commit_ns = ns_now() - start;
        check(committed == AM_OK, "commit frame");
        if (turn > WARM) samples[turn - WARM - 1] = step_ns + commit_ns;
    }
    AmAppStats stats;
    am_app_get_stats(app, &stats);
    if (stats.frame_arena_peak > *peak) *peak = stats.frame_arena_peak;
    am_app_destroy(app);
    return trace;
}

int main(int argc, char **argv) {
    check(argc == 2, "usage: feed_vm PULSE_FEED.ambc");
    FILE *f = fopen(argv[1], "rb");
    check(f != NULL, "open feed AMBC");
    /* Heap-allocate AM_BC_MAX_BYTES (currently 1 MiB) so this binary still
     * links comfortably on tiny stacks and can hold the full upper-bound
     * AMBC image a Wave 2 release build may produce (Neon M2). */
    uint8_t *bc = (uint8_t *)malloc(AM_BC_MAX_BYTES);
    check(bc != NULL, "malloc bytecode buffer");
    size_t n = fread(bc, 1, AM_BC_MAX_BYTES, f);
    check(n > 0 && feof(f) && !ferror(f), "read feed AMBC");
    check(fclose(f) == 0, "close feed artifact");
    uint64_t samples[RUNS * SAMPLES], run_medians[RUNS], trace = 0;
    uint32_t peak = 0;
    for (unsigned trial = 0; trial < RUNS; ++trial) {
        uint64_t *frames = samples + trial * SAMPLES;
        uint64_t h = run(bc, n, frames, &peak);
        if (trial == 0) trace = h;
        check(h == trace, "output trace differed between repeated runs");
        qsort(frames, SAMPLES, sizeof(*frames), cmp_u64);
        run_medians[trial] = frames[SAMPLES / 2 - 1];
    }
    qsort(samples, RUNS * SAMPLES, sizeof(*samples), cmp_u64);
    qsort(run_medians, RUNS, sizeof(*run_medians), cmp_u64);
    printf("{\"arm\":\"headless VM (no host apply)\",\"workload\":\"lazy-list-10k-scroll\","
           "\"warm_frames\":%d,\"runs\":%d,\"sample_frames\":%d,\"trace_fnv1a\":\"%016" PRIx64 "\","
           "\"frame_arena_peak_bytes\":%" PRIu32 ",\"p50_ns\":%" PRIu64 ",\"p95_ns\":%" PRIu64
           ",\"p99_ns\":%" PRIu64 ",\"median_run_p50_ns\":%" PRIu64 "}\n",
           WARM, RUNS, SAMPLES, trace, peak, samples[RUNS * SAMPLES / 2 - 1],
           samples[RUNS * SAMPLES * 95 / 100 - 1], samples[RUNS * SAMPLES * 99 / 100 - 1],
           run_medians[RUNS / 2 - 1]);
    free(bc);
    return EXIT_SUCCESS;
}
