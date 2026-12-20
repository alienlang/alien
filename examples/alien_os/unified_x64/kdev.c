/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block and network devices on real IOAPIC interrupts. The
 * Alien-S leaves program the devices, virtqueues and IOAPIC; this glue owns the one-request-per-queue state,
 * wakes domains blocked in SYS_IRQ_WAIT and completes kernel ELF reads without busy polling. */
#include "kernel.h"
#include "capstone_ipc.h"

#define VBLK ((void *)(uintptr_t)G_VBLK_MMIO)
#define VNET ((void *)(uintptr_t)G_VNET_MMIO)
#define VGPU ((void *)(uintptr_t)G_VGPU_MMIO)
#define VINP ((void *)(uintptr_t)G_VINP_MMIO)
#define IOAPIC ((void *)(uintptr_t)G_IOAPIC)
#define BLKQ ((u8 *)(uintptr_t)G_DMA_BLKQ)
#define RXQ ((u8 *)(uintptr_t)G_DMA_NETRX)
#define TXQ ((u8 *)(uintptr_t)G_DMA_NETTX)
#define GPUQ ((u8 *)(uintptr_t)G_DMA_GPUQ)
#define INPQ ((u8 *)(uintptr_t)G_DMA_INPQ)
#define VDEV_LEN ((i64)G_VDEV_MMIO_SIZE)
#define BUSY_KERNEL (-1)

struct irqline {
    u32 pin, vec;
    volatile int owner;       /* registered domain or -1 */
    volatile int masked;      /* mask state last requested outside kernel reads (restored after them) */
    volatile u64 pending;     /* interrupts not yet consumed by SYS_IRQ_WAIT */
};
_Static_assert(sizeof(struct irqline) == 24 && offsetof(struct irqline, pin) == 0 &&
                   offsetof(struct irqline, owner) == 8 && offsetof(struct irqline, masked) == 12 &&
                   offsetof(struct irqline, pending) == 16,
               "irqline ABI mismatch with capstone_kcore2_leaves.aln");
static struct irqline lines[4] = {
    {GSI_BLK, VEC_BLK, -1, 0, 0},
    {GSI_NET, VEC_NET, -1, 1, 0},
    {GSI_GPU, VEC_GPU, -1, 0, 0},
    {GSI_INP, VEC_INP, -1, 0, 0},
};
volatile u64 irq_count[4], irq_spurious;
static volatile u32 dev_lock, io_lock;
static volatile int blk_kdone, gpu_kdone, inp_kdone;
static volatile unsigned blk_kcpu;
struct kdev_state {
    u64 blk_closed_gen, blk_owner_gen, blk_cur_tok, blk_cur_resv, blk_cur_op, rx_user_pa, rx_user_len;
    i64 blk_busy, rx_busy, tx_busy;
    u32 blk_up, net_up, gpu_up, inp_up, dma_quarantined, blk_saw_needs_reset, blk_saw_cfg_irq, res;
};
_Static_assert(sizeof(struct kdev_state) == 112 && offsetof(struct kdev_state, blk_closed_gen) == 0 &&
                   offsetof(struct kdev_state, blk_owner_gen) == 8 && offsetof(struct kdev_state, blk_cur_tok) == 16 &&
                   offsetof(struct kdev_state, rx_user_pa) == 40 && offsetof(struct kdev_state, rx_user_len) == 48 &&
                   offsetof(struct kdev_state, blk_busy) == 56 && offsetof(struct kdev_state, rx_busy) == 64 &&
                   offsetof(struct kdev_state, tx_busy) == 72 && offsetof(struct kdev_state, blk_up) == 80 &&
                   offsetof(struct kdev_state, net_up) == 84 && offsetof(struct kdev_state, gpu_up) == 88 &&
                   offsetof(struct kdev_state, inp_up) == 92 && offsetof(struct kdev_state, dma_quarantined) == 96 &&
                   offsetof(struct kdev_state, blk_saw_needs_reset) == 100 &&
                   offsetof(struct kdev_state, blk_saw_cfg_irq) == 104,
               "kdev_state ABI mismatch with capstone_kcore2_leaves.aln");
static struct kdev_state ks;

/* ---- Capstone Wave-2 GPU & Input kernel state ---- */
static volatile u32 gpu_busy_flag;
static volatile int display_quarantined;
static volatile u32 inp_lock;
static struct cap_inp_event inp_ring[32];
static struct {
    u32 op, head, tail, res;
    u64 seq, overflow;
} inp_meta;
static volatile int inp_waiter_slot = -1;
static int inp_cap_armed;

static void pin_mask(unsigned which, int masked) {
    u64 rf = spin_lock_irqsave(&io_lock);
    i64 pin = kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(4u | (which << 8)), masked, 0);
    ioapic_mask(IOAPIC, 4096, pin, masked);
    spin_unlock_irqrestore(&io_lock, rf);
}
/* Kernel reads unmask GSI_BLK temporarily (kernel=1) and then reinstate the recorded owner state (kernel=0),
 * so a Ring-3 owner that is masked awaiting SYS_IRQ_ACK stays masked across a concurrent ELF load. */
