/* examples/alien_os/unified_a64/gicv3_a64.c -- GICv3 HW-HAL leaf dispatch boundary (all 6
 * a64_gicv3_* entrypoints and BSS state live in Pure-Alien a64_kcore2_spec.aln + Alien-S). */
#include "unified_a64.h"

_Static_assert(A64_PHYS_MAP_BASE == 0xffff000000000000ULL && A64_GICD_BASE == 0x08000000ULL &&
                   A64_GICR_BASE == 0x080a0000ULL && A64_GICR_STRIDE == 0x00020000ULL &&
                   A64_GICR_REGION_LEN == 0x00100000ULL,
               "GICv3 high-half address and stride literals must match a64_kcore2_spec.aln");

int64_t a64_gic_hal_act(int64_t act, uint8_t *p, uint64_t l, int64_t a0, int64_t a1) {
  if (act == 0LL)
    return hal_a64_gic_dist_enable(p, l);
  if (act == 1LL)
    return hal_a64_gic_redist_wake(p, l, a0);
  if (act == 2LL)
    return hal_a64_gic_mpidr_aff();
  if (act == 3LL)
    return hal_a64_gic_cpu_init();
  if (act == 4LL)
    return hal_a64_gic_spi_enable(p, l, a0);
  if (act == 5LL)
    return hal_a64_gic_send_sgi0(a0);
  if (act == 6LL)
    return hal_a64_gic_ack();
  if (act == 7LL)
    return hal_a64_gic_eoi(a0);
  return hal_a64_gic_intid_allowed(p, l, a0, a1);
}
