/* kvm_unified: thin C-ABI KVM/VirtIO/CRB pthread & POSIX boundary shims for the AlienOS unified
 * kernel VMM. CLI parsing, POSIX file/lock/disk/floor/vTPM host I/O, atomic file writes, ELF64/PVH
 * validation, KVM VM/RAM/ CPUID/BSP/VmmMem setup, pthread lifecycle, 26-cmd CAPSTONE-VTPM-V1,
 * VirtIO-Net host wire peer, COM1 flush, exit telemetry, and event-loop polling live in Pure Alien
 * (kvm_unified_*.aln); VirtIO/CRB/GPU/Blk/Net/Input/
 * FloorPort/COM1/exit/worker/timer/state/formatting/atomic-write/coroutine FSMs live in
 * MIR-verified Typed Alien-S (kvm_unified_vmm{,2,3}_leaves.aln). */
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
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "unified.h"

typedef uint8_t u8;
typedef int64_t i64;

/* ---- Compile-time Linux x86-64 UAPI locks shared with kvm_unified_{host,kvm,main,vmm*_leaves}.aln
 * ---- */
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
                   CPU_SETSIZE == 1024 && EINTR == 4 && ENOENT == 2 && ENODEV == 19 &&
                   EACCES == 13 && EPERM == 1 && EISDIR == 21 && ENXIO == 6 && ENOTDIR == 20 &&
                   ENOTTY == 25 && EINVAL == 22 && E2BIG == 7 && ETIMEDOUT == 110,
               "Linux x86-64 POSIX UAPI mismatch with kvm_unified_*.aln");
_Static_assert(
    KVM_GET_API_VERSION == 44544ul && KVM_CREATE_VM == 44545ul && KVM_CHECK_EXTENSION == 44547ul &&
        KVM_CAP_IRQCHIP == 0 && KVM_GET_VCPU_MMAP_SIZE == 44548ul && KVM_SET_TSS_ADDR == 44615ul &&
        KVM_CREATE_IRQCHIP == 44640ul && KVM_CREATE_VCPU == 44609ul &&
        KVM_SET_USER_MEMORY_REGION == 1075883590ul && KVM_GET_SUPPORTED_CPUID == 3221794309ul &&
        KVM_SET_CPUID2 == 1074310800ul && KVM_GET_TSC_KHZ == 44707ul &&
        KVM_GET_SREGS == 2167975555ul && KVM_SET_SREGS == 1094233732ul &&
        KVM_GET_REGS == 2156965505ul && KVM_SET_REGS == 1083223682ul &&
        KVM_SET_SIGNAL_MASK == 1074048651ul && sizeof(struct kvm_signal_mask) == 4 &&
        SIGUSR1 == 10 && SIG_SETMASK == 2 && sizeof(struct kvm_userspace_memory_region) == 32 &&
        sizeof(struct kvm_regs) == 144 && offsetof(struct kvm_regs, rbx) == 8 &&
        offsetof(struct kvm_regs, rsp) == 48 && offsetof(struct kvm_regs, rip) == 128 &&
        offsetof(struct kvm_regs, rflags) == 136 && sizeof(struct kvm_sregs) == 312 &&
        offsetof(struct kvm_sregs, cr2) == 232 && offsetof(struct kvm_sregs, cr3) == 240 &&
        offsetof(struct kvm_sregs, cr4) == 248 && sizeof(struct kvm_run) == 2352 &&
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
        offsetof(struct kvm_sregs, cr0) == 224 && offsetof(struct kvm_sregs, efer) == 264,
    "Linux x86-64 KVM/CRB/BootInfo UAPI mismatch with kvm_unified_*.aln");

int ku_open(const char *p, int fl, unsigned mode) { return open(p, fl, mode); }
int ku_fstat(int fd, void *st) { return fstat(fd, (struct stat *)st); }
long ku_ioctl(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }

enum {
  VMM_CTRL_SZ = 3600,
  VMM_VTPM_OFF = 3648,
  VMM_NET_OFF = 11584,
  VMM_GPU_OFF = 15808,
  VMM_CUT_OFF = 272128,
  VMM_BLK0_OFF = 276224,
  VMM_BLK1_OFF = 1324992,
  VMM_PATH_OFF = 2374016,
  VGPU_PPM_SIZE = 15 + VGPU_W * VGPU_H * 3
};

extern i64 vmm3_step(u8 *, i64, u8 *, i64, u8 *, i64),
    vmm3_leaf_call(u8 *, i64, u8 *, i64, u8 *, i64);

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