static void pin_kernel(unsigned which, int kernel) {
    u64 rf = spin_lock_irqsave(&io_lock);
    ioapic_mask(IOAPIC, 4096, lines[which].pin, kernel ? 0 : lines[which].masked);
    spin_unlock_irqrestore(&io_lock, rf);
}
static int net_bringup(void) {
    vq_reset(RXQ, VQ_LEN);
    vq_reset(TXQ, VQ_LEN);
    return vdev_init(VNET, VDEV_LEN, 1, (i64)G_DMA_NETRX, 2) == 0;
}
void dev_boot(void) {
    void *const mm[4] = {VBLK, VNET, VGPU, VINP};
    u8 *const qs[4] = {BLKQ, RXQ, GPUQ, INPQ};
    const u64 qpas[4] = {G_DMA_BLKQ, G_DMA_NETRX, G_DMA_GPUQ, G_DMA_INPQ};
    u32 *const ups[4] = {&ks.blk_up, &ks.net_up, &ks.gpu_up, &ks.inp_up};
    for (unsigned i = 0; i < 4; ++i) {
        u64 cf = (u64)kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(5u | (i << 8)), 0, 0);
        *ups[i] = (u32)(i == 1 ? net_bringup() : (vq_reset(qs[i], VQ_LEN), vdev_init(mm[i], VDEV_LEN, (i64)(cf & 255), (i64)qpas[i], (i64)((cf >> 8) & 255)) == 0));
        u32 mask = (i == 1 || !*ups[i]) ? 0x10000u : 0u;
        if (ioapic_route(IOAPIC, 4096, (i64)((cf >> 16) & 255), (i64)(((cf >> 24) & 255) | mask), 0) != 0) panic("ioapic_route");
    }
}
int dev_blk_ok(void) { return (int)ks.blk_up; }
int dev_net_ok(void) { return (int)ks.net_up; }
int dev_gpu_ok(void) { return (int)ks.gpu_up; }
int dev_inp_ok(void) { return (int)ks.inp_up; }

/* Device interrupt: acknowledge the device, complete a kernel read (kicking the waiting CPU), or record the
 * interrupt for the registered domain, mask the pin until SYS_IRQ_ACK and wake the domain. */
static int inp_ring_run_locked(u32 op, u8 ev[32]) {
    _Static_assert(sizeof(struct cap_inp_event) == 32 && sizeof(inp_meta) == 32,
                   "cap_inp_event/inp_meta ABI mismatch with capstone_kcore_leaves.aln");
    inp_meta.op = op;
    return kcore_leaf_inp_ring_op((u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_meta, sizeof inp_meta, ev, 32) == 1;
}

void dev_irq(unsigned which) {
    void *mmio = which == 0 ? VBLK : which == 1 ? VNET : which == 2 ? VGPU : VINP;
    i64 isr = vdev_isr(mmio, VDEV_LEN);
    if (which < 4) __atomic_add_fetch(&irq_count[which], 1, __ATOMIC_RELAXED);
    if (isr == 0) __atomic_add_fetch(&irq_spurious, 1, __ATOMIC_RELAXED);
    if (which >= 2) {
        if (isr != 0) __atomic_store_n(which == 2 ? &gpu_kdone : &inp_kdone, 1, __ATOMIC_RELEASE);
        if (which == 3 && capstone_mode && inp_cap_armed) {
            int wake_slot = -1;
            for (unsigned iter = 0; iter < 64 && vinp_poll_event(INPQ, VQ_LEN) == 1; ++iter) {
                u64 evb[4] = {g64((const u8 *)(uintptr_t)G_DMA_INP_EVT, 0), clock_ns() / 1000ull, 0, 0};
                u64 rf = spin_lock_irqsave(&inp_lock);
                (void)inp_ring_run_locked(0u, (u8 *)evb);
                if (inp_waiter_slot >= 0) wake_slot = inp_waiter_slot;
                spin_unlock_irqrestore(&inp_lock, rf);
                if (vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT) == 0) vdev_notify(VINP, VDEV_LEN, 0);
            }
            if (wake_slot >= 0) capstone_inp_wake_slot((unsigned)wake_slot);
        }
        lapic_eoi(LAPIC, LAPIC_LEN);
        return;
    }
    u32 st_reg = (which <= 1 && capstone_mode)
                     ? *(volatile u32 *)(uintptr_t)((which == 0 ? G_VBLK_MMIO : G_VNET_MMIO) + VM_STATUS)
                     : 0u;
    int owner = lines[which].owner;
    i64 act = kcore_leaf_dev_irq_classify(which, isr, st_reg, (i64)capstone_mode, ks.blk_busy, owner);
    if (act & 2) __atomic_store_n(&ks.blk_saw_cfg_irq, 1u, __ATOMIC_RELEASE);
    if (act & 4) __atomic_store_n(&ks.blk_saw_needs_reset, 1u, __ATOMIC_RELEASE);
    if (act & 1) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        ks.dma_quarantined = 1u;
        if (which == 0) ks.blk_up = 0u;
        else ks.net_up = 0u;
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    if (which == 1 && capstone_mode) netbroker_on_irq();
    if (act & 8) {
        __atomic_store_n(&blk_kdone, 1, __ATOMIC_RELEASE);
        kick_cpu(blk_kcpu);
    }
    if (act & 32) pin_mask(which, 1);
    if (act & 16) {
        __atomic_add_fetch(&lines[which].pending, 1, __ATOMIC_SEQ_CST);
        dom_irq_wake(owner, which);
    }
    lapic_eoi(LAPIC, LAPIC_LEN);
}

