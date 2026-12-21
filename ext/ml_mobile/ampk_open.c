/* AMPK native open sequence, admission ledger, cgroup v2 headroom, 64 KiB-aligned static slab
 * mapping and single forward-order reader cursor (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.4,
 * 7.3 and 7.4). Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

#if defined(__has_include)
#if __has_include(<pthread.h>) && __has_include(<sys/mman.h>) && !defined(__wasm__)
#define AMPK_POSIX_OPEN 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(__wasm__)
#define AMPK_POSIX_OPEN 1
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
/* Strong reference to ext/ml_mobile/ampk_apple.m so ld64 always extracts it from libampk.a (Section 7.3). */
extern int ampk_apple_is_ios_on_mac(void);
static int is_ios_app_on_mac(void) { return ampk_apple_is_ios_on_mac(); }
#endif
#endif

#ifndef MAP_ANONYMOUS
#define MAP_ANONYMOUS MAP_ANON
#endif

#if defined(__GNUC__) || defined(__clang__)
#define AMPK_ALWAYS_INLINE static inline __attribute__((always_inline))
#define AMPK_NOINLINE static __attribute__((noinline))
#else
#define AMPK_ALWAYS_INLINE static inline
#define AMPK_NOINLINE static
#endif

/* Out-of-line cold error setter shared across ampk_open.c to avoid inline expansion of ampk_set_err. */
AMPK_NOINLINE int open_err(ampk_err *e, int code, const char *msg) {
    return ampk_set_err(e, code, msg);
}

#define AMPK_LEDGER_CAP 64u

typedef struct {
    int used;
    uint64_t b;
    uint64_t b_cg;
} ledger_entry;

typedef struct {
    uint64_t ceil_b;
    uint64_t opt_margin;
    uint64_t reserved;
    uint64_t reserved_cg;
    uint64_t avail;
    uint64_t cg_head;
} open_fit_state;

/* Compile-time ABI pins for freestanding Typed Alien-S leaves in lib/ml_mobile/open_native.aln. */
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "open_native.aln assumes little-endian");
#endif
_Static_assert(sizeof(void *) == 8u && sizeof(open_fit_state) == 48u &&
               offsetof(open_fit_state, ceil_b) == 0u && offsetof(open_fit_state, opt_margin) == 8u &&
               offsetof(open_fit_state, reserved) == 16u && offsetof(open_fit_state, reserved_cg) == 24u &&
               offsetof(open_fit_state, avail) == 32u && offsetof(open_fit_state, cg_head) == 40u &&
               sizeof(ampk_budget_info) == 88u && offsetof(ampk_budget_info, total_bytes) == 0u &&
               offsetof(ampk_budget_info, cgroup_bytes) == 24u && offsetof(ampk_budget_info, margin_bytes) == 32u &&
               AMPK_MARGIN_FLOOR == 33554432ull,
               "open_native.aln LP64 ABI layout pin");

/* Portable Step 4 fit leaf (open_native_fits.o; only member retained by Apple -dead_strip builds). */
AMPK_INTERNAL int64_t ampk_open_ledger_fits(const void *bi, int64_t bi_len, const void *st, int64_t st_len,
                                            int64_t flags);
/* Mountinfo and Linux /proc parser leaves (open_native_proc.o). */
AMPK_INTERNAL int64_t ampk_open_parse_cg2_mount(const char *line, int64_t llen, char *mnt, int64_t mcap,
                                                char *root, int64_t rcap);
#if defined(__linux__)
AMPK_INTERNAL int64_t ampk_open_parse_meminfo(const char *src, int64_t slen, uint64_t *out, int64_t olen);
AMPK_INTERNAL int64_t ampk_open_find_cg0(const char *cg, int64_t cglen);
AMPK_INTERNAL int64_t ampk_open_build_cg_dir(const char *rel, int64_t rlen, char *dir, int64_t dcap,
                                             const char *mr, int64_t mrlen);
#endif

static pthread_mutex_t g_ledger_mu = PTHREAD_MUTEX_INITIALIZER;
static ledger_entry g_ledger[AMPK_LEDGER_CAP];
static uint64_t g_reserved = 0u, g_reserved_cg = 0u;
static ampk_avail_hook_fn g_avail_hook = NULL;
static void *g_avail_ctx = NULL;
static ampk_avail_hook_fn g_cg_hook = NULL;
static void *g_cg_ctx = NULL;

AMPK_ALWAYS_INLINE void set_hook_locked(ampk_avail_hook_fn *dst_fn, void **dst_ctx, ampk_avail_hook_fn fn, void *ctx) {
    pthread_mutex_lock(&g_ledger_mu);
    *dst_fn = fn;
    *dst_ctx = ctx;
    pthread_mutex_unlock(&g_ledger_mu);
}

void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx) { set_hook_locked(&g_avail_hook, &g_avail_ctx, fn, ctx); }

void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx) { set_hook_locked(&g_cg_hook, &g_cg_ctx, fn, ctx); }

uint32_t ampk_test_model_stack_bytes(const ampk_model *m) {
    if (!m) return 0u;
    uint32_t s = m->max_stack_used;
    uint32_t ps = ampk_pool_max_stack_used(m->pool);
    return ps > s ? ps : s;
}

void ampk_test_ledger_totals(uint64_t *out_reserved, uint64_t *out_reserved_cg) {
    pthread_mutex_lock(&g_ledger_mu);
    if (out_reserved) *out_reserved = g_reserved;
    if (out_reserved_cg) *out_reserved_cg = g_reserved_cg;
    pthread_mutex_unlock(&g_ledger_mu);
}

/* Worker stack size per Section 7.3 step 3 & 8: max(64 KiB, PTHREAD_STACK_MIN), larger in sanitizer
 * builds, aligned up to 64 KiB (covering 4 KiB, 16 KiB and 64 KiB page kernels). */
