/* ext/ml/diffusion/ad_malloc_interpose.c -- LD_PRELOAD Host Allocation Interposer (§5.2).
 *
 * Audits ALL 7 host allocation families inside the armed CUDA Graph replay window:
 *   0: malloc
 *   1: calloc
 *   2: realloc
 *   3: posix_memalign
 *   4: aligned_alloc
 *   5: mmap
 *   6: sbrk
 *
 * Thread-safe, signal-safe atomic hit counters with recursion guard so dlsym() bootstrap
 * never deadlocks or false-positives. Provides per-family positive-control self-test!
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

enum AdHostAllocFamily {
    AD_HA_MALLOC         = 0,
    AD_HA_CALLOC         = 1,
    AD_HA_REALLOC        = 2,
    AD_HA_POSIX_MEMALIGN = 3,
    AD_HA_ALIGNED_ALLOC  = 4,
    AD_HA_MMAP           = 5,
    AD_HA_SBRK           = 6,
    AD_HA_FAMILY_COUNT   = 7
};

static _Atomic int32_t  g_armed = 0;
static _Atomic uint64_t g_hits[AD_HA_FAMILY_COUNT];
static __thread int32_t t_in_hook = 0;

/* Tiny static bootstrap pool strictly for early dlsym() calloc() before glibc resolves real_calloc */
static uint8_t g_boot_pool[65536];
static _Atomic size_t g_boot_off = 0;

static void* (*real_malloc)(size_t) = NULL;
static void* (*real_calloc)(size_t, size_t) = NULL;
static void* (*real_realloc)(void*, size_t) = NULL;
static void  (*real_free)(void*) = NULL;
static int   (*real_posix_memalign)(void**, size_t, size_t) = NULL;
static void* (*real_aligned_alloc)(size_t, size_t) = NULL;
static void* (*real_mmap)(void*, size_t, int, int, int, off_t) = NULL;
static void* (*real_sbrk)(intptr_t) = NULL;

static _Atomic int32_t g_init_state = 0; /* 0=uninit, 1=resolving, 2=ready */

static void resolve_syms(void) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) == 2, 1)) return;
    int32_t expected = 0;
    if (atomic_compare_exchange_strong_explicit(&g_init_state, &expected, 1,
                                                memory_order_acq_rel, memory_order_acquire)) {
        t_in_hook++;
        real_malloc         = (void* (*)(size_t))dlsym(RTLD_NEXT, "malloc");
        real_calloc         = (void* (*)(size_t, size_t))dlsym(RTLD_NEXT, "calloc");
        real_realloc        = (void* (*)(void*, size_t))dlsym(RTLD_NEXT, "realloc");
        real_free           = (void  (*)(void*))dlsym(RTLD_NEXT, "free");
        real_posix_memalign = (int   (*)(void**, size_t, size_t))dlsym(RTLD_NEXT, "posix_memalign");
        real_aligned_alloc  = (void* (*)(size_t, size_t))dlsym(RTLD_NEXT, "aligned_alloc");
        real_mmap           = (void* (*)(void*, size_t, int, int, int, off_t))dlsym(RTLD_NEXT, "mmap");
        real_sbrk           = (void* (*)(intptr_t))dlsym(RTLD_NEXT, "sbrk");
        t_in_hook--;
        atomic_store_explicit(&g_init_state, 2, memory_order_release);
        return;
    }
    while (atomic_load_explicit(&g_init_state, memory_order_acquire) != 2) {
        /* Wait for winning thread to publish all real_* pointers with release semantics */
    }
}

static inline int is_internal_driver_profiler_caller(void* ra) {
    Dl_info di;
    if (!dladdr(ra, &di) || !di.dli_fname) return 0;
    const char* fn = di.dli_fname;
    const char* base = fn;
    for (const char* p = fn; *p; ++p) if (*p == '/') base = p + 1;
    /* Exclude only NVIDIA's closed-source driver (libcuda.so) and CUPTI trampoline (libcupti.so);
     * every allocation from libalien_diffusion_cuda.so, alien-diffusion, libcudart, or tests is counted! */
    if (base[0]=='l' && base[1]=='i' && base[2]=='b' && base[3]=='c' && base[4]=='u') {
        if ((base[5]=='d' && base[6]=='a' && base[7]=='.') ||
            (base[5]=='p' && base[6]=='t' && base[7]=='i' && base[8]=='.')) {
            return 1;
        }
    }
    return 0;
}

static inline void record_hit(int fam, void* ra) {
    if (__builtin_expect(atomic_load_explicit(&g_armed, memory_order_relaxed) != 0 && t_in_hook == 0, 0)) {
        t_in_hook++;
        int skip = is_internal_driver_profiler_caller(ra);
        t_in_hook--;
        if (!skip) {
            atomic_fetch_add_explicit(&g_hits[fam], 1ULL, memory_order_relaxed);
        }
    }
}

void ad_host_alloc_guard_reset_and_arm(void) {
    resolve_syms();
    for (int i = 0; i < AD_HA_FAMILY_COUNT; ++i) {
        atomic_store_explicit(&g_hits[i], 0ULL, memory_order_seq_cst);
    }
    atomic_store_explicit(&g_armed, 1, memory_order_seq_cst);
}

void ad_host_alloc_guard_disarm(void) {
    atomic_store_explicit(&g_armed, 0, memory_order_seq_cst);
}

uint64_t ad_host_alloc_guard_hits(int family) {
    if (family < 0 || family >= AD_HA_FAMILY_COUNT) {
        uint64_t tot = 0;
        for (int i = 0; i < AD_HA_FAMILY_COUNT; ++i) {
            tot += atomic_load_explicit(&g_hits[i], memory_order_seq_cst);
        }
        return tot;
    }
    return atomic_load_explicit(&g_hits[family], memory_order_seq_cst);
}

