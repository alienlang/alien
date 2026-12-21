/* Thin execv launcher compiled standalone with net_c.o by bench/alien_os/run_smp_net_bench.aln,
 * forwarding directly to <work>/leaf_bench_aln (whose rdtsc timing and indirect-call shims are
 * emitted in Pure Alien by smp_host_emit.aln -> leaf_bench_shim.o). */
#define _GNU_SOURCE
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
  (void)argc;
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
  if (n <= 0 || (size_t)n >= sizeof path)
    return 1;
  execv(path, argv);
  perror("leaf_bench: execv leaf_bench_aln");
  return 1;
}
