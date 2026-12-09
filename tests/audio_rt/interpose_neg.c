/* tests/audio_rt/interpose_neg.c -- positive, non-callback forwarding, and fortified negative
 * probes for libadsp_rt_interpose.so (docs/ALIEN-AUDIO-DSP-DESIGN.md section 6.7).
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <pthread.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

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

  /* Non-callback forwarding check for open/openat/close/malloc/realloc/free. */
  if (strcmp(mode, "ok_forward") == 0) {
    void *p = malloc(32);
    if (!p) return 10;
    p = realloc(p, 64);
    if (!p) return 11;
    free(p);
    int fd = openat(AT_FDCWD, "/dev/null", O_RDONLY);
    if (fd < 0) return 12;
    close(fd);
    return 0;
  }

  /* Pre-allocate before entering callback so realloc test specifically triggers realloc. */
  void *pre = malloc(32);
  if (!pre) return 9;
  pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;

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
    free(pre);
    return 5;
  }

  leave_cb();
  free(pre);
  return 0;
}
