/* examples/alien_os/unified_a64/mmu_a64.c -- EL1 MMU PTE-leaf dispatch boundary (global tables,
 * sysreg/TLBI/BBM, and a64_mmu_pte_op live in Pure-Alien a64_kcore{,2}_spec.aln + Alien-S). */
#include "unified_a64.h"

typedef struct {
  uint64_t op, fsm, va, asid, arg0, arg1, idx_or_ret, new_pte;
} a64_mmu_io_t;

_Static_assert(sizeof(a64_mmu_io_t) == 64U && offsetof(a64_mmu_io_t, op) == 0U &&
                   offsetof(a64_mmu_io_t, arg0) == 32U && offsetof(a64_mmu_io_t, arg1) == 40U &&
                   offsetof(a64_mmu_io_t, idx_or_ret) == 48U &&
                   offsetof(a64_mmu_io_t, new_pte) == 56U && A64_PG_SZ == 4096U && ST_ND == 16U,
               "a64_mmu_io_t layout and 4 KiB granule must match a64_os_mmu_leaves.aln");

int64_t a64_mmu_pte_act(int64_t act, int64_t a0, int64_t a1) {
  if (act == 1LL)
    return a64_pte_encode(a0, a1);
  if (act == 2LL)
    return a64_pte_classify(a0);
  return a64_pte_tombstone();
}
