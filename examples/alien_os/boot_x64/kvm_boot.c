/* Minimal /dev/kvm VMM C boundary shim for booting an AlienOS x86-64 ELF64 kernel.
 *
 * Host CLI parsing, polled 16550A COM1 UART, CPUID/flat32 vCPU configuration,
 * vCPU execution loop, hybrid dirty-page warm-reset bitmap restore, SHA-256
 * isolation audit, CPU affinity pinning, atomic report emission, and benchmark
 * orchestration live in Pure Alien (kvm_boot_{main,cli,com1,vmm,warm,bench,bench_fmt}.aln).
 * This file retains only the Linux /dev/kvm ioctl, mmap, signal, and readiness-baseline
 * syscall shims plus shared private headers. Intended for trusted guests only. */
#define _GNU_SOURCE
#include "boot_bench_protocol.h"
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/kvm.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include "kvm_boot_virtio.h"

#define GUEST_RAM_SIZE (UINT64_C(8) * UINT64_C(1024) * UINT64_C(1024)) /* 8 MiB */
#define GUEST_PAGE_SIZE UINT64_C(4096)
#define GUEST_PAGES (GUEST_RAM_SIZE / GUEST_PAGE_SIZE)
#define DIRTY_WORDS (GUEST_PAGES / 64u)
#define COM1_BASE 0x3f8u
#define COM1_END 0x3ffu
#define ACPI_PORT 0x604u
#define EXIT_NO_KVM 77
#define PVH_INFO_ADDR UINT64_C(0x6000)
#define PVH_MEMMAP_ADDR UINT64_C(0x6040)
#define PVH_CMDLINE_ADDR UINT64_C(0x6080)
#define PVH_LOW_END UINT64_C(0x7000)
#define WARM_LOW_CANARY (PVH_LOW_END - sizeof(uint64_t))
#define WARM_NMODES 3
#define BENCH_READY_STR "ready\n"
#define BENCH_READY_LEN 6u

typedef struct {
    uint32_t magic, version, flags, nr_modules;
    uint64_t modlist_paddr, cmdline_paddr, rsdp_paddr, memmap_paddr;
    uint32_t memmap_entries, reserved;
} HvmStartInfo;

typedef struct {
    uint64_t addr, size;
    uint32_t type, reserved;
} HvmMemmapEntry;

typedef struct {
    int32_t packed_tx;
    uint8_t lcr;
} Com1Flags;

typedef struct {
    int32_t kvm_fd, vm_fd, vcpu_fd, disk_fd;
    uint8_t *ram;
    struct kvm_run *run;
    uint64_t vcpu_mmap_size, disk_size, rw_start, rw_end, entry;
    int32_t pending_io;
    Com1Flags com1;
    uint64_t host_dirty[DIRTY_WORDS];
    VirtioBlk vblk;
} Vm;

_Static_assert(GUEST_RAM_SIZE == 8388608u && GUEST_PAGE_SIZE == 4096u, "guest RAM geometry");
_Static_assert(sizeof(HvmStartInfo) == 56u && offsetof(HvmStartInfo, cmdline_paddr) == 24u &&
               offsetof(HvmStartInfo, memmap_paddr) == 40u && offsetof(HvmStartInfo, memmap_entries) == 48u &&
               sizeof(HvmMemmapEntry) == 24u && offsetof(HvmMemmapEntry, type) == 16u &&
               WARM_LOW_CANARY >= PVH_CMDLINE_ADDR + sizeof ALIENOS_KVM_BENCH_CMDLINE,
               "PVH ABI layout must match kvm_boot_vmm.aln");
_Static_assert(sizeof(Vm) == 496u && offsetof(Vm, ram) == 16u && offsetof(Vm, disk_size) == 40u &&
               offsetof(Vm, rw_start) == 48u && offsetof(Vm, rw_end) == 56u && offsetof(Vm, entry) == 64u &&
               offsetof(Vm, com1) == 76u && offsetof(Vm, host_dirty) == 88u && offsetof(Vm, vblk) == 344u &&
               sizeof(VirtioBlk) == 152u && offsetof(VirtioBlk, status) == 72u &&
               offsetof(VirtioBlk, slot) == 132u && offsetof(VirtioBlk, legacy_used_len) == 136u &&
               offsetof(VirtioBlk, stall) == 140u && offsetof(VirtioBlk, stall_pending) == 144u &&
               offsetof(VirtioBlk, stall_resets) == 148u && VBLK_STATUS_LIVE == 15u,
               "Vm/VirtioBlk ABI layout must match kvm_boot_{vmm,warm,com1}.aln");
