/* kvm_unified: thin C-ABI KVM/VirtIO/CRB runtime shims for the AlienOS unified kernel VMM.
 * CLI parsing, option marshalling, path derivation, ELF64/PVH validation, CAPSTONE-VTPM-V1
 * execution, host VirtIO-Net wire handling, exit telemetry, and event-loop orchestration live
 * in Pure Alien (kvm_unified_*.aln); VirtIO-MMIO, CRB MMIO, GPU 2D, Blk/Net/Input/FloorPort/
 * PVH/COM1/KVM state logic lives in MIR-verified Typed Alien-S leaves (kvm_unified_vmm_leaves.aln). */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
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

/* ---- Shared POSIX regular-file, lockfile, and atomic-write helpers (used by vTPM, FloorPort, ELF, GPU) ---- */
static int ku_read_file_ex(const char *path, uint64_t min_sz, uint64_t max_sz, int extra_flags,
                           void **out_ptr, i64 *out_len) {
    *out_ptr = NULL;
    *out_len = 0;
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY | extra_flags);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 0 ||
        (uint64_t)st.st_size < min_sz || (uint64_t)st.st_size > max_sz) {
        close(fd);
        return -2;
    }
    size_t want = (size_t)st.st_size, done = 0;
    u8 *buf = malloc(want + 1);
    while (buf && done < want) {
        ssize_t n = read(fd, buf + done, want - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        done += (size_t)n;
    }
    close(fd);
    if (!buf || done != want) {
        free(buf);
        return -3;
    }
    buf[want] = 0;
    *out_ptr = buf;
    *out_len = (i64)want;
    return 0;
}
static int ku_open_dir_lock(const char *lock_path, const char *dir_path, int *lock_fd, int *dir_fd) {
    int lfd = open(lock_path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600);
    struct stat lst;
    if (lfd < 0 || fstat(lfd, &lst) != 0 || !S_ISREG(lst.st_mode) || flock(lfd, LOCK_EX | LOCK_NB) != 0) {
        if (lfd >= 0) close(lfd);
        return -1;
    }
    int dfd = open(dir_path, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) {
        close(lfd);
        return -1;
    }
    *lock_fd = lfd;
    *dir_fd = dfd;
    return 0;
}
static int ku_atomic_write_file(const char *tmp_path, const char *dst_path, int dir_fd,
                                const void *buf, size_t len, int inj_dirsync) {
    (void)unlink(tmp_path);
    int fd = open(tmp_path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600);
    if (fd < 0) return -1;
    const u8 *p = (const u8 *)buf;
    size_t rem = len;
    while (rem > 0) {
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

#include "vmm_tpm.h"

#define EXIT_NO_KVM 77
#define VD_FRAME_MAX 1514u
#define VD_F_ACCEPTING 1u
#define VD_F_RESETTING 2u
#define VD_F_CAPSTONE 4u
#define VD_F_QUARANTINED 8u
#define MAX_INP_EVENTS 32
#define ELF_MAX_PHDRS 64
#define VGPU_PPM_SIZE (15 + VGPU_W * VGPU_H * 3)

/* ---- MIR-verified Typed Alien-S Host VMM leaf prototypes (kvm_unified_vmm_leaves.aln) ---- */
extern i64 vmm_vd_live(const u8 *vr, i64 vl, i64 qi, i64 broken);
extern i64 vmm_vd_pop_validate(u8 *vr, i64 vl, i64 qi, const u8 *ram, i64 rl, i64 avail_idx);
extern i64 vmm_vd_push_used_write(u8 *vr, i64 vl, i64 qi, u8 *ram, i64 rl, i64 id_len);
extern i64 vmm_vd_mmio_read(const u8 *vr, i64 vl, i64 off);
extern i64 vmm_vd_mmio_write(u8 *vr, i64 vl, i64 off, i64 val, i64 broken);
extern i64 vmm_vd_lifecycle(u8 *vr, i64 vl, i64 op_kind, i64 cap, i64 arg);
extern i64 vmm_gpu_exec_cmd(const u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *gs, i64 gl);
extern i64 vmm_gpu_blit_2d(u8 *sc, i64 sl, const u8 *ram, i64 rl, const u8 *gs, i64 gl);
extern i64 vmm_gpu_pack_ppm_rgb(const u8 *px, i64 pl, u8 *out, i64 ol);
extern i64 vmm_gpu_flush_op(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *gs, i64 gl);
extern i64 vmm_blk_parse_chain(const u8 *vr, i64 vl, const u8 *ram, i64 rl, u8 *out, i64 ol);
extern i64 vmm_blk_peek_inline(const u8 *vr, i64 vl, const u8 *ram, i64 rl, i64 aidx, i64 brk);
extern i64 vmm_blk_xfer_ram(const u8 *m, i64 ml, u8 *ram, i64 rl, u8 *buf, i64 bl);
extern i64 vmm_blk_io_plan(const u8 *m, i64 ml, i64 secs, i64 fl);
extern i64 vmm_blk_complete(u8 *vr, i64 vl, u8 *ram, i64 rl, const u8 *m, i64 ml);
extern i64 vmm_afs_cut_op(u8 *st, i64 sl, i64 op, i64 a0, i64 a1);
extern i64 vmm_afs_cut_apply(i64 mask, i64 clen, u8 *offs, i64 ol);
extern i64 vmm_net_rx_prep(const u8 *vr, i64 vl, u8 *ram, i64 rl, i64 head, i64 plen);
extern i64 vmm_net_tx_parse(const u8 *vr, i64 vl, const u8 *ram, i64 rl, u8 *buf, i64 bl);
extern i64 vmm_net_ctrl(u8 *vr, i64 vl, u8 *ram, i64 rl, u8 *ns, i64 nl);
extern i64 vmm_inp_ctrl(u8 *st, i64 sl, const u8 *evs, i64 el, i64 op_a0, i64 a1);
extern i64 vmm_inp_pack_event(const u8 *vr, i64 vl, u8 *ram, i64 rl, i64 head, i64 ev);
extern i64 vmm_floor_mmio_op(u8 *buf, i64 bl, i64 off, i64 wr, i64 nsvn, i64 st_svn);
extern i64 vmm_build_pvh_start_info(u8 *ram, i64 rl, const u8 *o, i64 ol, const u8 *kp, i64 kl);
extern i64 vmm_com1_read_reg(u8 *cr, i64 cl, i64 reg_rx, i64 now);
extern i64 vmm_com1_write_byte(u8 *cr, i64 cl, u8 *line, i64 ll, i64 reg_ch);
extern i64 vmm_io_bounds_ok(i64 dir_sz, i64 cnt, i64 doff, i64 hdr_sz, i64 run_sz);
extern i64 vmm_io_classify(i64 pds, i64 cnt, i64 val, i64 afs);
extern i64 vmm_mmio_route(i64 addr);
extern i64 vmm_cpuid_patch(u8 *ent, i64 el, i64 nent, i64 mode, i64 arg);
extern i64 vmm_bsp_sregs_init(u8 *sr, i64 sl);
extern i64 vmm_timer_op(u8 *dl, i64 dl_len, i64 now, i64 active, i64 deadline);
extern i64 vmm_elf_copy(u8 *ram, i64 rl, const u8 *img, i64 il, const u8 *plan, i64 pl);

/* ---- Fixed-layout ABI structs locked against kvm_unified_vmm_leaves.aln & kvm_unified_main.aln ---- */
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
    uint64_t res_pa[4];
    uint32_t res_len[4], res_w[4], res_h[4], scanout_res, flush_op;
    uint64_t hcfg_tmp, now_tmp, start_tmp, resp_gpa;
    uint32_t out_used, out_rtype, flush_rid, blit_rid;
    uint32_t blit_rx, blit_ry, blit_rw, blit_rh, blit_stride, broken_tmp;
    uint64_t blit_src_pa, flushes, b1_wall_ns, stall_resp_gpa, stall_deadline_ns, stall_gen;
    uint32_t seen_client_flush, b1_logged, stall_pending, stall_head, stall_used, stall_rtype;
} GpuState;
typedef struct {
    uint64_t addr[4];
    uint32_t len[4];
    uint16_t fl[4];
    uint32_t head, n, type, comp_flags;
    uint64_t sector, total, req_gen, dma_lo, dma_hi;
} BlkReqMeta;
typedef struct {
    uint64_t tx, rx, drops, tx_hold_deadline_ns, tx_hold_gen;
    uint32_t tx_hold_pending, tx_hold_head, broken_tmp, ctrl_op;
} NetState;
typedef struct {
    uint16_t type, code;
    uint32_t val;
} InpEv;
typedef struct {
    int32_t ngroups, next_ev, armed_end, next_group;
    int32_t client_flushed, timer_active, overflow_armed, overflow_burst_rem;
    uint64_t timer_deadline_ns, delivered;
    int32_t group_end[MAX_INP_EVENTS];
    uint64_t cur_ev, fallback_ev;
    uint32_t pending, capstone;
} InpState;
typedef struct {
    uint64_t eof_since_ns;
    u8 lcr, dll, dlm, ier, scr, interactive, _pad[2];
    uint32_t line_len, _pad2;
} Com1Regs;
typedef struct {
    int32_t cpus, net_echo, timeout, quiet, blk_delay_ms, mask_smap, mask_umip, capstone;
    int32_t inject_blk_stall_ms, inject_stale_blk_worker, input_delay_ms, tab_delay_ms;
    int32_t inject_gpu_stall_ms, inject_inp_overflow, net_udp_peer, inject_net_tx_hold;
    int32_t afs_sector_model, inp_ev_cnt, pin[MAX_CPUS];
    uint64_t capstone_test_id;
    InpEv inp_evs[MAX_INP_EVENTS];
    uint64_t tsc_khz, bi_flags, floor_init_svn, _pvh_pad;
    u8 captest[64];
} OptScalars;
typedef struct {
    uint64_t entry, size, nspans;
    u8 sha256[32];
    uint64_t spans[ELF_MAX_PHDRS][3];
} KimgPlan;
typedef struct {
    uint64_t off, len;
    uint32_t pending, violations, applied, _pad;
} AfsCutState;
typedef struct {
    i64 stats[9];
    char why[256];
} VmSummary;

_Static_assert(sizeof(Vq) == 40 && offsetof(Vq, num) == 24 && offsetof(Vq, last_avail) == 32, "Vq");
_Static_assert(sizeof(VdevRegs) == 160 && offsetof(VdevRegs, flags) == 28 && offsetof(VdevRegs, reset_gen) == 48 &&
               offsetof(VdevRegs, dma_lo) == 56 && offsetof(VdevRegs, config) == 72 && offsetof(VdevRegs, q) == 80,
               "VdevRegs");
_Static_assert(sizeof(GpuState) == 232 && offsetof(GpuState, flush_op) == 84 && offsetof(GpuState, resp_gpa) == 112 &&
               offsetof(GpuState, broken_tmp) == 156 && offsetof(GpuState, flushes) == 168 &&
               offsetof(GpuState, stall_pending) == 216, "GpuState");
_Static_assert(sizeof(BlkReqMeta) == 112 && offsetof(BlkReqMeta, head) == 56 && offsetof(BlkReqMeta, comp_flags) == 68 &&
               offsetof(BlkReqMeta, dma_lo) == 96, "BlkReqMeta");
_Static_assert(sizeof(NetState) == 56 && offsetof(NetState, tx_hold_gen) == 32 &&
               offsetof(NetState, tx_hold_pending) == 40 && offsetof(NetState, broken_tmp) == 48, "NetState");
_Static_assert(sizeof(InpEv) == 8 && offsetof(InpEv, code) == 2 && offsetof(InpEv, val) == 4, "InpEv");
_Static_assert(sizeof(InpState) == 200 && offsetof(InpState, group_end) == 48 && offsetof(InpState, cur_ev) == 176 &&
               offsetof(InpState, fallback_ev) == 184 && offsetof(InpState, capstone) == 196, "InpState");
_Static_assert(sizeof(Com1Regs) == 24 && offsetof(Com1Regs, lcr) == 8 && offsetof(Com1Regs, interactive) == 13 &&
               offsetof(Com1Regs, line_len) == 16, "Com1Regs");
_Static_assert(sizeof(OptScalars) == 448 && offsetof(OptScalars, pin) == 72 &&
               offsetof(OptScalars, capstone_test_id) == 88 && offsetof(OptScalars, inp_evs) == 96 &&
               offsetof(OptScalars, tsc_khz) == 352 && offsetof(OptScalars, captest) == 384, "OptScalars");
_Static_assert(sizeof(KimgPlan) == 1592 && offsetof(KimgPlan, sha256) == 24 && offsetof(KimgPlan, spans) == 56,
               "KimgPlan");
_Static_assert(sizeof(AfsCutState) == 32 && offsetof(AfsCutState, pending) == 16 &&
               offsetof(AfsCutState, violations) == 20 && offsetof(AfsCutState, applied) == 24, "AfsCutState");
_Static_assert(sizeof(VmSummary) == 328 && offsetof(VmSummary, why) == 72, "VmSummary");
_Static_assert(sizeof(struct boot_info_cap) == 88 && offsetof(struct boot_info_cap, kernel_sha256) == 24 &&
               offsetof(struct boot_info_cap, floor_init_svn) == 64, "boot_info_cap");
_Static_assert(sizeof(struct kvm_cpuid_entry2) == 40 && offsetof(struct kvm_cpuid_entry2, ebx) == 16 &&
               offsetof(struct kvm_cpuid_entry2, edx) == 24, "kvm_cpuid_entry2");
_Static_assert(sizeof(struct kvm_segment) == 24 && offsetof(struct kvm_segment, selector) == 12 &&
               sizeof(struct kvm_sregs) == 312 && offsetof(struct kvm_sregs, tr) == 144 &&
               offsetof(struct kvm_sregs, cr0) == 224 && offsetof(struct kvm_sregs, efer) == 264, "kvm_sregs");

/* ---- Runtime device and VM structs ---- */
typedef struct Vdev Vdev;
struct Vdev {
    VdevRegs r;
    pthread_mutex_t lock;
    pthread_cond_t drain_cond;
    const char *name;
    int active_workers, vmfd, gsi;
    u8 *ram;
    void (*notify)(Vdev *v, unsigned q);
    void (*reset)(Vdev *v);
    atomic_int broken;
    char err[160];
    uint64_t irqs, requests, bytes;
};
typedef struct {
    pthread_mutex_t lock;
    int present, lock_fd, dir_fd;
    uint32_t cur_svn, status;
    char *path, *tmp_path;
} FloorDev;
typedef struct {
    pthread_mutex_t lock;
    Com1Regs r;
    char *script;
    size_t script_len, script_pos;
    int quiet;
    u8 line[512];
} Com1;
typedef struct {
    int kvm, vm, ncpu, stop_evt_fd, host_net_fd, vcpu[MAX_CPUS];
    struct kvm_run *run[MAX_CPUS];
    size_t run_size;
    pthread_t thread[MAX_CPUS], bt, rt, ct;
    pthread_barrier_t start;
    u8 *ram;
    uint64_t tsc_khz, start_ns;
    atomic_int stop, stop_ready, exit_code;
    char why[256];
} Vm;
typedef struct {
    BlkReqMeta m;
    u8 *buf;
    u8 stack_buf[32768];
} BlkReq;
typedef struct {
    Vdev dev;
    int fd, kick, has_handoff;
    uint64_t sectors;
    pthread_cond_t cond;
    BlkReq handoff;
    u8 inline_read_buf[G_DMA_STAGE_LEN];
} Blk;
typedef struct {
    Vdev dev;
    NetState st;
    int fd, have;
    size_t pend_len;
    u8 pend[2048];
} Net;
typedef struct {
    Vdev dev;
    GpuState st;
    uint32_t scanout[VGPU_W * VGPU_H];
    char *ppm_path, *ppm_tmp;
} Gpu;
typedef struct {
    Vdev dev;
    InpState st;
} Inp;

static Vm vm;
static Com1 com1;
static OptScalars opt;
static Blk blk;
static Net net;
static Gpu gpu;
static Inp inp;
static FloorDev floor_dev;
static u8 *kimg_raw;
static KimgPlan kimg_plan;
static atomic_int stall_injected, stale_worker_injected, gpu_stall_injected, net_tx_hold_injected, net_gpa_checked;
static uint64_t vm_main_start_ns;

static void timespec_add_ms(struct timespec *ts, long ms) {
    clock_gettime(CLOCK_REALTIME, ts);
    ts->tv_nsec += ms * 1000000L;
    if (ts->tv_nsec >= 1000000000L) {
        ts->tv_sec += ts->tv_nsec / 1000000000L;
        ts->tv_nsec %= 1000000000L;
    }
}

/* ---- Thin VirtIO-MMIO v2 transport wrappers (backed by kvm_unified_vmm_leaves.aln) ---- */
static void vd_raise_irq_locked(Vdev *v, uint32_t isr_bit) {
    v->r.isr |= isr_bit;
    struct kvm_irq_level hi = {.irq = (uint32_t)v->gsi, .level = 1}, lo = {.irq = (uint32_t)v->gsi, .level = 0};
    if (ioctl(v->vmfd, KVM_IRQ_LINE, &hi) != 0 || ioctl(v->vmfd, KVM_IRQ_LINE, &lo) != 0) {
        if (!atomic_exchange(&v->broken, 1)) snprintf(v->err, sizeof v->err, "%s: KVM_IRQ_LINE failed", v->name);
        return;
    }
    ++v->irqs;
}
static void vd_fault(Vdev *v, const char *why) {
    if (v->r.flags & VD_F_CAPSTONE) {
        v->r.flags = (v->r.flags | VD_F_QUARANTINED) & ~VD_F_ACCEPTING;
        v->r.status |= VD_S_NEEDS_RESET;
        snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
        vd_raise_irq_locked(v, 2u);
    } else if (!atomic_exchange(&v->broken, 1)) {
        snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
    }
}
static int vd_live(Vdev *v, unsigned qi) {
    return (int)vmm_vd_live((const u8 *)&v->r, sizeof v->r, (i64)qi, atomic_load(&v->broken));
}
static void vd_interrupt(Vdev *v) { vd_raise_irq_locked(v, 1u); }
static int vd_pop(Vdev *v, unsigned qi) {
    uint16_t idx = __atomic_load_n((const uint16_t *)(v->ram + v->r.q[qi].avail + 2), __ATOMIC_ACQUIRE);
    i64 h = vmm_vd_pop_validate((u8 *)&v->r, sizeof v->r, (i64)qi, v->ram, G_RAM_SIZE, idx);
    if (h == -2 || h == -3) {
        vd_fault(v, h == -2 ? "avail index ran past the ring" : "avail ring names an out-of-range descriptor");
        return -1;
    }
    return (int)h;
}
static void vd_complete_irq(Vdev *v, unsigned qi, i64 nui) {
    if (nui < 0) return;
    __atomic_store_n((uint16_t *)(v->ram + v->r.q[qi].used + 2), (uint16_t)nui, __ATOMIC_RELEASE);
    vd_interrupt(v);
}
static void vd_push_used(Vdev *v, unsigned qi, uint32_t id, uint32_t len) {
    i64 nui = vmm_vd_push_used_write((u8 *)&v->r, sizeof v->r, (i64)qi, v->ram, G_RAM_SIZE,
                                     (i64)(((uint64_t)id << 32) | len));
    if (nui >= 0) __atomic_store_n((uint16_t *)(v->ram + v->r.q[qi].used + 2), (uint16_t)nui, __ATOMIC_RELEASE);
}
static void vd_reset(Vdev *v) {
    v->r.flags = (v->r.flags | VD_F_RESETTING) & ~VD_F_ACCEPTING;
    ++v->r.reset_gen;
    if ((v->r.flags & VD_F_CAPSTONE) && v->active_workers > 0) {
        struct timespec dl;
        timespec_add_ms(&dl, 500);
        while (v->active_workers > 0)
            if (pthread_cond_timedwait(&v->drain_cond, &v->lock, &dl) == ETIMEDOUT) break;
    }
    int timed_out = (v->r.flags & VD_F_CAPSTONE) && v->active_workers > 0;
    vmm_vd_lifecycle((u8 *)&v->r, sizeof v->r, 4, 0, timed_out);
    if (v->reset) v->reset(v);
    if (timed_out) vd_fault(v, "reset worker drain timeout");
    v->r.flags &= ~VD_F_RESETTING;
}
static int vd_mmio(Vdev *v, uint64_t off, int is_write, u8 *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_VDEV_MMIO_SIZE) return -1;
    pthread_mutex_lock(&v->lock);
    int rc = 0;
    if (is_write) {
        uint32_t val;
        memcpy(&val, data, 4);
        i64 act = vmm_vd_mmio_write((u8 *)&v->r, sizeof v->r, (i64)off, val, atomic_load(&v->broken));
        if (act == 1) v->notify(v, val);
        else if (act == 2) vd_reset(v);
        else if (act < 0) {
            rc = -1;
            vd_fault(v, "invalid register access");
        }
    } else {
        uint32_t val = (uint32_t)vmm_vd_mmio_read((const u8 *)&v->r, sizeof v->r, (i64)off);
        memcpy(data, &val, 4);
    }
    int keep = (v->r.flags & VD_F_CAPSTONE) != 0;
    pthread_mutex_unlock(&v->lock);
    return (rc && keep) ? 0 : rc;
}

