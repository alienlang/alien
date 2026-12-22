/*
 * ext/touch/core/am_codec.c -- Byte-exact little-endian wire codecs for
 * AlienTouch (touch): AMEV v1 decode/encode, AMEF v1 writer, AMMQ /
 * AMMR v1 headers, AMBP v1 writer + strict reader, AMSD schema validation,
 * bounded State conformance, and AMST v1 encode / decode.
 *
 * Every read checks remaining length before advancing, requires exact packet
 * consumption, rejects reserved flags/padding, range-checks I_MOB, and
 * validates UTF-8 strictly. Freestanding C11 (am_mem.h only).
 */
#ifdef AM_WASM_OUTLINE_HELPERS
#define AM_WASM_OUTLINE_IMPL
#endif
#include "am_runtime.h"
#ifndef __wasm__
/* Compile-time ABI pinning for structs and constants mirrored in lib/touch/am_core_leaf_s.aln. */
#define AM_O(f, o) (offsetof(AmBpOp, f) == (o))
#define AM_T(f, T) _Generic(((AmBpOp *)0)->f, T: 1, default: 0)
_Static_assert(sizeof(AmBpOp) == 136U && sizeof(const uint8_t *) == 8U &&
               AM_O(op, 0U) && AM_O(node_id, 4U) && AM_O(a, 8U) && AM_O(b, 12U) && AM_O(c, 16U) &&
               AM_O(prop_id, 20U) && AM_O(i32, 24U) && AM_O(x, 28U) && AM_O(y, 32U) && AM_O(w, 36U) &&
               AM_O(h, 40U) && AM_O(str, 48U) && AM_O(str_len, 56U) && AM_O(list_id, 60U) && AM_O(total, 64U) &&
               AM_O(first, 68U) && AM_O(end, 72U) && AM_O(scroll_gen, 76U) && AM_O(jump_seq, 80U) &&
               AM_O(item_h, 84U) && AM_O(content_h, 88U) && AM_O(origin, 96U) && AM_O(restore, 104U) &&
               AM_O(target, 112U) && AM_O(payload, 120U) && AM_O(payload_len, 128U), "AmBpOp LP64 layout drift");
_Static_assert(AM_T(op, uint8_t) && AM_T(node_id, uint32_t) && AM_T(a, uint32_t) && AM_T(b, uint32_t) &&
               AM_T(c, uint32_t) && AM_T(prop_id, uint16_t) && AM_T(i32, int32_t) && AM_T(x, int32_t) &&
               AM_T(y, int32_t) && AM_T(w, int32_t) && AM_T(h, int32_t) && AM_T(str, const uint8_t *) &&
               AM_T(str_len, uint32_t) && AM_T(list_id, uint32_t) && AM_T(total, uint32_t) &&
               AM_T(first, uint32_t) && AM_T(end, uint32_t) && AM_T(scroll_gen, uint32_t) &&
               AM_T(jump_seq, uint32_t) && AM_T(item_h, int32_t) && AM_T(content_h, int64_t) &&
               AM_T(origin, int64_t) && AM_T(restore, int64_t) && AM_T(target, int64_t) &&
               AM_T(payload, const uint8_t *) && AM_T(payload_len, uint32_t), "AmBpOp field types");
#undef AM_O
#undef AM_T
_Static_assert(AM_MAGIC_AMEV == 1447382337U && AM_MAGIC_AMEF == 1178946881U && AM_MAGIC_AMMR == 1380797761U &&
               AM_PROTO_VERSION == 1U && AM_AMEV_HDR_SIZE == 20U && AM_AMEV_REC_HDR_SIZE == 44U &&
               AM_AMEF_HDR_SIZE == 16U && AM_AMMR_HDR_SIZE == 24U && AM_MAX_EFFECTS_LIVE == 256U &&
               AM_EFFECT_BUF_BYTES == 262144U && AM_PATCH_BUF_BYTES == 4194304U && AM_MAX_CHILDREN == 65536U &&
               AM_Q4_COORD_MIN == -536870912 && AM_Q4_COORD_MAX == 536870911 &&
               AM_PRES_NAV == 1 && AM_PRES_ALERT == 3 && AM_MAX_PRESENT_DEPTH == 8U &&
               AM_MAX_LAZY_TOTAL == 16777216U && AM_MAX_LAZY_ROWS == 256U &&
               AM_LAZY_ITEM_H_MIN == 16 && AM_LAZY_ITEM_H_MAX == 65536 && AM_ROLLOVER_LIMIT == 4294967040U &&
               AM_PROFILE_LEGACY_V1 == 0 && AM_PROFILE_WAVE3_V1 == 1 && AM_PROFILE_UI_V1 == 2 &&
               AM_BP_CREATE == 1 && AM_BP_SET_ROOT == 2 && AM_BP_PRESENT_STACK == 3 &&
               AM_BP_REMOVE_CHILD == 4 && AM_BP_DESTROY == 5 && AM_BP_MOVE_CHILD == 6 &&
               AM_BP_INSERT_CHILD == 7 && AM_BP_SET_PROP_I32 == 8 && AM_BP_SET_PROP_STR == 9 &&
               AM_BP_UNSET_PROP == 10 && AM_BP_BIND_EVENT == 11 && AM_BP_SET_FRAME == 12 &&
               AM_BP_LIST_WINDOW == 13 && AM_BP_SCROLL_TO == 14 && AM_BP_SCROLL_RESTORE == 15 &&
               AM_ERR_INVALID == -1 && AM_ERR_UTF8 == -24 &&
               AM_VIEW_KIND_COUNT == 12 && AM_VIEW_KIND_COUNT_UI == 13 &&
               AM_PROP_SCROLL_CONTENT_H == 17 && AM_PROP_A11Y_TRAITS == 22 && AM_PROP_FOCUSED == 32 &&
               AM_PROP_TEXT == 100 && AM_PROP_TEST_ID == 105 && AM_PROP_IMAGE_PLACEHOLDER == 107 &&
               AM_PROP_NATIVE_CONFIG == 109 && AM_EV_VIEWPORT == 1 && AM_EV_EFFECT_RESULT == 9 &&
               AM_EV_SWIPE == 11 && AM_EV_DEEP_LINK == 14 && AM_EV_LIFECYCLE == 19,
               "am_core_leaf_s codec constants");
#endif

/* ========================================================================= */
/* AMEV v1                                                                   */
/* ========================================================================= */

static bool amev_kind_has_str(uint8_t kind) {
    return kind == AM_EV_TEXT_CHANGE || kind == AM_EV_EFFECT_RESULT ||
           kind == AM_EV_DEEP_LINK || kind == AM_EV_NATIVE_EVENT;
}

/* Wave 3 per-kind field thresholds (docs/TOUCH-WAVE3.md sec. A.4). Kept
 * file-local so the admission rule can only move through the single
 * am_amev_decode_profile authority in this file. */
#define AM_WAVE3_SWIPE_MIN_Q4      768       /* 48 pt @ q4 */
#define AM_WAVE3_SWIPE_MAX_ELAPSED 500U      /* milliseconds */
#define AM_WAVE3_REFRESH_MIN_Q4    1024      /* 64 pt @ q4 */
#define AM_WAVE3_DEEP_LINK_MAX     2048U     /* bytes of route path */

static inline bool am_q4_in_range(int64_t v) { return v >= AM_Q4_COORD_MIN && v <= AM_Q4_COORD_MAX; }
static inline bool am_q4_nonneg(int32_t v) { return v >= 0 && v <= AM_Q4_COORD_MAX; }
static inline bool am_ev_bound(const AmEvRec *r) { return r->target_node_id != 0U && r->handler_id != 0U; }
static inline bool am_ev_global(const AmEvRec *r) { return r->target_node_id == 0U && r->handler_id == 0U; }