static uint64_t host_worker_stack_bytes(void) {
    uint64_t s = AMPK_MIN_WORKER_STACK;
#if defined(__SANITIZE_ADDRESS__)
    s = 512ull * 1024ull;
#elif defined(__has_feature)
#if __has_feature(address_sanitizer)
    s = 512ull * 1024ull;
#endif
#endif
#ifdef PTHREAD_STACK_MIN
    if ((uint64_t)PTHREAD_STACK_MIN > s) s = (uint64_t)PTHREAD_STACK_MIN;
#endif
    return (s + 65535u) & ~(uint64_t)65535u;
}

/* Parse a single /proc/self/mountinfo line via freestanding Typed Alien-S open_native.aln. */
AMPK_ALWAYS_INLINE int parse_cgroup2_mount_line(const char *line, size_t llen,
                                    char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    return (int)ampk_open_parse_cg2_mount(line, (int64_t)llen,
                                          mnt_out, (int64_t)(mnt_cap > 65536u ? 65536u : mnt_cap),
                                          root_out, (int64_t)(root_cap > 65536u ? 65536u : root_cap));
}

/* Stream a mountinfo file descriptor line-by-line (unbounded file size, preserving lines across 4 KiB
 * read() boundaries) to locate the cgroup2 mount point and mount root (fields 4 and 5). */
AMPK_INTERNAL int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    if (fd < 0 || !mnt_out || mnt_cap == 0u || !root_out || root_cap == 0u) return 0;
    char rbuf[4096], line[4096];
    size_t llen = 0u;
    int overflow = 0;
    for (;;) {
        ssize_t n = read(fd, rbuf, sizeof(rbuf));
        if (n < 0) { if (errno == EINTR) continue; return 0; }
        for (ssize_t i = 0; i <= n; i++) {
            if (i < n && rbuf[i] != '\n') {
                if (llen + 1u < sizeof(line)) line[llen++] = rbuf[i];
                else overflow = 1;
                continue;
            }
            if (i < n || n == 0) {
                if (!overflow && llen > 0u) {
                    line[llen] = '\0';
                    if (parse_cgroup2_mount_line(line, llen, mnt_out, mnt_cap, root_out, root_cap)) return 1;
                }
                llen = 0u;
                overflow = 0;
            }
        }
        if (n == 0) return 0;
    }
}

#if defined(__linux__)
/* Read a small text file from /proc or /sys into buf (NUL-terminated); returns bytes read or -1. */
static ssize_t read_small_sysfile(const char *path, char *buf, size_t cap) {
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return -1;
    size_t got = 0u;
    while (got + 1u < cap) {
        ssize_t n = read(fd, buf + got, cap - 1u - got);
        if (n < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return -1;
        }
        if (n == 0) break;
        got += (size_t)n;
    }
    close(fd);
    buf[got] = '\0';
    return (ssize_t)got;
}

/* Stream /proc/self/mountinfo line-by-line (unbounded file size) to locate the cgroup2 mount point
 * and mount root (fields 4 and 5). Returns 1 if found, 0 if no cgroup2 mount entry was found. */
static int find_cgroup2_mount(char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    int fd = open("/proc/self/mountinfo", O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0;
    int found = ampk_test_find_cgroup2_mount_fd(fd, mnt_out, mnt_cap, root_out, root_cap);
    close(fd);
    return found;
}
/* Read and parse an unsigned 64-bit decimal cgroup sysfile at path[0..cur_len)+sfx. */
AMPK_ALWAYS_INLINE int read_cg_u64(char *path, size_t cur_len, const char *sfx, size_t sfx_len, uint64_t *out) {
    char fbuf[128];
    AMPK_MEMCPY(path + cur_len, sfx, sfx_len);
    ssize_t n = read_small_sysfile(path, fbuf, sizeof(fbuf));
    return n > 0 && ampk_open_parse_u64(fbuf, (int64_t)n, 0, 0, out, 8);
}
#endif

/* Invoke a test memory hook when installed; returns 1 if valid, 0 otherwise. */
AMPK_ALWAYS_INLINE int invoke_mem_hook(ampk_avail_hook_fn fn, void *ctx, uint64_t *out_bytes) {
    int valid = 0;
    uint64_t v = fn(ctx, &valid);
    if (!valid) return 0;
    *out_bytes = v;
    return 1;
}

/* Host available memory (Section 7.3 step 4): os_proc_available_memory on physical iOS (unless
 * running as an iOS app on Apple Silicon Mac), MemAvailable on Linux, free+inactive on macOS / Sim. */
static int probe_available_memory(uint64_t *out_bytes) {
    if (g_avail_hook) return invoke_mem_hook(g_avail_hook, g_avail_ctx, out_bytes);
#if defined(__linux__)
    char buf[4096];
    ssize_t n = read_small_sysfile("/proc/meminfo", buf, sizeof(buf));
    if (n <= 0) return 0;
    return (int)ampk_open_parse_meminfo(buf, (int64_t)n, out_bytes, 8);
#elif defined(__APPLE__)
#if defined(AMPK_PHYSICAL_IOS)
    if (!is_ios_app_on_mac()) {
        *out_bytes = (uint64_t)os_proc_available_memory();
        return 1;
    }
#endif
    vm_size_t page_sz = 0;
    host_page_size(mach_host_self(), &page_sz);
    vm_statistics64_data_t st;
    mach_msg_type_number_t cnt = HOST_VM_INFO64_COUNT;
    if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&st, &cnt) != KERN_SUCCESS) return 0;
    *out_bytes = ((uint64_t)st.free_count + (uint64_t)st.inactive_count) * (uint64_t)page_sz;
    return 1;
