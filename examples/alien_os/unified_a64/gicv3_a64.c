/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface wrapper delegating
 * all MMIO register accesses, ICC_* / MPIDR_EL1 sysreg ops, barriers, ready/owner state, and INTID
 * ownership checks to MIR-verified Typed Alien-S EM_AARCH64 leaves (a64_hal_leaves.aln + virtio). */
#include "unified_a64.h"

#define A64_GICD_MMIO_LEN 0x1000ULL

extern int64_t aos_a64_gic_owner_op(uint8_t *ks, uint64_t klen, uint8_t *owners, uint64_t olen,
                                    int64_t op, int64_t arg);

static int32_t g_intid_owner_slot[96];

#ifdef A64_HOST_TEST
static uint8_t g_host_gicd_buf[A64_GICD_MMIO_LEN];
static uint8_t g_host_gicr_buf[A64_GICR_STRIDE];
#define A64_GICD_PTR() g_host_gicd_buf
#define A64_GICR_PTR() g_host_gicr_buf
#define A64_GICR_LEN() ((uint64_t)sizeof(g_host_gicr_buf))
#else
#define A64_GICD_PTR() ((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICD_BASE))
#define A64_GICR_PTR() ((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICR_BASE))
#define A64_GICR_LEN() A64_GICR_REGION_LEN
#endif

#define GIC_OWN_OP(op, arg) \
  aos_a64_gic_owner_op((uint8_t *)&g_kstate, sizeof(g_kstate), \
                       (uint8_t *)g_intid_owner_slot, sizeof(g_intid_owner_slot), (op), (arg))

/* Dynamically binds a discovered VirtIO-MMIO SPI INTID (32..95) to owner_slot and enables it in GICD.
 * Fails closed (-1) if GICv3 is not ready or hal_a64_gic_spi_enable fails, without updating ownership. */
int a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot) {
  if (GIC_OWN_OP(A64_GIC_OP_GET_READY, 0LL) == 0LL || intid < 32U || intid >= 96U) {
    return -1;
  }
  if (hal_a64_gic_spi_enable(A64_GICD_PTR(), A64_GICD_MMIO_LEN, (int64_t)intid) != 0LL) {
    return -1;
  }
  int64_t packed = (int64_t)((uint64_t)intid | ((uint64_t)(uint32_t)owner_slot << 32));
  return (GIC_OWN_OP(A64_GIC_OP_SET_OWNER, packed) == 0LL) ? 0 : -1;
}

static int a64_gicv3_init_cpu_local(void) {
  int64_t aff32 = hal_a64_gic_mpidr_aff();
  if (hal_a64_gic_redist_wake(A64_GICR_PTR(), A64_GICR_LEN(), aff32) != 0LL) {
    return -1;
  }
  return (hal_a64_gic_cpu_init() == 0LL) ? 0 : -1;
}

/* Initializes the INTID owner table, enables GICD Group 1 NS via staged RWP-polled transitions,
 * wakes this CPU's GICR frame, and configures ICC_*. Fails closed (-1, g_kstate.gic_ready=0) on error. */
int a64_gicv3_init(void) {
  (void)GIC_OWN_OP(A64_GIC_OP_RESET, 0LL);
  if (hal_a64_gic_dist_enable(A64_GICD_PTR(), A64_GICD_MMIO_LEN) != 0LL ||
      a64_gicv3_init_cpu_local() != 0) {
    return -1;
  }
  (void)GIC_OWN_OP(A64_GIC_OP_SET_READY, 0LL);
  return 0;
}

/* Brings up a secondary CPU's GICv3 redistributor (SGI 0 enabled) and CPU interface. */
int a64_gicv3_init_secondary(void) {
  return (GIC_OWN_OP(A64_GIC_OP_GET_READY, 0LL) != 0LL) ? a64_gicv3_init_cpu_local() : -1;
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
  if (GIC_OWN_OP(A64_GIC_OP_GET_READY, 0LL) == 0LL) {
    return 0;
  }
  return (int)hal_a64_gic_intid_allowed((const uint8_t *)g_intid_owner_slot,
                                        (uint64_t)sizeof(g_intid_owner_slot),
                                        (int64_t)caller_slot, (int64_t)intid);
}
