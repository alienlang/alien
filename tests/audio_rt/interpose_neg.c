/* tests/audio_rt/interpose_neg.c -- minimal fortified (-O2 -D_FORTIFY_SOURCE=2) C libc probe
 * bridge for tests/audio_rt/interpose_neg_driver.aln (all 32 fortified modes + ok_forward). */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

extern int __openat_2(int, const char *, int), __openat64_2(int, const char *, int);
extern ssize_t __pread_chk(int, void *, size_t, off_t, size_t), __pread64_chk(int, void *, size_t, off64_t, size_t);
extern size_t __fread_chk(void *, size_t, size_t, size_t, FILE *), __fread_unlocked_chk(void *, size_t, size_t, size_t, FILE *);
extern int __poll_chk(struct pollfd *, nfds_t, int, size_t), __ppoll_chk(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *, size_t);

static void *volatile g_sink = NULL;
static volatile int g_int_sink = 0;
int32_t ip_neg_sink(void) { return g_int_sink; }

int32_t ip_neg_hook(int32_t act) {
  static void (*en)(void) = NULL, (*lv)(void) = NULL; static int (*in)(void) = NULL;
  if (!en) {
    void *s1 = dlsym(RTLD_DEFAULT, "adsp_rt_enter_callback"), *s2 = dlsym(RTLD_DEFAULT, "adsp_rt_leave_callback"), *s3 = dlsym(RTLD_DEFAULT, "adsp_rt_in_callback");
    memcpy(&en, &s1, sizeof(en)); memcpy(&lv, &s2, sizeof(lv)); memcpy(&in, &s3, sizeof(in));
    if (!en || !lv || !in) return -1; }
  if (act == 0) { en(); return 0; }
  return (act == 1) ? in() : (lv(), 0);
}

int32_t ip_neg_forward(int32_t argc) {
  unsigned char *p = malloc(32); if (!p) return 10; for (int i = 0; i < 32; i++) p[i] = (unsigned char)(0x5A ^ i);
  p = realloc(p, 64); if (!p) return 11;
  for (int i = 0; i < 32; i++) { if (p[i] != (unsigned char)(0x5A ^ i)) { free(p); return 21; } } free(p);
  int fd = openat(AT_FDCWD, "/dev/null", O_RDONLY); if (fd < 0) return 12;
  char tmp[8]; volatile size_t n4 = (argc > 10) ? 8u : 4u;
  if (pread(fd, tmp, n4, 0) < 0 || pread64(fd, tmp, n4, 0) < 0) return 13;
  struct pollfd pf[2] = {{fd, POLLIN, 0}, {-1, 0, 0}}; volatile nfds_t n1 = (argc > 10) ? 2u : 1u;
  struct timespec zts = {0, 0};
  if (poll(pf, n1, 0) < 0 || ppoll(pf, n1, &zts, NULL) < 0) return 15;
  close(fd);
  int fd64 = openat64(AT_FDCWD, "/dev/null", O_WRONLY); if (fd64 < 0) return 17;
  if (pwrite64(fd64, "a", 1, 0) != 1) return 18;
  close(fd64); FILE *fw = fopen("/proc/self/maps", "r"); if (!fw) return 19;
  if (fread(tmp, 1, n4, fw) == 0u || fread_unlocked(tmp, 1, n4, fw) == 0u) return 20;
  fclose(fw); return 0;
}

void ip_neg_call(int32_t op, int32_t argc, void *pre, int fd_null, int fd_w, FILE *fw) {
  pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER; char buf[16];
  volatile size_t n4 = (argc > 10) ? 16u : 4u; volatile nfds_t n1 = (argc > 10) ? 2u : 1u;
  struct pollfd fds[2] = {{fd_null, POLLIN, 0}, {-1, 0, 0}}; struct timespec zts = {0, 0};
  switch (op) {
    case 0: { volatile int acc = 0; for (int i = 0; i < 64; i++) acc += i; g_int_sink = acc; break; }
    case 2: { void *p = malloc(64); g_sink = p; if (p) ((volatile unsigned char *)p)[0] = 1; break; }
    case 3: { void *p = calloc(4, 16); g_sink = p; if (p) ((volatile unsigned char *)p)[0] = 2; break; }
    case 4: { void *p = realloc(pre, 128); g_sink = p; if (p) ((volatile unsigned char *)p)[0] = 3; break; }
    case 5: pthread_mutex_lock(&mu); pthread_mutex_unlock(&mu); break;
    case 6: { struct timespec ts = {0, 0}; clock_gettime(CLOCK_REALTIME, &ts); g_int_sink = pthread_mutex_timedlock(&mu, &ts); pthread_mutex_unlock(&mu); break; }
    case 7: { struct timespec ts = {0, 1000}; g_int_sink = nanosleep(&ts, NULL); break; }
    case 8: g_int_sink = sched_yield(); break;
    case 9: { int fd = openat(AT_FDCWD, "/dev/null", O_RDONLY); g_int_sink = fd; if (fd >= 0) close(fd); break; }
    case 10: { volatile int fl = O_RDONLY; int fd = openat(AT_FDCWD, "/dev/null", fl); g_int_sink = fd; if (fd >= 0) close(fd); break; }
    case 11: { int fd = openat64(AT_FDCWD, "/dev/null", O_RDONLY); g_int_sink = fd; if (fd >= 0) close(fd); break; }
    case 12: g_int_sink = dprintf(2, "bad=%d\n", argc); break;
    case 13: g_int_sink = (int)read(fd_null, buf, n4); break;
    case 14: g_int_sink = (int)pread(fd_null, buf, n4, 0); break;
    case 15: g_int_sink = (int)pread64(fd_null, buf, n4, 0); break;
    case 16: g_int_sink = (int)pwrite64(fd_w, "x", 1, 0); break;
    case 17: g_int_sink = (int)fread(buf, 1, n4, fw); break;
    case 18: g_int_sink = (int)fread_unlocked(buf, 1, n4, fw); break;
    case 19: g_int_sink = poll(fds, n1, 0); break;
    case 20: g_int_sink = ppoll(fds, n1, &zts, NULL); break;
    case 21: { int fd = __openat_2(AT_FDCWD, "/dev/null", O_RDONLY); g_int_sink = fd; if (fd >= 0) close(fd); break; }
    case 22: { int fd = __openat64_2(AT_FDCWD, "/dev/null", O_RDONLY); g_int_sink = fd; if (fd >= 0) close(fd); break; }
    case 23: g_int_sink = (int)__pread_chk(fd_null, buf, 4u, 0, sizeof(buf)); break;
    case 24: g_int_sink = (int)__pread64_chk(fd_null, buf, 4u, 0, sizeof(buf)); break;
    case 25: g_int_sink = (int)__fread_chk(buf, sizeof(buf), 1u, 4u, fw); break;
    case 26: g_int_sink = (int)__fread_unlocked_chk(buf, sizeof(buf), 1u, 4u, fw); break;
    case 27: g_int_sink = __poll_chk(fds, 1u, 0, sizeof(fds)); break;
    case 28: g_int_sink = __ppoll_chk(fds, 1u, &zts, NULL, sizeof(fds)); break;
    case 29: { const char msg[] = "x"; g_int_sink = (int)write(1, msg, 1); break; }
    case 30: g_int_sink = puts("bad"); break;
    case 31: g_int_sink = printf("bad=%d\n", argc); break;
    case 32: g_int_sink = fprintf(stderr, "bad=%d\n", argc); break;
    case 33: g_int_sink = putchar('x'); break;
  }
}
