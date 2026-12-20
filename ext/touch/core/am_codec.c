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

/* ========================================================================= */
/* AMEV v1                                                                   */
/* ========================================================================= */

static bool amev_kind_has_str(uint8_t kind) {
    return kind == AM_EV_TEXT_CHANGE || kind == AM_EV_EFFECT_RESULT ||
           kind == AM_EV_DEEP_LINK || kind == AM_EV_NATIVE_EVENT;
}

/* Wave 3 per-kind field thresholds (docs/TOUCH-WAVE3.md §A.4). Kept
 * file-local so the admission rule can only move through the single
 * am_amev_decode_profile authority in this file. */
#define AM_WAVE3_SWIPE_MIN_Q4      768       /* 48 pt @ q4 */
#define AM_WAVE3_SWIPE_MAX_ELAPSED 500U      /* milliseconds */
#define AM_WAVE3_REFRESH_MIN_Q4    1024      /* 64 pt @ q4 */
#define AM_WAVE3_DEEP_LINK_MAX     2048U     /* bytes of route path */

/* True iff `ch` is a legal canonical-route byte (ASCII [A-Za-z0-9_-]). A dot,
 * slash, percent escape, query/fragment, or any other byte breaks the
 * segment; the caller handles the top-level `/` separator. */
static bool am_route_segment_byte(uint8_t ch) {
    return (ch >= 'A' && ch <= 'Z') ||
           (ch >= 'a' && ch <= 'z') ||
           (ch >= '0' && ch <= '9') ||
           ch == '_' || ch == '-';
}

/* Validate a Wave 3 DEEP_LINK canonical route path (§A.5.4). The payload is
 * exactly `/` or `/` followed by slash-separated nonempty segments of
 * `[A-Za-z0-9_-]+`, case-sensitive, with no trailing slash (except the bare
 * `/`), no dots, escapes, query, fragment, ports, credentials or implicit
 * canonicalization. Bounded to AM_WAVE3_DEEP_LINK_MAX bytes. */
bool am_deep_link_route_valid(const uint8_t *s, uint32_t len) {
    if (s == NULL || len == 0U || len > AM_WAVE3_DEEP_LINK_MAX) return false;
    if (s[0] != (uint8_t)'/') return false;
    if (len == 1U) return true; /* bare "/" */
    /* Walk slash-separated nonempty segments; every byte after the leading
     * "/" must either open a new segment or extend the current one. */
    uint32_t seg_start = 1U;
    for (uint32_t i = 1U; i < len; ++i) {
        uint8_t c = s[i];
        if (c == (uint8_t)'/') {
            if (i == seg_start) return false; /* empty segment */
            seg_start = i + 1U;
            continue;
        }
        if (!am_route_segment_byte(c)) return false;
    }
    if (seg_start == len) return false; /* trailing slash past the bare "/" */
    return true;
}

bool am_ascii_id_valid(const uint8_t *s, uint32_t len, uint32_t max_len) {
    if (s == NULL || len == 0U || len > max_len) return false;
    for (uint32_t i = 0; i < len; ++i) {
        uint8_t c = s[i];
        bool ok = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ||
                  c == '.' || c == '_' || c == '-';
        if (!ok) return false;
    }
    return true;
}

bool am_bytes_have_nul(const uint8_t *s, uint32_t len) {
    if (s == NULL) return false;
    for (uint32_t i = 0; i < len; ++i) {
        if (s[i] == 0U) return true;
    }
    return false;
}

int am_eff_native_validate_payload(const uint8_t *s, uint32_t len) {
    if (s == NULL || len == 0U) return AM_ERR_INVALID;
    uint32_t lf = len;
    for (uint32_t i = 0; i < len; ++i) {
        if (s[i] == 0x0AU) {
            lf = i;
            break;
        }
    }
    if (lf == len) return AM_ERR_INVALID;
    if (!am_ascii_id_valid(s, lf, AM_NATIVE_EFF_SVC_MAX)) return AM_ERR_INVALID;
    uint32_t blen = len - lf - 1U;
    const uint8_t *body = s + lf + 1U;
    if (blen > AM_NATIVE_EFF_BODY_MAX) return AM_ERR_INVALID;
    if (am_bytes_have_nul(body, blen)) return AM_ERR_INVALID;
    if (!am_utf8_valid(body, blen)) return AM_ERR_UTF8;
    return AM_OK;
}

