/* Linux timing adapter: measure the actual child process wall, user/sys CPU, and peak RSS. */
#define _GNU_SOURCE
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int fail(const char *message) { perror(message); return EXIT_FAILURE; }

static int64_t ns(struct timespec t) { return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec; }
static int64_t us(struct timeval t) { return (int64_t)t.tv_sec * 1000000 + t.tv_usec; }

int main(int argc, char **argv) {
    if (argc < 3) {
        fputs("usage: timer STATS PROGRAM [ARGS...]\n", stderr);
        return EXIT_FAILURE;
    }
    struct timespec start, end;
    if (clock_gettime(CLOCK_MONOTONIC, &start)) return fail("clock_gettime");
    pid_t child = fork();
    if (child < 0) return fail("fork");
    if (child == 0) {
        execv(argv[2], argv + 2);
        perror("execv");
        _exit(127);
    }
    int status;
    struct rusage usage;
    pid_t result;
    do { result = wait4(child, &status, 0, &usage); } while (result < 0 && errno == EINTR);
    if (result < 0) return fail("wait4");
    if (clock_gettime(CLOCK_MONOTONIC, &end)) return fail("clock_gettime");
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    if (!WIFEXITED(status)) return EXIT_FAILURE;
    if (WEXITSTATUS(status)) return WEXITSTATUS(status);
    FILE *out = fopen(argv[1], "w");
    if (!out) return fail("open stats");
    if (fprintf(out, "%lld %lld %lld %ld\n", (long long)(ns(end) - ns(start)),
                (long long)us(usage.ru_utime), (long long)us(usage.ru_stime), usage.ru_maxrss) < 0) {
        const int saved = errno;
        fclose(out);
        errno = saved;
        return fail("write stats");
    }
    if (fclose(out)) return fail("close stats");
    return EXIT_SUCCESS;
}
