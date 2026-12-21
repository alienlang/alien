/* kvm_unified: thin C-ABI KVM/VirtIO/CRB pthread & POSIX boundary shims for the AlienOS unified kernel VMM.
 * CLI parsing, POSIX file/lock/disk/floor/vTPM host I/O, atomic file writes, ELF64/PVH validation, KVM VM/RAM/
 * CPUID/BSP/VmmMem setup, 26-cmd CAPSTONE-VTPM-V1, VirtIO-Net host wire peer, COM1 flush, exit telemetry, and
 * event-loop polling live in Pure Alien (kvm_unified_*.aln); VirtIO/CRB/GPU/Blk/Net/Input/FloorPort/COM1/exit/
 * worker/timer/state/formatting/atomic-write FSMs live in MIR-verified Typed Alien-S (kvm_unified_vmm{,2}_leaves.aln). */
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

/* ---- Compile-time Linux x86-64 UAPI locks shared with kvm_unified_{host,kvm,main,vmm_leaves,vmm2_leaves}.aln ---- */
_Static_assert((O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526592 &&
               (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
               (O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655682 &&
               (O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655809 &&
               (O_RDONLY | O_DIRECTORY | O_CLOEXEC) == 589824 && O_NOFOLLOW == 131072 &&
               (LOCK_EX | LOCK_NB) == 6 && (EFD_NONBLOCK | EFD_CLOEXEC) == 526336 && POLLIN == 1 &&
               AF_UNIX == 1 && (SOCK_DGRAM | SOCK_CLOEXEC) == 524290 && MSG_DONTWAIT == 64 &&
               (PROT_READ | PROT_WRITE) == 3 && (MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE) == 16418 &&
               MAP_SHARED == 1 && MADV_HUGEPAGE == 14 && S_IFMT == 61440 && S_IFREG == 32768 && S_IFCHR == 8192 &&
               sizeof(struct stat) == 144 && offsetof(struct stat, st_mode) == 24 &&
               offsetof(struct stat, st_size) == 48 && sizeof(struct pollfd) == 8 && CPU_SETSIZE == 1024 &&
               EINTR == 4 && ENOENT == 2 && ENODEV == 19 && EACCES == 13 && EPERM == 1 && EISDIR == 21 &&
               ENXIO == 6 && ENOTDIR == 20 && ENOTTY == 25 && EINVAL == 22 && E2BIG == 7 && ETIMEDOUT == 110,
               "Linux x86-64 POSIX UAPI mismatch with kvm_unified_*.aln");
_Static_assert(KVM_GET_API_VERSION == 44544ul && KVM_CREATE_VM == 44545ul && KVM_CHECK_EXTENSION == 44547ul &&
               KVM_CAP_IRQCHIP == 0 && KVM_GET_VCPU_MMAP_SIZE == 44548ul && KVM_SET_TSS_ADDR == 44615ul &&
               KVM_CREATE_IRQCHIP == 44640ul && KVM_CREATE_VCPU == 44609ul &&
               KVM_SET_USER_MEMORY_REGION == 1075883590ul && KVM_GET_SUPPORTED_CPUID == 3221794309ul &&
               KVM_SET_CPUID2 == 1074310800ul && KVM_GET_TSC_KHZ == 44707ul && KVM_GET_SREGS == 2167975555ul &&
               KVM_SET_SREGS == 1094233732ul && KVM_SET_REGS == 1083223682ul &&
               KVM_SET_SIGNAL_MASK == 1074048651ul && sizeof(struct kvm_signal_mask) == 4 &&
               SIGUSR1 == 10 && SIG_SETMASK == 2 &&
               sizeof(struct kvm_userspace_memory_region) == 32 && sizeof(struct kvm_regs) == 144 &&
               offsetof(struct kvm_regs, rbx) == 8 && offsetof(struct kvm_regs, rsp) == 48 &&
               offsetof(struct kvm_regs, rip) == 128 && offsetof(struct kvm_regs, rflags) == 136 &&
               sizeof(struct kvm_sregs) == 312 && offsetof(struct kvm_sregs, cr2) == 232 &&
               offsetof(struct kvm_sregs, cr3) == 240 && offsetof(struct kvm_sregs, cr4) == 248 &&
               sizeof(struct kvm_run) == 2352 && offsetof(struct kvm_run, exit_reason) == 8 &&
               offsetof(struct kvm_run, io.direction) == 32 && offsetof(struct kvm_run, io.size) == 33 &&
               offsetof(struct kvm_run, io.port) == 34 && offsetof(struct kvm_run, io.count) == 36 &&
               offsetof(struct kvm_run, io.data_offset) == 40 && offsetof(struct kvm_run, mmio.phys_addr) == 32 &&
               offsetof(struct kvm_run, mmio.data) == 40 && offsetof(struct kvm_run, mmio.len) == 48 &&
               offsetof(struct kvm_run, mmio.is_write) == 52 && KVM_EXIT_IO == 2 && KVM_EXIT_MMIO == 6 &&
               KVM_EXIT_SHUTDOWN == 8 && KVM_EXIT_INTR == 10 && KVM_EXIT_IO_OUT == 1 &&
               sizeof(struct kvm_cpuid2) == 8 && sizeof(struct kvm_cpuid_entry2) == 40 &&
               TPM_CRB_DATA_BUFFER_SIZE == 3968u && G_BOOT_INFO_FLAG_CAPSTONE == 1u &&
               G_BOOT_INFO_FLAG_FLOOR == 2u && G_BOOT_INFO_FLAG_TPM == 4u &&
               sizeof(struct boot_info_cap) == 88 && offsetof(struct boot_info_cap, kernel_sha256) == 24 &&
               offsetof(struct boot_info_cap, floor_init_svn) == 64 &&
               sizeof(struct kvm_segment) == 24 && offsetof(struct kvm_segment, selector) == 12 &&
               offsetof(struct kvm_sregs, tr) == 144 && offsetof(struct kvm_sregs, cr0) == 224 &&
               offsetof(struct kvm_sregs, efer) == 264,
               "Linux x86-64 KVM/CRB/BootInfo UAPI mismatch with kvm_unified_*.aln");

/* ---- Thin variadic/macro POSIX shims invoked from Pure Alien ---- */
int ku_open(const char *p, int fl, unsigned mode) { return open(p, fl, mode); }
int ku_fstat(int fd, void *st) { return fstat(fd, (struct stat *)st); }
long ku_ioctl(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }

enum {
    VMM_CTRL_SZ = 3600, VMM_VTPM_OFF = 3648, VMM_NET_OFF = 11584, VMM_GPU_OFF = 15808,
    VMM_CUT_OFF = 272128, VMM_BLK0_OFF = 276224, VMM_BLK1_OFF = 1324992, VMM_PATH_OFF = 2374016,
    VGPU_PPM_SIZE = 15 + VGPU_W * VGPU_H * 3
};

/* ---- MIR-verified Typed Alien-S Host VMM leaf prototypes (kvm_unified_vmm{,2}_leaves.aln) ---- */
typedef i64 (*vmm_dev_fn)(u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 vmm_vd_lifecycle(u8 *vr, i64 vl, i64 op_kind, i64 cap, i64 arg);
extern i64 vmm_vtpm_mmio_ctrl(u8 *st, i64 sl, u8 *bufs, i64 bl, u8 *args, i64 al);
extern i64 vmm_gpu_pack_ppm_rgb(const u8 *px, i64 pl, u8 *out, i64 ol);
extern i64 vmm_gpu_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *gctx, i64 gl);
extern i64 vmm_inp_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *ictx, i64 il);
extern i64 vmm_net_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *nctx, i64 nl);
extern i64 vmm_blk_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *bctx, i64 bl);
extern i64 vmm_com1_step(u8 *cbuf, i64 cl, u8 *data, i64 dl, u8 *io, i64 il);
extern i64 vmm_exit_plan(u8 *rh, i64 rl, u8 *cut, i64 cl, u8 *io, i64 il);
extern i64 vmm_fmt_vcpu_dump(u8 *out, i64 ol, const u8 *rs, i64 rsl, const u8 *ram, i64 rml);
extern i64 vmm_fsm_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);
extern i64 vmm2_dev_io(u8 *ctrl, i64 cl, u8 *ctx, i64 xl, u8 *io, i64 il);
extern i64 vmm2_exit_io(u8 *run, i64 rl, const u8 *b, i64 bl, u8 *c, i64 cl);
extern i64 vmm2_ctrl_op(u8 *ctrl, i64 cl, u8 *io, i64 il);
extern i64 vmm2_com1_rx(u8 *ctrl, i64 cl, const u8 *scr, i64 sl, i64 op);
extern i64 vmm2_net_rx_commit(u8 *net_c, i64 nl, const u8 *fr, i64 fl, i64 rlen);
extern i64 vmm2_aw_step(u8 *st, i64 sl, u8 *io, i64 il);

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

