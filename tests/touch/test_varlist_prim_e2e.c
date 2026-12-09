/*
 * tests/touch/test_varlist_prim_e2e.c -- Wave 14C End-to-End Host Wiring Tests:
 *   1. _Static_assert zero growth: sizeof(AmLayoutStyle)==60, sizeof(AmTNode)==144
 *   2. AmIosHost lazy AmVarList init, atomic re-init, O(log N) anchored height updates
 *      (above-anchor, below-anchor, bottom-of-list anchor_idx==count, out_delta==out_new_scroll guard),
 *      envelope-checked window queries & AM_ERR_VIEWPORT_ROWS empty sentinel
 *   3. Sticky section headers (empty, before-first, push-up, duplicate-top tie-breaking,
 *      unsorted / negative-height / out-of-envelope fail-closed rejection)
 *   4. Gesture reducers (am_prim_pull_step, am_prim_sheet_step, am_prim_swipe_step)
 */
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

_Static_assert(sizeof(AmLayoutStyle) == 60U, "AmLayoutStyle must stay 60 B (0 B growth)");
_Static_assert(sizeof(AmTNode) == 144U, "AmTNode must stay 144 B (0 B growth)");

typedef struct {
    const AmIosHost *host;
    int rc;
    AmVarListWindow win;
} OffThreadWindowArg;

static void *off_thread_window_fn(void *arg) {
    OffThreadWindowArg *a = (OffThreadWindowArg *)arg;
    a->win.first_idx = 77U;
    a->win.end_idx = 88U;
    a->rc = am_ios_host_varlist_window(a->host, 0, 4800, 1U, &a->win);
    return NULL;
}

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "FAIL [test_varlist_prim_e2e]: %s\n", msg);
        exit(1);
    }
}

