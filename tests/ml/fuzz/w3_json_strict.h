/* tests/ml/fuzz/w3_json_strict.h -- strict RFC 8259 JSON parser for the alien-ml-rt libFuzzer harnesses.
 *
 * Builds a small tree so harnesses can check structure and round-trip decoded strings. Rejects: invalid UTF-8
 * (overlongs, surrogates, > U+10FFFF, truncated sequences), unescaped bytes < 0x20, bad escapes, lone or
 * misordered UTF-16 surrogate escapes, NaN/Infinity/leading '+'/leading zeros/bare '.' numbers, duplicate object
 * keys, nesting deeper than 64, and anything but whitespace after the top-level value.
 * lenient_utf8 = true accepts raw bytes >= 0x80 that are not valid UTF-8 (everything else stays strict); harnesses
 * use it only for names that cannot reach the daemon, so structural damage is still caught.
 */
#ifndef W3_JSON_STRICT_H
#define W3_JSON_STRICT_H

#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The validator is test infrastructure: keep libFuzzer's coverage feedback (and its cost) on the code under test. */
#if defined(__clang__)
#define WJ_FN static __attribute__((no_sanitize("coverage"), unused))
#else
#define WJ_FN static __attribute__((unused))
#endif

enum { WJ_NULL, WJ_TRUE, WJ_FALSE, WJ_NUM, WJ_STR, WJ_ARR, WJ_OBJ };

typedef struct WjNode {
    int type;
    double num;
    bool is_int;    /* number literal had no fraction/exponent */
    char *str;      /* decoded string (WJ_STR), NUL-free unless has_nul */
    size_t str_len;
    bool has_nul;
    struct WjNode **kids;   /* array elements or object values */
    char **keys;            /* object keys (decoded) */
    size_t *key_lens;
    size_t n, cap;
} WjNode;

typedef struct {
    const unsigned char *s;
    size_t n, i;
    int depth;
    bool lenient_utf8;
    const char *err;
    size_t err_at;
} WjParser;

WJ_FN void wj_free(WjNode *v) {
    if (!v) return;
    for (size_t i = 0; i < v->n; ++i) {
        wj_free(v->kids[i]);
        if (v->keys) free(v->keys[i]);
    }
    free(v->kids);
    free(v->keys);
    free(v->key_lens);
    free(v->str);
    free(v);
}

WJ_FN bool wj_fail(WjParser *p, const char *why) {
    if (!p->err) {
        p->err = why;
        p->err_at = p->i;
    }
    return false;
}

WJ_FN void wj_ws(WjParser *p) {
    while (p->i < p->n && (p->s[p->i] == ' ' || p->s[p->i] == '\t' || p->s[p->i] == '\n' || p->s[p->i] == '\r'))
        p->i++;
}

/* Length of the valid UTF-8 sequence at s[0..n), or 0. */
WJ_FN size_t wj_utf8_len(const unsigned char *s, size_t n) {
    unsigned c = s[0];
    if (c < 0x80) return 1;
    size_t need;
    unsigned lo = 0x80, hi = 0xbf;
    if (c >= 0xc2 && c <= 0xdf) need = 2;
    else if (c == 0xe0) { need = 3; lo = 0xa0; }
    else if (c >= 0xe1 && c <= 0xec) need = 3;
    else if (c == 0xed) { need = 3; hi = 0x9f; }
    else if (c >= 0xee && c <= 0xef) need = 3;
    else if (c == 0xf0) { need = 4; lo = 0x90; }
    else if (c >= 0xf1 && c <= 0xf3) need = 4;
    else if (c == 0xf4) { need = 4; hi = 0x8f; }
    else return 0;
    if (n < need) return 0;
    if (s[1] < lo || s[1] > hi) return 0;
    for (size_t k = 2; k < need; ++k)
        if ((s[k] & 0xc0) != 0x80) return 0;
    return need;
}

WJ_FN bool wj_utf8_valid(const unsigned char *s, size_t n) {
    for (size_t i = 0; i < n;) {
        size_t l = wj_utf8_len(s + i, n - i);
        if (!l) return false;
        i += l;
    }
    return true;
}

WJ_FN void wj_put(char **b, size_t *len, size_t *cap, const void *src, size_t k) {
    if (*len + k + 1 > *cap) {
        size_t nc = (*cap ? *cap * 2 : 64);
        while (nc < *len + k + 1) nc *= 2;
        char *nb = (char *)realloc(*b, nc);
        if (!nb) abort();
        *b = nb;
        *cap = nc;
    }
    memcpy(*b + *len, src, k);
    *len += k;
    (*b)[*len] = '\0';
}