_Static_assert(sizeof(struct kvm_regs) == 144u && offsetof(struct kvm_regs, rbx) == 8u &&
               offsetof(struct kvm_regs, rsp) == 48u && offsetof(struct kvm_regs, rip) == 128u &&
               offsetof(struct kvm_regs, rflags) == 136u && sizeof(struct kvm_sregs) == 312u &&
               offsetof(struct kvm_sregs, tr) == 144u && offsetof(struct kvm_sregs, ldt) == 168u &&
               offsetof(struct kvm_sregs, cr0) == 224u && offsetof(struct kvm_sregs, efer) == 264u &&
               offsetof(struct kvm_sregs, apic_base) == 272u && offsetof(struct kvm_sregs, interrupt_bitmap) == 280u &&
               sizeof(struct kvm_cpuid2) == 8u && sizeof(struct kvm_cpuid_entry2) == 40u &&
               sizeof(cpu_set_t) == 128u,
               "Linux KVM/sched UAPI layout must match kvm_boot_{vmm,warm,bench}.aln");

static volatile sig_atomic_t g_stop_signal = 0;
static struct kvm_run *g_stop_run = NULL;
static struct termios g_orig_tio;

static void on_stop_signal(int sig) {
    g_stop_signal = sig;
    struct kvm_run *run = __atomic_load_n(&g_stop_run, __ATOMIC_ACQUIRE);
    if (run != NULL) __atomic_store_n(&run->immediate_exit, 1, __ATOMIC_RELEASE);
}

static uint64_t monotonic_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC_RAW, &ts) != 0) abort();
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

#include "kvm_boot_elf.h"
#include "kvm_boot_policy.h"

typedef enum { FAULT_NONE, FAULT_SLOT1, FAULT_SLOT2, FAULT_HOST, FAULT_DR0, FAULT_TSC, FAULT_XSAVE } WarmFault;
#ifdef ALIENOS_TEST_WARM_FAULTS
static WarmFault warm_fault;
static int warm_fault_is(WarmFault want) { return warm_fault == want; }
#else
static int warm_fault_is(WarmFault want) { (void)want; return 0; }
#endif

#include "kvm_boot_warm_cpu.h"

static void vm_mark_host_dirty(void *ctx, uint64_t addr, size_t len) {
    Vm *vm = ctx;
    if (!vm->rw_end || !vblk_ram_range_ok(GUEST_RAM_SIZE, addr, len)) return;
    size_t first = (size_t)(addr / GUEST_PAGE_SIZE);
    size_t last = (size_t)((addr + len - 1u) / GUEST_PAGE_SIZE);
    for (size_t p = first; p <= last; ++p)
        vm->host_dirty[p / 64u] |= UINT64_C(1) << (p % 64u);
}