static bool am_route_segment_byte(uint8_t ch) {
    return (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
           (ch >= '0' && ch <= '9') || ch == '_' || ch == '-';
}

/* Validate a Wave 3 DEEP_LINK canonical route path (sec. A.5.4). */
bool am_deep_link_route_valid(const uint8_t *s, uint32_t len) {
    if (s == NULL || len == 0U || len > AM_WAVE3_DEEP_LINK_MAX || s[0] != (uint8_t)'/') return false;
    if (len == 1U) return true;
    uint32_t seg_start = 1U;
    for (uint32_t i = 1U; i < len; ++i) {
        if (s[i] == (uint8_t)'/') {
            if (i == seg_start) return false;
            seg_start = i + 1U;
        } else if (!am_route_segment_byte(s[i])) {
            return false;
        }
    }
    return seg_start != len;
}

bool am_ascii_id_valid(const uint8_t *s, uint32_t len, uint32_t max_len) {
    if (s == NULL || len == 0U || len > max_len) return false;
    for (uint32_t i = 0; i < len; ++i) {
        uint8_t c = s[i];
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-'))
            return false;
    }
    return true;
}

bool am_bytes_have_nul(const uint8_t *s, uint32_t len) {
    if (s == NULL) return false;
    for (uint32_t i = 0; i < len; ++i) if (s[i] == 0U) return true;
    return false;
}

int am_eff_native_validate_payload(const uint8_t *s, uint32_t len) {
    if (s == NULL || len == 0U) return AM_ERR_INVALID;
    uint32_t lf = len;
    for (uint32_t i = 0; i < len; ++i) { if (s[i] == 0x0AU) { lf = i; break; } }
    if (lf == len || !am_ascii_id_valid(s, lf, AM_NATIVE_EFF_SVC_MAX)) return AM_ERR_INVALID;
    uint32_t blen = len - lf - 1U;
    const uint8_t *body = s + lf + 1U;
    if (blen > AM_NATIVE_EFF_BODY_MAX || am_bytes_have_nul(body, blen)) return AM_ERR_INVALID;
    return am_utf8_valid(body, blen) ? AM_OK : AM_ERR_UTF8;
}

static int amev_validate_rec(uint32_t profile, const AmEvRec *r) {
    if (!am_profile_event_admitted(profile, (uint32_t)r->kind) || !am_i_mob_in_range(r->arg0))
        return AM_ERR_INVALID;
    if (r->str_len != 0U && !amev_kind_has_str(r->kind)) return AM_ERR_INVALID;
    if (!am_utf8_valid(r->str, r->str_len)) return AM_ERR_UTF8;
    if (r->kind != AM_EV_SCROLL && r->kind != AM_EV_VIEWPORT && r->kind != AM_EV_INSETS &&
        r->aux_seq != 0U) return AM_ERR_INVALID;
    switch (r->kind) {
        case AM_EV_VIEWPORT:
            return (am_ev_global(r) && r->arg0 >= AM_SCALE_Q4_MIN && r->arg0 <= AM_SCALE_Q4_MAX &&
                    am_q4_nonneg(r->arg1) && am_q4_nonneg(r->arg2) &&
                    am_q4_nonneg(r->arg3) && am_q4_nonneg(r->arg4) &&
                    r->aux_seq >= 1U && r->aux_seq < AM_ROLLOVER_LIMIT) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_SCROLL:
            return (r->arg0 >= 0 && r->arg0 <= (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX &&
                    r->arg1 >= 0 && am_q4_in_range(r->arg2)) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_TOGGLE:
            return (r->arg1 == 0 || r->arg1 == 1) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_PINCH:
            return (am_ev_bound(r) && r->arg0 >= 16 && r->arg0 <= 4096 &&
                    am_q4_in_range(r->arg1) && am_q4_in_range(r->arg2) &&
                    r->arg4_u <= (uint32_t)AM_GEST_PHASE_CANCEL) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_PAN:
            return (am_ev_bound(r) && am_q4_in_range(r->arg0) && am_q4_in_range(r->arg2) &&
                    r->arg4_u <= (uint32_t)AM_GEST_PHASE_CANCEL) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_DOUBLE_TAP:
            return (am_ev_bound(r) && am_q4_in_range(r->arg0) && am_q4_in_range(r->arg2) &&
                    r->arg1_u == 0U && r->arg4_u == 0U) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_NATIVE_EVENT:
            return (am_ev_bound(r) && r->arg0 >= INT64_C(-2147483648) && r->arg0 <= INT64_C(2147483647) &&
                    r->arg4_u == 0U && r->str_len <= AM_NATIVE_EVENT_STR_MAX &&
                    !am_bytes_have_nul(r->str, r->str_len)) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_LIFECYCLE:
            return (am_ev_global(r) && r->arg0 >= AM_LIFECYCLE_FOREGROUND &&
                    r->arg0 <= AM_LIFECYCLE_THEME_DARK &&
                    r->arg1_u == 0U && r->arg2 == 0 && r->arg4_u == 0U && r->str_len == 0U)
                ? AM_OK : AM_ERR_INVALID;
        case AM_EV_LONG_PRESS:
            if (profile != AM_PROFILE_LEGACY_V1 &&
                (!am_ev_bound(r) || r->arg0 != 0 || r->arg1_u != 0U || r->arg2 != 0 ||
                 r->arg4_u != 0U || r->str_len != 0U)) return AM_ERR_INVALID;
            return AM_OK;
        case AM_EV_NAV_POP:
            if (profile != AM_PROFILE_LEGACY_V1 &&
                (!am_ev_global(r) || r->arg0 != 0 || r->arg2 != 0 || r->arg4_u != 0U ||
                 r->str_len != 0U || r->arg1 < 0 || r->arg1 >= (int32_t)AM_MAX_PRESENT_DEPTH))
                return AM_ERR_INVALID;
            return AM_OK;
        case AM_EV_TIMER:
        case AM_EV_EFFECT_RESULT:
            return (profile == AM_PROFILE_LEGACY_V1 || am_ev_global(r)) ? AM_OK : AM_ERR_INVALID;
        case AM_EV_SWIPE: {
            if (!am_ev_bound(r) || r->arg1 < 1 || r->arg1 > 4 ||
                !am_q4_in_range(r->arg0) || !am_q4_in_range(r->arg2) ||
                r->arg4_u < 1U || r->arg4_u > AM_WAVE3_SWIPE_MAX_ELAPSED || r->str_len != 0U)
                return AM_ERR_INVALID;
            int64_t adx = r->arg0 < 0 ? -r->arg0 : r->arg0;
            int64_t ady = (int64_t)r->arg2 < 0 ? -(int64_t)r->arg2 : (int64_t)r->arg2;
            int64_t amax = adx > ady ? adx : ady, amin = adx < ady ? adx : ady;
            if (amax < AM_WAVE3_SWIPE_MIN_Q4 || amax < 2 * amin) return AM_ERR_INVALID;
            bool ok = (r->arg1 == 1) ? (adx >= ady && r->arg0 < 0) :
                      (r->arg1 == 2) ? (adx >= ady && r->arg0 > 0) :
                      (r->arg1 == 3) ? (ady >= adx && r->arg2 < 0) : (ady >= adx && r->arg2 > 0);
            return ok ? AM_OK : AM_ERR_INVALID;
        }
        case AM_EV_REFRESH:
            return (am_ev_bound(r) && r->arg0 >= AM_WAVE3_REFRESH_MIN_Q4 && r->arg0 <= AM_Q4_COORD_MAX &&
                    r->arg1 == 0 && r->arg2 == 0 && r->arg4_u == 0U && r->str_len == 0U)
                ? AM_OK : AM_ERR_INVALID;
        case AM_EV_INSETS:
            return (am_ev_global(r) && r->arg0 == 0 && am_q4_nonneg(r->arg1) &&
                    am_q4_nonneg(r->arg2) && am_q4_nonneg(r->arg3) && r->arg4_u == 0U &&
                    r->str_len == 0U && r->aux_seq >= 1U && r->aux_seq < AM_ROLLOVER_LIMIT)
                ? AM_OK : AM_ERR_INVALID;
        case AM_EV_DEEP_LINK:
            return (am_ev_global(r) && r->arg0 == 0 && r->arg1_u == 0U && r->arg2 == 0 &&
                    r->arg4_u == 0U && am_deep_link_route_valid(r->str, (uint32_t)r->str_len))
                ? AM_OK : AM_ERR_INVALID;
        default:
            return AM_OK;
    }
}

int am_amev_decode_profile(uint32_t profile, const uint8_t *buf, size_t len, AmEvHdr *hdr,
                           AmEvRec *recs, uint32_t max_recs) {
    if (!am_profile_valid(profile) || buf == NULL || hdr == NULL ||
        len < AM_AMEV_HDR_SIZE || len > AM_EVENT_BUF_MAX_BYTES ||
        am_rd_u32(buf) != AM_MAGIC_AMEV || am_rd_u16(buf + 4) != AM_PROTO_VERSION) {
        return AM_ERR_INVALID;
    }
    uint16_t flags = am_rd_u16(buf + 6);
    if ((flags & (uint16_t)~(AM_EV_FLAG_REQUEST_RESET | AM_EV_FLAG_QUARANTINE_ASYNC)) != 0U)
        return AM_ERR_INVALID;
    hdr->flags = flags;
    hdr->view_epoch = am_rd_u32(buf + 8);
    hdr->last_applied_frame_seq = am_rd_u32(buf + 12);
    hdr->event_count = am_rd_u32(buf + 16);
    if (hdr->event_count > AM_MAX_EVENTS_PER_BATCH || hdr->event_count > max_recs ||
        hdr->event_count > (len - AM_AMEV_HDR_SIZE) / AM_AMEV_REC_HDR_SIZE ||
        (hdr->event_count != 0U && recs == NULL)) {
        return AM_ERR_INVALID;
    }
    size_t pos = AM_AMEV_HDR_SIZE;
    for (uint32_t i = 0; i < hdr->event_count; ++i) {
        if (len - pos < AM_AMEV_REC_HDR_SIZE) return AM_ERR_INVALID;
        const uint8_t *p = buf + pos;
        AmEvRec *r = &recs[i];
        r->kind = p[0];
        if (p[1] != 0U) return AM_ERR_INVALID;
        r->str_len = am_rd_u16(p + 2);
        r->target_node_id = am_rd_u32(p + 4);
        r->handler_id = am_rd_u32(p + 8);
        r->timestamp_ms = am_rd_u32(p + 12);
        r->arg0 = am_rd_i64(p + 16);
        r->arg1_u = am_rd_u32(p + 24); r->arg1 = am_u32_to_i32(r->arg1_u);
        r->arg2 = am_rd_i32(p + 28);
        r->arg3_u = am_rd_u32(p + 32); r->arg3 = am_u32_to_i32(r->arg3_u);
        r->arg4_u = am_rd_u32(p + 36); r->arg4 = am_u32_to_i32(r->arg4_u);
        r->aux_seq = am_rd_u32(p + 40);
        pos += AM_AMEV_REC_HDR_SIZE;
        if (len - pos < (size_t)r->str_len) return AM_ERR_INVALID;
        r->str = buf + pos;
        pos += r->str_len;
        int rc = amev_validate_rec(profile, r);
        if (rc != AM_OK) return rc;
    }
    return pos == len ? AM_OK : AM_ERR_INVALID;
}

int am_amev_decode(const uint8_t *buf, size_t len, AmEvHdr *hdr,
                   AmEvRec *recs, uint32_t max_recs) {
    return am_amev_decode_profile(AM_PROFILE_LEGACY_V1, buf, len, hdr, recs, max_recs);
}

#ifndef __wasm__
int am_amev_write_header(uint8_t *buf, size_t cap, uint16_t flags, uint32_t view_epoch,
                         uint32_t frame_seq, uint32_t event_count) {
    int64_t m[4] = {flags, view_epoch, frame_seq, event_count};
    int64_t cap64 = cap > (size_t)INT64_MAX ? INT64_MAX : (int64_t)cap;
    return (int)am_core_s_wire_op(buf, cap64, 0, m, NULL, 0);
}
int am_amev_write_record(uint8_t *buf, size_t cap, const AmEvRec *r) {
    if (r == NULL) return AM_ERR_INVALID;
    int64_t m[10] = {r->kind, r->target_node_id, r->handler_id, r->timestamp_ms,
                     r->arg0, r->arg1, r->arg2, r->arg3, r->arg4, r->aux_seq};
    int64_t cap64 = cap > (size_t)INT64_MAX ? INT64_MAX : (int64_t)cap;
    return (int)am_core_s_wire_op(buf, cap64, 1, m, r->str, r->str_len);
}
#endif

/* ========================================================================= */
/* AMEF v1                                                                   */
/* ========================================================================= */

void am_amef_begin(AmEfWriter *w, uint8_t *buf, uint32_t cap) {
    w->buf = buf; w->cap = cap; w->len = AM_AMEF_HDR_SIZE; w->count = 0;
}

int am_amef_add(AmEfWriter *w, uint32_t effect_id, uint8_t kind,
                const uint8_t *payload, uint32_t payload_len) {
    _Static_assert(AM_STR_MAX_BYTES <= 0xFFFFU, "AMEF payload length must fit in u16");
    uint32_t need = 8U + payload_len;
    if (payload_len > AM_STR_MAX_BYTES || w->count >= AM_MAX_EFFECTS_LIVE ||
        w->buf == NULL || w->len > w->cap || need > w->cap - w->len ||
        (payload_len != 0U && payload == NULL)) return AM_ERR_EFFECT_CAP;
    uint8_t *p = w->buf + w->len;
    am_wr_u32(p, effect_id); p[4] = kind; p[5] = 0; am_wr_u16(p + 6, (uint16_t)payload_len);
    if (payload_len != 0U) am_memcpy(p + 8, payload, payload_len);
    w->len += need; w->count += 1U;
    return AM_OK;
}

void am_amef_finish(AmEfWriter *w, uint32_t code_epoch) {
    if (w->buf == NULL || w->cap < AM_AMEF_HDR_SIZE) return;
    am_wr_u32(w->buf, AM_MAGIC_AMEF); am_wr_u16(w->buf + 4, AM_PROTO_VERSION); am_wr_u16(w->buf + 6, 0);
    am_wr_u32(w->buf + 8, code_epoch); am_wr_u32(w->buf + 12, w->count);
}

#ifndef __wasm__
int am_amef_parse_header(const uint8_t *buf, size_t len, uint32_t *code_epoch, uint32_t *count) {
    if (code_epoch == NULL || count == NULL || len > AM_EFFECT_BUF_BYTES) return AM_ERR_INVALID;
    int64_t m[3] = {0, 0, 0};
    int rc = (int)am_core_s_wire_op((uint8_t *)(uintptr_t)buf, (int64_t)len, 2, m, NULL, 0);
    if (m[2] != 0) {
        *code_epoch = (uint32_t)m[0];
        *count = (uint32_t)m[1];
    }
    return rc;
}
#endif

/* ========================================================================= */
/* AMMQ / AMMR v1 (24-byte naturally aligned headers)                        */
/* ========================================================================= */

static int amm_write_hdr(uint8_t *buf, uint32_t magic, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t count) {
    am_wr_u32(buf, magic);
    am_wr_u16(buf + 4, AM_PROTO_VERSION);
    am_wr_u16(buf + 6, round);
    am_wr_u64(buf + 8, token);
    am_wr_u32(buf + 16, measure_env_gen);
    am_wr_u32(buf + 20, count);
    return (int)AM_AMMQ_HDR_SIZE;
}

int am_ammq_write_header(uint8_t *buf, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t req_count) {
    if (buf == NULL) return AM_ERR_INVALID;
    return amm_write_hdr(buf, AM_MAGIC_AMMQ, round, token, measure_env_gen, req_count);
}

int am_ammr_parse_header(const uint8_t *buf, size_t len, uint16_t *round, uint64_t *token,
                         uint32_t *measure_env_gen, uint32_t *res_count) {
    if (buf == NULL || round == NULL || token == NULL || measure_env_gen == NULL ||
        res_count == NULL || len < AM_AMMR_HDR_SIZE ||
        am_rd_u32(buf) != AM_MAGIC_AMMR || am_rd_u16(buf + 4) != AM_PROTO_VERSION) {
        return AM_ERR_INVALID;
    }
    *round = am_rd_u16(buf + 6);
    *token = am_rd_u64(buf + 8);
    *measure_env_gen = am_rd_u32(buf + 16);
    *res_count = am_rd_u32(buf + 20);
    if (*res_count > AM_MAX_MEASURE_BATCH || len != AM_AMMR_HDR_SIZE + 12U * (size_t)(*res_count))
        return AM_ERR_INVALID;
    return AM_OK;
}

#ifndef __wasm__
int am_ammr_write_header(uint8_t *buf, size_t cap, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t res_count) {
    int64_t m[4] = {round, (int64_t)token, measure_env_gen, res_count};
    int64_t cap64 = cap > (size_t)INT64_MAX ? INT64_MAX : (int64_t)cap;
    return (int)am_core_s_wire_op(buf, cap64, 3, m, NULL, 0);
}
#endif

/* ========================================================================= */
/* AMBP v1 writer                                                            */
/* ========================================================================= */

void am_pw_begin(AmPw *w, uint8_t *buf, uint32_t cap, bool count_only) {
    w->buf = buf; w->cap = cap; w->len = AM_AMBP_HDR_SIZE; w->ops = 0;
    w->count_only = count_only;
    w->overflow = cap < AM_AMBP_HDR_SIZE || (!count_only && buf == NULL);
}

static uint8_t *pw_reserve(AmPw *w, uint32_t n, bool is_op) {
    if (w->count_only) {
        uint64_t len = (uint64_t)w->len + n;
        if ((is_op && w->ops >= AM_MAX_PATCH_OPS) || len > w->cap) w->overflow = true;
        w->len = len > 0xFFFFFFFFU ? 0xFFFFFFFFU : (uint32_t)len;
        if (is_op && w->ops != 0xFFFFFFFFU) w->ops += 1U;
        return NULL;
    }
    if (w->overflow || (is_op && w->ops >= AM_MAX_PATCH_OPS) || n > w->cap - w->len) {
        w->overflow = true;
        return NULL;
    }
    uint8_t *p = w->buf + w->len;
    w->len += n;
    if (is_op) w->ops += 1U;
    return p;
}

void am_pw_finish(AmPw *w, uint16_t flags, uint32_t view_epoch, uint32_t frame_seq) {
    if (w->count_only || w->overflow) return;
    am_wr_u32(w->buf, AM_MAGIC_AMBP);
    am_wr_u16(w->buf + 4, AM_PROTO_VERSION);
    am_wr_u16(w->buf + 6, flags);
    am_wr_u32(w->buf + 8, view_epoch);
    am_wr_u32(w->buf + 12, frame_seq);
    am_wr_u32(w->buf + 16, w->ops);
}

static void pw_one(AmPw *w, uint8_t op, uint32_t a) {
    uint8_t *p = pw_reserve(w, 5, true);
    if (p == NULL) return;
    p[0] = op; am_wr_u32(p + 1, a);
}

static void pw_two(AmPw *w, uint8_t op, uint32_t a, uint32_t b) {
    uint8_t *p = pw_reserve(w, 9, true);
    if (p == NULL) return;
    p[0] = op; am_wr_u32(p + 1, a); am_wr_u32(p + 5, b);
}

static void pw_three(AmPw *w, uint8_t op, uint32_t a, uint32_t b, uint32_t c) {
    uint8_t *p = pw_reserve(w, 13, true);
    if (p == NULL) return;
    p[0] = op; am_wr_u32(p + 1, a); am_wr_u32(p + 5, b); am_wr_u32(p + 9, c);
}

void am_pw_create(AmPw *w, uint32_t id, uint8_t kind) {
    uint8_t *p = pw_reserve(w, 6, true);
    if (p != NULL) { p[0] = AM_BP_CREATE; am_wr_u32(p + 1, id); p[5] = kind; }
}

void am_pw_set_root(AmPw *w, uint32_t id) { pw_one(w, AM_BP_SET_ROOT, id); }
void am_pw_destroy(AmPw *w, uint32_t id) { pw_one(w, AM_BP_DESTROY, id); }
void am_pw_remove_child(AmPw *w, uint32_t parent, uint32_t child) { pw_two(w, AM_BP_REMOVE_CHILD, parent, child); }
void am_pw_move_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx) { pw_three(w, AM_BP_MOVE_CHILD, parent, child, idx); }
void am_pw_insert_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx) { pw_three(w, AM_BP_INSERT_CHILD, parent, child, idx); }