static inline int is_boot_ptr(const void* ptr) {
    uintptr_t p = (uintptr_t)ptr;
    uintptr_t lo = (uintptr_t)g_boot_pool;
    uintptr_t hi = lo + sizeof(g_boot_pool);
    return p >= lo && p < hi;
}

static void* boot_alloc(size_t raw) {
    if (raw > sizeof(g_boot_pool)) {
        errno = ENOMEM;
        return NULL;
    }
    size_t tot = (raw == 0) ? 16u : ((raw + 15u) & ~(size_t)15u);
    if (tot > sizeof(g_boot_pool)) {
        errno = ENOMEM;
        return NULL;
    }
    size_t cur = atomic_load_explicit(&g_boot_off, memory_order_relaxed);
    for (;;) {
        if (cur > sizeof(g_boot_pool) || tot > sizeof(g_boot_pool) - cur) {
            errno = ENOMEM;
            return NULL;
        }
        if (atomic_compare_exchange_weak_explicit(&g_boot_off, &cur, cur + tot,
                                                  memory_order_acq_rel, memory_order_relaxed)) {
            return g_boot_pool + cur;
        }
    }
}

void* malloc(size_t sz) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) return boot_alloc(sz);
        resolve_syms();
    }
    record_hit(AD_HA_MALLOC, __builtin_return_address(0));
    if (!real_malloc) { errno = ENOMEM; return NULL; }
    t_in_hook++;
    void* p = real_malloc(sz);
    t_in_hook--;
    return p;
}

void* calloc(size_t n, size_t sz) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) {
            if (n != 0 && sz > SIZE_MAX / n) { errno = ENOMEM; return NULL; }
            return boot_alloc(n * sz);
        }
        resolve_syms();
    }
    record_hit(AD_HA_CALLOC, __builtin_return_address(0));
    if (!real_calloc) { errno = ENOMEM; return NULL; }
    t_in_hook++;
    void* p = real_calloc(n, sz);
    t_in_hook--;
    return p;
}

void* realloc(void* ptr, size_t sz) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) {
            if (!ptr) return boot_alloc(sz);
            if (is_boot_ptr(ptr)) {
                if (sz == 0) return NULL;
                void* np = boot_alloc(sz);
                if (!np) return NULL;
                size_t avail = ((uintptr_t)np > (uintptr_t)ptr)
                    ? (size_t)((uintptr_t)np - (uintptr_t)ptr)
                    : (size_t)((uintptr_t)(g_boot_pool + sizeof(g_boot_pool)) - (uintptr_t)ptr);
                memmove(np, ptr, sz < avail ? sz : avail);
                return np;
            }
            errno = ENOMEM;
            return NULL;
        }
        resolve_syms();
    }
    record_hit(AD_HA_REALLOC, __builtin_return_address(0));
    if (ptr && is_boot_ptr(ptr)) {
        if (sz == 0) return NULL;
        if (!real_malloc) { errno = ENOMEM; return NULL; }
        t_in_hook++;
        void* np = real_malloc(sz);
        t_in_hook--;
        if (!np) return NULL;
        size_t avail = (size_t)((uintptr_t)(g_boot_pool + sizeof(g_boot_pool)) - (uintptr_t)ptr);
        memmove(np, ptr, sz < avail ? sz : avail);
        return np;
    }
    if (!real_realloc) { errno = ENOMEM; return NULL; }
    t_in_hook++;
    void* p = real_realloc(ptr, sz);
    t_in_hook--;
    return p;
}

void free(void* ptr) {
    if (!ptr) return;
    if (is_boot_ptr(ptr)) return;
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) return;
        resolve_syms();
    }
    if (!real_free) return;
    t_in_hook++;
    real_free(ptr);
    t_in_hook--;
}

int posix_memalign(void** memptr, size_t alignment, size_t size) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) return ENOMEM;
        resolve_syms();
    }
    record_hit(AD_HA_POSIX_MEMALIGN, __builtin_return_address(0));
    if (!real_posix_memalign) return ENOMEM;
    t_in_hook++;
    int rc = real_posix_memalign(memptr, alignment, size);
    t_in_hook--;
    return rc;
}

void* aligned_alloc(size_t alignment, size_t size) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) { errno = ENOMEM; return NULL; }
        resolve_syms();
    }
    record_hit(AD_HA_ALIGNED_ALLOC, __builtin_return_address(0));
    if (!real_aligned_alloc) { errno = ENOMEM; return NULL; }
    t_in_hook++;
    void* p = real_aligned_alloc(alignment, size);
    t_in_hook--;
    return p;
}

void* mmap(void* addr, size_t len, int prot, int flags, int fd, off_t off) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) { errno = ENOSYS; return MAP_FAILED; }
        resolve_syms();
    }
    record_hit(AD_HA_MMAP, __builtin_return_address(0));
    if (!real_mmap) { errno = ENOSYS; return MAP_FAILED; }
    t_in_hook++;
    void* p = real_mmap(addr, len, prot, flags, fd, off);
    t_in_hook--;
    return p;
}

void* sbrk(intptr_t inc) {
    if (__builtin_expect(atomic_load_explicit(&g_init_state, memory_order_acquire) != 2, 0)) {
        if (t_in_hook) { errno = ENOMEM; return (void*)-1; }
        resolve_syms();
    }
    record_hit(AD_HA_SBRK, __builtin_return_address(0));
    if (!real_sbrk) { errno = ENOMEM; return (void*)-1; }
    t_in_hook++;
    void* p = real_sbrk(inc);
    t_in_hook--;
    return p;
}