int am_amev_decode_profile(uint32_t profile, const uint8_t *buf, size_t len, AmEvHdr *hdr,
                           AmEvRec *recs, uint32_t max_recs) {
    if (!am_profile_valid(profile)) return AM_ERR_INVALID;
    if (buf == NULL || hdr == NULL) return AM_ERR_INVALID;
    if (len < AM_AMEV_HDR_SIZE || len > AM_EVENT_BUF_MAX_BYTES) return AM_ERR_INVALID;
    if (am_rd_u32(buf) != AM_MAGIC_AMEV) return AM_ERR_INVALID;
    if (am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_INVALID;
    uint16_t flags = am_rd_u16(buf + 6);
    if ((flags & (uint16_t)~(AM_EV_FLAG_REQUEST_RESET | AM_EV_FLAG_QUARANTINE_ASYNC)) != 0U) {
        return AM_ERR_INVALID;
    }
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
        r->arg1_u = am_rd_u32(p + 24);
        r->arg1 = am_u32_to_i32(r->arg1_u);
        r->arg2 = am_rd_i32(p + 28);
        r->arg3_u = am_rd_u32(p + 32);
        r->arg3 = am_u32_to_i32(r->arg3_u);
        r->arg4_u = am_rd_u32(p + 36);
        r->arg4 = am_u32_to_i32(r->arg4_u);
        r->aux_seq = am_rd_u32(p + 40);
        pos += AM_AMEV_REC_HDR_SIZE;
        if (len - pos < (size_t)r->str_len) return AM_ERR_INVALID;
        r->str = buf + pos;
        pos += r->str_len;
        if (!am_profile_event_admitted(profile, (uint32_t)r->kind)) return AM_ERR_INVALID;
        if (!am_i_mob_in_range(r->arg0)) return AM_ERR_INVALID;
        if (r->str_len != 0U && !amev_kind_has_str(r->kind)) return AM_ERR_INVALID;
        if (!am_utf8_valid(r->str, r->str_len)) return AM_ERR_UTF8;
        if (r->kind != AM_EV_SCROLL && r->kind != AM_EV_VIEWPORT &&
            r->kind != AM_EV_INSETS && r->aux_seq != 0U) {
            return AM_ERR_INVALID;
        }
        switch (r->kind) {
            case AM_EV_VIEWPORT:
                if (r->arg0 < AM_SCALE_Q4_MIN || r->arg0 > AM_SCALE_Q4_MAX) return AM_ERR_INVALID;
                if (r->arg1 < 0 || r->arg2 < 0 || r->arg3 < 0 || r->arg4 < 0) return AM_ERR_INVALID;
                if (r->arg1 > AM_Q4_COORD_MAX || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg3 > AM_Q4_COORD_MAX || r->arg4 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->aux_seq < 1U || r->aux_seq >= AM_ROLLOVER_LIMIT) return AM_ERR_INVALID;
                if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                break;
            case AM_EV_SCROLL:
                if (r->arg0 < 0 || r->arg0 > (int64_t)AM_MAX_LAZY_TOTAL * (int64_t)AM_LAZY_ITEM_H_MAX) {
                    return AM_ERR_INVALID;
                }
                if (r->arg1 < 0) return AM_ERR_INVALID;
                if (r->arg2 < AM_Q4_COORD_MIN || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                break;
            case AM_EV_TOGGLE:
                if (r->arg1 != 0 && r->arg1 != 1) return AM_ERR_INVALID;
                break;
            case AM_EV_PINCH:
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg0 < 16 || r->arg0 > 4096) return AM_ERR_INVALID;
                if (r->arg1 < AM_Q4_COORD_MIN || r->arg1 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg2 < AM_Q4_COORD_MIN || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg4_u > (uint32_t)AM_GEST_PHASE_CANCEL) return AM_ERR_INVALID;
                break;
            case AM_EV_PAN:
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg0 < AM_Q4_COORD_MIN || r->arg0 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg2 < AM_Q4_COORD_MIN || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg4_u > (uint32_t)AM_GEST_PHASE_CANCEL) return AM_ERR_INVALID;
                break;
            case AM_EV_DOUBLE_TAP:
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg0 < AM_Q4_COORD_MIN || r->arg0 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg1_u != 0U || r->arg4_u != 0U) return AM_ERR_INVALID;
                if (r->arg2 < AM_Q4_COORD_MIN || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                break;
            case AM_EV_NATIVE_EVENT:
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg0 < INT64_C(-2147483648) || r->arg0 > INT64_C(2147483647)) return AM_ERR_INVALID;
                if (r->arg4_u != 0U) return AM_ERR_INVALID;
                if (r->str_len > AM_NATIVE_EVENT_STR_MAX) return AM_ERR_INVALID;
                if (am_bytes_have_nul(r->str, r->str_len)) return AM_ERR_INVALID;
                break;
            case AM_EV_LIFECYCLE:
                if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                if (r->arg0 < AM_LIFECYCLE_FOREGROUND || r->arg0 > AM_LIFECYCLE_THEME_DARK) return AM_ERR_INVALID;
                if (r->arg1_u != 0U || r->arg2 != 0 || r->arg4_u != 0U || r->aux_seq != 0U || r->str_len != 0U)
                    return AM_ERR_INVALID;
                break;
            /* Wave 3 record semantics: these kinds are unreachable in
             * AM_PROFILE_LEGACY_V1 (am_profile_event_admitted rejects them
             * above) so the branches gate wave3-v1 and ui-v1 only. */
            case AM_EV_LONG_PRESS:
                /* Legacy accepts LONG_PRESS as a bindable UI event with
                 * nonzero target/handler but no further slot constraints;
                 * keep legacy's permissive shape untouched. Wave 3 and
                 * ui-v1 tighten the record to force a bound target and
                 * forbid stray slot payload bits. */
                if (profile != AM_PROFILE_LEGACY_V1) {
                    if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                    if (r->arg0 != 0 || r->arg1_u != 0U || r->arg2 != 0 || r->arg4_u != 0U) return AM_ERR_INVALID;
                    if (r->str_len != 0U) return AM_ERR_INVALID;
                }
                break;
            case AM_EV_NAV_POP:
                /* Live legacy codec did not reject nonzero target/handler on
                 * NAV_POP; Wave 3 / UI v1 tighten it (§A.4, §A.6 Layer D). */
                if (profile != AM_PROFILE_LEGACY_V1) {
                    if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                    if (r->arg0 != 0 || r->arg2 != 0 || r->arg4_u != 0U) return AM_ERR_INVALID;
                    if (r->str_len != 0U) return AM_ERR_INVALID;
                    /* arg1 carries resulting depth 0..AM_MAX_PRESENT_DEPTH-1. */
                    if (r->arg1 < 0 || r->arg1 >= (int32_t)AM_MAX_PRESENT_DEPTH) return AM_ERR_INVALID;
                }
                break;
            case AM_EV_TIMER:
            case AM_EV_EFFECT_RESULT:
                /* Wave 3 tightens globals to target==0 && handler==0. Legacy
                 * matches live code and only enforces it on VIEWPORT. */
                if (profile != AM_PROFILE_LEGACY_V1) {
                    if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                }
                break;
            case AM_EV_SWIPE: {
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg1 < 1 || r->arg1 > 4) return AM_ERR_INVALID;
                if (r->arg0 < AM_Q4_COORD_MIN || r->arg0 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg2 < AM_Q4_COORD_MIN || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg4_u < 1U || r->arg4_u > AM_WAVE3_SWIPE_MAX_ELAPSED) return AM_ERR_INVALID;
                if (r->str_len != 0U || r->aux_seq != 0U) return AM_ERR_INVALID;
                /* Dominance: a=max(|dx|,|dy|); b=min. Require a>=768, a>=2b.
                 * Use i64 so |INT32_MIN| does not wrap. */
                int64_t adx = r->arg0 < 0 ? -r->arg0 : r->arg0;
                int64_t ady = (int64_t)r->arg2 < 0 ? -(int64_t)r->arg2 : (int64_t)r->arg2;
                int64_t amax = adx > ady ? adx : ady;
                int64_t amin = adx < ady ? adx : ady;
                if (amax < AM_WAVE3_SWIPE_MIN_Q4) return AM_ERR_INVALID;
                if (amax < 2 * amin) return AM_ERR_INVALID;
                /* Sign/axis agreement with direction (1 left, 2 right, 3 up, 4 down). */
                switch (r->arg1) {
                    case 1: if (adx < ady || r->arg0 >= 0) return AM_ERR_INVALID; break;
                    case 2: if (adx < ady || r->arg0 <= 0) return AM_ERR_INVALID; break;
                    case 3: if (ady < adx || r->arg2 >= 0) return AM_ERR_INVALID; break;
                    case 4: if (ady < adx || r->arg2 <= 0) return AM_ERR_INVALID; break;
                    default: return AM_ERR_INVALID;
                }
                break;
            }
            case AM_EV_REFRESH:
                if (r->target_node_id == 0U || r->handler_id == 0U) return AM_ERR_INVALID;
                if (r->arg0 < AM_WAVE3_REFRESH_MIN_Q4 || r->arg0 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg1 != 0 || r->arg2 != 0 || r->arg4_u != 0U) return AM_ERR_INVALID;
                if (r->str_len != 0U || r->aux_seq != 0U) return AM_ERR_INVALID;
                break;
            case AM_EV_INSETS:
                if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                if (r->arg0 != 0) return AM_ERR_INVALID;
                if (r->arg1 < 0 || r->arg1 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg2 < 0 || r->arg2 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg3 < 0 || r->arg3 > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
                if (r->arg4_u != 0U) return AM_ERR_INVALID;
                if (r->str_len != 0U) return AM_ERR_INVALID;
                if (r->aux_seq < 1U || r->aux_seq >= AM_ROLLOVER_LIMIT) return AM_ERR_INVALID;
                break;
            case AM_EV_DEEP_LINK:
                if (r->target_node_id != 0U || r->handler_id != 0U) return AM_ERR_INVALID;
                if (r->arg0 != 0 || r->arg1_u != 0U || r->arg2 != 0) return AM_ERR_INVALID;
                if (r->arg4_u != 0U || r->aux_seq != 0U) return AM_ERR_INVALID;
                if (r->str_len == 0U || r->str_len > AM_WAVE3_DEEP_LINK_MAX) return AM_ERR_INVALID;
                if (!am_deep_link_route_valid(r->str, (uint32_t)r->str_len)) return AM_ERR_INVALID;
                break;
            default:
                break;
        }
    }
    if (pos != len) return AM_ERR_INVALID;
    return AM_OK;
}

