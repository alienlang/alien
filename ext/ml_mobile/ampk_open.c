/* AMPK native open sequence, admission ledger, cgroup v2 headroom, 64 KiB-aligned static slab
 * mapping and single forward-order reader cursor (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.4,
 * 7.3 and 7.4). Cold (-Os). */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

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

#define AMPK_LEDGER_CAP 64u

typedef struct {
    int used;
    uint64_t b;
    uint64_t b_cg;
} ledger_entry;

static pthread_mutex_t g_ledger_mu = PTHREAD_MUTEX_INITIALIZER;
static ledger_entry g_ledger[AMPK_LEDGER_CAP];
static uint64_t g_reserved = 0u;
static uint64_t g_reserved_cg = 0u;
static ampk_avail_hook_fn g_avail_hook = NULL;
static void *g_avail_ctx = NULL;
static ampk_avail_hook_fn g_cg_hook = NULL;
static void *g_cg_ctx = NULL;

void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx) {
    pthread_mutex_lock(&g_ledger_mu);
    g_avail_hook = fn;
    g_avail_ctx = ctx;
    pthread_mutex_unlock(&g_ledger_mu);
}

void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx) {
    pthread_mutex_lock(&g_ledger_mu);
    g_cg_hook = fn;
    g_cg_ctx = ctx;
    pthread_mutex_unlock(&g_ledger_mu);
}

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

static int parse_u64_dec(const char *s, uint64_t *out) {
    while (*s == ' ' || *s == '\t') s++;
    if (*s < '0' || *s > '9') return 0;
    uint64_t v = 0u;
    while (*s >= '0' && *s <= '9') {
        uint64_t d = (uint64_t)(*s - '0');
        if (v > (UINT64_MAX - d) / 10u) return 0;
        v = v * 10u + d;
        s++;
    }
    *out = v;
    return 1;
}

/* Parse a single /proc/self/mountinfo line for a cgroup2 entry, writing fields 4 (root) and 5 (mount). */
static int parse_cgroup2_mount_line(const char *line, size_t llen,
                                    char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    const char *sep = line;
    while (sep + 11 <= line + llen && !(sep[0] == ' ' && sep[1] == '-' && sep[2] == ' ')) sep++;
    if (!(sep + 11 <= line + llen && sep[0] == ' ' && sep[1] == '-' && sep[2] == ' ' &&
          sep[3] == 'c' && sep[4] == 'g' && sep[5] == 'r' && sep[6] == 'o' && sep[7] == 'u' &&
          sep[8] == 'p' && sep[9] == '2' && sep[10] == ' ')) {
        return 0;
    }
    const char *q = line;
    const char *f3 = NULL, *f3e = NULL, *f4 = NULL, *f4e = NULL;
    for (int f = 0; f <= 4 && q < sep; f++) {
        const char *s0 = q;
        while (q < sep && *q != ' ') q++;
        if (f == 3) { f3 = s0; f3e = q; }
        if (f == 4) { f4 = s0; f4e = q; }
        while (q < sep && *q == ' ') q++;
    }
    if (!f3 || !f4) return 0;
    size_t rl = (size_t)(f3e - f3), ml = (size_t)(f4e - f4);
    if (rl == 0u || rl >= root_cap || ml == 0u || ml + 32u >= mnt_cap) return 0;
    AMPK_MEMCPY(root_out, f3, rl);
    root_out[rl] = '\0';
    AMPK_MEMCPY(mnt_out, f4, ml);
    if (ml > 1u && mnt_out[ml - 1u] == '/') ml--;
    mnt_out[ml] = '\0';
    return 1;
}

/* Stream a mountinfo file descriptor line-by-line (unbounded file size, preserving lines across 4 KiB
 * read() boundaries) to locate the cgroup2 mount point and mount root (fields 4 and 5). */
