/* Independent C -O3 rank BPE baseline: PCRE2 UCP/JIT splits, hash lookup, pthread batch. */
#define _POSIX_C_SOURCE 200809L
#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static const char pattern[] = "'(?i:[sdmt]|ll|ve|re)|[^\\r\\n\\p{L}\\p{N}]?+\\p{L}++|\\p{N}{1,3}+| ?[^\\s\\p{L}\\p{N}]++[\\r\\n]*+|\\s++$|\\s*[\\r\\n]|\\s+(?!\\S)|\\s";
enum { capacity = 1 << 18, documents = 64, corpus_bytes = 4 << 20 };
static struct token { unsigned char *bytes; uint32_t len, id; } table[capacity], by_id[capacity];
static struct doc { const unsigned char *s; uint32_t len, *ids, used; } docs[documents];
static uint32_t longest;
static pcre2_code *splitter;
static pthread_barrier_t ready;

static void fail(const char *what) { fprintf(stderr, "%s\n", what); exit(1); }
static uint32_t hash(const unsigned char *s, uint32_t n) {
    uint32_t h = 2166136261u;
    for (uint32_t i = 0; i < n; i++) h = (h ^ s[i]) * 16777619u;
    return (h ^ (h >> 16)) & (capacity - 1);
}
static struct token *slot(const unsigned char *s, uint32_t n) {
    uint32_t at = hash(s, n);
    while (table[at].bytes && (table[at].len != n || memcmp(table[at].bytes, s, n))) at = (at + 1) & (capacity - 1);
    return &table[at];
}
static uint32_t rank(const unsigned char *s, uint32_t n) {
    if (n > longest) return UINT32_MAX;
    const struct token *t = slot(s, n);
    return t->bytes ? t->id : UINT32_MAX;
}
static unsigned char *read_all(const char *dir, const char *name, size_t *n) {
    char file[4096];
    if (snprintf(file, sizeof file, "%s/%s", dir, name) >= (int)sizeof file) fail("path too long");
    FILE *f = fopen(file, "rb");
    if (!f || fseek(f, 0, SEEK_END)) fail(file);
    long size = ftell(f);
    if (size < 0 || fseek(f, 0, SEEK_SET)) fail(file);
    *n = (size_t)size;
    unsigned char *data = malloc(*n + 1);
    if (!data || fread(data, 1, *n, f) != *n) fail(file);
    fclose(f);
    data[*n] = 0;
    return data;
}
static uint32_t u32(const unsigned char *s) {
    return (uint32_t)s[0] | (uint32_t)s[1] << 8 | (uint32_t)s[2] << 16 | (uint32_t)s[3] << 24;
}
static void load_ranks(unsigned char *raw) {
    static const char base64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (unsigned char *p = raw; *p; ) {
        unsigned char *start = p, *out = p;
        uint32_t bits = 0, count = 0;
        for (; *p != ' '; p++) {
            if (*p == '=') continue;
            const char *c = strchr(base64, *p);
            if (!*p || !c) fail("invalid Base64");
            bits = (bits << 6) | (uint32_t)(c - base64);
            count += 6;
            if (count >= 8) { count -= 8; *out++ = (unsigned char)(bits >> count); }
        }
        char *rest;
        unsigned long id = strtoul((char *)p + 1, &rest, 10);
        if (id >= capacity || *rest != '\n') fail("bad rank");
        uint32_t n = (uint32_t)(out - start);
        if (n > longest) longest = n;
        struct token *t = slot(start, n);
        if (t->bytes) fail("duplicate rank");
        *t = (struct token){start, n, (uint32_t)id};
        by_id[id] = *t;
        p = (unsigned char *)rest + 1;
    }
}
static uint32_t piece(const unsigned char *s, uint32_t n, uint32_t *out) {
    uint32_t id = rank(s, n);
    if (id != UINT32_MAX) { *out = id; return 1; }
    uint32_t local[512], *mem = n < 256 ? local : malloc((2 * n + 1) * sizeof *mem);
    if (!mem) fail("allocation failed");
    uint32_t *ends = mem, *rules = mem + n + 1;
    for (uint32_t i = 0; i <= n; i++) ends[i] = i;
    for (uint32_t i = 0; i + 1 < n; i++) rules[i] = rank(s + i, 2);
    uint32_t used = n;
    for (;;) {
        uint32_t best = UINT32_MAX, left = 0;
        for (uint32_t i = 0; i + 1 < used; i++) if (rules[i] < best) { best = rules[i]; left = i; }
        if (best == UINT32_MAX) break;
        --used;
        memmove(ends + left + 1, ends + left + 2, (used - left) * sizeof *ends);
        if (left + 1 < used) {
            memmove(rules + left, rules + left + 1, (used - left - 1) * sizeof *rules);
            rules[left] = rank(s + ends[left], ends[left + 2] - ends[left]);
        }
        if (left) rules[left - 1] = rank(s + ends[left - 1], ends[left + 1] - ends[left - 1]);
    }
    for (uint32_t i = 0; i < used; i++) out[i] = rank(s + ends[i], ends[i + 1] - ends[i]);
    if (mem != local) free(mem);
    return used;
}
static void encode(struct doc *d, pcre2_match_data *md) {
    uint32_t used = 0, i = 0;
    while (i < d->len) {
        if (pcre2_match(splitter, d->s, d->len, i, PCRE2_NO_UTF_CHECK | PCRE2_ANCHORED, md, NULL) < 0) fail("no anchored match");
        PCRE2_SIZE *v = pcre2_get_ovector_pointer(md);
        if (v[0] != i || v[1] <= i) fail("empty or non-anchored match");
        used += piece(d->s + i, (uint32_t)v[1] - i, d->ids + used);
        i = (uint32_t)v[1];
    }
    d->used = used;
}
struct worker { unsigned first, step; };
static void *work(void *arg) {
    struct worker *w = arg;
    pcre2_match_data *md = pcre2_match_data_create_from_pattern(splitter, NULL);
    if (!md) fail("match data allocation failed");
    if (w->step > 1) pthread_barrier_wait(&ready);
    for (unsigned i = w->first; i < documents; i += w->step) encode(&docs[i], md);
    pcre2_match_data_free(md);
    return NULL;
}
static double seconds(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (double)t.tv_sec + (double)t.tv_nsec * 1e-9;
}
static FILE *output(const char *dir, const char *name, int cores) {
    char file[4096];
    if (snprintf(file, sizeof file, "%s/%s-%d.ids", dir, name, cores) >= (int)sizeof file) fail("path too long");
    FILE *f = fopen(file, "wb");
    if (!f) fail(file);
    return f;
}
static void decode(const char *dir, int verify) {
    uint32_t *ids = malloc(1000000 * sizeof *ids);
    unsigned char *out = malloc(1000000 * (size_t)longest);
    if (!ids || !out || !docs[0].used) fail("decode setup failed");
    for (unsigned i = 0; i < 1000000; i++) ids[i] = docs[0].ids[i % docs[0].used];
    unsigned char *p = out;
    double start = seconds();
    for (unsigned i = 0; i < 1000000; i++) {
        struct token t = by_id[ids[i]];
        memcpy(p, t.bytes, t.len);
        p += t.len;
    }
    double end = seconds();
    if (verify) {
        FILE *f = output(dir, "c-decode", 1);
        if (fwrite(out, 1, (size_t)(p - out), f) != (size_t)(p - out) || fclose(f)) fail("decode write failed");
    } else printf("%.6f\n", (double)(p - out) / (1e6 * (end - start)));
    free(out);
    free(ids);
}
int main(int argc, char **argv) {
    if (argc != 4) fail("usage: c-arm <directory> <1|8> <verify|time|decode|verify-decode>");
    int cores = atoi(argv[2]);
    if (cores != 1 && cores != 8) fail("invalid core count");
    size_t n;
    load_ranks(read_all(argv[1], "cl100k.tiktoken", &n));
    const unsigned char *s = read_all(argv[1], "corpus.bin", &n);
    if (n != corpus_bytes + documents * 4) fail("invalid corpus size");
    for (unsigned i = 0; i < documents; i++) {
        uint32_t len = u32(s);
        docs[i] = (struct doc){s + 4, len, malloc(len * sizeof(uint32_t)), 0};
        if (!docs[i].ids || len != 65536) fail("invalid document");
        s += 4 + len;
    }
    int err;
    PCRE2_SIZE off;
    splitter = pcre2_compile((PCRE2_SPTR)pattern, PCRE2_ZERO_TERMINATED, PCRE2_UTF | PCRE2_UCP, &err, &off, NULL);
    if (!splitter || pcre2_jit_compile(splitter, PCRE2_JIT_COMPLETE)) fail("PCRE2 JIT compile failed");
    if (strstr(argv[3], "decode")) {
        pcre2_match_data *md = pcre2_match_data_create_from_pattern(splitter, NULL);
        encode(&docs[0], md);
        pcre2_match_data_free(md);
        decode(argv[1], !strcmp(argv[3], "verify-decode"));
        return 0;
    }
    pthread_t threads[8];
    struct worker workers[8];
    if (cores > 1 && pthread_barrier_init(&ready, NULL, (unsigned)cores + 1)) fail("barrier init failed");
    for (int i = 0; i < cores; i++) {
        workers[i] = (struct worker){(unsigned)i, (unsigned)cores};
        if (cores > 1 && pthread_create(&threads[i], NULL, work, &workers[i])) fail("thread create failed");
    }
    double start = seconds();
    if (cores == 1) work(workers);
    else {
        pthread_barrier_wait(&ready);
        for (int i = 0; i < cores; i++) if (pthread_join(threads[i], NULL)) fail("thread join failed");
    }
    double end = seconds();
    if (!strcmp(argv[3], "verify")) {
        FILE *f = output(argv[1], "c", cores);
        for (unsigned i = 0; i < documents; i++) {
            if (fwrite(docs[i].ids, 4, docs[i].used, f) != docs[i].used) fail("ID write failed");
        }
        if (fclose(f)) fail("ID close failed");
    } else printf("%.6f\n", corpus_bytes / (1e6 * (end - start)));
    return 0;
}
