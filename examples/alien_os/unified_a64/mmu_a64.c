/* examples/alien_os/unified_a64/mmu_a64.c -- EL1 MMU setup (TCR_EL1/MAIR_EL1), strict Break-Before-Make,
 * 8-bit pinned ASID (slot + 1), shared cut1_end_locked(slot, expected_gen), and monotonic g_next_dom_gen. */
#include "unified_a64.h"

a64_dom_t g_doms[ST_ND];
a64_percpu_t g_percpu[A64_MAX_CPUS];
volatile uint32_t g_health_state = HEALTH_LIVE;
volatile uint64_t g_next_dom_gen = 1ULL;

void a64_mmu_init_el1(void) {
  uint64_t mair = A64_MAIR_VALUE;
  uint64_t tcr = A64_TCR_VALUE;
  __asm__ volatile("msr mair_el1, %0" :: "r"(mair));
  __asm__ volatile("msr tcr_el1, %0" :: "r"(tcr));
  __asm__ volatile("isb");
}

/* Strict ARMv8 Break-Before-Make: invalidate -> DSB ISHST -> TLBI VAE1IS (with ASID) -> DSB ISH -> write new PTE. */
void a64_bbm_update_pte(volatile uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte) {
  uint64_t vae = ((uint64_t)asid << 48) | ((va >> 12) & 0x0000000fffffffffULL);
  *pte_ptr = 0ULL;
  __asm__ volatile("dsb ishst\n"
                   "tlbi vae1is, %0\n"
                   "dsb ish\n"
                   "isb\n"
                   :: "r"(vae) : "memory");
  *pte_ptr = new_pte;
  __asm__ volatile("dsb ishst" ::: "memory");
}

/* Invalidates all EL0 TLB entries for pinned ASID = (slot + 1) across the inner-shareable domain. */
void a64_tlbi_asid(uint32_t slot) {
  uint64_t asid = ((uint64_t)(slot + 1U) & 0xffULL) << 48;
  __asm__ volatile("dsb ishst\n"
                   "tlbi aside1is, %0\n"
                   "dsb ish\n"
                   "isb\n"
                   :: "r"(asid) : "memory");
}

/* Single-owner Cut-1 close primitive (A64-R9-01): must be called under SchedLock.
 * Returns 1 iff this call performed the unique transition to DS_DYING for (slot, expected_gen). */
int cut1_end_locked(uint32_t slot, uint64_t expected_gen) {
  if (slot >= ST_ND || expected_gen == 0ULL) {
    return 0;
  }
  a64_dom_t *d = &g_doms[slot];
  if (!d->used || d->dom_gen != expected_gen) {
    return 0;
  }
  if (d->d_state != DS_RUNNABLE && d->d_state != DS_RUNNING && d->d_state != DS_BLOCKED) {
    return 0;
  }
  d->d_state = DS_DYING;
  if (d->critical) {
    g_health_state = HEALTH_DEGRADED;
  }
  return 1;
}

/* Monotonic boot-wide 52-bit domain generation allocator (A64-R12-01); fails closed with AOS_ENOMEM. */
int64_t a64_alloc_dom_gen(void) {
  uint64_t cur = __atomic_fetch_add(&g_next_dom_gen, 1ULL, __ATOMIC_SEQ_CST);
  if (cur == 0ULL || cur >= (1ULL << 52)) {
    return AOS_ENOMEM;
  }
  return (int64_t)cur;
}