static int kvm_open_checked(const char *kvm_dev) {
    int fd = open(kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (fd < 0) {
        int err = errno;
        if (err == ENOENT || err == ENODEV || err == EACCES || err == EPERM ||
            err == EISDIR || err == ENXIO || err == ENOTDIR) {
            fprintf(stderr, "[SKIP] kvm_boot: %s unavailable: %s\n", kvm_dev, strerror(err));
            return -EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_boot: open %s: %s\n", kvm_dev, strerror(err));
        return -1;
    }
    struct stat kst;
    if (fstat(fd, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        fprintf(stderr, "[SKIP] kvm_boot: %s is not a character device\n", kvm_dev);
        close(fd);
        return -EXIT_NO_KVM;
    }
    int api = ioctl(fd, KVM_GET_API_VERSION, 0);
    if (api != 12) {
        int err = errno;
        close(fd);
        if (api < 0 && (err == ENOTTY || err == EINVAL)) {
            fprintf(stderr, "[SKIP] kvm_boot: %s is not a KVM device: %s\n", kvm_dev, strerror(err));
            return -EXIT_NO_KVM;
        }
        if (api < 0) fprintf(stderr, "kvm_boot: KVM_GET_API_VERSION: %s\n", strerror(err));
        else fprintf(stderr, "kvm_boot: unsupported KVM API version %d (need 12)\n", api);
        return -1;
    }
    return fd;
}

static void vm_set_signal_mask(int vcpu_fd) {
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    if (sigprocmask(SIG_SETMASK, NULL, &cur) != 0) {
        fprintf(stderr, "kvm_boot: sigprocmask query: %s\n", strerror(errno));
        exit(1);
    }
    sigdelset(&cur, SIGUSR1);
    _Static_assert(sizeof(sigset_t) >= 8, "sigset_t >= 8 bytes");
    union {
        struct kvm_signal_mask sm;
        uint8_t raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vcpu_fd, KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_SIGNAL_MASK failed (%s); falling back to SIG_UNBLOCK\n",
                strerror(errno));
        if (sigprocmask(SIG_UNBLOCK, &kicks, NULL) != 0) {
            fprintf(stderr, "kvm_boot: sigprocmask SIG_UNBLOCK: %s\n", strerror(errno));
            exit(1);
        }
    }
}

static void vm_destroy(Vm *vm) {
    sigset_t stop_set, prev_set;
    sigemptyset(&stop_set);
    sigaddset(&stop_set, SIGALRM);
    sigaddset(&stop_set, SIGINT);
    sigaddset(&stop_set, SIGTERM);
    sigaddset(&stop_set, SIGUSR1);
    int blocked = 0;
    if (__atomic_load_n(&g_stop_run, __ATOMIC_ACQUIRE) == vm->run) {
        alarm(0);
        if (sigprocmask(SIG_BLOCK, &stop_set, &prev_set) == 0) blocked = 1;
        __atomic_store_n(&g_stop_run, NULL, __ATOMIC_RELEASE);
    }
    if (vm->run != NULL && vm->run != MAP_FAILED) munmap(vm->run, vm->vcpu_mmap_size);
    if (blocked) (void)sigprocmask(SIG_SETMASK, &prev_set, NULL);
    if (vm->vcpu_fd >= 0) close(vm->vcpu_fd);
    if (vm->ram != NULL && vm->ram != MAP_FAILED) munmap(vm->ram, (size_t)GUEST_RAM_SIZE);
    if (vm->vm_fd >= 0) close(vm->vm_fd);
    if (vm->kvm_fd >= 0) close(vm->kvm_fd);
    if (vm->disk_fd >= 0) close(vm->disk_fd);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
    vm->ram = NULL;
    vm->run = NULL;
}

static int vm_register_slot(Vm *vm, unsigned slot, unsigned flags, uint64_t start, uint64_t end) {
    struct kvm_userspace_memory_region region = {
        .slot = slot, .flags = flags, .guest_phys_addr = start,
        .memory_size = end - start, .userspace_addr = (uint64_t)(uintptr_t)(vm->ram + start),
    };
    if (ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &region) == 0) return 0;
    fprintf(stderr, "kvm_boot: register RAM slot %u: %s\n", slot, strerror(errno));
    return -1;
}

static int vm_register_ram(Vm *vm, const ElfImage *image, int hybrid) {
    if (!hybrid) return vm_register_slot(vm, 0u, 0u, 0u, GUEST_RAM_SIZE);
    vm->rw_start = image->rw_start;
    vm->rw_end = image->rw_end;
    if (vm_register_slot(vm, 0u, 0u, vm->rw_start, vm->rw_end) != 0 ||
        vm_register_slot(vm, 1u, KVM_MEM_LOG_DIRTY_PAGES, 0u, vm->rw_start) != 0 ||
        vm_register_slot(vm, 2u, KVM_MEM_LOG_DIRTY_PAGES, vm->rw_end, GUEST_RAM_SIZE) != 0)
        return -1;
    for (size_t i = 0; i < image->nsegs; ++i)
        vm_mark_host_dirty(vm, image->segs[i].addr, (size_t)image->segs[i].filesz);
    return 0;
}

static int vm_create_validated(Vm *vm, const ElfImage *image, const char *kvm_dev,
                               const char *disk_path, int flags) {
    int read_only = (flags & 1) != 0, hybrid = (flags & 2) != 0, warm = (flags & 8) != 0;
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;
    vm->entry = image->entry;

    /* Open and check the disk before the KVM device, so a bad disk path exits 1 even without KVM. */
    if (vblk_open_disk(disk_path, read_only, &vm->disk_fd, &vm->disk_size) != 0) goto fail;
    vm->kvm_fd = kvm_open_checked(kvm_dev);
    if (vm->kvm_fd < 0) {
        int rc = vm->kvm_fd == -EXIT_NO_KVM ? EXIT_NO_KVM : 1;
        vm->kvm_fd = -1;
        vm_destroy(vm);
        return rc;
    }
    vm->vm_fd = ioctl(vm->kvm_fd, KVM_CREATE_VM, 0);
    if (vm->vm_fd < 0) { fprintf(stderr, "kvm_boot: KVM_CREATE_VM: %s\n", strerror(errno)); goto fail; }
    if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR) > 0 &&
        ioctl(vm->vm_fd, KVM_SET_TSS_ADDR, 0xfffbd000UL) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_TSS_ADDR: %s\n", strerror(errno));
        goto fail;
    }
    vm->ram = (uint8_t *)mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                              MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (vm->ram == MAP_FAILED) { fprintf(stderr, "kvm_boot: mmap 8 MiB guest RAM: %s\n", strerror(errno)); goto fail; }
    if (warm && madvise(vm->ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) {
        fprintf(stderr, "kvm_boot: MADV_DONTFORK guest RAM: %s\n", strerror(errno));
        goto fail;
    }
    elf64_image_copy_to_ram(image, vm->ram);
    if (vm_register_ram(vm, image, hybrid) != 0) goto fail;
    vblk_init(&vm->vblk, vm->disk_fd, vm->disk_size, vm->ram, GUEST_RAM_SIZE, read_only);
    if (hybrid) {
        vm->vblk.mark_host_dirty = vm_mark_host_dirty;
        vm->vblk.dirty_ctx = vm;
    }
    vm->vcpu_fd = ioctl(vm->vm_fd, KVM_CREATE_VCPU, 0);
    if (vm->vcpu_fd < 0) { fprintf(stderr, "kvm_boot: KVM_CREATE_VCPU: %s\n", strerror(errno)); goto fail; }
    int msz = ioctl(vm->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) {
        fprintf(stderr, "kvm_boot: invalid KVM_GET_VCPU_MMAP_SIZE: %d\n", msz);
        goto fail;
    }
    vm->vcpu_mmap_size = (size_t)msz;
    vm->run = (struct kvm_run *)mmap(NULL, vm->vcpu_mmap_size, PROT_READ | PROT_WRITE, MAP_SHARED,
                                     vm->vcpu_fd, 0);
    if (vm->run == MAP_FAILED) { fprintf(stderr, "kvm_boot: mmap kvm_run: %s\n", strerror(errno)); goto fail; }
    __atomic_store_n(&g_stop_run, vm->run, __ATOMIC_RELEASE);
    vm_set_signal_mask(vm->vcpu_fd);
    return 0;
fail:
    vm_destroy(vm);
    return 1;
}

