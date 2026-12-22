/* examples/alien_os/unified_a64/mmu_a64.c -- EL1 MMU global backing tables, ABI layout locks, and
 * PTE-leaf dispatch boundary (sysreg/TLBI/BBM/table-init live in Pure-Alien a64_kcore_spec.aln +
 * --strict-unpriv Typed Alien-S leaves). */
#include "unified_a64.h"

extern int64_t aos_a64_mmu_pte_step(const uint8_t *l3, uint64_t llen, uint8_t *io, uint64_t ilen);
extern void a64_bbm_update_pte(uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte);

typedef struct {
  uint64_t op, fsm, va, asid, arg0, arg1, idx_or_ret, new_pte;
} a64_mmu_io_t;

_Static_assert(sizeof(a64_mmu_io_t) == 64U && offsetof(a64_mmu_io_t, op) == 0U &&
                   offsetof(a64_mmu_io_t, arg0) == 32U && offsetof(a64_mmu_io_t, arg1) == 40U &&
                   offsetof(a64_mmu_io_t, idx_or_ret) == 48U &&
                   offsetof(a64_mmu_io_t, new_pte) == 56U,
               "a64_mmu_io_t layout must match a64_os_mmu_leaves.aln");

a64_dom_t g_doms[ST_ND];
a64_percpu_t g_percpu[A64_MAX_CPUS];
a64_kstate_t g_kstate = {.health_state = HEALTH_LIVE,
                         .next_dom_gen = 1ULL,
                         .boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE,
                         .floor_ver = 1ULL};
const uint64_t g_idle_ttbr0_pg[512] __attribute__((aligned(4096))) = {0ULL};
uint64_t g_dom_pt[ST_ND][4][512] __attribute__((aligned(4096)));
#ifdef A64_HOST_TEST
uint32_t g_host_tlbi_asid_cnt[ST_ND];
#endif
_Static_assert(
    sizeof(g_idle_ttbr0_pg) == 4096U && sizeof(g_dom_pt) == 262144U &&
        sizeof(g_dom_pt[0]) == 16384U,
    "idle TTBR0 and g_dom_pt layouts must match 4 KiB granule and aos_a64_mmu_init_tables");

int64_t a64_mmu_pte_op(uint64_t *l3_pt, uint64_t op, uint64_t va, uint32_t asid, uint64_t phys,
                       int64_t flags) {
  static const uint8_t dummy[1] = {0U};
  a64_mmu_io_t io = {op, 0ULL, va, (uint64_t)asid, phys, (uint64_t)flags, 0ULL, 0ULL};
  for (;;) {
    int64_t act = aos_a64_mmu_pte_step(l3_pt ? (const uint8_t *)l3_pt : dummy,
                                       l3_pt ? A64_PG_SZ : 0ULL, (uint8_t *)&io, sizeof(io));
    if (act == 0LL)
      return (int64_t)io.idx_or_ret;
    if (act == 1LL) {
      int64_t pte = a64_pte_encode((int64_t)io.arg0, (int64_t)io.arg1);
      io.arg0 = (uint64_t)pte;
      io.arg1 = (uint64_t)((pte >= 0LL) ? a64_pte_classify(pte) : -1LL);
    } else if (act == 2LL)
      io.arg1 = (uint64_t)a64_pte_classify((int64_t)io.arg0);
    else if (act == 3LL) {
      int64_t tomb = a64_pte_tombstone();
      io.arg0 = (uint64_t)tomb;
      io.arg1 = (uint64_t)a64_pte_classify(tomb);
    } else if (act == 4LL)
      a64_bbm_update_pte(&l3_pt[(uint32_t)io.idx_or_ret], va, (uint16_t)asid, io.new_pte);
    else
      return -22LL;
  }
}
