/* Compile-only Linux header checks. The security harness and benchmark share lb_call6. */
#define _GNU_SOURCE
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/stat.h>

_Static_assert(sizeof(struct stat) == 144u && offsetof(struct stat, st_size) == 48u &&
                   (PROT_READ | PROT_EXEC) == 5 && (PROT_READ | PROT_WRITE) == 3 &&
                   MAP_PRIVATE == 2 && (MAP_PRIVATE | MAP_ANONYMOUS) == 34 &&
                   PR_SET_DUMPABLE == 4 && SIGILL == 4 && SA_SIGINFO == 4 &&
                   sizeof(struct sigaction) == 152u &&
                   offsetof(struct sigaction, sa_sigaction) == 0u &&
                   offsetof(struct sigaction, sa_flags) == 136u &&
                   offsetof(siginfo_t, si_addr) == 16u,
               "Linux x86-64 stat/mmap/prctl/sigaction ABI must match leaf_security_abi.aln");
