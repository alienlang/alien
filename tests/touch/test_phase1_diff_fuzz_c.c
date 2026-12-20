/* Phase 1 kernel differential test (600 cases: 520 LEGACY_V1 + 80 UI_V1). */
#include "test_touch_bc_helper.h"

enum { CASES = 600, UI_CASE0 = 520, FRAME_CAP = 131072, CASE_CAP = 6 * FRAME_CAP, UI_ERR_KINDS = 23 };
enum { W, H, MIN_W, MAX_W, MIN_H, MAX_H, TOP, RIGHT, BOTTOM, LEFT, GAP, GROW, SHRINK, BASIS, ALIGN, JUSTIFY, SELF };
typedef struct { const char *data; uint32_t len; } Text;
typedef struct { uint8_t bytes[FRAME_CAP]; size_t len; } Writer;
typedef struct { const uint8_t *p, *end; } Reader;
typedef struct { int32_t f[AM_VN_STYLE_FIELDS]; } Style;
typedef struct { int32_t id, value; } Scalar;
typedef struct { int32_t id; Text value; } StringProp;

#define TEXT(s) ((Text){s, (uint32_t)(sizeof(s) - 1U)})
static const Text labels[] = {
    {"hi", 2}, {"\xc3\xa9\xe6\xb0\xb4", 5}, {"a\0\xf0\x9f\x99\x82z", 7}, {"\xf0\x9f\xa6\x8a", 4},
    {"\xf0\x9f\x91\xa8\xe2\x80\x8d\xf0\x9f\x91\xa9\xe2\x80\x8d\xf0\x9f\x91\xa7\xe2\x80\x8d\xf0\x9f\x91\xa6", 25},
    {"\xf0\x9f\x87\xaf\xf0\x9f\x87\xb5\xe6\x97\xa5\xe6\x9c\xac\0\xe3\x83\x86", 18},
    {"\x7f\xc2\x80\xdf\xbf\xe0\xa0\x80\xed\x9f\xbf\xee\x80\x80\xef\xbf\xbf", 17},
    {"\xf0\x90\x80\x80\xf4\x8f\xbf\xbf", 8}
};
enum { NUM_LABELS = (int)(sizeof(labels) / sizeof(labels[0])) };

static void raw(Writer *w, const void *p, size_t n) {
    REQUIRE(n <= sizeof(w->bytes) - w->len);
    memcpy(w->bytes + w->len, p, n);
    w->len += n;
}
static void word(Writer *w, int32_t n) { uint8_t b[4]; am_wr_i32(b, n); raw(w, b, 4); }
static void text(Writer *w, Text s) { word(w, (int32_t)s.len); raw(w, s.data, s.len); }
static const uint8_t *take(Reader *r, size_t n) {
    REQUIRE(n <= (size_t)(r->end - r->p));
    const uint8_t *p = r->p; r->p += n; return p;
}
static int32_t get(Reader *r) { return am_rd_i32(take(r, 4)); }
static uint32_t count(Reader *r, uint32_t max) { uint32_t n = (uint32_t)get(r); REQUIRE(n <= max); return n; }

static Style style_def(void) {
    Style s = {{[W] = -1, [H] = -1, [MAX_W] = AM_Q4_COORD_MAX, [MAX_H] = AM_Q4_COORD_MAX, [BASIS] = -1, [SELF] = 255}};
    return s;
}
static Style fixed(int32_t w, int32_t h) { Style s = style_def(); s.f[W] = w; s.f[H] = h; return s; }

static void node(Writer *w, int kind, int key, Style s, const int32_t *extra,
                 const Scalar *scalars, int ns, const StringProp *strings, int nt,
                 int event, int handler, int children) {
    word(w, kind); word(w, key);
    for (size_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) word(w, s.f[i]);
    int ne = kind == AM_VIEW_LAZY_LIST ? 7 : kind == AM_VIEW_SCROLL_VIEW ? 2 : 0;
    for (int i = 0; i < ne; ++i) word(w, extra[i]);
    word(w, ns);
    for (int i = 0; i < ns; ++i) { word(w, scalars[i].id); word(w, scalars[i].value); }
    word(w, nt);
    for (int i = 0; i < nt; ++i) { word(w, strings[i].id); text(w, strings[i].value); }
    word(w, handler != 0);
    if (handler != 0) { word(w, event); word(w, handler); }
    word(w, children);
}
static void simple(Writer *w, int kind, int key, Style s, int children) {
    node(w, kind, key, s, NULL, NULL, 0, NULL, 0, 0, 0, children);
}

