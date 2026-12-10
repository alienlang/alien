/* C11 -O3 comparator: POSIX ERE regex, RFC 4180 CSV parse/agg/encode, Hinnant RFC 3339 datetime. */
#define _GNU_SOURCE
#include <inttypes.h>
#include <limits.h>
#include <regex.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { unsigned char *p; size_t n, cap; } Buf;

static void fail(const char *msg) { fprintf(stderr, "%s\n", msg); exit(EXIT_FAILURE); }

static void *xmalloc(size_t n) { void *p = malloc(n ? n : 1); if (!p) fail("malloc"); return p; }

static void reserve(Buf *b, size_t extra) {
    if (b->n + extra <= b->cap) return;
    size_t cap = b->cap ? b->cap * 2 : 4096;
    while (cap < b->n + extra) cap *= 2;
    unsigned char *q = realloc(b->p, cap);
    if (!q) fail("realloc");
    b->p = q; b->cap = cap;
}

static void push(Buf *b, const void *p, size_t n) {
    if (!n) return;
    reserve(b, n);
    memcpy(b->p + b->n, p, n);
    b->n += n;
}

static void push_byte(Buf *b, unsigned char c) {
    reserve(b, 1);
    b->p[b->n++] = c;
}

static void push_str(Buf *b, const char *s) { push(b, s, strlen(s)); }

static Buf read_file(const char *path) {
    FILE *fp = fopen(path, "rb");
    if (!fp || fseek(fp, 0, SEEK_END)) fail("open input");
    long n = ftell(fp);
    if (n < 0 || fseek(fp, 0, SEEK_SET)) fail("seek input");
    Buf b = {xmalloc((size_t)n + 1), (size_t)n, (size_t)n + 1};
    if (n > 0 && fread(b.p, 1, (size_t)n, fp) != (size_t)n) fail("read input");
    fclose(fp);
    b.p[b.n] = 0;
    return b;
}

/* --- Regex (POSIX ERE) --- */

static Buf work_regex_scan(Buf input, bool verify) {
    static const char *pats[6] = {
        "X-Trace-Id: [0-9a-f]{16}",
        "(GET|POST|PUT|DELETE) /[a-z0-9/_-]+",
        "[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z",
        "[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}",
        "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
        "[a-z0-9._+-]+@[a-z0-9.-]+\\.[a-z]{2,}"
    };
    Buf out = {0};
    if (verify) reserve(&out, 2097152);
    for (int p = 0; p < 6; ++p) {
        regex_t re;
        if (regcomp(&re, pats[p], REG_EXTENDED)) fail("regcomp");
        int64_t cnt = 0, s_sum = 0, e_sum = 0;
        regmatch_t m = {0, (regoff_t)input.n};
        int st;
        while ((st = regexec(&re, (const char *)input.p, 1, &m, REG_STARTEND)) == 0) {
            cnt++;
            s_sum += m.rm_so;
            e_sum += m.rm_eo;
            if (verify) {
                char tmp[64];
                int k = snprintf(tmp, sizeof tmp, "%lld:%lld;", (long long)m.rm_so, (long long)m.rm_eo);
                push(&out, tmp, (size_t)k);
            }
            m.rm_so = m.rm_eo;
            m.rm_eo = (regoff_t)input.n;
        }
        regfree(&re);
        if (st != REG_NOMATCH) fail("regexec");
        char line[128];
        int k = snprintf(line, sizeof line, "%s%lld:%lld:%lld\n",
                         verify ? "|" : "", (long long)cnt, (long long)s_sum, (long long)e_sum);
        push(&out, line, (size_t)k);
    }
    return out;
}

