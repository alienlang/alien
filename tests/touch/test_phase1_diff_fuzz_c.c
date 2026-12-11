/* Phase 1 kernel differential test. Run from the repository root:
 *   d=$(mktemp -d) || exit 1
 *   TMPDIR="$d" clang -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined \
 *     -fno-sanitize-recover=all -O1 tests/touch/test_phase1_diff_fuzz_c.c \
 *     ext/touch/core/am_*.c -o "$d/diff-c"
 *   "$d/diff-c" generate "$d/corpus.bin"
 *   TMPDIR="$d" build/alien --strict-types --caps io,fs-ro --lib-dir lib \
 *     --file tests/touch/test_phase1_diff_fuzz.aln --bin "$d/diff-alien"
 *   "$d/diff-alien" "$d/corpus.bin" > "$d/alien_out.txt"
 *   "$d/diff-c" compare "$d/corpus.bin" "$d/alien_out.txt" \
 *     > "$d/c_out.txt" 2> "$d/comparison.txt"
 * Preflight the tools and run the compiler and both engines in a memory-capped
 * scope (e.g. systemd-run --user --scope -p MemoryMax=1G). ASan needs sparse VA.
 */
#include "../../ext/touch/core/am_runtime.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Private replay format (all integers LE i32; size/count fields nonnegative).
 * Frame: payload size, case, frame, viewport w/h/scale, sample flag/y/velocity,
 * expected status, then one main node and 0..2 screens (count, then entries
 * of screen ID/kind/title/root). Frame 0 starts a new app; errors don't commit.
 * Node: kind/key, 17 ABI style fields, kind-specific extra fields (ABI order),
 * counted scalar props, string props, bind pairs, then counted child nodes.
 * Strings are length-prefixed UTF-8, never C strings on the wire.
 */
/* Cases 520..599 replay AM_PROFILE_UI_V1 trees; every earlier case stays AM_PROFILE_LEGACY_V1. */
enum { CASES = 600, UI_CASE0 = 520, FRAME_CAP = 131072, CASE_CAP = 6 * FRAME_CAP };
typedef struct { const char *data; uint32_t len; } Text;
#define TEXT(s) ((Text){s, (uint32_t)(sizeof(s) - 1U)})
static const Text labels[] = {
    {"hi", 2},
    {"\xc3\xa9\xe6\xb0\xb4", 5}, /* é水 */
    {"a\0\xf0\x9f\x99\x82z", 7}, /* a\0🙂z */
    {"\xf0\x9f\xa6\x8a", 4}, /* 🦊 */
    {"\xf0\x9f\x91\xa8\xe2\x80\x8d\xf0\x9f\x91\xa9\xe2\x80\x8d\xf0\x9f\x91\xa7\xe2\x80\x8d\xf0\x9f\x91\xa6", 25}, /* 👨‍👩‍👧‍👦 */
    {"\xf0\x9f\x87\xaf\xf0\x9f\x87\xb5\xe6\x97\xa5\xe6\x9c\xac\0\xe3\x83\x86", 18}, /* 🇯🇵日本\0テ */
    {"\x7f\xc2\x80\xdf\xbf\xe0\xa0\x80\xed\x9f\xbf\xee\x80\x80\xef\xbf\xbf", 17}, /* UTF-8 BMP boundaries */
    {"\xf0\x90\x80\x80\xf4\x8f\xbf\xbf", 8} /* U+10000 + U+10FFFF */
};
enum { NUM_LABELS = (int)(sizeof(labels) / sizeof(labels[0])) };

typedef struct { uint8_t bytes[FRAME_CAP]; size_t len; } Writer;
typedef struct { const uint8_t *p, *end; } Reader;
typedef struct { int32_t f[AM_VN_STYLE_FIELDS]; } Style;
enum { W, H, MIN_W, MAX_W, MIN_H, MAX_H, TOP, RIGHT, BOTTOM, LEFT, GAP,
       GROW, SHRINK, BASIS, ALIGN, JUSTIFY, SELF };
typedef struct { int32_t id, value; } Scalar;
typedef struct { int32_t id; Text value; } StringProp;

static void require(bool ok, const char *message) {
    if (!ok) {
        fprintf(stderr, "[FAIL] differential harness: %s\n", message);
        exit(EXIT_FAILURE);
    }
}

static void raw(Writer *w, const void *p, size_t n) {
    require(n <= sizeof(w->bytes) - w->len, "fixture too large");
    memcpy(w->bytes + w->len, p, n);
    w->len += n;
}

static void word(Writer *w, int32_t n) {
    uint8_t bytes[4];
    am_wr_i32(bytes, n);
    raw(w, bytes, sizeof(bytes));
}

static void text(Writer *w, Text s) {
    word(w, (int32_t)s.len);
    raw(w, s.data, s.len);
}

static const uint8_t *take(Reader *r, size_t n) {
    require(n <= (size_t)(r->end - r->p), "truncated fixture");
    const uint8_t *p = r->p;
    r->p += n;
    return p;
}

static int32_t get(Reader *r) { return am_rd_i32(take(r, 4)); }

static uint32_t count(Reader *r, uint32_t max) {
    uint32_t n = (uint32_t)get(r);
    require(n <= max, "fixture count exceeds harness bound");
    return n;
}

/* Marsaglia xorshift64, fixed nonzero seed, defined unsigned wraparound. */
static uint32_t pick(uint64_t *rng, uint32_t n) {
    uint64_t x = *rng;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    *rng = x;
    return (uint32_t)(x % n);
}

static Style style(void) {
    Style s = {{[W] = -1, [H] = -1, [MAX_W] = AM_Q4_COORD_MAX,
                [MAX_H] = AM_Q4_COORD_MAX, [BASIS] = -1, [SELF] = 255}};
    return s;
}

static Style fixed(int32_t w, int32_t h) {
    Style s = style();
    s.f[W] = w;
    s.f[H] = h;
    return s;
}

/* Write one complete node header; callers then write its child subtrees. */
static void node(Writer *w, int kind, int key, Style s, const int32_t *extra,
                 const Scalar *scalars, int ns, const StringProp *strings, int nt,
                 int event, int handler, int children) {
    word(w, kind);
    word(w, key);
    for (size_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) word(w, s.f[i]);
    int ne = kind == AM_VIEW_LAZY_LIST ? 7 : kind == AM_VIEW_SCROLL_VIEW ? 2 : 0;
    for (int i = 0; i < ne; ++i) word(w, extra[i]);
    word(w, ns);
    for (int i = 0; i < ns; ++i) {
        word(w, scalars[i].id);
        word(w, scalars[i].value);
    }
    word(w, nt);
    for (int i = 0; i < nt; ++i) {
        word(w, strings[i].id);
        text(w, strings[i].value);
    }
    word(w, handler != 0);
    if (handler != 0) {
        word(w, event);
        word(w, handler);
    }
    word(w, children);
}

