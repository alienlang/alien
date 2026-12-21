/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 HAL boundary:
 * delegates MMIO probing, role classification, reset/barrier/poll, split-virtqueue setup/xfer,
 * AOSH1-A64 topology checks, atomic flags/locks, and SYS_BLK_IO admission/orchestration to
 * MIR-verified --strict-unpriv Typed Alien-S leaves (a64_hal_leaves + a64_os_virtio{,2}_leaves). */
#include "unified_a64.h"

extern int64_t aos_a64_vio_orch_step(uint8_t *io, uint64_t ilen, uint8_t *ks, uint64_t klen,
                                     uint8_t *vio, uint64_t vlen);
extern int64_t aos_a64_vio_leaf3(uint8_t *a, uint64_t alen, uint8_t *b, uint64_t blen, uint8_t *c,
                                 uint64_t clen);

typedef struct {
  uint64_t sub_io[8];
  uint64_t op, res, arg[5], fsm, is_host, saved[23];
} a64_vio_io_t;

_Static_assert(sizeof(a64_virtio_slot_t) == 48U && offsetof(a64_virtio_slot_t, mmio_base) == 0U &&
                   offsetof(a64_virtio_slot_t, intid) == 8U &&
                   offsetof(a64_virtio_slot_t, owner_slot) == 16U &&
                   offsetof(a64_virtio_slot_t, dma_quarantined) == 20U &&
                   offsetof(a64_virtio_slot_t, owner_gen) == 24U && sizeof(a64_blk_cand_t) == 16U &&
                   offsetof(a64_blk_cand_t, bound) == 12U && sizeof(a64_kblk_ring_t) == 24U &&
                   offsetof(a64_kblk_ring_t, kernel_dma_pa) == 16U &&
                   sizeof(a64_vio_state_t) == 4376U &&
                   offsetof(a64_vio_state_t, sys_blk_bounce) == 0U &&
                   offsetof(a64_vio_state_t, vslots) == 4096U &&
                   offsetof(a64_vio_state_t, kblk_rings) == 4240U &&
                   offsetof(a64_vio_state_t, blk_cands) == 4312U && A64_OWNER_KERNEL == -1 &&
                   A64_OWNER_NONE == -2 && sizeof(a64_vio_io_t) == 320U &&
                   offsetof(a64_vio_io_t, op) == 64U && offsetof(a64_vio_io_t, arg) == 80U &&
                   offsetof(a64_vio_io_t, fsm) == 120U && offsetof(a64_vio_io_t, saved) == 136U,
               "VirtIO state/slot/cand/ring/io layouts must match a64_os_virtio{,2}_leaves.aln");

#ifdef A64_HOST_TEST
#define A64_VIO_VIS
#else
#define A64_VIO_VIS static
#endif

A64_VIO_VIS a64_vio_state_t g_vio __attribute__((aligned(4096))) = {
    .vslots =
        {
            {0ULL, 0U, 2U, A64_OWNER_NONE, 0U, 0ULL, A64_DMA_BLK_PA, 1ULL},
            {0ULL, 0U, 1U, A64_OWNER_NONE, 0U, 0ULL, A64_DMA_NET_PA, 1ULL},
            {0ULL, 0U, 2U, A64_OWNER_KERNEL, 0U, 0ULL, A64_DMA_FLOOR_PA, 1ULL},
        },
    .kblk_rings =
        {
            {0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA},
            {0U, 0U, 0U, 0U, 0ULL},
            {0U, 0U, 0U, 0U, A64_DMA_FLOOR_PA},
        },
};

#ifdef A64_HOST_TEST
uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];

_Static_assert(sizeof(g_host_mmio_slots) == 16384U && sizeof(g_vio.vslots) == 144U &&
                   sizeof(g_vio.kblk_rings) == 72U && sizeof(g_vio.sys_blk_bounce) == 4096U,
               "Host VirtIO mock buffer sizes must match host_test_a64_abi.aln");

static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  if (phys_base < A64_VIRTIO_BASE) {
    return NULL;
  }
  uint64_t idx = (phys_base - A64_VIRTIO_BASE) / A64_VIRTIO_STRIDE;
  return (idx < A64_VIRTIO_SCAN_MAX) ? g_host_mmio_slots[idx] : NULL;
}
#else
static uint8_t *a64_virtio_mmio_ptr(uint64_t phys_base) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(phys_base);
}
#endif

/* Unified VirtIO-MMIO orchestrator bridge for probe_all (1), bind_all_roles (2), bind_owner (3),
 * H3 stage1_handoff_blk (4), blk_xfer (5), and EL1-mediated Region-3 SYS_BLK_IO (6). */