static int vm_create_mode(Vm *vm, const char *kvm_dev, const char *kernel_path,
                          const char *disk_path, ElfImage *reload, int flags) {
    int hybrid = (flags & 2) != 0;
    ElfImage local = {0};
    ElfImage *image = reload ? reload : &local;
    if (elf64_load_image(kernel_path, GUEST_RAM_SIZE, image) != 0) return 1;
    if (hybrid && (image->rw_segments != 1u || !boot_hybrid_span_valid(image->rw_start, image->rw_end))) {
        fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
        elf64_image_destroy(image);
        return 1;
    }
    int rc = vm_create_validated(vm, image, kvm_dev, disk_path, flags | (reload ? 8 : 0));
    if (!reload || rc != 0) elf64_image_destroy(image);
    return rc;
}

/* ---- Warm checkpoint KVM ioctl primitives (bitmap restore & audit live in kvm_boot_warm.aln) ---- */
typedef struct {
    Vm vm;
    ElfImage elf;
    WarmCpu cpu;
    uint8_t *clean_ram;
    uint64_t tsc_reset_start_ns;
} WarmSlot;

static WarmMsrs g_warm_plan;
static WarmSlot g_warm_slots[WARM_NMODES];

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

/* ---- C-ABI boundary shims called from Pure-Alien kvm_boot_*.aln ---- */
int kb_init_signals(void) {
    struct sigaction sa_usr = {.sa_handler = on_stop_signal};
    if (sigaction(SIGUSR1, &sa_usr, NULL) != 0) {
        fprintf(stderr, "kvm_boot: sigaction SIGUSR1: %s\n", strerror(errno));
        return -1;
    }
    sigset_t m;
    sigemptyset(&m);
    sigaddset(&m, SIGUSR1);
    if (sigprocmask(SIG_BLOCK, &m, NULL) != 0) {
        fprintf(stderr, "kvm_boot: sigprocmask SIGUSR1: %s\n", strerror(errno));
        return -1;
    }
    return 0;
}

int kb_test_warm_faults_enabled(void) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    return 1;
#else
    return 0;
#endif
}

void kb_set_warm_fault(int fid) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    warm_fault = (WarmFault)fid;
#else
    (void)fid;
#endif
}

int kb_get_warm_fault(void) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    return (int)warm_fault;
#else
    return 0;
#endif
}

uint64_t kb_monotonic_ns(void) { return monotonic_ns(); }
int kb_stop_signal(void) { return (int)g_stop_signal; }
void kb_close_fd(int fd) { close(fd); }
void kb_clear_alarm(void) { alarm(0); }
void kb_vm_destroy(Vm *vm) { vm_destroy(vm); }

