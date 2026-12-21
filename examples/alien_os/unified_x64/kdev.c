/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input device trampoline.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, GPU atomic locking, and input
 * ring logic live in MIR-verified Typed Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3}_leaves.aln). */
#include "kernel.h"
#include "capstone_ipc.h"

#define VBLK ((u8 *)(uintptr_t)G_VBLK_MMIO)
#define VNET ((u8 *)(uintptr_t)G_VNET_MMIO)
#define VGPU ((u8 *)(uintptr_t)G_VGPU_MMIO)
#define VINP ((u8 *)(uintptr_t)G_VINP_MMIO)
#define IOAPIC ((u8 *)(uintptr_t)G_IOAPIC)
#define BLKQ ((u8 *)(uintptr_t)G_DMA_BLKQ)
#define NETQ ((u8 *)(uintptr_t)G_DMA_NETQ)
#define GPUQ ((u8 *)(uintptr_t)G_DMA_GPUQ)
#define INPQ ((u8 *)(uintptr_t)G_DMA_INPQ)
#define VDEV_LEN ((i64)G_VDEV_MMIO_SIZE)

struct irqline {
    u32 pin, vec;
    volatile int owner, masked;
    volatile u64 pending;
};
_Static_assert(sizeof(struct irqline) == 24 && offsetof(struct irqline, owner) == 8 &&
                   offsetof(struct irqline, masked) == 12 && offsetof(struct irqline, pending) == 16,
               "irqline ABI mismatch");
static _Alignas(8) struct irqline lines[4] = {
    {GSI_BLK, VEC_BLK, -1, 0, 0}, {GSI_NET, VEC_NET, -1, 1, 0},
    {GSI_GPU, VEC_GPU, -1, 0, 0}, {GSI_INP, VEC_INP, -1, 0, 0},
};
static volatile u32 dev_lock, io_lock, inp_lock;

struct kdev_state {
    u64 blk_closed_gen, blk_owner_gen, blk_cur_tok, blk_cur_resv, blk_cur_op, rx_user_pa, rx_user_len;
    i64 blk_busy, rx_busy, tx_busy;
    u32 blk_up, net_up, gpu_up, inp_up, dma_quarantined, blk_saw_needs_reset, blk_saw_cfg_irq, res;
    volatile u64 gpu_busy_flag, display_quarantined, blk_kdone, gpu_kdone, inp_kdone, blk_kcpu;
    i64 inp_waiter_slot;
    u64 inp_cap_armed, irq_count[4], irq_spurious;
    u64 io_cmd, io_a0, io_a1, io_a2;
    u64 gpu_io[4];
};
_Static_assert(sizeof(struct kdev_state) == 280 && offsetof(struct kdev_state, blk_busy) == 56 &&
                   offsetof(struct kdev_state, blk_up) == 80 && offsetof(struct kdev_state, dma_quarantined) == 96 &&
                   offsetof(struct kdev_state, gpu_busy_flag) == 112 &&
                   offsetof(struct kdev_state, blk_kdone) == 128 &&
                   offsetof(struct kdev_state, inp_waiter_slot) == 160 &&
                   offsetof(struct kdev_state, irq_count) == 176 && offsetof(struct kdev_state, io_cmd) == 216 &&
                   offsetof(struct kdev_state, gpu_io) == 248 && G_DMA_NETRX == G_DMA_NETQ &&
                   G_DMA_NETTX == G_DMA_NETQ + 1024 && G_DMA_GPU_CMD == 37249024 && G_DMA_GPU_RESP == 37251072,
               "kdev_state/DMA ABI mismatch with capstone_kcore{2,3}_leaves.aln");
static _Alignas(8) struct kdev_state ks = {.inp_waiter_slot = -1};

static struct cap_inp_event inp_ring[32];
struct inp_mev {
    u32 op, head, tail, res;
    u64 seq, overflow;
    u8 ev[32];
};
_Static_assert(sizeof(struct cap_inp_event) == 32 && sizeof(struct inp_mev) == 64 &&
                   offsetof(struct inp_mev, ev) == 32,
               "inp_mev ABI mismatch");
static _Alignas(8) struct inp_mev inp_st;