int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap) {
    if (fd < 0 || !mnt_out || mnt_cap == 0u || !root_out || root_cap == 0u) return 0;
    char rbuf[4096], line[4096];
    size_t llen = 0u;
    int overflow = 0;
    for (;;) {
        ssize_t n = read(fd, rbuf, sizeof(rbuf));
        if (n < 0) { if (errno == EINTR) continue; return 0; }
        if (n == 0) {
            if (!overflow && llen > 0u) {
                line[llen] = '\0';
                if (parse_cgroup2_mount_line(line, llen, mnt_out, mnt_cap, root_out, root_cap)) return 1;
            }
            return 0;
        }
        for (ssize_t i = 0; i < n; i++) {
            if (rbuf[i] != '\n') {
                if (llen + 1u < sizeof(line)) line[llen++] = rbuf[i];
                else overflow = 1;
                continue;
            }
            if (!overflow && llen > 0u) {
                line[llen] = '\0';
                if (parse_cgroup2_mount_line(line, llen, mnt_out, mnt_cap, root_out, root_cap)) return 1;
            }
            llen = 0u;
            overflow = 0;
        }
    }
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
#endif

/* Host available memory (Section 7.3 step 4): os_proc_available_memory on physical iOS (unless
 * running as an iOS app on Apple Silicon Mac), MemAvailable on Linux, free+inactive on macOS / Sim. */
static int probe_available_memory(uint64_t *out_bytes) {
    if (g_avail_hook) {
        int valid = 0;
        uint64_t v = g_avail_hook(g_avail_ctx, &valid);
        if (!valid) return 0;
        *out_bytes = v;
        return 1;
    }
#if defined(__linux__)
    char buf[4096];
    if (read_small_sysfile("/proc/meminfo", buf, sizeof(buf)) <= 0) return 0;
    const char *p = buf;
    while (*p) {
        if (p[0] == 'M' && p[1] == 'e' && p[2] == 'm' && p[3] == 'A' && p[4] == 'v' && p[5] == 'a' &&
            p[6] == 'i' && p[7] == 'l' && p[8] == 'a' && p[9] == 'b' && p[10] == 'l' && p[11] == 'e' && p[12] == ':') {
            uint64_t kb = 0u;
            if (!parse_u64_dec(p + 13, &kb) || kb > UINT64_MAX / 1024u) return 0;
            *out_bytes = kb * 1024u;
            return 1;
        }
        while (*p && *p != '\n') p++;
        if (*p == '\n') p++;
    }
    return 0;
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
 * Streams /proc/self/mountinfo to find both mount root and mount point; fails conservatively (0 headroom)
 * on path truncation so a leaf limit is never silently skipped. */
static int probe_cgroup_headroom(uint64_t *out_bytes) {
    if (g_cg_hook) {
        int valid = 0;
        uint64_t v = g_cg_hook(g_cg_ctx, &valid);
        if (!valid) return 0;
        *out_bytes = v;
        return 1;
    }
#if defined(__linux__)
    char cg[4096];
    ssize_t cg_n = read_small_sysfile("/proc/self/cgroup", cg, sizeof(cg));
    if (cg_n <= 0) return 0;
    if ((size_t)cg_n + 1u >= sizeof(cg)) { *out_bytes = 0u; return 1; }
    const char *p = cg;
    const char *rel = NULL;
    while (*p) {
        if (p[0] == '0' && p[1] == ':' && p[2] == ':') { rel = p + 3; break; }
        while (*p && *p != '\n') p++;
        if (*p == '\n') p++;
    }
    if (!rel) return 0;
    char dir[4096], mroot[4096];
    if (!find_cgroup2_mount(dir, sizeof(dir), mroot, sizeof(mroot))) return 0;
    size_t dlen = 0u;
    while (dir[dlen]) dlen++;
    size_t mrlen = 0u;
    while (mroot[mrlen]) mrlen++;
    if (mrlen > 1u && mroot[mrlen - 1u] == '/') mrlen--;
    /* Strip bind-mounted cgroup2 mount root prefix from rel when non-root. */
    size_t rlen = 0u;
    while (rel[rlen] && rel[rlen] != '\n' && rel[rlen] != '\r') rlen++;
    if (mrlen > 1u) {
        if (rlen < mrlen) return 0;
        for (size_t i = 0; i < mrlen; i++) if (rel[i] != mroot[i]) return 0;
        if (rlen > mrlen && rel[mrlen] != '/') return 0;
        rel += mrlen;
        rlen -= mrlen;
    }
    if (dlen + rlen + 32u >= sizeof(dir)) { *out_bytes = 0u; return 1; }
    AMPK_MEMCPY(dir + dlen, rel, rlen);
    size_t cur_len = dlen + rlen;
    if (cur_len > dlen && dir[cur_len - 1u] == '/') cur_len--;
    dir[cur_len] = '\0';

    int found = 0;
    uint64_t best = UINT64_MAX;
    for (;;) {
        char path[4128], fbuf[128];
        AMPK_MEMCPY(path, dir, cur_len);
        AMPK_MEMCPY(path + cur_len, "/memory.max", 12u);
        if (read_small_sysfile(path, fbuf, sizeof(fbuf)) > 0) {
            uint64_t mmax = 0u;
            if (parse_u64_dec(fbuf, &mmax)) {
                AMPK_MEMCPY(path + cur_len, "/memory.current", 16u);
                uint64_t mcur = 0u;
                if (read_small_sysfile(path, fbuf, sizeof(fbuf)) > 0 && parse_u64_dec(fbuf, &mcur)) {
                    uint64_t head = (mmax > mcur) ? (mmax - mcur) : 0u;
                    if (!found || head < best) best = head;
                    found = 1;
                }
            }
        }
        if (cur_len <= dlen) break;
        while (cur_len > dlen && dir[cur_len - 1u] != '/') cur_len--;
        if (cur_len > dlen) cur_len--;
        dir[cur_len] = '\0';
    }
    if (found) *out_bytes = best;
    return found;
#else
    (void)out_bytes;
    return 0;
#endif
}

/* Overflow-checked sum a + b + c <= limit. */
static int sum3_fits(uint64_t a, uint64_t b, uint64_t c, uint64_t limit) {
    if (a > limit) return 0;
    if (b > limit - a) return 0;
    if (c > limit - a - b) return 0;
    return 1;
}

static int host_is_ios_on_mac(void) {
#if defined(AMPK_PHYSICAL_IOS)
    return is_ios_app_on_mac();
#else
    return 0;
#endif
}

/* Evaluate Section 7.3 step 4 fit predicate for candidate budget bi under g_ledger_mu. */
static int ledger_fits_unlocked(const ampk_open_opts *opts, const ampk_budget_info *bi, int check_avail,
                                uint64_t avail, int has_cg, uint64_t cg_head, const char **out_msg) {
    uint64_t ceil_b = opts ? opts->memory_ceiling : 0u;
    if (ceil_b > 0u && bi->total_bytes > ceil_b) {
        if (out_msg) *out_msg = "model budget exceeds host memory ceiling";
        return 0;
    }
    if (check_avail) {
        if (!sum3_fits(g_reserved, bi->total_bytes, bi->margin_bytes, avail)) {
            if (out_msg) *out_msg = "insufficient host available memory";
            return 0;
        }
        if (has_cg) {
            uint64_t cg_margin = bi->cgroup_bytes / 20u;
            if (cg_margin < AMPK_MARGIN_FLOOR) cg_margin = AMPK_MARGIN_FLOOR;
            if (opts && opts->margin_bytes > cg_margin) cg_margin = opts->margin_bytes;
            if (!sum3_fits(g_reserved_cg, bi->cgroup_bytes, cg_margin, cg_head)) {
                if (out_msg) *out_msg = "insufficient cgroup memory headroom";
                return 0;
            }
        }
    }
    return 1;
}

/* Section 7.3 step 4 admission under process-wide ledger lock with Metal-first / CPU-fallback
 * candidate selection. Returns slot index [0..63] on success or -1 with *out_rc set. */
static int ledger_admit_step4(const ampk_open_opts *opts, const ampk_budget_info *cpu_bi, int try_metal,
                              int req_metal, const ampk_budget_info *metal_bi, int *out_admitted_metal,
                              uint32_t *out_mtl_reason, int *out_rc, ampk_err *e) {
    uint64_t ceil_b = opts ? opts->memory_ceiling : 0u;
    int check_avail = !(opts && opts->disable_avail_check);
    *out_admitted_metal = 0;
#if defined(AMPK_PHYSICAL_IOS)
    if (!check_avail && !is_ios_app_on_mac()) {
        *out_rc = ampk_set_err(e, AMPK_ERR_ARG, "available-memory check cannot be disabled on physical iOS");
        return -1;
    }
#endif
    if (!check_avail && ceil_b == 0u) {
        *out_rc = ampk_set_err(e, AMPK_ERR_ARG, "disable_avail_check requires a non-zero memory_ceiling");
        return -1;
    }
    pthread_mutex_lock(&g_ledger_mu);
    uint64_t avail = 0u, cg_head = 0u;
    int has_cg = 0;
    if (check_avail) {
        if (!probe_available_memory(&avail)) {
            pthread_mutex_unlock(&g_ledger_mu);
            *out_rc = ampk_set_err(e, AMPK_ERR_MEMORY, "unable to query host available memory");
            return -1;
        }
        has_cg = probe_cgroup_headroom(&cg_head);
    }
    const char *fail_msg = "insufficient memory";
    const ampk_budget_info *chosen = NULL;
    if (try_metal && ledger_fits_unlocked(opts, metal_bi, check_avail, avail, has_cg, cg_head, &fail_msg)) {
        chosen = metal_bi;
        *out_admitted_metal = 1;
    } else if (!req_metal && ledger_fits_unlocked(opts, cpu_bi, check_avail, avail, has_cg, cg_head, &fail_msg)) {
        chosen = cpu_bi;
        if (try_metal && out_mtl_reason) *out_mtl_reason = AMPK_MTL_REJ_BUDGET;
    }
    if (!chosen) {
        pthread_mutex_unlock(&g_ledger_mu);
        *out_rc = ampk_set_err(e, AMPK_ERR_MEMORY, fail_msg);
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
    if (slot < 0) *out_rc = ampk_set_err(e, AMPK_ERR_MEMORY, "admission ledger full");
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

static int cursor_check_zero(stream_cursor *c, uint64_t n) {
    uint64_t rem = n;
    while (rem > 0u) {
        size_t chunk = (rem > AMPK_BOUNCE_BYTES) ? AMPK_BOUNCE_BYTES : (size_t)rem;
        if (!cursor_read(c, c->bounce, chunk)) return 0;
        for (size_t i = 0; i < chunk; i++) if (c->bounce[i] != 0u) return 0;
        rem -= chunk;
    }
    return 1;
}

static int cursor_discard(stream_cursor *c, uint64_t n, int verify_read) {
    if (c->r->read_at && !verify_read) {
        c->pos += n;
        return 1;
    }
    uint64_t rem = n;
    while (rem > 0u) {
        size_t chunk = (rem > AMPK_BOUNCE_BYTES) ? AMPK_BOUNCE_BYTES : (size_t)rem;
        if (!cursor_read(c, c->bounce, chunk)) return 0;
        rem -= chunk;
    }
    return 1;
}

/* Compute exact Region 0 struct bytes (model struct + optional pool struct). */
static uint64_t r0_bytes_for(const ampk_prefix_info *pi, const ampk_open_opts *opts) {
    uint32_t max_t = ampk_meta32(pi, AMPK_M_MAX_THREADS);
    uint32_t req_t = (opts && opts->threads > 0u) ? opts->threads : max_t;
    uint32_t eff_t = (req_t < 1u) ? 1u : (req_t > max_t ? max_t : req_t);
    uint64_t m_sz = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    return m_sz + (uint64_t)ampk_pool_struct_bytes(eff_t);
}

int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_budget");
    }
    if (o && o->backend > AMPK_BACKEND_METAL_REQUIRED) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown backend option");
    }
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid package size");
    }
    uint8_t prefix[AMPK_PREFIX_BYTES];
    size_t got = 0u, done = 0u;
    while (done < AMPK_PREFIX_BYTES) {
        int rc = r->read_at ? r->read_at(r->ctx, done, prefix + done, AMPK_PREFIX_BYTES - done, &got)
                            : r->read_seq(r->ctx, prefix + done, AMPK_PREFIX_BYTES - done, &got);
        if (rc != 0 || got == 0u || got > AMPK_PREFIX_BYTES - done) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "short prefix read");
        }
        done += got;
    }
    ampk_prefix_info pi;
    ampk_diag diag;
    if (ampk_validate_prefix(prefix, fsize, 0, &pi, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "prefix validation failed");
    }
    ampk_layout lay;
    ampk_budget_info cpu_bi;
    int rc = ampk_compute_layout(&pi, o, r0_bytes_for(&pi, o), host_worker_stack_bytes(), &lay, &cpu_bi, e);
    if (rc != AMPK_OK) return rc;

    uint32_t backend = o ? o->backend : AMPK_BACKEND_AUTO;
    uint32_t wmode = o ? o->weights : AMPK_WEIGHTS_COPY;
    if (backend != AMPK_BACKEND_CPU) {
        ampk_metal_qual_entry qe;
        ampk_budget_info metal_bi;
        uint32_t reason = AMPK_MTL_OK;
        if (ampk_metal_prefix_eligible(&pi, wmode, host_is_ios_on_mac(), &cpu_bi, o, &qe, &metal_bi, &reason)) {
            *out = metal_bi;
            return AMPK_OK;
        }
        if (backend == AMPK_BACKEND_METAL_REQUIRED) {
            return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "Metal backend not eligible for this model or device");
        }
    }
    *out = cpu_bi;
    return AMPK_OK;
}

