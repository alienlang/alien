/* Wave 11D differential vectors and an audit of the mounted AlienPic feed. */
#include "am_primitives.h"
#include "AMUIKitMockRuntime.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LEN(a) (sizeof(a) / sizeof((a)[0]))

static void need(bool ok, const char *msg) {
    if (!ok) { fprintf(stderr, "FAIL: %s\n", msg); exit(1); }
}

static void row(const int64_t *fields, size_t n, FILE *out) {
    for (size_t i = 0; i < n; ++i) fprintf(out, "%s%" PRId64, i ? " " : "", fields[i]);
    fputc('\n', out);
}

static void layout_vectors(void) {
    static int64_t heights[10000], indices[10000];
    static AmPrimTile tiles[10000];
    int64_t starts[4];
    AmPrimColumn heap[3];
    AmPrimMasonry m;
    AmPrimGrid g = am_prim_grid(10000, 3, 96, 160, 16, 24);
    /* Wave 20C regression: zero-initialized & invalid AmPrimGrid must not divide by zero. */
    AmPrimGrid zgrid;
    memset(&zgrid, 0, sizeof(zgrid));
    AmPrimRange zr = am_prim_grid_window(zgrid, 0, 320, 0);
    need(zr.first == 0 && zr.end == 0, "zero-initialized grid window must return {0,0}");
    AmPrimGrid badg = {10, 0, 10, 0, 0, -1};
    AmPrimRange br = am_prim_grid_window(badg, 0, 320, 0);
    need(br.first == 0 && br.end == 0, "invalid grid fields must return {0,0}");
    need(am_prim_grid_height(badg) == 0, "columns<=0 grid height must return 0");
    need(!am_prim_grid_item(g, 0, NULL), "NULL out in grid_item must return false");
    AmPrimRect tmp_r;
    need(!am_prim_grid_item(badg, 0, &tmp_r), "columns<=0 grid_item must return false");
    AmPrimGrid tall_g = am_prim_grid(10, 2, 100, 20000000, 0, 20000000);
    AmPrimRange tall_r = am_prim_grid_window(tall_g, 0, 1000, 0);
    need(tall_r.first == 0 && tall_r.end == 2, "grid_window supports h/y_gap > 16M up to INT32_MAX");
    AmPrimGrid huge_cols = {10, INT64_MAX / 2, 100, 100, 0, 0};
    AmPrimRange hcr = am_prim_grid_window(huge_cols, 0, 1000, 0);
    need(hcr.first == 0 && hcr.end == 0, "columns > ITEM_LIMIT rejected without signed overflow");
    /* Unclamped AmPrimGrid fields must fail closed in grid_height and grid_item without signed overflow. */
    AmPrimGrid ovf_g = {INT64_MAX, 1, INT32_MAX, INT32_MAX, INT32_MAX, INT32_MAX};
    need(am_prim_grid_height(ovf_g) == 0, "out-of-envelope grid_height must return 0 without overflow");
    need(!am_prim_grid_item(ovf_g, INT64_MAX - 1, &tmp_r), "out-of-envelope grid_item must return false without overflow");
    AmPrimGrid neg_g = {10, 2, 100, -5, 0, 0};
    need(am_prim_grid_height(neg_g) == 0, "non-positive h grid_height must return 0");
    need(!am_prim_grid_item(neg_g, 0, &tmp_r), "non-positive h grid_item must return false");
    for (size_t i = 0; i < LEN(heights); ++i) heights[i] = i ? 23 + (int64_t)(i * 149 % 231) : 600000;
    am_prim_masonry(&m, heights, LEN(heights), 3, 112, 16, 16, tiles, starts, indices, heap);
    row((int64_t[]){am_prim_grid_height(g), m.height}, 2, stdout);
    const int64_t queries[] = {-400, 0, 160, 539206, 700000, INT64_C(72057594037927935)};
    for (size_t i = 0; i < LEN(queries); ++i) {
        int64_t y = queries[i];
        AmPrimRange r = am_prim_grid_window(g, y, 320, 24), s = am_prim_masonry_window(&m, y, 320, 24);
        AmPrimRange a = am_prim_masonry_column_window(&m, 0, y, 320, 24);
        AmPrimRange b = am_prim_masonry_column_window(&m, 1, y, 320, 24);
        AmPrimRange c = am_prim_masonry_column_window(&m, 2, y, 320, 24);
        row((int64_t[]){r.first, r.end, s.first, s.end, a.first, a.end, b.first, b.end, c.first, c.end}, 10, stdout);
    }
    const int64_t ids[] = {0, 1, 2, 3, 99, 9999};
    for (size_t i = 0; i < LEN(ids); ++i) {
        AmPrimRect r;
        need(am_prim_masonry_item(&m, ids[i], &r), "C11 masonry index");
        row((int64_t[]){r.row, r.column, r.x, r.y, r.w, r.h, am_prim_masonry_column_index(&m, r.column, r.row)}, 7, stdout);
    }
    AmPrimRect r;
    need(am_prim_grid_item(g, 9999, &r), "C11 grid index");
    row((int64_t[]){r.row, r.column, r.x, r.y, r.w, r.h}, 6, stdout);
    const AmPrimSection sections[] = {{12, 100, 200}, {54, 1000, 100}, {82, 1600, 500}};
    const int64_t scroll[] = {99, 800, 801, 999, 1000, 1599, 2600};
    for (size_t i = 0; i < LEN(scroll); ++i) {
        AmPrimPinned h = {-1, 0};
        bool pinned = am_prim_sticky_header(sections, LEN(sections), scroll[i], &h);
        row((int64_t[]){pinned, h.id, h.y}, 3, stdout);
    }
    const AmPrimSection extremes[] = {{1, INT64_MIN, INT64_MAX}, {2, INT64_MAX, INT64_MAX}};
    AmPrimPinned h;
    need(am_prim_sticky_header(extremes, 2, INT64_MIN, &h) && h.id == 1 && h.y == 0, "extreme sticky gap");
    /* NULL-pointer fail-closed guards across public C APIs. */
    am_prim_masonry(NULL, heights, 4, 2, 100, 8, 8, tiles, starts, indices, heap);
    AmPrimMasonry zm;
    memset(&zm, 0x5A, sizeof(zm));
    am_prim_masonry(&zm, NULL, 4, 2, 100, 8, 8, tiles, starts, indices, heap);
    need(zm.count == 0 && zm.columns == 0 && zm.tiles == NULL, "NULL heights must zero-init masonry");
    need(!am_prim_masonry_item(NULL, 0, &r) && !am_prim_masonry_item(&m, 0, NULL) && !am_prim_masonry_item(&zm, 0, &r),
         "NULL masonry_item must return false");
    AmPrimRange nmw = am_prim_masonry_window(NULL, 0, 100, 0);
    AmPrimRange ncw = am_prim_masonry_column_window(NULL, 0, 0, 100, 0);
    need(nmw.first == 0 && nmw.end == 0 && ncw.first == 0 && ncw.end == 0, "NULL masonry window must return {0,0}");
    need(am_prim_masonry_column_index(NULL, 0, 0) == -1 && am_prim_masonry_column_index(&zm, 0, 0) == -1,
         "NULL masonry_column_index must return -1");
    need(!am_prim_sticky_header(NULL, 1, 0, &h) && !am_prim_sticky_header(sections, 1, 0, NULL),
         "NULL sticky_header must return false");
    AmPrimMeasure tm;
    need(!am_prim_measure_clusters(NULL, 1, 100, 2, NULL, 0, &tm) &&
         !am_prim_measure_clusters(NULL, 0, 100, 2, NULL, 1, &tm) &&
         !am_prim_measure_clusters(NULL, 0, 100, 2, NULL, 0, NULL),
         "NULL measure_clusters must return false");
    size_t acnt = 99;
    AmPrimNode aroot = {1, 0, 0, 0, 100, 100, AM_PRIM_CONTROL, 0, true, NULL, 1};
    need(!am_prim_focus_order(NULL, NULL, NULL, 0, NULL, 0, &acnt) &&
         !am_prim_focus_order(&aroot, NULL, NULL, 0, NULL, 0, NULL) &&
         !am_prim_focus_order(&aroot, NULL, NULL, 1, NULL, 1, &acnt),
         "NULL focus_order must return false");
    need(!am_prim_lint_a11y(NULL, NULL, NULL, 0, NULL, 0, &acnt) &&
         !am_prim_lint_a11y(&aroot, NULL, NULL, 0, NULL, 0, NULL) &&
         !am_prim_lint_a11y(&aroot, NULL, NULL, 1, NULL, 1, &acnt),
         "NULL lint_a11y must return false");
}

