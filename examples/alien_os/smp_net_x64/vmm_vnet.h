/* kvm_smp_net private header: the virtio-mmio v2 network device (device_id 1, VIRTIO_NET_HDR_SIZE 12)
 * bridged to one end of a Unix socketpair(AF_UNIX, SOCK_DGRAM): one datagram per Ethernet frame, no TAP,
 * no root and no NET_ADMIN. Offers VIRTIO_F_VERSION_1, VIRTIO_F_IN_ORDER and VIRTIO_NET_F_MAC.
 *
 * "notify" mode completes transmissions synchronously on the QueueNotify exit of the vCPU thread and a
 * blocking RX thread fills receive buffers. "poll" mode sets VIRTQ_USED_F_NO_NOTIFY on the transmit used
 * ring and one device thread busy-polls both the socket and the transmit avail ring (no VM exits). The
 * guest polls its used rings (VIRTQ_AVAIL_F_NO_INTERRUPT); no interrupt is ever injected. Every ring and
 * buffer address is bounds-checked against guest RAM; a malformed request stops the device. */
#ifndef VMM_VNET_H
#define VMM_VNET_H

#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>
#include <sys/socket.h>

#include "smp_net.h"

#define VNET_QMAX 256u
#define VNET_FRAME_MAX 1514u

typedef struct {
    uint32_t num, ready;
    uint64_t desc, avail, used;
    uint16_t last_avail, used_idx;
} VnetQueue;

typedef struct {
    pthread_mutex_t lock;
    uint8_t *ram;
    uint64_t ram_size;
    int fd; /* device end of the socketpair */
    int poll_mode;
    uint32_t status, dfsel, gfsel, qsel, isr;
    uint64_t gfeat;
    VnetQueue q[2];
    uint8_t mac[6];
    atomic_int broken, err_claimed; /* err is written once, before broken is published (release) */
    char err[160];
    uint64_t tx_frames, rx_frames, rx_drops, notifies; /* rx_drops: atomic increments (device threads) */
} Vnet;

static const uint64_t vnet_features = (1ull << 5) | (1ull << 32) | (1ull << 35);

static void vnet_init_dev(Vnet *v, uint8_t *ram, uint64_t ram_size, int fd, int poll_mode) {
    static const uint8_t mac[6] = {GUEST_MAC_BYTES};
    memset(v, 0, sizeof *v);
    pthread_mutex_init(&v->lock, NULL);
    v->ram = ram;
    v->ram_size = ram_size;
    v->fd = fd;
    v->poll_mode = poll_mode;
    memcpy(v->mac, mac, 6);
}

static void vnet_fail(Vnet *v, const char *why) {
    if (atomic_exchange(&v->err_claimed, 1)) return;
    snprintf(v->err, sizeof v->err, "%s", why);
    atomic_store_explicit(&v->broken, 1, memory_order_release);
}

static uint8_t *vnet_gpa(Vnet *v, uint64_t a, uint64_t n) {
    if (a > v->ram_size || n > v->ram_size - a) return NULL;
    return v->ram + a;
}

static void vnet_reset_dev(Vnet *v) {
    v->status = v->dfsel = v->gfsel = v->qsel = v->isr = 0;
    v->gfeat = 0;
    memset(v->q, 0, sizeof v->q);
}

/* Ring placement is guest-controlled: alignment and the full extent are checked before any use. */
static int vnet_queue_ok(Vnet *v, const VnetQueue *q) {
    if (!q->ready || q->num == 0 || q->num > VNET_QMAX || (q->num & (q->num - 1)) != 0) return 0;
    if ((q->desc & 15) || (q->avail & 1) || (q->used & 3)) return 0;
    return vnet_gpa(v, q->desc, 16ull * q->num) && vnet_gpa(v, q->avail, 6 + 2ull * q->num) &&
           vnet_gpa(v, q->used, 6 + 8ull * q->num);
}

static int vnet_live(Vnet *v, int qi) { return (v->status & 4) && !atomic_load(&v->broken) && vnet_queue_ok(v, &v->q[qi]); }

/* Publishes one used element and the used index with release ordering. */
static void vnet_push_used(Vnet *v, VnetQueue *q, uint32_t id, uint32_t len) {
    uint8_t *u = v->ram + q->used;
    uint32_t e[2] = {id, len};
    memcpy(u + 4 + 8ull * (q->used_idx % q->num), e, 8);
    ++q->used_idx;
    __atomic_store_n((uint16_t *)(u + 2), q->used_idx, __ATOMIC_RELEASE);
}