static struct {
  VmAttach a;
  u8 *ram, *mem;
  pthread_t thread[MAX_CPUS], wth[3];
  pthread_barrier_t start;
} vm;
static pthread_mutex_t mtx[8] = {[7] = PTHREAD_MUTEX_INITIALIZER};
static pthread_cond_t blk_cond, drain_cond[4];
static atomic_uint atms[15];
static sigset_t kick_mask;
static const int vd_gsi[4] = {GSI_BLK, GSI_NET, GSI_GPU, GSI_INP};

static void on_kick(int sig) { (void)sig; }
uint32_t ku_sync_op(int op, int idx, uint32_t val) {
  if (op == 0)
    pthread_mutex_lock(&mtx[idx]);
  else if (op == 1)
    pthread_mutex_unlock(&mtx[idx]);
  else if (op == 2)
    return atomic_load_explicit(&atms[idx], memory_order_acquire);
  else if (op == 3)
    atomic_store_explicit(&atms[idx], val, memory_order_release);
  else if (op == 4)
    return atomic_exchange(&atms[idx], val);
  return 0;
}
void ku_vm_finish(int code, int why_id) {
  if (atomic_exchange(&atms[0], 1))
    return;
  ku_sync_op(3, 13, (uint32_t)code);
  uint64_t io[10] = {14, (uint64_t)(i64)why_id};
  (void)vmm3_leaf_call(vm.mem, VMM_CTRL_SZ, 0, 0, (u8 *)io, sizeof io);
  for (int i = 0; i < vm.a.ncpu; ++i) {
    if (vm.a.run[i])
      __atomic_store_n(&((struct kvm_run *)(uintptr_t)vm.a.run[i])->immediate_exit, 1,
                       __ATOMIC_RELEASE);
    if (vm.thread[i])
      pthread_kill(vm.thread[i], SIGUSR1);
  }
  ku_sync_op(3, 12, 1);
  if (vm.a.stop_evt_fd >= 0) {
    uint64_t one = 1;
    (void)!write(vm.a.stop_evt_fd, &one, sizeof one);
  }
}

