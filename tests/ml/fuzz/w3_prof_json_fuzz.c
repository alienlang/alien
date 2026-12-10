/* tests/ml/fuzz/w3_prof_json_fuzz.c -- libFuzzer harness for the CUDA profiler's JSON output
 * (ext/ml/rt_cuda_profile.h: PROF_MARK validation, rt_prof_begin*, rt_prof_report, rt_prof_trace).
 *
 * Builds RtCudaProfile samples straight from fuzz bytes through the real entry points:
 *   - PROF_MARK / PROF_ENABLE / PROF_RESET / PROF_REPORT through rt_prof_rpc (wire validation included),
 *   - raw names as rt_prof_begin stores them (verb, kernel and extension-op names, snprintf into 128 bytes),
 *   - rt_prof_begin_op / rt_prof_begin_compute / graph / copy samples with fuzzed tokens and slots,
 *   - fake CUDA events whose create/record/sync/elapsed results (including NaN, Inf, negative, subnormal
 *     timings and failures) come from the input.
 * Every PROF_REPORT payload (also after the wire's control-byte scrub) and every Chrome trace is parsed by the
 * strict RFC 8259 parser in w3_json_strict.h and checked for structure, counts, finite numbers and a byte-exact
 * round trip of every sample name. rt_prof_utf8 is checked differentially against the parser's UTF-8 decoder.
 * Names that are not valid UTF-8 (only the raw, non-wire paths can store them) must still give strict JSON: since
 * persist-asan C4 L-R1, rt_prof_json_string writes every byte that does not start a well-formed UTF-8 sequence as
 * \ufffd, and the round trip compares against that replacement (computed with the parser's own UTF-8 decoder).
 *
 * Build (repo root):
 *   clang -std=c11 -O1 -g -fsanitize=fuzzer,address,undefined \
 *     -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread tests/ml/fuzz/w3_prof_json_fuzz.c \
 *     -o /tmp/w3_prof_json_fuzz -lm -ldl
 */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

#include "w3_json_strict.h"

#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
struct CUevent_st { int id; };

/* ---- fake CUDA events, driven by the input ---- */
static struct CUevent_st g_ev_pool[RT_PROF_MAX_SAMPLES * 2 + 64];
static size_t g_ev_next;
static long g_ev_live;
static unsigned g_fail_mask;    /* bit0 create, bit1 record, bit2 sync, bit3 elapsed */
static unsigned g_fail_period;  /* fail every Nth call of the masked kinds (0 = never) */
static unsigned g_calls;
static float g_elapsed[4];
static unsigned g_elapsed_i;

static bool fk_fail(unsigned bit) {
    ++g_calls;
    return (g_fail_mask & bit) && g_fail_period && (g_calls % g_fail_period) == 0;
}
static CUresult fk_create(CUevent *e, unsigned int flags) {
    (void)flags;
    if (fk_fail(1)) return (CUresult)2;
    if (g_ev_next >= sizeof(g_ev_pool) / sizeof(*g_ev_pool)) g_ev_next = 0;
    *e = &g_ev_pool[g_ev_next++];
    g_ev_live++;
    return CUDA_SUCCESS;
}
static CUresult fk_record(CUevent e, CUstream s) {
    (void)s;
    if (!e) abort(); /* recording a NULL event is a profiler bug */
    return fk_fail(2) ? (CUresult)400 : CUDA_SUCCESS;
}
static CUresult fk_sync(CUevent e) {
    if (!e) abort();
    return fk_fail(4) ? (CUresult)400 : CUDA_SUCCESS;
}
static CUresult fk_destroy(CUevent e) {
    if (!e) abort();
    g_ev_live--;
    return CUDA_SUCCESS;
}
static CUresult fk_elapsed(float *ms, CUevent a, CUevent b) {
    if (!a || !b || !ms) abort();
    if (fk_fail(8)) return (CUresult)400;
    *ms = g_elapsed[g_elapsed_i++ & 3];
    return CUDA_SUCCESS;
}

