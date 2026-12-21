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
 * and the VMM. Ring placement, pairwise disjointness, MMIO register read/write, VirtIO 1.2 status transitions,
 * and atomic used-ring publication run in freestanding dual-arch --strict-unpriv Typed Alien-S (vmm_vnet_leaves.aln). */
#ifndef VMM_VNET_H
#define VMM_VNET_H

#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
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

enum { VNET_OP_QOK = 0, VNET_OP_OVL = 1, VNET_OP_RD = 2, VNET_OP_WR = 3, VNET_OP_STATUS = 4 };
enum { VNET_RING_FLAGS = 0, VNET_RING_TX = 1, VNET_RING_RX = 2 };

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

_Static_assert(sizeof(VnetQueue) == 40u && offsetof(VnetQueue, ready) == 4u && offsetof(VnetQueue, desc) == 8u &&
                   offsetof(VnetQueue, avail) == 16u && offsetof(VnetQueue, used) == 24u &&
                   offsetof(VnetQueue, last_avail) == 32u && offsetof(VnetQueue, used_idx) == 34u &&
                   sizeof(Vnet) == 400u && offsetof(Vnet, dma_base) == 48u && offsetof(Vnet, dma_size) == 56u &&
                   offsetof(Vnet, fd) == 64u && offsetof(Vnet, poll_mode) == 68u && offsetof(Vnet, status) == 72u &&
                   offsetof(Vnet, dfsel) == 76u && offsetof(Vnet, gfsel) == 80u && offsetof(Vnet, qsel) == 84u &&
                   offsetof(Vnet, isr) == 88u && offsetof(Vnet, gfeat) == 96u && offsetof(Vnet, q) == 104u &&
                   offsetof(Vnet, mac) == 184u && offsetof(Vnet, broken) == 192u &&
                   offsetof(Vnet, tx_pending) == 200u && offsetof(Vnet, tx_frames) == 368u &&
                   offsetof(Vnet, rx_frames) == 376u && offsetof(Vnet, rx_drops) == 384u &&
                   offsetof(Vnet, notifies) == 392u,
               "Vnet/VnetQueue layout must match vmm_vnet_leaves.aln and vnet_unit_test.aln");

#ifdef ALIEN_OS_VNET_EXPORT
#define VNET_API
static int64_t (*vnet_aln_reg_fn)(void *, int64_t, int64_t, int64_t, int64_t);
static int64_t (*vnet_aln_ring_fn)(void *, int64_t, void *, int64_t, int64_t, int64_t);
void vnet_abi_bind(void *reg_fn, void *ring_fn) {
    vnet_aln_reg_fn = (int64_t (*)(void *, int64_t, int64_t, int64_t, int64_t))reg_fn;
    vnet_aln_ring_fn = (int64_t (*)(void *, int64_t, void *, int64_t, int64_t, int64_t))ring_fn;
}
#define vnet_aln_reg_op(...) vnet_aln_reg_fn(__VA_ARGS__)
#define vnet_aln_ring_op(...) vnet_aln_ring_fn(__VA_ARGS__)
#else
#define VNET_API static
extern int64_t vnet_aln_reg_op(void *v, int64_t vn, int64_t op, int64_t a0, int64_t a1);
extern int64_t vnet_aln_ring_op(void *v, int64_t vn, void *dma, int64_t dn, int64_t op, int64_t a0);
#endif

/* Callers hold v->lock (or still own the device during init). The device enters DEVICE_NEEDS_RESET (VirtIO 1.2
 * section 2.1.2) and stays broken. */
static void vnet_fail(Vnet *v, const char *why) {
    v->status |= VNET_S_NEEDS_RESET;
    if (atomic_exchange(&v->err_claimed, 1)) return;
    snprintf(v->err, sizeof v->err, "%s", why);
    atomic_store_explicit(&v->broken, 1, memory_order_release);
}

