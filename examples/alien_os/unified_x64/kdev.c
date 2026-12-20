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
    volatile u64 pending;     /* interrupts not yet consumed by SYS_IRQ_WAIT */
    volatile int masked;      /* mask state last requested outside kernel reads (restored after them) */
};
static struct irqline lines[4] = {
    {GSI_BLK, VEC_BLK, -1, 0, 0},
    {GSI_NET, VEC_NET, -1, 0, 1},
    {GSI_GPU, VEC_GPU, -1, 0, 0},
    {GSI_INP, VEC_INP, -1, 0, 0},
};
volatile u64 irq_count[4], irq_spurious;
static volatile u32 dev_lock, io_lock;
static volatile int blk_busy, rx_busy, tx_busy; /* 0 idle, BUSY_KERNEL, or owning domain + 1 */
static volatile int blk_kdone, gpu_kdone, inp_kdone;
static volatile unsigned blk_kcpu;
static int blk_up, net_up, gpu_up, inp_up;
static u64 rx_user_pa, rx_user_len;
static volatile u64 blk_closed_gen, blk_owner_gen;
static volatile int dma_quarantined;
static int blk_saw_needs_reset;
static int blk_saw_cfg_irq;
/* The in-flight submission (frame_lock): the Files request token and reservation its used-ring completion is
 * attributed to, and its operation. */
static u64 blk_cur_tok, blk_cur_resv, blk_cur_op;

/* ---- Capstone Wave-2 GPU & Input kernel state ---- */
static volatile u32 gpu_busy_flag;
static volatile int display_quarantined;
static volatile u32 inp_lock;
static struct cap_inp_event inp_ring[32];
static u32 inp_head, inp_tail;
static u64 g_inp_seq, g_inp_overflow;
static volatile int inp_waiter_slot = -1;
static int inp_cap_armed;

static void pin_mask(unsigned which, int masked) {
    u64 rf = spin_lock_irqsave(&io_lock);
    lines[which].masked = masked;
    ioapic_mask(IOAPIC, 4096, lines[which].pin, masked);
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
    vq_reset(BLKQ, VQ_LEN);
    blk_up = vdev_init(VBLK, VDEV_LEN, 2, (i64)G_DMA_BLKQ, 1) == 0;
    net_up = net_bringup();
    vq_reset(GPUQ, VQ_LEN);
    gpu_up = vdev_init(VGPU, VDEV_LEN, 16, (i64)G_DMA_GPUQ, 1) == 0;
    vq_reset(INPQ, VQ_LEN);
    inp_up = vdev_init(VINP, VDEV_LEN, 18, (i64)G_DMA_INPQ, 1) == 0;
    /* Edge-triggered, active-high, fixed delivery to the BSP (physical APIC id 0). */
    if (ioapic_route(IOAPIC, 4096, GSI_BLK, VEC_BLK | (blk_up ? 0 : 0x10000), 0) != 0 ||
        ioapic_route(IOAPIC, 4096, GSI_NET, VEC_NET | 0x10000, 0) != 0 ||
        ioapic_route(IOAPIC, 4096, GSI_GPU, VEC_GPU | (gpu_up ? 0 : 0x10000), 0) != 0 ||
        ioapic_route(IOAPIC, 4096, GSI_INP, VEC_INP | (inp_up ? 0 : 0x10000), 0) != 0)
        panic("ioapic_route");
}
int dev_blk_ok(void) { return blk_up; }
int dev_net_ok(void) { return net_up; }
int dev_gpu_ok(void) { return gpu_up; }
int dev_inp_ok(void) { return inp_up; }

/* Device interrupt: acknowledge the device, complete a kernel read (kicking the waiting CPU), or record the
 * interrupt for the registered domain, mask the pin until SYS_IRQ_ACK and wake the domain. */
static int inp_ring_run_locked(u32 op, u8 ev[32]) {
    _Static_assert(sizeof(struct cap_inp_event) == 32, "cap_inp_event ABI mismatch with capstone_kcore_leaves.aln");
    u8 meta[32];
    memset(meta, 0, sizeof meta);
    p32(meta, 0, op);
    p32(meta, 4, inp_head);
    p32(meta, 8, inp_tail);
    p64(meta, 16, g_inp_seq);
    p64(meta, 24, g_inp_overflow);
    i64 rc = kcore_leaf_inp_ring_op((u8 *)inp_ring, sizeof inp_ring, meta, sizeof meta, ev, 32);
    inp_head = g32(meta, 4);
    inp_tail = g32(meta, 8);
    g_inp_seq = g64(meta, 16);
    g_inp_overflow = g64(meta, 24);
    return rc == 1;
}