static Buf work_regex_cap(Buf input, bool verify) {
    regex_t re_cap, re_rep;
    if (regcomp(&re_cap, "(GET|POST|PUT|DELETE) (/[a-z0-9/_-]+) ([0-9]{3})", REG_EXTENDED)) fail("regcomp cap");
    if (regcomp(&re_rep, "status=([45][0-9]{2})", REG_EXTENDED)) fail("regcomp rep");
    Buf out = {0};
    reserve(&out, input.n + (verify ? 1048576 : 65536));
    int64_t cnt = 0, chk = 0;
    regmatch_t ms[4];
    ms[0].rm_so = 0; ms[0].rm_eo = (regoff_t)input.n;
    int st;
    while ((st = regexec(&re_cap, (const char *)input.p, 4, ms, REG_STARTEND)) == 0) {
        cnt++;
        chk += (ms[1].rm_eo - ms[1].rm_so) + 3 * (ms[2].rm_eo - ms[2].rm_so) + 7 * (ms[3].rm_eo - ms[3].rm_so);
        if (verify) {
            char tmp[128];
            int k = snprintf(tmp, sizeof tmp, "%lld:%lld,%lld:%lld,%lld:%lld\n",
                             (long long)ms[1].rm_so, (long long)ms[1].rm_eo,
                             (long long)ms[2].rm_so, (long long)ms[2].rm_eo,
                             (long long)ms[3].rm_so, (long long)ms[3].rm_eo);
            push(&out, tmp, (size_t)k);
        }
        ms[0].rm_so = ms[0].rm_eo;
        ms[0].rm_eo = (regoff_t)input.n;
    }
    if (st != REG_NOMATCH) fail("regexec cap");
    char hdr[64];
    int hk = snprintf(hdr, sizeof hdr, "CAP:%lld:%lld\n", (long long)cnt, (long long)chk);
    push(&out, hdr, (size_t)hk);

    regmatch_t rm[2];
    size_t last = 0;
    rm[0].rm_so = 0; rm[0].rm_eo = (regoff_t)input.n;
    while ((st = regexec(&re_rep, (const char *)input.p, 2, rm, REG_STARTEND)) == 0) {
        push(&out, input.p + last, (size_t)rm[0].rm_so - last);
        push(&out, "ALERT[", 6);
        push(&out, input.p + rm[1].rm_so, (size_t)(rm[1].rm_eo - rm[1].rm_so));
        push_byte(&out, ']');
        last = (size_t)rm[0].rm_eo;
        rm[0].rm_so = rm[0].rm_eo;
        rm[0].rm_eo = (regoff_t)input.n;
    }
    if (st != REG_NOMATCH) fail("regexec rep");
    push(&out, input.p + last, input.n - last);
    regfree(&re_cap);
    regfree(&re_rep);
    return out;
}

static Buf work_regex_redos(Buf input) {
    regex_t re;
    if (regcomp(&re, "(a+)+b", REG_EXTENDED | REG_NOSUB)) fail("regcomp redos");
    int r0 = regexec(&re, (const char *)input.p, 0, NULL, 0);
    Buf with_b = {xmalloc(input.n + 2), input.n + 1, input.n + 2};
    memcpy(with_b.p, input.p, input.n);
    with_b.p[input.n] = 'b';
    with_b.p[input.n + 1] = 0;
    int r1 = regexec(&re, (const char *)with_b.p, 0, NULL, 0);
    regfree(&re);
    free(with_b.p);
    Buf out = {0};
    push_str(&out, r0 == 0 ? "1\n" : "0\n");
    push_str(&out, r1 == 0 ? "1\n" : "0\n");
    return out;
}

/* --- CSV (RFC 4180 parse + aggregate + minimal-quote re-encode) --- */

typedef struct { size_t off, len; } Field;
typedef struct { char *key; int64_t count; } HistEntry;

static int cmp_hist(const void *a, const void *b) {
    return strcmp(((const HistEntry *)a)->key, ((const HistEntry *)b)->key);
}

static void csv_write_field(Buf *out, const unsigned char *s, size_t n) {
    bool need_q = false;
    for (size_t i = 0; i < n; ++i) {
        unsigned char c = s[i];
        if (c == ',' || c == '"' || c == '\n' || c == '\r') { need_q = true; break; }
    }
    if (!need_q) { push(out, s, n); return; }
    push_byte(out, '"');
    for (size_t i = 0; i < n; ++i) {
        if (s[i] == '"') push_byte(out, '"');
        push_byte(out, s[i]);
    }
    push_byte(out, '"');
}

