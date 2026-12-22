/* Minimal /dev/kvm VMM C boundary shim: formal-model KVM anchors and Linux UAPI ABI locks.
 * Host CLI, COM1, VirtIO-blk, warm vCPU/MSR/XSAVE/TSC, KVM/POSIX syscalls, KVM_RUN loop,
 * ELF slot buffers, and benchmarks live in Pure Alien (kvm_boot_*.aln, boot_host_emit.aln). */
#define _GNU_SOURCE
#include "boot_bench_protocol.h"
#include "kvm_boot_virtio.h"
#include <elf.h>
#include <linux/kvm.h>
#include <poll.h>
#include <sched.h>
#include <signal.h>
#include <spawn.h>
#include <sys/ioctl.h>
#include <sys/syscall.h>
#include <termios.h>
#include <time.h>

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
  _Alignas(8) uint8_t vblk[152];
} Vm;

_Static_assert(GUEST_RAM_SIZE == 8388608u && GUEST_PAGE_SIZE == 4096u &&
                   sizeof(ALIENFS_DEFER_CMDLINE) == 14u &&
                   sizeof(ALIENOS_KVM_BENCH_CMDLINE) == 34u && WARM_GUEST_LOW_GPA == 0x7000u &&
                   WARM_GUEST_HIGH_GPA == 0x7fe000u &&
                   WARM_GUEST_CANARY == UINT64_C(0x13579bdf2468ace0) &&
                   WARM_LOW_CANARY >= PVH_CMDLINE_ADDR + sizeof ALIENOS_KVM_BENCH_CMDLINE,
               "guest RAM and PVH canary geometry must match kvm_boot_vmm.aln");
_Static_assert(sizeof(Vm) == 496u && offsetof(Vm, kvm_fd) == 0u && offsetof(Vm, vm_fd) == 4u &&
                   offsetof(Vm, vcpu_fd) == 8u && offsetof(Vm, disk_fd) == 12u &&
                   offsetof(Vm, ram) == 16u && offsetof(Vm, run) == 24u &&
                   offsetof(Vm, vcpu_mmap_size) == 32u && offsetof(Vm, disk_size) == 40u &&
                   offsetof(Vm, rw_start) == 48u && offsetof(Vm, rw_end) == 56u &&
                   offsetof(Vm, entry) == 64u && offsetof(Vm, pending_io) == 72u &&
                   offsetof(Vm, com1) == 76u && offsetof(Com1Flags, packed_tx) == 0u &&
                   offsetof(Com1Flags, lcr) == 4u && offsetof(Vm, host_dirty) == 88u &&
                   offsetof(Vm, vblk) == 344u && sizeof(((Vm *)0)->vblk) == 152u &&
                   VBLK_STATUS_LIVE == 15u,
               "Vm/Com1/vblk ABI layout must match kvm_boot_{sys,virtio,vmm,warm,com1}.aln");