#else
    (void)out_bytes;
    return 0;
#endif
}

/* Linux cgroup v2 headroom: minimum over cgroup and all ancestors of clamp0(memory.max - memory.current).
 * Checks /proc/self/cgroup for "0::" first so cgroup v1 hosts skip /proc/self/mountinfo completely;
 * fails conservatively (0 headroom) on path truncation so a leaf limit is never silently skipped. */
static int probe_cgroup_headroom(uint64_t *out_bytes) {
    if (g_cg_hook) return invoke_mem_hook(g_cg_hook, g_cg_ctx, out_bytes);
#if defined(__linux__)
    char cg[4096];
    ssize_t cg_n = read_small_sysfile("/proc/self/cgroup", cg, sizeof(cg));
    if (cg_n <= 0) return 0;
    if ((size_t)cg_n + 1u >= sizeof(cg)) { *out_bytes = 0u; return 1; }
    int64_t rp = ampk_open_find_cg0(cg, (int64_t)cg_n);
    if (rp < 0) return 0;
    char dir[4096], mroot[4096];
    if (!find_cgroup2_mount(dir, sizeof(dir), mroot, sizeof(mroot))) return 0;
    size_t dlen = 0u;
    while (dir[dlen]) dlen++;
    int64_t cl = ampk_open_build_cg_dir(cg + rp, (int64_t)cg_n - rp, dir, (int64_t)sizeof(dir),
                                        mroot, (int64_t)sizeof(mroot));
    if (cl == -2) { *out_bytes = 0u; return 1; }
    if (cl < 0) return 0;
    size_t cur_len = (size_t)cl;

    int found = 0;
    uint64_t best = UINT64_MAX;
    for (;;) {
        uint64_t mmax = 0u, mcur = 0u;
        /* ampk_open_build_cg_dir guarantees cur_len + 32 < sizeof(dir), so suffix writes stay in-place O(1). */
        if (read_cg_u64(dir, cur_len, "/memory.max", 12u, &mmax) &&
            read_cg_u64(dir, cur_len, "/memory.current", 16u, &mcur)) {
            uint64_t head = (mmax > mcur) ? (mmax - mcur) : 0u;
            if (!found || head < best) best = head;
            found = 1;
        }
        if (cur_len <= dlen) break;
        while (cur_len > dlen && dir[cur_len - 1u] != '/') cur_len--;
        if (cur_len > dlen) cur_len--;
    }
    if (found) *out_bytes = best;
    return found;
#else
    (void)out_bytes;
    return 0;
#endif
}

static int host_is_ios_on_mac(void) {
#if defined(AMPK_PHYSICAL_IOS)
    return is_ios_app_on_mac();
#else
    return 0;
#endif
}

/* Evaluate Section 7.3 step 4 fit predicate via freestanding Typed Alien-S open_native_fits.o. */
static int ledger_fits_unlocked(const open_fit_state *st, const ampk_budget_info *bi, int64_t fl,
                                const char **out_msg) {
    int32_t rc = (int32_t)ampk_open_ledger_fits(bi, (int64_t)sizeof(*bi), st, (int64_t)sizeof(*st), fl);
    if (rc == 0) return 1;
    if (out_msg) {
        if (rc == 1) *out_msg = "model budget exceeds host memory ceiling";
        else if (rc == 2) *out_msg = "insufficient host available memory";
        else *out_msg = "insufficient cgroup memory headroom";
    }
    return 0;
}

