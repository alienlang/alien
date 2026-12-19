/* White-box regression suite for ADME v1 seal_open_segment_from_file & WAL chunking in adm_core.c.
 * Includes adm_core.c directly with injectable malloc/free/store/seal hooks to verify:
 *  - exact framing (le32(flen)||fname||bytes), exact out_cap == got, fsz == 0, and 64.25 MiB ceiling
 *  - exact_len=true short-read rejection vs exact_len=false short-read passing 4+flen+got (never uninit bytes)
 *  - full out_cap plaintext wipe on seal errors and zero req leaks on read or dst-alloc errors
 *  - end-to-end checkpoint readback exact_len=true on both ADRS row seg and ADRG register seg
 *  - end-to-end open path exact_len=false tolerance and 16 MiB sealed-log plaintext cap + wipe
 *  - end-to-end >1 MiB sealed & unsealed WAL OP-LOAD-CHUNK streaming + error-path wipe/free.
 * Executed automatically by tests/db_mobile/seal_sdk_e2e_test.aln (make test-db-mobile). */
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
#include <sys/stat.h>
#include <dirent.h>
#include <unistd.h>

#include "adm_core.h"

/* ---------------- Injectable alloc tracker (thread-safe, ASan/Valgrind safe) ---------------- */
#define WB_ALLOC_CAP 4096u
typedef struct WbAllocRec {
    void *ptr;
    size_t sz;
    bool used;
} WbAllocRec;

static pthread_mutex_t g_wb_mu = PTHREAD_MUTEX_INITIALIZER;
static WbAllocRec g_wb_allocs[WB_ALLOC_CAP];
static bool g_wb_track = false;
static int g_wb_fail_countdown = 0; /* >0: fail malloc when countdown reaches 1 */
static bool g_wb_poison_alloc = false;
static size_t g_wb_live_count = 0u;
static size_t g_wb_max_read_len = 0u;
static bool g_wb_saw_wiped_free = false;
static size_t g_wb_last_wiped_sz = 0u;
static size_t g_wb_check_wipe_min_sz = 0u;
static const void *g_wb_watch_wipe_ptr = NULL;
static size_t g_wb_watch_wipe_len = 0u;
static bool g_wb_watch_wiped_ok = false;

static void wb_alloc_reset(bool track, bool poison, int fail_nth, size_t wipe_min_sz) {
    pthread_mutex_lock(&g_wb_mu);
    memset(g_wb_allocs, 0, sizeof(g_wb_allocs));
    g_wb_track = track;
    g_wb_poison_alloc = poison;
    g_wb_fail_countdown = fail_nth;
    g_wb_live_count = 0u;
    g_wb_max_read_len = 0u;
    g_wb_saw_wiped_free = false;
    g_wb_last_wiped_sz = 0u;
    g_wb_check_wipe_min_sz = wipe_min_sz;
    g_wb_watch_wipe_ptr = NULL;
    g_wb_watch_wipe_len = 0u;
    g_wb_watch_wiped_ok = false;
    pthread_mutex_unlock(&g_wb_mu);
}

static size_t wb_live_allocs(void) {
    pthread_mutex_lock(&g_wb_mu);
    size_t n = g_wb_live_count;
    pthread_mutex_unlock(&g_wb_mu);
    return n;
}

static void *wb_malloc(size_t sz) {
    pthread_mutex_lock(&g_wb_mu);
    if (g_wb_fail_countdown > 0) {
        g_wb_fail_countdown--;
        if (g_wb_fail_countdown == 0) {
            pthread_mutex_unlock(&g_wb_mu);
            return NULL;
        }
    }
    bool track = g_wb_track;
    bool poison = g_wb_poison_alloc;
    pthread_mutex_unlock(&g_wb_mu);

    void *p = malloc(sz);
    if (p == NULL) return NULL;
    if (poison && sz > 0u) memset(p, 0xA5, sz);
    if (track) {
        pthread_mutex_lock(&g_wb_mu);
        for (size_t i = 0u; i < WB_ALLOC_CAP; i++) {
            if (!g_wb_allocs[i].used) {
                g_wb_allocs[i].ptr = p;
                g_wb_allocs[i].sz = sz;
                g_wb_allocs[i].used = true;
                g_wb_live_count++;
                break;
            }
        }
        pthread_mutex_unlock(&g_wb_mu);
    }
    return p;
}

