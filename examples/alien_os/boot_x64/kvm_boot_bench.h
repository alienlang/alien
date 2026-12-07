/* Private host header for kvm_boot.c: cold-boot and warm-VM benchmarks & Linux baselines.
 *
 * Included by kvm_boot.c after the VM run loop and warm checkpoint engine.
 *
 * Cold-boot mode (--bench-boot): measures 31 fresh AlienOS KVM VMs from before
 * open("/dev/kvm") through exact "AlienOS x86-64 blk=ok\nos> " (banner) and
 * first "ps\n" through exact "ps active=0\nos> " (ps), alongside Linux
 * posix_spawn, fork+exec, util-linux `unshare --user --map-root-user --mount
 * --pid --fork`, and raw `clone(CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID)`.
 *
 * Warm mode adds full PVH, selective pre-banner, and selective ready replay.
 * Each checkpoint owns a reusable VM; the isolation audit is outside timing.
 * --bench combines cold and warm measurements in one report.
 *
 * CPU pinning: pins to CPUs {12, 13} whenever both are in the allowed
 * affinity mask, otherwise to the two lowest allowed CPUs, and records the
 * chosen pair (meta.cpu_set, meta.cpu_set_fallback). With fewer than two
 * allowed CPUs, or a denied sched_setaffinity, it prints [SKIP] and returns 77
 * without publishing unpinned numbers.
 *
 * The optional namespace arms may be downgraded to "skipped" only during the
 * untimed warmup; a namespace failure in a measured round is a hard error.
 */
#ifndef ALIEN_OS_KVM_BOOT_BENCH_H
#define ALIEN_OS_KVM_BOOT_BENCH_H

#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

#define BENCH_RUNS 31u
#define BENCH_WARMUP 1u
#define BENCH_CPU_A 12
#define BENCH_CPU_B 13
#define BENCH_READY_STR "ready\n"
#define BENCH_READY_LEN 6u

typedef struct {
    int ok;
    char skip_reason[96];
    uint64_t samples[BENCH_RUNS];
    uint64_t min_ns;
    uint64_t median_ns;
    uint64_t p95_ns;
    uint64_t p99_ns;
    uint64_t max_ns;
    double mean_ns;
} BenchArm;

typedef struct {
    BenchArm vm_banner, vm_ps, vm_ps_delta;
    BenchArm warm_banner, warm_ps, warm_ps_delta;
    BenchArm dirty_banner, dirty_ps, dirty_reset;
    BenchArm lin_spawn, lin_fork, lin_unshare_cli, lin_clone_ns;
    unsigned warm_verified_rounds, warm_restored_pages_max;
    uint32_t warm_msr_count;
} BenchSuiteArms;

static int bench_cmp_u64(const void *a, const void *b) {
    uint64_t va = *(const uint64_t *)a;
    uint64_t vb = *(const uint64_t *)b;
    return (va > vb) - (va < vb);
}

static uint64_t bench_nearest_rank(const uint64_t *sorted, size_t n, size_t pct) {
    size_t rank = (pct * n + 99u) / 100u;
    if (rank == 0) rank = 1u;
    if (rank > n) rank = n;
    return sorted[rank - 1u];
}

static void bench_compute_stats(BenchArm *arm) {
    uint64_t sorted[BENCH_RUNS];
    memcpy(sorted, arm->samples, sizeof sorted);
    qsort(sorted, BENCH_RUNS, sizeof sorted[0], bench_cmp_u64);
    double sum = 0.0;
    for (size_t i = 0; i < BENCH_RUNS; ++i) sum += (double)sorted[i];
    arm->min_ns = sorted[0];
    arm->median_ns = bench_nearest_rank(sorted, BENCH_RUNS, 50u);
    arm->p95_ns = bench_nearest_rank(sorted, BENCH_RUNS, 95u);
    arm->p99_ns = bench_nearest_rank(sorted, BENCH_RUNS, 99u);
    arm->max_ns = sorted[BENCH_RUNS - 1u];
    arm->mean_ns = sum / (double)BENCH_RUNS;
}

/* Prefers CPUs 12,13; otherwise takes the two lowest CPUs this process may run on. */
static int bench_pin_cpus(int cpus[2], int *fallback, char *skip_reason, size_t skip_sz) {
    skip_reason[0] = '\0';
    cpu_set_t cur;
    CPU_ZERO(&cur);
    if (sched_getaffinity(0, sizeof cur, &cur) != 0) {
        snprintf(skip_reason, skip_sz, "sched_getaffinity failed");
        return -1;
    }
    cpus[0] = cpus[1] = -1;
    *fallback = !CPU_ISSET(BENCH_CPU_A, &cur) || !CPU_ISSET(BENCH_CPU_B, &cur);
    if (!*fallback) {
        cpus[0] = BENCH_CPU_A;
        cpus[1] = BENCH_CPU_B;
    } else {
        for (int c = 0, n = 0; c < CPU_SETSIZE && n < 2; ++c) {
            if (CPU_ISSET(c, &cur)) cpus[n++] = c;
        }
        if (cpus[1] < 0) {
            snprintf(skip_reason, skip_sz, "fewer than 2 CPUs in the allowed affinity mask");
            return -1;
        }
    }
    cpu_set_t want;
    CPU_ZERO(&want);
    CPU_SET(cpus[0], &want);
    CPU_SET(cpus[1], &want);
    if (sched_setaffinity(0, sizeof want, &want) != 0) {
        snprintf(skip_reason, skip_sz, "sched_setaffinity(%d,%d) denied", cpus[0], cpus[1]);
        return -1;
    }
    return 0;
}

