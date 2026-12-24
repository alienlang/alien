/* AMPK native open sequence, admission ledger, cgroup v2 headroom, 64 KiB-aligned static slab
 * mapping and single forward-order reader cursor (Sections 4.4, 7.3, 7.4). Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include "ampk_rt_internal.h"
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if !defined(__wasm__) && AMPK_HAS_HEADER(<pthread.h>) && AMPK_HAS_HEADER(<sys/mman.h>)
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
#endif
#if defined(__APPLE__) && TARGET_OS_IPHONE && !TARGET_OS_SIMULATOR
#define AMPK_PHYSICAL_IOS 1
#include <os/proc.h>
extern int ampk_apple_is_ios_on_mac(void); /* strong ref so ld64 extracts ampk_apple.m (Section 7.3) */
static int is_ios_app_on_mac(void) { return ampk_apple_is_ios_on_mac(); }
#else
#define AMPK_PHYSICAL_IOS 0
#define is_ios_app_on_mac() 0
#endif
#ifndef MAP_ANONYMOUS
#define MAP_ANONYMOUS MAP_ANON
#endif
#if !defined(__has_feature)
#define __has_feature(x) 0
#endif
#if defined(__SANITIZE_ADDRESS__) || __has_feature(address_sanitizer)
#define AMPK_BASE_STACK (512ull * 1024ull)
#else
#define AMPK_BASE_STACK AMPK_MIN_WORKER_STACK
#endif
AMPK_NOINLINE int open_err(ampk_err *e, int code, const char *msg) { return ampk_set_err(e, code, msg); }
#define open_fmt(e, m) open_err((e), AMPK_ERR_FORMAT, (m))
#define P(T, f, o, t) (offsetof(T, f) == (o) && _Generic(&((T *)0)->f, t *: 1, default: 0))
#define O(f, o, t) P(ampk_open_opts, f, o, t)
_Static_assert(sizeof(void *) == 8 && sizeof(ampk_budget_info) == 88 && P(ampk_budget_info, total_bytes, 0, uint64_t) &&
    P(ampk_budget_info, cgroup_bytes, 24, uint64_t) && P(ampk_budget_info, margin_bytes, 32, uint64_t) &&
    sizeof(ampk_open_opts) == 64 && O(backend, 12, uint32_t) && O(disable_avail_check, 32, uint32_t) &&
    O(memory_ceiling, 16, uint64_t) && O(margin_bytes, 24, uint64_t) && O(metal_profile_policy, 56, uint32_t) &&
    AMPK_BACKEND_METAL_REQUIRED == 3 && AMPK_METAL_POLICY_STRICT_ONLY == 1 && AMPK_MARGIN_FLOOR == 33554432 &&
    AMPK_BOUNCE_BYTES >= (1u << AMPK_ALIGN_MAX) && sizeof(uint32_t[4]) == 16 && sizeof(uint64_t[4]) == 32,
    "open_native and host_native LP64 ABI");
