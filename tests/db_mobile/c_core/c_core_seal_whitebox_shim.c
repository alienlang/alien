/* adm_core.c with its allocator, two store calls and two seal operations hooked, for c_core_seal_whitebox_suite.aln. The seal
 * operations and part of the allocations run on the engine's thread, which is foreign to the suite's Alien runtime, so those hooks
 * are C. The store calls run on the caller's thread and go to Alien. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "adm_core.h"

#define WB_ALLOC_CAP 8192u
#define WB_ALLOC_MASK (WB_ALLOC_CAP - 1u)
typedef struct WbAllocRec { void *ptr; size_t sz; bool used; } WbAllocRec;
static pthread_mutex_t g_wb_mu = PTHREAD_MUTEX_INITIALIZER;
static WbAllocRec g_wb_allocs[WB_ALLOC_CAP];

/* The suite reads and writes these words by index while the engine is idle. */
static struct WbWords {
    int64_t track, poison;        /* 0, 1: record allocations; fill them with A5h */
    int64_t fail_nth;             /* 2: allocation that fails, counted down (0: none) */
    int64_t wipe_min;             /* 3: recorded blocks of at least this size (0: none) are checked for zeros when freed */
    int64_t live, wiped;          /* 4, 5: recorded blocks; size of the last one that was freed as zeros */
    const uint8_t *watch;         /* 6: plaintext of a log unseal over 1 MiB */
    int64_t watch_len, watch_ok;  /* 7, 8: its size; whether it was freed as zeros */
    int64_t over16m;              /* 9: log unseals claim 16 MiB + 1 */
    uint8_t *capt;                /* 10: plaintext that segment opens return instead of their own (0: none), 11: its size */
    int64_t capt_len;
    int64_t capt_opens;           /* 12: opens that got it */
} g_wb;

static size_t wb_hash_ptr(const void *p) {
    uint64_t x = (uint64_t)(uintptr_t)p;
    x ^= x >> 33; x *= UINT64_C(0xff51afd7ed558ccd); x ^= x >> 33;
    return (size_t)(x & WB_ALLOC_MASK);
}

/* Forgets all allocations and sets the words track to wipe_min; returns the words. */
int64_t *swb_reset(int64_t track, int64_t poison, int64_t fail_nth, int64_t wipe_min) {
    pthread_mutex_lock(&g_wb_mu);
    memset(g_wb_allocs, 0, sizeof(g_wb_allocs));
    g_wb.track = track; g_wb.poison = poison; g_wb.fail_nth = fail_nth; g_wb.wipe_min = wipe_min;
    g_wb.live = 0; g_wb.wiped = 0; g_wb.watch = NULL; g_wb.watch_len = 0; g_wb.watch_ok = 0;
    pthread_mutex_unlock(&g_wb_mu);
    return (int64_t *)&g_wb;
}

static void *wb_malloc(size_t sz) {
    pthread_mutex_lock(&g_wb_mu);
    if (g_wb.fail_nth > 0 && --g_wb.fail_nth == 0) { pthread_mutex_unlock(&g_wb_mu); return NULL; }
    bool tr = g_wb.track != 0, po = g_wb.poison != 0;
    pthread_mutex_unlock(&g_wb_mu);
    void *p = malloc(sz);
    if (!p) return NULL;
    if (po && sz > 0u) memset(p, 0xA5, sz);
    if (tr) {
        pthread_mutex_lock(&g_wb_mu);
        if (g_wb.live >= (int64_t)(WB_ALLOC_CAP / 2u)) {
            pthread_mutex_unlock(&g_wb_mu);
            fprintf(stderr, "[FAIL] wb_malloc tracker overflow (cap=%u)\n", WB_ALLOC_CAP);
            abort();
        }
        size_t i = wb_hash_ptr(p);
        while (g_wb_allocs[i].used && g_wb_allocs[i].ptr != p) i = (i + 1u) & WB_ALLOC_MASK;
        if (!g_wb_allocs[i].used) g_wb.live++;
        g_wb_allocs[i] = (WbAllocRec){p, sz, true};
        pthread_mutex_unlock(&g_wb_mu);
    }
    return p;
}

