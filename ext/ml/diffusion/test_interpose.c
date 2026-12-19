/* ext/ml/diffusion/test_interpose.c -- Host unit & LD_PRELOAD tests for ad_malloc_interpose.c */
#define _GNU_SOURCE
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

/* Rename interposed symbols so we can unit-test bootstrap overflow, re-entrancy, and boot-pool realloc directly. */
#define malloc         ad_ut_malloc
#define calloc         ad_ut_calloc
#define realloc        ad_ut_realloc
#define free           ad_ut_free
#define posix_memalign ad_ut_posix_memalign
#define aligned_alloc  ad_ut_aligned_alloc
#define mmap           ad_ut_mmap
#define sbrk           ad_ut_sbrk
#include "ad_malloc_interpose.c"
#undef malloc
#undef calloc
#undef realloc
#undef free
#undef posix_memalign
#undef aligned_alloc
#undef mmap
#undef sbrk

static int g_pass = 0;

#define CHECK(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "[FAIL] test_interpose: %s (line %d)\n", (msg), __LINE__); \
        exit(1); \
    } \
    ++g_pass; \
} while (0)

int main(void) {
    /* 1. Bootstrap calloc overflow & g_boot_off wraparound safety (g_init_state=1, t_in_hook=1) */
    atomic_store(&g_init_state, 1);
    t_in_hook = 1;
    atomic_store(&g_boot_off, 0);

    errno = 0;
    CHECK(ad_ut_calloc((size_t)1 << 33, (size_t)1 << 33) == NULL && errno == ENOMEM,
          "calloc(2^33, 2^33) overflow rejected during bootstrap");
    CHECK(atomic_load(&g_boot_off) == 0, "g_boot_off unchanged after mul overflow");

    errno = 0;
    CHECK(ad_ut_calloc(1, SIZE_MAX - 7u) == NULL && errno == ENOMEM,
          "calloc(1, SIZE_MAX-7) alignment wraparound rejected");
    CHECK(atomic_load(&g_boot_off) == 0, "g_boot_off unchanged after align overflow");

    errno = 0;
    CHECK(ad_ut_calloc(1, sizeof(g_boot_pool) + 16u) == NULL && errno == ENOMEM,
          "oversize bootstrap calloc rejected");
    CHECK(atomic_load(&g_boot_off) == 0, "g_boot_off unchanged after oversize request");

    atomic_store(&g_boot_off, SIZE_MAX - 32u);
    errno = 0;
    CHECK(ad_ut_calloc(1, 64u) == NULL && errno == ENOMEM,
          "corrupted/wrapped g_boot_off rejected without OOB pointer");

    /* Exact-fit boot_pool boundary & zero-size allocation checks */
    atomic_store(&g_boot_off, 0);
    void* full_fit = ad_ut_malloc(sizeof(g_boot_pool));
    CHECK(full_fit == (void*)g_boot_pool && atomic_load(&g_boot_off) == sizeof(g_boot_pool),
          "exact full boot_pool allocation accepted");
    errno = 0;
    CHECK(ad_ut_malloc(1u) == NULL && errno == ENOMEM, "full boot_pool rejects further allocation");

    atomic_store(&g_boot_off, sizeof(g_boot_pool) - 32u);
    void* tail_fit = ad_ut_malloc(32u);
    CHECK(tail_fit == (void*)(g_boot_pool + sizeof(g_boot_pool) - 32u) &&
              atomic_load(&g_boot_off) == sizeof(g_boot_pool),
          "exact remaining boot_pool fit accepted");

    atomic_store(&g_boot_off, sizeof(g_boot_pool) - 16u);
    errno = 0;
    CHECK(ad_ut_malloc(17u) == NULL && errno == ENOMEM, "1-byte-over remaining boot_pool rejected");

    atomic_store(&g_boot_off, 0);
    void* z0 = ad_ut_malloc(0u);
    CHECK(z0 != NULL && is_boot_ptr(z0) && atomic_load(&g_boot_off) == 16u,
          "re-entrant malloc(0) allocates aligned 16B slot");

    /* 2. Re-entrancy during resolve_syms() MUST NOT deadlock across any of the 8 wrappers */
    atomic_store(&g_boot_off, 0);
    void* b1 = ad_ut_malloc(32u);
    CHECK(b1 != NULL && is_boot_ptr(b1), "re-entrant malloc serves from boot_pool without deadlock");
    memcpy(b1, "ALIEN_BOOT_OK", 14u);

    void* b2 = ad_ut_realloc(b1, 64u);
    CHECK(b2 != NULL && is_boot_ptr(b2) && memcmp(b2, "ALIEN_BOOT_OK", 14u) == 0,
          "re-entrant realloc of boot_ptr migrates within boot_pool without deadlock");

    void* r_null = ad_ut_realloc(NULL, 32u);
    CHECK(r_null != NULL && is_boot_ptr(r_null), "re-entrant realloc(NULL, 32) serves from boot_pool");

    size_t off_before_zero = atomic_load(&g_boot_off);
    CHECK(ad_ut_realloc(b1, 0u) == NULL && atomic_load(&g_boot_off) == off_before_zero,
          "re-entrant realloc(boot_ptr, 0) returns NULL without allocating");

    void* heap_dummy = malloc(16u);
    CHECK(heap_dummy != NULL, "real malloc for dummy");
    errno = 0;
    CHECK(ad_ut_realloc(heap_dummy, 32u) == NULL && errno == ENOMEM,
          "re-entrant realloc(non-boot ptr) fails cleanly without deadlock");
    ad_ut_free(b2);
    ad_ut_free(heap_dummy); /* must return without deadlocking on g_init_state=1 */
    free(heap_dummy);

    void* pm_out = NULL;
    CHECK(ad_ut_posix_memalign(&pm_out, 64u, 64u) == ENOMEM, "re-entrant posix_memalign fails without deadlock");
    CHECK(ad_ut_aligned_alloc(64u, 64u) == NULL, "re-entrant aligned_alloc fails without deadlock");
    CHECK(ad_ut_mmap(NULL, 4096u, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0) == MAP_FAILED,
          "re-entrant mmap fails without deadlock");
    CHECK(ad_ut_sbrk(0) == (void*)-1, "re-entrant sbrk fails without deadlock");

    /* 3. Post-init realloc() & free() of boot_pool pointers (zero glibc abort!) */
    atomic_store(&g_init_state, 0);
    t_in_hook = 0;
    ad_host_alloc_guard_reset_and_arm();

    void* migrated = ad_ut_realloc(b2, 128u);
    CHECK(migrated != NULL && !is_boot_ptr(migrated) && memcmp(migrated, "ALIEN_BOOT_OK", 14u) == 0,
          "post-init realloc(boot_ptr, 128) migrates data to real heap safely");
    CHECK(ad_host_alloc_guard_hits(AD_HA_REALLOC) >= 1ULL, "realloc hit recorded");
    ad_ut_free(migrated);

    CHECK(ad_ut_realloc(b2, 0u) == NULL, "post-init realloc(boot_ptr, 0) returns NULL cleanly");

    /* Post-init free() of boot_pool pointers MUST return early before real_free() (zero SIGABRT) */
    ad_ut_free(b1);
    ad_ut_free(b2);
    ad_ut_free(r_null);
    CHECK(is_boot_ptr(b1) && is_boot_ptr(b2), "post-init free(boot_ptr) succeeded without abort");

    /* 4. Normal armed hit counting across malloc/calloc/free */
    void* p = ad_ut_malloc(64u);
    CHECK(p != NULL && ad_host_alloc_guard_hits(AD_HA_MALLOC) >= 1ULL, "armed malloc hit");
    ad_ut_free(p);
    void* c = ad_ut_calloc(8u, 8u);
    CHECK(c != NULL && ad_host_alloc_guard_hits(AD_HA_CALLOC) >= 1ULL, "armed calloc hit");
    ad_ut_free(c);

    ad_host_alloc_guard_disarm();
    printf("[OK] test_interpose: %d assertions PASSED!\n", g_pass);
    return 0;
}