/* Kernel read of `bytes` into the DMA staging buffer; sleeps in HLT until the completion interrupt. */
static i64 blk_kernel_xfer(u64 sector, u64 bytes, u8 *buf4k, int is_write, int auto_init, u64 timeout_ms, int cap) {
    u64 rf = cap ? spin_lock_irqsave(&frame_lock) : (spin_lock(&dev_lock), 0ull);
    i64 st_chk = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 8, cap, auto_init, 0);
    if (st_chk == 1) {
        vq_reset(BLKQ, VQ_LEN);
        ks.blk_up = (u32)(vdev_init(VBLK, VDEV_LEN, 2, (i64)G_DMA_BLKQ, 1) == 0);
        st_chk = ks.blk_up ? kc2_kdev_state_op((u8 *)&ks, sizeof ks, 8, cap, 0, 0) : AOS_EIO;
    }
    if (st_chk < 0) {
        if (cap) spin_unlock_irqrestore(&frame_lock, rf);
        else spin_unlock(&dev_lock);
        return st_chk;
    }
    if (buf4k && is_write) memcpy((void *)(uintptr_t)G_DMA_STAGE, buf4k, 4096);
    ks.blk_busy = BUSY_KERNEL;
    blk_kdone = 0;
    blk_kcpu = cpu_id();
    pin_kernel(0, 1);
    i64 rc = blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector,
                        (i64)(G_DMA_STAGE | (is_write ? 1ULL : 0ULL)), (i64)bytes);
    if (rc == 0) vdev_notify(VBLK, VDEV_LEN, 0);
    if (cap) spin_unlock_irqrestore(&frame_lock, rf);
    else spin_unlock(&dev_lock);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    int timed_out = 0;
    while (rc == 0 && !__atomic_load_n(&blk_kdone, __ATOMIC_ACQUIRE)) {
        if (timeout_ms && rdtsc() - t0 > lim) {
            timed_out = 1;
            break;
        }
        if (cap) __asm__ volatile("sti; pause; cli" ::: "memory");
        else __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    if (cap) (void)spin_lock_irqsave(&frame_lock);
    else spin_lock(&dev_lock);
    i64 done = (rc == 0 && !timed_out) ? blk_done(BLKQ, VQ_LEN) : -2;
    if (done == 1 && buf4k && !is_write) memcpy(buf4k, (const void *)(uintptr_t)G_DMA_STAGE, 4096);
    ks.blk_busy = 0;
    pin_kernel(0, 0);
    if (cap) spin_unlock_irqrestore(&frame_lock, rf);
    else spin_unlock(&dev_lock);
    return done == 1 ? 0 : AOS_EIO;
}

i64 blk_kernel_read(u64 sector, u64 bytes) {
    if (!ks.blk_up || bytes == 0 || bytes > G_DMA_STAGE_LEN || (bytes & 511)) return -1;
    return blk_kernel_xfer(sector, bytes, 0, 0, 0, 0, 0);
}

static i64 blk_io(unsigned d, u64 op, u64 sector, u64 phys) {
    i64 chk = kcore_leaf_sys_check(0, ks.blk_up, (i64)op, ks.blk_busy, (i64)d + 1);
    if (chk < 0) return chk;
    if (chk == 1) {
        i64 r = blk_done(BLKQ, VQ_LEN);
        if (r == 0) return AOS_EAGAIN;
        ks.blk_busy = 0;
        return r == 1 ? 1 : AOS_EIO;
    }
    if (blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector, (i64)(phys | op), 4096) != 0) return AOS_EINVAL;
    ks.blk_busy = (i64)d + 1;
    vdev_notify(VBLK, VDEV_LEN, 0);
    return 0;
}
static void tx_reap(unsigned d) {
    if (ks.tx_busy == (i64)d + 1 && net_done(TXQ, VQ_LEN) > 0) ks.tx_busy = 0;
}
static i64 net_io(unsigned d, u64 op, u64 len, u64 phys) {
    tx_reap(d);
    i64 act = kcore_leaf_net_io_check(ks.net_up, (i64)op, (i64)len, ks.rx_busy, ks.tx_busy, (i64)d + 1);
    if (act < 0) return act;
    if (act == 0) {
        i64 r = net_done(RXQ, VQ_LEN);
        if (r == 0) return AOS_EAGAIN;
        u64 upa = ks.rx_user_pa;
        i64 got = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 9, r, 0, 0);
        if (got > 0 && upa)
            memcpy((void *)(uintptr_t)upa, (const void *)(uintptr_t)(G_DMA_NET_POOL + PG), (size_t)got);
        return got < 0 ? AOS_EIO : (r & 0xffffffff);
    }
    /* Stage through G_DMA_NET_POOL so VirtIO-Net only ever accesses its disjoint [G_DMA_NET_LO, G_DMA_NET_HI) aperture. */
    int is_tx = (act == 1);
    u64 pool_pa = is_tx ? G_DMA_NET_POOL : G_DMA_NET_POOL + PG;
    if (is_tx) memcpy((void *)(uintptr_t)pool_pa, (const void *)(uintptr_t)phys, len);
    else {
        ks.rx_user_pa = phys;
        ks.rx_user_len = len;
    }
    if (net_post(is_tx ? TXQ : RXQ, VQ_LEN, (i64)pool_pa, (i64)len, !is_tx) != 0) {
        if (!is_tx) ks.rx_user_pa = ks.rx_user_len = 0;
        return AOS_EINVAL;
    }
    if (is_tx) ks.tx_busy = (i64)d + 1;
    else ks.rx_busy = (i64)d + 1;
    vdev_notify(VNET, VDEV_LEN, is_tx);
    return 0;
}
/* SYS_BLK_IO after capability and pinned-page checks; `phys` lies in a DMA frame owned by `d`. */
i64 dev_io(unsigned d, u64 obj, u64 op, u64 arg, u64 phys) {
    spin_lock(&dev_lock);
    i64 r = AOS_EINVAL;
    if (obj == OBJ_BLK && op <= BLK_OP_STATUS) r = blk_io(d, op, arg, phys);
    else if (obj == OBJ_NET && op >= NET_OP_RX_POST && op <= NET_OP_RX_POLL) r = net_io(d, op, arg, phys);
    spin_unlock(&dev_lock);
    return r;
}

