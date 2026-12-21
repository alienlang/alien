/* kvm_unified: thin C-ABI KVM/VirtIO/CRB pthread & POSIX boundary shims for the AlienOS unified kernel VMM.
 * CLI parsing, POSIX file/lock/disk/floor/vTPM host I/O, ELF64/PVH validation, KVM VM/RAM/CPUID/BSP setup,
 * 26-cmd CAPSTONE-VTPM-V1, VirtIO-Net host wire peer, exit telemetry, and event-loop polling live in Pure
 * Alien (kvm_unified_*.aln); VirtIO-MMIO, CRB MMIO, GPU 2D, Blk/Net/Input/FloorPort/PVH/COM1/exit-dispatch,
 * worker threads, and timer loops live in MIR-verified Typed Alien-S leaves (kvm_unified_vmm_leaves.aln). */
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

/* ---- Compile-time Linux x86-64 UAPI locks shared with kvm_unified_{host,kvm,main,vmm_leaves}.aln ---- */
_Static_assert((O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526592 &&
               (O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY) == 526594 &&
               (O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY) == 655682 &&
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
               sizeof(struct kvm_cpuid2) == 8 && sizeof(struct kvm_cpuid_entry2) == 40,
               "Linux x86-64 KVM UAPI mismatch with kvm_unified_{kvm,vmm_leaves}.aln");

/* ---- Thin variadic/macro POSIX shims + shared atomic-write barrier ---- */
int ku_open(const char *p, int fl, unsigned mode) { return open(p, fl, mode); }
int ku_fstat(int fd, void *st) { return fstat(fd, (struct stat *)st); }
long ku_ioctl(int fd, unsigned long req, unsigned long arg) { return ioctl(fd, req, arg); }
int ku_atomic_write_file(const char *tmp_path, const char *dst_path, int dir_fd,
                         const void *buf, size_t len, int inj_dirsync) {
    (void)unlink(tmp_path);
    int fd = open(tmp_path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600);
    if (fd < 0) return -1;
    const u8 *p = (const u8 *)buf;
    for (size_t rem = len; rem > 0;) {
        ssize_t w = write(fd, p, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            close(fd);
            (void)unlink(tmp_path);
            return -1;
        }
        p += (size_t)w;
        rem -= (size_t)w;
    }
    int ok = (dir_fd < 0 || fsync(fd) == 0);
    if (close(fd) != 0) ok = 0;
    if (!ok || rename(tmp_path, dst_path) != 0) {
        (void)unlink(tmp_path);
        return -1;
    }
    return (dir_fd >= 0 && (inj_dirsync || fsync(dir_fd) != 0)) ? -2 : 0;
}

#define VD_FRAME_MAX 1514u
#define VD_F_CAPSTONE 4u
#define MAX_INP_EVENTS 32
#define VGPU_PPM_SIZE (15 + VGPU_W * VGPU_H * 3)

/* ---- MIR-verified Typed Alien-S Host VMM leaf prototypes (kvm_unified_vmm_leaves.aln) ---- */
extern i64 vmm_vd_lifecycle(u8 *vr, i64 vl, i64 op_kind, i64 cap, i64 arg);
extern i64 vmm_vtpm_init(u8 *st, i64 sl, i64 inj_timeout);
extern i64 vmm_vtpm_mmio_ctrl(u8 *st, i64 sl, u8 *bufs, i64 bl, u8 *args, i64 al);
extern i64 vmm_vtpm_take_state(u8 *st, i64 sl, u8 *rbuf, i64 rl, u8 *dst, i64 dl);
extern i64 vmm_vtpm_finish_state(u8 *st, i64 sl, u8 *dbuf, i64 dl, i64 wgen);
extern i64 vmm_gpu_pack_ppm_rgb(const u8 *px, i64 pl, u8 *out, i64 ol);
extern i64 vmm_gpu_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *gctx, i64 gl);
extern i64 vmm_inp_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *ictx, i64 il);
extern i64 vmm_net_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *nctx, i64 nl);
extern i64 vmm_blk_step(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *bctx, i64 bl);
extern i64 vmm_afs_cut_op(u8 *st, i64 sl, i64 op, i64 a0, i64 a1);
extern i64 vmm_com1_step(u8 *cbuf, i64 cl, u8 *data, i64 dl, u8 *io, i64 il);
extern i64 vmm_exit_plan(u8 *rh, i64 rl, u8 *cut, i64 cl, u8 *io, i64 il);
extern i64 vmm_fmt_vcpu_dump(u8 *out, i64 ol, const u8 *rs, i64 rsl, const u8 *ram, i64 rml);
extern i64 vmm_fill_summary(u8 *out, i64 ol, const u8 *gctx, i64 gl, const u8 *nctx, i64 nl);
extern i64 vmm_fsm_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