/* ---- Core runtime helpers ---- */
static void on_kick(int sig) { (void)sig; }
static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}
static void vm_finish(int code, const char *why) {
    if (atomic_exchange(&vm.stop, 1)) return;
    atomic_store(&vm.exit_code, code);
    snprintf(vm.why, sizeof vm.why, "%s", why);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.run[i]) __atomic_store_n(&vm.run[i]->immediate_exit, 1, __ATOMIC_RELEASE);
    for (int i = 0; i < vm.ncpu; ++i)
        if (vm.thread[i]) pthread_kill(vm.thread[i], SIGUSR1);
    atomic_store_explicit(&vm.stop_ready, 1, memory_order_release);
    if (vm.stop_evt_fd >= 0) {
        uint64_t one = 1;
        ssize_t wr = write(vm.stop_evt_fd, &one, sizeof one);
        (void)wr;
    }
}
static void pin_self(int cpu) {
    if (cpu < 0) return;
    cpu_set_t s;
    CPU_ZERO(&s);
    CPU_SET(cpu, &s);
    if (pthread_setaffinity_np(pthread_self(), sizeof s, &s) != 0) {
        fprintf(stderr, "kvm_unified: cannot pin to CPU %d\n", cpu);
        exit(1);
    }
}

/* ---- Pre-validated ELF64 staging & PVH boot info ---- */
int ku_read_reg_file(const char *path, uint64_t min_sz, uint64_t max_sz, void **out_ptr, i64 *out_len) {
    return ku_read_file_ex(path, min_sz, max_sz, 0, out_ptr, out_len);
}
void ku_free_buf(void *p) { free(p); }
void ku_kimg_stage(void *img, const void *plan, uint64_t plen) {
    free(kimg_raw);
    kimg_raw = (u8 *)img;
    memset(&kimg_plan, 0, sizeof kimg_plan);
    if (plan && plen <= sizeof kimg_plan) memcpy(&kimg_plan, plan, (size_t)plen);
}
static void write_start_info(void) {
    opt.tsc_khz = vm.tsc_khz;
    opt.bi_flags = G_BOOT_INFO_FLAG_CAPSTONE |
                   (g_vtpm.present ? G_BOOT_INFO_FLAG_TPM : (floor_dev.present ? G_BOOT_INFO_FLAG_FLOOR : 0u));
    opt.floor_init_svn = floor_dev.present ? (uint64_t)floor_dev.cur_svn : 0ull;
    if (vmm_build_pvh_start_info(vm.ram, G_RAM_SIZE, (const u8 *)&opt, sizeof opt,
                                 (const u8 *)&kimg_plan, sizeof kimg_plan) < 0) {
        fprintf(stderr, "kvm_unified: failed to build PVH start_info\n");
        _exit(1);
    }
}

