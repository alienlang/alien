/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Razor-thin non-variadic ioctl/openat, SIGALRM,
 * pthread spawn, and C main() shim plus compile-time Linux KVM/POSIX/SnapState ABI locks for Pure-Alien VMM. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <linux/kvm.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#include "desktop_hw_abi.h"

/* Shared main-thread <-> SNAP-pthread layout (atomic u64 slots accessed via Typed Alien-S atomics). */
typedef struct {
    _Atomic uint64_t active_sak_gen;      /* offset 0 */
    _Atomic uint64_t snap_post_load_hits; /* offset 8 */
    _Atomic uint64_t snap_stop;           /* offset 16 */
    uint64_t snap_seq;                    /* offset 24 */
    uint8_t *snap_rgb;                    /* offset 32 */
    int32_t snap_dir_fd;                  /* offset 40 */
    int32_t snap_thread_started;          /* offset 44 */
    int32_t snap_busy;                    /* offset 48 */
    int32_t snap_done;                    /* offset 52 */
    int32_t snap_result;                  /* offset 56 */
    uint32_t snap_job_sak_gen;            /* offset 60 */
    int32_t snap_stall_pre_linkat_ms;     /* offset 64 */
    int32_t snap_stall_post_load_ms;      /* offset 68 */
    char snap_name[72];                   /* offset 72 */
    pthread_t snap_thread;                /* offset 144 */
    pthread_mutex_t snap_mu;              /* offset 152 */
    pthread_cond_t snap_cv;               /* offset 192 */
} SnapState;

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

_Static_assert(sizeof(struct timespec) == 16u && offsetof(struct timespec, tv_sec) == 0u &&
               offsetof(struct timespec, tv_nsec) == 8u && CLOCK_REALTIME == 0 && CLOCK_MONOTONIC == 1 &&
               sizeof(struct pollfd) == 8u && offsetof(struct pollfd, fd) == 0u &&
               offsetof(struct pollfd, events) == 4u && offsetof(struct pollfd, revents) == 6u &&
               sizeof(struct sockaddr_un) == 110u && offsetof(struct sockaddr_un, sun_family) == 0u &&
               offsetof(struct sockaddr_un, sun_path) == 2u && AF_UNIX == 1 && SOCK_STREAM == 1 &&
               SOCK_NONBLOCK == 2048 && SOCK_CLOEXEC == 524288 &&
               sizeof(struct ucred) == 12u && offsetof(struct ucred, uid) == 4u &&
               SOL_SOCKET == 1 && SO_PEERCRED == 17 && POLLIN == 1 && POLLOUT == 4 &&
               POLLERR == 8 && POLLHUP == 16 && POLLNVAL == 32 &&
               ENOENT == 2 && EINTR == 4 && EAGAIN == 11 && EWOULDBLOCK == 11 &&
               EEXIST == 17 && EINVAL == 22 && ETIMEDOUT == 110 && AT_FDCWD == -100 &&
               (O_RDONLY | O_NOFOLLOW | O_CLOEXEC) == 655360 &&
               (O_RDWR | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK) == 657410 &&
               (O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) == 720896 &&
               (O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC) == 655553 &&
               (O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC) == 655937 &&
               (O_RDWR | O_CLOEXEC) == 524290 && sizeof(struct stat) == 144u &&
               offsetof(struct stat, st_mode) == 24u && offsetof(struct stat, st_uid) == 28u &&
               offsetof(struct stat, st_size) == 48u && S_IFMT == 61440u && S_IFREG == 32768u &&
               S_IFDIR == 16384u && MSG_NOSIGNAL == 16384 && SIGALRM == 14 &&
               sizeof(SnapState) == 240u && offsetof(SnapState, active_sak_gen) == 0u &&
               offsetof(SnapState, snap_post_load_hits) == 8u && offsetof(SnapState, snap_stop) == 16u &&
               offsetof(SnapState, snap_seq) == 24u && offsetof(SnapState, snap_rgb) == 32u &&
               offsetof(SnapState, snap_dir_fd) == 40u && offsetof(SnapState, snap_thread_started) == 44u &&
               offsetof(SnapState, snap_busy) == 48u && offsetof(SnapState, snap_done) == 52u &&
               offsetof(SnapState, snap_result) == 56u && offsetof(SnapState, snap_job_sak_gen) == 60u &&
               offsetof(SnapState, snap_stall_pre_linkat_ms) == 64u &&
               offsetof(SnapState, snap_stall_post_load_ms) == 68u &&
               offsetof(SnapState, snap_name) == 72u && offsetof(SnapState, snap_thread) == 144u &&
               offsetof(SnapState, snap_mu) == 152u && offsetof(SnapState, snap_cv) == 192u &&
               sizeof(pthread_mutex_t) == 40u && sizeof(pthread_cond_t) == 48u && sizeof(pthread_t) == 8u,
               "Linux POSIX/stat/socket/SnapState ABI must match desktop_hw_vmm_{posix,snap,atomics}.aln");

extern void alien_lib_init(void);
extern int dhw_aln_vmm_main(int argc, char **argv);
extern void *dhw_aln_snap_writer(void *arg);

static void dhw_sigalrm_noop(int sig) { (void)sig; }

int dhw_ioctl_u64(int fd, uint64_t req, uint64_t arg) { return ioctl(fd, (unsigned long)req, arg); }
int dhw_openat4(int dirfd, const char *path, int flags, uint32_t mode) { return openat(dirfd, path, flags, (mode_t)mode); }
int dhw_snap_spawn_thread(SnapState *ss) { return pthread_create(&ss->snap_thread, NULL, dhw_aln_snap_writer, ss) == 0 ? 0 : -1; }

int dhw_install_sigalrm_noop(const void *alrm_set) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_handler = dhw_sigalrm_noop;
    if (sigemptyset(&sa.sa_mask) != 0 || sigaction(SIGALRM, &sa, NULL) != 0 ||
        pthread_sigmask(SIG_BLOCK, (const sigset_t *)alrm_set, NULL) != 0) return -1;
    return 0;
}

int main(int argc, char **argv) {
    alien_lib_init();
    return dhw_aln_vmm_main(argc, argv);
}