int am_amev_decode(const uint8_t *buf, size_t len, AmEvHdr *hdr,
                   AmEvRec *recs, uint32_t max_recs) {
    return am_amev_decode_profile(AM_PROFILE_LEGACY_V1, buf, len, hdr, recs, max_recs);
}

int am_amev_write_header(uint8_t *buf, size_t cap, uint16_t flags, uint32_t view_epoch,
                         uint32_t frame_seq, uint32_t event_count) {
    if (buf == NULL || cap < AM_AMEV_HDR_SIZE) return AM_ERR_INVALID;
    am_wr_u32(buf, AM_MAGIC_AMEV);
    am_wr_u16(buf + 4, AM_PROTO_VERSION);
    am_wr_u16(buf + 6, flags);
    am_wr_u32(buf + 8, view_epoch);
    am_wr_u32(buf + 12, frame_seq);
    am_wr_u32(buf + 16, event_count);
    return (int)AM_AMEV_HDR_SIZE;
}

int am_amev_write_record(uint8_t *buf, size_t cap, const AmEvRec *r) {
    if (buf == NULL || r == NULL || (r->str_len != 0U && r->str == NULL)) return AM_ERR_INVALID;
    size_t need = AM_AMEV_REC_HDR_SIZE + (size_t)r->str_len;
    if (cap < need) return AM_ERR_INVALID;
    buf[0] = r->kind;
    buf[1] = 0;
    am_wr_u16(buf + 2, r->str_len);
    am_wr_u32(buf + 4, r->target_node_id);
    am_wr_u32(buf + 8, r->handler_id);
    am_wr_u32(buf + 12, r->timestamp_ms);
    am_wr_i64(buf + 16, r->arg0);
    am_wr_i32(buf + 24, r->arg1);
    am_wr_i32(buf + 28, r->arg2);
    am_wr_i32(buf + 32, r->arg3);
    am_wr_i32(buf + 36, r->arg4);
    am_wr_u32(buf + 40, r->aux_seq);
    if (r->str_len != 0U) am_memcpy(buf + 44, r->str, r->str_len);
    return (int)need;
}

/* ========================================================================= */
/* AMEF v1                                                                   */
/* ========================================================================= */

void am_amef_begin(AmEfWriter *w, uint8_t *buf, uint32_t cap) {
    w->buf = buf;
    w->cap = cap;
    w->len = AM_AMEF_HDR_SIZE;
    w->count = 0;
}

int am_amef_add(AmEfWriter *w, uint32_t effect_id, uint8_t kind,
                const uint8_t *payload, uint32_t payload_len) {
    _Static_assert(AM_STR_MAX_BYTES <= 0xFFFFU, "AMEF payload length must fit in u16");
    if (payload_len > AM_STR_MAX_BYTES) return AM_ERR_EFFECT_CAP;
    if (w->count >= AM_MAX_EFFECTS_LIVE) return AM_ERR_EFFECT_CAP;
    uint32_t need = 8U + payload_len;
    if (w->buf == NULL || w->len > w->cap || need > w->cap - w->len ||
        (payload_len != 0U && payload == NULL)) return AM_ERR_EFFECT_CAP;
    uint8_t *p = w->buf + w->len;
    am_wr_u32(p, effect_id);
    p[4] = kind;
    p[5] = 0;
    am_wr_u16(p + 6, (uint16_t)payload_len);
    if (payload_len != 0U) am_memcpy(p + 8, payload, payload_len);
    w->len += need;
    w->count += 1U;
    return AM_OK;
}

void am_amef_finish(AmEfWriter *w, uint32_t code_epoch) {
    if (w->buf == NULL || w->cap < AM_AMEF_HDR_SIZE) return;
    am_wr_u32(w->buf, AM_MAGIC_AMEF);
    am_wr_u16(w->buf + 4, AM_PROTO_VERSION);
    am_wr_u16(w->buf + 6, 0);
    am_wr_u32(w->buf + 8, code_epoch);
    am_wr_u32(w->buf + 12, w->count);
}

