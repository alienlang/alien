/* Warm-reset checkpoints and the untimed, end-to-end isolation audit. */
#ifndef ALIEN_OS_KVM_BOOT_WARM_H
#define ALIEN_OS_KVM_BOOT_WARM_H

#include <linux/if_alg.h>
#include <sys/socket.h>
#include <sys/wait.h>

#include "kvm_boot_warm_cpu.h"

#define WARM_LOW_CANARY (PVH_LOW_END - sizeof(uint64_t))
#define WARM_HIGH_CANARY (GUEST_RAM_SIZE - sizeof(uint64_t))
#define WARM_CANARY UINT64_C(0xfedcba9876543210)
#define WARM_SECRET "SECRET_CANARY_LEAK_TEST"
_Static_assert(WARM_LOW_CANARY >= PVH_CMDLINE_ADDR + sizeof(ALIENOS_KVM_BENCH_CMDLINE),
               "host canary must not overlap PVH data");

typedef enum { WARM_PVH, WARM_PRE_BANNER, WARM_READY, WARM_NMODES } WarmMode;

typedef struct {
    uint64_t banner_ns, ps_ns, reset_ns;
} WarmSample;

typedef struct {
    Vm vm;
    ElfImage elf;
    WarmMode mode;
    WarmCpu cpu;
    uint8_t *clean_ram;
    size_t clean_bytes;
    uint8_t ram_sha[32], disk_sha[32];
    int hash_fd;
    const char *sha256sum; /* Fallback for kernels or sandboxes without AF_ALG. */
    VirtioBlk vblk;
    Com1 com1;
    unsigned restored_pages_max, verified_rounds;
    uint64_t tsc_reset_start_ns;
} WarmVm;

/* Use Linux SHA-256 rather than embedding crypto or forking a subprocess per round. */
static int warm_open_sha256(void) {
    struct sockaddr_alg alg = {.salg_family = AF_ALG, .salg_type = "hash", .salg_name = "sha256"};
    int fd = socket(AF_ALG, SOCK_SEQPACKET | SOCK_CLOEXEC, 0);
    if (fd >= 0 && bind(fd, (const struct sockaddr *)&alg, sizeof alg) == 0) return fd;
    if (fd >= 0) close(fd);
    return -1;
}

static int warm_decode_sha256(const char text[68], uint8_t digest[32]) {
    static const char hex[] = "0123456789abcdef";
    if (memcmp(text + 64, "  -\n", 4) != 0) return -1;
    for (size_t i = 0; i < 32; ++i) {
        const char *hi = memchr(hex, text[2 * i], 16), *lo = memchr(hex, text[2 * i + 1], 16);
        if (!hi || !lo) return -1;
        digest[i] = (uint8_t)(((hi - hex) << 4) | (lo - hex));
    }
    return 0;
}

/* The fallback runs only off the timer. Keep RAM anonymous, and hash the same
 * opened disk inode rather than reopening the caller's path in a subprocess. */
static int warm_hash_exec(const WarmVm *w, const uint8_t *ram, uint8_t digest[32]) {
    int input = w->vm.disk_fd, out[2];
    if (ram) {
        input = memfd_create("warm-sha256", MFD_CLOEXEC);
        if (input < 0) return -1;
    }
    int rc = -1;
    if ((ram && write_all_fd(input, ram, (size_t)GUEST_RAM_SIZE) != 0) || lseek(input, 0, SEEK_SET) != 0 ||
        pipe2(out, O_CLOEXEC) != 0) goto done;
    pid_t pid = fork();
    if (pid == 0) {
        int src = fcntl(input, F_DUPFD_CLOEXEC, 3);
        int dst = fcntl(out[1], F_DUPFD_CLOEXEC, 3);
        if (src < 0 || dst < 0 || dup2(src, STDIN_FILENO) < 0 || dup2(dst, STDOUT_FILENO) < 0)
            _exit(126);
        char *const env[] = {NULL};
        execle(w->sha256sum, w->sha256sum, (char *)NULL, env);
        _exit(127);
    }
    close(out[1]);
    if (pid > 0) {
        char text[68];
        size_t pos = 0;
        while (pos < sizeof text) {
            ssize_t n = read(out[0], text + pos, sizeof text - pos);
            if (n < 0 && errno == EINTR) continue;
            if (n <= 0) break;
            pos += (size_t)n;
        }
        close(out[0]);
        int status;
        pid_t got;
        do { got = waitpid(pid, &status, 0); } while (got < 0 && errno == EINTR);
        if (got == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0 && pos == sizeof text)
            rc = warm_decode_sha256(text, digest);
    } else close(out[0]);
done:
    if (ram) close(input);
    return rc;
}

