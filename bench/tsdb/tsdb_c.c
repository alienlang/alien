/* C baseline for bench/tsdb: the exp.tsdb_gorilla chunk format (LSB-first Gorilla delta-of-delta timestamps and
 * XOR values), its decoder with a range aggregate, and the multi-series label query + rate + 1-minute rollup.
 * Usage: tsdb_c <workload> <dir> <reps> [verify-out]
 *   compress   reads <dir>/samples.bin, writes the chunk (verify) or prints ratio/kernel stats
 *   decompress reads <dir>/chunk.bin, decodes and aggregates samples in the query range
 *   query      reads <dir>/series.bin (1,000 labelled series), selects, rates and rolls them up
 * Every arm prints the same canonical text, so the runner compares SHA-256 digests before timing. */
#define _GNU_SOURCE
#include <inttypes.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static unsigned char *read_all(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(2); }
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    unsigned char *buf = malloc((size_t)n + 64);
    if (!buf || fread(buf, 1, (size_t)n, f) != (size_t)n) { perror("read"); exit(2); }
    memset(buf + n, 0, 64);
    fclose(f);
    *len = (size_t)n;
    return buf;
}

static uint64_t rd64(const unsigned char *p) { uint64_t v; memcpy(&v, p, 8); return v; }
static uint32_t rd32(const unsigned char *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static int64_t now_ns(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec; }

/* ---------------------------------------------------------------- bit writer (LSB first) */
typedef struct { unsigned char *buf; size_t len, cap; uint64_t acc; int n; } bw_t;

static void bw_put(bw_t *w, uint64_t bits, int width) {
    if (width == 0) return;
    w->acc |= bits << w->n;
    int total = w->n + width;
    if (total >= 64) {
        if (w->len + 8 > w->cap) { w->cap *= 2; w->buf = realloc(w->buf, w->cap); }
        memcpy(w->buf + w->len, &w->acc, 8);
        w->len += 8;
        int used = 64 - w->n;
        w->acc = used == 64 ? 0 : bits >> used;
        w->n = total - 64;
    } else {
        w->n = total;
    }
}

static void bw_finish(bw_t *w) {
    while (w->n > 0) {
        if (w->len + 1 > w->cap) { w->cap *= 2; w->buf = realloc(w->buf, w->cap); }
        w->buf[w->len++] = (unsigned char)(w->acc & 255);
        w->acc >>= 8;
        w->n -= 8;
    }
}

static void put_bytes(bw_t *w, const void *p, size_t k) {
    if (w->len + k > w->cap) { while (w->len + k > w->cap) w->cap *= 2; w->buf = realloc(w->buf, w->cap); }
    memcpy(w->buf + w->len, p, k);
    w->len += k;
}

/* ---------------------------------------------------------------- encoder */
static void put_dod(bw_t *w, int64_t d) {
    if (d == 0) bw_put(w, 0, 1);
    else if (d >= -63 && d <= 64) bw_put(w, 1 | ((uint64_t)d & 127) << 2, 9);
    else if (d >= -255 && d <= 256) bw_put(w, 3 | ((uint64_t)d & 511) << 3, 12);
    else if (d >= -2047 && d <= 2048) bw_put(w, 7 | ((uint64_t)d & 4095) << 4, 16);
    else if (d >= -2147483647LL && d <= 2147483648LL) bw_put(w, 15 | ((uint64_t)d & 0xffffffffULL) << 4, 36);
    else { bw_put(w, 15, 36); bw_put(w, (uint64_t)d & 0xffffffffULL, 32); bw_put(w, (uint64_t)d >> 32, 32); }
}

static void put_xor(bw_t *w, uint64_t x, int *pl, int *pt) {
    if (x == 0) { bw_put(w, 0, 1); return; }
    int lead = __builtin_clzll(x), trail = __builtin_ctzll(x);
    if (*pl >= 0 && lead >= *pl && trail >= *pt) {
        int m = 64 - *pl - *pt;
        bw_put(w, 1, 2);
        uint64_t v = x >> *pt;
        if (m > 32) { bw_put(w, v & 0xffffffffULL, 32); bw_put(w, v >> 32, m - 32); } else bw_put(w, v, m);
        return;
    }
    if (lead > 31) lead = 31;
    int sig = 64 - lead - trail;
    bw_put(w, 3 | (uint64_t)lead << 2 | (uint64_t)(sig & 63) << 7, 13);
    uint64_t v = x >> trail;
    if (sig > 32) { bw_put(w, v & 0xffffffffULL, 32); bw_put(w, v >> 32, sig - 32); } else bw_put(w, v, sig);
    *pl = lead;
    *pt = trail;
}

static unsigned char *gorilla_encode(const int64_t *ts, const uint64_t *vb, size_t n, size_t *out_len) {
    bw_t w = {malloc(64 + n * 2), 0, 64 + n * 2, 0, 0};
    uint32_t cnt = (uint32_t)n;
    put_bytes(&w, "TSG1", 4);
    put_bytes(&w, &cnt, 4);
    if (n > 0) {
        put_bytes(&w, &ts[0], 8);
        put_bytes(&w, &vb[0], 8);
        uint64_t pt = (uint64_t)ts[0], pd = 0, pv = vb[0];
        int pl = -1, ptz = 0;
        for (size_t i = 1; i < n; i++) {
            uint64_t d = (uint64_t)ts[i] - pt;
            put_dod(&w, (int64_t)(d - pd));
            put_xor(&w, vb[i] ^ pv, &pl, &ptz);
            pt = (uint64_t)ts[i];
            pd = d;
            pv = vb[i];
        }
        bw_finish(&w);
    }
    *out_len = w.len;
    return w.buf;
}

/* ---------------------------------------------------------------- decoder */
static inline uint64_t peek(const unsigned char *s, uint64_t p) { return rd64(s + (p >> 3)) >> (p & 7); }
static inline uint64_t getbits(const unsigned char *s, uint64_t p, int w) { return w == 0 ? 0 : peek(s, p) & ((1ULL << w) - 1); }
static inline int64_t sfield(uint64_t f, int w) { return f > (1ULL << (w - 1)) ? (int64_t)f - (int64_t)(1ULL << w) : (int64_t)f; }

typedef struct { int64_t *ts; uint64_t *vb; size_t n; } samples_t;

/* Decodes a well-formed chunk (the benchmark input is produced by the encoder); returns 0 on success. */
static int gorilla_decode(const unsigned char *c, size_t len, samples_t *out) {
    if (len < 8 || memcmp(c, "TSG1", 4) != 0) return -1;
    size_t n = rd32(c + 4);
    out->n = n;
    out->ts = malloc(n * 8 + 8);
    out->vb = malloc(n * 8 + 8);
    if (n == 0) return 0;
    out->ts[0] = (int64_t)rd64(c + 8);
    out->vb[0] = rd64(c + 16);
    const unsigned char *s = c + 24;
    uint64_t p = 0, t = (uint64_t)out->ts[0], d = 0, v = out->vb[0];
    int pl = -1, pt = 0;
    for (size_t i = 1; i < n; i++) {
        uint64_t wd = peek(s, p);
        int64_t dd;
        if (!(wd & 1)) { dd = 0; p += 1; }
        else if (!(wd & 2)) { dd = sfield((wd >> 2) & 127, 7); p += 9; }
        else if (!(wd & 4)) { dd = sfield((wd >> 3) & 511, 9); p += 12; }
        else if (!(wd & 8)) { dd = sfield((wd >> 4) & 4095, 12); p += 16; }
        else {
            uint64_t f = (wd >> 4) & 0xffffffffULL;
            if (f == 0) { uint64_t lo = getbits(s, p + 36, 32), hi = getbits(s, p + 68, 32); dd = (int64_t)(hi << 32 | lo); p += 100; }
            else { dd = sfield(f, 32); p += 36; }
        }
        d += (uint64_t)dd;
        t += d;
        uint64_t wv = peek(s, p);
        if (!(wv & 1)) { p += 1; }
        else {
            int l, tz;
            if (!(wv & 2)) { if (pl < 0) goto fail; l = pl; tz = pt; p += 2; }
            else {
                l = (int)((wv >> 2) & 31);
                int s6 = (int)((wv >> 7) & 63), sig = s6 == 0 ? 64 : s6;
                tz = 64 - l - sig;
                if (tz < 0) goto fail;
                pl = l; pt = tz; p += 13;
            }
            int m = 64 - l - tz;
            uint64_t x;
            if (m > 32) { uint64_t lo = getbits(s, p, 32), hi = getbits(s, p + 32, m - 32); x = (hi << 32 | lo) << tz; }
            else x = getbits(s, p, m) << tz;
            p += (uint64_t)m;
            v ^= x;
        }
        out->ts[i] = (int64_t)t;
        out->vb[i] = v;
    }
    return 0;
fail:
    free(out->ts);
    free(out->vb);
    out->ts = NULL;
    out->vb = NULL;
    return -1;
}

static double bits_f64(uint64_t b) { double x; memcpy(&x, &b, 8); return x; }
static uint64_t f64_bits(double x) { uint64_t b; memcpy(&b, &x, 8); return b; }
/* Canonical float text: 16 hex digits of the IEEE bits, "nan" for every NaN. */
static void put_f(char *buf, double x) {
    if (x != x) strcpy(buf, "nan"); else snprintf(buf, 32, "%016" PRIx64, f64_bits(x));
}

/* ---------------------------------------------------------------- workload 1: compress */
static int run_compress(const char *dir, const char *verify, int reps) {
    char path[4096];
    snprintf(path, sizeof path, "%s/samples.bin", dir);
    size_t len;
    unsigned char *raw = read_all(path, &len);
    size_t n = len / 16;
    int64_t *ts = malloc(n * 8 + 8);
    uint64_t *vb = malloc(n * 8 + 8);
    for (size_t i = 0; i < n; i++) { ts[i] = (int64_t)rd64(raw + 16 * i); vb[i] = rd64(raw + 16 * i + 8); }
    size_t clen = 0;
    unsigned char *chunk = NULL;
    int64_t best = INT64_MAX;
    for (int r = 0; r < reps; r++) {
        free(chunk);
        int64_t t0 = now_ns();
        chunk = gorilla_encode(ts, vb, n, &clen);
        int64_t t1 = now_ns();
        if (t1 - t0 < best) best = t1 - t0;
    }
    if (verify) {
        FILE *f = fopen(verify, "wb");
        fwrite(chunk, 1, clen, f);
        fclose(f);
    } else {
        printf("n=%zu bytes=%zu kernel_ns=%" PRId64 "\n", n, clen, best);
    }
    free(chunk);
    free(ts);
    free(vb);
    free(raw);
    return 0;
}

/* ---------------------------------------------------------------- workload 2: decompress + range aggregate */
static int run_decompress(const char *dir, const char *verify, int reps) {
    char path[4096];
    snprintf(path, sizeof path, "%s/chunk.bin", dir);
    size_t len;
    unsigned char *c = read_all(path, &len);
    snprintf(path, sizeof path, "%s/range.txt", dir);
    FILE *rf = fopen(path, "r");
    long long lo = 0, hi = 0;
    if (!rf || fscanf(rf, "%lld %lld", &lo, &hi) != 2) { fputs("bad range.txt\n", stderr); return 2; }
    fclose(rf);
    int64_t best = INT64_MAX;
    char out[256];
    for (int r = 0; r < reps; r++) {
        samples_t sm;
        int64_t t0 = now_ns();
        if (gorilla_decode(c, len, &sm) != 0) { fputs("decode failed\n", stderr); return 1; }
        long long cnt = 0;
        double sum = 0.0, mn = 0.0, mx = 0.0;
        int have = 0;
        for (size_t i = 0; i < sm.n; i++) {
            int64_t t = sm.ts[i];
            if (t < lo || t > hi) continue;
            double x = bits_f64(sm.vb[i]);
            cnt++;
            sum += x;
            if (x == x) {
                if (!have || x < mn) mn = x;
                if (!have || x > mx) mx = x;
                have = 1;
            }
        }
        int64_t t1 = now_ns();
        if (t1 - t0 < best) best = t1 - t0;
        char a[32], b[32], d[32];
        put_f(a, sum);
        put_f(b, have ? mn : NAN);
        put_f(d, have ? mx : NAN);
        snprintf(out, sizeof out, "n=%zu count=%lld sum=%s min=%s max=%s\n", sm.n, cnt, a, b, d);
        free(sm.ts);
        free(sm.vb);
    }
    if (verify) { FILE *f = fopen(verify, "wb"); fputs(out, f); fclose(f); }
    else printf("%skernel_ns=%" PRId64 "\n", out, best);
    free(c);
    return 0;
}

/* ---------------------------------------------------------------- workload 3: label query + rate + rollup */
typedef struct { char *metric; char **names; char **vals; int nl; unsigned char *chunk; size_t clen; } series_t;

static char *rd_str(const unsigned char **p) {
    uint32_t n = rd32(*p);
    char *s = malloc(n + 1);
    memcpy(s, *p + 4, n);
    s[n] = 0;
    *p += 4 + n;
    return s;
}

static const char *label_of(const series_t *s, const char *name) {
    for (int i = 0; i < s->nl; i++) if (strcmp(s->names[i], name) == 0) return s->vals[i];
    return NULL;
}

/* Prometheus extrapolatedRate over the samples with ts in (end - win, end], divided by the window in seconds. */
static int prom_rate(const int64_t *ts, const double *v, size_t a, size_t b, int64_t end, int64_t win, double *out) {
    if (b < a + 2) return 0;
    double rs = (double)(end - win), re = (double)end;
    double result = v[b - 1] - v[a], last = 0.0;
    for (size_t i = a; i < b; i++) { if (v[i] < last) result += last; last = v[i]; }
    double first_t = (double)ts[a], last_t = (double)ts[b - 1];
    double dstart = (first_t - rs) / 1000.0, dend = (re - last_t) / 1000.0;
    double sampled = (last_t - first_t) / 1000.0;
    double avg = sampled / (double)(b - a - 1);
    if (result > 0.0 && v[a] >= 0.0) {
        double dzero = sampled * (v[a] / result);
        if (dzero < dstart) dstart = dzero;
    }
    double thr = avg * 1.1, ext = sampled;
    ext += dstart < thr ? dstart : avg / 2.0;
    ext += dend < thr ? dend : avg / 2.0;
    result = result * (ext / sampled);
    *out = result / ((double)win / 1000.0);
    return 1;
}

/* Word-wise FNV-1a over 32-bit words: h = (h ^ w) * 16777619 mod 2^32. */
static inline uint32_t fnv(uint32_t h, uint32_t w) { return (h ^ w) * 16777619u; }
static inline uint32_t fnv_f(uint32_t h, double x) {
    uint64_t b = x != x ? 0x7ff8000000000000ULL : f64_bits(x);
    return fnv(fnv(h, (uint32_t)b), (uint32_t)(b >> 32));
}

static int run_query(const char *dir, const char *verify, int reps) {
    char path[4096];
    snprintf(path, sizeof path, "%s/series.bin", dir);
    size_t len;
    unsigned char *raw = read_all(path, &len);
    snprintf(path, sizeof path, "%s/query.txt", dir);
    FILE *qf = fopen(path, "r");
    long long start = 0, end = 0, step = 0, win = 0, bucket = 0;
    char env[256], hostp[256];
    if (!qf || fscanf(qf, "%lld %lld %lld %lld %lld %255s %255s", &start, &end, &step, &win, &bucket, env, hostp) != 7) {
        fputs("bad query.txt\n", stderr);
        return 2;
    }
    fclose(qf);
    const unsigned char *p = raw;
    uint32_t ns = rd32(p);
    p += 4;
    series_t *ss = calloc(ns, sizeof *ss);
    for (uint32_t i = 0; i < ns; i++) {
        ss[i].metric = rd_str(&p);
        ss[i].nl = (int)rd32(p);
        p += 4;
        ss[i].names = malloc(sizeof(char *) * (size_t)ss[i].nl);
        ss[i].vals = malloc(sizeof(char *) * (size_t)ss[i].nl);
        for (int k = 0; k < ss[i].nl; k++) { ss[i].names[k] = rd_str(&p); ss[i].vals[k] = rd_str(&p); }
        ss[i].clen = rd32(p);
        ss[i].chunk = (unsigned char *)p + 4;
        p += 4 + ss[i].clen;
    }
    size_t plen = strlen(hostp);
    int64_t best = INT64_MAX;
    size_t olen = 0, ocap = 1 << 16;
    char *obuf = malloc(ocap);
    for (int r = 0; r < reps; r++) {
        olen = 0;
        long long nsel = 0, nrate_all = 0, nbuck_all = 0;
        int64_t t0 = now_ns();
        for (uint32_t i = 0; i < ns; i++) {
            series_t *s = &ss[i];
            if (strcmp(s->metric, "http_requests_total") != 0) continue;
            const char *e = label_of(s, "env"), *h = label_of(s, "host");
            if (!e || strcmp(e, env) != 0 || !h || strncmp(h, hostp, plen) != 0) continue;
            samples_t sm;
            if (gorilla_decode(s->chunk, s->clen, &sm) != 0) return 1;
            size_t lo = 0, hi = sm.n;
            while (lo < sm.n && sm.ts[lo] < start - win) lo++;
            while (hi > lo && sm.ts[hi - 1] > end) hi--;
            double *v = malloc(sizeof(double) * (sm.n + 1));
            for (size_t k = 0; k < sm.n; k++) v[k] = bits_f64(sm.vb[k]);
            uint32_t hash = 2166136261u;
            long long nrate = 0, nbuck = 0;
            size_t a = lo, b = lo;
            for (int64_t t = start; t <= end; t += step) {
                while (b < hi && sm.ts[b] <= t) b++;
                while (a < b && sm.ts[a] <= t - win) a++;
                double rv;
                if (prom_rate(sm.ts, v, a, b, t, win, &rv)) {
                    hash = fnv_f(fnv(hash, (uint32_t)t), rv);
                    nrate++;
                }
            }
            size_t k = lo;
            while (k < hi) {
                int64_t bt = sm.ts[k] - (((sm.ts[k] % bucket) + bucket) % bucket);
                double sum = 0.0, mx = v[k];
                long long cnt = 0;
                while (k < hi && sm.ts[k] < bt + bucket) {
                    sum += v[k];
                    if (v[k] > mx) mx = v[k];
                    cnt++;
                    k++;
                }
                hash = fnv_f(fnv_f(fnv(fnv(hash, (uint32_t)bt), (uint32_t)cnt), sum / (double)cnt), mx);
                nbuck++;
            }
            if (olen + 512 > ocap) { ocap *= 2; obuf = realloc(obuf, ocap); }
            olen += (size_t)snprintf(obuf + olen, 512, "S %s %lld %lld %08x\n", h, nrate, nbuck, hash);
            nsel++;
            nrate_all += nrate;
            nbuck_all += nbuck;
            free(v);
            free(sm.ts);
            free(sm.vb);
        }
        olen += (size_t)snprintf(obuf + olen, 128, "T %lld %lld %lld\n", nsel, nrate_all, nbuck_all);
        int64_t t1 = now_ns();
        if (t1 - t0 < best) best = t1 - t0;
    }
    if (verify) { FILE *f = fopen(verify, "wb"); fwrite(obuf, 1, olen, f); fclose(f); }
    else printf("bytes=%zu kernel_ns=%" PRId64 "\n", olen, best);
    for (uint32_t i = 0; i < ns; i++) {
        for (int k = 0; k < ss[i].nl; k++) { free(ss[i].names[k]); free(ss[i].vals[k]); }
        free(ss[i].names);
        free(ss[i].vals);
        free(ss[i].metric);
    }
    free(ss);
    free(obuf);
    free(raw);
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 4) { fputs("usage: tsdb_c compress|decompress|query <dir> <reps> [verify-out]\n", stderr); return 2; }
    const char *verify = argc > 4 ? argv[4] : NULL;
    int reps = atoi(argv[3]);
    if (reps < 1) reps = 1;
    if (strcmp(argv[1], "compress") == 0) return run_compress(argv[2], verify, reps);
    if (strcmp(argv[1], "decompress") == 0) return run_decompress(argv[2], verify, reps);
    if (strcmp(argv[1], "query") == 0) return run_query(argv[2], verify, reps);
    fputs("unknown workload\n", stderr);
    return 2;
}
