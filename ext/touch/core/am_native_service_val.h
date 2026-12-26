/*
 * ext/touch/core/am_native_service_val.h -- Freestanding flat-JSON pre-parse
 * scanner and https_url validator shared across iOS/C11 hosts (Sec 2.2.E.4). The JSON string
 * scanner lives in the iOS leaf, where it reuses the UTF-8 check; the URL and object scanners
 * stay here because moving them grew the dead-stripped release link.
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

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
int64_t am_ios_s_nsv_str(const uint8_t *s, int64_t len, uint8_t *out, int64_t cap, int64_t *io);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif

/* An empty string still succeeds with no output buffer, as it always has. */
AM_NSV_LINK bool am_nsv_decode_str(const uint8_t *s, size_t len, size_t *io_pos,
                                     uint8_t *out, size_t cap, size_t *out_len) {
    if (len > (size_t)INT64_MAX || cap > (size_t)INT64_MAX || *io_pos > (size_t)INT64_MAX) return false;
    int64_t io[2] = { (int64_t)*io_pos, 0 };
    if (!am_ios_s_nsv_str(s, (int64_t)len, out, (int64_t)cap, io)) return false;
    *io_pos = (size_t)io[0]; *out_len = (size_t)io[1]; return true;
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