void dev_irq(unsigned which) {
    void *mmio = which == 0 ? VBLK : which == 1 ? VNET : which == 2 ? VGPU : VINP;
    i64 isr = vdev_isr(mmio, VDEV_LEN);
    if (which < 4) __atomic_add_fetch(&irq_count[which], 1, __ATOMIC_RELAXED);
    if (isr == 0) __atomic_add_fetch(&irq_spurious, 1, __ATOMIC_RELAXED);
    if (which == 2) {
        if (isr != 0) __atomic_store_n(&gpu_kdone, 1, __ATOMIC_RELEASE);
        lapic_eoi(LAPIC, LAPIC_LEN);
        return;
    }
    if (which == 3) {
        if (isr != 0) __atomic_store_n(&inp_kdone, 1, __ATOMIC_RELEASE);
        if (capstone_mode && inp_cap_armed) {
            int wake_slot = -1;
            for (unsigned iter = 0; iter < 64 && vinp_poll_event(INPQ, VQ_LEN) == 1; ++iter) {
                const u8 *evt = (const u8 *)(uintptr_t)G_DMA_INP_EVT;
                u8 evb[32];
                memset(evb, 0, sizeof evb);
                memcpy(evb, evt, 8);
                p64(evb, 8, clock_ns() / 1000ull);
                u64 rf = spin_lock_irqsave(&inp_lock);
                (void)inp_ring_run_locked(0u, evb);
                if (inp_waiter_slot >= 0) wake_slot = inp_waiter_slot;
                spin_unlock_irqrestore(&inp_lock, rf);
                if (vinp_post_event(INPQ, VQ_LEN, (i64)G_DMA_INP_EVT) == 0) vdev_notify(VINP, VDEV_LEN, 0);
            }
            if (wake_slot >= 0) capstone_inp_wake_slot((unsigned)wake_slot);
        }
        lapic_eoi(LAPIC, LAPIC_LEN);
        return;
    }
    if (which == 1 && capstone_mode) {
        u32 st_reg = *(volatile u32 *)(uintptr_t)(G_VNET_MMIO + VM_STATUS);
        if ((isr & 2) || (st_reg & VD_S_NEEDS_RESET)) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            dma_quarantined = 1;
            net_up = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            pin_mask(1, 1);
        }
        netbroker_on_irq();
        int owner = lines[1].owner;
        if (owner >= 0) {
            __atomic_add_fetch(&lines[1].pending, 1, __ATOMIC_SEQ_CST);
            dom_irq_wake(owner, 1);
        }
        lapic_eoi(LAPIC, LAPIC_LEN);
        return;
    }
    if (which == 0 && capstone_mode) {
        u32 st_reg = *(volatile u32 *)(uintptr_t)(G_VBLK_MMIO + VM_STATUS);
        if (isr & 2) __atomic_store_n(&blk_saw_cfg_irq, 1, __ATOMIC_RELEASE);
        if (st_reg & VD_S_NEEDS_RESET) __atomic_store_n(&blk_saw_needs_reset, 1, __ATOMIC_RELEASE);
        if ((isr & 2) || (st_reg & VD_S_NEEDS_RESET)) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            dma_quarantined = 1;
            blk_up = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
        }
    }
    int kernel = which == 0 && blk_busy == BUSY_KERNEL;
    if (kernel) {
        __atomic_store_n(&blk_kdone, 1, __ATOMIC_RELEASE);
        kick_cpu(blk_kcpu);
    }
    int owner = lines[which].owner;
    if (!kernel && owner >= 0) {
        __atomic_add_fetch(&lines[which].pending, 1, __ATOMIC_SEQ_CST);
        pin_mask(which, 1);
        dom_irq_wake(owner, which);
    }
    lapic_eoi(LAPIC, LAPIC_LEN);
}

/* Kernel read of `bytes` into the DMA staging buffer; sleeps in HLT until the completion interrupt. */
i64 blk_kernel_read(u64 sector, u64 bytes) {
    if (!blk_up || bytes == 0 || bytes > G_DMA_STAGE_LEN || (bytes & 511)) return -1;
    spin_lock(&dev_lock);
    if (blk_busy) {
        spin_unlock(&dev_lock);
        return AOS_EBUSY;
    }
    blk_busy = BUSY_KERNEL;
    blk_kdone = 0;
    blk_kcpu = cpu_id();
    pin_kernel(0, 1);
    i64 rc = blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector, (i64)G_DMA_STAGE, (i64)bytes);
    if (rc == 0) vdev_notify(VBLK, VDEV_LEN, 0);
    spin_unlock(&dev_lock);
    while (rc == 0 && !__atomic_load_n(&blk_kdone, __ATOMIC_ACQUIRE)) __asm__ volatile("sti; hlt; cli" ::: "memory");
    spin_lock(&dev_lock);
    i64 done = rc == 0 ? blk_done(BLKQ, VQ_LEN) : -2;
    blk_busy = 0;
    pin_kernel(0, 0);
    spin_unlock(&dev_lock);
    return done == 1 ? 0 : AOS_EIO;
}