/* ---- input reader ---- */
typedef struct {
    const uint8_t *d;
    size_t n, i;
} Rd;
static unsigned rd_u8(Rd *r) { return r->i < r->n ? r->d[r->i++] : 0; }
static unsigned rd_u16(Rd *r) { unsigned a = rd_u8(r); return a | (rd_u8(r) << 8); }
static uint32_t rd_u32(Rd *r) { uint32_t a = rd_u16(r); return a | ((uint32_t)rd_u16(r) << 16); }
static bool rd_more(const Rd *r) { return r->i < r->n; }
/* Copies up to max bytes into out (NUL-terminated), dropping NULs and (if no_ws) space/tab. */
static size_t rd_bytes(Rd *r, char *out, size_t max, bool no_ws) {
    size_t len = rd_u8(r);
    if (max > 255) len |= (size_t)(rd_u8(r) & 1) << 8;
    if (len > max) len = max;
    size_t o = 0;
    for (size_t k = 0; k < len && rd_more(r); ++k) {
        unsigned char c = (unsigned char)rd_u8(r);
        if (c == 0 || (no_ws && (c == ' ' || c == '\t'))) continue;
        out[o++] = (char)c;
    }
    out[o] = '\0';
    return o;
}

static RtState *g_st;
static bool g_lenient;      /* a raw (non-wire) name that is not valid UTF-8 was stored (kept for debugging: since C4 L-R1 the JSON must stay strict anyway) */
static CUstream g_streams[8];
static uint64_t g_handles[6];
static size_t g_marks_ok;

static void die(const char *what, const char *doc, size_t n) {
    fprintf(stderr, "\nW3_PROF_JSON_FUZZ FAILURE: %s\n", what);
    if (doc) {
        fprintf(stderr, "document (%zu bytes): ", n);
        fwrite(doc, 1, n > 4000 ? 4000 : n, stderr);
        fputc('\n', stderr);
    }
    abort();
}

static void note_raw_name(const char *name) {
    char stored[RT_PROF_NAME_BYTES];
    snprintf(stored, sizeof(stored), "%s", name);
    if (!wj_utf8_valid((const unsigned char *)stored, strlen(stored))) g_lenient = true;
}

static bool num_ok(const WjNode *v, bool nullable) {
    if (!v) return false;
    if (v->type == WJ_NULL) return nullable;
    return v->type == WJ_NUM && isfinite(v->num) && v->num >= 0;
}

static bool str_eq(const WjNode *v, const char *s) {
    return v && v->type == WJ_STR && v->str_len == strlen(s) && memcmp(v->str, s, v->str_len) == 0;
}

/* True when v is the JSON string rt_prof_json_string must emit for the stored name raw: well-formed UTF-8
 * sequences verbatim, every other byte replaced by U+FFFD (EF BF BD). */
static bool name_eq(const WjNode *v, const char *raw) {
    if (!v || v->type != WJ_STR) return false;
    size_t n = strlen(raw), o = 0;
    char want[RT_PROF_NAME_BYTES * 3 + 1];
    for (size_t i = 0; i < n;) {
        size_t l = wj_utf8_len((const unsigned char *)raw + i, n - i);
        if (l == 0) {
            memcpy(want + o, "\xef\xbf\xbd", 3);
            o += 3;
            ++i;
        } else {
            memcpy(want + o, raw + i, l);
            o += l;
            i += l;
        }
    }
    return v->str_len == o && memcmp(v->str, want, o) == 0;
}

static int cmp_name(const void *a, const void *b) {
    return strcmp(*(const char *const *)a, *(const char *const *)b);
}

