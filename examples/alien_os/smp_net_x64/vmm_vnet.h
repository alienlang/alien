/* kvm_smp_net private header: virtio-mmio v2 network device (device_id 1, VIRTIO_NET_HDR_SIZE 12)
 * bridged to a Unix socketpair(AF_UNIX, SOCK_DGRAM) in "notify" and "poll" modes. Every ring and
 * buffer address is bounds-checked against the dedicated DMA aperture starting at NET_DMA_OFF.
 * Ring placement, pairwise disjointness, MMIO register read/write, VirtIO 1.2 status transitions,
 * device init, TX header/send/backoff, and atomic used-ring publication run in dual-arch
 * --strict-unpriv Typed Alien-S (vmm_vnet_leaves.aln) + Pure-Alien host bridge (smp_host_emit.aln).
 */
#ifndef VMM_VNET_H
#define VMM_VNET_H

#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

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
  int fd, poll_mode;
  uint32_t status, dfsel, gfsel, qsel, isr;
  uint64_t gfeat;
  VnetQueue q[2];
  uint8_t mac[6];
  atomic_int broken, err_claimed, tx_pending;
  char err[160];
  uint64_t tx_frames, rx_frames, rx_drops, notifies;
} Vnet;

_Static_assert(sizeof(VnetQueue) == 40u && offsetof(VnetQueue, ready) == 4u &&
                   offsetof(VnetQueue, desc) == 8u && offsetof(VnetQueue, avail) == 16u &&
                   offsetof(VnetQueue, used) == 24u && offsetof(VnetQueue, last_avail) == 32u &&
                   offsetof(VnetQueue, used_idx) == 34u && sizeof(Vnet) == 400u &&
                   offsetof(Vnet, dma_base) == 48u && offsetof(Vnet, dma_size) == 56u &&
                   offsetof(Vnet, fd) == 64u && offsetof(Vnet, poll_mode) == 68u &&
                   offsetof(Vnet, status) == 72u && offsetof(Vnet, dfsel) == 76u &&
                   offsetof(Vnet, gfsel) == 80u && offsetof(Vnet, qsel) == 84u &&
                   offsetof(Vnet, isr) == 88u && offsetof(Vnet, gfeat) == 96u &&
                   offsetof(Vnet, q) == 104u && offsetof(Vnet, mac) == 184u &&
                   offsetof(Vnet, broken) == 192u && offsetof(Vnet, tx_pending) == 200u &&
                   offsetof(Vnet, tx_frames) == 368u && offsetof(Vnet, rx_frames) == 376u &&
                   offsetof(Vnet, rx_drops) == 384u && offsetof(Vnet, notifies) == 392u,
               "Vnet/VnetQueue layout must match vmm_vnet_leaves.aln and vnet_unit_test.aln");

#ifdef ALIEN_OS_VNET_EXPORT
#define VNET_API
static const uint8_t *vnet_b;
void vnet_abi_bind(const uint8_t *b) { vnet_b = b; }
#define VNET_FN(ty, i) ((ty)(uintptr_t)(vnet_b + 8u + (i) * 8u))
#define vnet_aln_reg_op VNET_FN(int64_t (*)(void *, int64_t, int64_t, int64_t, int64_t), 2u)
#define vnet_ext_init_dev VNET_FN(int64_t (*)(Vnet *, uint8_t *, uint64_t, uint64_t, int, int), 4u)
#define vnet_ext_tx_send VNET_FN(int64_t (*)(Vnet *, uint8_t *, size_t, uint32_t), 5u)
#define vnet_ext_wr_other VNET_FN(int64_t (*)(Vnet *, uint64_t, uint32_t), 6u)
#define vnet_ext_rx_finish                                                                         \
  VNET_FN(int64_t (*)(Vnet *, uint8_t *, const uint8_t *, size_t, uint32_t), 7u)