i64 irq_register(unsigned which, unsigned d) {
    spin_lock(&dev_lock);
    i64 pin = kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(0u | (which << 8)), (i64)d, 0);
    if (pin >= 0) pin_mask(which, 0);
    spin_unlock(&dev_lock);
    return pin >= 0 ? 0 : pin;
}
i64 irq_ack(unsigned which, unsigned d) {
    i64 pin = kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(1u | (which << 8)), (i64)d, 0);
    if (pin < 0) return pin;
    pin_mask(which, 0);
    return 0;
}
/* Consumes pending interrupts (called under sched_lock by SYS_IRQ_WAIT, see dev_irq's ordering). */
i64 irq_take(unsigned which, unsigned d) {
    if (lines[which].owner != (int)d) return AOS_EPERM;
    return (i64)__atomic_exchange_n(&lines[which].pending, 0, __ATOMIC_SEQ_CST);
}
static void dev_clear_owner_unlocked(unsigned which, unsigned d) {
    if (kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(2u | (which << 8)), (i64)d, 0) >= 0) pin_mask(which, 1);
}
/* Drops a reaped domain's IRQ bindings and in-flight requests: a block request is allowed to finish (it
 * always completes), a posted network buffer is cancelled by resetting the device. */
void dev_release(unsigned d) {
    for (unsigned w = 0; w < 2; ++w) dev_clear_owner_unlocked(w, d);
    u64 t0 = rdtsc(); /* teardown only: the domain was reaped with its request still queued */
    while (ks.blk_busy == (i64)d + 1) {
        spin_lock(&dev_lock);
        if (blk_done(BLKQ, VQ_LEN) != 0) ks.blk_busy = 0;
        spin_unlock(&dev_lock);
        if (ks.blk_busy && rdtsc() - t0 > 2000ull * tsc_khz) panic("block request never completed");
        if (ks.blk_busy) delay_us(50);
    }
    if (ks.rx_busy == (i64)d + 1 || ks.tx_busy == (i64)d + 1) {
        spin_lock(&dev_lock);
        ks.rx_user_pa = ks.rx_user_len = 0;
        (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 11, net_bringup(), 0, 0);
        spin_unlock(&dev_lock);
    }
}
void cmd_irqs(void) {
    u64 meta[7] = {3, irq_count[0], irq_count[1], irq_count[2], irq_count[3], irq_spurious, 0};
    u8 buf[384];
    i64 n = kc2_fmt_kern_msg((const u8 *)percpu, sizeof percpu, (const u8 *)meta, sizeof meta, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}

static inline u64 irq_save_disable(void) {
    u64 flags;
    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) :: "memory");
    return flags;
}
static inline void irq_restore(u64 flags) {
    if (flags & 0x200ull) __asm__ volatile("sti" ::: "memory");
}

