/* In-memory comparator for the netarch fixture dialect: libresolv, libcrypto and libarchive. */
#define _GNU_SOURCE
#include <arpa/nameser.h>
#include <limits.h>
#include <openssl/asn1.h>
#include <openssl/pem.h>
#include <resolv.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/types.h>

#ifdef __has_include
# if __has_include(<archive.h>) && __has_include(<archive_entry.h>)
#  include <archive.h>
#  include <archive_entry.h>
#  define HAVE_ARCHIVE_HEADER 1
# endif
#endif
#ifndef HAVE_ARCHIVE_HEADER
/* Linux libarchive.so.13 C ABI, for systems that ship the runtime without headers. */
struct archive;
struct archive_entry;
extern struct archive *archive_write_new(void);
extern int archive_write_set_format_pax_restricted(struct archive *);
extern int archive_write_set_format_zip(struct archive *);
extern int archive_write_set_format_option(struct archive *, const char *, const char *, const char *);
extern int archive_write_set_bytes_in_last_block(struct archive *, int);
extern int archive_write_open_memory(struct archive *, void *, size_t, size_t *);
extern int archive_write_header(struct archive *, struct archive_entry *);
extern ssize_t archive_write_data(struct archive *, const void *, size_t);
extern int archive_write_close(struct archive *);
extern int archive_write_free(struct archive *);
extern struct archive_entry *archive_entry_new(void);
extern void archive_entry_free(struct archive_entry *);
extern void archive_entry_set_pathname(struct archive_entry *, const char *);
extern void archive_entry_set_filetype(struct archive_entry *, unsigned int);
extern void archive_entry_set_perm(struct archive_entry *, mode_t);
extern void archive_entry_set_size(struct archive_entry *, int64_t);
extern struct archive *archive_read_new(void);
extern int archive_read_support_format_tar(struct archive *);
extern int archive_read_support_format_zip(struct archive *);
extern int archive_read_open_memory(struct archive *, const void *, size_t);
extern int archive_read_next_header(struct archive *, struct archive_entry **);
extern ssize_t archive_read_data(struct archive *, void *, size_t);
extern int archive_read_free(struct archive *);
extern int64_t archive_entry_size(struct archive_entry *);
extern const char *archive_entry_pathname(struct archive_entry *);
# define ARCHIVE_OK 0
# define ARCHIVE_EOF 1
# define AE_IFREG 0100000
#endif

typedef unsigned char Byte;
typedef struct { const Byte *p; size_t n; } Span;
typedef struct { Byte *p; size_t n, cap; } Buf;

static void require(bool ok, const char *message) {
    if (!ok) { fprintf(stderr, "%s\n", message); exit(1); }
}
static void reserve(Buf *out, size_t plus) {
    require(plus <= SIZE_MAX - out->n, "buffer too large");
    size_t need = out->n + plus;
    if (need <= out->cap) return;
    size_t cap = out->cap <= SIZE_MAX / 2 ? 2 * out->cap : need;
    if (cap < need) cap = need;
    Byte *p = realloc(out->p, cap);
    require(p != NULL, "allocating output");
    out->p = p; out->cap = cap;
}
static void add(Buf *out, const void *data, size_t size) {
    if (!size) return;
    reserve(out, size);
    memcpy(out->p + out->n, data, size);
    out->n += size;
}
static void literal(Buf *out, const char *s) { add(out, s, strlen(s)); }
static Span take(Span *s, size_t n) {
    require(n <= s->n, "truncated input");
    Span r = {s->p, n}; s->p += n; s->n -= n;
    return r;
}
static void add_span(Buf *out, Span s) { add(out, s.p, s.n); }
static size_t le32(const Byte *p) {
    return (size_t)p[0] | ((size_t)p[1] << 8) | ((size_t)p[2] << 16) | ((size_t)p[3] << 24);
}
static void put32(Buf *out, size_t n) {
    require(n <= UINT32_MAX, "large frame");
    Byte v[4] = {n, n >> 8, n >> 16, n >> 24};
    add(out, v, 4);
}
static Span framed(Span *s) { size_t n = le32(take(s, 4).p); return take(s, n); }