void am_pw_present_begin(AmPw *w, uint8_t depth, uint32_t total_title_bytes) {
    (void)total_title_bytes;
    uint8_t *p = pw_reserve(w, 2, true);
    if (p != NULL) { p[0] = AM_BP_PRESENT_STACK; p[1] = depth; }
}

void am_pw_present_entry(AmPw *w, uint32_t screen_id, uint32_t root_id, uint8_t pres_kind,
                         const uint8_t *title, uint16_t title_len) {
    if (w == NULL) return;
    if (title_len != 0U && title == NULL) { w->overflow = true; return; }
    uint8_t *p = pw_reserve(w, 11U + (uint32_t)title_len, false);
    if (p == NULL) return;
    am_wr_u32(p, screen_id); am_wr_u32(p + 4, root_id);
    p[8] = pres_kind; am_wr_u16(p + 9, title_len);
    if (title_len != 0U) am_memcpy(p + 11, title, title_len);
}

void am_pw_set_i32(AmPw *w, uint32_t id, uint16_t prop, int32_t v) {
    uint8_t *p = pw_reserve(w, 11, true);
    if (p != NULL) { p[0] = AM_BP_SET_PROP_I32; am_wr_u32(p + 1, id); am_wr_u16(p + 5, prop); am_wr_i32(p + 7, v); }
}

