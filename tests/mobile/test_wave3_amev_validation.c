/*
 * tests/mobile/test_wave3_amev_validation.c -- C-side mirror of the pure
 * Alien tests/mobile/test_wave3_amev_validation.aln. Builds raw AMEV v1
 * wire frames from untyped numeric slots and drives am_amev_decode_profile
 * under both AM_PROFILE_LEGACY_V1 and AM_PROFILE_WAVE3_V1. Also exercises
 * the shared DEEP_LINK canonical route grammar (am_deep_link_route_valid).
 *
 * Zero dependencies outside ext/mobile/core. Compile with:
 *   clang -std=c11 -Wall -Wextra -Werror -O2 -Iext/mobile/core
 *     ext/mobile/core/am_codec.c
 *     tests/mobile/test_wave3_amev_validation.c -o build/t_wave3_amev
 */
#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "../../ext/mobile/core/am_runtime.h"

#ifndef AM_WAVE3_TEST_MAX_REC_CAP
#define AM_WAVE3_TEST_MAX_REC_CAP 4096U
#endif

static int g_fails = 0;

static void wr_u16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFF);
    p[1] = (uint8_t)((v >> 8) & 0xFF);
}
static void wr_u32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFF);
    p[1] = (uint8_t)((v >> 8) & 0xFF);
    p[2] = (uint8_t)((v >> 16) & 0xFF);
    p[3] = (uint8_t)((v >> 24) & 0xFF);
}
static void wr_i64(uint8_t *p, int64_t v) {
    uint64_t u = (uint64_t)v;
    for (int i = 0; i < 8; ++i) p[i] = (uint8_t)((u >> (8 * i)) & 0xFF);
}

/* Build one 44-byte AMEV v1 record header plus str_len bytes of payload.
 * Returns bytes written into buf; aborts (via assert) if buf too small. */
static size_t build_rec(uint8_t *buf, size_t cap,
                        uint8_t kind, uint32_t tid, uint32_t hid, uint32_t ts,
                        int64_t a0, uint32_t a1, int32_t a2, uint32_t a3,
                        uint32_t a4, uint32_t aux,
                        const char *txt, uint16_t slen) {
    size_t need = (size_t)AM_AMEV_REC_HDR_SIZE + (size_t)slen;
    assert(cap >= need);
    buf[0] = kind;
    buf[1] = 0;
    wr_u16(buf + 2, slen);
    wr_u32(buf + 4, tid);
    wr_u32(buf + 8, hid);
    wr_u32(buf + 12, ts);
    wr_i64(buf + 16, a0);
    wr_u32(buf + 24, a1);
    /* Store i32 arg2 via bit cast through uint32_t for strict aliasing. */
    uint32_t a2u;
    memcpy(&a2u, &a2, 4);
    wr_u32(buf + 28, a2u);
    wr_u32(buf + 32, a3);
    wr_u32(buf + 36, a4);
    wr_u32(buf + 40, aux);
    if (slen != 0) memcpy(buf + 44, txt, slen);
    return need;
}

/* Wrap a single pre-built 44+slen record in a Wave 3 AMEV v1 wire frame.
 * Buffer layout: 20-byte header followed by one record. */
static size_t build_amev(uint8_t *buf, size_t cap, uint16_t flags, uint32_t view_epoch,
                        uint32_t frame_seq, const uint8_t *rec, size_t rec_len) {
    assert(cap >= AM_AMEV_HDR_SIZE + rec_len);
    wr_u32(buf, AM_MAGIC_AMEV);
    wr_u16(buf + 4, AM_PROTO_VERSION);
    wr_u16(buf + 6, flags);
    wr_u32(buf + 8, view_epoch);
    wr_u32(buf + 12, frame_seq);
    wr_u32(buf + 16, 1U);
    if (rec_len > 0U && rec != NULL) memcpy(buf + 20, rec, rec_len);
    return AM_AMEV_HDR_SIZE + rec_len;
}

static int decode_status(uint32_t profile, const uint8_t *buf, size_t len) {
    AmEvHdr hdr;
    AmEvRec recs[4];
    int rc = am_amev_decode_profile(profile, buf, len, &hdr, recs, 4);
    return rc;
}