/* ---- COM1 16550 UART ---- */
static void com1_flush_locked(int nl) {
    if (!com1.quiet && (com1.r.line_len > 0 || nl)) {
        flockfile(stdout);
        if (com1.r.line_len) fwrite(com1.line, 1, com1.r.line_len, stdout);
        if (nl) fputc('\n', stdout);
        fflush(stdout);
        funlockfile(stdout);
    }
    com1.r.line_len = 0;
}
static int com1_rx_ready(void) {
    if (com1.script_pos < com1.script_len) return 1;
    if (!com1.r.interactive) return 0;
    struct pollfd p = {STDIN_FILENO, POLLIN, 0};
    char buf[256];
    ssize_t n = poll(&p, 1, 0) > 0 ? read(STDIN_FILENO, buf, sizeof buf) : 0;
    if (n <= 0) return 0;
    char *s = realloc(com1.script, com1.script_len + (size_t)n);
    if (!s) return 0;
    com1.script = s;
    memcpy(s + com1.script_len, buf, (size_t)n);
    com1.script_len += (size_t)n;
    return 1;
}
static int com1_io(uint16_t port, int out, u8 *data, uint32_t size, uint32_t count) {
    unsigned reg = port - 0x3f8u;
    int eof = 0, idle = 0;
    pthread_mutex_lock(&com1.lock);
    for (uint32_t i = 0; i < count && !eof; ++i) {
        u8 *d = data + (size_t)i * size;
        if (!out) {
            int rdy = ((reg == 0 && !(com1.r.lcr & 0x80)) || reg == 5) ? com1_rx_ready() : 0;
            u8 rxb = (rdy && com1.script_pos < com1.script_len) ? (u8)com1.script[com1.script_pos] : 0;
            i64 r = vmm_com1_read_reg((u8 *)&com1.r, sizeof com1.r,
                                      ((i64)rxb << 8) | ((i64)rdy << 3) | reg, (i64)now_ns());
            if (r & 256) ++com1.script_pos;
            if (r & 512) eof = 1;
            if (r & 1024) idle = 1;
            memset(d, 0, size);
            d[0] = (u8)(r & 0xff);
        } else {
            if (reg == 0 && !(com1.r.lcr & 0x80) && com1.r.line_len + 1 >= sizeof com1.line) com1_flush_locked(0);
            i64 act = vmm_com1_write_byte((u8 *)&com1.r, sizeof com1.r, com1.line, sizeof com1.line, ((i64)d[0] << 8) | reg);
            if (act == 1 || act == 2) com1_flush_locked(act == 2);
        }
    }
    pthread_mutex_unlock(&com1.lock);
    if (idle) usleep(200);
    return eof ? -1 : 0;
}

/* ---- Test-only AlienFS volatile/durable 512 B sector model (--afs-sector-model) ---- */
static pthread_mutex_t afs_cut_lock = PTHREAD_MUTEX_INITIALIZER;
static u8 afs_cut_pre[4096];
static AfsCutState afs_cut;

