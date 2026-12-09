/* tests/audio_rt/interpose_neg.c -- positive, non-callback forwarding, and fortified negative
 * probes for libadsp_rt_interpose.so (docs/ALIEN-AUDIO-DSP-DESIGN.md section 6.7).
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

extern int __openat_2(int dirfd, const char *pathname, int flags);
extern int __openat64_2(int dirfd, const char *pathname, int flags);
extern ssize_t __pread_chk(int fd, void *buf, size_t nbytes, off_t offset, size_t buflen);
extern ssize_t __pread64_chk(int fd, void *buf, size_t nbytes, off64_t offset, size_t buflen);
extern size_t __fread_chk(void *ptr, size_t ptrlen, size_t size, size_t nmemb, FILE *stream);
extern size_t __fread_unlocked_chk(void *ptr, size_t ptrlen, size_t size, size_t nmemb, FILE *stream);
extern int __poll_chk(struct pollfd *fds, nfds_t nfds, int timeout, size_t fdslen);
extern int __ppoll_chk(struct pollfd *fds, nfds_t nfds, const struct timespec *tmo_p,
                       const sigset_t *sigmask, size_t fdslen);

typedef void (*hook_fn)(void);
typedef int (*query_fn)(void);

static void *volatile g_sink = NULL;
static volatile int g_int_sink = 0;

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  const char *mode = argv[1];

  hook_fn enter_cb = NULL;
  hook_fn leave_cb = NULL;
  query_fn in_cb = NULL;
  void *s1 = dlsym(RTLD_DEFAULT, "adsp_rt_enter_callback");
  void *s2 = dlsym(RTLD_DEFAULT, "adsp_rt_leave_callback");
  void *s3 = dlsym(RTLD_DEFAULT, "adsp_rt_in_callback");
  memcpy(&enter_cb, &s1, sizeof(enter_cb));
  memcpy(&leave_cb, &s2, sizeof(leave_cb));
  memcpy(&in_cb, &s3, sizeof(in_cb));
  if (!enter_cb || !leave_cb || !in_cb) {
    fprintf(stderr, "interposer symbols not preloaded\n");
    return 3;
  }

  /* Non-callback forwarding check for alloc, openat/openat64, pread/pwrite64, fread, poll/ppoll. */
  if (strcmp(mode, "ok_forward") == 0) {
    void *p = malloc(32);
    if (!p) return 10;
    p = realloc(p, 64);
    if (!p) return 11;
    free(p);
    int fd = openat(AT_FDCWD, "/dev/null", O_RDONLY);
    if (fd < 0) return 12;
    char tmp[8];
    volatile size_t n4 = (argc > 10) ? 8u : 4u;
    if (pread(fd, tmp, n4, 0) < 0) return 13;
    if (pread64(fd, tmp, n4, 0) < 0) return 14;
    struct pollfd pf[2];
    memset(pf, 0, sizeof(pf));
    pf[0].fd = fd;
    pf[0].events = POLLIN;
    pf[1].fd = -1;
    volatile nfds_t n1 = (argc > 10) ? 2u : 1u;
    if (poll(pf, n1, 0) < 0) return 15;
    struct timespec zts = {0, 0};
    if (ppoll(pf, n1, &zts, NULL) < 0) return 16;
    close(fd);
    int fd64 = openat64(AT_FDCWD, "/dev/null", O_WRONLY);
    if (fd64 < 0) return 17;
    if (pwrite64(fd64, "a", 1, 0) != 1) return 18;
    close(fd64);
    FILE *fw = fopen("/proc/self/maps", "r");
    if (!fw) return 19;
    if (fread(tmp, 1, n4, fw) == 0u) return 20;
    if (fread_unlocked(tmp, 1, n4, fw) == 0u) return 21;
    fclose(fw);
    return 0;
  }

  /* Pre-allocate and pre-warm handles before entering callback so each probe hits its target shim. */
  void *pre = malloc(32);
  if (!pre) return 9;
  int fd_null = open("/dev/null", O_RDONLY);
  int fd_w = open("/dev/null", O_WRONLY);
  FILE *fw = fopen("/proc/self/maps", "r");
  char warm[8];
  if (fd_null < 0 || fd_w < 0 || !fw || fread(warm, 1, 1, fw) != 1u) return 8;
  pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
  char buf[16];
  volatile size_t n4 = (argc > 10) ? 16u : 4u;
  volatile nfds_t n1 = (argc > 10) ? 2u : 1u;
  struct pollfd fds[2];
  memset(fds, 0, sizeof(fds));
  fds[0].fd = fd_null;
  fds[0].events = POLLIN;
  fds[1].fd = -1;
  struct timespec zero_ts = {0, 0};

  enter_cb();
  if (!in_cb()) return 4;

  if (strcmp(mode, "ok") == 0) {
    volatile int acc = 0;
    for (int i = 0; i < 64; i++) acc += i;
    g_int_sink = acc;
  } else if (strcmp(mode, "malloc") == 0) {
    void *p = malloc(64);
    g_sink = p;
    if (p) ((volatile unsigned char *)p)[0] = 1;
  } else if (strcmp(mode, "calloc") == 0) {
    void *p = calloc(4, 16);
    g_sink = p;
    if (p) ((volatile unsigned char *)p)[0] = 2;
  } else if (strcmp(mode, "realloc") == 0) {
    void *p = realloc(pre, 128);
    g_sink = p;
    if (p) ((volatile unsigned char *)p)[0] = 3;
  } else if (strcmp(mode, "mutex") == 0) {
    pthread_mutex_lock(&mu);
    pthread_mutex_unlock(&mu);
  } else if (strcmp(mode, "mutex_timed") == 0) {
    struct timespec ts = {0, 0};
    clock_gettime(CLOCK_REALTIME, &ts);
    g_int_sink = pthread_mutex_timedlock(&mu, &ts);
    pthread_mutex_unlock(&mu);
  } else if (strcmp(mode, "sleep") == 0) {
    struct timespec ts = {0, 1000};
    g_int_sink = nanosleep(&ts, NULL);
  } else if (strcmp(mode, "yield") == 0) {
    g_int_sink = sched_yield();
  } else if (strcmp(mode, "openat") == 0) {
    int fd = openat(AT_FDCWD, "/dev/null", O_RDONLY);
    g_int_sink = fd;
    if (fd >= 0) close(fd);
  } else if (strcmp(mode, "openat_dyn") == 0) {
    volatile int fl = O_RDONLY;
    int fd = openat(AT_FDCWD, "/dev/null", fl);
    g_int_sink = fd;
    if (fd >= 0) close(fd);
  } else if (strcmp(mode, "openat64") == 0) {
    int fd = openat64(AT_FDCWD, "/dev/null", O_RDONLY);
    g_int_sink = fd;
    if (fd >= 0) close(fd);
  } else if (strcmp(mode, "dprintf") == 0) {
    g_int_sink = dprintf(2, "bad=%d\n", argc);
  } else if (strcmp(mode, "read") == 0) {
    g_int_sink = (int)read(fd_null, buf, n4);
  } else if (strcmp(mode, "pread") == 0) {
    g_int_sink = (int)pread(fd_null, buf, n4, 0);
  } else if (strcmp(mode, "pread64") == 0) {
    g_int_sink = (int)pread64(fd_null, buf, n4, 0);
  } else if (strcmp(mode, "pwrite64") == 0) {
    g_int_sink = (int)pwrite64(fd_w, "x", 1, 0);
  } else if (strcmp(mode, "fread_warm") == 0) {
    g_int_sink = (int)fread(buf, 1, n4, fw);
  } else if (strcmp(mode, "fread_unlocked_warm") == 0) {
    g_int_sink = (int)fread_unlocked(buf, 1, n4, fw);
  } else if (strcmp(mode, "poll_sized") == 0) {
    g_int_sink = poll(fds, n1, 0);
  } else if (strcmp(mode, "ppoll_sized") == 0) {
    g_int_sink = ppoll(fds, n1, &zero_ts, NULL);
  } else if (strcmp(mode, "chk_openat_2") == 0) {
    int fd = __openat_2(AT_FDCWD, "/dev/null", O_RDONLY);
    g_int_sink = fd;
    if (fd >= 0) close(fd);
  } else if (strcmp(mode, "chk_openat64_2") == 0) {
    int fd = __openat64_2(AT_FDCWD, "/dev/null", O_RDONLY);
    g_int_sink = fd;
    if (fd >= 0) close(fd);
  } else if (strcmp(mode, "chk_pread") == 0) {
    g_int_sink = (int)__pread_chk(fd_null, buf, 4u, 0, sizeof(buf));
  } else if (strcmp(mode, "chk_pread64") == 0) {
    g_int_sink = (int)__pread64_chk(fd_null, buf, 4u, 0, sizeof(buf));
  } else if (strcmp(mode, "chk_fread") == 0) {
    g_int_sink = (int)__fread_chk(buf, sizeof(buf), 1u, 4u, fw);
  } else if (strcmp(mode, "chk_fread_unlocked") == 0) {
    g_int_sink = (int)__fread_unlocked_chk(buf, sizeof(buf), 1u, 4u, fw);
  } else if (strcmp(mode, "chk_poll") == 0) {
    g_int_sink = __poll_chk(fds, 1u, 0, sizeof(fds));
  } else if (strcmp(mode, "chk_ppoll") == 0) {
    g_int_sink = __ppoll_chk(fds, 1u, &zero_ts, NULL, sizeof(fds));
  } else if (strcmp(mode, "write") == 0) {
    const char msg[] = "x";
    g_int_sink = (int)write(1, msg, 1);
  } else if (strcmp(mode, "puts") == 0) {
    g_int_sink = puts("bad");
  } else if (strcmp(mode, "printf") == 0) {
    g_int_sink = printf("bad=%d\n", argc);
  } else if (strcmp(mode, "fprintf") == 0) {
    g_int_sink = fprintf(stderr, "bad=%d\n", argc);
  } else if (strcmp(mode, "putchar") == 0) {
    g_int_sink = putchar('x');
  } else {
    leave_cb();
    fclose(fw);
    close(fd_w);
    close(fd_null);
    free(pre);
    return 5;
  }

  leave_cb();
  fclose(fw);
  close(fd_w);
  close(fd_null);
  free(pre);
  return 0;
}