static void check_report(const char *doc, size_t n) {
    const char *err = NULL;
    size_t at = 0;
    WjNode *v = wj_parse(doc, n, false, &err, &at);
    if (!v) {
        char m[160];
        snprintf(m, sizeof(m), "PROF_REPORT is not strict JSON: %s at byte %zu", err, at);
        die(m, doc, n);
    }
    const struct RtCudaProfile *p = g_st->profile;
    size_t ev = 0, mk = 0;
    const char **names = (const char **)malloc(sizeof(char *) * (p ? p->count + 1 : 1));
    for (size_t i = 0; p && i < p->count; ++i) {
        const RtProfSample *s = &p->samples[i];
        if (s->failed) continue;
        if (s->mark) mk++;
        else names[ev++] = s->name;
    }
    qsort(names, ev, sizeof(*names), cmp_name);
    WjNode *ops = wj_get(v, "ops");
    if (v->type != WJ_OBJ || v->n != 5 || !num_ok(wj_get(v, "events"), false) || !num_ok(wj_get(v, "marks"), false) ||
        !num_ok(wj_get(v, "dropped"), false) || !num_ok(wj_get(v, "total_us"), false) || !ops || ops->type != WJ_ARR)
        die("PROF_REPORT top-level structure", doc, n);
    if ((size_t)wj_get(v, "events")->num != ev || (size_t)wj_get(v, "marks")->num != mk)
        die("PROF_REPORT events/marks counts disagree with the sample ring", doc, n);
    size_t gi = 0, total = 0;
    for (size_t k = 0; k < ops->n; ++k) {
        WjNode *o = ops->kids[k];
        static const char *const keys[] = {"count", "total_us", "min_us", "median_us", "p99_us", "pct_total"};
        static const char *const nkeys[] = {"bytes", "flops", "arithmetic_intensity", "bandwidth_gbps", "gflops"};
        if (o->type != WJ_OBJ || o->n != 12) die("PROF_REPORT op is not a 12-key object", doc, n);
        for (size_t q = 0; q < 6; ++q) if (!num_ok(wj_get(o, keys[q]), false)) die("PROF_REPORT op metric", doc, n);
        for (size_t q = 0; q < 5; ++q) if (!num_ok(wj_get(o, nkeys[q]), true)) die("PROF_REPORT op roofline metric", doc, n);
        WjNode *nm = wj_get(o, "name");
        size_t cnt = (size_t)wj_get(o, "count")->num;
        if (!nm || nm->type != WJ_STR || cnt == 0 || gi + cnt > ev) die("PROF_REPORT op name/count", doc, n);
        if (!name_eq(nm, names[gi])) die("PROF_REPORT op name does not round-trip the stored sample name", doc, n);
        for (size_t q = gi; q < gi + cnt; ++q)
            if (strcmp(names[q], names[gi]) != 0) die("PROF_REPORT op groups different names", doc, n);
        if (gi + cnt < ev && strcmp(names[gi + cnt], names[gi]) == 0) die("PROF_REPORT split one name", doc, n);
        if (wj_get(o, "pct_total")->num > 100.0 + 1e-6) die("PROF_REPORT pct_total > 100", doc, n);
        gi += cnt;
        total += cnt;
    }
    if (total != ev) die("PROF_REPORT op counts do not sum to events", doc, n);
    free(names);
    wj_free(v);
}

