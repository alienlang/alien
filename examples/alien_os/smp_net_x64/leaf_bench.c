/* Razor-thin direct-call rdtsc timing and indirect-call C shim for leaf_bench_main.aln.
 * Compiled with -DALIEN_OS_LEAF_BENCH_SHIM by build_smp_net.aln to link <work>/leaf_bench_aln,
 * or compiled standalone with net_c.o by bench/alien_os/run_smp_net_bench.aln as a thin execv
 * launcher forwarding directly to <work>/leaf_bench_aln (zero Alien FFI overhead inside rdtsc). */
#define _GNU_SOURCE
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

typedef int64_t i64;
typedef i64 (*lb_fn5)(i64, i64, i64, i64, i64);
typedef i64 (*lb_fn6)(i64, i64, i64, i64, i64, i64);

extern i64 net_poll(void *, i64, void *, i64, i64);
extern i64 sched_tick(void *, i64, void *, i64, i64);
extern i64 obj_init(void *, i64, i64, i64, i64);
extern i64 cap_mint(void *, i64, const void *, i64, i64, i64);

#ifdef ALIEN_OS_LEAF_BENCH_SHIM
static inline uint64_t lb_rdtsc(void) {
    uint32_t lo, hi;
    __asm__ volatile("lfence; rdtsc; lfence" : "=a"(lo), "=d"(hi) : : "memory");
    return ((uint64_t)hi << 32) | lo;
}
uint64_t lb_timed_call5(uint64_t fn, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4, i64 *out_ret) {
    uint64_t t0 = lb_rdtsc();
    *out_ret = ((lb_fn5)(uintptr_t)fn)(a0, a1, a2, a3, a4);
    return lb_rdtsc() - t0;
}
i64 lb_call5(uint64_t fn, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4) {
    return ((lb_fn5)(uintptr_t)fn)(a0, a1, a2, a3, a4);
}
i64 lb_call6(uint64_t fn, i64 a0, i64 a1, i64 a2, i64 a3, i64 a4, i64 a5) {
    return ((lb_fn6)(uintptr_t)fn)(a0, a1, a2, a3, a4, a5);
}
uint64_t lb_c_fn(int which) {
    if (which == 0) return (uint64_t)(uintptr_t)net_poll;
    if (which == 1) return (uint64_t)(uintptr_t)sched_tick;
    if (which == 2) return (uint64_t)(uintptr_t)obj_init;
    return (uint64_t)(uintptr_t)cap_mint;
}
#else
int main(int argc, char **argv) {
    (void)argc;
    (void)net_poll;
    char exe[4096], path[4096];
    ssize_t el = readlink("/proc/self/exe", exe, sizeof exe - 1);
    if (el <= 0 || (size_t)el >= sizeof exe) {
        perror("leaf_bench: readlink /proc/self/exe");
        return 1;
    }
    exe[el] = '\0';
    const char *sl = strrchr(exe, '/');
    int n = sl ? snprintf(path, sizeof path, "%.*s/leaf_bench_aln", (int)(sl - exe), exe)
               : snprintf(path, sizeof path, "./leaf_bench_aln");
    if (n <= 0 || (size_t)n >= sizeof path) return 1;
    execv(path, argv);
    perror("leaf_bench: execv leaf_bench_aln");
    return 1;
}
#endif