static const char *bench_find_unshare_bin(void) {
    static const char *const candidates[] = {"/usr/bin/unshare", "/bin/unshare", "/usr/local/bin/unshare"};
    for (size_t i = 0; i < sizeof(candidates) / sizeof(candidates[0]); ++i) {
        if (access(candidates[i], X_OK) == 0) return candidates[i];
    }
    return NULL;
}

/* Linux /proc/self/{setgroups,uid_map,gid_map} require one write() at offset 0; fail closed on short write.
 * An empty map (a failed snprintf) would leave the namespace unmapped, so it is rejected up front. */
static int bench_write_proc_file(const char *path, const char *buf, size_t len, int allow_enoent) {
    if (len == 0u) {
        errno = EINVAL;
        return -1;
    }
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return (allow_enoent && errno == ENOENT) ? 0 : -1;
    ssize_t n;
    do {
        n = write(fd, buf, len);
    } while (n < 0 && errno == EINTR);
    int saved = errno;
    close(fd);
    errno = saved;
    return (n == (ssize_t)len) ? 0 : -1;
}

static int bench_read_ready(int fd, uint64_t *out_t1) {
    char buf[BENCH_READY_LEN];
    size_t got = 0;
    while (got < BENCH_READY_LEN) {
        ssize_t n = read(fd, buf + got, BENCH_READY_LEN - got);
        if (n < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (n == 0) return -1;
        got += (size_t)n;
    }
    *out_t1 = monotonic_ns();
    if (memcmp(buf, BENCH_READY_STR, BENCH_READY_LEN) != 0) return -1;

    /* Confirm no extra trailing bytes (outside timing, bounded so a hung child cannot block forever). */
    struct pollfd pfd = {.fd = fd, .events = POLLIN | POLLHUP};
    int prc;
    do {
        prc = poll(&pfd, 1u, 5000);
    } while (prc < 0 && errno == EINTR);
    if (prc <= 0) return -1;
    char extra;
    ssize_t tail;
    do {
        tail = read(fd, &extra, 1u);
    } while (tail < 0 && errno == EINTR);
    if (tail != 0) return -1;
    return 0;
}

static int bench_wait_child_status(pid_t pid, int *out_status) {
    int status = 0;
    pid_t w;
    do {
        w = waitpid(pid, &status, 0);
    } while (w < 0 && errno == EINTR);
    if (w != pid) return -1;
    *out_status = status;
    return 0;
}

static int bench_spawn_argv(const char *exec_path, char *const argv_child[], uint64_t *out_ns,
                            int *out_exit_code) {
    char *const envp_child[] = {NULL};
    *out_exit_code = -1;

    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;

    posix_spawn_file_actions_t fa;
    if (posix_spawn_file_actions_init(&fa) != 0) {
        close(pfd[0]);
        close(pfd[1]);
        return -1;
    }
    int fa_err = 0;
    if (pfd[1] == STDOUT_FILENO) {
        if (fcntl(pfd[1], F_SETFD, 0) != 0) fa_err = 1;
    } else {
        if (posix_spawn_file_actions_adddup2(&fa, pfd[1], STDOUT_FILENO) != 0) fa_err = 1;
    }
    pid_t pid = -1;
    int sp = fa_err ? -1 : posix_spawn(&pid, exec_path, &fa, NULL, argv_child, envp_child);
    close(pfd[1]);
    if (sp != 0) {
        close(pfd[0]);
        posix_spawn_file_actions_destroy(&fa);
        return -1;
    }

    uint64_t t1 = 0;
    int r_ok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    posix_spawn_file_actions_destroy(&fa);
    if (r_ok != 0) (void)kill(pid, SIGKILL);

    int status = 0;
    if (bench_wait_child_status(pid, &status) != 0) return -1;
    if (WIFEXITED(status)) *out_exit_code = WEXITSTATUS(status);
    if (r_ok != 0 || *out_exit_code != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

static int bench_run_posix_spawn(const char *baseline_path, uint64_t *out_ns) {
    char *const argv_child[] = {(char *)(uintptr_t)baseline_path, NULL};
    int code = -1;
    return bench_spawn_argv(baseline_path, argv_child, out_ns, &code);
}

/* Returns 0 on success, 1 if unshare CLI / userns unavailable, -1 on unexpected error. */
static int bench_run_unshare_cli(const char *unshare_path, const char *baseline_path,
                                 uint64_t *out_ns) {
    char *const argv_child[] = {
        (char *)(uintptr_t)unshare_path,
        (char *)(uintptr_t)"--user",
        (char *)(uintptr_t)"--map-root-user",
        (char *)(uintptr_t)"--mount",
        (char *)(uintptr_t)"--pid",
        (char *)(uintptr_t)"--fork",
        (char *)(uintptr_t)baseline_path,
        NULL,
    };
    int code = -1;
    if (bench_spawn_argv(unshare_path, argv_child, out_ns, &code) == 0) return 0;
    /* util-linux unshare exits 1 when user/mount/pid namespace creation is denied. */
    return (code == 1) ? 1 : -1;
}

static int bench_run_fork_exec(const char *baseline_path, uint64_t *out_ns) {
    char *const argv_child[] = {(char *)(uintptr_t)baseline_path, NULL};
    char *const envp_child[] = {NULL};

    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;

    pid_t pid = fork();
    if (pid < 0) {
        close(pfd[0]);
        close(pfd[1]);
        return -1;
    }
    if (pid == 0) {
        if (pfd[1] == STDOUT_FILENO) {
            if (fcntl(STDOUT_FILENO, F_SETFD, 0) != 0) _exit(126);
        } else {
            if (dup2(pfd[1], STDOUT_FILENO) < 0) _exit(126);
        }
        execve(baseline_path, argv_child, envp_child);
        _exit(127);
    }

    close(pfd[1]);
    uint64_t t1 = 0;
    int r_ok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    if (r_ok != 0) (void)kill(pid, SIGKILL);

    int status = 0;
    if (bench_wait_child_status(pid, &status) != 0) return -1;
    if (r_ok != 0 || !WIFEXITED(status) || WEXITSTATUS(status) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

typedef struct {
    char uid_map[64];
    size_t uid_len;
    char gid_map[64];
    size_t gid_len;
} UnshareMaps;

static void bench_init_unshare_maps(UnshareMaps *m) {
    int un = snprintf(m->uid_map, sizeof m->uid_map, "0 %u 1\n", (unsigned)geteuid());
    int gn = snprintf(m->gid_map, sizeof m->gid_map, "0 %u 1\n", (unsigned)getegid());
    m->uid_len = (un > 0 && (size_t)un < sizeof m->uid_map) ? (size_t)un : 0u;
    m->gid_len = (gn > 0 && (size_t)gn < sizeof m->gid_map) ? (size_t)gn : 0u;
}

/* Returns 0 on success, 1 if user/mount/pid namespaces are denied/unsupported, -1 on error. */
static int bench_run_clone_ns(const char *baseline_path, const UnshareMaps *maps, uint64_t *out_ns) {
    char *const argv_child[] = {(char *)(uintptr_t)baseline_path, NULL};
    char *const envp_child[] = {NULL};
    unsigned long flags =
        (unsigned long)(CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID | SIGCHLD);

    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;

    long raw = syscall(SYS_clone, flags, (void *)0, (void *)0, (void *)0, 0UL);
    if (raw < 0) {
        int err = errno;
        close(pfd[0]);
        close(pfd[1]);
        if (err == EPERM || err == EACCES || err == EINVAL || err == ENOSYS || err == EUSERS)
            return 1;
        return -1;
    }
    if (raw == 0) {
        if (bench_write_proc_file("/proc/self/setgroups", "deny", 4u, 1) != 0) _exit(125);
        if (bench_write_proc_file("/proc/self/uid_map", maps->uid_map, maps->uid_len, 0) != 0) _exit(125);
        if (bench_write_proc_file("/proc/self/gid_map", maps->gid_map, maps->gid_len, 0) != 0) _exit(125);
        if (pfd[1] == STDOUT_FILENO) {
            if (fcntl(STDOUT_FILENO, F_SETFD, 0) != 0) _exit(126);
        } else {
            if (dup2(pfd[1], STDOUT_FILENO) < 0) _exit(126);
        }
        execve(baseline_path, argv_child, envp_child);
        _exit(127);
    }

    pid_t pid = (pid_t)raw;
    close(pfd[1]);
    uint64_t t1 = 0;
    int r_ok = bench_read_ready(pfd[0], &t1);
    close(pfd[0]);
    if (r_ok != 0) (void)kill(pid, SIGKILL);

    int status = 0;
    if (bench_wait_child_status(pid, &status) != 0) return -1;
    if (WIFEXITED(status) && WEXITSTATUS(status) == 125) return 1;
    if (r_ok != 0 || !WIFEXITED(status) || WEXITSTATUS(status) != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

static void bench_json_str(FILE *f, const char *s) {
    fputc('"', f);
    for (; *s != '\0'; ++s) {
        unsigned char c = (unsigned char)*s;
        if (c == '"') fputs("\\\"", f);
        else if (c == '\\') fputs("\\\\", f);
        else if (c == '\n') fputs("\\n", f);
        else if (c == '\r') fputs("\\r", f);
        else if (c == '\t') fputs("\\t", f);
        else if (c < 0x20u) fprintf(f, "\\u%04x", (unsigned)c);
        else fputc((int)c, f);
    }
    fputc('"', f);
}

static void bench_get_host_meta(char *kernel_buf, size_t kernel_sz, char *cpu_buf, size_t cpu_sz) {
    snprintf(kernel_buf, kernel_sz, "unknown");
    snprintf(cpu_buf, cpu_sz, "unknown");

    struct utsname u;
    if (uname(&u) == 0) {
        /* Keep strictly public numeric major.minor[.patch] (strip any build flavor/hash). */
        unsigned maj = 0, min = 0, pat = 0;
        int n = sscanf(u.release, "%u.%u.%u", &maj, &min, &pat);
        if (n == 3) snprintf(kernel_buf, kernel_sz, "%s %u.%u.%u", u.sysname, maj, min, pat);
        else if (n == 2) snprintf(kernel_buf, kernel_sz, "%s %u.%u", u.sysname, maj, min);
        else snprintf(kernel_buf, kernel_sz, "%s", u.sysname);
    }

    FILE *f = fopen("/proc/cpuinfo", "r");
    if (f != NULL) {
        char line[512];
        while (fgets(line, sizeof line, f) != NULL) {
            if (strncmp(line, "model name", 10u) == 0) {
                char *c = strchr(line, ':');
                if (c != NULL) {
                    ++c;
                    while (*c == ' ' || *c == '\t') ++c;
                    size_t len = strcspn(c, "\r\n");
                    while (len > 0 && (c[len - 1u] == ' ' || c[len - 1u] == '\t')) --len;
                    snprintf(cpu_buf, cpu_sz, "%.*s", (int)len, c);
                }
                break;
            }
        }
        fclose(f);
    }
}

static void bench_write_arm_json(FILE *f, const char *name, const char *scope,
                                 const BenchArm *arm, int *need_comma) {
    if (*need_comma) fputs(",\n", f);
    *need_comma = 1;
    fprintf(f, "    \"%s\": {\n", name);
    fputs("      \"timing_scope\": ", f);
    bench_json_str(f, scope);
    fputs(",\n", f);
    if (!arm->ok) {
        fputs("      \"status\": \"skipped\",\n      \"skip_reason\": ", f);
        bench_json_str(f, arm->skip_reason);
        fputs("\n    }", f);
        return;
    }
    fprintf(f,
            "      \"status\": \"ok\",\n"
            "      \"runs\": %u,\n"
            "      \"min_ns\": %" PRIu64 ",\n"
            "      \"median_ns\": %" PRIu64 ",\n"
            "      \"p95_ns\": %" PRIu64 ",\n"
            "      \"p99_ns\": %" PRIu64 ",\n"
            "      \"max_ns\": %" PRIu64 ",\n"
            "      \"mean_ns\": %.1f,\n"
            "      \"samples_ns\": [",
            BENCH_RUNS, arm->min_ns, arm->median_ns, arm->p95_ns, arm->p99_ns, arm->max_ns, arm->mean_ns);
    for (size_t i = 0; i < BENCH_RUNS; ++i) {
        fprintf(f, "%s%" PRIu64, i == 0 ? "" : ", ", arm->samples[i]);
    }
    fputs("]\n    }", f);
}

static int bench_report_aliases_disk(const char *disk_path, const char *json_path);

static int bench_write_json(const char *kernel_path, const char *disk_path, const char *json_path,
                            const int cpus[2], int cpu_fallback, uint64_t disk_bytes,
                            int do_cold, int do_warm, int has_baseline, const BenchSuiteArms *arms) {
    char kernel_buf[128], cpu_buf[256];
    bench_get_host_meta(kernel_buf, sizeof kernel_buf, cpu_buf, sizeof cpu_buf);

    /* Atomic publish via sibling temp file so interrupted runs never leave partial JSON. */
    size_t plen = strlen(json_path);
    char *tmp_path = (char *)malloc(plen + sizeof ".tmp.XXXXXX");
    if (tmp_path == NULL) return -1;
    snprintf(tmp_path, plen + sizeof ".tmp.XXXXXX", "%s.tmp.XXXXXX", json_path);
    int fd = mkostemp(tmp_path, O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open temp json output '%s': %s\n", tmp_path, strerror(errno));
        free(tmp_path);
        return -1;
    }
    FILE *f = fdopen(fd, "w");
    if (f == NULL) {
        fprintf(stderr, "kvm_boot: fdopen temp json output '%s': %s\n", tmp_path, strerror(errno));
        close(fd);
        (void)unlink(tmp_path);
        free(tmp_path);
        return -1;
    }
    fputs("{\n", f);
    fputs("  \"schema\": \"alien-os-kvm-boot-bench/1\",\n", f);
    fprintf(f, "  \"runs\": %u,\n", BENCH_RUNS);
    fprintf(f, "  \"warmup\": %u,\n", BENCH_WARMUP);
    fputs("  \"percentile_method\": \"nearest-rank\",\n", f);
    fputs("  \"units\": \"ns\",\n", f);
    fputs("  \"clock\": \"CLOCK_MONOTONIC_RAW\",\n", f);
    fputs("  \"meta\": {\n", f);
    fputs("    \"kernel\": ", f);
    bench_json_str(f, kernel_buf);
    fputs(",\n    \"cpu_model\": ", f);
    bench_json_str(f, cpu_buf);
    fputs(",\n    \"pinned\": true,\n", f);
    fprintf(f, "    \"cpu_set\": [%d, %d],\n", cpus[0], cpus[1]);
    fprintf(f, "    \"cpu_set_fallback\": %s,\n", cpu_fallback ? "true" : "false");
    fputs("    \"pin_skip_reason\": null,\n", f);
    fprintf(f, "    \"guest_ram_bytes\": %" PRIu64 ",\n", (uint64_t)GUEST_RAM_SIZE);
    fprintf(f, "    \"disk_bytes\": %" PRIu64 ",\n", disk_bytes);
    fputs("    \"serial_transport\": \"pvh-packed-com1\",\n", f);
    fputs("    \"banner\": ", f);
    bench_json_str(f, BOOT_BANNER_STR);
    fputs(",\n    \"ps_reply\": ", f);
    bench_json_str(f, BOOT_PS_REPLY_STR);
    fputs(",\n    \"baseline_reply\": ", f);
    bench_json_str(f, BENCH_READY_STR);
    if (do_warm) {
        fputs(",\n    \"warm_witness\": \"ring0-ring3-alienfs-read-only\",\n", f);
        fprintf(f, "    \"warm_verified_rounds\": %u,\n", arms->warm_verified_rounds);
        fputs("    \"warm_dirty_slots\": 3,\n", f);
        fprintf(f, "    \"warm_msr_count\": %u,\n", arms->warm_msr_count);
        fprintf(f, "    \"warm_restored_pages_max\": %u", arms->warm_restored_pages_max);
    }
    fputs("\n  },\n", f);
    fputs("  \"results\": {\n", f);
    int need_comma = 0;
    if (do_cold) {
        bench_write_arm_json(f, "alienos_kvm_banner", "host-open-to-banner", &arms->vm_banner, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_ps", "host-open-to-ps", &arms->vm_ps, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_ps_delta", "banner-to-ps", &arms->vm_ps_delta, &need_comma);
    }
    if (do_warm) {
        bench_write_arm_json(f, "alienos_kvm_warm_banner", "reset-to-banner", &arms->warm_banner, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_warm_ps", "reset-to-ps", &arms->warm_ps, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_warm_ps_delta", "banner-to-ps", &arms->warm_ps_delta, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_warm_dirty_banner", "pre-banner-reset-to-banner", &arms->dirty_banner, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_warm_dirty_ps", "ready-reset-to-ps", &arms->dirty_ps, &need_comma);
        bench_write_arm_json(f, "alienos_kvm_warm_dirty_reset", "ready-reset", &arms->dirty_reset, &need_comma);
    }
    if (has_baseline) {
        bench_write_arm_json(f, "linux_posix_spawn", "spawn-to-ready", &arms->lin_spawn, &need_comma);
        bench_write_arm_json(f, "linux_fork_exec", "fork-to-ready", &arms->lin_fork, &need_comma);
        bench_write_arm_json(f, "linux_unshare_user_mnt_pid", "unshare-launch-to-ready", &arms->lin_unshare_cli, &need_comma);
        bench_write_arm_json(f, "linux_clone_user_mnt_pid", "clone-to-ready", &arms->lin_clone_ns, &need_comma);
    }
    fputs("\n  }\n}\n", f);

    int err = ferror(f);
    if (fclose(f) != 0 || err != 0) {
        fprintf(stderr, "kvm_boot: write json output '%s' failed\n", json_path);
        (void)unlink(tmp_path);
        free(tmp_path);
        return -1;
    }
    if ((do_warm && bench_report_aliases_disk(disk_path, json_path)) ||
        bench_report_aliases_disk(kernel_path, json_path)) {
        fprintf(stderr, "kvm_boot: benchmark input and JSON destination must be distinct\n");
        (void)unlink(tmp_path);
        free(tmp_path);
        return -1;
    }
    if (rename(tmp_path, json_path) != 0) {
        fprintf(stderr, "kvm_boot: rename json output '%s': %s\n", json_path, strerror(errno));
        (void)unlink(tmp_path);
        free(tmp_path);
        return -1;
    }
    free(tmp_path);
    return 0;
}

static void bench_print_row(const char *label, const BenchArm *arm) {
    if (!arm->ok) {
        printf("  %-28s [SKIP] %s\n", label, arm->skip_reason);
        return;
    }
    printf("  %-28s median=%8.1f us  p95=%8.1f us  p99=%8.1f us  min=%8.1f us  max=%8.1f us\n",
           label, (double)arm->median_ns / 1000.0, (double)arm->p95_ns / 1000.0,
           (double)arm->p99_ns / 1000.0, (double)arm->min_ns / 1000.0,
           (double)arm->max_ns / 1000.0);
}

static int bench_run_cold_warmup(const char *kernel_path, const char *disk_path,
                                 const char *baseline_path, const char *unshare_bin,
                                 const UnshareMaps *maps, int do_cold, int do_warm, int has_baseline,
                                 BenchSuiteArms *arms, uint64_t *disk_bytes) {
    for (unsigned w = 0; w < BENCH_WARMUP; ++w) {
        uint64_t b_ns = 0, p_ns = 0, d_ns = 0, dummy = 0;
        if (do_cold) {
            int rc = vm_boot_bench_one(kernel_path, disk_path, do_warm, &b_ns, &p_ns, &d_ns, disk_bytes);
            if (rc != 0) return rc;
        }
        if (!has_baseline) continue;
        if (bench_run_posix_spawn(baseline_path, &dummy) != 0) {
            fprintf(stderr, "kvm_boot: linux posix_spawn warmup failed\n");
            return 1;
        }
        if (bench_run_fork_exec(baseline_path, &dummy) != 0) {
            fprintf(stderr, "kvm_boot: linux fork-exec warmup failed\n");
            return 1;
        }
        if (arms->lin_unshare_cli.ok) {
            int urc = bench_run_unshare_cli(unshare_bin, baseline_path, &dummy);
            if (urc == 1) {
                arms->lin_unshare_cli.ok = 0;
                snprintf(arms->lin_unshare_cli.skip_reason, sizeof arms->lin_unshare_cli.skip_reason,
                         "unshare user/mount/pid unavailable");
            } else if (urc != 0) {
                fprintf(stderr, "kvm_boot: linux unshare CLI warmup failed\n");
                return 1;
            }
        }
        if (arms->lin_clone_ns.ok) {
            int crc = bench_run_clone_ns(baseline_path, maps, &dummy);
            if (crc == 1) {
                arms->lin_clone_ns.ok = 0;
                snprintf(arms->lin_clone_ns.skip_reason, sizeof arms->lin_clone_ns.skip_reason,
                         "unprivileged user/mount/pid namespaces unavailable");
            } else if (crc != 0) {
                fprintf(stderr, "kvm_boot: linux clone namespace warmup failed\n");
                return 1;
            }
        }
    }
    return 0;
}

static int bench_run_samples(const char *kernel_path, const char *disk_path,
                             const char *baseline_path, const char *unshare_bin,
                             const UnshareMaps *maps, int do_cold, int has_baseline,
                             WarmVm *warm, BenchSuiteArms *arms, uint64_t *disk_bytes) {
    /* Keep the cold-only rotation, or add warm reset to the same rotated schedule.
     * Once measurement starts every failure is fatal rather than dropping a sample. */
    size_t n_arms = 5u + (warm == NULL ? 0u : WARM_NMODES);
    for (size_t r = 0; r < BENCH_RUNS; ++r) {
        for (size_t j = 0; j < n_arms; ++j) {
            size_t arm = (r + j) % n_arms;
            if (arm == 0u && do_cold) {
                uint64_t b_ns = 0, p_ns = 0, d_ns = 0;
                if (vm_boot_bench_one(kernel_path, disk_path, warm != NULL, &b_ns, &p_ns, &d_ns, disk_bytes) != 0) {
                    fprintf(stderr, "kvm_boot: AlienOS VM boot failed at run %zu\n", r);
                    return 1;
                }
                arms->vm_banner.samples[r] = b_ns;
                arms->vm_ps.samples[r] = p_ns;
                arms->vm_ps_delta.samples[r] = d_ns;
            } else if (arm == 1u && has_baseline) {
                if (bench_run_posix_spawn(baseline_path, &arms->lin_spawn.samples[r]) != 0) {
                    fprintf(stderr, "kvm_boot: linux posix_spawn failed at run %zu\n", r);
                    return 1;
                }
            } else if (arm == 2u && has_baseline) {
                if (bench_run_fork_exec(baseline_path, &arms->lin_fork.samples[r]) != 0) {
                    fprintf(stderr, "kvm_boot: linux fork-exec failed at run %zu\n", r);
                    return 1;
                }
            } else if (arm == 3u && has_baseline && arms->lin_unshare_cli.ok) {
                if (bench_run_unshare_cli(unshare_bin, baseline_path, &arms->lin_unshare_cli.samples[r]) != 0) {
                    fprintf(stderr, "kvm_boot: linux unshare CLI failed at run %zu\n", r);
                    return 1;
                }
            } else if (arm == 4u && has_baseline && arms->lin_clone_ns.ok) {
                if (bench_run_clone_ns(baseline_path, maps, &arms->lin_clone_ns.samples[r]) != 0) {
                    fprintf(stderr, "kvm_boot: linux clone namespace failed at run %zu\n", r);
                    return 1;
                }
            } else if (arm >= 5u) {
                WarmVm *vm = &warm[arm - 5u];
                WarmSample s;
                if (vm_warm_round(vm, &s) != 0) {
                    fprintf(stderr, "kvm_boot: warm checkpoint %d failed at run %zu\n", (int)vm->mode, r);
                    return 1;
                }
                if (vm->mode == WARM_PVH) {
                    arms->warm_banner.samples[r] = s.banner_ns;
                    arms->warm_ps.samples[r] = s.ps_ns;
                    arms->warm_ps_delta.samples[r] = s.ps_ns - s.banner_ns;
                } else if (vm->mode == WARM_PRE_BANNER) {
                    arms->dirty_banner.samples[r] = s.banner_ns;
                } else {
                    arms->dirty_ps.samples[r] = s.ps_ns;
                    arms->dirty_reset.samples[r] = s.reset_ns;
                }
            }
        }
    }
    return 0;
}

/* Keep MSR SET probes on a disposable VM with the same warm CPUID policy. */
static int bench_warm_plan(const char *kernel, const char *disk, WarmMsrs *plan) {
    static const VmQuirks none;
    Vm probe;
    ElfImage elf = {0};
    int rc = vm_create(&probe, kernel, disk, COM1_MODE_BENCH, NULL, 0u, &none, &elf, 1);
    if (rc == 0) {
        rc = warm_msr_discover(&probe, plan) == 0 ? 0 : 1;
        vm_destroy(&probe);
    }
    elf64_image_destroy(&elf);
    return rc;
}

static int bench_warmup_vms(WarmVm warm[WARM_NMODES], const char *kernel, const char *disk,
                            int allow_tsc_direct, uint64_t *disk_bytes, BenchSuiteArms *arms) {
    WarmMsrs plan;
    int rc = bench_warm_plan(kernel, disk, &plan);
    if (rc != 0) return rc;
    arms->warm_msr_count = plan.nmsrs;
    for (int i = 0; i < WARM_NMODES; ++i) {
        rc = vm_warm_init(&warm[i], kernel, disk, (WarmMode)i, &plan, allow_tsc_direct);
        if (rc != 0) {
            while (i > 0) vm_warm_destroy(&warm[--i]);
            return rc;
        }
    }
    *disk_bytes = warm[WARM_PVH].vm.disk_size;
    for (int i = 0; i < WARM_NMODES; ++i) {
        for (unsigned j = 0; j < BENCH_WARMUP; ++j) {
            WarmSample ignored;
            if (vm_warm_round(&warm[i], &ignored) != 0) {
                fprintf(stderr, "kvm_boot: warmup failed at checkpoint %d\n", i);
                for (int k = 0; k < WARM_NMODES; ++k) vm_warm_destroy(&warm[k]);
                return 1;
            }
        }
    }
    return 0;
}

static void bench_print_summary(const int cpus[2], int cpu_fallback, int do_cold, int do_warm,
                                int has_baseline, const BenchSuiteArms *arms) {
    const char *mode_label = (do_cold && do_warm) ? "cold+warm boot" : (do_warm ? "warm-boot" : "cold-boot");
    printf("AlienOS KVM %s benchmark (%u runs, nearest-rank p99, pin=%d,%d%s):\n", mode_label,
           BENCH_RUNS, cpus[0], cpus[1], cpu_fallback ? " fallback" : "");
    if (do_cold) {
        bench_print_row("alienos_kvm_banner", &arms->vm_banner);
        bench_print_row("alienos_kvm_ps", &arms->vm_ps);
        bench_print_row("alienos_kvm_ps_delta", &arms->vm_ps_delta);
    }
    if (do_warm) {
        bench_print_row("alienos_kvm_warm_banner", &arms->warm_banner);
        bench_print_row("alienos_kvm_warm_ps", &arms->warm_ps);
        bench_print_row("alienos_kvm_warm_ps_delta", &arms->warm_ps_delta);
        bench_print_row("alienos_kvm_warm_dirty_banner", &arms->dirty_banner);
        bench_print_row("alienos_kvm_warm_dirty_ps", &arms->dirty_ps);
        bench_print_row("alienos_kvm_warm_dirty_reset", &arms->dirty_reset);
        printf("  [PASS] warm isolation: %u audited rounds; %u MSRs; at most %u/%u pages restored per hybrid reset\n",
               arms->warm_verified_rounds, arms->warm_msr_count, arms->warm_restored_pages_max, (unsigned)GUEST_PAGES);
    }
    if (has_baseline) {
        bench_print_row("linux_posix_spawn", &arms->lin_spawn);
        bench_print_row("linux_fork_exec", &arms->lin_fork);
        bench_print_row("linux_unshare_user_mnt_pid", &arms->lin_unshare_cli);
        bench_print_row("linux_clone_user_mnt_pid", &arms->lin_clone_ns);
    }
}

/* Refuse a report destination that would replace the warm VM's backing file. */
static int bench_report_aliases_disk(const char *disk_path, const char *json_path) {
    struct stat disk, json;
    return strcmp(disk_path, json_path) == 0 ||
           (stat(disk_path, &disk) == 0 && stat(json_path, &json) == 0 &&
            disk.st_dev == json.st_dev && disk.st_ino == json.st_ino);
}

static int run_bench_suite(const char *kernel_path, const char *disk_path, const char *baseline_path,
                           const char *json_path, int do_cold, int do_warm) {
    int has_baseline = (baseline_path != NULL);
    if (do_warm && bench_report_aliases_disk(disk_path, json_path)) {
        fprintf(stderr, "kvm_boot: warm benchmark disk and JSON destination must be distinct\n");
        return 1;
    }
    if (bench_report_aliases_disk(kernel_path, json_path)) {
        fprintf(stderr, "kvm_boot: benchmark kernel and JSON destination must be distinct\n");
        return 1;
    }
    if (has_baseline) {
        struct stat bst;
        if (stat(baseline_path, &bst) != 0 || !S_ISREG(bst.st_mode) || access(baseline_path, X_OK) != 0) {
            fprintf(stderr, "kvm_boot: baseline '%s' must be an executable regular file\n", baseline_path);
            return 1;
        }
    }

    char pin_skip[96];
    int cpus[2], cpu_fallback = 0;
    if (bench_pin_cpus(cpus, &cpu_fallback, pin_skip, sizeof pin_skip) != 0) {
        const char *mode = do_warm ? (do_cold ? "bench-boot + bench-warm" : "bench-warm") : "bench-boot";
        printf("[SKIP] %s: %s\n", mode, pin_skip);
        return EXIT_NO_KVM;
    }

    const char *unshare_bin = has_baseline ? bench_find_unshare_bin() : NULL;
    UnshareMaps maps;
    if (has_baseline) bench_init_unshare_maps(&maps);

    BenchSuiteArms arms;
    memset(&arms, 0, sizeof arms);
    if (do_cold) arms.vm_banner.ok = arms.vm_ps.ok = arms.vm_ps_delta.ok = 1;
    if (do_warm) {
        arms.warm_banner.ok = arms.warm_ps.ok = arms.warm_ps_delta.ok = 1;
        arms.dirty_banner.ok = arms.dirty_ps.ok = arms.dirty_reset.ok = 1;
    }
    if (has_baseline) {
        arms.lin_spawn.ok = arms.lin_fork.ok = arms.lin_clone_ns.ok = 1;
        if (unshare_bin != NULL) {
            arms.lin_unshare_cli.ok = 1;
        } else {
            snprintf(arms.lin_unshare_cli.skip_reason, sizeof arms.lin_unshare_cli.skip_reason,
                     "unshare not found");
        }
    }

    uint64_t disk_bytes = 0;
    if (do_cold || has_baseline) {
        int rc = bench_run_cold_warmup(kernel_path, disk_path, baseline_path, unshare_bin, &maps,
                                       do_cold, do_warm, has_baseline, &arms, &disk_bytes);
        if (rc != 0) return rc;
    }
    WarmVm reuse[WARM_NMODES];
    if (do_warm) {
        int rc = bench_warmup_vms(reuse, kernel_path, disk_path, !cpu_fallback, &disk_bytes, &arms);
        if (rc != 0) return rc;
    }
    int rc = bench_run_samples(kernel_path, disk_path, baseline_path, unshare_bin, &maps,
                               do_cold, has_baseline, do_warm ? reuse : NULL, &arms, &disk_bytes);
    if (do_warm) {
        for (int i = 0; i < WARM_NMODES; ++i) {
            arms.warm_verified_rounds += reuse[i].verified_rounds;
            if (reuse[i].restored_pages_max > arms.warm_restored_pages_max)
                arms.warm_restored_pages_max = reuse[i].restored_pages_max;
            vm_warm_destroy(&reuse[i]);
        }
    }
    if (rc != 0) return rc;

    if (do_cold) {
        bench_compute_stats(&arms.vm_banner);
        bench_compute_stats(&arms.vm_ps);
        bench_compute_stats(&arms.vm_ps_delta);
    }
    if (do_warm) {
        bench_compute_stats(&arms.warm_banner);
        bench_compute_stats(&arms.warm_ps);
        bench_compute_stats(&arms.warm_ps_delta);
        bench_compute_stats(&arms.dirty_banner);
        bench_compute_stats(&arms.dirty_ps);
        bench_compute_stats(&arms.dirty_reset);
    }
    if (has_baseline) {
        bench_compute_stats(&arms.lin_spawn);
        bench_compute_stats(&arms.lin_fork);
        if (arms.lin_unshare_cli.ok) bench_compute_stats(&arms.lin_unshare_cli);
        if (arms.lin_clone_ns.ok) bench_compute_stats(&arms.lin_clone_ns);
    }

    if (bench_write_json(kernel_path, disk_path, json_path, cpus, cpu_fallback, disk_bytes,
                         do_cold, do_warm, has_baseline, &arms) != 0) {
        return 1;
    }
    bench_print_summary(cpus, cpu_fallback, do_cold, do_warm, has_baseline, &arms);
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_BENCH_H */