int main(void) {
    AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, AM_CAP_NONE, &ops, &mock, &AM_SLAB_WIDGET);
    need(h != NULL, "create iOS host");

    /* 1. Fail-closed before init & invalid init args. */
    AmVarListWindow w = {0};
    need(am_ios_host_varlist_window(h, 0, 800 * 16, 2, &w) == AM_ERR_INVALID, "window before init fails");
    need(am_ios_host_varlist_init(h, 0U, 100 * 16) == AM_ERR_INVALID, "count=0 rejected");
    need(am_ios_host_varlist_init(h, AM_VARLIST_MAX_ITEMS + 1U, 100 * 16) == AM_ERR_INVALID, "oversize count rejected");

    /* 2. Init 1000 variable-height items at 100pt (1600 q4) each. */
    need(am_ios_host_varlist_init(h, 1000U, 1600) == AM_OK, "init 1000 items");
    need(am_ios_host_varlist_window(h, 8000, 4800, 1U, &w) == AM_OK, "window query ok");
    need(w.first_idx == 4U && w.end_idx == 9U, "expected overscan window [4, 9)");
    need(w.content_h_q4 == 1600000 && w.max_scroll_q4 == 1595200, "exact Fenwick total & max scroll");

    /* 3. Anchored height update above anchor shifts scroll by exact +delta. */
    int64_t delta = 0, new_scroll = 0;
    need(am_ios_host_varlist_set_height_anchored(h, 2U, 2400, 5U, 8000, 4800, &delta, &new_scroll) == AM_OK,
         "above-anchor resize ok");
    need(delta == 800 && new_scroll == 8800, "scroll shifted by exact +800 q4");

    /* 4. Bottom-of-list append anchor (anchor_idx == count) shifts by exact delta. */
    need(am_ios_host_varlist_set_height_anchored(h, 999U, 3200, 1000U, 8800, 4800, &delta, &new_scroll) == AM_OK,
         "bottom-of-list anchor_idx==count ok");
    need(delta == 1600 && new_scroll == 10400, "bottom anchor shifted cleanly");

    /* 5. Aliasing out_delta == out_new_scroll and out-of-range coords fail closed without mutating. */
    int64_t alias_v = 777;
    need(am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, 0, 4800, &alias_v, &alias_v) == AM_ERR_INVALID,
         "aliased output pointers rejected");
    need(alias_v == 777, "aliased output untouched on error");
    need(am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, -1, 4800, &delta, &new_scroll) == AM_ERR_INVALID,
         "negative old_scroll rejected");
    need(am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, 0, AM_VARLIST_COORD_MAX + 1, &delta, &new_scroll) == AM_ERR_INVALID,
         "oversize viewport rejected");

    /* 6. Atomic re-init preserves existing list on invalid re-init, swaps cleanly on valid re-init. */
    need(am_ios_host_varlist_init(h, 0U, 1600) == AM_ERR_INVALID, "invalid re-init fails");
    need(am_ios_host_varlist_window(h, 0, 4800, 0U, &w) == AM_OK && w.content_h_q4 == 1602400,
         "prior valid list intact after rejected re-init");

    /* 7. Visible rows > AM_MAX_LAZY_ROWS (256) fails closed with AM_ERR_VIEWPORT_ROWS + empty sentinel. */
    need(am_ios_host_varlist_init(h, 300U, 16) == AM_OK, "re-init 300 tiny rows");
    w.first_idx = 99U; w.end_idx = 100U;
    need(am_ios_host_varlist_window(h, 0, 4800, 2U, &w) == AM_ERR_VIEWPORT_ROWS, "300 visible > 256 fails closed");
    need(w.first_idx == 0U && w.end_idx == 0U && w.content_h_q4 == 0, "empty sentinel written on error");

    /* 7b. Off-thread varlist_window fails closed with AM_ERR_THREAD and zeroes out. */
    OffThreadWindowArg ota = {.host = h, .rc = AM_OK, .win = {0}};
    pthread_t th;
    need(pthread_create(&th, NULL, off_thread_window_fn, &ota) == 0, "spawn off-thread window probe");
    need(pthread_join(th, NULL) == 0, "join off-thread window probe");
    need(ota.rc == AM_ERR_THREAD && ota.win.first_idx == 0U && ota.win.end_idx == 0U,
         "off-thread varlist_window rejected with AM_ERR_THREAD");

    /* 8. Sticky headers: empty, before-first, active, push-up, duplicate-top tie-break, unsorted guard. */
    AmPrimPinned pin = {0, 0};
    need(am_ios_host_sticky_header(NULL, 0U, 0, &pin) == 0, "empty sections returns 0");
    const AmPrimSection secs[4] = {
        {10, 1000, 400},
        {20, 2000, 400},
        {21, 2000, 400}, /* duplicate top: last matching (id=21) wins */
        {30, 3000, 400}
    };
    need(am_ios_host_sticky_header(secs, 4U, 500, &pin) == 0, "scroll before first returns 0");
    need(am_ios_host_sticky_header(secs, 4U, 1200, &pin) == 1 && pin.id == 10 && pin.y == 0, "section 10 pinned");
    need(am_ios_host_sticky_header(secs, 4U, 1800, &pin) == 1 && pin.id == 10 && pin.y == -200, "section 10 pushed -200");
    need(am_ios_host_sticky_header(secs, 4U, 2100, &pin) == 1 && pin.id == 21 && pin.y == 0, "duplicate top picks last (21)");
    const AmPrimSection unsorted[2] = {{1, 500, 100}, {2, 400, 100}};
    need(am_ios_host_sticky_header(unsorted, 2U, 450, &pin) == AM_ERR_INVALID, "unsorted sections rejected");
    const AmPrimSection neg_h[1] = {{1, 500, -10}};
    need(am_ios_host_sticky_header(neg_h, 1U, 550, &pin) == AM_ERR_INVALID, "negative section height rejected");

    /* 9. Gesture reducers (pull, sheet, swipe). */
    AmPrimGesture g = am_prim_pull_step(0, AM_PRIM_DRAG, 2048);
    need(am_prim_state_kind(g) == 2 && am_prim_state_offset(g) == 1024, "pull armed at 1024");
    g = am_prim_pull_step(g, AM_PRIM_CANCEL, 0);
    need(am_prim_state_kind(g) == 4 && am_prim_state_offset(g) == 0, "pull cancel settles");
    g = am_prim_pull_step(g, AM_PRIM_SETTLED, 0);
    need(g == 0, "pull settled -> idle");

    AmPrimGesture sh = am_prim_sheet_step(0, AM_PRIM_OPEN, 0, 0, 1000, 0, 200, 100, false);
    need(am_prim_state_kind(sh) == 0 && am_prim_state_offset(sh) == 800, "sheet opens at collapsed 800");
    sh = am_prim_sheet_step(sh, AM_PRIM_RELEASE, 120, -2000, 1000, 0, 200, 100, false);
    need(am_prim_state_kind(sh) == 2 && am_prim_state_offset(sh) == 100, "sheet flings to expanded 100");

    AmPrimGesture sw = am_prim_swipe_step(0, AM_PRIM_DRAG, 220, 400, 100);
    need(am_prim_state_kind(sw) == 1 && am_prim_state_offset(sw) == 220, "swipe dragging");
    sw = am_prim_swipe_step(sw, AM_PRIM_RELEASE, 220, 400, 100);
    need(am_prim_state_kind(sw) == 3 && am_prim_state_offset(sw) == 400, "swipe full-commit");
    need(am_prim_swipe_step(sw, AM_PRIM_RESET, 0, 400, 100) == 0, "swipe reset -> idle");

    /* 10. Red-team regression: am_prim_focus_order must reject work_cap < cumulative start without underflow OOB. */
    AmPrimNode kids[2] = {
        { .id = 10, .w = 800, .h = 800, .role = AM_PRIM_CONTROL, .flags = AM_PRIM_FOCUSABLE, .has_label = true },
        { .id = 11, .w = 800, .h = 800, .role = AM_PRIM_CONTROL, .flags = AM_PRIM_FOCUSABLE, .has_label = true }
    };
    AmPrimNode mid[2] = {
        { .id = 2, .w = 800, .h = 800, .role = AM_PRIM_GROUP, .children = kids, .child_count = 2 },
        { .id = 3, .w = 800, .h = 800, .role = AM_PRIM_GROUP, .children = kids, .child_count = 2 }
    };
    AmPrimNode root_rt = { .id = 1, .w = 800, .h = 800, .role = AM_PRIM_GROUP, .children = mid, .child_count = 2 };
    const AmPrimNode *work_small[3];
    const AmPrimNode *scratch_small[3];
    int64_t ids_out[8];
    size_t out_n = 99;
    need(!am_prim_focus_order(&root_rt, work_small, scratch_small, 3U, ids_out, 8U, &out_n),
         "focus_order rejects work_cap smaller than recursive start without underflow");

    am_ios_host_destroy(h);
    printf("[PASS] test_varlist_prim_e2e: 0B slab growth, VarList anchor/window, sticky headers & gesture reducers PASS\n");
    return 0;
}