static Style random_style(uint64_t *rng) {
    Style s = style_def();
    s.f[W] = (int32_t)rand_u32(rng, 500) + 1; s.f[H] = (int32_t)rand_u32(rng, 450) + 1;
    if (rand_u32(rng, 3) == 0) s.f[W] = -1;
    if (rand_u32(rng, 3) == 0) s.f[H] = -1;
    s.f[MIN_W] = (int32_t)rand_u32(rng, 120); s.f[MIN_H] = (int32_t)rand_u32(rng, 110);
    s.f[MAX_W] = 250 + (int32_t)rand_u32(rng, 400); s.f[MAX_H] = 240 + (int32_t)rand_u32(rng, 400);
    for (int i = TOP; i <= GAP; ++i) s.f[i] = (int32_t)rand_u32(rng, 19);
    s.f[GROW] = (int32_t)rand_u32(rng, 4);
    s.f[SHRINK] = rand_u32(rng, 5) == 0 ? AM_FLEX_WEIGHT_MAX : (int32_t)rand_u32(rng, 4);
    if (rand_u32(rng, 3) == 0) s.f[BASIS] = (int32_t)rand_u32(rng, 500);
    s.f[ALIGN] = (int32_t)rand_u32(rng, 4); s.f[JUSTIFY] = (int32_t)rand_u32(rng, 6);
    if (rand_u32(rng, 3) == 0) s.f[SELF] = (int32_t)rand_u32(rng, 4);
    return s;
}

static void widget(Writer *w, uint64_t *rng, int key, int kind, int frame, bool nested) {
    Style s = nested ? random_style(rng) : fixed(45 + key, 51 + key);
    int color = am_u32_to_i32(rand_u32(rng, UINT32_MAX));
    Scalar chosen[5];
    int np = 0;
    if (frame != 2) chosen[np++] = (Scalar){AM_PROP_BG_RGBA, color};
    if (key != 5) chosen[np++] = (Scalar){AM_PROP_Z_INDEX, key - 5};
    int ev = kind == AM_VIEW_BUTTON ? AM_EV_TAP : kind == AM_VIEW_TEXT_FIELD ? AM_EV_TEXT_CHANGE :
             kind == AM_VIEW_TOGGLE ? AM_EV_TOGGLE : 0;
    bool has_text = kind == AM_VIEW_TEXT || kind == AM_VIEW_BUTTON || kind == AM_VIEW_TEXT_FIELD;
    if (has_text) chosen[np++] = (Scalar){AM_PROP_FONT_SIZE_Q4, 162};
    if (kind == AM_VIEW_TOGGLE && frame % 2 == 0) chosen[np++] = (Scalar){AM_PROP_CHECKED, 1};
    if (kind == AM_VIEW_TEXT_FIELD) chosen[np++] = (Scalar){AM_PROP_FIELD_ID, key + 1};
    StringProp strings[] = {{AM_PROP_TEXT, labels[(key + frame) % NUM_LABELS]}, {AM_PROP_A11Y_LABEL, TEXT("label")}};
    node(w, kind, key, s, NULL, chosen, np, strings, has_text ? (frame == 2 ? 1 : 2) : 0,
         ev, ev != 0 && frame != 2 ? key + 100 + frame : 0, 0);
}

static void shuffle_keys(int *keys, uint32_t n, uint64_t rng) {
    for (uint32_t i = n - 1U; i > 0U; --i) {
        uint32_t j = rand_u32(&rng, i + 1U);
        int tmp = keys[i]; keys[i] = keys[j]; keys[j] = tmp;
    }
}

static void random_tree(Writer *w, uint64_t seed, int id, int frame, bool nested) {
    static const int kinds[] = {AM_VIEW_TEXT, AM_VIEW_BUTTON, AM_VIEW_TEXT_FIELD,
                                AM_VIEW_TOGGLE, AM_VIEW_SPACER, AM_VIEW_TEXT, AM_VIEW_BUTTON};
    int keys[6] = {1, 2, 3, 4, 5, frame % 2 == 0 ? 6 : 7};
    shuffle_keys(keys, 6, seed ^ ((uint64_t)(frame + 1) << 32));
    Style root = style_def();
    root.f[ALIGN] = id % 4; root.f[JUSTIFY] = id % 6;
    root.f[GAP] = (int32_t)rand_u32(&seed, 20); root.f[TOP] = 9; root.f[LEFT] = 13;
    simple(w, (id / 4) % 2 ? AM_VIEW_HSTACK : AM_VIEW_VSTACK, 0, root, nested ? 7 : 6);
    for (int i = 0; i < 6; ++i) {
        uint64_t rng = seed ^ ((uint64_t)keys[i] << 16);
        widget(w, &rng, keys[i], kinds[keys[i] - 1], frame, nested);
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
    node(w, AM_VIEW_LAZY_LIST, 1, style_def(), extra, NULL, 0, NULL, 0, 0, 0, 0);
}

static void scroll(Writer *w, int n, int child_h, int bottom, int target, int seq) {
    Style s = style_def(); s.f[TOP] = 3; s.f[BOTTOM] = bottom; s.f[GAP] = 7;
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
            simple(w, AM_VIEW_VSTACK, sid, style_def(), 3);
            const Scalar tf_p[] = {{AM_PROP_FIELD_ID, sid + 100}}, tg_p[] = {{AM_PROP_CHECKED, (frame + i) & 1}};
            const StringProp tf_s[] = {{AM_PROP_TEXT, labels[(frame + i + 2) % NUM_LABELS]}};
            const StringProp lb_s[] = {{AM_PROP_TEXT, labels[(frame + i + 4) % NUM_LABELS]}};
            node(w, AM_VIEW_TEXT_FIELD, sid * 10 + 1, fixed(140, 36), NULL, tf_p, 1, tf_s, 1, AM_EV_TEXT_CHANGE, sid + 200, 0);
            node(w, AM_VIEW_TOGGLE, sid * 10 + 2, fixed(48, 32), NULL, tg_p, 1, NULL, 0, AM_EV_TOGGLE, sid + 210, 0);
            node(w, AM_VIEW_TEXT, sid * 10 + 3, fixed(160, 28), NULL, NULL, 0, lb_s, 1, 0, 0, 0);
        } else simple(w, AM_VIEW_BOX, sid, style_def(), 0);
    }
}