static void gesture_vectors(void) {
    int64_t pull = am_prim_pull_step(0, AM_PRIM_DRAG, 800);
    int64_t arm = am_prim_pull_step(pull, AM_PRIM_DRAG, 2048);
    int64_t retreat = am_prim_pull_step(arm, AM_PRIM_DRAG, 1700);
    int64_t refresh = am_prim_pull_step(retreat, AM_PRIM_RELEASE, 0);
    int64_t settle = am_prim_pull_step(refresh, AM_PRIM_FINISH, 0);
    row((int64_t[]){pull, arm, retreat, refresh, settle, am_prim_pull_step(settle, AM_PRIM_SETTLED, 0)}, 6, stdout);
    int64_t half = am_prim_sheet_step(0, AM_PRIM_RELEASE, 4600, 0, 10000, 0, 1600, 400, true);
    int64_t up = am_prim_sheet_step(half, AM_PRIM_RELEASE, 4600, -30000, 10000, 0, 1600, 400, true);
    int64_t down = am_prim_sheet_step(half, AM_PRIM_RELEASE, 6000, 30000, 10000, 0, 1600, 400, true);
    int64_t avoid = am_prim_sheet_step(half, AM_PRIM_INSETS, 0, 0, 10000, 3800, 1600, 400, true);
    int64_t protect = am_prim_sheet_step(avoid, AM_PRIM_RELEASE, 6100, 30000, 10000, 3800, 1600, 400, true);
    row((int64_t[]){half, up, down, avoid, protect}, 5, stdout);
    int64_t open = am_prim_sheet_step(0, AM_PRIM_OPEN, 0, 0, 10000, 0, 1600, 400, true);
    row((int64_t[]){am_prim_sheet_step(open, AM_PRIM_RELEASE, 6700, -1, 10000, 0, 1600, 400, true),
                    am_prim_sheet_step(half, AM_PRIM_RELEASE, 2700, -5, 10000, 0, 1600, 400, true),
                    am_prim_sheet_step(half, AM_PRIM_RELEASE, 2700, -6, 10000, 0, 1600, 400, true)}, 3, stdout);
    int64_t drag = am_prim_swipe_step(0, AM_PRIM_DRAG, 410, 1600, 640);
    int64_t reveal = am_prim_swipe_step(drag, AM_PRIM_RELEASE, 410, 1600, 640);
    int64_t commit = am_prim_swipe_step(drag, AM_PRIM_RELEASE, 800, 1600, 640);
    int64_t cancel = am_prim_swipe_step(reveal, AM_PRIM_CANCEL, 0, 1600, 640);
    row((int64_t[]){drag, reveal, commit, cancel, am_prim_swipe_step(cancel, AM_PRIM_SETTLED, 0, 1600, 640)}, 5, stdout);
}

