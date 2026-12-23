#define _POSIX_C_SOURCE 200809L
/* actors_lib.aln --lib host (qemu-user async thread retire <=1s). */
#include <dirent.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>

int alien_lib_init(void), alien_lib_shutdown(void), alien_lib_thread_detach(void);
int64_t gl_fan(int64_t), gl_parked(int64_t);

static int nthreads(void) {
  int n = 0, err;
  DIR *d = opendir("/proc/self/task");
  struct dirent *e;
  if (!d) return -1;
  for (errno = 0; (e = readdir(d)); errno = 0) if (e->d_name[0] != '.') n++;
  err = errno;
  closedir(d);
  return err ? -1 : n;
}

int main(void) {
  int base = nthreads();
  if (alien_lib_init() != 0) return 2;
  int64_t f = gl_fan(32), p = gl_parked(4);
  int d = alien_lib_thread_detach(), s = alien_lib_shutdown(), a = nthreads();
  struct timespec ts = { 0, 5000000L };
  for (int k = 0; base > 0 && k < 200 && a != base; k++) { nanosleep(&ts, NULL); a = nthreads(); }
  int ok = f == 10416 && !p && !d && !s && base > 0 && a == base;
  printf("ACTLIB:fan=%lld parked=%lld detach=%d shutdown=%d threads_base=%d threads_after=%d\nACTLIB:%s\n",
         (long long)f, (long long)p, d, s, base, a, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