static void check_trace(const char *doc, size_t n) {
    const char *err = NULL;
    size_t at = 0;
    WjNode *v = wj_parse(doc, n, false, &err, &at);
    if (!v) {
        char m[160];
        snprintf(m, sizeof(m), "Chrome trace is not strict JSON: %s at byte %zu", err, at);
        die(m, doc, n);
    }
    WjNode *evs = wj_get(v, "traceEvents");
    if (v->type != WJ_OBJ || v->n != 3 || !evs || evs->type != WJ_ARR || !str_eq(wj_get(v, "displayTimeUnit"), "us") ||
        !num_ok(wj_get(v, "dropped"), false))
        die("trace top-level structure", doc, n);
    const struct RtCudaProfile *p = g_st->profile;
    size_t k = 0;
    for (size_t i = 0; p && i < p->count; ++i) {
        const RtProfSample *s = &p->samples[i];
        if (s->failed) continue;
        if (k >= evs->n) die("trace has fewer events than live samples", doc, n);
        WjNode *e = evs->kids[k++];
        if (e->type != WJ_OBJ || !name_eq(wj_get(e, "name"), s->name)) die("trace event name round trip", doc, n);
        if (!str_eq(wj_get(e, "cat"), "cuda") || !str_eq(wj_get(e, "ph"), s->mark ? "i" : "X") ||
            !num_ok(wj_get(e, "ts"), false) || !num_ok(wj_get(e, "pid"), false))
            die("trace event fields", doc, n);
        WjNode *tid = wj_get(e, "tid");
        if (!num_ok(tid, false) || tid->num < 1 || tid->num > p->stream_count) die("trace event tid", doc, n);
        if (s->mark) {
            if (e->n != 7 || !str_eq(wj_get(e, "s"), "t")) die("trace instant event", doc, n);
        } else {
            WjNode *a = wj_get(e, "args");
            if (e->n != 8 || !num_ok(wj_get(e, "dur"), false) || !a || a->type != WJ_OBJ || a->n != 3 ||
                !wj_get(a, "repeat") || wj_get(a, "repeat")->type != WJ_NUM || !num_ok(wj_get(a, "bytes"), true) ||
                !num_ok(wj_get(a, "flops"), true))
                die("trace complete event", doc, n);
        }
    }
    if (k != evs->n) die("trace has more events than live samples", doc, n);
    wj_free(v);
}

static void do_report(void) {
    char *payload = NULL;
    const char *code = NULL, *msg = NULL;
    if (!rt_prof_rpc(g_st, "PROF_REPORT", "", &payload, &code, &msg) || code) {
        free(payload);
        die("PROF_REPORT failed", msg, msg ? strlen(msg) : 0);
    }
    size_t n = strlen(payload);
    check_report(payload, n);
    /* The wire scrubs control bytes and DEL to '?' (rt_wire_emit_payload): the scrubbed reply must stay valid. */
    for (size_t i = 0; i < n; ++i) {
        unsigned char c = (unsigned char)payload[i];
        if (c < 0x20) die("PROF_REPORT payload carries a raw control byte", payload, n);
        if (c == 0x7f) payload[i] = '?';
    }
    const char *err = NULL;
    WjNode *v = wj_parse(payload, n, false, &err, NULL);
    if (!v) die("PROF_REPORT payload is not JSON after the wire scrub", payload, n);
    wj_free(v);
    free(payload);
}

static void do_trace(void) {
    char *buf = NULL;
    size_t n = 0;
    FILE *f = open_memstream(&buf, &n);
    if (!f) abort();
    rt_prof_resolve(g_st);
    rt_prof_trace(g_st, f);
    fclose(f);
    check_trace(buf, n);
    free(buf);
}

static void do_mark_rpc(const char *label) {
    char *payload = NULL;
    const char *code = NULL, *msg = NULL;
    size_t before = g_st->profile ? g_st->profile->count : 0;
    bool full = g_st->profile && g_st->profile->count == RT_PROF_MAX_SAMPLES;
    if (!rt_prof_rpc(g_st, "PROF_MARK", label, &payload, &code, &msg)) die("PROF_MARK not recognized", NULL, 0);
    free(payload);
    size_t len = strlen(label);
    bool ctl = false;
    for (size_t i = 0; i < len; ++i)
        if ((unsigned char)label[i] < 0x20 || (unsigned char)label[i] == 0x7f) ctl = true;
    bool strict_ok = len > 0 && len < RT_PROF_NAME_BYTES && !ctl && wj_utf8_valid((const unsigned char *)label, len);
    bool parse_rejected = code && strcmp(code, "ERR_PARSE") == 0;
    if (strict_ok == parse_rejected) {
        /* Differential: rt_prof_rpc's label validation (rt_prof_valid_text + rt_prof_utf8 + length) must agree
         * with the strict UTF-8 decoder, or a marker that breaks the trace JSON (or a valid one) slips through. */
        die(strict_ok ? "PROF_MARK rejected a valid UTF-8 label" : "PROF_MARK accepted a label that is not strict UTF-8 text",
            label, len);
    }
    if (!code && g_st->profile) {
        size_t after = g_st->profile->count;
        if (after != before + 1 || strcmp(g_st->profile->samples[after - 1].name, label) != 0)
            die("PROF_MARK did not store the label verbatim", label, len);
        g_marks_ok++;
    }
    if (full && !code) die("PROF_MARK on a full ring succeeded", NULL, 0);
}

