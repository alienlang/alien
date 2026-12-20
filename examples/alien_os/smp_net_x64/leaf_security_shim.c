/* Razor-thin C-ABI blob-loader, leaf dispatcher, and fork/SIGILL ud2 trap probe for leaf_security_test.aln. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <signal.h>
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

#define LSEC_LEAVES(X)                                             \
    X(0,  pte_encode,      (i64, i64, i64))                        \
    X(1,  obj_init,        (void *, i64, i64, i64, i64))           \
    X(2,  obj_revoke_all,  (void *, i64, i64))                     \
    X(3,  cap_mint,        (void *, i64, const void *, i64, i64, i64)) \
    X(4,  cap_check,       (const void *, i64, const void *, i64, i64, i64)) \
    X(5,  cap_revoke_slot, (void *, i64, i64))                     \
    X(6,  net_poll,        (void *, i64, void *, i64, i64))        \
    X(7,  csum_add,        (const void *, i64, i64, i64, i64))     \
    X(8,  csum_fold,       (i64))                                  \
    X(9,  vnet_init,       (void *, i64, void *, i64))             \
    X(10, vnet_reset,      (void *, i64))                          \
    X(11, sched_tick,      (void *, i64, void *, i64, i64))        \
    X(12, sched_fault,     (void *, i64, void *, i64, i64, i64))   \
    X(13, lapic_eoi,       (void *, i64))                          \
    X(14, lapic_timer,     (void *, i64, i64, i64))                \
    X(15, ipi_send,        (void *, i64, i64, i64))                \
    X(16, tlb_map,         (void *, i64, i64, i64))                \
    X(17, tlb_unmap,       (void *, i64, i64))                     \
    X(18, tlb_shoot,       (void *, i64, void *, i64, i64, i64))   \
    X(19, tlb_wait,        (const void *, i64, i64, i64, i64))     \
    X(20, tlb_ack,         (void *, i64, void *, i64, i64, i64))

#define LSEC_DECL(id, name, args) extern i64 name args;
LSEC_LEAVES(LSEC_DECL)
extern char __executable_start[], etext[];

static const u8 *g_lo[2], *g_hi[2], *g_trap_lo, *g_trap_hi;
static void *g_aos[21];

int lsec_map_aos(const char *elf, u64 base_off, const u64 *offs, int n) {
    if (!elf || !offs || n != 21) return -1;
    int fd = open(elf, O_RDONLY | O_CLOEXEC);
    struct stat st;
    if (fd < 0 || fstat(fd, &st) != 0 || st.st_size <= 0 || (u64)st.st_size <= base_off) {
        if (fd >= 0) close(fd);
        return -1;
    }
    u64 fsz = (u64)st.st_size;
    u64 code_sz = fsz - base_off;
    for (int i = 0; i < 21; ++i) {
        if (offs[i] >= code_sz) { close(fd); return -1; }
    }
    u8 *m = mmap(NULL, (size_t)fsz, PROT_READ | PROT_EXEC, MAP_PRIVATE, fd, 0);
    close(fd);
    if (m == MAP_FAILED) return -1;
    g_lo[0] = m + base_off;
    g_hi[0] = m + fsz;
    g_lo[1] = (const u8 *)__executable_start;
    g_hi[1] = (const u8 *)etext;
    for (int i = 0; i < 21; ++i) g_aos[i] = (void *)(m + base_off + offs[i]);
    return 0;
}

#define CALL_AOS(id, ty) ((ty)(uintptr_t)g_aos[id])
i64 lsec_call(int impl, int lid, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4, i64 a5) {
    int a = (impl == 0);
    void *p0 = (void *)(uintptr_t)a0;
    void *p2 = (void *)(uintptr_t)a2;
    switch (lid) {
    case 0:  return a ? CALL_AOS(0,  i64(*)(i64, i64, i64))(a0, a1, a2) : pte_encode(a0, a1, a2);
    case 1:  return a ? CALL_AOS(1,  i64(*)(void *, i64, i64, i64, i64))(p0, a1, a2, a3, a4) : obj_init(p0, a1, a2, a3, a4);
    case 2:  return a ? CALL_AOS(2,  i64(*)(void *, i64, i64))(p0, a1, a2) : obj_revoke_all(p0, a1, a2);
    case 3:  return a ? CALL_AOS(3,  i64(*)(void *, i64, const void *, i64, i64, i64))(p0, a1, p2, a3, a4, a5) : cap_mint(p0, a1, p2, a3, a4, a5);
    case 4:  return a ? CALL_AOS(4,  i64(*)(const void *, i64, const void *, i64, i64, i64))(p0, a1, p2, a3, a4, a5) : cap_check(p0, a1, p2, a3, a4, a5);
    case 5:  return a ? CALL_AOS(5,  i64(*)(void *, i64, i64))(p0, a1, a2) : cap_revoke_slot(p0, a1, a2);
    case 6:  return a ? CALL_AOS(6,  i64(*)(void *, i64, void *, i64, i64))(p0, a1, p2, a3, a4) : net_poll(p0, a1, p2, a3, a4);
    case 7:  return a ? CALL_AOS(7,  i64(*)(const void *, i64, i64, i64, i64))(p0, a1, a2, a3, a4) : csum_add(p0, a1, a2, a3, a4);
    case 8:  return a ? CALL_AOS(8,  i64(*)(i64))(a0) : csum_fold(a0);
    case 9:  return a ? CALL_AOS(9,  i64(*)(void *, i64, void *, i64))(p0, a1, p2, a3) : vnet_init(p0, a1, p2, a3);
    case 10: return a ? CALL_AOS(10, i64(*)(void *, i64))(p0, a1) : vnet_reset(p0, a1);
    case 11: return a ? CALL_AOS(11, i64(*)(void *, i64, void *, i64, i64))(p0, a1, p2, a3, a4) : sched_tick(p0, a1, p2, a3, a4);
    case 12: return a ? CALL_AOS(12, i64(*)(void *, i64, void *, i64, i64, i64))(p0, a1, p2, a3, a4, a5) : sched_fault(p0, a1, p2, a3, a4, a5);
    case 13: return a ? CALL_AOS(13, i64(*)(void *, i64))(p0, a1) : lapic_eoi(p0, a1);
    case 14: return a ? CALL_AOS(14, i64(*)(void *, i64, i64, i64))(p0, a1, a2, a3) : lapic_timer(p0, a1, a2, a3);
    case 15: return a ? CALL_AOS(15, i64(*)(void *, i64, i64, i64))(p0, a1, a2, a3) : ipi_send(p0, a1, a2, a3);
    case 16: return a ? CALL_AOS(16, i64(*)(void *, i64, i64, i64))(p0, a1, a2, a3) : tlb_map(p0, a1, a2, a3);
    case 17: return a ? CALL_AOS(17, i64(*)(void *, i64, i64))(p0, a1, a2) : tlb_unmap(p0, a1, a2);
    case 18: return a ? CALL_AOS(18, i64(*)(void *, i64, void *, i64, i64, i64))(p0, a1, p2, a3, a4, a5) : tlb_shoot(p0, a1, p2, a3, a4, a5);
    case 19: return a ? CALL_AOS(19, i64(*)(const void *, i64, i64, i64, i64))(p0, a1, a2, a3, a4) : tlb_wait(p0, a1, a2, a3, a4);
    case 20: return a ? CALL_AOS(20, i64(*)(void *, i64, void *, i64, i64, i64))(p0, a1, p2, a3, a4, a5) : tlb_ack(p0, a1, p2, a3, a4, a5);
    default: return -9999;
    }
}

static void on_ill(int sig, siginfo_t *si, void *uc) {
    (void)sig;
    (void)uc;
    const u8 *pc = (const u8 *)si->si_addr;
    _exit(pc >= g_trap_lo && pc + 2 <= g_trap_hi && pc[0] == 0x0f && pc[1] == 0x0b ? 42 : 43);
}

int lsec_trap_probe(int impl, int lid, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4, i64 a5) {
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
        g_trap_lo = g_lo[impl];
        g_trap_hi = g_hi[impl];
        alarm(10);
        (void)lsec_call(impl, lid, a0, a1, a2, a3, a4, a5);
        _exit(0);
    }
    int st = 0;
    if (pid < 0 || waitpid(pid, &st, 0) != pid) return -2;
    if (WIFEXITED(st) && WEXITSTATUS(st) == 42) return 1;
    return -(st & 0x7fffffff) - 10;
}

int lsec_memcmp(const void *a, const void *b, u64 n) {
    return memcmp(a, b, (size_t)n) == 0 ? 0 : 1;
}
