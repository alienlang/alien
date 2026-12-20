/* examples/alien_os/unified_a64/mmu_a64.c -- EL1 MMU setup (TCR_EL1/MAIR_EL1/idle TTBR0),
 * strict Break-Before-Make, 8-bit pinned ASID (slot + 1), low user-space [0x00400000, 0x00600000)
 * 4-level EL0 tables, shared cut1_end_locked(slot, expected_gen), and monotonic g_next_dom_gen. */
#include "unified_a64.h"

/* Compiled MIR-verified --strict-unpriv Typed Alien-S MMU/Cut-1 leaves (a64_os_ipc_leaves.aln). */
extern int64_t aos_a64_mmu_va_to_l3_idx(int64_t va);
extern int64_t aos_a64_memzero_u64(uint8_t *buf, uint64_t len);
extern int64_t aos_a64_cut1_transition(uint8_t *dom, uint64_t dlen, int64_t expected_gen);

a64_dom_t g_doms[ST_ND];
a64_percpu_t g_percpu[A64_MAX_CPUS];
uint32_t g_health_state = HEALTH_LIVE;
uint32_t g_health_dirty = 0U;
uint64_t g_next_dom_gen = 1ULL;

#ifdef A64_HOST_TEST
uint32_t g_host_cpu_id = 0U;
uint32_t g_host_tlbi_asid_cnt[ST_ND];
#endif

/* All-zero 4 KiB idle TTBR0 table (ASID 0 reserved for idle; never maps EL0 addresses). */
const uint64_t g_idle_ttbr0_pg[512] __attribute__((aligned(4096))) = {0ULL};
_Static_assert(sizeof(g_idle_ttbr0_pg) == 4096U, "idle TTBR0 table must match 4 KiB granule");

/* Static 4-level EL0 page tables for each domain slot covering [A64_U_LO, A64_U_HI) = 2 MiB. */
static uint64_t g_dom_l0[ST_ND][512] __attribute__((aligned(4096)));
static uint64_t g_dom_l1[ST_ND][512] __attribute__((aligned(4096)));
static uint64_t g_dom_l2[ST_ND][512] __attribute__((aligned(4096)));
static uint64_t g_dom_l3[ST_ND][512] __attribute__((aligned(4096)));

static inline uint64_t a64_mmu_kva_to_pa(const void *p) {
  uint64_t va = (uint64_t)(uintptr_t)p;
  if (va >= A64_KERNEL_VA_BASE) {
    va -= (A64_KERNEL_VA_BASE - A64_RAM_PA_BASE);
  }
  return va & 0x0000fffffffff000ULL;
}

void a64_el1_init_cpu_id(void) {
#ifdef A64_HOST_TEST
  g_host_cpu_id = 0U;
#else
  uint64_t mpidr = 0ULL;
  __asm__ volatile("mrs %0, mpidr_el1" : "=r"(mpidr));
  uint64_t cpu_id = mpidr & 0xffULL;
  if (cpu_id >= A64_MAX_CPUS) {
    for (;;) {
      __asm__ volatile("wfe");
    }
  }
  __asm__ volatile("msr tpidr_el1, %0\nisb\n" :: "r"(cpu_id) : "memory");
#endif
}

void a64_el1_enable_irq_pan(void) {
#ifndef A64_HOST_TEST
  __asm__ volatile("msr pan, #1\n"
                   "msr daifclr, #2\n" ::: "memory");
#endif
}

void a64_el1_wfi(void) {
#ifndef A64_HOST_TEST
  __asm__ volatile("wfi");
#endif
}

void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid) {
  if (asid == 0U || asid > ST_ND) {
    return;
  }
#ifdef A64_HOST_TEST
  (void)pt_pa;
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
#else
  uint64_t ttbr0 = (((uint64_t)asid & 0xffULL) << 48) | (pt_pa & 0x0000fffffffff000ULL);
  uint64_t tcr = 0ULL;
  __asm__ volatile("msr ttbr0_el1, %1\n"
                   "mrs %0, tcr_el1\n"
                   "bic %0, %0, #(1 << 7)\n"
                   "msr tcr_el1, %0\n"
                   "isb\n" : "=&r"(tcr) : "r"(ttbr0) : "memory");
#endif
}

void a64_mmu_switch_ttbr0_idle(void) {
#ifdef A64_HOST_TEST
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
#else
  uint64_t idle_pa = a64_mmu_kva_to_pa(g_idle_ttbr0_pg);
  uint64_t tcr = 0ULL;
  __asm__ volatile("msr ttbr0_el1, %1\n"
                   "mrs %0, tcr_el1\n"
                   "orr %0, %0, #(1 << 7)\n"
                   "msr tcr_el1, %0\n"
                   "isb\n" : "=&r"(tcr) : "r"(idle_pa) : "memory");
#endif
}