static int warm_hash(const WarmVm *w, const uint8_t *ram, uint8_t digest[32]) {
    uint8_t chunk[16384];
    uint64_t len = ram ? GUEST_RAM_SIZE : w->vm.disk_size;
    if (!ram) {
        struct stat st;
        if (fstat(w->vm.disk_fd, &st) != 0 || st.st_size < 0 || (uint64_t)st.st_size != len) return -1;
    }
    if (w->hash_fd < 0) return warm_hash_exec(w, ram, digest);
    int fd = accept4(w->hash_fd, NULL, NULL, SOCK_CLOEXEC);
    if (fd < 0) return -1;
    int rc = -1;
    for (uint64_t off = 0; off < len;) {
        size_t n = len - off < sizeof chunk ? (size_t)(len - off) : sizeof chunk;
        if (!ram && pread_exact(w->vm.disk_fd, chunk, n, off) != 0) goto done;
        const uint8_t *src = ram ? ram + off : chunk;
        for (size_t pos = 0; pos < n;) {
            ssize_t sent = send(fd, src + pos, n - pos, MSG_MORE | MSG_NOSIGNAL);
            if (sent < 0 && errno == EINTR) continue;
            if (sent <= 0) goto done;
            pos += (size_t)sent;
        }
        off += n;
    }
    ssize_t got;
    do { got = recv(fd, digest, 32u, 0); } while (got < 0 && errno == EINTR);
    if (got == 32) rc = 0;
done:
    close(fd);
    return rc;
}

/* KVM has not committed an emulated IN/OUT/MMIO until the following KVM_RUN. */
static int warm_drain_io(Vm *vm) {
    if (!vm->pending_io) return 0;
    __atomic_store_n(&vm->run->immediate_exit, 1, __ATOMIC_RELEASE);
    int rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
    int err = errno;
    if (g_stop_signal == 0) __atomic_store_n(&vm->run->immediate_exit, 0, __ATOMIC_RELEASE);
    vm->run->request_interrupt_window = 0;
    if (rc < 0 && err == EINTR) {
        vm->pending_io = 0;
        return 0;
    }
    fprintf(stderr, "kvm_boot: cannot drain pending warm I/O (rc=%d, errno=%d)\n", rc, err);
    return -1;
}

static int warm_dirty_log(const Vm *vm, uint32_t slot, uint64_t bits[DIRTY_WORDS]) {
    struct kvm_dirty_log log = {.slot = slot, .dirty_bitmap = bits};
    if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &log) == 0) return 0;
    perror("kvm_boot: KVM_GET_DIRTY_LOG");
    return -1;
}

