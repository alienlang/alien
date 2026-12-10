/* BP-Bug23 in-process FFI driver (tests/ml/m13_bp_bug23_recsys_test.aln): two CPU contexts of one process,
 * where context A owns process group 3 (world 1, tcp). Every process-group verb and process-wide group scan of
 * context B must treat A's group as inactive: DIST_ONESHOT / DIST_TWOSHOT must refuse it, DIST_WATCHDOG_CHECK
 * must report "inactive", and DIST_ABORT_EPOCH must close none of it, while A keeps full control of its group.
 * White-box probes (this file includes the library source) cover the process-wide scans with a fake comm stream,
 * lane verdict and P2P control block: B's comm-stream drain (rt_dist_sync_comm_streams), comm-idle query
 * (rt_streams_comm_idle) and lane audit (rt_fx_lane_check) never touch A's group, and a P2P poison latched on A's
 * group is cleared by A's DIST_ABORT_EPOCH and by A's destroy, so it never fails B once the slot reads inactive.
 *
 * Build as one translation unit with the library source (no -D_GNU_SOURCE needed):
 *   cc -std=c11 -O1 -Wall -Wextra -Werror -Iext/ml tests/ml/fixtures/m13_bp_bug23_ffi_dist_driver.c \
 *      -pthread -ldl -lm -o bug23_ffi
 * Prints BUG23_FFI_DIST_PASSED on success. */
#include "../../../ext/ml/alien_ml_rt_lib.c"

static int g_bug23_fails = 0;

/* Reports one check with the reply it saw. */
static void bug23_chk(bool ok, const char *what, const char *reply) {
    printf("%s %s [%s]\n", ok ? "[PASS]" : "[FAIL]", what, reply);
    if (!ok) g_bug23_fails++;
}

/* Runs one text command on ctx into r (newline stripped). */
static void bug23_cmd(RtFfiState *ctx, const char *line, char *r, size_t cap) {
    r[0] = '\0';
    (void)alien_ml_ffi_exec_cmd(ctx, line, (uint64_t)strlen(line), r, cap);
    r[strcspn(r, "\n")] = '\0';
}

/* True when the reply is an OK frame. */
static bool bug23_ok(const char *r) { return strncmp(r, "OK ", 3) == 0; }

/* True when the reply is an ERR frame. */
static bool bug23_err(const char *r) { return strncmp(r, "ERR ", 4) == 0; }

static int g_bug23_queries = 0;
static CUresult g_bug23_query_rc = CUDA_SUCCESS;
static uint32_t g_bug23_ctrl[4];
static RtFxVerdict g_bug23_vd[RT_MAX_DIST_GROUPS];

/* Fake cuStreamQuery: counts every query of a group comm stream and answers g_bug23_query_rc. */
static CUresult bug23_stream_query(CUstream s) {
    (void)s;
    g_bug23_queries++;
    return g_bug23_query_rc;
}

/* The runtime state behind an FFI handle (single-threaded driver, so no lock is needed). */
static RtState *bug23_state(RtFfiState *h) {
    FfiCtxSlot *slot = ffi_find_slot(h);
    return slot ? slot->st : NULL;
}

/* Marks st as a loaded CUDA session (or restores it) so the comm-stream scans run on a CPU context. */
static void bug23_fake_cuda(RtState *st, bool on) {
    st->is_cuda = on;
    st->cu.loaded = on;
}

