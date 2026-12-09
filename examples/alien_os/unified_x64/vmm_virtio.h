/* kvm_unified private header: one virtio-mmio v2 transport (VIRTIO_F_VERSION_1 only) shared by the block device
 * (device id 2, backed by a disk file, completed asynchronously by an I/O thread) and the network device
 * (device id 1, bridged to a Unix SOCK_DGRAM socketpair). Every ring and buffer address must lie inside the
 * guest's DMA aperture; a protocol violation marks the device broken and stops the VM. Completions raise the
 * device's IOAPIC GSI through KVM_IRQ_LINE (rising edge, then low). */
#ifndef VMM_VIRTIO_H
#define VMM_VIRTIO_H

#include <errno.h>
#include <linux/kvm.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#include "unified.h"

#define VD_QMAX 256u
#define VD_DESC_NEXT 1u
#define VD_DESC_WRITE 2u
#define VD_S_ACK 1u
#define VD_S_DRIVER 2u
#define VD_S_DRIVER_OK 4u
#define VD_S_FEATURES_OK 8u
#define VD_S_FAILED 128u
#define VD_FEATURES (1ull << 32)
#define VD_FRAME_MAX 1514u

typedef struct {
    uint32_t num, ready;
    uint64_t desc, avail, used;
    uint16_t last_avail, used_idx;
} Vq;

typedef struct Vdev Vdev;
struct Vdev {
    pthread_mutex_t lock;
    pthread_cond_t drain_cond;
    const char *name;
    uint32_t device_id, nq, status, dfsel, gfsel, qsel, isr;
    uint64_t dev_features, gfeat, reset_gen;
    int accepting, resetting, active_workers, capstone_mode, quarantined;
    Vq q[2];
    uint8_t *ram;
    uint64_t dma_lo, dma_hi;
    int vmfd, gsi;
    uint8_t config[8];
    void (*notify)(Vdev *v, unsigned q); /* called with the lock held */
    void (*reset)(Vdev *v);              /* called with the lock held */
    atomic_int broken;
    char err[160];
    uint64_t irqs, requests, bytes;
};

static void vd_fail(Vdev *v, const char *why) {
    if (atomic_exchange(&v->broken, 1)) return;
    snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
}

static void vd_raise_irq_locked(Vdev *v, uint32_t isr_bit) {
    v->isr |= isr_bit;
    struct kvm_irq_level hi = {.irq = (uint32_t)v->gsi, .level = 1}, lo = {.irq = (uint32_t)v->gsi, .level = 0};
    if (ioctl(v->vmfd, KVM_IRQ_LINE, &hi) != 0 || ioctl(v->vmfd, KVM_IRQ_LINE, &lo) != 0) {
        vd_fail(v, "KVM_IRQ_LINE failed");
        return;
    }
    ++v->irqs;
}

/* Capstone fault-containment: latch quarantine + DEVICE_NEEDS_RESET + config-change IRQ without killing the VM. */
static void vd_quarantine(Vdev *v, const char *why) {
    v->quarantined = 1;
    v->accepting = 0;
    v->status |= VD_S_NEEDS_RESET;
    snprintf(v->err, sizeof v->err, "%s: %s", v->name, why);
    vd_raise_irq_locked(v, 2u);
}

static void vd_fault(Vdev *v, const char *why) {
    if (v->capstone_mode) vd_quarantine(v, why);
    else vd_fail(v, why);
}

/* Host pointer of guest range [a, a + n) when it lies entirely inside the DMA aperture, else NULL. */
static uint8_t *vd_gpa(Vdev *v, uint64_t a, uint64_t n) {
    if (a < v->dma_lo || a > v->dma_hi || n > v->dma_hi - a) return NULL;
    return v->ram + a;
}

static int vd_queue_ok(Vdev *v, const Vq *q) {
    if (q->num == 0 || q->num > VD_QMAX || (q->num & (q->num - 1)) || (q->desc & 15) || (q->avail & 1) || (q->used & 3))
        return 0;
    return vd_gpa(v, q->desc, 16ull * q->num) && vd_gpa(v, q->avail, 6 + 2ull * q->num) &&
           vd_gpa(v, q->used, 6 + 8ull * q->num);
}

static int vd_live(Vdev *v, unsigned qi) {
    return qi < v->nq && (v->status & (VD_S_DRIVER_OK | VD_S_FAILED | VD_S_NEEDS_RESET)) == VD_S_DRIVER_OK &&
           v->q[qi].ready && v->accepting && !v->resetting && !v->quarantined && !atomic_load(&v->broken);
}

