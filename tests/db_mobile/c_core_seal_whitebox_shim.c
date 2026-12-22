/* Thin white-box hook shim for c_core_seal_whitebox_suite.aln (malloc/store/seal hooks around adm_core.c). */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include <errno.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "adm_core.h"

#define WB_ALLOC_CAP 8192u
#define WB_ALLOC_MASK (WB_ALLOC_CAP - 1u)
typedef struct WbAllocRec { void *ptr; size_t sz; bool used; } WbAllocRec;
static pthread_mutex_t g_wb_mu = PTHREAD_MUTEX_INITIALIZER;
static WbAllocRec g_wb_allocs[WB_ALLOC_CAP];
static bool g_wb_track = false, g_wb_poison = false, g_wb_saw_wiped = false, g_wb_watch_ok = false, g_wb_overflow = false;
static int g_wb_fail_cd = 0;
static size_t g_wb_live = 0u, g_wb_max_read = 0u, g_wb_last_wiped = 0u, g_wb_wipe_min = 0u, g_wb_watch_len = 0u;
static const void *g_wb_watch_ptr = NULL;

static size_t wb_hash_ptr(const void *p) {
    uint64_t x = (uint64_t)(uintptr_t)p;
    x ^= x >> 33; x *= UINT64_C(0xff51afd7ed558ccd); x ^= x >> 33;
    return (size_t)(x & WB_ALLOC_MASK);
}

void swb_alloc_reset(int track, int poison, int fail_nth, size_t wipe_min) {
    pthread_mutex_lock(&g_wb_mu);
    memset(g_wb_allocs, 0, sizeof(g_wb_allocs));
    g_wb_track = (track != 0); g_wb_poison = (poison != 0); g_wb_fail_cd = fail_nth;
    g_wb_live = 0u; g_wb_max_read = 0u; g_wb_saw_wiped = false; g_wb_last_wiped = 0u;
    g_wb_wipe_min = wipe_min; g_wb_watch_ptr = NULL; g_wb_watch_len = 0u; g_wb_watch_ok = false; g_wb_overflow = false;
    pthread_mutex_unlock(&g_wb_mu);
}
size_t swb_live_allocs(void) { pthread_mutex_lock(&g_wb_mu); size_t n = g_wb_live; pthread_mutex_unlock(&g_wb_mu); return n; }
int swb_overflowed(void) { pthread_mutex_lock(&g_wb_mu); int v = g_wb_overflow ? 1 : 0; pthread_mutex_unlock(&g_wb_mu); return v; }
int swb_saw_wiped(void) { return g_wb_saw_wiped ? 1 : 0; }
size_t swb_last_wiped_sz(void) { return g_wb_last_wiped; }
int swb_watch_wiped_ok(void) { return g_wb_watch_ok ? 1 : 0; }
size_t swb_max_read_len(void) { return g_wb_max_read; }
void swb_reset_max_read_len(void) { g_wb_max_read = 0u; }

static void *wb_malloc(size_t sz) {
    pthread_mutex_lock(&g_wb_mu);
    if (g_wb_fail_cd > 0 && --g_wb_fail_cd == 0) { pthread_mutex_unlock(&g_wb_mu); return NULL; }
    bool tr = g_wb_track, po = g_wb_poison;
    pthread_mutex_unlock(&g_wb_mu);
    void *p = malloc(sz);
    if (!p) return NULL;
    if (po && sz > 0u) memset(p, 0xA5, sz);
    if (tr) {
        pthread_mutex_lock(&g_wb_mu);
        if (g_wb_live >= (WB_ALLOC_CAP / 2u)) {
            g_wb_overflow = true;
            pthread_mutex_unlock(&g_wb_mu);
            fprintf(stderr, "[FAIL] wb_malloc tracker overflow (cap=%u)\n", WB_ALLOC_CAP);
            abort();
        }
        size_t i = wb_hash_ptr(p);
        while (g_wb_allocs[i].used && g_wb_allocs[i].ptr != p) i = (i + 1u) & WB_ALLOC_MASK;
        if (!g_wb_allocs[i].used) g_wb_live++;
        g_wb_allocs[i] = (WbAllocRec){p, sz, true};
        pthread_mutex_unlock(&g_wb_mu);
    }
    return p;
}