void am_pw_set_str(AmPw *w, uint32_t id, uint16_t prop, const uint8_t *s, uint16_t len) {
    if (w == NULL) return;
    if (len != 0U && s == NULL) { w->overflow = true; return; }
    uint8_t *p = pw_reserve(w, 9U + (uint32_t)len, true);
    if (p == NULL) return;
    p[0] = AM_BP_SET_PROP_STR; am_wr_u32(p + 1, id); am_wr_u16(p + 5, prop); am_wr_u16(p + 7, len);
    if (len != 0U) am_memcpy(p + 9, s, len);
}

void am_pw_unset(AmPw *w, uint32_t id, uint16_t prop) {
    uint8_t *p = pw_reserve(w, 7, true);
    if (p != NULL) { p[0] = AM_BP_UNSET_PROP; am_wr_u32(p + 1, id); am_wr_u16(p + 5, prop); }
}

void am_pw_bind(AmPw *w, uint32_t id, uint8_t ev_kind, uint32_t handler) {
    uint8_t *p = pw_reserve(w, 10, true);
    if (p != NULL) { p[0] = AM_BP_BIND_EVENT; am_wr_u32(p + 1, id); p[5] = ev_kind; am_wr_u32(p + 6, handler); }
}

void am_pw_frame(AmPw *w, uint32_t id, int32_t x, int32_t y, int32_t wq, int32_t hq) {
    uint8_t *p = pw_reserve(w, 21, true);
    if (p == NULL) return;
    p[0] = AM_BP_SET_FRAME;
    am_wr_u32(p + 1, id);
    am_wr_i32(p + 5, x);
    am_wr_i32(p + 9, y);
    am_wr_i32(p + 13, wq);
    am_wr_i32(p + 17, hq);
}

void am_pw_list_window(AmPw *w, uint32_t id, uint32_t list_id, uint32_t total, uint32_t first,
                       uint32_t end, int32_t item_h, int64_t content_h, int64_t origin,
                       int64_t restore, uint32_t scroll_gen, uint32_t jump_seq) {
    uint8_t *p = pw_reserve(w, 57, true);
    if (p == NULL) return;
    p[0] = AM_BP_LIST_WINDOW;
    am_wr_u32(p + 1, id);
    am_wr_u32(p + 5, list_id);
    am_wr_u32(p + 9, total);
    am_wr_u32(p + 13, first);
    am_wr_u32(p + 17, end);
    am_wr_i32(p + 21, item_h);
    am_wr_i64(p + 25, content_h);
    am_wr_i64(p + 33, origin);
    am_wr_i64(p + 41, restore);
    am_wr_u32(p + 49, scroll_gen);
    am_wr_u32(p + 53, jump_seq);
}

static void pw_scroll(AmPw *w, uint8_t op, uint32_t id, int64_t y, uint32_t jump_seq) {
    uint8_t *p = pw_reserve(w, 17, true);
    if (p == NULL) return;
    p[0] = op;
    am_wr_u32(p + 1, id);
    am_wr_i64(p + 5, y);
    am_wr_u32(p + 13, jump_seq);
}

void am_pw_scroll_to(AmPw *w, uint32_t id, int64_t target, uint32_t jump_seq) {
    pw_scroll(w, AM_BP_SCROLL_TO, id, target, jump_seq);
}

void am_pw_scroll_restore(AmPw *w, uint32_t id, int64_t restore, uint32_t jump_seq) {
    pw_scroll(w, AM_BP_SCROLL_RESTORE, id, restore, jump_seq);
}

/* ========================================================================= */
/* AMBP v1 reader                                                            */
/* ========================================================================= */

