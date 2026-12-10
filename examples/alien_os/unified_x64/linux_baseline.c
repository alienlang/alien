/* Linux baselines for the unified kernel's Ring-3 syscall bench: the cycle cost of a raw SYSCALL round trip
 * (getppid, no libc wrapper) and of sched_yield on the host kernel. Usage: linux_baseline [N] */
#define _GNU_SOURCE
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/syscall.h>

static inline uint64_t rdtsc(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc" : "=a"(lo), "=d"(hi) : : "memory");
    return ((uint64_t)hi << 32) | lo;
}
static inline long raw_getppid(void) {
    long r;
    __asm__ volatile("syscall" : "=a"(r) : "a"((long)SYS_getppid) : "rcx", "r11", "memory");
    return r;
}

int main(int argc, char **argv) {
    long n = argc > 1 ? atol(argv[1]) : 100000;
    if (n <= 0) n = 100000;
    uint64_t best_sys = UINT64_MAX, best_yield = UINT64_MAX;
    for (int round = 0; round < 5; ++round) {
        uint64_t t0 = rdtsc();
        for (long i = 0; i < n; ++i) raw_getppid();
        uint64_t t1 = rdtsc();
        for (long i = 0; i < n; ++i) sched_yield();
        uint64_t t2 = rdtsc();
        if ((t1 - t0) / (uint64_t)n < best_sys) best_sys = (t1 - t0) / (uint64_t)n;
        if ((t2 - t1) / (uint64_t)n < best_yield) best_yield = (t2 - t1) / (uint64_t)n;
    }
    printf("linux syscall n=%ld cyc_per_call=%llu yield_cyc=%llu\n", n, (unsigned long long)best_sys,
           (unsigned long long)best_yield);
    return 0;
}