static void wb_free(void *p) {
    if (!p) return;
    pthread_mutex_lock(&g_wb_mu);
    if (g_wb_watch_ptr != NULL && p == g_wb_watch_ptr && g_wb_watch_len > 0u) {
        const uint8_t *bp = (const uint8_t *)p; bool ok = true;
        for (size_t j = 0u; j < g_wb_watch_len; j++) if (bp[j] != 0u) { ok = false; break; }
        g_wb_watch_ok = ok; g_wb_watch_ptr = NULL; g_wb_watch_len = 0u;
    }
    size_t i = wb_hash_ptr(p);
    while (g_wb_allocs[i].used) {
        if (g_wb_allocs[i].ptr == p) {
            size_t sz = g_wb_allocs[i].sz;
            if (g_wb_wipe_min > 0u && sz >= g_wb_wipe_min) {
                const uint8_t *bp = (const uint8_t *)p; bool z = true;
                for (size_t j = 0u; j < sz; j++) if (bp[j] != 0u) { z = false; break; }
                if (z) { g_wb_saw_wiped = true; g_wb_last_wiped = sz; }
            }
            if (g_wb_live > 0u) g_wb_live--;
            size_t hole = i, cur = (i + 1u) & WB_ALLOC_MASK;
            while (g_wb_allocs[cur].used) {
                size_t h = wb_hash_ptr(g_wb_allocs[cur].ptr);
                if (((cur - h) & WB_ALLOC_MASK) >= ((cur - hole) & WB_ALLOC_MASK)) {
                    g_wb_allocs[hole] = g_wb_allocs[cur];
                    hole = cur;
                }
                cur = (cur + 1u) & WB_ALLOC_MASK;
            }
            g_wb_allocs[hole] = (WbAllocRec){NULL, 0u, false};
            break;
        }
        i = (i + 1u) & WB_ALLOC_MASK;
    }
    pthread_mutex_unlock(&g_wb_mu);
    free(p);
}

static int g_wb_rmode = 0, g_wb_unit_rst = 0;
static char g_wb_tfile[128];
static size_t g_wb_unit_got = 0u, g_wb_strim = 0u;
static uint8_t g_wb_unit_fill = 0x33u;
static uint64_t g_wb_fs_add = 0u, g_wb_fs_force = 0u;

void swb_set_read_hook(int mode, const char *target, uint64_t fs_add, uint64_t fs_force, size_t short_trim) {
    g_wb_rmode = mode; g_wb_fs_add = fs_add; g_wb_fs_force = fs_force; g_wb_strim = short_trim;
    if (target && target[0]) { snprintf(g_wb_tfile, sizeof(g_wb_tfile), "%s", target); } else { g_wb_tfile[0] = '\0'; }
}
void swb_set_unit_read(int st, size_t got, int fill) { g_wb_rmode = 1; g_wb_unit_rst = st; g_wb_unit_got = got; g_wb_unit_fill = (uint8_t)fill; }