static void simple(Writer *w, int kind, int key, Style s, int children) {
    node(w, kind, key, s, NULL, NULL, 0, NULL, 0, 0, 0, children);
}

/* Vary sizing independently of identity, including active min/max freezes. */
static Style random_style(uint64_t *rng) {
    Style s = style();
    s.f[W] = (int32_t)pick(rng, 500) + 1;
    s.f[H] = (int32_t)pick(rng, 450) + 1;
    if (pick(rng, 3) == 0) s.f[W] = -1;
    if (pick(rng, 3) == 0) s.f[H] = -1;
    s.f[MIN_W] = (int32_t)pick(rng, 120);
    s.f[MIN_H] = (int32_t)pick(rng, 110);
    s.f[MAX_W] = 250 + (int32_t)pick(rng, 400);
    s.f[MAX_H] = 240 + (int32_t)pick(rng, 400);
    for (int i = TOP; i <= GAP; ++i) s.f[i] = (int32_t)pick(rng, 19);
    s.f[GROW] = (int32_t)pick(rng, 4);
    s.f[SHRINK] = pick(rng, 5) == 0 ? AM_FLEX_WEIGHT_MAX : (int32_t)pick(rng, 4);
    if (pick(rng, 3) == 0) s.f[BASIS] = (int32_t)pick(rng, 500);
    s.f[ALIGN] = (int32_t)pick(rng, 4);
    s.f[JUSTIFY] = (int32_t)pick(rng, 6);
    if (pick(rng, 3) == 0) s.f[SELF] = (int32_t)pick(rng, 4);
    return s;
}

static void widget(Writer *w, uint64_t *rng, int key, int kind, int frame, bool nested) {
    Style s = nested ? random_style(rng) : fixed(45 + key, 51 + key);
    int color = am_u32_to_i32(pick(rng, UINT32_MAX));
    Scalar props[] = {{AM_PROP_BG_RGBA, color}, {AM_PROP_Z_INDEX, key - 5},
                      {AM_PROP_FONT_SIZE_Q4, 162}, {AM_PROP_CHECKED, 1},
                      {AM_PROP_FIELD_ID, key + 1}};
    Scalar chosen[5];
    int np = 0;
    if (frame != 2) chosen[np++] = props[0];
    if (key != 5) chosen[np++] = props[1];
    int ev = kind == AM_VIEW_BUTTON ? AM_EV_TAP : kind == AM_VIEW_TEXT_FIELD ? AM_EV_TEXT_CHANGE :
             kind == AM_VIEW_TOGGLE ? AM_EV_TOGGLE : 0;
    bool has_text = kind == AM_VIEW_TEXT || kind == AM_VIEW_BUTTON || kind == AM_VIEW_TEXT_FIELD;
    if (has_text) chosen[np++] = props[2];
    if (kind == AM_VIEW_TOGGLE && frame % 2 == 0) chosen[np++] = props[3];
    if (kind == AM_VIEW_TEXT_FIELD) chosen[np++] = props[4];
    StringProp strings[] = {{AM_PROP_TEXT, labels[(key + frame) % NUM_LABELS]}, {AM_PROP_A11Y_LABEL, TEXT("label")}};
    node(w, kind, key, s, NULL, chosen, np, strings, has_text ? (frame == 2 ? 1 : 2) : 0,
         ev, ev != 0 && frame != 2 ? key + 100 + frame : 0, 0);
}

static void random_tree(Writer *w, uint64_t seed, int id, int frame, bool nested) {
    static const int kinds[] = {AM_VIEW_TEXT, AM_VIEW_BUTTON, AM_VIEW_TEXT_FIELD,
                               AM_VIEW_TOGGLE, AM_VIEW_SPACER, AM_VIEW_TEXT, AM_VIEW_BUTTON};
    uint64_t order_rng = seed ^ ((uint64_t)(frame + 1) << 32);
    int keys[6] = {1, 2, 3, 4, 5, frame % 2 == 0 ? 6 : 7};
    for (uint32_t i = 5; i > 0; --i) {
        uint32_t j = pick(&order_rng, i + 1);
        int tmp = keys[i];
        keys[i] = keys[j];
        keys[j] = tmp;
    }
    Style root = style();
    root.f[ALIGN] = id % 4;
    root.f[JUSTIFY] = id % 6;
    root.f[GAP] = (int32_t)pick(&seed, 20);
    root.f[TOP] = 9;
    root.f[LEFT] = 13;
    simple(w, (id / 4) % 2 ? AM_VIEW_HSTACK : AM_VIEW_VSTACK, 0, root, nested ? 7 : 6);
    for (int i = 0; i < 6; ++i) {
        int key = keys[i];
        uint64_t rng = seed ^ ((uint64_t)key << 16);
        widget(w, &rng, key, kinds[key - 1], frame, nested);
    }
    if (nested) {
        simple(w, AM_VIEW_ZSTACK, 8, random_style(&seed), 1);
        simple(w, AM_VIEW_BOX, 9, random_style(&seed), 1);
        simple(w, AM_VIEW_HSTACK, 10, random_style(&seed), 2);
        widget(w, &seed, 11, AM_VIEW_SPACER, frame, true);
        widget(w, &seed, 12, AM_VIEW_BUTTON, frame, true);
    }
}

static void lazy(Writer *w, int total, int item_h, int base, int over, int target, int seq) {
    const int32_t extra[] = {7, total, item_h, base, over, target, seq};
    node(w, AM_VIEW_LAZY_LIST, 1, style(), extra, NULL, 0, NULL, 0, 0, 0, 0);
}

static void scroll(Writer *w, int n, int child_h, int bottom, int target, int seq) {
    Style s = style();
    s.f[TOP] = 3;
    s.f[BOTTOM] = bottom;
    s.f[GAP] = 7;
    const int32_t extra[] = {target, seq};
    node(w, AM_VIEW_SCROLL_VIEW, 1, s, extra, NULL, 0, NULL, 0, 0, 0, n);
    for (int i = 0; i < n; ++i) simple(w, AM_VIEW_BOX, i + 2, fixed(64, child_h), 0);
}