_Static_assert(
    sizeof(struct kvm_regs) == 144u && offsetof(struct kvm_regs, rbx) == 8u &&
        offsetof(struct kvm_regs, rsp) == 48u && offsetof(struct kvm_regs, rip) == 128u &&
        offsetof(struct kvm_regs, rflags) == 136u && sizeof(struct kvm_sregs) == 312u &&
        offsetof(struct kvm_sregs, tr) == 144u && offsetof(struct kvm_sregs, ldt) == 168u &&
        offsetof(struct kvm_sregs, cr0) == 224u && offsetof(struct kvm_sregs, efer) == 264u &&
        offsetof(struct kvm_sregs, apic_base) == 272u &&
        offsetof(struct kvm_sregs, interrupt_bitmap) == 280u && sizeof(struct kvm_cpuid2) == 8u &&
        sizeof(struct kvm_cpuid_entry2) == 40u && sizeof(struct kvm_run) == 2352u &&
        offsetof(struct kvm_run, request_interrupt_window) == 0u &&
        offsetof(struct kvm_run, immediate_exit) == 1u &&
        offsetof(struct kvm_run, exit_reason) == 8u &&
        offsetof(struct kvm_run, mmio.phys_addr) == 32u &&
        offsetof(struct kvm_run, mmio.data) == 40u && offsetof(struct kvm_run, mmio.len) == 48u &&
        offsetof(struct kvm_run, mmio.is_write) == 52u &&
        offsetof(struct kvm_run, io.direction) == 32u && offsetof(struct kvm_run, io.size) == 33u &&
        offsetof(struct kvm_run, io.port) == 34u && offsetof(struct kvm_run, io.count) == 36u &&
        offsetof(struct kvm_run, io.data_offset) == 40u &&
        offsetof(struct kvm_run, internal.suberror) == 32u && sizeof(struct kvm_dirty_log) == 16u &&
        offsetof(struct kvm_dirty_log, dirty_bitmap) == 8u &&
        sizeof(struct kvm_enable_cap) == 104u && offsetof(struct kvm_enable_cap, args) == 8u &&
        sizeof(struct kvm_signal_mask) == 4u && sizeof(struct stat) == 144u &&
        offsetof(struct stat, st_dev) == 0u && offsetof(struct stat, st_ino) == 8u &&
        offsetof(struct stat, st_mode) == 24u && offsetof(struct stat, st_size) == 48u &&
        sizeof(struct kvm_vcpu_events) == 64u && sizeof(struct kvm_debugregs) == 128u &&
        sizeof(struct kvm_xcrs) == 392u && sizeof(struct kvm_mp_state) == 4u &&
        sizeof(struct kvm_xsave) == 4096u && sizeof(struct kvm_fpu) == 416u &&
        sizeof(cpu_set_t) == 128u && sizeof(sigset_t) >= 8u && sizeof(struct pollfd) == 8u &&
        sizeof(struct termios) == 60u && offsetof(struct termios, c_lflag) == 12u &&
        offsetof(struct termios, c_cc) == 17u && sizeof(posix_spawn_file_actions_t) == 80u &&
        sizeof(struct sigaction) == 152u && offsetof(struct sigaction, sa_handler) == 0u &&
        SYS_clone == 56 && F_SETFD == 2 && (O_WRONLY | O_CLOEXEC) == 524289 &&
        (CLONE_NEWUSER | CLONE_NEWNS | CLONE_NEWPID | SIGCHLD) == 805437457u &&
        CLOCK_MONOTONIC_RAW == 4 && sizeof(struct timespec) == 16u &&
        offsetof(struct timespec, tv_sec) == 0u && offsetof(struct timespec, tv_nsec) == 8u,
    "Linux KVM/POSIX UAPI layout must match kvm_boot_{sys,virtio,vmm,warm,warm_cpu,bench}.aln");