_Static_assert(sizeof(VmAttach) == 160 && offsetof(VmAttach, disk_fd) == 20 && offsetof(VmAttach, run_size) == 24 &&
               offsetof(VmAttach, vcpu) == 48 && offsetof(VmAttach, run) == 64 &&
               offsetof(VmAttach, disk_sectors) == 96 && offsetof(VmAttach, com1_ptr) == 104 &&
               offsetof(VmAttach, opt_ptr) == 120 && offsetof(VmAttach, com1_inter) == 128 &&
               offsetof(VmAttach, floor_svn) == 136 && offsetof(VmAttach, vtpm_evt_fd) == 144,
               "VmAttach ABI mismatch with kvm_unified_*.aln");

/* ---- Runtime pthread/mutex/cond/atomic handles (VmmMem arena allocated & owned by Pure Alien) ---- */
static struct {
    VmAttach a;
    u8 *ram, *mem;
    pthread_t thread[MAX_CPUS], bt, rt, ct;
    pthread_barrier_t start;
    atomic_int exit_code;
} vm;
static pthread_mutex_t mtx[8] = {[7] = PTHREAD_MUTEX_INITIALIZER}; /* 0..3:vdev, 4:vtpm, 5:flr, 6:com1, 7:afs_cut */
static pthread_cond_t blk_cond, drain_cond[4];
static atomic_uint atms[13]; /* 0:stop, 1..4:broken, 5..9:once, 10:vtpm_start, 11:vtpm_pend, 12:stop_ready */
static sigset_t kick_mask;
static const int vd_gsi[4] = {GSI_BLK, GSI_NET, GSI_GPU, GSI_INP};