WJ_FN void wj_put_cp(char **b, size_t *len, size_t *cap, uint32_t cp) {
    unsigned char u[4];
    size_t k;
    if (cp < 0x80) { u[0] = (unsigned char)cp; k = 1; }
    else if (cp < 0x800) { u[0] = (unsigned char)(0xc0 | (cp >> 6)); u[1] = (unsigned char)(0x80 | (cp & 0x3f)); k = 2; }
    else if (cp < 0x10000) {
        u[0] = (unsigned char)(0xe0 | (cp >> 12)); u[1] = (unsigned char)(0x80 | ((cp >> 6) & 0x3f));
        u[2] = (unsigned char)(0x80 | (cp & 0x3f)); k = 3;
    } else {
        u[0] = (unsigned char)(0xf0 | (cp >> 18)); u[1] = (unsigned char)(0x80 | ((cp >> 12) & 0x3f));
        u[2] = (unsigned char)(0x80 | ((cp >> 6) & 0x3f)); u[3] = (unsigned char)(0x80 | (cp & 0x3f)); k = 4;
    }
    wj_put(b, len, cap, u, k);
}

WJ_FN int wj_hex4(WjParser *p) {
    if (p->i + 4 > p->n) return -1;
    int v = 0;
    for (int k = 0; k < 4; ++k) {
        unsigned c = p->s[p->i + (size_t)k];
        int d = (c >= '0' && c <= '9') ? (int)(c - '0') : (c >= 'a' && c <= 'f') ? (int)(c - 'a' + 10)
              : (c >= 'A' && c <= 'F') ? (int)(c - 'A' + 10) : -1;
        if (d < 0) return -1;
        v = v * 16 + d;
    }
    p->i += 4;
    return v;
}

WJ_FN bool wj_string(WjParser *p, char **out, size_t *out_len, bool *has_nul) {
    if (p->i >= p->n || p->s[p->i] != '"') return wj_fail(p, "expected string");
    p->i++;
    char *b = NULL;
    size_t len = 0, cap = 0;
    *has_nul = false;
    wj_put(&b, &len, &cap, "", 0);
    for (;;) {
        if (p->i >= p->n) { free(b); return wj_fail(p, "unterminated string"); }
        unsigned c = p->s[p->i];
        if (c == '"') { p->i++; break; }
        if (c < 0x20) { free(b); return wj_fail(p, "unescaped control character in string"); }
        if (c == '\\') {
            p->i++;
            if (p->i >= p->n) { free(b); return wj_fail(p, "truncated escape"); }
            unsigned e = p->s[p->i++];
            char ch;
            switch (e) {
                case '"': ch = '"'; break;
                case '\\': ch = '\\'; break;
                case '/': ch = '/'; break;
                case 'b': ch = '\b'; break;
                case 'f': ch = '\f'; break;
                case 'n': ch = '\n'; break;
                case 'r': ch = '\r'; break;
                case 't': ch = '\t'; break;
                case 'u': {
                    int u = wj_hex4(p);
                    if (u < 0) { free(b); return wj_fail(p, "bad \\u escape"); }
                    uint32_t cp = (uint32_t)u;
                    if (cp >= 0xdc00 && cp <= 0xdfff) { free(b); return wj_fail(p, "lone low surrogate escape"); }
                    if (cp >= 0xd800 && cp <= 0xdbff) {
                        if (p->i + 2 > p->n || p->s[p->i] != '\\' || p->s[p->i + 1] != 'u') {
                            free(b);
                            return wj_fail(p, "lone high surrogate escape");
                        }
                        p->i += 2;
                        int lo = wj_hex4(p);
                        if (lo < 0xdc00 || lo > 0xdfff) { free(b); return wj_fail(p, "high surrogate without low"); }
                        cp = 0x10000 + ((cp - 0xd800) << 10) + ((uint32_t)lo - 0xdc00);
                    }
                    if (cp == 0) *has_nul = true;
                    wj_put_cp(&b, &len, &cap, cp);
                    continue;
                }
                default: free(b); return wj_fail(p, "bad escape");
            }
            wj_put(&b, &len, &cap, &ch, 1);
            continue;
        }
        if (c < 0x80) {
            wj_put(&b, &len, &cap, &p->s[p->i], 1);
            p->i++;
            continue;
        }
        size_t l = wj_utf8_len(p->s + p->i, p->n - p->i);
        if (!l) {
            if (!p->lenient_utf8) { free(b); return wj_fail(p, "invalid UTF-8 in string"); }
            l = 1;
        }
        wj_put(&b, &len, &cap, p->s + p->i, l);
        p->i += l;
    }
    *out = b;
    *out_len = len;
    return true;
}