static void wb_free(void *p) {
    if (p == NULL) return;
    pthread_mutex_lock(&g_wb_mu);
    if (g_wb_watch_wipe_ptr != NULL && p == g_wb_watch_wipe_ptr && g_wb_watch_wipe_len > 0u) {
        const uint8_t *bp = (const uint8_t *)p;
        bool ok = true;
        for (size_t j = 0u; j < g_wb_watch_wipe_len; j++) {
            if (bp[j] != 0u) { ok = false; break; }
        }
        g_wb_watch_wiped_ok = ok;
        g_wb_watch_wipe_ptr = NULL;
        g_wb_watch_wipe_len = 0u;
    }
    for (size_t i = 0u; i < WB_ALLOC_CAP; i++) {
        if (g_wb_allocs[i].used && g_wb_allocs[i].ptr == p) {
            size_t sz = g_wb_allocs[i].sz;
            if (g_wb_check_wipe_min_sz > 0u && sz >= g_wb_check_wipe_min_sz) {
                const uint8_t *bp = (const uint8_t *)p;
                bool all_zero = true;
                for (size_t j = 0u; j < sz; j++) {
                    if (bp[j] != 0u) {
                        all_zero = false;
                        break;
                    }
                }
                if (all_zero) {
                    g_wb_saw_wiped_free = true;
                    g_wb_last_wiped_sz = sz;
                }
            }
            g_wb_allocs[i].used = false;
            g_wb_allocs[i].ptr = NULL;
            g_wb_allocs[i].sz = 0u;
            if (g_wb_live_count > 0u) g_wb_live_count--;
            break;
        }
    }
    pthread_mutex_unlock(&g_wb_mu);
    free(p);
}

/* ---------------- Injectable store file_size / read_file hooks ---------------- */
static int g_wb_read_mode = 0; /* 0=real, 1=unit-mock, 2=short-read-target, 3=io-err-target, 4=zero-got-target */
static const char *g_wb_target_file = NULL;
static int32_t g_wb_unit_read_st = ADM_OK;
static size_t g_wb_unit_read_got = 0u;
static uint8_t g_wb_unit_read_fill = 0x33u;
static uint64_t g_wb_fsize_add = 0u;
static uint64_t g_wb_fsize_force = 0u;
static size_t g_wb_short_trim = 0u;

static bool wb_name_matches(const char *name) {
    if (g_wb_target_file == NULL || name == NULL) return false;
    if (strcmp(g_wb_target_file, "log-*") == 0) return strncmp(name, "log-", 4u) == 0;
    return strcmp(name, g_wb_target_file) == 0;
}

static AdmStatus wb_file_size(AdmStoreHandle *h, const char *name, uint64_t *out_size) {
    if (wb_name_matches(name)) {
        if (g_wb_fsize_force > 0u) {
            *out_size = g_wb_fsize_force;
            return ADM_OK;
        }
        AdmStatus st = adm_store_handle_file_size(h, name, out_size);
        if (st == ADM_OK && g_wb_fsize_add > 0u) *out_size += g_wb_fsize_add;
        return st;
    }
    return adm_store_handle_file_size(h, name, out_size);
}

static AdmStatus wb_read_file(AdmStoreHandle *h, const char *name, uint64_t off,
                              uint8_t *dst, size_t max_len, size_t *out_got) {
    if (max_len > g_wb_max_read_len) g_wb_max_read_len = max_len;
    if (g_wb_read_mode == 1) {
        if (g_wb_unit_read_st != ADM_OK) return (AdmStatus)g_wb_unit_read_st;
        size_t n = (g_wb_unit_read_got <= max_len) ? g_wb_unit_read_got : max_len;
        if (n > 0u) memset(dst, g_wb_unit_read_fill, n);
        *out_got = n;
        return ADM_OK;
    }
    if (wb_name_matches(name)) {
        if (g_wb_read_mode == 3) {
            return ADM_ERR_IO;
        }
        if (g_wb_read_mode == 4) {
            *out_got = 0u;
            return ADM_OK;
        }
        if (g_wb_read_mode == 2) {
            AdmStatus st = adm_store_handle_read_file(h, name, off, dst, max_len, out_got);
            if (st == ADM_OK && *out_got > g_wb_short_trim) {
                *out_got -= g_wb_short_trim;
            }
            return st;
        }
        if (g_wb_fsize_force > 0u) {
            size_t n = max_len;
            if (n > 0u) memset(dst, 0x5Au, n);
            *out_got = n;
            return ADM_OK;
        }
    }
    return adm_store_handle_read_file(h, name, off, dst, max_len, out_got);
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

/* ---------------- Test harness helpers ---------------- */
static int g_checks = 0, g_fails = 0;
#define CHECK(cond, msg) do { \
    g_checks++; \
    if (!(cond)) { \
        fprintf(stderr, "  [CHECK-FAIL] line %d: %s\n", __LINE__, (msg)); \
        g_fails++; \
    } \
} while (0)

typedef struct WbBuf {
    uint8_t *data;
    size_t len;
    size_t cap;
} WbBuf;

