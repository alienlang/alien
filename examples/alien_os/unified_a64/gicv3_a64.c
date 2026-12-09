/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface (ICC_IAR1_EL1/ICC_EOIR1_EL1),
 * SGI 0 TLB-sync kick, INTID 48/49/50 per-domain ownership table, and spurious IRQ 1023 filtering. */
#include "unified_a64.h"

static uint32_t g_intid_owner_slot[64];

static inline void mmio_w32(uint64_t addr, uint32_t val) {
  *(volatile uint32_t *)addr = val;
}

void a64_gicv3_init(void) {
  for (uint32_t i = 0; i < 64U; i++) {
    g_intid_owner_slot[i] = ST_ND;
  }
  /* Pinned QEMU virt-8.2 INTIDs: 48 = blk_drv (slot 4), 49 = nic_drv (slot 5), 50 = kernel floor_blk */
  g_intid_owner_slot[A64_INTID_BLK] = 4U;
  g_intid_owner_slot[A64_INTID_NET] = 5U;
  g_intid_owner_slot[A64_INTID_FLOOR] = 0U;

  /* Enable GICD Group 1 NS with affinity routing (ARE_NS | EnableGrp1NS) */
  mmio_w32(A64_GICD_BASE + 0x0000ULL, (1U << 4) | (1U << 1));
  /* Enable CPU interface Group 1 interrupts (ICC_IGRPEN1_EL1 = 1, ICC_PMR_EL1 = 0xFF) */
  uint64_t pmr = 0xffULL;
  uint64_t grp1 = 1ULL;
  __asm__ volatile("msr s3_0_c4_c6_0, %0" :: "r"(pmr));
  __asm__ volatile("msr s3_0_c12_c12_7, %0" :: "r"(grp1));
  __asm__ volatile("isb");
}

void a64_gicv3_send_sgi0(uint64_t target_mask) {
  /* ICC_SGI1R_EL1: INTID=0 in [27:24], TargetList in [15:0] */
  uint64_t sgi1r = (target_mask & 0xffffULL);
  __asm__ volatile("dsb ishst\n"
                   "msr s3_0_c12_c11_5, %0\n"
                   "isb\n"
                   :: "r"(sgi1r) : "memory");
}

uint32_t a64_gicv3_ack(void) {
  uint64_t iar = 0;
  __asm__ volatile("mrs %0, s3_0_c12_c12_0" : "=r"(iar));
  return (uint32_t)(iar & 0x00ffffffULL);
}

void a64_gicv3_eoi(uint32_t intid) {
  if (intid == A64_INTID_SPURIOUS) {
    return;
  }
  uint64_t v = (uint64_t)intid;
  __asm__ volatile("msr s3_0_c12_c12_1, %0\n"
                   "isb\n"
                   :: "r"(v));
}

int a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid) {
  if (intid >= 64U) {
    return 0;
  }
  return g_intid_owner_slot[intid] == caller_slot ? 1 : 0;
}