static i64 pin_ioapic(unsigned op, unsigned which, unsigned flags, i64 a0) {
    u64 rf = spin_lock_irqsave(&io_lock);
    i64 r = kc3_kdev_pin_ioapic((u8 *)lines, sizeof lines, IOAPIC, 4096,
                                (i64)(op | (which << 8) | (flags << 16)), a0);
    spin_unlock_irqrestore(&io_lock, rf);
    return r;
}
static i64 blk_mmio_run(u64 cmd, u64 a0, u64 a1, u64 a2) {
    ks.io_cmd = cmd;
    ks.io_a0 = a0;
    ks.io_a1 = a1;
    ks.io_a2 = a2;
    return kc3_kdev_blk_mmio((u8 *)&ks, sizeof ks, BLKQ, VQ_LEN, VBLK, VDEV_LEN);
}
static inline u64 irq_save_disable(void) {
    u64 flags;
    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) :: "memory");
    return flags;
}
static inline void irq_restore(u64 flags) {
    if (flags & 0x200ull) __asm__ volatile("sti" ::: "memory");
}
static inline void lapic_eoi_fast(void) {
    (void)kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, 6, 0);
}
static int net_bringup(void) {
    return kc3_kdev_vdev_init(VNET, VDEV_LEN, NETQ, 2048, (i64)(1ull | (2ull << 8) | (G_DMA_NETRX << 16))) == 0;
}
_Static_assert(G_DMA_BLKQ == 33554432ull && G_DMA_NETRX == 36978688ull &&
                   G_DMA_GPUQ == 37244928ull && G_DMA_INPQ == 37580800ull,
               "VirtIO queue GPA ABI mismatch with kc3_kdev_boot_step");
void dev_boot(void) {
    u8 *const mm[4] = {VBLK, VNET, VGPU, VINP}, *const qs[4] = {BLKQ, NETQ, GPUQ, INPQ};
    for (unsigned i = 0; i < 4; ++i) {
        ks.io_cmd = i;
        i64 msk = kc3_kdev_boot_step((u8 *)&ks, sizeof ks, mm[i], VDEV_LEN, qs[i], i == 1 ? 2048 : VQ_LEN);
        if (pin_ioapic(7, i, 0, msk) != 0) panic("ioapic_route");
    }
}
int dev_blk_ok(void) { return (int)ks.blk_up; }
int dev_net_ok(void) { return (int)ks.net_up; }
int dev_gpu_ok(void) { return (int)ks.gpu_up; }
int dev_inp_ok(void) { return (int)ks.inp_up; }

static i64 inp_run_locked(u32 op_d, void *out32, u64 raw_ev, u64 ts_us) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    inp_st.op = op_d;
    if ((op_d & 255u) == 1u) {
        p64(inp_st.ev, 0, raw_ev);
        p64(inp_st.ev, 8, ts_us);
    }
    i64 r = kc3_kdev_inp_op((u8 *)&ks, sizeof ks, (u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_st, sizeof inp_st);
    if (out32 && r == 1) memcpy(out32, inp_st.ev, 32);
    spin_unlock_irqrestore(&inp_lock, rf);
    return r;
}

void dev_irq(unsigned which) {
    u8 *mmio = which == 0 ? VBLK : which == 1 ? VNET : which == 2 ? VGPU : VINP;
    u64 hdr = (u64)kc3_kdev_irq_head((u8 *)&ks, sizeof ks, mmio, VDEV_LEN, (i64)which, (i64)capstone_mode);
    if (which >= 2) {
        if ((hdr >> 40) & 1u) {
            i64 ws = -1;
            for (unsigned iter = 0; iter < 64 && vinp_poll_event(INPQ, VQ_LEN) == 1; ++iter) {
                i64 w = inp_run_locked(1u, 0, g64((const u8 *)(uintptr_t)G_DMA_INP_EVT, 0), clock_ns() / 1000ull);
                if (w >= 0) ws = w;
                if (vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT) == 0) vdev_notify(VINP, VDEV_LEN, 0);
            }
            if (ws >= 0) capstone_inp_wake_slot((unsigned)ws);
        }
        lapic_eoi_fast();
        return;
    }
    int owner = lines[which].owner;
    i64 rem = kc3_kdev_irq_all((u8 *)&ks, sizeof ks, (u8 *)lines, sizeof lines,
                               (i64)(which | ((u64)(capstone_mode ? 1u : 0u) << 8)), (i64)hdr);
    if (rem & 1) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        (void)kc3_kdev_irq_quar((u8 *)&ks, sizeof ks, (i64)which);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (which == 1 && capstone_mode) netbroker_on_irq();
    if (rem & 8) kick_cpu((unsigned)ks.blk_kcpu);
    if (rem & 48) (void)pin_ioapic(8, which, (unsigned)((rem >> 4) & 3), 0);
    if (rem & 16) dom_irq_wake(owner, which);
    lapic_eoi_fast();
}