/* KVM bitmaps are slot-relative; the host bitmap is indexed by absolute GPA page. */
static unsigned warm_copy_bitmap(WarmVm *w, uint64_t bits[DIRTY_WORDS], size_t base, size_t n) {
    Vm *vm = &w->vm;
    unsigned copied = 0u;
    for (size_t word = 0; word < (n + 63u) / 64u; ++word) {
        uint64_t pending = bits[word];
        while (pending) {
            size_t slot_page = word * 64u + (unsigned)__builtin_ctzll(pending);
            pending &= pending - 1u;
            if (slot_page >= n) break;
            size_t page = base + slot_page;
            size_t off = page * (size_t)GUEST_PAGE_SIZE;
            if (off >= vm->rw_start && off < vm->rw_end) continue; /* Already copied. */
            memcpy(vm->ram + off, w->clean_ram + off, (size_t)GUEST_PAGE_SIZE);
            vm->host_dirty[page / 64u] &= ~(UINT64_C(1) << (page % 64u));
            ++copied;
        }
    }
    return copied;
}

static int warm_restore_hybrid(WarmVm *w) {
    Vm *vm = &w->vm;
    uint64_t low[DIRTY_WORDS] = {0}, high[DIRTY_WORDS] = {0};
    if (!boot_hybrid_span_valid(vm->rw_start, vm->rw_end)) return -1;
    size_t low_pages = (size_t)(vm->rw_start / GUEST_PAGE_SIZE);
    size_t high_base = (size_t)(vm->rw_end / GUEST_PAGE_SIZE);
    size_t high_pages = (size_t)GUEST_PAGES - high_base;
    if (warm_dirty_log(vm, 1u, low) != 0 || warm_dirty_log(vm, 2u, high) != 0) return -1;
    if (!boot_dirty_bitmap_valid(0u, low_pages, low, DIRTY_WORDS) ||
        !boot_dirty_bitmap_valid(high_base, high_pages, high, DIRTY_WORDS)) {
        fprintf(stderr, "kvm_boot: invalid warm dirty bitmap\n");
        return -1;
    }
    size_t rw_len = (size_t)(vm->rw_end - vm->rw_start);
    memcpy(vm->ram + vm->rw_start, w->clean_ram + vm->rw_start, rw_len);
    unsigned pages = (unsigned)(rw_len / GUEST_PAGE_SIZE);
    if (!warm_fault_is(FAULT_SLOT1)) pages += warm_copy_bitmap(w, low, 0u, low_pages);
    if (!warm_fault_is(FAULT_SLOT2)) pages += warm_copy_bitmap(w, high, high_base, high_pages);
    if (!warm_fault_is(FAULT_HOST)) pages += warm_copy_bitmap(w, vm->host_dirty, 0u, (size_t)GUEST_PAGES);
    memset(vm->host_dirty, 0, sizeof vm->host_dirty);
    if (pages > w->restored_pages_max) w->restored_pages_max = pages;
    return 0;
}

static int warm_reset(WarmVm *w) {
    Vm *vm = &w->vm;
    if (!boot_snapshot_ram_valid(vm->ram, w->clean_ram, w->clean_bytes) ||
        !warm_cpu_valid(&w->cpu) || (unsigned)w->mode >= WARM_NMODES) {
        fprintf(stderr, "kvm_boot: invalid warm checkpoint\n");
        return -1;
    }
    if (warm_drain_io(vm) != 0) return -1;
    if (w->mode == WARM_PVH) {
        memset(vm->ram, 0, (size_t)GUEST_RAM_SIZE);
        elf64_image_copy_to_ram(&w->elf, vm->ram);
        if (!vm_write_start_info(vm, ALIENOS_KVM_BENCH_CMDLINE)) return -1;
    } else {
        if (warm_restore_hybrid(w) != 0) return -1;
        /* Force an MMU mode change before replay, even if tenant and checkpoint
         * ended on the same kernel CR3. No guest executes with the temporary state. */
        struct kvm_sregs flat = w->cpu.sregs;
        vm_fill_flat32_sregs(&flat);
        if (ioctl(vm->vcpu_fd, KVM_SET_SREGS, &flat) != 0) {
            perror("kvm_boot: discard warm vCPU MMU context");
            return -1;
        }
    }
    if (warm_cpu_restore(vm, &w->cpu, &w->tsc_reset_start_ns) != 0) return -1;
    vm->vblk = w->vblk;
    vm->com1 = w->com1;
    return 0;
}