static i64 gpu_cmd_sync_impl(u32 cmd_len, u32 resp_len, u64 timeout_ms, int cap_mode) {
    if (cap_mode && __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    u64 rflags = irq_save_disable();
    __atomic_store_n(&gpu_kdone, 0, __ATOMIC_RELEASE);
    if (vgpu_submit_cmd(GPUQ, VQ_LEN, (i64)G_DMA_GPU_CMD, (i64)cmd_len, (i64)G_DMA_GPU_RESP, (i64)resp_len) != 0) {
        irq_restore(rflags);
        return cap_mode ? AOS_EIO : -1;
    }
    vdev_notify(VGPU, VDEV_LEN, 0);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (!__atomic_load_n(&gpu_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > lim) {
            if (cap_mode) __atomic_store_n(&display_quarantined, 1, __ATOMIC_RELEASE);
            irq_restore(rflags);
            return cap_mode ? AOS_EIO : -3;
        }
        if (cap_mode) __asm__ volatile("sti; pause; cli" ::: "memory");
        else __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    i64 r = vgpu_poll_resp(GPUQ, VQ_LEN);
    irq_restore(rflags);
    if (r <= 0) return cap_mode ? AOS_EIO : -2;
    return (i64)g32((const u8 *)(uintptr_t)G_DMA_GPU_RESP, 0);
}

/* Exercises live VirtIO-GPU 2D (client scanout + kernel-only trusted overlay band), VirtIO-Input event
 * reception, and 32-slot capability handle CAP_FLAG_ONESHOT single-use + replay rejection. */
_Static_assert(VGPU_W == 320u && VGPU_H == 200u && VGPU_CLIENT_H == 168u && VGPU_OVL_H == 32u &&
                   G_DMA_GPU_FB == 0x2387000ull && G_DMA_GPU_OVL == 0x23c7000ull &&
                   VGPU_RESP_OK_NODATA == 0x1100u && VGPU_RESP_OK_DISPLAY_INFO == 0x1101u &&
                   VGPU_RESP_ERR_INVALID_PARAMETER == 0x1203u,
               "VGPU dimensions/responses ABI mismatch with capstone_kcore_leaves.aln");
static i64 gpu_run_seq_step(i64 seq, i64 idx, u64 timeout_ms, int cap_mode) {
    u8 *cmd = (u8 *)(uintptr_t)G_DMA_GPU_CMD;
    i64 packed = kcore_leaf_gpu_seq_cmd(cmd, 64, seq, idx);
    if (packed <= 0) return packed;
    return gpu_cmd_sync_impl((u32)(packed & 0xffffu), (u32)((u64)packed >> 16), timeout_ms, cap_mode);
}

void cmd_gpuinput(void) {
    if (!ks.gpu_up || !ks.inp_up) {
        print("gpuinput result=fail reason=devices-down\n");
        return;
    }
    u8 *resp = (u8 *)(uintptr_t)G_DMA_GPU_RESP;
    (void)kcore_leaf_gpu_paint((u8 *)(uintptr_t)G_DMA_GPU_FB, (i64)VGPU_W * VGPU_H * 4,
                               (u8 *)(uintptr_t)G_DMA_GPU_OVL, (i64)VGPU_W * VGPU_OVL_H * 4, 0);

    /* 1..4. GET_DISPLAY_INFO + Client FB + kernel overlay band sequence + rect policy check */
    i64 v[30];
    memset(resp, 0, 408);
    v[0] = gpu_run_seq_step(0, 0, 500, 0);
    memset(resp, 0, 408);
    v[1] = gpu_run_seq_step(0, 1, 500, 0);
    v[2] = g32(resp, 32);
    v[3] = g32(resp, 36);
    for (unsigned k = 0; k < 9; ++k) v[4 + k] = gpu_run_seq_step(0, (i64)(k + 2), 500, 0);
    i64 lim = (i64)VGPU_W | ((i64)VGPU_CLIENT_H << 16);
    v[13] = vgpu_rect_safe((i64)0 | ((i64)160 << 16), (i64)VGPU_W | ((i64)32 << 16), lim);
    v[14] = vgpu_rect_safe(0, (i64)VGPU_W | ((i64)VGPU_CLIENT_H << 16), lim);

    /* 5. Live VirtIO-Input event reception (interrupt-driven on GSI 19 / VEC_INP) */
    u8 *evt = (u8 *)(uintptr_t)G_DMA_INP_EVT;
    memset(evt, 0, 16);
    u64 inp_rflags = irq_save_disable();
    __atomic_store_n(&inp_kdone, 0, __ATOMIC_RELEASE);
    i64 inp_post = vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT);
    if (inp_post == 0) vdev_notify(VINP, VDEV_LEN, 0);
    u64 t0 = rdtsc();
    while (inp_post == 0 && !__atomic_load_n(&inp_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > 500ull * tsc_khz) break;
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    v[15] = (inp_post == 0 && __atomic_load_n(&inp_kdone, __ATOMIC_ACQUIRE) && vinp_poll_event(INPQ, VQ_LEN) == 1) ? 1 : 0;
    irq_restore(inp_rflags);
    v[16] = (i64)irq_count[2];
    v[17] = (i64)irq_count[3];

    /* 6. 32-slot generation-bearing CapHandle: CAP_FLAG_ONESHOT single-use + replay + ABA remint denial */
    static u8 cap32_tbl[CAP32_LEN];
    u32 plan[12][4];
    memset(cap32_tbl, 0, sizeof cap32_tbl);
    i64 np = kc2_gpuinput_cap32_plan((u8 *)plan, sizeof plan);
    for (i64 k = 0; k < np; ++k) {
        u32 kind = plan[k][0], dst = plan[k][1], a = plan[k][2], fl = plan[k][3];
        if (kind == 0)
            v[dst] = cap32_mint(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, (i64)a | ((i64)OBJ_CONSOLE << 32),
                                (i64)AOS_R_USE | ((i64)(CAP32_FLAG_LIVE | (fl ? CAP32_FLAG_ONESHOT : 0)) << 32));
        else if (kind == 1) v[dst] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[a], AOS_R_USE);
        else v[dst] = cap32_revoke_slot(cap32_tbl, CAP32_LEN, (i64)a);
    }
    u8 buf[512];
    i64 n = kc2_fmt_gpuinput((const u8 *)v, sizeof v, evt, 16, buf, sizeof buf);
    if (n > 0) uart_write((const char *)buf, (size_t)n);
}

/* ---- Capstone VirtIO-Blk extensions (all generation-qualified under FrameLock IRQ-save) ---- */
static inline u32 vblk_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_VBLK_MMIO + off); }

i64 blk_kernel_read_timeout(u64 sector, u64 bytes, u64 timeout_ms) {
    if (bytes == 0 || bytes > G_DMA_STAGE_LEN || (bytes & 511)) return AOS_EINVAL;
    return blk_kernel_xfer(sector, bytes, 0, 0, 0, timeout_ms, 1);
}

/* Kernel-internal 4 KiB VirtIO-Blk read/write for persistent authenticated AOSK manifest sectors (Region 3). */
i64 blk_kernel_rw4k_timeout(u64 sector, u8 *buf4k, int is_write, u64 timeout_ms) {
    if (!buf4k) return AOS_EINVAL;
    return blk_kernel_xfer(sector, 4096, buf4k, is_write, 1, timeout_ms, 1);
}

static int capstone_vdev_reset_poll(void *mmio, u64 mmio_base, u64 timeout_ms, u32 *st_out) {
    vdev_reset(mmio, VDEV_LEN);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    for (;;) {
        u32 st = *(volatile u32 *)(uintptr_t)(mmio_base + VM_STATUS);
        if (st == 0) {
            *st_out = 0;
            return 1;
        }
        if ((st & VD_S_NEEDS_RESET) || rdtsc() - t0 > lim) {
            *st_out = st;
            return 0;
        }
        __asm__ volatile("pause" ::: "memory");
    }
}

