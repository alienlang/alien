/* Libc-only JSON roundtrip comparator. The benchmark uses canonical integer
 * lexemes and ASCII object keys; preserve number text rather than converting
 * to a host-specific floating-point representation. */
#ifndef BENCH_JSON_C_H
#define BENCH_JSON_C_H

#include <ctype.h>

typedef struct Json Json;
typedef struct { Buffer key; Json *value; } Item;
struct Json { unsigned char kind; Buffer text; Item *items; size_t count, cap; };
typedef struct { const unsigned char *p, *end; } Parser;

static unsigned char json_peek(const Parser *s) { return s->p < s->end ? *s->p : 0; }
static void json_space(Parser *s) {
    while (s->p < s->end && (*s->p == ' ' || *s->p == '\n' || *s->p == '\t' || *s->p == '\r')) ++s->p;
}
static bool json_take(Parser *s, unsigned char c) {
    if (s->p == s->end || *s->p != c) return false;
    ++s->p;
    return true;
}
static uint32_t json_hex4(Parser *s) {
    uint32_t x = 0;
    for (int i = 0; i < 4; ++i) {
        if (s->p == s->end) fail("truncated JSON escape");
        unsigned char c = *s->p++;
        if (c >= '0' && c <= '9') c -= '0';
        else if (c >= 'a' && c <= 'f') c -= 'a' - 10;
        else if (c >= 'A' && c <= 'F') c -= 'A' - 10;
        else fail("invalid JSON escape");
        x = (x << 4) | c;
    }
    return x;
}
static void json_utf8(Buffer *out, uint32_t cp) {
    unsigned char b[4];
    size_t n;
    if (cp < 128) { b[0] = (unsigned char)cp; n = 1; }
    else if (cp < 2048) { b[0] = 192 | (cp >> 6); n = 2; }
    else if (cp < 65536) { b[0] = 224 | (cp >> 12); n = 3; }
    else { b[0] = 240 | (cp >> 18); n = 4; }
    for (size_t i = 1; i < n; ++i) b[i] = 128 | ((cp >> (6 * (n - i - 1))) & 63);
    append(out, b, n);
}
static Buffer json_string(Parser *s) {
    if (!json_take(s, '"')) fail("expected JSON string");
    Buffer out = {0};
    while (s->p < s->end) {
        const unsigned char *start = s->p;
        while (s->p < s->end && *s->p >= 32 && *s->p != '"' && *s->p != '\\') ++s->p;
        if (s->p != start) append(&out, start, (size_t)(s->p - start));
        if (json_take(s, '"')) return out;
        if (!json_take(s, '\\') || s->p == s->end) fail("invalid JSON string");
        unsigned char c = *s->p++;
        switch (c) {
            case '"': case '\\': case '/': break;
            case 'b': c = '\b'; break;
            case 'f': c = '\f'; break;
            case 'n': c = '\n'; break;
            case 'r': c = '\r'; break;
            case 't': c = '\t'; break;
            case 'u': {
                uint32_t cp = json_hex4(s);
                if (cp >= 0xd800 && cp <= 0xdbff) {
                    if (!json_take(s, '\\') || !json_take(s, 'u')) fail("missing JSON low surrogate");
                    uint32_t lo = json_hex4(s);
                    if (lo < 0xdc00 || lo > 0xdfff) fail("invalid JSON low surrogate");
                    cp = 65536 + ((cp - 0xd800) << 10) + lo - 0xdc00;
                } else if (cp >= 0xdc00 && cp <= 0xdfff) fail("unexpected JSON low surrogate");
                json_utf8(&out, cp);
                continue;
            }
            default: fail("invalid JSON escape");
        }
        append(&out, &c, 1);
    }
    fail("truncated JSON string");
    return out;
}
static void json_digits(Parser *s) {
    if (!isdigit(json_peek(s))) fail("expected JSON digit");
    do { ++s->p; } while (isdigit(json_peek(s)));
}
static void json_literal(Parser *s, Json *v) {
    const unsigned char *start = s->p;
    const char *word = v->kind == 't' ? "true" : v->kind == 'f' ? "false" : v->kind == 'n' ? "null" : NULL;
    if (word) {
        size_t n = strlen(word);
        if ((size_t)(s->end - s->p) < n || memcmp(s->p, word, n)) fail("invalid JSON literal");
        s->p += n;
    } else {
        json_take(s, '-');
        if (!json_take(s, '0')) json_digits(s);
        if (json_take(s, '.')) json_digits(s);
        if (json_take(s, 'e') || json_take(s, 'E')) {
            if (!json_take(s, '+')) json_take(s, '-');
            json_digits(s);
        }
    }
    append(&v->text, start, (size_t)(s->p - start));
}
static int json_key_cmp(const void *pa, const void *pb) {
    const Buffer a = ((const Item *)pa)->key, b = ((const Item *)pb)->key;
    size_t n = a.n < b.n ? a.n : b.n;
    int diff = n ? memcmp(a.p, b.p, n) : 0;
    return diff ? diff : (a.n > b.n) - (a.n < b.n);
}
static Json *json_parse(Parser *s, unsigned depth) {
    if (depth > 128) fail("JSON nesting limit");
    Json *v = alloc(sizeof *v);
    json_space(s);
    *v = (Json){.kind = json_peek(s)};
    bool object = v->kind == '{';
    if (!object && v->kind != '[') {
        if (v->kind == '"') v->text = json_string(s);
        else json_literal(s, v);
        return v;
    }
    const unsigned char close = object ? '}' : ']';
    ++s->p;
    json_space(s);
    if (json_take(s, close)) return v;
    for (;;) {
        if (v->count == v->cap) {
            if (v->cap > SIZE_MAX / sizeof(Item) / 2) fail("JSON size overflow");
            v->cap = v->cap ? v->cap * 2 : 4;
            Item *p = realloc(v->items, v->cap * sizeof *p);
            if (!p) fail("realloc");
            v->items = p;
        }
        Item *item = &v->items[v->count++];
        *item = (Item){0};
        if (object) {
            item->key = json_string(s);
            json_space(s);
            if (!json_take(s, ':')) fail("expected JSON colon");
        }
        item->value = json_parse(s, depth + 1);
        json_space(s);
        if (json_take(s, close)) break;
        if (!json_take(s, ',')) fail("expected JSON comma");
        json_space(s);
    }
    if (object && v->count > 1) {
        qsort(v->items, v->count, sizeof *v->items, json_key_cmp);
        for (size_t i = 1; i < v->count; ++i)
            if (json_key_cmp(&v->items[i - 1], &v->items[i]) == 0) fail("duplicate JSON key");
    }
    return v;
}
static void json_quote(Buffer *out, Buffer s) {
    append(out, "\"", 1);
    size_t start = 0;
    for (size_t i = 0; i < s.n; ++i) {
        unsigned char c = s.p[i];
        if (c >= 32 && c != '"' && c != '\\') continue;
        if (i > start) append(out, s.p + start, i - start);
        switch (c) {
            case '"': append(out, "\\\"", 2); break;
            case '\\': append(out, "\\\\", 2); break;
            case '\b': append(out, "\\b", 2); break;
            case '\f': append(out, "\\f", 2); break;
            case '\n': append(out, "\\n", 2); break;
            case '\r': append(out, "\\r", 2); break;
            case '\t': append(out, "\\t", 2); break;
            default: {
                const char esc[] = {'\\', 'u', '0', '0', hex[c >> 4], hex[c & 15]};
                append(out, esc, sizeof esc);
            }
        }
        start = i + 1;
    }
    if (s.n > start) append(out, s.p + start, s.n - start);
    append(out, "\"", 1);
}
static void json_write(Buffer *out, Json *v) {
    if (v->kind == '"') json_quote(out, v->text);
    else if (v->kind != '{' && v->kind != '[') append(out, v->text.p, v->text.n);
    else {
        const bool object = v->kind == '{';
        append(out, &v->kind, 1);
        for (size_t i = 0; i < v->count; ++i) {
            if (i) append(out, ",", 1);
            if (object) {
                json_quote(out, v->items[i].key);
                append(out, ":", 1);
            }
            json_write(out, v->items[i].value);
        }
        append(out, object ? "}" : "]", 1);
    }
}
static void json_free(Json *v) {
    for (size_t i = 0; i < v->count; ++i) {
        free(v->items[i].key.p);
        json_free(v->items[i].value);
    }
    free(v->items);
    free(v->text.p);
    free(v);
}
static Buffer json_roundtrip(Buffer input) {
    Parser s = {input.p, input.p + input.n};
    Json *v = json_parse(&s, 0);
    json_space(&s);
    if (s.p != s.end) fail("trailing JSON bytes");
    Buffer out = {alloc(input.n), 0, input.n};
    json_write(&out, v);
    json_free(v);
    return out;
}
#endif
