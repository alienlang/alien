/* tests/ml/fuzz/w3_num_parse_fuzz.c -- Thin C11 ABI + libFuzzer entry for w3_num_parse_fuzz.aln. */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#include "../../../ext/ml/rt_safetensors.h"

extern int aln_w3np_fuzz_one(const uint8_t *data, size_t size);
static RtState *g_st;
_Static_assert(DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 && DT_BOOL == 6 && DT_U8 == 9,
               "RtDtype enum mismatch with w3_num_parse_fuzz.aln");

int w3np_parse_u64(const char *s, uint64_t *o) { return rt_parse_u64(s, o) ? 1 : 0; }
int w3np_parse_i64(const char *s, int64_t *o) { return rt_parse_i64(s, o) ? 1 : 0; }
int w3np_parse_int(const char *s, int *o) { return rt_parse_int(s, o) ? 1 : 0; }
int w3np_parse_hex(const char *s, uint64_t *o) { return rt_parse_hex_u64(s, o) ? 1 : 0; }
int w3np_has_fast(void) {
#ifdef ALIEN_ML_RT_FAST_IPC_H
    return 1;
#else
    return 0;
#endif
}
int w3np_fast_u64(const char *s, uint64_t *o) {
#ifdef ALIEN_ML_RT_FAST_IPC_H
    return rt_fast_u64(s, o) ? 1 : 0;
#else
    (void)s; (void)o; return 0;
#endif
}
int w3np_fast_int(const char *s, int *o) {
#ifdef ALIEN_ML_RT_FAST_IPC_H
    return rt_fast_int(s, o) ? 1 : 0;
#else
    (void)s; (void)o; return 0;
#endif
}
int w3np_scalar_val(int dt, const char *tok, uint64_t *val_out) {
    AlienArg a; memset(&a, 0, sizeof(a));
    if (!rt_parse_scalar_val((RtDtype)dt, tok, &a)) return 0;
    switch ((RtDtype)dt) {
        case DT_I32: *val_out = (uint64_t)(int64_t)a.val.i32; break;
        case DT_U32: *val_out = (uint64_t)a.val.u32; break;
        case DT_I64: *val_out = (uint64_t)a.val.i64; break;
        case DT_U64: *val_out = a.val.u64; break;
        case DT_U8: case DT_BOOL: *val_out = (uint64_t)a.val.b; break;
        default: *val_out = 0; break;
    }
    return 1;
}
int w3np_suffix_max(void) {
#ifdef RT_W2_SUFFIX_MAX
    return RT_W2_SUFFIX_MAX;
#else
    return -1;
#endif
}
int w3np_split_ref(const char *tok, uint64_t *idx, const char **suf) {
#ifdef RT_W2_SUFFIX_MAX
    return rt_w2_split_ref(tok, idx, suf) ? 1 : 0;
#else
    (void)tok; (void)idx; (void)suf; return 0;
#endif
}
int w3np_parse_spec(const char *tok, int *rank_out, uint64_t *shape8, char **name_out, size_t *nlen_out) {
    RtStWriterEntry e; memset(&e, 0, sizeof(e));
    if (!rt_st_parse_spec(tok, &e)) { free(e.name); return 0; }
    *rank_out = (int)e.rank;
    for (int i = 0; i < RT_ST_MAX_RANK; ++i) shape8[i] = e.shape[i];
    *name_out = e.name; *nlen_out = e.name_len; return 1;
}
size_t w3np_st_utf8_len(const uint8_t *p, size_t n) { return rt_st_utf8_len(p, p + n); }
int w3np_jag_parse_f(const char *tok, double *o) {
#ifdef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
    return rt_jag_parse_f(tok, o) ? 1 : 0;
#else
    (void)tok; (void)o; return 0;
#endif
}
int w3np_optim_parse_f64(const char *tok, double *o) { return rt_optim_parse_f64(tok, o) ? 1 : 0; }
int w3np_jag_opts(char *line, int *o_flags, int64_t *o_pn, double *o_ef, char *code64) {
#ifdef ALIEN_ML_RT_CUDA_JAGGED_ATTN_H
    if (!g_st) { g_st = (RtState *)calloc(1, sizeof(RtState)); if (!g_st) abort(); }
    char *toks[32]; int n = 0;
    for (char *sv = NULL, *t = strtok_r(line, " ", &sv); t && n < 32; t = strtok_r(NULL, " ", &sv)) toks[n++] = t;
    RtJagOpts o; char eb[256] = {0}; code64[0] = '\0';
    bool ok = rt_jag_opts(g_st, toks, 0, n, 0xffffffffu, &o, code64, eb, sizeof(eb));
    o_flags[0] = o.has_P ? 1 : 0; o_flags[1] = o.has_NB ? 1 : 0;
    o_pn[0] = o.P; o_pn[1] = o.NB; o_ef[0] = o.eps; o_ef[1] = o.ts_div;
    return ok ? 1 : 0;
#else
    (void)line; (void)o_flags; (void)o_pn; (void)o_ef; code64[0] = 'X'; return 0;
#endif
}
int LLVMFuzzerInitialize(int *argc, char ***argv) { (void)argc; (void)argv; g_st = (RtState *)calloc(1, sizeof(RtState)); if (!g_st) abort(); return 0; }
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) { if (aln_w3np_fuzz_one(data, size) != 0) abort(); return 0; }
