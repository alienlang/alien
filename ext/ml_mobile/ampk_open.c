/* AMPK native open sequence, admission ledger, cgroup v2 headroom, 64 KiB-aligned static slab
 * mapping and single forward-order reader cursor (Sections 4.4, 7.3, 7.4). Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include "ampk_rt_internal.h"
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if !defined(__wasm__)
#if defined(__has_include)
#if __has_include(<pthread.h>) && __has_include(<sys/mman.h>)
#define AMPK_POSIX_OPEN 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1
#define AMPK_POSIX_OPEN 1
#endif
#endif
#if defined(AMPK_POSIX_OPEN)
#include "ampk_meta_tail.h"
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pthread.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <mach/mach.h>
#include <mach/vm_statistics.h>
#if defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE && !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)
#define AMPK_PHYSICAL_IOS 1
#include <os/proc.h>
extern int ampk_apple_is_ios_on_mac(void); /* strong ref so ld64 extracts ampk_apple.m (Section 7.3) */
static int is_ios_app_on_mac(void) { return ampk_apple_is_ios_on_mac(); }
#endif
#endif
#if !defined(AMPK_PHYSICAL_IOS)
#define is_ios_app_on_mac() 0
#endif
#ifndef MAP_ANONYMOUS
#define MAP_ANONYMOUS MAP_ANON
#endif
#if defined(__SANITIZE_ADDRESS__)
#define AMPK_BASE_STACK (512ull * 1024ull)
#elif defined(__has_feature)
#if __has_feature(address_sanitizer)
#define AMPK_BASE_STACK (512ull * 1024ull)
#else
#define AMPK_BASE_STACK AMPK_MIN_WORKER_STACK
#endif
#else
#define AMPK_BASE_STACK AMPK_MIN_WORKER_STACK
#endif
#ifdef PTHREAD_STACK_MIN
#define AMPK_PTHREAD_MIN ((uint64_t)PTHREAD_STACK_MIN)
#else
#define AMPK_PTHREAD_MIN 0ull
#endif
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_ALWAYS_INLINE static inline __attribute__((always_inline))
#define AMPK_NOINLINE static __attribute__((noinline))
#else
#define AMPK_ALWAYS_INLINE static inline
#define AMPK_NOINLINE static
#endif
AMPK_NOINLINE int open_err(ampk_err *e, int code, const char *msg) { return ampk_set_err(e, code, msg); }
#define open_fmt(e, m) open_err((e), AMPK_ERR_FORMAT, (m))
#define AMPK_LEDGER_CAP 64u
typedef struct { int used; uint64_t b, b_cg; } ledger_entry;
typedef struct { uint64_t ceil_b, opt_margin, reserved, reserved_cg, avail, cg_head; } open_fit_state;
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "open_native.aln assumes little-endian");
#endif
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
_Static_assert(sizeof(void *) == 8u && sizeof(open_fit_state) == 48u && P(open_fit_state, ceil_b, 0u, 8u) && P(open_fit_state, opt_margin, 8u, 8u) &&
               P(open_fit_state, reserved, 16u, 8u) && P(open_fit_state, reserved_cg, 24u, 8u) && P(open_fit_state, avail, 32u, 8u) && P(open_fit_state, cg_head, 40u, 8u) &&
               sizeof(ampk_budget_info) == 88u && P(ampk_budget_info, total_bytes, 0u, 8u) && P(ampk_budget_info, cgroup_bytes, 24u, 8u) && P(ampk_budget_info, margin_bytes, 32u, 8u) &&
               sizeof(ledger_entry) == 24u && P(ledger_entry, used, 0u, 4u) && P(ledger_entry, b, 8u, 8u) && P(ledger_entry, b_cg, 16u, 8u) && AMPK_LEDGER_CAP == 64u &&
               sizeof(ampk_open_opts) == 64u && P(ampk_open_opts, backend, 12u, 4u) && P(ampk_open_opts, memory_ceiling, 16u, 8u) && P(ampk_open_opts, disable_avail_check, 32u, 4u) &&
               P(ampk_open_opts, metal_profile_policy, 56u, 4u) && AMPK_BACKEND_METAL_REQUIRED == 3 && AMPK_METAL_POLICY_STRICT_ONLY == 1 && AMPK_SEC_TENSORS == 2u &&
               AMPK_SEC_PLAN == 4u && AMPK_SEC_MEMPLAN == 5u && AMPK_SEC_TOKENIZER == 6u && AMPK_MARGIN_FLOOR == 33554432ull && AMPK_PREFIX_BYTES == 1152u &&
               AMPK_FILE_LIMIT == (1ull << 40) && sizeof(uint32_t[4]) == 16u && sizeof(uint64_t[4]) == 32u, "open_native & host_native LP64 ABI pin");