#else
#define VNET_API static
extern int64_t vnet_aln_reg_op(void *, int64_t, int64_t, int64_t, int64_t);
extern int64_t vnet_ext_init_dev(Vnet *, uint8_t *, uint64_t, uint64_t, int, int);
extern int64_t vnet_ext_tx_send(Vnet *, uint8_t *, size_t, uint32_t);
extern int64_t vnet_ext_wr_other(Vnet *, uint64_t, uint32_t);
extern int64_t vnet_ext_rx_finish(Vnet *, uint8_t *, const uint8_t *, size_t, uint32_t);
#endif

static void vnet_fail(Vnet *v, const char *why) {
  v->status |= VNET_S_NEEDS_RESET;
  if (atomic_exchange(&v->err_claimed, 1))
    return;
  snprintf(v->err, sizeof v->err, "%s", why);
  atomic_store_explicit(&v->broken, 1, memory_order_release);
}

VNET_API void vnet_init_dev(Vnet *v, uint8_t *dma, uint64_t dma_base, uint64_t dma_size, int fd,
                            int poll_mode) {
  memset(&v->lock, 0, sizeof v->lock);
  pthread_mutex_init(&v->lock, NULL);
  if (vnet_ext_init_dev(v, dma, dma_base, dma_size, fd, poll_mode) != 0)
    vnet_fail(v, "DMA aperture host mapping is not page-congruent");
}

VNET_API void vnet_init_net_region(Vnet *v, uint8_t *net, uint64_t net_gpa, int fd, int poll_mode) {
  vnet_init_dev(v, net + NET_DMA_OFF, net_gpa + NET_DMA_OFF, NET_LEN - NET_DMA_OFF, fd, poll_mode);
}

static inline uint16_t vnet_ld16(const uint8_t *p) {
  return __atomic_load_n((const uint16_t *)p, __ATOMIC_RELAXED);
}
static inline uint32_t vnet_ld32(const uint8_t *p) {
  return __atomic_load_n((const uint32_t *)p, __ATOMIC_RELAXED);
}
static inline uint64_t vnet_ld64(const uint8_t *p) {
  return __atomic_load_n((const uint64_t *)p, __ATOMIC_RELAXED);
}
static uint8_t *vnet_ring(Vnet *v, uint64_t a) { return v->dma + (a - v->dma_base); }

VNET_API uint8_t *vnet_gpa(Vnet *v, uint64_t a, uint64_t n) {
  if (a < v->dma_base)
    return NULL;
  uint64_t off = a - v->dma_base;
  if (off > v->dma_size || n > v->dma_size - off)
    return NULL;
  return v->dma + off;
}

static void vnet_reset_dev(Vnet *v) {
  v->status = v->dfsel = v->gfsel = v->qsel = v->isr = 0;
  v->gfeat = 0;
  memset(v->q, 0, sizeof v->q);
  atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
}

static int vnet_live(Vnet *v, int qi) {
  return (v->status & VNET_S_LIVE) == VNET_S_LIVE &&
         !(v->status & (VNET_S_NEEDS_RESET | VNET_S_FAILED)) && !atomic_load(&v->broken) &&
         vnet_aln_reg_op(v, sizeof *v, VNET_OP_QOK, qi, 0) != 0;
}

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
          vnet_aln_reg_op(v, sizeof *v, VNET_OP_OVL, (int64_t)addr, (int64_t)len)) {
        atomic_store_explicit(&v->tx_pending, 0, memory_order_release);
        return vnet_fail(v, "tx: bad descriptor"), sent;
      }
      memcpy(buf + total, src, len);
      total += len;
      if (!(flags & VNET_DESC_NEXT))
        break;
      idx = next;
    }
    int64_t sr = vnet_ext_tx_send(v, buf, total, head);
    if (sr == 2) {
      backed_off = 1;
      break;
    }
    if (sr < 0)
      return sent;
    ++sent;
  }
  atomic_store_explicit(&v->tx_pending, backed_off, memory_order_release);
  return sent;
}

