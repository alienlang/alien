/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface wrapper delegating
 * all MMIO register accesses, ICC_* / MPIDR_EL1 sysreg ops, barriers, and INTID ownership checks to
 * MIR-verified, compiled Typed Alien-S EM_AARCH64 HW-HAL leaves (a64_hal_leaves.aln). */
#include "unified_a64.h"

#define A64_GICD_MMIO_LEN 0x1000ULL

static int32_t g_intid_owner_slot[96];
static uint32_t g_gic_ready = 0U;

#ifdef A64_HOST_TEST
static uint8_t g_host_gicd_buf[A64_GICD_MMIO_LEN];
static uint8_t g_host_gicr_buf[A64_GICR_STRIDE];

static uint8_t *a64_gicd_ptr(void) {
  return g_host_gicd_buf;
}

static uint8_t *a64_gicr_ptr(void) {
  return g_host_gicr_buf;
}

static uint64_t a64_gicr_len(void) {
  return (uint64_t)sizeof(g_host_gicr_buf);
}
#else
static uint8_t *a64_gicd_ptr(void) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICD_BASE);
}

static uint8_t *a64_gicr_ptr(void) {
  return (uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICR_BASE);
}

static uint64_t a64_gicr_len(void) {
  return A64_GICR_REGION_LEN;
}
#endif

/* Dynamically binds a discovered VirtIO-MMIO SPI INTID (32..95) to owner_slot and enables it in GICD.
 * Fails closed (-1) if GICv3 is not ready or hal_a64_gic_spi_enable fails, without updating ownership. */
int a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot) {
  if (!g_gic_ready || intid < 32U || intid >= 96U) {
    return -1;
  }
  if (hal_a64_gic_spi_enable(a64_gicd_ptr(), A64_GICD_MMIO_LEN, (int64_t)intid) != 0LL) {
    return -1;
  }
  g_intid_owner_slot[intid] = owner_slot;
  return 0;
}

/* Initializes the INTID owner table, enables GICD Group 1 NS via staged RWP-polled transitions,
 * wakes this CPU's GICR frame, and configures ICC_*. Fails closed (-1, g_gic_ready=0) on error. */
int a64_gicv3_init(void) {
  g_gic_ready = 0U;
  for (uint32_t i = 0; i < 96U; i++) {
    g_intid_owner_slot[i] = A64_OWNER_NONE;
  }
  if (hal_a64_gic_dist_enable(a64_gicd_ptr(), A64_GICD_MMIO_LEN) != 0LL) {
    return -1;
  }
  int64_t aff32 = hal_a64_gic_mpidr_aff();
  if (hal_a64_gic_redist_wake(a64_gicr_ptr(), a64_gicr_len(), aff32) != 0LL) {
    return -1;
  }
  if (hal_a64_gic_cpu_init() != 0LL) {
    return -1;
  }
  g_gic_ready = 1U;
  return 0;
}

/* Brings up a secondary CPU's GICv3 redistributor (SGI 0 enabled) and CPU interface. */
int a64_gicv3_init_secondary(void) {
  if (!g_gic_ready) {
    return -1;
  }
  int64_t aff32 = hal_a64_gic_mpidr_aff();
  if (hal_a64_gic_redist_wake(a64_gicr_ptr(), a64_gicr_len(), aff32) != 0LL) {
    return -1;
  }
  if (hal_a64_gic_cpu_init() != 0LL) {
    return -1;
  }
  return 0;
}

/* Sends SGI 0 (TLB-sync kick) to target_mask via the privileged Typed Alien-S ICC_SGI1R_EL1 leaf. */
void a64_gicv3_send_sgi0(uint64_t target_mask) {
  (void)hal_a64_gic_send_sgi0((int64_t)target_mask);
}

/* Acknowledges the highest-priority pending Group 1 interrupt via the ICC_IAR1_EL1 leaf. */
uint32_t a64_gicv3_ack(void) {
  return (uint32_t)hal_a64_gic_ack();
}

/* Completes interrupt intid via the ICC_EOIR1_EL1 leaf (special INTIDs 1020..1023 are filtered). */
void a64_gicv3_eoi(uint32_t intid) {
  (void)hal_a64_gic_eoi((int64_t)intid);
}

/* Returns 1 iff GICv3 is ready and EL0 domain caller_slot owns INTID (0..95). */
int a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid) {
  if (!g_gic_ready) {
    return 0;
  }
  return (int)hal_a64_gic_intid_allowed((const uint8_t *)g_intid_owner_slot,
                                        (uint64_t)sizeof(g_intid_owner_slot),
                                        (int64_t)caller_slot, (int64_t)intid);
}
