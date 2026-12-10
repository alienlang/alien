/* tests/ml/fuzz/w3_num_parse_fuzz.c -- differential libFuzzer harness for the number and token parsers the Wave 3
 * engines use to size buffers: rt_parse_u64 / rt_parse_i64 / rt_parse_int / rt_parse_hex_u64 (rt_common.h),
 * rt_fast_u64 / rt_fast_int (rt_fast_ipc.h), rt_parse_scalar_val, rt_w2_split_ref (rt_cuda_compile.h bridge
 * "<n>[+<off>]" references), rt_st_parse_spec + rt_st_pct_decode (SAFETENSORS_SAVE_ADD "name[:d0xd1...]"),
 * rt_jag_parse_f / rt_jag_opts (jagged key=value options) and rt_optim_parse_f64.
 * Each parser is compared with an independent reference grammar: an acceptance mismatch (accepting a token the
 * strict grammar rejects, or a different value) is the class of bug that becomes a size bug downstream.
 *
 * Build (repo root):
 *   clang -std=c11 -O1 -g -fsanitize=fuzzer,address,undefined \
 *     -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread tests/ml/fuzz/w3_num_parse_fuzz.c \
 *     -o /tmp/w3_num_parse_fuzz -lm -ldl
 */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#include "../../../ext/ml/rt_safetensors.h"

static void die(const char *what, const char *tok) {
    fprintf(stderr, "\nW3_NUM_PARSE_FUZZ FAILURE: %s\ntoken: \"", what);
    for (const unsigned char *p = (const unsigned char *)tok; *p; ++p) {
        if (*p < 0x20 || *p >= 0x7f) fprintf(stderr, "\\x%02x", *p);
        else fputc(*p, stderr);
    }
    fprintf(stderr, "\"\n");
    abort();
}

/* Reference: unsigned decimal, digits only (leading zeros allowed), value <= max. */
static bool ref_u64(const char *s, uint64_t max, uint64_t *out) {
    if (!*s) return false;
    uint64_t v = 0;
    for (; *s; ++s) {
        if (*s < '0' || *s > '9') return false;
        unsigned d = (unsigned)(*s - '0');
        if (v > (max - d) / 10) return false;
        v = v * 10 + d;
    }
    *out = v;
    return true;
}

static bool ref_i64(const char *s, int64_t *out) {
    bool neg = *s == '-';
    uint64_t v;
    if (!ref_u64(s + neg, neg ? (uint64_t)INT64_MAX + 1 : (uint64_t)INT64_MAX, &v)) return false;
    *out = neg ? (int64_t)(0 - v) : (int64_t)v;
    return true;
}

static void check_ints(const char *tok) {
    uint64_t u = 0, ru = 0;
    bool a = rt_parse_u64(tok, &u), b = ref_u64(tok, UINT64_MAX, &ru);
    if (a != b || (a && u != ru)) die("rt_parse_u64 disagrees with the strict decimal grammar", tok);
    int64_t i = 0, ri = 0;
    a = rt_parse_i64(tok, &i);
    b = ref_i64(tok, &ri);
    if (a != b || (a && i != ri)) die("rt_parse_i64 disagrees with the strict decimal grammar", tok);
    int iv = 0;
    a = rt_parse_int(tok, &iv);
    b = ref_i64(tok, &ri) && ri >= INT_MIN && ri <= INT_MAX;
    if (a != b || (a && iv != (int)ri)) die("rt_parse_int disagrees", tok);
#ifdef ALIEN_ML_RT_FAST_IPC_H
    uint64_t fu = 0;
    a = rt_fast_u64(tok, &fu);
    b = ref_u64(tok, UINT64_MAX, &ru);
    if (a != b || (a && fu != ru)) die("rt_fast_u64 disagrees", tok);
    int fi = 0;
    a = rt_fast_int(tok, &fi);
    b = ref_i64(tok, &ri) && ri >= INT_MIN && ri <= INT_MAX;
    if (a != b || (a && fi != (int)ri)) die("rt_fast_int disagrees", tok);
#endif
    /* hex: optional 0x, then 1..16 hex digits after leading zeros */
    uint64_t hx = 0;
    a = rt_parse_hex_u64(tok, &hx);
    const char *h = tok;
    if (h[0] == '0' && (h[1] == 'x' || h[1] == 'X')) h += 2;
    bool hok = *h != '\0';
    uint64_t hv = 0;
    for (const char *p = h; *p && hok; ++p) {
        int d = isxdigit((unsigned char)*p) ? (isdigit((unsigned char)*p) ? *p - '0' : (tolower((unsigned char)*p) - 'a' + 10)) : -1;
        if (d < 0 || hv > (UINT64_MAX >> 4)) hok = false;
        else hv = hv * 16 + (uint64_t)d;
    }
    if (a != hok || (a && hx != hv)) die("rt_parse_hex_u64 disagrees", tok);
}