static bool wb_match(const char *nm) {
    if (!g_wb_tfile[0] || !nm) return false;
    return (strcmp(g_wb_tfile, "log-*") == 0) ? (strncmp(nm, "log-", 4u) == 0) : (strcmp(nm, g_wb_tfile) == 0);
}
static AdmStatus wb_file_size(AdmStoreHandle *h, const char *nm, uint64_t *osz) {
    if (wb_match(nm)) {
        if (g_wb_fs_force > 0u) { *osz = g_wb_fs_force; return ADM_OK; }
        AdmStatus st = adm_store_handle_file_size(h, nm, osz);
        if (st == ADM_OK && g_wb_fs_add > 0u) *osz += g_wb_fs_add;
        return st;
    }
    return adm_store_handle_file_size(h, nm, osz);
}
static AdmStatus wb_read_file(AdmStoreHandle *h, const char *nm, uint64_t off, uint8_t *dst, size_t mx, size_t *ogot) {
    if (mx > g_wb_max_read) g_wb_max_read = mx;
    if (g_wb_rmode == 1) {
        if (g_wb_unit_rst != ADM_OK) return (AdmStatus)g_wb_unit_rst;
        size_t n = (g_wb_unit_got <= mx) ? g_wb_unit_got : mx;
        if (n > 0u) memset(dst, g_wb_unit_fill, n);
        *ogot = n; return ADM_OK;
    }
    if (wb_match(nm)) {
        if (g_wb_rmode == 3) return ADM_ERR_IO;
        if (g_wb_rmode == 4) { *ogot = 0u; return ADM_OK; }
        if (g_wb_rmode == 2) {
            AdmStatus st = adm_store_handle_read_file(h, nm, off, dst, mx, ogot);
            if (st == ADM_OK && *ogot > g_wb_strim) *ogot -= g_wb_strim;
            return st;
        }
        if (g_wb_fs_force > 0u) { if (mx > 0u) memset(dst, 0x5A, mx); *ogot = mx; return ADM_OK; }
    }
    return adm_store_handle_read_file(h, nm, off, dst, mx, ogot);
}

#define malloc wb_malloc
#define free wb_free
#define adm_store_handle_file_size wb_file_size
#define adm_store_handle_read_file wb_read_file
#include "adm_core.c"
#undef adm_store_handle_read_file
#undef adm_store_handle_file_size
#undef free
#undef malloc

static int g_m_calls = 0; static int64_t g_m_in = 0, g_m_cap = 0, g_m_rc = 0;
static bool g_m_fok = false, g_m_npo = false, g_m_dirty = false;
static const char *g_m_exp = NULL;
static int64_t mock_seg_open(int64_t kr, int64_t kind, const void *in, int64_t in_len, void *dst, int64_t cap) {
    (void)kr; (void)kind; g_m_calls++; g_m_in = in_len; g_m_cap = cap; g_m_fok = false; g_m_npo = true;
    const uint8_t *inp = (const uint8_t *)in;
    if (g_m_exp && in_len >= 4) {
        size_t fl = strlen(g_m_exp);
        if (adm_get_le32(inp) == (uint32_t)fl && (size_t)in_len >= 4u + fl && memcmp(inp + 4u, g_m_exp, fl) == 0) {
            g_m_fok = true;
            for (size_t i = 4u + fl; i < (size_t)in_len; i++) if (inp[i] == 0xA5u) { g_m_npo = false; break; }
        }
    }
    if (g_m_rc < 0) { if (g_m_dirty && dst && cap > 0) memset(dst, 0xCC, (size_t)cap); return g_m_rc; }
    if (dst && g_m_rc > 0 && g_m_rc <= cap) memset(dst, 0x42, (size_t)g_m_rc);
    return g_m_rc;
}
int32_t swb_unit_call(int64_t kind, const char *fn, uint64_t fsz, int exact, int64_t mock_rc, int dirty, uint64_t *out_pt_len) {
    AdmShell fsh = { .use_r1_direct = true, .direct_caller_mode = true, .owner_tid = pthread_self(),
                     .thread_running = true, .has_seal_ops = true, .seal_ops = { .segment_open = mock_seg_open } };
    AdmStoreHandle fst; memset(&fst, 0, sizeof(fst));
    uint8_t *pt = NULL; size_t plen = 0u;
    g_m_exp = fn; g_m_calls = 0; g_m_rc = mock_rc; g_m_dirty = (dirty != 0);
    int32_t rc = seal_open_segment_from_file(&fsh, &fst, 1, kind, fn, fsz, exact != 0, &pt, &plen);
    if (out_pt_len) *out_pt_len = (uint64_t)plen;
    if (pt) wb_free(pt);
    return rc;
}
void swb_mock_stats(int64_t *out5) { out5[0] = g_m_calls; out5[1] = g_m_fok ? 1 : 0; out5[2] = g_m_npo ? 1 : 0; out5[3] = g_m_in; out5[4] = g_m_cap; }