static void afs_cut_note_write(int fd, uint64_t off, uint64_t len) {
    pthread_mutex_lock(&afs_cut_lock);
    i64 ok_len = (len <= sizeof afs_cut_pre && pread(fd, afs_cut_pre, (size_t)len, (off_t)off) == (ssize_t)len)
                     ? (i64)len
                     : -1;
    vmm_afs_cut_op((u8 *)&afs_cut, sizeof afs_cut, 0, (i64)off, ok_len);
    pthread_mutex_unlock(&afs_cut_lock);
}
static void afs_cut_apply(int fd, uint32_t mask) {
    pthread_mutex_lock(&afs_cut_lock);
    if (afs_cut.pending) {
        uint32_t offs[8];
        i64 cnt = vmm_afs_cut_apply(mask, (i64)afs_cut.len, (u8 *)offs, sizeof offs), errs = 0;
        for (i64 i = 0; i < cnt; ++i)
            if (pwrite(fd, afs_cut_pre + offs[i], 512, (off_t)(afs_cut.off + offs[i])) != 512) ++errs;
        if (fdatasync(fd) != 0) ++errs;
        vmm_afs_cut_op((u8 *)&afs_cut, sizeof afs_cut, 3, errs, 0);
    }
    pthread_mutex_unlock(&afs_cut_lock);
}

/* ---- VirtIO-Blk device ---- */
static void blk_free_buf(BlkReq *r) {
    if (r->buf && r->buf != r->stack_buf && r->buf != blk.inline_read_buf) free(r->buf);
    r->buf = NULL;
}
static void blk_move_req(BlkReq *dst, BlkReq *src) {
    dst->m = src->m;
    dst->buf = src->buf;
    if (src->buf == src->stack_buf) {
        memcpy(dst->stack_buf, src->stack_buf, (size_t)src->m.total);
        dst->buf = dst->stack_buf;
    }
    src->buf = NULL;
}
static void blk_reset(Vdev *v) {
    Blk *b = (Blk *)v;
    if (b->has_handoff) {
        blk_free_buf(&b->handoff);
        b->has_handoff = 0;
    }
}
static int blk_take_req_locked(Blk *b, BlkReq *r, int allow_inline_read) {
    int head = vd_pop(&b->dev, 0);
    if (head < 0) return 0;
    memset(&r->m, 0, sizeof r->m);
    r->buf = NULL;
    r->m.head = (uint32_t)head;
    if (vmm_blk_parse_chain((const u8 *)&b->dev.r, sizeof b->dev.r, b->dev.ram, G_RAM_SIZE,
                            (u8 *)&r->m, sizeof r->m) != 0)
        goto bad;
    if (r->m.type == 0 || r->m.type == 1) {
        if (r->m.total <= sizeof r->stack_buf) r->buf = r->stack_buf;
        else if (allow_inline_read && r->m.type == 0 && r->m.total <= sizeof b->inline_read_buf)
            r->buf = b->inline_read_buf;
        else r->buf = malloc((size_t)r->m.total);
        if (!r->buf) goto bad;
        if (r->m.type == 1 && vmm_blk_xfer_ram((const u8 *)&r->m, sizeof r->m, b->dev.ram, G_RAM_SIZE,
                                               r->buf, (i64)r->m.total) != 0) {
            blk_free_buf(r);
            goto bad;
        }
    }
    return 1;
bad:
    vd_fault(&b->dev, "malformed block request");
    return -1;
}
static void blk_exec_one_locked(BlkReq *req) {
    ++blk.dev.active_workers;
    pthread_mutex_unlock(&blk.dev.lock);
    int r3 = opt.capstone && req->m.sector >= 8208ull;
    if (opt.blk_delay_ms > 0) usleep((useconds_t)opt.blk_delay_ms * 1000);
    if (r3 && opt.inject_blk_stall_ms > 0 && !atomic_exchange(&stall_injected, 1))
        usleep((useconds_t)opt.inject_blk_stall_ms * 1000);
    if (r3 && opt.inject_stale_blk_worker && !atomic_exchange(&stale_worker_injected, 1)) {
        uint64_t t0 = now_ns();
        while (!atomic_load(&vm.stop) && now_ns() - t0 < 500000000ull) {
            pthread_mutex_lock(&blk.dev.lock);
            int changed = blk.dev.r.reset_gen != req->m.req_gen;
            pthread_mutex_unlock(&blk.dev.lock);
            if (changed) break;
            usleep(1000);
        }
    }
    int skip_io = 0;
    if (req->m.type == 1 || req->m.type == VIRTIO_BLK_T_FLUSH) {
        pthread_mutex_lock(&blk.dev.lock);
        skip_io = req->m.req_gen != blk.dev.r.reset_gen || (blk.dev.r.flags & VD_F_QUARANTINED) != 0;
        pthread_mutex_unlock(&blk.dev.lock);
    }
    i64 plan = vmm_blk_io_plan((const u8 *)&req->m, sizeof req->m, (i64)blk.sectors,
                               (opt.capstone != 0) | ((opt.afs_sector_model != 0) << 1) | (skip_io << 2));
    uint32_t st = (uint32_t)((plan >> 2) & 3);
    int op = (int)(plan & 3);
    if (op == 0 || op == 1) {
        uint64_t off = req->m.sector * 512ull;
        if (plan & 16) afs_cut_note_write(blk.fd, off, req->m.total);
        if ((op == 0 ? pread(blk.fd, req->buf, (size_t)req->m.total, (off_t)off)
                     : pwrite(blk.fd, req->buf, (size_t)req->m.total, (off_t)off)) != (ssize_t)req->m.total)
            st = 1;
    } else if (op == 2) {
        if (fdatasync(blk.fd) != 0) st = 1;
        else if (opt.afs_sector_model) {
            pthread_mutex_lock(&afs_cut_lock);
            vmm_afs_cut_op((u8 *)&afs_cut, sizeof afs_cut, 1, 0, 0);
            pthread_mutex_unlock(&afs_cut_lock);
        }
    }

    pthread_mutex_lock(&blk.dev.lock);
    if (--blk.dev.active_workers == 0) pthread_cond_broadcast(&blk.dev.drain_cond);
    req->m.comp_flags = st | ((uint32_t)(atomic_load(&blk.dev.broken) != 0) << 8);
    i64 nui = vmm_blk_complete((u8 *)&blk.dev.r, sizeof blk.dev.r, blk.dev.ram, G_RAM_SIZE,
                               (const u8 *)&req->m, sizeof req->m);
    if (nui >= 0 && req->m.type == 0 && st == 0 &&
        vmm_blk_xfer_ram((const u8 *)&req->m, sizeof req->m, blk.dev.ram, G_RAM_SIZE,
                         req->buf, (i64)req->m.total) != 0)
        nui = -1;
    if (nui >= 0) {
        ++blk.dev.requests;
        blk.dev.bytes += req->m.total;
        vd_complete_irq(&blk.dev, 0, nui);
    } else if (nui == -1) {
        vd_fault(&blk.dev, "block completion out of DMA aperture");
    }
    blk_free_buf(req);
}
static int blk_peek_inline_ok(Blk *b) {
    if (opt.blk_delay_ms || opt.inject_blk_stall_ms || opt.inject_stale_blk_worker ||
        b->dev.active_workers || b->has_handoff || !vd_live(&b->dev, 0))
        return 0;
    uint16_t idx = __atomic_load_n((const uint16_t *)(b->dev.ram + b->dev.r.q[0].avail + 2), __ATOMIC_ACQUIRE);
    return (int)vmm_blk_peek_inline((const u8 *)&b->dev.r, sizeof b->dev.r, b->dev.ram, G_RAM_SIZE,
                                    idx, atomic_load(&b->dev.broken));
}
static void blk_notify(Vdev *v, unsigned q) {
    (void)q;
    Blk *b = (Blk *)v;
    while (blk_peek_inline_ok(b)) {
        BlkReq req;
        int got = blk_take_req_locked(b, &req, 1);
        if (got <= 0) return;
        if (!(vmm_blk_io_plan((const u8 *)&req.m, sizeof req.m, (i64)b->sectors, 0) & 64)) {
            blk_move_req(&b->handoff, &req);
            b->has_handoff = 1;
            b->kick = 1;
            pthread_cond_signal(&b->cond);
            break;
        }
        blk_exec_one_locked(&req);
    }
    if (vd_live(&b->dev, 0) &&
        __atomic_load_n((const uint16_t *)(b->dev.ram + b->dev.r.q[0].avail + 2), __ATOMIC_ACQUIRE) !=
            b->dev.r.q[0].last_avail) {
        b->kick = 1;
        pthread_cond_signal(&b->cond);
    }
}
static void *blk_thread(void *arg) {
    (void)arg;
    pthread_mutex_lock(&blk.dev.lock);
    while (!atomic_load(&vm.stop)) {
        if (!blk.kick && !blk.has_handoff) {
            struct timespec ts;
            timespec_add_ms(&ts, 50);
            pthread_cond_timedwait(&blk.cond, &blk.dev.lock, &ts);
            continue;
        }
        blk.kick = 0;
        while (!atomic_load(&vm.stop)) {
            while (blk.dev.active_workers > 0 && !atomic_load(&vm.stop))
                pthread_cond_wait(&blk.dev.drain_cond, &blk.dev.lock);
            if (atomic_load(&vm.stop)) break;
            BlkReq req;
            if (blk.has_handoff) {
                blk_move_req(&req, &blk.handoff);
                blk.has_handoff = 0;
                blk_exec_one_locked(&req);
                continue;
            }
            if (!vd_live(&blk.dev, 0) || blk_take_req_locked(&blk, &req, 0) <= 0) break;
            blk_exec_one_locked(&req);
        }
    }
    blk_reset(&blk.dev);
    pthread_mutex_unlock(&blk.dev.lock);
    return NULL;
}