static void screens(Writer *w, int frame, bool rich) {
    int n = frame == 2 ? 2 : (frame == 1 || frame == 3 || frame == 5 ? 1 : 0);
    word(w, n);
    for (int i = 0; i < n; ++i) {
        int sid = frame == 3 || i == 1 ? 92 : 91;
        word(w, sid);
        word(w, sid == 91 ? AM_PRES_NAV : (rich && (frame % 2 == 0) ? AM_PRES_ALERT : AM_PRES_SHEET));
        text(w, labels[(frame + i) % NUM_LABELS]);
        if (rich) {
            /* Nested modal content containing TEXT_FIELD + TOGGLE + UTF-8 TEXT. */
            simple(w, AM_VIEW_VSTACK, sid, style(), 3);
            const Scalar tf_props[] = {{AM_PROP_FIELD_ID, sid + 100}};
            const StringProp tf_str[] = {{AM_PROP_TEXT, labels[(frame + i + 2) % NUM_LABELS]}};
            node(w, AM_VIEW_TEXT_FIELD, sid * 10 + 1, fixed(140, 36), NULL,
                 tf_props, 1, tf_str, 1, AM_EV_TEXT_CHANGE, sid + 200, 0);
            const Scalar tg_props[] = {{AM_PROP_CHECKED, (frame + i) & 1}};
            node(w, AM_VIEW_TOGGLE, sid * 10 + 2, fixed(48, 32), NULL,
                 tg_props, 1, NULL, 0, AM_EV_TOGGLE, sid + 210, 0);
            const StringProp lbl_str[] = {{AM_PROP_TEXT, labels[(frame + i + 4) % NUM_LABELS]}};
            node(w, AM_VIEW_TEXT, sid * 10 + 3, fixed(160, 28), NULL,
                 NULL, 0, lbl_str, 1, 0, 0, 0);
        } else {
            simple(w, AM_VIEW_BOX, sid, style(), 0);
        }
    }
}

static int frames_in_case(int id) {
    if (id >= UI_CASE0) return 5;
    if (id == 7 || id == 8 || id == 9 || id == 10 || id == 11 || id == 12) return 6;
    if (id < 16 || (id >= 240 && id <= 244)) return 1;
    if (id < 240) return id % 4 == 2 ? 1 : 6;
    /* Cases 245..519: extended randomized fuzzing (4 frames each for rich coverage). */
    return id % 5 == 2 ? 2 : 4;
}

/* ------------------------------------------------------------------------- */
/* AM_PROFILE_UI_V1 cases (ALIEN-UI-DESIGN §2.1-§3.1): AM_VIEW_NATIVE leaves   */
/* with immutable NATIVE_KIND swaps, compositor and sheet props, gesture and   */
/* native-event bindings, SHEET presentation heights, and one admission error */
/* per error frame (rejected at am_rt_mk_vnode or lay_fill in C).             */
/* ------------------------------------------------------------------------- */

enum { UI_ERR_KINDS = 23 };
static const Text native_kinds[] = {TEXT("map.view"), TEXT("chart.line_v2"), TEXT("video-player")};
static const Text native_cfgs[] = {TEXT("{\"z\":3}"), TEXT("{\"t\":\"\xc3\xa9\xe6\xb0\xb4\"}"), TEXT("")};
static const int ui_bad_status[UI_ERR_KINDS] = {
    AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_UTF8,
    AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID,
    AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_OOM, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID,
    AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID, AM_ERR_INVALID};

static uint32_t case_profile(int id) {
    return id >= UI_CASE0 ? AM_PROFILE_UI_V1 : AM_PROFILE_LEGACY_V1;
}

/* Random compositor/sheet/IME props in ascending ID order, including explicit defaults. */
static int ui_scalars(uint64_t *rng, Scalar *out) {
    static const int ids[] = {AM_PROP_SCALE_Q8, AM_PROP_TRANSLATE_X_Q4, AM_PROP_TRANSLATE_Y_Q4,
                              AM_PROP_ROTATE_Q4, AM_PROP_ANIM_DURATION_MS, AM_PROP_ANIM_CURVE,
                              AM_PROP_SHEET_DETENT, AM_PROP_INPUT_TYPE, AM_PROP_RETURN_KEY,
                              AM_PROP_FOCUSED};
    int n = 0;
    for (int i = 0; i < 10; ++i) {
        if (pick(rng, 3) != 0) continue;
        int32_t v;
        switch (ids[i]) {
            case AM_PROP_SCALE_Q8: v = pick(rng, 4) == 0 ? 256 : 16 + (int32_t)pick(rng, 4081); break;
            case AM_PROP_TRANSLATE_X_Q4:
            case AM_PROP_TRANSLATE_Y_Q4:
                v = pick(rng, 5) != 0 ? (int32_t)pick(rng, 20001) - 10000
                                      : (pick(rng, 2) != 0 ? AM_Q4_COORD_MIN : AM_Q4_COORD_MAX);
                break;
            case AM_PROP_ROTATE_Q4: v = (int32_t)pick(rng, 11521) - 5760; break;
            case AM_PROP_ANIM_DURATION_MS: v = (int32_t)pick(rng, 10001); break;
            case AM_PROP_ANIM_CURVE: v = (int32_t)pick(rng, 4); break;
            case AM_PROP_SHEET_DETENT: v = (int32_t)pick(rng, 3); break;
            case AM_PROP_INPUT_TYPE:
            case AM_PROP_RETURN_KEY: v = (int32_t)pick(rng, 5); break;
            default: v = (int32_t)pick(rng, 2); break;
        }
        out[n].id = ids[i];
        out[n].value = v;
        n += 1;
    }
    return n;
}

/* AM_VIEW_NATIVE leaf: odd keys swap NATIVE_KIND every other frame; the binding toggles. */
static void ui_native(Writer *w, uint64_t *rng, int key, int frame) {
    Scalar sc[11];
    int ns = ui_scalars(rng, sc);
    int kix = (key + ((key & 1) != 0 ? frame / 2 : 0)) % 3;
    StringProp sp[] = {{AM_PROP_NATIVE_KIND, native_kinds[kix]},
                       {AM_PROP_NATIVE_CONFIG, native_cfgs[(key + frame) % 3]}};
    int handler = frame % 3 == 2 ? 0 : 500 + key + frame % 2;
    node(w, AM_VIEW_NATIVE, key, random_style(rng), NULL, sc, ns, sp, 2, AM_EV_NATIVE_EVENT, handler, 0);
}

/* Leaf box with a color, compositor props, and one UI_V1/Wave 3 gesture binding. */
static void ui_box(Writer *w, uint64_t *rng, int key, int frame) {
    static const int evs[] = {AM_EV_PINCH, AM_EV_PAN, AM_EV_DOUBLE_TAP, AM_EV_SWIPE,
                              AM_EV_REFRESH, AM_EV_TAP, AM_EV_LONG_PRESS};
    Scalar sc[12];
    int ns = 0;
    if (pick(rng, 2) == 0) {
        sc[ns].id = AM_PROP_BG_RGBA;
        sc[ns].value = am_u32_to_i32(pick(rng, UINT32_MAX));
        ns += 1;
    }
    ns += ui_scalars(rng, sc + ns);
    node(w, AM_VIEW_BOX, key, random_style(rng), NULL, sc, ns, NULL, 0, evs[(key + frame) % 7], 700 + key, 0);
}

