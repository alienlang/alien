/* tests/audio_rt/interpose_neg.c -- the fortified (-O2 -D_FORTIFY_SOURCE=2) C libc probes for
 * tests/audio_rt/interpose_neg_driver.aln, which makes every other probe call itself. Only calls whose
 * symbol the headers or the compiler pick belong here, because that rewriting is what they check.
 * Sizes and counts are volatile so that no call folds into its unchecked form. The read buffer has to
 * live here, because the headers only check a buffer whose size they can see. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/uio.h>
#include <time.h>
#include <unistd.h>
_Static_assert(sizeof(pthread_mutex_t) <= 64 && sizeof(struct timespec) == 16 && offsetof(struct timespec, tv_nsec) == 8 &&
               sizeof(struct pollfd) == 8 && offsetof(struct pollfd, events) == 4 && offsetof(struct pollfd, revents) == 6 &&
               sizeof(struct iovec) == 16 && offsetof(struct iovec, iov_len) == 8 &&
               POLLIN == 1 && CLOCK_REALTIME == 0 && AT_FDCWD == -100 && O_RDONLY == 0 && O_WRONLY == 1, "interpose_neg_driver ABI mismatch");

static char buf[16];
char *ip_neg_buf(void) { return buf; }
int32_t ip_neg_call(int32_t op, int32_t argc, int fd, FILE *fw) {
  volatile size_t n4 = (argc > 10) ? 16u : 4u; volatile nfds_t n1 = (argc > 10) ? 2u : 1u;
  volatile int fl = O_RDONLY, acc = 0; struct pollfd fds[2] = {{fd, POLLIN, 0}, {-1, 0, 0}}; struct timespec zts = {0, 0};
  switch (op) {
    case 0: for (int i = 0; i < 64; i++) acc += i; return acc;
    case 9: return openat(AT_FDCWD, "/dev/zero", O_RDONLY);
    case 10: return openat(AT_FDCWD, "/dev/zero", fl);
    case 11: return openat64(AT_FDCWD, "/dev/null", O_WRONLY);
    case 12: return dprintf(2, "bad=%d\n", argc);
    case 13: return (int32_t)read(fd, buf, n4);
    case 14: return (int32_t)pread(fd, buf, n4, 0);
    case 15: return (int32_t)pread64(fd, buf, n4, 0);
    case 17: return (int32_t)fread(buf, 1, n4, fw);
    case 18: return (int32_t)fread_unlocked(buf, 1, n4, fw);
    case 19: return poll(fds, n1, 0);
    case 20: return ppoll(fds, n1, &zts, NULL);
    case 31: return printf("bad=%d\n", argc);
    case 32: return fprintf(stderr, "bad=%d\n", argc);
    case 33: return putchar('x');
    default: return -99;
  }
}
