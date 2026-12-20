/* Minimal /dev/kvm VMM C boundary shim for booting an AlienOS x86-64 ELF64 kernel.
 *
 * Host CLI parsing, polled 16550A COM1 UART, KVM/POSIX syscall orchestration,
 * CPUID/flat32 vCPU configuration, vCPU execution loop, hybrid dirty-page
 * warm-reset bitmap restore, SHA-256 isolation audit, CPU affinity pinning,
 * atomic report emission, and benchmark orchestration live in Pure Alien
 * (kvm_boot_{main,cli,com1,sys,vmm,warm,bench,bench_fmt}.aln). This file
 * retains only the formal-model KVM anchors, signal handler, KVM_RUN step,
 * fork/clone child exec, and non-variadic syscall/header shims. */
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
#define PVH_INFO_ADDR UINT64_C(0x6000)
#define PVH_CMDLINE_ADDR UINT64_C(0x6080)
#define PVH_LOW_END UINT64_C(0x7000)
#define WARM_LOW_CANARY (PVH_LOW_END - sizeof(uint64_t))
#define WARM_NMODES 3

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

_Static_assert(GUEST_RAM_SIZE == 8388608u && GUEST_PAGE_SIZE == 4096u &&
               WARM_LOW_CANARY >= PVH_CMDLINE_ADDR + sizeof ALIENOS_KVM_BENCH_CMDLINE,
               "guest RAM and PVH canary geometry must match kvm_boot_vmm.aln");
_Static_assert(sizeof(Vm) == 496u && offsetof(Vm, kvm_fd) == 0u && offsetof(Vm, vm_fd) == 4u &&
               offsetof(Vm, vcpu_fd) == 8u && offsetof(Vm, disk_fd) == 12u && offsetof(Vm, ram) == 16u &&
               offsetof(Vm, run) == 24u && offsetof(Vm, vcpu_mmap_size) == 32u && offsetof(Vm, disk_size) == 40u &&
               offsetof(Vm, rw_start) == 48u && offsetof(Vm, rw_end) == 56u && offsetof(Vm, entry) == 64u &&
               offsetof(Vm, com1) == 76u && offsetof(Vm, host_dirty) == 88u && offsetof(Vm, vblk) == 344u &&
               sizeof(VirtioBlk) == 152u && offsetof(VirtioBlk, status) == 72u &&
               offsetof(VirtioBlk, slot) == 132u && offsetof(VirtioBlk, legacy_used_len) == 136u &&
               offsetof(VirtioBlk, stall) == 140u && offsetof(VirtioBlk, stall_pending) == 144u &&
               offsetof(VirtioBlk, stall_resets) == 148u && VBLK_STATUS_LIVE == 15u,
               "Vm/VirtioBlk ABI layout must match kvm_boot_{sys,vmm,warm,com1}.aln");
_Static_assert(sizeof(struct kvm_regs) == 144u && offsetof(struct kvm_regs, rbx) == 8u &&
               offsetof(struct kvm_regs, rsp) == 48u && offsetof(struct kvm_regs, rip) == 128u &&
               offsetof(struct kvm_regs, rflags) == 136u && sizeof(struct kvm_sregs) == 312u &&
               offsetof(struct kvm_sregs, tr) == 144u && offsetof(struct kvm_sregs, ldt) == 168u &&
               offsetof(struct kvm_sregs, cr0) == 224u && offsetof(struct kvm_sregs, efer) == 264u &&
               offsetof(struct kvm_sregs, apic_base) == 272u && offsetof(struct kvm_sregs, interrupt_bitmap) == 280u &&
               sizeof(struct kvm_cpuid2) == 8u && sizeof(struct kvm_cpuid_entry2) == 40u &&
               sizeof(struct kvm_run) == 2352u && sizeof(struct kvm_dirty_log) == 16u &&
               offsetof(struct kvm_dirty_log, dirty_bitmap) == 8u && sizeof(struct kvm_enable_cap) == 104u &&
               offsetof(struct kvm_enable_cap, args) == 8u && sizeof(struct kvm_signal_mask) == 4u &&
               sizeof(cpu_set_t) == 128u && sizeof(sigset_t) >= 8u && sizeof(struct pollfd) == 8u &&
               sizeof(struct termios) == 60u && offsetof(struct termios, c_lflag) == 12u &&
               offsetof(struct termios, c_cc) == 17u && sizeof(posix_spawn_file_actions_t) == 80u,
               "Linux KVM/POSIX UAPI layout must match kvm_boot_{sys,vmm,warm,bench}.aln");