int kb_dirty_bitmap_valid(uint64_t base_page, uint64_t pages, const uint64_t *bits, uint64_t words) {
    return boot_dirty_bitmap_valid(base_page, pages, bits, (size_t)words);
}

int kb_hybrid_span_valid(uint64_t start, uint64_t end) {
    return boot_hybrid_span_valid(start, end);
}

int kb_snapshot_ram_valid(const void *guest, const void *clean, uint64_t clean_bytes) {
    return boot_snapshot_ram_valid(guest, clean, (size_t)clean_bytes);
}

int kb_vm_create_mode(Vm *vm, const char *kvm_dev, const char *kern, const char *disk, int flags) {
    return vm_create_mode(vm, kvm_dev, kern, disk, NULL, flags);
}

int kb_kvm_ioctl(const Vm *vm, int op, void *arg) {
    switch (op) {
    case 0: return ioctl(vm->vcpu_fd, KVM_GET_REGS, arg) == 0 ? 0 : -1;
    case 1: return ioctl(vm->vcpu_fd, KVM_SET_REGS, arg) == 0 ? 0 : -1;
    case 2: return ioctl(vm->vcpu_fd, KVM_GET_SREGS, arg) == 0 ? 0 : -1;
    case 3: return ioctl(vm->vcpu_fd, KVM_SET_SREGS, arg) == 0 ? 0 : -1;
    case 4: return ioctl(vm->kvm_fd, KVM_GET_SUPPORTED_CPUID, arg) == 0 ? 0 : (errno == E2BIG ? -2 : -1);
    case 5: return ioctl(vm->vcpu_fd, KVM_SET_CPUID2, arg) == 0 ? 0 : -1;
    case 6: return ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) > 0 ? 1 : 0;
    case 7: case 8: {
        struct kvm_dirty_log log = {.slot = (uint32_t)(op - 6), .dirty_bitmap = arg};
        return ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &log) == 0 ? 0 : -1;
    }
    case 9: {
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
        struct kvm_enable_cap cap = {.cap = KVM_CAP_ENFORCE_PV_FEATURE_CPUID, .args = {1u}};
        return (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, cap.cap) > 0 &&
                ioctl(vm->vcpu_fd, KVM_ENABLE_CAP, &cap) == 0) ? 0 : -1;
#else
        return -1;
#endif
    }
    default: return -1;
    }
}

int64_t kb_poll_stdin(int timeout_ms, uint8_t *buf, uint64_t cap) {
    struct pollfd pfd = {.fd = STDIN_FILENO, .events = POLLIN};
    int rc;
    do {
        if (g_stop_signal != 0) return -2;
        rc = poll(&pfd, 1u, timeout_ms);
    } while (rc < 0 && errno == EINTR);
    if (g_stop_signal != 0) return -2;
    if (rc < 0) return -3;
    if (rc == 0) return 0;
    if ((pfd.revents & (POLLIN | POLLHUP)) != 0) {
        ssize_t n;
        do {
            if (g_stop_signal != 0) return -2;
            n = read(STDIN_FILENO, buf, (size_t)cap);
        } while (n < 0 && errno == EINTR);
        if (n > 0) return (int64_t)n;
        if (n == 0) return -1;
        return (errno == EAGAIN || errno == EWOULDBLOCK) ? 0 : -3;
    }
    return (pfd.revents & (POLLERR | POLLNVAL)) != 0 ? -1 : 0;
}

