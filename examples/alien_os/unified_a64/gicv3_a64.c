/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface (ICC_IAR1_EL1/ICC_EOIR1_EL1),
 * SGI 0 TLB-sync kick, INTID 48/49/50 per-domain ownership table, and spurious IRQ 1023 filtering. */
#include "unified_a64.h"

static int32_t g_intid_owner_slot[64];

static inline uint32_t mmio_r32(uint64_t addr) {
  return *(volatile uint32_t *)addr;
}

static inline void mmio_w32(uint64_t addr, uint32_t val) {
  *(volatile uint32_t *)addr = val;
}

void a64_gicv3_init(void) {
  for (uint32_t i = 0; i < 64U; i++) {
    g_intid_owner_slot[i] = A64_OWNER_NONE;
  }
  /* Pinned QEMU virt-8.2 INTIDs: 48 = blk_drv (slot 4), 49 = nic_drv (slot 5), 50 = kernel floor_blk (-1) */
  g_intid_owner_slot[A64_INTID_BLK] = 4;
  g_intid_owner_slot[A64_INTID_NET] = 5;
  g_intid_owner_slot[A64_INTID_FLOOR] = A64_OWNER_KERNEL;

  /* Wake Redistributor: clear GICR_WAKER.ProcessorSleep (bit 1) and poll ChildrenAsleep (bit 2) == 0 */
  uint32_t waker = mmio_r32(A64_GICR_BASE + 0x0014ULL);
  mmio_w32(A64_GICR_BASE + 0x0014ULL, waker & ~(1U << 1));
  for (uint32_t spins = 0; spins < 1000000U; spins++) {
    if ((mmio_r32(A64_GICR_BASE + 0x0014ULL) & (1U << 2)) == 0U) {
      break;
    }
  }

  /* Configure INTIDs 48/49/50 (bits 16..18 of GICD_IGROUPR1 / GICD_ISENABLER1) as Group 1NS and enabled */
  uint32_t spi_mask = (1U << (A64_INTID_BLK - 32U)) |
                      (1U << (A64_INTID_NET - 32U)) |
                      (1U << (A64_INTID_FLOOR - 32U));
  mmio_w32(A64_GICD_BASE + 0x0084ULL, mmio_r32(A64_GICD_BASE + 0x0084ULL) | spi_mask);
  mmio_w32(A64_GICD_BASE + 0x0104ULL, spi_mask);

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
  int32_t owner = g_intid_owner_slot[intid];
  if (owner < 0) {
    return 0; /* kernel-only (-1) or unowned (-2) INTIDs are never allowed for EL0 domains */
  }
  return ((uint32_t)owner == caller_slot) ? 1 : 0;
}
