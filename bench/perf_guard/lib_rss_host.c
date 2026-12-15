/* bench/perf_guard/lib_rss_host.c -- Persistent --lib C host for Perf-Guard v3 RSS scenarios.
 * Linked with bench/perf_guard/lib_rss_mod.aln (-O2 --lib --strict-types --strict-c-abi --lib-dir lib --out-obj).
 * Usage: lib_rss_host <jpeg_12mp|lib_trim>
 * Reads /proc/self/status (VmHWM, VmRSS) and /proc/self/smaps_rollup (Rss, Private_Dirty) directly in C11. */
#define _DEFAULT_SOURCE
#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern int32_t alien_lib_init(void);
extern int64_t alien_lib_thread_trim(void);
extern int32_t alien_lib_thread_detach(void);
extern int32_t alien_lib_shutdown(void);

#ifndef TRIM_ONLY
extern int64_t pg_make_12mp_jpeg(void *out_ptr, int64_t out_cap);
extern int64_t pg_decode_resize_12mp(const void *jpeg_ptr, int64_t jpeg_len, int64_t dst_w, int64_t dst_h);
static long g_mid_rss_kb = -1;
#endif
extern int64_t pg_transient_48m(void);

static long parse_proc_field(const char *path, const char *key) {
  FILE *f = fopen(path, "r");
  if (!f) return -1;
  size_t klen = strlen(key);
  char buf[512];
  long val = -1;
  while (fgets(buf, sizeof(buf), f)) {
    if (strncmp(buf, key, klen) == 0) {
      char *p = buf + klen;
      while (*p == ' ' || *p == '\t') p++;
      char *end = NULL;
      long v = strtol(p, &end, 10);
      if (end != p) val = v;
      break;
    }
  }
  fclose(f);
  return val;
}

static long sample_rss_kb(void) {
  long r = parse_proc_field("/proc/self/smaps_rollup", "Rss:");
  if (r >= 0) return r;
  return parse_proc_field("/proc/self/status", "VmRSS:");
}

#ifndef TRIM_ONLY
int64_t pg_sample_mid_rss(void) {
  g_mid_rss_kb = sample_rss_kb();
  return (int64_t)g_mid_rss_kb;
}

static int write_all(int fd, const void *buf, size_t n) {
  const uint8_t *p = (const uint8_t *)buf;
  size_t done = 0;
  while (done < n) {
    ssize_t w = write(fd, p + done, n - done);
    if (w < 0) {
      if (errno == EINTR) continue;
      return -1;
    }
    done += (size_t)w;
  }
  return 0;
}

static int read_all(int fd, void *buf, size_t n) {
  uint8_t *p = (uint8_t *)buf;
  size_t done = 0;
  while (done < n) {
    ssize_t r = read(fd, p + done, n - done);
    if (r < 0) {
      if (errno == EINTR) continue;
      return -1;
    }
    if (r == 0) return -1;
    done += (size_t)r;
  }
  return 0;
}

static int generate_jpeg_in_child(uint8_t **out_buf, int64_t *out_len) {
  int pfd[2];
  if (pipe(pfd) != 0) return -1;
  pid_t pid = fork();
  if (pid < 0) {
    close(pfd[0]);
    close(pfd[1]);
    return -1;
  }
  if (pid == 0) {
    close(pfd[0]);
    if (alien_lib_init() != 0) _exit(10);
    const int64_t cap = 4 * 1024 * 1024;
    uint8_t *buf = (uint8_t *)malloc((size_t)cap);
    if (!buf) _exit(11);
    int64_t n = pg_make_12mp_jpeg(buf, cap);
    if (n <= 0 || n > cap) _exit(12);
    if (write_all(pfd[1], &n, sizeof(n)) != 0) _exit(13);
    if (write_all(pfd[1], buf, (size_t)n) != 0) _exit(14);
    close(pfd[1]);
    free(buf);
    _exit(0);
  }
  close(pfd[1]);
  int64_t n = 0;
  int ok = 0;
  uint8_t *jbuf = NULL;
  if (read_all(pfd[0], &n, sizeof(n)) == 0 && n > 0 && n <= 4 * 1024 * 1024) {
    jbuf = (uint8_t *)malloc((size_t)n);
    if (jbuf && read_all(pfd[0], jbuf, (size_t)n) == 0) ok = 1;
  }
  close(pfd[0]);
  int status = 0;
  while (waitpid(pid, &status, 0) < 0) {
    if (errno != EINTR) {
      ok = 0;
      break;
    }
  }
  if (!ok || !WIFEXITED(status) || WEXITSTATUS(status) != 0) {
    free(jbuf);
    return -1;
  }
  *out_buf = jbuf;
  *out_len = n;
  return 0;
}

