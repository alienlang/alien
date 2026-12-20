/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Razor-thin non-variadic ioctl & SIGALRM handler
 * shim plus compile-time Linux KVM UAPI ABI locks for desktop_hw_vmm_kvm.aln. */
#include "desktop_hw_vmm_internal.h"

#include <linux/kvm.h>
#include <signal.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/time.h>

_Static_assert(DHW_BOOTINFO_GPA == 0x8000u && DHW_BOOTINFO_MAGIC == 0x414F4857u &&
               sizeof(DhwBootInfo) == 24u && DHW_PML4_GPA == 0x10000u &&
               DHW_PDPT_GPA == 0x11000u && DHW_PD_GPA == 0x12000u &&
               DHW_STACK_TOP_GPA == 0x80000u && DHW_RAM_SIZE == 33554432u &&
               DHW_COM1_PORT == 1016u && DHW_SHUTDOWN_PORT == 1540u && DHW_SHUTDOWN_VAL == 8192u &&
               KVM_API_VERSION == 12 && KVM_GET_API_VERSION == 44544ul && KVM_CREATE_VM == 44545ul &&
               KVM_CHECK_EXTENSION == 44547ul && KVM_CAP_IMMEDIATE_EXIT == 136 &&
               KVM_GET_VCPU_MMAP_SIZE == 44548ul && KVM_GET_SUPPORTED_CPUID == 3221794309ul &&
               KVM_CREATE_VCPU == 44609ul && KVM_SET_USER_MEMORY_REGION == 1075883590ul &&
               KVM_CREATE_IRQCHIP == 44640ul && KVM_RUN == 44672ul &&
               KVM_SET_REGS == 1083223682ul && KVM_GET_SREGS == 2167975555ul &&
               KVM_SET_SREGS == 1094233732ul && KVM_SET_SIGNAL_MASK == 1074048651ul &&
               KVM_SET_CPUID2 == 1074310800ul &&
               sizeof(struct kvm_userspace_memory_region) == 32u &&
               sizeof(struct kvm_cpuid2) == 8u && sizeof(struct kvm_cpuid_entry2) == 40u &&
               offsetof(struct kvm_cpuid_entry2, index) == 4u &&
               offsetof(struct kvm_cpuid_entry2, ebx) == 16u && offsetof(struct kvm_cpuid_entry2, ecx) == 20u &&
               sizeof(struct kvm_segment) == 24u && sizeof(struct kvm_sregs) == 312u &&
               offsetof(struct kvm_sregs, cs) == 0u && offsetof(struct kvm_sregs, ds) == 24u &&
               offsetof(struct kvm_sregs, ss) == 120u && offsetof(struct kvm_sregs, cr0) == 224u &&
               offsetof(struct kvm_sregs, cr3) == 240u && offsetof(struct kvm_sregs, cr4) == 248u &&
               offsetof(struct kvm_sregs, efer) == 264u &&
               sizeof(struct kvm_regs) == 144u && offsetof(struct kvm_regs, rsp) == 48u &&
               offsetof(struct kvm_regs, rip) == 128u && offsetof(struct kvm_regs, rflags) == 136u &&
               sizeof(struct kvm_run) == 2352u && offsetof(struct kvm_run, immediate_exit) == 1u &&
               offsetof(struct kvm_run, exit_reason) == 8u && offsetof(struct kvm_run, io.direction) == 32u &&
               offsetof(struct kvm_run, io.port) == 34u && offsetof(struct kvm_run, io.count) == 36u &&
               offsetof(struct kvm_run, io.data_offset) == 40u && offsetof(struct kvm_run, mmio.phys_addr) == 32u &&
               offsetof(struct kvm_run, mmio.data) == 40u && offsetof(struct kvm_run, mmio.len) == 48u &&
               offsetof(struct kvm_run, mmio.is_write) == 52u &&
               offsetof(struct kvm_signal_mask, sigset) == 4u &&
               KVM_EXIT_IO == 2 && KVM_EXIT_MMIO == 6 && KVM_EXIT_INTR == 10 &&
               KVM_EXIT_IO_IN == 0 && KVM_EXIT_IO_OUT == 1 &&
               sizeof(struct itimerval) == 32u && ITIMER_REAL == 0 && sizeof(sigset_t) == 128u &&
               SIG_BLOCK == 0 && SIG_SETMASK == 2 && SIGPIPE == 13 &&
               (PROT_READ | PROT_WRITE) == 3 && (MAP_PRIVATE | MAP_ANONYMOUS) == 34 && MAP_SHARED == 1,
               "Linux KVM UAPI layout and ioctl constants must match desktop_hw_vmm_kvm.aln");

static void dhw_sigalrm_noop(int sig) { (void)sig; }

int dhw_ioctl_u64(int fd, uint64_t req, uint64_t arg) {
    return ioctl(fd, (unsigned long)req, arg);
}

int dhw_install_sigalrm_noop(const void *alrm_set) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = dhw_sigalrm_noop;
    if (sigemptyset(&sa.sa_mask) != 0 || sigaction(SIGALRM, &sa, NULL) != 0 ||
        pthread_sigmask(SIG_BLOCK, (const sigset_t *)alrm_set, NULL) != 0) return -1;
    return 0;
}