#undef P
AMPK_INTERNAL int64_t ampk_open_ledger_fits(const void *, int64_t, const void *, int64_t, int64_t), ampk_open_parse_cg2_mount(const char *, int64_t, char *, int64_t, char *, int64_t),
    ampk_open_e6_scan_line(const void *, int64_t, void *, int64_t, void *, int64_t), ampk_open_e7_cg_parent(const void *, int64_t, int64_t, int64_t),
    ampk_open_e8_prep_sizing(int64_t, int64_t, int64_t, int64_t, void *, int64_t);
#if defined(__linux__)
AMPK_INTERNAL int64_t ampk_open_parse_meminfo(const char *, int64_t, uint64_t *, int64_t), ampk_open_find_cg0(const char *, int64_t),
    ampk_open_build_cg_dir(const char *, int64_t, char *, int64_t, const char *, int64_t);
#endif
static pthread_mutex_t g_ledger_mu = PTHREAD_MUTEX_INITIALIZER;
static ledger_entry g_ledger[AMPK_LEDGER_CAP];
static uint64_t g_reserved_tots[4] = {0u, 0u, 0u, 0u}; /* [0]=res, [1]=res_cg, [2]=b_in, [3]=bcg_in */
static struct { ampk_avail_hook_fn fn; void *ctx; } g_hooks[2]; /* 0=avail, 1=cgroup */
AMPK_NOINLINE void set_hook_locked(int i, ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_ledger_mu); g_hooks[i].fn = fn; g_hooks[i].ctx = ctx; pthread_mutex_unlock(&g_ledger_mu); }
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *c) { set_hook_locked(0, fn, c); }
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *c) { set_hook_locked(1, fn, c); }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { if (!m) return 0u; uint32_t s = m->max_stack_used, ps = ampk_pool_max_stack_used(m->pool); return ps > s ? ps : s; }
void ampk_test_ledger_totals(uint64_t *r, uint64_t *cg) { pthread_mutex_lock(&g_ledger_mu); if (r) *r = g_reserved_tots[0]; if (cg) *cg = g_reserved_tots[1]; pthread_mutex_unlock(&g_ledger_mu); }
AMPK_INTERNAL int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    if (fd < 0 || !mnt_out || !mnt_cap || !root_out || !root_cap) return 0;
    char rbuf[4096], line[4096]; uint32_t st[4] = {0u, 0u, 0u, 0u};
    int64_t mc = (int64_t)(mnt_cap > 65536u ? 65536u : mnt_cap), rc = (int64_t)(root_cap > 65536u ? 65536u : root_cap);
    for (;;) {
        ssize_t n = read(fd, rbuf, sizeof(rbuf)); if (n < 0) { if (errno == EINTR) continue; return 0; }
        st[0] = 0u;
        while (ampk_open_e6_scan_line(rbuf, (int64_t)n, line, (int64_t)sizeof(line), st, 16))
            if (ampk_open_parse_cg2_mount(line, (int64_t)st[3], mnt_out, mc, root_out, rc)) return 1;
        if (!n) return 0;
    }
}
#if defined(__linux__)
static ssize_t read_small_sysfile(const char *path, char *buf, size_t cap) {
    int fd = open(path, O_RDONLY | O_CLOEXEC); if (fd < 0) return -1;
    size_t got = 0u;
    while (got + 1u < cap) {
        ssize_t n = read(fd, buf + got, cap - 1u - got);
        if (n < 0) { if (errno == EINTR) continue; close(fd); return -1; }
        if (!n) break;
        got += (size_t)n;
    }
    close(fd); buf[got] = '\0'; return (ssize_t)got;
}
AMPK_ALWAYS_INLINE int read_cg_u64(char *p, size_t cl, const char *s, size_t sl, uint64_t *o) {
    char b[128]; AMPK_MEMCPY(p + cl, s, sl); ssize_t n = read_small_sysfile(p, b, sizeof(b)); return n > 0 && ampk_open_parse_u64(b, (int64_t)n, 0, 0, o, 8);
}
#endif
AMPK_ALWAYS_INLINE int invoke_mem_hook(int i, uint64_t *o) { int ok = 0; uint64_t v = g_hooks[i].fn(g_hooks[i].ctx, &ok); if (ok) *o = v; return ok != 0; }
static int probe_available_memory(uint64_t *out_bytes) {
    if (g_hooks[0].fn) return invoke_mem_hook(0, out_bytes);
#if defined(__linux__)
    char buf[4096]; ssize_t n = read_small_sysfile("/proc/meminfo", buf, sizeof(buf));
    return n > 0 && ampk_open_parse_meminfo(buf, (int64_t)n, out_bytes, 8);
#elif defined(__APPLE__)
#if defined(AMPK_PHYSICAL_IOS)
    if (!is_ios_app_on_mac()) { *out_bytes = (uint64_t)os_proc_available_memory(); return 1; }
#endif
    vm_size_t psz = 0; host_page_size(mach_host_self(), &psz); vm_statistics64_data_t st; mach_msg_type_number_t cnt = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&st, &cnt) != KERN_SUCCESS) return 0;
    *out_bytes = ((uint64_t)st.free_count + (uint64_t)st.inactive_count) * (uint64_t)psz; return 1;