static void kdev_lock_blk(int cap, u64 *rf) { if (cap) *rf = spin_lock_irqsave(&frame_lock); else spin_lock(&dev_lock); }
static void kdev_unlock_blk(int cap, u64 rf) { if (cap) spin_unlock_irqrestore(&frame_lock, rf); else spin_unlock(&dev_lock); }
static int kdev_wait_done(volatile u64 *flag, u64 timeout_ms, int pause_mode) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (!__atomic_load_n(flag, __ATOMIC_ACQUIRE)) {
        if (timeout_ms && rdtsc() - t0 > lim) return 0;
        if (pause_mode) __asm__ volatile("sti; pause; cli" ::: "memory");
        else __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    return 1;
}

static i64 blk_kernel_xfer(u64 sector, u64 bytes, u8 *buf4k, int is_write, int auto_init, u64 timeout_ms, int cap) {
    u64 rf = 0, rf2 = 0;
    kdev_lock_blk(cap, &rf);
    i64 st_chk = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 8, cap, auto_init, 0);
    if (st_chk == 1) {
        ks.blk_up = (u32)(kc3_kdev_vdev_init(VBLK, VDEV_LEN, BLKQ, VQ_LEN, (i64)(2ull | (1ull << 8) | (G_DMA_BLKQ << 16))) == 0);
        st_chk = ks.blk_up ? kc2_kdev_state_op((u8 *)&ks, sizeof ks, 8, cap, 0, 0) : AOS_EIO;
    }
    if (st_chk < 0) {
        kdev_unlock_blk(cap, rf);
        return st_chk;
    }
    if (buf4k && is_write) memcpy((void *)(uintptr_t)G_DMA_STAGE, buf4k, 4096);
    (void)pin_ioapic(1, 0, 0, 1);
    i64 rc = blk_mmio_run(1, sector, bytes, (u64)(is_write ? 1u : 0u) | ((u64)cpu_id() << 8));
    kdev_unlock_blk(cap, rf);
    int ok = (rc == 0) && kdev_wait_done(&ks.blk_kdone, timeout_ms, cap);
    kdev_lock_blk(cap, &rf2);
    i64 done = blk_mmio_run(2, (u64)!ok, 0, 0);
    if (done == 0 && buf4k && !is_write) memcpy(buf4k, (const void *)(uintptr_t)G_DMA_STAGE, 4096);
    (void)pin_ioapic(1, 0, 0, 0);
    kdev_unlock_blk(cap, rf2);
    return done;
}
i64 blk_kernel_read(u64 s, u64 b) {
    return (!ks.blk_up || !b || b > G_DMA_STAGE_LEN || (b & 511)) ? -1 : blk_kernel_xfer(s, b, 0, 0, 0, 0, 0);
}
i64 blk_kernel_read_timeout(u64 s, u64 b, u64 ms) {
    return (!b || b > G_DMA_STAGE_LEN || (b & 511)) ? AOS_EINVAL : blk_kernel_xfer(s, b, 0, 0, 0, ms, 1);
}
i64 blk_kernel_rw4k_timeout(u64 s, u8 *buf4k, int wr, u64 ms) {
    return !buf4k ? AOS_EINVAL : blk_kernel_xfer(s, 4096, buf4k, wr, 1, ms, 1);
}

i64 dev_io(unsigned d, u64 obj, u64 op, u64 arg, u64 phys) {
    spin_lock(&dev_lock);
    i64 r = AOS_EINVAL;
    if (obj == OBJ_BLK && op <= BLK_OP_STATUS) {
        r = blk_mmio_run(0, (u64)d | (op << 32), arg, phys);
    } else if (obj == OBJ_NET && op >= NET_OP_RX_POST && op <= NET_OP_RX_POLL) {
        ks.io_cmd = 0;
        ks.io_a0 = (u64)d | (op << 32);
        ks.io_a1 = arg;
        ks.io_a2 = phys;
        r = kc3_kdev_net_mmio((u8 *)&ks, sizeof ks, NETQ, 2048, VNET, VDEV_LEN);
        if (r == -100) {
            memcpy((void *)(uintptr_t)G_DMA_NET_POOL, (const void *)(uintptr_t)phys, arg);
            ks.io_cmd = 1;
            r = kc3_kdev_net_mmio((u8 *)&ks, sizeof ks, NETQ, 2048, VNET, VDEV_LEN);
        } else if (op == NET_OP_RX_POLL && r > 0 && ks.io_a0 > 0 && ks.io_a1)
            memcpy((void *)(uintptr_t)ks.io_a1, (const void *)(uintptr_t)(G_DMA_NET_POOL + PG), ks.io_a0);
    }
    spin_unlock(&dev_lock);
    return r;
}