static void print_measure(const AmPrimCluster *cs, size_t n, int64_t width, int64_t max_lines) {
    AmPrimMeasure m;
    AmPrimLine lines[8];
    need(am_prim_measure_clusters(cs, n, width, max_lines, lines, LEN(lines), &m), "C11 text measure");
    row((int64_t[]){m.width, m.height, (int64_t)m.line_count, m.truncated}, 4, stdout);
    for (size_t i = 0; i < m.line_count; ++i) {
        AmPrimLine l = lines[i];
        row((int64_t[]){l.start, l.end, l.width, l.height, l.ellipsis}, 5, stdout);
    }
}

static void text_vectors(void) {
    const AmPrimCluster hard[] = {
        {0, 3, 160, 200, 80, AM_PRIM_CONTENT, false}, {3, 4, 80, 200, 80, AM_PRIM_SPACE, false},
        {4, 5, 80, 200, 80, AM_PRIM_SPACE, false}, {5, 7, 0, 200, 80, AM_PRIM_BREAK, true}
    };
    AmPrimCluster mixed[13];
    const char *prefix = "hi there ";
    for (int64_t i = 0; i < 9; ++i)
        mixed[i] = (AmPrimCluster){i, i + 1, 80, 200, 80, prefix[i] == ' ' ? AM_PRIM_SPACE : AM_PRIM_CONTENT, i == 3};
    mixed[9] = (AmPrimCluster){9, 12, 340, 400, 180, AM_PRIM_CONTENT, true};
    mixed[10] = (AmPrimCluster){12, 15, 340, 400, 180, AM_PRIM_CONTENT, true};
    mixed[11] = (AmPrimCluster){15, 26, 340, 400, 180, AM_PRIM_CONTENT, true};
    mixed[12] = (AmPrimCluster){26, 27, 85, 200, 85, AM_PRIM_CONTENT, true};
    print_measure(mixed, LEN(mixed), 680, 0);
    print_measure(mixed, LEN(mixed), 360, 1);
    print_measure(hard, LEN(hard), 64, 0);
    AmPrimMeasure m;
    need(!am_prim_measure_clusters(mixed, LEN(mixed), 10, 0, NULL, 0, &m), "C11 text short buffer");
    mixed[12].end = 0;
    need(!am_prim_measure_clusters(mixed, LEN(mixed), 10, 0, NULL, 0, &m), "C11 invalid cluster stream");
}