/* H1 / MEDIUM-2: B's comm-stream drain and comm-idle query skip A's comm stream; A's own calls still query it. */
static void bug23_comm_stream_scans(RtState *sa, RtState *sb, int pg) {
    char ec[64], eb[256];
    RtDistGroup *g = &g_dist_groups[pg];
    g->nccl_comm_stream = (CUstream)(uintptr_t)0x1;
    g_nccl_comm_stream_active++;
    g_nccl_p2p.cuStreamQuery = bug23_stream_query;
    g_bug23_query_rc = (CUresult)400; /* CUDA_ERROR_INVALID_HANDLE: A's stream on another CUDA context */
    bug23_fake_cuda(sb, true);
    g_rt_reg_owner = sb;
    g_bug23_queries = 0;
    ec[0] = eb[0] = '\0';
    bool ok = rt_dist_sync_comm_streams(sb, true, false, ec, eb, sizeof(eb));
    bug23_chk(ok && !sb->poisoned && g_bug23_queries == 0, "B SYNC drain skips A's comm stream", eb);
    g_bug23_queries = 0;
    bug23_chk(rt_streams_comm_idle(sb) && g_bug23_queries == 0, "B comm-idle query skips A's comm stream", "");
    sb->poisoned = false;
    bug23_fake_cuda(sb, false);
    g_bug23_query_rc = CUDA_SUCCESS;
    bug23_fake_cuda(sa, true);
    g_rt_reg_owner = sa;
    g_bug23_queries = 0;
    ok = rt_dist_sync_comm_streams(sa, true, false, ec, eb, sizeof(eb));
    bug23_chk(ok && g_bug23_queries > 0, "A SYNC drain still drains its own comm stream", eb);
    g_bug23_queries = 0;
    g_bug23_query_rc = RT_CUDA_ERROR_NOT_READY;
    bug23_chk(!rt_streams_comm_idle(sa) && g_bug23_queries > 0, "A comm-idle query still sees its busy stream", "");
    bug23_fake_cuda(sa, false);
    g_rt_reg_owner = NULL;
    g_nccl_p2p.cuStreamQuery = NULL;
    g_nccl_comm_stream_active--;
    g_dist_groups[pg].nccl_comm_stream = NULL;
}

/* MEDIUM-2: B's all-group lane audit neither reports nor aborts A's diverged group; A's own audit does. */
static void bug23_lane_check(RtState *sa, RtState *sb, int pg) {
    char ec[64] = {0}, eb[512] = {0};
    RtDistGroup *g = &g_dist_groups[pg];
    memset(g_bug23_vd, 0, sizeof(g_bug23_vd));
    g->fx_lane_k = 1;
    g->fx_lane_gen = 7;
    g->fx_lane_reported = false;
    g_bug23_vd[pg].tag = ((uint64_t)7 << 32) | 1u;
    g_fx.vd_host = g_bug23_vd;
    g_rt_reg_owner = sb;
    bool ok = rt_fx_lane_check(-1, true, ec, eb, sizeof(eb));
    bug23_chk(ok && !g->fx_lane_reported && !g->aborted, "B lane audit leaves A's group alone", eb);
    g_rt_reg_owner = sa;
    ok = rt_fx_lane_check(-1, true, ec, eb, sizeof(eb));
    bug23_chk(!ok && strcmp(ec, "ERR_DIST_SCHEDULE_MISMATCH") == 0, "A lane audit still reports its divergence", eb);
    g_rt_reg_owner = NULL;
    g_fx.vd_host = NULL;
    g->fx_lane_k = 0;
}

/* MEDIUM-1: the poison scan of owner o over the fake control block of pg; true when it passes. */
static bool bug23_poison_ok(RtState *o, char *ec, char *eb, size_t cap) {
    ec[0] = eb[0] = '\0';
    g_rt_reg_owner = o;
    bool ok = rt_p2p_ar_check_poison(o, ec, eb, cap);
    g_rt_reg_owner = NULL;
    return ok;
}

