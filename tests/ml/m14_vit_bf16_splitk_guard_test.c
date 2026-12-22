/* C ABI bridge for the Alien ViT split-K guard; assertions and mock behavior live in Alien. */
#define ALIEN_ML_RT_LIBRARY 1
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-function"
#include "alien_ml_rt.c"
#pragma GCC diagnostic pop
#include "vitm_mock.h"
_Static_assert(DT_F32 == 0 && DT_BF16 == 8 && RT_LT_ALGO_SPLITK_NUM == 2 && RT_LT_ALGO_REDUCTION_SCHEME == 3, "abi");
_Static_assert(sizeof(size_t) == 8 && sizeof(float) == 4 && offsetof(RtLtAlgo, data) == 0 && RT_MAX_SLOTS > 6, "abi");
static uint8_t *g_m;
static int64_t g_n;
static struct RtCublasLt g_lt;
static cublasStatus_t m_cfg(const RtLtAlgo *a, int t, void *b, size_t n, size_t *w) {
    uint64_t written = 0; (void)a; int64_t r = vitm_cfg(g_m, g_n, t, b, n > INT64_MAX ? -1 : (int64_t)n, w ? &written : NULL); if (w && r == 0) { *w = (size_t)written; } return (cublasStatus_t)r; }
static int64_t m_clk(void) { return vitm_clk(g_m, g_n); }
static cublasStatus_t m_mm(RtLtHandle h, RtLtOp o, const void *al, const void *a, RtLtLayout ad, const void *b,
                           RtLtLayout bd, const void *be, const void *c, RtLtLayout cd, void *d, RtLtLayout dd,
                           const RtLtAlgo *g, void *ws, size_t wsb, CUstream s) {
    (void)h; (void)o; (void)al; (void)a; (void)ad; (void)b; (void)bd; (void)be; (void)c; (void)cd; (void)d; (void)dd;
    (void)ws; (void)wsb; (void)s; return (cublasStatus_t)vitm_mm(g_m, g_n, (const uint64_t *)(const void *)g); }
static CUresult m_er(CUevent e, CUstream s) { (void)e; (void)s; return (CUresult)vitm_rec(g_m, g_n); }
static CUresult m_es(CUevent e) { (void)e; return (CUresult)vitm_sync(g_m, g_n); }
static CUresult m_ee(float *ms, CUevent a, CUevent b) {
    if (!ms) { return (CUresult)1; } uint32_t u = 0; int64_t r = vitm_elapsed(g_m, g_n, &u); (void)a; (void)b; memcpy(ms, &u, sizeof(u)); return (CUresult)r; }
int32_t vitg_bind(uint8_t *m, int64_t n, int32_t mode) {
    if (!m || n != 112 || (mode & ~3)) return -1;
    g_m = m; g_n = n; memset(&g_lt, 0, sizeof(g_lt));
    g_lt.algo_cfg_get = (mode & 1) ? m_cfg : NULL; g_lt.matmul = (mode & 2) ? m_mm : NULL; return 0; }
int32_t vitg_bad_splitk(int32_t nlt, int32_t dt) {
    RtLtAlgo a; memset(&a, 0, sizeof(a)); return rt_vit_bf16_bad_splitk(nlt ? NULL : &g_lt, &a, (RtDtype)dt) ? 1 : 0; }
RtState *vitg_state(RtState *st, int32_t fl) {
    if ((fl & ~15) || (!st && !(st = (RtState *)calloc(1, sizeof(*st))))) return NULL;
    st->cublaslt = (fl & 1) ? &g_lt : NULL; st->cu.is_capturing = (fl & 2) != 0; st->cu.loaded = (fl & 4) != 0;
    st->cu.cuEventRecord = (fl & 8) ? m_er : NULL; st->cu.cuEventSynchronize = (fl & 8) ? m_es : NULL;
    st->cu.cuEventElapsedTime = (fl & 8) ? m_ee : NULL; return st; }
int32_t vitg_probe(const RtState *st) {
    if (!st) return -1;
    return (st->cublaslt == &g_lt) | ((g_lt.algo_cfg_get == m_cfg) << 1) | ((st->cublaslt == NULL) << 2); }
int32_t vitg_gemm(RtState *st, char **t, int32_t nt, char *ec, char *eb, uint64_t ebsz) {
    if (!st || !t || !ec || !eb || nt != 15 || ebsz == 0) return -1;
    return rt_vit_gemm(st, t, (int)nt, ec, eb, (size_t)ebsz) ? 1 : 0; }
uint64_t vitg_slot(RtState *st, int32_t i) {
    if (!st || i < 1 || i > 6) return 0;
    RtSlot *s = &st->slots[i]; memset(s, 0, sizeof(*s)); s->in_use = true; s->gen = 1u; s->is_cuda = true;
    s->dtype = DT_F32; s->numel = 65536; s->nbytes = 65536u * sizeof(float);
    s->dev_ptr = (CUdeviceptr)(0x1000000ULL + (uint64_t)i * 0x100000ULL); return rt_slot_handle(st, s); }
int32_t vitg_time(RtState *st, int32_t reps, double bail, int64_t dl, double *oms) {
    if (!st || !oms || reps < 1) return -1;
    VtGemmEntry e; RtLtAlgo a; bool to = false; memset(&e, 0, sizeof(e)); memset(&a, 0, sizeof(a));
    rt_vit_clock_fn = m_clk; float r = rt_vit_gemm_time(st, &e, &a, 0u, 0, 0, 0, 0, NULL, NULL, reps, (float)bail, dl, &to);
    rt_vit_clock_fn = NULL; *oms = (double)r; return to ? 1 : 0; }
/* io: keep tags [0..1], keep ws [2..3], incumbent tag/ws [4..5] (in/out); f: keep ms [0..1], best [2] (in/out). */
int32_t vitg_retime(RtState *st, uint64_t *io, float *f, int64_t dl) {
    if (!st || !io || !f) return -1;
    VtGemmEntry e; RtLtAlgo k[2]; memset(&e, 0, sizeof(e)); memset(k, 0, sizeof(k));
    size_t kw[2] = {(size_t)io[2], (size_t)io[3]}; k[0].data[0] = io[0]; k[1].data[0] = io[1];
    e.algo.data[0] = io[4]; e.algo_ws = (size_t)io[5]; rt_vit_clock_fn = m_clk;
    rt_vit_retime_finalists(st, &e, k, kw, f, 2, 0, 0, 0, 0, NULL, NULL, dl, &f[2]);
    rt_vit_clock_fn = NULL; io[4] = e.algo.data[0]; io[5] = (uint64_t)e.algo_ws; return 0; }