uint32_t ku_sync_op(int op, int idx, uint32_t val) {
    if (op == 0) pthread_mutex_lock(&mtx[idx]);
    else if (op == 1) pthread_mutex_unlock(&mtx[idx]);
    else if (op == 2) return atomic_load_explicit(&atms[idx], memory_order_acquire);
    else if (op == 3) atomic_store_explicit(&atms[idx], val, memory_order_release);
    else if (op == 4) return atomic_exchange(&atms[idx], val);
    return 0;
}

/* ---- Thin time, signal, control-op, atomic-write, IRQ, and diagnostic helpers ---- */
static void on_kick(int sig) { (void)sig; }
static i64 ctrl_op(uint64_t op, uint64_t a1, uint64_t a2, uint64_t a3) {
    uint64_t io[10] = {op, a1, a2, a3};
    return vmm2_ctrl_op(vm.mem, VMM_CTRL_SZ, (u8 *)io, sizeof io);
}
static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static int aw_slot(int slot, int dfd, const u8 *buf, size_t len) {
    const char *dst = (const char *)(vm.mem + VMM_PATH_OFF + (size_t)slot * 2048u);
    const char *tmp = dst + 1024;
    u8 st[48] = {0};
    uint64_t io[5] = {(uint64_t)len, (uint64_t)(i64)dfd, 0, 0, 0};
    for (;;) {
        i64 a = vmm2_aw_step(st, sizeof st, (u8 *)io, sizeof io);
        if (a == 0) return (int)io[0];
        io[3] = a == 1 ? (uint64_t)unlink(tmp)
              : a == 2 ? (uint64_t)open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600)
              : a == 3 ? (uint64_t)write((int)io[0], buf + io[1], (size_t)io[2])
              : a == 4 ? (uint64_t)fsync((int)io[0])
              : a == 5 ? (uint64_t)close((int)io[0])
                       : (uint64_t)rename(tmp, dst);
        io[4] = (uint64_t)errno;
    }
}
void ku_vm_finish(int code, int why_id) {
    if (atomic_exchange(&atms[0], 1)) return;
    atomic_store(&vm.exit_code, code);
    (void)ctrl_op(14, (uint64_t)(i64)why_id, 0, 0);
    for (int i = 0; i < vm.a.ncpu; ++i) {
        if (vm.a.run[i]) __atomic_store_n(&((struct kvm_run *)(uintptr_t)vm.a.run[i])->immediate_exit, 1, __ATOMIC_RELEASE);
        if (vm.thread[i]) pthread_kill(vm.thread[i], SIGUSR1);
    }
    ku_sync_op(3, 12, 1);
    if (vm.a.stop_evt_fd >= 0) {
        uint64_t one = 1;
        (void)!write(vm.a.stop_evt_fd, &one, sizeof one);
    }
}
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r = {0};
    struct kvm_sregs s = {0};
    if (ioctl(vm.a.vcpu[i], KVM_GET_REGS, &r) < 0 || ioctl(vm.a.vcpu[i], KVM_GET_SREGS, &s) < 0) {
        fprintf(stderr, "kvm_unified: vcpu %d %s (KVM_GET_REGS/SREGS failed)\n", i, why);
        return;
    }
    uint64_t rs[6] = {(uint64_t)i, r.rip, r.rsp, s.cr2, s.cr3, s.cr4};
    u8 buf[512];
    i64 n = vmm_fmt_vcpu_dump(buf, sizeof buf, (const u8 *)rs, sizeof rs, vm.ram, G_RAM_SIZE);
    fprintf(stderr, "kvm_unified: (%s)\n", why);
    if (n > 0) fwrite(buf, 1, (size_t)n, stderr);
}
static void vd_raise_irq(int d, uint32_t bit) {
    (void)ctrl_op(10, (uint64_t)d, bit, 0);
    struct kvm_irq_level lv = {.irq = (uint32_t)vd_gsi[d], .level = 1};
    int bad = ioctl(vm.a.vm, KVM_IRQ_LINE, &lv) != 0;
    lv.level = 0;
    if (bad || ioctl(vm.a.vm, KVM_IRQ_LINE, &lv) != 0) {
        if (!ku_sync_op(4, 1 + d, 1)) (void)ctrl_op(13, (uint64_t)d, 13, 0);
        return;
    }
    (void)ctrl_op(10, (uint64_t)d, 0, 1);
}
static uint16_t vd_avail_idx(int d, unsigned qi) {
    return __atomic_load_n((const uint16_t *)(vm.ram + (uint64_t)ctrl_op(11, (uint64_t)d, qi, 0) + 2), __ATOMIC_ACQUIRE);
}
static void vd_complete(int d, unsigned qi, i64 nui, int irq) {
    if (nui >= 0) {
        uint64_t gpa = (uint64_t)ctrl_op(11, (uint64_t)d, qi, 1);
        __atomic_store_n((uint16_t *)(vm.ram + gpa + 2), (uint16_t)nui, __ATOMIC_RELEASE);
    }
    if (irq && (nui >= 0 || nui == -2)) vd_raise_irq(d, (uint32_t)irq);
}

