/* Faults of an engine in the memory that it lends to the Alien fakes of two suites, planted at the C boundary. c_core_test.aln
 * links this with --wrap and requires a report of each. ADM_PLANT: 1 memory of a function that has returned, 2 freed memory, 3 a
 * block that is one byte short (ASan); 4 a command with 4 unwritten bytes (Memcheck); 5 a misaligned pointer (will-write); 0 nothing. */
#include "adm_core.h"
#include <stdlib.h>
#include <string.h>
#define LENT (ADM_PLANT >= 1 && ADM_PLANT <= 3)

/* For faults 1 to 3. Larger blocks than any name or small request are passed on as they are. */
static __attribute__((noinline)) void *bad_copy(void *p, size_t n) {
    uint8_t frame[256];
    if (n < 2u || n > sizeof(frame)) return p;
    uint8_t *b = ADM_PLANT == 1 ? frame : malloc(n);
    if (!b) abort();
    memcpy(b, p, ADM_PLANT == 3 ? n - 1u : n);
    if (ADM_PLANT == 3) b = realloc(b, n - 1u);
    void *volatile bad = b;
    if (ADM_PLANT == 2) free(b);
    return bad;
}

/* The request that the mock engine of the conformance suite reads. A READ passes its buffer, which is empty, in the same way, so
 * only faults 1 to 3 look at the memory. */
extern void *__real_adm_host_cmd_ptr(void *ctx);
void *__wrap_adm_host_cmd_ptr(void *ctx) {
    void *p = __real_adm_host_cmd_ptr(ctx);
    return LENT && p && !memcmp(p, "ADMQ", 4u) ? bad_copy(p, adm_get_le32((const uint8_t *)p + 8)) : p;
}

/* The command that the mock engine reads into a block of its own. */
extern int32_t __real_adm_host_wait_cmd(void *ctx, void *out);
int32_t __wrap_adm_host_wait_cmd(void *ctx, void *out) {
    uint8_t cmd[24], *to = out;
    if (!__real_adm_host_wait_cmd(ctx, cmd)) return 0;
    memcpy(to, cmd, ADM_PLANT == 4 ? 4u : 8u);
    memcpy(to + 8, cmd + 8, 16u);
    return 1;
}

/* The durability-lost context. Fault 5 copies its 24 bytes into a wider block and hands over the second one, so
 * alignment alone is wrong. */
extern int32_t __real_adm_db_set_durability_lost_cb(AdmDbHandle *h, AdmDurabilityLostFn cb, void *ctx);
int32_t __wrap_adm_db_set_durability_lost_cb(AdmDbHandle *h, AdmDurabilityLostFn cb, void *ctx) {
    static uint8_t wide[32];
    if (ADM_PLANT == 5) memcpy(wide + 1, ctx, 24u);
    return __real_adm_db_set_durability_lost_cb(h, cb, ADM_PLANT == 5 ? wide + 1 : ctx);
}

/* The file name that the fstatat hook of the wrap suite reads. */
typedef int (*FstatatHook)(const char *path);
typedef int64_t (*DentsHook)(uint8_t *buf, int64_t n, int64_t cap);
extern void __real_adm_wrap_hooks(FstatatHook fst, DentsHook dents);
static FstatatHook g_fst;
static int planted_fstatat(const char *path) { return g_fst(!LENT ? path : bad_copy((void *)(uintptr_t)path, strlen(path) + 1u)); }
void __wrap_adm_wrap_hooks(FstatatHook fst, DentsHook dents) { g_fst = fst; __real_adm_wrap_hooks(fst ? planted_fstatat : NULL, dents); }
