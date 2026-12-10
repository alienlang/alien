/* Libc-only RFC 3986 reference resolution for the synthetic ASCII workload.
 * Components are preserved verbatim; this is not a URL validator or IDNA lib. */
#ifndef BENCH_URI_C_H
#define BENCH_URI_C_H

typedef struct { const unsigned char *p; size_t n; } Span;
typedef struct { Span scheme, authority, path, query, fragment; } Uri;

static size_t uri_find(Span s, unsigned char c) {
    const unsigned char *p = s.n ? memchr(s.p, c, s.n) : NULL;
    return p ? (size_t)(p - s.p) : s.n;
}
static Span uri_suffix(Span s, size_t n) { return (Span){s.p + n, s.n - n}; }
static bool uri_starts(Span s, const char *prefix, size_t n) {
    return s.n >= n && !memcmp(s.p, prefix, n);
}
static Uri uri_read(Span s) {
    Uri u = {0};
    size_t i = uri_find(s, '#');
    if (i < s.n) { u.fragment = uri_suffix(s, i); s.n = i; }
    i = uri_find(s, '?');
    if (i < s.n) { u.query = uri_suffix(s, i); s.n = i; }
    i = uri_find(s, ':');
    if (i < uri_find(s, '/')) {
        if (!i || !isalpha(s.p[0])) fail("invalid URI scheme");
        for (size_t j = 1; j < i; ++j)
            if (!isalnum(s.p[j]) && s.p[j] != '+' && s.p[j] != '.' && s.p[j] != '-') fail("invalid URI scheme");
        u.scheme = (Span){s.p, i + 1};
        s = uri_suffix(s, i + 1);
    }
    if (uri_starts(s, "//", 2)) {
        i = 2 + uri_find(uri_suffix(s, 2), '/');
        u.authority = (Span){s.p, i};
        s = uri_suffix(s, i);
    }
    u.path = s;
    return u;
}
static void uri_dots(Buffer *out, Span path) {
    const size_t start = out->n;
    while (path.n) {
        if (uri_starts(path, "../", 3)) path = uri_suffix(path, 3);
        else if (uri_starts(path, "./", 2) || uri_starts(path, "/./", 3)) path = uri_suffix(path, 2);
        else if ((path.n == 2 && uri_starts(path, "/.", 2)) || (path.n == 3 && uri_starts(path, "/..", 3)) ||
                 uri_starts(path, "/../", 4)) {
            if (uri_starts(path, "/..", 3)) {
                while (out->n > start && out->p[out->n - 1] != '/') --out->n;
                if (out->n > start) --out->n;
            }
            if (path.n <= 3) { append(out, "/", 1); break; }
            path = uri_suffix(path, 3);
        } else if ((path.n == 1 && path.p[0] == '.') || (path.n == 2 && uri_starts(path, "..", 2))) break;
        else {
            const size_t skip = path.p[0] == '/';
            const size_t n = skip + uri_find(uri_suffix(path, skip), '/');
            append(out, path.p, n);
            path = uri_suffix(path, n);
        }
    }
}
static void uri_resolve(Buffer *out, Uri b, Uri r) {
    if (!b.scheme.n) fail("expected absolute URI base");
    Span scheme = r.scheme.n ? r.scheme : b.scheme;
    bool own = r.scheme.n || r.authority.n;
    Span authority = own ? r.authority : b.authority;
    append(out, scheme.p, scheme.n);
    append(out, authority.p, authority.n);
    Span query = r.query;
    if (own || (r.path.n && r.path.p[0] == '/')) uri_dots(out, r.path);
    else if (!r.path.n) {
        append(out, b.path.p, b.path.n);
        if (!query.n) query = b.query;
    } else {
        Buffer merged = {0};
        size_t i = b.path.n;
        while (i && b.path.p[i - 1] != '/') --i;
        if (b.authority.n && !b.path.n) append(&merged, "/", 1);
        else append(&merged, b.path.p, i);
        append(&merged, r.path.p, r.path.n);
        uri_dots(out, (Span){merged.p, merged.n});
        free(merged.p);
    }
    append(out, query.p, query.n);
    append(out, r.fragment.p, r.fragment.n);
}
static Buffer url_lines(Buffer input) {
    Buffer out = {0};
    Span s = {input.p, input.n};
    while (s.n) {
        const size_t end = uri_find(s, '\n');
        Span line = {s.p, end};
        const size_t split = uri_find(line, '\t');
        if (end == s.n || split == line.n) fail("invalid URI input pair");
        uri_resolve(&out, uri_read((Span){line.p, split}), uri_read(uri_suffix(line, split + 1)));
        append(&out, "\n", 1);
        s = uri_suffix(s, end + 1);
    }
    return out;
}
#endif