int am_ambp_parse_header(const uint8_t *buf, size_t len, uint16_t *flags,
                         uint32_t *view_epoch, uint32_t *frame_seq, uint32_t *op_count) {
    if (buf == NULL || flags == NULL || view_epoch == NULL || frame_seq == NULL ||
        op_count == NULL || len < AM_AMBP_HDR_SIZE || len > AM_PATCH_BUF_BYTES) return AM_ERR_INVALID;
    if (am_rd_u32(buf) != AM_MAGIC_AMBP || am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_INVALID;
    *flags = am_rd_u16(buf + 6);
    if ((*flags & (uint16_t)~AMBP_FLAG_FULL_RESET) != 0U) return AM_ERR_INVALID;
    *view_epoch = am_rd_u32(buf + 8);
    *frame_seq = am_rd_u32(buf + 12);
    *op_count = am_rd_u32(buf + 16);
    if (*op_count > AM_MAX_PATCH_OPS || *op_count > (len - AM_AMBP_HDR_SIZE) / 2U) {
        return AM_ERR_INVALID; /* Every opcode needs at least a one-byte payload. */
    }
    return AM_OK;
}

#ifndef __wasm__
int am_ambp_next_op_profile(uint32_t profile, const uint8_t *buf, size_t len, size_t *pos, AmBpOp *op) {
    if (pos == NULL || len > AM_PATCH_BUF_BYTES || *pos > AM_PATCH_BUF_BYTES) return AM_ERR_INVALID;
    int64_t p = (int64_t)*pos;
    int rc = (int)am_core_s_ambp_next_op(buf, (int64_t)len, (int64_t)profile, &p, (uint32_t *)(void *)op);
    if (rc == AM_OK) *pos = (size_t)p;
    return rc;
}
int am_ambp_next_op(const uint8_t *buf, size_t len, size_t *pos, AmBpOp *op) {
    return am_ambp_next_op_profile(AM_PROFILE_LEGACY_V1, buf, len, pos, op);
}
#endif

/* ========================================================================= */
/* AMSD schema descriptor                                                    */
/* ========================================================================= */

#define SD_NIL    0U
#define SD_BOOL   1U
#define SD_I59    2U
#define SD_UTF8   3U
#define SD_LIST   4U
#define SD_VEC    5U
#define SD_STRUCT 6U
#define SD_ADT    7U
#define SD_REF    8U

static int sd_name_impl(const uint8_t *d, uint32_t len, uint32_t *pos, bool strict) {
    if (len - *pos < 2U) return AM_ERR_VERIFY;
    uint16_t nl = am_rd_u16(d + *pos);
    if (strict && (nl == 0U || nl > 255U)) return AM_ERR_VERIFY;
    if (len - *pos - 2U < nl) return AM_ERR_VERIFY;
    if (strict && !am_utf8_valid(d + *pos + 2U, nl)) return AM_ERR_VERIFY;
    *pos += 2U + nl;
    return AM_OK;
}

/* Iterative texpr skip/validate: LIST/VEC prefixes chain to one leaf. */
static int sd_texpr(const uint8_t *d, uint32_t len, uint32_t *pos, uint32_t type_count,
                    uint32_t depth) {
    for (;;) {
        if (depth > AM_AMST_MAX_DEPTH || *pos >= len) return AM_ERR_VERIFY;
        uint8_t t = d[(*pos)++];
        if (t <= SD_UTF8) return AM_OK;
        if (t == SD_LIST || t == SD_VEC) { depth += 1U; continue; }
        if (t == SD_REF) {
            if (len - *pos < 2U) return AM_ERR_VERIFY;
            uint16_t idx = am_rd_u16(d + *pos);
            *pos += 2U;
            return idx < type_count ? AM_OK : AM_ERR_VERIFY;
        }
        return AM_ERR_VERIFY;
    }
}

static int sd_named_impl(const uint8_t *d, uint32_t len, uint32_t *pos, uint32_t type_count, bool strict) {
    if (*pos >= len) return AM_ERR_VERIFY;
    uint8_t k = d[(*pos)++];
    int rc = sd_name_impl(d, len, pos, strict);
    if (rc != AM_OK || len - *pos < 2U) return AM_ERR_VERIFY;
    uint16_t cnt = am_rd_u16(d + *pos);
    *pos += 2U;
    if (strict && cnt > 255U) return AM_ERR_VERIFY;
    if (k == SD_STRUCT) {
        for (uint32_t i = 0; i < cnt; ++i) {
            if ((rc = sd_name_impl(d, len, pos, strict)) != AM_OK) return rc;
            if ((rc = sd_texpr(d, len, pos, type_count, 1U)) != AM_OK) return rc;
        }
        return AM_OK;
    }
    if (k == SD_ADT) {
        if (strict && cnt == 0U) return AM_ERR_VERIFY;
        for (uint32_t i = 0; i < cnt; ++i) {
            if ((rc = sd_name_impl(d, len, pos, strict)) != AM_OK || len - *pos < 2U) return AM_ERR_VERIFY;
            uint16_t fc = am_rd_u16(d + *pos);
            *pos += 2U;
            if (strict && fc > 255U) return AM_ERR_VERIFY;
            for (uint32_t j = 0; j < fc; ++j)
                if ((rc = sd_texpr(d, len, pos, type_count, 1U)) != AM_OK) return rc;
        }
        return AM_OK;
    }
    return AM_ERR_VERIFY;
}

int am_schema_check(const uint8_t *desc, uint32_t len) {
    if (desc == NULL || len < 3U || len > AM_SCHEMA_MAX_BYTES) return AM_ERR_VERIFY;
    uint32_t pos = 2U;
    uint16_t tc = am_rd_u16(desc);
    if (tc > AM_USER_TYPE_ID_MAX) return AM_ERR_VERIFY;
    for (uint32_t i = 0; i < tc; ++i) {
        int rc = sd_named_impl(desc, len, &pos, tc, true);
        if (rc != AM_OK) return rc;
    }
    int rc = sd_texpr(desc, len, &pos, tc, 1U);
    return (rc == AM_OK && pos == len) ? AM_OK : AM_ERR_VERIFY;
}

uint64_t am_schema_hash(const uint8_t *desc, uint32_t len) {
    uint8_t h[32];
    am_sha256(desc, len, h);
    return am_rd_u64(h);
}

/* Indexed walker shared by conformance, AMST encode and direct decode. */
typedef struct {
    AmExecCtx     *ctx;
    const uint8_t *d;
    uint32_t       len;
    uint32_t      *types;   /* offset of each named type */
    uint32_t       type_count;
    uint32_t       nodes;
    uint8_t       *out;
    uint32_t       out_cap;
    uint32_t       out_len;
    const uint8_t *in;
    uint32_t       in_len;
    uint32_t       in_pos;
} SdWalk;

static int sd_index(SdWalk *w) {
    uint32_t pos = 2U;
    w->type_count = am_rd_u16(w->d);
    w->types = NULL;
    if (w->type_count != 0U) {
        w->types = (uint32_t *)am_arena_alloc_raw(w->ctx->arena, 4U * (size_t)w->type_count);
        if (w->types == NULL) return AM_ERR_OOM;
    }
    for (uint32_t i = 0; i < w->type_count; ++i) {
        w->types[i] = pos;
        int rc = sd_named_impl(w->d, w->len, &pos, w->type_count, true);
        if (rc != AM_OK) return rc;
    }
    return (int)pos;
}

static uint32_t sd_skip_name(const uint8_t *d, uint32_t pos) {
    return pos + 2U + am_rd_u16(d + pos);
}

static uint32_t sd_skip_texpr(const SdWalk *w, uint32_t pos) {
    uint32_t p = pos;
    (void)sd_texpr(w->d, w->len, &p, w->type_count, 1U);
    return p;
}

static int sd_count_node(SdWalk *w, uint32_t depth) {
    if (depth > AM_AMST_MAX_DEPTH) return AM_ERR_STATE_TOO_LARGE;
    w->nodes += 1U;
    if (w->nodes > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
    return AM_OK;
}

/* Locates ctor ctor_idx of ADT at type offset; returns field texpr offset. */
static bool sd_adt_ctor(const SdWalk *w, uint32_t toff, uint32_t ctor_idx,
                        uint32_t *name_off, uint32_t *field_count, uint32_t *fields_off) {
    uint32_t pos = sd_skip_name(w->d, toff + 1U);
    uint16_t cc = am_rd_u16(w->d + pos);
    pos += 2U;
    if (ctor_idx >= cc) return false;
    for (uint32_t c = 0; c < cc; ++c) {
        uint32_t noff = pos;
        pos = sd_skip_name(w->d, pos);
        uint16_t fc = am_rd_u16(w->d + pos);
        pos += 2U;
        if (c == ctor_idx) {
            *name_off = noff;
            *field_count = fc;
            *fields_off = pos;
            return true;
        }
        for (uint32_t j = 0; j < fc; ++j) pos = sd_skip_texpr(w, pos);
    }
    return false;
}

static int conf_val(SdWalk *w, AmVal v, uint32_t tpos, uint32_t depth) {
    int rc = sd_count_node(w, depth);
    if (rc != AM_OK) return rc;
    uint8_t t = w->d[tpos];
    switch (t) {
        case SD_NIL: return v == AM_NIL ? AM_OK : AM_ERR_SCHEMA_MISMATCH;
        case SD_BOOL: return am_val_is_bool(v) ? AM_OK : AM_ERR_SCHEMA_MISMATCH;
        case SD_I59: {
            int64_t x;
            return am_val_get_i64(v, &x) ? AM_OK : AM_ERR_SCHEMA_MISMATCH;
        }
        case SD_UTF8: {
            const uint8_t *b;
            uint32_t l;
            return am_val_get_str(w->ctx, v, &b, &l) ? AM_OK : AM_ERR_SCHEMA_MISMATCH;
        }
        case SD_LIST: {
            AmVal cur = v;
            while (cur != AM_NIL) {
                AmPairObj *pr = (AmPairObj *)am_val_obj(w->ctx, cur, AM_TAG_PAIR);
                if (pr == NULL) return AM_ERR_SCHEMA_MISMATCH;
                rc = conf_val(w, pr->car, tpos + 1U, depth + 1U);
                if (rc != AM_OK) return rc;
                cur = pr->cdr;
            }
            return AM_OK;
        }
        case SD_VEC: {
            AmVal *el;
            uint32_t n;
            if (!am_val_get_vec(w->ctx, v, &el, &n)) return AM_ERR_SCHEMA_MISMATCH;
            for (uint32_t i = 0; i < n; ++i) {
                rc = conf_val(w, el[i], tpos + 1U, depth + 1U);
                if (rc != AM_OK) return rc;
            }
            return AM_OK;
        }
        case SD_REF: {
            uint16_t idx = am_rd_u16(w->d + tpos + 1U);
            uint32_t toff = w->types[idx];
            AmStructObj *so = (AmStructObj *)am_val_obj(w->ctx, v, AM_TAG_STRUCT);
            if (so == NULL) return AM_ERR_SCHEMA_MISMATCH;
            if ((so->type_tag >> 16) != (uint32_t)idx + 1U) return AM_ERR_SCHEMA_MISMATCH;
            AmVal *f = am_struct_fields(so);
            if (w->d[toff] == SD_STRUCT) {
                if ((so->type_tag & 0xFFFFU) != 0U) return AM_ERR_SCHEMA_MISMATCH;
                uint32_t pos = sd_skip_name(w->d, toff + 1U);
                uint16_t fc = am_rd_u16(w->d + pos);
                pos += 2U;
                if (so->field_count != fc) return AM_ERR_SCHEMA_MISMATCH;
                for (uint32_t i = 0; i < fc; ++i) {
                    pos = sd_skip_name(w->d, pos);
                    rc = conf_val(w, f[i], pos, depth + 1U);
                    if (rc != AM_OK) return rc;
                    pos = sd_skip_texpr(w, pos);
                }
                return AM_OK;
            }
            uint32_t noff, fc, foff;
            if (!sd_adt_ctor(w, toff, so->type_tag & 0xFFFFU, &noff, &fc, &foff)) {
                return AM_ERR_SCHEMA_MISMATCH;
            }
            if (so->field_count != fc) return AM_ERR_SCHEMA_MISMATCH;
            for (uint32_t i = 0; i < fc; ++i) {
                rc = conf_val(w, f[i], foff, depth + 1U);
                if (rc != AM_OK) return rc;
                foff = sd_skip_texpr(w, foff);
            }
            return AM_OK;
        }
        default:
            return AM_ERR_SCHEMA_MISMATCH;
    }
}

static int sd_begin(SdWalk *w, AmExecCtx *ctx, const uint8_t *desc, uint32_t desc_len) {
    am_memset(w, 0, sizeof(*w));
    w->ctx = ctx;
    w->d = desc;
    w->len = desc_len;
    if (am_schema_check(desc, desc_len) != AM_OK) return AM_ERR_VERIFY;
    return sd_index(w);
}

#ifndef ALIEN_TOUCH_RELEASE
/* Bounded offset-only index walk for already-validated dev slot descriptors. */
int am_sd_index(AmExecCtx *ctx, const uint8_t *desc, uint32_t desc_len,
                uint32_t **out_types, uint32_t *out_type_count) {
    if (ctx == NULL || ctx->arena == NULL || desc == NULL ||
        out_types == NULL || out_type_count == NULL) return AM_ERR_INVALID;
    if (desc_len < 3U || desc_len > AM_SCHEMA_MAX_BYTES) return AM_ERR_VERIFY;
    uint32_t pos = 2U;
    uint16_t tc = am_rd_u16(desc);
    if (tc > AM_USER_TYPE_ID_MAX) return AM_ERR_VERIFY;
    uint32_t *types = tc != 0U ? (uint32_t *)am_arena_alloc_raw(ctx->arena, 4U * (size_t)tc) : NULL;
    if (tc != 0U && types == NULL) return AM_ERR_OOM;
    for (uint32_t i = 0; i < tc; ++i) {
        types[i] = pos;
        if (sd_named_impl(desc, desc_len, &pos, tc, false) != AM_OK) return AM_ERR_VERIFY;
    }
    if (pos >= desc_len) return AM_ERR_VERIFY;
    *out_types = types;
    *out_type_count = tc;
    return (int)pos;
}
#endif

int am_state_conforms(AmExecCtx *ctx, AmVal v, const uint8_t *desc, uint32_t desc_len) {
    if (ctx == NULL || ctx->arena == NULL) return AM_ERR_INVALID;
    SdWalk w;
    size_t mark = ctx->arena->used;
    int root = sd_begin(&w, ctx, desc, desc_len);
    int rc;
    if (root < 0) {
        rc = root;
    } else {
        rc = conf_val(&w, v, (uint32_t)root, 1U);
        if (rc == AM_OK) rc = am_ctx_charge_work(ctx, (int64_t)w.nodes);
    }
    ctx->arena->used = mark;
    return rc;
}

/* ========================================================================= */
/* AMST v1 encode                                                            */
/* ========================================================================= */

static int st_put(SdWalk *w, const void *src, uint32_t n) {
    if (n > w->out_cap - w->out_len) return AM_ERR_STATE_TOO_LARGE;
    am_memcpy(w->out + w->out_len, src, n);
    w->out_len += n;
    return AM_OK;
}

static int st_u8(SdWalk *w, uint8_t b) { return st_put(w, &b, 1); }

static int st_u16(SdWalk *w, uint16_t v) {
    uint8_t b[2];
    am_wr_u16(b, v);
    return st_put(w, b, 2);
}

static int st_u32(SdWalk *w, uint32_t v) {
    uint8_t b[4];
    am_wr_u32(b, v);
    return st_put(w, b, 4);
}

static int st_name_at(SdWalk *w, uint32_t off) {
    uint16_t nl = am_rd_u16(w->d + off);
    return st_put(w, w->d + off, 2U + nl);
}

static int enc_val(SdWalk *w, AmVal v, uint32_t tpos, uint32_t depth) {
    int rc = sd_count_node(w, depth);
    if (rc != AM_OK) return rc;
    switch (w->d[tpos]) {
        case SD_NIL:  return v == AM_NIL ? st_u8(w, AMST_TAG_NIL) : AM_ERR_SCHEMA_MISMATCH;
        case SD_BOOL: {
            if (!am_val_is_bool(v)) return AM_ERR_SCHEMA_MISMATCH;
            uint8_t b[2] = { AMST_TAG_BOOL, v == AM_TRUE ? 1U : 0U };
            return st_put(w, b, 2);
        }
        case SD_I59: {
            int64_t x;
            if (!am_val_get_i64(v, &x)) return AM_ERR_SCHEMA_MISMATCH;
            uint8_t b[9]; b[0] = AMST_TAG_I59; am_wr_i64(b + 1, x);
            return st_put(w, b, 9);
        }
        case SD_UTF8: {
            const uint8_t *s; uint32_t l;
            if (!am_val_get_str(w->ctx, v, &s, &l)) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_UTF8)) != AM_OK || (rc = st_u32(w, l)) != AM_OK) return rc;
            return st_put(w, s, l);
        }
        case SD_LIST: {
            uint32_t count = 0; AmVal cur = v;
            while (cur != AM_NIL) {
                AmPairObj *pr = (AmPairObj *)am_val_obj(w->ctx, cur, AM_TAG_PAIR);
                if (pr == NULL) return AM_ERR_SCHEMA_MISMATCH;
                if (++count > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
                cur = pr->cdr;
            }
            if ((rc = st_u8(w, AMST_TAG_LIST)) != AM_OK || (rc = st_u32(w, count)) != AM_OK) return rc;
            for (cur = v; cur != AM_NIL; ) {
                AmPairObj *pr = (AmPairObj *)am_val_obj(w->ctx, cur, AM_TAG_PAIR);
                if ((rc = enc_val(w, pr->car, tpos + 1U, depth + 1U)) != AM_OK) return rc;
                cur = pr->cdr;
            }
            return AM_OK;
        }
        case SD_VEC: {
            AmVal *el; uint32_t n;
            if (!am_val_get_vec(w->ctx, v, &el, &n)) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_VEC)) != AM_OK || (rc = st_u32(w, n)) != AM_OK) return rc;
            for (uint32_t i = 0; i < n; ++i)
                if ((rc = enc_val(w, el[i], tpos + 1U, depth + 1U)) != AM_OK) return rc;
            return AM_OK;
        }
        case SD_REF: {
            uint16_t idx = am_rd_u16(w->d + tpos + 1U);
            uint32_t toff = w->types[idx];
            AmStructObj *so = (AmStructObj *)am_val_obj(w->ctx, v, AM_TAG_STRUCT);
            if (so == NULL || (so->type_tag >> 16) != (uint32_t)idx + 1U) return AM_ERR_SCHEMA_MISMATCH;
            AmVal *f = am_struct_fields(so);
            if (w->d[toff] == SD_STRUCT) {
                uint32_t pos = sd_skip_name(w->d, toff + 1U);
                uint16_t fc = am_rd_u16(w->d + pos); pos += 2U;
                if ((so->type_tag & 0xFFFFU) != 0U || so->field_count != fc) return AM_ERR_SCHEMA_MISMATCH;
                if ((rc = st_u8(w, AMST_TAG_STRUCT)) != AM_OK || (rc = st_name_at(w, toff + 1U)) != AM_OK ||
                    (rc = st_u16(w, fc)) != AM_OK) return rc;
                for (uint32_t i = 0; i < fc; ++i) {
                    if ((rc = st_name_at(w, pos)) != AM_OK) return rc;
                    pos = sd_skip_name(w->d, pos);
                    if ((rc = enc_val(w, f[i], pos, depth + 1U)) != AM_OK) return rc;
                    pos = sd_skip_texpr(w, pos);
                }
                return AM_OK;
            }
            uint32_t noff, fc, foff;
            if (!sd_adt_ctor(w, toff, so->type_tag & 0xFFFFU, &noff, &fc, &foff) || so->field_count != fc)
                return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_ADT)) != AM_OK || (rc = st_name_at(w, toff + 1U)) != AM_OK ||
                (rc = st_name_at(w, noff)) != AM_OK || (rc = st_u16(w, (uint16_t)fc)) != AM_OK) return rc;
            for (uint32_t i = 0; i < fc; ++i) {
                if ((rc = enc_val(w, f[i], foff, depth + 1U)) != AM_OK) return rc;
                foff = sd_skip_texpr(w, foff);
            }
            return AM_OK;
        }
        default: return AM_ERR_SCHEMA_MISMATCH;
    }
}