/* Measured text node carrying compositor props. */
static void ui_text(Writer *w, uint64_t *rng, int key, int frame) {
    Scalar sc[11];
    int ns = ui_scalars(rng, sc);
    StringProp sp[] = {{AM_PROP_TEXT, labels[(key + frame) % NUM_LABELS]}};
    node(w, AM_VIEW_TEXT, key, random_style(rng), NULL, sc, ns, sp, 1, 0, 0, 0);
}

/* Emit one subtree that profile admission must reject (status in ui_bad_status). */
static void ui_bad(Writer *w, int kind) {
    static char big[8193], agg[7300], kind65[65];
    memset(big, 'c', sizeof(big));
    memset(agg, 'a', sizeof(agg));
    memset(kind65, 'k', sizeof(kind65));
    Style s = fixed(40, 20);
    StringProp nk = {AM_PROP_NATIVE_KIND, TEXT("map.view")};
    StringProp sp[2] = {nk, nk};
    Scalar sc = {AM_PROP_SCALE_Q8, 15};
    switch (kind) {
        case 0: sp[0].value = TEXT("Bad Kind"); break;
        case 3: sp[1] = (StringProp){AM_PROP_NATIVE_CONFIG, {big, sizeof(big)}}; break;
        case 4: sp[1] = (StringProp){AM_PROP_NATIVE_CONFIG, TEXT("{\"a\":\"\0\"}")}; break;
        case 5: sp[1] = (StringProp){AM_PROP_NATIVE_CONFIG, TEXT("{\"a\":\"\xc3(\"}")}; break;
        case 7: sp[0] = (StringProp){AM_PROP_NATIVE_CONFIG, TEXT("{}")}; break;
        case 9: sc = (Scalar){AM_PROP_ROTATE_Q4, -5761}; break;
        case 10: sc = (Scalar){AM_PROP_SHEET_DETENT, 3}; break;
        case 11: sc = (Scalar){AM_PROP_FOCUSED + 1, 1}; break;
        case 16: sp[0].value = (Text){kind65, sizeof(kind65)}; break;
        case 17: sc = (Scalar){AM_PROP_ANIM_CURVE, 4}; break;
        case 18: sc = (Scalar){AM_PROP_INPUT_TYPE, 5}; break;
        case 19: sc = (Scalar){AM_PROP_RETURN_KEY, 5}; break;
        case 20: sc = (Scalar){AM_PROP_FOCUSED, 2}; break;
        case 21: sc = (Scalar){AM_PROP_INPUT_TYPE, -1}; break;
        default: break;
    }
    switch (kind) {
        case 0: case 7: case 16:
            node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0);
            break;
        case 1: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0); break;
        case 2:
            sp[0] = (StringProp){AM_PROP_NATIVE_CONFIG, TEXT("{}")};
            node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0);
            break;
        case 3: case 4: case 5: node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 2, 0, 0, 0); break;
        case 6: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, AM_EV_NATIVE_EVENT, 1, 0); break;
        case 12: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, 10, 1, 0); break;
        case 13: node(w, 13, 90, s, NULL, NULL, 0, NULL, 0, 0, 0, 0); break;
        case 14:
            /* 9 x 7,300 B = 65,700 B aggregate NATIVE_CONFIG > 64 KiB (AM_SLAB_MAX) -> AM_ERR_OOM */
            node(w, AM_VIEW_VSTACK, 90, style(), NULL, NULL, 0, NULL, 0, 0, 0, 9);
            sp[1] = (StringProp){AM_PROP_NATIVE_CONFIG, {agg, sizeof(agg)}};
            for (int i = 0; i < 9; ++i) node(w, AM_VIEW_NATIVE, 900 + i, s, NULL, NULL, 0, sp, 2, 0, 0, 0);
            break;
        case 15:
            node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 1);
            simple(w, AM_VIEW_SPACER, 91, s, 0);
            break;
        case 22: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, AM_EV_LIFECYCLE, 1, 0); break;
        default: node(w, AM_VIEW_BOX, 90, s, NULL, &sc, 1, NULL, 0, 0, 0, 0); break;
    }
}

/* Main UI_V1 tree: seven reordered keyed children plus an optional rejected subtree. */
static void ui_tree(Writer *w, uint64_t seed, int id, int frame, int bad) {
    static const int roots[] = {AM_VIEW_VSTACK, AM_VIEW_HSTACK, AM_VIEW_ZSTACK, AM_VIEW_BOX};
    int keys[7] = {1, 2, 3, 4, 5, 6, frame % 2 == 0 ? 7 : 8};
    uint64_t order_rng = seed ^ ((uint64_t)(frame + 1) << 32);
    for (uint32_t i = 6; i > 0; --i) {
        uint32_t j = pick(&order_rng, i + 1);
        int tmp = keys[i];
        keys[i] = keys[j];
        keys[j] = tmp;
    }
    Style root = style();
    root.f[GAP] = (int32_t)pick(&seed, 12);
    root.f[ALIGN] = id % 4;
    root.f[JUSTIFY] = id % 6;
    Scalar rs[11];
    uint64_t rr = seed ^ UINT64_C(0x9e3779b97f4a7c15);
    int nrs = ui_scalars(&rr, rs);
    node(w, roots[id % 4], 0, root, NULL, rs, nrs, NULL, 0, 0, 0, 7 + (bad >= 0 ? 1 : 0));
    for (int i = 0; i < 7; ++i) {
        int key = keys[i];
        uint64_t rng = seed ^ ((uint64_t)key << 16) ^ (uint64_t)frame;
        switch (key % 4) {
            case 0: ui_box(w, &rng, key, frame); break;
            case 1: ui_native(w, &rng, key, frame); break;
            case 2: ui_text(w, &rng, key, frame); break;
            default:
                node(w, AM_VIEW_HSTACK, key, random_style(&rng), NULL, NULL, 0, NULL, 0, AM_EV_PAN, 800 + key, 1);
                ui_native(w, &rng, key * 10 + 1, frame);
                break;
        }
    }
    if (bad >= 0) ui_bad(w, bad);
}

