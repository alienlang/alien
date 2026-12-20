/* Minimal /dev/kvm VMM C boundary shim for booting an AlienOS x86-64 ELF64 kernel.
 *
 * Host CLI parsing, polled 16550A COM1 UART, vCPU execution loop, SHA-256 warm
 * isolation audit, and benchmark orchestration live in Pure Alien
 * (kvm_boot_{main,cli,com1,vmm,warm,bench,bench_fmt}.aln). This file retains the
 * Linux /dev/kvm ioctl, mmap, signal, affinity, and readiness-baseline syscall
 * shims plus shared private headers for ELF64/PVH, policy, VirtIO, and warm CPU
 * state. Intended for trusted guests only.
 *
 * Machine model:
 *   - 8 MiB guest physical RAM at [0x0, 0x800000)
 *   - Xen PVH boot ABI at 0x6000 (E820 memmap at 0x6040, cmdline at 0x6080)
 *   - Polled 16550A COM1 UART at 0x3f8..0x3ff and ACPI PM1a shutdown at 0x604
 *   - Modern VirtIO-MMIO v2 block device in 512-byte slot 0 of 0xfeb00000 */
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
#define WARM_HIGH_CANARY (GUEST_RAM_SIZE - sizeof(uint64_t))
#define WARM_NMODES 3
#define BENCH_CPU_A 12
#define BENCH_READY_STR "ready\n"
#define BENCH_READY_LEN 6u

typedef struct {
    uint32_t magic;
    uint32_t version;
    uint32_t flags;
    uint32_t nr_modules;
    uint64_t modlist_paddr;
    uint64_t cmdline_paddr;
    uint64_t rsdp_paddr;
    uint64_t memmap_paddr;
    uint32_t memmap_entries;
    uint32_t reserved;
} HvmStartInfo;

typedef struct {
    uint64_t addr;
    uint64_t size;
    uint32_t type;
    uint32_t reserved;
} HvmMemmapEntry;

_Static_assert(sizeof(HvmStartInfo) == 56u, "PVH v1 hvm_start_info ABI size must match kvm_boot_vmm.aln");
_Static_assert(offsetof(HvmStartInfo, magic) == 0u && offsetof(HvmStartInfo, version) == 4u &&
                   offsetof(HvmStartInfo, cmdline_paddr) == 24u &&
                   offsetof(HvmStartInfo, memmap_paddr) == 40u &&
                   offsetof(HvmStartInfo, memmap_entries) == 48u,
               "PVH v1 hvm_start_info field offsets must match kvm_boot_vmm.aln");
_Static_assert(sizeof(HvmMemmapEntry) == 24u && offsetof(HvmMemmapEntry, size) == 8u &&
                   offsetof(HvmMemmapEntry, type) == 16u,
               "PVH E820 memmap entry layout must match kvm_boot_vmm.aln");
_Static_assert(WARM_LOW_CANARY >= PVH_CMDLINE_ADDR + sizeof ALIENOS_KVM_BENCH_CMDLINE,
               "PVH cmdline must stay clear of WARM_LOW_CANARY");

typedef struct {
    unsigned blk_slot;
    int legacy_used_len, blk_stall, no_start_info, mask_smap, mask_umip;
} VmQuirks;

typedef struct {
    int packed_tx;
    uint8_t lcr;
} Com1Flags;

typedef struct {
    int kvm_fd, vm_fd, vcpu_fd, disk_fd;
    uint8_t *ram;
    struct kvm_run *run;
    size_t vcpu_mmap_size;
    uint64_t disk_size, rw_start, rw_end;
    uint64_t host_dirty[DIRTY_WORDS];
    int pending_io;
    VirtioBlk vblk;
    Com1Flags com1;
} Vm;

static volatile sig_atomic_t g_stop_signal = 0;
static const char *g_kvm_dev = "/dev/kvm";
static char *g_kvm_dev_owned = NULL;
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