WJ_FN bool wj_number(WjParser *p, WjNode *v) {
    size_t st = p->i;
    if (p->i < p->n && p->s[p->i] == '-') p->i++;
    if (p->i >= p->n) return wj_fail(p, "truncated number");
    if (p->s[p->i] == '0') {
        p->i++;
    } else if (p->s[p->i] >= '1' && p->s[p->i] <= '9') {
        while (p->i < p->n && p->s[p->i] >= '0' && p->s[p->i] <= '9') p->i++;
    } else {
        return wj_fail(p, "bad number (NaN/Inf/sign/leading char)");
    }
    v->is_int = true;
    if (p->i < p->n && p->s[p->i] == '.') {
        p->i++;
        v->is_int = false;
        if (p->i >= p->n || p->s[p->i] < '0' || p->s[p->i] > '9') return wj_fail(p, "bad fraction");
        while (p->i < p->n && p->s[p->i] >= '0' && p->s[p->i] <= '9') p->i++;
    }
    if (p->i < p->n && (p->s[p->i] == 'e' || p->s[p->i] == 'E')) {
        p->i++;
        v->is_int = false;
        if (p->i < p->n && (p->s[p->i] == '+' || p->s[p->i] == '-')) p->i++;
        if (p->i >= p->n || p->s[p->i] < '0' || p->s[p->i] > '9') return wj_fail(p, "bad exponent");
        while (p->i < p->n && p->s[p->i] >= '0' && p->s[p->i] <= '9') p->i++;
    }
    char tmp[512];
    size_t k = p->i - st;
    if (k >= sizeof(tmp)) {
        v->num = (p->s[st] == '-') ? -HUGE_VAL : HUGE_VAL; /* still a valid literal; harnesses flag it */
    } else {
        memcpy(tmp, p->s + st, k);
        tmp[k] = '\0';
        v->num = strtod(tmp, NULL);
    }
    v->type = WJ_NUM;
    return true;
}

WJ_FN WjNode *wj_value(WjParser *p);

WJ_FN bool wj_push(WjNode *v, WjNode *kid, char *key, size_t key_len) {
    if (v->n == v->cap) {
        size_t nc = v->cap ? v->cap * 2 : 8;
        WjNode **nk = (WjNode **)realloc(v->kids, nc * sizeof(*nk));
        if (!nk) abort();
        v->kids = nk;
        if (v->type == WJ_OBJ) {
            char **nkeys = (char **)realloc(v->keys, nc * sizeof(*nkeys));
            size_t *nl = (size_t *)realloc(v->key_lens, nc * sizeof(*nl));
            if (!nkeys || !nl) abort();
            v->keys = nkeys;
            v->key_lens = nl;
        }
        v->cap = nc;
    }
    v->kids[v->n] = kid;
    if (v->type == WJ_OBJ) {
        v->keys[v->n] = key;
        v->key_lens[v->n] = key_len;
    }
    v->n++;
    return true;
}

WJ_FN WjNode *wj_value(WjParser *p) {
    wj_ws(p);
    if (p->i >= p->n) { wj_fail(p, "expected value"); return NULL; }
    WjNode *v = (WjNode *)calloc(1, sizeof(*v));
    if (!v) abort();
    unsigned c = p->s[p->i];
    if (c == '{' || c == '[') {
        if (++p->depth > 64) { wj_fail(p, "nesting too deep"); free(v); return NULL; }
        v->type = c == '{' ? WJ_OBJ : WJ_ARR;
        p->i++;
        wj_ws(p);
        unsigned close = c == '{' ? '}' : ']';
        if (p->i < p->n && p->s[p->i] == close) {
            p->i++;
            p->depth--;
            return v;
        }
        for (;;) {
            char *key = NULL;
            size_t key_len = 0;
            if (v->type == WJ_OBJ) {
                wj_ws(p);
                bool nul;
                if (!wj_string(p, &key, &key_len, &nul)) { wj_free(v); return NULL; }
                for (size_t k = 0; k < v->n; ++k) {
                    if (v->key_lens[k] == key_len && memcmp(v->keys[k], key, key_len) == 0) {
                        free(key);
                        wj_fail(p, "duplicate object key");
                        wj_free(v);
                        return NULL;
                    }
                }
                wj_ws(p);
                if (p->i >= p->n || p->s[p->i] != ':') { free(key); wj_fail(p, "expected ':'"); wj_free(v); return NULL; }
                p->i++;
            }
            WjNode *kid = wj_value(p);
            if (!kid) { free(key); wj_free(v); return NULL; }
            wj_push(v, kid, key, key_len);
            wj_ws(p);
            if (p->i < p->n && p->s[p->i] == ',') { p->i++; continue; }
            if (p->i < p->n && p->s[p->i] == close) { p->i++; break; }
            wj_fail(p, "expected ',' or container close");
            wj_free(v);
            return NULL;
        }
        p->depth--;
        return v;
    }
    if (c == '"') {
        v->type = WJ_STR;
        if (!wj_string(p, &v->str, &v->str_len, &v->has_nul)) { free(v); return NULL; }
        return v;
    }
    if (p->n - p->i >= 4 && memcmp(p->s + p->i, "true", 4) == 0) { v->type = WJ_TRUE; p->i += 4; return v; }
    if (p->n - p->i >= 5 && memcmp(p->s + p->i, "false", 5) == 0) { v->type = WJ_FALSE; p->i += 5; return v; }
    if (p->n - p->i >= 4 && memcmp(p->s + p->i, "null", 4) == 0) { v->type = WJ_NULL; p->i += 4; return v; }
    if (!wj_number(p, v)) { free(v); return NULL; }
    return v;
}