static int frames_in_case(int id) {
    if (id >= UI_CASE0) return 5;
    if (id >= 7 && id <= 12) return 6;
    if (id < 16 || (id >= 240 && id <= 244)) return 1;
    if (id < 240) return id % 4 == 2 ? 1 : 6;
    return id % 5 == 2 ? 2 : 4;
}

static const Text native_kinds[] = {TEXT("map.view"), TEXT("chart.line_v2"), TEXT("video-player")};
static const Text native_cfgs[] = {TEXT("{\"z\":3}"), TEXT("{\"t\":\"\xc3\xa9\xe6\xb0\xb4\"}"), TEXT("")};

static int ui_scalars(uint64_t *rng, Scalar *out) {
    static const int ids[] = {AM_PROP_SCALE_Q8, AM_PROP_TRANSLATE_X_Q4, AM_PROP_TRANSLATE_Y_Q4, AM_PROP_ROTATE_Q4,
                              AM_PROP_ANIM_DURATION_MS, AM_PROP_ANIM_CURVE, AM_PROP_SHEET_DETENT,
                              AM_PROP_INPUT_TYPE, AM_PROP_RETURN_KEY, AM_PROP_FOCUSED};
    int n = 0;
    for (int i = 0; i < 10; ++i) {
        if (rand_u32(rng, 3) != 0) continue;
        int32_t v;
        switch (ids[i]) {
            case AM_PROP_SCALE_Q8: v = rand_u32(rng, 4) == 0 ? 256 : 16 + (int32_t)rand_u32(rng, 4081); break;
            case AM_PROP_TRANSLATE_X_Q4: case AM_PROP_TRANSLATE_Y_Q4:
                v = rand_u32(rng, 5) != 0 ? (int32_t)rand_u32(rng, 20001) - 10000
                                          : (rand_u32(rng, 2) != 0 ? AM_Q4_COORD_MIN : AM_Q4_COORD_MAX);
                break;
            case AM_PROP_ROTATE_Q4: v = (int32_t)rand_u32(rng, 11521) - 5760; break;
            case AM_PROP_ANIM_DURATION_MS: v = (int32_t)rand_u32(rng, 10001); break;
            case AM_PROP_ANIM_CURVE: v = (int32_t)rand_u32(rng, 4); break;
            case AM_PROP_SHEET_DETENT: v = (int32_t)rand_u32(rng, 3); break;
            case AM_PROP_INPUT_TYPE: case AM_PROP_RETURN_KEY: v = (int32_t)rand_u32(rng, 5); break;
            default: v = (int32_t)rand_u32(rng, 2); break;
        }
        out[n++] = (Scalar){ids[i], v};
    }
    return n;
}

static void ui_native(Writer *w, uint64_t *rng, int key, int frame) {
    Scalar sc[11];
    int ns = ui_scalars(rng, sc);
    StringProp sp[] = {{AM_PROP_NATIVE_KIND, native_kinds[(key + ((key & 1) ? frame / 2 : 0)) % 3]},
                       {AM_PROP_NATIVE_CONFIG, native_cfgs[(key + frame) % 3]}};
    node(w, AM_VIEW_NATIVE, key, random_style(rng), NULL, sc, ns, sp, 2,
         AM_EV_NATIVE_EVENT, frame % 3 == 2 ? 0 : 500 + key + frame % 2, 0);
}

static void ui_box(Writer *w, uint64_t *rng, int key, int frame) {
    static const int evs[] = {AM_EV_PINCH, AM_EV_PAN, AM_EV_DOUBLE_TAP, AM_EV_SWIPE,
                              AM_EV_REFRESH, AM_EV_TAP, AM_EV_LONG_PRESS};
    Scalar sc[12];
    int ns = 0;
    if (rand_u32(rng, 2) == 0) sc[ns++] = (Scalar){AM_PROP_BG_RGBA, am_u32_to_i32(rand_u32(rng, UINT32_MAX))};
    ns += ui_scalars(rng, sc + ns);
    node(w, AM_VIEW_BOX, key, random_style(rng), NULL, sc, ns, NULL, 0, evs[(key + frame) % 7], 700 + key, 0);
}

static void ui_text(Writer *w, uint64_t *rng, int key, int frame) {
    Scalar sc[11];
    int ns = ui_scalars(rng, sc);
    StringProp sp[] = {{AM_PROP_TEXT, labels[(key + frame) % NUM_LABELS]}};
    node(w, AM_VIEW_TEXT, key, random_style(rng), NULL, sc, ns, sp, 1, 0, 0, 0);
}

