/* Minimal C11 guarded-buffer & ampk_validate_* bridge for Pure-Alien format/plan harness
 * (rt_format_core.aln) across hosted x86-64, AArch64, and Wasm32. */
#include "ampk_internal.h"
#include "ampk_plan.h"
#include "harness_io.h"

#define TENSORS_CAP (AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY * AMPK_TENSOR_COUNT_MAX + AMPK_SPAN_ENTRY * AMPK_SPAN_COUNT_MAX)
#define PLAN_CAP (16u + 16u * AMPK_PROGRAM_COUNT_MAX + 32u * AMPK_VIEW_COUNT_MAX + 64u * AMPK_OP_COUNT_MAX)
#define MEMPLAN_CAP (16u + 32u * AMPK_BUFFER_COUNT_MAX + 8u * AMPK_ROLE_COUNT_MAX)
#define WORK_CAP (4u << 20)
#if defined(__wasm__)
#define HAVE_GUARDS 0
#else
#define HAVE_GUARDS 1
#endif

static uint8_t g_prefix_static[AMPK_PREFIX_BYTES];
static uint8_t g_tensors_static[TENSORS_CAP];
static uint8_t g_plan_static[PLAN_CAP];
static uint8_t g_memplan_static[MEMPLAN_CAP];
static void *g_work = 0;
static uint8_t *g_p_tr, *g_p_ld, *g_t_tr, *g_t_ld, *g_pl_tr, *g_pl_ld, *g_m_tr, *g_m_ld;
static ampk_diag g_diag[2];
static ampk_prefix_info g_pi[2];
static uint8_t *g_fix_p;
static char *g_exp_p;

int32_t fh_init_bufs(void);
int64_t fh_load_fixtures(const char *path, int32_t need_copy);
int64_t fh_load_expected(const char *path);
void *fh_buf(int32_t id);
int32_t fh_have_guards(void);
int32_t fh_prefix(int32_t lead, uint64_t observed, int32_t wasm32, const void *pre, uint32_t plen);
int32_t fh_tensors(int32_t lead, const void *ten, uint32_t tlen);
int32_t fh_plan(int32_t lead, uint32_t tlen, const void *plan, uint32_t pllen, const void *mem, uint32_t mlen);
uint32_t fh_diag_check(int32_t lead);
uint64_t fh_diag_where(int32_t lead);
uint32_t fh_cap(int32_t id);
int32_t fh_canary(int32_t lead);

static void cp_bytes(uint8_t *dst, const uint8_t *src, uint32_t n) {
    for (uint32_t i = 0; i < n; i++) dst[i] = src[i];
}
int32_t fh_init_bufs(void) {
    g_p_tr = hx_guarded(AMPK_PREFIX_BYTES); g_p_ld = hx_guarded_lead(AMPK_PREFIX_BYTES);
    g_t_tr = hx_guarded(TENSORS_CAP);       g_t_ld = hx_guarded_lead(TENSORS_CAP);
    g_pl_tr = hx_guarded(PLAN_CAP);         g_pl_ld = hx_guarded_lead(PLAN_CAP);
    g_m_tr = hx_guarded(MEMPLAN_CAP);       g_m_ld = hx_guarded_lead(MEMPLAN_CAP);
    if (g_p_tr && g_p_ld && g_t_tr && g_t_ld && g_pl_tr && g_pl_ld && g_m_tr && g_m_ld) return 1;
    if (HAVE_GUARDS) return 0;
    g_p_tr = g_p_ld = g_prefix_static; g_t_tr = g_t_ld = g_tensors_static;
    g_pl_tr = g_pl_ld = g_plan_static; g_m_tr = g_m_ld = g_memplan_static;
    return 1;
}
int64_t fh_load_fixtures(const char *path, int32_t need_copy) {
    char *buf = 0; long len = hx_read_file(path, &buf);
    if (len < 0) return -1;
    uint8_t *fix = hx_guarded((size_t)len);
    if (!fix && (HAVE_GUARDS || need_copy)) return -2;
    if (!fix) { g_fix_p = (uint8_t *)buf; }
    else { for (long i = 0; i < len; i++) fix[i] = (uint8_t)buf[i]; g_fix_p = fix; }
    return (int64_t)len;
}
int64_t fh_load_expected(const char *path) { return (int64_t)hx_read_file(path, &g_exp_p); }
void *fh_buf(int32_t id) { return id == 0 ? (void *)g_fix_p : (void *)g_exp_p; }
/* Raw validator steps over one placement of the parts: lead = 1 puts each part right after a leading guard page,
 * lead = 0 right before a trailing one. Sequencing (prefix, tensors, plan) and the lead/trail verdict comparison
 * live in rt_format_core.aln. */