static i64 capstone_vdev_reset_sync(int is_net, u64 timeout_ms) {
    /* Caller must NOT hold frame_lock (vdev_reset may wait up to timeout_ms for VMM worker drain). */
    u32 st = 0;
    int ok = capstone_vdev_reset_poll(is_net ? VNET : VBLK, is_net ? G_VNET_MMIO : G_VBLK_MMIO, timeout_ms, &st);
    if (!ok && !is_net) {
        if (st & VD_S_NEEDS_RESET) __atomic_store_n(&ks.blk_saw_needs_reset, 1u, __ATOMIC_RELEASE);
        if (vblk_rd32(VM_INT_STATUS) & 2u) __atomic_store_n(&ks.blk_saw_cfg_irq, 1u, __ATOMIC_RELEASE);
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 act = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 0, is_net, ok, 0);
    if (act & 1) {
        /* A submission the reset retired never completed: no success evidence for its request. */
        capstone_afs_dev_complete_locked(ks.blk_cur_tok, ks.blk_cur_resv, ks.blk_cur_op, ks.blk_owner_gen, 0, 1);
        ks.blk_cur_tok = ks.blk_cur_resv = ks.blk_cur_op = 0;
    }
    if (act & 4) pin_mask(0, 1);
    if (act & 2) pin_mask(1, 1);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok ? 0 : AOS_EIO;
}

i64 capstone_blk_reset_sync(u64 timeout_ms) { return capstone_vdev_reset_sync(0, timeout_ms); }

_Static_assert(VQ_DESC == 0 && VQ_AVAIL == 128 && VQ_BLK_HDR == 768 && VQ_BLK_STATUS == 784 &&
                   VIRTIO_BLK_T_FLUSH == 4u && VQ_N == 8,
               "VirtIO-Blk flush VQ layout ABI mismatch with capstone_kcore_leaves.aln");
static i64 blk_submit_flush(void) {
    u8 *q = BLKQ;
    i64 next_idx = kcore_leaf_blk_prep_flush(q, VQ_LEN, (i64)G_DMA_BLKQ);
    if (next_idx < 0) return AOS_EINVAL;
    __atomic_thread_fence(__ATOMIC_RELEASE);
    q[VQ_AVAIL + 2] = (u8)(next_idx & 0xff);
    q[VQ_AVAIL + 3] = (u8)((next_idx >> 8) & 0xff);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    return 0;
}

i64 capstone_blk_init(u64 caller_dom_gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 pre = kc2_kdev_state_op((u8 *)&ks, sizeof ks, 1, (i64)caller_dom_gen, 0, 0);
    if (pre < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return pre;
    }
    i64 rc = kcore_leaf_capstone_blk_init((u8 *)VBLK, VDEV_LEN, BLKQ, VQ_LEN, (i64)G_DMA_BLKQ);
    if (rc != 0) {
        if (rc == -3) capstone_blk_quarantine_latch_locked();
        spin_unlock_irqrestore(&frame_lock, rf);
        if (rc == -2) vdev_reset(VBLK, VDEV_LEN);
        return AOS_EIO;
    }
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 2, (i64)caller_dom_gen, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return 0;
}

_Static_assert(BLK_OP_READ == 0 && BLK_OP_WRITE == 1 && BLK_OP_STATUS == 2 && BLK_OP_FLUSH == 6,
               "BLK_OP constants ABI mismatch with capstone_kcore_leaves.aln");
i64 capstone_blk_io(unsigned d, u64 caller_dom_gen, u64 op, u64 sector, u64 phys, u64 rtok) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 chk = kc2_kdev_blk_io_check((const u8 *)&ks, sizeof ks, (i64)((u64)(d + 1) | (op << 32)),
                                    (i64)caller_dom_gen, (i64)sector);
    if (chk < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return chk;
    }
    if (chk == 1) {
        i64 r = blk_done(BLKQ, VQ_LEN);
        if (r == 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EAGAIN;
        }
        ks.blk_busy = 0;
        capstone_afs_dev_complete_locked(ks.blk_cur_tok, ks.blk_cur_resv, ks.blk_cur_op, ks.blk_owner_gen, r == 1, 1);
        ks.blk_cur_tok = ks.blk_cur_resv = ks.blk_cur_op = 0;
        spin_unlock_irqrestore(&frame_lock, rf);
        return r == 1 ? 1 : AOS_EIO;
    }
    /* The submission binds the exact Files request the driver serves (its reply token) and is serialized with Cut 1
     * under sched_lock up to the device notification: a Files / blk_drv death is ordered entirely before it (refused)
     * or after it (issued work the device frontier drains). A Region-3 write reaches the device only for a live,
     * reservation-admitted Files write of this exact block, never an orphan of a dead Files generation, never twice. */
    u64 srf = spin_lock_irqsave(&sched_lock);
    u64 tok = 0, resv = 0;
    int resv_lost = 0;
    i64 rc = capstone_afs_dev_submit_locked(caller_dom_gen, op, sector, rtok, &tok, &resv, &resv_lost);
    if (rc == 0) {
        if (op == BLK_OP_FLUSH) rc = blk_submit_flush();
        else rc = blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector, (i64)(phys | op), 4096) == 0 ? 0 : AOS_EINVAL;
        if (rc == 0) {
            ks.blk_busy = (i64)d + 1;
            ks.blk_cur_tok = tok;
            ks.blk_cur_resv = resv;
            ks.blk_cur_op = op;
            vdev_notify(VBLK, VDEV_LEN, 0);
        } else {
            capstone_afs_dev_complete_locked(tok, resv, op, caller_dom_gen, 0, 0); /* never reached the device */
        }
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    if (resv_lost) capstone_afs_resv_authority_lost_framelocked();
    spin_unlock_irqrestore(&frame_lock, rf);
    return rc;
}

