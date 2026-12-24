/* pthread, atomic and scratch layout checks shared by the VMM and the device probe. */
#ifndef VMM_VNET_H
#define VMM_VNET_H

#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#include "smp_net.h"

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

typedef struct {
  uint8_t data[NET_RX_MAX];
  uint16_t head, left;
  uint64_t visited[4];
} VnetTx;

_Static_assert(G_VNET_MMIO_SIZE == 0x200ull && VM_QUEUE_NOTIFY == 80 && VM_STATUS == 112 &&
                   VIRTIO_NET_HDR_SIZE == 12 && NET_FRAME_MAX == 1514 &&
                   offsetof(VnetTx, head) == 1526 && offsetof(VnetTx, left) == 1528 &&
                   offsetof(VnetTx, visited) == 1536 && sizeof(VnetTx) == 1568,
               "VirtIO register and frame layout must match the VMM leaves");
_Static_assert(sizeof(VnetQueue) == 40u && offsetof(VnetQueue, ready) == 4u &&
                   offsetof(VnetQueue, desc) == 8u && offsetof(VnetQueue, avail) == 16u &&
                   offsetof(VnetQueue, used) == 24u && offsetof(VnetQueue, last_avail) == 32u &&
                   offsetof(VnetQueue, used_idx) == 34u && sizeof(Vnet) == 400u &&
                   offsetof(Vnet, lock) == 0u && offsetof(Vnet, dma) == 40u &&
                   offsetof(Vnet, dma_base) == 48u && offsetof(Vnet, dma_size) == 56u &&
                   offsetof(Vnet, fd) == 64u && offsetof(Vnet, poll_mode) == 68u &&
                   offsetof(Vnet, status) == 72u && offsetof(Vnet, dfsel) == 76u &&
                   offsetof(Vnet, gfsel) == 80u && offsetof(Vnet, qsel) == 84u &&
                   offsetof(Vnet, isr) == 88u && offsetof(Vnet, gfeat) == 96u &&
                   offsetof(Vnet, q) == 104u && offsetof(Vnet, mac) == 184u &&
                   sizeof(atomic_int) == 4u && offsetof(Vnet, broken) == 192u &&
                   offsetof(Vnet, err_claimed) == 196u && offsetof(Vnet, tx_pending) == 200u &&
                   offsetof(Vnet, err) == 204u && offsetof(Vnet, tx_frames) == 368u &&
                   offsetof(Vnet, rx_frames) == 376u && offsetof(Vnet, rx_drops) == 384u &&
                   offsetof(Vnet, notifies) == 392u,
               "Vnet/VnetQueue layout must match vmm_vnet_leaves.aln and vnet_unit_test.aln");

#endif