static const char *const k_ext_names[] = {
    "TBE_FWD", "TBE_FWD_F16", "TBE_", "QUANT_", "QUANT_WARMUP", "XFORM_", "XFORM_RMSNORM_FWD", "DLRM_INTERACT_",
    "BIAS_RELU_", "RELU_BIAS_", "ADAM_", "BCE_", "HINGE_", "COPY_2D_", "COPY_3D_", "UNPACK_SHARDED_", "SAMPLE_",
    "SWIGLU_SPLIT_", "OPTIM_MULTI_", "W4T_", "FLASH_ATTN_FWD", "FLASH_ATTN_BWD", "PAGED_KV_WRITE",
    "PAGED_ATTN_DECODE", "DIST_SEND", "DIST_ALLTOALL", "OPTIM_PACK_LIST", "OPTIM_STATE_SET", "GEMM_INTO",
    "BMM_INTO", "GEMM_INTO_BF16", "LT_GEMM", "GEMM", "BMM", "FILL", "CAST", "COPY_STRIDED", "UNKNOWN_",
};
static const char *const k_tok_words[] = {
    "0", "1", "2", "3", "7", "64", "-1", "none", "relu", "f32", "bf16", "f16", "i32", "u8", "bool", "f64",
    "2147483647", "4294967296", "9223372036854775807", "-9223372036854775808", "18446744073709551615",
    "18446744073709551616", "r:0", "r:1", "r:7", "r:99", "r:-1", "h:", "r:", "1e309", "nan",
};

/* Builds one token into buf: a handle (plain, h:, or with +off), a word, or raw fuzz bytes. */
static char *make_tok(Rd *r, char *buf, size_t cap) {
    unsigned kind = rd_u8(r) % 6;
    if (kind == 0 || kind == 1) {
        uint64_t h = g_handles[rd_u8(r) % 6];
        snprintf(buf, cap, kind == 0 ? "%" PRIu64 : "h:%" PRIu64, h);
    } else if (kind == 2 || kind == 3) {
        snprintf(buf, cap, "%s", k_tok_words[rd_u8(r) % (sizeof(k_tok_words) / sizeof(*k_tok_words))]);
    } else if (kind == 4) {
        snprintf(buf, cap, "%u", rd_u32(r));
    } else {
        rd_bytes(r, buf, cap - 1 > 64 ? 64 : cap - 1, true);
        if (!buf[0]) snprintf(buf, cap, "0");
    }
    return buf;
}