i64 irq_register(unsigned w, unsigned d) {
    spin_lock(&dev_lock);
    i64 r = pin_ioapic(2, w, 0, (i64)d);
    spin_unlock(&dev_lock);
    return r;
}
i64 irq_ack(unsigned w, unsigned d) { return pin_ioapic(3, w, 0, (i64)d); }
i64 irq_take(unsigned w, unsigned d) {
    return kc3_kdev_pin_ioapic((u8 *)lines, sizeof lines, IOAPIC, 4096, (i64)(6u | (w << 8)), (i64)d);
}
void dev_release(unsigned d) {
    for (unsigned w = 0; w < 2; ++w) (void)pin_ioapic(4, w, 0, (i64)d);
    for (u64 t0 = rdtsc(); ks.blk_busy == (i64)d + 1;) {
        spin_lock(&dev_lock);
        if (blk_done(BLKQ, VQ_LEN) != 0) ks.blk_busy = 0;
        spin_unlock(&dev_lock);
        if (!ks.blk_busy) break;
        if (rdtsc() - t0 > 2000ull * tsc_khz) panic("block request never completed");
        delay_us(50);
    }
    if (ks.rx_busy == (i64)d + 1 || ks.tx_busy == (i64)d + 1) {
        spin_lock(&dev_lock);
        ks.rx_user_pa = ks.rx_user_len = 0;
        (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 11, net_bringup(), 0, 0);
        spin_unlock(&dev_lock);
    }
}
void cmd_irqs(void) {
    u64 meta[7] = {3, ks.irq_count[0], ks.irq_count[1], ks.irq_count[2], ks.irq_count[3], ks.irq_spurious, 0};
    emit_fmt(0, percpu, sizeof percpu, meta, sizeof meta, 0, 0);
}

/* ---- VirtIO-GPU & VirtIO-Input ---- */
static i64 gpu_cmd_sync_impl(u32 cmd_len, u32 resp_len, u64 timeout_ms, int cap_mode) {
    u64 rf = irq_save_disable();
    ks.gpu_io[0] = 0;
    ks.gpu_io[1] = cmd_len;
    ks.gpu_io[2] = resp_len;
    ks.gpu_io[3] = (u64)cap_mode;
    if (kc3_kdev_gpu_vq((u8 *)&ks, sizeof ks, GPUQ, VQ_LEN, VGPU, VDEV_LEN) != 0) {
        irq_restore(rf);
        return cap_mode ? AOS_EIO : -1;
    }
    if (!kdev_wait_done(&ks.gpu_kdone, timeout_ms, cap_mode)) {
        if (cap_mode) (void)kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, 3);
        irq_restore(rf);
        return cap_mode ? AOS_EIO : -3;
    }
    ks.gpu_io[0] = 1;
    i64 r = kc3_kdev_gpu_vq((u8 *)&ks, sizeof ks, GPUQ, VQ_LEN, VGPU, VDEV_LEN);
    irq_restore(rf);
    return r <= 0 ? r : (i64)g32((const u8 *)(uintptr_t)G_DMA_GPU_RESP, 0);
}
_Static_assert(VGPU_W == 320u && VGPU_H == 200u && VGPU_CLIENT_H == 168u && VGPU_OVL_H == 32u &&
                   G_DMA_GPU_FB == 0x2387000ull && G_DMA_GPU_OVL == 0x23c7000ull &&
                   VGPU_RESP_OK_NODATA == 0x1100u && VGPU_RESP_OK_DISPLAY_INFO == 0x1101u,
               "VGPU constants ABI mismatch");