static void b_init(WbBuf *b, size_t cap) {
    b->data = (uint8_t *)malloc(cap);
    b->len = 0u;
    b->cap = cap;
}
static void b_free(WbBuf *b) { free(b->data); b->data = NULL; b->len = b->cap = 0u; }
static void b_put(WbBuf *b, const void *p, size_t n) {
    if (b->len + n > b->cap) {
        b->cap = b->cap * 2u + n + 256u;
        b->data = (uint8_t *)realloc(b->data, b->cap);
    }
    memcpy(b->data + b->len, p, n);
    b->len += n;
}
static void b_u8(WbBuf *b, uint8_t v) { b_put(b, &v, 1u); }
static void b_u32(WbBuf *b, uint32_t v) { uint8_t t[4]; adm_put_le32(t, v); b_put(b, t, 4u); }
static void b_i64(WbBuf *b, int64_t v) { uint8_t t[8]; adm_put_le64(t, (uint64_t)v); b_put(b, t, 8u); }
static void mv_b(WbBuf *b, bool v) { b_u8(b, v ? 2u : 1u); }
static void mv_i(WbBuf *b, int64_t v) { b_u8(b, 3u); b_i64(b, v); }
static void mv_s(WbBuf *b, const char *s) {
    uint32_t n = (uint32_t)strlen(s);
    b_u8(b, 5u); b_u32(b, n); b_put(b, s, n);
}
static void mv_by(WbBuf *b, const uint8_t *p, size_t n) {
    b_u8(b, 6u); b_u32(b, (uint32_t)n); if (n) b_put(b, p, n);
}
static void mv_l(WbBuf *b, uint32_t cnt) { b_u8(b, 7u); b_u32(b, cnt); }
static void finish_admq(WbBuf *msg, uint32_t op, const WbBuf *body) {
    msg->len = 0u;
    b_put(msg, "ADMQ", 4u);
    b_u32(msg, 1u);
    b_u32(msg, (uint32_t)(16u + body->len + 4u));
    b_u32(msg, op);
    b_put(msg, body->data, body->len);
    b_u32(msg, adm_crc32c(msg->data, msg->len));
}

static void rm_rf_tree(const char *path) {
    struct stat st;
    if (lstat(path, &st) != 0) return;
    if (S_ISDIR(st.st_mode)) {
        DIR *d = opendir(path);
        if (d != NULL) {
            struct dirent *de;
            while ((de = readdir(d)) != NULL) {
                if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
                char sub[1024];
                snprintf(sub, sizeof(sub), "%s/%s", path, de->d_name);
                rm_rf_tree(sub);
            }
            closedir(d);
        }
        rmdir(path);
    } else {
        unlink(path);
    }
}

/* ---------------- Part A: Unit mock for seal_open_segment_from_file ---------------- */
static int g_mock_seg_calls = 0;
static int64_t g_mock_last_in_len = 0;
static int64_t g_mock_last_cap = 0;
static bool g_mock_framing_ok = false;
static bool g_mock_no_poison_in_input = false;
static int64_t g_mock_seg_rc = 0;
static bool g_mock_dirty_dst_on_err = false;
static const char *g_mock_exp_fname = NULL;

static int64_t mock_segment_open(int64_t kr, int64_t kind, const void *in, int64_t in_len,
                                 void *dst, int64_t cap) {
    (void)kr;
    (void)kind;
    g_mock_seg_calls++;
    g_mock_last_in_len = in_len;
    g_mock_last_cap = cap;
    g_mock_framing_ok = false;
    g_mock_no_poison_in_input = true;
    const uint8_t *inp = (const uint8_t *)in;
    if (g_mock_exp_fname != NULL && in_len >= 4) {
        size_t fl = strlen(g_mock_exp_fname);
        uint32_t hdr_fl = adm_get_le32(inp);
        if (hdr_fl == (uint32_t)fl && (size_t)in_len >= 4u + fl &&
            memcmp(inp + 4u, g_mock_exp_fname, fl) == 0) {
            g_mock_framing_ok = true;
            for (size_t i = 4u + fl; i < (size_t)in_len; i++) {
                if (inp[i] == 0xA5u) {
                    g_mock_no_poison_in_input = false;
                    break;
                }
            }
        }
    }
    if (g_mock_seg_rc < 0) {
        if (g_mock_dirty_dst_on_err && dst != NULL && cap > 0) {
            /* Write sensitive non-zero sentinel bytes across ALL of [0..cap) including last byte! */
            memset(dst, 0xCC, (size_t)cap);
        }
        return g_mock_seg_rc;
    }
    if (dst != NULL && g_mock_seg_rc > 0 && g_mock_seg_rc <= cap) {
        memset(dst, 0x42, (size_t)g_mock_seg_rc);
    }
    return g_mock_seg_rc;
}