int am_amst_encode(AmExecCtx *ctx, AmVal state, const uint8_t *desc, uint32_t desc_len,
                   uint8_t *out, uint32_t cap, uint32_t *out_len) {
    if (ctx == NULL || ctx->arena == NULL || out == NULL || out_len == NULL) return AM_ERR_INVALID;
    SdWalk w;
    size_t mark = ctx->arena->used;
    int root = sd_begin(&w, ctx, desc, desc_len);
    int rc = AM_OK;
    if (cap > AM_AMST_MAX_BYTES) cap = AM_AMST_MAX_BYTES;
    if (root < 0) {
        rc = root;
        goto done;
    }
    if (cap < AM_AMST_HDR_SIZE + 4U + desc_len) {
        rc = AM_ERR_STATE_TOO_LARGE;
        goto done;
    }
    am_wr_u32(out, AM_MAGIC_AMST);
    am_wr_u16(out + 4, AM_PROTO_VERSION);
    am_wr_u16(out + 6, 0);
    am_wr_u64(out + 8, am_schema_hash(desc, desc_len));
    am_wr_u32(out + 16, desc_len);
    am_memcpy(out + 20, desc, desc_len);
    w.out = out;
    w.out_cap = cap;
    w.out_len = 20U + desc_len;
    rc = enc_val(&w, state, (uint32_t)root, 1U);
    if (rc == AM_OK) rc = am_ctx_charge_work(ctx, (int64_t)w.nodes);
    if (rc == AM_OK) *out_len = w.out_len;
done:
    ctx->arena->used = mark;
    return rc;
}

