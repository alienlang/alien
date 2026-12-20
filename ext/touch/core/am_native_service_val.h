/*
 * ext/touch/core/am_native_service_val.h -- Freestanding flat-JSON pre-parse
 * scanner and https_url validator shared across iOS/C11 hosts (Sec 2.2.E.4).
 */
#ifndef ALIEN_TOUCH_NATIVE_SERVICE_VAL_H
#define ALIEN_TOUCH_NATIVE_SERVICE_VAL_H

#include "am_protocol.h"
#include "am_mem.h"

#ifdef __cplusplus
extern "C" {
#endif

#if defined(AM_NATIVE_OUTLINE_HELPERS) && (defined(__clang__) || defined(__GNUC__))
#define AM_NSV_LINK __attribute__((noinline, unused)) static
#else
#define AM_NSV_LINK static inline
#endif

static inline int am_nsv_hex(uint8_t c) {
    if (c >= '0' && c <= '9') return (int)(c - '0');
    if (c >= 'a' && c <= 'f') return 10 + (int)(c - 'a');
    if (c >= 'A' && c <= 'F') return 10 + (int)(c - 'A');
    return -1;
}

static inline bool am_nsv_url_rest(uint8_t c) {
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return true;
    switch (c) {
        case '-': case '.': case '_': case '~': case '!': case '$': case '&': case '\'':
        case '(': case ')': case '*': case '+': case ',': case ';': case '=': case ':':
        case '@': case '/': case '?': case '#': return true;
        default: return false;
    }
}

static inline bool am_https_url_valid(const uint8_t *s, size_t len) {
    if (s == NULL || len < 11U || len > 2048U || am_memcmp(s, "https://", 8U) != 0) return false;
    size_t i = 8U, labels = 0, lbl = 0;
    uint8_t last_first = 0, prev = 0;
    for (; i < len; ++i) {
        uint8_t c = s[i];
        if (c == '/' || c == '?' || c == '#') break;
        if (c == '.') {
            if (lbl == 0U || lbl > 63U || prev == '-') return false;
            labels += 1U; lbl = 0U; continue;
        }
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-')) return false;
        if (lbl == 0U) { if (c == '-') return false; last_first = c; }
        if (++lbl > 63U) return false;
        prev = c;
    }
    if (i == 8U || i - 8U > 253U || lbl == 0U || prev == '-' || labels < 1U ||
        last_first < 'a' || last_first > 'z') return false;
    for (; i < len; ++i) {
        if (s[i] == '%') {
            if (i + 2U >= len || am_nsv_hex(s[i + 1U]) < 0 || am_nsv_hex(s[i + 2U]) < 0) return false;
            i += 2U;
        } else if (!am_nsv_url_rest(s[i])) return false;
    }
    return true;
}

static inline size_t am_nsv_ws(const uint8_t *s, size_t len, size_t i) {
    while (i < len && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) i += 1U;
    return i;
}

static inline bool am_nsv_hex4(const uint8_t *s, size_t len, size_t pos, uint32_t *out) {
    if (pos + 4U > len) return false;
    uint32_t v = 0;
    for (size_t i = 0; i < 4U; ++i) {
        int h = am_nsv_hex(s[pos + i]);
        if (h < 0) return false;
        v = (v << 4) | (uint32_t)h;
    }
    *out = v;
    return true;
}

static inline bool am_nsv_emit_utf8(uint32_t cp, uint8_t *out, size_t cap, size_t *olen) {
    uint8_t b[4]; size_t n;
    if (cp <= 0x7FU) { b[0] = (uint8_t)cp; n = 1U; }
    else if (cp <= 0x7FFU) { b[0] = (uint8_t)(0xC0U | (cp >> 6)); b[1] = (uint8_t)(0x80U | (cp & 0x3FU)); n = 2U; }
    else if (cp <= 0xFFFFU) { b[0] = (uint8_t)(0xE0U | (cp >> 12)); b[1] = (uint8_t)(0x80U | ((cp >> 6) & 0x3FU)); b[2] = (uint8_t)(0x80U | (cp & 0x3FU)); n = 3U; }
    else if (cp <= 0x10FFFFU) { b[0] = (uint8_t)(0xF0U | (cp >> 18)); b[1] = (uint8_t)(0x80U | ((cp >> 12) & 0x3FU)); b[2] = (uint8_t)(0x80U | ((cp >> 6) & 0x3FU)); b[3] = (uint8_t)(0x80U | (cp & 0x3FU)); n = 4U; }
    else return false;
    if (*olen + n > cap) return false;
    am_memcpy(out + *olen, b, n);
    *olen += n;
    return true;
}

AM_NSV_LINK bool am_nsv_decode_str(const uint8_t *s, size_t len, size_t *io_pos,
                                     uint8_t *out, size_t cap, size_t *out_len) {
    size_t i = *io_pos, ol = 0;
    if (i >= len || s[i++] != '"') return false;
    while (i < len) {
        uint8_t c = s[i++];
        if (c == '"') { if (!am_utf8_valid(out, ol)) return false; *io_pos = i; *out_len = ol; return true; }
        if (c < 0x20U) return false;
        if (c != '\\') { if (ol >= cap) return false; out[ol++] = c; continue; }
        if (i >= len) return false;
        uint8_t e = s[i++], lit = 0;
        if (e == 'u') {
            uint32_t u1 = 0, u2 = 0, cp;
            if (!am_nsv_hex4(s, len, i, &u1)) return false;
            i += 4U;
            if (u1 >= 0xDC00U && u1 <= 0xDFFFU) return false;
            cp = u1;
            if (u1 >= 0xD800U && u1 <= 0xDBFFU) {
                if (i + 6U > len || s[i] != '\\' || s[i + 1U] != 'u' || !am_nsv_hex4(s, len, i + 2U, &u2) ||
                    u2 < 0xDC00U || u2 > 0xDFFFU) return false;
                i += 6U;
                cp = 0x10000U + (((u1 - 0xD800U) << 10) | (u2 - 0xDC00U));
            }
            if (cp == 0U || !am_nsv_emit_utf8(cp, out, cap, &ol)) return false;
            continue;
        }
        switch (e) {
            case '"': case '\\': case '/': lit = e; break;
            case 'b': lit = '\b'; break; case 'f': lit = '\f'; break;
            case 'n': lit = '\n'; break; case 'r': lit = '\r'; break;
            case 't': lit = '\t'; break; default: return false;
        }
        if (ol >= cap) return false;
        out[ol++] = lit;
    }
    return false;
}

typedef struct {
    bool    has_title, has_text, has_url;
    uint8_t title[124]; size_t title_len;
    uint8_t text[7808]; size_t text_len;
    uint8_t url[2056];  size_t url_len;
} AmNativeServiceArgs;

static inline bool am_nsv_eq(const char *a, const char *b) {
    while (*a && *a == *b) { a++; b++; }
    return *a == *b;
}

AM_NSV_LINK int am_validate_native_service_json(const char *service_id,
                                                  const uint8_t *body, size_t body_len,
                                                  AmNativeServiceArgs *out) {
    if (service_id == NULL || body == NULL || out == NULL) return AM_ERR_DISPATCH_FAILED;
    am_memset(out, 0, sizeof(*out));
    int svc = am_nsv_eq(service_id, "native.share") ? 1
            : am_nsv_eq(service_id, "native.clipboard") ? 2
            : am_nsv_eq(service_id, "native.open_url") ? 3 : 0;
    size_t i = am_nsv_ws(body, body_len, 0U);
    if (svc == 0 || i >= body_len || body[i] != '{') return AM_ERR_DISPATCH_FAILED;
    i = am_nsv_ws(body, body_len, i + 1U);
    if (i < body_len && body[i] == '}') return AM_ERR_DISPATCH_FAILED;
    uint32_t seen = 0;
    for (;;) {
        uint8_t key[32]; size_t klen = 0;
        if (!am_nsv_decode_str(body, body_len, &i, key, sizeof(key), &klen)) return AM_ERR_DISPATCH_FAILED;
        i = am_nsv_ws(body, body_len, i);
        if (i >= body_len || body[i] != ':') return AM_ERR_DISPATCH_FAILED;
        i = am_nsv_ws(body, body_len, i + 1U);
        if (svc == 1 && klen == 5U && am_memcmp(key, "title", 5U) == 0) {
            if ((seen & 1U) || !am_nsv_decode_str(body, body_len, &i, out->title, 120U, &out->title_len))
                return AM_ERR_DISPATCH_FAILED;
            seen |= 1U; out->has_title = true;
        } else if ((svc == 1 || svc == 2) && klen == 4U && am_memcmp(key, "text", 4U) == 0) {
            size_t cap = (svc == 1) ? 1024U : 7800U;
            if ((seen & 2U) || !am_nsv_decode_str(body, body_len, &i, out->text, cap, &out->text_len) ||
                (svc == 2 && out->text_len == 0U)) return AM_ERR_DISPATCH_FAILED;
            seen |= 2U; out->has_text = true;
        } else if ((svc == 1 || svc == 3) && klen == 3U && am_memcmp(key, "url", 3U) == 0) {
            if ((seen & 4U) || !am_nsv_decode_str(body, body_len, &i, out->url, 2048U, &out->url_len) ||
                !am_https_url_valid(out->url, out->url_len)) return AM_ERR_DISPATCH_FAILED;
            seen |= 4U; out->has_url = true;
        } else {
            return AM_ERR_DISPATCH_FAILED;
        }
        i = am_nsv_ws(body, body_len, i);
        if (i >= body_len) return AM_ERR_DISPATCH_FAILED;
        if (body[i] == ',') { i = am_nsv_ws(body, body_len, i + 1U); continue; }
        if (body[i] == '}') { if (am_nsv_ws(body, body_len, i + 1U) != body_len) return AM_ERR_DISPATCH_FAILED; break; }
        return AM_ERR_DISPATCH_FAILED;
    }
    if ((svc == 1 && !out->has_text && !out->has_url) ||
        (svc == 2 && !out->has_text) || (svc == 3 && !out->has_url)) return AM_ERR_DISPATCH_FAILED;
    return AM_OK;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_TOUCH_NATIVE_SERVICE_VAL_H */