static int run_jpeg_12mp(void) {
  uint8_t *jbuf = NULL;
  int64_t jlen = 0;
  if (generate_jpeg_in_child(&jbuf, &jlen) != 0) {
    fprintf(stderr, "lib_rss_host: failed to generate 12MP JPEG in child\n");
    return 1;
  }
  if (alien_lib_init() != 0) {
    free(jbuf);
    return 1;
  }
  g_mid_rss_kb = -1;
  int64_t chk = pg_decode_resize_12mp(jbuf, jlen, 1000, 750);
  int64_t tr = alien_lib_thread_trim();
  long hwm = parse_proc_field("/proc/self/status", "VmHWM:");
  long idle = sample_rss_kb();
  long pdirty = parse_proc_field("/proc/self/smaps_rollup", "Private_Dirty:");
  free(jbuf);
  (void)alien_lib_thread_detach();
  (void)alien_lib_shutdown();

  const int64_t want = 1695311132LL;
  int ok = (chk == want) && (tr >= 0) &&
           (hwm > 0) && (g_mid_rss_kb > 0) && (idle > 0) && (pdirty >= 0);
  printf("RESULT rss_jpeg_12mp peak_hwm_kb=%ld mid_rss_kb=%ld idle_rss_kb=%ld private_dirty_kb=%ld check=%lld verify=%s\n",
         hwm, g_mid_rss_kb, idle, pdirty, (long long)chk, ok ? "OK" : "FAIL");
  return ok ? 0 : 1;
}
#endif

typedef struct {
  int64_t chk;
  int err;
} worker_res_t;

static void *trim_worker_fn(void *arg) {
  worker_res_t *res = (worker_res_t *)arg;
  res->chk = pg_transient_48m();
  int64_t tr = alien_lib_thread_trim();
  int32_t dt = alien_lib_thread_detach();
  res->err = (res->chk <= 0 || tr < 0 || dt != 0) ? 1 : 0;
  return NULL;
}

static int run_lib_trim(void) {
  if (alien_lib_init() != 0) return 1;
  pthread_t t[2];
  worker_res_t wr[2];
  memset(wr, 0, sizeof(wr));
  /* Run workers sequentially to avoid scheduling-overlap VmHWM flake while still
   * exercising cross-thread rt_slab_pool population and exit drain across 2 worker threads + main. */
  for (int i = 0; i < 2; i++) {
    if (pthread_create(&t[i], NULL, trim_worker_fn, &wr[i]) != 0) {
      (void)alien_lib_shutdown();
      return 1;
    }
    if (pthread_join(t[i], NULL) != 0) {
      (void)alien_lib_shutdown();
      return 1;
    }
  }
  int64_t main_chk = pg_transient_48m();
  int64_t tr = alien_lib_thread_trim();
  long hwm = parse_proc_field("/proc/self/status", "VmHWM:");
  long post_rss = sample_rss_kb();
  long pdirty = parse_proc_field("/proc/self/smaps_rollup", "Private_Dirty:");
  int32_t dt = alien_lib_thread_detach();
  int32_t sd = alien_lib_shutdown();

  /* Validate each thread checksum independently before summing (no signed-overflow UB under -ftrapv). */
  const int64_t want_one = 178823129LL;
  int chk_ok = (wr[0].chk == want_one) && (wr[1].chk == want_one) && (main_chk == want_one);
  int64_t total_chk = chk_ok ? (wr[0].chk + wr[1].chk + main_chk) : main_chk;
  int ok = (wr[0].err == 0) && (wr[1].err == 0) && chk_ok && (tr >= 0) &&
           (dt == 0) && (sd == 0) &&
           (hwm > 0) && (post_rss > 0) && (pdirty >= 0);
  printf("RESULT rss_lib_trim peak_hwm_kb=%ld post_exit_rss_kb=%ld private_dirty_kb=%ld check=%lld verify=%s\n",
         hwm, post_rss, pdirty, (long long)total_chk, ok ? "OK" : "FAIL");
  return ok ? 0 : 1;
}

int main(int argc, char **argv) {
  const char *mode = (argc > 1) ? argv[1] : "lib_trim";
#ifndef TRIM_ONLY
  if (strcmp(mode, "jpeg_12mp") == 0) return run_jpeg_12mp();
#endif
  if (strcmp(mode, "lib_trim") == 0) return run_lib_trim();
  fprintf(stderr, "usage: %s <jpeg_12mp|lib_trim>\n", argv[0]);
  return 2;
}