static void ui_bad(Writer *w, int kind) {
    static char big[8193], agg[7300], kind65[65];
    memset(big, 'c', sizeof(big)); memset(agg, 'a', sizeof(agg)); memset(kind65, 'k', sizeof(kind65));
    Style s = fixed(40, 20);
    StringProp nk = {AM_PROP_NATIVE_KIND, TEXT("map.view")}, sp[2] = {nk, nk};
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
        case 0: case 7: case 16: node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0); break;
        case 1: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0); break;
        case 2: sp[0] = (StringProp){AM_PROP_NATIVE_CONFIG, TEXT("{}")};
                node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 0); break;
        case 3: case 4: case 5: node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 2, 0, 0, 0); break;
        case 6: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, AM_EV_NATIVE_EVENT, 1, 0); break;
        case 12: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, 10, 1, 0); break;
        case 13: node(w, 13, 90, s, NULL, NULL, 0, NULL, 0, 0, 0, 0); break;
        case 14:
            node(w, AM_VIEW_VSTACK, 90, style_def(), NULL, NULL, 0, NULL, 0, 0, 0, 9);
            sp[1] = (StringProp){AM_PROP_NATIVE_CONFIG, {agg, sizeof(agg)}};
            for (int i = 0; i < 9; ++i) node(w, AM_VIEW_NATIVE, 900 + i, s, NULL, NULL, 0, sp, 2, 0, 0, 0);
            break;
        case 15:
            node(w, AM_VIEW_NATIVE, 90, s, NULL, NULL, 0, sp, 1, 0, 0, 1);
            simple(w, AM_VIEW_SPACER, 91, s, 0); break;
        case 22: node(w, AM_VIEW_BOX, 90, s, NULL, NULL, 0, NULL, 0, AM_EV_LIFECYCLE, 1, 0); break;
        default: node(w, AM_VIEW_BOX, 90, s, NULL, &sc, 1, NULL, 0, 0, 0, 0); break;
    }
}

static void ui_fixture(Writer *w, uint64_t seed, int id, int frame) {
    static const int roots[] = {AM_VIEW_VSTACK, AM_VIEW_HSTACK, AM_VIEW_ZSTACK, AM_VIEW_BOX};
    uint64_t rng = seed;
    int width = 280 + (int)rand_u32(&rng, 900), height = 300 + (int)rand_u32(&rng, 4000);
    int scale = AM_SCALE_Q4_MIN + (int)rand_u32(&rng, AM_SCALE_Q4_MAX - AM_SCALE_Q4_MIN + 1);
    int bad = (id % 3 == 2 && frame == frames_in_case(id) - 1) ? (id / 3) % UI_ERR_KINDS : -1;
    int st = bad < 0 ? AM_OK : (bad == 5 ? AM_ERR_UTF8 : (bad == 14 ? AM_ERR_OOM : AM_ERR_INVALID));
    word(w, id); word(w, frame); word(w, width); word(w, height); word(w, scale);
    word(w, 0); word(w, 0); word(w, 0); word(w, st);

    int keys[7] = {1, 2, 3, 4, 5, 6, frame % 2 == 0 ? 7 : 8};
    shuffle_keys(keys, 7, seed ^ ((uint64_t)(frame + 1) << 32));
    Style root = style_def();
    root.f[GAP] = (int32_t)rand_u32(&seed, 12); root.f[ALIGN] = id % 4; root.f[JUSTIFY] = id % 6;
    Scalar rs[11];
    uint64_t rr = seed ^ UINT64_C(0x9e3779b97f4a7c15);
    int nrs = ui_scalars(&rr, rs);
    node(w, roots[id % 4], 0, root, NULL, rs, nrs, NULL, 0, 0, 0, 7 + (bad >= 0 ? 1 : 0));
    for (int i = 0; i < 7; ++i) {
        int key = keys[i];
        uint64_t kr = seed ^ ((uint64_t)key << 16) ^ (uint64_t)frame;
        if (key % 4 == 0) ui_box(w, &kr, key, frame);
        else if (key % 4 == 1) ui_native(w, &kr, key, frame);
        else if (key % 4 == 2) ui_text(w, &kr, key, frame);
        else { node(w, AM_VIEW_HSTACK, key, random_style(&kr), NULL, NULL, 0, NULL, 0, AM_EV_PAN, 800 + key, 1);
               ui_native(w, &kr, key * 10 + 1, frame); }
    }
    if (bad >= 0) ui_bad(w, bad);

    int ns = (id + frame) % 3;
    word(w, ns);
    for (int i = 0; i < ns; ++i) {
        int sid = 91 + i, sel = (id + i) % 4;
        word(w, sid); word(w, sel == 3 ? AM_PRES_NAV : (sel == 2 ? AM_PRES_ALERT : AM_PRES_SHEET));
        text(w, labels[(frame + i) % NUM_LABELS]);
        const Scalar detent = {AM_PROP_SHEET_DETENT, (frame + i) % 3};
        node(w, AM_VIEW_VSTACK, sid, style_def(), NULL, &detent, 1, NULL, 0, 0, 0, 2);
        ui_native(w, &rng, sid * 10 + 1, frame);
        ui_text(w, &rng, sid * 10 + 2, frame);
    }
}

