/* tests/multi_target/acr_lib_mobile/rbuf_host.c -- T host threads pump TCP echoes through one --acr --lib library
 * (rbuf_lib.aln) at once; prints RB:PASS and exits 0 only when no thread received another connection's bytes. */
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int alien_lib_init(void);
int alien_lib_shutdown(void);
int alien_lib_thread_detach(void);
int64_t rb_server(int64_t n);
int64_t rb_connect(int64_t port);
int64_t rb_pump(int64_t fd, int64_t id, int64_t n);

typedef struct { int64_t fd, id, rounds, bad; } job_t;

static void *run(void *arg) {
  job_t *j = (job_t *)arg;
  j->bad = rb_pump(j->fd, j->id, j->rounds);
  alien_lib_thread_detach();
  return 0;
}

int main(int argc, char **argv) {
  int t = argc > 1 ? atoi(argv[1]) : 4;
  int rounds = argc > 2 ? atoi(argv[2]) : 400;
  if (t < 1 || t > 26) return 2;
  if (alien_lib_init() != 0) { puts("init failed"); return 2; }
  int64_t port = rb_server(t);
  if (port <= 0) { puts("server failed"); return 2; }
  job_t jobs[26];
  pthread_t th[26];
  for (int i = 0; i < t; i++) {
    jobs[i].fd = rb_connect(port);
    jobs[i].id = i;
    jobs[i].rounds = rounds;
    jobs[i].bad = 0;
    if (jobs[i].fd < 0) { puts("connect failed"); return 2; }
  }
  for (int i = 0; i < t; i++) pthread_create(&th[i], 0, run, &jobs[i]);
  int64_t total = 0;
  int err = 0;
  for (int i = 0; i < t; i++) {
    pthread_join(th[i], 0);
    if (jobs[i].bad < 0) err = 1; else total += jobs[i].bad;
  }
  printf("RB threads=%d rounds=%d corrupted_echoes=%lld io_error=%d\n", t, rounds, (long long)total, err);
  if (total == 0 && !err) puts("RB:PASS");
  return total == 0 && !err ? 0 : 1;
}