/* ---- Shared fixed-layout ABI structs locked against kvm_unified_*.aln ---- */
typedef struct {
    uint64_t desc, avail, used;
    uint32_t num, ready;
    uint16_t last_avail, used_idx;
    uint32_t _pad;
} Vq;
typedef struct {
    uint32_t device_id, nq, status, dfsel, gfsel, qsel, isr, flags;
    uint64_t dev_features, gfeat, reset_gen, dma_lo, dma_hi;
    u8 config[8];
    Vq q[2];
} VdevRegs;
typedef struct {
    int32_t cpus, net_echo, timeout, quiet, blk_delay_ms, mask_smap, mask_umip, capstone;
    int32_t inject_blk_stall_ms, inject_stale_blk_worker, input_delay_ms, tab_delay_ms;
    int32_t inject_gpu_stall_ms, inject_inp_overflow, net_udp_peer, inject_net_tx_hold;
    int32_t afs_sector_model, inp_ev_cnt, pin[MAX_CPUS];
    uint64_t capstone_test_id;
    u8 inp_evs[MAX_INP_EVENTS * 8];
    uint64_t tsc_khz, bi_flags, floor_init_svn, _pvh_pad;
    u8 captest[64];
} OptScalars;
typedef struct {
    i64 stats[9];
    char why[256];
} VmSummary;
typedef struct {
    int32_t kvm, vm, ncpu, stop_evt_fd, net_fd, disk_fd;
    uint64_t run_size, ram, tsc_khz;
    int32_t vcpu[MAX_CPUS];
    uint64_t run[MAX_CPUS];
    uint64_t disk_sectors, com1_ptr, com1_len, opt_ptr;
    int32_t com1_inter, floor_dir_fd;
    uint32_t floor_svn, vtpm_present;
    int32_t vtpm_evt_fd, vtpm_inj_to, vtpm_inj_stall, _pad;
} VmAttach;

_Static_assert(sizeof(Vq) == 40 && offsetof(Vq, num) == 24 && offsetof(Vq, last_avail) == 32 &&
               sizeof(VdevRegs) == 160 && offsetof(VdevRegs, flags) == 28 && offsetof(VdevRegs, reset_gen) == 48 &&
               offsetof(VdevRegs, dma_lo) == 56 && offsetof(VdevRegs, config) == 72 && offsetof(VdevRegs, q) == 80 &&
               sizeof(OptScalars) == 448 && offsetof(OptScalars, pin) == 72 &&
               offsetof(OptScalars, capstone_test_id) == 88 && offsetof(OptScalars, inp_evs) == 96 &&
               offsetof(OptScalars, tsc_khz) == 352 && offsetof(OptScalars, captest) == 384 &&
               sizeof(VmSummary) == 328 && offsetof(VmSummary, why) == 72 &&
               sizeof(VmAttach) == 160 && offsetof(VmAttach, disk_fd) == 20 && offsetof(VmAttach, run_size) == 24 &&
               offsetof(VmAttach, vcpu) == 48 && offsetof(VmAttach, run) == 64 &&
               offsetof(VmAttach, disk_sectors) == 96 && offsetof(VmAttach, com1_ptr) == 104 &&
               offsetof(VmAttach, opt_ptr) == 120 && offsetof(VmAttach, com1_inter) == 128 &&
               offsetof(VmAttach, floor_svn) == 136 && offsetof(VmAttach, vtpm_evt_fd) == 144,
               "VMM shared struct ABI mismatch with kvm_unified_*.aln");
_Static_assert(TPM_CRB_DATA_BUFFER_SIZE == 3968u && G_BOOT_INFO_FLAG_CAPSTONE == 1u &&
               G_BOOT_INFO_FLAG_FLOOR == 2u && G_BOOT_INFO_FLAG_TPM == 4u &&
               sizeof(struct boot_info_cap) == 88 && offsetof(struct boot_info_cap, kernel_sha256) == 24 &&
               offsetof(struct boot_info_cap, floor_init_svn) == 64 &&
               sizeof(struct kvm_cpuid_entry2) == 40 && offsetof(struct kvm_cpuid_entry2, ebx) == 16 &&
               offsetof(struct kvm_cpuid_entry2, edx) == 24 && sizeof(struct kvm_segment) == 24 &&
               offsetof(struct kvm_segment, selector) == 12 && offsetof(struct kvm_sregs, tr) == 144 &&
               offsetof(struct kvm_sregs, cr0) == 224 && offsetof(struct kvm_sregs, efer) == 264,
               "CRB/BootInfo/KVM ABI mismatch");

/* ---- Runtime device and VM globals (device state contexts opaque to C) ---- */
typedef struct {
    VdevRegs r;
    pthread_mutex_t lock;
    pthread_cond_t drain_cond;
    const char *name;
    int active_workers, gsi;
    atomic_int broken;
    char err[160];
    uint64_t irqs, requests, bytes;
} Vdev;
static struct {
    VmAttach a;
    u8 *ram;
    uint64_t start_ns;
    pthread_t thread[MAX_CPUS], bt, rt, ct;
    pthread_barrier_t start;
    atomic_int stop, stop_ready, exit_code;
    char why[256];
} vm;
static Vdev vdevs[4];
static OptScalars opt;
static u8 blk_c[2][1048736], net_c[4224], gpu_c[256320], inp_c[512];
static u8 flr_vtpm_st[32]; /* 0..12:flr_buf, 12:svn, 16:status, 20:flr_pres, 24:vtpm_pres */
static u8 vtpm_crb[48], vtpm_bufs[TPM_CRB_DATA_BUFFER_SIZE * 2], com1_buf[536], afs_cut_pre[4096], afs_cut[32];
static int blk_kick, blk_handoff, vtpm_req_pending;
static uint32_t vtpm_ctrl_start;
static pthread_cond_t blk_cond;
static pthread_mutex_t vtpm_lock, flr_lock, com1_lock, afs_cut_lock = PTHREAD_MUTEX_INITIALIZER;
static char *gpu_ppm, *gpu_ppm_tmp, *flr_path, *flr_tmp, *com1_script;
static size_t com1_slen, com1_spos;
static atomic_int once_flags[5]; /* 0=stall, 1=stale, 2=gpu_stall, 3=net_hold, 4=net_gpa_ok */

