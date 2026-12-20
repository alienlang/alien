/* kvm_smp_net private header: the virtio-mmio v2 network device (device_id 1, VIRTIO_NET_HDR_SIZE 12)
 * bridged to one end of a Unix socketpair(AF_UNIX, SOCK_DGRAM): one datagram per Ethernet frame, no TAP,
 * no root and no NET_ADMIN. Offers VIRTIO_F_VERSION_1, VIRTIO_F_IN_ORDER and VIRTIO_NET_F_MAC.
 *
 * "notify" mode completes transmissions synchronously on the QueueNotify exit of the vCPU thread and a
 * blocking RX thread fills receive buffers. "poll" mode sets VIRTQ_USED_F_NO_NOTIFY on the transmit used
 * ring and one device thread busy-polls both the socket and the transmit avail ring (no VM exits). The
 * guest polls its used rings (VIRTQ_AVAIL_F_NO_INTERRUPT); no interrupt is ever injected. Every ring and
 * buffer address is bounds-checked against the dedicated network DMA aperture, which starts at the first ring
 * (NET_DMA_OFF) so the guest's control page (header, counters, port table, capability and object tables) is never
 * device-visible. Guest-shared ring words are fetched exactly once with single-copy atomic loads, so a racing
 * vCPU cannot change a value between its check and its use. A malformed request stops the device (DEVICE_NEEDS_RESET)
 * and the VMM. */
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
#define VNET_DESC_NEXT 1u
#define VNET_DESC_WRITE 2u
#define VNET_S_ACK 1u
#define VNET_S_DRIVER 2u
#define VNET_S_DRIVER_OK 4u
#define VNET_S_FEATURES_OK 8u
#define VNET_S_NEEDS_RESET 64u
#define VNET_S_FAILED 128u
#define VNET_S_FEAT_READY (VNET_S_ACK | VNET_S_DRIVER | VNET_S_FEATURES_OK)
#define VNET_S_LIVE (VNET_S_FEAT_READY | VNET_S_DRIVER_OK)
#define VNET_S_DRIVER_MASK (VNET_S_LIVE | VNET_S_FAILED)

typedef struct {
    uint32_t num, ready;
    uint64_t desc, avail, used;
    uint16_t last_avail, used_idx;
} VnetQueue;

typedef struct {
    pthread_mutex_t lock;
    uint8_t *dma;
    uint64_t dma_base, dma_size;
    int fd; /* device end of the socketpair */
    int poll_mode;
    uint32_t status, dfsel, gfsel, qsel, isr;
    uint64_t gfeat;
    VnetQueue q[2];
    uint8_t mac[6];
    atomic_int broken, err_claimed, tx_pending; /* err is written once, before broken is published (release) */
    char err[160];
    uint64_t tx_frames, rx_frames, rx_drops, notifies; /* rx_drops: atomic increments (device threads) */
} Vnet;

static const uint64_t vnet_features = (1ull << 5) | (1ull << 32) | (1ull << 35);

/* Callers hold v->lock (or still own the device during init). The device enters DEVICE_NEEDS_RESET (VirtIO 1.2
 * section 2.1.2) and stays broken. */
static void vnet_fail(Vnet *v, const char *why) {
    v->status |= VNET_S_NEEDS_RESET;
    if (atomic_exchange(&v->err_claimed, 1)) return;
    snprintf(v->err, sizeof v->err, "%s", why);
    atomic_store_explicit(&v->broken, 1, memory_order_release);
}

static void vnet_init_dev(Vnet *v, uint8_t *dma, uint64_t dma_base, uint64_t dma_size, int fd, int poll_mode) {
    static const uint8_t mac[6] = {GUEST_MAC_BYTES};
    memset(v, 0, sizeof *v);
    pthread_mutex_init(&v->lock, NULL);
    v->dma = dma;
    v->dma_base = dma_base;
    v->dma_size = dma_size;
    v->fd = fd;
    v->poll_mode = poll_mode;
    memcpy(v->mac, mac, 6);
    atomic_init(&v->broken, 0);
    atomic_init(&v->err_claimed, 0);
    atomic_init(&v->tx_pending, 0);
    /* Aligned guest addresses must map to equally aligned host addresses for the single-fetch loads. */
    if (((uintptr_t)dma ^ dma_base) & 4095) vnet_fail(v, "DMA aperture host mapping is not page-congruent");
}

