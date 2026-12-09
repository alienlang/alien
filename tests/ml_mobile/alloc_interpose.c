/* Link-time allocation/mapping/thread-creation interposer for Sections 7.4 (open-time exact owned
 * bound) and 7.5 (zero-allocation hot interval) via --wrap=malloc,calloc,realloc,free,
 * posix_memalign,mmap,munmap,mprotect,pthread_create. Atomic counters, zero heap use. */
#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mman.h>

static _Atomic int g_armed = 0;
static _Atomic uint64_t g_alloc_events = 0u;
static _Atomic uint64_t g_map_events = 0u;
static _Atomic uint64_t g_thread_events = 0u;

static _Atomic int g_open_track = 0;
static _Atomic uint64_t g_open_anon_peak = 0u;
static _Atomic uint64_t g_open_anon_net = 0u;
static _Atomic uint64_t g_open_file_map = 0u;
static _Atomic int g_open_file_prot = 0;
static _Atomic uint64_t g_open_threads = 0u;
static _Atomic uint64_t g_open_stack_sum = 0u;

void ampk_interpose_arm(int on) {
    if (on) {
        atomic_store_explicit(&g_alloc_events, 0u, memory_order_release);
        atomic_store_explicit(&g_map_events, 0u, memory_order_release);
        atomic_store_explicit(&g_thread_events, 0u, memory_order_release);
    }
    atomic_store_explicit(&g_armed, on ? 1 : 0, memory_order_seq_cst);
}

uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread) {
    uint64_t a = atomic_load_explicit(&g_alloc_events, memory_order_acquire);
    uint64_t m = atomic_load_explicit(&g_map_events, memory_order_acquire);
    uint64_t t = atomic_load_explicit(&g_thread_events, memory_order_acquire);
    if (out_alloc) *out_alloc = a;
    if (out_map) *out_map = m;
    if (out_thread) *out_thread = t;
    return a + m + t;
}

void ampk_interpose_open_track(int on) {
    if (on) {
        atomic_store_explicit(&g_open_anon_peak, 0u, memory_order_release);
        atomic_store_explicit(&g_open_anon_net, 0u, memory_order_release);
        atomic_store_explicit(&g_open_file_map, 0u, memory_order_release);
        atomic_store_explicit(&g_open_file_prot, 0, memory_order_release);
        atomic_store_explicit(&g_open_threads, 0u, memory_order_release);
        atomic_store_explicit(&g_open_stack_sum, 0u, memory_order_release);
    }
    atomic_store_explicit(&g_open_track, on ? 1 : 0, memory_order_seq_cst);
}

void ampk_interpose_open_stats(uint64_t *anon_peak, uint64_t *anon_net, uint64_t *file_map,
                               int *file_prot, uint64_t *threads, uint64_t *stack_sum) {
    if (anon_peak) *anon_peak = atomic_load_explicit(&g_open_anon_peak, memory_order_acquire);
    if (anon_net) *anon_net = atomic_load_explicit(&g_open_anon_net, memory_order_acquire);
    if (file_map) *file_map = atomic_load_explicit(&g_open_file_map, memory_order_acquire);
    if (file_prot) *file_prot = atomic_load_explicit(&g_open_file_prot, memory_order_acquire);
    if (threads) *threads = atomic_load_explicit(&g_open_threads, memory_order_acquire);
    if (stack_sum) *stack_sum = atomic_load_explicit(&g_open_stack_sum, memory_order_acquire);
}

void *__real_malloc(size_t n);
void *__real_calloc(size_t nm, size_t sz);
void *__real_realloc(void *p, size_t n);
void __real_free(void *p);
int __real_posix_memalign(void **memptr, size_t align, size_t sz);
void *__real_mmap(void *addr, size_t len, int prot, int flags, int fd, off_t off);
int __real_munmap(void *addr, size_t len);
int __real_mprotect(void *addr, size_t len, int prot);
int __real_pthread_create(pthread_t *t, const pthread_attr_t *a, void *(*fn)(void *), void *arg);

void *__wrap_malloc(size_t n) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_alloc_events, 1u);
    return __real_malloc(n);
}

void *__wrap_calloc(size_t nm, size_t sz) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_alloc_events, 1u);
    return __real_calloc(nm, sz);
}

void *__wrap_realloc(void *p, size_t n) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_alloc_events, 1u);
    return __real_realloc(p, n);
}

void __wrap_free(void *p) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_alloc_events, 1u);
    __real_free(p);
}

int __wrap_posix_memalign(void **memptr, size_t align, size_t sz) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_alloc_events, 1u);
    return __real_posix_memalign(memptr, align, sz);
}

void *__wrap_mmap(void *addr, size_t len, int prot, int flags, int fd, off_t off) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_map_events, 1u);
    void *res = __real_mmap(addr, len, prot, flags, fd, off);
    if (res != MAP_FAILED && atomic_load_explicit(&g_open_track, memory_order_relaxed)) {
        if ((flags & MAP_ANONYMOUS) != 0) {
            uint64_t cur = atomic_fetch_add(&g_open_anon_net, (uint64_t)len) + (uint64_t)len;
            uint64_t pk = atomic_load_explicit(&g_open_anon_peak, memory_order_relaxed);
            while (cur > pk && !atomic_compare_exchange_weak(&g_open_anon_peak, &pk, cur)) {}
        } else {
            atomic_fetch_add(&g_open_file_map, (uint64_t)len);
            atomic_store_explicit(&g_open_file_prot, prot, memory_order_release);
        }
    }
    return res;
}

int __wrap_munmap(void *addr, size_t len) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_map_events, 1u);
    int rc = __real_munmap(addr, len);
    if (rc == 0 && atomic_load_explicit(&g_open_track, memory_order_relaxed)) {
        atomic_fetch_sub(&g_open_anon_net, (uint64_t)len);
    }
    return rc;
}

int __wrap_mprotect(void *addr, size_t len, int prot) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_map_events, 1u);
    return __real_mprotect(addr, len, prot);
}

int __wrap_pthread_create(pthread_t *t, const pthread_attr_t *a, void *(*fn)(void *), void *arg) {
    if (atomic_load_explicit(&g_armed, memory_order_relaxed)) atomic_fetch_add(&g_thread_events, 1u);
    int rc = __real_pthread_create(t, a, fn, arg);
    if (rc == 0 && atomic_load_explicit(&g_open_track, memory_order_relaxed)) {
        atomic_fetch_add(&g_open_threads, 1u);
        size_t ssz = 0u;
        if (a && pthread_attr_getstacksize(a, &ssz) == 0) {
            atomic_fetch_add(&g_open_stack_sum, (uint64_t)ssz);
        }
    }
    return rc;
}
