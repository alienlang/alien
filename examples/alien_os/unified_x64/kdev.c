/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block, network, GPU and input device trampoline.
 * MMIO sequences, IOAPIC pin gating, virtqueue dataplanes, reset, GPU/Input FSMs live in
 * MIR-verified Typed Alien-S leaves (kernel_emit.aln + capstone_kcore{,2,3,4}_leaves.aln). */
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
struct inp_mev {
    u32 op, head, tail, res;
    u64 seq, overflow;
    u8 ev[32];
};
struct kdev_priv {
    struct kdev_state ks;
    struct irqline lines[4];
    struct inp_mev inp_st;
    struct cap_inp_event inp_ring[32];
};
_Static_assert(sizeof(struct kdev_priv) == 1464 && offsetof(struct kdev_priv, lines) == 280 &&
                   offsetof(struct kdev_priv, inp_st) == 376 && offsetof(struct kdev_priv, inp_ring) == 440,
               "kdev_priv ABI mismatch with capstone_kcore4_leaves.aln");

static _Alignas(8) struct kdev_priv kd = {
    .ks = {.inp_waiter_slot = -1},
    .lines = {{GSI_BLK, VEC_BLK, -1, 0, 0},
              {GSI_NET, VEC_NET, -1, 1, 0},
              {GSI_GPU, VEC_GPU, -1, 0, 0},
              {GSI_INP, VEC_INP, -1, 0, 0}},
};
#define ks (kd.ks)
static volatile u32 dev_lock, io_lock, inp_lock;

static i64 kd_ioapic(unsigned op, unsigned w, unsigned fl, i64 a0, int locked) {
    u64 rf = locked ? 0 : spin_lock_irqsave(&io_lock);
    i64 r = kc4_kdev_ioapic_op((u8 *)&kd, sizeof kd, IOAPIC, 4096, (i64)(op | (w << 8) | (fl << 16)), a0);
    if (!locked) spin_unlock_irqrestore(&io_lock, rf);
    return r;
}
static i64 blk_mmio_run(u64 cmd, u64 a0, u64 a1, u64 a2) {
    ks.io_cmd = cmd;
    ks.io_a0 = a0;
    ks.io_a1 = a1;
    ks.io_a2 = a2;
    return kc3_kdev_blk_mmio((u8 *)&kd, sizeof kd, BLKQ, VQ_LEN, VBLK, VDEV_LEN);
}
static inline u64 irq_save_disable(void) {
    u64 flags;
    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) :: "memory");
    return flags;
}
static inline void irq_restore(u64 flags) {
    if (flags & 0x200ull) __asm__ volatile("sti" ::: "memory");
}
static i64 kd_core(void *a, i64 alen, void *b, i64 blen, u64 w0, u64 w1, u64 w2, u64 w3, u64 op) {
    u64 c[5] = {w0, w1, w2, w3, op};
    return kc4_core_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}
static int net_bringup(void) {
    return kd_core(VNET, VDEV_LEN, NETQ, 2048, 1ull | (2ull << 8) | (G_DMA_NETRX << 16), 0, 0, 0, 22) == 0;
}
void dev_boot(void) {
    u8 *const mm[4] = {VBLK, VNET, VGPU, VINP}, *const qs[4] = {BLKQ, NETQ, GPUQ, INPQ};
    for (unsigned i = 0; i < 4; ++i) {
        ks.io_cmd = i;
        if (kd_ioapic(7, i, 0, kc3_kdev_boot_step((u8 *)&kd, sizeof kd, mm[i], VDEV_LEN, qs[i], i == 1 ? 2048 : VQ_LEN),
                      0) != 0)
            panic("ioapic_route");
    }
}
int dev_blk_ok(void) { return (int)ks.blk_up; }
int dev_net_ok(void) { return (int)ks.net_up; }
int dev_gpu_ok(void) { return (int)ks.gpu_up; }
int dev_inp_ok(void) { return (int)ks.inp_up; }

static i64 inp_op(u32 op_d, void *buf, i64 blen, i64 a0) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    i64 r = kc4_kdev_inp_op((u8 *)&kd, sizeof kd, (u8 *)buf, blen, (i64)op_d, a0);
    spin_unlock_irqrestore(&inp_lock, rf);
    return r;
}
static i64 kdev_run_fsm(int is_gpu, u64 *ctx, u8 *buf4k, unsigned d, u64 buf_va, u64 ms);
void dev_irq(unsigned which) {
    u64 ctx[14] = {5, 0, 0, 0, 0, 0, 0, which, capstone_mode};
    (void)kdev_run_fsm(0, ctx, 0, 0, 0, 0);
}