void a64_mmu_init_el1(void) {
#ifdef A64_HOST_TEST
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
#else
  /* entry_a64.S already enabled TTBR1_EL1 + SCTLR_EL1.M|C|I|WXN and tore down the identity map.
   * Re-assert MAIR_EL1/TCR_EL1 and ensure TTBR0_EL1 points to g_idle_ttbr0_pg with EPD0 = 1. */
  uint64_t mair = A64_MAIR_VALUE;
  uint64_t tcr = A64_TCR_VALUE | (1ULL << 7);
  uint64_t idle_pa = a64_mmu_kva_to_pa(g_idle_ttbr0_pg);
  __asm__ volatile("msr mair_el1, %0\n"
                   "msr tcr_el1, %1\n"
                   "msr ttbr0_el1, %2\n"
                   "isb\n"
                   "tlbi vmalle1is\n"
                   "dsb ish\n"
                   "isb\n"
                   :: "r"(mair), "r"(tcr), "r"(idle_pa) : "memory");
#endif
}

/* Strict ARMv8 Break-Before-Make: invalidate -> DSB ISHST -> TLBI VAE1IS (with ASID) -> DSB ISH -> write new PTE. */
void a64_bbm_update_pte(uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte) {
#ifdef A64_HOST_TEST
  (void)va;
  (void)asid;
  __atomic_store_n(pte_ptr, 0ULL, __ATOMIC_SEQ_CST);
  __atomic_store_n(pte_ptr, new_pte, __ATOMIC_SEQ_CST);
#else
  uint64_t vae = ((uint64_t)asid << 48) | ((va >> 12) & 0x0000000fffffffffULL);
  __atomic_store_n(pte_ptr, 0ULL, __ATOMIC_RELAXED);
  __asm__ volatile("dsb ishst\n"
                   "tlbi vae1is, %0\n"
                   "dsb ish\n"
                   "isb\n"
                   :: "r"(vae) : "memory");
  __atomic_store_n(pte_ptr, new_pte, __ATOMIC_RELAXED);
  __asm__ volatile("dsb ishst" ::: "memory");
#endif
}

/* Invalidates all EL0 TLB entries for pinned ASID = (slot + 1) across the inner-shareable domain. */
void a64_tlbi_asid(uint32_t slot) {
  if (slot >= ST_ND) {
    return;
  }
#ifdef A64_HOST_TEST
  __atomic_fetch_add(&g_host_tlbi_asid_cnt[slot], 1U, __ATOMIC_SEQ_CST);
#else
  uint64_t asid = ((uint64_t)(slot + 1U) & 0xffULL) << 48;
  __asm__ volatile("dsb ishst\n"
                   "tlbi aside1is, %0\n"
                   "dsb ish\n"
                   "isb\n"
                   :: "r"(asid) : "memory");
#endif
}

/* Maps one 4 KiB EL0 page using the MIR-verified a64_pte_encode & a64_pte_classify leaves and
 * strict Break-Before-Make. Enforces W^X and rejects invalid/out-of-window addresses. */
int64_t a64_mmu_map_page(uint64_t *l3_pt, uint64_t va, uint16_t asid,
                         uint64_t phys, int64_t pte_flags) {
  int64_t idx = aos_a64_mmu_va_to_l3_idx((int64_t)va);
  if (l3_pt == NULL || asid == 0U || asid > ST_ND || idx < 0LL) {
    return AOS_EINVAL;
  }
  int64_t pte = a64_pte_encode((int64_t)phys, pte_flags);
  if (pte < 0LL || a64_pte_classify(pte) != 1LL) {
    return AOS_EINVAL;
  }
  a64_bbm_update_pte(&l3_pt[(uint32_t)idx], va, asid, (uint64_t)pte);
  return AOS_OK;
}

/* Atomically replaces a live EL0 mapping with the canonical moved-page tombstone (1ULL << 55)
 * using a64_pte_classify + a64_pte_tombstone + strict Break-Before-Make. */