static void audit_vectors(void) {
    const AmPrimNode body[] = {
        {.id = 1, .role = AM_PRIM_HEADING, .heading_level = 1},
        {.id = 4, .flags = AM_PRIM_INTERACTIVE, .w = 703, .h = 704, .z = 1},
        {.id = 2, .role = AM_PRIM_CONTROL, .has_label = true, .w = 704, .h = 704, .z = 1},
        {.id = 3, .role = AM_PRIM_DIALOG, .flags = AM_PRIM_MODAL, .order = 1},
        {.id = 5, .flags = AM_PRIM_DISABLED | AM_PRIM_MODAL | AM_PRIM_TRAP, .z = 5}
    };
    AmPrimNode root = {.id = 0, .children = body, .child_count = LEN(body)};
    const AmPrimNode *work[16], *scratch[16];
    int64_t ids[16];
    AmPrimIssue issues[8];
    size_t n;
    need(am_prim_focus_order(&root, work, scratch, LEN(work), ids, LEN(ids), &n) && n == 3 &&
         ids[0] == 4 && ids[1] == 2 && ids[2] == 1, "C11 stable reading order and disabled pruning");
    need(am_prim_lint_a11y(&root, work, scratch, LEN(work), issues, LEN(issues), &n) && n == 4 &&
         issues[0].id == 4 && issues[0].code == AM_PRIM_MISSING_LABEL &&
         issues[1].code == AM_PRIM_SMALL_TARGET && issues[2].code == AM_PRIM_MISSING_ROLE &&
         issues[3].id == 3 && issues[3].code == AM_PRIM_MODAL_NO_TRAP, "C11 lint ordering and target boundary");
    const AmPrimNode overlays[] = {
        {.id = 0, .children = body, .child_count = LEN(body)},
        {.id = 6, .z = 1, .role = AM_PRIM_DIALOG, .flags = AM_PRIM_MODAL | AM_PRIM_TRAP,
         .children = (const AmPrimNode[]){
             {.id = 7, .flags = AM_PRIM_FOCUSABLE},
             {.id = 8, .flags = AM_PRIM_MODAL | AM_PRIM_TRAP, .role = AM_PRIM_DIALOG,
              .children = (const AmPrimNode[]){{.id = 9, .flags = AM_PRIM_FOCUSABLE}}, .child_count = 1}
         }, .child_count = 2}
    };
    root.children = overlays;
    root.child_count = LEN(overlays);
    need(am_prim_focus_order(&root, work, scratch, LEN(work), ids, LEN(ids), &n) && n == 1 && ids[0] == 9,
         "C11 nested modal trap");
    need(!am_prim_focus_order(&root, work, scratch, 1, ids, LEN(ids), &n), "C11 insufficient audit work buffer");
}