VNET_API void vnet_init_dev(Vnet *v, uint8_t *dma, uint64_t dma_base, uint64_t dma_size, int fd, int poll_mode) {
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
VNET_API void vnet_init_net_region(Vnet *v, uint8_t *net, uint64_t net_gpa, int fd, int poll_mode) {
    vnet_init_dev(v, net + NET_DMA_OFF, net_gpa + NET_DMA_OFF, NET_LEN - NET_DMA_OFF, fd, poll_mode);
}

/* Single fetches of naturally aligned guest-shared ring words (descriptors are 16-byte aligned, avail entries
 * 2-byte aligned): no compiler-introduced re-read can observe a different value than the one validated. */
static inline uint16_t vnet_ld16(const uint8_t *p) { return __atomic_load_n((const uint16_t *)p, __ATOMIC_RELAXED); }
static inline uint32_t vnet_ld32(const uint8_t *p) { return __atomic_load_n((const uint32_t *)p, __ATOMIC_RELAXED); }
static inline uint64_t vnet_ld64(const uint8_t *p) { return __atomic_load_n((const uint64_t *)p, __ATOMIC_RELAXED); }

/* For live rings only: their entire spans were checked when they became ready. */
static uint8_t *vnet_ring(Vnet *v, uint64_t a) { return v->dma + (a - v->dma_base); }

VNET_API uint8_t *vnet_gpa(Vnet *v, uint64_t a, uint64_t n) {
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

static int vnet_live(Vnet *v, int qi) {
    return (v->status & VNET_S_LIVE) == VNET_S_LIVE && !(v->status & (VNET_S_NEEDS_RESET | VNET_S_FAILED)) &&
           !atomic_load(&v->broken) && vnet_aln_reg_op(v, sizeof *v, VNET_OP_QOK, qi, 0) != 0;
}

/* Clear tx_pending and stop the TX queue on a malformed descriptor, runt frame, or socket error. */
static int vnet_tx_fail(Vnet *v, const char *why, int sent) {
    atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
    return vnet_fail(v, why), sent;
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
            if (idx >= q->num || (visited[idx >> 6] & (1ull << (idx & 63))))
                return vnet_tx_fail(v, "tx: bad descriptor chain", sent);
            visited[idx >> 6] |= 1ull << (idx & 63);
            const uint8_t *d = desc + 16ull * idx;
            uint64_t addr = vnet_ld64(d);
            uint32_t len = vnet_ld32(d + 8);
            uint16_t flags = vnet_ld16(d + 12), next = vnet_ld16(d + 14);
            uint8_t *src = vnet_gpa(v, addr, len);
            if (!src || !len || (flags & ~VNET_DESC_NEXT) || len > sizeof buf - total ||
                vnet_aln_reg_op(v, sizeof *v, VNET_OP_OVL, (int64_t)addr, (int64_t)len)) {
                atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
                return vnet_fail(v, "tx: bad descriptor"), sent;
            }
            memcpy(buf + total, src, len);
            total += len;
            if (!(flags & VNET_DESC_NEXT)) break;
            idx = next;
        }
        if (total < VIRTIO_NET_HDR_SIZE + 14 || buf[0] != 0 || buf[1] != 0)
            return vnet_tx_fail(v, total < VIRTIO_NET_HDR_SIZE + 14 ? "tx: runt frame"
                                                                    : "tx: unsupported virtio_net_hdr flags",
                                sent);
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
        if (n != (ssize_t)frame_len) return vnet_tx_fail(v, "tx: send on the wire socket failed", sent);
        if (vnet_aln_ring_op(v, sizeof *v, v->dma, (int64_t)v->dma_size, VNET_RING_TX, head) < 0)
            return vnet_tx_fail(v, "tx: used ring update failed", sent);
        ++sent;
    }
    atomic_store_explicit(&v->tx_pending, backed_off, memory_order_release);
    return sent;
}

/* Copies one received frame into the next available receive buffer.
 * Returns 1 when delivered, -1 when dropped for invalid length, and 0 when no buffer is posted or device is down. */