/* ---- Thin inner-leaf bridge for ACT_LEAF (act == 3) ---- */
static void vmm_exec_leaf(uint64_t io[12], u8 vtpm_a[40]) {
    static const struct { size_t off; i64 len; vmm_dev_fn fn; } dtab[4] = {
        {VMM_BLK0_OFF, 1048736, vmm_blk_step}, {VMM_NET_OFF, 4224, vmm_net_step},
        {VMM_GPU_OFF, 256320, vmm_gpu_step}, {1088, 512, vmm_inp_step}};
    u8 *m = vm.mem;
    if (io[0] < 4u) {
        int d = (int)io[0];
        u8 *ctx = m + (d == 0 && io[1] ? VMM_BLK1_OFF : dtab[d].off);
        io[10] = vd_avail_idx(d, d == 1 ? (unsigned)io[2] : 0u);
        (void)vmm2_dev_io(m, VMM_CTRL_SZ, ctx, dtab[d].len, (u8 *)io, 96);
        io[6] = (uint64_t)dtab[d].fn(m + 448 + (size_t)d * 160u, 160, vm.ram, G_RAM_SIZE, ctx, dtab[d].len);
        if (d >= 2) {
            io[10] = ~0ull;
            (void)vmm2_dev_io(m, VMM_CTRL_SZ, ctx, dtab[d].len, (u8 *)io, 96);
        }
    } else if (io[0] == 7) {
        io[6] = (uint64_t)vmm_vtpm_mmio_ctrl(m + 2136, 48, m + VMM_VTPM_OFF, TPM_CRB_DATA_BUFFER_SIZE * 2, vtpm_a, 40);
    } else if (io[0] == 9) {
        struct kvm_run *run = (struct kvm_run *)(uintptr_t)vm.a.run[io[1]];
        uint64_t cio[6] = {io[2], io[3], io[4], io[5], 0, 0};
        io[6] = (uint64_t)vmm_com1_step(m + 1600, 536, (u8 *)run + run->io.data_offset,
                                        (i64)((size_t)run->io.size * run->io.count), (u8 *)cio, sizeof cio);
        io[7] = cio[5];
    } else if (io[0] == 10) {
        u8 *run = (u8 *)(uintptr_t)vm.a.run[io[1]];
        uint64_t eio[7];
        (void)vmm2_exit_io(run, (i64)vm.a.run_size, m, VMM_CTRL_SZ, (u8 *)eio, sizeof eio);
        ku_sync_op(0, 7, 0);
        io[6] = (uint64_t)vmm_exit_plan(run, 96, m + 2216, 32, (u8 *)eio, sizeof eio);
        ku_sync_op(1, 7, 0);
        (void)vmm2_exit_io(run, (i64)vm.a.run_size, (const u8 *)eio, sizeof eio, (u8 *)io, 96);
    } else if (io[0] == 12) {
        u8 *ppm = malloc(VGPU_PPM_SIZE);
        if (ppm) vmm_gpu_pack_ppm_rgb(m + VMM_GPU_OFF + 320, VGPU_W * VGPU_H * 4, ppm, VGPU_PPM_SIZE);
        if (io[1]) vd_complete(2, 0, (i64)io[2], 1);
        if (ppm) {
            ku_sync_op(1, 2, 0);
            (void)aw_slot(1, -1, ppm, VGPU_PPM_SIZE);
            free(ppm);
            ku_sync_op(0, 2, 0);
        }
    } else if (io[0] == 13) {
        io[6] = (uint64_t)aw_slot(0, vm.a.floor_dir_fd, m + 2184, 12);
    }
}