typedef int64_t (*SegOpenFn)(int64_t, int64_t, const void *, int64_t, void *, int64_t);
typedef int64_t (*LogUnsealFn)(int64_t, const void *, int64_t, void *, int64_t);
static SegOpenFn g_r_sopen = NULL; static LogUnsealFn g_r_lunseal = NULL;
static bool g_w_acc_short = false, g_w_over16m = false;
static uint8_t *g_w_capt = NULL; static size_t g_w_capt_len = 0u; static int g_w_scalls = 0;
static char g_w_watch[64];

static int64_t wrap_sopen(int64_t kr, int64_t kind, const void *in, int64_t il, void *dst, int64_t cap) {
    if (g_w_acc_short && g_w_capt) {
        g_w_scalls++;
        if ((int64_t)g_w_capt_len <= cap) { memcpy(dst, g_w_capt, g_w_capt_len); return (int64_t)g_w_capt_len; }
    }
    return g_r_sopen(kr, kind, in, il, dst, cap);
}
static int64_t wrap_lunseal(int64_t kr, const void *in, int64_t il, void *dst, int64_t cap) {
    int64_t rc = 0;
    if (g_w_over16m) { int64_t w = (int64_t)ADM_ADMQ_MAX_BYTES + 1; if (cap >= w) { memset(dst, 0x77, (size_t)w); rc = w; } }
    else { rc = g_r_lunseal(kr, in, il, dst, cap); }
    if (rc > (int64_t)ADM_LOAD_CHUNK_BYTES) {
        pthread_mutex_lock(&g_wb_mu); g_wb_watch_ptr = dst; g_wb_watch_len = (size_t)rc; g_wb_watch_ok = false; pthread_mutex_unlock(&g_wb_mu);
    }
    return rc;
}
static void ckpt_rb_hook(AdmDbHandle *db, const char *sn, void *ctx) {
    (void)ctx; if (!sn || strcmp(sn, g_w_watch) != 0) return;
    uint64_t fsz = 0u;
    if (adm_store_handle_file_size(&db->store_h, sn, &fsz) == ADM_OK && fsz > 32u) {
        int64_t sk = (strstr(sn, "-2.adms") != NULL) ? ADM_SEG_KIND_REGISTERS : ADM_SEG_KIND_ROWS;
        uint8_t *pt = NULL; size_t pl = 0u;
        if (seal_open_segment_from_file(db->shell, &db->store_h, db->seal_kr, sk, sn, fsz, true, &pt, &pl) == ADM_OK) {
            free(g_w_capt); g_w_capt = pt; g_w_capt_len = pl;
        }
    }
    if (g_w_capt) { swb_set_read_hook(2, g_w_watch, 0u, 0u, 16u); g_w_acc_short = true; g_w_scalls = 0; }
}
void swb_install_wraps(AdmShell *sh) { g_r_sopen = sh->seal_ops.segment_open; g_r_lunseal = sh->seal_ops.log_unseal; sh->seal_ops.segment_open = wrap_sopen; sh->seal_ops.log_unseal = wrap_lunseal; }
void swb_restore_wraps(AdmShell *sh) { sh->seal_ops.segment_open = g_r_sopen; sh->seal_ops.log_unseal = g_r_lunseal; }
void swb_set_over16m(int v) { g_w_over16m = (v != 0); }
void swb_begin_ckpt_rb(const char *seg_name) { snprintf(g_w_watch, sizeof(g_w_watch), "%s", seg_name); g_w_scalls = 0; adm_test_set_ckpt_post_flush_hook(ckpt_rb_hook, NULL); }
int swb_end_ckpt_rb(void) {
    adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    swb_set_read_hook(0, "", 0u, 0u, 0u); g_w_acc_short = false;
    int c = g_w_scalls; free(g_w_capt); g_w_capt = NULL; g_w_capt_len = 0u; return c;
}