static i64 gpu_cmd_run(i64 op, i64 a0, i64 a1, i64 a2, u64 ms, int cap) {
    i64 p = kcore_leaf_gpu_cmd_all((u8 *)(uintptr_t)G_DMA_GPU_CMD, 64, op, a0, a1, a2);
    return p <= 0 ? (op >= 0 ? AOS_EINVAL : p) : gpu_cmd_sync_impl((u32)(p & 0xffffu), (u32)((u64)p >> 16), ms, cap);
}
static int gpu_run_seq_ok(i64 seq, i64 lo, i64 hi, u64 ms) {
    for (i64 idx = lo; idx < hi; ++idx)
        if (gpu_cmd_run(-1 - seq, idx, 0, 0, ms, 1) != (i64)VGPU_RESP_OK_NODATA) return 0;
    return 1;
}
static void gpu_paint(i64 mode) {
    (void)kcore_leaf_gpu_paint((u8 *)(uintptr_t)G_DMA_GPU_FB, (i64)VGPU_W * VGPU_H * 4,
                               (u8 *)(uintptr_t)G_DMA_GPU_OVL, (i64)VGPU_W * VGPU_OVL_H * 4, mode);
}
void cmd_gpuinput(void) {
    if (!ks.gpu_up || !ks.inp_up) {
        print("gpuinput result=fail reason=devices-down\n");
        return;
    }
    u8 *resp = (u8 *)(uintptr_t)G_DMA_GPU_RESP, *evt = (u8 *)(uintptr_t)G_DMA_INP_EVT;
    gpu_paint(0);
    i64 v[30];
    for (unsigned k = 0; k < 2; ++k) {
        memset(resp, 0, 408);
        v[k] = gpu_cmd_run(-1, (i64)k, 0, 0, 500, 0);
    }
    (void)kc3_kdev_gpuinput_pack((const u8 *)&ks, sizeof ks, resp, 408, (u8 *)v, sizeof v);
    for (unsigned k = 0; k < 9; ++k) v[4 + k] = gpu_cmd_run(-1, (i64)(k + 2), 0, 0, 500, 0);
    memset(evt, 0, 16);
    u64 irf = irq_save_disable();
    __atomic_store_n(&ks.inp_kdone, 0, __ATOMIC_RELEASE);
    i64 ip = vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT);
    if (ip == 0) vdev_notify(VINP, VDEV_LEN, 0);
    v[15] = (ip == 0 && kdev_wait_done(&ks.inp_kdone, 500, 0) && vinp_poll_event(INPQ, VQ_LEN) == 1);
    irq_restore(irf);
    v[16] = (i64)ks.irq_count[2];
    v[17] = (i64)ks.irq_count[3];
    static u8 cap32_tbl[CAP32_LEN];
    (void)kc3_kdev_gpuinput_cap32(cap32_tbl, sizeof cap32_tbl, objs, OBJS_LEN, (u8 *)v, sizeof v);
    emit_fmt(2, v, sizeof v, evt, 16, 0, 0);
}

/* ---- Capstone VirtIO-Blk / Net / GPU / Input extensions ---- */
static i64 capstone_vdev_reset_sync(int is_net, u64 timeout_ms) {
    u8 *mmio = is_net ? VNET : VBLK;
    (void)kc3_kdev_reset_mmio(mmio, VDEV_LEN, (u8 *)&ks, sizeof ks, 0);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    i64 st;
    while ((st = kc3_kdev_reset_mmio(mmio, VDEV_LEN, (u8 *)&ks, sizeof ks, 1)) > 0 && rdtsc() - t0 <= lim)
        __asm__ volatile("pause" ::: "memory");
    int ok = (st == 0);
    if (!ok && !is_net) (void)kc3_kdev_reset_mmio(mmio, VDEV_LEN, (u8 *)&ks, sizeof ks, 2);
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 act = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 0, is_net, ok, 0);
    if (act & 1) {
        capstone_afs_dev_complete_locked(ks.blk_cur_tok, ks.blk_cur_resv, ks.blk_cur_op, ks.blk_owner_gen, 0, 1);
        ks.blk_cur_tok = ks.blk_cur_resv = ks.blk_cur_op = 0;
    }
    if (act & 4) (void)pin_ioapic(0, 0, 0, 1);
    if (act & 2) (void)pin_ioapic(0, 1, 0, 1);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok ? 0 : AOS_EIO;
}
i64 capstone_blk_reset_sync(u64 ms) { return capstone_vdev_reset_sync(0, ms); }
i64 capstone_net_reset_sync(u64 ms) { return capstone_vdev_reset_sync(1, ms); }