/* The production aperture: the net region at net_gpa (NET_LEN bytes, host copy at net) minus its control page. */
static void vnet_init_net_region(Vnet *v, uint8_t *net, uint64_t net_gpa, int fd, int poll_mode) {
    vnet_init_dev(v, net + NET_DMA_OFF, net_gpa + NET_DMA_OFF, NET_LEN - NET_DMA_OFF, fd, poll_mode);
}

/* Single fetches of naturally aligned guest-shared ring words (descriptors are 16-byte aligned, avail entries
 * 2-byte aligned): no compiler-introduced re-read can observe a different value than the one validated. */
static inline uint16_t vnet_ld16(const uint8_t *p) { return __atomic_load_n((const uint16_t *)p, __ATOMIC_RELAXED); }
static inline uint32_t vnet_ld32(const uint8_t *p) { return __atomic_load_n((const uint32_t *)p, __ATOMIC_RELAXED); }
static inline uint64_t vnet_ld64(const uint8_t *p) { return __atomic_load_n((const uint64_t *)p, __ATOMIC_RELAXED); }

/* For live rings only: their entire spans were checked when they became ready. */
static uint8_t *vnet_ring(Vnet *v, uint64_t a) {
    return v->dma + (a - v->dma_base);
}

static uint8_t *vnet_gpa(Vnet *v, uint64_t a, uint64_t n) {
    if (a < v->dma_base) return NULL;
    uint64_t off = a - v->dma_base;
    if (off > v->dma_size || n > v->dma_size - off) return NULL;
    return v->dma + off;
}

static void vnet_reset_dev(Vnet *v) {
    v->status = v->dfsel = v->gfsel = v->qsel = v->isr = 0;
    v->gfeat = 0;
    memset(v->q, 0, sizeof v->q);
    atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
}

static int vnet_ranges_overlap(uint64_t a0, uint64_t alen, uint64_t b0, uint64_t blen) {
    if (!alen || !blen) return 0;
    return a0 < b0 ? (b0 - a0) < alen : (a0 - b0) < blen;
}

static int vnet_queue_overlaps_span(const VnetQueue *q, uint64_t addr, uint64_t len) {
    if (!q->ready) return 0;
    uint64_t dsz = 16ull * q->num, asz = 6 + 2ull * q->num, usz = 6 + 8ull * q->num;
    return vnet_ranges_overlap(addr, len, q->desc, dsz) || vnet_ranges_overlap(addr, len, q->avail, asz) ||
           vnet_ranges_overlap(addr, len, q->used, usz);
}

static int vnet_overlaps_rings(const Vnet *v, uint64_t addr, uint64_t len) {
    return vnet_queue_overlaps_span(&v->q[0], addr, len) || vnet_queue_overlaps_span(&v->q[1], addr, len);
}

/* Ring placement is guest-controlled: alignment, full extent and pairwise disjointness are checked. */
static int vnet_queue_ok(Vnet *v, const VnetQueue *q) {
    if (!q->ready || q->num == 0 || q->num > VNET_QMAX || (q->num & (q->num - 1)) != 0) return 0;
    if ((q->desc & 15) || (q->avail & 1) || (q->used & 3)) return 0;
    uint64_t dsz = 16ull * q->num, asz = 6 + 2ull * q->num, usz = 6 + 8ull * q->num;
    if (!vnet_gpa(v, q->desc, dsz) || !vnet_gpa(v, q->avail, asz) || !vnet_gpa(v, q->used, usz)) return 0;
    if (vnet_ranges_overlap(q->desc, dsz, q->avail, asz) || vnet_ranges_overlap(q->desc, dsz, q->used, usz) ||
        vnet_ranges_overlap(q->avail, asz, q->used, usz))
        return 0;
    return 1;
}

/* Also prevent queue 0 and queue 1 rings from aliasing each other when both are ready. */
static int vnet_queue_pair_ok(Vnet *v, uint32_t qi, const VnetQueue *q) {
    if (!vnet_queue_ok(v, q)) return 0;
    const VnetQueue *other = &v->q[1u - qi];
    if (!other->ready) return 1;
    uint64_t dsz = 16ull * q->num, asz = 6 + 2ull * q->num, usz = 6 + 8ull * q->num;
    return !vnet_queue_overlaps_span(other, q->desc, dsz) && !vnet_queue_overlaps_span(other, q->avail, asz) &&
           !vnet_queue_overlaps_span(other, q->used, usz);
}

