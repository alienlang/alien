/* Linux timing adapter: measure wall time, user+sys CPU time, and peak RSS via wait4. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int fail(const char *message) {
    perror(message);
    return EXIT_FAILURE;
}

static int64_t ns(struct timespec t) { return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec; }
static int64_t us(struct timeval t) { return (int64_t)t.tv_sec * 1000000 + t.tv_usec; }

int main(int argc, char **argv) {
    int argi = 1;
    int allow_rc1 = 0;
    const char *stdout_path = NULL;
    while (argi < argc) {
        if (strcmp(argv[argi], "--allow-rc1") == 0) {
            allow_rc1 = 1;
            argi++;
        } else if (strcmp(argv[argi], "--stdout") == 0 && argi + 1 < argc) {
            stdout_path = argv[argi + 1];
            argi += 2;
        } else {
            break;
        }
    }
    if (argc - argi < 2) {
        fputs("usage: timer [--allow-rc1] [--stdout PATH] STATS PROGRAM [ARGS...]\n", stderr);
        return EXIT_FAILURE;
    }
    const char *stats_path = argv[argi];
    char **prog = argv + argi + 1;

    struct timespec start, end;
    if (clock_gettime(CLOCK_MONOTONIC, &start)) return fail("clock_gettime");
    pid_t child = fork();
    if (child < 0) return fail("fork");
    if (child == 0) {
        if (stdout_path) {
            int fd = open(stdout_path, O_WRONLY | O_CREAT | O_TRUNC, 0600);
            if (fd < 0) { perror("open stdout"); _exit(126); }
            if (dup2(fd, STDOUT_FILENO) < 0) { perror("dup2"); _exit(126); }
            close(fd);
        }
        execv(prog[0], prog);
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
    int rc = WEXITSTATUS(status);
    if (rc != 0 && !(allow_rc1 && rc == 1)) return rc;

    FILE *out = fopen(stats_path, "w");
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