/* ---- VirtIO-Net device ---- */
static int net_deliver(Net *n) {
    if (!n->have || !vd_live(&n->dev, 0)) return 0;
    int head = vd_pop(&n->dev, 0);
    if (head < 0) return 0;
    i64 gpa = vmm_net_rx_prep((const u8 *)&n->dev.r, sizeof n->dev.r, n->dev.ram, G_RAM_SIZE, head, (i64)n->pend_len);
    if (gpa < 0) {
        vd_fault(&n->dev, "bad receive buffer");
        return 0;
    }
    memcpy(n->dev.ram + gpa + VIRTIO_NET_HDR_SIZE, n->pend, n->pend_len);
    vd_push_used(&n->dev, 0, (uint32_t)head, (uint32_t)(VIRTIO_NET_HDR_SIZE + n->pend_len));
    n->have = 0;
    ++n->st.rx;
    vd_interrupt(&n->dev);
    return 1;
}
static void net_tx(Net *n) {
    int head, sent = 0;
    while ((head = vd_pop(&n->dev, 1)) >= 0) {
        u8 buf[VIRTIO_NET_HDR_SIZE + VD_FRAME_MAX];
        uint32_t h32 = (uint32_t)head;
        memcpy(buf, &h32, 4);
        i64 total = vmm_net_tx_parse((const u8 *)&n->dev.r, sizeof n->dev.r, n->dev.ram, G_RAM_SIZE, buf, sizeof buf);
        if (total < 0) {
            vd_fault(&n->dev, total == -2 ? "runt transmit frame" : "bad transmit descriptor");
            return;
        }
        if (opt.capstone && opt.inject_net_tx_hold && !n->st.tx_hold_pending &&
            !atomic_exchange(&net_tx_hold_injected, 1)) {
            n->st.tx_hold_head = (uint32_t)head;
            n->st.tx_hold_deadline_ns = now_ns();
            n->st.ctrl_op = 1;
            vmm_net_ctrl((u8 *)&n->dev.r, sizeof n->dev.r, n->dev.ram, G_RAM_SIZE, (u8 *)&n->st, sizeof n->st);
            continue;
        }
        if (send(n->fd, buf + VIRTIO_NET_HDR_SIZE, (size_t)total - VIRTIO_NET_HDR_SIZE, MSG_DONTWAIT) < 0) ++n->st.drops;
        vd_push_used(&n->dev, 1, (uint32_t)head, 0);
        ++n->st.tx;
        ++sent;
    }
    if (sent) vd_interrupt(&n->dev);
}
static void net_notify(Vdev *v, unsigned q) {
    Net *n = (Net *)v;
    if (opt.capstone && !atomic_load(&net_gpa_checked)) {
        n->st.ctrl_op = 0;
        if (!vmm_net_ctrl((u8 *)&v->r, sizeof v->r, v->ram, G_RAM_SIZE, (u8 *)&n->st, sizeof n->st)) {
            vd_fault(v, "capstone virtio-net 6-GPA layout mismatch");
            return;
        }
        atomic_store(&net_gpa_checked, 1);
    }
    if (q == 1) net_tx(n);
    else net_deliver(n);
}
static void net_reset(Vdev *v) {
    Net *n = (Net *)v;
    n->have = 0;
    n->st.tx_hold_pending = 0;
    u8 drain[2048];
    while (n->fd >= 0 && recv(n->fd, drain, sizeof drain, MSG_DONTWAIT) > 0) {}
}
static void *net_rx_thread(void *arg) {
    (void)arg;
    while (!atomic_load(&vm.stop)) {
        struct pollfd p = {net.fd, POLLIN, 0};
        pthread_mutex_lock(&net.dev.lock);
        if (net.have) net_deliver(&net);
        int have = net.have;
        pthread_mutex_unlock(&net.dev.lock);
        if (have) {
            usleep(200);
            continue;
        }
        if (poll(&p, 1, 20) <= 0) continue;
        u8 f[2048];
        pthread_mutex_lock(&net.dev.lock);
        ssize_t r = recv(net.fd, f, sizeof f, MSG_DONTWAIT);
        if (r > 0 && (size_t)r <= VD_FRAME_MAX) {
            memcpy(net.pend, f, (size_t)r);
            net.pend_len = (size_t)r;
            net.have = 1;
            net_deliver(&net);
        }
        pthread_mutex_unlock(&net.dev.lock);
    }
    return NULL;
}

/* ---- VirtIO-Input & VirtIO-GPU 2D + Capstone timer ---- */
static void inp_deliver(Inp *in) {
    if (!vd_live(&in->dev, 0)) return;
    int sent = 0;
    while (vmm_inp_ctrl((u8 *)&in->st, sizeof in->st, (const u8 *)opt.inp_evs, sizeof opt.inp_evs, 3, 0)) {
        int head = vd_pop(&in->dev, 0);
        if (head < 0) break;
        if (vmm_inp_pack_event((const u8 *)&in->dev.r, sizeof in->dev.r, in->dev.ram, G_RAM_SIZE,
                               head, (i64)in->st.cur_ev) != 0) {
            vd_fault(&in->dev, "bad virtio-input descriptor");
            return;
        }
        vmm_inp_ctrl((u8 *)&in->st, sizeof in->st, (const u8 *)opt.inp_evs, sizeof opt.inp_evs, 7, 0);
        vd_push_used(&in->dev, 0, (uint32_t)head, 8);
        ++sent;
    }
    if (sent) vd_interrupt(&in->dev);
}
static void inp_notify(Vdev *v, unsigned qi) {
    if (qi == 0) inp_deliver((Inp *)v);
}
static void inp_reset(Vdev *v) {
    Inp *in = (Inp *)v;
    i64 a0 = (((i64)(opt.capstone != 0) << 16) | (uint32_t)opt.inp_ev_cnt) << 2;
    vmm_inp_ctrl((u8 *)&in->st, sizeof in->st, (const u8 *)opt.inp_evs, sizeof opt.inp_evs, a0, 0);
}

static void gpu_notify(Vdev *v, unsigned qi) {
    Gpu *g = (Gpu *)v;
    if (qi != 0) return;
    int head, done = 0, need_ppm = 0;
    while ((head = vd_pop(v, 0)) >= 0) {
        g->st.broken_tmp = (uint32_t)head;
        i64 r = vmm_gpu_exec_cmd((const u8 *)&v->r, sizeof v->r, v->ram, G_RAM_SIZE, (u8 *)&g->st, sizeof g->st);
        if (r < 0) {
            vd_fault(v, r == -2 ? "virtio-gpu descriptor out of DMA aperture" : "bad virtio-gpu descriptor chain");
            return;
        }
        if (r == 1) {
            vmm_gpu_blit_2d((u8 *)g->scanout, sizeof g->scanout, v->ram, G_RAM_SIZE, (const u8 *)&g->st, sizeof g->st);
        } else if (r == 2) {
            if (g->ppm_path) need_ppm = 1;
            int can_st = opt.capstone && opt.inject_gpu_stall_ms > 0 && !g->st.stall_pending &&
                         !atomic_exchange(&gpu_stall_injected, 1);
            g->st.flush_op = 0;
            g->st.hcfg_tmp = ((uint64_t)opt.inject_gpu_stall_ms << 24) | ((uint64_t)can_st << 17) |
                             ((uint64_t)(opt.capstone != 0) << 16) | (uint32_t)head;
            g->st.now_tmp = now_ns();
            g->st.start_tmp = vm_main_start_ns;
            i64 fa = vmm_gpu_flush_op((u8 *)&v->r, sizeof v->r, v->ram, G_RAM_SIZE, (u8 *)&g->st, sizeof g->st);
            if (fa == 1) {
                ++v->requests;
                continue;
            }
            if (fa == 2 || fa == 3) {
                pthread_mutex_lock(&inp.dev.lock);
                inp.st.cur_ev = now_ns();
                i64 delays = ((i64)(int32_t)opt.tab_delay_ms << 32) | (uint32_t)(int32_t)opt.input_delay_ms;
                i64 a0 = ((((i64)(opt.inject_inp_overflow != 0) << 1) | (fa == 3)) << 2) | 2;
                if (vmm_inp_ctrl((u8 *)&inp.st, sizeof inp.st, (const u8 *)opt.inp_evs, sizeof opt.inp_evs, a0, delays))
                    inp_deliver(&inp);
                pthread_mutex_unlock(&inp.dev.lock);
            }
        }
        vd_push_used(v, 0, (uint32_t)head, g->st.out_used);
        ++v->requests;
        ++done;
    }
    u8 *ppm = (need_ppm && g->ppm_path) ? malloc(VGPU_PPM_SIZE) : NULL;
    if (ppm) vmm_gpu_pack_ppm_rgb((const u8 *)g->scanout, sizeof g->scanout, ppm, VGPU_PPM_SIZE);
    if (done) vd_interrupt(v);
    if (ppm) {
        pthread_mutex_unlock(&v->lock);
        (void)ku_atomic_write_file(g->ppm_tmp, g->ppm_path, -1, ppm, VGPU_PPM_SIZE, 0);
        free(ppm);
        pthread_mutex_lock(&v->lock);
    }
}
static void gpu_reset(Vdev *v) {
    Gpu *g = (Gpu *)v;
    memset(&g->st, 0, offsetof(GpuState, flushes));
    g->st.seen_client_flush = g->st.stall_pending = 0;
    memset(g->scanout, 0, sizeof g->scanout);
}
static void *capstone_timer_thread(void *arg) {
    (void)arg;
    while (!atomic_load(&vm.stop)) {
        uint64_t now = now_ns(), next_dl = UINT64_MAX;
        pthread_mutex_lock(&gpu.dev.lock);
        if (!atomic_load(&vm.stop) &&
            vmm_timer_op((u8 *)&next_dl, 8, (i64)now, gpu.st.stall_pending, (i64)gpu.st.stall_deadline_ns)) {
            gpu.st.flush_op = 1;
            gpu.st.broken_tmp = (uint32_t)(atomic_load(&gpu.dev.broken) != 0);
            vd_complete_irq(&gpu.dev, 0,
                            vmm_gpu_flush_op((u8 *)&gpu.dev.r, sizeof gpu.dev.r, gpu.dev.ram, G_RAM_SIZE,
                                             (u8 *)&gpu.st, sizeof gpu.st));
        }
        pthread_mutex_unlock(&gpu.dev.lock);

        pthread_mutex_lock(&net.dev.lock);
        if (!atomic_load(&vm.stop) &&
            vmm_timer_op((u8 *)&next_dl, 8, (i64)now, net.st.tx_hold_pending, (i64)net.st.tx_hold_deadline_ns)) {
            net.st.broken_tmp = (uint32_t)(atomic_load(&net.dev.broken) != 0);
            net.st.ctrl_op = 2;
            vd_complete_irq(&net.dev, 1,
                            vmm_net_ctrl((u8 *)&net.dev.r, sizeof net.dev.r, net.dev.ram, G_RAM_SIZE,
                                         (u8 *)&net.st, sizeof net.st));
        }
        pthread_mutex_unlock(&net.dev.lock);

        pthread_mutex_lock(&inp.dev.lock);
        if (!atomic_load(&vm.stop) &&
            vmm_timer_op((u8 *)&next_dl, 8, (i64)now, inp.st.timer_active, (i64)inp.st.timer_deadline_ns)) {
            if (vmm_inp_ctrl((u8 *)&inp.st, sizeof inp.st, (const u8 *)opt.inp_evs, sizeof opt.inp_evs, 1, 0))
                inp_deliver(&inp);
        }
        pthread_mutex_unlock(&inp.dev.lock);

        i64 slp = vmm_timer_op((u8 *)&next_dl, 8, (i64)now_ns(), -1, 0);
        if (slp > 0) {
            struct timespec ts = {0, (long)slp};
            nanosleep(&ts, NULL);
        }
    }
    return NULL;
}