static i64 blk_io(unsigned d, u64 op, u64 sector, u64 phys) {
    if (!blk_up) return AOS_EIO;
    if (op == BLK_OP_STATUS) {
        if (blk_busy != (int)d + 1) return AOS_EINVAL;
        i64 r = blk_done(BLKQ, VQ_LEN);
        if (r == 0) return AOS_EAGAIN;
        blk_busy = 0;
        return r == 1 ? 1 : AOS_EIO;
    }
    if (blk_busy) return AOS_EBUSY;
    if (blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector, (i64)(phys | op), 4096) != 0) return AOS_EINVAL;
    blk_busy = (int)d + 1;
    vdev_notify(VBLK, VDEV_LEN, 0);
    return 0;
}
static void tx_reap(unsigned d) {
    if (tx_busy == (int)d + 1 && net_done(TXQ, VQ_LEN) > 0) tx_busy = 0;
}
static i64 net_io(unsigned d, u64 op, u64 len, u64 phys) {
    if (!net_up) return AOS_EIO;
    tx_reap(d);
    if (op == NET_OP_RX_POLL) {
        if (rx_busy != (int)d + 1) return AOS_EINVAL;
        i64 r = net_done(RXQ, VQ_LEN);
        if (r == 0) return AOS_EAGAIN;
        if (r > 0 && rx_user_pa) {
            u64 got = (u64)(r & 0xffffffff);
            if (got > rx_user_len) got = rx_user_len;
            memcpy((void *)(uintptr_t)rx_user_pa, (const void *)(uintptr_t)(G_DMA_NET_POOL + PG), got);
        }
        rx_busy = 0;
        rx_user_pa = rx_user_len = 0;
        return r < 0 ? AOS_EIO : (r & 0xffffffff);
    }
    /* A posted receive buffer always fits a full frame and a transmit never exceeds one, so a domain can never
     * make the device reject a descriptor (which would stop the device for every domain). Stage through
     * G_DMA_NET_POOL so VirtIO-Net only ever accesses its disjoint [G_DMA_NET_LO, G_DMA_NET_HI) aperture. */
    if (op == NET_OP_TX ? (len < 26 || len > VIRTIO_NET_HDR_SIZE + 1514) : (len < VIRTIO_NET_HDR_SIZE + 1514 || len > 4096))
        return AOS_EINVAL;
    volatile int *busy = op == NET_OP_TX ? &tx_busy : &rx_busy;
    if (*busy) return AOS_EBUSY;
    u64 pool_pa = op == NET_OP_TX ? G_DMA_NET_POOL : G_DMA_NET_POOL + PG;
    if (op == NET_OP_TX) memcpy((void *)(uintptr_t)pool_pa, (const void *)(uintptr_t)phys, len);
    else {
        rx_user_pa = phys;
        rx_user_len = len;
    }
    if (net_post(op == NET_OP_TX ? TXQ : RXQ, VQ_LEN, (i64)pool_pa, (i64)len, op == NET_OP_RX_POST) != 0) {
        if (op == NET_OP_RX_POST) rx_user_pa = rx_user_len = 0;
        return AOS_EINVAL;
    }
    *busy = (int)d + 1;
    vdev_notify(VNET, VDEV_LEN, op == NET_OP_TX);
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
    i64 r = 0;
    if (lines[which].owner >= 0 && lines[which].owner != (int)d) r = AOS_EBUSY;
    else {
        lines[which].owner = (int)d;
        lines[which].pending = 0;
        pin_mask(which, 0);
    }
    spin_unlock(&dev_lock);
    return r;
}
i64 irq_ack(unsigned which, unsigned d) {
    if (lines[which].owner != (int)d) return AOS_EPERM;
    pin_mask(which, 0);
    return 0;
}
/* Consumes pending interrupts (called under sched_lock by SYS_IRQ_WAIT, see dev_irq's ordering). */
i64 irq_take(unsigned which, unsigned d) {
    if (lines[which].owner != (int)d) return AOS_EPERM;
    return (i64)__atomic_exchange_n(&lines[which].pending, 0, __ATOMIC_SEQ_CST);
}
/* Drops a reaped domain's IRQ bindings and in-flight requests: a block request is allowed to finish (it
 * always completes), a posted network buffer is cancelled by resetting the device. */
void dev_release(unsigned d) {
    for (unsigned w = 0; w < 2; ++w)
        if (lines[w].owner == (int)d) {
            lines[w].owner = -1;
            lines[w].pending = 0;
            pin_mask(w, 1);
        }
    u64 t0 = rdtsc(); /* teardown only: the domain was reaped with its request still queued */
    while (blk_busy == (int)d + 1) {
        spin_lock(&dev_lock);
        if (blk_done(BLKQ, VQ_LEN) != 0) blk_busy = 0;
        spin_unlock(&dev_lock);
        if (blk_busy && rdtsc() - t0 > 2000ull * tsc_khz) panic("block request never completed");
        if (blk_busy) delay_us(50);
    }
    if (rx_busy == (int)d + 1 || tx_busy == (int)d + 1) {
        spin_lock(&dev_lock);
        rx_busy = tx_busy = 0;
        rx_user_pa = rx_user_len = 0;
        net_up = net_bringup();
        spin_unlock(&dev_lock);
    }
}
void cmd_irqs(void) {
    print("irqs");
    kv("blk", irq_count[0]);
    kv("net", irq_count[1]);
    kv("gpu", irq_count[2]);
    kv("inp", irq_count[3]);
    kv("isr_empty", irq_spurious); /* coalesced edges: the status was already acknowledged */
    print("\n");
}

static inline u64 irq_save_disable(void) {
    u64 flags;
    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) :: "memory");
    return flags;
}
static inline void irq_restore(u64 flags) {
    if (flags & 0x200ull) __asm__ volatile("sti" ::: "memory");
}