static void check_scalars(const char *tok) {
    static const RtDtype dts[] = {DT_F32, DT_F64, DT_F16, DT_BF16, DT_I32, DT_U32, DT_I64, DT_U64, DT_U8, DT_BOOL};
    for (size_t k = 0; k < sizeof(dts) / sizeof(*dts); ++k) {
        AlienArg arg;
        bool ok = rt_parse_scalar_val(dts[k], tok, &arg);
        if (!ok) continue;
        int64_t ri;
        uint64_t ru;
        switch (dts[k]) {
            case DT_I32: if (!ref_i64(tok, &ri) || ri < INT32_MIN || ri > INT32_MAX || arg.val.i32 != (int32_t)ri) die("i32 scalar", tok); break;
            case DT_U32: if (!ref_u64(tok, UINT32_MAX, &ru) || arg.val.u32 != (uint32_t)ru) die("u32 scalar", tok); break;
            case DT_I64: if (!ref_i64(tok, &ri) || arg.val.i64 != ri) die("i64 scalar", tok); break;
            case DT_U64: if (!ref_u64(tok, UINT64_MAX, &ru) || arg.val.u64 != ru) die("u64 scalar", tok); break;
            case DT_U8: if (!ref_i64(tok, &ri) || ri < 0 || ri > 255 || arg.val.b != (uint8_t)ri) die("u8 scalar", tok); break;
            case DT_BOOL: if (!ref_i64(tok, &ri) || arg.val.b != (ri != 0)) die("bool scalar", tok); break;
            default: break; /* floats: any strtod-accepted spelling (incl. nan/inf/hex) is the documented grammar */
        }
    }
}

static void check_split_ref(const char *tok) {
#ifdef RT_W2_SUFFIX_MAX
    uint64_t idx = 0;
    const char *suffix = NULL;
    bool a = rt_w2_split_ref(tok, &idx, &suffix);
    const char *plus = strchr(tok, '+');
    char head[64];
    size_t n = plus ? (size_t)(plus - tok) : strlen(tok);
    bool b = n > 0 && n < 32;
    uint64_t rv = 0;
    if (b) {
        memcpy(head, tok, n);
        head[n] = '\0';
        b = ref_u64(head, UINT64_MAX, &rv);
    }
    if (b && plus) {
        int64_t off;
        /* persist-asan C4 F-c-1: the "+<off>" suffix is capped at RT_W2_SUFFIX_MAX bytes (the bridge rewrite must fit
         * its token buffer), so a 30-digit (or zero-padded) offset is refused by the prescan and the executor alike. */
        b = strlen(plus) <= (size_t)RT_W2_SUFFIX_MAX && ref_i64(plus + 1, &off) && off >= 0;
    }
    if (a != b || (a && (idx != rv || strcmp(suffix, plus ? plus : "") != 0))) die("rt_w2_split_ref disagrees", tok);
    if (a) {
        /* The bridge rewrite must fit tokbuf[48] or fail cleanly: emulate rt_w2_bridge_exec's snprintf. */
        char tb[48];
        int w = snprintf(tb, sizeof(tb), "%" PRIu64 "%s", idx, suffix);
        (void)w;
    }
#else
    (void)tok;
#endif
}