static void fixture_fixed(Writer *w, int id, int frame, int scale) {
    switch (id) {
        case 0: simple(w, AM_VIEW_BOX, 1, style_def(), 0); break;
        case 1: scroll(w, 0, 0, 13, 0, 0); break;
        case 2: case 3: scroll(w, 1, (int)(AM_PHYS_SCROLL_MAX_PX * 256 / scale) - 16 + (id - 2), 13, 0, 0); break;
        case 4: lazy(w, 0, 16, 0, 0, 0, 0); break;
        case 5: case 240: lazy(w, 100, 65536, 32, 32, 0, 0); break;
        case 6: lazy(w, 100, 65536, 0, 0, 0, 0); break;
        case 7: lazy(w, 20, 64, 1, 2, 0, 0); break;
        case 8: simple(w, AM_VIEW_BOX, 1, style_def(), 2);
                simple(w, AM_VIEW_SPACER, frame % 2, fixed(10, 10), 0);
                simple(w, AM_VIEW_SPACER, frame == 4 ? 0 : 1 - frame % 2, fixed(10, 10), 0); break;
        case 9: { const Scalar f = {AM_PROP_FIELD_ID, 1}; const StringProp v = {AM_PROP_TEXT, labels[frame % 4]};
                  node(w, AM_VIEW_TEXT_FIELD, 1, style_def(), NULL, &f, 1, &v, 1, 0, 0, 0); break; }
        case 10: scroll(w, 2, 80, 13, 1000, frame >= 2 ? 1 : 0); break;
        case 11: lazy(w, 3, 64, 0, 0, 1000, frame >= 2 ? 1 : 0); break;
        case 12: simple(w, AM_VIEW_BOX, 1, style_def(), frame < 2 || frame >= 4);
                 if (frame < 2 || frame >= 4) { simple(w, AM_VIEW_BOX, 2, fixed(80, 80), 1); simple(w, AM_VIEW_SPACER, 3, fixed(10, 10), 0); }
                 break;
        case 13: { const Scalar off = {AM_PROP_CHECKED, 0}; node(w, AM_VIEW_TOGGLE, 1, style_def(), NULL, &off, 1, NULL, 0, 0, 0, 0); break; }
        case 14: { Style s = style_def(); s.f[JUSTIFY] = AM_JUSTIFY_AROUND; simple(w, AM_VIEW_VSTACK, 1, s, 3);
                   for (int i = 0; i < 3; ++i) { simple(w, AM_VIEW_BOX, i + 2, fixed(10, 11), 0); }
                   break; }
        case 15: { Style a = fixed(150, 10), b = fixed(120, 10); a.f[MAX_W] = 60; a.f[SHRINK] = 1; b.f[GROW] = 1;
                   simple(w, AM_VIEW_HSTACK, 1, style_def(), 2); simple(w, AM_VIEW_BOX, 2, a, 0); simple(w, AM_VIEW_BOX, 3, b, 0); break; }
        case 241: { Style o = fixed(100, 50); o.f[MAX_W] = 120; o.f[ALIGN] = AM_ALIGN_END;
                    simple(w, AM_VIEW_ZSTACK, 1, o, 1); simple(w, AM_VIEW_BOX, 2, fixed(40, 30), 0); break; }
        case 242: { Style l = style_def(); l.f[LEFT] = 5; l.f[TOP] = 3;
                    const StringProp lb = {AM_PROP_TEXT, TEXT("a\0\xf0\x9f\x99\x82z")};
                    simple(w, AM_VIEW_BOX, 1, style_def(), 1); node(w, AM_VIEW_TEXT, 2, l, NULL, NULL, 0, &lb, 1, 0, 0, 0); break; }
        case 243: { Style r = style_def(); r.f[ALIGN] = AM_ALIGN_CENTER;
                    simple(w, AM_VIEW_VSTACK, 1, r, 1); simple(w, AM_VIEW_BOX, 2, fixed(203, 20), 0); break; }
        default: { for (unsigned i = 0; i < 32; ++i) simple(w, AM_VIEW_BOX, 1, style_def(), 1);
                   const StringProp t = {AM_PROP_TEXT, TEXT("wrap me across lines")};
                   node(w, AM_VIEW_TEXT, 1, style_def(), NULL, NULL, 0, &t, 1, 0, 0, 0); break; }
    }
}