#else
    (void)out_bytes; return 0;
#endif
}
static int probe_cgroup_headroom(uint64_t *out_bytes) {
    if (g_hooks[1].fn) return invoke_mem_hook(1, out_bytes);
#if defined(__linux__)
    char cg[4096], dir[4096], mroot[4096]; ssize_t cg_n = read_small_sysfile("/proc/self/cgroup", cg, sizeof(cg));
    if (cg_n <= 0) return 0;
    if ((size_t)cg_n >= sizeof(cg) - 1u) { *out_bytes = 0u; return 1; }
    int64_t rp = ampk_open_find_cg0(cg, (int64_t)cg_n); if (rp < 0) return 0;
    int mfd = open("/proc/self/mountinfo", O_RDONLY | O_CLOEXEC), mf = 0;
    if (mfd >= 0) { mf = ampk_test_find_cgroup2_mount_fd(mfd, dir, sizeof(dir), mroot, sizeof(mroot)); close(mfd); }
    if (!mf) return 0;
    size_t dlen = 0u; while (dir[dlen]) dlen++;
    int64_t cl = ampk_open_build_cg_dir(cg + rp, (int64_t)cg_n - rp, dir, (int64_t)sizeof(dir), mroot, (int64_t)sizeof(mroot));
    if (cl < 0) { if (cl == -2) *out_bytes = 0u; return cl == -2; }
    uint64_t best = UINT64_MAX; int found = 0;
    for (int64_t cur = cl; cur >= 0; cur = ampk_open_e7_cg_parent(dir, (int64_t)sizeof(dir), cur, (int64_t)dlen)) {
        uint64_t mmax = 0u, mcur = 0u;
        if (read_cg_u64(dir, (size_t)cur, "/memory.max", 12u, &mmax) && read_cg_u64(dir, (size_t)cur, "/memory.current", 16u, &mcur)) {
            uint64_t h = (mmax > mcur) ? (mmax - mcur) : 0u; if (!found || h < best) best = h; found = 1;
        }
    }
    if (found) { *out_bytes = best; } return found;
#else
    (void)out_bytes; return 0;
#endif
}
static inline int ledger_fits_unlocked(const open_fit_state *st, const ampk_budget_info *bi, int64_t fl, const char **msg) {
    int32_t rc = (int32_t)ampk_open_ledger_fits(bi, (int64_t)sizeof(*bi), st, (int64_t)sizeof(*st), fl);
    if (!rc) return 1;
    if (msg) *msg = rc == 1 ? "model budget exceeds host memory ceiling" : rc == 2 ? "insufficient host available memory" : "insufficient cgroup memory headroom";
    return 0;
}
AMPK_NOINLINE int validate_open_opts(const ampk_open_opts *o, int flags, ampk_err *e) {
    if (!o) return AMPK_OK;
    int phys_ios = 0;
#if defined(AMPK_PHYSICAL_IOS)
    phys_ios = !is_ios_app_on_mac();
#endif
    int64_t rc = ampk_open_e4_validate_opts(o, (int64_t)sizeof(*o), (int64_t)flags, (int64_t)phys_ios);
    if (!rc) return AMPK_OK;
#if defined(AMPK_PHYSICAL_IOS)
    if (rc == 3) return open_err(e, AMPK_ERR_ARG, "available-memory check cannot be disabled on physical iOS");
#endif
    return open_err(e, AMPK_ERR_ARG, rc == 2 ? "unknown metal_profile_policy" : rc == 4 ? "disable_avail_check requires a non-zero memory_ceiling" : "unknown backend option");
}
static int ledger_admit_step4(const ampk_open_opts *opts, const ampk_budget_info *cpu_bi, int try_metal, int req_metal,
                              const ampk_budget_info *metal_bi, int *out_adm, uint32_t *out_mr, int *out_rc, ampk_err *e) {
    int chk = !(opts && opts->disable_avail_check), vrc = validate_open_opts(opts, 4, e), has_cg = 0;
    *out_adm = 0; if (vrc != AMPK_OK) { *out_rc = vrc; return -1; }
    pthread_mutex_lock(&g_ledger_mu);
    uint64_t avail = 0u, cg_head = 0u;
    if (chk) {
        if (!probe_available_memory(&avail)) { pthread_mutex_unlock(&g_ledger_mu); *out_rc = open_err(e, AMPK_ERR_MEMORY, "unable to query host available memory"); return -1; }
        has_cg = probe_cgroup_headroom(&cg_head);
    }
    open_fit_state st = {opts ? opts->memory_ceiling : 0u, opts ? opts->margin_bytes : 0u, g_reserved_tots[0], g_reserved_tots[1], avail, cg_head};
    int64_t fl = (chk ? 1 : 0) | (has_cg ? 2 : 0); const char *fmsg = "insufficient memory"; const ampk_budget_info *chosen = NULL;
    if (try_metal && ledger_fits_unlocked(&st, metal_bi, fl, &fmsg)) { chosen = metal_bi; *out_adm = 1; }
    else if (!req_metal && ledger_fits_unlocked(&st, cpu_bi, fl, &fmsg)) { chosen = cpu_bi; if (try_metal && out_mr) *out_mr = AMPK_MTL_REJ_BUDGET; }
    if (!chosen) { pthread_mutex_unlock(&g_ledger_mu); *out_rc = open_err(e, AMPK_ERR_MEMORY, fmsg); return -1; }
    g_reserved_tots[2] = chosen->total_bytes; g_reserved_tots[3] = chosen->cgroup_bytes;
    int slot = (int)ampk_open_e4_ledger_op(g_ledger, (int64_t)sizeof(g_ledger), g_reserved_tots, 32, 0, 0);
    pthread_mutex_unlock(&g_ledger_mu);
    *out_rc = (slot < 0) ? open_err(e, AMPK_ERR_MEMORY, "admission ledger full") : AMPK_OK; return slot;
}
AMPK_NOINLINE void ledger_slot_op(int slot, uint64_t nb, uint64_t ncg, int mode) {
    pthread_mutex_lock(&g_ledger_mu); g_reserved_tots[2] = nb; g_reserved_tots[3] = ncg;
    (void)ampk_open_e4_ledger_op(g_ledger, (int64_t)sizeof(g_ledger), g_reserved_tots, 32, (int64_t)slot, (int64_t)mode);
    pthread_mutex_unlock(&g_ledger_mu);
}
static uint8_t *map_aligned_slab(uint64_t sz) {
    void *raw = mmap(NULL, (size_t)(sz + 65536u), PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (raw == MAP_FAILED) return NULL;
    uint64_t al[3] = {0u, 0u, 0u}; (void)ampk_open_e4_slab_align((int64_t)(uintptr_t)raw, (int64_t)sz, al, 24);
    if (al[1]) { munmap(raw, (size_t)al[1]); } if (al[2]) { munmap((void *)(uintptr_t)(al[0] + sz), (size_t)al[2]); }
    return (uint8_t *)(uintptr_t)al[0];
}
typedef struct { int fd; uint64_t size; } fd_reader_ctx;
static int fd_read_at(void *c, uint64_t o, uint8_t *d, size_t n, size_t *on) { ssize_t r; do { r = pread(((fd_reader_ctx *)c)->fd, d, n, (off_t)o); } while (r < 0 && errno == EINTR); if (r < 0) return -1; *on = (size_t)r; return 0; }
static int fd_size_fn(void *c, uint64_t *o) { *o = ((fd_reader_ctx *)c)->size; return 0; }
typedef struct { const ampk_reader *r; uint64_t pos; uint8_t *bounce; } stream_cursor;
AMPK_ALWAYS_INLINE int reader_read_chunk(const ampk_reader *r, uint64_t p, uint8_t *d, size_t n, size_t *g) { return r->read_at ? r->read_at(r->ctx, p, d, n, g) : r->read_seq(r->ctx, d, n, g); }
static int cursor_read(stream_cursor *c, uint8_t *dst, uint64_t n) {
    for (uint64_t done = 0u; done < n;) {
        size_t ch = n - done > AMPK_BOUNCE_BYTES ? AMPK_BOUNCE_BYTES : (size_t)(n - done), got = 0u;
        if (reader_read_chunk(c->r, c->pos, dst + done, ch, &got) || !got || got > ch) return 0;
        c->pos += got; done += got;
    } return 1;
}
static int cursor_skip(stream_cursor *c, uint64_t n, int mode) {
    if (!mode && c->r->read_at) { c->pos += n; return 1; }
    for (uint64_t rem = n; rem > 0u;) {
        size_t ch = rem > AMPK_BOUNCE_BYTES ? AMPK_BOUNCE_BYTES : (size_t)rem;
        if (!cursor_read(c, c->bounce, ch) || (mode == 2 && !ampk_open_e4_mem_is_zero(c->bounce, (int64_t)ch))) return 0;
        rem -= ch;
    } return 1;
}
AMPK_NOINLINE int cursor_skip_zero_to(stream_cursor *c, uint64_t t, const char *m, ampk_err *e) { return (t < c->pos || !cursor_skip(c, t - c->pos, 2)) ? open_fmt(e, m) : AMPK_OK; }
typedef struct {
    uint64_t fsize, sz[2]; ampk_prefix_info pi; ampk_layout lay; /* sz[0]=stack_b, sz[1]=r0_struct */
    ampk_budget_info cpu_bi, metal_bi; ampk_metal_qual_entry qe; uint32_t mtl_reason; int try_metal;
} open_prep;
static int open_prepare_prefix(stream_cursor *cur, const ampk_open_opts *o, uint32_t backend, uint32_t wmode, int is_budget, uint8_t *prefix, open_prep *p, ampk_err *e) {
    p->fsize = 0u;
    if (cur->r->size(cur->r->ctx, &p->fsize) || p->fsize < AMPK_PREFIX_BYTES || p->fsize >= (1ull << 40)) return open_fmt(e, is_budget ? "invalid package size" : "invalid package file size");
    if (!cursor_read(cur, prefix, AMPK_PREFIX_BYTES)) return open_fmt(e, "short prefix read");
    ampk_diag diag; if (ampk_validate_prefix(prefix, p->fsize, 0, &p->pi, &diag) != AMPK_OK) return open_fmt(e, "prefix validation failed");
    long pm = (long)AMPK_PTHREAD_MIN;
    p->sz[0] = ampk_meta32(&p->pi, AMPK_M_MAX_THREADS); p->sz[1] = o ? o->threads : 0u;
    if (!ampk_open_e8_prep_sizing(pm > 0 ? (int64_t)pm : 0, (int64_t)AMPK_BASE_STACK, (int64_t)sizeof(ampk_model), (int64_t)ampk_pool_struct_bytes(2u), p->sz, 16))
        return open_err(e, AMPK_ERR_MEMORY, "invalid host stack or region sizing");
    int rc = ampk_compute_layout(&p->pi, o, p->sz[1], p->sz[0], &p->lay, &p->cpu_bi, e); if (rc != AMPK_OK) return rc;
    if (is_budget) { backend = o ? o->backend : AMPK_BACKEND_AUTO; wmode = o ? o->weights : AMPK_WEIGHTS_COPY; }
    p->try_metal = 0; p->mtl_reason = AMPK_MTL_OK; AMPK_MEMSET(&p->qe, 0, sizeof(p->qe)); p->metal_bi = p->cpu_bi;
    if (backend != AMPK_BACKEND_CPU) {
        p->try_metal = ampk_metal_prefix_eligible(&p->pi, wmode, is_ios_app_on_mac(), &p->cpu_bi, o, &p->qe, &p->metal_bi, &p->mtl_reason);
        if (!p->try_metal && backend == AMPK_BACKEND_METAL_REQUIRED) return open_err(e, AMPK_ERR_UNSUPPORTED, "Metal backend not eligible for this model or device");
    }
    return AMPK_OK;
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) return open_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_budget");
    int rc = validate_open_opts(o, 3, e); if (rc != AMPK_OK) return rc;
    uint8_t prefix[AMPK_PREFIX_BYTES]; stream_cursor cur = {r, 0u, NULL}; open_prep p;
    if ((rc = open_prepare_prefix(&cur, o, 0u, 0u, 1, prefix, &p, e)) != AMPK_OK) return rc;
    *out = p.try_metal ? p.metal_bi : p.cpu_bi; return AMPK_OK;
}
static int open_validate_structure(ampk_model *m, stream_cursor *cur, uint8_t *r1, int verify_skip, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS]; if (w_slot < 0) return open_fmt(e, "missing WEIGHTS section");
    uint8_t *meta_dst = (uint8_t *)m->meta_sec, *sec_dst[7] = {NULL, NULL, (uint8_t *)m->tensors_sec, NULL, (uint8_t *)m->plan_sec, (uint8_t *)m->memplan_sec, r1 + m->lay.tok_off};
    uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size;
    if (meta_end > AMPK_PREFIX_BYTES) {
        uint64_t tl = meta_end - AMPK_PREFIX_BYTES; if (!cursor_read(cur, meta_dst + AMPK_META_PREFIX_BYTES, tl)) return open_fmt(e, "short read of META tail");
        int trc = ampk_validate_meta_tail(meta_dst + AMPK_META_PREFIX_BYTES, tl, ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e);
        if (trc != AMPK_OK) return trc;
    }
    for (int s = 1; s < w_slot; s++) {
        uint64_t soff = m->pi.sec[s].offset, ssz = m->pi.sec[s].size; uint32_t sk = m->pi.sec[s].kind;
        int zrc = cursor_skip_zero_to(cur, soff, "non-zero structural gap", e); if (zrc != AMPK_OK) return zrc;
        uint8_t *dst = sk < 7u ? sec_dst[sk] : NULL;
        if (dst ? !cursor_read(cur, dst, ssz) : !cursor_skip(cur, ssz, verify_skip ? 1 : 0)) {
            static const char *const k_se[7] = {NULL, NULL, "short TENSORS read", NULL, "short PLAN read", "short MEMPLAN read", "short TOKENIZER read"};
            return open_fmt(e, dst ? k_se[sk] : "short optional section read");
        }
    }
    int rc = ampk_validate_loaded_sections(m, r1, meta_end, e); if (rc != AMPK_OK || (rc = ampk_init_roles(m, e)) != AMPK_OK) return rc;
    AMPK_MEMSET(m->r2_static, 0, (size_t)m->lay.r2_size); AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size); AMPK_MEMSET(m->r4_scratch, 0, (size_t)m->lay.r4_size);
    return AMPK_OK;
}
AMPK_ALWAYS_INLINE int fd_size_matches(int fd, uint64_t sz) { struct stat st; return !fstat(fd, &st) && (uint64_t)st.st_size == sz; }
static int open_load_weights_and_eof(ampk_model *m, stream_cursor *cur, int map_fd, uint64_t fsize, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS], zrc; uint64_t w_off = m->pi.sec[w_slot].offset, w_size = m->pi.sec[w_slot].size;
    if ((zrc = cursor_skip_zero_to(cur, w_off, "non-zero gap before WEIGHTS", e)) != AMPK_OK) return zrc;
    if (m->weights_mode == AMPK_WEIGHTS_COPY) {
        uint8_t *wd = m->slab_base + m->lay.r5_off; if (!cursor_read(cur, wd, w_size)) return open_fmt(e, "short WEIGHTS read");
        m->weights_base = wd;
    } else {
        if (!fd_size_matches(map_fd, fsize)) return open_fmt(e, "file size changed before WEIGHTS mmap");
        void *wm = mmap(NULL, (size_t)w_size, PROT_READ, MAP_SHARED, map_fd, (off_t)w_off); if (wm == MAP_FAILED) return open_err(e, AMPK_ERR_MAP, "mmap of WEIGHTS failed");
        m->weights_map_base = wm; m->weights_map_size = w_size; m->weights_base = (const uint8_t *)wm; cur->pos = w_off + w_size;
    }
    m->weights_size = w_size;
    for (uint32_t s = (uint32_t)w_slot + 1u; s < m->pi.count; s++) {
        if ((zrc = cursor_skip_zero_to(cur, m->pi.sec[s].offset, "non-zero trailing gap", e)) != AMPK_OK) return zrc;
        if (!cursor_skip(cur, m->pi.sec[s].size, map_fd < 0 ? 1 : 0)) return open_fmt(e, "short trailing optional section");
    }
    if ((zrc = cursor_skip_zero_to(cur, fsize, "non-zero end gap", e)) != AMPK_OK) return zrc;
    uint8_t eb = 0u; size_t en = 0u;
    if (reader_read_chunk(cur->r, fsize, &eb, 1u, &en) || en) return open_fmt(e, "trailing bytes past file size");
    return (map_fd >= 0 && !fd_size_matches(map_fd, fsize)) ? open_fmt(e, "file size changed during open") : AMPK_OK;
}
static inline int open_step9_metal(ampk_model *m, int adm, int req, uint32_t s4r, const ampk_metal_qual_entry *qe, const ampk_budget_info *cbi, const ampk_budget_info *mbi, ampk_err *e) {
    if (!adm) { ampk_metal_fill_stats(&m->metal_stats, 0u, s4r, 0u, 0u, qe); return AMPK_OK; }
    int oc = 0; ampk_err me = {0, NULL}; int mrc = ampk_metal_init(m, qe, &oc, &me);
    if (mrc == AMPK_OK) { m->metal_active = m->metal_obj_created = 1u; m->metal_exec_step = ampk_metal_exec_step; m->metal_sample_argmax = ampk_metal_sample_argmax; return AMPK_OK; }
    if (req) return open_err(e, mrc, me.message ? me.message : "Metal initialization failed");
    m->metal_active = 0u; m->metal_obj_created = oc ? 1u : 0u; m->metal_stats.active = 0u; m->metal_stats.profile = AMPK_MTL_PROF_NONE; m->metal_stats.object_created = m->metal_obj_created;
    if (!oc) { ledger_slot_op((int)m->ledger_slot, cbi->total_bytes, cbi->cgroup_bytes, 1); m->budget_b = cbi->total_bytes; m->budget_b_cg = cbi->cgroup_bytes; m->metal_stats.residual_bytes = 0u; }
    else m->metal_stats.residual_bytes = mbi->total_bytes > cbi->total_bytes ? mbi->total_bytes - cbi->total_bytes : 0u;
    return AMPK_OK;
}
static void close_model_internal(ampk_model *m) {
    int slot = (int)m->ledger_slot; uint8_t *slab = m->slab_base; uint64_t ssz = m->slab_size; void *wm = m->weights_map_base; uint64_t wsz = m->weights_map_size;
    ampk_metal_close(m); if (m->pool) { ampk_pool_destroy(m->pool); } if (wm) { munmap(wm, (size_t)wsz); } if (slab && ssz) { munmap(slab, (size_t)ssz); } ledger_slot_op(slot, 0u, 0u, 2);
}
static int open_core(const ampk_reader *r, int map_fd, const ampk_open_opts *opts, ampk_model **out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) return open_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_open");
    uint32_t wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY, backend = opts ? opts->backend : AMPK_BACKEND_AUTO;
    if (wmode == AMPK_WEIGHTS_MAP && map_fd < 0) return open_err(e, AMPK_ERR_ARG, "AMPK_WEIGHTS_MAP requires a file path or descriptor");
    int rc = validate_open_opts(opts, 7, e); if (rc != AMPK_OK) return rc;
    ampk_cpu_features feats = ampk_cpu_detect(); const ampk_tier *tier = (opts && opts->force_tier) ? ampk_find_tier(opts->force_tier) : ampk_select_tier(feats);
    if (!tier || !ampk_tier_supported(tier, feats)) return open_err(e, AMPK_ERR_UNSUPPORTED, "requested CPU tier not supported on this CPU");
    uint8_t prefix[AMPK_PREFIX_BYTES]; stream_cursor cur = {r, 0u, NULL}; open_prep p;
    if ((rc = open_prepare_prefix(&cur, opts, backend, wmode, 0, prefix, &p, e)) != AMPK_OK) return rc;
    int req_metal = (backend == AMPK_BACKEND_METAL_REQUIRED), adm = 0, arc = AMPK_OK;
    int slot = ledger_admit_step4(opts, &p.cpu_bi, p.try_metal, req_metal, &p.metal_bi, &adm, &p.mtl_reason, &arc, e); if (slot < 0) return arc;
    const ampk_budget_info *bi = adm ? &p.metal_bi : &p.cpu_bi; uint8_t *slab = map_aligned_slab(p.lay.slab_size);
    if (!slab) { ledger_slot_op(slot, 0u, 0u, 2); return open_err(e, AMPK_ERR_MEMORY, "failed to map static slab"); }
    AMPK_MEMSET(slab, 0, (size_t)(p.lay.r0_size + p.lay.r1_size));
    ampk_model *m = (ampk_model *)(void *)slab; uint64_t m_sz = (sizeof(ampk_model) + 63ull) & ~63ull; uint8_t *r1 = slab + p.lay.r1_off;
    m->slab_base = slab; m->slab_size = p.lay.slab_size; m->ledger_slot = (uint32_t)slot; m->eff_ctx = p.lay.eff_ctx; m->eff_threads = p.lay.eff_threads;
    m->weights_mode = wmode; m->owned_bytes = bi->owned_bytes; m->budget_b = bi->total_bytes; m->budget_b_cg = bi->cgroup_bytes;
    m->lay = p.lay; m->pi = p.pi; m->tier = tier; m->r0_bounce = cur.bounce = slab + p.sz[1];
    m->r2_static = slab + p.lay.r2_off; m->r3_kv = slab + p.lay.r3_off; m->r4_scratch = slab + p.lay.r4_off;
    AMPK_MEMCPY(r1 + p.lay.meta_off, prefix + AMPK_META_OFFSET, AMPK_META_PREFIX_BYTES);
    m->pi.meta = m->meta_sec = r1 + p.lay.meta_off; m->tensors_sec = r1 + p.lay.tensors_off; m->plan_sec = r1 + p.lay.plan_off; m->memplan_sec = r1 + p.lay.memplan_off;
    if ((rc = open_validate_structure(m, &cur, r1, map_fd < 0, e)) != AMPK_OK || (rc = open_load_weights_and_eof(m, &cur, map_fd, p.fsize, e)) != AMPK_OK) goto fail_cleanup;
    if (p.lay.eff_threads > 1u) {
        m->pool = slab + m_sz; m->par_run = ampk_pool_run; m->par_run_dyn = ampk_pool_run_dyn; m->record_sp = ampk_pool_record_sp;
        if ((rc = ampk_pool_init(m->pool, p.lay.eff_threads, (size_t)p.sz[0], opts ? (int)opts->disable_thread_pinning : 0, &m->max_stack_used)) != AMPK_OK) { m->pool = NULL; open_err(e, rc, "worker pool init failed"); goto fail_cleanup; }
    }
    if ((rc = open_step9_metal(m, adm, req_metal, p.mtl_reason, &p.qe, &p.cpu_bi, &p.metal_bi, e)) != AMPK_OK) goto fail_cleanup;
    m->state = AMPK_STATE_EMPTY; m->enc_state = AMPK_ENC_NONE; *out = m; return AMPK_OK;