static i64 gpu_cmd_sync(u32 cmd_len, u32 resp_len) {
    u64 rflags = irq_save_disable();
    __atomic_store_n(&gpu_kdone, 0, __ATOMIC_RELEASE);
    if (vgpu_submit_cmd(GPUQ, VQ_LEN, (i64)G_DMA_GPU_CMD, (i64)cmd_len, (i64)G_DMA_GPU_RESP, (i64)resp_len) != 0) {
        irq_restore(rflags);
        return -1;
    }
    vdev_notify(VGPU, VDEV_LEN, 0);
    u64 t0 = rdtsc();
    while (!__atomic_load_n(&gpu_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > 500ull * tsc_khz) {
            irq_restore(rflags);
            return -3;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    i64 r = vgpu_poll_resp(GPUQ, VQ_LEN);
    irq_restore(rflags);
    if (r <= 0) return -2;
    return (i64)g32((const u8 *)(uintptr_t)G_DMA_GPU_RESP, 0);
}

/* Exercises live VirtIO-GPU 2D (client scanout + kernel-only trusted overlay band), VirtIO-Input event
 * reception, and 32-slot capability handle CAP_FLAG_ONESHOT single-use + replay rejection. */
_Static_assert(VGPU_W == 320u && VGPU_H == 200u && VGPU_CLIENT_H == 168u && VGPU_OVL_H == 32u &&
                   VGPU_RESP_OK_NODATA == 0x1100u && VGPU_RESP_OK_DISPLAY_INFO == 0x1101u &&
                   VGPU_RESP_ERR_INVALID_PARAMETER == 0x1203u,
               "VGPU dimensions/responses ABI mismatch with capstone_kcore_leaves.aln");
static i64 gpu_cmd_run(i64 op, i64 a0, i64 a1, i64 a2, u32 resp_len) {
    u8 *cmd = (u8 *)(uintptr_t)G_DMA_GPU_CMD;
    i64 clen = kcore_leaf_gpu_build_cmd(cmd, 64, op, a0, a1, a2);
    if (clen < 0) return -1;
    return gpu_cmd_sync((u32)clen, resp_len);
}

void cmd_gpuinput(void) {
    if (!gpu_up || !inp_up) {
        print("gpuinput result=fail reason=devices-down\n");
        return;
    }
    u8 *resp = (u8 *)(uintptr_t)G_DMA_GPU_RESP;
    (void)kcore_leaf_gpu_paint((u8 *)(uintptr_t)G_DMA_GPU_FB, (i64)VGPU_W * VGPU_H * 4,
                               (u8 *)(uintptr_t)G_DMA_GPU_OVL, (i64)VGPU_W * VGPU_OVL_H * 4, 0);

    /* 1. GET_DISPLAY_INFO: reject undersized 48-byte resp, accept standard 408-byte virtio_gpu_resp_display_info */
    i64 v[30];
    memset(resp, 0, 408);
    v[0] = gpu_cmd_run(0, 0, 0, 0, 48);
    memset(resp, 0, 408);
    v[1] = gpu_cmd_run(0, 0, 0, 0, 408);
    u32 disp_w = g32(resp, 32), disp_h = g32(resp, 36);
    v[2] = disp_w;
    v[3] = disp_h;

    /* 2..4. Client FB + kernel overlay band CREATE_2D/ATTACH/SCANOUT/TRANSFER/FLUSH + rect policy check */
    i64 wh_full = ((i64)VGPU_W << 16) | VGPU_H, wh_cli = ((i64)VGPU_W << 16) | VGPU_CLIENT_H;
    i64 wh_ovl = ((i64)VGPU_W << 16) | VGPU_OVL_H;
    const i64 gops[9][4] = {
        {1, VGPU_RES_CLIENT, wh_full, 0},
        {2, VGPU_RES_CLIENT, (i64)G_DMA_GPU_FB, VGPU_W * VGPU_H * 4},
        {3, VGPU_RES_CLIENT, wh_full, 0},
        {4, VGPU_RES_CLIENT, 0, wh_cli},
        {1, VGPU_RES_OVERLAY, wh_ovl, 0},
        {2, VGPU_RES_OVERLAY, (i64)G_DMA_GPU_OVL, VGPU_W * VGPU_OVL_H * 4},
        {4, VGPU_RES_OVERLAY, 0, wh_ovl},
        /* Hostile full-screen client transfer covering overlay rows 168..199: VMM clamps below VGPU_CLIENT_H. */
        {4, VGPU_RES_CLIENT, 0, wh_full},
        {5, VGPU_RES_CLIENT, 0, wh_full},
    };
    for (unsigned k = 0; k < 9; ++k) v[4 + k] = gpu_cmd_run(gops[k][0], gops[k][1], gops[k][2], gops[k][3], 24);
    /* Verify vgpu_rect_safe rejects spoof rect touching overlay rows 168..199 and accepts [0, VGPU_CLIENT_H). */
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
    memset(cap32_tbl, 0, sizeof cap32_tbl);
    i64 r_os = (i64)AOS_R_USE | ((i64)(CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) << 32);
    i64 r_lv = (i64)AOS_R_USE | ((i64)CAP32_FLAG_LIVE << 32);
    i64 s24 = 24ll | ((i64)OBJ_CONSOLE << 32), s25 = 25ll | ((i64)OBJ_CONSOLE << 32);
    v[18] = cap32_mint(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, s24, r_os);
    v[20] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[18], AOS_R_USE);
    v[21] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[18], AOS_R_USE);
    /* Remint slot 24: replaying stale handle h1 must fail (ABA prevention); new handle h1b succeeds. */
    v[19] = cap32_mint(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, s24, r_os);
    v[22] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[18], AOS_R_USE);
    v[23] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[19], AOS_R_USE);
    /* Revoke + remint slot 25: replaying stale handle h2 must fail; new handle h2b succeeds. */
    v[24] = cap32_mint(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, s25, r_lv);
    v[26] = cap32_revoke_slot(cap32_tbl, CAP32_LEN, 25);
    v[27] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[24], AOS_R_USE);
    v[25] = cap32_mint(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, s25, r_lv);
    v[28] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[24], AOS_R_USE);
    v[29] = cap32_check_consume(cap32_tbl, CAP32_LEN, objs, OBJS_LEN, v[25], AOS_R_USE);

    int ok = kcore_leaf_gpuinput_check((const u8 *)v, sizeof v) == 1;
    print("gpuinput result=");
    print(ok ? "ok" : "fail");
    kv("w", disp_w);
    kv("h", disp_h);
    kv("rect_spoof", (u64)v[13]);
    kv("rect_ok", (u64)v[14]);
    kv("ev_type", (u16)(evt[0] | ((u16)evt[1] << 8)));
    kv("ev_code", (u16)(evt[2] | ((u16)evt[3] << 8)));
    kv("ev_val", g32(evt, 4));
    kv("oneshot_1", (u64)v[20]);
    kv("oneshot_replay", (u64)v[21]);
    kv("aba_consume", (u64)v[22]);
    kv("aba_revoke", (u64)v[28]);
    kv("revoked", (u64)v[27]);
    kv("gpu_irqs", irq_count[2]);
    kv("inp_irqs", irq_count[3]);
    print("\n");
}