i64 capstone_blk_init(u64 gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    ks.io_cmd = 4;
    ks.io_a0 = gen;
    i64 rc = kc3_kdev_boot_step((u8 *)&ks, sizeof ks, VBLK, VDEV_LEN, BLKQ, VQ_LEN);
    if (rc == -103) capstone_blk_quarantine_latch_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc == -102) vdev_reset(VBLK, VDEV_LEN);
    return (rc == -102 || rc == -103) ? AOS_EIO : rc;
}
i64 capstone_blk_io(unsigned d, u64 gen, u64 op, u64 sector, u64 phys, u64 rtok) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 chk = blk_mmio_run(5, (u64)(d + 1) | (op << 32), gen, sector);
    if (chk < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return chk;
    }
    if (chk == 1) {
        i64 r = blk_mmio_run(3, 0, 0, 0);
        if (r != AOS_EAGAIN) {
            capstone_afs_dev_complete_locked(ks.blk_cur_tok, ks.blk_cur_resv, ks.blk_cur_op, ks.blk_owner_gen, r == 1, 1);
            ks.blk_cur_tok = ks.blk_cur_resv = ks.blk_cur_op = 0;
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        return r;
    }
    u64 srf = spin_lock_irqsave(&sched_lock), tok = 0, resv = 0;
    int resv_lost = 0;
    i64 rc = capstone_afs_dev_submit_locked(gen, op, sector, rtok, &tok, &resv, &resv_lost);
    if (rc == 0) {
        rc = blk_mmio_run(4, (u64)(d + 1) | (op << 32), sector, phys);
        if (rc == 0) {
            ks.blk_cur_tok = tok;
            ks.blk_cur_resv = resv;
            ks.blk_cur_op = op;
        } else capstone_afs_dev_complete_locked(tok, resv, op, gen, 0, 0);
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    if (resv_lost) capstone_afs_resv_authority_lost_framelocked();
    spin_unlock_irqrestore(&frame_lock, rf);
    return rc;
}

static i64 cap_irq_gate_common(unsigned w, unsigned d, u64 gen, int is_ack) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int live = w == 0 ? (int)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 7, (i64)gen, 0, 0)
                      : netbroker_nic_is_live_locked(gen);
    i64 r = pin_ioapic(5, w, (ks.dma_quarantined ? 1u : 0u) | (live ? 2u : 0u) | (is_ack ? 4u : 0u), (i64)d);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}
