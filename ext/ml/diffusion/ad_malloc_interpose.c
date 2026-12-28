/* LD_PRELOAD host allocation interposer: audits 7 families (0 malloc 1 calloc 2 realloc 3 posix_memalign
 * 4 aligned_alloc 5 mmap 6 sbrk) in the armed CUDA Graph replay window. All policy (atomic init state, hit counters,
 * CAS bootstrap carve, libcuda/libcupti caller filter) lives in the freestanding
 * ext/ml/rt_aln/engines/engine_diffusion_interpose.als; this file keeps only dlsym/dladdr/errno/TLS glue. Its symbols are hidden, so the
 * shared object exports only the libc overrides and the ad_host_alloc_guard_* API. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdint.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#define POOL 65536
#define HIDDEN __attribute__((visibility("hidden")))

/* Typed Alien-S leaves take (base, len) slice pairs; the state slice is the 128-byte g_st array. */
extern HIDDEN int64_t ad_ia_init_state(void *, int64_t);
extern HIDDEN int64_t ad_ia_init_begin(void *, int64_t);
extern HIDDEN int64_t ad_ia_init_done(void *, int64_t);
extern HIDDEN int64_t ad_ia_armed(void *, int64_t);
extern HIDDEN int64_t ad_ia_arm(void *, int64_t);
extern HIDDEN int64_t ad_ia_disarm(void *, int64_t);
extern HIDDEN int64_t ad_ia_hit(void *, int64_t, int64_t);
extern HIDDEN int64_t ad_ia_hits(void *, int64_t, int64_t);
extern HIDDEN int64_t ad_ia_boot_alloc(void *, int64_t, int64_t, int64_t);
extern HIDDEN int64_t ad_ia_is_driver_lib(const void *, int64_t);
extern HIDDEN int64_t ad_ia_pool_off(int64_t, int64_t, int64_t); extern HIDDEN int64_t ad_ia_calloc_bytes(int64_t, int64_t);
extern HIDDEN int64_t ad_ia_boot_copy(void *, int64_t, int64_t, int64_t, int64_t); extern HIDDEN int64_t ad_ia_pool_copy_out(void *, int64_t, const void *, int64_t, int64_t);

#define L(f, ...) f(g_st, (int64_t)sizeof g_st, ##__VA_ARGS__)

static uint64_t g_st[16];
static uint8_t g_boot_pool[POOL];
static __thread int32_t t_in_hook;
static void *g_real[8];
static const char *const k_sym[8] = {"malloc", "calloc", "realloc", "free",
                                     "posix_memalign", "aligned_alloc", "mmap", "sbrk"};
#define R(T, i) ((T)g_real[i])

static int64_t boot_off(const void *p) { return ad_ia_pool_off((int64_t)(uintptr_t)g_boot_pool, (int64_t)(uintptr_t)p, POOL); }
static int is_boot(const void *p) { return boot_off(p) >= 0; }

static void *boot_alloc(size_t raw) {
    int64_t off = L(ad_ia_boot_alloc, (int64_t)raw, POOL);
    if (off < 0) {
        errno = ENOMEM;
        return NULL;
    }
    return g_boot_pool + off;
}

/* One-time dlsym of the real allocator entry points; errno is preserved (dlsym may clobber it). */
static void resolve_syms(void) {
    int saved_errno = errno;
    if (L(ad_ia_init_state) != 2) {
        if (L(ad_ia_init_begin)) {
            t_in_hook++;
            for (int i = 0; i < 8; ++i)
                g_real[i] = dlsym(RTLD_NEXT, k_sym[i]);
            t_in_hook--;
            L(ad_ia_init_done);
        } else {
            while (L(ad_ia_init_state) != 2) {
            }
        }
    }
    errno = saved_errno;
}

/* Counts one hit for family fam unless the caller lives in libcuda/libcupti; errno is preserved (dladdr). */
static void record_hit(int fam, void *ra) {
    Dl_info di;
    int skip;
    int saved_errno = errno;
    if (!L(ad_ia_armed) || t_in_hook)
        return;
    t_in_hook++;
    skip = dladdr(ra, &di) && di.dli_fname && ad_ia_is_driver_lib(di.dli_fname, (int64_t)strlen(di.dli_fname));
    t_in_hook--;
    if (!skip)
        L(ad_ia_hit, fam);
    errno = saved_errno;
}

void ad_host_alloc_guard_reset_and_arm(void) {
    resolve_syms();
    L(ad_ia_arm);
}

void ad_host_alloc_guard_disarm(void) { L(ad_ia_disarm); }

uint64_t ad_host_alloc_guard_hits(int family) { return (uint64_t)L(ad_ia_hits, family); }

/* Pre-init: re-entrant calls take `boot`, others resolve; then count the hit. */
#define PRE(fam, boot)                                                                                              \
    if (L(ad_ia_init_state) != 2) {                                                                                 \
        if (t_in_hook) {                                                                                            \
            boot;                                                                                                   \
        }                                                                                                           \
        resolve_syms();                                                                                             \
    }                                                                                                               \
    record_hit(fam, __builtin_return_address(0))