/* The device is up on driver generation drv_gen with nothing in flight (frame_lock held). */
int capstone_blk_idle_locked(u64 drv_gen) {
    return (int)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 6, (i64)drv_gen, 0, 0);
}

static i64 capstone_dev_irq_gate(unsigned which, unsigned d, int live_ok, int is_ack) {
    i64 pin = kc2_kdev_irq_op((u8 *)lines, sizeof lines, (i64)(3u | (which << 8)), (i64)d,
                              (i64)((ks.dma_quarantined ? 1u : 0u) | (live_ok ? 2u : 0u) | (is_ack ? 4u : 0u)));
    if (pin < 0) return pin;
    pin_mask(which, 0);
    return 0;
}

static void capstone_dev_clear_owner(unsigned which, unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    dev_clear_owner_unlocked(which, d);
    spin_unlock_irqrestore(&frame_lock, rf);
}

i64 capstone_blk_irq_gate(unsigned which, unsigned d, u64 caller_dom_gen, int is_ack) {
    if (which != 0) return AOS_EPERM;
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = capstone_dev_irq_gate(0, d, (int)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 7, (i64)caller_dom_gen, 0, 0), is_ack);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

void capstone_blk_close_locked(u64 dying_dom_gen) {
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 4, (i64)dying_dom_gen, 0, 0);
    pin_mask(0, 1);
}

void capstone_blk_quarantine_latch_locked(void) {
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 5, 0, 0, 0);
    pin_mask(0, 1);
}