static int64_t parse_i64_exact(const unsigned char *s, size_t n) {
    if (n == 0) fail("empty int");
    size_t i = 0;
    bool neg = false;
    if (s[0] == '-') { neg = true; i = 1; } else if (s[0] == '+') { i = 1; }
    int64_t v = 0;
    for (; i < n; ++i) {
        if (s[i] < '0' || s[i] > '9') fail("bad int");
        v = v * 10 + (s[i] - '0');
    }
    return neg ? -v : v;
}

static Buf work_csv(Buf input) {
    unsigned char *arena = xmalloc(input.n + 1);
    size_t aused = 0;
    size_t fcap = 1048576, fcnt = 0;
    Field *fields = xmalloc(fcap * sizeof(Field));
    size_t rcap = 131072, rcnt = 0;
    size_t *row_off = xmalloc(rcap * sizeof(size_t));
    size_t ncols = 0;

    size_t pos = 0;
    while (pos < input.n) {
        if (rcnt + 1 >= rcap) { rcap *= 2; row_off = realloc(row_off, rcap * sizeof(size_t)); }
        row_off[rcnt] = fcnt;
        size_t w = 0;
        for (;;) {
            if (fcnt >= fcap) { fcap *= 2; fields = realloc(fields, fcap * sizeof(Field)); }
            size_t start = aused;
            if (pos < input.n && input.p[pos] == '"') {
                pos++;
                for (;;) {
                    if (pos >= input.n) fail("unclosed quote");
                    unsigned char c = input.p[pos++];
                    if (c == '"') {
                        if (pos < input.n && input.p[pos] == '"') { arena[aused++] = '"'; pos++; }
                        else break;
                    } else arena[aused++] = c;
                }
            } else {
                while (pos < input.n && input.p[pos] != ',' && input.p[pos] != '\n' && input.p[pos] != '\r') {
                    if (input.p[pos] == '"') fail("stray quote");
                    arena[aused++] = input.p[pos++];
                }
            }
            fields[fcnt++] = (Field){start, aused - start};
            w++;
            if (pos >= input.n) break;
            unsigned char sep = input.p[pos++];
            if (sep == ',') continue;
            if (sep == '\r' && pos < input.n && input.p[pos] == '\n') pos++;
            break;
        }
        if (rcnt == 0) ncols = w;
        else if (w != ncols) fail("nonrectangular");
        rcnt++;
    }
    if (rcnt == 0) fail("empty csv");

    size_t col_region = SIZE_MAX, col_amount = SIZE_MAX;
    for (size_t c = 0; c < ncols; ++c) {
        Field f = fields[c];
        if (f.len == 6 && memcmp(arena + f.off, "region", 6) == 0) col_region = c;
        if (f.len == 6 && memcmp(arena + f.off, "amount", 6) == 0) col_amount = c;
    }
    if (col_region == SIZE_MAX || col_amount == SIZE_MAX) fail("missing col");

    int64_t count = 0, sum = 0, mn = INT64_MAX, mx = INT64_MIN;
    HistEntry hist[64];
    size_t hlen = 0;
    for (size_t r = 1; r < rcnt; ++r) {
        Field fa = fields[row_off[r] + col_amount];
        if (fa.len > 0) {
            int64_t v = parse_i64_exact(arena + fa.off, fa.len);
            sum += v;
            if (v < mn) mn = v;
            if (v > mx) mx = v;
            count++;
        }
        Field fr = fields[row_off[r] + col_region];
        size_t hi = 0;
        for (; hi < hlen; ++hi) {
            if (strlen(hist[hi].key) == fr.len && memcmp(hist[hi].key, arena + fr.off, fr.len) == 0) {
                hist[hi].count++;
                break;
            }
        }
        if (hi == hlen) {
            char *k = xmalloc(fr.len + 1);
            memcpy(k, arena + fr.off, fr.len);
            k[fr.len] = 0;
            hist[hlen++] = (HistEntry){k, 1};
        }
    }
    qsort(hist, hlen, sizeof(HistEntry), cmp_hist);

    Buf out = {0};
    reserve(&out, input.n + 1024);
    char hdr[160];
    int hk = snprintf(hdr, sizeof hdr, "COUNT=%" PRId64 " SUM=%" PRId64 " MIN=%" PRId64 " MAX=%" PRId64 "\n",
                      count, sum, mn, mx);
    push(&out, hdr, (size_t)hk);
    for (size_t hi = 0; hi < hlen; ++hi) {
        char line[128];
        int lk = snprintf(line, sizeof line, "%s=%" PRId64 "\n", hist[hi].key, hist[hi].count);
        push(&out, line, (size_t)lk);
        free(hist[hi].key);
    }
    for (size_t r = 0; r < rcnt; ++r) {
        for (size_t c = 0; c < ncols; ++c) {
            if (c > 0) push_byte(&out, ',');
            Field f = fields[row_off[r] + c];
            csv_write_field(&out, arena + f.off, f.len);
        }
        push_byte(&out, '\n');
    }
    free(arena); free(fields); free(row_off);
    return out;
}