int64_t a64_vio_run(uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4,
                    uint64_t a5, uint8_t *xbuf) {
  a64_vio_io_t io = {.op = op, .saved = {a0, a1, a2, a3, a4, a5}};
#ifdef A64_HOST_TEST
  io.is_host = 1ULL;
#endif
  static uint8_t dummy[1] = {0U};
  for (;;) {
    int64_t act = aos_a64_vio_orch_step((uint8_t *)&io, sizeof(io), (uint8_t *)&g_kstate,
                                        sizeof(g_kstate), (uint8_t *)&g_vio, sizeof(g_vio));
    if (act == 0LL) {
      return (int64_t)io.res;
    }
    int64_t r = 0LL;
    if (act == 1LL) {
      r = hal_a64_virtio_probe_slot(a64_virtio_mmio_ptr(io.arg[0]), A64_VIRTIO_STRIDE);
    } else if (act == 2LL) {
      r = hal_a64_virtio_role_classify((int64_t)io.arg[0]);
    } else if (act == 3LL) {
#ifdef A64_HOST_TEST
      r = g_kstate.host_inject_reset_fail
              ? -2LL
              : hal_a64_virtio_reset_slot(a64_virtio_mmio_ptr(io.arg[0]), A64_VIRTIO_STRIDE);
#else
      r = hal_a64_virtio_reset_slot(a64_virtio_mmio_ptr(io.arg[0]), A64_VIRTIO_STRIDE);
#endif
    } else if (act == 4LL) {
      r = hal_a64_virtio_io_admit((int64_t)io.arg[0], (int64_t)io.arg[1], (int64_t)io.arg[2],
                                  (int64_t)io.arg[3], (int64_t)io.arg[4]);
    } else if (act == 5LL) {
      r = (int64_t)a64_gicv3_bind_spi((uint32_t)io.arg[0], (int32_t)io.arg[1]);
    } else if (act == 6LL) {
#ifdef A64_HOST_TEST
      r = a64_host_blk_xfer((uint32_t)io.arg[0], (uint32_t)io.arg[1], (uint32_t)io.arg[2],
                            io.arg[3], (io.arg[0] == 1ULL) ? xbuf : g_vio.sys_blk_bounce,
                            (uint32_t)io.arg[4]);
#else
      uint8_t *bp = (io.arg[2] != 0ULL) ? xbuf : g_vio.sys_blk_bounce;
      if (io.arg[0] == 0ULL) {
        uint8_t *rng =
            (io.arg[3] < 3ULL) ? (uint8_t *)&g_vio.kblk_rings[io.arg[3]] : (uint8_t *)io.sub_io;
        r = aos_a64_vio_leaf3(a64_virtio_mmio_ptr(io.arg[1]), A64_VIRTIO_STRIDE,
                              (uint8_t *)(uintptr_t)A64_PA_TO_KVA(io.arg[2]), 12288ULL, rng, 24ULL);
      } else if (io.arg[0] == 1ULL) {
        r = aos_a64_vio_leaf3((uint8_t *)(uintptr_t)A64_PA_TO_KVA(io.arg[1]), 12288ULL,
                              (bp != NULL) ? bp : dummy, (bp != NULL) ? io.arg[3] : 0ULL,
                              (uint8_t *)&io.sub_io[4], 32ULL);
      } else {
        r = aos_a64_vio_leaf3((uint8_t *)(uintptr_t)A64_PA_TO_KVA(io.arg[1]), io.arg[2], dummy,
                              0ULL, dummy, 0ULL);
      }
#endif
    } else if (act == 7LL) {
      uint8_t *p0 = (uint8_t *)g_doms, *p1 = (uint8_t *)&g_vio;
      uint64_t l0 = sizeof(g_doms), l1 = sizeof(g_vio);
      if (io.arg[0] == 1ULL || io.arg[0] == 2ULL) {
        a64_dom_t *d = &g_doms[(uint32_t)io.arg[1]];
        p0 = (uint8_t *)d;
        l0 = sizeof(*d);
        p1 = (d->l3_pt != NULL) ? (uint8_t *)d->l3_pt : dummy;
        l1 = (d->l3_pt != NULL) ? A64_PG_SZ : 0ULL;
      } else if (io.arg[0] == 3ULL) {
        p0 = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(io.sub_io[6]);
        l0 = A64_PG_SZ;
      }
      r = aos_a64_vio_leaf3(p0, l0, p1, l1, (uint8_t *)&io, sizeof(io));
    }
    io.res = (uint64_t)r;
  }
}