/* Zero to two screens, mostly AM_PRES_SHEET (laid out at max(0, h - 864) under UI_V1). */
static void ui_screens(Writer *w, uint64_t *rng, int id, int frame) {
    int n = (id + frame) % 3;
    word(w, n);
    for (int i = 0; i < n; ++i) {
        int sid = 91 + i;
        int sel = (id + i) % 4;
        word(w, sid);
        word(w, sel == 3 ? AM_PRES_NAV : (sel == 2 ? AM_PRES_ALERT : AM_PRES_SHEET));
        text(w, labels[(frame + i) % NUM_LABELS]);
        const Scalar detent = {AM_PROP_SHEET_DETENT, (frame + i) % 3};
        node(w, AM_VIEW_VSTACK, sid, style(), NULL, &detent, 1, NULL, 0, 0, 0, 2);
        ui_native(w, rng, sid * 10 + 1, frame);
        ui_text(w, rng, sid * 10 + 2, frame);
    }
}

static void ui_fixture(Writer *w, uint64_t seed, int id, int frame) {
    uint64_t rng = seed;
    int width = 280 + (int)pick(&rng, 900);
    int height = 300 + (int)pick(&rng, 4000);
    int scale = AM_SCALE_Q4_MIN + (int)pick(&rng, AM_SCALE_Q4_MAX - AM_SCALE_Q4_MIN + 1);
    int bad = (id % 3 == 2 && frame == frames_in_case(id) - 1) ? (id / 3) % UI_ERR_KINDS : -1;
    word(w, id); word(w, frame); word(w, width); word(w, height); word(w, scale);
    word(w, 0); word(w, 0); word(w, 0); word(w, bad >= 0 ? ui_bad_status[bad] : AM_OK);
    ui_tree(w, seed, id, frame, bad);
    ui_screens(w, &rng, id, frame);
}

