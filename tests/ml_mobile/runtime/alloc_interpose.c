/* Link-time --wrap entries for the allocation audits. Each reports to the Alien counters in rt_interpose.aln and
 * forwards to the C library, whose __real_ names Typed Alien-S cannot declare. */
#define _DEFAULT_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <sys/mman.h>

int64_t mlm_ip_link(void);
int64_t mlm_ip_event(int64_t kind);
int64_t mlm_ip_mapped(int64_t len, int64_t anon, int64_t prot);
int64_t mlm_ip_unmapped(int64_t len);
int64_t mlm_ip_thread(int64_t stack);

__attribute__((constructor)) static void link_counters(void) { mlm_ip_link(); }

#define WRAP(ret, name, params) ret __real_##name params; ret __wrap_##name params; ret __wrap_##name params
#define COUNTED(kind, ret, name, params, args) \
    WRAP(ret, name, params) { mlm_ip_event(kind); return __real_##name args; }

COUNTED(0, void *, malloc, (size_t n), (n))
COUNTED(0, void *, calloc, (size_t nm, size_t sz), (nm, sz))
COUNTED(0, void *, realloc, (void *p, size_t n), (p, n))
COUNTED(0, int, posix_memalign, (void **out, size_t align, size_t sz), (out, align, sz))
COUNTED(1, int, mprotect, (void *addr, size_t len, int prot), (addr, len, prot))
WRAP(void, free, (void *p)) { mlm_ip_event(0); __real_free(p); }

WRAP(void *, mmap, (void *addr, size_t len, int prot, int flags, int fd, off_t off)) {
    mlm_ip_event(1);
    void *res = __real_mmap(addr, len, prot, flags, fd, off);
    if (res != MAP_FAILED) mlm_ip_mapped((int64_t)len, flags & MAP_ANONYMOUS, prot);
    return res;
}

WRAP(int, munmap, (void *addr, size_t len)) {
    mlm_ip_event(1);
    int rc = __real_munmap(addr, len);
    if (rc == 0) mlm_ip_unmapped((int64_t)len);
    return rc;
}

WRAP(int, pthread_create, (pthread_t *t, const pthread_attr_t *a, void *(*fn)(void *), void *arg)) {
    mlm_ip_event(2);
    int rc = __real_pthread_create(t, a, fn, arg);
    size_t stack = 0u;
    if (rc == 0) mlm_ip_thread(a && pthread_attr_getstacksize(a, &stack) == 0 ? (int64_t)stack : 0);
    return rc;
}