/* Validate open/budget options: flags bit 0=policy, bit 1=backend, bit 2=disable_avail_check rules. */
AMPK_ALWAYS_INLINE int validate_open_opts(const ampk_open_opts *o, int flags, ampk_err *e) {
    if (!o) return AMPK_OK;
    if ((flags & 2) && o->backend > AMPK_BACKEND_METAL_REQUIRED) {
        return open_err(e, AMPK_ERR_ARG, "unknown backend option");
    }
    if ((flags & 1) && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return open_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    if ((flags & 4) && o->disable_avail_check) {
#if defined(AMPK_PHYSICAL_IOS)
        if (!is_ios_app_on_mac()) {
            return open_err(e, AMPK_ERR_ARG, "available-memory check cannot be disabled on physical iOS");
        }
#endif
        if (o->memory_ceiling == 0u) {
            return open_err(e, AMPK_ERR_ARG, "disable_avail_check requires a non-zero memory_ceiling");
        }
    }
    return AMPK_OK;
}

/* Section 7.3 step 4 admission under process-wide ledger lock with Metal-first / CPU-fallback
 * candidate selection. Returns slot index [0..63] on success or -1 with *out_rc set. */
static int ledger_admit_step4(const ampk_open_opts *opts, const ampk_budget_info *cpu_bi, int try_metal,
                              int req_metal, const ampk_budget_info *metal_bi, int *out_admitted_metal,
                              uint32_t *out_mtl_reason, int *out_rc, ampk_err *e) {
    int check_avail = !(opts && opts->disable_avail_check);
    *out_admitted_metal = 0;
    int vrc = validate_open_opts(opts, 4, e);
    if (vrc != AMPK_OK) { *out_rc = vrc; return -1; }
    pthread_mutex_lock(&g_ledger_mu);
    uint64_t avail = 0u, cg_head = 0u;
    int has_cg = 0;
    if (check_avail) {
        if (!probe_available_memory(&avail)) {
            pthread_mutex_unlock(&g_ledger_mu);
            *out_rc = open_err(e, AMPK_ERR_MEMORY, "unable to query host available memory");
            return -1;
        }
        has_cg = probe_cgroup_headroom(&cg_head);
    }
    open_fit_state st = {opts ? opts->memory_ceiling : 0u, opts ? opts->margin_bytes : 0u,
                         g_reserved, g_reserved_cg, avail, cg_head};
    int64_t fl = (check_avail ? 1 : 0) | (has_cg ? 2 : 0);
    const char *fail_msg = "insufficient memory";
    const ampk_budget_info *chosen = NULL;
    if (try_metal && ledger_fits_unlocked(&st, metal_bi, fl, &fail_msg)) {
        chosen = metal_bi;
        *out_admitted_metal = 1;
    } else if (!req_metal && ledger_fits_unlocked(&st, cpu_bi, fl, &fail_msg)) {
        chosen = cpu_bi;
        if (try_metal && out_mtl_reason) *out_mtl_reason = AMPK_MTL_REJ_BUDGET;
    }
    if (!chosen) {
        pthread_mutex_unlock(&g_ledger_mu);
        *out_rc = open_err(e, AMPK_ERR_MEMORY, fail_msg);
        return -1;
    }
    int slot = -1;
    for (uint32_t i = 0; i < AMPK_LEDGER_CAP; i++) {
        if (!g_ledger[i].used) {
            g_ledger[i].used = 1;
            g_ledger[i].b = chosen->total_bytes;
            g_ledger[i].b_cg = chosen->cgroup_bytes;
            g_reserved += chosen->total_bytes;
            g_reserved_cg += chosen->cgroup_bytes;
            slot = (int)i;
            break;
        }
    }
    pthread_mutex_unlock(&g_ledger_mu);
    if (slot < 0) *out_rc = open_err(e, AMPK_ERR_MEMORY, "admission ledger full");
    else *out_rc = AMPK_OK;
    return slot;
}

static void ledger_update_slot(int slot, uint64_t new_b, uint64_t new_b_cg) {
    if (slot < 0 || (uint32_t)slot >= AMPK_LEDGER_CAP) return;
    pthread_mutex_lock(&g_ledger_mu);
    if (g_ledger[slot].used) {
        g_reserved = (g_reserved - g_ledger[slot].b) + new_b;
        g_reserved_cg = (g_reserved_cg - g_ledger[slot].b_cg) + new_b_cg;
        g_ledger[slot].b = new_b;
        g_ledger[slot].b_cg = new_b_cg;
    }
    pthread_mutex_unlock(&g_ledger_mu);
}

static void ledger_release(int slot) {
    if (slot < 0 || (uint32_t)slot >= AMPK_LEDGER_CAP) return;
    pthread_mutex_lock(&g_ledger_mu);
    if (g_ledger[slot].used) {
        g_reserved -= g_ledger[slot].b;
        g_reserved_cg -= g_ledger[slot].b_cg;
        g_ledger[slot].used = 0;
        g_ledger[slot].b = 0u;
        g_ledger[slot].b_cg = 0u;
    }
    pthread_mutex_unlock(&g_ledger_mu);
}

/* Map a single anonymous slab aligned to 64 KiB (Section 7.3 step 5). */
static uint8_t *map_aligned_slab(uint64_t slab_size) {
    uint64_t req = slab_size + 65536u;
    void *raw = mmap(NULL, (size_t)req, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (raw == MAP_FAILED) return NULL;
    uintptr_t p = (uintptr_t)raw;
    uintptr_t aligned = (p + 65535u) & ~(uintptr_t)65535u;
    size_t lead = (size_t)(aligned - p);
    size_t trail = (size_t)((p + req) - (aligned + slab_size));
    if (lead > 0u) munmap(raw, lead);
    if (trail > 0u) munmap((void *)(aligned + slab_size), trail);
    return (uint8_t *)aligned;
}

/* FD-backed ampk_reader adapter (uses pread exclusively on one fd). */
typedef struct {
    int fd;
    uint64_t size;
} fd_reader_ctx;

static int fd_read_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n) {
    fd_reader_ctx *fc = (fd_reader_ctx *)ctx;
    for (;;) {
        ssize_t r = pread(fc->fd, dst, n, (off_t)off);
        if (r < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        *out_n = (size_t)r;
        return 0;
    }
}

static int fd_size_fn(void *ctx, uint64_t *out_size) {
    *out_size = ((fd_reader_ctx *)ctx)->size;
    return 0;
}

/* Forward-order streaming cursor over an ampk_reader (supports seekable and sequential streams). */
typedef struct {
    const ampk_reader *r;
    uint64_t pos;
    uint8_t *bounce;
} stream_cursor;

static int cursor_read(stream_cursor *c, uint8_t *dst, uint64_t n) {
    uint64_t done = 0u;
    while (done < n) {
        size_t chunk = (n - done > AMPK_BOUNCE_BYTES) ? AMPK_BOUNCE_BYTES : (size_t)(n - done);
        size_t got = 0u;
        int rc = c->r->read_at ? c->r->read_at(c->r->ctx, c->pos, dst + done, chunk, &got)
                               : c->r->read_seq(c->r->ctx, dst + done, chunk, &got);
        if (rc != 0 || got == 0u || got > chunk) return 0;
        c->pos += got;
        done += got;
    }
    return 1;
}

/* Advance cursor over n bytes: mode 0=seek if random-access else discard, 1=read-discard, 2=verify zero. */
static int cursor_skip(stream_cursor *c, uint64_t n, int mode) {
    if (mode == 0 && c->r->read_at) { c->pos += n; return 1; }
    for (uint64_t rem = n; rem > 0u;) {
        size_t chunk = (rem > AMPK_BOUNCE_BYTES) ? AMPK_BOUNCE_BYTES : (size_t)rem;
        if (!cursor_read(c, c->bounce, chunk)) return 0;
        if (mode == 2) for (size_t i = 0; i < chunk; i++) if (c->bounce[i] != 0u) return 0;
        rem -= chunk;
    }
    return 1;
}

/* Advance cursor over zero-padded gap up to target offset, setting AMPK_ERR_FORMAT on mismatch. */
AMPK_ALWAYS_INLINE int cursor_skip_zero_to(stream_cursor *c, uint64_t target, const char *msg, ampk_err *e) {
    if (target < c->pos || !cursor_skip(c, target - c->pos, 2)) return open_err(e, AMPK_ERR_FORMAT, msg);
    return AMPK_OK;
}
/* Compute exact Region 0 struct bytes (model struct + optional pool struct). */
static uint64_t r0_bytes_for(const ampk_prefix_info *pi, const ampk_open_opts *opts) {
    uint32_t max_t = ampk_meta32(pi, AMPK_M_MAX_THREADS);
    uint32_t req_t = (opts && opts->threads > 0u) ? opts->threads : max_t;
    uint32_t eff_t = (req_t < 1u) ? 1u : (req_t > max_t ? max_t : req_t);
    uint64_t m_sz = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    return m_sz + (uint64_t)ampk_pool_struct_bytes(eff_t);
}

typedef struct {
    uint64_t fsize, r0_struct, stack_b;
    ampk_prefix_info pi;
    ampk_layout lay;
    ampk_budget_info cpu_bi, metal_bi;
    ampk_metal_qual_entry qe;
    uint32_t mtl_reason;
    int try_metal;
} open_prep;

/* Shared Steps 2..3 prefix read, validation, layout computation, and Metal eligibility probe.
 * When is_budget != 0 (ampk_budget), reads o->backend and o->weights after reader callbacks run;
 * when is_budget == 0 (open_core), uses the caller's pre-callback snapshot. */
static int open_prepare_prefix(stream_cursor *cur, const ampk_open_opts *o, uint32_t backend, uint32_t wmode,
                               int is_budget, uint8_t *prefix, open_prep *p, ampk_err *e) {
    p->fsize = 0u;
    if (cur->r->size(cur->r->ctx, &p->fsize) != 0 || p->fsize < AMPK_PREFIX_BYTES || p->fsize >= AMPK_FILE_LIMIT) {
        return open_err(e, AMPK_ERR_FORMAT, is_budget ? "invalid package size" : "invalid package file size");
    }
    if (!cursor_read(cur, prefix, AMPK_PREFIX_BYTES)) return open_err(e, AMPK_ERR_FORMAT, "short prefix read");
    ampk_diag diag;
    if (ampk_validate_prefix(prefix, p->fsize, 0, &p->pi, &diag) != AMPK_OK) {
        return open_err(e, AMPK_ERR_FORMAT, "prefix validation failed");
    }
    p->stack_b = host_worker_stack_bytes();
    p->r0_struct = r0_bytes_for(&p->pi, o);
    int rc = ampk_compute_layout(&p->pi, o, p->r0_struct, p->stack_b, &p->lay, &p->cpu_bi, e);
    if (rc != AMPK_OK) return rc;
    if (is_budget) {
        backend = o ? o->backend : AMPK_BACKEND_AUTO;
        wmode = o ? o->weights : AMPK_WEIGHTS_COPY;
    }
    p->try_metal = 0;
    p->mtl_reason = AMPK_MTL_OK;
    AMPK_MEMSET(&p->qe, 0, sizeof(p->qe));
    p->metal_bi = p->cpu_bi;
    if (backend != AMPK_BACKEND_CPU) {
        p->try_metal = ampk_metal_prefix_eligible(&p->pi, wmode, host_is_ios_on_mac(), &p->cpu_bi, o,
                                                  &p->qe, &p->metal_bi, &p->mtl_reason);
        if (!p->try_metal && backend == AMPK_BACKEND_METAL_REQUIRED) {
            return open_err(e, AMPK_ERR_UNSUPPORTED, "Metal backend not eligible for this model or device");
        }
    }
    return AMPK_OK;
}

int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) {
        return open_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_budget");
    }
    int vrc = validate_open_opts(o, 3, e);
    if (vrc != AMPK_OK) return vrc;
    uint8_t prefix[AMPK_PREFIX_BYTES];
    stream_cursor cur = {r, 0u, NULL};
    open_prep p;
    int rc = open_prepare_prefix(&cur, o, 0u, 0u, 1, prefix, &p, e);
    if (rc != AMPK_OK) return rc;
    *out = p.try_metal ? p.metal_bi : p.cpu_bi;
    return AMPK_OK;
}