i64 capstone_blk_irq_gate(unsigned w, unsigned d, u64 gen, int ack) { return w == 0 ? cap_irq_gate_common(0, d, gen, ack) : AOS_EPERM; }
i64 capstone_net_irq_gate(unsigned d, u64 gen, int ack) { return cap_irq_gate_common(1, d, gen, ack); }
int capstone_blk_idle_locked(u64 gen) { return (int)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 6, (i64)gen, 0, 0); }
void capstone_blk_close_locked(u64 gen) {
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 4, (i64)gen, 0, 0);
    (void)pin_ioapic(0, 0, 0, 1);
}
void capstone_blk_quarantine_latch_locked(void) {
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 5, 0, 0, 0);
    (void)pin_ioapic(0, 0, 0, 1);
}
int capstone_dma_quarantined(void) { return (int)__atomic_load_n(&ks.dma_quarantined, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_needs_reset(void) { return (int)__atomic_load_n(&ks.blk_saw_needs_reset, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_cfg_irq(void) { return (int)__atomic_load_n(&ks.blk_saw_cfg_irq, __ATOMIC_ACQUIRE); }
static void capstone_dev_clear_owner(unsigned w, unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)pin_ioapic(4, w, 0, (i64)d);
    spin_unlock_irqrestore(&frame_lock, rf);
}
void capstone_blk_clear_owner(unsigned d) { capstone_dev_clear_owner(0, d); }
void capstone_net_clear_owner(unsigned d) { capstone_dev_clear_owner(1, d); }
void capstone_net_mask_pin(int masked) { (void)pin_ioapic(0, 1, 0, masked); }
int capstone_net_reinit_queues(void) {
    int ok = net_bringup();
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 11, ok, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

int capstone_display_quarantined(void) { return (int)kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, 4); }
static int gpu_lock_acquire(u64 ms) {
    u64 t0 = rdtsc(), lim = ms * tsc_khz;
    for (;;) {
        i64 r = kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, 0);
        if (r != 0) return r == 1;
        if (rdtsc() - t0 > lim) return 0;
        u64 rf = irq_save_disable();
        __asm__ volatile("sti; pause; cli" ::: "memory");
        irq_restore(rf);
    }
}
int capstone_gpu_boot_init(void) {
    if (!ks.gpu_up) return 0;
    memset((void *)(uintptr_t)G_DMA_GPU_FB, 0, (size_t)VGPU_W * VGPU_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_OVL, 0, (size_t)VGPU_W * VGPU_OVL_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_RESP, 0, 408);
    return gpu_cmd_run(-2, 0, 0, 0, 500, 1) == (i64)VGPU_RESP_OK_DISPLAY_INFO && gpu_run_seq_ok(1, 1, 6, 500);
}
i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va, u64 ms) {
    if (!ks.gpu_up || capstone_display_quarantined()) return AOS_EIO;
    if (!gpu_lock_acquire(ms)) return capstone_display_quarantined() ? AOS_EIO : AOS_EBUSY;
    u64 gp[6] = {band, rx, ry, rw, rh, 0};
    (void)kc2_kdev_gpu_commit_prep((u8 *)gp, sizeof gp);
    i64 rc = 0;
    for (u32 y = 0; y < rh && rc == 0; ++y)
        if (!dom_copy_from_user(d, (u8 *)(uintptr_t)(gp[0] + (u64)y * gp[5]), buf_va + (u64)y * gp[1], gp[1]))
            rc = AOS_EFAULT;
    if (rc == 0 && (gpu_cmd_run(4, (i64)gp[2], (i64)gp[3], (i64)gp[4], ms, 1) != (i64)VGPU_RESP_OK_NODATA ||
                    gpu_cmd_run(5, (i64)gp[2], (i64)gp[3], (i64)gp[4], ms, 1) != (i64)VGPU_RESP_OK_NODATA))
        rc = AOS_EIO;
    (void)kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, rc == AOS_EIO ? 2 : 1);
    return rc;
}
i64 capstone_gpu_emergency_takeover(u64 ms) {
    gpu_paint(1);
    if (!ks.gpu_up || capstone_display_quarantined()) return AOS_EIO;
    if (!gpu_lock_acquire(ms > 1100ull ? ms : 1100ull)) {
        (void)kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, 3);
        return AOS_EIO;
    }
    gpu_paint(1);
    int ok = gpu_run_seq_ok(2, 0, 3, ms);
    (void)kc3_kdev_gpu_lock((u8 *)&ks, sizeof ks, ok ? 1 : 2);
    return ok ? 0 : AOS_EIO;
}

void capstone_inp_boot_init(void) {
    if (!ks.inp_up) return;
    (void)inp_run_locked(0u, 0, 0, 0);
    memset((void *)(uintptr_t)G_DMA_INP_EVT, 0, 16);
    if (vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT) == 0) vdev_notify(VINP, VDEV_LEN, 0);
}
int capstone_inp_try_pop(void *out32) { return (int)inp_run_locked(2u, out32, 0, 0); }
int capstone_inp_arm_wait(unsigned d, void *out32, u64 *srf_out) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    inp_st.op = 3u | (d << 8);
    if (kc3_kdev_inp_op((u8 *)&ks, sizeof ks, (u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_st, sizeof inp_st) == 1) {
        memcpy(out32, inp_st.ev, 32);
        spin_unlock_irqrestore(&inp_lock, rf);
        return 1;
    }
    spin_lock(&sched_lock);
    if (kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 8, (i64)d) == 1)
        sched_set(st, ST_LEN, d, DS_BLOCKED);
    spin_unlock(&inp_lock);
    *srf_out = rf;
    return 0;
}
void capstone_inp_clear_waiter(unsigned d) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    inp_st.op = 4u | (d << 8);
    (void)kc3_kdev_inp_op((u8 *)&ks, sizeof ks, (u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_st, sizeof inp_st);
    spin_lock(&sched_lock);
    (void)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 7, (i64)d);
    spin_unlock(&sched_lock);
    spin_unlock_irqrestore(&inp_lock, rf);
}
#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    (void)kc2_inp_inject_ovf((u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_st, 32, (i64)(clock_ns() / 1000ull));
    spin_unlock_irqrestore(&inp_lock, rf);
}
#endif