int am_amst_header(const uint8_t *buf, uint32_t len, uint64_t *schema_hash,
                   const uint8_t **desc, uint32_t *desc_len, uint32_t *values_off) {
    if (buf == NULL || schema_hash == NULL || desc == NULL || desc_len == NULL ||
        values_off == NULL || len < AM_AMST_HDR_SIZE + 4U || len > AM_AMST_MAX_BYTES) return AM_ERR_INVALID;
    if (am_rd_u32(buf) != AM_MAGIC_AMST || am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_INVALID;
    if (am_rd_u16(buf + 6) != 0U) return AM_ERR_INVALID;
    *schema_hash = am_rd_u64(buf + 8);
    uint32_t dl = am_rd_u32(buf + 16);
    if (dl > len - 20U) return AM_ERR_INVALID;
    if (am_schema_check(buf + 20, dl) != AM_OK) return AM_ERR_INVALID;
    if (am_schema_hash(buf + 20, dl) != *schema_hash) return AM_ERR_INVALID;
    *desc = buf + 20;
    *desc_len = dl;
    *values_off = 20U + dl;
    return AM_OK;
}

/* ========================================================================= */
/* AMST v1 decode                                                            */
/* ========================================================================= */

static bool in_take(SdWalk *w, uint32_t n, const uint8_t **p) {
    if (w->in_len - w->in_pos < n) return false;
    *p = w->in + w->in_pos;
    w->in_pos += n;
    return true;
}

static bool in_name(SdWalk *w, const uint8_t **s, uint16_t *l) {
    const uint8_t *p;
    if (!in_take(w, 2, &p)) return false;
    *l = am_rd_u16(p);
    if (*l == 0U || *l > 255U) return false;
    if (!in_take(w, *l, s)) return false;
    return am_utf8_valid(*s, *l);
}

static bool name_eq_desc(const SdWalk *w, uint32_t off, const uint8_t *s, uint16_t l) {
    uint16_t nl = am_rd_u16(w->d + off);
    return nl == l && am_memcmp(w->d + off + 2U, s, l) == 0;
}

/* R15 H-6: bound scratch allocation against attacker-controlled counts. */
static AmVal *sd_alloc_vals(SdWalk *w, uint32_t n, int *rc) {
    *rc = AM_OK;
    if (n == 0U) return NULL;
    AmVal *a = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)n);
    if (a == NULL) *rc = AM_ERR_OOM;
    return a;
}

static int in_name_str(SdWalk *w, AmVal *out) {
    const uint8_t *nm;
    uint16_t nl;
    int err = 0;
    if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
    *out = am_rt_mk_str(w->ctx, nm, nl, &err);
    return err;
}

static int dec_direct(SdWalk *w, uint32_t tpos, uint32_t depth, AmVal *out);

#if defined(__wasm__) && (defined(__clang__) || defined(__GNUC__))
__attribute__((always_inline)) static inline int
#else
static int
#endif
dec_direct_ref(SdWalk *w, uint8_t tag, uint32_t tpos, uint32_t depth, AmVal *out) {
    uint16_t idx = am_rd_u16(w->d + tpos + 1U);
    uint32_t toff = w->types[idx];
    const uint8_t *p, *nm;
    uint16_t nl;
    int rc = 0, err = 0;
    if (w->d[toff] == SD_STRUCT) {
        if (tag != AMST_TAG_STRUCT) return AM_ERR_SCHEMA_MISMATCH;
        if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
        if (!name_eq_desc(w, toff + 1U, nm, nl)) return AM_ERR_SCHEMA_MISMATCH;
        uint32_t pos = sd_skip_name(w->d, toff + 1U);
        uint16_t fc = am_rd_u16(w->d + pos);
        pos += 2U;
        if (!in_take(w, 2, &p) || am_rd_u16(p) != fc) return AM_ERR_SCHEMA_MISMATCH;
        AmVal *fields = sd_alloc_vals(w, fc, &err);
        if (err != AM_OK) return err;
        for (uint32_t i = 0; i < fc; ++i) {
            if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
            if (!name_eq_desc(w, pos, nm, nl)) return AM_ERR_SCHEMA_MISMATCH;
            pos = sd_skip_name(w->d, pos);
            if ((rc = dec_direct(w, pos, depth + 1U, &fields[i])) != AM_OK) return rc;
            pos = sd_skip_texpr(w, pos);
        }
        *out = am_rt_mk_struct(w->ctx, am_struct_tag((uint16_t)(idx + 1U), 0), fields, fc, &err);
        return err;
    }
    if (tag != AMST_TAG_ADT) return AM_ERR_SCHEMA_MISMATCH;
    if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
    if (!name_eq_desc(w, toff + 1U, nm, nl)) return AM_ERR_SCHEMA_MISMATCH;
    const uint8_t *cn;
    uint16_t cl;
    if (!in_name(w, &cn, &cl)) return AM_ERR_INVALID;
    uint32_t pos = sd_skip_name(w->d, toff + 1U);
    uint16_t cc = am_rd_u16(w->d + pos);
    pos += 2U;
    uint32_t found = 0xFFFFFFFFU, fc = 0, foff = 0;
    for (uint32_t c = 0; c < cc; ++c) {
        uint32_t noff = pos;
        pos = sd_skip_name(w->d, pos);
        uint16_t cfc = am_rd_u16(w->d + pos);
        pos += 2U;
        if (name_eq_desc(w, noff, cn, cl)) { found = c; fc = cfc; foff = pos; break; }
        for (uint32_t j = 0; j < cfc; ++j) pos = sd_skip_texpr(w, pos);
    }
    if (found == 0xFFFFFFFFU || !in_take(w, 2, &p) || am_rd_u16(p) != fc) return AM_ERR_SCHEMA_MISMATCH;
    AmVal *fields = sd_alloc_vals(w, fc, &err);
    if (err != AM_OK) return err;
    for (uint32_t i = 0; i < fc; ++i) {
        if ((rc = dec_direct(w, foff, depth + 1U, &fields[i])) != AM_OK) return rc;
        foff = sd_skip_texpr(w, foff);
    }
    *out = am_rt_mk_struct(w->ctx, am_struct_tag((uint16_t)(idx + 1U), (uint16_t)found), fields, fc, &err);
    return err;
}