/* Step 6: read META tail and structural sections into Region 1, validate META tail/TENSORS/PLAN/MEMPLAN/TOKENIZER,
 * initialize roles, and zero-fill Regions 2..4 after validation succeeds. */
static int open_validate_structure(ampk_model *m, stream_cursor *cur, uint8_t *r1, int verify_skip, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS];
    if (w_slot < 0) return ampk_set_err(e, AMPK_ERR_FORMAT, "missing WEIGHTS section");
    uint8_t *meta_dst = r1 + m->lay.meta_off;
    uint8_t *ten_dst = r1 + m->lay.tensors_off;
    uint8_t *plan_dst = r1 + m->lay.plan_off;
    uint8_t *mp_dst = r1 + m->lay.memplan_off;
    uint8_t *tok_dst = r1 + m->lay.tok_off;
    uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size;
    if (meta_end > AMPK_PREFIX_BYTES) {
        uint64_t tail_len = meta_end - AMPK_PREFIX_BYTES;
        if (!cursor_read(cur, meta_dst + AMPK_META_PREFIX_BYTES, tail_len)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "short read of META tail");
        }
        int trc = ampk_validate_meta_tail(meta_dst + AMPK_META_PREFIX_BYTES, tail_len,
                                          ampk_meta32(&m->pi, AMPK_M_VOCAB),
                                          ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e);
        if (trc != AMPK_OK) return trc;
    }
    for (int s = 1; s < w_slot; s++) {
        uint64_t soff = m->pi.sec[s].offset;
        uint64_t ssz = m->pi.sec[s].size;
        uint32_t skind = m->pi.sec[s].kind;
        if (soff < cur->pos || !cursor_check_zero(cur, soff - cur->pos)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "non-zero structural gap");
        }
        if (skind == AMPK_SEC_TENSORS) {
            if (!cursor_read(cur, ten_dst, ssz)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short TENSORS read");
        } else if (skind == AMPK_SEC_PLAN) {
            if (!cursor_read(cur, plan_dst, ssz)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short PLAN read");
        } else if (skind == AMPK_SEC_MEMPLAN) {
            if (!cursor_read(cur, mp_dst, ssz)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short MEMPLAN read");
        } else if (skind == AMPK_SEC_TOKENIZER) {
            if (!cursor_read(cur, tok_dst, ssz)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short TOKENIZER read");
        } else if (!cursor_discard(cur, ssz, verify_skip)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "short optional section read");
        }
    }
    ampk_diag diag;
    uint64_t ten_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    uint64_t plan_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint64_t mp_sz = m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    if (ampk_validate_tensors(ten_dst, ten_sz, &m->pi, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    }
    if (ampk_validate_plan_full(plan_dst, plan_sz, mp_dst, mp_sz, ten_dst, ten_sz, &m->pi,
                                r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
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

/* Step 7: load or map WEIGHTS, verify trailing zero gaps and optional sections, and confirm exact EOF. */
static int open_load_weights_and_eof(ampk_model *m, stream_cursor *cur, int map_fd, uint64_t fsize, ampk_err *e) {
    int w_slot = m->pi.idx[AMPK_SEC_WEIGHTS];
    uint64_t w_off = m->pi.sec[w_slot].offset;
    uint64_t w_size = m->pi.sec[w_slot].size;
    if (w_off < cur->pos || !cursor_check_zero(cur, w_off - cur->pos)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "non-zero gap before WEIGHTS");
    }
    if (m->weights_mode == AMPK_WEIGHTS_COPY) {
        uint8_t *w_dst = m->slab_base + m->lay.r5_off;
        if (!cursor_read(cur, w_dst, w_size)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short WEIGHTS read");
        m->weights_base = w_dst;
        m->weights_size = w_size;
    } else {
        struct stat st_now;
        if (fstat(map_fd, &st_now) != 0 || (uint64_t)st_now.st_size != fsize) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "file size changed before WEIGHTS mmap");
        }
        void *wmap = mmap(NULL, (size_t)w_size, PROT_READ, MAP_SHARED, map_fd, (off_t)w_off);
        if (wmap == MAP_FAILED) return ampk_set_err(e, AMPK_ERR_MAP, "mmap of WEIGHTS failed");
        m->weights_map_base = wmap;
        m->weights_map_size = w_size;
        m->weights_base = (const uint8_t *)wmap;
        m->weights_size = w_size;
        cur->pos = w_off + w_size;
    }
    for (uint32_t s = (uint32_t)w_slot + 1u; s < m->pi.count; s++) {
        uint64_t soff = m->pi.sec[s].offset;
        uint64_t ssz = m->pi.sec[s].size;
        if (soff < cur->pos || !cursor_check_zero(cur, soff - cur->pos)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "non-zero trailing gap");
        }
        if (!cursor_discard(cur, ssz, map_fd < 0)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short trailing optional section");
    }
    if (fsize < cur->pos || !cursor_check_zero(cur, fsize - cur->pos)) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "non-zero end gap");
    }
    uint8_t extra_b = 0u;
    size_t extra_n = 0u;
    int eof_rc = cur->r->read_at ? cur->r->read_at(cur->r->ctx, fsize, &extra_b, 1u, &extra_n)
                                 : cur->r->read_seq(cur->r->ctx, &extra_b, 1u, &extra_n);
    if (eof_rc != 0 || extra_n != 0u) return ampk_set_err(e, AMPK_ERR_FORMAT, "trailing bytes past file size");
    if (map_fd >= 0) {
        struct stat st_end;
        if (fstat(map_fd, &st_end) != 0 || (uint64_t)st_end.st_size != fsize) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "file size changed during open");
        }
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
        return ampk_set_err(e, mrc, me.message ? me.message : "Metal initialization failed");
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

/* Core open implementation shared by path, fd and reader entry points (Section 7.3 steps 2..10). */
static int open_core(const ampk_reader *r, int map_fd, const ampk_open_opts *opts, ampk_model **out, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out) {
        return ampk_set_err(e, AMPK_ERR_ARG, "invalid arguments to ampk_open");
    }
    uint32_t wmode = opts ? opts->weights : AMPK_WEIGHTS_COPY;
    if (wmode == AMPK_WEIGHTS_MAP && map_fd < 0) {
        return ampk_set_err(e, AMPK_ERR_ARG, "AMPK_WEIGHTS_MAP requires a file path or descriptor");
    }
    uint32_t backend = opts ? opts->backend : AMPK_BACKEND_AUTO;
    if (backend > AMPK_BACKEND_METAL_REQUIRED) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown backend option");
    }
    if (opts && opts->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    if (opts && opts->disable_avail_check) {
#if defined(AMPK_PHYSICAL_IOS)
        if (!is_ios_app_on_mac()) {
            return ampk_set_err(e, AMPK_ERR_ARG, "available-memory check cannot be disabled on physical iOS");
        }
#endif
        if (opts->memory_ceiling == 0u) {
            return ampk_set_err(e, AMPK_ERR_ARG, "disable_avail_check requires a non-zero memory_ceiling");
        }
    }
    ampk_cpu_features feats = ampk_cpu_detect();
    const ampk_tier *tier = (opts && opts->force_tier) ? ampk_find_tier(opts->force_tier) : ampk_select_tier(feats);
    if (!tier || !ampk_tier_supported(tier, feats)) {
        return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "requested CPU tier not supported on this CPU");
    }

    uint64_t fsize = 0u;
    if (r->size(r->ctx, &fsize) != 0 || fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid package file size");
    }
    uint8_t prefix[AMPK_PREFIX_BYTES];
    stream_cursor cur = {r, 0u, NULL};
    if (!cursor_read(&cur, prefix, AMPK_PREFIX_BYTES)) return ampk_set_err(e, AMPK_ERR_FORMAT, "short prefix read");
    ampk_prefix_info pi;
    ampk_diag diag;
    if (ampk_validate_prefix(prefix, fsize, 0, &pi, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "prefix validation failed");
    }
    uint64_t stack_b = host_worker_stack_bytes();
    uint64_t r0_struct = r0_bytes_for(&pi, opts);
    ampk_layout lay;
    ampk_budget_info cpu_bi, metal_bi;
    int rc = ampk_compute_layout(&pi, opts, r0_struct, stack_b, &lay, &cpu_bi, e);
    if (rc != AMPK_OK) return rc;

    int req_metal = (backend == AMPK_BACKEND_METAL_REQUIRED);
    int try_metal = 0, admitted_metal = 0;
    uint32_t mtl_reason = AMPK_MTL_OK;
    ampk_metal_qual_entry qe;
    AMPK_MEMSET(&qe, 0, sizeof(qe));
    metal_bi = cpu_bi;
    if (backend != AMPK_BACKEND_CPU) {
        try_metal = ampk_metal_prefix_eligible(&pi, wmode, host_is_ios_on_mac(), &cpu_bi, opts,
                                               &qe, &metal_bi, &mtl_reason);
        if (!try_metal && req_metal) {
            return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "Metal backend not eligible for this model or device");
        }
    }

    int admit_rc = AMPK_OK;
    int slot = ledger_admit_step4(opts, &cpu_bi, try_metal, req_metal, &metal_bi,
                                  &admitted_metal, &mtl_reason, &admit_rc, e);
    if (slot < 0) return admit_rc;
    const ampk_budget_info *bi = admitted_metal ? &metal_bi : &cpu_bi;

    uint8_t *slab = map_aligned_slab(lay.slab_size);
    if (!slab) {
        ledger_release(slot);
        return ampk_set_err(e, AMPK_ERR_MEMORY, "failed to map static slab");
    }
    AMPK_MEMSET(slab, 0, (size_t)(lay.r0_size + lay.r1_size));
    ampk_model *m = (ampk_model *)(void *)slab;
    uint64_t m_sz = (sizeof(ampk_model) + 63u) & ~(uint64_t)63u;
    uint8_t *r1 = slab + lay.r1_off;
    m->slab_base = slab;
    m->slab_size = lay.slab_size;
    m->ledger_slot = (uint32_t)slot;
    m->eff_ctx = lay.eff_ctx;
    m->eff_threads = lay.eff_threads;
    m->weights_mode = wmode;
    m->owned_bytes = bi->owned_bytes;
    m->budget_b = bi->total_bytes;
    m->budget_b_cg = bi->cgroup_bytes;
    m->lay = lay;
    m->pi = pi;
    m->tier = tier;
    m->r0_bounce = slab + r0_struct;
    m->r2_static = slab + lay.r2_off;
    m->r3_kv = slab + lay.r3_off;
    m->r4_scratch = slab + lay.r4_off;
    cur.bounce = m->r0_bounce;
    AMPK_MEMCPY(r1 + lay.meta_off, prefix + AMPK_META_OFFSET, AMPK_META_PREFIX_BYTES);
    m->pi.meta = r1 + lay.meta_off;
    m->meta_sec = r1 + lay.meta_off;
    m->tensors_sec = r1 + lay.tensors_off;
    m->plan_sec = r1 + lay.plan_off;
    m->memplan_sec = r1 + lay.memplan_off;

    rc = open_validate_structure(m, &cur, r1, map_fd < 0, e);
    if (rc != AMPK_OK) goto fail_cleanup;
    rc = open_load_weights_and_eof(m, &cur, map_fd, fsize, e);
    if (rc != AMPK_OK) goto fail_cleanup;

    if (lay.eff_threads > 1u) {
        m->pool = slab + m_sz;
        m->par_run = ampk_pool_run;
        m->par_run_dyn = ampk_pool_run_dyn;
        m->record_sp = ampk_pool_record_sp;
        rc = ampk_pool_init(m->pool, lay.eff_threads, (size_t)stack_b,
                            opts ? (int)opts->disable_thread_pinning : 0, &m->max_stack_used);
        if (rc != AMPK_OK) {
            m->pool = NULL;
            ampk_set_err(e, rc, "worker pool init failed");
            goto fail_cleanup;
        }
    }
    rc = open_step9_metal(m, admitted_metal, req_metal, mtl_reason, &qe, &cpu_bi, &metal_bi, e);
    if (rc != AMPK_OK) goto fail_cleanup;
    m->state = AMPK_STATE_EMPTY;
    m->enc_state = AMPK_ENC_NONE;
    *out = m;
    return AMPK_OK;