int64_t a64_mmu_tombstone_page(uint64_t *l3_pt, uint64_t va, uint16_t asid) {
  int64_t idx = aos_a64_mmu_va_to_l3_idx((int64_t)va);
  if (l3_pt == NULL || asid == 0U || asid > ST_ND || idx < 0LL) {
    return AOS_EINVAL;
  }
  uint64_t cur = __atomic_load_n(&l3_pt[(uint32_t)idx], __ATOMIC_ACQUIRE);
  int64_t cur_cls = a64_pte_classify((int64_t)cur);
  if (cur_cls == -2LL) {
    return AOS_ESTALE;
  }
  if (cur_cls != 1LL) {
    return AOS_EFAULT;
  }
  int64_t tomb = a64_pte_tombstone();
  if (a64_pte_classify(tomb) != -2LL) {
    return AOS_EINVAL;
  }
  a64_bbm_update_pte(&l3_pt[(uint32_t)idx], va, asid, (uint64_t)tomb);
  return AOS_OK;
}

/* Classifies an EL0 L3 PTE via the verified a64_pte_classify leaf (0=invalid, -2=tombstone, 1=valid). */
int64_t a64_mmu_classify_page(const uint64_t *l3_pt, uint64_t va) {
  int64_t idx = aos_a64_mmu_va_to_l3_idx((int64_t)va);
  if (l3_pt == NULL || idx < 0LL) {
    return -1LL;
  }
  return a64_pte_classify((int64_t)__atomic_load_n(&l3_pt[(uint32_t)idx], __ATOMIC_ACQUIRE));
}

/* Clears all 4 levels of TTBR0 page tables for domain slot (0..ST_ND-1). */
void a64_mmu_clear_dom_tables(uint32_t slot) {
  if (slot >= ST_ND) {
    return;
  }
  (void)aos_a64_memzero_u64((uint8_t *)g_dom_l0[slot], sizeof(g_dom_l0[slot]));
  (void)aos_a64_memzero_u64((uint8_t *)g_dom_l1[slot], sizeof(g_dom_l1[slot]));
  (void)aos_a64_memzero_u64((uint8_t *)g_dom_l2[slot], sizeof(g_dom_l2[slot]));
  (void)aos_a64_memzero_u64((uint8_t *)g_dom_l3[slot], sizeof(g_dom_l3[slot]));
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
}

/* Initializes the 4-level TTBR0 page table hierarchy for domain slot (0..ST_ND-1) covering
 * low user-space [A64_U_LO=0x00400000, A64_U_HI=0x00600000), clearing all 512 L3 entries first. */
int a64_mmu_init_dom_tables(uint32_t slot, uint64_t *out_l0_pa, uint64_t **out_l3_pt) {
  if (slot >= ST_ND || out_l0_pa == NULL || out_l3_pt == NULL) {
    return -1;
  }
  a64_mmu_clear_dom_tables(slot);
  /* L0[0] -> L1, L1[0] (0..1 GiB) -> L2, L2[2] (2 MiB @ 0x00400000) -> L3 (table desc = 0b11). */
  g_dom_l0[slot][0] = a64_mmu_kva_to_pa(g_dom_l1[slot]) | 3ULL;
  g_dom_l1[slot][0] = a64_mmu_kva_to_pa(g_dom_l2[slot]) | 3ULL;
  g_dom_l2[slot][A64_U_LO >> 21] = a64_mmu_kva_to_pa(g_dom_l3[slot]) | 3ULL;
#ifdef A64_HOST_TEST
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
#else
  __asm__ volatile("dsb ishst" ::: "memory");
#endif
  *out_l0_pa = a64_mmu_kva_to_pa(g_dom_l0[slot]);
  *out_l3_pt = g_dom_l3[slot];
  return 0;
}

/* Single-owner Cut-1 close primitive (A64-R9-01): must be called under SchedLock.
 * Returns 1 iff this call performed the unique transition to DS_DYING for (slot, expected_gen). */
int cut1_end_locked(uint32_t slot, uint64_t expected_gen) {
  if (slot >= ST_ND) {
    return 0;
  }
  int64_t tr = aos_a64_cut1_transition((uint8_t *)&g_doms[slot], sizeof(g_doms[slot]),
                                       (int64_t)expected_gen);
  if (tr == 0LL) {
    return 0;
  }
  if (tr == 2LL) {
    uint32_t cur_h = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
    if (cur_h == HEALTH_ADVANCING) {
      __atomic_store_n(&g_health_dirty, 1U, __ATOMIC_SEQ_CST);
    } else if (cur_h == HEALTH_LIVE || cur_h == HEALTH_COMMITTED) {
      if (!__atomic_compare_exchange_n(&g_health_state, &cur_h, HEALTH_DEGRADED, 0,
                                       __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST) &&
          cur_h == HEALTH_ADVANCING) {
        __atomic_store_n(&g_health_dirty, 1U, __ATOMIC_SEQ_CST);
      }
    }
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