#undef O
#undef P
static pthread_mutex_t g_ledger_mu = PTHREAD_MUTEX_INITIALIZER;
static uint64_t g_ledger[2 + 3 * 64]; /* reserved, reserved_cg, then the slots of open_native.aln */
static struct { ampk_avail_hook_fn fn; void *ctx; } g_hooks[2]; /* 0=avail, 1=cgroup */
AMPK_NOINLINE void set_hook_locked(int i, ampk_avail_hook_fn fn, void *ctx) { pthread_mutex_lock(&g_ledger_mu); g_hooks[i].fn = fn; g_hooks[i].ctx = ctx; pthread_mutex_unlock(&g_ledger_mu); }
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *c) { set_hook_locked(0, fn, c); }
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *c) { set_hook_locked(1, fn, c); }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { if (!m) return 0u; uint32_t s = m->max_stack_used, ps = ampk_pool_max_stack_used(m->pool); return ps > s ? ps : s; }
void ampk_test_ledger_totals(uint64_t *r, uint64_t *cg) {
    pthread_mutex_lock(&g_ledger_mu);
    if (r) *r = g_ledger[0];
    if (cg) *cg = g_ledger[1];
    pthread_mutex_unlock(&g_ledger_mu);
}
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
#if AMPK_PHYSICAL_IOS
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
AMPK_NOINLINE int validate_open_opts(const ampk_open_opts *o, int flags, ampk_err *e) {
    static const char *const k_msg[5] = {
        "unknown backend option", "unknown backend option", "unknown metal_profile_policy",
        "available-memory check cannot be disabled on physical iOS",
        "disable_avail_check requires a non-zero memory_ceiling"};
    if (!o) return AMPK_OK;
    int64_t rc = ampk_open_e4_validate_opts(o, (int64_t)sizeof(*o), flags, AMPK_PHYSICAL_IOS && !is_ios_app_on_mac());
    return rc ? open_err(e, AMPK_ERR_ARG, k_msg[rc > 0 ? rc : 0]) : AMPK_OK;
}
static int ledger_admit_step4(const ampk_open_opts *opts, const ampk_budget_info *cpu_bi, int try_metal, int req_metal,
                              const ampk_budget_info *metal_bi, int *out_adm, uint32_t *out_mr, int *out_rc, ampk_err *e) {
    static const char *const k_msg[6] = {"insufficient memory", "model budget exceeds host memory ceiling",
        "insufficient host available memory", "insufficient cgroup memory headroom", "admission ledger full",
        "unable to query host available memory"};
    int mtl = try_metal; int64_t fl = 0, r = -1;
    uint64_t avail = 0, cg_head = 0;
    if ((*out_rc = validate_open_opts(opts, 4, e))) return -1;
    pthread_mutex_lock(&g_ledger_mu);
    if (!opts || !opts->disable_avail_check)
        fl = !probe_available_memory(&avail) ? -1 : probe_cgroup_headroom(&cg_head) ? 3 : 1;
    for (; mtl >= req_metal; mtl--) {
        r = ampk_open_admit(g_ledger, (int64_t)sizeof(g_ledger), mtl ? metal_bi : cpu_bi, (int64_t)sizeof(*cpu_bi),
                            opts, opts ? (int64_t)sizeof(*opts) : 0, (int64_t)avail, (int64_t)cg_head, fl);
        if (r >= 0) break;
    }
    pthread_mutex_unlock(&g_ledger_mu);
    if (r < 0) *out_rc = open_err(e, AMPK_ERR_MEMORY, k_msg[-1 - r]);
    else if (mtl) *out_adm = 1;
    else if (try_metal) *out_mr = AMPK_MTL_REJ_BUDGET;
    return (int)r;
}
AMPK_NOINLINE void ledger_slot_op(int slot, uint64_t nb, uint64_t ncg, int mode) { /* 1=resize, 2=release */
    pthread_mutex_lock(&g_ledger_mu);
    (void)ampk_open_ledger_set(g_ledger, (int64_t)sizeof(g_ledger), slot, (int64_t)nb, (int64_t)ncg, mode == 1);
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
AMPK_NOINLINE int fd_size_matches(int fd, uint64_t sz) {
    struct stat st; return !fstat(fd, &st) && (uint64_t)st.st_size == sz;
}
/* The leaf pins META first, gaps below one bounce buffer, all known sections before WEIGHTS,
 * and the final end at EOF. Walk that manifest once, including optional records on either side. */
static int open_sections(ampk_model *m, const ampk_reader *r, uint8_t *r1, int fd, ampk_err *e) {
    static const char *const msg[] = {"short optional section read", "short read of META tail", "short TENSORS read",
        "short WEIGHTS read", "short PLAN read", "short MEMPLAN read", "short TOKENIZER read"};
    uint8_t *bounce = m->r0_bounce, *tail = r1 + m->lay.meta_off + AMPK_META_PREFIX_BYTES;
    uint8_t *dst[] = {bounce, tail, r1 + m->lay.tensors_off, m->slab_base + m->lay.r5_off,
                      r1 + m->lay.plan_off, r1 + m->lay.memplan_off, r1 + m->lay.tok_off};
    uint64_t pos = AMPK_PREFIX_BYTES, end = AMPK_META_OFFSET + m->pi.sec[0].size; size_t n;
    for (uint32_t i = 0; i < m->pi.count; ++i) {
        const ampk_section *s = &m->pi.sec[i]; uint32_t k = s->kind <= AMPK_SEC_TOKENIZER ? s->kind : 0;
        uint64_t gap = i ? s->offset - pos : 0;
        if (k == AMPK_SEC_WEIGHTS) {
            int rc = ampk_validate_loaded_sections(m, r1, end, e);
            if (rc || (rc = ampk_init_roles(m, e))) return rc;
            AMPK_MEMSET(m->r2_static, 0, m->lay.r4_off + m->lay.r4_size - m->lay.r2_off);
        }
        if (gap > AMPK_BOUNCE_BYTES || !ampk_read_exact(r, pos, bounce, gap) || !ampk_open_e4_mem_is_zero(bounce, gap))
            return open_fmt(e, k == AMPK_SEC_WEIGHTS ? "non-zero gap before WEIGHTS" :
                               m->weights_size ? "non-zero trailing gap" : "non-zero structural gap");
        uint64_t start = pos + gap; pos = s->offset + s->size;
        if (k == AMPK_SEC_WEIGHTS && m->weights_mode == AMPK_WEIGHTS_MAP) {
            if (!fd_size_matches(fd, m->pi.file_size)) return open_fmt(e, "file size changed before WEIGHTS mmap");
            void *wm = mmap(NULL, s->size, PROT_READ, MAP_SHARED, fd, (off_t)start);
            if (wm == MAP_FAILED) return open_err(e, AMPK_ERR_MAP, "mmap of WEIGHTS failed");
            m->weights_map_size = s->size; dst[k] = m->weights_map_base = wm;
        } else if (k || fd < 0) {
            for (uint64_t at = start; at < pos; at += n) {
                n = pos - at > AMPK_BOUNCE_BYTES ? AMPK_BOUNCE_BYTES : pos - at;
                if (!ampk_read_exact(r, at, dst[k] + (k ? at - start : 0), n))
                    return open_fmt(e, m->weights_size ? "short trailing optional section" : msg[k]);
            }
        }
        if (k == AMPK_SEC_WEIGHTS) { m->weights_base = dst[k]; m->weights_size = s->size; }
        if (!i && end > AMPK_PREFIX_BYTES && ampk_validate_meta_tail(tail, end - AMPK_PREFIX_BYTES,
            ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e)) return AMPK_ERR_FORMAT;
    }
    if (ampk_read_once(r, pos, bounce, 1, &n) || n) return open_fmt(e, "trailing bytes past file size");
    return fd >= 0 && !fd_size_matches(fd, pos) ? open_fmt(e, "file size changed during open") : AMPK_OK;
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
/* Budget stops at the same validated layout, without CPU selection, admission or slab ownership. */
static int open_core(const ampk_reader *r, int map_fd, const ampk_open_opts *opts, ampk_model **out,
                     ampk_budget_info *budget, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || (!out && !budget))
        return open_err(e, AMPK_ERR_ARG, budget ? "invalid arguments to ampk_budget" :
                                                 "invalid arguments to ampk_open");
    uint32_t wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY, backend = opts ? opts->backend : AMPK_BACKEND_AUTO;
    if (!budget && wmode == AMPK_WEIGHTS_MAP && map_fd < 0)
        return open_err(e, AMPK_ERR_ARG, "AMPK_WEIGHTS_MAP requires a file path or descriptor");
    int rc = validate_open_opts(opts, budget ? 3 : 7, e); if (rc) return rc;
    const ampk_tier *tier = NULL;
    if (!budget) {
        ampk_cpu_features f = ampk_cpu_detect();
        tier = opts && opts->force_tier ? ampk_find_tier(opts->force_tier) : ampk_select_tier(f);
        if (!tier || !ampk_tier_supported(tier, f))
            return open_err(e, AMPK_ERR_UNSUPPORTED, "requested CPU tier not supported on this CPU");
    }
    uint8_t prefix[AMPK_PREFIX_BYTES]; uint64_t size = 0; ampk_diag diag; ampk_prefix_info pi; ampk_layout lay;
    if (r->size(r->ctx, &size) || size < AMPK_PREFIX_BYTES || size >= AMPK_FILE_LIMIT)
        return open_fmt(e, budget ? "invalid package size" : "invalid package file size");
    if (!ampk_read_exact(r, 0, prefix, AMPK_PREFIX_BYTES)) return open_fmt(e, "short prefix read");
    if (ampk_validate_prefix(prefix, size, 0, &pi, &diag)) return open_fmt(e, "prefix validation failed");
    long pm = 0;
#ifdef PTHREAD_STACK_MIN
    pm = (long)PTHREAD_STACK_MIN;
#endif
    uint64_t sz[] = {ampk_meta32(&pi, AMPK_M_MAX_THREADS), opts ? opts->threads : 0};
    if (!ampk_open_e8_prep_sizing(pm > 0 ? pm : 0, AMPK_BASE_STACK, sizeof(ampk_model),
                                  ampk_pool_struct_bytes(2), sz, sizeof(sz)))
        return open_err(e, AMPK_ERR_MEMORY, "invalid host stack or region sizing");
    ampk_budget_info cpu; ampk_metal_qual_entry qe = {0}; uint32_t reason = AMPK_MTL_OK;
    if ((rc = ampk_compute_layout(&pi, opts, sz[1], sz[0], &lay, &cpu, e))) return rc;
    /* Budget observes reader callback changes; open retains its pre-read policy. */
    if (budget && opts) { backend = opts->backend; wmode = opts->weights; }
    ampk_budget_info metal = cpu; int req_metal = backend == AMPK_BACKEND_METAL_REQUIRED, adm = 0;
    int eligible = backend != AMPK_BACKEND_CPU &&
        ampk_metal_prefix_eligible(&pi, wmode, is_ios_app_on_mac(), &cpu, opts, &qe, &metal, &reason);
    if (req_metal && !eligible)
        return open_err(e, AMPK_ERR_UNSUPPORTED, "Metal backend not eligible for this model or device");
    if (budget) { *budget = eligible ? metal : cpu; return AMPK_OK; }
    int slot = ledger_admit_step4(opts, &cpu, eligible, req_metal, &metal, &adm, &reason, &rc, e);
    if (slot < 0) return rc;
    const ampk_budget_info *bi = adm ? &metal : &cpu; uint8_t *slab = map_aligned_slab(lay.slab_size);
    if (!slab) { ledger_slot_op(slot, 0u, 0u, 2); return open_err(e, AMPK_ERR_MEMORY, "failed to map static slab"); }
    ampk_model *m = (void *)slab; uint8_t *r1 = slab + lay.r1_off; /* MAP_ANONYMOUS zeroes R0/R1. */
    m->slab_base = slab; m->slab_size = lay.slab_size; m->ledger_slot = (uint32_t)slot;
    m->eff_ctx = lay.eff_ctx; m->eff_threads = lay.eff_threads; m->weights_mode = wmode;
    m->owned_bytes = bi->owned_bytes; m->budget_b = bi->total_bytes; m->budget_b_cg = bi->cgroup_bytes;
    m->lay = lay; m->pi = pi; m->tier = tier; m->r0_bounce = slab + sz[1];
    m->r2_static = slab + lay.r2_off; m->r3_kv = slab + lay.r3_off; m->r4_scratch = slab + lay.r4_off;
    AMPK_MEMCPY(r1 + lay.meta_off, pi.meta, AMPK_META_PREFIX_BYTES);
    m->pi.meta = m->meta_sec = r1 + lay.meta_off; m->tensors_sec = r1 + lay.tensors_off;
    m->plan_sec = r1 + lay.plan_off; m->memplan_sec = r1 + lay.memplan_off;
    if ((rc = open_sections(m, r, r1, map_fd, e))) goto fail_cleanup;
    if (lay.eff_threads > 1) {
        m->pool = slab + ((sizeof(*m) + 63ull) & ~63ull); m->record_sp = ampk_pool_record_sp;
        m->par_run = ampk_pool_run; m->par_run_dyn = ampk_pool_run_dyn;
        rc = ampk_pool_init(m->pool, lay.eff_threads, sz[0], opts ? opts->disable_thread_pinning : 0,
                            &m->max_stack_used);
        if (rc) { m->pool = NULL; open_err(e, rc, "worker pool init failed"); goto fail_cleanup; }
    }
    if ((rc = open_step9_metal(m, adm, req_metal, reason, &qe, &cpu, &metal, e))) goto fail_cleanup;
    m->state = AMPK_STATE_EMPTY; m->enc_state = AMPK_ENC_NONE; *out = m; return AMPK_OK;
fail_cleanup:
    close_model_internal(m); return rc;
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    return out ? open_core(r, -1, o, NULL, out, e) : open_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_budget");
}
static int open_fd_or_path(int in_fd, const char *path, int is_path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    int vrc = validate_open_opts(o, 1, e); if (vrc != AMPK_OK) return vrc;
    if ((is_path ? !path : in_fd < 0) || !out) return open_err(e, AMPK_ERR_ARG, is_path ? "invalid path or output pointer" : "invalid fd or output pointer");
    int fd = is_path ? open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK) : fcntl(in_fd, F_DUPFD_CLOEXEC, 0);
    if (fd < 0) return open_err(e, is_path ? AMPK_ERR_FORMAT : AMPK_ERR_ARG, is_path ? "unable to open package path" : "failed to duplicate fd");
    struct stat st; if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size < 0) { close(fd); return open_fmt(e, is_path ? "path is not a regular file" : "descriptor is not a regular file"); }
    if (is_path) { int fl = fcntl(fd, F_GETFL, 0); if (fl >= 0 && (fl & O_NONBLOCK)) (void)fcntl(fd, F_SETFL, fl & ~O_NONBLOCK); }
    fd_reader_ctx fc = {fd, (uint64_t)st.st_size}; ampk_reader r = {fd_read_at, NULL, fd_size_fn, &fc};
    int rc = open_core(&r, fd, o, out, NULL, e); close(fd); return rc;
}
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **u, ampk_err *e) {
    return open_core(r, -1, o, u, NULL, e);
}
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
