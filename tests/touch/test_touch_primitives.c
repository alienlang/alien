/* Wave 11D differential vectors for live C11 host bridge primitives (sticky header &
 * gesture reducers) plus mounted AlienPic tree snapshot capture for Pure-Alien a11y audit. */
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

static void sticky_vectors(void) {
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
    need(!am_prim_sticky_header(NULL, 1, 0, &h) && !am_prim_sticky_header(sections, 1, 0, NULL),
         "NULL sticky_header must return false");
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

typedef struct SnapNode {
    int64_t id, role, has_label, flags, heading_level, z, w, h;
    const struct SnapNode *children;
    size_t child_count;
} SnapNode;

static AmMockUIKit mock;
static AMUIKitOps base_ops;
static bool labels[AM_MOCK_MAX_VIEWS];
static int roles[AM_MOCK_MAX_VIEWS];
static SnapNode nodes[AM_MOCK_MAX_VIEWS];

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

static void build_node(uint32_t id, size_t index, size_t *used) {
    const AmMockView *v = am_mock_uikit_find(&mock, id);
    need(v && v->child_count <= LEN(nodes) - *used, "AlienPic snapshot within mock node budget");
    int r = role(v);
    size_t children = *used;
    *used += v->child_count;
    int64_t flags = (actionable(v) ? 1 : 0) |
                    (v->text_len || labels[slot(v)] ? 2 : 0) |
                    ((v->props[AM_PROP_A11Y_TRAITS] & 4) || !v->props[AM_PROP_OPACITY_Q8] ? 4 : 0) |
                    (!v->enabled ? 8 : 0);
    nodes[index] = (SnapNode){id, r, labels[slot(v)] ? 1 : 0, flags, r == 1 ? 1 : 0,
                              v->props[AM_PROP_Z_INDEX], v->w_q4, v->h_q4,
                              nodes + children, v->child_count};
    for (size_t i = 0; i < v->child_count; ++i) build_node(v->children[i], children + i, used);
}

static void dump_node(const SnapNode *n, FILE *out) {
    row((int64_t[]){n->id, n->role, n->has_label, n->flags, n->heading_level,
                    n->z, n->w, n->h, (int64_t)n->child_count}, 9, out);
    for (size_t i = 0; i < n->child_count; ++i) dump_node(&n->children[i], out);
}

/* Mount the actual bytecode at an iPhone-size viewport and export the normalized tree snapshot
 * for Pure-Alien lib/touch/primitives.aln accessibility auditing. */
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
    build_node(mock.root_id, 0, &used);
    f = fopen(snapshot, "w");
    need(f != NULL, "write AlienPic snapshot");
    dump_node(nodes, f);
    need(!ferror(f) && !fclose(f), "close AlienPic snapshot");
    am_ios_host_destroy(host);
    free(bc);
    printf("[PASS] AlienPic host snapshot: %zu nodes\n", used);
}

int main(int argc, char **argv) {
    if (argc == 1 || (argc == 2 && !strcmp(argv[1], "--parity"))) {
        sticky_vectors();
        gesture_vectors();
    } else if (argc == 4 && !strcmp(argv[1], "--alienpic")) {
        alienpic(argv[2], argv[3]);
    } else {
        fputs("usage: test_touch_primitives [--parity | --alienpic APP.ambc SNAPSHOT]\n", stderr);
        return 2;
    }
    return 0;
}
