/* kvm_unified: minimal C-ABI KVM/VirtIO/CRB pthread, signal, atomic, and POSIX variadic boundary
 * shims for the AlienOS unified kernel VMM. CLI parsing, POSIX host I/O, ELF64/PVH validation, KVM
 * VM/RAM/CPUID/BSP/VmmMem setup, pthread lifecycle, vCPU KVM_RUN loop, worker/vmm_exec effect
 * dispatch, VM finish, 26-cmd CAPSTONE-VTPM-V1, VirtIO-Net host wire peer, COM1 flush, telemetry,
 * and event-loop polling live in Pure Alien --lib (kvm_unified_*.aln); VirtIO/CRB/GPU/Blk/Net/
 * Input/FloorPort/COM1/exit/worker/timer/state/formatting/coroutine FSMs live in MIR-verified Typed
 * Alien-S (kvm_unified_vmm{,2,3,4}_leaves.aln). */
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

/* ---- Compile-time Linux x86-64 UAPI locks shared with kvm_unified_{host,kvm,main,vmm*}.aln ----
 */
_Static_assert((O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526592 &&
                   (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
                   (O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655682 &&
                   (O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655809 &&
                   (O_RDONLY | O_DIRECTORY | O_CLOEXEC) == 589824 && O_NOFOLLOW == 131072 &&
                   (LOCK_EX | LOCK_NB) == 6 && (EFD_NONBLOCK | EFD_CLOEXEC) == 526336 &&
                   POLLIN == 1 && AF_UNIX == 1 && (SOCK_DGRAM | SOCK_CLOEXEC) == 524290 &&
                   MSG_DONTWAIT == 64 && (PROT_READ | PROT_WRITE) == 3 &&
                   (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 && MAP_SHARED == 1 &&
                   MADV_HUGEPAGE == 14 && S_IFMT == 61440 && S_IFREG == 32768 && S_IFCHR == 8192 &&
                   sizeof(struct stat) == 144 && offsetof(struct stat, st_mode) == 24 &&
                   offsetof(struct stat, st_size) == 48 && sizeof(struct pollfd) == 8 &&
                   sizeof(struct timespec) == 16 && offsetof(struct timespec, tv_nsec) == 8 &&
                   CLOCK_REALTIME == 0 && CLOCK_MONOTONIC == 1 && CPU_SETSIZE == 1024 &&
                   sizeof(cpu_set_t) == 128 && sizeof(sigset_t) == 128 && SIG_BLOCK == 0 &&
                   SIG_UNBLOCK == 1 && SIG_SETMASK == 2 && SIGUSR1 == 10 && EINTR == 4 &&
                   EAGAIN == 11 && ENOENT == 2 && ENODEV == 19 && EACCES == 13 && EPERM == 1 &&
                   EISDIR == 21 && ENXIO == 6 && ENOTDIR == 20 && ENOTTY == 25 && EINVAL == 22 &&
                   E2BIG == 7 && ETIMEDOUT == 110,
               "Linux x86-64 POSIX UAPI mismatch with kvm_unified_*.aln");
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

extern int alien_lib_init(void);
extern int alien_lib_thread_detach(void);
extern void alien_lib_shutdown(void);
extern int ku_aln_main(int argc, char **argv);
extern int64_t ku_aln_thr_entry(int64_t tag);

static VmAttach g_att;
static void *g_mem;
static pthread_t g_vth[MAX_CPUS], g_wth[3];
static pthread_barrier_t g_start;
static pthread_mutex_t g_mtx[8] = {[7] = PTHREAD_MUTEX_INITIALIZER};
static pthread_cond_t g_blk_cond, g_drain_cond[4];
static atomic_uint g_atms[15];
static sigset_t g_kick_mask;

static void on_kick(int sig) { (void)sig; }
static void *ku_thr_entry(void *arg) {
  (void)ku_aln_thr_entry((int64_t)(intptr_t)arg);
  if (alien_lib_thread_detach() != 0)
    (void)!write(2, "kvm_unified: alien_lib_thread_detach failed\n", 44);
  return NULL;
}
int ku_open(const char *p, int fl, unsigned mode) { return open(p, fl, mode); }
int ku_fstat(int fd, void *st) { return fstat(fd, (struct stat *)st); }
long ku_ioctl(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }
void ku_init_sig(void) { sigaction(SIGUSR1, &(struct sigaction){.sa_handler = on_kick}, NULL); }
void ku_set_imex(void *run) {
  __atomic_store_n(&((struct kvm_run *)run)->immediate_exit, 1, __ATOMIC_RELEASE);
}
uint32_t ku_u16_atomic(void *p, int store, uint32_t v) {
  if (!store)
    return __atomic_load_n((const uint16_t *)p, __ATOMIC_ACQUIRE);
  __atomic_store_n((uint16_t *)p, (uint16_t)v, __ATOMIC_RELEASE);
  return 0;
}
uint32_t ku_sync_op(int op, int idx, uint32_t val) {
  if (op == 0)
    pthread_mutex_lock(&g_mtx[idx]);
  else if (op == 1)
    pthread_mutex_unlock(&g_mtx[idx]);
  else if (op == 2)
    return atomic_load_explicit(&g_atms[idx], memory_order_acquire);
  else if (op == 3)
    atomic_store_explicit(&g_atms[idx], val, memory_order_release);
  else if (op == 4)
    return atomic_exchange(&g_atms[idx], val);
  return 0;
}
void *ku_sync_ptr(int kind, int idx) {
  return kind == 0   ? (void *)&g_mtx[idx]
         : kind == 1 ? (void *)&g_drain_cond[idx]
         : kind == 2 ? (void *)&g_blk_cond
         : kind == 3 ? (void *)&g_start
         : kind == 4 ? (void *)&g_vth[idx]
         : kind == 5 ? (void *)&g_wth[idx]
         : kind == 6 ? (void *)ku_thr_entry
         : kind == 7 ? (void *)&g_att
         : kind == 8 ? (void *)&g_mem
                     : (void *)&g_kick_mask;
}
int main(int argc, char **argv) {
  if (alien_lib_init() != 0)
    return 1;
  int rc = ku_aln_main(argc, argv);
  alien_lib_shutdown();
  return rc;
}