static int write_all_fd(int fd, const uint8_t *buf, size_t len) {
    size_t done = 0;
    while (done < len) {
        ssize_t n = write(fd, buf + done, len - done);
        if (n < 0) {
            if (errno == EINTR && g_stop_signal == 0) continue;
            return -1;
        }
        if (n == 0) return -1;
        done += (size_t)n;
    }
    return 0;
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

static int kvm_open_checked(void) {
    int fd = open(g_kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (fd < 0) {
        int err = errno;
        if (err == ENOENT || err == ENODEV || err == EACCES || err == EPERM ||
            err == EISDIR || err == ENXIO || err == ENOTDIR) {
            fprintf(stderr, "[SKIP] kvm_boot: %s unavailable: %s\n", g_kvm_dev, strerror(err));
            return -EXIT_NO_KVM;
        }
        fprintf(stderr, "kvm_boot: open %s: %s\n", g_kvm_dev, strerror(err));
        return -1;
    }
    struct stat kst;
    if (fstat(fd, &kst) != 0 || !S_ISCHR(kst.st_mode)) {
        fprintf(stderr, "[SKIP] kvm_boot: %s is not a character device\n", g_kvm_dev);
        close(fd);
        return -EXIT_NO_KVM;
    }
    int api = ioctl(fd, KVM_GET_API_VERSION, 0);
    if (api != 12) {
        int err = errno;
        close(fd);
        if (api < 0 && (err == ENOTTY || err == EINVAL)) {
            fprintf(stderr, "[SKIP] kvm_boot: %s is not a KVM device: %s\n", g_kvm_dev, strerror(err));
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

static int vm_set_cpuid(int kvm_fd, int vcpu_fd, int warm, const VmQuirks *quirks) {
    uint32_t nent = 256u;
    for (int attempt = 0; attempt < 4; ++attempt) {
        size_t sz = sizeof(struct kvm_cpuid2) + (size_t)nent * sizeof(struct kvm_cpuid_entry2);
        struct kvm_cpuid2 *cpuid = (struct kvm_cpuid2 *)calloc(1u, sz);
        if (cpuid == NULL) return -1;
        cpuid->nent = nent;
        if (ioctl(kvm_fd, KVM_GET_SUPPORTED_CPUID, cpuid) == 0) {
            if (warm) {
                uint32_t keep = 0u;
                for (uint32_t i = 0; i < cpuid->nent; ++i) {
                    struct kvm_cpuid_entry2 e = cpuid->entries[i];
                    if ((e.function >= 0x40000000u && e.function <= 0x4fffffffu) || e.function == 0x8000000au)
                        continue;
                    if (e.function == 0xau || e.function == 0x80000022u) e.eax = e.ebx = e.ecx = e.edx = 0u;
                    if (e.function == 1u) e.ecx &= ~((UINT32_C(1) << 31) | (UINT32_C(1) << 5));
                    if (e.function == 0x80000001u) e.ecx &= ~((UINT32_C(1) << 2) | (UINT32_C(1) << 23));
                    cpuid->entries[keep++] = e;
                }
                cpuid->nent = keep;
            }
            for (uint32_t i = 0; i < cpuid->nent; ++i) {
                struct kvm_cpuid_entry2 *e = &cpuid->entries[i];
                if (e->function != 7u || e->index != 0u) continue;
                if (quirks->mask_smap) e->ebx &= ~(UINT32_C(1) << 20);
                if (quirks->mask_umip) e->ecx &= ~(UINT32_C(1) << 2);
            }
            int rc = ioctl(vcpu_fd, KVM_SET_CPUID2, cpuid);
            free(cpuid);
            return rc == 0 ? 0 : -1;
        }
        int err = errno;
        free(cpuid);
        if (err != E2BIG) return -1;
        nent *= 2u;
    }
    return -1;
}

static void vm_fill_flat32_sregs(struct kvm_sregs *sr) {
    struct kvm_segment cs = {.limit = 0xffffffffu, .selector = 0x08u, .type = 0x0bu,
                             .present = 1u, .db = 1u, .s = 1u, .g = 1u};
    struct kvm_segment ds = {.limit = 0xffffffffu, .selector = 0x10u, .type = 0x03u,
                             .present = 1u, .db = 1u, .s = 1u, .g = 1u};
    sr->cs = cs;
    sr->ds = sr->es = sr->fs = sr->gs = sr->ss = ds;
    memset(&sr->tr, 0, sizeof sr->tr);
    sr->tr.limit = 0x67u;
    sr->tr.type = 0x0bu;
    sr->tr.present = 1u;
    memset(&sr->ldt, 0, sizeof sr->ldt);
    sr->ldt.type = 0x02u;
    sr->ldt.unusable = 1u;
    sr->gdt.base = sr->idt.base = 0u;
    sr->gdt.limit = sr->idt.limit = 0u;
    sr->cr0 = 0x00000011u;
    sr->cr2 = sr->cr3 = sr->cr4 = sr->cr8 = sr->efer = 0u;
    memset(sr->interrupt_bitmap, 0, sizeof sr->interrupt_bitmap);
}

static int vm_init_cpu_flat32(int vcpu_fd, uint64_t entry, uint64_t start_info) {
    struct kvm_sregs sr;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sr) != 0) {
        fprintf(stderr, "kvm_boot: KVM_GET_SREGS: %s\n", strerror(errno));
        return -1;
    }
    vm_fill_flat32_sregs(&sr);
    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sr) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_SREGS: %s\n", strerror(errno));
        return -1;
    }
    struct kvm_regs regs = {.rip = entry, .rbx = start_info, .rflags = 0x2u};
    if (ioctl(vcpu_fd, KVM_SET_REGS, &regs) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_REGS: %s\n", strerror(errno));
        return -1;
    }
    return 0;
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

static int vm_create_validated(Vm *vm, const ElfImage *image, const char *disk_path,
                               const VmQuirks *quirks, int warm, int read_only,
                               int hybrid, int packed_tx) {
    memset(vm, 0, sizeof *vm);
    vm->kvm_fd = vm->vm_fd = vm->vcpu_fd = vm->disk_fd = -1;

    /* Open and check the disk before the KVM device, so a bad disk path exits 1 even without KVM. */
    if (vblk_open_disk(disk_path, read_only, &vm->disk_fd, &vm->disk_size) != 0) {
        vm_destroy(vm);
        return 1;
    }
    vm->kvm_fd = kvm_open_checked();
    if (vm->kvm_fd < 0) {
        int rc = vm->kvm_fd == -EXIT_NO_KVM ? EXIT_NO_KVM : 1;
        vm->kvm_fd = -1;
        vm_destroy(vm);
        return rc;
    }
    vm->vm_fd = ioctl(vm->kvm_fd, KVM_CREATE_VM, 0);
    if (vm->vm_fd < 0) {
        fprintf(stderr, "kvm_boot: KVM_CREATE_VM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_SET_TSS_ADDR) > 0 &&
        ioctl(vm->vm_fd, KVM_SET_TSS_ADDR, 0xfffbd000UL) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_TSS_ADDR: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    vm->ram = (uint8_t *)mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE,
                              MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (vm->ram == MAP_FAILED) {
        fprintf(stderr, "kvm_boot: mmap 8 MiB guest RAM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    /* Linux readiness probes share no guest data. With interleaved fork/clone,
     * inheriting warm RAM would write-protect it for COW and invalidate KVM mappings. */
    if (warm && madvise(vm->ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) {
        fprintf(stderr, "kvm_boot: MADV_DONTFORK guest RAM: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    elf64_image_copy_to_ram(image, vm->ram);
    if (vm_register_ram(vm, image, hybrid) != 0) {
        vm_destroy(vm);
        return 1;
    }
    vblk_init(&vm->vblk, vm->disk_fd, vm->disk_size, vm->ram, GUEST_RAM_SIZE, read_only);
    vm->vblk.slot = quirks->blk_slot;
    vm->vblk.legacy_used_len = quirks->legacy_used_len;
    vm->vblk.stall = quirks->blk_stall;
    if (hybrid) {
        vm->vblk.mark_host_dirty = vm_mark_host_dirty;
        vm->vblk.dirty_ctx = vm;
    }
    vm->com1.packed_tx = packed_tx;
    vm->vcpu_fd = ioctl(vm->vm_fd, KVM_CREATE_VCPU, 0);
    if (vm->vcpu_fd < 0) {
        fprintf(stderr, "kvm_boot: KVM_CREATE_VCPU: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    int msz = ioctl(vm->kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) {
        fprintf(stderr, "kvm_boot: invalid KVM_GET_VCPU_MMAP_SIZE: %d\n", msz);
        vm_destroy(vm);
        return 1;
    }
    vm->vcpu_mmap_size = (size_t)msz;
    vm->run = (struct kvm_run *)mmap(NULL, vm->vcpu_mmap_size, PROT_READ | PROT_WRITE, MAP_SHARED,
                                     vm->vcpu_fd, 0);
    if (vm->run == MAP_FAILED) {
        fprintf(stderr, "kvm_boot: mmap kvm_run: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    __atomic_store_n(&g_stop_run, vm->run, __ATOMIC_RELEASE);
    vm_set_signal_mask(vm->vcpu_fd);
    if (warm) {
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
        struct kvm_enable_cap cap = {.cap = KVM_CAP_ENFORCE_PV_FEATURE_CPUID, .args = {1u}};
        if (ioctl(vm->kvm_fd, KVM_CHECK_EXTENSION, cap.cap) <= 0 ||
            ioctl(vm->vcpu_fd, KVM_ENABLE_CAP, &cap) != 0)
#endif
        {
            fprintf(stderr, "kvm_boot: KVM must enforce the warm PV CPUID mask\n");
            vm_destroy(vm);
            return 1;
        }
    }
    if (vm_set_cpuid(vm->kvm_fd, vm->vcpu_fd, warm, quirks) != 0) {
        fprintf(stderr, "kvm_boot: KVM_SET_CPUID2: %s\n", strerror(errno));
        vm_destroy(vm);
        return 1;
    }
    uint64_t start_info = quirks->no_start_info ? 0u : PVH_INFO_ADDR;
    if (vm_init_cpu_flat32(vm->vcpu_fd, image->entry, start_info) != 0) {
        vm_destroy(vm);
        return 1;
    }
    return 0;
}

static int vm_create_mode(Vm *vm, const char *kernel_path, const char *disk_path,
                          const VmQuirks *quirks, ElfImage *reload, int read_only,
                          int hybrid, int packed_tx) {
    ElfImage local = {0};
    ElfImage *image = reload ? reload : &local;
    if (elf64_load_image(kernel_path, GUEST_RAM_SIZE, image) != 0) return 1;
    if (hybrid && (image->rw_segments != 1u || !boot_hybrid_span_valid(image->rw_start, image->rw_end))) {
        fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
        elf64_image_destroy(image);
        return 1;
    }
    int rc = vm_create_validated(vm, image, disk_path, quirks, reload != NULL, read_only, hybrid, packed_tx);
    if (!reload || rc != 0) elf64_image_destroy(image);
    return rc;
}

/* ---- Warm checkpoint KVM ioctl / timed-reset primitives (audit logic lives in kvm_boot_warm.aln) ---- */
typedef struct {
    Vm vm;
    ElfImage elf;
    int mode;
    WarmCpu cpu;
    uint8_t *clean_ram;
    size_t clean_bytes;
    VirtioBlk vblk;
    unsigned restored_pages_max;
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

static int warm_dirty_log(const Vm *vm, uint32_t slot, uint64_t bits[DIRTY_WORDS]) {
    struct kvm_dirty_log log = {.slot = slot, .dirty_bitmap = bits};
    if (ioctl(vm->vm_fd, KVM_GET_DIRTY_LOG, &log) == 0) return 0;
    perror("kvm_boot: KVM_GET_DIRTY_LOG");
    return -1;
}

/* KVM bitmaps are slot-relative; the host bitmap is indexed by absolute GPA page. */
static unsigned warm_copy_bitmap(WarmSlot *w, uint64_t bits[DIRTY_WORDS], size_t base, size_t n) {
    Vm *vm = &w->vm;
    unsigned copied = 0u;
    for (size_t word = 0; word < (n + 63u) / 64u; ++word) {
        uint64_t pending = bits[word];
        while (pending) {
            size_t sp = word * 64u + (unsigned)__builtin_ctzll(pending);
            pending &= pending - 1u;
            if (sp >= n) break;
            size_t page = base + sp, off = page * (size_t)GUEST_PAGE_SIZE;
            if (off >= vm->rw_start && off < vm->rw_end) continue;
            memcpy(vm->ram + off, w->clean_ram + off, (size_t)GUEST_PAGE_SIZE);
            vm->host_dirty[page / 64u] &= ~(UINT64_C(1) << (page % 64u));
            ++copied;
        }
    }
    return copied;
}

static int warm_restore_hybrid(WarmSlot *w) {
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

static int warm_reset_slot(WarmSlot *w) {
    Vm *vm = &w->vm;
    if (!boot_snapshot_ram_valid(vm->ram, w->clean_ram, w->clean_bytes) ||
        !warm_cpu_valid(&w->cpu) || (unsigned)w->mode >= WARM_NMODES) {
        fprintf(stderr, "kvm_boot: invalid warm checkpoint\n");
        return -1;
    }
    if (warm_drain_io(vm) != 0) return -1;
    if (w->mode == 0) {
        memset(vm->ram, 0, (size_t)GUEST_RAM_SIZE);
        elf64_image_copy_to_ram(&w->elf, vm->ram);
        memcpy(vm->ram + PVH_INFO_ADDR, w->clean_ram + PVH_INFO_ADDR, (size_t)(PVH_LOW_END - PVH_INFO_ADDR));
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
    return 0;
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

void kb_set_kvm_dev(const char *path) {
    char *dup = strdup(path);
    if (!dup) { fprintf(stderr, "kvm_boot: out of memory\n"); exit(1); }
    free(g_kvm_dev_owned);
    g_kvm_dev_owned = dup;
    g_kvm_dev = g_kvm_dev_owned;
}

void kb_set_warm_fault(int fid) {
#ifdef ALIENOS_TEST_WARM_FAULTS
    warm_fault = (WarmFault)fid;
#else
    (void)fid;
#endif
}

uint64_t kb_monotonic_ns(void) { return monotonic_ns(); }
int kb_stop_signal(void) { return (int)g_stop_signal; }
uint64_t kb_guest_ram_size(void) { return GUEST_RAM_SIZE; }
int kb_memcmp(const void *a, const void *b, uint64_t n) { return memcmp(a, b, (size_t)n); }
int kb_write_stdout(const uint8_t *buf, uint64_t len) { return write_all_fd(STDOUT_FILENO, buf, (size_t)len); }
void kb_free_ptr(void *p) { free(p); }
void kb_clear_alarm(void) { alarm(0); }
void kb_vm_set_com1_flags(Vm *vm, int packed_tx, uint32_t lcr) {
    vm->com1.packed_tx = packed_tx;
    vm->com1.lcr = (uint8_t)lcr;
}
Vm *kb_vm_alloc(void) { return (Vm *)calloc(1u, sizeof(Vm)); }
void kb_vm_free(Vm *vm) { free(vm); }
void kb_vm_destroy(Vm *vm) { vm_destroy(vm); }
uint8_t *kb_vm_ram(Vm *vm) { return vm->ram; }
uint64_t kb_vm_disk_size(Vm *vm) { return vm->disk_size; }
void kb_vm_mark_host_dirty(Vm *vm, uint64_t addr, uint64_t len) { vm_mark_host_dirty(vm, addr, (size_t)len); }
int kb_vblk_is_live(Vm *vm) { return (vm->vblk.status & VBLK_STATUS_LIVE) == VBLK_STATUS_LIVE; }

int kb_vm_create_mode(Vm *vm, const char *kern, const char *disk, int blk_slot, int legacy_used,
                      int blk_stall, int no_start_info, int mask_smap, int mask_umip,
                      int ro, int hybrid, int packed_tx) {
    VmQuirks q = {(unsigned)blk_slot, legacy_used, blk_stall, no_start_info, mask_smap, mask_umip};
    return vm_create_mode(vm, kern, disk, &q, NULL, ro, hybrid, packed_tx);
}

int kb_vblk_shutdown_state(Vm *vm) {
    if (vm->vblk.stall_pending) return -1;
    return vm->vblk.stall ? (int)vm->vblk.stall_resets + 1 : 0;
}

void kb_vm_get_dump_regs(const Vm *vm, uint64_t *out7) {
    struct kvm_regs r = {0};
    struct kvm_sregs sr = {0};
    (void)ioctl(vm->vcpu_fd, KVM_GET_REGS, &r);
    (void)ioctl(vm->vcpu_fd, KVM_GET_SREGS, &sr);
    out7[0] = r.rip;
    out7[1] = r.rsp;
    out7[2] = r.rax;
    out7[3] = sr.cr0;
    out7[4] = sr.cr2;
    out7[5] = sr.cr3;
    out7[6] = sr.efer;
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
                fprintf(stderr, "kvm_boot: unmapped MMIO %s at %#" PRIx64 " len=%u\n",
                        vm->run->mmio.is_write ? "write" : "read", addr, len);
                out6[0] = 0;
                return 6;
            }
            if (vblk_window_access(&vm->vblk, addr - VBLK_MMIO_BASE, vm->run->mmio.is_write,
                                   vm->run->mmio.data, len) != 0) {
                fprintf(stderr, "kvm_boot: invalid virtio-mmio %s at offset %#" PRIx64 " len=%u\n",
                        vm->run->mmio.is_write ? "write" : "read", addr - VBLK_MMIO_BASE, len);
                out6[0] = 1;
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

int kb_warm_probe_msrs(const char *kern, const char *disk, uint64_t *out_nmsrs) {
    static const VmQuirks none;
    Vm probe;
    ElfImage elf = {0};
    int rc = vm_create_mode(&probe, kern, disk, &none, &elf, 1, 0, 0);
    if (rc == 0) {
        rc = warm_msr_discover(&probe, &g_warm_plan) == 0 ? 0 : 1;
        vm_destroy(&probe);
    }
    elf64_image_destroy(&elf);
    if (rc == 0) *out_nmsrs = g_warm_plan.nmsrs;
    return rc;
}

int kb_warm_slot_create(int idx, const char *kern, const char *disk) {
    static const VmQuirks none;
    if (idx < 0 || idx >= WARM_NMODES) return 1;
    WarmSlot *w = &g_warm_slots[idx];
    memset(w, 0, sizeof *w);
    int rc = vm_create_mode(&w->vm, kern, disk, &none, &w->elf, 1, idx != 0, 1);
    if (rc != 0) {
        elf64_image_destroy(&w->elf);
        return rc;
    }
    w->mode = idx;
    if (w->vm.disk_size < UINT64_C(256) * 512u) {
        fprintf(stderr, "kvm_boot: warm AlienFS disk must contain at least 256 sectors\n");
        elf64_image_destroy(&w->elf);
        vm_destroy(&w->vm);
        return 1;
    }
    if (ioctl(w->vm.kvm_fd, KVM_CHECK_EXTENSION, KVM_CAP_IMMEDIATE_EXIT) <= 0) {
        fprintf(stderr, "kvm_boot: KVM_CAP_IMMEDIATE_EXIT is required for warm reset\n");
        elf64_image_destroy(&w->elf);
        vm_destroy(&w->vm);
        return 1;
    }
    return 0;
}

int kb_warm_slot_capture(int idx, int allow_tsc_direct) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    WarmSlot *w = &g_warm_slots[idx];
    Vm *vm = &w->vm;
    if (warm_drain_io(vm) != 0 || warm_cpu_capture(vm, &w->cpu, &g_warm_plan, allow_tsc_direct) != 0) return -1;
    w->vblk = vm->vblk;
    w->clean_ram = mmap(NULL, (size_t)GUEST_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (w->clean_ram == MAP_FAILED || madvise(w->clean_ram, (size_t)GUEST_RAM_SIZE, MADV_DONTFORK) != 0) return -1;
    memcpy(w->clean_ram, vm->ram, (size_t)GUEST_RAM_SIZE);
    if (mprotect(w->clean_ram, (size_t)GUEST_RAM_SIZE, PROT_READ) != 0) return -1;
    if (w->mode != 0) {
        uint64_t discard[DIRTY_WORDS];
        if (warm_dirty_log(vm, 1u, discard) != 0 || warm_dirty_log(vm, 2u, discard) != 0) return -1;
        memset(vm->host_dirty, 0, sizeof vm->host_dirty);
    }
    w->clean_bytes = (size_t)GUEST_RAM_SIZE;
    return 0;
}

int kb_warm_slot_reset_timed(int idx, uint64_t *out_t01) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    WarmSlot *w = &g_warm_slots[idx];
    uint64_t t0 = monotonic_ns();
    if (warm_reset_slot(w) != 0) return -1;
    const uint8_t *ram = w->vm.ram;
    if (vblk_rd64(ram + WARM_GUEST_LOW_GPA) != 0u) return -2;
    if (vblk_rd64(ram + WARM_GUEST_HIGH_GPA) != 0u) return -3;
    if (vblk_rd64(ram + WARM_LOW_CANARY) != 0u || vblk_rd64(ram + WARM_HIGH_CANARY) != 0u) return -4;
    out_t01[0] = t0;
    out_t01[1] = monotonic_ns();
    return 0;
}

int kb_warm_slot_reset_audit(int idx) {
    return (idx >= 0 && idx < WARM_NMODES) ? warm_reset_slot(&g_warm_slots[idx]) : -1;
}
int kb_warm_slot_dirty_cpu(int idx) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    WarmSlot *w = &g_warm_slots[idx];
    return (warm_drain_io(&w->vm) == 0 && warm_cpu_dirty_witness(&w->vm, &w->cpu) == 0) ? 0 : -1;
}
int kb_warm_slot_verify_cpu(int idx) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    WarmSlot *w = &g_warm_slots[idx];
    return warm_cpu_verify(&w->vm, &w->cpu, w->tsc_reset_start_ns);
}
Vm *kb_warm_slot_vm(int idx) { return (idx >= 0 && idx < WARM_NMODES) ? &g_warm_slots[idx].vm : NULL; }
uint8_t *kb_warm_slot_clean_ram(int idx) {
    return (idx >= 0 && idx < WARM_NMODES) ? g_warm_slots[idx].clean_ram : NULL;
}
uint64_t kb_warm_slot_disk_size(int idx) {
    return (idx >= 0 && idx < WARM_NMODES) ? g_warm_slots[idx].vm.disk_size : 0u;
}

int kb_warm_slot_pread_disk(int idx, uint8_t *buf, uint64_t len) {
    if (idx < 0 || idx >= WARM_NMODES) return -1;
    const Vm *vm = &g_warm_slots[idx].vm;
    struct stat st;
    if (fstat(vm->disk_fd, &st) != 0 || st.st_size < 0 || (uint64_t)st.st_size != len) return -1;
    return pread_exact(vm->disk_fd, buf, (size_t)len, 0u);
}

uint32_t kb_warm_slot_destroy(int idx) {
    if (idx < 0 || idx >= WARM_NMODES) return 0u;
    WarmSlot *w = &g_warm_slots[idx];
    uint32_t pages = w->restored_pages_max;
    if (w->clean_ram && w->clean_ram != MAP_FAILED) munmap(w->clean_ram, (size_t)GUEST_RAM_SIZE);
    free(w->cpu.xsave);
    elf64_image_destroy(&w->elf);
    vm_destroy(&w->vm);
    memset(w, 0, sizeof *w);
    return pages;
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

/* Unified CPU-affinity pin helper: ncpus in {2,4}, exact_only=1 requires exact inherited [12..12+ncpus).
 * Returns 0 on success, -1 on sched_getaffinity, -2 on <ncpus allowed, -3 on sched_setaffinity, -4 on !exact. */
int kb_pin_cpus(int ncpus, int exact_only, int *out_cpus, int *out_fb) {
    cpu_set_t avail, req;
    CPU_ZERO(&avail);
    CPU_ZERO(&req);
    *out_fb = 0;
    if (sched_getaffinity(0, sizeof avail, &avail) != 0) {
        fprintf(stderr, "kvm_boot: sched_getaffinity: %s\n", strerror(errno));
        return -1;
    }
    int all_pref = 1;
    for (int i = 0; i < ncpus; ++i) {
        out_cpus[i] = BENCH_CPU_A + i;
        CPU_SET(out_cpus[i], &req);
        all_pref &= !!CPU_ISSET(out_cpus[i], &avail);
    }
    if (exact_only) return CPU_EQUAL(&avail, &req) ? 0 : -4;
    if (!all_pref) {
        CPU_ZERO(&req);
        int n = 0;
        for (int c = 0; c < CPU_SETSIZE && n < ncpus; ++c) {
            if (!CPU_ISSET(c, &avail)) continue;
            out_cpus[n++] = c;
            CPU_SET(c, &req);
        }
        if (n < ncpus) return -2;
        *out_fb = 1;
    }
    if (sched_setaffinity(0, sizeof req, &req) != 0 ||
        sched_getaffinity(0, sizeof avail, &avail) != 0 || !CPU_EQUAL(&avail, &req))
        return -3;
    return 0;
}

static int bench_write_proc(const char *path, const char *buf, size_t len, int allow_enoent) {
    if (len == 0u) return errno = EINVAL, -1;
    int fd = open(path, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return (allow_enoent && errno == ENOENT) ? 0 : -1;
    ssize_t n;
    do { n = write(fd, buf, len); } while (n < 0 && errno == EINTR);
    int saved = errno;
    close(fd); errno = saved;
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

static int bench_wait_pid(pid_t pid, int *out_st) {
    pid_t w;
    do { w = waitpid(pid, out_st, 0); } while (w < 0 && errno == EINTR);
    return w == pid ? 0 : -1;
}

static int bench_finish_child(pid_t pid, int read_fd, uint64_t t0, uint64_t *out_ns, int *out_code) {
    uint64_t t1 = 0;
    int rok = bench_read_ready(read_fd, &t1);
    close(read_fd);
    if (rok != 0) (void)kill(pid, SIGKILL);
    int st = 0;
    if (bench_wait_pid(pid, &st) != 0) return -1;
    if (WIFEXITED(st)) *out_code = WEXITSTATUS(st);
    if (rok != 0 || *out_code != 0) return -1;
    *out_ns = t1 - t0;
    return 0;
}

static int bench_spawn_argv(const char *exe, char *const argv[], uint64_t *out_ns, int *out_code) {
    char *const envp[] = {NULL};
    *out_code = -1;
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
    int sp = fa_err ? -1 : posix_spawn(&pid, exe, &fa, NULL, argv, envp);
    close(pfd[1]);
    posix_spawn_file_actions_destroy(&fa);
    if (sp != 0) {
        close(pfd[0]);
        return -1;
    }
    return bench_finish_child(pid, pfd[0], t0, out_ns, out_code);
}

int kb_bench_spawn_mode(const char *unshare_bin, const char *base, uint64_t *out_ns) {
    int use_unshare = unshare_bin && unshare_bin[0];
    char *const argv_base[] = {(char *)(uintptr_t)base, NULL};
    char *const argv_un[] = {(char *)(uintptr_t)unshare_bin, "--user", "--map-root-user",
                             "--mount", "--pid", "--fork", (char *)(uintptr_t)base, NULL};
    int code = -1;
    if (bench_spawn_argv(use_unshare ? unshare_bin : base, use_unshare ? argv_un : argv_base, out_ns, &code) == 0)
        return 0;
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

int kb_atomic_write_file(const char *path, const char *data, uint64_t dlen, const char *g1, const char *g2) {
    size_t plen = strlen(path);
    char *tmp = (char *)malloc(plen + sizeof ".tmp.XXXXXX");
    if (!tmp) return -1;
    snprintf(tmp, plen + sizeof ".tmp.XXXXXX", "%s.tmp.XXXXXX", path);
    int fd = mkostemp(tmp, O_CLOEXEC), rc = -1;
    if (fd < 0) {
        fprintf(stderr, "kvm_boot: open temp json output '%s': %s\n", tmp, strerror(errno));
    } else {
        int werr = write_all_fd(fd, (const uint8_t *)data, (size_t)dlen);
        if (close(fd) != 0 || werr != 0)
            fprintf(stderr, "kvm_boot: write json output '%s' failed\n", path);
        else if ((g1 && g1[0] && kb_same_inode(g1, path)) || (g2 && g2[0] && kb_same_inode(g2, path)))
            fprintf(stderr, "kvm_boot: benchmark input and JSON destination must be distinct\n");
        else if ((rc = rename(tmp, path)) != 0)
            fprintf(stderr, "kvm_boot: rename json output '%s': %s\n", path, strerror(errno));
        if (rc != 0) (void)unlink(tmp);
    }
    free(tmp);
    return rc;
}

uint8_t *kb_read_reg_file(const char *path, uint64_t *out_len) {
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) { fprintf(stderr, "kvm_boot: open script '%s': %s\n", path, strerror(errno)); return NULL; }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0) {
        fprintf(stderr, "kvm_boot: invalid script file '%s' (not a regular file)\n", path);
        close(fd); return NULL;
    }
    size_t sz = (size_t)st.st_size;
    if (sz > 16u * 1024u * 1024u) {
        fprintf(stderr, "kvm_boot: script file '%s' exceeds 16 MiB limit\n", path);
        close(fd); return NULL;
    }
    uint8_t *buf = (uint8_t *)malloc(sz > 0u ? sz : 1u);
    if (!buf || (sz > 0u && pread_exact(fd, buf, sz, 0u) != 0)) {
        fprintf(stderr, "kvm_boot: failed to read script '%s'\n", path);
        free(buf); close(fd); return NULL;
    }
    close(fd);
    *out_len = (uint64_t)sz;
    return buf;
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
