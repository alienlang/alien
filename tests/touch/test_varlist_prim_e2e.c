/* tests/touch/test_varlist_prim_e2e.c -- Wave 14C End-to-End Host Wiring Tests. */
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include "test_touch_bc_helper.h"
#include <pthread.h>

_Static_assert(sizeof(AmLayoutStyle) == 60U, "AmLayoutStyle must stay 60 B (0 B growth)");
_Static_assert(sizeof(AmTNode) == 144U, "AmTNode must stay 144 B (0 B growth)");

typedef struct { const AmIosHost *host; int rc; AmVarListWindow win; } OffThreadArg;
static void *off_thread_fn(void *arg) {
    OffThreadArg *a = (OffThreadArg *)arg;
    a->win.first_idx = 77U; a->win.end_idx = 88U;
    a->rc = am_ios_host_varlist_window(a->host, 0, 4800, 1U, &a->win);
    return NULL;
}

int main(void) {
    AmMockUIKit mock; am_mock_uikit_init(&mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1, AM_CAP_NONE, &ops, &mock, &AM_SLAB_WIDGET);
    AmVarListWindow w = {0}; int64_t delta = 0, ns = 0, av = 777;
    REQUIRE(h && am_ios_host_varlist_window(h, 0, 800 * 16, 2, &w) == AM_ERR_INVALID &&
            am_ios_host_varlist_init(h, 0U, 100 * 16) == AM_ERR_INVALID &&
            am_ios_host_varlist_init(h, AM_VARLIST_MAX_ITEMS + 1U, 100 * 16) == AM_ERR_INVALID);
    REQUIRE(am_ios_host_varlist_init(h, 1000U, 1600) == AM_OK && am_ios_host_varlist_window(h, 8000, 4800, 1U, &w) == AM_OK &&
            w.first_idx == 4U && w.end_idx == 9U && w.content_h_q4 == 1600000 && w.max_scroll_q4 == 1595200);
    REQUIRE(am_ios_host_varlist_set_height_anchored(h, 2U, 2400, 5U, 8000, 4800, &delta, &ns) == AM_OK && delta == 800 && ns == 8800);
    REQUIRE(am_ios_host_varlist_set_height_anchored(h, 999U, 3200, 1000U, 8800, 4800, &delta, &ns) == AM_OK && delta == 1600 && ns == 10400);
    REQUIRE(am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, 0, 4800, &av, &av) == AM_ERR_INVALID && av == 777 &&
            am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, -1, 4800, &delta, &ns) == AM_ERR_INVALID &&
            am_ios_host_varlist_set_height_anchored(h, 0U, 9999, 0U, 0, AM_VARLIST_COORD_MAX + 1, &delta, &ns) == AM_ERR_INVALID);
    REQUIRE(am_ios_host_varlist_init(h, 0U, 1600) == AM_ERR_INVALID &&
            am_ios_host_varlist_window(h, 0, 4800, 0U, &w) == AM_OK && w.content_h_q4 == 1602400);
    REQUIRE(am_ios_host_varlist_init(h, 300U, 16) == AM_OK);
    w.first_idx = 99U; w.end_idx = 100U;
    REQUIRE(am_ios_host_varlist_window(h, 0, 4800, 2U, &w) == AM_ERR_VIEWPORT_ROWS && !w.first_idx && !w.end_idx && !w.content_h_q4);

    OffThreadArg ota = {.host = h, .rc = AM_OK, .win = {0}}; pthread_t th;
    REQUIRE(pthread_create(&th, NULL, off_thread_fn, &ota) == 0 && pthread_join(th, NULL) == 0 &&
            ota.rc == AM_ERR_THREAD && ota.win.first_idx == 0U && ota.win.end_idx == 0U);

    AmPrimPinned pin = {0, 0};
    const AmPrimSection secs[4] = {{10, 1000, 400}, {20, 2000, 400}, {21, 2000, 400}, {30, 3000, 400}};
    const AmPrimSection uns[2] = {{1, 500, 100}, {2, 400, 100}}, neg[1] = {{1, 500, -10}};
    REQUIRE(am_ios_host_sticky_header(NULL, 0U, 0, &pin) == 0 && am_ios_host_sticky_header(secs, 4U, 500, &pin) == 0 &&
            am_ios_host_sticky_header(secs, 4U, 1200, &pin) == 1 && pin.id == 10 && pin.y == 0 &&
            am_ios_host_sticky_header(secs, 4U, 1800, &pin) == 1 && pin.id == 10 && pin.y == -200 &&
            am_ios_host_sticky_header(secs, 4U, 2100, &pin) == 1 && pin.id == 21 && pin.y == 0 &&
            am_ios_host_sticky_header(uns, 2U, 450, &pin) == AM_ERR_INVALID && am_ios_host_sticky_header(neg, 1U, 550, &pin) == AM_ERR_INVALID);

    AmPrimGesture g = am_prim_pull_step(0, AM_PRIM_DRAG, 2048);
    REQUIRE(am_prim_state_kind(g) == 2 && am_prim_state_offset(g) == 1024);
    g = am_prim_pull_step(g, AM_PRIM_CANCEL, 0);
    REQUIRE(am_prim_state_kind(g) == 4 && am_prim_state_offset(g) == 0 && am_prim_pull_step(g, AM_PRIM_SETTLED, 0) == 0);

    AmPrimGesture sh = am_prim_sheet_step(0, AM_PRIM_OPEN, 0, 0, 1000, 0, 200, 100, false);
    REQUIRE(am_prim_state_kind(sh) == 0 && am_prim_state_offset(sh) == 800);
    sh = am_prim_sheet_step(sh, AM_PRIM_RELEASE, 120, -2000, 1000, 0, 200, 100, false);
    REQUIRE(am_prim_state_kind(sh) == 2 && am_prim_state_offset(sh) == 100);

    AmPrimGesture sw = am_prim_swipe_step(0, AM_PRIM_DRAG, 220, 400, 100);
    REQUIRE(am_prim_state_kind(sw) == 1 && am_prim_state_offset(sw) == 220);
    sw = am_prim_swipe_step(sw, AM_PRIM_RELEASE, 220, 400, 100);
    REQUIRE(am_prim_state_kind(sw) == 3 && am_prim_state_offset(sw) == 400 && am_prim_swipe_step(sw, AM_PRIM_RESET, 0, 400, 100) == 0);

    am_ios_host_destroy(h);
    printf("[PASS] test_varlist_prim_e2e: 0B slab growth, VarList anchor/window, sticky headers & gesture reducers PASS\n");
    return 0;
}