int am_amef_parse_header(const uint8_t *buf, size_t len, uint32_t *code_epoch, uint32_t *count) {
    if (buf == NULL || code_epoch == NULL || count == NULL ||
        len < AM_AMEF_HDR_SIZE || len > AM_EFFECT_BUF_BYTES) return AM_ERR_INVALID;
    if (am_rd_u32(buf) != AM_MAGIC_AMEF || am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_INVALID;
    if (am_rd_u16(buf + 6) != 0U) return AM_ERR_INVALID;
    *code_epoch = am_rd_u32(buf + 8);
    *count = am_rd_u32(buf + 12);
    if (*count > AM_MAX_EFFECTS_LIVE) return AM_ERR_INVALID;
    size_t pos = AM_AMEF_HDR_SIZE;
    for (uint32_t i = 0; i < *count; ++i) {
        if (len - pos < 8U) return AM_ERR_INVALID;
        if (buf[pos + 5] != 0U) return AM_ERR_INVALID;
        uint16_t pl = am_rd_u16(buf + pos + 6);
        pos += 8U;
        if (len - pos < pl) return AM_ERR_INVALID;
        pos += pl;
    }
    return pos == len ? AM_OK : AM_ERR_INVALID;
}

/* ========================================================================= */
/* AMMQ / AMMR v1 (24-byte naturally aligned headers)                        */
/* ========================================================================= */

int am_ammq_write_header(uint8_t *buf, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t req_count) {
    if (buf == NULL) return AM_ERR_INVALID;
    am_wr_u32(buf, AM_MAGIC_AMMQ);
    am_wr_u16(buf + 4, AM_PROTO_VERSION);
    am_wr_u16(buf + 6, round);
    am_wr_u64(buf + 8, token);
    am_wr_u32(buf + 16, measure_env_gen);
    am_wr_u32(buf + 20, req_count);
    return (int)AM_AMMQ_HDR_SIZE;
}

int am_ammr_parse_header(const uint8_t *buf, size_t len, uint16_t *round, uint64_t *token,
                         uint32_t *measure_env_gen, uint32_t *res_count) {
    if (buf == NULL || round == NULL || token == NULL || measure_env_gen == NULL ||
        res_count == NULL || len < AM_AMMR_HDR_SIZE) return AM_ERR_INVALID;
    if (am_rd_u32(buf) != AM_MAGIC_AMMR || am_rd_u16(buf + 4) != AM_PROTO_VERSION) return AM_ERR_INVALID;
    *round = am_rd_u16(buf + 6);
    *token = am_rd_u64(buf + 8);
    *measure_env_gen = am_rd_u32(buf + 16);
    *res_count = am_rd_u32(buf + 20);
    if (*res_count > AM_MAX_MEASURE_BATCH) return AM_ERR_INVALID;
    if (len != AM_AMMR_HDR_SIZE + 12U * (size_t)(*res_count)) return AM_ERR_INVALID;
    return AM_OK;
}

int am_ammr_write_header(uint8_t *buf, size_t cap, uint16_t round, uint64_t token,
                         uint32_t measure_env_gen, uint32_t res_count) {
    if (buf == NULL || cap < AM_AMMR_HDR_SIZE) return AM_ERR_INVALID;
    am_wr_u32(buf, AM_MAGIC_AMMR);
    am_wr_u16(buf + 4, AM_PROTO_VERSION);
    am_wr_u16(buf + 6, round);
    am_wr_u64(buf + 8, token);
    am_wr_u32(buf + 16, measure_env_gen);
    am_wr_u32(buf + 20, res_count);
    return (int)AM_AMMR_HDR_SIZE;
}

/* ========================================================================= */
/* AMBP v1 writer                                                            */
/* ========================================================================= */

void am_pw_begin(AmPw *w, uint8_t *buf, uint32_t cap, bool count_only) {
    w->buf = buf;
    w->cap = cap;
    w->len = AM_AMBP_HDR_SIZE;
    w->ops = 0;
    w->count_only = count_only;
    w->overflow = cap < AM_AMBP_HDR_SIZE || (!count_only && buf == NULL);
}

/* Reserves n bytes for one op (or op continuation when is_op == false). A buffer writer stops at the
 * first overflow. A count_only writer keeps measuring past it, so len/ops are the exact FULL_RESET
 * totals am_reconcile_emit classifies (§3.1 guard 2: an op-count overflow stays AM_ERR_FRAME_LIMIT). */
static uint8_t *pw_reserve(AmPw *w, uint32_t n, bool is_op) {
    if (w->count_only) {
        uint64_t len = (uint64_t)w->len + n;
        if ((is_op && w->ops >= AM_MAX_PATCH_OPS) || len > w->cap) w->overflow = true;
        w->len = len > 0xFFFFFFFFU ? 0xFFFFFFFFU : (uint32_t)len;
        if (is_op && w->ops != 0xFFFFFFFFU) w->ops += 1U;
        return NULL;
    }
    if (w->overflow) return NULL;
    if (is_op && w->ops >= AM_MAX_PATCH_OPS) {
        w->overflow = true;
        return NULL;
    }
    if (n > w->cap - w->len) {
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

void am_pw_create(AmPw *w, uint32_t id, uint8_t kind) {
    uint8_t *p = pw_reserve(w, 6, true);
    if (p == NULL) return;
    p[0] = AM_BP_CREATE;
    am_wr_u32(p + 1, id);
    p[5] = kind;
}

void am_pw_set_root(AmPw *w, uint32_t id) {
    uint8_t *p = pw_reserve(w, 5, true);
    if (p == NULL) return;
    p[0] = AM_BP_SET_ROOT;
    am_wr_u32(p + 1, id);
}

void am_pw_present_begin(AmPw *w, uint8_t depth, uint32_t total_title_bytes) {
    (void)total_title_bytes;
    uint8_t *p = pw_reserve(w, 2, true);
    if (p == NULL) return;
    p[0] = AM_BP_PRESENT_STACK;
    p[1] = depth;
}

void am_pw_present_entry(AmPw *w, uint32_t screen_id, uint32_t root_id, uint8_t pres_kind,
                         const uint8_t *title, uint16_t title_len) {
    if (w == NULL) return;
    if (title_len != 0U && title == NULL) {
        w->overflow = true;
        return;
    }
    uint8_t *p = pw_reserve(w, 11U + (uint32_t)title_len, false);
    if (p == NULL) return;
    am_wr_u32(p, screen_id);
    am_wr_u32(p + 4, root_id);
    p[8] = pres_kind;
    am_wr_u16(p + 9, title_len);
    if (title_len != 0U) am_memcpy(p + 11, title, title_len);
}

static void pw_two(AmPw *w, uint8_t op, uint32_t a, uint32_t b) {
    uint8_t *p = pw_reserve(w, 9, true);
    if (p == NULL) return;
    p[0] = op;
    am_wr_u32(p + 1, a);
    am_wr_u32(p + 5, b);
}

static void pw_three(AmPw *w, uint8_t op, uint32_t a, uint32_t b, uint32_t c) {
    uint8_t *p = pw_reserve(w, 13, true);
    if (p == NULL) return;
    p[0] = op;
    am_wr_u32(p + 1, a);
    am_wr_u32(p + 5, b);
    am_wr_u32(p + 9, c);
}

void am_pw_remove_child(AmPw *w, uint32_t parent, uint32_t child) {
    pw_two(w, AM_BP_REMOVE_CHILD, parent, child);
}

void am_pw_destroy(AmPw *w, uint32_t id) {
    uint8_t *p = pw_reserve(w, 5, true);
    if (p == NULL) return;
    p[0] = AM_BP_DESTROY;
    am_wr_u32(p + 1, id);
}

void am_pw_move_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx) {
    pw_three(w, AM_BP_MOVE_CHILD, parent, child, idx);
}

void am_pw_insert_child(AmPw *w, uint32_t parent, uint32_t child, uint32_t idx) {
    pw_three(w, AM_BP_INSERT_CHILD, parent, child, idx);
}

void am_pw_set_i32(AmPw *w, uint32_t id, uint16_t prop, int32_t v) {
    uint8_t *p = pw_reserve(w, 11, true);
    if (p == NULL) return;
    p[0] = AM_BP_SET_PROP_I32;
    am_wr_u32(p + 1, id);
    am_wr_u16(p + 5, prop);
    am_wr_i32(p + 7, v);
}

void am_pw_set_str(AmPw *w, uint32_t id, uint16_t prop, const uint8_t *s, uint16_t len) {
    if (w == NULL) return;
    if (len != 0U && s == NULL) {
        w->overflow = true;
        return;
    }
    uint8_t *p = pw_reserve(w, 9U + (uint32_t)len, true);
    if (p == NULL) return;
    p[0] = AM_BP_SET_PROP_STR;
    am_wr_u32(p + 1, id);
    am_wr_u16(p + 5, prop);
    am_wr_u16(p + 7, len);
    if (len != 0U) am_memcpy(p + 9, s, len);
}

void am_pw_unset(AmPw *w, uint32_t id, uint16_t prop) {
    uint8_t *p = pw_reserve(w, 7, true);
    if (p == NULL) return;
    p[0] = AM_BP_UNSET_PROP;
    am_wr_u32(p + 1, id);
    am_wr_u16(p + 5, prop);
}

void am_pw_bind(AmPw *w, uint32_t id, uint8_t ev_kind, uint32_t handler) {
    uint8_t *p = pw_reserve(w, 10, true);
    if (p == NULL) return;
    p[0] = AM_BP_BIND_EVENT;
    am_wr_u32(p + 1, id);
    p[5] = ev_kind;
    am_wr_u32(p + 6, handler);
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

/* IDs are sparse unsigned wire keys; only the producer's counter rolls over. */
static bool bp_node_id(uint32_t id) {
    return id != 0U;
}

int am_ambp_next_op_profile(uint32_t profile, const uint8_t *buf, size_t len,
                            size_t *pos, AmBpOp *op) {
    if (!am_profile_valid(profile)) return AM_ERR_INVALID;
    if (buf == NULL || pos == NULL || op == NULL || len > AM_PATCH_BUF_BYTES) return AM_ERR_INVALID;
    size_t p0 = *pos;
    if (p0 >= len) return AM_ERR_INVALID;
    const uint8_t *p = buf + p0 + 1;
    size_t rem = len - p0 - 1;
    am_memset(op, 0, sizeof(*op));
    op->op = buf[p0];
    size_t need = 0;
    switch (op->op) {
        case AM_BP_CREATE:
            need = 5;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->a = p[4];
            if (!am_profile_view_admitted(profile, op->a)) return AM_ERR_INVALID;
            break;
        case AM_BP_SET_ROOT:
        case AM_BP_DESTROY:
            need = 4;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            if (op->op == AM_BP_SET_ROOT && op->node_id == 0U) goto finish;
            break;
        case AM_BP_PRESENT_STACK: {
            if (rem < 1U) return AM_ERR_INVALID;
            uint32_t depth = p[0];
            if (depth > AM_MAX_PRESENT_DEPTH) return AM_ERR_INVALID;
            op->a = depth;
            need = 1;
            uint32_t screens[AM_MAX_PRESENT_DEPTH], roots[AM_MAX_PRESENT_DEPTH];
            for (uint32_t i = 0; i < depth; ++i) {
                if (rem - need < 11U) return AM_ERR_INVALID;
                uint16_t tl = am_rd_u16(p + need + 9);
                uint8_t pk = p[need + 8];
                /* Screen IDs are app-defined u32 keys (including 0), not node IDs. */
                uint32_t screen = am_rd_u32(p + need), root = am_rd_u32(p + need + 4U);
                if (pk < AM_PRES_NAV || pk > AM_PRES_ALERT || !bp_node_id(root)) return AM_ERR_INVALID;
                for (uint32_t j = 0; j < i; ++j) {
                    if (screens[j] == screen || roots[j] == root) return AM_ERR_INVALID;
                }
                screens[i] = screen;
                roots[i] = root;
                if (rem - need - 11U < tl) return AM_ERR_INVALID;
                if (!am_utf8_valid(p + need + 11, tl)) return AM_ERR_UTF8;
                need += 11U + tl;
            }
            goto finish;
        }
        case AM_BP_REMOVE_CHILD:
            need = 8;
            if (rem < need) return AM_ERR_INVALID;
            op->a = am_rd_u32(p);
            op->b = am_rd_u32(p + 4);
            if (!bp_node_id(op->a) || !bp_node_id(op->b) || op->a == op->b) return AM_ERR_INVALID;
            goto finish;
        case AM_BP_MOVE_CHILD:
        case AM_BP_INSERT_CHILD:
            need = 12;
            if (rem < need) return AM_ERR_INVALID;
            op->a = am_rd_u32(p);
            op->b = am_rd_u32(p + 4);
            op->c = am_rd_u32(p + 8);
            if (!bp_node_id(op->a) || !bp_node_id(op->b) || op->a == op->b || op->c >= AM_MAX_CHILDREN) {
                return AM_ERR_INVALID;
            }
            goto finish;
        case AM_BP_SET_PROP_I32:
            need = 10;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->prop_id = am_rd_u16(p + 4);
            op->i32 = am_rd_i32(p + 6);
            if (!am_profile_prop_i32_admitted(profile, op->prop_id) ||
                !am_prop_i32_valid(op->prop_id, op->i32)) return AM_ERR_INVALID;
            break;
        case AM_BP_SET_PROP_STR:
            need = 8;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->prop_id = am_rd_u16(p + 4);
            op->str_len = am_rd_u16(p + 6);
            if (rem - need < op->str_len) return AM_ERR_INVALID;
            op->str = p + 8;
            need += op->str_len;
            if (!am_profile_prop_str_admitted(profile, op->prop_id)) return AM_ERR_INVALID;
            if (!am_utf8_valid(op->str, op->str_len)) return AM_ERR_UTF8;
            break;
        case AM_BP_UNSET_PROP:
            need = 6;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->prop_id = am_rd_u16(p + 4);
            if (!am_profile_prop_i32_admitted(profile, op->prop_id) &&
                !am_profile_prop_str_admitted(profile, op->prop_id)) return AM_ERR_INVALID;
            break;
        case AM_BP_BIND_EVENT:
            need = 9;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->a = p[4];
            op->b = am_rd_u32(p + 5);
            if (!am_profile_event_admitted(profile, op->a)) return AM_ERR_INVALID;
            break;
        case AM_BP_SET_FRAME:
            need = 20;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->x = am_rd_i32(p + 4);
            op->y = am_rd_i32(p + 8);
            op->w = am_rd_i32(p + 12);
            op->h = am_rd_i32(p + 16);
            if (op->x < AM_Q4_COORD_MIN || op->x > AM_Q4_COORD_MAX ||
                op->y < AM_Q4_COORD_MIN || op->y > AM_Q4_COORD_MAX ||
                op->w < 0 || op->w > AM_Q4_COORD_MAX ||
                op->h < 0 || op->h > AM_Q4_COORD_MAX) return AM_ERR_INVALID;
            break;
        case AM_BP_LIST_WINDOW:
            need = 56;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->list_id = am_rd_u32(p + 4);
            op->total = am_rd_u32(p + 8);
            op->first = am_rd_u32(p + 12);
            op->end = am_rd_u32(p + 16);
            op->item_h = am_rd_i32(p + 20);
            op->content_h = am_rd_i64(p + 24);
            op->origin = am_rd_i64(p + 32);
            op->restore = am_rd_i64(p + 40);
            op->scroll_gen = am_rd_u32(p + 48);
            op->jump_seq = am_rd_u32(p + 52);
            if (op->total > AM_MAX_LAZY_TOTAL || op->item_h < AM_LAZY_ITEM_H_MIN ||
                op->item_h > AM_LAZY_ITEM_H_MAX || op->first > op->end || op->end > op->total ||
                op->end - op->first > AM_MAX_LAZY_ROWS) return AM_ERR_INVALID;
            if (op->content_h != (int64_t)op->total * op->item_h ||
                op->origin != (int64_t)op->first * op->item_h || op->restore < 0 ||
                op->restore > op->content_h || op->scroll_gen >= AM_ROLLOVER_LIMIT ||
                op->list_id == 0U) return AM_ERR_INVALID;
            break;
        case AM_BP_SCROLL_TO:
        case AM_BP_SCROLL_RESTORE:
            need = 16;
            if (rem < need) return AM_ERR_INVALID;
            op->node_id = am_rd_u32(p);
            op->target = am_rd_i64(p + 4);
            op->restore = op->target;
            op->jump_seq = am_rd_u32(p + 12);
            if (op->target < 0) return AM_ERR_INVALID;
            break;
        default:
            return AM_ERR_INVALID;
    }
    if (!bp_node_id(op->node_id)) return AM_ERR_INVALID;
finish:
    op->payload = p;
    op->payload_len = (uint32_t)need;
    *pos = p0 + 1U + need;
    return AM_OK;
}

int am_ambp_next_op(const uint8_t *buf, size_t len, size_t *pos, AmBpOp *op) {
    return am_ambp_next_op_profile(AM_PROFILE_LEGACY_V1, buf, len, pos, op);
}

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

static int sd_name(const uint8_t *d, uint32_t len, uint32_t *pos) {
    if (len - *pos < 2U) return AM_ERR_VERIFY;
    uint16_t nl = am_rd_u16(d + *pos);
    if (nl == 0U || nl > 255U) return AM_ERR_VERIFY;
    if (len - *pos - 2U < nl) return AM_ERR_VERIFY;
    if (!am_utf8_valid(d + *pos + 2U, nl)) return AM_ERR_VERIFY;
    *pos += 2U + nl;
    return AM_OK;
}

/* Iterative texpr skip/validate: LIST/VEC prefixes chain to one leaf. */
static int sd_texpr(const uint8_t *d, uint32_t len, uint32_t *pos, uint32_t type_count,
                    uint32_t depth) {
    for (;;) {
        if (depth > AM_AMST_MAX_DEPTH) return AM_ERR_VERIFY;
        if (*pos >= len) return AM_ERR_VERIFY;
        uint8_t t = d[*pos];
        *pos += 1U;
        switch (t) {
            case SD_NIL: case SD_BOOL: case SD_I59: case SD_UTF8:
                return AM_OK;
            case SD_LIST: case SD_VEC:
                depth += 1U;
                continue;
            case SD_REF: {
                if (len - *pos < 2U) return AM_ERR_VERIFY;
                uint16_t idx = am_rd_u16(d + *pos);
                *pos += 2U;
                return idx < type_count ? AM_OK : AM_ERR_VERIFY;
            }
            default:
                return AM_ERR_VERIFY;
        }
    }
}

static int sd_named(const uint8_t *d, uint32_t len, uint32_t *pos, uint32_t type_count) {
    if (*pos >= len) return AM_ERR_VERIFY;
    uint8_t k = d[*pos];
    *pos += 1U;
    int rc = sd_name(d, len, pos);
    if (rc != AM_OK) return rc;
    if (len - *pos < 2U) return AM_ERR_VERIFY;
    uint16_t cnt = am_rd_u16(d + *pos);
    *pos += 2U;
    if (cnt > 255U) return AM_ERR_VERIFY;
    if (k == SD_STRUCT) {
        for (uint32_t i = 0; i < cnt; ++i) {
            if ((rc = sd_name(d, len, pos)) != AM_OK) return rc;
            if ((rc = sd_texpr(d, len, pos, type_count, 1U)) != AM_OK) return rc;
        }
        return AM_OK;
    }
    if (k == SD_ADT) {
        if (cnt == 0U) return AM_ERR_VERIFY;
        for (uint32_t i = 0; i < cnt; ++i) {
            if ((rc = sd_name(d, len, pos)) != AM_OK) return rc;
            if (len - *pos < 2U) return AM_ERR_VERIFY;
            uint16_t fc = am_rd_u16(d + *pos);
            *pos += 2U;
            if (fc > 255U) return AM_ERR_VERIFY;
            for (uint32_t j = 0; j < fc; ++j) {
                if ((rc = sd_texpr(d, len, pos, type_count, 1U)) != AM_OK) return rc;
            }
        }
        return AM_OK;
    }
    return AM_ERR_VERIFY;
}

int am_schema_check(const uint8_t *desc, uint32_t len) {
    if (desc == NULL || len < 3U || len > AM_SCHEMA_MAX_BYTES) return AM_ERR_VERIFY;
    uint32_t pos = 0;
    uint16_t tc = am_rd_u16(desc);
    pos = 2;
    if (tc > AM_USER_TYPE_ID_MAX) return AM_ERR_VERIFY;
    for (uint32_t i = 0; i < tc; ++i) {
        int rc = sd_named(desc, len, &pos, tc);
        if (rc != AM_OK) return rc;
    }
    int rc = sd_texpr(desc, len, &pos, tc, 1U);
    if (rc != AM_OK) return rc;
    return pos == len ? AM_OK : AM_ERR_VERIFY;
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
    uint32_t pos = 2;
    w->type_count = am_rd_u16(w->d);
    w->types = NULL;
    if (w->type_count != 0U) {
        w->types = (uint32_t *)am_arena_alloc_raw(w->ctx->arena, 4U * (size_t)w->type_count);
        if (w->types == NULL) return AM_ERR_OOM;
    }
    for (uint32_t i = 0; i < w->type_count; ++i) {
        w->types[i] = pos;
        int rc = sd_named(w->d, w->len, &pos, w->type_count);
        if (rc != AM_OK) return rc;
    }
    return (int)pos; /* root texpr offset */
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
static bool sd_skip_name_checked(const uint8_t *d, uint32_t len, uint32_t *pos) {
    if (len - *pos < 2U) return false;
    uint16_t nl = am_rd_u16(d + *pos);
    if (len - *pos - 2U < nl) return false;
    *pos += 2U + (uint32_t)nl;
    return true;
}

/* Bounded offset-only index walk for already-validated dev slot descriptors. */
int am_sd_index(AmExecCtx *ctx, const uint8_t *desc, uint32_t desc_len,
                uint32_t **out_types, uint32_t *out_type_count) {
    if (ctx == NULL || ctx->arena == NULL || desc == NULL ||
        out_types == NULL || out_type_count == NULL) return AM_ERR_INVALID;
    if (desc_len < 3U || desc_len > AM_SCHEMA_MAX_BYTES) return AM_ERR_VERIFY;
    uint32_t pos = 2U;
    uint16_t tc = am_rd_u16(desc);
    if (tc > AM_USER_TYPE_ID_MAX) return AM_ERR_VERIFY;
    uint32_t *types = NULL;
    if (tc != 0U) {
        types = (uint32_t *)am_arena_alloc_raw(ctx->arena, 4U * (size_t)tc);
        if (types == NULL) return AM_ERR_OOM;
    }
    for (uint32_t i = 0; i < tc; ++i) {
        if (pos >= desc_len) return AM_ERR_VERIFY;
        types[i] = pos;
        uint8_t k = desc[pos++];
        if (!sd_skip_name_checked(desc, desc_len, &pos)) return AM_ERR_VERIFY;
        if (desc_len - pos < 2U) return AM_ERR_VERIFY;
        uint16_t cnt = am_rd_u16(desc + pos);
        pos += 2U;
        if (k == SD_STRUCT) {
            for (uint32_t j = 0; j < cnt; ++j) {
                if (!sd_skip_name_checked(desc, desc_len, &pos)) return AM_ERR_VERIFY;
                if (sd_texpr(desc, desc_len, &pos, tc, 1U) != AM_OK) return AM_ERR_VERIFY;
            }
        } else if (k == SD_ADT) {
            for (uint32_t c = 0; c < cnt; ++c) {
                if (!sd_skip_name_checked(desc, desc_len, &pos)) return AM_ERR_VERIFY;
                if (desc_len - pos < 2U) return AM_ERR_VERIFY;
                uint16_t fc = am_rd_u16(desc + pos);
                pos += 2U;
                for (uint32_t x = 0; x < fc; ++x) {
                    if (sd_texpr(desc, desc_len, &pos, tc, 1U) != AM_OK) return AM_ERR_VERIFY;
                }
            }
        } else {
            return AM_ERR_VERIFY;
        }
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
    uint8_t t = w->d[tpos];
    switch (t) {
        case SD_NIL:
            if (v != AM_NIL) return AM_ERR_SCHEMA_MISMATCH;
            return st_u8(w, AMST_TAG_NIL);
        case SD_BOOL:
            if (!am_val_is_bool(v)) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_BOOL)) != AM_OK) return rc;
            return st_u8(w, v == AM_TRUE ? 1U : 0U);
        case SD_I59: {
            int64_t x;
            if (!am_val_get_i64(v, &x)) return AM_ERR_SCHEMA_MISMATCH;
            uint8_t b[9];
            b[0] = AMST_TAG_I59;
            am_wr_i64(b + 1, x);
            return st_put(w, b, 9);
        }
        case SD_UTF8: {
            const uint8_t *s;
            uint32_t l;
            if (!am_val_get_str(w->ctx, v, &s, &l)) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_UTF8)) != AM_OK) return rc;
            if ((rc = st_u32(w, l)) != AM_OK) return rc;
            return st_put(w, s, l);
        }
        case SD_LIST: {
            uint32_t count = 0;
            AmVal cur = v;
            while (cur != AM_NIL) {
                AmPairObj *pr = (AmPairObj *)am_val_obj(w->ctx, cur, AM_TAG_PAIR);
                if (pr == NULL) return AM_ERR_SCHEMA_MISMATCH;
                count += 1U;
                if (count > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
                cur = pr->cdr;
            }
            if ((rc = st_u8(w, AMST_TAG_LIST)) != AM_OK) return rc;
            if ((rc = st_u32(w, count)) != AM_OK) return rc;
            cur = v;
            while (cur != AM_NIL) {
                AmPairObj *pr = (AmPairObj *)am_val_obj(w->ctx, cur, AM_TAG_PAIR);
                rc = enc_val(w, pr->car, tpos + 1U, depth + 1U);
                if (rc != AM_OK) return rc;
                cur = pr->cdr;
            }
            return AM_OK;
        }
        case SD_VEC: {
            AmVal *el;
            uint32_t n;
            if (!am_val_get_vec(w->ctx, v, &el, &n)) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_VEC)) != AM_OK) return rc;
            if ((rc = st_u32(w, n)) != AM_OK) return rc;
            for (uint32_t i = 0; i < n; ++i) {
                rc = enc_val(w, el[i], tpos + 1U, depth + 1U);
                if (rc != AM_OK) return rc;
            }
            return AM_OK;
        }
        case SD_REF: {
            uint16_t idx = am_rd_u16(w->d + tpos + 1U);
            uint32_t toff = w->types[idx];
            AmStructObj *so = (AmStructObj *)am_val_obj(w->ctx, v, AM_TAG_STRUCT);
            if (so == NULL || (so->type_tag >> 16) != (uint32_t)idx + 1U) return AM_ERR_SCHEMA_MISMATCH;
            AmVal *f = am_struct_fields(so);
            if (w->d[toff] == SD_STRUCT) {
                if ((so->type_tag & 0xFFFFU) != 0U) return AM_ERR_SCHEMA_MISMATCH;
                uint32_t pos = sd_skip_name(w->d, toff + 1U);
                uint16_t fc = am_rd_u16(w->d + pos);
                pos += 2U;
                if (so->field_count != fc) return AM_ERR_SCHEMA_MISMATCH;
                if ((rc = st_u8(w, AMST_TAG_STRUCT)) != AM_OK) return rc;
                if ((rc = st_name_at(w, toff + 1U)) != AM_OK) return rc;
                if ((rc = st_u16(w, fc)) != AM_OK) return rc;
                for (uint32_t i = 0; i < fc; ++i) {
                    if ((rc = st_name_at(w, pos)) != AM_OK) return rc;
                    pos = sd_skip_name(w->d, pos);
                    if ((rc = enc_val(w, f[i], pos, depth + 1U)) != AM_OK) return rc;
                    pos = sd_skip_texpr(w, pos);
                }
                return AM_OK;
            }
            uint32_t noff, fc, foff;
            if (!sd_adt_ctor(w, toff, so->type_tag & 0xFFFFU, &noff, &fc, &foff)) {
                return AM_ERR_SCHEMA_MISMATCH;
            }
            if (so->field_count != fc) return AM_ERR_SCHEMA_MISMATCH;
            if ((rc = st_u8(w, AMST_TAG_ADT)) != AM_OK) return rc;
            if ((rc = st_name_at(w, toff + 1U)) != AM_OK) return rc;
            if ((rc = st_name_at(w, noff)) != AM_OK) return rc;
            if ((rc = st_u16(w, (uint16_t)fc)) != AM_OK) return rc;
            for (uint32_t i = 0; i < fc; ++i) {
                if ((rc = enc_val(w, f[i], foff, depth + 1U)) != AM_OK) return rc;
                foff = sd_skip_texpr(w, foff);
            }
            return AM_OK;
        }
        default:
            return AM_ERR_SCHEMA_MISMATCH;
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

