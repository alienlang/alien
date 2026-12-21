/* examples/alien_os/unified_a64/virtio_mmio_a64.c -- EL1-mediated VirtIO-MMIO v2 HAL boundary:
 * delegates MMIO probing, role classification, reset/barrier/poll, split-virtqueue setup/xfer,
 * AOSH1-A64 topology checks, atomic flags/locks, and SYS_BLK_IO admission/orchestration to
 * MIR-verified --strict-unpriv Typed Alien-S leaves (a64_hal_leaves + a64_os_virtio{,2}_leaves). */
#include "unified_a64.h"

#define A64_VIO_BLK_T_IN 0U
#define A64_VIO_BLK_T_OUT 1U
#define A64_VIO_BLK_T_FLUSH 4U

extern int64_t aos_a64_vio_orch_step(uint8_t *io, uint64_t ilen, uint8_t *ks, uint64_t klen,
                                     uint8_t *vio, uint64_t vlen);
extern int64_t aos_a64_vio_v2_queue_init(uint8_t *mmio, uint64_t mlen, uint8_t *dma, uint64_t dlen,
                                         uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_xfer(uint8_t *mmio, uint64_t mlen, uint8_t *dma, uint64_t dlen,
                                   uint8_t *ring, uint64_t rlen);
extern int64_t aos_a64_vio_v2_io_buf(uint8_t *dma, uint64_t dlen, uint8_t *buf, uint64_t blen,
                                     const uint8_t *meta, uint64_t mlen);
extern int64_t aos_a64_vio_sys_admit_pre(const uint8_t *doms, uint64_t dlen, const uint8_t *vio,
                                         uint64_t vlen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_pre(uint8_t *dom, uint64_t dlen, const uint8_t *l3, uint64_t llen,
                                   uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_sys_post(uint8_t *dom, uint64_t dlen, const uint8_t *l3, uint64_t llen,
                                    const uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_vio_finish_bounce(uint8_t *dst, uint64_t dlen, const uint8_t *vio,
                                         uint64_t vlen, int64_t rc);

typedef struct {
  uint64_t sub_io[8];
  uint64_t op, res, arg[5], fsm, is_host, saved[15];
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
                   A64_OWNER_NONE == -2 && sizeof(a64_vio_io_t) == 256U &&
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
static a64_host_blk_fn_t g_host_blk_fn = NULL;
static a64_host_hook_fn_t g_host_sys_blk_hook = NULL;
uint8_t g_host_mmio_slots[A64_VIRTIO_SCAN_MAX][A64_VIRTIO_STRIDE];

void a64_host_virtio_set_sys_blk_hook(a64_host_hook_fn_t hook) { g_host_sys_blk_hook = hook; }

void a64_host_virtio_set_blk_cb(a64_host_blk_fn_t fn) {
  g_host_blk_fn = fn;
  g_host_sys_blk_hook = NULL;
}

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

/* Executes one synchronous VirtIO-Blk request (IN/OUT/FLUSH) via MIR-verified aos_a64_vio_v2_xfer.
 * Returns 0 on success, -3 on timeout/ring-id mismatch (caller MUST quarantine slot). */
static int a64_virtio_v2_xfer_raw(uint64_t phys_base, uint64_t dma_pa, a64_kblk_ring_t *ring,
                                  uint32_t type, uint64_t sector, uint8_t *buf, uint32_t len) {
  uint8_t *mmio = a64_virtio_mmio_ptr(phys_base);
  uint8_t *dma_kva = (uint8_t *)(uintptr_t)A64_PA_TO_KVA(dma_pa);
  if (!ring->ready) {
    if (hal_a64_virtio_probe_slot(mmio, A64_VIRTIO_STRIDE) != 2LL) {
      return -1;
    }
    if (hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE) != 0LL) {
      return -2;
    }
    ring->kernel_dma_pa = dma_pa;
    int64_t irc = aos_a64_vio_v2_queue_init(mmio, A64_VIRTIO_STRIDE, dma_kva, 12288ULL,
                                            (uint8_t *)ring, sizeof(*ring));
    if (irc != 0LL) {
      (void)hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
      return (int)irc;
    }
  }
  static uint8_t dummy[1] = {0U};
  uint64_t meta[4] = {((uint64_t)type << 32), (uint64_t)len, sector, dma_pa};
  uint8_t *bp = (buf != NULL) ? buf : dummy;
  uint64_t bl = (buf != NULL) ? (uint64_t)len : 0ULL;
  int64_t rc =
      aos_a64_vio_v2_io_buf(dma_kva, 12288ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  rc = (rc == 0LL) ? aos_a64_vio_v2_xfer(mmio, A64_VIRTIO_STRIDE, dma_kva, 12288ULL,
                                         (uint8_t *)ring, sizeof(*ring))
                   : rc;
  if (rc == 0LL && type == A64_VIO_BLK_T_IN && len > 0U) {
    meta[0] |= 1ULL;
    rc = aos_a64_vio_v2_io_buf(dma_kva, 12288ULL, bp, bl, (const uint8_t *)meta, sizeof(meta));
  }
  return (int)rc;
}
#endif

static int64_t a64_vio_reset_slot(uint8_t *mmio) {
#ifdef A64_HOST_TEST
  if (g_kstate.host_inject_reset_fail) {
    return -2LL;
  }
#endif
  return hal_a64_virtio_reset_slot(mmio, A64_VIRTIO_STRIDE);
}

/* Unified VirtIO-MMIO orchestrator bridge for probe_all (1), bind_all_roles (2), bind_owner (3),
 * H3 stage1_handoff_blk (4), blk_xfer (5), and EL1-mediated Region-3 SYS_BLK_IO (6). */
int64_t a64_vio_run(uint64_t op, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t a4,
                    uint64_t a5, uint8_t *xbuf) {
  a64_vio_io_t io = {.op = op, .saved = {a0, a1, a2, a3, a4, a5}};
#ifdef A64_HOST_TEST
  io.is_host = 1ULL;
#endif
  static const uint8_t dummy_l3[1] = {0U};
  for (;;) {
    int64_t act = aos_a64_vio_orch_step((uint8_t *)&io, sizeof(io), (uint8_t *)&g_kstate,
                                        sizeof(g_kstate), (uint8_t *)&g_vio, sizeof(g_vio));
    if (act == 0LL) {
      return (int64_t)io.res;
    }
    int64_t r = 0LL;
    switch (act) {
    case 1LL:
      r = hal_a64_virtio_probe_slot(a64_virtio_mmio_ptr(io.arg[0]), A64_VIRTIO_STRIDE);
      break;
    case 2LL:
      r = hal_a64_virtio_role_classify((int64_t)io.arg[0]);
      break;
    case 3LL:
      r = a64_vio_reset_slot(a64_virtio_mmio_ptr(io.arg[0]));
      break;
    case 4LL:
      r = hal_a64_virtio_io_admit((int64_t)io.arg[0], (int64_t)io.arg[1], (int64_t)io.arg[2],
                                  (int64_t)io.arg[3], (int64_t)io.arg[4]);
      break;
    case 5LL:
      r = a64_gicv3_bind_spi((uint32_t)io.arg[0], (int32_t)io.arg[1]);
      break;
    case 6LL:
      if (io.arg[0] == 0ULL) {
        uint64_t sec0[64];
        (void)aos_a64_memzero_u64((uint8_t *)sec0, sizeof(sec0));
#ifdef A64_HOST_TEST
        r = (g_host_blk_fn == NULL)
                ? -99LL
                : g_host_blk_fn((io.arg[1] == A64_FLOOR_MMIO_BASE) ? A64_VSLOT_FLOOR
                                                                   : A64_VSLOT_RELEASE,
                                A64_VIO_BLK_T_IN, 0ULL, (uint8_t *)sec0, 512U);
#else
        a64_kblk_ring_t pring = {0U, 0U, 0U, 0U, A64_DMA_STAGE1_PA};
        r = a64_virtio_v2_xfer_raw(io.arg[1], A64_DMA_STAGE1_PA, &pring, A64_VIO_BLK_T_IN, 0ULL,
                                   (uint8_t *)sec0, 512U);
#endif
        io.arg[0] = sec0[0];
      } else if (io.arg[0] == 1ULL) {
#ifdef A64_HOST_TEST
        r = (g_host_blk_fn != NULL) ? g_host_blk_fn((uint32_t)io.arg[1], (uint32_t)io.arg[2],
                                                    io.arg[3], xbuf, (uint32_t)io.arg[4])
                                    : -2LL;
#else
        uint32_t si = (uint32_t)io.arg[1];
        a64_kblk_ring_t *rng = &g_vio.kblk_rings[si];
        r = a64_virtio_v2_xfer_raw(g_vio.vslots[si].mmio_base, rng->kernel_dma_pa, rng,
                                   (uint32_t)io.arg[2], io.arg[3], xbuf, (uint32_t)io.arg[4]);
#endif
      } else if (io.arg[0] == 2ULL) {
#ifdef A64_HOST_TEST
        r = (g_host_blk_fn != NULL) ? g_host_blk_fn(A64_VSLOT_RELEASE, A64_VIO_BLK_T_IN, io.arg[2],
                                                    g_vio.sys_blk_bounce, (uint32_t)A64_PG_SZ)
                                    : -2LL;
        if (g_host_sys_blk_hook != NULL) {
          g_host_sys_blk_hook();
        }
#else
        a64_virtio_slot_t *s = &g_vio.vslots[(uint32_t)io.arg[1]];
        r = a64_virtio_v2_xfer_raw(s->mmio_base, s->dma_pa, &g_vio.kblk_rings[A64_VSLOT_RELEASE],
                                   A64_VIO_BLK_T_IN, io.arg[2], g_vio.sys_blk_bounce,
                                   (uint32_t)A64_PG_SZ);
#endif
      } else {
        (void)aos_a64_memzero_u64((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_DMA_STAGE1_PA), 12288ULL);
      }
      break;
    case 7LL:
      if (io.arg[0] == 0ULL) {
        r = aos_a64_vio_sys_admit_pre((const uint8_t *)g_doms, sizeof(g_doms),
                                      (const uint8_t *)&g_vio, sizeof(g_vio), (uint8_t *)io.sub_io,
                                      sizeof(io.sub_io));
      } else {
        a64_dom_t *d = &g_doms[(uint32_t)io.arg[1]];
        const uint8_t *l3 = (d->l3_pt != NULL) ? (const uint8_t *)d->l3_pt : dummy_l3;
        uint64_t l3l = (d->l3_pt != NULL) ? A64_PG_SZ : 0ULL;
        if (io.arg[0] == 1ULL) {
          r = (l3l != 0ULL) ? aos_a64_vio_sys_pre((uint8_t *)d, sizeof(*d), l3, l3l,
                                                  (uint8_t *)io.sub_io, 56ULL)
                            : AOS_ESTALE;
        } else {
          r = (aos_a64_vio_sys_post((uint8_t *)d, sizeof(*d), l3, l3l, (const uint8_t *)io.sub_io,
                                    sizeof(io.sub_io)) == 1LL)
                  ? aos_a64_vio_finish_bounce((uint8_t *)(uintptr_t)A64_PA_TO_KVA(io.sub_io[6]),
                                              A64_PG_SZ, (const uint8_t *)&g_vio, sizeof(g_vio),
                                              (int64_t)io.arg[2])
                  : AOS_ESTALE;
        }
      }
      break;
    }
    io.res = (uint64_t)r;
  }
}