static void expect(const char *label, uint32_t profile, const uint8_t *buf, size_t len, int want) {
    int got = decode_status(profile, buf, len);
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: profile=%u want=%d got=%d\n", label, profile, want, got);
        g_fails += 1;
    }
}

static void expect_route(const char *label, const char *s, size_t len, bool want) {
    bool got = am_deep_link_route_valid((const uint8_t *)s, (uint32_t)len);
    if (got != want) {
        fprintf(stderr, "[FAIL] route %s: want=%s got=%s\n", label,
                want ? "true" : "false", got ? "true" : "false");
        g_fails += 1;
    }
}

/* Build helper: one record + envelope in a caller-owned scratch buffer. */
static size_t make(uint8_t *buf, size_t cap,
                   uint8_t kind, uint32_t tid, uint32_t hid, uint32_t ts,
                   int64_t a0, uint32_t a1, int32_t a2, uint32_t a3,
                   uint32_t a4, uint32_t aux, const char *txt, uint16_t slen) {
    uint8_t rec[AM_WAVE3_TEST_MAX_REC_CAP];
    size_t rlen = build_rec(rec, sizeof rec, kind, tid, hid, ts, a0, a1, a2, a3, a4, aux, txt, slen);
    return build_amev(buf, cap, 0, 7, 0, rec, rlen);
}

