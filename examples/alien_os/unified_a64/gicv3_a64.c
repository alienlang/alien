/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 distributor/CPU-interface wrapper delegating
 * MMIO, ICC_* / MPIDR_EL1 sysreg ops, barriers, and INTID ownership to Typed Alien-S leaves. */
#include "unified_a64.h"

#define A64_GICD_MMIO_LEN 0x1000ULL
extern int64_t aos_a64_gic_owner_op(uint8_t *ks, uint64_t klen, uint8_t *owners, uint64_t olen,
                                    int64_t op, int64_t arg);
static int32_t g_intid_owner_slot[96];

#ifdef A64_HOST_TEST
static uint8_t g_host_gicd_buf[A64_GICD_MMIO_LEN], g_host_gicr_buf[A64_GICR_STRIDE];
#define A64_GICD_PTR() g_host_gicd_buf
#define A64_GICR_PTR() g_host_gicr_buf
#define A64_GICR_LEN() ((uint64_t)sizeof(g_host_gicr_buf))
#else
#define A64_GICD_PTR() ((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICD_BASE))
#define A64_GICR_PTR() ((uint8_t *)(uintptr_t)A64_PA_TO_KVA(A64_GICR_BASE))
#define A64_GICR_LEN() A64_GICR_REGION_LEN
#endif

static int64_t gic_own(int64_t op, int64_t arg) {
  return aos_a64_gic_owner_op((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)g_intid_owner_slot,
                              sizeof(g_intid_owner_slot), op, arg);
}

int a64_gicv3_bind_spi(uint32_t intid, int32_t owner_slot) {
  if (gic_own(3LL, 0LL) == 0LL || intid < 32U || intid >= 96U ||
      hal_a64_gic_spi_enable(A64_GICD_PTR(), A64_GICD_MMIO_LEN, (int64_t)intid) != 0LL)
    return -1;
  int64_t packed = (int64_t)((uint64_t)intid | ((uint64_t)(uint32_t)owner_slot << 32));
  return (gic_own(2LL, packed) == 0LL) ? 0 : -1;
}

int a64_gicv3_init(void) {
  (void)gic_own(0LL, 0LL);
  if (hal_a64_gic_dist_enable(A64_GICD_PTR(), A64_GICD_MMIO_LEN) != 0LL ||
      hal_a64_gic_redist_wake(A64_GICR_PTR(), A64_GICR_LEN(), hal_a64_gic_mpidr_aff()) != 0LL ||
      hal_a64_gic_cpu_init() != 0LL)
    return -1;
  (void)gic_own(1LL, 0LL);
  return 0;
}

void a64_gicv3_send_sgi0(uint64_t target_mask) {
  (void)hal_a64_gic_send_sgi0((int64_t)target_mask);
}
uint32_t a64_gicv3_ack(void) { return (uint32_t)hal_a64_gic_ack(); }
void a64_gicv3_eoi(uint32_t intid) { (void)hal_a64_gic_eoi((int64_t)intid); }

int a64_gicv3_intid_allowed(uint32_t caller_slot, uint32_t intid) {
  if (gic_own(3LL, 0LL) == 0LL)
    return 0;
  return (int)hal_a64_gic_intid_allowed((const uint8_t *)g_intid_owner_slot,
                                        sizeof(g_intid_owner_slot), (int64_t)caller_slot,
                                        (int64_t)intid);
}