static void fixture(Writer *w, uint64_t seed, int id, int frame) {
    if (id >= UI_CASE0) {
        ui_fixture(w, seed, id, frame);
        return;
    }
    uint64_t rng = seed;
    int width = 280 + (int)pick(&rng, 900);
    int height = 300 + (int)pick(&rng, 850);
    int scale = AM_SCALE_Q4_MIN + (int)pick(&rng, AM_SCALE_Q4_MAX - AM_SCALE_Q4_MIN + 1);
    int y = 0, velocity = 0, status = AM_OK;
    bool sample = false;
    int item_h = 48 + (int)pick(&rng, 240);
    /* Cases 0..15 and 240..244 are fixed boundary/regression fixtures.
     * Cases 16..239 alternate flat reorder, nested trees, scroll, and lists.
     * Cases 245..519 expand randomized differential fuzzing to 520 total cases
     * with UTF-8/emoji/ZWJ/NUL labels and rich nested PRESENT_STACK modals. */
    if (id < 16 || (id >= 240 && id <= 244)) { width = 200; height = 104; scale = 16; }
    if (id == 2 || id == 3 || id == 6 || id == 240) scale = 128;
    if (id == 240) height = 63 * 65536;
    if (id == 3) status = AM_ERR_OVERFLOW;
    if (id == 5) height = 0;
    if (id == 6) { height = 63 * 65536 + 1; status = AM_ERR_VIEWPORT_ROWS; }
    if (id == 7) { height = 100 + frame; sample = frame == 2; y = 65; velocity = -513; }
    if (id == 8 && frame == 4) status = AM_ERR_DUP_KEY;
    bool is_rand_lazy = (id >= 16 && id < 240 && id % 4 == 3) || (id >= 245 && id % 5 == 3);
    if (is_rand_lazy) {
        height = 1 + (int)pick(&rng, 8) * item_h + frame;
        sample = frame == 2 || frame == 4 || (id >= 245 && frame == 1);
        y = (int)pick(&rng, 45) * item_h + 1;
        velocity = (int)pick(&rng, 8192) - 4096;
    }
    word(w, id); word(w, frame); word(w, width); word(w, height); word(w, scale);
    word(w, sample); word(w, y); word(w, velocity); word(w, status);
    switch (id) {
        case 0: simple(w, AM_VIEW_BOX, 1, style(), 0); break;
        case 1: scroll(w, 0, 0, 13, 0, 0); break;
        case 2: case 3:
            scroll(w, 1, (int)(AM_PHYS_SCROLL_MAX_PX * 256 / scale) - 3 - 13 + (id - 2), 13, 0, 0);
            break;
        case 4: lazy(w, 0, 16, 0, 0, 0, 0); break;
        case 5: lazy(w, 100, 65536, 32, 32, 0, 0); break;
        case 6: lazy(w, 100, 65536, 0, 0, 0, 0); break;
        case 7: lazy(w, 20, 64, 1, 2, 0, 0); break;
        case 8:
            simple(w, AM_VIEW_BOX, 1, style(), 2);
            simple(w, AM_VIEW_SPACER, frame % 2, fixed(10, 10), 0);
            simple(w, AM_VIEW_SPACER, frame == 4 ? 0 : 1 - frame % 2, fixed(10, 10), 0);
            break;
        case 9: {
            const Scalar field = {AM_PROP_FIELD_ID, 1};
            const StringProp value = {AM_PROP_TEXT, labels[frame % 4]};
            node(w, AM_VIEW_TEXT_FIELD, 1, style(), NULL, &field, 1, &value, 1, 0, 0, 0);
            break;
        }
        case 10: scroll(w, 2, 80, 13, 1000, frame >= 2 ? 1 : 0); break;
        case 11: lazy(w, 3, 64, 0, 0, 1000, frame >= 2 ? 1 : 0); break;
        case 12:
            simple(w, AM_VIEW_BOX, 1, style(), frame < 2 || frame >= 4);
            if (frame < 2 || frame >= 4) {
                simple(w, AM_VIEW_BOX, 2, fixed(80, 80), 1);
                simple(w, AM_VIEW_SPACER, 3, fixed(10, 10), 0);
            }
            break;
        case 13: {
            const Scalar off = {AM_PROP_CHECKED, 0};
            node(w, AM_VIEW_TOGGLE, 1, style(), NULL, &off, 1, NULL, 0, 0, 0, 0);
            break;
        }
        case 14: {
            Style s = style();
            s.f[JUSTIFY] = AM_JUSTIFY_AROUND;
            simple(w, AM_VIEW_VSTACK, 1, s, 3);
            for (int i = 0; i < 3; ++i) simple(w, AM_VIEW_BOX, i + 2, fixed(10, 11), 0);
            break;
        }
        case 15: {
            Style a = fixed(150, 10), b = fixed(120, 10);
            a.f[MAX_W] = 60; a.f[SHRINK] = 1;
            b.f[GROW] = 1;
            simple(w, AM_VIEW_HSTACK, 1, style(), 2);
            simple(w, AM_VIEW_BOX, 2, a, 0);
            simple(w, AM_VIEW_BOX, 3, b, 0);
            break;
        }
        case 240: lazy(w, 100, 65536, 32, 32, 0, 0); break;
        case 241: {
            /* Root dimensions are controlled by the viewport, not the style. */
            Style overlay = fixed(100, 50);
            overlay.f[MAX_W] = 120;
            overlay.f[ALIGN] = AM_ALIGN_END;
            simple(w, AM_VIEW_ZSTACK, 1, overlay, 1);
            simple(w, AM_VIEW_BOX, 2, fixed(40, 30), 0);
            break;
        }
        case 242: {
            Style leaf = style();
            leaf.f[LEFT] = 5;
            leaf.f[TOP] = 3;
            const StringProp label = {AM_PROP_TEXT, TEXT("a\0🙂z")};
            simple(w, AM_VIEW_BOX, 1, style(), 1);
            node(w, AM_VIEW_TEXT, 2, leaf, NULL, NULL, 0, &label, 1, 0, 0, 0);
            break;
        }
        case 243: {
            Style root = style();
            root.f[ALIGN] = AM_ALIGN_CENTER;
            simple(w, AM_VIEW_VSTACK, 1, root, 1);
            simple(w, AM_VIEW_BOX, 2, fixed(203, 20), 0);
            break;
        }
        case 244: {
            /* Deep unary chain stays valid even when identical keys repeat across levels. */
            for (unsigned i = 0; i < 32; ++i) simple(w, AM_VIEW_BOX, 1, style(), 1);
            const StringProp text = {AM_PROP_TEXT, TEXT("wrap me across lines")};
            node(w, AM_VIEW_TEXT, 1, style(), NULL, NULL, 0, &text, 1, 0, 0, 0);
            break;
        }
        default:
            if (id < 240) {
                switch (id % 4) {
                    case 0: random_tree(w, seed, id, frame, false); break;
                    case 1: random_tree(w, seed, id, frame, true); break;
                    case 2: {
                        int children = (int)pick(&rng, 5);
                        int child_h = height + (int)pick(&rng, 1000);
                        int bottom = 1 + (int)pick(&rng, 200);
                        scroll(w, children, child_h, bottom, 0, 0);
                        break;
                    }
                    default: {
                        int total = 30 + (int)pick(&rng, 75);
                        int base = (int)pick(&rng, 6);
                        int over = (int)pick(&rng, 8);
                        lazy(w, total, item_h, base, over, 4 * item_h + 1, frame >= 3 ? 1 : 0);
                        break;
                    }
                }
            } else {
                switch (id % 5) {
                    case 0: random_tree(w, seed, id, frame, false); break;
                    case 1: random_tree(w, seed, id, frame, true); break;
                    case 2: {
                        int children = (int)pick(&rng, 6);
                        int child_h = height + (int)pick(&rng, 1200);
                        int bottom = 1 + (int)pick(&rng, 250);
                        int target = (int)pick(&rng, 400);
                        scroll(w, children, child_h, bottom, target, frame >= 1 ? 1 : 0);
                        break;
                    }
                    case 3: {
                        int total = 40 + (int)pick(&rng, 200);
                        int base = (int)pick(&rng, 8);
                        int over = (int)pick(&rng, 10);
                        lazy(w, total, item_h, base, over, 5 * item_h + 3, frame >= 2 ? 1 : 0);
                        break;
                    }
                    default: {
                        /* Combined VSTACK with TEXT_FIELD + TOGGLE + UTF-8 TEXT + nested HSTACK. */
                        Style root = random_style(&rng);
                        simple(w, AM_VIEW_VSTACK, 1, root, 4);
                        const Scalar tf_p[] = {{AM_PROP_FIELD_ID, 42}, {AM_PROP_FONT_SIZE_Q4, 224}};
                        const StringProp tf_s[] = {{AM_PROP_TEXT, labels[(id + frame) % NUM_LABELS]}};
                        node(w, AM_VIEW_TEXT_FIELD, 2, fixed(220, 48), NULL,
                             tf_p, 2, tf_s, 1, AM_EV_TEXT_CHANGE, 301, 0);
                        const Scalar tg_p[] = {{AM_PROP_CHECKED, (id + frame) & 1}};
                        node(w, AM_VIEW_TOGGLE, 3, fixed(60, 36), NULL,
                             tg_p, 1, NULL, 0, AM_EV_TOGGLE, 302, 0);
                        const StringProp tx_s[] = {{AM_PROP_TEXT, labels[(id + frame + 3) % NUM_LABELS]}};
                        node(w, AM_VIEW_TEXT, 4, random_style(&rng), NULL,
                             NULL, 0, tx_s, 1, 0, 0, 0);
                        simple(w, AM_VIEW_HSTACK, 5, random_style(&rng), 2);
                        widget(w, &rng, 6, AM_VIEW_BUTTON, frame, true);
                        widget(w, &rng, 7, AM_VIEW_TEXT, frame, true);
                        break;
                    }
                }
            }
    }
    bool rich_screens = (id >= 245 && (id % 5 == 3 || id % 5 == 4));
    bool has_screens = (id >= 16 && id < 240 && id % 4 <= 1) || (id >= 245 && id % 5 != 2);
    screens(w, has_screens ? frame : 0, rich_screens);
}

static int generate(FILE *out) {
    uint64_t rng = UINT64_C(0x8a5cd789635d2dff);
    for (int id = 0; id < CASES; ++id) {
        (void)pick(&rng, 1);
        for (int frame = 0; frame < frames_in_case(id); ++frame) {
            Writer w = { .len = 4 };
            fixture(&w, rng, id, frame);
            am_wr_u32(w.bytes, (uint32_t)(w.len - 4));
            require(fwrite(w.bytes, 1, w.len, out) == w.len, "write corpus");
        }
    }
    require(fclose(out) == 0, "close corpus");
    return EXIT_SUCCESS;
}

/* Replay adapters use the production VNode helper; no layout or patch bytes
 * are synthesized here. The borrowed replay cursor is scoped to fn_view. A
 * string or VNode the core rejects (UI_V1 admission frames) records the first
 * error in view_err; the rest of the frame is consumed without constructing. */
static Reader view_input;
static int view_err;

static AmVal val(int64_t n) { return am_val_from_i59(n); }

static AmVal vec(AmExecCtx *ctx, const AmVal *elems, uint32_t n) {
    if (view_err != AM_OK) return AM_NIL;
    int err;
    AmVal v = am_rt_mk_vec(ctx, elems, n, &err);
    require(err == AM_OK, "construct replay vector");
    return v;
}