static bool wb_all_zero(const uint8_t *p, size_t n) {
    for (size_t j = 0u; j < n; j++) if (p[j] != 0u) return false;
    return true;
}
static void wb_free(void *p) {
    if (!p) return;
    pthread_mutex_lock(&g_wb_mu);
    if (p == g_wb.watch) { g_wb.watch_ok = wb_all_zero(p, (size_t)g_wb.watch_len); g_wb.watch = NULL; }
    size_t i = wb_hash_ptr(p);
    while (g_wb_allocs[i].used) {
        if (g_wb_allocs[i].ptr == p) {
            size_t sz = g_wb_allocs[i].sz;
            if (g_wb.wipe_min > 0 && sz >= (size_t)g_wb.wipe_min && wb_all_zero(p, sz)) g_wb.wiped = (int64_t)sz;
            g_wb.live--;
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

/* Hooks for the engine's size and content reads of store files, with the arguments of the store calls that they replace. */
typedef int32_t (*WbSizeFn)(AdmStoreHandle *h, const char *nm, uint64_t *osz);
typedef int32_t (*WbReadFn)(AdmStoreHandle *h, const char *nm, uint64_t off, uint8_t *dst, size_t mx, size_t *ogot);
static WbSizeFn g_wb_size_hook;
static WbReadFn g_wb_read_hook;
void swb_set_store_hooks(WbSizeFn size, WbReadFn read) { g_wb_size_hook = size; g_wb_read_hook = read; }
static AdmStatus wb_file_size(AdmStoreHandle *h, const char *nm, uint64_t *osz) { return (AdmStatus)g_wb_size_hook(h, nm, osz); }
static AdmStatus wb_read_file(AdmStoreHandle *h, const char *nm, uint64_t off, uint8_t *dst, size_t mx, size_t *ogot) {
    return (AdmStatus)g_wb_read_hook(h, nm, off, dst, mx, ogot);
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

/* seal_open_segment_from_file on a shell without an engine, whose segment_open is the given function. */
typedef int64_t (*SegOpenFn)(int64_t, int64_t, const void *, int64_t, void *, int64_t);
int32_t swb_unit_call(SegOpenFn open, int64_t kind, const char *fn, uint64_t fsz, bool exact, uint64_t *out_pt_len) {
    AdmShell fsh = { .use_r1_direct = true, .direct_caller_mode = true, .owner_tid = pthread_self(),
                     .thread_running = true, .has_seal_ops = true, .seal_ops = { .segment_open = open } };
    AdmStoreHandle fst; memset(&fst, 0, sizeof(fst));
    uint8_t *pt = NULL; size_t plen = 0u;
    int32_t rc = seal_open_segment_from_file(&fsh, &fst, 1, kind, fn, fsz, exact, &pt, &plen);
    *out_pt_len = (uint64_t)plen;
    wb_free(pt);
    return rc;
}

/* Opens segment sn of db like the engine does and keeps its plaintext in capt. Returns the status. */
int32_t swb_capture(AdmDbHandle *db, const char *sn, int64_t kind, uint64_t fsz) {
    size_t pl = 0u;
    int32_t rc = seal_open_segment_from_file(db->shell, &db->store_h, db->seal_kr, kind, sn, fsz, true, &g_wb.capt, &pl);
    g_wb.capt_len = (int64_t)pl;
    return rc;
}

typedef int64_t (*LogUnsealFn)(int64_t, const void *, int64_t, void *, int64_t);
static SegOpenFn g_r_sopen; static LogUnsealFn g_r_lunseal;
static int64_t wrap_sopen(int64_t kr, int64_t kind, const void *in, int64_t il, void *dst, int64_t cap) {
    if (g_wb.capt == NULL) return g_r_sopen(kr, kind, in, il, dst, cap);
    g_wb.capt_opens++;
    if (g_wb.capt_len > cap) return g_r_sopen(kr, kind, in, il, dst, cap);
    memcpy(dst, g_wb.capt, (size_t)g_wb.capt_len);
    return g_wb.capt_len;
}
static int64_t wrap_lunseal(int64_t kr, const void *in, int64_t il, void *dst, int64_t cap) {
    int64_t rc = 0, w = (int64_t)ADM_ADMQ_MAX_BYTES + 1;
    if (g_wb.over16m == 0) rc = g_r_lunseal(kr, in, il, dst, cap);
    else if (cap >= w) { memset(dst, 0x77, (size_t)w); rc = w; }
    if (rc > (int64_t)ADM_LOAD_CHUNK_BYTES) {
        pthread_mutex_lock(&g_wb_mu); g_wb.watch = dst; g_wb.watch_len = rc; g_wb.watch_ok = 0; pthread_mutex_unlock(&g_wb_mu);
    }
    return rc;
}
void swb_install_wraps(AdmShell *sh) {
    g_r_sopen = sh->seal_ops.segment_open; g_r_lunseal = sh->seal_ops.log_unseal;
    sh->seal_ops.segment_open = wrap_sopen; sh->seal_ops.log_unseal = wrap_lunseal;
}
void swb_restore_wraps(AdmShell *sh) { sh->seal_ops.segment_open = g_r_sopen; sh->seal_ops.log_unseal = g_r_lunseal; }