/* ---- Capstone VirtIO-Blk extensions (all generation-qualified under FrameLock IRQ-save) ---- */
static inline u32 vblk_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_VBLK_MMIO + off); }
static inline void vblk_wr32(u32 off, u32 v) { *(volatile u32 *)(uintptr_t)(G_VBLK_MMIO + off) = v; }

i64 blk_kernel_read_timeout(u64 sector, u64 bytes, u64 timeout_ms) {
    if (bytes == 0 || bytes > G_DMA_STAGE_LEN || (bytes & 511)) return AOS_EINVAL;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (!blk_up || blk_owner_gen != 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return blk_owner_gen != 0 ? AOS_EPERM : AOS_EINVAL;
    }
    if (blk_busy) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EBUSY;
    }
    blk_busy = BUSY_KERNEL;
    blk_kdone = 0;
    blk_kcpu = cpu_id();
    pin_kernel(0, 1);
    i64 rc = blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector, (i64)G_DMA_STAGE, (i64)bytes);
    if (rc == 0) vdev_notify(VBLK, VDEV_LEN, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    int timed_out = 0;
    while (rc == 0 && !__atomic_load_n(&blk_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > lim) {
            timed_out = 1;
            break;
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    rf = spin_lock_irqsave(&frame_lock);
    i64 done = (rc == 0 && !timed_out) ? blk_done(BLKQ, VQ_LEN) : -2;
    blk_busy = 0;
    pin_kernel(0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return done == 1 ? 0 : AOS_EIO;
}

/* Kernel-internal 4 KiB VirtIO-Blk read/write for persistent authenticated AOSK manifest sectors (Region 3). */
i64 blk_kernel_rw4k_timeout(u64 sector, u8 *buf4k, int is_write, u64 timeout_ms) {
    if (!buf4k) return AOS_EINVAL;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (blk_owner_gen != 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    if (!blk_up) {
        vq_reset(BLKQ, VQ_LEN);
        blk_up = vdev_init(VBLK, VDEV_LEN, 2, (i64)G_DMA_BLKQ, 1) == 0;
        if (!blk_up) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
    }
    if (blk_busy) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EBUSY;
    }
    if (is_write) memcpy((void *)(uintptr_t)G_DMA_STAGE, buf4k, 4096);
    blk_busy = BUSY_KERNEL;
    blk_kdone = 0;
    blk_kcpu = cpu_id();
    pin_kernel(0, 1);
    i64 rc = blk_submit(BLKQ, VQ_LEN, (i64)G_DMA_BLKQ, (i64)sector,
                        (i64)(G_DMA_STAGE | (is_write ? 1ULL : 0ULL)), 4096);
    if (rc == 0) vdev_notify(VBLK, VDEV_LEN, 0);
    u64 orig_rf = rf;
    spin_unlock_irqrestore(&frame_lock, rf);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    int timed_out = 0;
    while (rc == 0 && !__atomic_load_n(&blk_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > lim) {
            timed_out = 1;
            break;
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    u64 rf2 = spin_lock_irqsave(&frame_lock);
    (void)rf2;
    i64 done = (rc == 0 && !timed_out) ? blk_done(BLKQ, VQ_LEN) : -2;
    if (done == 1 && !is_write) memcpy(buf4k, (const void *)(uintptr_t)G_DMA_STAGE, 4096);
    blk_busy = 0;
    pin_kernel(0, 0);
    spin_unlock_irqrestore(&frame_lock, orig_rf);
    return done == 1 ? 0 : AOS_EIO;
}

i64 capstone_blk_reset_sync(u64 timeout_ms) {
    /* Caller must NOT hold frame_lock (vdev_reset may wait up to 500 ms for VMM worker drain). */
    vdev_reset(VBLK, VDEV_LEN);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    for (;;) {
        u32 st = vblk_rd32(VM_STATUS);
        if (st == 0) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            blk_up = 0;
            blk_busy = 0;
            /* A submission the reset retired never completed: no success evidence for its request. */
            capstone_afs_dev_complete_locked(blk_cur_tok, blk_cur_resv, blk_cur_op, blk_owner_gen, 0, 1);
            blk_cur_tok = blk_cur_resv = blk_cur_op = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            return 0;
        }
        if ((st & VD_S_NEEDS_RESET) || rdtsc() - t0 > lim) {
            if (st & VD_S_NEEDS_RESET) __atomic_store_n(&blk_saw_needs_reset, 1, __ATOMIC_RELEASE);
            if (vblk_rd32(VM_INT_STATUS) & 2u) __atomic_store_n(&blk_saw_cfg_irq, 1, __ATOMIC_RELEASE);
            u64 rf = spin_lock_irqsave(&frame_lock);
            capstone_blk_quarantine_latch_locked();
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
        __asm__ volatile("pause" ::: "memory");
    }
}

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
    if (dma_quarantined) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    if (caller_dom_gen <= blk_closed_gen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_ESTALE;
    }
    if (vblk_rd32(VM_MAGIC) != 0x74726976u || vblk_rd32(VM_VERSION) != 2u || vblk_rd32(VM_DEVICE_ID) != 2u ||
        vblk_rd32(VM_STATUS) != 0u) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EIO;
    }
    vq_reset(BLKQ, VQ_LEN);
    vblk_wr32(VM_STATUS, 1u);
    vblk_wr32(VM_STATUS, 3u);
    vblk_wr32(VM_DEV_FEAT_SEL, 0u);
    u32 flo = vblk_rd32(VM_DEV_FEAT);
    vblk_wr32(VM_DEV_FEAT_SEL, 1u);
    u32 fhi = vblk_rd32(VM_DEV_FEAT);
    if (!(flo & (1u << 9)) || !(fhi & 1u)) {
        spin_unlock_irqrestore(&frame_lock, rf);
        vdev_reset(VBLK, VDEV_LEN);
        return AOS_EIO;
    }
    vblk_wr32(VM_DRV_FEAT_SEL, 0u);
    vblk_wr32(VM_DRV_FEAT, 1u << 9);
    vblk_wr32(VM_DRV_FEAT_SEL, 1u);
    vblk_wr32(VM_DRV_FEAT, 1u);
    vblk_wr32(VM_STATUS, 11u);
    if (!(vblk_rd32(VM_STATUS) & 8u)) {
        spin_unlock_irqrestore(&frame_lock, rf);
        vdev_reset(VBLK, VDEV_LEN);
        return AOS_EIO;
    }
    vblk_wr32(VM_QUEUE_SEL, 0u);
    vblk_wr32(VM_QUEUE_NUM, VQ_N);
    u64 qd = G_DMA_BLKQ + VQ_DESC, qa = G_DMA_BLKQ + VQ_AVAIL, qu = G_DMA_BLKQ + VQ_USED;
    vblk_wr32(VM_QUEUE_DESC, (u32)qd);
    vblk_wr32(VM_QUEUE_DESC + 4, (u32)(qd >> 32));
    vblk_wr32(VM_QUEUE_DRIVER, (u32)qa);
    vblk_wr32(VM_QUEUE_DRIVER + 4, (u32)(qa >> 32));
    vblk_wr32(VM_QUEUE_DEVICE, (u32)qu);
    vblk_wr32(VM_QUEUE_DEVICE + 4, (u32)(qu >> 32));
    vblk_wr32(VM_QUEUE_READY, 1u);
    vblk_wr32(VM_STATUS, 15u);
    u32 st = vblk_rd32(VM_STATUS);
    if (st != 15u || (st & VD_S_NEEDS_RESET)) {
        capstone_blk_quarantine_latch_locked();
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EIO;
    }
    blk_up = 1;
    blk_busy = 0;
    blk_owner_gen = caller_dom_gen;
    spin_unlock_irqrestore(&frame_lock, rf);
    return 0;
}

_Static_assert(BLK_OP_READ == 0 && BLK_OP_WRITE == 1 && BLK_OP_STATUS == 2 && BLK_OP_FLUSH == 6,
               "BLK_OP constants ABI mismatch with capstone_kcore_leaves.aln");
i64 capstone_blk_io(unsigned d, u64 caller_dom_gen, u64 op, u64 sector, u64 phys, u64 rtok) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 bp[9] = {(u64)dma_quarantined, (u64)blk_up, blk_owner_gen, caller_dom_gen,
                 blk_closed_gen, (u64)blk_busy, (u64)(d + 1), op, sector};
    i64 chk = kcore_leaf_blk_check_io((const u8 *)bp, sizeof bp);
    if (chk < 0) {
        static const i64 berr[4] = {AOS_EPERM, AOS_ESTALE, AOS_EINVAL, AOS_EBUSY};
        spin_unlock_irqrestore(&frame_lock, rf);
        return berr[(-chk - 1) < 4 ? (-chk - 1) : 2];
    }
    if (chk == 1) {
        i64 r = blk_done(BLKQ, VQ_LEN);
        if (r == 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EAGAIN;
        }
        blk_busy = 0;
        capstone_afs_dev_complete_locked(blk_cur_tok, blk_cur_resv, blk_cur_op, blk_owner_gen, r == 1, 1);
        blk_cur_tok = blk_cur_resv = blk_cur_op = 0;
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
            blk_busy = (int)d + 1;
            blk_cur_tok = tok;
            blk_cur_resv = resv;
            blk_cur_op = op;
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
int capstone_blk_idle_locked(u64 drv_gen) { return blk_up && !blk_busy && blk_owner_gen == drv_gen && !dma_quarantined; }

static i64 capstone_dev_irq_gate(unsigned which, unsigned d, int live_ok, int is_ack) {
    i64 chk = kcore_leaf_irq_gate_check(dma_quarantined, live_ok, is_ack, lines[which].owner, (i64)d);
    if (chk == 1) {
        lines[which].owner = (int)d;
        lines[which].pending = 0;
        pin_mask(which, 0);
        return 0;
    }
    if (chk == 2) {
        pin_mask(which, 0);
        return 0;
    }
    return chk == -2 ? AOS_ESTALE : (chk == -4 ? AOS_EBUSY : AOS_EPERM);
}

static void capstone_dev_clear_owner(unsigned which, unsigned d) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (lines[which].owner == (int)d) {
        lines[which].owner = -1;
        lines[which].pending = 0;
        pin_mask(which, 1);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
}

i64 capstone_blk_irq_gate(unsigned which, unsigned d, u64 caller_dom_gen, int is_ack) {
    if (which != 0) return AOS_EPERM;
    u64 rf = spin_lock_irqsave(&frame_lock);
    int live = blk_up && blk_owner_gen == caller_dom_gen && caller_dom_gen > blk_closed_gen;
    i64 r = capstone_dev_irq_gate(0, d, live, is_ack);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

void capstone_blk_close_locked(u64 dying_dom_gen) {
    blk_up = 0;
    if (dying_dom_gen > blk_closed_gen) blk_closed_gen = dying_dom_gen;
    blk_busy = 0;
    pin_mask(0, 1);
}

void capstone_blk_quarantine_latch_locked(void) {
    dma_quarantined = 1;
    blk_up = 0;
    pin_mask(0, 1);
}

int capstone_dma_quarantined(void) {
    return __atomic_load_n(&dma_quarantined, __ATOMIC_ACQUIRE);
}

int capstone_blk_saw_needs_reset(void) {
    return __atomic_load_n(&blk_saw_needs_reset, __ATOMIC_ACQUIRE);
}

int capstone_blk_saw_cfg_irq(void) {
    return __atomic_load_n(&blk_saw_cfg_irq, __ATOMIC_ACQUIRE);
}

void capstone_blk_clear_owner(unsigned d) { capstone_dev_clear_owner(0, d); }

/* ---- Capstone Wave-3 VirtIO-Net IRQ gate, reset & queue bringup ---- */
static inline u32 vnet_rd32(u32 off) { return *(volatile u32 *)(uintptr_t)(G_VNET_MMIO + off); }

i64 capstone_net_irq_gate(unsigned d, u64 caller_dom_gen, int is_ack) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 r = capstone_dev_irq_gate(1, d, netbroker_nic_is_live_locked(caller_dom_gen), is_ack);
    spin_unlock_irqrestore(&frame_lock, rf);
    return r;
}

void capstone_net_clear_owner(unsigned d) { capstone_dev_clear_owner(1, d); }

void capstone_net_mask_pin(int masked) {
    pin_mask(1, masked);
}

i64 capstone_net_reset_sync(u64 timeout_ms) {
    /* Caller must NOT hold frame_lock (vdev_reset may wait up to timeout_ms for VMM worker drain). */
    vdev_reset(VNET, VDEV_LEN);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    for (;;) {
        u32 st = vnet_rd32(VM_STATUS);
        if (st == 0) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            net_up = 0;
            rx_busy = tx_busy = 0;
            spin_unlock_irqrestore(&frame_lock, rf);
            return 0;
        }
        if ((st & VD_S_NEEDS_RESET) || rdtsc() - t0 > lim) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            capstone_blk_quarantine_latch_locked();
            net_up = 0;
            pin_mask(1, 1);
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
        __asm__ volatile("pause" ::: "memory");
    }
}

int capstone_net_reinit_queues(void) {
    int ok = net_bringup();
    u64 rf = spin_lock_irqsave(&frame_lock);
    net_up = ok;
    rx_busy = tx_busy = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

/* ---- Capstone Wave-2 VirtIO-GPU 2D & VirtIO-Input kernel subsystems ---- */
int capstone_display_quarantined(void) {
    return __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE);
}

static int gpu_lock_acquire(u64 timeout_ms) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    for (;;) {
        if (__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return 0;
        if (__atomic_exchange_n(&gpu_busy_flag, 1u, __ATOMIC_ACQUIRE) == 0u) {
            if (__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) {
                __atomic_store_n(&gpu_busy_flag, 0u, __ATOMIC_RELEASE);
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

static void gpu_lock_release(void) {
    __atomic_store_n(&gpu_busy_flag, 0u, __ATOMIC_RELEASE);
}

static i64 gpu_cmd_sync_cap(u32 cmd_len, u32 resp_len, u64 timeout_ms) {
    if (__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    u64 rf = irq_save_disable();
    __atomic_store_n(&gpu_kdone, 0, __ATOMIC_RELEASE);
    if (vgpu_submit_cmd(GPUQ, VQ_LEN, (i64)G_DMA_GPU_CMD, (i64)cmd_len, (i64)G_DMA_GPU_RESP, (i64)resp_len) != 0) {
        irq_restore(rf);
        return AOS_EIO;
    }
    vdev_notify(VGPU, VDEV_LEN, 0);
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (!__atomic_load_n(&gpu_kdone, __ATOMIC_ACQUIRE)) {
        if (rdtsc() - t0 > lim) {
            __atomic_store_n(&display_quarantined, 1, __ATOMIC_RELEASE);
            irq_restore(rf);
            return AOS_EIO;
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    i64 r = vgpu_poll_resp(GPUQ, VQ_LEN);
    irq_restore(rf);
    if (r <= 0) return AOS_EIO;
    return (i64)g32((const u8 *)(uintptr_t)G_DMA_GPU_RESP, 0);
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
    return gpu_cmd_sync_cap((u32)clen, resp_len, timeout_ms);
}

int capstone_gpu_boot_init(void) {
    if (!gpu_up) return 0;
    memset((void *)(uintptr_t)G_DMA_GPU_FB, 0, (size_t)VGPU_W * VGPU_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_OVL, 0, (size_t)VGPU_W * VGPU_OVL_H * 4);
    memset((void *)(uintptr_t)G_DMA_GPU_RESP, 0, 408);
    i64 wh_full = ((i64)VGPU_W << 16) | VGPU_H, wh_ovl = ((i64)VGPU_W << 16) | VGPU_OVL_H;
    if (gpu_cmd_run_cap(0, 0, 0, 0, 408, 500) != (i64)VGPU_RESP_OK_DISPLAY_INFO) return 0;
    if (gpu_cmd_run_cap(1, VGPU_RES_CLIENT, wh_full, 0, 24, 500) != (i64)VGPU_RESP_OK_NODATA) return 0;
    if (gpu_cmd_run_cap(2, VGPU_RES_CLIENT, (i64)G_DMA_GPU_FB, VGPU_W * VGPU_H * 4, 24, 500) != (i64)VGPU_RESP_OK_NODATA) return 0;
    if (gpu_cmd_run_cap(3, VGPU_RES_CLIENT, wh_full, 0, 24, 500) != (i64)VGPU_RESP_OK_NODATA) return 0;
    /* Trusted overlay resource (VGPU_RES_OVERLAY = 2) backed by G_DMA_GPU_OVL (NO flush at boot!). */
    if (gpu_cmd_run_cap(1, VGPU_RES_OVERLAY, wh_ovl, 0, 24, 500) != (i64)VGPU_RESP_OK_NODATA) return 0;
    if (gpu_cmd_run_cap(2, VGPU_RES_OVERLAY, (i64)G_DMA_GPU_OVL, VGPU_W * VGPU_OVL_H * 4, 24, 500) != (i64)VGPU_RESP_OK_NODATA) return 0;
    return 1;
}

i64 capstone_gpu_commit_user(unsigned d, u32 band, u32 rx, u32 ry, u32 rw, u32 rh, u64 buf_va, u64 timeout_ms) {
    if (!gpu_up || __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    if (!gpu_lock_acquire(timeout_ms)) {
        return __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE) ? AOS_EIO : AOS_EBUSY;
    }
    u8 *dst_base = (u8 *)(uintptr_t)(band == 0 ? G_DMA_GPU_FB : G_DMA_GPU_OVL);
    u64 row_bytes = (u64)rw * 4ull;
    for (u32 y = 0; y < rh; ++y) {
        u8 *dst_row = dst_base + (((u64)(ry + y) * VGPU_W + rx) * 4ull);
        if (!dom_copy_from_user(d, dst_row, buf_va + (u64)y * row_bytes, row_bytes)) {
            gpu_lock_release();
            return AOS_EFAULT;
        }
    }
    u32 rid = band == 0 ? VGPU_RES_CLIENT : VGPU_RES_OVERLAY;
    i64 xy = ((i64)rx << 16) | ry, wh = ((i64)rw << 16) | rh;
    if (gpu_cmd_run_cap(4, rid, xy, wh, 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA ||
        gpu_cmd_run_cap(5, rid, xy, wh, 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA) {
        if (!__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) gpu_lock_release();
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
    if (!gpu_up || __atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) return AOS_EIO;
    /* Wait > 2 * 500 ms max legitimate hold before latching permanent display quarantine on lock contention. */
    u64 lock_ms = timeout_ms > 1100ull ? timeout_ms : 1100ull;
    if (!gpu_lock_acquire(lock_ms)) {
        __atomic_store_n(&display_quarantined, 1, __ATOMIC_RELEASE);
        return AOS_EIO;
    }
    gpu_paint_emergency_buffers();
    i64 wh_cli = ((i64)VGPU_W << 16) | VGPU_CLIENT_H, wh_ovl = ((i64)VGPU_W << 16) | VGPU_OVL_H;
    if (gpu_cmd_run_cap(4, VGPU_RES_CLIENT, 0, wh_cli, 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA ||
        gpu_cmd_run_cap(4, VGPU_RES_OVERLAY, 0, wh_ovl, 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA ||
        gpu_cmd_run_cap(5, VGPU_RES_OVERLAY, 0, wh_ovl, 24, timeout_ms) != (i64)VGPU_RESP_OK_NODATA) {
        if (!__atomic_load_n(&display_quarantined, __ATOMIC_ACQUIRE)) gpu_lock_release();
        return AOS_EIO;
    }
    gpu_lock_release();
    return 0;
}

void capstone_inp_boot_init(void) {
    if (!inp_up) return;
    u64 rf = spin_lock_irqsave(&inp_lock);
    inp_head = inp_tail = 0;
    g_inp_seq = 0;
    g_inp_overflow = 0;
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
    u32 stv = g32(st, ST_DOM(d) + D_STATE);
    if (stv == DS_RUNNING || stv == DS_RUNNABLE) {
        __atomic_store_n(&doms[d].inp_wait, 1, __ATOMIC_RELEASE);
        doms[d].inp_restarted = 1;
        sched_set(st, ST_LEN, d, DS_BLOCKED);
    }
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
    if (d < ST_ND) {
        __atomic_store_n(&doms[d].inp_wait, 0, __ATOMIC_RELEASE);
        __atomic_store_n(&doms[d].inp_deadline_ns, 0ull, __ATOMIC_RELEASE);
        doms[d].inp_restarted = 0;
    }
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&inp_lock, rf);
}

#ifdef CAPSTONE_W1_TESTS
void capstone_inp_test_inject_overflow(void) {
    u64 rf = spin_lock_irqsave(&inp_lock);
    for (unsigned k = 0; k < 40; ++k) {
        u8 evb[32];
        memset(evb, 0, sizeof evb);
        p64(evb, 8, clock_ns() / 1000ull);
        (void)inp_ring_run_locked(0u, evb);
    }
    spin_unlock_irqrestore(&inp_lock, rf);
}
#endif