/* Raises the device interrupt: InterruptStatus bit 0, then a rising edge on the IOAPIC pin. */
static void vd_interrupt(Vdev *v) { vd_raise_irq_locked(v, 1u); }

/* Next available chain head, or -1 when the ring is empty (a runaway avail index breaks the device). */
static int vd_pop(Vdev *v, Vq *q) {
    const uint8_t *avail = v->ram + q->avail;
    uint16_t idx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
    if (idx == q->last_avail) return -1;
    if ((uint16_t)(idx - q->last_avail) > q->num) {
        vd_fault(v, "avail index ran past the ring");
        return -1;
    }
    uint16_t head;
    memcpy(&head, avail + 4 + 2ull * (q->last_avail % q->num), 2);
    ++q->last_avail;
    if (head >= q->num) {
        vd_fault(v, "avail ring names an out-of-range descriptor");
        return -1;
    }
    return head;
}

/* Reads descriptor `i` of queue q into addr/len/flags/next; 0 on success. */
static int vd_desc(Vdev *v, const Vq *q, uint32_t i, uint64_t *addr, uint32_t *len, uint16_t *flags, uint16_t *next) {
    if (i >= q->num) return -1;
    const uint8_t *d = v->ram + q->desc + 16ull * i;
    memcpy(addr, d, 8);
    memcpy(len, d + 8, 4);
    memcpy(flags, d + 12, 2);
    memcpy(next, d + 14, 2);
    return (*flags & ~(VD_DESC_NEXT | VD_DESC_WRITE)) ? -1 : 0;
}

static void vd_push_used(Vdev *v, Vq *q, uint32_t id, uint32_t len) {
    uint8_t *u = v->ram + q->used;
    uint32_t e[2] = {id, len};
    memcpy(u + 4 + 8ull * (q->used_idx % q->num), e, 8);
    ++q->used_idx;
    __atomic_store_n((uint16_t *)(u + 2), q->used_idx, __ATOMIC_RELEASE);
}

static void vd_reset(Vdev *v) {
    v->resetting = 1;
    ++v->reset_gen;
    v->accepting = 0;
    if (v->capstone_mode && v->active_workers > 0) {
        struct timespec dl;
        clock_gettime(CLOCK_REALTIME, &dl);
        dl.tv_nsec += 500000000L;
        if (dl.tv_nsec >= 1000000000L) {
            dl.tv_sec += 1;
            dl.tv_nsec -= 1000000000L;
        }
        while (v->active_workers > 0) {
            if (pthread_cond_timedwait(&v->drain_cond, &v->lock, &dl) == ETIMEDOUT) break;
        }
        if (v->active_workers > 0) {
            v->dfsel = v->gfsel = v->qsel = 0;
            v->gfeat = 0;
            memset(v->q, 0, sizeof v->q);
            if (v->reset) v->reset(v);
            vd_quarantine(v, "reset worker drain timeout");
            v->resetting = 0;
            return;
        }
    }
    v->status = v->quarantined ? VD_S_NEEDS_RESET : 0;
    v->dfsel = v->gfsel = v->qsel = v->isr = 0;
    v->gfeat = 0;
    memset(v->q, 0, sizeof v->q);
    if (v->reset) v->reset(v);
    v->resetting = 0;
}

static uint32_t vd_read(Vdev *v, uint64_t off) {
    Vq *q = v->qsel < v->nq ? &v->q[v->qsel] : NULL;
    switch (off) {
    case VM_MAGIC: return 0x74726976u;
    case VM_VERSION: return 2;
    case VM_DEVICE_ID: return v->device_id;
    case VM_VENDOR_ID: return 0x4e4c4100u;
    case VM_DEV_FEAT:
        return v->dfsel == 0 ? (uint32_t)(v->dev_features & 0xffffffffu)
             : v->dfsel == 1 ? (uint32_t)(v->dev_features >> 32)
                             : 0;
    case VM_QUEUE_NUM_MAX: return q ? VD_QMAX : 0;
    case VM_QUEUE_READY: return q ? q->ready : 0;
    case VM_INT_STATUS: return v->isr;
    case VM_STATUS: return v->status;
    case VM_CONFIG_GEN: return 0;
    default:
        if (off >= VM_CONFIG && off + 4 <= VM_CONFIG + sizeof v->config) {
            uint32_t x;
            memcpy(&x, v->config + (off - VM_CONFIG), 4);
            return x;
        }
        return 0;
    }
}

