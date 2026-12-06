/*
 * ext/mobile/core/am_native_service_val.h -- Portable freestanding flat-JSON
 * pre-parse scanner and common https_url validator shared across iOS, Android,
 * and C11 hosts (ALIEN-UI-DESIGN §2.2.E.4).
 *
 * Zero libc/malloc dependencies. Validates:
 *   1. https_url: <= 2048 B, zero ASCII ctrl/whitespace/backslash, exact
 *      lowercase "https://", authority split at first '/', '?', or '#',
 *      strict lowercase LDH DNS host (>= 2 labels, final TLD starts with
 *      [a-z], rejecting IPv4/IPv6/userinfo/ports), RFC 3986 path/query/frag.
 *   2. Flat 1-level JSON objects (<= 3 string keys): rejects lone UTF-16
 *      surrogates (\uD800..\uDFFF), duplicate decoded keys, unknown keys,
 *      non-string values, non-object roots, and decoded UTF-8 byte lengths
 *      exceeding per-field caps -> AM_ERR_DISPATCH_FAILED (-26).
 */
#ifndef ALIEN_MOBILE_NATIVE_SERVICE_VAL_H
#define ALIEN_MOBILE_NATIVE_SERVICE_VAL_H

#include "am_protocol.h"
#include "am_mem.h"