VNET_API int vnet_rx_deliver(Vnet *v, const uint8_t *frame, size_t n) {
  if (n == 0 || n > VNET_FRAME_MAX) {
    __atomic_fetch_add(&v->rx_drops, 1, __ATOMIC_RELAXED);
    return -1;
  }
  if (!vnet_live(v, 0))
    return 0;
  VnetQueue *q = &v->q[0];
  const uint8_t *avail = vnet_ring(v, q->avail);
  uint16_t aidx = __atomic_load_n((const uint16_t *)(avail + 2), __ATOMIC_ACQUIRE);
  if (q->last_avail == aidx)
    return 0;
  if ((uint16_t)(aidx - q->last_avail) > q->num)
    return vnet_fail(v, "rx: avail index ran past the ring"), 0;
  uint16_t head = vnet_ld16(avail + 4 + 2ull * (q->last_avail % q->num));
  if (head >= q->num)
    return vnet_fail(v, "rx: bad descriptor index"), 0;
  const uint8_t *d = vnet_ring(v, q->desc) + 16ull * head;
  uint64_t addr = vnet_ld64(d);
  uint32_t len = vnet_ld32(d + 8);
  uint16_t flags = vnet_ld16(d + 12);
  uint8_t *dst = vnet_gpa(v, addr, len);
  if (!dst || flags != VNET_DESC_WRITE || len < VIRTIO_NET_HDR_SIZE + n ||
      vnet_aln_reg_op(v, sizeof *v, VNET_OP_OVL, (int64_t)addr, (int64_t)len))
    return vnet_fail(v, "rx: bad receive buffer"), 0;
  memset(dst, 0, VIRTIO_NET_HDR_SIZE);
  if (vnet_ext_rx_finish(v, dst, frame, n, head) < 0)
    return vnet_fail(v, "rx: used ring update failed"), 0;
  return 1;
}

static int vnet_write_reg(Vnet *v, uint64_t off, uint32_t val) {
  if (off == VM_QUEUE_NOTIFY) {
    if (val >= 2u)
      return -1;
    ++v->notifies;
    if (val == 1 && !v->poll_mode)
      vnet_tx_drain(v);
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
    if (r < 0)
      return -1;
    next = (uint32_t)r;
    v->status = next;
    return 0;
  }
  int64_t r = vnet_ext_wr_other(v, off, val);
  if (r == -2)
    vnet_fail(v, "mmio: used ring flags update failed");
  return r < 0 ? -1 : 0;
}

VNET_API int vnet_mmio(Vnet *v, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
  if (len != 4 || (off & 3) || off >= G_VNET_MMIO_SIZE)
    return -1;
  pthread_mutex_lock(&v->lock);
  uint32_t val = 0;
  int rc = 0;
  if (is_write) {
    memcpy(&val, data, 4);
    rc = vnet_write_reg(v, off, val);
  } else {
    val = (uint32_t)vnet_aln_reg_op(v, sizeof *v, VNET_OP_RD, (int64_t)off, 0);
    memcpy(data, &val, 4);
  }
  pthread_mutex_unlock(&v->lock);
  return rc;
}

#ifdef ALIEN_OS_VNET_EXPORT
_Static_assert(NET_RXD == 0x1000ULL && NET_RXA == 0x1400ULL && NET_RXU == 0x1800ULL &&
                   NET_TXD == 0x2000ULL && NET_TXA == 0x2400ULL && NET_TXU == 0x2800ULL &&
                   0x4000ULL >= NET_DMA_OFF && 0x8000ULL >= NET_DMA_OFF &&
                   NET_DMA_OFF == 0x1000ULL && NET_TXB == 0x23000ULL && NET_LEN == 0x43000ULL &&
                   G_NET == 0x1800000ULL,
               "unit-test rings use the guest's net-region layout");
int vnet_abi_tx_drain(Vnet *v) { return vnet_tx_drain(v); }
#endif

#endif