static void pos_cases(void) {
    uint8_t buf[256];
    expect("SWIPE ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 0, 7, 150, 0, NULL, 0), AM_OK);
    expect("REFRESH ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
    expect("INSETS ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 48, 48, 128, 0, 42, NULL, 0), AM_OK);
    expect("DEEP_LINK ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, "/foo/bar_1-baz", 14), AM_OK);
    expect("LONG_PRESS ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 3, 101, 202, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
    expect("NAV_POP ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 7, 0, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
}

static void legacy_rejects(void) {
    uint8_t buf[256];
    expect("legacy rejects SWIPE", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("legacy rejects REFRESH", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("legacy rejects INSETS", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 48, 48, 128, 0, 42, NULL, 0), AM_ERR_INVALID);
    expect("legacy rejects DEEP_LINK", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, "/x", 2), AM_ERR_INVALID);
}

static void hole_10(void) {
    uint8_t buf[128];
    size_t n = make(buf, sizeof buf, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0, NULL, 0);
    expect("legacy rejects hole 10", AM_PROFILE_LEGACY_V1, buf, n, AM_ERR_INVALID);
    expect("wave3 rejects hole 10",  AM_PROFILE_WAVE3_V1,  buf, n, AM_ERR_INVALID);
}

static void swipe_bad(void) {
    uint8_t buf[128];
    expect("SWIPE tid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 0, 202, 0, 800, 2, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE hid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 0, 0, 800, 2, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE direction=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 0, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE direction=5", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 5, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE amax<768", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 767, 2, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE dominance a<2b", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 500, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE sign mismatch (right with dx<0)", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, -800, 2, 0, 7, 150, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE elapsed=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE elapsed=501", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 0, 7, 501, 0, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE nonzero aux", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 800, 2, 0, 7, 150, 1, NULL, 0), AM_ERR_INVALID);
    expect("SWIPE threshold 768+amax>=2b passes", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 101, 202, 0, 768, 2, 384, 7, 150, 0, NULL, 0), AM_OK);
}

static void refresh_bad(void) {
    uint8_t buf[128];
    expect("REFRESH tid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 0, 77, 0, 1024, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH hid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 0, 0, 1024, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH pull<1024", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1023, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH nonzero arg1", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 1, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH nonzero arg2", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 1, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH nonzero aux", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 0, 7, 0, 1, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH nonzero arg4", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 0, 7, 1, 0, NULL, 0), AM_ERR_INVALID);
    expect("REFRESH ok threshold", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 12, 55, 77, 0, 1024, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
}

static void insets_bad(void) {
    uint8_t buf[128];
    expect("INSETS nonzero target", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 1, 0, 0, 0, 0, 0, 0, 0, 42, NULL, 0), AM_ERR_INVALID);
    expect("INSETS nonzero handler", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 1, 0, 0, 0, 0, 0, 0, 42, NULL, 0), AM_ERR_INVALID);
    expect("INSETS nonzero arg0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 1, 0, 0, 0, 0, 42, NULL, 0), AM_ERR_INVALID);
    expect("INSETS negative inset", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 0, -1, 0, 0, 42, NULL, 0), AM_ERR_INVALID);
    expect("INSETS nonzero arg4", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 0, 0, 0, 1, 42, NULL, 0), AM_ERR_INVALID);
    expect("INSETS aux=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 0, 0, 0, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("INSETS ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 48, 48, 128, 0, 42, NULL, 0), AM_OK);
}

static void deep_link_bad(void) {
    uint8_t buf[256];
    expect("DEEP_LINK nonzero tid", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 1, 0, 0, 0, 0, 0, 7, 0, 0, "/x", 2), AM_ERR_INVALID);
    expect("DEEP_LINK nonzero hid", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 1, 0, 0, 0, 0, 7, 0, 0, "/x", 2), AM_ERR_INVALID);
    expect("DEEP_LINK nonzero arg0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 1, 0, 0, 7, 0, 0, "/x", 2), AM_ERR_INVALID);
    expect("DEEP_LINK empty route", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("DEEP_LINK nonzero aux", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 1, "/x", 2), AM_ERR_INVALID);
    expect("DEEP_LINK ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, "/x", 2), AM_OK);
}

static void long_press_bad(void) {
    uint8_t buf[128];
    expect("wave3 LONG_PRESS tid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 3, 0, 202, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("wave3 LONG_PRESS hid=0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 3, 101, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("wave3 LONG_PRESS nonzero arg0", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 3, 101, 202, 0, 1, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("legacy LONG_PRESS permissive", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 3, 101, 202, 0, 1, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
}

static void nav_pop_bad(void) {
    uint8_t buf[128];
    expect("wave3 NAV_POP nonzero tid", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 7, 1, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("wave3 NAV_POP depth out of range", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 7, 0, 0, 0, 0, 9, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("legacy NAV_POP permissive nonzero target", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 7, 1, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
}

static void global_tighten(void) {
    uint8_t buf[128];
    expect("wave3 TIMER nonzero tid", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 8, 1, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("wave3 EFFECT_RESULT nonzero hid", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 9, 0, 1, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_ERR_INVALID);
    expect("legacy TIMER permissive", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 8, 1, 0, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
    expect("legacy EFFECT_RESULT permissive", AM_PROFILE_LEGACY_V1, buf,
        make(buf, sizeof buf, 9, 0, 1, 0, 0, 0, 0, 7, 0, 0, NULL, 0), AM_OK);
}

static void dl_grammar(void) {
    expect_route("bare /",             "/",             1, true);
    expect_route("/a",                 "/a",            2, true);
    expect_route("/A-Z0-9_-",          "/A-Z0-9_-",     9, true);
    expect_route("/a/b/c",             "/a/b/c",        6, true);
    expect_route("/foo_bar-baz/quux-1","/foo_bar-baz/quux-1", 19, true);
    expect_route("empty",              "",              0, false);
    expect_route("no leading /",       "foo",           3, false);
    expect_route("trailing /",         "/a/",           3, false);
    expect_route("double //",          "//a",           3, false);
    expect_route("dot",                "/a.b",          4, false);
    expect_route("space",              "/a b",          4, false);
    expect_route("percent escape",     "/a%20b",        6, false);
    expect_route("query",              "/a?q=1",        6, false);
    expect_route("fragment",           "/a#x",          4, false);
    expect_route("double-slash head",  "//",            2, false);
    /* One non-ASCII byte (0xC8). */
    const char non_ascii[2] = { '/', (char)0xC8 };
    expect_route("non-ascii", non_ascii, 2, false);
}

static void dl_length(void) {
    uint8_t buf[2200];
    static const char route48[] = "/abcdefghijklmnopqrstuvwxyz01234567-89_abcdefghij";
    expect("DEEP_LINK long route ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0, route48,
             (uint16_t)(sizeof route48 - 1)),
        AM_OK);
    expect_route("ascii 48-byte sample", route48, sizeof route48 - 1, true);

    /* 2049-byte route must fail closed (1 extra byte past cap). Pad with
     * one leading `/` and 2048 segment bytes, which is one byte over. */
    uint8_t rec[2100];
    uint8_t amev[2200];
    static char long_route[2049];
    long_route[0] = '/';
    for (size_t i = 1; i < sizeof long_route; ++i) long_route[i] = 'a';
    size_t rl = build_rec(rec, sizeof rec, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0,
                          long_route, 2049U);
    size_t fl = build_amev(amev, sizeof amev, 0, 7, 0, rec, rl);
    expect("DEEP_LINK route length 2049 rejected", AM_PROFILE_WAVE3_V1,
        amev, fl, AM_ERR_INVALID);
    expect_route("route length 2049 rejected", long_route, 2049, false);

    /* Exactly 2048 bytes is allowed. */
    static char cap_route[2048];
    cap_route[0] = '/';
    for (size_t i = 1; i < sizeof cap_route; ++i) cap_route[i] = 'a';
    size_t rl2 = build_rec(rec, sizeof rec, 14, 0, 0, 0, 0, 0, 0, 7, 0, 0,
                           cap_route, 2048U);
    size_t fl2 = build_amev(amev, sizeof amev, 0, 7, 0, rec, rl2);
    expect("DEEP_LINK route length 2048 ok", AM_PROFILE_WAVE3_V1,
        amev, fl2, AM_OK);
    expect_route("route length 2048 ok", cap_route, 2048, true);
}

static void swipe_and_ui_v1(void) {
    uint8_t buf[256];
    expect("SWIPE dir=1 left ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 1, 2, 0, -800, 1, 0, 7, 50, 0, NULL, 0), AM_OK);
    expect("SWIPE dir=3 up ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 1, 2, 0, 0, 3, -800, 7, 50, 0, NULL, 0), AM_OK);
    expect("SWIPE dir=4 down ok", AM_PROFILE_WAVE3_V1, buf,
        make(buf, sizeof buf, 11, 1, 2, 0, 0, 4, 800, 7, 50, 0, NULL, 0), AM_OK);
    expect("UI_V1 accepts SWIPE", AM_PROFILE_UI_V1, buf,
        make(buf, sizeof buf, 11, 1, 2, 0, 800, 2, 0, 7, 50, 0, NULL, 0), AM_OK);
    expect("UI_V1 accepts INSETS", AM_PROFILE_UI_V1, buf,
        make(buf, sizeof buf, 13, 0, 0, 0, 0, 32, 32, 480, 0, 1, NULL, 0), AM_OK);
    expect("UI_V1 rejects hole 10", AM_PROFILE_UI_V1, buf,
        make(buf, sizeof buf, 10, 0, 0, 0, 0, 0, 0, 0, 7, 0, NULL, 0), AM_ERR_INVALID);
    expect("UI_V1 tightens TIMER nonzero tid", AM_PROFILE_UI_V1, buf,
        make(buf, sizeof buf, 8, 1, 0, 0, 0, 0, 0, 0, 7, 0, NULL, 0), AM_ERR_INVALID);
}

/* Minimal AOT vtable for live C runtime Wave 3 §A.5.3/§A.5.4 admission tests.
 * State = i59 packed as (insets_count * 1000000 + ev_count * 1000 + route_len). */
static const uint8_t W3_SCHEMA_DESC[3] = { 0, 0, 2 }; /* SD_I59 */

static AmVal w3_mk_style(AmExecCtx *ctx, int *err) {
    AmVal s[17];
    s[0] = am_val_from_i59(-1); s[1] = am_val_from_i59(-1);
    s[2] = am_val_from_i59(0);  s[3] = am_val_from_i59(AM_Q4_COORD_MAX);
    s[4] = am_val_from_i59(0);  s[5] = am_val_from_i59(AM_Q4_COORD_MAX);
    for (int i = 6; i <= 10; ++i) s[i] = am_val_from_i59(0);
    s[11] = am_val_from_i59(0); s[12] = am_val_from_i59(1);
    s[13] = am_val_from_i59(-1); s[14] = am_val_from_i59(3);
    s[15] = am_val_from_i59(0); s[16] = am_val_from_i59(255);
    return am_rt_mk_vec(ctx, s, 17, err);
}

static int w3_aot_init(AmExecCtx *ctx, AmVal *out) {
    (void)ctx;
    *out = am_val_from_i59(0);
    return AM_OK;
}

static int w3_aot_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    int64_t s = 0;
    if (!am_val_get_i64(state, &s)) return AM_ERR_INVALID;
    int err = 0;
    uint32_t tag = am_rt_struct_tag_of(ctx, ev, &err);
    if (err != 0) return err;
    uint32_t kind = tag & 0xFFFFU;
    int64_t ic = s / 1000000;
    int64_t ec = (s / 1000) % 1000;
    int64_t rl = s % 1000;
    ec += 1;
    if (kind == AM_EV_INSETS) {
        ic += 1;
    } else if (kind == AM_EV_DEEP_LINK) {
        AmVal f7 = am_rt_struct_get(ctx, ev, 7, &err);
        if (err != 0) return err;
        const uint8_t *sp = NULL;
        uint32_t slen = 0;
        if (am_val_get_str(ctx, f7, &sp, &slen)) rl = (int64_t)slen;
    }
    AmVal ns = am_val_from_i59(ic * 1000000 + ec * 1000 + rl);
    *out = am_rt_mk_pair(ctx, ns, AM_NIL, &err);
    return err;
}

static int w3_aot_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state;
    int err = 0;
    AmVal st = w3_mk_style(ctx, &err);
    if (err != 0) return err;
    AmVal b_swipe = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_SWIPE), am_val_from_i59(11), &err);
    AmVal ba[7] = {
        am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(2),
        AM_NIL, am_rt_mk_vec(ctx, &b_swipe, 1, &err), AM_NIL, st, AM_NIL
    };
    AmVal n_box = am_rt_mk_vnode(ctx, ba, 7, &err);
    AmVal b_ref = am_rt_mk_pair(ctx, am_val_from_i59(AM_EV_REFRESH), am_val_from_i59(12), &err);
    AmVal sa[7] = {
        am_val_from_i59(AM_VIEW_SCROLL_VIEW), am_val_from_i59(3),
        AM_NIL, am_rt_mk_vec(ctx, &b_ref, 1, &err), AM_NIL, st, AM_NIL
    };
    AmVal n_sv = am_rt_mk_vnode(ctx, sa, 7, &err);
    AmVal kids[2] = { n_box, n_sv };
    AmVal ra[7] = {
        am_val_from_i59(AM_VIEW_VSTACK), am_val_from_i59(1),
        AM_NIL, AM_NIL, am_rt_mk_vec(ctx, kids, 2, &err), st, AM_NIL
    };
    *out = am_rt_mk_vnode(ctx, ra, 7, &err);
    return err;
}

static size_t build_vp_insets_pair(uint8_t *out, size_t cap, uint16_t flags,
                                   uint32_t vep, uint32_t fseq, uint32_t ts, uint32_t gen,
                                   int32_t w, int32_t h, int32_t st, int32_t sb,
                                   int32_t sl, int32_t sr, int32_t kb) {
    uint8_t recs[128];
    size_t r0 = build_rec(recs, sizeof recs, 1, 0, 0, ts, 32, w, h, st, sb, gen, NULL, 0);
    size_t r1 = build_rec(recs + r0, sizeof recs - r0, 13, 0, 0, ts, 0, sl, sr, kb, 0, gen, NULL, 0);
    if (cap < 20U + r0 + r1) return 0;
    wr_u32(out + 0, AM_MAGIC_AMEV);
    wr_u16(out + 4, AM_PROTO_VERSION);
    wr_u16(out + 6, flags);
    wr_u32(out + 8, vep);
    wr_u32(out + 12, fseq);
    wr_u32(out + 16, 2);
    memcpy(out + 20, recs, r0 + r1);
    return 20U + r0 + r1;
}

static void check_i64(const char *label, int64_t got, int64_t want) {
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: want=%lld got=%lld\n", label, (long long)want, (long long)got);
        g_fails++;
    }
}

static void runtime_w3_tests(void) {
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U;
    vt.cap_mask = 0;
    vt.schema_desc = W3_SCHEMA_DESC;
    vt.schema_desc_len = sizeof(W3_SCHEMA_DESC);
    vt.schema_hash = am_schema_hash(W3_SCHEMA_DESC, sizeof(W3_SCHEMA_DESC));
    vt.fn_init = w3_aot_init;
    vt.fn_update = w3_aot_update;
    vt.fn_view = w3_aot_view;

    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_WAVE3_V1, 0U, &AM_SLAB_COMPACT);
    if (!app) { fprintf(stderr, "[FAIL] am_app_create_with_config_profile(WAVE3)\n"); g_fails++; return; }
    check_i64("register_aot wave3", am_app_register_aot(app, &vt), AM_OK);

    AmPatchEnvelope pe;
    AmMeasureEnvelope me;
    uint8_t buf[256];

    /* Pre-first-mount fail-closed checks (§A.5.3 / §A.5.4). */
    size_t n_empty = build_amev(buf, sizeof buf, 0, 0, 0, NULL, 0);
    wr_u32(buf + 16, 0);
    check_i64("w3 pre-mount empty", am_app_step(app, buf, 20, &pe, &me), AM_ERR_INVALID);
    (void)n_empty;

    size_t n_vp = make(buf, sizeof buf, 1, 0, 0, 10, 32, 6240, 13504, 944, 544, 1, NULL, 0);
    check_i64("w3 pre-mount standalone VP", am_app_step(app, buf, n_vp, &pe, &me), AM_ERR_INVALID);

    size_t n_dl0 = make(buf, sizeof buf, 14, 0, 0, 10, 0, 0, 0, 1, 0, 0, "/photo/42", 9);
    check_i64("w3 pre-mount DEEP_LINK", am_app_step(app, buf, n_dl0, &pe, &me), AM_ERR_INVALID);

    size_t n_h10 = make(buf, sizeof buf, 10, 0, 0, 10, 0, 0, 0, 0, 0, 0, NULL, 0);
    check_i64("w3 hole 10 in am_app_step", am_app_step(app, buf, n_h10, &pe, &me), AM_ERR_INVALID);

    /* Valid [VIEWPORT, INSETS] mount, test abort rollback, then commit. */
    size_t n_pair = build_vp_insets_pair(buf, sizeof buf, 0, 0, 0, 10, 1,
                                         6240, 13504, 944, 544, 160, 240, 4800);
    check_i64("w3 mount step", am_app_step(app, buf, n_pair, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("w3 abort rollback", am_app_abort(app, pe.pending_token, AM_ABORT_VALIDATION), AM_OK);
    check_i64("w3 abort preserved has_tree=0", app->has_tree ? 1 : 0, 0);
    int64_t s_after_abort = 0;
    am_val_get_i64(app->committed_state, &s_after_abort);
    check_i64("w3 abort preserved state=0", s_after_abort, 0);

    check_i64("w3 mount step 2", am_app_step(app, buf, n_pair, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("w3 mount commit", am_app_commit(app, pe.pending_token), AM_OK);

    /* Verify committed state (1 insets dispatch), offered root rect, and env_off block. */
    int64_t s_mount = 0;
    am_val_get_i64(app->committed_state, &s_mount);
    check_i64("w3 EvInsets dispatched once", s_mount / 1000000, 1);
    const AmTreeHdr *th = am_tree_hdr(app->tree_buf[app->tree_active]);
    const AmTNode *tn = am_tree_nodes(app->tree_buf[app->tree_active]);
    check_i64("w3 main_root nonzero", th->main_root != 0U ? 1 : 0, 1);
    if (th->main_root != 0U) {
        check_i64("w3 root x", tn[th->main_root - 1U].x, 160);
        check_i64("w3 root y", tn[th->main_root - 1U].y, 944);
        check_i64("w3 root w", tn[th->main_root - 1U].w, 5840);
        check_i64("w3 root h", tn[th->main_root - 1U].h, 7760);
    }
    check_i64("w3 env_off nonzero", th->env_off != 0U ? 1 : 0, 1);
    if (th->env_off != 0U) {
        const AmWave3EnvBlock *eb = (const AmWave3EnvBlock *)(const void *)(app->tree_buf[app->tree_active] + th->env_off);
        check_i64("w3 env_off safe_left", eb->safe_left, 160);
        check_i64("w3 env_off safe_right", eb->safe_right, 240);
        check_i64("w3 env_off keyboard_bot", eb->keyboard_bot, 4800);
    }

    /* Freshness fence: same gen=1 with changed keyboard_bot -> AM_ERR_MEASURE_ENV; gen=2 -> OK. */
    uint32_t vep = app->committed_view_epoch, fseq = app->committed_frame_seq;
    size_t n_chg1 = build_vp_insets_pair(buf, sizeof buf, 0, vep, fseq, 20, 1,
                                         6240, 13504, 944, 544, 160, 240, 0);
    check_i64("w3 same-gen changed insets", am_app_step(app, buf, n_chg1, &pe, &me), AM_ERR_MEASURE_ENV);

    size_t n_gen2 = build_vp_insets_pair(buf, sizeof buf, 0, vep, fseq, 21, 2,
                                         6240, 13504, 944, 544, 160, 240, 0);
    check_i64("w3 gen=2 step", am_app_step(app, buf, n_gen2, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("w3 gen=2 commit", am_app_commit(app, pe.pending_token), AM_OK);
    vep = app->committed_view_epoch; fseq = app->committed_frame_seq;

    /* Recovery reset preserves Wave 3 env_off & horizontal/IME insets. */
    check_i64("w3 recovery reset", am_app_emit_recovery_reset(app, &pe), AM_STATUS_PATCH_PENDING);
    check_i64("w3 recovery commit", am_app_commit(app, pe.pending_token), AM_OK);
    check_i64("w3 recovery preserved safe_left", app->committed_vp.safe_left, 160);
    check_i64("w3 recovery preserved safe_right", app->committed_vp.safe_right, 240);
    vep = app->committed_view_epoch; fseq = app->committed_frame_seq;

    /* DEEP_LINK §A.5.4 admission: stale epoch & wrong code_epoch -> AM_ERR_INVALID (never recovery). */
    uint8_t rec_dl[128];
    size_t rl_dl = build_rec(rec_dl, sizeof rec_dl, 14, 0, 0, 30, 0, 0, 0, 1, 0, 0, "/photo/42", 9);
    size_t n_dl_stale = build_amev(buf, sizeof buf, 0, vep + 5U, fseq, rec_dl, rl_dl);
    check_i64("w3 DEEP_LINK stale epoch", am_app_step(app, buf, n_dl_stale, &pe, &me), AM_ERR_INVALID);

    uint8_t rec_dl_ce[128];
    size_t rl_dl_ce = build_rec(rec_dl_ce, sizeof rec_dl_ce, 14, 0, 0, 30, 0, 0, 0, 99, 0, 0, "/photo/42", 9);
    size_t n_dl_ce = build_amev(buf, sizeof buf, 0, vep, fseq, rec_dl_ce, rl_dl_ce);
    check_i64("w3 DEEP_LINK wrong code_epoch", am_app_step(app, buf, n_dl_ce, &pe, &me), AM_ERR_INVALID);

    /* Valid DEEP_LINK singleton dispatches route string "/photo/42" (len 9) in ev.f[7]. */
    size_t n_dl_ok = build_amev(buf, sizeof buf, 0, vep, fseq, rec_dl, rl_dl);
    check_i64("w3 DEEP_LINK valid step", am_app_step(app, buf, n_dl_ok, &pe, &me), AM_STATUS_PATCH_PENDING);
    check_i64("w3 DEEP_LINK commit", am_app_commit(app, pe.pending_token), AM_OK);
    int64_t s_dl = 0;
    am_val_get_i64(app->committed_state, &s_dl);
    check_i64("w3 DEEP_LINK route len=9", s_dl % 1000, 9);

    am_app_destroy(app);
}

int main(void) {
    pos_cases();
    legacy_rejects();
    hole_10();
    swipe_bad();
    refresh_bad();
    insets_bad();
    deep_link_bad();
    long_press_bad();
    nav_pop_bad();
    global_tighten();
    dl_grammar();
    dl_length();
    swipe_and_ui_v1();
    runtime_w3_tests();
    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] Wave 3 AMEV + runtime validation (C): %d failure(s)\n", g_fails);
        return 1;
    }
    printf("[PASS] Wave 3 AMEV + runtime admission parity: C\n");
    return 0;
}