static int dec_direct(SdWalk *w, uint32_t tpos, uint32_t depth, AmVal *out) {
    int rc = sd_count_node(w, depth);
    if (rc != AM_OK) return rc;
    const uint8_t *p;
    if (!in_take(w, 1, &p)) return AM_ERR_INVALID;
    uint8_t tag = p[0];
    uint8_t t = w->d[tpos];
    int err = 0;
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
            if (tag != (t == SD_LIST ? AMST_TAG_LIST : AMST_TAG_VEC) || !in_take(w, 4, &p)) {
                return AM_ERR_SCHEMA_MISMATCH;
            }
            uint32_t n = am_rd_u32(p);
            if (n > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
            /* Every element occupies at least its 1-byte tag, so a count above
             * the remaining input can never decode; reject it before sizing
             * the scratch array from an attacker-controlled count (R15 H-6). */
            if (n > w->in_len - w->in_pos) return AM_ERR_INVALID;
            AmVal *tmp = NULL;
            if (n != 0U) {
                tmp = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)n);
                if (tmp == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < n; ++i) {
                rc = dec_direct(w, tpos + 1U, depth + 1U, &tmp[i]);
                if (rc != AM_OK) return rc;
            }
            if (t == SD_VEC) {
                *out = am_rt_mk_vec(w->ctx, tmp, n, &err);
                return err;
            }
            AmVal acc = AM_NIL;
            for (uint32_t i = n; i > 0; --i) {
                acc = am_rt_mk_pair(w->ctx, tmp[i - 1U], acc, &err);
                if (err != 0) return err;
            }
            *out = acc;
            return AM_OK;
        }
        case SD_REF: {
            uint16_t idx = am_rd_u16(w->d + tpos + 1U);
            uint32_t toff = w->types[idx];
            const uint8_t *nm;
            uint16_t nl;
            AmVal *fields = NULL;
            if (w->d[toff] == SD_STRUCT) {
                if (tag != AMST_TAG_STRUCT) return AM_ERR_SCHEMA_MISMATCH;
                if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
                if (!name_eq_desc(w, toff + 1U, nm, nl)) return AM_ERR_SCHEMA_MISMATCH;
                uint32_t pos = sd_skip_name(w->d, toff + 1U);
                uint16_t fc = am_rd_u16(w->d + pos);
                pos += 2U;
                if (!in_take(w, 2, &p) || am_rd_u16(p) != fc) return AM_ERR_SCHEMA_MISMATCH;
                /* Size the field scratch to this struct only (none when it has
                 * no fields): a fixed 255-slot buffer per node exhausted the
                 * arena on a few thousand small structs (R15 H-6). */
                if (fc != 0U) {
                    fields = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)fc);
                    if (fields == NULL) return AM_ERR_OOM;
                }
                for (uint32_t i = 0; i < fc; ++i) {
                    if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
                    if (!name_eq_desc(w, pos, nm, nl)) return AM_ERR_SCHEMA_MISMATCH;
                    pos = sd_skip_name(w->d, pos);
                    rc = dec_direct(w, pos, depth + 1U, &fields[i]);
                    if (rc != AM_OK) return rc;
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
            uint32_t found = 0xFFFFFFFFU, noff = 0, fc = 0, foff = 0;
            for (uint32_t c = 0; c < cc; ++c) {
                if (!sd_adt_ctor(w, toff, c, &noff, &fc, &foff)) return AM_ERR_SCHEMA_MISMATCH;
                if (name_eq_desc(w, noff, cn, cl)) {
                    found = c;
                    break;
                }
            }
            if (found == 0xFFFFFFFFU) return AM_ERR_SCHEMA_MISMATCH;
            if (!in_take(w, 2, &p) || am_rd_u16(p) != fc) return AM_ERR_SCHEMA_MISMATCH;
            /* Exact per-constructor field scratch; nullary constructors need
             * none (R15 H-6). */
            if (fc != 0U) {
                fields = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)fc);
                if (fields == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < fc; ++i) {
                rc = dec_direct(w, foff, depth + 1U, &fields[i]);
                if (rc != AM_OK) return rc;
                foff = sd_skip_texpr(w, foff);
            }
            *out = am_rt_mk_struct(w->ctx, am_struct_tag((uint16_t)(idx + 1U), (uint16_t)found),
                                   fields, fc, &err);
            return err;
        }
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
    w.in = buf;
    w.in_len = len;
    w.in_pos = voff;
    rc = dec_direct(&w, (uint32_t)root, 1U, out);
    if (rc != AM_OK) return rc;
    return w.in_pos == len ? AM_OK : AM_ERR_INVALID;
}