/* Step 6: read META tail and structural sections into Region 1, validate META tail/TENSORS/PLAN/MEMPLAN/TOKENIZER,
 * initialize roles, and zero-fill Regions 2..4 after validation succeeds. */
static int open_validate_structure(ampk_model *m, stream_cursor *cur, uint8_t *r1, int verify_skip, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS];
    if (w_slot < 0) return open_err(e, AMPK_ERR_FORMAT, "missing WEIGHTS section");
    uint8_t *meta_dst = (uint8_t *)m->meta_sec;
    uint8_t *ten_dst = (uint8_t *)m->tensors_sec;
    uint8_t *plan_dst = (uint8_t *)m->plan_sec;
    uint8_t *mp_dst = (uint8_t *)m->memplan_sec;
    uint8_t *tok_dst = r1 + m->lay.tok_off;
    uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size;
    if (meta_end > AMPK_PREFIX_BYTES) {
        uint64_t tail_len = meta_end - AMPK_PREFIX_BYTES;
        if (!cursor_read(cur, meta_dst + AMPK_META_PREFIX_BYTES, tail_len)) {
            return open_err(e, AMPK_ERR_FORMAT, "short read of META tail");
        }
        int trc = ampk_validate_meta_tail(meta_dst + AMPK_META_PREFIX_BYTES, tail_len,
                                          ampk_meta32(&m->pi, AMPK_M_VOCAB),
                                          ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e);
        if (trc != AMPK_OK) return trc;
    }
    for (int s = 1; s < w_slot; s++) {
        uint64_t soff = m->pi.sec[s].offset, ssz = m->pi.sec[s].size;
        uint32_t skind = m->pi.sec[s].kind;
        int zrc = cursor_skip_zero_to(cur, soff, "non-zero structural gap", e);
        if (zrc != AMPK_OK) return zrc;
        uint8_t *dst = NULL;
        const char *short_msg = NULL;
        if (skind == AMPK_SEC_TENSORS) { dst = ten_dst; short_msg = "short TENSORS read"; }
        else if (skind == AMPK_SEC_PLAN) { dst = plan_dst; short_msg = "short PLAN read"; }
        else if (skind == AMPK_SEC_MEMPLAN) { dst = mp_dst; short_msg = "short MEMPLAN read"; }
        else if (skind == AMPK_SEC_TOKENIZER) { dst = tok_dst; short_msg = "short TOKENIZER read"; }
        if (dst) {
            if (!cursor_read(cur, dst, ssz)) return open_err(e, AMPK_ERR_FORMAT, short_msg);
        } else if (!cursor_skip(cur, ssz, verify_skip ? 1 : 0)) {
            return open_err(e, AMPK_ERR_FORMAT, "short optional section read");
        }
    }
    ampk_diag diag;
    uint64_t ten_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    uint64_t plan_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint64_t mp_sz = m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    if (ampk_validate_tensors(ten_dst, ten_sz, &m->pi, &diag) != AMPK_OK) {
        return open_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    }
    if (ampk_validate_plan_full(plan_dst, plan_sz, mp_dst, mp_sz, ten_dst, ten_sz, &m->pi,
                                r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK) {
        return open_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
    }
    if (m->pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        uint64_t tok_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TOKENIZER]].size;
        int rc = ampk_validate_tokenizer(&m->pi, tok_dst, tok_sz, r1 + m->lay.rank_bmp_off,
                                         m->lay.rank_bmp_size, r1 + m->lay.trie_off,
                                         m->lay.trie_size, &m->tok, e);
        if (rc != AMPK_OK) return rc;
        ampk_tok_build_vocab_idx(&m->tok, r1 + m->lay.vocab_idx_off, m->lay.vocab_idx_size);
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) {
        uint64_t tail_len = (meta_end > AMPK_PREFIX_BYTES) ? (meta_end - AMPK_PREFIX_BYTES) : 0u;
        int wrc = ampk_whisper_parse_meta(m, meta_dst + AMPK_META_PREFIX_BYTES, tail_len, e);
        if (wrc != AMPK_OK) return wrc;
    }
    int rc = ampk_init_roles(m, e);
    if (rc != AMPK_OK) return rc;
    if (m->lay.r2_size > 0u) AMPK_MEMSET(m->r2_static, 0, (size_t)m->lay.r2_size);
    if (m->lay.r3_size > 0u) AMPK_MEMSET(m->r3_kv, 0, (size_t)m->lay.r3_size);
    if (m->lay.r4_size > 0u) AMPK_MEMSET(m->r4_scratch, 0, (size_t)m->lay.r4_size);
    return AMPK_OK;
}