static int vnet_live(Vnet *v, int qi) {
    return (v->status & VNET_S_LIVE) == VNET_S_LIVE && !(v->status & (VNET_S_NEEDS_RESET | VNET_S_FAILED)) &&
           !atomic_load(&v->broken) && vnet_queue_ok(v, &v->q[qi]);
}

/* Publishes one used element and the used index with release ordering. */
static void vnet_push_used(Vnet *v, VnetQueue *q, uint32_t id, uint32_t len) {
    uint8_t *u = vnet_ring(v, q->used);
    uint32_t e[2] = {id, len};
    memcpy(u + 4 + 8ull * (q->used_idx % q->num), e, 8);
    ++q->used_idx;
    __atomic_store_n((uint16_t *)(u + 2), q->used_idx, __ATOMIC_RELEASE);
}

/* Only a validated ready queue's used ring is ever written. */
static void vnet_set_used_flags(Vnet *v) {
    if (vnet_queue_ok(v, &v->q[0])) __atomic_store_n((uint16_t *)vnet_ring(v, v->q[0].used), 1, __ATOMIC_RELEASE);
    if (vnet_queue_ok(v, &v->q[1]))
        __atomic_store_n((uint16_t *)vnet_ring(v, v->q[1].used), v->poll_mode ? 1 : 0, __ATOMIC_RELEASE);
}

/* Sends every newly available transmit chain (header + frame, device-readable only) as one datagram. */
static int vnet_tx_drain(Vnet *v) {
    if (!vnet_live(v, 1)) {
        atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
        return 0;
    }
    VnetQueue *q = &v->q[1];
    const uint8_t *avail = vnet_ring(v, q->avail), *desc = vnet_ring(v, q->desc);
    uint16_t aidx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
    int sent = 0, backed_off = 0;
    if ((uint16_t)(aidx - q->last_avail) > q->num) {
        atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
        return vnet_fail(v, "tx: avail index ran past the ring"), 0;
    }
    while (q->last_avail != aidx) {
        uint16_t head = vnet_ld16(avail + 4 + 2ull * (q->last_avail % q->num));
        uint8_t buf[VIRTIO_NET_HDR_SIZE + VNET_FRAME_MAX];
        size_t total = 0;
        uint32_t idx = head;
        uint64_t visited[4] = {0};
        for (;;) {
            if (idx >= q->num || (visited[idx >> 6] & (1ull << (idx & 63)))) {
                atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
                return vnet_fail(v, "tx: bad descriptor chain"), sent;
            }
            visited[idx >> 6] |= 1ull << (idx & 63);
            const uint8_t *d = desc + 16ull * idx;
            uint64_t addr = vnet_ld64(d);
            uint32_t len = vnet_ld32(d + 8);
            uint16_t flags = vnet_ld16(d + 12), next = vnet_ld16(d + 14);
            uint8_t *src = vnet_gpa(v, addr, len);
            if (!src || !len || (flags & ~VNET_DESC_NEXT) || len > sizeof buf - total ||
                vnet_overlaps_rings(v, addr, len)) {
                atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
                return vnet_fail(v, "tx: bad descriptor"), sent;
            }
            memcpy(buf + total, src, len);
            total += len;
            if (!(flags & VNET_DESC_NEXT)) break;
            idx = next;
        }
        if (total < VIRTIO_NET_HDR_SIZE + 14) {
            atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
            return vnet_fail(v, "tx: runt frame"), sent;
        }
        if (buf[0] != 0 || buf[1] != 0) {
            atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
            return vnet_fail(v, "tx: unsupported virtio_net_hdr flags"), sent;
        }
        /* Both device modes hold the lock here. Transient backpressure must neither block shutdown
         * nor kill the VM: leave last_avail unchanged so the next poll/POLLOUT/notify retries cleanly. */
        size_t frame_len = total - VIRTIO_NET_HDR_SIZE;
        ssize_t n;
        do n = send(v->fd, buf + VIRTIO_NET_HDR_SIZE, frame_len, MSG_DONTWAIT);
        while (n < 0 && errno == EINTR);
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) {
            backed_off = 1;
            break;
        }
        if (n != (ssize_t)frame_len) {
            atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
            return vnet_fail(v, "tx: send on the wire socket failed"), sent;
        }
        vnet_push_used(v, q, head, 0);
        ++q->last_avail;
        ++v->tx_frames;
        ++sent;
    }
    atomic_store_explicit(&v->tx_pending, backed_off, memory_order_release);
    return sent;
}

