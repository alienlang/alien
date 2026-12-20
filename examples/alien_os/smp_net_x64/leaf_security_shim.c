/* Razor-thin C-ABI indirect-call and SIGILL ud2 signal-handler shim for leaf_security_test.aln. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <unistd.h>

typedef int64_t i64;
typedef uint64_t u64;
typedef uint8_t u8;
typedef i64 (*lsec_fn6)(i64, i64, i64, i64, i64, i64);

_Static_assert(sizeof(struct stat) == 144u && offsetof(struct stat, st_size) == 48u &&
                   (PROT_READ | PROT_EXEC) == 5 && MAP_PRIVATE == 2 && PR_SET_DUMPABLE == 4,
               "Linux x86-64 stat/mmap/prctl ABI must match leaf_security_abi.aln");

extern char __executable_start[], etext[];
static u64 g_aos_table[23]; /* [0..20]=AOS leaf ptrs, [21]=aos_lo, [22]=aos_hi */
static const u8 *g_trap_lo, *g_trap_hi;

u64 *lsec_aos_table(void) { return g_aos_table; }
int lsec_open_ro(const char *path) { return open(path, O_RDONLY | O_CLOEXEC); }
i64 lsec_call_raw(u64 fn, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4, i64 a5) {
    return ((lsec_fn6)(uintptr_t)fn)(a0, a1, a2, a3, a4, a5);
}

static void on_ill(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)uc;
    const u8 *pc = (const u8 *)si->si_addr;
    _exit(pc >= g_trap_lo && pc + 2 <= g_trap_hi && pc[0] == 0x0f && pc[1] == 0x0b ? 42 : 43);
}

void lsec_arm_ill(int impl) {
    struct sigaction sa = {.sa_sigaction = on_ill, .sa_flags = SA_SIGINFO};
    sigaction(SIGILL, &sa, NULL);
    g_trap_lo = impl == 0 ? (const u8 *)(uintptr_t)g_aos_table[21] : (const u8 *)__executable_start;
    g_trap_hi = impl == 0 ? (const u8 *)(uintptr_t)g_aos_table[22] : (const u8 *)etext;
}