int capstone_dma_quarantined(void) { return (int)__atomic_load_n(&ks.dma_quarantined, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_needs_reset(void) { return (int)__atomic_load_n(&ks.blk_saw_needs_reset, __ATOMIC_ACQUIRE); }
int capstone_blk_saw_cfg_irq(void) { return (int)__atomic_load_n(&ks.blk_saw_cfg_irq, __ATOMIC_ACQUIRE); }
void capstone_blk_clear_owner(unsigned d) { capstone_dev_clear_owner(0, d); }

/* ---- Capstone Wave-3 VirtIO-Net IRQ gate, reset & queue bringup ---- */
i64 capstone_net_irq_gate(unsigned d, u64 caller_dom_gen, int is_ack) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = capstone_dev_irq_gate(1, d, netbroker_nic_is_live_locked(caller_dom_gen), is_ack);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

void capstone_net_clear_owner(unsigned d) { capstone_dev_clear_owner(1, d); }

void capstone_net_mask_pin(int masked) { pin_mask(1, masked); }

i64 capstone_net_reset_sync(u64 timeout_ms) { return capstone_vdev_reset_sync(1, timeout_ms); }

int capstone_net_reinit_queues(void) {
    int ok = net_bringup();
    u64 rf = spin_lock_irqsave(&frame_lock);
    (void)kc2_kdev_state_op((u8 *)&ks, sizeof ks, 11, ok, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

/* ---- Capstone Wave-2 VirtIO-GPU 2D & VirtIO-Input kernel subsystems ---- */
int capstone_display_quarantined(void) { return __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE); }
static void gpu_lock_release(void) { __atomic_store_n(&gpu_busy_flag, 0u, __ATOMIC_RELEASE); }
static void gpu_unlock_if_live(void) {
    if (!__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) gpu_lock_release();
}

static int gpu_lock_acquire(u64 timeout_ms) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    for (;;) {
        if (__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return 0;
        if (__atomic_exchange_n(&gpu_busy_flag, 1u, __ATOMIC_ACQUIRE) == 0u) {
            if (__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) {
                gpu_lock_release();
                return 0;
            }
            return 1;
        }
        if (rdtsc() - t0 > lim) return 0;
        u64 rf = irq_save_disable();
        __asm__ volatile("sti; pause; cli" ::: "memory");
        irq_restore(rf);
    }
}

_Static_assert(VGPU_CMD_GET_DISPLAY_INFO == 256u && VGPU_CMD_RESOURCE_CREATE_2D == 257u &&
                   VGPU_CMD_SET_SCANOUT == 259u && VGPU_CMD_RESOURCE_FLUSH == 260u &&
                   VGPU_CMD_TRANSFER_TO_HOST_2D == 261u && VGPU_CMD_RESOURCE_ATTACH_BACKING == 262u &&
                   VGPU_FMT_B8G8R8A8_UNORM == 1u && VGPU_RES_CLIENT == 1u && VGPU_RES_OVERLAY == 2u,
               "VirtIO-GPU command/resource constants ABI mismatch with capstone_kcore_leaves.aln");
static i64 gpu_cmd_run_cap(i64 op, i64 a0, i64 a1, i64 a2, u32 resp_len, u64 timeout_ms) {
    u8 *cmd = (u8 *)(uintptr_t)G_DMA_GPU_CMD;
    i64 clen = kcore_leaf_gpu_build_cmd(cmd, 64, op, a0, a1, a2);
    if (clen < 0) return AOS_EINVAL;
    return gpu_cmd_sync_impl((u32)clen, resp_len, timeout_ms, 1);
}

static int gpu_run_seq_ok(i64 seq, i64 lo, i64 hi, u64 timeout_ms) {
    for (i64 idx = lo; idx < hi; ++idx)
        if (gpu_run_seq_step(seq, idx, timeout_ms, 1) != (i64)VGPU_RESP_OK_NODATA) return 0;
    return 1;
}

int capstone_gpu_boot_init(void) {
    if (!ks.gpu_up) return 0;
    memset((void *)(uintptr_t)G_DMA_GPU_FB, 0, (size_t)VGPU_W * VGPU_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_OVL, 0, (size_t)VGPU_W * VGPU_OVL_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_RESP, 0, 408);
    if (gpu_run_seq_step(1, 0, 500, 1) != (i64)VGPU_RESP_OK_DISPLAY_INFO) return 0;
    return gpu_run_seq_ok(1, 1, 6, 500);
}

i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va, u64 timeout_ms) {
    if (!ks.gpu_up || __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    if (!gpu_lock_acquire(timeout_ms))
        return __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE) ? AOS_EIO : AOS_EBUSY;
    u64 gp[6] = {band, rx, ry, rw, rh, 0};
    (void)kc2_kdev_gpu_commit_prep((u8 *)gp, sizeof gp);
    for (u32 y = 0; y < rh; ++y)
        if (!dom_copy_from_user(d, (u8 *)(uintptr_t)(gp[0] + (u64)y * gp[5]), buf_va + (u64)y * gp[1], gp[1])) {
            gpu_lock_release();
            return AOS_EFAULT;
        }
    if (gpu_cmd_run_cap(4, (i64)gp[2], (i64)gp[3], (i64)gp[4], 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA ||
        gpu_cmd_run_cap(5, (i64)gp[2], (i64)gp[3], (i64)gp[4], 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA) {
        gpu_unlock_if_live();
        return AOS_EIO;
    }
    gpu_lock_release();
    return 0;
}

static void gpu_paint_emergency_buffers(void) {
    (void)kcore_leaf_gpu_paint((u8 *)(uintptr_t)G_DMA_GPU_FB, (i64)VGPU_W * VGPU_H * 4,
                               (u8 *)(uintptr_t)G_DMA_GPU_OVL, (i64)VGPU_W * VGPU_OVL_H * 4, 1);
}

i64 capstone_gpu_emergency_takeover(u64 timeout_ms) {
    /* Fail-closed: blank buffers immediately even if quarantined/contended, then repeat after acquiring gpu_lock. */
    gpu_paint_emergency_buffers();
    if (!ks.gpu_up || __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    /* Wait > 2 * 500 ms max legitimate hold before latching permanent display quarantine on lock contention. */
    u64 lock_ms = timeout_ms > 1100ull ? timeout_ms : 1100ull;
    if (!gpu_lock_acquire(lock_ms)) {
        __atomic_store_n(&display_quarantined, 1, __ATOMIC_RELEASE);
        return AOS_EIO;
    }
    gpu_paint_emergency_buffers();
    if (!gpu_run_seq_ok(2, 0, 3, timeout_ms)) {
        gpu_unlock_if_live();
        return AOS_EIO;
    }
    gpu_lock_release();
    return 0;
}

void capstone_inp_boot_init(void) {
    if (!ks.inp_up) return;
    u64 rf = spin_lock_irqsave(&inp_lock);
    memset(&inp_meta, 0, sizeof inp_meta);
    inp_waiter_slot = -1;
    inp_cap_armed = 1;
    spin_unlock_irqrestore(&inp_lock, rf);
    memset((void *)(uintptr_t)G_DMA_INP_EVT, 0, 16);
    if (vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT) == 0) vdev_notify(VINP, VDEV_LEN, 0);
}

int capstone_inp_try_pop(void *out32) {
    u8 ev[32];
    u64 rf = spin_lock_irqsave(&inp_lock);
    int got = inp_ring_run_locked(1u, ev);
    spin_unlock_irqrestore(&inp_lock, rf);
    if (got) memcpy(out32, ev, 32);
    return got;
}

int capstone_inp_arm_wait(unsigned d, void *out32, u64 *srf_out) {
    u8 ev[32];
    u64 rf = spin_lock_irqsave(&inp_lock);
    if (inp_ring_run_locked(1u, ev)) {
        if (inp_waiter_slot == (int)d) inp_waiter_slot = -1;
        spin_unlock_irqrestore(&inp_lock, rf);
        memcpy(out32, ev, 32);
        return 1;
    }
    inp_waiter_slot = (int)d;
    /* IRQs are already masked by spin_lock_irqsave(&inp_lock); take sched_lock directly and hand off rf via *srf_out. */
    spin_lock(&sched_lock);
    if (kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 8, (i64)d) == 1)
        sched_set(st, ST_LEN, d, DS_BLOCKED);
    /* Release inp_lock while KEEPING sched_lock held (and IRQs masked) so sys_inp_recv
     * can atomically rewind RIP and call resched_locked with zero sleep/wake race! */
    spin_unlock(&inp_lock);
    *srf_out = rf;
    return 0;
}

void capstone_inp_clear_waiter(unsigned d) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    if (inp_waiter_slot == (int)d) inp_waiter_slot = -1;
    u64 srf = spin_lock_irqsave(&sched_lock);
    (void)kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 7, (i64)d);
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&inp_lock, rf);
}

#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    (void)kc2_inp_inject_ovf((u8 *)inp_ring, sizeof inp_ring, (u8 *)&inp_meta, sizeof inp_meta, (i64)(clock_ns() / 1000ull));
    spin_unlock_irqrestore(&inp_lock, rf);
}
#endif
