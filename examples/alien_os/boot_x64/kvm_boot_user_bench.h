/* Private host benchmark for two user-ELF workloads in one running KVM guest.
 * Included after the VMM and kvm_boot_bench.h for the shared report helpers. */
#ifndef ALIEN_OS_KVM_BOOT_USER_BENCH_H
#define ALIEN_OS_KVM_BOOT_USER_BENCH_H

#define USER_BENCH_OPS 512u
#define USER_BENCH_PROCS 2u
#define USER_BENCH_ARMS 2u
#define HOST_USER_BENCH_EXCHANGES (3u + USER_BENCH_ARMS * (BENCH_WARMUP + BENCH_RUNS))
#define HOST_USER_BENCH_CPUS 4u
#define USER_BENCH_SYS "elf-bench-sys"
#define USER_BENCH_MOVE "elf-bench-move"
#define USER_BENCH_SYS_REPLY USER_BENCH_SYS " ok\nos> "
#define USER_BENCH_MOVE_REPLY USER_BENCH_MOVE " ok\nos> "
#define USER_BENCH_HALT_REPLY "halt\n"

typedef struct {
    int cpus[HOST_USER_BENCH_CPUS];
    int allow_fallback, used_fallback;
} UserBenchAffinity;
static const BenchExchange user_bench_work[USER_BENCH_ARMS] = {
    {USER_BENCH_SYS, USER_BENCH_SYS "\n", USER_BENCH_SYS_REPLY, sizeof USER_BENCH_SYS_REPLY - 1u, NULL},
    {USER_BENCH_MOVE, USER_BENCH_MOVE "\n", USER_BENCH_MOVE_REPLY, sizeof USER_BENCH_MOVE_REPLY - 1u, NULL},
};

/* Strict mode never repins. The explicit portable mode prefers 12-15, else the lowest four allowed. */
static int user_bench_check_affinity(UserBenchAffinity *pin) {
    cpu_set_t available, requested;
    CPU_ZERO(&available);
    CPU_ZERO(&requested);
    int all_preferred = 1;
    if (sched_getaffinity(0, sizeof available, &available) != 0) {
        fprintf(stderr, "[SKIP] bench-user: sched_getaffinity: %s\n", strerror(errno));
        return EXIT_NO_KVM;
    }
    for (size_t i = 0; i < HOST_USER_BENCH_CPUS; ++i) {
        pin->cpus[i] = (int)i + 12;
        CPU_SET(pin->cpus[i], &requested);
        all_preferred &= !!CPU_ISSET(pin->cpus[i], &available);
    }
    if (CPU_EQUAL(&available, &requested)) return 0;
    if (!pin->allow_fallback) {
        fputs("[SKIP] bench-user: exact inherited CPU affinity 12-15 required; use taskset -c 12-15\n", stderr);
        return EXIT_NO_KVM;
    }
    if (!all_preferred) {
        CPU_ZERO(&requested);
        size_t n = 0;
        for (int cpu = 0; cpu < CPU_SETSIZE && n < HOST_USER_BENCH_CPUS; ++cpu) {
            if (!CPU_ISSET(cpu, &available)) continue;
            pin->cpus[n++] = cpu;
            CPU_SET(cpu, &requested);
        }
        if (n != HOST_USER_BENCH_CPUS) {
            fputs("[SKIP] bench-user-fallback: fewer than four allowed CPUs\n", stderr);
            return EXIT_NO_KVM;
        }
        pin->used_fallback = 1;
    }
    if (sched_setaffinity(0, sizeof requested, &requested) != 0 ||
        sched_getaffinity(0, sizeof available, &available) != 0 || !CPU_EQUAL(&available, &requested)) {
        fputs("[SKIP] bench-user-fallback: could not pin the selected CPU set\n", stderr);
        return EXIT_NO_KVM;
    }
    return 0;
}

