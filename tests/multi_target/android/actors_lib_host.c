#include <unistd.h>
/* tests/multi_target/android/actors_lib_host.c -- host for actors_lib.aln: 32 stock actors, 4 actors left parked in
 * recv, then alien_lib_shutdown must stop and join every actor pthread (shutdown 0, thread count back to the
 * pre-init value). */
#include <dirent.h>
#include <stdint.h>
#include <stdio.h>

int alien_lib_init(void);
int alien_lib_shutdown(void);
int alien_lib_thread_detach(void);
int64_t gl_fan(int64_t);
int64_t gl_parked(int64_t);

static int nthreads(void) {
  int n = 0;
  DIR *d = opendir("/proc/self/task");
  struct dirent *e;
  if (!d) return -1;
  while ((e = readdir(d)))
    if (e->d_name[0] != '.') n++;
  closedir(d);
  return n;
}

int main(void) {
  int base = nthreads();
  if (alien_lib_init() != 0) return 2;
  int64_t f = gl_fan(32);
  int64_t p = gl_parked(4);
  int d = alien_lib_thread_detach();
  int s = alien_lib_shutdown();
  int after = nthreads();
  int ok = f == 10416 && p == 0 && d == 0 && s == 0 && after == base;
  printf("ACTLIB:fan=%lld parked=%lld detach=%d shutdown=%d threads_base=%d threads_after=%d\n", (long long)f,
         (long long)p, d, s, base, after);
  printf(ok ? "ACTLIB:PASS\n" : "ACTLIB:FAIL\n");
  return ok ? 0 : 1;
}