static i64 vmm_exec(uint64_t kind, uint64_t a0) {
  u8 *m = vm.mem, *ppm = NULL, st[256] = {0}, vtpm_a[40] = {0};
  uint64_t io[24] = {kind, a0}, *c = io + 12, eio[7] = {0}, op16[2] = {0};
  u8 *run = (u8 *)(uintptr_t)vm.a.run[a0 < MAX_CPUS ? a0 : 0];
  u8 *scr = vm.a.com1_ptr ? (u8 *)(uintptr_t)vm.a.com1_ptr : m;
  static const size_t moff[15] = {
      0,           448,         608,  768, 928,  0, VMM_BLK0_OFF, VMM_BLK1_OFF,
      VMM_NET_OFF, VMM_GPU_OFF, 1088, 0,   2184, 0, 2216};
  static const i64 mlen[15] = {0,    160,    160, 160, 160, VMM_CTRL_SZ, 1048736, 1048736,
                               4224, 256320, 512, 96,  32,  40,          32};
  for (i64 act;;) {
    uint64_t sel = c[11] < 15u ? c[11] : 0u;
    u8 *mp = sel == 0 ? st : sel == 11 ? run : sel == 13 ? vtpm_a : (m + moff[sel]);
    if ((act = vmm3_step(st, sizeof st, (u8 *)io, sizeof io, mp, mlen[sel])) == 0)
      return (i64)io[0];
    if (act == 15)
      continue;
    if (act == 1)
      c[6] = ku_sync_op((int)c[0], (int)c[1], (uint32_t)c[2]);
    else if (act == 2) {
      pthread_cond_t *cv = c[0] ? &drain_cond[c[0] - 1] : &blk_cond;
      pthread_mutex_t *lk = &mtx[c[0] ? c[0] - 1 : 0];
      if (c[1] == 0)
        pthread_cond_signal(cv);
      else if (c[1] == 1)
        pthread_cond_broadcast(cv);
      else if (c[1] == 2)
        pthread_cond_wait(cv, lk);
      else
        c[6] =
            (uint64_t)pthread_cond_timedwait(cv, lk, &(struct timespec){(time_t)c[2], (long)c[3]});
    } else if (act == 3) {
      if (c[0] < 21u) {
        op16[0] = c[3];
        u8 *ep[10] = {(u8 *)io,         vm.ram, (u8 *)eio, run, m + 2136,
                      m + VMM_VTPM_OFF, 0,      0,         scr, (u8 *)op16};
        i64 el[10] = {96,
                      G_RAM_SIZE,
                      56,
                      (i64)vm.a.run_size,
                      48,
                      TPM_CRB_DATA_BUFFER_SIZE * 2,
                      0,
                      0,
                      vm.a.com1_ptr ? (i64)vm.a.com1_len : 0,
                      16};
        u8 *pa[3];
        i64 pl[3];
        for (int k = 0; k < 3; ++k) {
          uint64_t q = c[k];
          pa[k] = q < 15u ? (q == 0    ? st
                             : q == 11 ? run
                             : q == 13 ? vtpm_a
                                       : (m + moff[q]))
                          : ep[q - 15u];
          pl[k] = q < 15u ? mlen[q] : el[q - 15u];
        }
        c[6] = (uint64_t)vmm3_leaf_call(pa[0], pl[0], pa[1], pl[1], pa[2], pl[2]);
      } else if (c[0] == 21) {
        struct kvm_run *kr = (struct kvm_run *)run;
        uint64_t cio[6] = {c[2], c[3], c[4], c[5], 0, 0};
        c[6] = (uint64_t)vmm3_leaf_call(m + 1600, 536, run + kr->io.data_offset,
                                        (i64)((size_t)kr->io.size * kr->io.count), (u8 *)cio,
                                        sizeof cio);
        c[7] = cio[5];
      } else if (!c[1]) {
        if ((ppm = malloc(VGPU_PPM_SIZE)))
          (void)vmm3_leaf_call(m + VMM_GPU_OFF + 320, VGPU_W * VGPU_H * 4, ppm, VGPU_PPM_SIZE, 0,
                               0);
        c[6] = ppm != NULL;
      } else {
        free(ppm);
        ppm = NULL;
      }
    } else if (act == 4) {
      if (!c[0])
        c[6] = __atomic_load_n((const uint16_t *)(vm.ram + c[1] + 2), __ATOMIC_ACQUIRE);
      else
        __atomic_store_n((uint16_t *)(vm.ram + c[1] + 2), (uint16_t)c[2], __ATOMIC_RELEASE);
    } else if (act == 5) {
      struct kvm_irq_level lv = {.irq = (uint32_t)vd_gsi[c[0]], .level = 1};
      int bad = ioctl(vm.a.vm, KVM_IRQ_LINE, &lv) != 0;
      lv.level = 0;
      c[6] = bad || ioctl(vm.a.vm, KVM_IRQ_LINE, &lv) != 0;
    } else if (act == 6) {
      u8 *bp = c[0] <= 1 ? (m + (c[3] ? VMM_BLK1_OFF : VMM_BLK0_OFF) + 160)
                         : (m + VMM_CUT_OFF + (c[0] == 5 ? c[1] : 0));
      size_t sz = c[0] == 5 ? 512u : (size_t)c[2];
      off_t off = (off_t)(c[0] == 5 ? (c[2] + c[1]) : c[1]);
      if (c[0] == 2)
        c[6] = (uint64_t)(fdatasync(vm.a.disk_fd) != 0);
      else {
        ssize_t r = (c[0] == 0 || c[0] == 3) ? pread(vm.a.disk_fd, bp, sz, off)
                                             : pwrite(vm.a.disk_fd, bp, sz, off);
        c[6] =
            c[0] == 3 ? (uint64_t)(r == (ssize_t)sz ? (i64)sz : -1) : (uint64_t)(r != (ssize_t)sz);
      }
    } else if (act == 7) {
      u8 buf[2048];
      if (c[0] == 0)
        (void)send(vm.a.net_fd, m + VMM_NET_OFF + 2176 + VIRTIO_NET_HDR_SIZE,
                   (size_t)c[1] - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT);
      else if (c[0] == 1)
        while (vm.a.net_fd >= 0 && recv(vm.a.net_fd, buf, sizeof buf, MSG_DONTWAIT) > 0) {
        }
      else if (c[0] == 2)
        c[6] = (uint64_t)poll(&(struct pollfd){vm.a.net_fd, POLLIN, 0}, 1, 20);
      else {
        uint64_t rl[2] = {(uint64_t)recv(vm.a.net_fd, buf, sizeof buf, MSG_DONTWAIT), 0};
        c[6] =
            (uint64_t)vmm3_leaf_call(m + VMM_NET_OFF, 4224, buf, sizeof buf, (u8 *)rl, sizeof rl);
      }
    } else if (act == 8) {
      if (c[0] <= 6) {
        const char *dst = (const char *)(m + VMM_PATH_OFF + (size_t)c[1] * 2048u),
                   *tmp = dst + 1024;
        int fd = (i64)c[2] == -2 ? vm.a.floor_dir_fd : (int)c[2];
        c[6] = c[0] == 1 ? (uint64_t)unlink(tmp)
               : c[0] == 2
                   ? (uint64_t)open(
                         tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600)
               : c[0] == 3 ? (uint64_t)write(fd, (c[1] ? ppm : m + 2184) + c[3], (size_t)c[4])
               : c[0] == 4 ? (uint64_t)fsync(fd)
               : c[0] == 5 ? (uint64_t)close(fd)
                           : (uint64_t)rename(tmp, dst);
        c[7] = (uint64_t)errno;
      } else if (c[0] == 10 && vm.a.vtpm_evt_fd >= 0) {
        uint64_t one = 1;
        (void)!write(vm.a.vtpm_evt_fd, &one, 8);
      } else if (c[0] == 11)
        c[6] = (vm.a.com1_inter && poll(&(struct pollfd){STDIN_FILENO, POLLIN, 0}, 1, 0) > 0)
                   ? (uint64_t)read(STDIN_FILENO, m + 3344, 256)
                   : 0;
      else if (c[0] == 12) {
        flockfile(stdout);
        if (c[1])
          fwrite(m + 1624, 1, (size_t)c[1], stdout);
        fflush(stdout);
        funlockfile(stdout);
      }
    } else if (act == 9) {
      if (c[0] == 0 || c[0] == 4) {
        struct timespec ts;
        clock_gettime(c[0] ? CLOCK_REALTIME : CLOCK_MONOTONIC, &ts);
        c[6] =
            c[0] ? (uint64_t)ts.tv_sec : (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
        c[7] = (uint64_t)ts.tv_nsec;
      } else if (c[0] == 1)
        usleep((useconds_t)c[1]);
      else if (c[0] == 2)
        nanosleep(&(struct timespec){0, (long)c[1]}, NULL);
      else {
        if ((i64)c[1] >= 0)
          ku_sync_op(3, 14, (uint32_t)(c[1] + 1));
        ku_vm_finish((int)c[3], (int)c[2]);
      }
    }
  }
}

static void *worker_main(void *arg) {
  (void)vmm_exec((uint64_t)(uintptr_t)arg, 0);
  return NULL;
}
static void *vcpu_main(void *arg) {
  int i = (int)(intptr_t)arg, pin = *(const int32_t *)(vm.mem + 72 + (size_t)i * 4u);
  if (pin >= 0) {
    cpu_set_t s;
    CPU_ZERO(&s);
    CPU_SET(pin, &s);
    if (pthread_setaffinity_np(pthread_self(), sizeof s, &s) != 0) {
      fprintf(stderr, "kvm_unified: cannot pin to CPU %d\n", pin);
      exit(1);
    }
  }
  if (vm.a.sigmask_fallback)
    pthread_sigmask(SIG_UNBLOCK, &kick_mask, NULL);
  pthread_barrier_wait(&vm.start);
  while (!atomic_load(&atms[0])) {
    if (ioctl(vm.a.vcpu[i], KVM_RUN, 0) < 0) {
      if (errno == EINTR || errno == EAGAIN) {
        if (errno == EINTR && !atomic_load(&atms[0]))
          (void)sigtimedwait(&kick_mask, NULL, &(struct timespec){0, 0});
        continue;
      }
      fprintf(stderr, "kvm_unified: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
      ku_vm_finish(1, 10);
      break;
    }
    (void)vmm_exec(6, (uint64_t)i);
  }
  return NULL;
}

int ku_vm_bind(const void *att_buf, void *mem_buf) {
  setvbuf(stdout, NULL, _IOLBF, 0);
  sigaction(SIGUSR1, &(struct sigaction){.sa_handler = on_kick}, NULL);
  sigemptyset(&kick_mask);
  sigaddset(&kick_mask, SIGUSR1);
  pthread_sigmask(SIG_BLOCK, &kick_mask, NULL);
  memcpy(&vm.a, att_buf, sizeof vm.a);
  if (vm.a.ncpu < 1 || vm.a.ncpu > MAX_CPUS || !mem_buf)
    return 1;
  vm.ram = (u8 *)(uintptr_t)vm.a.ram;
  vm.mem = (u8 *)mem_buf;
  return 0;
}
void *ku_sync_ptr(int kind, int idx) {
  return kind == 0   ? (void *)&mtx[idx]
         : kind == 1 ? (void *)&drain_cond[idx]
         : kind == 2 ? (void *)&blk_cond
         : kind == 3 ? (void *)&vm.start
         : kind == 4 ? (void *)&vm.thread[idx]
         : kind == 5 ? (void *)&vm.wth[idx]
                     : (idx ? (void *)vcpu_main : (void *)worker_main);
}