/* --- Datetime (RFC 3339 parse + Howard Hinnant calendar + format) --- */

static bool leap_y(int64_t y) { return (y & 3) == 0 && (y % 100 != 0 || y % 400 == 0); }

static int64_t mdays(int64_t y, int64_t m) {
    static const int8_t tbl[13] = {0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    return (m == 2 && leap_y(y)) ? 29 : tbl[m];
}

static int64_t days_from_civil(int64_t y, int64_t m, int64_t d) {
    y -= m <= 2;
    int64_t era = (y >= 0 ? y : y - 399) / 400;
    int64_t yoe = y - era * 400;
    int64_t doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    int64_t doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + doe - 719468;
}

static void civil_from_days(int64_t z, int64_t *yo, int64_t *mo, int64_t *do_) {
    z += 719468;
    int64_t era = (z >= 0 ? z : z - 146096) / 146097;
    int64_t doe = z - era * 146097;
    int64_t yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    int64_t y = yoe + era * 400;
    int64_t doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    int64_t mp = (5 * doy + 2) / 153;
    int64_t d = doy - (153 * mp + 2) / 5 + 1;
    int64_t m = mp + (mp < 10 ? 3 : -9);
    *yo = y + (m <= 2); *mo = m; *do_ = d;
}

static int parse2(const unsigned char *p) {
    unsigned a = (unsigned)(p[0] - '0'), b = (unsigned)(p[1] - '0');
    if (a > 9 || b > 9) fail("bad digit2");
    return (int)(a * 10 + b);
}

static int parse4(const unsigned char *p) { return parse2(p) * 100 + parse2(p + 2); }

static void put2(unsigned char *dst, int64_t v) {
    dst[0] = (unsigned char)('0' + v / 10);
    dst[1] = (unsigned char)('0' + v % 10);
}

static void put4(unsigned char *dst, int64_t v) {
    put2(dst, v / 100);
    put2(dst + 2, v % 100);
}

static Buf work_datetime(Buf input) {
    Buf out = {0};
    reserve(&out, 9000000);
    size_t pos = 0;
    while (pos < input.n) {
        const unsigned char *nl = memchr(input.p + pos, '\n', input.n - pos);
        size_t eol = nl ? (size_t)(nl - input.p) : input.n;
        size_t len = eol - pos;
        if (len == 0) { pos = eol + 1; continue; }
        const unsigned char *s = input.p + pos;
        if (len < 20 || s[4] != '-' || s[7] != '-' || s[13] != ':' || s[16] != ':') fail("bad ts");
        int64_t y = parse4(s), m = parse2(s + 5), d = parse2(s + 8);
        int64_t hr = parse2(s + 11), mi = parse2(s + 14), sc = parse2(s + 17);
        int64_t off = 0;
        size_t tend = len - 1;
        if (s[len - 1] == 'Z' || s[len - 1] == 'z') {
            off = 0;
        } else {
            if (len < 25) fail("bad off");
            tend = len - 6;
            int64_t oh = parse2(s + tend + 1), om = parse2(s + tend + 4);
            off = oh * 3600 + om * 60;
            if (s[tend] == '-') off = -off;
        }
        if (tend > 19) {
            if (s[19] != '.') fail("bad frac");
            for (size_t k = 20; k < tend; ++k) if (s[k] < '0' || s[k] > '9') fail("bad frac digit");
        }
        int64_t days = days_from_civil(y, m, d);
        int64_t epoch = days * 86400 + hr * 3600 + mi * 60 + sc - off;

        int64_t y1, m1, d1;
        civil_from_days(days + 17, &y1, &m1, &d1);
        int64_t idx = y1 * 12 + (m1 - 1) + 5;
        int64_t y2 = idx / 12, m2 = idx % 12 + 1;
        int64_t ml = mdays(y2, m2);
        int64_t d2 = d1 < ml ? d1 : ml;
        int64_t days2 = days_from_civil(y2, m2, d2);
        int64_t dow = ((days2 + 4) % 7 + 7) % 7;
        int64_t doy = days2 - days_from_civil(y2, 1, 1) + 1;

        int64_t local = epoch + 3661 - 18000;
        int64_t ldays = local >= 0 ? local / 86400 : (local - 86399) / 86400;
        int64_t lsec = local - ldays * 86400;
        int64_t ly, lm, ld;
        civil_from_days(ldays, &ly, &lm, &ld);

        reserve(&out, 48);
        unsigned char *dst = out.p + out.n;
        put4(dst, ly); dst[4] = '-'; put2(dst + 5, lm); dst[7] = '-'; put2(dst + 8, ld);
        dst[10] = 'T'; put2(dst + 11, lsec / 3600); dst[13] = ':'; put2(dst + 14, (lsec / 60) % 60);
        dst[16] = ':'; put2(dst + 17, lsec % 60);
        memcpy(dst + 19, "-05:00 ", 7);
        put4(dst + 26, y2); dst[30] = '-'; put2(dst + 31, m2); dst[33] = '-'; put2(dst + 34, d2);
        dst[36] = ' '; dst[37] = (unsigned char)('0' + dow); dst[38] = ' ';
        size_t p = 39;
        if (doy >= 100) { dst[p++] = (unsigned char)('0' + doy / 100); dst[p++] = (unsigned char)('0' + (doy / 10) % 10); dst[p++] = (unsigned char)('0' + doy % 10); }
        else if (doy >= 10) { dst[p++] = (unsigned char)('0' + doy / 10); dst[p++] = (unsigned char)('0' + doy % 10); }
        else { dst[p++] = (unsigned char)('0' + doy); }
        dst[p++] = '\n';
        out.n += p;
        pos = eol + 1;
    }
    return out;
}

int main(int argc, char **argv) {
    if (argc < 3) fail("usage: baseline WORK INPUT [VERIFY]");
    Buf input = read_file(argv[2]);
    bool verify = argc >= 4;
    Buf out;
    if (strcmp(argv[1], "regex-scan") == 0) out = work_regex_scan(input, verify);
    else if (strcmp(argv[1], "regex-cap") == 0) out = work_regex_cap(input, verify);
    else if (strcmp(argv[1], "regex-redos") == 0) out = work_regex_redos(input);
    else if (strcmp(argv[1], "csv") == 0) out = work_csv(input);
    else if (strcmp(argv[1], "datetime") == 0) out = work_datetime(input);
    else fail("unknown work");
    if (verify) {
        FILE *fp = fopen(argv[3], "wb");
        if (!fp || fwrite(out.p, 1, out.n, fp) != out.n || fclose(fp)) fail("write verify");
    } else {
        static const char *hex = "0123456789abcdef";
        char s[129];
        for (size_t i = 0; i < 64; ++i) {
            unsigned char b = out.p[out.n == 1 ? 0 : i * (out.n - 1) / 63];
            s[2 * i] = hex[b >> 4];
            s[2 * i + 1] = hex[b & 15];
        }
        s[128] = 0;
        printf("%zu:%s\n", out.n, s);
    }
    free(out.p);
    free(input.p);
    return 0;
}
