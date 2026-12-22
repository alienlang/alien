/* tests/ml/fuzz/w3_prof_json_fuzz.c -- Thin C11 ABI + libFuzzer entry for w3_prof_json_fuzz.aln. */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main

extern int aln_w3prof_init(void);
extern int aln_w3prof_fuzz_one(const uint8_t *data, int64_t size);

#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
struct CUevent_st { int id; };
static struct CUevent_st g_ev_pool[RT_PROF_MAX_SAMPLES * 2 + 64];
static size_t g_ev_next;
static long g_ev_live;
static unsigned g_fail_mask, g_fail_period, g_calls, g_elapsed_i;
static float g_elapsed[4];
static RtState *g_st;
static CUstream g_streams[8];
static uint64_t g_handles[6];

static bool fk_fail(unsigned bit) { ++g_calls; return (g_fail_mask & bit) && g_fail_period && (g_calls % g_fail_period) == 0; }
static CUresult fk_create(CUevent *e, unsigned int fl) { (void)fl; if (fk_fail(1)) return (CUresult)2; if (g_ev_next >= sizeof(g_ev_pool) / sizeof(*g_ev_pool)) g_ev_next = 0; *e = &g_ev_pool[g_ev_next++]; g_ev_live++; return CUDA_SUCCESS; }
static CUresult fk_record(CUevent e, CUstream s) { (void)s; if (!e) abort(); return fk_fail(2) ? (CUresult)400 : CUDA_SUCCESS; }
static CUresult fk_sync(CUevent e) { if (!e) abort(); return fk_fail(4) ? (CUresult)400 : CUDA_SUCCESS; }
static CUresult fk_destroy(CUevent e) { if (!e) abort(); g_ev_live--; return CUDA_SUCCESS; }
static CUresult fk_elapsed(float *ms, CUevent a, CUevent b) { if (!a || !b || !ms) abort(); if (fk_fail(8)) return (CUresult)400; *ms = g_elapsed[g_elapsed_i++ & 3]; return CUDA_SUCCESS; }