/* Only a validated ready queue's used ring is ever written. */
static void vnet_set_used_flags(Vnet *v) {
    if (vnet_queue_ok(v, &v->q[0])) __atomic_store_n((uint16_t *)(v->ram + v->q[0].used), 1, __ATOMIC_RELEASE);
    if (vnet_queue_ok(v, &v->q[1]))
        __atomic_store_n((uint16_t *)(v->ram + v->q[1].used), v->poll_mode ? 1 : 0, __ATOMIC_RELEASE);
}

/* Sends every newly available transmit chain (header + frame, device-readable only) as one datagram. */
static int vnet_tx_drain(Vnet *v) {
    if (!vnet_live(v, 1)) return 0;
    VnetQueue *q = &v->q[1];
    uint16_t aidx = __atomic_load_n((uint16_t *)(v->ram + q->avail + 2), __ATOMIC_ACQUIRE);
    int sent = 0;
    if ((uint16_t)(aidx - q->last_avail) > q->num) return vnet_fail(v, "tx: avail index ran past the ring"), 0;
    while (q->last_avail != aidx) {
        uint16_t head;
        memcpy(&head, v->ram + q->avail + 4 + 2ull * (q->last_avail % q->num), 2);
        uint8_t buf[VIRTIO_NET_HDR_SIZE + VNET_FRAME_MAX];
        size_t total = 0;
        uint32_t idx = head, hops = 0;
        for (;;) {
            if (idx >= q->num || ++hops > q->num) return vnet_fail(v, "tx: bad descriptor chain"), sent;
            uint8_t *d = v->ram + q->desc + 16ull * idx;
            uint64_t addr;
            uint32_t len;
            uint16_t flags, next;
            memcpy(&addr, d, 8);
            memcpy(&len, d + 8, 4);
            memcpy(&flags, d + 12, 2);
            memcpy(&next, d + 14, 2);
            uint8_t *src = vnet_gpa(v, addr, len);
            if (!src || (flags & 2) || len > sizeof buf - total) return vnet_fail(v, "tx: bad descriptor"), sent;
            memcpy(buf + total, src, len);
            total += len;
            if (!(flags & 1)) break;
            idx = next;
        }
        if (total < VIRTIO_NET_HDR_SIZE + 14) return vnet_fail(v, "tx: runt frame"), sent;
        ssize_t n;
        do n = send(v->fd, buf + VIRTIO_NET_HDR_SIZE, total - VIRTIO_NET_HDR_SIZE, 0);
        while (n < 0 && errno == EINTR);
        if (n < 0) return vnet_fail(v, "tx: send on the wire socket failed"), sent;
        vnet_push_used(v, q, head, 0);
        ++q->last_avail;
        ++v->tx_frames;
        ++sent;
    }
    return sent;
}

/* Copies one received frame into the next available receive buffer; returns 0 when none is posted. */
static int vnet_rx_deliver(Vnet *v, const uint8_t *frame, size_t n) {
    if (!vnet_live(v, 0)) return 0;
    VnetQueue *q = &v->q[0];
    uint16_t aidx = __atomic_load_n((uint16_t *)(v->ram + q->avail + 2), __ATOMIC_ACQUIRE);
    if (q->last_avail == aidx) return 0;
    if ((uint16_t)(aidx - q->last_avail) > q->num) return vnet_fail(v, "rx: avail index ran past the ring"), 0;
    uint16_t head;
    memcpy(&head, v->ram + q->avail + 4 + 2ull * (q->last_avail % q->num), 2);
    if (head >= q->num) return vnet_fail(v, "rx: bad descriptor index"), 0;
    uint8_t *d = v->ram + q->desc + 16ull * head;
    uint64_t addr;
    uint32_t len;
    uint16_t flags;
    memcpy(&addr, d, 8);
    memcpy(&len, d + 8, 4);
    memcpy(&flags, d + 12, 2);
    uint8_t *dst = vnet_gpa(v, addr, len);
    if (!dst || !(flags & 2) || (flags & 1) || len < VIRTIO_NET_HDR_SIZE + n)
        return vnet_fail(v, "rx: bad receive buffer"), 0;
    memset(dst, 0, VIRTIO_NET_HDR_SIZE);
    dst[10] = 1; /* num_buffers = 1 */
    memcpy(dst + VIRTIO_NET_HDR_SIZE, frame, n);
    vnet_push_used(v, q, head, (uint32_t)(VIRTIO_NET_HDR_SIZE + n));
    ++q->last_avail;
    ++v->rx_frames;
    return 1;
}