/* ---- Core time/signal/IRQ/diagnostic helpers ---- */
static void on_kick(int sig) { (void)sig; }
static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static void timespec_add_ms(struct timespec *ts, long ms) {
    clock_gettime(CLOCK_REALTIME, ts);
    ts->tv_nsec += ms * 1000000L;
    if (ts->tv_nsec >= 1000000000L) {
        ts->tv_sec += ts->tv_nsec / 1000000000L;
        ts->tv_nsec %= 1000000000L;
    }
}
static void vm_finish(int code, const char *why) {
    if (atomic_exchange(&vm.stop, 1)) return;
    atomic_store(&vm.exit_code, code);
    snprintf(vm.why, sizeof vm.why, "%s", why);
    for (int i = 0; i < vm.a.ncpu; ++i)
        if (vm.a.run[i]) __atomic_store_n(&((struct kvm_run *)(uintptr_t)vm.a.run[i])->immediate_exit, 1, __ATOMIC_RELEASE);
    for (int i = 0; i < vm.a.ncpu; ++i)
        if (vm.thread[i]) pthread_kill(vm.thread[i], SIGUSR1);
    atomic_store_explicit(&vm.stop_ready, 1, memory_order_release);
    if (vm.a.stop_evt_fd >= 0) {
        uint64_t one = 1;
        ssize_t wr = write(vm.a.stop_evt_fd, &one, sizeof one);
        (void)wr;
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
static void vd_raise_irq(Vdev *v, uint32_t bit) {
    v->r.isr |= bit;
    struct kvm_irq_level hi = {.irq = (uint32_t)v->gsi, .level = 1}, lo = {.irq = (uint32_t)v->gsi, .level = 0};
    if (ioctl(vm.a.vm, KVM_IRQ_LINE, &hi) != 0 || ioctl(vm.a.vm, KVM_IRQ_LINE, &lo) != 0) {
        if (!atomic_exchange(&v->broken, 1)) snprintf(v->err, sizeof v->err, "%s: KVM_IRQ_LINE failed", v->name);
        return;
    }
    ++v->irqs;
}
static void vd_fault(Vdev *v, const char *why) {
    if (v->r.flags & VD_F_CAPSTONE) {
        vmm_vd_lifecycle((u8 *)&v->r, sizeof v->r, 5, 0, 0);
        snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
        vd_raise_irq(v, 2u);
    } else if (!atomic_exchange(&v->broken, 1)) {
        snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
    }
}
static uint16_t vd_avail_idx(Vdev *v, unsigned qi) {
    return __atomic_load_n((const uint16_t *)(vm.ram + v->r.q[qi].avail + 2), __ATOMIC_ACQUIRE);
}
static void vd_complete(Vdev *v, unsigned qi, i64 nui, int irq) {
    if (nui >= 0) __atomic_store_n((uint16_t *)(vm.ram + v->r.q[qi].used + 2), (uint16_t)nui, __ATOMIC_RELEASE);
    if (irq && (nui >= 0 || nui == -2)) vd_raise_irq(v, (uint32_t)irq);
}
static void com1_flush(size_t n, int nl) {
    if (opt.quiet || (n == 0 && !nl)) return;
    flockfile(stdout);
    if (n) fwrite(com1_buf + 24, 1, n, stdout);
    if (nl) fputc('\n', stdout);
    fflush(stdout);
    funlockfile(stdout);
}

/* ---- Thin vTPM CRB host-loop shims ---- */
int ku_vtpm_take_req(void *buf) {
    if (!vm.a.vtpm_present || !__atomic_load_n(&vtpm_req_pending, __ATOMIC_ACQUIRE)) return 0;
    pthread_mutex_lock(&vtpm_lock);
    int rlen = 0;
    if (__atomic_load_n(&vtpm_req_pending, __ATOMIC_ACQUIRE)) {
        memcpy((u8 *)buf + 8, &vm.a.vtpm_inj_stall, 4);
        rlen = (int)vmm_vtpm_take_state(vtpm_crb, sizeof vtpm_crb, vtpm_bufs + TPM_CRB_DATA_BUFFER_SIZE,
                                        TPM_CRB_DATA_BUFFER_SIZE, (u8 *)buf, 4096);
        __atomic_store_n(&vtpm_req_pending, 0, __ATOMIC_RELEASE);
    }
    pthread_mutex_unlock(&vtpm_lock);
    return rlen;
}
void ku_vtpm_finish_req(uint64_t worker_gen, const void *buf, uint32_t rsp_len) {
    if (!vm.a.vtpm_present) return;
    if (rsp_len > TPM_CRB_DATA_BUFFER_SIZE) rsp_len = 0;
    pthread_mutex_lock(&vtpm_lock);
    i64 act = vmm_vtpm_finish_state(vtpm_crb, sizeof vtpm_crb, vtpm_bufs, TPM_CRB_DATA_BUFFER_SIZE, (i64)worker_gen);
    if (act == 1 && rsp_len > 0) memcpy(vtpm_bufs, buf, rsp_len);
    if (act == 1 || act == 2) __atomic_store_n(&vtpm_ctrl_start, 0u, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&vtpm_lock);
}

/* ---- Compact inner-leaf bridge for ACT_LEAF (act == 3) ---- */
static void put32(u8 *p, size_t o, uint32_t v) { memcpy(p + o, &v, 4); }
static void put64(u8 *p, size_t o, uint64_t v) { memcpy(p + o, &v, 8); }
static uint64_t get64(const u8 *p, size_t o) { uint64_t v; memcpy(&v, p + o, 8); return v; }

static void vmm_exec_leaf(uint64_t io[12], u8 vtpm_a[40]) {
    switch (io[0]) {
    case 0: {
        u8 *c = blk_c[io[1]];
        put32(c, 112, (uint32_t)io[2]);
        put32(c, 116, vd_avail_idx(&vdevs[0], 0));
        put64(c, 120, vm.a.disk_sectors);
        put64(c, 128, io[3]);
        io[6] = (uint64_t)vmm_blk_step((u8 *)&vdevs[0].r, sizeof vdevs[0].r, vm.ram, G_RAM_SIZE, c, sizeof blk_c[0]);
        break;
    }
    case 1:
        put32(net_c, 56, (uint32_t)io[1]);
        put32(net_c, 60, vd_avail_idx(&vdevs[1], (unsigned)io[2]));
        put64(net_c, 72, io[3]);
        put64(net_c, 80, io[4]);
        put64(net_c, 88, io[5]);
        io[6] = (uint64_t)vmm_net_step((u8 *)&vdevs[1].r, sizeof vdevs[1].r, vm.ram, G_RAM_SIZE, net_c, sizeof net_c);
        break;
    case 2:
        put32(gpu_c, 232, (uint32_t)io[1]);
        put32(gpu_c, 236, vd_avail_idx(&vdevs[2], 0));
        put64(gpu_c, 240, io[2]);
        put64(gpu_c, 248, io[3]);
        put64(gpu_c, 256, vm.start_ns);
        put64(gpu_c, 288, io[4]);
        io[6] = (uint64_t)vmm_gpu_step((u8 *)&vdevs[2].r, sizeof vdevs[2].r, vm.ram, G_RAM_SIZE, gpu_c, sizeof gpu_c);
        if (io[1] == 0) vdevs[2].requests += get64(gpu_c, 280);
        io[7] = get64(gpu_c, 264);
        io[8] = get64(gpu_c, 272);
        io[9] = get64(gpu_c, 288);
        break;
    case 3:
        put32(inp_c, 456, (uint32_t)io[1]);
        put32(inp_c, 460, vd_avail_idx(&vdevs[3], 0));
        put64(inp_c, 464, io[2]);
        put64(inp_c, 472, io[3]);
        put64(inp_c, 480, io[4]);
        put64(inp_c, 488, io[5]);
        (void)vmm_inp_step((u8 *)&vdevs[3].r, sizeof vdevs[3].r, vm.ram, G_RAM_SIZE, inp_c, sizeof inp_c);
        io[6] = get64(inp_c, 496);
        io[7] = get64(inp_c, 504);
        io[8] = get64(inp_c, 488);
        break;
    case 7:
        io[6] = (uint64_t)vmm_vtpm_mmio_ctrl(vtpm_crb, sizeof vtpm_crb, vtpm_bufs, sizeof vtpm_bufs, vtpm_a, 40);
        break;
    case 9: {
        struct kvm_run *run = (struct kvm_run *)(uintptr_t)vm.a.run[io[1]];
        uint64_t cio[6] = {io[2], io[3], io[4], io[5], 0, 0};
        io[6] = (uint64_t)vmm_com1_step(com1_buf, sizeof com1_buf, (u8 *)run + run->io.data_offset,
                                        (i64)((size_t)run->io.size * run->io.count), (u8 *)cio, sizeof cio);
        io[7] = cio[5];
        break;
    }
    case 10: {
        struct kvm_run *run = (struct kvm_run *)(uintptr_t)vm.a.run[io[1]];
        uint16_t val16 = 0;
        if (run->exit_reason == KVM_EXIT_IO && run->io.direction == KVM_EXIT_IO_OUT && run->io.size == 2 &&
            run->io.data_offset >= sizeof *run && run->io.data_offset + 2 <= vm.a.run_size)
            memcpy(&val16, (u8 *)run + run->io.data_offset, 2);
        uint64_t fl = (uint64_t)(opt.afs_sector_model != 0) | ((uint64_t)(vm.a.vtpm_present != 0) << 1) |
                      ((uint64_t)(vdevs[0].r.device_id != 0) << 2) | ((uint64_t)(vdevs[1].r.device_id != 0) << 3) |
                      ((uint64_t)(vdevs[2].r.device_id != 0) << 4) | ((uint64_t)(vdevs[3].r.device_id != 0) << 5);
        uint64_t eio[7] = {vm.a.run_size, fl, val16, 0, 0, 0, 0};
        pthread_mutex_lock(&afs_cut_lock);
        i64 act = vmm_exit_plan((u8 *)run, 96, afs_cut, sizeof afs_cut, (u8 *)eio, sizeof eio);
        pthread_mutex_unlock(&afs_cut_lock);
        if (act == 5) {
            uint32_t r = (uint32_t)eio[6];
            memcpy((u8 *)run + run->io.data_offset, &r, 4);
        } else if (act == 6) {
            memset((u8 *)run + run->io.data_offset, 0xff, (size_t)run->io.size * run->io.count);
        }
        io[6] = (uint64_t)act;
        io[7] = eio[4];
        io[8] = eio[5];
        io[9] = val16;
        break;
    }
    case 12: {
        u8 *ppm = malloc(VGPU_PPM_SIZE);
        if (ppm) vmm_gpu_pack_ppm_rgb(gpu_c + 320, VGPU_W * VGPU_H * 4, ppm, VGPU_PPM_SIZE);
        if (io[1]) vd_complete(&vdevs[2], 0, (i64)io[2], 1);
        if (ppm) {
            pthread_mutex_unlock(&vdevs[2].lock);
            (void)ku_atomic_write_file(gpu_ppm_tmp, gpu_ppm, -1, ppm, VGPU_PPM_SIZE, 0);
            free(ppm);
            pthread_mutex_lock(&vdevs[2].lock);
        }
        break;
    }
    case 13:
        io[6] = (uint64_t)ku_atomic_write_file(flr_tmp, flr_path, vm.a.floor_dir_fd, flr_vtpm_st, 12, 0);
        break;
    }
}

/* ---- Reentrant VMM coroutine executor driving MIR-verified vmm_fsm_step ---- */
static i64 vmm_exec(uint64_t kind, uint64_t a0, uint64_t a1, uint64_t a2) {
    static const char *const fault_str[13] = {
        "avail index ran past the ring", "malformed block request", "block completion out of DMA aperture",
        "capstone virtio-net 6-GPA layout mismatch", "bad receive buffer", "runt transmit frame",
        "bad transmit descriptor", "virtio-gpu descriptor out of DMA aperture", "bad virtio-gpu descriptor chain",
        "bad virtio-input descriptor", "bad virtio-input avail ring", "invalid register access",
        "reset worker drain timeout"};
    static const char *const why_str[9] = {
        "", "guest poweroff", "guest halted on NMI", "guest reported failure", "invalid KVM_EXIT_IO",
        "script ended while the guest waited for input", "unhandled or invalid MMIO access",
        "guest triple fault", "unexpected KVM exit"};
    u8 st[144] = {0}, vtpm_a[40] = {0};
    uint64_t io[12] = {kind, a0, a1, a2, 0, 0, 0, 0, 0, 0, 0, 0};
    pthread_mutex_t *mtx[8] = {&vdevs[0].lock, &vdevs[1].lock, &vdevs[2].lock, &vdevs[3].lock,
                               &vtpm_lock, &flr_lock, &com1_lock, &afs_cut_lock};
    for (;;) {
        u8 *mem = st;
        i64 ml = 0;
        switch (io[11]) {
        case 1:
        case 2:
        case 3:
        case 4:
            mem = (u8 *)&vdevs[io[11] - 1].r;
            ml = sizeof(VdevRegs);
            break;
        case 5:
            mem = (u8 *)&opt;
            ml = sizeof opt;
            break;
        case 6:
        case 7:
            mem = blk_c[io[11] - 6];
            ml = 160;
            break;
        case 8:
            mem = net_c;
            ml = 128;
            break;
        case 9:
            mem = gpu_c;
            ml = 320;
            break;
        case 10:
            mem = inp_c;
            ml = sizeof inp_c;
            break;
        case 11:
            mem = (u8 *)(uintptr_t)vm.a.run[a0];
            ml = 96;
            break;
        case 12:
            mem = flr_vtpm_st;
            ml = sizeof flr_vtpm_st;
            break;
        case 13:
            mem = vtpm_a;
            ml = sizeof vtpm_a;
            break;
        case 14:
            mem = afs_cut;
            ml = sizeof afs_cut;
            break;
        }
        i64 act = vmm_fsm_step(st, sizeof st, (u8 *)io, sizeof io, mem, ml);
        if (act == 0) return (i64)io[0];
        if (act == 15) continue;
        switch (act) {
        case 1:
            if (io[1]) pthread_mutex_lock(mtx[io[0]]);
            else pthread_mutex_unlock(mtx[io[0]]);
            break;
        case 2: {
            pthread_cond_t *cv = (io[0] == 0) ? &blk_cond : &vdevs[io[0] - 1].drain_cond;
            pthread_mutex_t *m = (io[0] == 0) ? &vdevs[0].lock : &vdevs[io[0] - 1].lock;
            if (io[1] == 0) pthread_cond_signal(cv);
            else if (io[1] == 1) pthread_cond_broadcast(cv);
            else if (io[1] == 2) pthread_cond_wait(cv, m);
            else {
                struct timespec ts;
                timespec_add_ms(&ts, (long)io[2]);
                io[6] = (uint64_t)pthread_cond_timedwait(cv, m, &ts);
            }
            break;
        }
        case 3:
            vmm_exec_leaf(io, vtpm_a);
            break;
        case 4:
            vd_complete(&vdevs[io[0]], (unsigned)io[1], (i64)io[2], (int)io[3]);
            break;
        case 5:
            vd_fault(&vdevs[io[0]], fault_str[io[1]]);
            break;
        case 6:
            if (io[0] == 0) io[6] = (uint64_t)atomic_load(&vm.stop);
            else if (io[0] == 1) io[6] = (uint64_t)atomic_load(&vdevs[io[1]].broken);
            else if (io[0] == 2) io[6] = (uint64_t)atomic_exchange(&once_flags[io[1]], 1);
            else if (io[0] == 3) io[6] = (uint64_t)atomic_load(&once_flags[io[1]]);
            else if (io[0] == 4) atomic_store(&once_flags[io[1]], (int)io[2]);
            else if (io[0] == 5) io[6] = vd_avail_idx(&vdevs[io[1]], (unsigned)io[2]);
            else if (io[0] == 6) {
                io[6] = __atomic_load_n(&vtpm_ctrl_start, __ATOMIC_ACQUIRE);
                io[7] = (uint64_t)__atomic_load_n(&vtpm_req_pending, __ATOMIC_ACQUIRE);
            } else if (io[0] == 7) {
                if (io[1] & 1) __atomic_store_n(&vtpm_ctrl_start, (uint32_t)io[2], __ATOMIC_RELEASE);
                if (io[1] & 2) __atomic_store_n(&vtpm_req_pending, (int)io[3], __ATOMIC_RELEASE);
            } else if (vm.a.vtpm_evt_fd >= 0) {
                uint64_t one = 1;
                ssize_t w = write(vm.a.vtpm_evt_fd, &one, sizeof one);
                (void)w;
            }
            break;
        case 7:
            if (io[0] == 0 || io[0] == 1) {
                u8 *c = blk_c[io[1]];
                uint64_t off = get64(c, 72) * 512ull, tot = get64(c, 80);
                ssize_t r = (io[0] == 0) ? pread(vm.a.disk_fd, c + 160, (size_t)tot, (off_t)off)
                                         : pwrite(vm.a.disk_fd, c + 160, (size_t)tot, (off_t)off);
                io[6] = (r != (ssize_t)tot) ? 1 : 0;
            } else if (io[0] == 2) {
                io[6] = (fdatasync(vm.a.disk_fd) != 0) ? 1 : 0;
            } else if (io[0] == 3 || io[0] == 4) {
                pthread_mutex_lock(&afs_cut_lock);
                if (io[0] == 3) {
                    u8 *c = blk_c[io[1]];
                    uint64_t off = get64(c, 72) * 512ull, tot = get64(c, 80);
                    i64 ok_l = (tot <= sizeof afs_cut_pre && pread(vm.a.disk_fd, afs_cut_pre, (size_t)tot, (off_t)off) == (ssize_t)tot) ? (i64)tot : -1;
                    vmm_afs_cut_op(afs_cut, sizeof afs_cut, 0, (i64)off, ok_l);
                } else {
                    vmm_afs_cut_op(afs_cut, sizeof afs_cut, 1, 0, 0);
                }
                pthread_mutex_unlock(&afs_cut_lock);
            } else {
                io[6] = (pwrite(vm.a.disk_fd, afs_cut_pre + io[1], 512, (off_t)(io[2] + io[1])) != 512) ? 1 : 0;
            }
            break;
        case 8:
            if (io[0] == 0) {
                (void)send(vm.a.net_fd, net_c + 2176 + VIRTIO_NET_HDR_SIZE, (size_t)get64(net_c, 112) - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT);
            } else if (io[0] == 1) {
                u8 d[2048];
                while (vm.a.net_fd >= 0 && recv(vm.a.net_fd, d, sizeof d, MSG_DONTWAIT) > 0) {}
            } else if (io[0] == 2) {
                struct pollfd p = {vm.a.net_fd, POLLIN, 0};
                io[6] = (uint64_t)poll(&p, 1, 20);
            } else {
                u8 f[2048];
                ssize_t r = recv(vm.a.net_fd, f, sizeof f, MSG_DONTWAIT);
                if (r > 0 && (size_t)r <= VD_FRAME_MAX) {
                    memcpy(net_c + 128, f, (size_t)r);
                    put32(net_c, 68, (uint32_t)r);
                    put32(net_c, 64, 1);
                    io[6] = (uint64_t)r;
                } else {
                    io[6] = 0;
                }
            }
            break;
        case 9:
            if (io[0] == 0) io[6] = now_ns();
            else if (io[0] == 1) usleep((useconds_t)io[1]);
            else {
                struct timespec ts = {0, (long)io[1]};
                nanosleep(&ts, NULL);
            }
            break;
        case 10:
            if (io[0] == 0) {
                vdevs[io[1]].active_workers += (int)(int64_t)io[2];
                io[6] = (uint64_t)vdevs[io[1]].active_workers;
            } else if (io[0] == 1) {
                if ((i64)io[1] >= 0) blk_kick = (int)io[1];
                if ((i64)io[2] != -2) blk_handoff = (int)(i64)io[2];
                io[6] = (uint64_t)blk_kick;
                io[7] = (uint64_t)(i64)blk_handoff;
            } else if (io[0] == 2) {
                vdevs[io[1]].requests += io[2];
                vdevs[io[1]].bytes += io[3];
            } else if (io[0] == 3) {
                if ((i64)io[1] >= 0) dump_vcpu((int)io[1], why_str[io[2]]);
                vm_finish((int)io[3], why_str[io[2]]);
            } else {
                io[6] = (gpu_ppm != NULL) ? 1 : 0;
            }
            break;
        case 11:
            if (io[0] == 0) {
                int rdy = (com1_spos < com1_slen);
                if (!rdy && vm.a.com1_inter) {
                    struct pollfd p = {STDIN_FILENO, POLLIN, 0};
                    char b[256];
                    ssize_t n = poll(&p, 1, 0) > 0 ? read(STDIN_FILENO, b, sizeof b) : 0;
                    char *s = n > 0 ? realloc(com1_script, com1_slen + (size_t)n) : NULL;
                    if (s) {
                        com1_script = s;
                        memcpy(s + com1_slen, b, (size_t)n);
                        com1_slen += (size_t)n;
                        rdy = 1;
                    }
                }
                u8 rxb = (rdy && com1_spos < com1_slen) ? (u8)com1_script[com1_spos] : 0;
                io[6] = ((uint64_t)rxb << 8) | (uint64_t)rdy;
            } else if (io[0] == 1) {
                ++com1_spos;
            } else {
                com1_flush((size_t)io[1], (int)io[2]);
            }
            break;
        }
    }
}

/* ---- Thin pthread entrypoints delegating to vmm_exec ---- */
static void *blk_thread(void *arg) {
    (void)arg;
    (void)vmm_exec(1, 0, 0, 0);
    return NULL;
}
static void *net_rx_thread(void *arg) {
    (void)arg;
    (void)vmm_exec(3, 0, 0, 0);
    return NULL;
}
static void *capstone_timer_thread(void *arg) {
    (void)arg;
    (void)vmm_exec(5, 0, 0, 0);
    return NULL;
}
static void *vcpu_main(void *arg) {
    int i = (int)(intptr_t)arg;
    if (opt.pin[i] >= 0) {
        cpu_set_t s;
        CPU_ZERO(&s);
        CPU_SET(opt.pin[i], &s);
        if (pthread_setaffinity_np(pthread_self(), sizeof s, &s) != 0) {
            fprintf(stderr, "kvm_unified: cannot pin to CPU %d\n", opt.pin[i]);
            exit(1);
        }
    }
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_SETMASK, NULL, &cur);
    sigdelset(&cur, SIGUSR1);
    union {
        struct kvm_signal_mask sm;
        u8 raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf = {.sm = {.len = 8}};
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vm.a.vcpu[i], KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
    pthread_barrier_wait(&vm.start);
    while (!atomic_load(&vm.stop)) {
        if (ioctl(vm.a.vcpu[i], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR && !atomic_load(&vm.stop)) {
                    struct timespec z = {0, 0};
                    (void)sigtimedwait(&kicks, NULL, &z);
                }
                continue;
            }
            fprintf(stderr, "kvm_unified: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
            vm_finish(1, "KVM_RUN failed");
            break;
        }
        (void)vmm_exec(6, (uint64_t)i, 0, 0);
    }
    return NULL;
}

/* ---- Thin main-thread lifecycle shims invoked from Pure-Alien kvm_unified_*.aln ---- */
int ku_vm_attach_and_spawn(const void *att_buf, const char *fp, const char *ft, const char *ppm, const char *pt) {
    vm.start_ns = now_ns();
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa = {.sa_handler = on_kick};
    sigaction(SIGUSR1, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_BLOCK, &kicks, NULL);
    memcpy(&vm.a, att_buf, sizeof vm.a);
    if (vm.a.ncpu < 1 || vm.a.ncpu > MAX_CPUS || !vm.a.opt_ptr) return 1;
    memcpy(&opt, (const void *)(uintptr_t)vm.a.opt_ptr, sizeof opt);
    vm.ram = (u8 *)(uintptr_t)vm.a.ram;
    pthread_mutex_init(&com1_lock, NULL);
    com1_script = (char *)(uintptr_t)vm.a.com1_ptr;
    com1_slen = (size_t)vm.a.com1_len;
    uint64_t cio[6] = {(uint64_t)-1, (uint64_t)(vm.a.com1_inter != 0), 0, 0, 0, 0};
    vmm_com1_step(com1_buf, sizeof com1_buf, com1_buf, 1, (u8 *)cio, sizeof cio);
    blk_handoff = -1;
    pthread_mutex_init(&flr_lock, NULL);
    put32(flr_vtpm_st, 12, vm.a.floor_svn);
    put32(flr_vtpm_st, 16, FLOOR_STATUS_OK);
    put32(flr_vtpm_st, 20, (uint32_t)(vm.a.floor_dir_fd >= 0));
    put32(flr_vtpm_st, 24, (uint32_t)(vm.a.vtpm_present != 0));
    if (vm.a.floor_dir_fd >= 0 && (!(flr_path = strdup(fp)) || !(flr_tmp = strdup(ft)))) return 1;
    if (vm.a.vtpm_present) {
        vmm_vtpm_init(vtpm_crb, sizeof vtpm_crb, vm.a.vtpm_inj_to);
        pthread_mutex_init(&vtpm_lock, NULL);
    }
    if (ppm && ppm[0] && (!(gpu_ppm = strdup(ppm)) || !(gpu_ppm_tmp = strdup(pt)))) return 1;
    static const char *const nm[4] = {"virtio-blk", "virtio-net", "virtio-gpu", "virtio-input"};
    static const int gsi[4] = {GSI_BLK, GSI_NET, GSI_GPU, GSI_INP};
    for (int k = 0; k < 4; ++k) {
        if (k == 0 && vm.a.disk_fd < 0) continue;
        pthread_mutex_init(&vdevs[k].lock, NULL);
        pthread_cond_init(&vdevs[k].drain_cond, NULL);
        vdevs[k].name = nm[k];
        vdevs[k].gsi = gsi[k];
        vmm_vd_lifecycle((u8 *)&vdevs[k].r, sizeof vdevs[k].r, k, opt.capstone != 0, k == 0 ? (i64)vm.a.disk_sectors : 0);
    }
    if (vm.a.disk_fd >= 0) pthread_cond_init(&blk_cond, NULL);
    memcpy(inp_c + 200, opt.inp_evs, sizeof opt.inp_evs);
    put32(inp_c, 456, 0);
    put64(inp_c, 464, ((uint64_t)(opt.capstone != 0) << 16) | (uint32_t)opt.inp_ev_cnt);
    vmm_inp_step((u8 *)&vdevs[3].r, sizeof vdevs[3].r, vm.ram, G_RAM_SIZE, inp_c, sizeof inp_c);
    if ((vm.a.disk_fd >= 0 && pthread_create(&vm.bt, NULL, blk_thread, NULL) != 0) ||
        pthread_create(&vm.rt, NULL, net_rx_thread, NULL) != 0 ||
        (opt.capstone && pthread_create(&vm.ct, NULL, capstone_timer_thread, NULL) != 0) ||
        pthread_barrier_init(&vm.start, NULL, (unsigned)vm.a.ncpu + 1) != 0)
        return perror("vmm_spawn"), 1;
    for (int i = 0; i < vm.a.ncpu; ++i)
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) return perror("vcpu"), 1;
    pthread_barrier_wait(&vm.start);
    return 0;
}
int ku_check_stop(int timed_out) {
    for (int k = 0; k < 4; ++k)
        if (atomic_load(&vdevs[k].broken)) vm_finish(1, vdevs[k].err);
    if (timed_out) vm_finish(1, "timeout");
    return (atomic_load_explicit(&vm.stop_ready, memory_order_acquire) ? 1 : 0) |
           ((vm.a.vtpm_present && __atomic_load_n(&vtpm_req_pending, __ATOMIC_ACQUIRE)) ? 2 : 0);
}
int ku_vm_finish_and_join(void *out_summary) {
    for (int i = 0; i < vm.a.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    if (!strcmp(vm.why, "timeout"))
        for (int i = 0; i < vm.a.ncpu; ++i) dump_vcpu(i, "at timeout");
    if (vm.bt) {
        pthread_mutex_lock(&vdevs[0].lock);
        pthread_cond_signal(&blk_cond);
        pthread_cond_broadcast(&vdevs[0].drain_cond);
        pthread_mutex_unlock(&vdevs[0].lock);
        pthread_join(vm.bt, NULL);
    }
    if (vm.ct) pthread_join(vm.ct, NULL);
    pthread_join(vm.rt, NULL);
    if (vm.a.vtpm_present) {
        pthread_mutex_destroy(&vtpm_lock);
        vm.a.vtpm_present = 0;
    }
    pthread_mutex_lock(&com1_lock);
    uint64_t cio[6] = {(uint64_t)-2, 0, 0, 0, 0, 0};
    vmm_com1_step(com1_buf, sizeof com1_buf, com1_buf, 1, (u8 *)cio, sizeof cio);
    com1_flush((size_t)cio[5], 0);
    pthread_mutex_unlock(&com1_lock);
    int code = atomic_load(&vm.exit_code);
    if (out_summary) {
        VmSummary s = {.stats = {code, (i64)vdevs[0].requests, (i64)vdevs[0].irqs, 0, 0,
                                 (i64)vdevs[1].irqs, atomic_load(&once_flags[4]), 0, 0}};
        vmm_fill_summary((u8 *)&s, sizeof s, gpu_c, sizeof gpu_c, net_c, sizeof net_c);
        snprintf(s.why, sizeof s.why, "%s", vm.why);
        memcpy(out_summary, &s, sizeof s);
    }
    return code;
}