static void run_unit_seal_open_tests(void) {
    AdmShell fake_sh;
    memset(&fake_sh, 0, sizeof(fake_sh));
    fake_sh.use_r1_direct = true;
    fake_sh.direct_caller_mode = true;
    fake_sh.owner_tid = pthread_self();
    fake_sh.thread_running = true;
    fake_sh.has_seal_ops = true;
    fake_sh.seal_ops.segment_open = mock_segment_open;

    AdmStoreHandle fake_st;
    memset(&fake_st, 0, sizeof(fake_st));

    uint8_t *pt = NULL;
    size_t pt_len = 0u;
    const char *fn = "seg-1-0.adms";
    size_t flen = strlen(fn);
    g_wb_read_mode = 1;
    g_mock_exp_fname = fn;

    /* 1. Bounds checks: invalid exp_kind & oversized fsz > ADM_ADME_MAX_SEG_BYTES fail closed. */
    wb_alloc_reset(true, true, 0, 0u);
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, 0, fn, 128u, true, &pt, &pt_len) == ADM_ERR_CORRUPT,
          "unit: exp_kind=0 rejected");
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_VECTOR + 1, fn, 128u, true, &pt, &pt_len) ==
              ADM_ERR_CORRUPT,
          "unit: exp_kind>VECTOR rejected");
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn,
                                      (uint64_t)ADM_ADME_MAX_SEG_BYTES + 1u, true, &pt, &pt_len) == ADM_ERR_CORRUPT,
          "unit: fsz > 64.25 MiB rejected");
    CHECK(wb_live_allocs() == 0u, "unit: bounds rejections leak 0 allocs");

    /* 2. Happy path: exact framing (le32(flen)||fname||bytes) and exact out_cap == got. */
    wb_alloc_reset(true, true, 0, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 512u;
    g_wb_unit_read_fill = 0x33u;
    g_mock_seg_calls = 0;
    g_mock_seg_rc = 480; /* > 512/2=256 to verify full out_cap == got sizing */
    g_mock_dirty_dst_on_err = false;
    pt = NULL; pt_len = 0u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, true, &pt, &pt_len) == ADM_OK,
          "unit: happy path succeeds");
    CHECK(g_mock_seg_calls == 1 && g_mock_framing_ok && g_mock_no_poison_in_input &&
              g_mock_last_in_len == (int64_t)(4u + flen + 512u) && g_mock_last_cap == 512 && pt_len == 480u,
          "unit: exact framing, in_len=4+flen+got, out_cap=got");
    wb_free(pt);
    CHECK(wb_live_allocs() == 0u, "unit: happy path frees req cleanly");

    /* 3. exact_len=true rejects short read BEFORE seal call. */
    wb_alloc_reset(true, true, 0, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 400u; /* < fsz=512 */
    g_mock_seg_calls = 0;
    g_mock_seg_rc = 360;
    pt = NULL; pt_len = 0u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, true, &pt, &pt_len) ==
              ADM_ERR_CORRUPT,
          "unit: exact_len=true rejects short read");
    CHECK(g_mock_seg_calls == 0 && wb_live_allocs() == 0u, "unit: short read never calls seal & leaks 0");

    /* 4. exact_len=false accepts short read and passes 4+flen+got, NEVER 4+flen+fsz. */
    wb_alloc_reset(true, true, 0, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 400u; /* bytes [400..512) stay 0xA5 poison! */
    g_mock_seg_calls = 0;
    g_mock_seg_rc = 360;
    pt = NULL; pt_len = 0u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, false, &pt, &pt_len) ==
              ADM_OK,
          "unit: exact_len=false accepts short read");
    CHECK(g_mock_seg_calls == 1 && g_mock_framing_ok && g_mock_no_poison_in_input &&
              g_mock_last_in_len == (int64_t)(4u + flen + 400u) && g_mock_last_cap == 400,
          "unit: short read passes exact 4+flen+got (zero uninit tail bytes)");
    wb_free(pt);
    CHECK(wb_live_allocs() == 0u, "unit: exact_len=false short read leaks 0");

    /* 5. Seal error MUST wipe ALL out_cap bytes of dst before free. */
    wb_alloc_reset(true, true, 0, 512u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 512u;
    g_mock_seg_calls = 0;
    g_mock_seg_rc = -4; /* ADM_SEAL_ERR_CORRUPT */
    g_mock_dirty_dst_on_err = true;
    pt = NULL; pt_len = 0u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, false, &pt, &pt_len) != ADM_OK,
          "unit: seal error propagates failure");
    CHECK(g_wb_saw_wiped_free && g_wb_last_wiped_sz == 512u && wb_live_allocs() == 0u,
          "unit: seal error wiped full out_cap bytes before free");

    /* 6. Read error MUST free req. */
    wb_alloc_reset(true, true, 0, 0u);
    g_wb_unit_read_st = ADM_ERR_IO;
    g_mock_seg_calls = 0;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, false, &pt, &pt_len) ==
              ADM_ERR_IO,
          "unit: read error returns ADM_ERR_IO");
    CHECK(g_mock_seg_calls == 0 && wb_live_allocs() == 0u, "unit: read error frees req with 0 leaks");

    /* 7. req malloc failure returns ADM_ERR_CAPACITY_EXCEEDED with 0 leaks. */
    wb_alloc_reset(true, true, 1, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 512u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, false, &pt, &pt_len) ==
              ADM_ERR_CAPACITY_EXCEEDED,
          "unit: req malloc fail returns CAPACITY_EXCEEDED");
    CHECK(wb_live_allocs() == 0u, "unit: req malloc fail leaks 0");

    /* 8. dst malloc failure (2nd malloc) MUST free req. */
    wb_alloc_reset(true, true, 2, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 512u;
    g_mock_seg_calls = 0;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 512u, false, &pt, &pt_len) ==
              ADM_ERR_CAPACITY_EXCEEDED,
          "unit: dst malloc fail returns CAPACITY_EXCEEDED");
    CHECK(g_mock_seg_calls == 0 && wb_live_allocs() == 0u, "unit: dst malloc fail frees req with 0 leaks");

    /* 9. fsz == 0 allocates fallback out_cap == 1024 and wipes/frees cleanly. */
    wb_alloc_reset(true, true, 0, 1024u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = 0u;
    g_mock_seg_rc = -4;
    g_mock_dirty_dst_on_err = true;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn, 0u, false, &pt, &pt_len) != ADM_OK,
          "unit: fsz==0 seal error handled cleanly");
    CHECK(g_mock_last_cap == 1024 && g_wb_saw_wiped_free && g_wb_last_wiped_sz == 1024u && wb_live_allocs() == 0u,
          "unit: fsz==0 uses out_cap=1024 and wipes full buffer");

    /* 10. Exact maximum size ADM_ADME_MAX_SEG_BYTES (64.25 MiB) succeeds cleanly. */
    wb_alloc_reset(true, false, 0, 0u);
    g_wb_unit_read_st = ADM_OK;
    g_wb_unit_read_got = (size_t)ADM_ADME_MAX_SEG_BYTES;
    g_mock_seg_rc = 128;
    g_mock_dirty_dst_on_err = false;
    pt = NULL; pt_len = 0u;
    CHECK(seal_open_segment_from_file(&fake_sh, &fake_st, 1, ADM_SEG_KIND_ROWS, fn,
                                      (uint64_t)ADM_ADME_MAX_SEG_BYTES, true, &pt, &pt_len) == ADM_OK,
          "unit: exact 64.25 MiB ADM_ADME_MAX_SEG_BYTES accepted");
    wb_free(pt);
    CHECK(wb_live_allocs() == 0u, "unit: 64.25 MiB test leaks 0");

    g_wb_read_mode = 0;
    wb_alloc_reset(false, false, 0, 0u);
}

