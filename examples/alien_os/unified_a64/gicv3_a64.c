/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface wrapper delegating
 * all MMIO register accesses, ICC_* sysreg MSR/MRS ops, barriers, and INTID ownership checks to
 * MIR-verified, compiled Typed Alien-S EM_AARCH64 HW-HAL leaves (a64_hal_leaves.aln). */
#include "unified_a64.h"

#define A64_GICD_MMIO_LEN 0x1000ULL
#define A64_GICR_MMIO_LEN 0x1000ULL

static int32_t g_intid_owner_slot[96];

/* Dynamically binds a discovered VirtIO-MMIO SPI INTID (32..95) to owner_slot and enables it in GICD. */
void a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot) {
  if (intid < 32U || intid >= 96U) {
    return;
  }
  g_intid_owner_slot[intid] = owner_slot;
  (void)hal_a64_gic_spi_enable((uint8_t *)(uintptr_t)A64_GICD_BASE,
                               A64_GICD_MMIO_LEN, (int64_t)intid);
}

/* Initializes the INTID owner table, wakes GICR, enables GICD Group 1 NS, and configures ICC_*. */
void a64_gicv3_init(void) {
  for (uint32_t i = 0; i < 96U; i++) {
    g_intid_owner_slot[i] = A64_OWNER_NONE;
  }
  (void)hal_a64_gic_redist_wake((uint8_t *)(uintptr_t)A64_GICR_BASE, A64_GICR_MMIO_LEN);
  (void)hal_a64_gic_dist_enable((uint8_t *)(uintptr_t)A64_GICD_BASE, A64_GICD_MMIO_LEN);
  (void)hal_a64_gic_cpu_init();
}

/* Sends SGI 0 (TLB-sync kick) to target_mask via the privileged Typed Alien-S ICC_SGI1R_EL1 leaf. */
void a64_gicv3_send_sgi0(uint64_t target_mask) {
  (void)hal_a64_gic_send_sgi0((int64_t)target_mask);
}

/* Acknowledges the highest-priority pending Group 1 interrupt via the ICC_IAR1_EL1 leaf. */
uint32_t a64_gicv3_ack(void) {
  return (uint32_t)hal_a64_gic_ack();
}

/* Completes interrupt intid via the ICC_EOIR1_EL1 leaf (spurious INTID 1023 is filtered). */
void a64_gicv3_eoi(uint32_t intid) {
  (void)hal_a64_gic_eoi((int64_t)intid);
}

/* Returns 1 iff EL0 domain caller_slot owns INTID (0..95); kernel/unowned INTIDs return 0. */
int a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid) {
  return (int)hal_a64_gic_intid_allowed((const uint8_t *)g_intid_owner_slot,
                                        (uint64_t)sizeof(g_intid_owner_slot),
                                        (int64_t)caller_slot, (int64_t)intid);
}