static void dns_name(Span msg, Span *src, Buf *dst) {
    Byte name[NS_MAXCDNAME];
    require(src->n > 0, "missing DNS name");
    int used = ns_name_unpack(msg.p, msg.p + msg.n, src->p, name, sizeof(name));
    require(used >= 1 && (size_t)used <= src->n, "bad DNS name");
    take(src, (size_t)used);
    size_t n = 0;
    while (n < sizeof(name) && name[n]) n += 1 + name[n];
    require(n < sizeof(name), "long DNS name");
    add(dst, name, n + 1);
}
static void dns_rr(Span msg, Span *src, Buf *dst) {
    Span hdr = take(src, 10);
    unsigned typ = ns_get16(hdr.p);
    Span rdata = take(src, ns_get16(hdr.p + 8));
    add(dst, hdr.p, 8);
    size_t mark = dst->n;
    add(dst, hdr.p + 8, 2);
    if (typ == ns_t_cname || typ == ns_t_soa || typ == ns_t_mx || typ == ns_t_srv) {
        size_t prefix = typ == ns_t_mx ? 2 : typ == ns_t_srv ? 6 : 0;
        add_span(dst, take(&rdata, prefix));
        dns_name(msg, &rdata, dst);
        if (typ == ns_t_soa) { dns_name(msg, &rdata, dst); add_span(dst, take(&rdata, 20)); }
        require(!rdata.n, "bad DNS structured RDATA");
    } else add_span(dst, rdata);
    size_t n = dst->n - mark - 2;
    require(n <= UINT16_MAX, "large RDATA");
    dst->p[mark] = (Byte)(n >> 8); dst->p[mark + 1] = (Byte)n;
}
static void dns(Span msg, Buf *dst) {
    Span src = msg;
    Span hdr = take(&src, 12);
    add_span(dst, hdr);
    for (unsigned section = 0; section < 4; ++section) {
        unsigned count = ns_get16(hdr.p + 4 + 2 * section);
        for (unsigned i = 0; i < count; ++i) {
            dns_name(msg, &src, dst);
            if (!section) add_span(dst, take(&src, 4)); else dns_rr(msg, &src, dst);
        }
    }
    require(!src.n, "trailing DNS data");
}

static void der(Span *src, Buf *dst, unsigned depth) {
    require(depth < 128 && src->n >= 2 && src->n <= LONG_MAX, "bad DER span");
    const Byte *p = src->p;
    long n; int tag, cls;
    int flags = ASN1_get_object(&p, &n, &tag, &cls, (long)src->n);
    require(!(flags & 0x81) && n >= 0 && n <= INT_MAX, "bad DER header");
    take(src, (size_t)(p - src->p));
    Span body = take(src, (size_t)n);
    Byte head[24], *q = head;
    ASN1_put_object(&q, (flags & V_ASN1_CONSTRUCTED) != 0, (int)n, tag, cls);
    add(dst, head, (size_t)(q - head));
    if (flags & V_ASN1_CONSTRUCTED) {
        size_t mark = dst->n;
        while (body.n) der(&body, dst, depth + 1);
        require(dst->n - mark == (size_t)n, "noncanonical fixture DER");
    } else add_span(dst, body);
}
static void asn1(Span src, Buf *dst) {
    require(src.n <= INT_MAX, "large PEM bundle");
    BIO *bio = BIO_new_mem_buf(src.p, (int)src.n);
    BIO *out = BIO_new(BIO_s_mem());
    require(bio && out, "PEM BIO");
    while (BIO_ctrl_pending(bio)) {
        char *label = NULL, *header = NULL; Byte *bytes = NULL; long size = 0;
        require(PEM_read_bio(bio, &label, &header, &bytes, &size) == 1, "PEM read");
        require(size >= 0 && !strcmp(label, "CERTIFICATE") && !*header, "bad PEM headers");
        Span v = {bytes, (size_t)size};
        Buf wire = {0}; der(&v, &wire, 0);
        require(!v.n && PEM_write_bio(out, label, "", wire.p, (long)wire.n) > 0, "PEM write");
        free(wire.p); OPENSSL_free(bytes); OPENSSL_free(header); OPENSSL_free(label);
    }
    char *wire;
    long n = BIO_get_mem_data(out, &wire);
    require(n > 0, "PEM output");
    add(dst, wire, (size_t)n);
    BIO_free(bio); BIO_free(out);
}