static void fixture(Writer *w, uint64_t seed, int id, int frame) {
    if (id >= UI_CASE0) { ui_fixture(w, seed, id, frame); return; }
    uint64_t rng = seed;
    int width = 280 + (int)rand_u32(&rng, 900), height = 300 + (int)rand_u32(&rng, 850);
    int scale = AM_SCALE_Q4_MIN + (int)rand_u32(&rng, AM_SCALE_Q4_MAX - AM_SCALE_Q4_MIN + 1);
    int y = 0, velocity = 0, status = AM_OK, item_h = 48 + (int)rand_u32(&rng, 240);
    bool sample = false;
    if (id < 16 || (id >= 240 && id <= 244)) { width = 200; height = 104; scale = 16; }
    if (id == 2 || id == 3 || id == 6 || id == 240) scale = 128;
    if (id == 240) height = 63 * 65536;
    if (id == 3) status = AM_ERR_OVERFLOW;
    if (id == 5) height = 0;
    if (id == 6) { height = 63 * 65536 + 1; status = AM_ERR_VIEWPORT_ROWS; }
    if (id == 7) { height = 100 + frame; sample = frame == 2; y = 65; velocity = -513; }
    if (id == 8 && frame == 4) status = AM_ERR_DUP_KEY;
    if ((id >= 16 && id < 240 && id % 4 == 3) || (id >= 245 && id % 5 == 3)) {
        height = 1 + (int)rand_u32(&rng, 8) * item_h + frame;
        sample = frame == 2 || frame == 4 || (id >= 245 && frame == 1);
        y = (int)rand_u32(&rng, 45) * item_h + 1;
        velocity = (int)rand_u32(&rng, 8192) - 4096;
    }
    word(w, id); word(w, frame); word(w, width); word(w, height); word(w, scale);
    word(w, sample); word(w, y); word(w, velocity); word(w, status);
    if (id < 16 || (id >= 240 && id <= 244)) fixture_fixed(w, id, frame, scale);
    else if (id < 240) {
        int m = id % 4;
        if (m <= 1) random_tree(w, seed, id, frame, m == 1);
        else if (m == 2) {
            int ch = (int)rand_u32(&rng, 5), chh = height + (int)rand_u32(&rng, 1000), bot = 1 + (int)rand_u32(&rng, 200);
            scroll(w, ch, chh, bot, 0, 0);
        } else {
            int tot = 30 + (int)rand_u32(&rng, 75), ba = (int)rand_u32(&rng, 6), ov = (int)rand_u32(&rng, 8);
            lazy(w, tot, item_h, ba, ov, 4 * item_h + 1, frame >= 3 ? 1 : 0);
        }
    } else {
        int m = id % 5;
        if (m <= 1) random_tree(w, seed, id, frame, m == 1);
        else if (m == 2) {
            int ch = (int)rand_u32(&rng, 6), chh = height + (int)rand_u32(&rng, 1200);
            int bot = 1 + (int)rand_u32(&rng, 250), tgt = (int)rand_u32(&rng, 400);
            scroll(w, ch, chh, bot, tgt, frame >= 1 ? 1 : 0);
        } else if (m == 3) {
            int tot = 40 + (int)rand_u32(&rng, 200), ba = (int)rand_u32(&rng, 8), ov = (int)rand_u32(&rng, 10);
            lazy(w, tot, item_h, ba, ov, 5 * item_h + 3, frame >= 2 ? 1 : 0);
        } else {
            simple(w, AM_VIEW_VSTACK, 1, random_style(&rng), 4);
            const Scalar tf_p[] = {{AM_PROP_FIELD_ID, 42}, {AM_PROP_FONT_SIZE_Q4, 224}}, tg_p[] = {{AM_PROP_CHECKED, (id + frame) & 1}};
            const StringProp tf_s[] = {{AM_PROP_TEXT, labels[(id + frame) % NUM_LABELS]}};
            const StringProp tx_s[] = {{AM_PROP_TEXT, labels[(id + frame + 3) % NUM_LABELS]}};
            node(w, AM_VIEW_TEXT_FIELD, 2, fixed(220, 48), NULL, tf_p, 2, tf_s, 1, AM_EV_TEXT_CHANGE, 301, 0);
            node(w, AM_VIEW_TOGGLE, 3, fixed(60, 36), NULL, tg_p, 1, NULL, 0, AM_EV_TOGGLE, 302, 0);
            node(w, AM_VIEW_TEXT, 4, random_style(&rng), NULL, NULL, 0, tx_s, 1, 0, 0, 0);
            simple(w, AM_VIEW_HSTACK, 5, random_style(&rng), 2);
            widget(w, &rng, 6, AM_VIEW_BUTTON, frame, true);
            widget(w, &rng, 7, AM_VIEW_TEXT, frame, true);
        }
    }
    bool rich = id >= 245 && (id % 5 == 3 || id % 5 == 4);
    bool has_s = (id >= 16 && id < 240 && id % 4 <= 1) || (id >= 245 && id % 5 != 2);
    screens(w, has_s ? frame : 0, rich);
}

static int generate(FILE *out) {
    uint64_t rng = UINT64_C(0x8a5cd789635d2dff);
    for (int id = 0; id < CASES; ++id) {
        (void)rand_u32(&rng, 1);
        for (int frame = 0; frame < frames_in_case(id); ++frame) {
            Writer w = { .len = 4 };
            fixture(&w, rng, id, frame);
            am_wr_u32(w.bytes, (uint32_t)(w.len - 4));
            REQUIRE(fwrite(w.bytes, 1, w.len, out) == w.len);
        }
    }
    REQUIRE(fclose(out) == 0);
    return EXIT_SUCCESS;
}