int kb_vcpu_step(Vm *vm, uint64_t *out6) {
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    uint64_t mmio_seen = 0;
    for (;;) {
        if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
        int rc;
        do {
            if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
            rc = ioctl(vm->vcpu_fd, KVM_RUN, 0);
            if (rc < 0 && errno == EINTR) {
                if (g_stop_signal != 0) return 128 + (int)g_stop_signal;
                struct timespec zero = {0, 0};
                int sig = sigtimedwait(&kicks, NULL, &zero);
                if (sig > 0) {
                    g_stop_signal = sig;
                    __atomic_store_n(&vm->run->immediate_exit, 1, __ATOMIC_RELEASE);
                    return 128 + (int)g_stop_signal;
                }
            }
        } while (rc < 0 && errno == EINTR);
        if (rc < 0) {
            fprintf(stderr, "kvm_boot: KVM_RUN: %s\n", strerror(errno));
            return 1;
        }
        vm->pending_io = vm->run->exit_reason == KVM_EXIT_IO || vm->run->exit_reason == KVM_EXIT_MMIO;
        if (vm->run->exit_reason == KVM_EXIT_MMIO) {
            mmio_seen = 1;
            uint64_t addr = vm->run->mmio.phys_addr;
            uint32_t len = vm->run->mmio.len;
            if (vm->run->mmio.is_write > 1u || len == 0u || len > 8u || addr < VBLK_MMIO_BASE ||
                addr >= VBLK_MMIO_BASE + VBLK_MMIO_SIZE ||
                (uint64_t)len > (VBLK_MMIO_BASE + VBLK_MMIO_SIZE) - addr) {
                out6[0] = 0;
                out6[1] = vm->run->mmio.is_write;
                out6[2] = addr;
                out6[3] = len;
                return 6;
            }
            if (vblk_window_access(&vm->vblk, addr - VBLK_MMIO_BASE, vm->run->mmio.is_write,
                                   vm->run->mmio.data, len) != 0) {
                out6[0] = 1;
                out6[1] = vm->run->mmio.is_write;
                out6[2] = addr - VBLK_MMIO_BASE;
                out6[3] = len;
                return 6;
            }
            continue;
        }
        if (vm->run->exit_reason == KVM_EXIT_IO) {
            uint16_t port = vm->run->io.port;
            if (!boot_io_allowed(port, vm->run->io.direction, vm->run->io.size, vm->run->io.count,
                                 vm->com1.packed_tx, vm->com1.lcr & 0x80u)) {
                fprintf(stderr, "kvm_boot: unmodeled port I/O %#x (dir=%u size=%u count=%u)\n",
                        (unsigned)port, vm->run->io.direction, vm->run->io.size, vm->run->io.count);
                return 1;
            }
            if (!boot_io_payload_valid(vm->run, vm->vcpu_mmap_size)) {
                fprintf(stderr, "kvm_boot: KVM_EXIT_IO data out of kvm_run bounds\n");
                return 1;
            }
            uint8_t *data = (uint8_t *)vm->run + vm->run->io.data_offset;
            out6[0] = port;
            out6[1] = vm->run->io.direction;
            out6[2] = vm->run->io.size;
            out6[3] = vm->run->io.count;
            out6[4] = (uint64_t)(uintptr_t)data;
            out6[5] = mmio_seen;
            return 0;
        }
        if (vm->run->exit_reason == KVM_EXIT_HLT) return 2;
        if (vm->run->exit_reason == KVM_EXIT_SHUTDOWN) return 3;
        if (vm->run->exit_reason == KVM_EXIT_INTERNAL_ERROR) {
            out6[0] = vm->run->internal.suberror;
            return 4;
        }
        out6[0] = vm->run->exit_reason;
        return 5;
    }
}

int64_t kb_warm_msr_discover(const Vm *probe) {
    return warm_msr_discover(probe, &g_warm_plan) == 0 ? (int64_t)g_warm_plan.nmsrs : -1;
}

int kb_warm_slot_create(int idx, const char *kvm_dev, const char *kern, const char *disk) {
    if (idx < 0 || idx >= WARM_NMODES) return 1;
    WarmSlot *w = &g_warm_slots[idx];
    memset(w, 0, sizeof *w);
    int rc = vm_create_mode(&w->vm, kvm_dev, kern, disk, &w->elf, 1 | (idx != 0 ? 2 : 0) | 8);
    if (rc != 0) elf64_image_destroy(&w->elf);
    return rc;
}

Vm *kb_warm_slot_vm(int idx) { return (idx >= 0 && idx < WARM_NMODES) ? &g_warm_slots[idx].vm : NULL; }

uint8_t *kb_warm_slot_capture(int idx, int allow_tsc_direct) {
    if (idx < 0 || idx >= WARM_NMODES) return NULL;
    WarmSlot *w = &g_warm_slots[idx];
    if (warm_drain_io(&w->vm) != 0 || warm_cpu_capture(&w->vm, &w->cpu, &g_warm_plan, allow_tsc_direct) != 0)
        return NULL;
    w->clean_ram = mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (w->clean_ram == MAP_FAILED || madvise(w->clean_ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0)
        return NULL;
    memcpy(w->clean_ram, w->vm.ram, (size_t)GUEST_RAM_SIZE);
    if (mprotect(w->clean_ram, (size_t)GUEST_RAM_SIZE, PROT_READ) != 0) return NULL;
    return w->clean_ram;
}

int kb_warm_slot_op(int idx, int op) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    WarmSlot *w = &g_warm_slots[idx];
    switch (op) {
    case 0: return warm_drain_io(&w->vm);
    case 1: elf64_image_copy_to_ram(&w->elf, w->vm.ram); return 0;
    case 2: return warm_cpu_valid(&w->cpu) ? 0 : -1;
    case 3: return warm_cpu_restore(&w->vm, &w->cpu, &w->tsc_reset_start_ns);
    case 4: return (warm_drain_io(&w->vm) == 0 && warm_cpu_dirty_witness(&w->vm, &w->cpu) == 0) ? 0 : -1;
    case 5: return warm_cpu_verify(&w->vm, &w->cpu, w->tsc_reset_start_ns);
    case 6:
        if (w->clean_ram && w->clean_ram != MAP_FAILED) munmap(w->clean_ram, (size_t)GUEST_RAM_SIZE);
        free(w->cpu.xsave);
        elf64_image_destroy(&w->elf);
        vm_destroy(&w->vm);
        memset(w, 0, sizeof *w);
        return 0;
    default: return -1;
    }
}

