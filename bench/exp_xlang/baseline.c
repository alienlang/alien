/* C11 comparator: libc POSIX ERE, scalar RFC 4648/FIPS 180-4, materialized CSV. */
#define _GNU_SOURCE
#include <regex.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include "sha256_c.h"

typedef struct { unsigned char *p; size_t n, cap; } Buffer;
static const char *hex = "0123456789abcdef";

static void fail(const char *message) { fprintf(stderr, "%s\n", message); exit(EXIT_FAILURE); }

static void *alloc(size_t n) { void *p = malloc(n); if (!p) fail("malloc"); return p; }

static void append(Buffer *b, const void *p, size_t n) {
    if (n == 0) return;
    if (n > SIZE_MAX - b->n) fail("buffer overflow");
    const size_t end = b->n + n;
    if (end > b->cap) {
        size_t cap = b->cap && b->cap <= SIZE_MAX / 2 ? b->cap * 2 : end;
        if (cap < end) cap = end;
        unsigned char *q = realloc(b->p, cap);
        if (!q) fail("realloc");
        b->p = q; b->cap = cap;
    }
    memcpy(b->p + b->n, p, n);
    b->n = end;
}

#include "json_c.h"
#include "uri_c.h"

static Buffer read_input(const char *name) {
    FILE *fp = fopen(name, "rb");
    if (!fp || fseek(fp, 0, SEEK_END)) fail("cannot seek input");
    long n = ftell(fp);
    if (n < 1 || n > 64 * 1024 * 1024 || fseek(fp, 0, SEEK_SET)) fail("invalid fixture size");
    Buffer b = {alloc((size_t)n + 1), (size_t)n, (size_t)n + 1};
    if (fread(b.p, 1, b.n, fp) != b.n || fclose(fp)) fail("cannot read input");
    b.p[b.n] = 0;
    return b;
}

static Buffer regex_spans(Buffer input) {
    static const char *patterns[] = {"literalneedle", "status=(WARN|ERR)", "trace=[A-Z]{2}[0-9]{4}:done"};
    Buffer result = {0};
    for (size_t i = 0; i < sizeof patterns / sizeof patterns[0]; ++i) {
        regex_t re;
        if (regcomp(&re, patterns[i], REG_EXTENDED)) fail("regcomp");
        regmatch_t m = {0, (regoff_t)input.n};
        int status;
        while ((status = regexec(&re, (const char *)input.p, 1, &m, REG_STARTEND)) == 0) {
            char span[64];
            int n = snprintf(span, sizeof span, "%d:%d\n", (int)m.rm_so, (int)m.rm_eo);
            if (n < 0 || (size_t)n >= sizeof span || m.rm_eo <= m.rm_so) fail("invalid regex span");
            append(&result, span, (size_t)n);
            m.rm_so = m.rm_eo; m.rm_eo = (regoff_t)input.n;
        }
        regfree(&re);
        if (status != REG_NOMATCH) fail("regexec");
        append(&result, "|", 1);
    }
    return result;
}

static Buffer base64(Buffer input) {
    static const unsigned char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    unsigned char inverse[256] = {0};
    for (unsigned i = 0; i < 64; ++i) inverse[alphabet[i]] = (unsigned char)i;
    size_t size = (input.n + 2) / 3 * 4;
    Buffer result = {alloc(size), size, size};
    unsigned char *decoded = alloc(input.n);
    for (size_t i = 0, j = 0; i < input.n; i += 3, j += 4) {
        uint32_t word = (uint32_t)input.p[i] << 16;
        if (input.n - i > 1) word |= (uint32_t)input.p[i + 1] << 8;
        if (input.n - i > 2) word |= input.p[i + 2];
        result.p[j] = alphabet[word >> 18];
        result.p[j + 1] = alphabet[(word >> 12) & 63];
        result.p[j + 2] = input.n - i > 1 ? alphabet[(word >> 6) & 63] : '=';
        result.p[j + 3] = input.n - i > 2 ? alphabet[word & 63] : '=';
    }
    for (size_t i = 0, j = 0; i < size; i += 4, j += 3) {
        const unsigned char *p = result.p + i;
        uint32_t word = ((uint32_t)inverse[p[0]] << 18) | ((uint32_t)inverse[p[1]] << 12) |
                        ((uint32_t)inverse[p[2]] << 6) | inverse[p[3]];
        decoded[j] = (unsigned char)(word >> 16);
        if (p[2] != '=') decoded[j + 1] = (unsigned char)(word >> 8);
        if (p[3] != '=') decoded[j + 2] = (unsigned char)word;
    }
    if (memcmp(decoded, input.p, input.n)) fail("base64 roundtrip mismatch");
    free(decoded);
    return result;
}