static AmMockUIKit mock;
static AMUIKitOps base_ops;
static bool labels[AM_MOCK_MAX_VIEWS];
static int roles[AM_MOCK_MAX_VIEWS];
static AmPrimNode nodes[AM_MOCK_MAX_VIEWS];
static int node_roles[AM_MOCK_MAX_VIEWS];

static size_t slot(const AmMockView *v) { return (size_t)(v - mock.views); }

static int capture_create(void *ctx, uint32_t id, AmViewKind kind) {
    int rc = base_ops.create_view(ctx, id, kind);
    if (!rc) {
        size_t i = slot(am_mock_uikit_find(&mock, id));
        labels[i] = false;
        roles[i] = 0;
    }
    return rc;
}

static int capture_str(void *ctx, uint32_t id, uint16_t pid, const uint8_t *txt, uint16_t n) {
    int rc = base_ops.set_prop_str(ctx, id, pid, txt, n);
    if (rc) return rc;
    size_t i = slot(am_mock_uikit_find(&mock, id));
    if (pid == AM_PROP_A11Y_LABEL) {
        labels[i] = false;
        for (uint16_t j = 0; j < n; ++j) if (txt[j] > 32U) labels[i] = true;
    } else if (pid == AM_PROP_A11Y_ROLE) {
        static const char *const names[] = {"", "header", "button", "textbox", "switch", "tab"};
        roles[i] = 0;
        for (size_t j = 1; j < LEN(names); ++j)
            if (n == strlen(names[j]) && !memcmp(txt, names[j], n)) roles[i] = (int)j;
    }
    return rc;
}

static int capture_unset(void *ctx, uint32_t id, uint16_t pid) {
    int rc = base_ops.unset_prop(ctx, id, pid);
    if (!rc) {
        size_t i = slot(am_mock_uikit_find(&mock, id));
        if (pid == AM_PROP_A11Y_LABEL) labels[i] = false;
        if (pid == AM_PROP_A11Y_ROLE) roles[i] = 0;
    }
    return rc;
}

/* Normalize native roles and gesture bindings without inventing names from text. */
static int role(const AmMockView *v) {
    if (roles[slot(v)]) return roles[slot(v)];
    if (v->props[AM_PROP_A11Y_TRAITS] & 1) return 1;
    if (v->kind == AM_VIEW_BUTTON) return 2;
    if (v->kind == AM_VIEW_TEXT_FIELD) return 3;
    if (v->kind == AM_VIEW_TOGGLE) return 4;
    return 0;
}

static bool actionable(const AmMockView *v) {
    return v->handlers[AM_EV_TAP] || v->handlers[AM_EV_LONG_PRESS] || v->handlers[AM_EV_DOUBLE_TAP] ||
           v->handlers[AM_EV_PINCH] || v->handlers[AM_EV_PAN] || v->handlers[AM_EV_SWIPE] ||
           v->handlers[AM_EV_TEXT_CHANGE] || v->handlers[AM_EV_TOGGLE] || v->handlers[AM_EV_NATIVE_EVENT];
}

static void build_node(uint32_t id, size_t index, size_t order, size_t *used) {
    const AmMockView *v = am_mock_uikit_find(&mock, id);
    need(v && v->child_count <= LEN(nodes) - *used, "AlienPic snapshot within mock node budget");
    int r = role(v);
    size_t children = *used;
    *used += v->child_count;
    unsigned flags = (actionable(v) ? AM_PRIM_INTERACTIVE : 0) |
                     (v->text_len || labels[slot(v)] ? AM_PRIM_FOCUSABLE : 0) |
                     ((v->props[AM_PROP_A11Y_TRAITS] & 4) || !v->props[AM_PROP_OPACITY_Q8] ? AM_PRIM_HIDDEN : 0) |
                     (!v->enabled ? AM_PRIM_DISABLED : 0);
    nodes[index] = (AmPrimNode){id, r == 1 ? 1 : 0, v->props[AM_PROP_Z_INDEX], (int64_t)order, v->w_q4, v->h_q4,
                                r == 1 ? AM_PRIM_HEADING : (r > 1 ? AM_PRIM_CONTROL : AM_PRIM_GROUP),
                                flags, labels[slot(v)], nodes + children, v->child_count};
    node_roles[index] = r;
    for (size_t i = 0; i < v->child_count; ++i) build_node(v->children[i], children + i, i, used);
}