static AmVal pair(AmExecCtx *ctx, AmVal a, AmVal b) {
    if (view_err != AM_OK) return AM_NIL;
    int err;
    AmVal v = am_rt_mk_pair(ctx, a, b, &err);
    require(err == AM_OK, "construct replay pair");
    return v;
}

static AmVal read_text(AmExecCtx *ctx, Reader *r) {
    uint32_t n = count(r, AM_STR_MAX_BYTES);
    const uint8_t *bytes = take(r, n);
    if (view_err != AM_OK) return AM_NIL;
    int err;
    AmVal v = am_rt_mk_str(ctx, bytes, n, &err);
    if (err != AM_OK) view_err = err;
    return v;
}

static AmVal read_node(AmExecCtx *ctx, Reader *r, unsigned depth) {
    require(depth < AM_MAX_TREE_DEPTH, "replay tree depth");
    AmVal args[AM_VN_ARGC_MAX], values[64], children[16];
    int32_t kind = get(r);
    args[AM_VN_ARG_KIND] = val(kind);
    args[AM_VN_ARG_KEY] = val(get(r));
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) values[i] = val(get(r));
    args[AM_VN_ARG_STYLE] = vec(ctx, values, AM_VN_STYLE_FIELDS);
    uint32_t ne = kind == AM_VIEW_LAZY_LIST ? 7U : kind == AM_VIEW_SCROLL_VIEW ? 2U : 0U;
    for (uint32_t i = 0; i < ne; ++i) values[i] = val(get(r));
    args[AM_VN_ARG_EXTRA] = ne != 0 ? vec(ctx, values, ne) : AM_NIL;
    uint32_t ni = count(r, 64);
    for (uint32_t i = 0; i < ni; ++i) {
        AmVal id = val(get(r));
        values[i] = pair(ctx, id, val(get(r)));
    }
    uint32_t ns = count(r, 64 - ni);
    for (uint32_t i = ni; i < ni + ns; ++i) {
        AmVal id = val(get(r));
        values[i] = pair(ctx, id, read_text(ctx, r));
    }
    args[AM_VN_ARG_PROPS] = vec(ctx, values, ni + ns);
    uint32_t nb = count(r, 16);
    for (uint32_t i = 0; i < nb; ++i) {
        AmVal id = val(get(r));
        values[i] = pair(ctx, id, val(get(r)));
    }
    args[AM_VN_ARG_BINDS] = vec(ctx, values, nb);
    uint32_t nc = count(r, 16);
    for (uint32_t i = 0; i < nc; ++i) children[i] = read_node(ctx, r, depth + 1);
    args[AM_VN_ARG_CHILDREN] = vec(ctx, children, nc);
    if (view_err != AM_OK) return AM_NIL;
    int err;
    AmVal v = am_rt_mk_vnode(ctx, args, AM_VN_ARGC_MAX, &err);
    if (err != AM_OK) view_err = err;
    return v;
}

static int init(AmExecCtx *ctx, AmVal *out) {
    (void)ctx;
    *out = AM_NIL;
    return AM_OK;
}

static int update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    (void)ctx; (void)state; (void)ev; (void)out;
    return AM_ERR_INVALID; /* Kernel-only harness never admits app events. */
}

static int view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state;
    Reader r = view_input;
    view_err = AM_OK;
    AmVal roots[3];
    roots[0] = read_node(ctx, &r, 0);
    uint32_t n = count(&r, 2);
    for (uint32_t i = 1; i <= n; ++i) {
        AmVal screen[4];
        screen[0] = val(get(&r));
        screen[1] = val(get(&r));
        screen[2] = read_text(ctx, &r);
        screen[3] = read_node(ctx, &r, 0);
        roots[i] = vec(ctx, screen, 4);
    }
    require(r.p == r.end, "unconsumed fixture data");
    *out = vec(ctx, roots, n + 1);
    return view_err;
}

/* Both row callbacks return an empty BOX. The kernel supplies its row key/frame. */
static int row(AmExecCtx *ctx, AmVal state, int64_t list, int64_t idx, AmVal *out) {
    (void)state; (void)list; (void)idx;
    Style s = style();
    AmVal styles[AM_VN_STYLE_FIELDS];
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) styles[i] = val(s.f[i]);
    AmVal args[] = {val(AM_VIEW_BOX), val(0), AM_NIL, AM_NIL, AM_NIL,
                    vec(ctx, styles, AM_VN_STYLE_FIELDS)};
    int err;
    *out = am_rt_mk_vnode(ctx, args, (uint32_t)(sizeof(args) / sizeof(args[0])), &err);
    return err;
}

static int measure(AmApp *app, AmPatchEnvelope *patch, AmMeasureEnvelope *mq) {
    uint8_t mr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    const uint8_t *q = mq->ammq_bytes;
    require(mq->ammq_len >= AM_AMMQ_HDR_SIZE, "AMMQ header size");
    uint32_t n = am_rd_u32(q + 20);
    require(n > 0 && n <= AM_MAX_MEASURE_BATCH, "AMMQ count");
    require(am_ammr_write_header(mr, sizeof(mr), mq->round, mq->pending_token,
                                 mq->measure_env_gen, n) == AM_AMMR_HDR_SIZE, "AMMR header");
    for (size_t pos = AM_AMMQ_HDR_SIZE, i = 0; i < n; ++i) {
        require(pos + 20 <= mq->ammq_len, "AMMQ fixed record");
        int64_t font = am_rd_i32(q + pos + 8);
        uint16_t bytes = am_rd_u16(q + pos + 18);
        require(pos + 20 + bytes <= mq->ammq_len, "AMMQ text");
        int64_t cps = 0;
        for (uint16_t j = 0; j < bytes; ++j) cps += (q[pos + 20 + j] & 0xc0U) != 0x80U;
        uint8_t *p = mr + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(p, am_rd_u32(q + pos));
        int64_t cell = font / 2;
        int64_t width = cps * cell;
        int64_t height = font * 5 / 4;
        int64_t hint = am_rd_i32(q + pos + 12);
        if (cell != 0 && width > hint) {
            int64_t cols = hint < cell ? 1 : hint / cell;
            width = hint;
            height *= (cps + cols - 1) / cols;
        }
        am_wr_i32(p + 4, (int32_t)width);
        am_wr_i32(p + 8, (int32_t)height);
        pos += 20U + bytes;
        if (i + 1 == n) require(pos == mq->ammq_len, "AMMQ trailing data");
    }
    return am_app_provide_measures(app, mq->pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, patch, mq);
}

static void append_hex(char *out, const uint8_t *p, size_t n) {
    static const char hex[] = "0123456789abcdef";
    for (size_t i = 0; i < n; ++i) {
        out[2 * i] = hex[p[i] >> 4];
        out[2 * i + 1] = hex[p[i] & 15];
    }
    out[2 * n] = '\0';
}