static AmVal amst_ctor(SdWalk *w, uint16_t ctor, const AmVal *f, uint32_t n, int *err) {
    return am_rt_mk_struct(w->ctx, am_struct_tag(AM_AMST_TYPE_ID, ctor), f, n, err);
}

static int dec_generic(SdWalk *w, uint32_t depth, AmVal *out) {
    int rc = sd_count_node(w, depth);
    if (rc != AM_OK) return rc;
    const uint8_t *p;
    int err = 0;
    AmVal f[3] = { AM_NIL, AM_NIL, AM_NIL };
    if (!in_take(w, 1, &p)) return AM_ERR_INVALID;
    switch (p[0]) {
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
            uint8_t tg = p[0];
            if (!in_take(w, 4, &p)) return AM_ERR_INVALID;
            uint32_t n = am_rd_u32(p);
            if (n > AM_AMST_MAX_NODES) return AM_ERR_STATE_TOO_LARGE;
            if (n > w->in_len - w->in_pos) return AM_ERR_INVALID;
            AmVal *tmp = NULL;
            if (n != 0U) {
                tmp = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)n);
                if (tmp == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < n; ++i) {
                if ((rc = dec_generic(w, depth + 1U, &tmp[i])) != AM_OK) return rc;
            }
            f[0] = am_rt_mk_vec(w->ctx, tmp, n, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, tg == AMST_TAG_LIST ? AM_AMST_CTOR_LIST : AM_AMST_CTOR_VEC, f, 1, &err);
            return err;
        }
        case AMST_TAG_STRUCT: {
            const uint8_t *nm;
            uint16_t nl;
            if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
            f[0] = am_rt_mk_str(w->ctx, nm, nl, &err);
            if (err != 0) return err;
            if (!in_take(w, 2, &p)) return AM_ERR_INVALID;
            uint16_t fc = am_rd_u16(p);
            if (fc > 255U) return AM_ERR_INVALID;
            AmVal *pairs = NULL;
            if (fc != 0U) {
                pairs = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)fc);
                if (pairs == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < fc; ++i) {
                const uint8_t *fnm;
                uint16_t fnl;
                AmVal fv;
                if (!in_name(w, &fnm, &fnl)) return AM_ERR_INVALID;
                AmVal fs = am_rt_mk_str(w->ctx, fnm, fnl, &err);
                if (err != 0) return err;
                if ((rc = dec_generic(w, depth + 1U, &fv)) != AM_OK) return rc;
                pairs[i] = am_rt_mk_pair(w->ctx, fs, fv, &err);
                if (err != 0) return err;
            }
            f[1] = am_rt_mk_vec(w->ctx, pairs, fc, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, AM_AMST_CTOR_STRUCT, f, 2, &err);
            return err;
        }
        case AMST_TAG_ADT: {
            const uint8_t *nm;
            uint16_t nl;
            if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
            f[0] = am_rt_mk_str(w->ctx, nm, nl, &err);
            if (err != 0) return err;
            if (!in_name(w, &nm, &nl)) return AM_ERR_INVALID;
            f[1] = am_rt_mk_str(w->ctx, nm, nl, &err);
            if (err != 0) return err;
            if (!in_take(w, 2, &p)) return AM_ERR_INVALID;
            uint16_t fc = am_rd_u16(p);
            if (fc > 255U) return AM_ERR_INVALID;
            AmVal *vals = NULL;
            if (fc != 0U) {
                vals = (AmVal *)am_arena_alloc_raw(w->ctx->arena, 8U * (size_t)fc);
                if (vals == NULL) return AM_ERR_OOM;
            }
            for (uint32_t i = 0; i < fc; ++i) {
                if ((rc = dec_generic(w, depth + 1U, &vals[i])) != AM_OK) return rc;
            }
            f[2] = am_rt_mk_vec(w->ctx, vals, fc, &err);
            if (err != 0) return err;
            *out = amst_ctor(w, AM_AMST_CTOR_ADT, f, 3, &err);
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
    w.ctx = ctx;
    w.in = buf;
    w.in_len = len;
    w.in_pos = voff;
    rc = dec_generic(&w, 1U, out);
    if (rc != AM_OK) return rc;
    return w.in_pos == len ? AM_OK : AM_ERR_INVALID;
}