static Span line(Span *src) {
    const Byte *e = memmem(src->p, src->n, "\r\n", 2);
    require(e != NULL, "bad HTTP line");
    Span s = take(src, (size_t)(e - src->p)); take(src, 2);
    return s;
}
static size_t chunk_size(Span hex) {
    size_t n = 0;
    require(hex.n > 0 && hex.n <= 7, "bad chunk size");
    for (size_t i = 0; i < hex.n; ++i) {
        Byte c = hex.p[i];
        require((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f'), "bad hex digit");
        n = (n << 4) | (size_t)(c <= '9' ? c - '0' : c - 'a' + 10);
    }
    return n;
}
static void http1(Span src, Buf *dst) {
    Span start = line(&src);
    const Byte *sp1 = memchr(start.p, ' ', start.n);
    require(sp1 != NULL && sp1 != start.p, "missing HTTP first token");
    const Byte *sp2 = memchr(sp1 + 1, ' ', (size_t)(start.p + start.n - sp1 - 1));
    require(sp2 != NULL && sp2 != sp1 + 1 && sp2 + 1 < start.p + start.n, "missing HTTP second token");
    add_span(dst, start); literal(dst, "\r\n");
    bool chunked = false;
    for (;;) {
        Span h = line(&src);
        if (!h.n) break;
        const Byte *colon = memchr(h.p, ':', h.n);
        require(colon != NULL && colon != h.p, "bad HTTP header");
        size_t k = (size_t)(colon - h.p);
        Span v = {colon + 1, h.n - k - 1};
        while (v.n && (v.p[0] == ' ' || v.p[0] == '\t')) take(&v, 1);
        while (v.n && (v.p[v.n - 1] == ' ' || v.p[v.n - 1] == '\t')) --v.n;
        if (k == 17 && !strncasecmp((const char *)h.p, "transfer-encoding", 17)) {
            require(v.n == 7 && !memcmp(v.p, "chunked", 7), "unsupported coding"); chunked = true;
        }
        add(dst, h.p, k); literal(dst, ": "); add_span(dst, v); literal(dst, "\r\n");
    }
    literal(dst, "\r\n");
    if (chunked) {
        Buf body = {0};
        for (;;) {
            size_t n = chunk_size(line(&src));
            add_span(&body, take(&src, n));
            require(line(&src).n == 0, "bad chunk terminator");
            if (!n) break;
        }
        char hex[32]; int n = snprintf(hex, sizeof(hex), "%zx\r\n", body.n);
        require(n > 0 && (size_t)n < sizeof(hex), "encoding chunk length");
        add(dst, hex, (size_t)n); add(dst, body.p, body.n); literal(dst, "\r\n0\r\n\r\n");
        free(body.p);
    }
    require(!src.n, "trailing HTTP bytes");
}

static void archive_ok(int result) { require(result == ARCHIVE_OK, "libarchive error"); }
static void add_entry(struct archive *wr, Span path, Span data) {
    struct archive_entry *entry = archive_entry_new();
    require(entry && path.n < 4096 && data.n <= INT64_MAX, "archive entry");
    char name[4096]; memcpy(name, path.p, path.n); name[path.n] = 0;
    archive_entry_set_pathname(entry, name);
    archive_entry_set_filetype(entry, AE_IFREG);
    archive_entry_set_perm(entry, 0644);
    archive_entry_set_size(entry, (int64_t)data.n);
    archive_ok(archive_write_header(wr, entry));
    require(archive_write_data(wr, data.p, data.n) == (ssize_t)data.n, "archive write data");
    archive_entry_free(entry);
}
static void archive_round(const char *mode, Span src, Buf *dst) {
    bool tar = !strcmp(mode, "tar"), deflate = !strcmp(mode, "zip-deflate");
    require(src.n < 64 * 1024 * 1024, "large archive fixture");
    size_t cap = 2 * src.n + 65536, used = 0;
    Byte *packed = malloc(cap);
    struct archive *wr = archive_write_new();
    require(packed && wr, "archive writer");
    if (tar) archive_ok(archive_write_set_format_pax_restricted(wr));
    else {
        archive_ok(archive_write_set_format_zip(wr));
        archive_ok(archive_write_set_format_option(wr, "zip", "compression", deflate ? "deflate" : "store"));
        if (deflate) archive_ok(archive_write_set_format_option(wr, "zip", "compression-level", "6"));
    }
    archive_ok(archive_write_set_bytes_in_last_block(wr, 1));
    archive_ok(archive_write_open_memory(wr, packed, cap, &used));
    while (src.n) { Span path = framed(&src); add_entry(wr, path, framed(&src)); }
    archive_ok(archive_write_close(wr)); archive_ok(archive_write_free(wr));
    struct archive *rd = archive_read_new(); require(rd != NULL, "archive reader");
    archive_ok(tar ? archive_read_support_format_tar(rd) : archive_read_support_format_zip(rd));
    archive_ok(archive_read_open_memory(rd, packed, used));
    struct archive_entry *entry;
    int status;
    while ((status = archive_read_next_header(rd, &entry)) != ARCHIVE_EOF) {
        archive_ok(status);
        const char *path = archive_entry_pathname(entry);
        int64_t size = archive_entry_size(entry);
        require(path && size >= 0 && size <= UINT32_MAX, "bad archive member");
        put32(dst, strlen(path)); literal(dst, path);
        put32(dst, (size_t)size); reserve(dst, (size_t)size);
        size_t left = (size_t)size;
        while (left) {
            ssize_t n = archive_read_data(rd, dst->p + dst->n, left);
            require(n > 0 && (size_t)n <= left, "short archive member");
            dst->n += (size_t)n; left -= (size_t)n;
        }
    }
    archive_ok(archive_read_free(rd)); free(packed);
}

static Buf read_all(const char *path) {
    FILE *f = fopen(path, "rb"); require(f != NULL, "opening input");
    Buf out = {0}; Byte tmp[65536]; size_t n;
    while ((n = fread(tmp, 1, sizeof(tmp), f))) add(&out, tmp, n);
    require(!ferror(f) && !fclose(f), "reading input"); return out;
}
int main(int argc, char **argv) {
    require(argc == 3 || argc == 4, "usage: baseline MODE INPUT [VERIFY_OUT]");
    const char *mode = argv[1];
    Buf in = read_all(argv[2]), out = {0};
    Span src = {in.p, in.n};
    void (*op)(Span, Buf *) = !strcmp(mode, "dns") ? dns : !strcmp(mode, "asn1") ? asn1
                             : !strcmp(mode, "http1") ? http1 : NULL;
    reserve(&out, in.n);
    if (op) {
        while (src.n) {
            size_t mark = out.n;
            put32(&out, 0); op(framed(&src), &out);
            size_t n = out.n - mark - 4;
            require(n <= UINT32_MAX, "large output frame");
            for (unsigned i = 0; i < 4; ++i) out.p[mark + i] = (Byte)(n >> (8 * i));
        }
    } else {
        require(!strcmp(mode, "tar") || !strcmp(mode, "zip-store") || !strcmp(mode, "zip-deflate"), "unknown workload");
        archive_round(mode, src, &out);
    }
    require(out.n > 0, "empty output");
    if (argc == 4) {
        FILE *f = fopen(argv[3], "wb"); require(f != NULL, "opening verification output");
        require(fwrite(out.p, 1, out.n, f) == out.n && !fclose(f), "writing verification output");
    }
    printf("%zu %u\n", out.n, (unsigned)out.p[out.n / 2]);
    free(in.p); free(out.p); return 0;
}