static int dec_direct(SdWalk *w, uint32_t tpos, uint32_t depth, AmVal *out) {
    int rc = sd_count_node(w, depth), err = 0;
    if (rc != AM_OK) return rc;
    const uint8_t *p;
    if (!in_take(w, 1, &p)) return AM_ERR_INVALID;
    uint8_t tag = p[0], t = w->d[tpos];
    switch (t) {
        case SD_NIL:
            if (tag != AMST_TAG_NIL) return AM_ERR_SCHEMA_MISMATCH;
            *out = AM_NIL;
            return AM_OK;
        case SD_BOOL:
            if (tag != AMST_TAG_BOOL || !in_take(w, 1, &p)) return AM_ERR_SCHEMA_MISMATCH;
            if (p[0] > 1U) return AM_ERR_INVALID;
            *out = am_val_from_bool(p[0] == 1U);
            return AM_OK;
        case SD_I59: {
            if (tag != AMST_TAG_I59 || !in_take(w, 8, &p)) return AM_ERR_SCHEMA_MISMATCH;
            int64_t x = am_rd_i64(p);
            if (!am_i_mob_in_range(x)) return AM_ERR_INVALID;
            *out = am_val_from_i59(x);
            return AM_OK;
        }
        case SD_UTF8: {
            if (tag != AMST_TAG_UTF8 || !in_take(w, 4, &p)) return AM_ERR_SCHEMA_MISMATCH;
            uint32_t l = am_rd_u32(p);
            if (!in_take(w, l, &p)) return AM_ERR_INVALID;
            if (!am_utf8_valid(p, l)) return AM_ERR_UTF8;
            *out = am_rt_mk_str(w->ctx, p, l, &err);
            return err;
        }
        case SD_LIST:
        case SD_VEC: {
            if (tag != (t == SD_LIST ? AMST_TAG_LIST : AMST_TAG_VEC) || !in_take(w, 4, &p))
                return AM_ERR_SCHEMA_MISMATCH;
            uint32_t n = am_rd_u32(p);
            if (n > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
            if (n > w->in_len - w->in_pos) return AM_ERR_INVALID;
            AmVal *tmp = sd_alloc_vals(w, n, &err);
            if (err != AM_OK) return err;
            for (uint32_t i = 0; i < n; ++i)
                if ((rc = dec_direct(w, tpos + 1U, depth + 1U, &tmp[i])) != AM_OK) return rc;
            if (t == SD_VEC) { *out = am_rt_mk_vec(w->ctx, tmp, n, &err); return err; }
            AmVal acc = AM_NIL;
            for (uint32_t i = n; i > 0; --i) {
                acc = am_rt_mk_pair(w->ctx, tmp[i - 1U], acc, &err);
                if (err != 0) return err;
            }
            *out = acc;
            return AM_OK;
        }
        case SD_REF:
            return dec_direct_ref(w, tag, tpos, depth, out);
        default:
            return AM_ERR_SCHEMA_MISMATCH;
    }
}

int am_amst_decode_direct(AmExecCtx *ctx, const uint8_t *buf, uint32_t len,
                          const uint8_t *desc, uint32_t desc_len, AmVal *out) {
    if (ctx == NULL || ctx->arena == NULL || desc == NULL || out == NULL) return AM_ERR_INVALID;
    uint64_t sh;
    const uint8_t *edesc;
    uint32_t edl, voff;
    int rc = am_amst_header(buf, len, &sh, &edesc, &edl, &voff);
    if (rc != AM_OK) return rc;
    if (edl != desc_len || am_memcmp(edesc, desc, desc_len) != 0) return AM_ERR_SCHEMA_MISMATCH;
    SdWalk w;
    int root = sd_begin(&w, ctx, desc, desc_len);
    if (root < 0) return root;
    w.in = buf; w.in_len = len; w.in_pos = voff;
    rc = dec_direct(&w, (uint32_t)root, 1U, out);
    return (rc == AM_OK && w.in_pos == len) ? AM_OK : (rc != AM_OK ? rc : AM_ERR_INVALID);
}

static AmVal amst_ctor(SdWalk *w, uint16_t ctor, const AmVal *f, uint32_t n, int *err) {
    return am_rt_mk_struct(w->ctx, am_struct_tag(AM_AMST_TYPE_ID, ctor), f, n, err);
}

static int dec_generic(SdWalk *w, uint32_t depth, AmVal *out) {
    int rc = sd_count_node(w, depth), err = 0;
    if (rc != AM_OK) return rc;
    const uint8_t *p;
    AmVal f[3] = { AM_NIL, AM_NIL, AM_NIL };
    if (!in_take(w, 1, &p)) return AM_ERR_INVALID;
    uint8_t tg = p[0];
    switch (tg) {
        case AMST_TAG_NIL:
            *out = amst_ctor(w, AM_AMST_CTOR_NIL, f, 0, &err);
            return err;
        case AMST_TAG_BOOL:
            if (!in_take(w, 1, &p) || p[0] > 1U) return AM_ERR_INVALID;
            f[0] = am_val_from_bool(p[0] == 1U);
            *out = amst_ctor(w, AM_AMST_CTOR_BOOL, f, 1, &err);
            return err;
        case AMST_TAG_I59: {
            if (!in_take(w, 8, &p)) return AM_ERR_INVALID;
            int64_t x = am_rd_i64(p);
            if (!am_i_mob_in_range(x)) return AM_ERR_INVALID;
            f[0] = am_val_from_i59(x);
            *out = amst_ctor(w, AM_AMST_CTOR_I59, f, 1, &err);
            return err;
        }
        case AMST_TAG_UTF8: {
            if (!in_take(w, 4, &p)) return AM_ERR_INVALID;
            uint32_t l = am_rd_u32(p);
            if (!in_take(w, l, &p)) return AM_ERR_INVALID;
            if (!am_utf8_valid(p, l)) return AM_ERR_UTF8;
            f[0] = am_rt_mk_str(w->ctx, p, l, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, AM_AMST_CTOR_UTF8, f, 1, &err);
            return err;
        }
        case AMST_TAG_LIST:
        case AMST_TAG_VEC: {
            if (!in_take(w, 4, &p)) return AM_ERR_INVALID;
            uint32_t n = am_rd_u32(p);
            if (n > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
            if (n > w->in_len - w->in_pos) return AM_ERR_INVALID;
            AmVal *tmp = sd_alloc_vals(w, n, &err);
            if (err != AM_OK) return err;
            for (uint32_t i = 0; i < n; ++i)
                if ((rc = dec_generic(w, depth + 1U, &tmp[i])) != AM_OK) return rc;
            f[0] = am_rt_mk_vec(w->ctx, tmp, n, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, tg == AMST_TAG_LIST ? AM_AMST_CTOR_LIST : AM_AMST_CTOR_VEC, f, 1, &err);
            return err;
        }
        case AMST_TAG_STRUCT:
        case AMST_TAG_ADT: {
            bool is_st = (tg == AMST_TAG_STRUCT);
            if ((rc = in_name_str(w, &f[0])) != AM_OK) return rc;
            if (!is_st && (rc = in_name_str(w, &f[1])) != AM_OK) return rc;
            if (!in_take(w, 2, &p)) return AM_ERR_INVALID;
            uint16_t fc = am_rd_u16(p);
            if (fc > 255U) return AM_ERR_INVALID;
            AmVal *items = sd_alloc_vals(w, fc, &err);
            if (err != AM_OK) return err;
            for (uint32_t i = 0; i < fc; ++i) {
                AmVal fs = AM_NIL, fv = AM_NIL;
                if (is_st && (rc = in_name_str(w, &fs)) != AM_OK) return rc;
                if ((rc = dec_generic(w, depth + 1U, &fv)) != AM_OK) return rc;
                items[i] = is_st ? am_rt_mk_pair(w->ctx, fs, fv, &err) : fv;
                if (err != 0) return err;
            }
            uint32_t vslot = is_st ? 1U : 2U;
            f[vslot] = am_rt_mk_vec(w->ctx, items, fc, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, is_st ? AM_AMST_CTOR_STRUCT : AM_AMST_CTOR_ADT, f, vslot + 1U, &err);
            return err;
        }
        default:
            return AM_ERR_INVALID;
    }
}

int am_amst_decode_amstval(AmExecCtx *ctx, const uint8_t *buf, uint32_t len, AmVal *out) {
    if (ctx == NULL || ctx->arena == NULL || out == NULL) return AM_ERR_INVALID;
    uint64_t sh;
    const uint8_t *edesc;
    uint32_t edl, voff;
    int rc = am_amst_header(buf, len, &sh, &edesc, &edl, &voff);
    if (rc != AM_OK) return rc;
    SdWalk w;
    am_memset(&w, 0, sizeof(w));
    w.ctx = ctx; w.in = buf; w.in_len = len; w.in_pos = voff;
    rc = dec_generic(&w, 1U, out);
    return (rc == AM_OK && w.in_pos == len) ? AM_OK : (rc != AM_OK ? rc : AM_ERR_INVALID);
}