/* ---- FloorPort host-file anti-rollback device (AOSF parsed/encoded in Pure Alien) ---- */
int ku_floor_lock(const char *path, const char *lock_path, const char *dir_path, const char *tmp_path) {
    floor_dev.present = 0;
    floor_dev.lock_fd = floor_dev.dir_fd = -1;
    floor_dev.status = FLOOR_STATUS_OK;
    pthread_mutex_init(&floor_dev.lock, NULL);
    if (!path || !path[0]) return 0;
    if (ku_open_dir_lock(lock_path, dir_path, &floor_dev.lock_fd, &floor_dev.dir_fd) != 0) return -1;
    floor_dev.path = strdup(path);
    floor_dev.tmp_path = strdup(tmp_path);
    return (floor_dev.path && floor_dev.tmp_path) ? 0 : -1;
}
void ku_floor_enable(uint32_t init_svn) {
    floor_dev.cur_svn = init_svn;
    floor_dev.present = 1;
}
static int floor_mmio(uint64_t off, int is_write, u8 *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_FLOOR_MMIO_SIZE) return -1;
    if (!floor_dev.present) {
        if (!is_write) memset(data, 0, len);
        return is_write ? -1 : 0;
    }
    pthread_mutex_lock(&floor_dev.lock);
    uint32_t new_svn = 0;
    if (is_write) memcpy(&new_svn, data, 4);
    u8 buf[12];
    i64 st_svn = ((i64)floor_dev.status << 32) | floor_dev.cur_svn;
    i64 r = vmm_floor_mmio_op(buf, sizeof buf, (i64)off, is_write != 0, new_svn, st_svn);
    int rc = (r < 0) ? -1 : 0;
    if (!is_write) memcpy(data, buf, 4);
    else if (r == 0) floor_dev.status = FLOOR_STATUS_ERR;
    else if (r == 1) {
        floor_dev.status = FLOOR_STATUS_BUSY;
        int wrc = ku_atomic_write_file(floor_dev.tmp_path, floor_dev.path, floor_dev.dir_fd, buf, sizeof buf, 0);
        if (wrc != -1) floor_dev.cur_svn = new_svn;
        floor_dev.status = (wrc == 0) ? FLOOR_STATUS_OK : FLOOR_STATUS_ERR;
    }
    pthread_mutex_unlock(&floor_dev.lock);
    return rc;
}