/* ---------------- Part B: E2E white-box for checkpoint readback, open short-read, 16 MiB cap & WAL chunking ---------------- */
typedef int64_t (*SegOpenFn)(int64_t, int64_t, const void *, int64_t, void *, int64_t);
typedef int64_t (*LogUnsealFn)(int64_t, const void *, int64_t, void *, int64_t);

static SegOpenFn g_real_seg_open = NULL;
static LogUnsealFn g_real_log_unseal = NULL;
static bool g_wrap_seg_open_accept_short = false;
static const uint8_t *g_wrap_cached_pt = NULL;
static size_t g_wrap_cached_pt_len = 0u;
static int g_wrap_seg_open_short_calls = 0;
static bool g_wrap_log_unseal_over_16m = false;

static int64_t wrap_segment_open(int64_t kr, int64_t kind, const void *in, int64_t in_len,
                                 void *dst, int64_t cap) {
    if (g_wrap_seg_open_accept_short && g_wrap_cached_pt != NULL) {
        g_wrap_seg_open_short_calls++;
        if ((int64_t)g_wrap_cached_pt_len <= cap) {
            memcpy(dst, g_wrap_cached_pt, g_wrap_cached_pt_len);
            return (int64_t)g_wrap_cached_pt_len;
        }
    }
    return g_real_seg_open(kr, kind, in, in_len, dst, cap);
}

static int64_t wrap_log_unseal(int64_t kr, const void *in, int64_t in_len, void *dst, int64_t cap) {
    int64_t rc = 0;
    if (g_wrap_log_unseal_over_16m) {
        int64_t want = (int64_t)ADM_ADMQ_MAX_BYTES + 1;
        if (cap >= want) {
            memset(dst, 0x77, (size_t)want);
            rc = want;
        }
    } else {
        rc = g_real_log_unseal(kr, in, in_len, dst, cap);
    }
    if (rc > (int64_t)ADM_LOAD_CHUNK_BYTES) {
        pthread_mutex_lock(&g_wb_mu);
        g_wb_watch_wipe_ptr = dst;
        g_wb_watch_wipe_len = (size_t)rc;
        g_wb_watch_wiped_ok = false;
        pthread_mutex_unlock(&g_wb_mu);
    }
    return rc;
}

