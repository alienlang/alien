/* Compile-only Linux ABI check for the direct Alien benchmark, not a launcher. */
#define _GNU_SOURCE
#include <sched.h>
#include <sys/mman.h>

_Static_assert(sizeof(cpu_set_t) == 128 && CPU_SETSIZE == 1024 &&
                   (MAP_PRIVATE | MAP_ANONYMOUS) == 34 && (PROT_READ | PROT_WRITE) == 3 &&
                   (PROT_READ | PROT_EXEC) == 5,
               "affinity and code mapping constants must match leaf_bench_main.aln");