static Reader view_input;
static int view_err;
#define val(n) am_val_from_i59(n)

static AmVal vec(AmExecCtx *ctx, const AmVal *el, uint32_t n) {
    if (view_err != AM_OK) return AM_NIL;
    int err; AmVal v = am_rt_mk_vec(ctx, el, n, &err); REQUIRE(err == AM_OK); return v;
}
static AmVal pair(AmExecCtx *ctx, AmVal a, AmVal b) {
    if (view_err != AM_OK) return AM_NIL;
    int err; AmVal v = am_rt_mk_pair(ctx, a, b, &err); REQUIRE(err == AM_OK); return v;
}
static AmVal read_text(AmExecCtx *ctx, Reader *r) {
    uint32_t n = count(r, AM_STR_MAX_BYTES);
    const uint8_t *bytes = take(r, n);
    if (view_err != AM_OK) return AM_NIL;
    int err; AmVal v = am_rt_mk_str(ctx, bytes, n, &err);
    if (err != AM_OK) view_err = err;
    return v;
}

static AmVal read_node(AmExecCtx *ctx, Reader *r, unsigned depth) {
    REQUIRE(depth < AM_MAX_TREE_DEPTH);
    AmVal args[AM_VN_ARGC_MAX], values[64], children[16];
    int32_t kind = get(r);
    args[AM_VN_ARG_KIND] = val(kind); args[AM_VN_ARG_KEY] = val(get(r));
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) values[i] = val(get(r));
    args[AM_VN_ARG_STYLE] = vec(ctx, values, AM_VN_STYLE_FIELDS);
    uint32_t ne = kind == AM_VIEW_LAZY_LIST ? 7U : kind == AM_VIEW_SCROLL_VIEW ? 2U : 0U;
    for (uint32_t i = 0; i < ne; ++i) values[i] = val(get(r));
    args[AM_VN_ARG_EXTRA] = ne ? vec(ctx, values, ne) : AM_NIL;
    uint32_t ni = count(r, 64);
    for (uint32_t i = 0; i < ni; ++i) { AmVal id = val(get(r)); values[i] = pair(ctx, id, val(get(r))); }
    uint32_t ns = count(r, 64 - ni);
    for (uint32_t i = ni; i < ni + ns; ++i) { AmVal id = val(get(r)); values[i] = pair(ctx, id, read_text(ctx, r)); }
    args[AM_VN_ARG_PROPS] = vec(ctx, values, ni + ns);
    uint32_t nb = count(r, 16);
    for (uint32_t i = 0; i < nb; ++i) { AmVal id = val(get(r)); values[i] = pair(ctx, id, val(get(r))); }
    args[AM_VN_ARG_BINDS] = vec(ctx, values, nb);
    uint32_t nc = count(r, 16);
    for (uint32_t i = 0; i < nc; ++i) children[i] = read_node(ctx, r, depth + 1);
    args[AM_VN_ARG_CHILDREN] = vec(ctx, children, nc);
    if (view_err != AM_OK) return AM_NIL;
    int err; AmVal v = am_rt_mk_vnode(ctx, args, AM_VN_ARGC_MAX, &err);
    if (err != AM_OK) view_err = err;
    return v;
}

static int view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state;
    Reader r = view_input; view_err = AM_OK;
    AmVal roots[3];
    roots[0] = read_node(ctx, &r, 0);
    uint32_t n = count(&r, 2);
    for (uint32_t i = 1; i <= n; ++i) {
        AmVal s[4]; s[0] = val(get(&r)); s[1] = val(get(&r)); s[2] = read_text(ctx, &r); s[3] = read_node(ctx, &r, 0);
        roots[i] = vec(ctx, s, 4);
    }
    REQUIRE(r.p == r.end);
    *out = vec(ctx, roots, n + 1);
    return view_err;
}

static int row(AmExecCtx *ctx, AmVal state, int64_t list, int64_t idx, AmVal *out) {
    (void)state; (void)list; (void)idx;
    Style s = style_def();
    AmVal st[AM_VN_STYLE_FIELDS];
    for (uint32_t i = 0; i < AM_VN_STYLE_FIELDS; ++i) st[i] = val(s.f[i]);
    AmVal args[] = {val(AM_VIEW_BOX), val(0), AM_NIL, AM_NIL, AM_NIL, vec(ctx, st, AM_VN_STYLE_FIELDS)};
    int err; *out = am_rt_mk_vnode(ctx, args, 6, &err); return err;
}