int w3p_has_prof(void) { return 1; }
int w3p_max_samples(void) { return RT_PROF_MAX_SAMPLES; }
int w3p_name_bytes(void) { return RT_PROF_NAME_BYTES; }
long w3p_ev_live(void) { return g_ev_live; }
uint64_t w3p_handle(int i) { return g_handles[i % 6]; }
void w3p_set_stream(int i) { g_st->cu.stream = g_streams[i & 7]; }
void w3p_set_fail(unsigned mask, unsigned period) { g_fail_mask = mask; g_fail_period = period; g_calls = 0; }
void w3p_set_elapsed(int i, uint32_t bits) { float f; memcpy(&f, &bits, 4); g_elapsed[i & 3] = f; }
void w3p_reset_elapsed_idx(void) { g_elapsed_i = 0; }
void w3p_setup(void) {
    if (g_st) return;
    g_st = (RtState *)calloc(1, sizeof(RtState)); if (!g_st) abort();
    g_st->dir_fd = -1; g_st->lock_fd = -1; g_st->is_cuda = true; g_st->cu.loaded = true; g_st->cu.is_mock = false;
    g_st->cu.cuEventCreate = fk_create; g_st->cu.cuEventRecord = fk_record; g_st->cu.cuEventSynchronize = fk_sync;
    g_st->cu.cuEventDestroy_v2 = fk_destroy; g_st->cu.cuEventElapsedTime = fk_elapsed;
    for (int i = 0; i < 8; ++i) g_streams[i] = (CUstream)(uintptr_t)(0x1000 + 0x40 * i);
    static const RtDtype dts[5] = {DT_F32, DT_BF16, DT_I32, DT_U8, DT_F64};
    static const int64_t ns[5] = {4096, 256, 64, 0, 1};
    for (int i = 0; i < 5; ++i) {
        RtSlot *s = &g_st->slots[i + 1]; s->in_use = true; s->gen = 3; s->dtype = dts[i];
        s->numel = ns[i]; s->nbytes = (size_t)ns[i] * rt_dtype_size(dts[i]); s->is_cuda = true;
        s->dev_ptr = (CUdeviceptr)(0x100000u * (unsigned)(i + 1)); g_handles[i] = rt_make_handle(i + 1, 3);
    }
    g_handles[5] = rt_make_handle(1, 2);
}
int w3p_rpc(const char *verb, const char *arg, char **pl_out, const char **code_out, const char **msg_out) {
    *pl_out = NULL; *code_out = NULL; *msg_out = NULL;
    return rt_prof_rpc(g_st, verb, arg, pl_out, code_out, msg_out) ? 1 : 0;
}
char *w3p_trace_mem(size_t *len_out) {
    char *buf = NULL; size_t n = 0; FILE *f = open_memstream(&buf, &n); if (!f) abort();
    rt_prof_resolve(g_st); rt_prof_trace(g_st, f); fclose(f); *len_out = n; return buf;
}
void w3p_clear(void) { rt_prof_clear(g_st); }
size_t w3p_count(void) { return g_st->profile ? g_st->profile->count : 0; }
int w3p_stream_count(void) { return g_st->profile ? g_st->profile->stream_count : 0; }
int w3p_sample_info(size_t i, int *flags2, const char **name_out) {
    if (!g_st->profile || i >= g_st->profile->count) return 0;
    const RtProfSample *s = &g_st->profile->samples[i];
    flags2[0] = s->failed ? 1 : 0; flags2[1] = s->mark ? 1 : 0; *name_out = s->name; return 1;
}
void *w3p_begin(const char *nm, double b, double f, int rep, int mk) { return rt_prof_begin(g_st, g_st->cu.stream, nm, b, f, rep, mk != 0); }
void w3p_end(void *s, int ok) { rt_prof_end(g_st, (RtProfSample *)s, ok != 0); }
void *w3p_begin_kernel(const char *nm) { RtKernel k; memset(&k, 0, sizeof(k)); snprintf(k.name, sizeof(k.name), "%s", nm); return rt_prof_begin_kernel(g_st, &k); }
void *w3p_begin_op(char **toks, int n, int ok_flag) { return rt_prof_begin_op(g_st, toks, n, ok_flag != 0); }
void *w3p_begin_compute(char **toks, int n, const uint64_t *regs, int nregs) { return rt_prof_begin_compute(g_st, toks, n, regs, nregs); }
void *w3p_begin_graph(int id) { return rt_prof_begin_graph(g_st, id); }
void *w3p_begin_copy(int a, int b) { return rt_prof_begin_copy(g_st, &g_st->slots[1 + (a % 5)], &g_st->slots[1 + (b % 5)]); }
#else
int w3p_has_prof(void) { return 0; }
int w3p_max_samples(void) { return 0; }
int w3p_name_bytes(void) { return 128; }
long w3p_ev_live(void) { return 0; }
uint64_t w3p_handle(int i) { (void)i; return 0; }
void w3p_set_stream(int i) { (void)i; }
void w3p_set_fail(unsigned m, unsigned p) { (void)m; (void)p; }
void w3p_set_elapsed(int i, uint32_t b) { (void)i; (void)b; }
void w3p_reset_elapsed_idx(void) {}
void w3p_setup(void) {}
int w3p_rpc(const char *v, const char *a, char **p, const char **c, const char **m) { (void)v; (void)a; *p = NULL; *c = NULL; *m = NULL; return 0; }
char *w3p_trace_mem(size_t *l) { *l = 0; return NULL; }
void w3p_clear(void) {}
size_t w3p_count(void) { return 0; }
int w3p_stream_count(void) { return 0; }
int w3p_sample_info(size_t i, int *f2, const char **n) { (void)i; (void)f2; (void)n; return 0; }
void *w3p_begin(const char *nm, double b, double f, int r, int mk) { (void)nm; (void)b; (void)f; (void)r; (void)mk; return NULL; }
void w3p_end(void *s, int ok) { (void)s; (void)ok; }
void *w3p_begin_kernel(const char *nm) { (void)nm; return NULL; }
void *w3p_begin_op(char **t, int n, int f) { (void)t; (void)n; (void)f; return NULL; }
void *w3p_begin_compute(char **t, int n, const uint64_t *r, int nr) { (void)t; (void)n; (void)r; (void)nr; return NULL; }
void *w3p_begin_graph(int id) { (void)id; return NULL; }
void *w3p_begin_copy(int a, int b) { (void)a; (void)b; return NULL; }
#endif

int LLVMFuzzerInitialize(int *argc, char ***argv) { (void)argc; (void)argv; if (aln_w3prof_init() != 0) abort(); return 0; }
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) { if (size <= 65536 && aln_w3prof_fuzz_one(data, (int64_t)size) != 0) abort(); return 0; }