_Static_assert(KVM_GET_API_VERSION == 44544u && KVM_CREATE_VM == 44545u && KVM_CHECK_EXTENSION == 44547u &&
               KVM_GET_VCPU_MMAP_SIZE == 44548u && KVM_CREATE_VCPU == 44609u && KVM_SET_TSS_ADDR == 44615u &&
               KVM_SET_SIGNAL_MASK == 1074048651u && KVM_GET_REGS == 2156965505u && KVM_SET_REGS == 1083223682u &&
               KVM_GET_SREGS == 2167975555u && KVM_SET_SREGS == 1094233732u &&
               KVM_GET_SUPPORTED_CPUID == 3221794309u && KVM_SET_CPUID2 == 1074310800u &&
               KVM_GET_DIRTY_LOG == 1074835010u && KVM_ENABLE_CAP == 1080602275u &&
               KVM_CAP_SET_TSS_ADDR == 4 && KVM_CAP_IMMEDIATE_EXIT == 136 &&
               (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
               (O_RDONLY | O_CLOEXEC | O_NONBLOCK) == 526336 && SIGUSR1 == 10 && SIGALRM == 14 &&
               SIGINT == 2 && SIGTERM == 15 && MADV_DONTFORK == 10 && ICANON == 2 && ECHO == 8 &&
               VMIN == 6 && VTIME == 5 && POLLIN == 1 && POLLERR == 8 && POLLHUP == 16 && POLLNVAL == 32 &&
               EINTR == 4 && EAGAIN == 11 && E2BIG == 7 && ENOENT == 2 && ENODEV == 19 && EACCES == 13 &&
               EPERM == 1 && EISDIR == 21 && ENXIO == 6 && ENOTDIR == 20 && ENOTTY == 25 && EINVAL == 22 &&
               ENOSYS == 38 && EUSERS == 87 && S_IFMT == 61440 && S_IFCHR == 8192 && S_IFREG == 32768,
               "Linux x86-64 KVM/POSIX constants must match kvm_boot_sys.aln");
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
_Static_assert(KVM_CAP_ENFORCE_PV_FEATURE_CPUID == 190, "KVM_CAP_ENFORCE_PV_FEATURE_CPUID ABI");
#endif

static volatile sig_atomic_t g_stop_signal = 0;
static struct kvm_run *g_stop_run = NULL;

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

/* ---- Warm checkpoint KVM ioctl primitives (bitmap restore & audit live in kvm_boot_warm.aln) ---- */
typedef struct {
    Vm vm;
    ElfImage elf;
    WarmCpu cpu;
    uint64_t tsc_reset_start_ns;
} WarmSlot;

static WarmMsrs g_warm_plan;
static WarmSlot g_warm_slots[WARM_NMODES];
static ElfImage g_tmp_elf;

static ElfImage *slot_elf(int slot) {
    return (slot >= 0 && slot < WARM_NMODES) ? &g_warm_slots[slot].elf : &g_tmp_elf;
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

/* ---- C-ABI boundary shims called from Pure-Alien kvm_boot_*.aln ---- */
int kb_errno(void) { return errno; }
int kb_open2(const char *path, int flags) { return open(path, flags); }
int kb_ioctl_u64(int fd, unsigned long req, uint64_t arg) { return ioctl(fd, req, arg); }
int kb_fcntl_setfd(int fd, int val) { return fcntl(fd, F_SETFD, val); }
uint64_t kb_monotonic_ns(void) { return monotonic_ns(); }
int kb_stop_signal(void) { return (int)g_stop_signal; }
void kb_set_stop_run(struct kvm_run *run) { __atomic_store_n(&g_stop_run, run, __ATOMIC_RELEASE); }

void kb_unmap_stop_run(struct kvm_run *run, uint64_t sz) {
    sigset_t stop_set, prev_set;
    sigemptyset(&stop_set);
    sigaddset(&stop_set, SIGALRM);
    sigaddset(&stop_set, SIGINT);
    sigaddset(&stop_set, SIGTERM);
    sigaddset(&stop_set, SIGUSR1);
    int blocked = 0;
    if (__atomic_load_n(&g_stop_run, __ATOMIC_ACQUIRE) == run) {
        alarm(0);
        if (sigprocmask(SIG_BLOCK, &stop_set, &prev_set) == 0) blocked = 1;
        __atomic_store_n(&g_stop_run, NULL, __ATOMIC_RELEASE);
    }
    munmap(run, (size_t)sz);
    if (blocked) (void)sigprocmask(SIG_SETMASK, &prev_set, NULL);
}

int kb_install_stop_sig(int sig, int mask_op) {
    struct sigaction sa = {.sa_handler = on_stop_signal};
    if (sigaction(sig, &sa, NULL) != 0) return -1;
    if (mask_op != 0) {
        sigset_t m;
        sigemptyset(&m);
        sigaddset(&m, sig);
        if (sigprocmask(mask_op > 0 ? SIG_UNBLOCK : SIG_BLOCK, &m, NULL) != 0) return -1;
    }
    return 0;
}

int kb_stat_info(const char *path, int fd, uint64_t out4[4]) {
    struct stat st;
    if ((fd >= 0 ? fstat(fd, &st) : stat(path, &st)) != 0 || st.st_size < 0) return -1;
    out4[0] = (uint64_t)st.st_dev;
    out4[1] = (uint64_t)st.st_ino;
    out4[2] = (uint64_t)st.st_mode;
    out4[3] = (uint64_t)st.st_size;
    return 0;
}

int kb_vm_prep_elf(const char *kern, int slot, int hybrid, uint64_t *out_entry) {
    ElfImage *image = slot_elf(slot);
    memset(image, 0, sizeof *image);
    if (elf64_load_image(kern, GUEST_RAM_SIZE, image) != 0) return -1;
    if (hybrid && (image->rw_segments != 1u || !boot_hybrid_span_valid(image->rw_start, image->rw_end))) {
        fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
        elf64_image_destroy(image);
        return -1;
    }
    *out_entry = image->entry;
    return 0;
}

int kb_vm_bind_ram_vblk(Vm *vm, int slot, int hybrid, int read_only) {
    const ElfImage *image = slot_elf(slot);
    elf64_image_copy_to_ram(image, vm->ram);
    if (vm_register_ram(vm, image, hybrid) != 0) return -1;
    vblk_init(&vm->vblk, vm->disk_fd, vm->disk_size, vm->ram, GUEST_RAM_SIZE, read_only);
    if (hybrid) {
        vm->vblk.mark_host_dirty = vm_mark_host_dirty;
        vm->vblk.dirty_ctx = vm;
    }
    return 0;
}

void kb_vm_free_elf(int slot) { elf64_image_destroy(slot_elf(slot)); }

int kb_vblk_open_disk(Vm *vm, const char *disk, int ro) {
    return vblk_open_disk(disk, ro, &vm->disk_fd, &vm->disk_size);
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

int kb_dirty_bitmap_valid(uint64_t base_page, uint64_t pages, const uint64_t *bits, uint64_t words) {
    return boot_dirty_bitmap_valid(base_page, pages, bits, (size_t)words);
}

int kb_hybrid_span_valid(uint64_t start, uint64_t end) {
    return boot_hybrid_span_valid(start, end);
}

int kb_snapshot_ram_valid(const void *guest, const void *clean, uint64_t clean_bytes) {
    return boot_snapshot_ram_valid(guest, clean, (size_t)clean_bytes);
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

Vm *kb_warm_slot_vm(int idx) { return (idx >= 0 && idx < WARM_NMODES) ? &g_warm_slots[idx].vm : NULL; }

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
        free(w->cpu.xsave);
        elf64_image_destroy(&w->elf);
        memset(w, 0, sizeof *w);
        return 0;
    case 7:
    case 8:
        return (warm_drain_io(&w->vm) == 0 &&
                warm_cpu_capture(&w->vm, &w->cpu, &g_warm_plan, op == 8) == 0) ? 0 : -1;
    case 9:
        memset(w, 0, sizeof *w);
        return 0;
    default: return -1;
    }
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

/* Async-signal-safe fork/clone + child exec helper for Linux readiness baselines. */
int kb_fork_exec_child(const char *base, int use_ns, int write_fd,
                       const char *umap, size_t ulen, const char *gmap, size_t glen) {
    char *const argv[] = {(char *)(uintptr_t)base, NULL}, *const envp[] = {NULL};
    unsigned long flags = (unsigned long)(CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID | SIGCHLD);
    long raw = use_ns ? syscall(SYS_clone, flags, (void *)0, (void *)0, (void *)0, 0UL) : (long)fork();
    if (raw < 0) return -errno;
    if (raw == 0) {
        if (use_ns && (bench_write_proc("/proc/self/setgroups", "deny", 4u, 1) != 0 ||
                       bench_write_proc("/proc/self/uid_map", umap, ulen, 0) != 0 ||
                       bench_write_proc("/proc/self/gid_map", gmap, glen, 0) != 0))
            _exit(125);
        if ((write_fd == STDOUT_FILENO ? fcntl(STDOUT_FILENO, F_SETFD, 0) : dup2(write_fd, STDOUT_FILENO)) < 0)
            _exit(126);
        execve(base, argv, envp);
        _exit(127);
    }
    return (int)raw;
}
