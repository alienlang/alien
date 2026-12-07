/* AlienOS unified x86-64 kernel: VirtIO-MMIO v2 block and network devices on real IOAPIC interrupts. The
 * Alien-S leaves program the devices, virtqueues and IOAPIC; this glue owns the one-request-per-queue state,
 * wakes domains blocked in SYS_IRQ_WAIT and completes kernel ELF reads without busy polling. */
#include "kernel.h"

#define VBLK ((void *)(uintptr_t)G_VBLK_MMIO)
#define VNET ((void *)(uintptr_t)G_VNET_MMIO)
#define IOAPIC ((void *)(uintptr_t)G_IOAPIC)
#define BLKQ ((u8 *)(uintptr_t)G_DMA_BLKQ)
#define RXQ ((u8 *)(uintptr_t)G_DMA_NETRX)
#define TXQ ((u8 *)(uintptr_t)G_DMA_NETTX)
#define VDEV_LEN ((i64)G_VDEV_MMIO_SIZE)
#define BUSY_KERNEL (-1)

struct irqline {
    u32 pin, vec;
    volatile int owner;       /* registered domain or -1 */
    volatile u64 pending;     /* interrupts not yet consumed by SYS_IRQ_WAIT */
    volatile int masked;      /* mask state last requested outside kernel reads (restored after them) */
};
static struct irqline lines[2] = {{GSI_BLK, VEC_BLK, -1, 0, 0}, {GSI_NET, VEC_NET, -1, 0, 1}};
volatile u64 irq_count[2], irq_spurious;
static volatile u32 dev_lock, io_lock;
static volatile int blk_busy, rx_busy, tx_busy; /* 0 idle, BUSY_KERNEL, or owning domain + 1 */
static volatile int blk_kdone;
static volatile unsigned blk_kcpu;
static int blk_up, net_up;

static void pin_mask(unsigned which, int masked) {
    spin_lock(&io_lock);
    lines[which].masked = masked;
    ioapic_mask(IOAPIC, 4096, lines[which].pin, masked);
    spin_unlock(&io_lock);
}
/* Kernel reads unmask GSI_BLK temporarily (kernel=1) and then reinstate the recorded owner state (kernel=0),
 * so a Ring-3 owner that is masked awaiting SYS_IRQ_ACK stays masked across a concurrent ELF load. */
static void pin_kernel(unsigned which, int kernel) {
    spin_lock(&io_lock);
    ioapic_mask(IOAPIC, 4096, lines[which].pin, kernel ? 0 : lines[which].masked);
    spin_unlock(&io_lock);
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
    /* Edge-triggered, active-high, fixed delivery to the BSP (physical APIC id 0). */
    if (ioapic_route(IOAPIC, 4096, GSI_BLK, VEC_BLK | (blk_up ? 0 : 0x10000), 0) != 0 ||
        ioapic_route(IOAPIC, 4096, GSI_NET, VEC_NET | 0x10000, 0) != 0)
        panic("ioapic_route");
}
int dev_blk_ok(void) { return blk_up; }
int dev_net_ok(void) { return net_up; }

/* Device interrupt: acknowledge the device, complete a kernel read (kicking the waiting CPU), or record the
 * interrupt for the registered domain, mask the pin until SYS_IRQ_ACK and wake the domain. */
void dev_irq(unsigned which) {
    i64 isr = vdev_isr(which ? VNET : VBLK, VDEV_LEN);
    __atomic_add_fetch(&irq_count[which], 1, __ATOMIC_RELAXED);
    if (isr == 0) __atomic_add_fetch(&irq_spurious, 1, __ATOMIC_RELAXED);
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
        rx_busy = 0;
        return r < 0 ? AOS_EIO : (r & 0xffffffff);
    }
    /* A posted receive buffer always fits a full frame and a transmit never exceeds one, so a domain can never
     * make the device reject a descriptor (which would stop the device for every domain). */
    if (op == NET_OP_TX ? (len < 26 || len > VIRTIO_NET_HDR_SIZE + 1514) : (len < VIRTIO_NET_HDR_SIZE + 1514 || len > 4096))
        return AOS_EINVAL;
    volatile int *busy = op == NET_OP_TX ? &tx_busy : &rx_busy;
    if (*busy) return AOS_EBUSY;
    if (net_post(op == NET_OP_TX ? TXQ : RXQ, VQ_LEN, (i64)phys, (i64)len, op == NET_OP_RX_POST) != 0) return AOS_EINVAL;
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
        net_up = net_bringup();
        spin_unlock(&dev_lock);
    }
}
void cmd_irqs(void) {
    print("irqs");
    kv("blk", irq_count[0]);
    kv("net", irq_count[1]);
    kv("isr_empty", irq_spurious); /* coalesced edges: the status was already acknowledged */
    print("\n");
}