static int kdev_wait_done(volatile u64 *flag, u64 timeout_ms, int pause_mode) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (!__atomic_load_n(flag, __ATOMIC_ACQUIRE)) {
        if (timeout_ms && rdtsc() - t0 > lim) return 0;
        if (pause_mode) __asm__ volatile("sti; pause; cli" ::: "memory");
        else __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    return 1;
}
static i64 kdev_run_fsm(int is_gpu, u64 *ctx, u8 *buf4k, unsigned d, u64 buf_va, u64 ms) {
    u8 *cr = (u8 *)(uintptr_t)G_DMA_GPU_CMD;
    u64 rf = 0;
    for (i64 act; (act = is_gpu ? kc4_kdev_gpu_fsm((u8 *)&kd, sizeof kd, cr, 4096, (u8 *)ctx, 46 * 8)
                                : kc4_kdev_ops_fsm((u8 *)&kd, sizeof kd, (u8 *)ctx, 14 * 8)) != 0;) {
        if (is_gpu) {
            if (act == 1) {
                u64 irf = irq_save_disable();
                ks.gpu_io[0] = 0;
                ks.gpu_io[1] = ctx[4];
                ks.gpu_io[2] = ctx[5];
                ks.gpu_io[3] = ctx[6];
                i64 r = kc3_kdev_gpu_vq((u8 *)&kd, sizeof kd, GPUQ, VQ_LEN, VGPU, VDEV_LEN) != 0
                            ? (ctx[6] ? AOS_EIO : -1)
                        : !kdev_wait_done(&ks.gpu_kdone, ms, (int)ctx[6])
                            ? (ctx[6] ? ((void)kd_core(&kd, sizeof kd, 0, 0, 3, 0, 0, 0, 27), AOS_EIO) : -3)
                            : (ks.gpu_io[0] = 1, kc3_kdev_gpu_vq((u8 *)&kd, sizeof kd, GPUQ, VQ_LEN, VGPU, VDEV_LEN));
                irq_restore(irf);
                ctx[3] = (u64)(r <= 0 ? r : (i64)g32(cr, 2048));
            } else if (act == 2)
                (void)kd_core((void *)(uintptr_t)G_DMA_GPU_FB, (i64)VGPU_W * VGPU_H * 4,
                              (void *)(uintptr_t)G_DMA_GPU_OVL, (i64)VGPU_W * VGPU_OVL_H * 4, ctx[7], 0, 0, 0, 18);
            else if (act == 3)
                ctx[3] = (u64)dom_copy_from_user(d, (u8 *)(uintptr_t)(ctx[13] + ctx[12] * ctx[15]),
                                                 buf_va + ctx[12] * ctx[14], ctx[14]);
            else if (act == 4) {
                u64 t0 = rdtsc(), lim = (ctx[0] == 3 ? ctx[7] : ms) * tsc_khz;
                for (i64 r;;) {
                    if ((r = kd_core(&kd, sizeof kd, 0, 0, 0, 0, 0, 0, 27)) != 0) {
                        ctx[3] = (u64)(r == 1);
                        break;
                    }
                    if (rdtsc() - t0 > lim) {
                        ctx[3] = 0;
                        break;
                    }
                    u64 irf = irq_save_disable();
                    __asm__ volatile("sti; pause; cli" ::: "memory");
                    irq_restore(irf);
                }
            } else if (act == 5) {
                static u8 cap32_tbl[CAP32_LEN];
                u8 *evt = (u8 *)(uintptr_t)G_DMA_INP_EVT;
                memset(evt, 0, 16);
                u64 irf = irq_save_disable();
                __atomic_store_n(&ks.inp_kdone, 0, __ATOMIC_RELEASE);
                i64 ip = kc4_kdev_vinp_op(INPQ, VQ_LEN, VINP, VDEV_LEN, 1, (i64)G_DMA_INP_EVT);
                ctx[31] = (u64)(ip == 0 && kdev_wait_done(&ks.inp_kdone, 500, 0) &&
                                kc4_kdev_vinp_op(INPQ, VQ_LEN, VINP, VDEV_LEN, 0, 0) == 1);
                irq_restore(irf);
                ctx[32] = ks.irq_count[2];
                ctx[33] = ks.irq_count[3];
                ctx[46] = 29;
                (void)kc4_core_op(cap32_tbl, sizeof cap32_tbl, objs, OBJS_LEN, (u8 *)(ctx + 16), 31 * 8);
                emit_fmt(2, ctx + 16, 240, evt, 16, 0, 0);
            }
            continue;
        }
        u64 a0 = ctx[3], a1 = ctx[4], a2 = ctx[5], a3 = ctx[6];
        if (act == 1) {
            if (a0)
                rf = spin_lock_irqsave(&frame_lock);
            else
                spin_lock(&dev_lock);
        } else if (act == 2) {
            if (a0)
                spin_unlock_irqrestore(&frame_lock, rf);
            else
                spin_unlock(&dev_lock);
        } else if (act == 3)
            ctx[2] = (u64)kd_core(VBLK, VDEV_LEN, BLKQ, VQ_LEN, 2ull | (1ull << 8) | (G_DMA_BLKQ << 16), 0, 0, 0, 22);
        else if (act == 4)
            memcpy(a0 ? (void *)(uintptr_t)G_DMA_STAGE : buf4k, a0 ? buf4k : (const void *)(uintptr_t)G_DMA_STAGE,
                   4096);
        else if (act == 5)
            ctx[2] = (u64)kd_ioapic((unsigned)a0, (unsigned)a1, (unsigned)a2, (i64)a3, 0);
        else if (act == 6)
            ctx[2] = (u64)blk_mmio_run(a0, a1, a2, a0 == 1 ? (a3 | ((u64)cpu_id() << 8)) : a3);
        else if (act == 7)
            ctx[2] = (u64)kdev_wait_done(&ks.blk_kdone, a0, (int)a1);
        else if (act == 8)
            ctx[2] = (u64)kd_core(a0 ? VNET : VBLK, VDEV_LEN, &kd, sizeof kd, a1, 0, 0, 0, 26);
        else if (act == 9)
            ctx[2] = rdtsc();
        else if (act == 10)
            __asm__ volatile("pause" ::: "memory");
        else if (act == 11 || act == 15) {
            capstone_afs_dev_complete_locked(ks.blk_cur_tok, ks.blk_cur_resv, ks.blk_cur_op, ks.blk_owner_gen,
                                             act == 15 ? (int)a0 : 0, 1);
            ks.blk_cur_tok = ks.blk_cur_resv = ks.blk_cur_op = 0;
        } else if (act == 12) {
            ks.io_cmd = a0;
            ks.io_a0 = a1;
            ks.io_a1 = a2;
            ks.io_a2 = a3;
            ctx[2] = (u64)kc3_kdev_net_mmio((u8 *)&kd, sizeof kd, NETQ, 2048, VNET, VDEV_LEN);
        } else if (act == 13)
            memcpy((void *)(uintptr_t)a1, (const void *)(uintptr_t)a2, a3);
        else if (act == 14) {
            u64 srf = spin_lock_irqsave(&sched_lock), tok = 0, resv = 0;
            int rl = 0;
            i64 rc = capstone_afs_dev_submit_locked(a0, a1, a2, a3, &tok, &resv, &rl);
            if (rc == 0) {
                rc = blk_mmio_run(4, (ctx[7] + 1) | (a1 << 32), a2, ctx[11]);
                if (rc == 0) {
                    ks.blk_cur_tok = tok;
                    ks.blk_cur_resv = resv;
                    ks.blk_cur_op = a1;
                } else
                    capstone_afs_dev_complete_locked(tok, resv, a1, a0, 0, 0);
            }
            spin_unlock_irqrestore(&sched_lock, srf);
            if (rl) capstone_afs_resv_authority_lost_framelocked();
            ctx[2] = (u64)rc;
        } else if (act == 16)
            ctx[2] = (u64)blk_done(BLKQ, VQ_LEN);
        else if (act == 17)
            delay_us(a0);
        else if (act == 18)
            ctx[2] = (u64)net_bringup();
        else if (act == 19)
            panic("block request never completed");
        else if (act == 20) {
            u8 *const mm[4] = {VBLK, VNET, VGPU, VINP};
            ctx[2] = (u64)kd_core(&kd, sizeof kd, mm[a0], VDEV_LEN, a0, a1, 0, 0, 24);
        } else if (act == 21) {
            i64 ws = -1;
            for (unsigned i = 0; i < 64 && kc4_kdev_vinp_op(INPQ, VQ_LEN, VINP, VDEV_LEN, 0, 0) == 1; ++i) {
                i64 w = inp_op(1u, (void *)(uintptr_t)G_DMA_INP_EVT, 16, (i64)(clock_ns() / 1000ull));
                if (w >= 0) ws = w;
                (void)kc4_kdev_vinp_op(INPQ, VQ_LEN, VINP, VDEV_LEN, 1, (i64)G_DMA_INP_EVT);
            }
            if (ws >= 0) capstone_inp_wake_slot((unsigned)ws);
        } else if (act == 22) {
            if (a0 == 1 && capstone_mode) netbroker_on_irq();
            if (a1 & 8) kick_cpu((unsigned)ks.blk_kcpu);
            if (a1 & 16) dom_irq_wake((int)(a1 >> 16), (unsigned)a0);
            (void)kc3_kern_lapic_op(LAPIC, LAPIC_LEN, (u8 *)percpu, sizeof percpu, 6, 0);
        }
    }
    return (i64)ctx[is_gpu ? 3 : 2];
}
static i64 blk_kernel_xfer(u64 sector, u64 bytes, u8 *buf4k, int is_write, int auto_init, u64 timeout_ms, int cap) {
    u64 ctx[14] = {0, 0, 0, 0, 0, 0, 0, sector, bytes, buf4k != 0, (u64)is_write, (u64)auto_init, timeout_ms, (u64)cap};
    return kdev_run_fsm(0, ctx, buf4k, 0, 0, 0);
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
    u64 ctx[14] = {2, 0, 0, 0, 0, 0, 0, d, obj, op, arg, phys};
    return kdev_run_fsm(0, ctx, 0, 0, 0, 0);
}
i64 irq_register(unsigned w, unsigned d) {
    spin_lock(&dev_lock);
    i64 r = kd_ioapic(2, w, 0, (i64)d, 0);
    spin_unlock(&dev_lock);
    return r;
}
i64 irq_ack(unsigned w, unsigned d) {
    return kd_ioapic(3, w, 0, (i64)d, 0);
}
i64 irq_take(unsigned w, unsigned d) {
    return kd_ioapic(6, w, 0, (i64)d, 1);
}
void dev_release(unsigned d) {
    u64 ctx[14] = {4, 0, 0, 0, 0, 0, 0, d, 2000ull * tsc_khz};
    (void)kdev_run_fsm(0, ctx, 0, 0, 0, 0);
}
void cmd_irqs(void) {
    u64 m[7] = {3, ks.irq_count[0], ks.irq_count[1], ks.irq_count[2], ks.irq_count[3], ks.irq_spurious, 0};
    emit_fmt(0, percpu, sizeof percpu, m, sizeof m, 0, 0);
}
void cmd_gpuinput(void) {
    if (!ks.gpu_up || !ks.inp_up)
        print("gpuinput result=fail reason=devices-down\n");
    else {
        u64 ctx[47] = {0};
        (void)kdev_run_fsm(1, ctx, 0, 0, 0, 500);
    }
}
int capstone_gpu_boot_init(void) {
    if (!ks.gpu_up) return 0;
    memset((void *)(uintptr_t)G_DMA_GPU_FB, 0, (size_t)VGPU_W * VGPU_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_OVL, 0, (size_t)VGPU_W * VGPU_OVL_H * 4);
    u64 ctx[47] = {1};
    return (int)kdev_run_fsm(1, ctx, 0, 0, 0, 500);
}
i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va, u64 ms) {
    u64 ctx[47] = {2, 0, 0, 0, 0, 0, 0, band, rx, ry, rw, rh};
    return kdev_run_fsm(1, ctx, 0, d, buf_va, ms);
}
i64 capstone_gpu_emergency_takeover(u64 ms) {
    u64 ctx[47] = {3, 0, 0, 0, 0, 0, 0, 0, ms};
    return kdev_run_fsm(1, ctx, 0, 0, 0, ms);
}
int capstone_display_quarantined(void) {
    return (int)kd_core(&kd, sizeof kd, 0, 0, 4, 0, 0, 0, 27);
}
static i64 capstone_vdev_reset_sync(int is_net, u64 ms) {
    u64 ctx[14] = {1, 0, 0, 0, 0, 0, 0, (u64)is_net, ms * tsc_khz};
    return kdev_run_fsm(0, ctx, 0, 0, 0, 0);
}
i64 capstone_blk_reset_sync(u64 ms) { return capstone_vdev_reset_sync(0, ms); }
i64 capstone_net_reset_sync(u64 ms) { return capstone_vdev_reset_sync(1, ms); }
i64 capstone_blk_init(u64 gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    ks.io_cmd = 4;
    ks.io_a0 = gen;
    i64 rc = kc3_kdev_boot_step((u8 *)&kd, sizeof kd, VBLK, VDEV_LEN, BLKQ, VQ_LEN);
    if (rc == -103) capstone_blk_quarantine_latch_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc == -102) vdev_reset(VBLK, VDEV_LEN);
    return (rc == -102 || rc == -103) ? AOS_EIO : rc;
}
i64 capstone_blk_io(unsigned d, u64 gen, u64 op, u64 sec, u64 phys, u64 rtok) {
    u64 ctx[14] = {3, 0, 0, 0, 0, 0, 0, d, gen, op, sec, phys, rtok};
    return kdev_run_fsm(0, ctx, 0, 0, 0, 0);
}