static int vd_write_queue(Vdev *v, uint64_t off, uint32_t val) {
    if (v->resetting || v->qsel >= v->nq) return -1;
    Vq *q = &v->q[v->qsel];
    if (q->ready && off != VM_QUEUE_READY) return -1;
    switch (off) {
    case VM_QUEUE_NUM: q->num = val; return 0;
    case VM_QUEUE_READY:
        if (val > 1) return -1;
        if (val && (!(v->status & VD_S_FEATURES_OK) || !vd_queue_ok(v, q))) return -1;
        q->ready = val;
        q->last_avail = q->used_idx = 0;
        return 0;
    case VM_QUEUE_DESC: q->desc = (q->desc & ~0xffffffffull) | val; return 0;
    case VM_QUEUE_DESC + 4: q->desc = (q->desc & 0xffffffffull) | (uint64_t)val << 32; return 0;
    case VM_QUEUE_DRIVER: q->avail = (q->avail & ~0xffffffffull) | val; return 0;
    case VM_QUEUE_DRIVER + 4: q->avail = (q->avail & 0xffffffffull) | (uint64_t)val << 32; return 0;
    case VM_QUEUE_DEVICE: q->used = (q->used & ~0xffffffffull) | val; return 0;
    case VM_QUEUE_DEVICE + 4: q->used = (q->used & 0xffffffffull) | (uint64_t)val << 32; return 0;
    default: return -1;
    }
}

static int vd_write_status(Vdev *v, uint32_t val) {
    if (val == 0) {
        vd_reset(v);
        return 0;
    }
    if (v->resetting || v->quarantined) return -1;
    if ((val & v->status) != v->status || (val & ~(VD_S_ACK | VD_S_DRIVER | VD_S_DRIVER_OK | VD_S_FEATURES_OK | VD_S_FAILED)))
        return -1;
    if ((val & VD_S_FEATURES_OK) && !(v->status & VD_S_FEATURES_OK) &&
        (!(v->gfeat & VD_FEATURES) || (v->gfeat & ~v->dev_features)))
        val &= ~VD_S_FEATURES_OK; /* refuse: the driver reads FEATURES_OK back */
    if ((val & VD_S_DRIVER_OK) && !(v->status & VD_S_DRIVER_OK)) {
        if (!(val & VD_S_FEATURES_OK)) return -1;
        for (uint32_t i = 0; i < v->nq; ++i)
            if (!v->q[i].ready) return -1;
        v->accepting = 1;
    }
    v->status = val;
    return 0;
}

static int vd_write(Vdev *v, uint64_t off, uint32_t val) {
    switch (off) {
    case VM_DEV_FEAT_SEL: v->dfsel = val; return 0;
    case VM_DRV_FEAT_SEL: v->gfsel = val; return 0;
    case VM_DRV_FEAT:
        if (v->gfsel > 1 || (v->status & VD_S_FEATURES_OK)) return -1;
        v->gfeat = (v->gfeat & ~(0xffffffffull << (32 * v->gfsel))) | (uint64_t)val << (32 * v->gfsel);
        return 0;
    case VM_QUEUE_SEL: v->qsel = val; return 0;
    case VM_QUEUE_NOTIFY:
        if (val >= v->nq) return -1;
        if (vd_live(v, val)) v->notify(v, val);
        return 0;
    case VM_INT_ACK: v->isr &= ~val; return 0;
    case VM_STATUS: return vd_write_status(v, val);
    default:
        if (off >= VM_QUEUE_NUM && off <= VM_QUEUE_DEVICE + 4) return vd_write_queue(v, off, val);
        return -1;
    }
}

/* One trapped 4-byte access to the 512-byte register window; -1 for a protocol violation. */
static int vd_mmio(Vdev *v, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_VDEV_MMIO_SIZE) return -1;
    pthread_mutex_lock(&v->lock);
    int rc = 0;
    if (is_write) {
        uint32_t val;
        memcpy(&val, data, 4);
        rc = vd_write(v, off, val);
    } else {
        uint32_t val = vd_read(v, off);
        memcpy(data, &val, 4);
    }
    if (rc) vd_fault(v, "invalid register access");
    int keep_alive = v->capstone_mode;
    pthread_mutex_unlock(&v->lock);
    return (rc && keep_alive) ? 0 : rc;
}

#endif
