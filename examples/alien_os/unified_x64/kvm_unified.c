/* kvm_unified: compile-time Linux x86-64 POSIX/KVM/pthread UAPI ABI locks and glibc-portable
 * fstat wrapper for the AlienOS unified kernel VMM. All CLI parsing, POSIX host I/O, ELF64/PVH
 * validation, KVM VM/RAM/CPUID/BSP/VmmMem setup, pthread lifecycle, vCPU KVM_RUN loop, worker /
 * vmm_exec effect dispatch, 26-cmd CAPSTONE-VTPM-V1, VirtIO-Net peer, COM1/telemetry, and host
 * sync/atomic/signal/entry shims live in Pure Alien (kvm_unified_*.aln + x64_kvm_emit.aln) and
 * MIR-verified Typed Alien-S (kvm_unified_vmm{,2,3,4}_leaves.aln). */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/eventfd.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>

#include "unified.h"

/* ---- Compile-time Linux x86-64 UAPI locks shared with kvm_unified_*.aln & x64_kvm_emit.aln --- */
_Static_assert(
    (O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526592 &&
        (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
        (O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655682 &&
        (O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655809 &&
        (O_RDONLY | O_DIRECTORY | O_CLOEXEC) == 589824 && O_NOFOLLOW == 131072 &&
        (LOCK_EX | LOCK_NB) == 6 && (EFD_NONBLOCK | EFD_CLOEXEC) == 526336 && POLLIN == 1 &&
        AF_UNIX == 1 && (SOCK_DGRAM | SOCK_CLOEXEC) == 524290 && MSG_DONTWAIT == 64 &&
        (PROT_READ | PROT_WRITE) == 3 && (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 &&
        MAP_SHARED == 1 && MADV_HUGEPAGE == 14 && S_IFMT == 61440 && S_IFREG == 32768 &&
        S_IFCHR == 8192 && sizeof(struct stat) == 144 && offsetof(struct stat, st_mode) == 24 &&
        offsetof(struct stat, st_size) == 48 && sizeof(struct pollfd) == 8 &&
        sizeof(struct timespec) == 16 && offsetof(struct timespec, tv_nsec) == 8 &&
        CLOCK_REALTIME == 0 && CLOCK_MONOTONIC == 1 && CPU_SETSIZE == 1024 &&
        sizeof(cpu_set_t) == 128 && sizeof(sigset_t) == 128 && sizeof(struct sigaction) == 152 &&
        offsetof(struct sigaction, sa_handler) == 0 && sizeof(pthread_t) == 8 &&
        sizeof(pthread_barrier_t) == 32 && sizeof(pthread_mutex_t) == 40 &&
        sizeof(pthread_cond_t) == 48 && sizeof(atomic_uint) == 4 && SIG_BLOCK == 0 &&
        SIG_UNBLOCK == 1 && SIG_SETMASK == 2 && SIGUSR1 == 10 && EINTR == 4 && EAGAIN == 11 &&
        ENOENT == 2 && ENODEV == 19 && EACCES == 13 && EPERM == 1 && EISDIR == 21 && ENXIO == 6 &&
        ENOTDIR == 20 && ENOTTY == 25 && EINVAL == 22 && E2BIG == 7 && ETIMEDOUT == 110,
    "Linux x86-64 POSIX/pthread UAPI mismatch with kvm_unified_*.aln & x64_kvm_emit.aln");
_Static_assert(
    KVM_GET_API_VERSION == 44544ul && KVM_CREATE_VM == 44545ul && KVM_CHECK_EXTENSION == 44547ul &&
        KVM_CAP_IRQCHIP == 0 && KVM_GET_VCPU_MMAP_SIZE == 44548ul && KVM_SET_TSS_ADDR == 44615ul &&
        KVM_CREATE_IRQCHIP == 44640ul && KVM_CREATE_VCPU == 44609ul && KVM_RUN == 44672ul &&
        KVM_IRQ_LINE == 1074310753ul && sizeof(struct kvm_irq_level) == 8 &&
        offsetof(struct kvm_irq_level, level) == 4 && KVM_SET_USER_MEMORY_REGION == 1075883590ul &&
        KVM_GET_SUPPORTED_CPUID == 3221794309ul && KVM_SET_CPUID2 == 1074310800ul &&
        KVM_GET_TSC_KHZ == 44707ul && KVM_GET_SREGS == 2167975555ul &&
        KVM_SET_SREGS == 1094233732ul && KVM_GET_REGS == 2156965505ul &&
        KVM_SET_REGS == 1083223682ul && KVM_SET_SIGNAL_MASK == 1074048651ul &&
        sizeof(struct kvm_signal_mask) == 4 && sizeof(struct kvm_userspace_memory_region) == 32 &&
        sizeof(struct kvm_regs) == 144 && offsetof(struct kvm_regs, rbx) == 8 &&
        offsetof(struct kvm_regs, rsp) == 48 && offsetof(struct kvm_regs, rip) == 128 &&
        offsetof(struct kvm_regs, rflags) == 136 && sizeof(struct kvm_sregs) == 312 &&
        offsetof(struct kvm_sregs, cr2) == 232 && offsetof(struct kvm_sregs, cr3) == 240 &&
        offsetof(struct kvm_sregs, cr4) == 248 && sizeof(struct kvm_run) == 2352 &&
        offsetof(struct kvm_run, immediate_exit) == 1 &&
        offsetof(struct kvm_run, exit_reason) == 8 &&
        offsetof(struct kvm_run, io.direction) == 32 && offsetof(struct kvm_run, io.size) == 33 &&
        offsetof(struct kvm_run, io.port) == 34 && offsetof(struct kvm_run, io.count) == 36 &&
        offsetof(struct kvm_run, io.data_offset) == 40 &&
        offsetof(struct kvm_run, mmio.phys_addr) == 32 &&
        offsetof(struct kvm_run, mmio.data) == 40 && offsetof(struct kvm_run, mmio.len) == 48 &&
        offsetof(struct kvm_run, mmio.is_write) == 52 && KVM_EXIT_IO == 2 && KVM_EXIT_MMIO == 6 &&
        KVM_EXIT_SHUTDOWN == 8 && KVM_EXIT_INTR == 10 && KVM_EXIT_IO_OUT == 1 &&
        sizeof(struct kvm_cpuid2) == 8 && sizeof(struct kvm_cpuid_entry2) == 40 &&
        TPM_CRB_DATA_BUFFER_SIZE == 3968u && G_BOOT_INFO_FLAG_CAPSTONE == 1u &&
        G_BOOT_INFO_FLAG_FLOOR == 2u && G_BOOT_INFO_FLAG_TPM == 4u &&
        sizeof(struct boot_info_cap) == 88 && offsetof(struct boot_info_cap, kernel_sha256) == 24 &&
        offsetof(struct boot_info_cap, floor_init_svn) == 64 && sizeof(struct kvm_segment) == 24 &&
        offsetof(struct kvm_segment, selector) == 12 && offsetof(struct kvm_sregs, tr) == 144 &&
        offsetof(struct kvm_sregs, cr0) == 224 && offsetof(struct kvm_sregs, efer) == 264 &&
        GSI_BLK == 16 && GSI_NET == 17 && GSI_GPU == 18 && GSI_INP == 19 && VGPU_W == 320 &&
        VGPU_H == 200,
    "Linux x86-64 KVM/CRB/BootInfo UAPI mismatch with kvm_unified_*.aln");

typedef struct {
  int32_t kvm, vm, ncpu, stop_evt_fd, net_fd, disk_fd;
  uint64_t run_size, ram, tsc_khz;
  int32_t vcpu[MAX_CPUS];
  uint64_t run[MAX_CPUS];
  uint64_t disk_sectors, com1_ptr, com1_len, opt_ptr;
  int32_t com1_inter, floor_dir_fd;
  uint32_t floor_svn, vtpm_present;
  int32_t vtpm_evt_fd, vtpm_inj_to, vtpm_inj_stall, sigmask_fallback;
} VmAttach;
_Static_assert(sizeof(VmAttach) == 160 && offsetof(VmAttach, disk_fd) == 20 &&
                   offsetof(VmAttach, run_size) == 24 && offsetof(VmAttach, vcpu) == 48 &&
                   offsetof(VmAttach, run) == 64 && offsetof(VmAttach, disk_sectors) == 96 &&
                   offsetof(VmAttach, com1_ptr) == 104 && offsetof(VmAttach, opt_ptr) == 120 &&
                   offsetof(VmAttach, com1_inter) == 128 && offsetof(VmAttach, floor_svn) == 136 &&
                   offsetof(VmAttach, vtpm_evt_fd) == 144,
               "VmAttach ABI mismatch with kvm_unified_*.aln");

int ku_fstat(int fd, void *st) { return fstat(fd, (struct stat *)st); }