/* ---- Reentrant VMM coroutine executor driving MIR-verified vmm_fsm_step ---- */
static i64 vmm_exec(uint64_t kind, uint64_t a0, uint64_t a1, uint64_t a2) {
    u8 *m = vm.mem, st[144] = {0}, vtpm_a[40] = {0};
    uint64_t io[12] = {kind, a0, a1, a2};
    u8 *const mptr[15] = {st, m + 448, m + 608, m + 768, m + 928, m, m + VMM_BLK0_OFF, m + VMM_BLK1_OFF,
                          m + VMM_NET_OFF, m + VMM_GPU_OFF, m + 1088,
                          (u8 *)(uintptr_t)vm.a.run[a0 < MAX_CPUS ? a0 : 0], m + 2184, vtpm_a, m + 2216};
    const i64 mlen[15] = {0, 160, 160, 160, 160, 448, 160, 160, 128, 320, 512, 96, 32, 40, 32};
    for (;;) {
        uint64_t sel = io[11] < 15u ? io[11] : 0u;
        i64 act = vmm_fsm_step(st, sizeof st, (u8 *)io, sizeof io, mptr[sel], mlen[sel]);
        if (act == 0) return (i64)io[0];
        if (act == 15) continue;
        if (act == 1) ku_sync_op(io[1] ? 0 : 1, (int)io[0], 0);
        else if (act == 2) {
            pthread_cond_t *cv = io[0] ? &drain_cond[io[0] - 1] : &blk_cond;
            pthread_mutex_t *lk = &mtx[io[0] ? io[0] - 1 : 0];
            if (io[1] == 0) pthread_cond_signal(cv);
            else if (io[1] == 1) pthread_cond_broadcast(cv);
            else if (io[1] == 2) pthread_cond_wait(cv, lk);
            else {
                struct timespec ts;
                clock_gettime(CLOCK_REALTIME, &ts);
                long ns = ts.tv_nsec + ((long)io[2] % 1000L) * 1000000L;
                ts.tv_sec += (long)io[2] / 1000L + ns / 1000000000L;
                ts.tv_nsec = ns % 1000000000L;
                io[6] = (uint64_t)pthread_cond_timedwait(cv, lk, &ts);
            }
        } else if (act == 3) vmm_exec_leaf(io, vtpm_a);
        else if (act == 4) vd_complete((int)io[0], (unsigned)io[1], (i64)io[2], (int)io[3]);
        else if (act == 5) {
            int d = (int)io[0], cap = (int)ctrl_op(12, (uint64_t)d, 0, 0);
            if (cap || !ku_sync_op(4, 1 + d, 1)) (void)ctrl_op(13, (uint64_t)d, io[1], 0);
            if (cap) {
                vmm_vd_lifecycle(m + 448 + (size_t)d * 160u, 160, 5, 0, 0);
                vd_raise_irq(d, 2u);
            }
        } else if (act == 6) {
            if (io[0] <= 1) io[6] = ku_sync_op(2, io[0] ? 1 + (int)io[1] : 0, 0);
            else if (io[0] == 2) io[6] = ku_sync_op(4, 5 + (int)io[1], 1);
            else if (io[0] == 3) io[6] = ku_sync_op(2, 5 + (int)io[1], 0);
            else if (io[0] == 4) ku_sync_op(3, 5 + (int)io[1], (uint32_t)io[2]);
            else if (io[0] == 5) io[6] = vd_avail_idx((int)io[1], (unsigned)io[2]);
            else if (io[0] == 6) {
                io[6] = ku_sync_op(2, 10, 0);
                io[7] = ku_sync_op(2, 11, 0);
            } else if (io[0] == 7) {
                if (io[1] & 1) ku_sync_op(3, 10, (uint32_t)io[2]);
                if (io[1] & 2) ku_sync_op(3, 11, (uint32_t)io[3]);
            } else if (vm.a.vtpm_evt_fd >= 0) {
                uint64_t one = 1;
                (void)!write(vm.a.vtpm_evt_fd, &one, sizeof one);
            }
        } else if (act == 7) {
            if (io[0] == 2) io[6] = fdatasync(vm.a.disk_fd) != 0;
            else if (io[0] == 4) {
                ku_sync_op(0, 7, 0);
                (void)ctrl_op(16, 0, 0, 0);
                ku_sync_op(1, 7, 0);
            } else if (io[0] == 5) {
                io[6] = pwrite(vm.a.disk_fd, m + VMM_CUT_OFF + io[1], 512, (off_t)(io[2] + io[1])) != 512;
            } else {
                u8 *c = m + (io[1] ? VMM_BLK1_OFF : VMM_BLK0_OFF);
                uint64_t off = *(const uint64_t *)(c + 72) * 512ull, tot = *(const uint64_t *)(c + 80);
                if (io[0] <= 1) {
                    ssize_t r = io[0] == 0 ? pread(vm.a.disk_fd, c + 160, (size_t)tot, (off_t)off)
                                           : pwrite(vm.a.disk_fd, c + 160, (size_t)tot, (off_t)off);
                    io[6] = r != (ssize_t)tot;
                } else {
                    ku_sync_op(0, 7, 0);
                    i64 ok_l = (tot <= 4096u && pread(vm.a.disk_fd, m + VMM_CUT_OFF, (size_t)tot, (off_t)off) == (ssize_t)tot)
                                   ? (i64)tot
                                   : -1;
                    (void)ctrl_op(15, off, (uint64_t)ok_l, 0);
                    ku_sync_op(1, 7, 0);
                }
            }
        } else if (act == 8) {
            if (io[0] == 0) {
                u8 *nc = m + VMM_NET_OFF;
                (void)send(vm.a.net_fd, nc + 2176 + VIRTIO_NET_HDR_SIZE,
                           (size_t)(*(const uint64_t *)(nc + 112)) - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT);
            } else if (io[0] == 1) {
                u8 d[2048];
                while (vm.a.net_fd >= 0 && recv(vm.a.net_fd, d, sizeof d, MSG_DONTWAIT) > 0) {}
            } else if (io[0] == 2) {
                io[6] = (uint64_t)poll(&(struct pollfd){vm.a.net_fd, POLLIN, 0}, 1, 20);
            } else {
                u8 f[2048];
                io[6] = (uint64_t)vmm2_net_rx_commit(m + VMM_NET_OFF, 4224, f, sizeof f,
                                                     recv(vm.a.net_fd, f, sizeof f, MSG_DONTWAIT));
            }
        } else if (act == 9) {
            if (io[0] == 0) io[6] = now_ns();
            else if (io[0] == 1) usleep((useconds_t)io[1]);
            else nanosleep(&(struct timespec){0, (long)io[1]}, NULL);
        } else if (act == 10) {
            if (io[0] == 3) {
                ku_vm_finish((int)io[3], (int)io[2]);
                if ((i64)io[1] >= 0) dump_vcpu((int)io[1], (const char *)(m + 2424));
            } else {
                (void)vmm2_ctrl_op(m, VMM_CTRL_SZ, (u8 *)io, sizeof io);
            }
        } else if (act == 11) {
            const u8 *scr = vm.a.com1_ptr ? (const u8 *)(uintptr_t)vm.a.com1_ptr : m;
            i64 slen = vm.a.com1_ptr ? (i64)vm.a.com1_len : 0;
            if (io[0] <= 1) {
                io[6] = (uint64_t)vmm2_com1_rx(m, VMM_CTRL_SZ, scr, slen, (i64)io[0]);
                if (io[0] == 0 && io[6] == 0 && vm.a.com1_inter &&
                    poll(&(struct pollfd){STDIN_FILENO, POLLIN, 0}, 1, 0) > 0) {
                    ssize_t n = read(STDIN_FILENO, m + 3344, 256);
                    if (n > 0) io[6] = (uint64_t)vmm2_com1_rx(m, VMM_CTRL_SZ, scr, slen, 2 + n);
                }
            } else if (!*(const int32_t *)(m + 12) && (io[1] || io[2])) {
                size_t n = io[2] ? (size_t)vmm2_com1_rx(m, VMM_CTRL_SZ, m, (i64)io[1], -1) : (size_t)io[1];
                flockfile(stdout);
                if (n) fwrite(m + 1624, 1, n, stdout);
                fflush(stdout);
                funlockfile(stdout);
            }
        }
    }
}