static void check_spec(const char *tok) {
    RtStWriterEntry e;
    memset(&e, 0, sizeof(e));
    bool a = rt_st_parse_spec(tok, &e);
    if (!a) {
        free(e.name);
        return;
    }
    /* Reference: name part percent-decodes to valid, non-empty UTF-8 without NUL; shape part is "s" or
     * 1..8 strict decimal dims separated by 'x', each <= UINT64_MAX. */
    const char *colon = strchr(tok, ':');
    if (colon) {
        const char *p = colon + 1;
        if (strcmp(p, "s") == 0) {
            if (e.rank != 0) die("scalar spec rank", tok);
        } else {
            uint8_t r = 0;
            for (;;) {
                const char *x = strchr(p, 'x');
                size_t n = x ? (size_t)(x - p) : strlen(p);
                char d[4608];
                uint64_t v;
                if (n == 0 || n >= sizeof(d)) die("spec accepted an empty/huge dim", tok);
                memcpy(d, p, n);
                d[n] = '\0';
                if (!ref_u64(d, UINT64_MAX, &v)) die("spec accepted a non-decimal or overflowing dim", tok);
                if (r >= RT_ST_MAX_RANK || e.shape[r] != v) die("spec dim value mismatch", tok);
                r++;
                if (!x) break;
                p = x + 1;
            }
            if (r != e.rank) die("spec rank mismatch", tok);
        }
    } else if (e.rank != 0xff) {
        die("spec without shape must keep the slot's shape (rank 0xff)", tok);
    }
    if (!e.name || e.name_len == 0 || strlen(e.name) != e.name_len) die("spec name", tok);
    size_t i = 0;
    while (i < e.name_len) {
        size_t l = rt_st_utf8_len((const uint8_t *)e.name + i, (const uint8_t *)e.name + e.name_len);
        if (!l) die("spec accepted a name that is not UTF-8", tok);
        i += l;
    }
    free(e.name);
}

static void check_floats(const char *tok) {
#ifdef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
    double v = 0;
    if (rt_jag_parse_f(tok, &v) && !isfinite(v)) die("rt_jag_parse_f returned a non-finite value", tok);
#endif
    double o = 0;
    if (rt_optim_parse_f64(tok, &o)) {
        char *end = NULL;
        double r = strtod(tok, &end);
        if (!(r == o || (isnan(r) && isnan(o)))) die("rt_optim_parse_f64 value", tok);
    }
}

static RtState *g_st;

static void check_jag_opts(char *line) {
#ifdef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
    char *toks[32];
    int n = 0;
    for (char *save = NULL, *t = strtok_r(line, " ", &save); t && n < 32; t = strtok_r(NULL, " ", &save)) toks[n++] = t;
    RtJagOpts o;
    char code[64] = {0}, buf[256] = {0};
    if (rt_jag_opts(g_st, toks, 0, n, 0xffffffffu, &o, code, buf, sizeof(buf))) {
        if (o.has_P && (o.P < -1 || o.P > 1000000000)) die("jagged P out of the clamp", line);
        if (o.has_NB && (o.NB < -1 || o.NB > 1000000000)) die("jagged NB out of the clamp", line);
        if (!isfinite(o.eps) || !isfinite(o.ts_div)) die("jagged eps/ts_div not finite", line);
    } else if (!code[0]) {
        die("rt_jag_opts failed without an error code", line);
    }
#else
    (void)g_st;
    (void)line;
#endif
}

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    (void)argv;
    g_st = (RtState *)calloc(1, sizeof(RtState));
    if (!g_st) abort();
    return 0;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size == 0 || size > 8192) return 0;
    char *tok = (char *)malloc(size + 1);
    memcpy(tok, data + 1, size - 1);
    tok[size - 1] = '\0';
    size_t len = strlen(tok); /* tokens never contain NUL on the wire */
    unsigned mode = data[0] % 6;
    if (mode != 5 && (memchr(tok, ' ', len) || memchr(tok, '\t', len))) mode = 5; /* split_ws never yields these */
    switch (mode) {
        case 0: check_ints(tok); break;
        case 1: check_scalars(tok); break;
        case 2: check_split_ref(tok); break;
        case 3: check_spec(tok); break;
        case 4: check_floats(tok); break;
        case 5: check_jag_opts(tok); break;
    }
    free(tok);
    return 0;
}