static void setup_state(void) {
    g_st = (RtState *)calloc(1, sizeof(RtState));
    if (!g_st) abort();
    g_st->dir_fd = -1;
    g_st->lock_fd = -1;
    g_st->is_cuda = true;
    g_st->cu.loaded = true;
    g_st->cu.is_mock = false;
    g_st->cu.cuEventCreate = fk_create;
    g_st->cu.cuEventRecord = fk_record;
    g_st->cu.cuEventSynchronize = fk_sync;
    g_st->cu.cuEventDestroy_v2 = fk_destroy;
    g_st->cu.cuEventElapsedTime = fk_elapsed;
    for (int i = 0; i < 8; ++i) g_streams[i] = (CUstream)(uintptr_t)(0x1000 + 0x40 * i);
    /* Live slots: f32[4096], bf16[256], i32[64], u8[0], f64[1] and one stale handle. */
    static const RtDtype dts[5] = {DT_F32, DT_BF16, DT_I32, DT_U8, DT_F64};
    static const int64_t ns[5] = {4096, 256, 64, 0, 1};
    for (int i = 0; i < 5; ++i) {
        RtSlot *s = &g_st->slots[i + 1];
        s->in_use = true;
        s->gen = 3;
        s->dtype = dts[i];
        s->numel = ns[i];
        s->nbytes = (size_t)ns[i] * rt_dtype_size(dts[i]);
        s->is_cuda = true;
        s->dev_ptr = (CUdeviceptr)(0x100000u * (unsigned)(i + 1));
        g_handles[i] = rt_make_handle(i + 1, 3);
    }
    g_handles[5] = rt_make_handle(1, 2); /* stale generation */
}

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    (void)argv;
    wj_selftest();
    setup_state();
    return 0;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    Rd r = {data, size, 0};
    g_lenient = false;
    g_fail_mask = 0;
    g_fail_period = 0;
    g_calls = 0;
    g_elapsed[0] = 0.5f; g_elapsed[1] = 0.25f; g_elapsed[2] = 1.0f; g_elapsed[3] = 0.125f;
    g_elapsed_i = 0;
    g_marks_ok = 0;
    g_st->cu.stream = g_streams[0];
    {
        char *pl = NULL;
        const char *code = NULL, *msg = NULL;
        rt_prof_rpc(g_st, "PROF_ENABLE", "1", &pl, &code, &msg);
        if (code) die("PROF_ENABLE 1 failed", msg, strlen(msg));
    }
    char name[600], toks_buf[24][80];
    char *toks[24];
    int steps = 0;
    while (rd_more(&r) && steps++ < 400) {
        unsigned op = rd_u8(&r) % 14;
        switch (op) {
            case 0: { /* PROF_MARK through the wire validation */
                rd_bytes(&r, name, 300, false);
                do_mark_rpc(name);
                break;
            }
            case 1: { /* raw name as rt_prof_begin stores it (verb / op names) */
                rd_bytes(&r, name, 400, false);
                unsigned fl = rd_u8(&r);
                note_raw_name(name);
                RtProfSample *s = rt_prof_begin(g_st, g_st->cu.stream, name, (fl & 4) ? 1e3 : RT_PROF_UNKNOWN,
                                                (fl & 8) ? 2e3 : RT_PROF_UNKNOWN, (int)(fl >> 4), (fl & 1) != 0);
                if (s && !(fl & 1)) rt_prof_end(g_st, s, (fl & 2) != 0);
                break;
            }
            case 2: { /* kernel name: rt_kernel_load keeps < 128 bytes, rt_prof_begin_kernel snprintfs it */
                RtKernel k;
                memset(&k, 0, sizeof(k));
                rd_bytes(&r, name, 300, false);
                snprintf(k.name, sizeof(k.name), "%s", name);
                note_raw_name(k.name);
                RtProfSample *s = rt_prof_begin_kernel(g_st, &k);
                rt_prof_end(g_st, s, (rd_u8(&r) & 1) != 0);
                break;
            }
            case 3:
            case 4: { /* extension op (rt_prof_begin_op) or compute verb (rt_prof_begin_compute) */
                const char *base = k_ext_names[rd_u8(&r) % (sizeof(k_ext_names) / sizeof(*k_ext_names))];
                char suffix[200];
                rd_bytes(&r, suffix, (rd_u8(&r) & 3) == 0 ? 190 : 0, true);
                snprintf(toks_buf[0], sizeof(toks_buf[0]), "%s%s", base, suffix);
                char verb[400];
                snprintf(verb, sizeof(verb), "%s%s", base, suffix);
                note_raw_name(verb);
                toks[0] = verb;
                int ntoks = 1 + (int)(rd_u8(&r) % 20);
                for (int t = 1; t < ntoks; ++t) toks[t] = make_tok(&r, toks_buf[t], sizeof(toks_buf[t]));
                RtProfSample *s;
                if (op == 3) {
                    s = rt_prof_begin_op(g_st, toks, ntoks, (rd_u8(&r) & 3) != 0);
                } else {
                    uint64_t regs[8];
                    for (int q = 0; q < 8; ++q) regs[q] = g_handles[(q + rd_u8(&r)) % 6];
                    s = rt_prof_begin_compute(g_st, toks, ntoks, (rd_u8(&r) & 1) ? regs : NULL, (int)(rd_u8(&r) % 9));
                }
                rt_prof_end(g_st, s, (rd_u8(&r) & 1) != 0);
                break;
            }
            case 5: { /* graph replay and copy samples */
                RtProfSample *s;
                if (rd_u8(&r) & 1) {
                    s = rt_prof_begin_graph(g_st, (int)rd_u32(&r));
                } else {
                    s = rt_prof_begin_copy(g_st, &g_st->slots[1 + rd_u8(&r) % 5], &g_st->slots[1 + rd_u8(&r) % 5]);
                }
                rt_prof_end(g_st, s, (rd_u8(&r) & 1) != 0);
                break;
            }
            case 6: { /* control verbs (valid and malformed) */
                static const char *const ctl[][2] = {
                    {"PROF_ENABLE", "1"}, {"PROF_ENABLE", "0"}, {"PROF_RESET", ""}, {"PROF_ENABLE", "2"},
                    {"PROF_RESET", "x"}, {"PROF_REPORT", "x"}, {"PROF_MARK", ""}, {"PROF_EXPORT_CHROME", ""},
                };
                unsigned c = rd_u8(&r) % 8;
                char *pl = NULL;
                const char *code = NULL, *msg = NULL;
                rt_prof_rpc(g_st, ctl[c][0], ctl[c][1], &pl, &code, &msg);
                free(pl);
                if (c >= 3 && (!code || strcmp(code, "ERR_PARSE") != 0)) die("malformed profiler control accepted", NULL, 0);
                break;
            }
            case 7: { /* timings and event failures for the next resolves */
                for (int q = 0; q < 4; ++q) {
                    uint32_t bits = rd_u32(&r);
                    float f;
                    memcpy(&f, &bits, sizeof(f));
                    g_elapsed[q] = f;
                }
                g_fail_mask = rd_u8(&r) & 15;
                g_fail_period = rd_u8(&r) % 5;
                break;
            }
            case 8:
                g_st->cu.stream = g_streams[rd_u8(&r) % 8];
                break;
            case 9:
                do_report();
                break;
            case 10:
                do_trace();
                break;
            case 11: { /* bulk markers: drive the 8192-sample ring to (and past) full */
                unsigned n = rd_u16(&r);
                n = (rd_u8(&r) == 0xab) ? n % 9000 : n % 96; /* a full ring is expensive to validate: keep it rare */
                rd_bytes(&r, name, 100, false);
                bool utf8 = wj_utf8_valid((const unsigned char *)name, strlen(name));
                if (!utf8) g_lenient = true;
                for (unsigned q = 0; q < n; ++q) {
                    char nm[160];
                    snprintf(nm, sizeof(nm), "%s%u", name, q % 7);
                    if (!rt_prof_begin(g_st, g_st->cu.stream, nm, RT_PROF_UNKNOWN, RT_PROF_UNKNOWN, 1, (q & 1) != 0) &&
                        g_st->profile && g_st->profile->count < RT_PROF_MAX_SAMPLES && !g_fail_mask)
                        die("rt_prof_begin dropped a sample with room in the ring", NULL, 0);
                }
                break;
            }
            case 12: { /* interleaved begin/end: end the older sample first */
                RtProfSample *a = rt_prof_begin(g_st, g_st->cu.stream, "OUTER", 1, 1, 1, false);
                RtProfSample *b = rt_prof_begin(g_st, g_st->cu.stream, "INNER", 1, 1, 1, false);
                unsigned fl = rd_u8(&r);
                rt_prof_end(g_st, a, (fl & 1) != 0);
                rt_prof_end(g_st, b, (fl & 2) != 0);
                break;
            }
            case 13: { /* raw multi-byte names cut at the 127-byte boundary */
                static const char *const mb[] = {"\xc3\xa9", "\xe2\x82\xac", "\xf0\x9f\x98\x80", "\"", "\\", "\x7f", "\x01"};
                unsigned pad = rd_u8(&r) % 130, which = rd_u8(&r) % 7;
                size_t o = 0;
                for (unsigned q = 0; q < pad && o < sizeof(name) - 8; ++q) name[o++] = 'A';
                for (unsigned q = 0; q < 3 && o < sizeof(name) - 8; ++q) {
                    memcpy(name + o, mb[which], strlen(mb[which]));
                    o += strlen(mb[which]);
                }
                name[o] = '\0';
                /* A PROF_MARK of this text is either accepted whole (< 128 bytes) or refused; never truncated. */
                do_mark_rpc(name);
                note_raw_name(name);
                RtProfSample *s = rt_prof_begin(g_st, g_st->cu.stream, name, 1, 1, 1, false);
                rt_prof_end(g_st, s, true);
                break;
            }
        }
    }
    do_report();
    do_trace();
    rt_prof_clear(g_st);
    if (g_ev_live != 0) {
        char m[96];
        snprintf(m, sizeof(m), "CUDA event leak: %ld events alive after PROF_RESET-equivalent teardown", g_ev_live);
        die(m, NULL, 0);
    }
    return 0;
}
#else /* !ALIEN_ML_RT_CUDA_PROFILE_H: standalone strict JSON + UTF-8 oracle fuzz mode */
int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    (void)argv;
    wj_selftest();
    return 0;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size > 65536) return 0;
    const char *err = NULL;
    size_t at = 0;
    WjNode *strict = wj_parse((const char *)data, size, false, &err, &at);
    if (strict) wj_free(strict);
    WjNode *lenient = wj_parse((const char *)data, size, true, &err, &at);
    if (lenient) wj_free(lenient);
    bool valid = wj_utf8_valid(data, size);
    /* Build a strict JSON string encoding of data with U+FFFD for non-UTF-8 bytes and verify round-trip. */
    size_t cap = size * 6 + 32;
    char *enc = (char *)malloc(cap);
    if (!enc) abort();
    size_t o = 0;
    enc[o++] = '"';
    for (size_t i = 0; i < size;) {
        unsigned char c = data[i];
        if (c == '"' || c == '\\') {
            enc[o++] = '\\';
            enc[o++] = (char)c;
            ++i;
        } else if (c < 0x20) {
            o += (size_t)snprintf(enc + o, cap - o, "\\u%04x", (unsigned)c);
            ++i;
        } else if (c < 0x80) {
            enc[o++] = (char)c;
            ++i;
        } else {
            size_t l = wj_utf8_len(data + i, size - i);
            if (l == 0) {
                memcpy(enc + o, "\\ufffd", 6);
                o += 6;
                ++i;
            } else {
                memcpy(enc + o, data + i, l);
                o += l;
                i += l;
            }
        }
    }
    enc[o++] = '"';
    enc[o] = '\0';
    WjNode *rt = wj_parse(enc, o, false, &err, &at);
    if (!rt || rt->type != WJ_STR) abort();
    if (valid && (rt->str_len != size || memcmp(rt->str, data, size) != 0)) abort();
    wj_free(rt);
    free(enc);
    return 0;
}
#endif /* ALIEN_ML_RT_CUDA_PROFILE_H */