fail_cleanup:
    close_model_internal(m); return rc;
}
static int open_fd_or_path(int in_fd, const char *path, int is_path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    int vrc = validate_open_opts(o, 1, e); if (vrc != AMPK_OK) return vrc;
    if ((is_path ? !path : in_fd < 0) || !out) return open_err(e, AMPK_ERR_ARG, is_path ? "invalid path or output pointer" : "invalid fd or output pointer");
    int fd = is_path ? open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK) : fcntl(in_fd, F_DUPFD_CLOEXEC, 0);
    if (fd < 0) return open_err(e, is_path ? AMPK_ERR_FORMAT : AMPK_ERR_ARG, is_path ? "unable to open package path" : "failed to duplicate fd");
    struct stat st; if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size < 0) { close(fd); return open_fmt(e, is_path ? "path is not a regular file" : "descriptor is not a regular file"); }
    if (is_path) { int fl = fcntl(fd, F_GETFL, 0); if (fl >= 0 && (fl & O_NONBLOCK)) (void)fcntl(fd, F_SETFL, fl & ~O_NONBLOCK); }
    fd_reader_ctx fc = {fd, (uint64_t)st.st_size}; ampk_reader r = {fd_read_at, NULL, fd_size_fn, &fc}; int rc = open_core(&r, fd, o, out, e); close(fd); return rc;
}
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { return open_core(r, -1, o, u, e); }
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { return open_fd_or_path(fd, NULL, 0, o, u, e); }
int ampk_open_path(const char *p, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { return open_fd_or_path(-1, p, 1, o, u, e); } void ampk_close(ampk_model *m) { if (m) close_model_internal(m); }
#elif !defined(__wasm__)
void ampk_test_set_avail_hook(ampk_avail_hook_fn f, void *c) { (void)f; (void)c; } void ampk_test_set_cgroup_hook(ampk_avail_hook_fn f, void *c) { (void)f; (void)c; }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { (void)m; return 0u; } void ampk_test_ledger_totals(uint64_t *a, uint64_t *b) { if (a) *a = 0u; if (b) *b = 0u; }
static __attribute__((noinline)) int fs_err(const ampk_open_opts *o, ampk_err *e) { return (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) ? ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy") : ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "freestanding build"); }
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *u, ampk_err *e) { (void)r; (void)u; return fs_err(o, e); } int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { (void)r; (void)u; return fs_err(o, e); }
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { (void)fd; (void)u; return fs_err(o, e); } int ampk_open_path(const char *p, const ampk_open_opts *o, ampk_model **u, ampk_err *e) { (void)p; (void)u; return fs_err(o, e); } void ampk_close(ampk_model *m) { (void)m; }
#else
typedef int ampk_open_wasm_delegated;
#endif
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
