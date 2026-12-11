/* bench/os_net/baselines/smaps_probe.c -- Exact /proc/<pid>/smaps Rss/Pss probe via PTRACE_O_TRACEEXIT.
 *
 * Runs any unmodified compiled binary (static Alien ELF, C ELF, or Go ELF), stops it at
 * PTRACE_EVENT_EXIT right before kernel mm teardown, and sums /proc/<pid>/smaps Rss, Pss,
 * and anonymous rw-p GC mmap Rss in KiB.
 */
#define _GNU_SOURCE
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <unistd.h>

static int is_vma_header(const char *line) {
    return isxdigit((unsigned char)line[0]) && strchr(line, '-') != NULL;
}

static int is_anon_rw_vma(const char *line) {
    if (!strstr(line, " rw-p ")) return 0;
    const char *z = strstr(line, " 00:00 0");
    if (!z) return 0;
    const char *p = z + 8;
    while (*p == ' ' || *p == '\t') p++;
    return (*p == '\n' || *p == '\0');
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: smaps_probe <binary> [args...]\n");
        return 2;
    }
    pid_t pid = fork();
    if (pid < 0) return 2;
    if (pid == 0) {
        int dn = open("/dev/null", O_WRONLY);
        if (dn >= 0) {
            dup2(dn, STDOUT_FILENO);
            dup2(dn, STDERR_FILENO);
            close(dn);
        }
        ptrace(PTRACE_TRACEME, 0, NULL, NULL);
        raise(SIGSTOP);
        execvp(argv[1], &argv[1]);
        _exit(127);
    }
    int status = 0;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return 2;
    }
    if (ptrace(PTRACE_SETOPTIONS, pid, 0, PTRACE_O_TRACEEXIT) != 0 ||
        ptrace(PTRACE_CONT, pid, 0, 0) != 0) {
        kill(pid, SIGKILL);
        waitpid(pid, &status, 0);
        return 2;
    }

    long rss_kb = 0, pss_kb = 0, anon_rw_kb = 0;
    int exit_code = 0;
    int smaps_read = 0;
    for (;;) {
        pid_t w = waitpid(pid, &status, 0);
        if (w < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if ((status >> 8) == (SIGTRAP | (PTRACE_EVENT_EXIT << 8))) {
            char path[64];
            snprintf(path, sizeof(path), "/proc/%d/smaps", pid);
            FILE *f = fopen(path, "r");
            if (f) {
                smaps_read = 1;
                char line[512];
                int in_anon_rw = 0;
                while (fgets(line, sizeof(line), f)) {
                    if (is_vma_header(line)) {
                        in_anon_rw = is_anon_rw_vma(line);
                    } else {
                        long kb = 0;
                        if (sscanf(line, "Rss: %ld kB", &kb) == 1) {
                            rss_kb += kb;
                            if (in_anon_rw) anon_rw_kb += kb;
                        } else if (sscanf(line, "Pss: %ld kB", &kb) == 1) {
                            pss_kb += kb;
                        }
                    }
                }
                fclose(f);
            }
            ptrace(PTRACE_CONT, pid, 0, 0);
        } else if (WIFSTOPPED(status)) {
            int sig = WSTOPSIG(status);
            if (sig == SIGTRAP) sig = 0;
            ptrace(PTRACE_CONT, pid, 0, (void *)(long)sig);
        } else {
            if (WIFEXITED(status)) exit_code = WEXITSTATUS(status);
            else exit_code = 1;
            break;
        }
    }
    if (!smaps_read) return 1;
    printf("{\"exit_code\":%d,\"rss_kb\":%ld,\"pss_kb\":%ld,\"anon_rw_kb\":%ld}\n",
           exit_code, rss_kb, pss_kb, anon_rw_kb);
    return 0;
}