static int compare(FILE *corpus, FILE *alien) {
    static const uint8_t nil_schema[] = {0, 0, 0};
    const AmAotVTable vt = {.abi_version = 1, .schema_desc = nil_schema, .schema_desc_len = sizeof(nil_schema),
        .schema_hash = am_schema_hash(nil_schema, sizeof(nil_schema)),
        .fn_init = am_test_aot_init_nil, .fn_update = am_test_aot_update_invalid, .fn_view = view, .fn_render_row = row};
    size_t slab_size = am_app_required_bytes(), line_cap = 2U * AM_PATCH_BUF_BYTES + 80U;
    void *slab = malloc(slab_size);
    char *a = malloc(line_cap), *c = malloc(line_cap);
    uint8_t *history = malloc(CASE_CAP);
    REQUIRE(slab && a && c && history);
    unsigned total_frames = 0, equal_frames = 0, equal_cases = 0, bad_status = 0;
    for (int id = 0; id < CASES; ++id) {
        uint32_t prof = id >= UI_CASE0 ? AM_PROFILE_UI_V1 : AM_PROFILE_LEGACY_V1;
        AmApp *app = am_app_init_with_config_profile(prof, 0, slab, slab_size, &AM_SLAB_MAX);
        REQUIRE(app != NULL && am_app_register_aot(app, &vt) == AM_OK);
        bool equal_case = true;
        size_t used = 0;
        for (int frame = 0; frame < frames_in_case(id); ++frame) {
            uint8_t *rec = history + used;
            REQUIRE(fread(rec, 1, 4, corpus) == 4);
            uint32_t size = am_rd_u32(rec);
            REQUIRE(size <= FRAME_CAP - 4 && fread(rec + 4, 1, size, corpus) == size);
            used += 4 + size;
            Reader r = {rec + 4, rec + 4 + size};
            REQUIRE(get(&r) == id && get(&r) == frame && am_turn_begin(app, AM_TK_STEP) == AM_OK);
            app->turn.vp.w = get(&r); app->turn.vp.h = get(&r); app->turn.vp.scale = get(&r);
            app->turn.measure_env_gen = (uint32_t)frame + 1;
            bool sample = get(&r) != 0;
            int32_t y = get(&r), vel = get(&r), expected = get(&r);
            if (sample) {
                app->staged_scroll[0] = (AmStagedScroll){.list_id = 7, .scroll_y = y, .velocity = vel, .sample_seq = (uint32_t)frame};
                app->turn.staged_scroll_count = 1;
            }
            view_input = r;
            AmPatchEnvelope patch;
            int rc = am_test_run_cell_turn(app, AM_NIL, false, true, &patch);
            bool ok = rc == AM_STATUS_PATCH_PENDING;
            int status = ok ? AM_OK : rc;
            int prefix = snprintf(c, line_cap, "%d %d %d ", id, frame, status);
            REQUIRE(prefix > 0 && (size_t)prefix + 2 * (ok ? patch.patch_len : 0U) + 2 <= line_cap);
            if (ok) am_test_to_hex(c + prefix, patch.patch_bytes, patch.patch_len);
            strcat(c, "\n"); fputs(c, stdout);
            if (ok) REQUIRE(am_app_commit(app, patch.pending_token) == AM_OK);
            REQUIRE(fgets(a, (int)line_cap, alien) != NULL && strchr(a, '\n') != NULL);
            bool same = strcmp(a, c) == 0;
            int ai, af, as;
            REQUIRE(sscanf(a, "%d %d %d", &ai, &af, &as) == 3 && ai == id && af == frame);
            bool valid = as == expected && status == expected;
            total_frames++; equal_frames += same; bad_status += !valid; equal_case = equal_case && same;
            if (!same || !valid) {
                size_t at = 0; while (a[at] == c[at] && a[at] != '\0') ++at;
                fprintf(stderr, "case=%d frame=%d expected=%d offset=%ld diff_col=%zu\n  Alien: %s  C11:   %s  hex: ",
                        id, frame, expected, ftell(corpus) - (long)used, at, a, c);
                for (size_t j = 0; j < used; ++j) fprintf(stderr, "%02x", (unsigned)history[j]);
                fputc('\n', stderr);
            }
        }
        equal_cases += equal_case;
        am_app_destroy(app);
    }
    REQUIRE(fgetc(corpus) == EOF && !ferror(corpus) && fgetc(alien) == EOF && !ferror(alien));
    bool pass = equal_cases == CASES && bad_status == 0;
    fprintf(stderr, "[%s] Phase 1 Kernel Differential Fuzzing: %u/%d cases byte-for-byte identical\n%u/%u frame records identical; %u frames with unexpected status\n",
            pass ? "PASS" : "FAIL", equal_cases, CASES, equal_frames, total_frames, bad_status);
    free(history); free(c); free(a); free(slab);
    REQUIRE(!ferror(stdout) && fflush(stdout) == 0);
    return pass ? EXIT_SUCCESS : EXIT_FAILURE;
}

int main(int argc, char **argv) {
    if (argc == 3 && strcmp(argv[1], "generate") == 0) {
        FILE *out = fopen(argv[2], "wb"); REQUIRE(out != NULL); return generate(out);
    }
    if (argc == 4 && strcmp(argv[1], "compare") == 0) {
        FILE *corpus = fopen(argv[2], "rb"), *alien = fopen(argv[3], "r"); REQUIRE(corpus && alien);
        int rc = compare(corpus, alien); fclose(alien); fclose(corpus); return rc;
    }
    fprintf(stderr, "usage: %s generate CORPUS | compare CORPUS ALIEN_OUTPUT\n", argv[0]);
    return EXIT_FAILURE;
}