int main(void) {
    char r[1024];
    RtFfiState *a = alien_ml_ffi_gpu_create("cpu", -1, 1);
    RtFfiState *b = alien_ml_ffi_gpu_create("cpu", -1, 1);
    if (!a || !b) {
        printf("[FAIL] two cpu contexts (%s)\n", alien_ml_ffi_last_error());
        return 1;
    }
    bug23_cmd(a, "DIST_INIT 3 0 1 tcp 127.0.0.1 0 bug23tok 2000", r, sizeof(r));
    bug23_chk(bug23_ok(r), "A creates process group 3", r);
    bug23_cmd(b, "DIST_ONESHOT 3 4096", r, sizeof(r));
    bug23_chk(bug23_err(r) && strstr(r, "inactive") != NULL, "B DIST_ONESHOT on A's group is refused", r);
    bug23_cmd(b, "DIST_TWOSHOT 3 0", r, sizeof(r));
    bug23_chk(bug23_err(r) && strstr(r, "inactive") != NULL, "B DIST_TWOSHOT on A's group is refused", r);
    bug23_cmd(b, "DIST_WATCHDOG_CHECK 3", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, "inactive") != NULL, "B DIST_WATCHDOG_CHECK reports A's group inactive", r);
    bug23_cmd(b, "DIST_PG_INFO 3", r, sizeof(r));
    bug23_chk(bug23_err(r), "B DIST_PG_INFO on A's group is refused", r);
    bug23_cmd(b, "DIST_ABORT_EPOCH", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, " 0 0 ") != NULL, "B DIST_ABORT_EPOCH closes zero groups", r);
    bug23_cmd(a, "DIST_PG_INFO 3", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, "world=1") != NULL, "A's group survives B's abort epoch", r);
    bug23_cmd(a, "DIST_ONESHOT 3 4096", r, sizeof(r));
    bug23_chk(bug23_ok(r), "A configures its own group", r);
    bug23_cmd(a, "DIST_WATCHDOG_CHECK 3", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, "healthy") != NULL, "A's watchdog reports its group healthy", r);
    bug23_cmd(a, "DIST_ABORT_EPOCH", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, " 1 0 ") != NULL, "A DIST_ABORT_EPOCH closes exactly its group", r);
    bug23_cmd(a, "DIST_WATCHDOG_CHECK 3", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, "inactive") != NULL, "A's group is gone after its abort epoch", r);
    /* Process-wide scans against a live group of A, seen from B and (as a non-vacuity control) from A. */
    RtState *sa = bug23_state(a), *sb = bug23_state(b);
    char ec[64], eb[256];
    if (!sa || !sb) {
        printf("[FAIL] FFI context states\n");
        return 1;
    }
    bug23_cmd(a, "DIST_INIT 3 0 1 tcp 127.0.0.1 0 bug23tok 2000", r, sizeof(r));
    bug23_chk(bug23_ok(r), "A recreates process group 3", r);
    bug23_comm_stream_scans(sa, sb, 3);
    memset(g_bug23_ctrl, 0, sizeof(g_bug23_ctrl));
    g_nccl_p2p.ctrl_host[3] = g_bug23_ctrl;
    g_bug23_ctrl[1] = 1u; /* A's P2P GPU watchdog fired */
    bug23_chk(bug23_poison_ok(sb, ec, eb, sizeof(eb)), "B poison scan skips A's live poisoned group", eb);
    bug23_lane_check(sa, sb, 3);
    bug23_chk(!bug23_poison_ok(sa, ec, eb, sizeof(eb)) && strcmp(ec, "ERR_DIST_TIMEOUT") == 0,
              "A poison scan still fails on its own group", eb);
    bug23_cmd(a, "DIST_ABORT_EPOCH", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, " 1 0 ") != NULL, "A abort epoch closes its poisoned group", r);
    bug23_chk(bug23_poison_ok(sb, ec, eb, sizeof(eb)) && g_bug23_ctrl[1] == 0u,
              "A's abort epoch clears its latched watchdog poison", eb);
    bug23_cmd(a, "DIST_INIT 3 0 1 tcp 127.0.0.1 0 bug23tok 2000", r, sizeof(r));
    bug23_chk(bug23_ok(r), "A recreates process group 3 again", r);
    g_bug23_ctrl[2] = 1u; /* stale CUDA Graph replay latched on A's group */
    /* A context destroy releases only its own groups: B's group outlives A. */
    bug23_cmd(b, "DIST_INIT 4 0 1 tcp 127.0.0.1 0 bug23tok 2000", r, sizeof(r));
    bug23_chk(bug23_ok(r), "B creates process group 4", r);
    bug23_chk(alien_ml_ffi_destroy(a) == RT_FFI_OK, "destroy A while B is live", alien_ml_ffi_last_error());
    bug23_cmd(b, "DIST_WATCHDOG_CHECK 4", r, sizeof(r));
    bug23_chk(bug23_ok(r) && strstr(r, "healthy") != NULL, "B's group survives A's destroy", r);
    bug23_chk(bug23_poison_ok(sb, ec, eb, sizeof(eb)) && g_bug23_ctrl[2] == 0u,
              "A's destroy clears its latched stale-replay poison", eb);
    g_nccl_p2p.ctrl_host[3] = NULL; /* the fake control block is not the runtime's to free */
    bug23_chk(alien_ml_ffi_destroy(b) == RT_FFI_OK, "destroy B", alien_ml_ffi_last_error());
    if (g_bug23_fails == 0) printf("BUG23_FFI_DIST_PASSED\n");
    return g_bug23_fails ? 1 : 0;
}