/* Warm both arms without measuring, then alternate which arm starts each pair. */
static void user_bench_plan(BenchExchange steps[HOST_USER_BENCH_EXCHANGES], BenchArm arms[USER_BENCH_ARMS]) {
    size_t n = 0;
    steps[n++] = (BenchExchange){"banner", NULL, BOOT_BANNER_STR, BOOT_BANNER_LEN, NULL};
    for (size_t w = 0; w < BENCH_WARMUP; ++w) {
        for (size_t arm = 0; arm < USER_BENCH_ARMS; ++arm) steps[n++] = user_bench_work[arm];
    }
    for (size_t r = 0; r < BENCH_RUNS; ++r) {
        for (size_t j = 0; j < USER_BENCH_ARMS; ++j) {
            size_t arm = (r + j) % USER_BENCH_ARMS;
            steps[n] = user_bench_work[arm];
            steps[n++].sample_ns = &arms[arm].samples[r];
        }
    }
    steps[n++] = (BenchExchange){"halt", BOOT_HALT_CMD_STR,
                                 USER_BENCH_HALT_REPLY, sizeof USER_BENCH_HALT_REPLY - 1u, NULL};
    steps[n] = (BenchExchange){"shutdown", NULL, "", 0u, NULL};
}

/* Report elapsed time per whole command, not a derived syscall or transfer latency. */
static void user_bench_emit_json(FILE *f, uint64_t disk_bytes, const UserBenchAffinity *pin,
                                 const BenchArm arms[USER_BENCH_ARMS]) {
    char kernel_buf[128], cpu_buf[256];
    bench_get_host_meta(kernel_buf, sizeof kernel_buf, cpu_buf, sizeof cpu_buf);
    fputs("{\n  \"schema\": \"alien-os-kvm-user-bench/1\",\n", f);
    fprintf(f, "  \"runs\": %u,\n  \"warmup\": %u,\n", BENCH_RUNS, BENCH_WARMUP);
    fputs("  \"percentile_method\": \"nearest-rank\",\n"
          "  \"units\": \"ns\",\n"
          "  \"clock\": \"CLOCK_MONOTONIC_RAW\",\n"
          "  \"round_order\": \"sys then move at warmup and even zero-based rounds; move then sys at odd rounds\",\n"
          "  \"meta\": {\n    \"kernel\": ", f);
    bench_json_str(f, kernel_buf);
    fputs(",\n    \"cpu_model\": ", f);
    bench_json_str(f, cpu_buf);
    fputs(",\n    \"pinned\": true,\n    \"affinity_policy\": ", f);
    bench_json_str(f, pin->allow_fallback ? "prefer 12-15; otherwise lowest four allowed" :
                                           "exact inherited mask; no repinning");
    fprintf(f, ",\n    \"cpu_set_fallback\": %s,\n    \"cpu_set\": [", pin->used_fallback ? "true" : "false");
    for (size_t i = 0; i < HOST_USER_BENCH_CPUS; ++i) {
        fprintf(f, "%s%d", i == 0 ? "" : ", ", pin->cpus[i]);
    }
    fprintf(f, "],\n    \"guest_vms\": 1,\n    \"guest_vcpus\": 1,\n"
               "    \"guest_ram_bytes\": %" PRIu64 ",\n    \"disk_bytes\": %" PRIu64 ",\n"
               "    \"disk_read_only\": true,\n    \"operations_per_command\": %u,\n"
               "    \"elf_processes_per_command\": %u,\n    \"sys_reply\": ",
            (uint64_t)GUEST_RAM_SIZE, disk_bytes, USER_BENCH_OPS, USER_BENCH_PROCS);
    bench_json_str(f, USER_BENCH_SYS_REPLY);
    fputs(",\n    \"move_reply\": ", f);
    bench_json_str(f, USER_BENCH_MOVE_REPLY);
    fputs("\n  },\n  \"results\": {\n", f);
    int comma = 0;
    bench_write_arm_json(f, USER_BENCH_SYS,
        "Host prompt-to-reply: enqueue command through exact matching reply and next prompt. "
        "Includes COM1 I/O, guest setup and teardown of two ELF processes, and 512 SYS_YIELD operations. "
        "Excludes VM boot and halt.", &arms[0], &comma);
    bench_write_arm_json(f, USER_BENCH_MOVE,
        "Host prompt-to-reply: enqueue command through exact matching reply and next prompt. "
        "Includes COM1 I/O, guest setup and teardown of two ELF processes, and 512 guest-validated "
        "zero-copy transfers each followed by SYS_YIELD. Excludes VM boot and halt.", &arms[1], &comma);
    fputs("\n  }\n}\n", f);
}