static void build_create_synced_msg(WbBuf *msg, uint64_t bud) {
    uint8_t salt[8] = {61, 62, 63, 64, 65, 66, 67, 68};
    WbBuf body;
    b_init(&body, 512u);
    mv_l(&body, 9u);
    mv_l(&body, 1u);
      mv_l(&body, 7u);
      mv_i(&body, 1); mv_s(&body, "sync_items"); mv_i(&body, 1); mv_s(&body, "id");
      mv_i(&body, 2); /* SYNC-CELL so checkpoint writes ADRG register segment! */
      mv_i(&body, 0);
      mv_l(&body, 3u);
        mv_l(&body, 9u);
        mv_i(&body, 1); mv_s(&body, "id"); mv_i(&body, 0);
        mv_b(&body, false); mv_b(&body, false); mv_i(&body, 0);
        mv_b(&body, false); mv_i(&body, 0); mv_i(&body, 0);
        mv_l(&body, 9u);
        mv_i(&body, 2); mv_s(&body, "val"); mv_i(&body, 3);
        mv_b(&body, false); mv_b(&body, true); mv_i(&body, 300000);
        mv_b(&body, false); mv_i(&body, 0); mv_i(&body, 0);
        mv_l(&body, 9u);
        mv_i(&body, 3); mv_s(&body, "rank"); mv_i(&body, 0);
        mv_b(&body, false); mv_b(&body, false); mv_i(&body, 0);
        mv_b(&body, false); mv_i(&body, 0); mv_i(&body, 0);
    mv_i(&body, 1);
    mv_i(&body, ADM_DUR_MODE_FULL);
    mv_i(&body, ADM_DUR_CLASS_POWER);
    mv_i(&body, (int64_t)bud);
    mv_i(&body, 0);
    mv_i(&body, 1);
    mv_by(&body, salt, sizeof(salt));
    mv_i(&body, 1);
    finish_admq(msg, 1u, &body);
    b_free(&body);
}

static int32_t write_row_synced(AdmDbHandle *db, int64_t pk, const char *val, int64_t rk,
                                uint8_t *resp, size_t rcap) {
    WbBuf body, msg;
    b_init(&body, strlen(val) + 128u);
    b_init(&msg, strlen(val) + 256u);
    mv_l(&body, 2u);
    mv_l(&body, 1u);
      mv_l(&body, 3u); mv_i(&body, 2); mv_i(&body, 1); /* upsert */
      mv_l(&body, 2u); mv_i(&body, pk);
      mv_l(&body, 3u); mv_i(&body, pk); mv_s(&body, val); mv_i(&body, rk);
    mv_i(&body, INT64_C(32) * 1024 * 1024);
    finish_admq(&msg, 16u, &body);
    size_t rlen = 0u;
    int32_t st = adm_db_write_raw(db, msg.data, msg.len, 1, resp, rcap, &rlen);
    b_free(&body);
    b_free(&msg);
    return st;
}

typedef struct RbCaptureCtx {
    const char *watch_name;
    uint8_t *captured_pt;
    size_t captured_len;
    bool inject_short_read;
} RbCaptureCtx;

static void ckpt_rb_hook(AdmDbHandle *db, const char *seg_name, void *ctx) {
    RbCaptureCtx *c = (RbCaptureCtx *)ctx;
    if (c == NULL || seg_name == NULL || strcmp(seg_name, c->watch_name) != 0) return;
    /* Decrypt real sealed segment once so wrap_segment_open can return authentic inner ADMS v1 if called! */
    uint64_t fsz = 0u;
    if (adm_store_handle_file_size(&db->store_h, seg_name, &fsz) == ADM_OK && fsz > 32u) {
        int64_t sk = (strstr(seg_name, "-2.adms") != NULL) ? ADM_SEG_KIND_REGISTERS : ADM_SEG_KIND_ROWS;
        uint8_t *pt = NULL;
        size_t pt_len = 0u;
        if (seal_open_segment_from_file(db->shell, &db->store_h, db->seal_kr, sk, seg_name, fsz, true, &pt, &pt_len) ==
            ADM_OK) {
            free(c->captured_pt);
            c->captured_pt = pt;
            c->captured_len = pt_len;
        }
    }
    if (c->inject_short_read && c->captured_pt != NULL) {
        g_wb_target_file = c->watch_name;
        g_wb_read_mode = 2;
        g_wb_short_trim = 16u;
        g_wrap_cached_pt = c->captured_pt;
        g_wrap_cached_pt_len = c->captured_len;
        g_wrap_seg_open_accept_short = true;
        g_wrap_seg_open_short_calls = 0;
    }
}