int kb_warm_slot_pread_disk(int idx, uint8_t *buf, uint64_t len) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    const Vm *vm = &g_warm_slots[idx].vm;
    struct stat st;
    if (fstat(vm->disk_fd, &st) != 0 || st.st_size < 0 || (uint64_t)st.st_size != len) return -1;
    return pread_exact(vm->disk_fd, buf, (size_t)len, 0u);
}

int kb_same_inode(const char *a, const char *b) {
    struct stat sa, sb;
    return strcmp(a, b) == 0 ||
           (stat(a, &sa) == 0 && stat(b, &sb) == 0 && sa.st_dev == sb.st_dev && sa.st_ino == sb.st_ino);
}

int kb_is_exec_reg_file(const char *path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISREG(st.st_mode) && access(path, X_OK) == 0;
}

int kb_sched_affinity(int is_set, void *buf, uint64_t sz) {
    return is_set ? sched_setaffinity(0, (size_t)sz, (const cpu_set_t *)buf)
                  : sched_getaffinity(0, (size_t)sz, (cpu_set_t *)buf);
}

static int bench_write_proc(const char *path, const char *buf, size_t len, int allow_enoent) {
    if (len == 0u) return errno = EINVAL, -1;
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return (allow_enoent && errno == ENOENT) ? 0 : -1;
    ssize_t n;
    do { n = write(fd, buf, len); } while (n < 0 && errno == EINTR);
    int saved = errno;
    close(fd);
    errno = saved;
    return n == (ssize_t)len ? 0 : -1;
}

static int bench_read_ready(int fd, uint64_t *out_t1) {
    char buf[BENCH_READY_LEN];
    size_t got = 0;
    while (got < BENCH_READY_LEN) {
        ssize_t n = read(fd, buf + got, BENCH_READY_LEN - got);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return -1;
        got += (size_t)n;
    }
    *out_t1 = monotonic_ns();
    if (memcmp(buf, BENCH_READY_STR, BENCH_READY_LEN) != 0) return -1;
    struct pollfd pfd = {.fd = fd, .events = POLLIN | POLLHUP};
    int prc;
    do { prc = poll(&pfd, 1u, 5000); } while (prc < 0 && errno == EINTR);
    if (prc <= 0) return -1;
    char extra;
    ssize_t tail;
    do { tail = read(fd, &extra, 1u); } while (tail < 0 && errno == EINTR);
    return tail == 0 ? 0 : -1;
}