/* Verify descriptor fd still reports exact byte size fsize (detects concurrent truncation/growth). */
AMPK_ALWAYS_INLINE int fd_size_matches(int fd, uint64_t fsize) {
    struct stat st;
    return fstat(fd, &st) == 0 && (uint64_t)st.st_size == fsize;
}

/* Step 7: load or map WEIGHTS, verify trailing zero gaps and optional sections, and confirm exact EOF. */
static int open_load_weights_and_eof(ampk_model *m, stream_cursor *cur, int map_fd, uint64_t fsize, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS];
    uint64_t w_off = m->pi.sec[w_slot].offset;
    uint64_t w_size = m->pi.sec[w_slot].size;
    int zrc = cursor_skip_zero_to(cur, w_off, "non-zero gap before WEIGHTS", e);
    if (zrc != AMPK_OK) return zrc;
    if (m->weights_mode == AMPK_WEIGHTS_COPY) {
        uint8_t *w_dst = m->slab_base + m->lay.r5_off;
        if (!cursor_read(cur, w_dst, w_size)) return open_err(e, AMPK_ERR_FORMAT, "short WEIGHTS read");
        m->weights_base = w_dst;
        m->weights_size = w_size;
    } else {
        if (!fd_size_matches(map_fd, fsize)) {
            return open_err(e, AMPK_ERR_FORMAT, "file size changed before WEIGHTS mmap");
        }
        void *wmap = mmap(NULL, (size_t)w_size, PROT_READ, MAP_SHARED, map_fd, (off_t)w_off);
        if (wmap == MAP_FAILED) return open_err(e, AMPK_ERR_MAP, "mmap of WEIGHTS failed");
        m->weights_map_base = wmap;
        m->weights_map_size = w_size;
        m->weights_base = (const uint8_t *)wmap;
        m->weights_size = w_size;
        cur->pos = w_off + w_size;
    }
    for (uint32_t s = (uint32_t)w_slot + 1u; s < m->pi.count; s++) {
        uint64_t soff = m->pi.sec[s].offset;
        uint64_t ssz = m->pi.sec[s].size;
        zrc = cursor_skip_zero_to(cur, soff, "non-zero trailing gap", e);
        if (zrc != AMPK_OK) return zrc;
        if (!cursor_skip(cur, ssz, map_fd < 0 ? 1 : 0)) {
            return open_err(e, AMPK_ERR_FORMAT, "short trailing optional section");
        }
    }
    zrc = cursor_skip_zero_to(cur, fsize, "non-zero end gap", e);
    if (zrc != AMPK_OK) return zrc;
    uint8_t extra_b = 0u;
    size_t extra_n = 0u;
    int eof_rc = cur->r->read_at ? cur->r->read_at(cur->r->ctx, fsize, &extra_b, 1u, &extra_n)
                                 : cur->r->read_seq(cur->r->ctx, &extra_b, 1u, &extra_n);
    if (eof_rc != 0 || extra_n != 0u) return open_err(e, AMPK_ERR_FORMAT, "trailing bytes past file size");
    if (map_fd >= 0 && !fd_size_matches(map_fd, fsize)) {
        return open_err(e, AMPK_ERR_FORMAT, "file size changed during open");
    }
    return AMPK_OK;
}