static void dump_node(const AmPrimNode *n, FILE *out) {
    row((int64_t[]){n->id, node_roles[n - nodes], n->has_label, n->flags, n->heading_level,
                    n->z, n->w, n->h, (int64_t)n->child_count}, 9, out);
    for (size_t i = 0; i < n->child_count; ++i) dump_node(&n->children[i], out);
}

/* Mount the actual bytecode at an iPhone-size viewport, then compare C and Alien audits of its tree. */
static void alienpic(const char *app_path, const char *snapshot) {
    FILE *f = fopen(app_path, "rb");
    need(f && !fseek(f, 0, SEEK_END), "open AlienPic bytecode");
    long n = ftell(f);
    need(n > 0 && n < 4 * 1024 * 1024 && !fseek(f, 0, SEEK_SET), "AlienPic bytecode size");
    uint8_t *bc = malloc((size_t)n);
    need(bc && fread(bc, 1, (size_t)n, f) == (size_t)n && !fclose(f), "read AlienPic bytecode");
    am_mock_uikit_init(&mock);
    base_ops = am_mock_uikit_ops();
    AMUIKitOps ops = base_ops;
    ops.create_view = capture_create;
    ops.set_prop_str = capture_str;
    ops.unset_prop = capture_unset;
    AmIosHost *host = am_ios_host_create_with_config_profile(AM_PROFILE_UI_V1,
        AM_CAP_TIMER | AM_CAP_HAPTIC | AM_CAP_NATIVE, &ops, &mock, &AM_SLAB_FEED);
    need(host && am_ios_host_load_bytecode(host, bc, (size_t)n) == AM_OK, "mount AlienPic bytecode");
    need(am_ios_host_send_viewport(host, 6240, 13504, 752, 544, 32) == AM_OK, "mount AlienPic viewport");
    size_t used = 1;
    build_node(mock.root_id, 0, 0, &used);
    const AmPrimNode *work[AM_MOCK_MAX_VIEWS], *scratch[AM_MOCK_MAX_VIEWS];
    int64_t ids[AM_MOCK_MAX_VIEWS];
    AmPrimIssue issues[4 * AM_MOCK_MAX_VIEWS + 1];
    size_t focus_count, issue_count;
    need(am_prim_focus_order(nodes, work, scratch, LEN(work), ids, LEN(ids), &focus_count), "AlienPic C11 focus");
    need(am_prim_lint_a11y(nodes, work, scratch, LEN(work), issues, LEN(issues), &issue_count), "AlienPic C11 lint");
    f = fopen(snapshot, "w");
    need(f != NULL, "write AlienPic snapshot");
    dump_node(nodes, f);
    row((int64_t[]){(int64_t)focus_count}, 1, f);
    row(ids, focus_count, f);
    row((int64_t[]){(int64_t)issue_count}, 1, f);
    for (size_t i = 0; i < issue_count; ++i) row((int64_t[]){issues[i].id, issues[i].code}, 2, f);
    need(!ferror(f) && !fclose(f), "close AlienPic snapshot");
    am_ios_host_destroy(host);
    free(bc);
    printf("[PASS] AlienPic host snapshot: %zu nodes, %zu focus stops, %zu findings\n", used, focus_count, issue_count);
}

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "--parity")) {
        layout_vectors();
        gesture_vectors();
        text_vectors();
        audit_vectors();
    } else if (argc == 4 && !strcmp(argv[1], "--alienpic")) {
        alienpic(argv[2], argv[3]);
    } else {
        fputs("usage: test_touch_primitives --parity | --alienpic APP.ambc SNAPSHOT\n", stderr);
        return 2;
    }
    return 0;
}