static void run_e2e_seal_callsite_tests(void) {
    char tmpdir[] = "/tmp/adm_seal_wb_XXXXXX";
    CHECK(mkdtemp(tmpdir) != NULL, "e2e: mkdtemp");
    char root[512];
    snprintf(root, sizeof(root), "%s/AlienDB-Mobile-v1", tmpdir);

    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root;
    cfg.container_dir = tmpdir;
    AdmShell *sh = NULL;
    CHECK(adm_shell_create(&cfg, &sh) == ADM_OK && sh != NULL, "e2e: shell_create");
    adm_shell_store(sh)->faults.override_class = ADM_DUR_CLASS_POWER;

    g_real_seg_open = sh->seal_ops.segment_open;
    g_real_log_unseal = sh->seal_ops.log_unseal;
    sh->seal_ops.segment_open = wrap_segment_open;
    sh->seal_ops.log_unseal = wrap_log_unseal;

    uint8_t k_did[32], k_ar[32], k_sy[32];
    for (int i = 0; i < 32; i++) {
        k_did[i] = (uint8_t)(10 + i);
        k_ar[i] = (uint8_t)(50 + i);
        k_sy[i] = (uint8_t)(90 + i);
    }
    AdmSealKeyConfig scfg;
    memset(&scfg, 0, sizeof(scfg));
    scfg.db_id = k_did;
    scfg.db_id_len = 32u;
    scfg.dek_atrest = k_ar;
    scfg.dek_atrest_len = 32u;
    scfg.group_id = 1u;
    scfg.dek_sync = k_sy;
    scfg.dek_sync_len = 32u;

    uint8_t *resp = (uint8_t *)malloc(262144u);
    size_t rlen = 0u;
    WbBuf cmsg;
    b_init(&cmsg, 1024u);
    build_create_synced_msg(&cmsg, UINT64_C(8) * 1024u * 1024u);
    CHECK(adm_db_create_sealed(sh, "wb_seal_db", ADM_DUR_MODE_FULL, UINT64_C(8) * 1024u * 1024u, &scfg,
                               cmsg.data, cmsg.len, resp, 262144u, &rlen) == ADM_OK,
          "e2e: create sealed synced DB");

    AdmDbHandle *db = NULL;
    int32_t sw = 0, sd = 0;
    CHECK(adm_db_open_sealed(sh, "wb_seal_db", 1, &scfg, &db, &sw, &sd) == ADM_OK && db != NULL,
          "e2e: initial open");
    CHECK(write_row_synced(db, 1, "hello-synced-seal", 7, resp, 262144u) == ADM_OK, "e2e: write synced row");

    /* Row segment checkpoint readback MUST pass exact_len=true -> short read fails CORRUPT before seal call! */
    RbCaptureCtx rb_row;
    memset(&rb_row, 0, sizeof(rb_row));
    rb_row.watch_name = "seg-1-0.adms";
    rb_row.inject_short_read = true;
    adm_test_set_ckpt_post_flush_hook(ckpt_rb_hook, &rb_row);
    int32_t st_rb_row = adm_db_maintain_checkpoint(db, resp, 262144u, &rlen);
    adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    g_wb_read_mode = 0; g_wb_target_file = NULL; g_wrap_seg_open_accept_short = false;
    CHECK(st_rb_row == ADM_ERR_CORRUPT && g_wrap_seg_open_short_calls == 0,
          "e2e: row seg checkpoint readback rejects short read with exact_len=true");
    free(rb_row.captured_pt);

    /* ADRG register segment checkpoint readback MUST pass exact_len=true! */
    RbCaptureCtx rb_reg;
    memset(&rb_reg, 0, sizeof(rb_reg));
    rb_reg.watch_name = "seg-2-2.adms";
    rb_reg.inject_short_read = true;
    adm_test_set_ckpt_post_flush_hook(ckpt_rb_hook, &rb_reg);
    int32_t st_rb_reg = adm_db_maintain_checkpoint(db, resp, 262144u, &rlen);
    adm_test_set_ckpt_post_flush_hook(NULL, NULL);
    g_wb_read_mode = 0; g_wb_target_file = NULL; g_wrap_seg_open_accept_short = false;
    CHECK(st_rb_reg == ADM_ERR_CORRUPT && g_wrap_seg_open_short_calls == 0,
          "e2e: ADRG register checkpoint readback rejects short read with exact_len=true");
    free(rb_reg.captured_pt);

    /* Clean checkpoint (attempt 3 -> seg-3-0.adms + seg-3-2.adms) + write > 1 MiB post-ckpt overwrites! */
    CHECK(adm_db_maintain_checkpoint(db, resp, 262144u, &rlen) == ADM_OK, "e2e: clean synced checkpoint succeeds");
    char *big_val = (char *)malloc(260001u);
    memset(big_val, 'Z', 260000u);
    big_val[260000u] = '\0';
    for (int k = 0; k < 5; k++) {
        big_val[0] = (char)('A' + k);
        CHECK(write_row_synced(db, 1, big_val, 10 + k, resp, 262144u) == ADM_OK,
              "e2e: write 260 KiB sealed overwrite");
    }
    free(big_val);
    CHECK(adm_db_close(db) == ADM_OK, "e2e: close sealed DB");
    db = NULL;

    /* Open path passes exact_len=false -> stat fsz = real_fsz + 16 while read returns real_fsz MUST SUCCEED!
     * Also exercises > 1 MiB sealed WAL OP-LOAD-CHUNK streaming + wipe on success! */
    g_wb_target_file = "seg-3-0.adms";
    g_wb_fsize_add = 16u;
    g_wb_fsize_force = 0u;
    g_wb_read_mode = 0;
    wb_alloc_reset(false, false, 0, 0u);
    int32_t st_open_sr = adm_db_open_sealed(sh, "wb_seal_db", 0, &scfg, &db, &sw, &sd);
    g_wb_target_file = NULL;
    g_wb_fsize_add = 0u;
    CHECK(st_open_sr == ADM_OK && db != NULL,
          "e2e: open path exact_len=false accepts short read with valid AEAD & streams >1 MiB WAL");
    CHECK(g_wb_watch_wiped_ok,
          "e2e: >1 MiB sealed WAL plaintext buffer wiped cleanly before free");
    if (db != NULL) {
        CHECK(adm_db_close(db) == ADM_OK, "e2e: close after short-read open");
        db = NULL;
    }

    /* Sealed log unsealing to > 16 MiB (ADMQ_MAX+1) MUST fail with ADM_ERR_CORRUPT (NOT BAD_REQUEST!) + wipe! */
    g_wb_target_file = "log-*";
    g_wb_fsize_force = (uint64_t)ADM_ADMQ_MAX_BYTES + 128u;
    g_wb_read_mode = 0;
    g_wrap_log_unseal_over_16m = true;
    wb_alloc_reset(false, false, 0, 0u);
    int32_t st_log_cap = adm_db_open_sealed(sh, "wb_seal_db", 0, &scfg, &db, &sw, &sd);
    g_wrap_log_unseal_over_16m = false;
    g_wb_target_file = NULL;
    g_wb_fsize_force = 0u;
    CHECK(st_log_cap == ADM_ERR_CORRUPT && db == NULL,
          "e2e: sealed log plaintext > 16 MiB rejected with ADM_ERR_CORRUPT");
    CHECK(g_wb_watch_wiped_ok,
          "e2e: oversized sealed log plaintext buffer wiped before free");

    /* Unsealed > 1 MiB WAL OP-LOAD-CHUNK streaming + error-path free check (cbuf read error / got==0). */
    build_create_synced_msg(&cmsg, UINT64_C(4) * 1024u * 1024u);
    CHECK(adm_db_create(sh, "wb_plain_wal_db", ADM_DUR_MODE_FULL, UINT64_C(4) * 1024u * 1024u,
                        cmsg.data, cmsg.len, resp, 262144u, &rlen) == ADM_OK,
          "e2e: create unsealed WAL DB");
    CHECK(adm_db_open(sh, "wb_plain_wal_db", 1, &db, &sw, &sd) == ADM_OK && db != NULL, "e2e: open unsealed WAL DB");
    char *pval = (char *)malloc(260001u);
    memset(pval, 'Q', 260000u);
    pval[260000u] = '\0';
    for (int k = 0; k < 5; k++) {
        pval[0] = (char)('a' + k);
        CHECK(write_row_synced(db, 1, pval, k, resp, 262144u) == ADM_OK, "e2e: write unsealed 260 KiB overwrite");
    }
    free(pval);
    CHECK(adm_db_close(db) == ADM_OK, "e2e: close unsealed WAL DB");
    db = NULL;

    /* Normal >1 MiB unsealed WAL reopen succeeds via direct <=1 MiB OP-LOAD-CHUNK reads (never reads >1 MiB at once!). */
    g_wb_max_read_len = 0u;
    CHECK(adm_db_open(sh, "wb_plain_wal_db", 0, &db, &sw, &sd) == ADM_OK && db != NULL,
          "e2e: unsealed >1 MiB WAL streams cleanly via OP-LOAD-CHUNK");
    CHECK(g_wb_max_read_len <= ADM_LOAD_CHUNK_BYTES && g_wb_max_read_len > 0u,
          "e2e: unsealed >1 MiB WAL reads in <=1 MiB chunks");
    if (db != NULL) { CHECK(adm_db_close(db) == ADM_OK, "e2e: close unsealed RO"); db = NULL; }

    /* Injected 0-byte read on >1 MiB unsealed WAL returns ADM_ERR_CORRUPT cleanly without leaking cbuf! */
    g_wb_target_file = "log-*";
    g_wb_read_mode = 4;
    CHECK(adm_db_open(sh, "wb_plain_wal_db", 0, &db, &sw, &sd) == ADM_ERR_CORRUPT && db == NULL,
          "e2e: 0-byte read on >1 MiB unsealed WAL fails closed with ADM_ERR_CORRUPT");
    g_wb_read_mode = 0;
    g_wb_target_file = NULL;

    CHECK(adm_db_destroy(sh, "wb_plain_wal_db") == ADM_OK, "e2e: destroy wb_plain_wal_db");
    CHECK(adm_db_destroy(sh, "wb_seal_db") == ADM_OK, "e2e: destroy wb_seal_db");
    sh->seal_ops.segment_open = g_real_seg_open;
    sh->seal_ops.log_unseal = g_real_log_unseal;
    CHECK(adm_shell_destroy(sh) == ADM_OK, "e2e: shell_destroy");
    free(resp);
    b_free(&cmsg);
    rm_rf_tree(tmpdir);
}

int main(void) {
    run_unit_seal_open_tests();
    run_e2e_seal_callsite_tests();
    if (g_fails != 0) {
        fprintf(stderr, "[FAIL] c_core_seal_whitebox_test: %d/%d checks failed\n", g_fails, g_checks);
        return 1;
    }
    printf("[PASS] c_core_seal_whitebox_test (%d checks, 0 failures)\n", g_checks);
    return 0;
}