/* Step 9: initialize Metal when Step 4 admitted Metal, handling pre- and post-creation fallback
 * ledger rules per Section 7.3 step 9 and step 10. */
static int open_step9_metal(ampk_model *m, int admitted_metal, int req_metal, uint32_t step4_reason,
                            const ampk_metal_qual_entry *qe, const ampk_budget_info *cpu_bi,
                            const ampk_budget_info *metal_bi, ampk_err *e) {
    if (!admitted_metal) {
        ampk_metal_fill_stats(&m->metal_stats, 0u, step4_reason, 0u, 0u, qe);
        return AMPK_OK;
    }
    int obj_created = 0;
    ampk_err me = {0, NULL};
    int mrc = ampk_metal_init(m, qe, &obj_created, &me);
    if (mrc == AMPK_OK) {
        m->metal_active = 1u;
        m->metal_obj_created = 1u;
        m->metal_exec_step = ampk_metal_exec_step;
        m->metal_sample_argmax = ampk_metal_sample_argmax;
        return AMPK_OK;
    }
    if (req_metal) {
        return open_err(e, mrc, me.message ? me.message : "Metal initialization failed");
    }
    m->metal_active = 0u;
    m->metal_obj_created = obj_created ? 1u : 0u;
    m->metal_stats.active = 0u;
    m->metal_stats.profile = AMPK_MTL_PROF_NONE;
    m->metal_stats.object_created = obj_created ? 1u : 0u;
    if (!obj_created) {
        ledger_update_slot((int)m->ledger_slot, cpu_bi->total_bytes, cpu_bi->cgroup_bytes);
        m->budget_b = cpu_bi->total_bytes;
        m->budget_b_cg = cpu_bi->cgroup_bytes;
        m->metal_stats.residual_bytes = 0u;
    } else {
        m->metal_stats.residual_bytes = (metal_bi->total_bytes > cpu_bi->total_bytes)
                                            ? (metal_bi->total_bytes - cpu_bi->total_bytes)
                                            : 0u;
    }
    return AMPK_OK;
}

/* Private teardown used by both open_core rollback (0 PLT calls to ampk_close) and ampk_close. */
static void close_model_internal(ampk_model *m) {
    int slot = (int)m->ledger_slot;
    uint8_t *slab = m->slab_base;
    uint64_t slab_sz = m->slab_size;
    void *wmap = m->weights_map_base;
    uint64_t wmap_sz = m->weights_map_size;
    ampk_metal_close(m);
    if (m->pool) ampk_pool_destroy(m->pool);
    if (wmap) munmap(wmap, (size_t)wmap_sz);
    if (slab && slab_sz > 0u) munmap(slab, (size_t)slab_sz);
    ledger_release(slot);
}