static uint32_t vnet_read_reg(Vnet *v, uint64_t off) {
    VnetQueue *q = v->qsel < 2 ? &v->q[v->qsel] : NULL;
    switch (off) {
    case VM_MAGIC: return 0x74726976u;
    case VM_VERSION: return 2;
    case VM_DEVICE_ID: return 1;
    case VM_VENDOR_ID: return 0x4e4c4100u;
    case VM_DEV_FEAT: return v->dfsel < 2 ? (uint32_t)(vnet_features >> (32 * v->dfsel)) : 0;
    case VM_QUEUE_NUM_MAX: return q ? VNET_QMAX : 0;
    case VM_QUEUE_READY: return q ? q->ready : 0;
    case VM_INT_STATUS: return v->isr;
    case VM_STATUS: return v->status;
    case VM_CONFIG_GEN: return 0;
    case VM_CONFIG: return (uint32_t)v->mac[0] | (uint32_t)v->mac[1] << 8 | (uint32_t)v->mac[2] << 16 | (uint32_t)v->mac[3] << 24;
    case VM_CONFIG + 4: return (uint32_t)v->mac[4] | (uint32_t)v->mac[5] << 8;
    default: return 0;
    }
}

static int vnet_write_queue(Vnet *v, uint64_t off, uint32_t val) {
    if (v->qsel >= 2) return -1;
    VnetQueue *q = &v->q[v->qsel];
    if (q->ready && off != VM_QUEUE_READY) return -1;
    switch (off) {
    case VM_QUEUE_NUM: q->num = val; return 0;
    case VM_QUEUE_READY:
        if (val & 1) {
            /* Validate the ring placement before the queue becomes ready; a rejected queue stays not ready. */
            VnetQueue probe = *q;
            probe.ready = 1;
            if (!vnet_queue_ok(v, &probe)) return -1;
        }
        q->ready = val & 1;
        vnet_set_used_flags(v);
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

/* Register writes; returns -1 for a protocol violation (the VMM then stops the guest). */
static int vnet_write_reg(Vnet *v, uint64_t off, uint32_t val) {
    switch (off) {
    case VM_DEV_FEAT_SEL: v->dfsel = val; return 0;
    case VM_DRV_FEAT_SEL: v->gfsel = val; return 0;
    case VM_DRV_FEAT:
        if (v->gfsel > 1 || (v->status & 8)) return -1;
        v->gfeat = (v->gfeat & ~(0xffffffffull << (32 * v->gfsel))) | (uint64_t)val << (32 * v->gfsel);
        return (v->gfeat & ~vnet_features) ? -1 : 0;
    case VM_QUEUE_SEL: v->qsel = val; return 0;
    case VM_QUEUE_NOTIFY:
        ++v->notifies;
        if (val == 1 && !v->poll_mode) vnet_tx_drain(v);
        return 0;
    case VM_INT_ACK: v->isr &= ~val; return 0;
    case VM_STATUS:
        if (val == 0) {
            vnet_reset_dev(v);
            return 0;
        }
        if ((val & 8) && !(v->gfeat & (1ull << 32))) val &= ~8u; /* FEATURES_OK needs VERSION_1 */
        v->status = val;
        return 0;
    default:
        if (off >= VM_QUEUE_NUM && off <= VM_QUEUE_DEVICE + 4) return vnet_write_queue(v, off, val);
        return -1;
    }
}

/* One trapped 4-byte MMIO access to the 512-byte window. */
static int vnet_mmio(Vnet *v, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_VNET_MMIO_SIZE) return -1;
    pthread_mutex_lock(&v->lock);
    int rc = 0;
    if (is_write) {
        uint32_t val;
        memcpy(&val, data, 4);
        rc = vnet_write_reg(v, off, val);
    } else {
        uint32_t val = vnet_read_reg(v, off);
        memcpy(data, &val, 4);
    }
    pthread_mutex_unlock(&v->lock);
    return rc;
}

#endif