fail_cleanup:
    ampk_metal_close(m);
    if (m->pool) ampk_pool_destroy(m->pool);
    if (m->weights_map_base) munmap(m->weights_map_base, (size_t)m->weights_map_size);
    munmap(slab, (size_t)lay.slab_size);
    ledger_release(slot);
    return rc;
}

int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return open_core(r, -1, o, out, e);
}

int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    if (fd < 0 || !out) return ampk_set_err(e, AMPK_ERR_ARG, "invalid fd or output pointer");
    int dup_fd = fcntl(fd, F_DUPFD_CLOEXEC, 0);
    if (dup_fd < 0) return ampk_set_err(e, AMPK_ERR_ARG, "failed to duplicate fd");
    struct stat st;
    if (fstat(dup_fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        close(dup_fd);
        return ampk_set_err(e, AMPK_ERR_FORMAT, "descriptor is not a regular file");
    }
    fd_reader_ctx fc = {dup_fd, (uint64_t)st.st_size};
    ampk_reader r = {fd_read_at, NULL, fd_size_fn, &fc};
    int rc = open_core(&r, dup_fd, o, out, e);
    close(dup_fd);
    return rc;
}

int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) {
        return ampk_set_err(e, AMPK_ERR_ARG, "unknown metal_profile_policy");
    }
    if (!path || !out) return ampk_set_err(e, AMPK_ERR_ARG, "invalid path or output pointer");
    /* O_NONBLOCK prevents hanging on a FIFO / named pipe with no writer before fstat rejects it. */
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) return ampk_set_err(e, AMPK_ERR_FORMAT, "unable to open package path");
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        close(fd);
        return ampk_set_err(e, AMPK_ERR_FORMAT, "path is not a regular file");
    }
    int fl = fcntl(fd, F_GETFL, 0);
    if (fl >= 0 && (fl & O_NONBLOCK)) (void)fcntl(fd, F_SETFL, fl & ~O_NONBLOCK);
    fd_reader_ctx fc = {fd, (uint64_t)st.st_size};
    ampk_reader r = {fd_read_at, NULL, fd_size_fn, &fc};
    int rc = open_core(&r, fd, o, out, e);
    close(fd);
    return rc;
}

void ampk_close(ampk_model *m) {
    if (!m) return;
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