static void vm_warm_destroy(WarmVm *w) {
    if (w->clean_ram && w->clean_ram != MAP_FAILED) munmap(w->clean_ram, (size_t)GUEST_RAM_SIZE);
    if (w->hash_fd >= 0) close(w->hash_fd);
    free(w->cpu.xsave);
    elf64_image_destroy(&w->elf);
    vm_destroy(&w->vm);
}

static int warm_canaries_match(const uint8_t *ram, int dirty) {
    return vblk_rd64(ram + WARM_LOW_CANARY) == (dirty ? WARM_CANARY : 0u) &&
           vblk_rd64(ram + WARM_HIGH_CANARY) == (dirty ? ~WARM_CANARY : 0u) &&
           vblk_rd64(ram + WARM_GUEST_LOW_GPA) == (dirty ? WARM_GUEST_CANARY : 0u) &&
           vblk_rd64(ram + WARM_GUEST_HIGH_GPA) == (dirty ? ~WARM_GUEST_CANARY : 0u);
}

static int warm_capture(WarmVm *w, const WarmMsrs *plan, int allow_tsc_direct) {
    Vm *vm = &w->vm;
    if (warm_drain_io(vm) != 0 || warm_cpu_capture(vm, &w->cpu, plan, allow_tsc_direct) != 0) return -1;
    w->vblk = vm->vblk;
    w->com1 = vm->com1;
    w->com1.idle_lsr_polls = 0u;
    w->com1.eof_lsr_polls = 0u;
    w->clean_ram = mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                        MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (w->clean_ram == MAP_FAILED || madvise(w->clean_ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0)
        return -1;
    memcpy(w->clean_ram, vm->ram, (size_t)GUEST_RAM_SIZE);
    if (mprotect(w->clean_ram, (size_t)GUEST_RAM_SIZE, PROT_READ) != 0) return -1;
    if (warm_hash(w, w->clean_ram, w->ram_sha) != 0 || warm_hash(w, NULL, w->disk_sha) != 0) {
        fprintf(stderr, "kvm_boot: cannot hash warm RAM/disk checkpoint\n");
        return -1;
    }
    if (w->mode != WARM_PVH) {
        uint64_t discard[DIRTY_WORDS];
        if (warm_dirty_log(vm, 1u, discard) != 0 || warm_dirty_log(vm, 2u, discard) != 0) return -1;
        memset(vm->host_dirty, 0, sizeof vm->host_dirty);
    }
    if (!warm_canaries_match(w->clean_ram, 0) ||
        memmem(w->clean_ram, (size_t)GUEST_RAM_SIZE, WARM_SECRET, sizeof WARM_SECRET - 1u)) {
        fprintf(stderr, "kvm_boot: warm checkpoint does not have clean witness locations\n");
        return -1;
    }
    w->clean_bytes = (size_t)GUEST_RAM_SIZE;
    return 0;
}

#define WARM_STEP(name_, cmd_, reply_) {name_, cmd_ "\n", reply_ "os> ", sizeof(reply_ "os> ") - 1u, NULL}
static const BenchExchange warm_work[] = {
    WARM_STEP("clean frame pool", "mem", "mem used=0 free=8\n"),
    WARM_STEP("clean Ring-3 process table", "elf-ps", "elf kv-svc inactive\n"),
    WARM_STEP("kv-svc ELF", "elf-start", "kv-svc: ready\nelf-start ok\n"),
    WARM_STEP("AlienFS mount", "fs-status", "fs ready\n"),
    WARM_STEP("clean AlienFS keyspace", "kv-get warm-reset-probe", "error: key not found\n"),
    WARM_STEP("mover-worker ELF", "elf-bench-move", "elf-bench-move ok\n"),
    WARM_STEP("Ring-0 spawn", "spawn reset-probe", "spawn slot=0 frame=0 name=reset-probe\n"),
    WARM_STEP("Ring-0 IPC", "send 0 0 " WARM_SECRET, "ipc 0 -> 0: " WARM_SECRET "\n"),
    WARM_STEP("guest writes in slots 1 and 2", "warm-dirty-probe", "warm-dirty-probe ok\n"),
    WARM_STEP("rejected AlienFS mutation", "kv-put warm-reset-probe " WARM_SECRET, "error: filesystem status=-5\n"),
    WARM_STEP("AlienFS key did not commit", "kv-get warm-reset-probe", "error: key not found\n"),
    {"end of warm witness", NULL, "", 0u, NULL},
};
#undef WARM_STEP

/* Start in the actual shell, not an artificial vCPU loop. Leave this tenant's
 * Ring-0 data, Ring-3 state, device queues, and two host-only pages dirty. */
static int warm_dirty_tenant(WarmVm *w) {
    Vm *vm = &w->vm;
    if (warm_drain_io(vm) != 0 || warm_cpu_dirty_witness(vm, &w->cpu) != 0) {
        fprintf(stderr, "kvm_boot: cannot seed warm vCPU witness\n");
        return -1;
    }
    vm->com1.bench_exchange = warm_work;
    if (com1_queue_rx(&vm->com1, warm_work[0].cmd, strlen(warm_work[0].cmd)) != 0 ||
        vm_run_until(vm, VM_STOP_EXCHANGE) != 0) return -1;
    vm_mark_host_dirty(vm, WARM_LOW_CANARY, sizeof(uint64_t));
    vblk_wr64(vm->ram + WARM_LOW_CANARY, WARM_CANARY);
    vm_mark_host_dirty(vm, WARM_HIGH_CANARY, sizeof(uint64_t));
    vblk_wr64(vm->ram + WARM_HIGH_CANARY, ~WARM_CANARY);
    return 0;
}

static int warm_verify_dirty(const WarmVm *w) {
    const uint8_t *ram = w->vm.ram;
    if (warm_canaries_match(ram, 1) &&
        memmem(ram, (size_t)GUEST_RAM_SIZE, WARM_SECRET, sizeof WARM_SECRET - 1u) &&
        memcmp(ram, w->clean_ram, (size_t)GUEST_RAM_SIZE) != 0) return 0;
    fprintf(stderr, "kvm_boot: expected dirty tenant RAM and all canaries before reset\n");
    return -1;
}

static int warm_verify_clean(const WarmVm *w) {
    uint8_t sha[32];
    const uint8_t *ram = w->vm.ram;
    if (warm_cpu_verify(&w->vm, &w->cpu, w->tsc_reset_start_ns) != 0) return -1;
    if (warm_hash(w, ram, sha) != 0 || memcmp(sha, w->ram_sha, sizeof sha) != 0 ||
        memcmp(ram, w->clean_ram, (size_t)GUEST_RAM_SIZE) != 0 ||
        !warm_canaries_match(ram, 0) ||
        memmem(ram, (size_t)GUEST_RAM_SIZE, WARM_SECRET, sizeof WARM_SECRET - 1u)) {
        fprintf(stderr, "kvm_boot: warm reset RAM differs from checkpoint or leaked a canary\n");
        return -1;
    }
    if (warm_hash(w, NULL, sha) != 0 || memcmp(sha, w->disk_sha, sizeof sha) != 0) {
        fprintf(stderr, "kvm_boot: backing disk changed across warm tenants\n");
        return -1;
    }
    return 0;
}

/* Establish one private dirty-log epoch per checkpoint. Never reuse a bitmap
 * against a different RAM image; pre-banner and ready can have different RAM. */
static int vm_warm_init(WarmVm *w, const char *kernel, const char *disk, WarmMode mode,
                        const WarmMsrs *plan, int allow_tsc_direct) {
    static const VmQuirks none;
    memset(w, 0, sizeof *w);
    w->hash_fd = -1;
    int rc = vm_create_mode(&w->vm, kernel, disk, COM1_MODE_BENCH, NULL, 0u, &none, &w->elf, 1, mode != WARM_PVH, 1);
    if (rc != 0) {
        elf64_image_destroy(&w->elf); /* vm_create_mode already cleaned up the VM. */
        return rc;
    }
    w->mode = mode;
    w->vm.com1.hold_after_ps = 1;
    if (w->vm.disk_size < UINT64_C(256) * 512u) {
        fprintf(stderr, "kvm_boot: warm AlienFS disk must contain at least 256 sectors\n");
        goto fail;
    }
    if (ioctl(w->vm.kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) <= 0) {
        fprintf(stderr, "kvm_boot: KVM_CAP_IMMEDIATE_EXIT is required for warm reset\n");
        goto fail;
    }
    w->hash_fd = warm_open_sha256();
    if (w->hash_fd < 0) {
        if (access("/usr/bin/sha256sum", X_OK) == 0) w->sha256sum = "/usr/bin/sha256sum";
        else if (access("/bin/sha256sum", X_OK) == 0) w->sha256sum = "/bin/sha256sum";
        else {
            fprintf(stderr, "kvm_boot: warm audit requires AF_ALG sha256 or sha256sum\n");
            goto fail;
        }
    }
    if ((mode != WARM_PVH && vm_run_until(&w->vm, mode == WARM_READY ? VM_STOP_BANNER : VM_STOP_PRE_BANNER) != 0) ||
        warm_capture(w, plan, allow_tsc_direct) != 0 || vm_run_until(&w->vm, VM_STOP_PS) != 0 || warm_dirty_tenant(w) != 0)
        goto fail;
    return 0;
fail:
    fprintf(stderr, "kvm_boot: warm checkpoint %d initialization failed\n", (int)mode);
    vm_warm_destroy(w);
    return 1;
}

/* Measure a continuous reset-to-reply interval. A second dirty/restore cycle
 * audits that same checkpoint before replaying any guest instructions. The
 * SHA, memcmp, disk readback and guest work are not part of the samples. */
static int vm_warm_round(WarmVm *w, WarmSample *sample) {
    Vm *vm = &w->vm;
    if (warm_verify_dirty(w) != 0) return -1;
    uint64_t start = monotonic_ns();
    if (warm_reset(w) != 0) return -1;
    if (!warm_canaries_match(vm->ram, 0)) {
        const char *source = vblk_rd64(vm->ram + WARM_GUEST_LOW_GPA) != 0u ? "slot 1 guest" :
                             vblk_rd64(vm->ram + WARM_GUEST_HIGH_GPA) != 0u ? "slot 2 guest" :
                             "host bitmap";
        fprintf(stderr, "kvm_boot: warm reset leaked a %s canary before replay\n", source);
        return -1;
    }
    uint64_t reset = monotonic_ns();
    if (vm_run_until(vm, VM_STOP_PS) != 0) return -1;
    if (reset <= start || vm->com1.t_ps <= reset ||
        (w->mode != WARM_READY && (vm->com1.t_banner <= reset || vm->com1.t_banner >= vm->com1.t_ps))) {
        fprintf(stderr, "kvm_boot: invalid warm timestamps\n");
        return -1;
    }
    sample->reset_ns = reset - start;
    sample->banner_ns = w->mode == WARM_READY ? 0u : vm->com1.t_banner - start;
    sample->ps_ns = vm->com1.t_ps - start;
    if (warm_dirty_tenant(w) != 0 || warm_verify_dirty(w) != 0 || warm_reset(w) != 0 || warm_verify_clean(w) != 0 ||
        vm_run_until(vm, VM_STOP_PS) != 0 || warm_dirty_tenant(w) != 0)
        return -1;
    ++w->verified_rounds;
    return 0;
}

#endif /* ALIEN_OS_KVM_BOOT_WARM_H */
