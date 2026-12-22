/* Razor-thin C-ABI indirect-call and SIGILL ud2 signal-handler shim for leaf_security_test.aln. */
#define _GNU_SOURCE
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/stat.h>
#include <unistd.h>

_Static_assert(sizeof(struct stat) == 144u && offsetof(struct stat, st_size) == 48u &&
                   (PROT_READ | PROT_EXEC) == 5 && MAP_PRIVATE == 2 && PR_SET_DUMPABLE == 4,
               "Linux x86-64 stat/mmap/prctl ABI must match leaf_security_abi.aln");

extern char __executable_start[], etext[];
static const uint8_t *g_trap_lo, *g_trap_hi;

int64_t lsec_call_raw(uint64_t fn, int64_t a0, int64_t a1, int64_t a2, int64_t a3, int64_t a4,
                      int64_t a5) {
  return ((int64_t (*)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t))(uintptr_t)fn)(
      a0, a1, a2, a3, a4, a5);
}

static void on_ill(int sig, siginfo_t *si, void *uc) {
  (void)sig;
  (void)uc;
  const uint8_t *pc = (const uint8_t *)si->si_addr;
  _exit(pc >= g_trap_lo && pc + 2 <= g_trap_hi && pc[0] == 0x0f && pc[1] == 0x0b ? 42 : 43);
}

void lsec_arm_ill(int impl, uint64_t aos_lo, uint64_t aos_hi) {
  struct sigaction sa = {.sa_sigaction = on_ill, .sa_flags = SA_SIGINFO};
  sigaction(SIGILL, &sa, NULL);
  g_trap_lo = impl == 0 ? (const uint8_t *)(uintptr_t)aos_lo : (const uint8_t *)__executable_start;
  g_trap_hi = impl == 0 ? (const uint8_t *)(uintptr_t)aos_hi : (const uint8_t *)etext;
}
