/* Razor-thin C-ABI raw-pointer caller and fork/SIGILL ud2 trap probe for leaf_security_test.aln. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

typedef int64_t i64;
typedef uint64_t u64;
typedef uint8_t u8;
typedef i64 (*lsec_fn6)(i64, i64, i64, i64, i64, i64);

_Static_assert(sizeof(struct stat) == 144u && offsetof(struct stat, st_size) == 48u &&
                   (PROT_READ | PROT_EXEC) == 5 && MAP_PRIVATE == 2,
               "Linux x86-64 stat/mmap ABI must match leaf_security_abi.aln");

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

int lsec_trap_fork(int impl) {
    if (impl < 0 || impl > 1) return -1;
    fflush(NULL);
    pid_t pid = fork();
    if (pid == 0) {
        prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
        struct sigaction sa;
        memset(&sa, 0, sizeof sa);
        sa.sa_sigaction = on_ill;
        sa.sa_flags = SA_SIGINFO;
        sigaction(SIGILL, &sa, NULL);
        g_trap_lo = impl == 0 ? (const u8 *)(uintptr_t)g_aos_table[21] : (const u8 *)__executable_start;
        g_trap_hi = impl == 0 ? (const u8 *)(uintptr_t)g_aos_table[22] : (const u8 *)etext;
        alarm(10);
        return 0;
    }
    int st = 0;
    if (pid < 0 || waitpid(pid, &st, 0) != pid) return -2;
    if (WIFEXITED(st) && WEXITSTATUS(st) == 42) return 1;
    return -(st & 0x7fffffff) - 10;
}