VNET_API int vnet_rx_deliver(Vnet *v, const uint8_t *frame, size_t n) {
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
    if (!dst || flags != VNET_DESC_WRITE || len < VIRTIO_NET_HDR_SIZE + n ||
        vnet_aln_reg_op(v, sizeof *v, VNET_OP_OVL, (int64_t)addr, (int64_t)len))
        return vnet_fail(v, "rx: bad receive buffer"), 0;
    memset(dst, 0, VIRTIO_NET_HDR_SIZE);
    dst[10] = 1; /* num_buffers = 1 */
    memcpy(dst + VIRTIO_NET_HDR_SIZE, frame, n);
    if (vnet_aln_ring_op(v, sizeof *v, v->dma, (int64_t)v->dma_size, VNET_RING_RX,
                         ((int64_t)head << 32) | (int64_t)(VIRTIO_NET_HDR_SIZE + n)) < 0)
        return vnet_fail(v, "rx: used ring update failed"), 0;
    return 1;
}

/* Register writes; returns -1 for a protocol violation (the VMM then stops the guest). */
static int vnet_write_reg(Vnet *v, uint64_t off, uint32_t val) {
    if (off == VM_QUEUE_NOTIFY) {
        if (val >= 2u) return -1;
        ++v->notifies;
        if (val == 1 && !v->poll_mode) vnet_tx_drain(v);
        return 0;
    }
    if (off == VM_STATUS) {
        if (val == 0) {
            vnet_reset_dev(v);
            return 0;
        }
        uint32_t sticky = v->status & VNET_S_NEEDS_RESET;
        uint32_t next = val | sticky;
        int64_t r = vnet_aln_reg_op(v, sizeof *v, VNET_OP_STATUS, val, sticky);
        if (r < 0) return -1;
        next = (uint32_t)r;
        v->status = next;
        return 0;
    }
    int64_t r = vnet_aln_reg_op(v, sizeof *v, VNET_OP_WR, (int64_t)off, val);
    if (r < 0) return -1;
    if (r == 2) atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
    if (r > 0 && vnet_aln_ring_op(v, sizeof *v, v->dma, (int64_t)v->dma_size, VNET_RING_FLAGS, 0) < 0) {
        vnet_fail(v, "mmio: used ring flags update failed");
        return -1;
    }
    return 0;
}

/* One trapped 4-byte MMIO access to the 512-byte window. */
VNET_API int vnet_mmio(Vnet *v, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (len != 4 || (off & 3) || off >= G_VNET_MMIO_SIZE) return -1;
    pthread_mutex_lock(&v->lock);
    int rc = 0;
    if (is_write) {
        uint32_t val;
        memcpy(&val, data, 4);
        rc = vnet_write_reg(v, off, val);
    } else {
        uint32_t val = (uint32_t)vnet_aln_reg_op(v, sizeof *v, VNET_OP_RD, (int64_t)off, 0);
        memcpy(data, &val, 4);
    }
    pthread_mutex_unlock(&v->lock);
    return rc;
}

#ifdef ALIEN_OS_VNET_EXPORT
_Static_assert(NET_RXD == 0x1000ULL && NET_RXA == 0x1400ULL && NET_RXU == 0x1800ULL &&
                   NET_TXD == 0x2000ULL && NET_TXA == 0x2400ULL && NET_TXU == 0x2800ULL &&
                   0x4000ULL >= NET_DMA_OFF && 0x8000ULL >= NET_DMA_OFF && NET_DMA_OFF == 0x1000ULL &&
                   NET_TXB == 0x23000ULL && NET_LEN == 0x43000ULL && G_NET == 0x1800000ULL,
               "unit-test rings use the guest's net-region layout");
int vnet_abi_tx_drain(Vnet *v) { return vnet_tx_drain(v); }
void vnet_abi_store_u16_rel(uint8_t *p, uint32_t val) { __atomic_store_n((uint16_t *)p, (uint16_t)val, __ATOMIC_RELEASE); }
uint32_t vnet_abi_load_u16_acq(const uint8_t *p) { return __atomic_load_n((const uint16_t *)p, __ATOMIC_ACQUIRE); }
#endif

#endif