int32_t fh_have_guards(void) { return HAVE_GUARDS; }
int32_t fh_prefix(int32_t lead, uint64_t observed, int32_t wasm32, const void *pre, uint32_t plen) {
    uint8_t *pbuf = lead ? g_p_ld : g_p_tr;
    for (uint32_t i = 0; i < AMPK_PREFIX_BYTES; i++) pbuf[i] = i < plen ? ((const uint8_t *)pre)[i] : 0;
    return ampk_validate_prefix(pbuf, observed, wasm32, &g_pi[lead != 0], &g_diag[lead != 0]);
}
static uint8_t *ten_at(int32_t lead, uint32_t tlen) { return lead ? g_t_ld : g_t_tr + (TENSORS_CAP - tlen); }
int32_t fh_tensors(int32_t lead, const void *ten, uint32_t tlen) {
    uint8_t *t = ten_at(lead, tlen);
    cp_bytes(t, (const uint8_t *)ten, tlen);
    return ampk_validate_tensors(t, tlen, &g_pi[lead != 0], &g_diag[lead != 0]);
}
int32_t fh_plan(int32_t lead, uint32_t tlen, const void *plan, uint32_t pllen, const void *mem, uint32_t mlen) {
    const ampk_prefix_info *pi = &g_pi[lead != 0];
    uint8_t *pl = lead ? g_pl_ld : g_pl_tr + (PLAN_CAP - pllen), *m = lead ? g_m_ld : g_m_tr + (MEMPLAN_CAP - mlen);
    cp_bytes(pl, (const uint8_t *)plan, pllen);
    cp_bytes(m, (const uint8_t *)mem, mlen);
    uint64_t np = ampk_le32(pi->meta + AMPK_M_PROGRAM_COUNT);
    uint64_t nb = ampk_le32(pi->meta + AMPK_M_BUFFER_COUNT);
    uint64_t nv = ampk_le32(pi->meta + AMPK_M_VIEW_COUNT);
    size_t r1_ws = (size_t)(8u * np * nb + 256u * nb + 32u * nv);
    if (!g_work) { g_work = hx_alloc_untyped(WORK_CAP); if (!g_work) return AMPK_ERR_MEMORY; }
    return ampk_validate_plan_full(pl, pllen, m, mlen, ten_at(lead, tlen), tlen, pi, ((uint8_t *)g_work) + 1u, r1_ws,
                                   &g_diag[lead != 0]);
}
uint32_t fh_diag_check(int32_t lead) { return g_diag[lead != 0].check; }
uint64_t fh_diag_where(int32_t lead) { return g_diag[lead != 0].where; }
uint32_t fh_cap(int32_t id) {
    if (id == 0) return AMPK_PREFIX_BYTES;
    if (id == 1) return TENSORS_CAP;
    if (id == 2) return PLAN_CAP;
    return MEMPLAN_CAP;
}
int32_t fh_canary(int32_t lead) {
    volatile uint8_t *p = lead ? hx_guarded_lead(64) : hx_guarded(64);
    if (!p) { hx_puts(2, "[FAIL] format harness canary: no guard page\n"); return 2; }
    uint8_t x = lead ? p[-1] : p[64];
    hx_puts(2, "[FAIL] format harness canary: the guard page did not fault\n");
    return 1 + (x & 0);
}