/* ---- Thin pthread entrypoints delegating to vmm_exec ---- */
static void *worker_main(void *arg) {
    (void)vmm_exec((uint64_t)(uintptr_t)arg, 0, 0, 0);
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
    if (vm.a.sigmask_fallback) pthread_sigmask(SIG_UNBLOCK, &kick_mask, NULL);
    pthread_barrier_wait(&vm.start);
    while (!atomic_load(&atms[0])) {
        if (ioctl(vm.a.vcpu[i], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR && !atomic_load(&atms[0])) (void)sigtimedwait(&kick_mask, NULL, &(struct timespec){0, 0});
                continue;
            }
            fprintf(stderr, "kvm_unified: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
            ku_vm_finish(1, 10);
            break;
        }
        (void)vmm_exec(6, (uint64_t)i, 0, 0);
    }
    return NULL;
}

/* ---- Thin main-thread lifecycle shims invoked from Pure-Alien kvm_unified_*.aln ---- */
int ku_vm_attach_and_spawn(const void *att_buf, void *mem_buf) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    sigaction(SIGUSR1, &(struct sigaction){.sa_handler = on_kick}, NULL);
    sigemptyset(&kick_mask);
    sigaddset(&kick_mask, SIGUSR1);
    pthread_sigmask(SIG_BLOCK, &kick_mask, NULL);
    memcpy(&vm.a, att_buf, sizeof vm.a);
    if (vm.a.ncpu < 1 || vm.a.ncpu > MAX_CPUS || !mem_buf) return 1;
    vm.ram = (u8 *)(uintptr_t)vm.a.ram;
    vm.mem = (u8 *)mem_buf;
    *(uint64_t *)(vm.mem + 2400) = now_ns();
    for (int k = 0; k < 7; ++k) pthread_mutex_init(&mtx[k], NULL);
    for (int k = 0; k < 4; ++k) pthread_cond_init(&drain_cond[k], NULL);
    if (vm.a.disk_fd >= 0) pthread_cond_init(&blk_cond, NULL);
    if ((vm.a.disk_fd >= 0 && pthread_create(&vm.bt, NULL, worker_main, (void *)1) != 0) ||
        pthread_create(&vm.rt, NULL, worker_main, (void *)3) != 0 ||
        (*(const int32_t *)(vm.mem + 28) && pthread_create(&vm.ct, NULL, worker_main, (void *)5) != 0) ||
        pthread_barrier_init(&vm.start, NULL, (unsigned)vm.a.ncpu + 1) != 0)
        return perror("vmm_spawn"), 1;
    for (int i = 0; i < vm.a.ncpu; ++i)
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) return perror("vcpu"), 1;
    pthread_barrier_wait(&vm.start);
    return 0;
}
int ku_vm_finish_and_join(void) {
    for (int i = 0; i < vm.a.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    if (!strcmp((const char *)(vm.mem + 2424), "timeout"))
        for (int i = 0; i < vm.a.ncpu; ++i) dump_vcpu(i, "at timeout");
    if (vm.bt) {
        ku_sync_op(0, 0, 0);
        pthread_cond_signal(&blk_cond);
        pthread_cond_broadcast(&drain_cond[0]);
        ku_sync_op(1, 0, 0);
        pthread_join(vm.bt, NULL);
    }
    if (vm.ct) pthread_join(vm.ct, NULL);
    pthread_join(vm.rt, NULL);
    if (vm.a.vtpm_present) pthread_mutex_destroy(&mtx[4]);
    vm.a.vtpm_present = 0;
    fflush(stdout);
    return atomic_load(&vm.exit_code);
}