#define CALL(T, i, ...)                                                                                             \
    ({                                                                                                              \
        t_in_hook++;                                                                                                \
        __typeof__(R(T, i)(__VA_ARGS__)) r_ = R(T, i)(__VA_ARGS__);                                                 \
        t_in_hook--;                                                                                                \
        r_;                                                                                                         \
    })
#define NOREAL(i, ret)                                                                                              \
    if (!g_real[i]) {                                                                                               \
        errno = ENOMEM;                                                                                             \
        return ret;                                                                                                 \
    }

void *malloc(size_t sz) {
    PRE(0, return boot_alloc(sz));
    NOREAL(0, NULL)
    return CALL(void *(*)(size_t), 0, sz);
}

/* Re-entrant pre-init calloc: the bootstrap pool is zeroed and never recycled. */
static void *boot_calloc(size_t n, size_t sz) {
    int64_t bytes = ad_ia_calloc_bytes((int64_t)n, (int64_t)sz);
    if (bytes < 0) {
        errno = ENOMEM;
        return NULL;
    }
    return boot_alloc((size_t)bytes);
}

void *calloc(size_t n, size_t sz) {
    PRE(1, return boot_calloc(n, sz));
    NOREAL(1, NULL)
    return CALL(void *(*)(size_t, size_t), 1, n, sz);
}

/* Re-entrant pre-init realloc: only NULL or bootstrap-pool pointers can be served. */
static void *boot_realloc(void *ptr, size_t sz) {
    if (!ptr)
        return boot_alloc(sz);
    if (!is_boot(ptr)) {
        errno = ENOMEM;
        return NULL;
    }
    void *np = sz ? boot_alloc(sz) : NULL;
    if (!np)
        return NULL;
    ad_ia_boot_copy(g_boot_pool, POOL, boot_off(ptr), boot_off(np), (int64_t)sz);
    return np;
}

void *realloc(void *ptr, size_t sz) {
    if (L(ad_ia_init_state) != 2) {
        if (t_in_hook)
            return boot_realloc(ptr, sz);
        resolve_syms();
    }
    record_hit(2, __builtin_return_address(0));
    if (ptr && is_boot(ptr)) {
        void *np = (sz && g_real[0]) ? CALL(void *(*)(size_t), 0, sz) : NULL;
        if (!np) {
            if (sz)
                errno = ENOMEM;
            return NULL;
        }
        ad_ia_pool_copy_out(np, (int64_t)(sz < POOL ? sz : POOL), g_boot_pool, POOL, boot_off(ptr));
        return np;
    }
    NOREAL(2, NULL)
    return CALL(void *(*)(void *, size_t), 2, ptr, sz);
}

void free(void *ptr) {
    if (!ptr || is_boot(ptr))
        return;
    if (L(ad_ia_init_state) != 2) {
        if (t_in_hook)
            return;
        resolve_syms();
    }
    if (g_real[3]) {
        t_in_hook++;
        R(void (*)(void *), 3)(ptr);
        t_in_hook--;
    }
}

int posix_memalign(void **mp, size_t al, size_t sz) {
    PRE(3, return ENOMEM);
    if (!g_real[4])
        return ENOMEM;
    return CALL(int (*)(void **, size_t, size_t), 4, mp, al, sz);
}

void *aligned_alloc(size_t al, size_t sz) {
    PRE(4, errno = ENOMEM; return NULL);
    NOREAL(5, NULL)
    return CALL(void *(*)(size_t, size_t), 5, al, sz);
}

void *mmap(void *a, size_t len, int prot, int fl, int fd, off_t off) {
    PRE(5, errno = ENOSYS; return MAP_FAILED);
    if (!g_real[6]) {
        errno = ENOSYS;
        return MAP_FAILED;
    }
    return CALL(void *(*)(void *, size_t, int, int, int, off_t), 6, a, len, prot, fl, fd, off);
}

void *sbrk(intptr_t inc) {
    PRE(6, errno = ENOMEM; return (void *)-1);
    NOREAL(7, (void *)-1)
    return CALL(void *(*)(intptr_t), 7, inc);
}

#ifdef AD_INTERPOSE_UT /* white-box accessors for test_interpose.aln */
uint64_t *ad_ia_ut_state(void) { return g_st; }
uint8_t *ad_ia_ut_pool(void) { return g_boot_pool; }
int32_t *ad_ia_ut_tls_hook(void) { return &t_in_hook; }
int64_t ad_ia_ut_is_driver_lib(const char *path, int64_t len) { return ad_ia_is_driver_lib(path, len); }
/* malloc(n) issued from this object (no tail call, so the return address stays inside it): mock libcuda caller. */
void *ad_ia_ut_malloc_here(size_t n) {
    void *p = malloc(n);
    __asm__ volatile("" : "+r"(p));
    return p;
}
#endif