static i64 cap_irq_gate(unsigned w, unsigned d, u64 gen, int ack) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    ks.io_a0 = gen;
    unsigned live = w == 1 ? (unsigned)netbroker_nic_is_live_locked(gen) : 0u;
    i64 r = kd_ioapic(11, w, live | (ack ? 2u : 0u), (i64)d, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}
i64 capstone_blk_irq_gate(unsigned w, unsigned d, u64 gen, int ack) {
    return w == 0 ? cap_irq_gate(0, d, gen, ack) : AOS_EPERM;
}
i64 capstone_net_irq_gate(unsigned d, u64 gen, int ack) {
    return cap_irq_gate(1, d, gen, ack);
}
int capstone_blk_idle_locked(u64 gen) {
    return (int)kd_core(&kd, sizeof kd, 0, 0, 6, gen, 0, 0, 28);
}
void capstone_blk_close_locked(u64 gen) {
    (void)kd_ioapic(9, 0, 0, (i64)gen, 0);
}
void capstone_blk_quarantine_latch_locked(void) {
    (void)kd_ioapic(10, 0, 0, 0, 0);
}
int capstone_dma_quarantined(void) { return (int)__atomic_load_n(&ks.dma_quarantined, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_needs_reset(void) { return (int)__atomic_load_n(&ks.blk_saw_needs_reset, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_cfg_irq(void) { return (int)__atomic_load_n(&ks.blk_saw_cfg_irq, __ATOMIC_ACQUIRE); }
void capstone_blk_clear_owner(unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)kd_ioapic(4, 0, 0, (i64)d, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
}
void capstone_net_clear_owner(unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)kd_ioapic(4, 1, 0, (i64)d, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
}
void capstone_net_mask_pin(int masked) {
    (void)kd_ioapic(0, 1, 0, masked, 0);
}
int capstone_net_reinit_queues(void) {
    int ok = net_bringup();
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)kd_core(&kd, sizeof kd, 0, 0, 11, (u64)ok, 0, 0, 28);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}
void capstone_inp_boot_init(void) {
    if (!ks.inp_up) return;
    (void)inp_op(0u, 0, 0, 0);
    memset((void *)(uintptr_t)G_DMA_INP_EVT, 0, 16);
    (void)kc4_kdev_vinp_op(INPQ, VQ_LEN, VINP, VDEV_LEN, 1, (i64)G_DMA_INP_EVT);
}
int capstone_inp_try_pop(void *out32) {
    return (int)inp_op(2u, out32, 32, 0);
}
int capstone_inp_arm_wait(unsigned d, void *out32, u64 *srf_out) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    if (kc4_kdev_inp_op((u8 *)&kd, sizeof kd, (u8 *)out32, 32, (i64)(3u | (d << 8)), 0) == 1) {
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
    (void)kc4_kdev_inp_op((u8 *)&kd, sizeof kd, 0, 0, (i64)(4u | (d << 8)), 0);
    spin_lock(&sched_lock);
    (void)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 7, (i64)d);
    spin_unlock(&sched_lock);
    spin_unlock_irqrestore(&inp_lock, rf);
}
#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void) {
    (void)inp_op(5u, 0, 0, (i64)(clock_ns() / 1000ull));
}
#endif