_Static_assert(
    KVM_GET_API_VERSION == 44544u && KVM_CREATE_VM == 44545u && KVM_CHECK_EXTENSION == 44547u &&
        KVM_GET_VCPU_MMAP_SIZE == 44548u && KVM_CREATE_VCPU == 44609u &&
        KVM_SET_TSS_ADDR == 44615u && KVM_RUN == 44672u && KVM_EXIT_IO == 2u &&
        KVM_EXIT_HLT == 5u && KVM_EXIT_MMIO == 6u && KVM_EXIT_SHUTDOWN == 8u &&
        KVM_EXIT_INTERNAL_ERROR == 17u && VBLK_MMIO_BASE == 4272947200u &&
        VBLK_MMIO_SIZE == 4096u && KVM_SET_SIGNAL_MASK == 1074048651u &&
        KVM_GET_REGS == 2156965505u && KVM_SET_REGS == 1083223682u &&
        KVM_GET_SREGS == 2167975555u && KVM_SET_SREGS == 1094233732u &&
        KVM_GET_SUPPORTED_CPUID == 3221794309u && KVM_SET_CPUID2 == 1074310800u &&
        KVM_GET_DIRTY_LOG == 1074835010u && KVM_ENABLE_CAP == 1080602275u &&
        KVM_GET_MSRS == 3221794440u && KVM_SET_MSRS == 1074310793u &&
        KVM_GET_MSR_INDEX_LIST == 3221532162u && KVM_GET_TSC_KHZ == 44707u &&
        KVM_GET_DEVICE_ATTR == 1075359458u && KVM_SET_DEVICE_ATTR == 1075359457u &&
        KVM_GET_VCPU_EVENTS == 2151722655u && KVM_SET_VCPU_EVENTS == 1077980832u &&
        KVM_GET_DEBUGREGS == 2155916961u && KVM_SET_DEBUGREGS == 1082175138u &&
        KVM_GET_XCRS == 2173218470u && KVM_SET_XCRS == 1099476647u &&
        KVM_GET_MP_STATE == 2147790488u && KVM_SET_MP_STATE == 1074048665u &&
        KVM_GET_XSAVE == 2415963812u && KVM_SET_XSAVE == 1342221989u &&
        KVM_GET_FPU == 2174791308u && KVM_SET_FPU == 1101049485u && KVM_CAP_SET_TSS_ADDR == 4 &&
        KVM_CAP_IMMEDIATE_EXIT == 136 && (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
        (O_RDONLY | O_CLOEXEC | O_NONBLOCK) == 526336 && SIGUSR1 == 10 && SIGALRM == 14 &&
        SIGINT == 2 && SIGTERM == 15 && MADV_DONTFORK == 10 && ICANON == 2 && ECHO == 8 &&
        VMIN == 6 && VTIME == 5 && POLLIN == 1 && POLLERR == 8 && POLLHUP == 16 && POLLNVAL == 32 &&
        EINTR == 4 && EAGAIN == 11 && E2BIG == 7 && ENOENT == 2 && ENODEV == 19 && EACCES == 13 &&
        EPERM == 1 && EISDIR == 21 && ENXIO == 6 && ENOTDIR == 20 && ENOTTY == 25 && EINVAL == 22 &&
        ENOSYS == 38 && EUSERS == 87 && S_IFMT == 61440 && S_IFCHR == 8192 && S_IFREG == 32768,
    "Linux x86-64 KVM/POSIX constants must match kvm_boot_{sys,virtio,warm_cpu}.aln");
#ifdef KVM_CAP_ENFORCE_PV_FEATURE_CPUID
_Static_assert(KVM_CAP_ENFORCE_PV_FEATURE_CPUID == 190, "KVM_CAP_ENFORCE_PV_FEATURE_CPUID ABI");
#endif

#include "kvm_boot_elf.h"
#include "kvm_boot_policy.h"

static int vm_register_slot(Vm *vm, unsigned slot, unsigned flags, uint64_t start, uint64_t end) {
  struct kvm_userspace_memory_region region = {
      .slot = slot,
      .flags = flags,
      .guest_phys_addr = start,
      .memory_size = end - start,
      .userspace_addr = (uint64_t)(uintptr_t)(vm->ram + start),
  };
  if (ioctl(vm->vm_fd, KVM_SET_USER_MEMORY_REGION, &region) == 0)
    return 0;
  fprintf(stderr, "kvm_boot: register RAM slot %u: %s\n", slot, strerror(errno));
  return -1;
}

int kb_vm_load_elf(const char *kern, ElfImage *image, int hybrid) {
  if (elf64_load_image(kern, GUEST_RAM_SIZE, image) != 0)
    return -1;
  if (hybrid &&
      (image->rw_segments != 1u || !boot_hybrid_span_valid(image->rw_start, image->rw_end))) {
    fprintf(stderr, "kvm_boot: hybrid reset requires one interior ELF writable PT_LOAD\n");
    elf64_image_destroy(image);
    return -1;
  }
  return 0;
}

int kb_vm_register_ram(Vm *vm, const ElfImage *image, int hybrid) {
  elf64_image_copy_to_ram(image, vm->ram);
  if (!hybrid)
    return vm_register_slot(vm, 0u, 0u, 0u, GUEST_RAM_SIZE);
  vm->rw_start = image->rw_start;
  vm->rw_end = image->rw_end;
  if (vm_register_slot(vm, 0u, 0u, vm->rw_start, vm->rw_end) != 0 ||
      vm_register_slot(vm, 1u, KVM_MEM_LOG_DIRTY_PAGES, 0u, vm->rw_start) != 0 ||
      vm_register_slot(vm, 2u, KVM_MEM_LOG_DIRTY_PAGES, vm->rw_end, GUEST_RAM_SIZE) != 0)
    return -1;
  return 0;
}

int kb_warm_faults_on(void) {
#ifdef ALIENOS_TEST_WARM_FAULTS
  return 1;
#else
  return 0;
#endif
}

uint64_t kb_check_io(Vm *vm) {
  uint16_t port = vm->run->io.port;
  if (!boot_io_allowed(port, vm->run->io.direction, vm->run->io.size, vm->run->io.count,
                       vm->com1.packed_tx, vm->com1.lcr & 0x80u)) {
    fprintf(stderr, "kvm_boot: unmodeled port I/O %#x (dir=%u size=%u count=%u)\n", (unsigned)port,
            vm->run->io.direction, vm->run->io.size, vm->run->io.count);
    return 0;
  }
  if (!boot_io_payload_valid(vm->run, vm->vcpu_mmap_size)) {
    fprintf(stderr, "kvm_boot: KVM_EXIT_IO data out of kvm_run bounds\n");
    return 0;
  }
  uint8_t *data = (uint8_t *)vm->run + vm->run->io.data_offset;
  return (uint64_t)(uintptr_t)data;
}