/* Parses one complete document; on failure returns NULL and sets *err / *err_at. */
WJ_FN WjNode *wj_parse(const void *buf, size_t n, bool lenient_utf8, const char **err, size_t *err_at) {
    WjParser p = {.s = (const unsigned char *)buf, .n = n, .lenient_utf8 = lenient_utf8};
    WjNode *v = wj_value(&p);
    if (v) {
        wj_ws(&p);
        if (p.i != p.n) {
            wj_fail(&p, "trailing garbage after the top-level value");
            wj_free(v);
            v = NULL;
        }
    }
    if (!v) {
        if (err) *err = p.err ? p.err : "parse error";
        if (err_at) *err_at = p.err_at;
    }
    return v;
}

WJ_FN WjNode *wj_get(const WjNode *o, const char *key) {
    if (!o || o->type != WJ_OBJ) return NULL;
    size_t kl = strlen(key);
    for (size_t i = 0; i < o->n; ++i)
        if (o->key_lens[i] == kl && memcmp(o->keys[i], key, kl) == 0) return o->kids[i];
    return NULL;
}

/* Self-test vectors: each must be rejected (strict mode). Run once from LLVMFuzzerInitialize. */
WJ_FN void wj_selftest(void) {
    static const char *const bad[] = {
        "", " ", "nul", "[1,]", "{\"a\":1,}", "{\"a\" 1}", "[NaN]", "[nan]", "[Infinity]", "[-Infinity]", "[inf]",
        "[+1]", "[01]", "[1.]", "[.5]", "[1e]", "[1e+]", "[-]", "\"\\x\"", "\"\\u12\"", "\"\\uZZZZ\"",
        "\"\\ud800\"", "\"\\udc00\"", "\"\\ud800\\u0041\"", "\"a\x01\"", "\"\x1f\"", "\"\xc0\xaf\"", "\"\xe0\x80\xaf\"",
        "\"\xed\xa0\x80\"", "\"\xf4\x90\x80\x80\"", "\"\xf5\x80\x80\x80\"", "\"\xc3\"", "\"\xe2\x82\"", "\"\x80\"",
        "\"\xff\"", "{} x", "[] []", "{\"a\":1,\"a\":2}", "\"abc", "[1 2]", "tru", "{1:2}",
    };
    for (size_t i = 0; i < sizeof(bad) / sizeof(*bad); ++i) {
        WjNode *v = wj_parse(bad[i], strlen(bad[i]), false, NULL, NULL);
        if (v) {
            fprintf(stderr, "w3_json_strict selftest: accepted invalid vector %zu: %s\n", i, bad[i]);
            abort();
        }
    }
    static const char *const good[] = {
        "{}", "[]", "0", "-0", "1.5e-3", "\"\\ud83d\\ude00\"", "\"\xf0\x9f\x98\x80\"", "\"\x7f\"",
        "{\"a\":[1,{\"b\":null}],\"c\":\"\\u0000\"}\n", "\"\\\"\\\\\\/\\b\\f\\n\\r\\t\"", "1E+2",
    };
    for (size_t i = 0; i < sizeof(good) / sizeof(*good); ++i) {
        WjNode *v = wj_parse(good[i], strlen(good[i]), false, NULL, NULL);
        if (!v) {
            fprintf(stderr, "w3_json_strict selftest: rejected valid vector %zu: %s\n", i, good[i]);
            abort();
        }
        wj_free(v);
    }
}

#endif /* W3_JSON_STRICT_H */