/* Core open implementation shared by path, fd and reader entry points (Section 7.3 steps 2..10). */
static int open_core(const ampk_reader *r, int map_fd, const ampk_open_opts *opts, ampk_model **out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) {
        return open_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_open");
    }
    uint32_t wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY;
    if (wmode == AMPK_WEIGHTS_MAP && map_fd < 0) {
        return open_err(e, AMPK_ERR_ARG, "AMPK_WEIGHTS_MAP requires a file path or descriptor");
    }
    int vrc = validate_open_opts(opts, 7, e);
    if (vrc != AMPK_OK) return vrc;
    uint32_t backend = opts ? opts->backend : AMPK_BACKEND_AUTO;
    ampk_cpu_features feats = ampk_cpu_detect();
    const ampk_tier *tier = (opts && opts->force_tier) ? ampk_find_tier(opts->force_tier) : ampk_select_tier(feats);
    if (!tier || !ampk_tier_supported(tier, feats)) {
        return open_err(e, AMPK_ERR_UNSUPPORTED, "requested CPU tier not supported on this CPU");
    }

    uint8_t prefix[AMPK_PREFIX_BYTES];
    stream_cursor cur = {r, 0u, NULL};
    open_prep p;
    int rc = open_prepare_prefix(&cur, opts, backend, wmode, 0, prefix, &p, e);
    if (rc != AMPK_OK) return rc;

    int req_metal = (backend == AMPK_BACKEND_METAL_REQUIRED);
    int admitted_metal = 0, admit_rc = AMPK_OK;
    int slot = ledger_admit_step4(opts, &p.cpu_bi, p.try_metal, req_metal, &p.metal_bi,
                                  &admitted_metal, &p.mtl_reason, &admit_rc, e);
    if (slot < 0) return admit_rc;
    const ampk_budget_info *bi = admitted_metal ? &p.metal_bi : &p.cpu_bi;

    uint8_t *slab = map_aligned_slab(p.lay.slab_size);
    if (!slab) {
        ledger_release(slot);
        return open_err(e, AMPK_ERR_MEMORY, "failed to map static slab");
    }
    AMPK_MEMSET(slab, 0, (size_t)(p.lay.r0_size + p.lay.r1_size));
    ampk_model *m = (ampk_model *)(void *)slab;
    uint64_t m_sz = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    uint8_t *r1 = slab + p.lay.r1_off;
    m->slab_base = slab;
    m->slab_size = p.lay.slab_size;
    m->ledger_slot = (uint32_t)slot;
    m->eff_ctx = p.lay.eff_ctx;
    m->eff_threads = p.lay.eff_threads;
    m->weights_mode = wmode;
    m->owned_bytes = bi->owned_bytes;
    m->budget_b = bi->total_bytes;
    m->budget_b_cg = bi->cgroup_bytes;
    m->lay = p.lay;
    m->pi = p.pi;
    m->tier = tier;
    m->r0_bounce = slab + p.r0_struct;
    m->r2_static = slab + p.lay.r2_off;
    m->r3_kv = slab + p.lay.r3_off;
    m->r4_scratch = slab + p.lay.r4_off;
    cur.bounce = m->r0_bounce;
    AMPK_MEMCPY(r1 + p.lay.meta_off, prefix + AMPK_META_OFFSET, AMPK_META_PREFIX_BYTES);
    m->pi.meta = r1 + p.lay.meta_off;
    m->meta_sec = r1 + p.lay.meta_off;
    m->tensors_sec = r1 + p.lay.tensors_off;
    m->plan_sec = r1 + p.lay.plan_off;
    m->memplan_sec = r1 + p.lay.memplan_off;

    rc = open_validate_structure(m, &cur, r1, map_fd < 0, e);
    if (rc != AMPK_OK) goto fail_cleanup;
    rc = open_load_weights_and_eof(m, &cur, map_fd, p.fsize, e);
    if (rc != AMPK_OK) goto fail_cleanup;

    if (p.lay.eff_threads > 1u) {
        m->pool = slab + m_sz;
        m->par_run = ampk_pool_run;
        m->par_run_dyn = ampk_pool_run_dyn;
        m->record_sp = ampk_pool_record_sp;
        rc = ampk_pool_init(m->pool, p.lay.eff_threads, (size_t)p.stack_b,
                            opts ? (int)opts->disable_thread_pinning : 0, &m->max_stack_used);
        if (rc != AMPK_OK) {
            m->pool = NULL;
            open_err(e, rc, "worker pool init failed");
            goto fail_cleanup;
        }
    }
    rc = open_step9_metal(m, admitted_metal, req_metal, p.mtl_reason, &p.qe, &p.cpu_bi, &p.metal_bi, e);
    if (rc != AMPK_OK) goto fail_cleanup;
    m->state = AMPK_STATE_EMPTY;
    m->enc_state = AMPK_ENC_NONE;
    *out = m;
    return AMPK_OK;

fail_cleanup:
    close_model_internal(m);
    return rc;
}

int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return open_core(r, -1, o, out, e);
}

/* Verify regular-file descriptor, optionally clear O_NONBLOCK, run open_core, and always close fd. */
static int open_from_reg_fd(int fd, int clear_nb, const ampk_open_opts *o, ampk_model **out, ampk_err *e,
                            const char *not_reg_msg) {
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        close(fd);
        return open_err(e, AMPK_ERR_FORMAT, not_reg_msg);
    }
    if (clear_nb) {
        int fl = fcntl(fd, F_GETFL, 0);
        if (fl >= 0 && (fl & O_NONBLOCK)) (void)fcntl(fd, F_SETFL, fl & ~O_NONBLOCK);
    }
    fd_reader_ctx fc = {fd, (uint64_t)st.st_size};
    ampk_reader r = {fd_read_at, NULL, fd_size_fn, &fc};
    int rc = open_core(&r, fd, o, out, e);
    close(fd);
    return rc;
}

int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    int vrc = validate_open_opts(o, 1, e);
    if (vrc != AMPK_OK) return vrc;
    if (fd < 0 || !out) return open_err(e, AMPK_ERR_ARG, "invalid fd or output pointer");
    int dup_fd = fcntl(fd, F_DUPFD_CLOEXEC, 0);
    if (dup_fd < 0) return open_err(e, AMPK_ERR_ARG, "failed to duplicate fd");
    return open_from_reg_fd(dup_fd, 0, o, out, e, "descriptor is not a regular file");
}

int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    int vrc = validate_open_opts(o, 1, e);
    if (vrc != AMPK_OK) return vrc;
    if (!path || !out) return open_err(e, AMPK_ERR_ARG, "invalid path or output pointer");
    /* O_NONBLOCK prevents hanging on a FIFO / named pipe with no writer before fstat rejects it. */
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return open_err(e, AMPK_ERR_FORMAT, "unable to open package path");
    return open_from_reg_fd(fd, 1, o, out, e, "path is not a regular file");
}

void ampk_close(ampk_model *m) {
    if (m) close_model_internal(m);
}
#elif !defined(__wasm__)
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx) { (void)fn; (void)ctx; }
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx) { (void)fn; (void)ctx; }
uint32_t ampk_test_model_stack_bytes(const ampk_model *m) { (void)m; return 0u; }
void ampk_test_ledger_totals(uint64_t *a, uint64_t *b) { if (a) *a = 0u; if (b) *b = 0u; }
static __attribute__((noinline)) int freestanding_opts_err(const ampk_open_opts *o, ampk_err *e) {
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "freestanding build");
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    (void)r; (void)out; return freestanding_opts_err(o, e);
}
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    (void)r; (void)out; return freestanding_opts_err(o, e);
}
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    (void)fd; (void)out; return freestanding_opts_err(o, e);
}
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    (void)path; (void)out; return freestanding_opts_err(o, e);
}
void ampk_close(ampk_model *m) { (void)m; }
#else
/* On WebAssembly, ampk_wasm.c supplies ampk_budget, ampk_open_reader and ampk_close. */
typedef int ampk_open_wasm_delegated;
#endif

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