static void log_input(const uint8_t *data, size_t len) {
    fputs("  input (length-prefixed replay frames through failing frame, hex): ", stderr);
    for (size_t j = 0; j < len; ++j) fprintf(stderr, "%02x", (unsigned)data[j]);
    fputc('\n', stderr);
}

static int compare(FILE *corpus, FILE *alien) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    const AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema,
        .schema_desc_len = sizeof(nil_schema), .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
        .fn_init = init, .fn_update = update, .fn_view = view, .fn_render_row = row};
    size_t slab_size = am_app_required_bytes(), line_cap = 2U * AM_PATCH_BUF_BYTES + 80U;
    /* Fixed allocations: one reusable app slab, two bounded lines, one bounded replay case. */
    void *slab = malloc(slab_size);
    char *a = malloc(line_cap), *c = malloc(line_cap);
    uint8_t *history = malloc(CASE_CAP);
    require(slab != NULL && a != NULL && c != NULL && history != NULL, "allocate replay buffers");
    size_t used = 0;
    unsigned total_frames = 0, equal_frames = 0, equal_cases = 0, bad_status = 0;
    for (int id = 0; id < CASES; ++id) {
        AmApp *app = am_app_init_with_config_profile(case_profile(id), 0, slab, slab_size, &AM_SLAB_MAX);
        require(app != NULL && am_app_register_aot(app, &vt) == AM_OK, "register AOT test app");
        bool equal_case = true;
        used = 0;
        for (int frame = 0; frame < frames_in_case(id); ++frame) {
            uint8_t *record = history + used;
            require(fread(record, 1, 4, corpus) == 4, "missing replay frame header");
            uint32_t size = am_rd_u32(record);
            require(size <= FRAME_CAP - 4 && fread(record + 4, 1, size, corpus) == size,
                    "missing replay frame payload");
            used += 4 + size;
            Reader r = {record + 4, record + 4 + size};
            require(get(&r) == id && get(&r) == frame, "unexpected case/frame ID");
            require(am_turn_begin(app, AM_TK_STEP) == AM_OK, "begin turn");
            app->turn.vp.w = get(&r);
            app->turn.vp.h = get(&r);
            app->turn.vp.scale = get(&r);
            app->turn.measure_env_gen = (uint32_t)frame + 1;
            bool sample = get(&r) != 0;
            int32_t y = get(&r), velocity = get(&r), expected = get(&r);
            if (sample) {
                app->staged_scroll[0] = (AmStagedScroll){.list_id = 7, .scroll_y = y,
                    .velocity = velocity, .sample_seq = (uint32_t)frame};
                app->turn.staged_scroll_count = 1;
            }
            view_input = r;
            AmPatchEnvelope patch;
            AmMeasureEnvelope mq;
            int rc = am_turn_view_and_pipeline(app, AM_NIL, false, &patch, &mq);
            for (int batch = 0; rc == AM_STATUS_MEASURE_PENDING; ++batch) {
                require(batch < 16, "unexpected measurement retry loop");
                rc = measure(app, &patch, &mq);
            }
            bool ok = rc == AM_STATUS_PATCH_PENDING;
            int status = ok ? AM_OK : rc;
            int prefix = snprintf(c, line_cap, "%d %d %d ", id, frame, status);
            require(prefix > 0 && (size_t)prefix + 2 * (ok ? patch.patch_len : 0U) + 2 <= line_cap,
                    "C output line too large");
            if (ok) append_hex(c + prefix, patch.patch_bytes, patch.patch_len);
            strcat(c, "\n");
            fputs(c, stdout);
            if (ok) require(am_app_commit(app, patch.pending_token) == AM_OK, "commit turn");
            require(fgets(a, (int)line_cap, alien) != NULL && strchr(a, '\n') != NULL,
                    "missing or truncated Alien output line");
            bool same = strcmp(a, c) == 0;
            int ai, af, as;
            require(sscanf(a, "%d %d %d", &ai, &af, &as) == 3 && ai == id && af == frame,
                    "missing or out-of-order Alien result");
            bool valid = as == expected && status == expected;
            total_frames += 1;
            equal_frames += same;
            bad_status += !valid;
            equal_case = equal_case && same;
            if (!same || !valid) {
                size_t at = 0;
                while (a[at] == c[at] && a[at] != '\0') ++at;
                fprintf(stderr, "case=%d frame=%d vp=%dx%d scale=%d sample=%d y=%d velocity=%d "
                        "expected_status=%d replay_offset=%ld first_differing_line_char=%zu\n",
                        id, frame, app->turn.vp.w, app->turn.vp.h, app->turn.vp.scale, sample, y,
                        velocity, expected, ftell(corpus) - (long)used, at);
                if (ok && as == AM_OK && at >= (size_t)prefix) {
                    fprintf(stderr, "  first differing AMBP byte: %zu (zero-based)\n",
                            (at - (size_t)prefix) / 2);
                }
                fprintf(stderr, "  Alien: %s  C11:   %s", a, c);
                log_input(history, used);
            }
        }
        equal_cases += equal_case;
        am_app_destroy(app);
    }
    require(fgetc(corpus) == EOF && !ferror(corpus), "extra corpus data or read error");
    require(fgetc(alien) == EOF && !ferror(alien), "extra Alien output or read error");
    bool pass = equal_cases == CASES && bad_status == 0;
    fprintf(stderr, "[%s] Phase 1 Kernel Differential Fuzzing: %u/%d cases byte-for-byte identical\n",
            pass ? "PASS" : "FAIL", equal_cases, CASES);
    fprintf(stderr, "%u/%u frame records identical; %u frames with unexpected status\n",
            equal_frames, total_frames, bad_status);
    free(history); free(c); free(a); free(slab);
    require(!ferror(stdout) && fflush(stdout) == 0, "C output write failed");
    return pass ? EXIT_SUCCESS : EXIT_FAILURE;
}

int main(int argc, char **argv) {
    if (argc == 3 && strcmp(argv[1], "generate") == 0) {
        FILE *out = fopen(argv[2], "wb");
        require(out != NULL, "open corpus for writing");
        return generate(out);
    }
    if (argc == 4 && strcmp(argv[1], "compare") == 0) {
        FILE *corpus = fopen(argv[2], "rb"), *alien = fopen(argv[3], "r");
        require(corpus != NULL && alien != NULL, "open comparison inputs");
        int rc = compare(corpus, alien);
        fclose(alien);
        fclose(corpus);
        return rc;
    }
    fprintf(stderr, "usage: %s generate CORPUS | compare CORPUS ALIEN_OUTPUT\n", argv[0]);
    return EXIT_FAILURE;
}