static int bench_finish_child(pid_t pid, int read_fd, uint64_t t0, uint64_t *out_ns, int *out_code) {
    uint64_t t1 = 0;
    int rok = bench_read_ready(read_fd, &t1);
    close(read_fd);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    pid_t w;
    do { w = waitpid(pid, &st, 0); } while (w < 0 && errno == EINTR);
    if (w != pid) return -1;
    if (WIFEXITED(st)) *out_code = WEXITSTATUS(st);
    if (rok != 0 || *out_code != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

int kb_bench_spawn_mode(const char *unshare_bin, const char *base, uint64_t *out_ns) {
    int use_unshare = unshare_bin && unshare_bin[0];
    char *const argv_base[] = {(char *)(uintptr_t)base, NULL};
    char *const argv_un[] = {(char *)(uintptr_t)unshare_bin, "--user", "--map-root-user",
                             "--mount", "--pid", "--fork", (char *)(uintptr_t)base, NULL};
    char *const envp[] = {NULL};
    int code = -1;
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    posix_spawn_file_actions_t fa;
    if (posix_spawn_file_actions_init(&fa) != 0) {
        close(pfd[0]);
        close(pfd[1]);
        return -1;
    }
    int fa_err = pfd[1] == STDOUT_FILENO ? (fcntl(pfd[1], F_SETFD, 0) != 0)
                                         : (posix_spawn_file_actions_adddup2(&fa, pfd[1], STDOUT_FILENO) != 0);
    pid_t pid = -1;
    int sp = fa_err ? -1 : posix_spawn(&pid, use_unshare ? unshare_bin : base, &fa, NULL,
                                       use_unshare ? argv_un : argv_base, envp);
    close(pfd[1]);
    posix_spawn_file_actions_destroy(&fa);
    if (sp != 0) {
        close(pfd[0]);
        return -1;
    }
    if (bench_finish_child(pid, pfd[0], t0, out_ns, &code) == 0) return 0;
    return (use_unshare && code == 1) ? 1 : -1;
}

int kb_bench_fork_mode(const char *base, int use_ns, uint64_t *out_ns) {
    char umap[64], gmap[64];
    size_t ulen = 0u, glen = 0u;
    if (use_ns) {
        int un = snprintf(umap, sizeof umap, "0 %u 1\n", (unsigned)geteuid());
        int gn = snprintf(gmap, sizeof gmap, "0 %u 1\n", (unsigned)getegid());
        ulen = (un > 0 && (size_t)un < sizeof umap) ? (size_t)un : 0u;
        glen = (gn > 0 && (size_t)gn < sizeof gmap) ? (size_t)gn : 0u;
    }
    char *const argv[] = {(char *)(uintptr_t)base, NULL}, *const envp[] = {NULL};
    unsigned long flags = (unsigned long)(CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID | SIGCHLD);
    uint64_t t0 = monotonic_ns();
    int pfd[2];
    if (pipe2(pfd, O_CLOEXEC) != 0) return -1;
    long raw = use_ns ? syscall(SYS_clone, flags, (void *)0, (void *)0, (void *)0, 0UL) : (long)fork();
    if (raw < 0) {
        int e = errno;
        close(pfd[0]);
        close(pfd[1]);
        if (use_ns && (e == EPERM || e == EACCES || e == EINVAL || e == ENOSYS || e == EUSERS)) return 1;
        return -1;
    }
    if (raw == 0) {
        if (use_ns && (bench_write_proc("/proc/self/setgroups", "deny", 4u, 1) != 0 ||
                       bench_write_proc("/proc/self/uid_map", umap, ulen, 0) != 0 ||
                       bench_write_proc("/proc/self/gid_map", gmap, glen, 0) != 0))
            _exit(125);
        if ((pfd[1] == STDOUT_FILENO ? fcntl(STDOUT_FILENO, F_SETFD, 0) : dup2(pfd[1], STDOUT_FILENO)) < 0) _exit(126);
        execve(base, argv, envp);
        _exit(127);
    }
    close(pfd[1]);
    int code = -1;
    if (bench_finish_child((pid_t)raw, pfd[0], t0, out_ns, &code) == 0) return 0;
    return (use_ns && code == 125) ? 1 : -1;
}

int kb_open_reg_file(const char *path, uint64_t *out_len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open script '%s': %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        fprintf(stderr, "kvm_boot: invalid script file '%s' (not a regular file)\n", path);
        close(fd);
        return -1;
    }
    *out_len = (uint64_t)st.st_size;
    return fd;
}

int kb_arm_watchdog(uint32_t seconds) {
    struct sigaction sa = {.sa_handler = on_stop_signal};
    sigset_t m;
    sigemptyset(&m);
    sigaddset(&m, SIGALRM);
    if (sigaction(SIGALRM, &sa, NULL) != 0 || sigprocmask(SIG_UNBLOCK, &m, NULL) != 0) {
        fprintf(stderr, "kvm_boot: cannot arm the script watchdog: %s\n", strerror(errno));
        return -1;
    }
    alarm(seconds);
    return 0;
}

int kb_tty_enter(void) {
    if (!isatty(STDIN_FILENO)) return 0;
    int saved = 0;
    if (tcgetattr(STDIN_FILENO, &g_orig_tio) == 0) {
        struct termios raw = g_orig_tio;
        raw.c_lflag &= ~(tcflag_t)(ICANON | ECHO);
        raw.c_cc[VMIN] = 1;
        raw.c_cc[VTIME] = 0;
        if (tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0) saved = 1;
    }
    struct sigaction sa = {.sa_handler = on_stop_signal};
    if (sigaction(SIGINT, &sa, NULL) != 0 || sigaction(SIGTERM, &sa, NULL) != 0) {
        fprintf(stderr, "kvm_boot: sigaction SIGINT/SIGTERM: %s\n", strerror(errno));
        if (saved) (void)tcsetattr(STDIN_FILENO, TCSANOW, &g_orig_tio);
        return -1;
    }
    return saved;
}

void kb_tty_restore(int saved) {
    if (saved) (void)tcsetattr(STDIN_FILENO, TCSANOW, &g_orig_tio);
}