/* ---- vCPU exit dispatch & KVM setup ---- */
static void dump_vcpu(int i, const char *why) {
    struct kvm_regs r = {0};
    struct kvm_sregs s = {0};
    if (ioctl(vm.vcpu[i], KVM_GET_REGS, &r) < 0 || ioctl(vm.vcpu[i], KVM_GET_SREGS, &s) < 0) {
        fprintf(stderr, "kvm_unified: vcpu %d %s (KVM_GET_REGS/SREGS failed)\n", i, why);
        return;
    }
    fprintf(stderr, "kvm_unified: vcpu %d %s rip=%#llx rsp=%#llx cr2=%#llx cr3=%#llx cr4=%#llx\n", i, why,
            (unsigned long long)r.rip, (unsigned long long)r.rsp, (unsigned long long)s.cr2,
            (unsigned long long)s.cr3, (unsigned long long)s.cr4);
    uint64_t w[8];
    if (r.rsp >= 0x1000 && r.rsp <= G_RAM_SIZE - sizeof w) {
        memcpy(w, vm.ram + r.rsp, sizeof w);
        fprintf(stderr, "kvm_unified:   stack %#llx %#llx %#llx %#llx %#llx %#llx\n", (unsigned long long)w[0],
                (unsigned long long)w[1], (unsigned long long)w[2], (unsigned long long)w[3],
                (unsigned long long)w[4], (unsigned long long)w[5]);
    }
}
static int handle_io(int i) {
    struct kvm_run *run = vm.run[i];
    uint32_t size = run->io.size, count = run->io.count;
    if (!vmm_io_bounds_ok(((i64)size << 8) | run->io.direction, count, run->io.data_offset,
                          sizeof *run, (i64)vm.run_size)) {
        vm_finish(1, "invalid KVM_EXIT_IO");
        return -1;
    }
    u8 *data = (u8 *)run + run->io.data_offset;
    int out = run->io.direction == KVM_EXIT_IO_OUT;
    uint16_t val16 = 0;
    if (out && size == 2) memcpy(&val16, data, 2);
    i64 act = vmm_io_classify(((i64)size << 24) | ((i64)out << 16) | run->io.port, count, val16,
                              opt.afs_sector_model != 0);
    static const char *const io_why[4] = {NULL, "guest poweroff", "guest halted on NMI", "guest reported failure"};
    if (act >= 1 && act <= 3) vm_finish(act != 1, io_why[act]);
    else if (act == 4) afs_cut_apply(blk.fd, val16 & 0xffu);
    else if (act == 5) {
        pthread_mutex_lock(&afs_cut_lock);
        uint32_t r = (uint32_t)vmm_afs_cut_op((u8 *)&afs_cut, sizeof afs_cut, 2, 0, 0);
        pthread_mutex_unlock(&afs_cut_lock);
        memcpy(data, &r, 4);
    } else if (act == 7) {
        if (com1_io(run->io.port, out, data, size, count) != 0)
            vm_finish(1, "script ended while the guest waited for input");
    } else if (act == 0 && !out) {
        memset(data, 0xff, (size_t)size * count);
    }
    return 0;
}
static int handle_mmio(int i) {
    struct kvm_run *run = vm.run[i];
    uint64_t a = run->mmio.phys_addr;
    i64 route = vmm_mmio_route((i64)a);
    int dev = (int)(route >> 16);
    uint64_t off = (uint64_t)(route & 0xffff);
    if (dev == 1 && vtpm_mmio(&g_vtpm, off, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0) return 0;
    if (dev == 2 && !g_vtpm.present && floor_mmio(off, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0) return 0;
    Vdev *vdevs[4] = {&blk.dev, &net.dev, &gpu.dev, &inp.dev};
    Vdev *v = (dev >= 3 && dev <= 6) ? vdevs[dev - 3] : NULL;
    if (v && v->r.device_id && vd_mmio(v, off, run->mmio.is_write, run->mmio.data, run->mmio.len) == 0) return 0;
    if (v && !v->r.device_id && !run->mmio.is_write) {
        memset(run->mmio.data, 0, sizeof run->mmio.data);
        return 0;
    }
    dump_vcpu(i, "bad MMIO access");
    fprintf(stderr, "kvm_unified: MMIO %s at %#llx len=%u\n", run->mmio.is_write ? "write" : "read",
            (unsigned long long)a, run->mmio.len);
    vm_finish(1, "unhandled or invalid MMIO access");
    return -1;
}

static struct kvm_cpuid2 *cached_cpuid = NULL;
static int set_cpuid_vcpu(int vcpu, int id, int copy) {
    struct kvm_cpuid2 *c = cached_cpuid;
    if (!c) return -1;
    if (copy) {
        size_t bytes = sizeof *c + c->nent * sizeof(struct kvm_cpuid_entry2);
        c = malloc(bytes);
        if (!c) return -1;
        memcpy(c, cached_cpuid, bytes);
    }
    vmm_cpuid_patch((u8 *)c->entries, (i64)(c->nent * sizeof(struct kvm_cpuid_entry2)), c->nent, 1, id);
    int r = ioctl(vcpu, KVM_SET_CPUID2, c);
    int e = errno;
    if (copy) free(c);
    errno = e;
    return r;
}
static void *vcpu_main(void *arg) {
    int i = (int)(intptr_t)arg;
    pin_self(opt.pin[i]);
    if (i > 0 && set_cpuid_vcpu(vm.vcpu[i], i, 1) != 0) {
        fprintf(stderr, "kvm_unified: vcpu %d KVM_SET_CPUID2: %s\n", i, strerror(errno));
        vm_finish(1, "KVM_SET_CPUID2 failed");
    }
    sigset_t kicks, cur;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_SETMASK, NULL, &cur);
    sigdelset(&cur, SIGUSR1);
    union {
        struct kvm_signal_mask sm;
        u8 raw[sizeof(struct kvm_signal_mask) + 8];
    } smbuf;
    memset(&smbuf, 0, sizeof smbuf);
    smbuf.sm.len = 8;
    memcpy(smbuf.sm.sigset, &cur, 8);
    if (ioctl(vm.vcpu[i], KVM_SET_SIGNAL_MASK, &smbuf.sm) != 0) pthread_sigmask(SIG_UNBLOCK, &kicks, NULL);
    pthread_barrier_wait(&vm.start);
    while (!atomic_load(&vm.stop)) {
        if (ioctl(vm.vcpu[i], KVM_RUN, 0) < 0) {
            if (errno == EINTR || errno == EAGAIN) {
                if (errno == EINTR && !atomic_load(&vm.stop)) {
                    struct timespec zero = {0, 0};
                    (void)sigtimedwait(&kicks, NULL, &zero);
                }
                continue;
            }
            fprintf(stderr, "kvm_unified: vcpu %d KVM_RUN: %s\n", i, strerror(errno));
            vm_finish(1, "KVM_RUN failed");
            break;
        }
        switch (vm.run[i]->exit_reason) {
        case KVM_EXIT_IO: handle_io(i); break;
        case KVM_EXIT_MMIO: handle_mmio(i); break;
        case KVM_EXIT_INTR: break;
        case KVM_EXIT_SHUTDOWN:
            dump_vcpu(i, "triple fault");
            vm_finish(1, "guest triple fault");
            break;
        default:
            dump_vcpu(i, "unexpected exit");
            fprintf(stderr, "kvm_unified: exit reason %u\n", vm.run[i]->exit_reason);
            vm_finish(1, "unexpected KVM exit");
            break;
        }
    }
    return NULL;
}
typedef struct {
    int rc, err;
} VmPrepRes;
static void *vm_prep_thread(void *arg) {
    VmPrepRes *res = (VmPrepRes *)arg;
    res->rc = res->err = 0;
    size_t align = 2u << 20;
    u8 *raw = mmap(NULL, G_RAM_SIZE + align, PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (raw == MAP_FAILED) {
        res->rc = -1;
        res->err = errno;
        return NULL;
    }
    uintptr_t base = ((uintptr_t)raw + align - 1) & ~(uintptr_t)(align - 1);
    size_t head = base - (uintptr_t)raw, tail = align - head;
    if (head) munmap(raw, head);
    if (tail) munmap((u8 *)(base + G_RAM_SIZE), tail);
    vm.ram = (u8 *)base;
#ifdef MADV_HUGEPAGE
    (void)madvise(vm.ram, G_RAM_SIZE, MADV_HUGEPAGE);
#endif
    if (vmm_elf_copy(vm.ram, G_RAM_SIZE, kimg_raw, (i64)kimg_plan.size, (const u8 *)&kimg_plan, sizeof kimg_plan) < 0) {
        fprintf(stderr, "kvm_unified: failed to copy PVH ELF kernel into guest RAM\n");
        free(kimg_raw);
        kimg_raw = NULL;
        res->rc = -2;
        res->err = EINVAL;
        return NULL;
    }
    free(kimg_raw);
    kimg_raw = NULL;
    int err = E2BIG;
    for (uint32_t nent = 128, attempt = 0; attempt < 5 && !cached_cpuid; ++attempt, nent *= 2) {
        struct kvm_cpuid2 *c = calloc(1, sizeof *c + nent * sizeof(struct kvm_cpuid_entry2));
        if (!c) {
            err = ENOMEM;
            break;
        }
        c->nent = nent;
        if (ioctl(vm.kvm, KVM_GET_SUPPORTED_CPUID, c) == 0) {
            vmm_cpuid_patch((u8 *)c->entries, (i64)(c->nent * sizeof(struct kvm_cpuid_entry2)),
                            c->nent, 0, (opt.mask_smap != 0) | ((opt.mask_umip != 0) << 1));
            cached_cpuid = c;
            return NULL;
        }
        err = errno;
        free(c);
        if (err != E2BIG) break;
    }
    res->rc = -2;
    res->err = err;
    return NULL;
}
static int vm_create(const char *kvm_dev) {
    vm.kvm = open(kvm_dev, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (vm.kvm < 0) {
        int e = errno;
        if (e == ENOENT || e == ENODEV || e == EACCES || e == EPERM || e == EISDIR || e == ENXIO || e == ENOTDIR)
            return fprintf(stderr, "[SKIP] kvm_unified: %s unavailable: %s\n", kvm_dev, strerror(e)), EXIT_NO_KVM;
        return fprintf(stderr, "kvm_unified: open %s: %s\n", kvm_dev, strerror(e)), 1;
    }
    struct stat kst;
    int api = -1;
    const char *skip_why = NULL;
    if (fstat(vm.kvm, &kst) != 0 || !S_ISCHR(kst.st_mode)) skip_why = "is not a character device";
    else if ((api = ioctl(vm.kvm, KVM_GET_API_VERSION, 0)) < 0 && (errno == ENOTTY || errno == EINVAL))
        skip_why = "is not a KVM device";
    if (skip_why) {
        fprintf(stderr, "[SKIP] kvm_unified: %s %s\n", kvm_dev, skip_why);
        close(vm.kvm);
        vm.kvm = -1;
        return EXIT_NO_KVM;
    }
    if (api != 12 || ioctl(vm.kvm, KVM_CHECK_EXTENSION, KVM_CAP_IRQCHIP) <= 0)
        return fprintf(stderr, "kvm_unified: KVM API 12 with KVM_CAP_IRQCHIP required\n"), 1;
    VmPrepRes prep = {0, 0};
    pthread_t pt;
    int prep_async = pthread_create(&pt, NULL, vm_prep_thread, &prep) == 0;
    const char *fail_msg = NULL;
    vm.vm = ioctl(vm.kvm, KVM_CREATE_VM, 0);
    if (vm.vm < 0 || ioctl(vm.vm, KVM_SET_TSS_ADDR, 0xfffbd000ul) != 0 ||
        ioctl(vm.vm, KVM_CREATE_IRQCHIP, 0) != 0) {
        fail_msg = "KVM_CREATE_VM/IRQCHIP";
        goto fail_join;
    }
    int msz = ioctl(vm.kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (msz < (int)sizeof(struct kvm_run)) {
        fail_msg = "KVM_GET_VCPU_MMAP_SIZE";
        goto fail_join;
    }
    vm.run_size = (size_t)msz;
    vm.ncpu = opt.cpus;
    for (int i = 0; i < vm.ncpu; ++i) {
        vm.vcpu[i] = ioctl(vm.vm, KVM_CREATE_VCPU, i);
        vm.run[i] = vm.vcpu[i] >= 0 ? mmap(NULL, vm.run_size, PROT_READ | PROT_WRITE, MAP_SHARED, vm.vcpu[i], 0) : MAP_FAILED;
        if (vm.vcpu[i] < 0 || vm.run[i] == MAP_FAILED) {
            fail_msg = "vcpu setup";
            goto fail_join;
        }
    }
    if (prep_async) pthread_join(pt, NULL);
    else vm_prep_thread(&prep);
    if (prep.rc != 0) {
        errno = prep.err;
        return perror(prep.rc == -1 ? "mmap guest RAM" : "KVM_GET_SUPPORTED_CPUID"), 1;
    }
    struct kvm_userspace_memory_region region = {0, 0, 0, G_RAM_SIZE, (uint64_t)(uintptr_t)vm.ram};
    if (ioctl(vm.vm, KVM_SET_USER_MEMORY_REGION, &region) != 0) return perror("KVM_SET_USER_MEMORY_REGION"), 1;
    if (set_cpuid_vcpu(vm.vcpu[0], 0, 0) != 0) return perror("vcpu setup"), 1;
    long khz = ioctl(vm.vcpu[0], KVM_GET_TSC_KHZ, 0);
    if (khz <= 0) return fprintf(stderr, "kvm_unified: KVM_GET_TSC_KHZ failed\n"), 1;
    vm.tsc_khz = (uint64_t)khz;
    write_start_info();
    struct kvm_sregs s;
    struct kvm_regs r = {.rip = kimg_plan.entry, .rbx = G_PVH_INFO, .rflags = 2};
    if (ioctl(vm.vcpu[0], KVM_GET_SREGS, &s) != 0) return perror("BSP registers"), 1;
    vmm_bsp_sregs_init((u8 *)&s, sizeof s);
    if (ioctl(vm.vcpu[0], KVM_SET_SREGS, &s) != 0 || ioctl(vm.vcpu[0], KVM_SET_REGS, &r) != 0)
        return perror("BSP registers"), 1;
    return 0;
fail_join:;
    int saved_err = errno;
    if (prep_async) pthread_join(pt, NULL);
    errno = saved_err;
    return perror(fail_msg), 1;
}

/* ---- Thin C-ABI shims invoked from Pure-Alien kvm_unified_main.aln ---- */
void ku_init_early(void) {
    vm_main_start_ns = now_ns();
    vm.stop_evt_fd = vm.host_net_fd = blk.fd = -1;
    setvbuf(stdout, NULL, _IOLBF, 0);
    struct sigaction sa = {.sa_handler = on_kick};
    sigaction(SIGUSR1, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);
    sigset_t kicks;
    sigemptyset(&kicks);
    sigaddset(&kicks, SIGUSR1);
    pthread_sigmask(SIG_BLOCK, &kicks, NULL);
    pthread_mutex_init(&com1.lock, NULL);
}
int ku_cpu_setsize(void) { return CPU_SETSIZE; }
int ku_opts_load(const void *buf, uint64_t n) {
    if (!buf || n != sizeof opt) return -1;
    memcpy(&opt, buf, sizeof opt);
    com1.quiet = opt.quiet;
    return 0;
}
void ku_set_com1(void *buf, uint64_t n, int interactive) {
    com1.script = (char *)buf;
    com1.script_len = (size_t)n;
    com1.r.interactive = (u8)(interactive != 0);
}
int ku_disk_prepare(const char *path) {
    blk.fd = -1;
    if (!path || !path[0]) return 0;
    blk.fd = open(path, O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    struct stat st;
    if (blk.fd < 0 || fstat(blk.fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < 512) {
        if (blk.fd >= 0) close(blk.fd);
        blk.fd = -1;
        return -1;
    }
    blk.sectors = (uint64_t)st.st_size / 512;
    return 0;
}
static void vdev_init(Vdev *v, const char *name, int kind, int gsi, i64 arg,
                      void (*nf)(Vdev *, unsigned), void (*rs)(Vdev *)) {
    pthread_mutex_init(&v->lock, NULL);
    pthread_cond_init(&v->drain_cond, NULL);
    v->name = name;
    v->ram = vm.ram;
    v->vmfd = vm.vm;
    v->gsi = gsi;
    v->notify = nf;
    v->reset = rs;
    vmm_vd_lifecycle((u8 *)&v->r, sizeof v->r, kind, opt.capstone != 0, arg);
}
int ku_vm_start(const char *kvm_dev, const char *ppm, const char *ppm_tmp) {
    if (ppm && ppm[0]) {
        gpu.ppm_path = strdup(ppm);
        gpu.ppm_tmp = strdup(ppm_tmp);
        if (!gpu.ppm_path || !gpu.ppm_tmp) return 1;
    }
    vm.stop_evt_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    int rc = vm_create(kvm_dev), sv[2];
    if (rc) return rc;
    if (socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, sv) != 0) return perror("socketpair"), 1;
    net.fd = sv[0];
    vm.host_net_fd = sv[1];
    if (blk.fd >= 0) {
        vdev_init(&blk.dev, "virtio-blk", 0, GSI_BLK, (i64)blk.sectors, blk_notify, blk_reset);
        pthread_cond_init(&blk.cond, NULL);
    }
    vdev_init(&net.dev, "virtio-net", 1, GSI_NET, 0, net_notify, net_reset);
    vdev_init(&gpu.dev, "virtio-gpu", 2, GSI_GPU, 0, gpu_notify, gpu_reset);
    vdev_init(&inp.dev, "virtio-input", 3, GSI_INP, 0, inp_notify, inp_reset);
    inp_reset(&inp.dev);
    if ((blk.fd >= 0 && pthread_create(&vm.bt, NULL, blk_thread, NULL) != 0) ||
        pthread_create(&vm.rt, NULL, net_rx_thread, NULL) != 0 ||
        (opt.capstone && pthread_create(&vm.ct, NULL, capstone_timer_thread, NULL) != 0))
        return perror("pthread_create"), 1;
    if (pthread_barrier_init(&vm.start, NULL, (unsigned)vm.ncpu + 1) != 0) return perror("pthread_barrier_init"), 1;
    for (int i = 0; i < vm.ncpu; ++i)
        if (pthread_create(&vm.thread[i], NULL, vcpu_main, (void *)(intptr_t)i) != 0) return perror("vcpu thread"), 1;
    vm.start_ns = now_ns();
    pthread_barrier_wait(&vm.start);
    return 0;
}
i64 ku_net_host_recv(void *buf, uint64_t cap) {
    return vm.host_net_fd < 0 ? -1 : (i64)recv(vm.host_net_fd, buf, (size_t)cap, MSG_DONTWAIT);
}
int ku_net_host_send(const void *buf, uint64_t n) {
    return vm.host_net_fd >= 0 && send(vm.host_net_fd, buf, (size_t)n, MSG_DONTWAIT) == (ssize_t)n ? 0 : -1;
}
static int main_has_work(void) {
    return atomic_load_explicit(&vm.stop_ready, memory_order_acquire) ||
           (g_vtpm.present && __atomic_load_n(&g_vtpm.req_pending, __ATOMIC_ACQUIRE));
}
int ku_wait_or_stop(int spin) {
    Vdev *devs[4] = {&blk.dev, &net.dev, &gpu.dev, &inp.dev};
    for (int k = 0; k < 4; ++k)
        if (atomic_load(&devs[k]->broken)) vm_finish(1, devs[k]->err);
    if (now_ns() - vm.start_ns > (uint64_t)opt.timeout * 1000000000ull) vm_finish(1, "timeout");
    if (atomic_load_explicit(&vm.stop_ready, memory_order_acquire)) return 1;
    if (spin) {
        uint64_t dl = now_ns() + 250000ull;
        while (!main_has_work() && now_ns() < dl)
            for (int k = 0; k < 32; ++k) __asm__ volatile("pause");
        if (main_has_work()) return 0;
    }
    struct pollfd pfds[3];
    nfds_t nf = 0;
    if (vm.stop_evt_fd >= 0) pfds[nf++] = (struct pollfd){vm.stop_evt_fd, POLLIN, 0};
    if (vm.host_net_fd >= 0) pfds[nf++] = (struct pollfd){vm.host_net_fd, POLLIN, 0};
    if (g_vtpm.present && g_vtpm.fds[2] >= 0) pfds[nf++] = (struct pollfd){g_vtpm.fds[2], POLLIN, 0};
    if (nf > 0 && poll(pfds, nf, 2) > 0) {
        for (nfds_t k = 0; k < nf; ++k)
            if ((pfds[k].fd == vm.stop_evt_fd || pfds[k].fd == g_vtpm.fds[2]) && (pfds[k].revents & POLLIN)) {
                uint64_t tmp;
                ssize_t r = read(pfds[k].fd, &tmp, 8);
                (void)r;
            }
    }
    return 0;
}
int ku_vm_finish_and_join(void *out_summary) {
    for (int i = 0; i < vm.ncpu; ++i) pthread_join(vm.thread[i], NULL);
    if (!strcmp(vm.why, "timeout"))
        for (int i = 0; i < vm.ncpu; ++i) dump_vcpu(i, "at timeout");
    if (vm.bt) {
        pthread_mutex_lock(&blk.dev.lock);
        pthread_cond_signal(&blk.cond);
        pthread_cond_broadcast(&blk.dev.drain_cond);
        pthread_mutex_unlock(&blk.dev.lock);
        pthread_join(vm.bt, NULL);
    }
    if (vm.ct) pthread_join(vm.ct, NULL);
    pthread_join(vm.rt, NULL);
    if (vm.stop_evt_fd >= 0) close(vm.stop_evt_fd);
    if (vm.host_net_fd >= 0) close(vm.host_net_fd);
    vm.stop_evt_fd = vm.host_net_fd = -1;
    pthread_mutex_lock(&com1.lock);
    com1_flush_locked(0);
    pthread_mutex_unlock(&com1.lock);
    int code = atomic_load(&vm.exit_code);
    if (out_summary) {
        VmSummary s = {.stats = {code, (i64)blk.dev.requests, (i64)blk.dev.irqs, (i64)net.st.tx, (i64)net.st.rx,
                                 (i64)net.dev.irqs, atomic_load(&net_gpa_checked), gpu.st.b1_logged,
                                 (i64)(gpu.st.b1_wall_ns / 1000u)}};
        snprintf(s.why, sizeof s.why, "%s", vm.why);
        memcpy(out_summary, &s, sizeof s);
    }
    ku_vtpm_shutdown();
    return code;
}