/* Protect inputs from the report rename, including alternate names for either inode. */
static int user_bench_check_paths(const char *kernel_path, const char *disk_path, const char *json_path) {
    if (bench_report_aliases_disk(disk_path, json_path)) {
        fputs("kvm_boot: user benchmark disk and JSON destination must be distinct\n", stderr);
        return -1;
    }
    if (bench_report_aliases_disk(kernel_path, json_path)) {
        fputs("kvm_boot: user benchmark kernel and JSON destination must be distinct\n", stderr);
        return -1;
    }
    return 0;
}

/* Write a complete report to a temporary sibling, then atomically replace the destination. */
static int user_bench_write_json(const char *kernel_path, const char *disk_path, const char *path,
                                 uint64_t disk_bytes, const UserBenchAffinity *pin,
                                 const BenchArm arms[USER_BENCH_ARMS]) {
    size_t len = strlen(path) + sizeof ".tmp.XXXXXX";
    char *tmp = malloc(len);
    if (tmp == NULL) {
        perror("kvm_boot: allocate benchmark report path");
        return -1;
    }
    snprintf(tmp, len, "%s.tmp.XXXXXX", path);
    int rc = -1;
    int fd = mkostemp(tmp, O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open temp json output '%s': %s\n", tmp, strerror(errno));
    } else {
        FILE *f = fdopen(fd, "w");
        if (f == NULL) {
            perror("kvm_boot: fdopen temp json output");
            close(fd);
        } else {
            user_bench_emit_json(f, disk_bytes, pin, arms);
            int write_error = ferror(f);
            if (fclose(f) != 0 || write_error) {
                fprintf(stderr, "kvm_boot: write json output '%s' failed\n", path);
            } else if (user_bench_check_paths(kernel_path, disk_path, path) == 0) {
                rc = rename(tmp, path);
                if (rc != 0) fprintf(stderr, "kvm_boot: rename json output '%s': %s\n", path, strerror(errno));
            }
        }
        if (rc != 0) (void)unlink(tmp);
    }
    free(tmp);
    return rc;
}

static int run_user_bench(const char *kernel_path, const char *disk_path, const char *json_path, int allow_fallback) {
    if (user_bench_check_paths(kernel_path, disk_path, json_path) != 0) return 1;
    UserBenchAffinity pin = {.allow_fallback = allow_fallback};
    int rc = user_bench_check_affinity(&pin);
    if (rc != 0) return rc;

    BenchArm arms[USER_BENCH_ARMS] = {{0}};
    BenchExchange steps[HOST_USER_BENCH_EXCHANGES];
    user_bench_plan(steps, arms);
    static const VmQuirks none;
    Vm vm;
    rc = vm_create(&vm, kernel_path, disk_path, COM1_MODE_BENCH, NULL, 0u, &none, NULL, 1);
    if (rc != 0) return rc;
    vm.com1.bench_exchange = steps;
    rc = vm_run_loop(&vm);
    uint64_t disk_bytes = vm.disk_size;
    vm_destroy(&vm);
    if (rc != 0) return rc;

    for (size_t i = 0; i < USER_BENCH_ARMS; ++i) {
        arms[i].ok = 1;
        bench_compute_stats(&arms[i]);
    }
    if (user_bench_write_json(kernel_path, disk_path, json_path, disk_bytes, &pin, arms) != 0) return 1;
    printf("AlienOS KVM user ELF benchmark (%u rounds, CPUs %d,%d,%d,%d%s):\n"
           "  Host prompt-to-reply per command, %u operations over %u ELF processes, including setup and teardown.\n",
           BENCH_RUNS, pin.cpus[0], pin.cpus[1], pin.cpus[2], pin.cpus[3],
           pin.used_fallback ? " fallback" : "", USER_BENCH_OPS, USER_BENCH_PROCS);
    for (size_t i = 0; i < USER_BENCH_ARMS; ++i) bench_print_row(user_bench_work[i].name, &arms[i]);
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_USER_BENCH_H */