/* Copies one received frame into the next available receive buffer.
 * Returns 1 when delivered, -1 when dropped for invalid length, and 0 when no buffer is posted or device is down. */
static int vnet_rx_deliver(Vnet *v, const uint8_t *frame, size_t n) {
    if (n == 0 || n > VNET_FRAME_MAX) {
        __atomic_fetch_add(&v->rx_drops, 1, __ATOMIC_RELAXED);
        return -1;
    }
    if (!vnet_live(v, 0)) return 0;
    VnetQueue *q = &v->q[0];
    const uint8_t *avail = vnet_ring(v, q->avail);
    uint16_t aidx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
    if (q->last_avail == aidx) return 0;
    if ((uint16_t)(aidx - q->last_avail) > q->num) return vnet_fail(v, "rx: avail index ran past the ring"), 0;
    uint16_t head = vnet_ld16(avail + 4 + 2ull * (q->last_avail % q->num));
    if (head >= q->num) return vnet_fail(v, "rx: bad descriptor index"), 0;
    const uint8_t *d = vnet_ring(v, q->desc) + 16ull * head;
    uint64_t addr = vnet_ld64(d);
    uint32_t len = vnet_ld32(d + 8);
    uint16_t flags = vnet_ld16(d + 12);
    uint8_t *dst = vnet_gpa(v, addr, len);
    if (!dst || flags != VNET_DESC_WRITE || len < VIRTIO_NET_HDR_SIZE + n || vnet_overlaps_rings(v, addr, len))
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
        if (val > 1u) return -1;
        if (val == 1u) {
            if (q->ready) return -1;
            if ((v->status & VNET_S_FEAT_READY) != VNET_S_FEAT_READY ||
                (v->status & (VNET_S_NEEDS_RESET | VNET_S_FAILED)))
                return -1;
            /* Validate ring placement and disjointness before the queue becomes ready. */
            VnetQueue probe = *q;
            probe.ready = 1;
            if (!vnet_queue_pair_ok(v, v->qsel, &probe)) return -1;
        }
        q->ready = val;
        q->last_avail = 0;
        q->used_idx = 0;
        if (v->qsel == 1u && val == 0u) atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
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
        if (v->gfsel > 1 || (v->status & VNET_S_DRIVER_MASK) != (VNET_S_ACK | VNET_S_DRIVER) ||
            (v->status & VNET_S_NEEDS_RESET)) return -1;
        v->gfeat = (v->gfeat & ~(0xffffffffull << (32 * v->gfsel))) | (uint64_t)val << (32 * v->gfsel);
        return 0; /* The device accepts or refuses the proposed feature set at FEATURES_OK. */
    case VM_QUEUE_SEL: v->qsel = val; return 0;
    case VM_QUEUE_NOTIFY:
        if (val >= 2u) return -1;
        ++v->notifies;
        if (val == 1 && !v->poll_mode) vnet_tx_drain(v);
        return 0;
    case VM_INT_ACK: v->isr &= ~val; return 0;
    case VM_STATUS: {
        if (val == 0) {
            vnet_reset_dev(v);
            return 0;
        }
        if ((val & ~VNET_S_DRIVER_MASK) != 0u) return -1;
        uint32_t prev = v->status & VNET_S_DRIVER_MASK;
        uint32_t sticky = v->status & VNET_S_NEEDS_RESET;
        if ((val & prev) != prev) return -1; /* VirtIO 2.1.2: driver must not clear set status bits. */
        uint32_t next = val | sticky;
        if (!(next & VNET_S_FAILED)) {
            if ((next & VNET_S_DRIVER) && !(next & VNET_S_ACK)) return -1;
            if (next & VNET_S_FEATURES_OK) {
                if ((prev & (VNET_S_ACK | VNET_S_DRIVER)) != (VNET_S_ACK | VNET_S_DRIVER) ||
                    !(v->gfeat & (1ull << 32)) || (v->gfeat & ~vnet_features))
                    next &= ~VNET_S_FEATURES_OK;
            }
            if ((next & VNET_S_DRIVER_OK) && !(prev & VNET_S_DRIVER_OK) &&
                ((prev & VNET_S_FEAT_READY) != VNET_S_FEAT_READY ||
                 !v->q[0].ready || !v->q[1].ready || sticky))
                return -1;
        }
        v->status = next;
        return 0;
    }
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

#ifdef ALIEN_OS_VNET_EXPORT
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
_Static_assert(NET_RXD == 0x1000ULL && NET_RXA == 0x1400ULL && NET_RXU == 0x1800ULL &&
                   NET_TXD == 0x2000ULL && NET_TXA == 0x2400ULL && NET_TXU == 0x2800ULL &&
                   0x4000ULL >= NET_DMA_OFF && 0x8000ULL >= NET_DMA_OFF &&
                   NET_DMA_OFF == 0x1000ULL && NET_TXB == 0x23000ULL &&
                   NET_LEN == 0x43000ULL && G_NET == 0x1800000ULL,
               "unit-test rings use the guest's net-region layout");
Vnet *vnet_abi_new(void) { return (Vnet *)calloc(1, sizeof(Vnet)); }
void vnet_abi_free(Vnet *v) { free(v); }
void vnet_abi_init_dev(Vnet *v, uint8_t *dma, uint64_t base, uint64_t sz, int fd, int poll) {
    vnet_init_dev(v, dma, base, sz, fd, poll);
}
void vnet_abi_init_net_region(Vnet *v, uint8_t *net, uint64_t gpa, int fd, int poll) {
    vnet_init_net_region(v, net, gpa, fd, poll);
}
void vnet_abi_destroy(Vnet *v) { pthread_mutex_destroy(&v->lock); }
int vnet_abi_wr(Vnet *v, uint64_t off, uint32_t val) {
    uint8_t d[4];
    memcpy(d, &val, 4);
    return vnet_mmio(v, off, 1, d, 4);
}
uint32_t vnet_abi_rd(Vnet *v, uint64_t off) {
    uint8_t d[4] = {0};
    vnet_mmio(v, off, 0, d, 4);
    uint32_t val;
    memcpy(&val, d, 4);
    return val;
}
int vnet_abi_tx_drain(Vnet *v) { return vnet_tx_drain(v); }
int vnet_abi_rx_deliver(Vnet *v, const uint8_t *frame, uint64_t n) { return vnet_rx_deliver(v, frame, (size_t)n); }
uint64_t vnet_abi_gpa(Vnet *v, uint64_t a, uint64_t n) { return (uint64_t)(uintptr_t)vnet_gpa(v, a, n); }
uint64_t vnet_abi_field(Vnet *v, int which) {
    switch (which) {
    case 0: return (uint64_t)atomic_load(&v->broken);
    case 1: return (uint64_t)atomic_load(&v->tx_pending);
    case 2: return v->tx_frames;
    case 3: return v->rx_frames;
    case 4: return __atomic_load_n(&v->rx_drops, __ATOMIC_RELAXED);
    case 5: return v->q[0].last_avail;
    case 6: return v->q[0].used_idx;
    case 7: return v->q[1].last_avail;
    case 8: return v->q[1].used_idx;
    default: return 0;
    }
}
void vnet_abi_set_q(Vnet *v, int qi, uint32_t la, uint32_t ui) {
    if (qi < 0 || qi >= 2) return;
    v->q[qi].last_avail = (uint16_t)la;
    v->q[qi].used_idx = (uint16_t)ui;
}
void vnet_abi_set_tx_pending(Vnet *v, int val) { atomic_store(&v->tx_pending, val); }
void vnet_abi_store_u16_rel(uint8_t *p, uint32_t val) {
    __atomic_store_n((uint16_t *)p, (uint16_t)val, __ATOMIC_RELEASE);
}
uint32_t vnet_abi_load_u16_acq(const uint8_t *p) { return __atomic_load_n((const uint16_t *)p, __ATOMIC_ACQUIRE); }
int vnet_abi_sockpair(int *fds) { return socketpair(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0, fds); }
void vnet_abi_sock_small_bufs(int fd0, int fd1, int sz) {
    setsockopt(fd0, SOL_SOCKET, SO_SNDBUF, &sz, sizeof sz);
    setsockopt(fd1, SOL_SOCKET, SO_RCVBUF, &sz, sizeof sz);
}
int64_t vnet_abi_send_nb(int fd, const uint8_t *buf, uint64_t n) {
    ssize_t r = send(fd, buf, (size_t)n, MSG_DONTWAIT);
    if (r < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == ENOBUFS)) return -1;
    return r <= 0 ? -2 : (int64_t)r;
}
int64_t vnet_abi_recv_nb(int fd, uint8_t *buf, uint64_t cap) { return (int64_t)recv(fd, buf, (size_t)cap, MSG_DONTWAIT); }
void vnet_abi_close(int fd) { close(fd); }
#endif

#endif