static size_t csv_field(Buffer input, size_t *pos, unsigned char *cells) {
    size_t i = *pos, n = 0;
    if (i < input.n && input.p[i] == '"') {
        for (++i;;) {
            if (i == input.n) fail("unclosed CSV quote");
            unsigned char c = input.p[i++];
            if (c == '"') {
                if (i == input.n || input.p[i] != '"') break;
                ++i;
            }
            cells[n++] = c;
        }
    } else {
        while (i < input.n && input.p[i] != ',' && input.p[i] != '\n') {
            if (input.p[i] == '"') fail("unexpected CSV quote");
            cells[n++] = input.p[i++];
        }
    }
    *pos = i;
    return n;
}

static Buffer csv_rows(Buffer input, bool verify) {
    Buffer rows = {0}, result = {0};
    unsigned char *cells = alloc(input.n + 1);
    size_t pos = 0, used = 0, count = 0;
    while (pos < input.n) {
        const size_t start = used;
        for (;;) {
            used += csv_field(input, &pos, cells + used);
            cells[used++] = 31;
            if (pos >= input.n) fail("fixture row lacks LF");
            unsigned char c = input.p[pos++];
            if (c == '\n') break;
            if (c != ',') fail("invalid CSV delimiter");
        }
        if (verify || count % 128 == 0) {
            append(&rows, cells + start, used - start);
            append(&rows, "\x1e", 1);
        }
        ++count;
    }
    char header[32];
    int n = snprintf(header, sizeof header, "%zu\n", count);
    if (n < 0 || (size_t)n >= sizeof header) fail("row count overflow");
    append(&result, header, (size_t)n);
    append(&result, rows.p, rows.n);
    free(rows.p); free(cells);
    return result;
}

static Buffer digest(Buffer input, bool hmac) {
    static const unsigned char key[] = "synthetic benchmark key";
    unsigned char hash[32];
    if (hmac) hmac_digest(key, sizeof key - 1, input.p, input.n, hash);
    else sha_digest(NULL, input.p, input.n, hash);
    Buffer result = {alloc(64), 64, 64};
    for (size_t i = 0; i < sizeof hash; ++i) {
        result.p[i * 2] = (unsigned char)hex[hash[i] >> 4];
        result.p[i * 2 + 1] = (unsigned char)hex[hash[i] & 15];
    }
    return result;
}

int main(int argc, char **argv) {
    if (argc != 3 && argc != 4) fail("usage: baseline WORK INPUT [VERIFY_FILE]");
    Buffer input = read_input(argv[2]), out;
    if (!strcmp(argv[1], "json")) out = json_roundtrip(input);
    else if (!strcmp(argv[1], "url")) out = url_lines(input);
    else if (!strcmp(argv[1], "regex")) out = regex_spans(input);
    else if (!strcmp(argv[1], "sha256")) out = digest(input, false);
    else if (!strcmp(argv[1], "hmac")) out = digest(input, true);
    else if (!strcmp(argv[1], "base64")) out = base64(input);
    else if (!strcmp(argv[1], "csv")) out = csv_rows(input, argc == 4);
    else { free(input.p); fail("unknown benchmark"); }
    if (argc == 4) {
        FILE *f = fopen(argv[3], "wb");
        if (!f || fwrite(out.p, 1, out.n, f) != out.n || fclose(f)) fail("cannot write verification output");
    } else {
        printf("%zu:", out.n);
        for (size_t i = 0; i < 64; ++i) printf("%02x", (unsigned)out.p[i * (out.n - 1) / 63]);
        puts(" 0");
    }
    free(input.p); free(out.p);
    return 0;
}
