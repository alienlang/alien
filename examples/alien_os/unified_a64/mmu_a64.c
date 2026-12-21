/* examples/alien_os/unified_a64/mmu_a64.c -- Thin EL1 sysreg/TLBI/BBM hardware boundary;
 * 4-level EL0 page-table init/zeroing and PTE planning live in Typed Alien-S leaves. */
#include "unified_a64.h"

extern int64_t aos_a64_mmu_pte_step(const uint8_t *l3, uint64_t llen, uint8_t *io, uint64_t ilen);
extern int64_t aos_a64_mmu_init_tables(uint8_t *pt_pool, uint64_t plen, int64_t slot,
                                       int64_t slot_pa, int64_t do_link);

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
static uint64_t g_dom_pt[ST_ND][4][512] __attribute__((aligned(4096)));
_Static_assert(
    sizeof(g_idle_ttbr0_pg) == 4096U && sizeof(g_dom_pt) == 262144U &&
        sizeof(g_dom_pt[0]) == 16384U,
    "idle TTBR0 and g_dom_pt layouts must match 4 KiB granule and aos_a64_mmu_init_tables");

#ifdef A64_HOST_TEST
uint32_t g_host_tlbi_asid_cnt[ST_ND];
void a64_el1_init_cpu_id(void) { g_kstate.host_cpu_id = 0ULL; }
void a64_el1_enable_irq_pan(void) {}
void a64_el1_wfi(void) {}
void a64_el1_yield(void) {}
void a64_el1_sev(void) {}
void a64_mmu_switch_ttbr0_idle(void) { __atomic_thread_fence(__ATOMIC_SEQ_CST); }
void a64_mmu_init_el1(void) { __atomic_thread_fence(__ATOMIC_SEQ_CST); }
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid) {
  (void)pt_pa;
  if (asid != 0U && asid <= ST_ND)
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
}
/* Strict ARMv8 Break-Before-Make (BBM) L3 update:
 * invalidate PTE -> DSB ISHST -> TLBI VAE1IS (ASID, VA) -> DSB ISH -> ISB -> install new PTE ->
 * DSB ISHST. */
static void a64_bbm_update_pte(uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte) {
  (void)va;
  (void)asid;
  __atomic_store_n(pte_ptr, 0ULL, __ATOMIC_SEQ_CST);
  __atomic_store_n(pte_ptr, new_pte, __ATOMIC_SEQ_CST);
}
void a64_tlbi_asid(uint32_t slot) {
  if (slot < ST_ND)
    __atomic_fetch_add(&g_host_tlbi_asid_cnt[slot], 1U, __ATOMIC_SEQ_CST);
}
#else
void a64_el1_init_cpu_id(void) {
  uint64_t cpu_id = ((uint64_t)hal_a64_gic_mpidr_aff()) & 0xffULL;
  if (cpu_id >= A64_MAX_CPUS)
    for (;;)
      __asm__ volatile("wfe");
  __asm__ volatile("msr tpidr_el1, %0\nisb\n" ::"r"(cpu_id) : "memory");
}
void a64_el1_enable_irq_pan(void) {
  __asm__ volatile("msr pan, #1\nmsr daifclr, #2\n" ::: "memory");
}
void a64_el1_wfi(void) { __asm__ volatile("wfi"); }
void a64_el1_yield(void) { __asm__ volatile("yield" ::: "memory"); }
void a64_el1_sev(void) { __asm__ volatile("sev" ::: "memory"); }
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid) {
  if (asid == 0U || asid > ST_ND)
    return;
  uint64_t ttbr0 = (((uint64_t)asid & 0xffULL) << 48) | (pt_pa & 0x0000fffffffff000ULL), tcr = 0ULL;
  __asm__ volatile(
      "msr ttbr0_el1, %1\nmrs %0, tcr_el1\nbic %0, %0, #(1 << 7)\nmsr tcr_el1, %0\nisb\n"
      : "=&r"(tcr)
      : "r"(ttbr0)
      : "memory");
}
void a64_mmu_switch_ttbr0_idle(void) {
  uint64_t idle_pa = a64_kva_to_pa(g_idle_ttbr0_pg), tcr = 0ULL;
  __asm__ volatile(
      "msr ttbr0_el1, %1\nmrs %0, tcr_el1\norr %0, %0, #(1 << 7)\nmsr tcr_el1, %0\nisb\n"
      : "=&r"(tcr)
      : "r"(idle_pa)
      : "memory");
}
void a64_mmu_init_el1(void) {
  uint64_t mair = A64_MAIR_VALUE, tcr = A64_TCR_VALUE | (1ULL << 7);
  uint64_t idle_pa = a64_kva_to_pa(g_idle_ttbr0_pg);
  __asm__ volatile(
      "msr mair_el1, %0\nmsr tcr_el1, %1\nmsr ttbr0_el1, %2\nisb\ntlbi vmalle1is\ndsb ish\nisb\n" ::
          "r"(mair),
      "r"(tcr), "r"(idle_pa)
      : "memory");
}
/* Strict ARMv8 Break-Before-Make (BBM) L3 update:
 * invalidate PTE -> DSB ISHST -> TLBI VAE1IS (ASID, VA) -> DSB ISH -> ISB -> install new PTE ->
 * DSB ISHST. */
static void a64_bbm_update_pte(uint64_t *pte_ptr, uint64_t va, uint16_t asid, uint64_t new_pte) {
  uint64_t vae = ((uint64_t)asid << 48) | ((va >> 12) & 0x0000000fffffffffULL);
  __atomic_store_n(pte_ptr, 0ULL, __ATOMIC_RELAXED);
  __asm__ volatile("dsb ishst\ntlbi vae1is, %0\ndsb ish\nisb\n" ::"r"(vae) : "memory");
  __atomic_store_n(pte_ptr, new_pte, __ATOMIC_RELAXED);
  __asm__ volatile("dsb ishst" ::: "memory");
}
void a64_tlbi_asid(uint32_t slot) {
  if (slot >= ST_ND)
    return;
  uint64_t asid = ((uint64_t)(slot + 1U) & 0xffULL) << 48;
  __asm__ volatile("dsb ishst\ntlbi aside1is, %0\ndsb ish\nisb\n" ::"r"(asid) : "memory");
}
#endif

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

int a64_mmu_init_dom_tables(uint32_t slot, uint64_t *out_l0_pa, uint64_t **out_l3_pt) {
  if (slot >= ST_ND)
    return -1;
  uint64_t pa = (out_l0_pa && out_l3_pt) ? a64_kva_to_pa(g_dom_pt[slot]) : 0ULL;
  (void)aos_a64_mmu_init_tables((uint8_t *)g_dom_pt, sizeof(g_dom_pt), (int64_t)slot, (int64_t)pa,
                                (out_l0_pa && out_l3_pt) ? 1LL : 0LL);
  if (out_l0_pa && out_l3_pt)
    *out_l0_pa = pa, *out_l3_pt = g_dom_pt[slot][3];
  return 0;
}
