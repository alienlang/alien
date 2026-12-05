/* tests/multi_target/acr_lib_mobile/m4_host.c -- host for the --acr --lib --lib-prefix m4_ fixture m4_lib.aln.
 *
 * Default build: m4_host <lib.so> <cycles> <dir> runs <cycles> full dlopen -> m4_alien_lib_init -> green-actor
 * workload (fanout, ping-pong, timers, TCP + AF_UNIX echo, dirty-I/O files) -> m4_alien_lib_thread_detach ->
 * m4_alien_lib_shutdown == 0 -> dlclose cycles and checks that the thread and fd counts return to their values before
 * the first dlopen. M4_BEGIN / M4_END markers on stdout bracket each init..shutdown window for strace accounting.
 *
 * -DM4_STATIC (linked with the object, e.g. a static Bionic executable): m4_host <dir> runs one cycle, then checks
 * that a second m4_alien_lib_init fails closed (-1: a library stays shut down until it is unloaded).
 *
 * Prints one M4:cycle line per cycle and M4:PASS or M4:FAIL; exits 0 only on M4:PASS. */
#include <dirent.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "m4.h"

#ifndef M4_STATIC
#include <dlfcn.h>
#endif

typedef int32_t (*m4_life_fn)(void);
typedef int64_t (*m4_n_fn)(int64_t);
typedef int64_t (*m4_none_fn)(void);
typedef int64_t (*m4_dir_fn)(const char *, int64_t, int64_t);

struct m4_api {
  m4_life_fn init, detach, shutdown;
  m4_n_fn fan, ping, tcp;
  m4_none_fn timers;
  m4_dir_fn ux, file;
};

#ifdef __APPLE__
#include <mach/mach.h>

/* Threads of this task (Mach task_threads), or -1. */
static int m4_threads(void) {
  thread_act_array_t th;
  mach_msg_type_number_t n = 0;
  if (task_threads(mach_task_self(), &th, &n) != KERN_SUCCESS) return -1;
  for (mach_msg_type_number_t i = 0; i < n; i++) mach_port_deallocate(mach_task_self(), th[i]);
  vm_deallocate(mach_task_self(), (vm_address_t)th, n * sizeof(*th));
  return (int)n;
}
#define M4_FD_DIR "/dev/fd"
#else
/* Threads: line of /proc/self/status, or -1. */
static int m4_threads(void) {
  FILE *f = fopen("/proc/self/status", "r");
  char line[256];
  int n = -1;
  if (!f) return -1;
  while (fgets(line, sizeof line, f))
    if (strncmp(line, "Threads:", 8) == 0) n = atoi(line + 8);
  fclose(f);
  return n;
}
#define M4_FD_DIR "/proc/self/fd"
#endif

/* Open descriptors in /proc/self/fd (/dev/fd on Apple, including the directory stream itself), or -1. */
static int m4_fds(void) {
  DIR *d = opendir(M4_FD_DIR);
  int n = 0;
  if (!d) return -1;
  while (readdir(d)) n++;
  closedir(d);
  return n;
}

/* Wait up to 1 s for the thread count to return to base (qemu-user retires joined host threads asynchronously). */
static int m4_settle(int base) {
  int t = m4_threads();
  for (int k = 0; k < 200 && t != base; k++) {
    usleep(5000);
    t = m4_threads();
  }
  return t;
}

/* One init -> workload -> detach -> shutdown pass; returns 1 when every result matches. */
static int m4_cycle(struct m4_api *a, int cycle, const char *dir, int t0, int f0) {
  int i = a->init();
  int64_t fan = a->fan(64), ping = a->ping(300), tim = a->timers(), tcp = a->tcp(4);
  int64_t ux = a->ux(dir, (int64_t)getpid() * 16 + cycle, 4), file = a->file(dir, (int64_t)getpid() * 16 + cycle, 4);
  int tm = m4_threads();
  int d = a->detach();
  int s = a->shutdown();
  int t1 = m4_settle(t0);
  int f1 = m4_fds();
  int ok = i == 0 && fan == 85344 && ping == 300 && tim == 1 && tcp == 5 && ux == 4 && file == 4 && d == 0 &&
           s == 0 && tm > t0 && t1 == t0 && f1 == f0;
  printf("M4:cycle=%d init=%d fan=%lld ping=%lld timers=%lld tcp=%lld ux=%lld file=%lld detach=%d shutdown=%d "
         "threads=%d/%d/%d fds=%d/%d %s\n", cycle, i, (long long)fan, (long long)ping, (long long)tim, (long long)tcp,
         (long long)ux, (long long)file, d, s, t0, tm, t1, f0, f1, ok ? "ok" : "BAD");
  fflush(stdout);
  return ok;
}

#ifdef M4_STATIC
int main(int argc, char **argv) {
  struct m4_api a = {m4_alien_lib_init, m4_alien_lib_thread_detach, m4_alien_lib_shutdown, m4_fan, m4_ping,
                     m4_tcp, m4_timers, m4_ux, m4_file};
  const char *dir = argc > 1 ? argv[1] : "/tmp";
  int t0 = m4_threads(), f0 = m4_fds();
  int ok = m4_cycle(&a, 0, dir, t0, f0);
  int again = m4_alien_lib_init();
  printf("M4:reinit=%d\n", again);
  ok = ok && again == -1;
  printf(ok ? "M4:PASS\n" : "M4:FAIL\n");
  return ok ? 0 : 1;
}
#else
/* dlsym name from lib, or exit 3 when missing. */
static void *m4_sym(void *h, const char *name) {
  void *p = dlsym(h, name);
  if (!p) {
    printf("M4:missing symbol %s\nM4:FAIL\n", name);
    exit(3);
  }
  return p;
}

int main(int argc, char **argv) {
  if (argc < 4) return 2;
  int cycles = atoi(argv[2]), ok = 1;
  int t0 = m4_threads(), f0 = m4_fds();
  for (int c = 0; c < cycles; c++) {
    void *h = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (!h) {
      printf("M4:dlopen %s\nM4:FAIL\n", dlerror());
      return 3;
    }
    struct m4_api a;
    a.init = (m4_life_fn)m4_sym(h, "m4_alien_lib_init");
    a.detach = (m4_life_fn)m4_sym(h, "m4_alien_lib_thread_detach");
    a.shutdown = (m4_life_fn)m4_sym(h, "m4_alien_lib_shutdown");
    a.fan = (m4_n_fn)m4_sym(h, "m4_fan");
    a.ping = (m4_n_fn)m4_sym(h, "m4_ping");
    a.tcp = (m4_n_fn)m4_sym(h, "m4_tcp");
    a.timers = (m4_none_fn)m4_sym(h, "m4_timers");
    a.ux = (m4_dir_fn)m4_sym(h, "m4_ux");
    a.file = (m4_dir_fn)m4_sym(h, "m4_file");
    (void)!write(1, "M4_BEGIN\n", 9);
    ok = m4_cycle(&a, c, argv[3], t0, f0) && ok;
    (void)!write(1, "M4_END\n", 7);
    dlclose(h);
  }
  printf(ok ? "M4:PASS\n" : "M4:FAIL\n");
  return ok ? 0 : 1;
}
#endif