#ifdef __cplusplus
extern "C" {
#endif

static inline int am_nsv_hex_val(uint8_t c) {
    if (c >= '0' && c <= '9') return (int)(c - '0');
    if (c >= 'a' && c <= 'f') return 10 + (int)(c - 'a');
    if (c >= 'A' && c <= 'F') return 10 + (int)(c - 'A');
    return -1;
}

static inline bool am_nsv_is_url_rest_char(uint8_t c) {
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')) return true;
    switch (c) {
        case '-': case '.': case '_': case '~':
        case '!': case '$': case '&': case '\'': case '(': case ')':
        case '*': case '+': case ',': case ';': case '=':
        case ':': case '@': case '/': case '?': case '#':
            return true;
        default:
            return false;
    }
}

/* Common https_url component grammar (ALIEN-UI-DESIGN §2.2.E.4). */
static inline bool am_https_url_valid(const uint8_t *s, size_t len) {
    if (s == NULL || len < 11U || len > 2048U) return false;
    static const uint8_t pfx[8] = {'h','t','t','p','s',':','/','/'};
    if (am_memcmp(s, pfx, 8U) != 0) return false;
    for (size_t i = 0; i < len; ++i) {
        if (s[i] <= 0x20U || s[i] == 0x7FU || s[i] == '\\') return false;
    }
    size_t auth_start = 8U;
    size_t split = len;
    for (size_t i = auth_start; i < len; ++i) {
        if (s[i] == '/' || s[i] == '?' || s[i] == '#') {
            split = i;
            break;
        }
    }
    size_t auth_len = split - auth_start;
    if (auth_len == 0U || auth_len > 253U) return false;

    /* Validate lowercase ASCII LDH DNS host (>= 2 labels, final label starts with [a-z]). */
    size_t labels = 0, lbl_len = 0, pos = auth_start;
    uint8_t last_lbl_first = 0, prev = 0;
    while (pos < split) {
        uint8_t c = s[pos];
        if (c == '@' || c == ':' || c == '[' || c == ']') return false;
        if (c == '.') {
            if (lbl_len == 0U || lbl_len > 63U || prev == '-') return false;
            labels += 1U;
            lbl_len = 0U;
            pos += 1U;
            continue;
        }
        bool ok = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-';
        if (!ok) return false;
        if (lbl_len == 0U) {
            if (c == '-') return false;
            last_lbl_first = c;
        }
        lbl_len += 1U;
        if (lbl_len > 63U) return false;
        prev = c;
        pos += 1U;
    }
    if (lbl_len == 0U || prev == '-') return false;
    labels += 1U;
    if (labels < 2U) return false;
    if (!(last_lbl_first >= 'a' && last_lbl_first <= 'z')) return false;

    /* Validate path/query/fragment: RFC 3986 chars + valid %HH hex escapes. */
    for (size_t i = split; i < len; ++i) {
        uint8_t c = s[i];
        if (c == '%') {
            if (i + 2U >= len) return false;
            if (am_nsv_hex_val(s[i + 1U]) < 0 || am_nsv_hex_val(s[i + 2U]) < 0) return false;
            i += 2U;
        } else if (!am_nsv_is_url_rest_char(c)) {
            return false;
        }
    }
    return true;
}

static inline size_t am_nsv_skip_ws(const uint8_t *s, size_t len, size_t i) {
    while (i < len && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) i += 1U;
    return i;
}

static inline bool am_nsv_parse_hex4(const uint8_t *s, size_t len, size_t pos, uint32_t *out) {
    if (pos + 4U > len) return false;
    uint32_t v = 0;
    for (size_t i = 0; i < 4U; ++i) {
        int h = am_nsv_hex_val(s[pos + i]);
        if (h < 0) return false;
        v = (v << 4) | (uint32_t)h;
    }
    *out = v;
    return true;
}

static inline bool am_nsv_emit_utf8(uint32_t cp, uint8_t *out, size_t cap, size_t *olen) {
    if (cp <= 0x7FU) {
        if (*olen + 1U > cap) return false;
        out[(*olen)++] = (uint8_t)cp;
    } else if (cp <= 0x7FFU) {
        if (*olen + 2U > cap) return false;
        out[(*olen)++] = (uint8_t)(0xC0U | (cp >> 6));
        out[(*olen)++] = (uint8_t)(0x80U | (cp & 0x3FU));
    } else if (cp <= 0xFFFFU) {
        if (*olen + 3U > cap) return false;
        out[(*olen)++] = (uint8_t)(0xE0U | (cp >> 12));
        out[(*olen)++] = (uint8_t)(0x80U | ((cp >> 6) & 0x3FU));
        out[(*olen)++] = (uint8_t)(0x80U | (cp & 0x3FU));
    } else if (cp <= 0x10FFFFU) {
        if (*olen + 4U > cap) return false;
        out[(*olen)++] = (uint8_t)(0xF0U | (cp >> 18));
        out[(*olen)++] = (uint8_t)(0x80U | ((cp >> 12) & 0x3FU));
        out[(*olen)++] = (uint8_t)(0x80U | ((cp >> 6) & 0x3FU));
        out[(*olen)++] = (uint8_t)(0x80U | (cp & 0x3FU));
    } else {
        return false;
    }
    return true;
}

/* Decode one JSON string literal rejecting unescaped control chars & lone UTF-16 surrogates. */
static inline bool am_nsv_decode_str(const uint8_t *s, size_t len, size_t *io_pos,
                                     uint8_t *out, size_t cap, size_t *out_len) {
    size_t i = *io_pos;
    if (i >= len || s[i] != '"') return false;
    i += 1U;
    size_t ol = 0;
    while (i < len) {
        uint8_t c = s[i++];
        if (c == '"') {
            if (!am_utf8_valid(out, ol)) return false;
            *io_pos = i;
            *out_len = ol;
            return true;
        }
        if (c < 0x20U) return false;
        if (c != '\\') {
            if (ol + 1U > cap) return false;
            out[ol++] = c;
            continue;
        }
        if (i >= len) return false;
        uint8_t e = s[i++];
        uint8_t lit = 0;
        switch (e) {
            case '"':  lit = '"';  break;
            case '\\': lit = '\\'; break;
            case '/':  lit = '/';  break;
            case 'b':  lit = '\b'; break;
            case 'f':  lit = '\f'; break;
            case 'n':  lit = '\n'; break;
            case 'r':  lit = '\r'; break;
            case 't':  lit = '\t'; break;
            case 'u': {
                uint32_t u1 = 0;
                if (!am_nsv_parse_hex4(s, len, i, &u1)) return false;
                i += 4U;
                if (u1 >= 0xDC00U && u1 <= 0xDFFFU) return false; /* lone low surrogate */
                uint32_t cp = u1;
                if (u1 >= 0xD800U && u1 <= 0xDBFFU) {
                    if (i + 6U > len || s[i] != '\\' || s[i + 1U] != 'u') return false;
                    uint32_t u2 = 0;
                    if (!am_nsv_parse_hex4(s, len, i + 2U, &u2)) return false;
                    if (u2 < 0xDC00U || u2 > 0xDFFFU) return false; /* lone high surrogate */
                    i += 6U;
                    cp = 0x10000U + (((u1 - 0xD800U) << 10) | (u2 - 0xDC00U));
                }
                if (cp == 0U) return false;
                if (!am_nsv_emit_utf8(cp, out, cap, &ol)) return false;
                continue;
            }
            default:
                return false;
        }
        if (ol + 1U > cap) return false;
        out[ol++] = lit;
    }
    return false;
}

typedef struct {
    bool    has_title;
    bool    has_text;
    bool    has_url;
    uint8_t title[124];
    size_t  title_len;
    uint8_t text[7808];
    size_t  text_len;
    uint8_t url[2056];
    size_t  url_len;
} AmNativeServiceArgs;

static inline bool am_nsv_streq(const char *a, const char *b) {
    while (*a != '\0' && *b != '\0') {
        if (*a != *b) return false;
        a++; b++;
    }
    return *a == *b;
}

/* Validate a standard v1 AM_EFF_NATIVE service JSON body (native.share,
 * native.clipboard, native.open_url). Returns AM_OK or AM_ERR_DISPATCH_FAILED (-26). */
static inline int am_validate_native_service_json(const char *service_id,
                                                  const uint8_t *body, size_t body_len,
                                                  AmNativeServiceArgs *out) {
    if (service_id == NULL || body == NULL || out == NULL) return AM_ERR_DISPATCH_FAILED;
    am_memset(out, 0, sizeof(*out));
    int svc = 0;
    if (am_nsv_streq(service_id, "native.share")) svc = 1;
    else if (am_nsv_streq(service_id, "native.clipboard")) svc = 2;
    else if (am_nsv_streq(service_id, "native.open_url")) svc = 3;
    else return AM_ERR_DISPATCH_FAILED;

    size_t i = am_nsv_skip_ws(body, body_len, 0U);
    if (i >= body_len || body[i] != '{') return AM_ERR_DISPATCH_FAILED;
    i = am_nsv_skip_ws(body, body_len, i + 1U);
    if (i < body_len && body[i] == '}') {
        i = am_nsv_skip_ws(body, body_len, i + 1U);
        return AM_ERR_DISPATCH_FAILED; /* all 3 schemas require >= 1 key */
    }

    uint32_t seen = 0;
    for (;;) {
        uint8_t key[32];
        size_t klen = 0;
        if (!am_nsv_decode_str(body, body_len, &i, key, sizeof(key), &klen)) {
            return AM_ERR_DISPATCH_FAILED;
        }
        i = am_nsv_skip_ws(body, body_len, i);
        if (i >= body_len || body[i] != ':') return AM_ERR_DISPATCH_FAILED;
        i = am_nsv_skip_ws(body, body_len, i + 1U);

        if (svc == 1 && klen == 5U && am_memcmp(key, "title", 5U) == 0) {
            if ((seen & 1U) != 0U) return AM_ERR_DISPATCH_FAILED;
            seen |= 1U;
            if (!am_nsv_decode_str(body, body_len, &i, out->title, 120U, &out->title_len)) {
                return AM_ERR_DISPATCH_FAILED;
            }
            out->has_title = true;
        } else if ((svc == 1 || svc == 2) && klen == 4U && am_memcmp(key, "text", 4U) == 0) {
            if ((seen & 2U) != 0U) return AM_ERR_DISPATCH_FAILED;
            seen |= 2U;
            size_t cap = (svc == 1) ? 1024U : 7800U;
            if (!am_nsv_decode_str(body, body_len, &i, out->text, cap, &out->text_len)) {
                return AM_ERR_DISPATCH_FAILED;
            }
            if (svc == 2 && out->text_len == 0U) return AM_ERR_DISPATCH_FAILED;
            out->has_text = true;
        } else if ((svc == 1 || svc == 3) && klen == 3U && am_memcmp(key, "url", 3U) == 0) {
            if ((seen & 4U) != 0U) return AM_ERR_DISPATCH_FAILED;
            seen |= 4U;
            if (!am_nsv_decode_str(body, body_len, &i, out->url, 2048U, &out->url_len)) {
                return AM_ERR_DISPATCH_FAILED;
            }
            if (!am_https_url_valid(out->url, out->url_len)) return AM_ERR_DISPATCH_FAILED;
            out->has_url = true;
        } else {
            return AM_ERR_DISPATCH_FAILED;
        }

        i = am_nsv_skip_ws(body, body_len, i);
        if (i >= body_len) return AM_ERR_DISPATCH_FAILED;
        if (body[i] == ',') {
            i = am_nsv_skip_ws(body, body_len, i + 1U);
            continue;
        }
        if (body[i] == '}') {
            i = am_nsv_skip_ws(body, body_len, i + 1U);
            if (i != body_len) return AM_ERR_DISPATCH_FAILED;
            break;
        }
        return AM_ERR_DISPATCH_FAILED;
    }

    if (svc == 1 && !out->has_text && !out->has_url) return AM_ERR_DISPATCH_FAILED;
    if (svc == 2 && !out->has_text) return AM_ERR_DISPATCH_FAILED;
    if (svc == 3 && !out->has_url) return AM_ERR_DISPATCH_FAILED;
    return AM_OK;
}

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_MOBILE_NATIVE_SERVICE_VAL_H */
