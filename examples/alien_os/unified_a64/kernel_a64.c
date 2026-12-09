/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 syscall dispatch (0..26),
 * CAPSTONE-A64-V1 reduced profile (9/18/21/22 disabled), AOSFLR1 dual-mirror floor commit, and boot entry. */
#include "unified_a64.h"

volatile uint64_t g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
volatile uint32_t g_kernel_snapshot_valid = 0U;
a64_spinlock_t g_sched_lock = {0U};
a64_spinlock_t g_permit_lock = {0U};
a64_spinlock_t g_frame_lock = {0U};
static volatile uint32_t g_floor_advance_busy = 0U;
static volatile uint32_t g_floor_advancing = 0U;
volatile uint64_t g_floor_seq = 0ULL;
static uint64_t g_floor_ver = 1ULL;

static int a64_dom_id_allowed(uint64_t dom_id) {
  return (dom_id == A64_DOM_INIT || dom_id == A64_DOM_FILES ||
          dom_id == A64_DOM_BLK  || dom_id == A64_DOM_NIC) ? 1 : 0;
}

static int64_t sys_floor_advance(void) {
  if (__atomic_exchange_n(&g_floor_advance_busy, 1U, __ATOMIC_ACQ_REL) != 0U) {
    return AOS_EBUSY;
  }
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  /* Linearization point under PermitLock -> SchedLock: reject if HEALTH_DEGRADED */
  if (g_health_state != HEALTH_LIVE) {
    a64_spin_unlock(&g_sched_lock);
    a64_spin_unlock(&g_permit_lock);
    __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
    return AOS_EPERM;
  }
  g_floor_advancing = 1U;
  g_floor_seq++;
  g_floor_ver++;
  uint64_t ver = g_floor_ver;
  g_floor_advancing = 0U;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  __atomic_store_n(&g_floor_advance_busy, 0U, __ATOMIC_RELEASE);
  return (int64_t)ver;
}

static const uint64_t g_idle_ttbr0_pg[512] __attribute__((aligned(4096))) = {0ULL};
_Static_assert(sizeof(g_idle_ttbr0_pg) == 4096U, "idle TTBR0 table must match 4 KiB granule");

static inline uint64_t a64_kva_to_pa(const void *p) {
  uint64_t va = (uint64_t)(uintptr_t)p;
  if (va >= A64_KERNEL_VA_BASE) {
    va -= (A64_KERNEL_VA_BASE - A64_RAM_PA_BASE);
  }
  return va & 0x0000fffffffff000ULL;
}

/* Activates a user domain TTBR0_EL1 (strictly ASID 1..ST_ND, A1=0; ASID 0 reserved for idle)
 * and clears TCR_EL1.EPD0 via RMW so the newly dispatched domain can walk TTBR0. */
void a64_ttbr0_activate(uint64_t pt_pa, uint16_t asid) {
  if (asid == 0U || asid > ST_ND) {
    return;
  }
  uint64_t ttbr0 = (((uint64_t)asid & 0xffULL) << 48) | (pt_pa & 0x0000fffffffff000ULL);
  uint64_t tcr = 0ULL;
  __asm__ volatile("msr ttbr0_el1, %1\n"
                   "mrs %0, tcr_el1\n"
                   "bic %0, %0, #(1 << 7)\n"
                   "msr tcr_el1, %0\n"
                   "isb\n" : "=&r"(tcr) : "r"(ttbr0) : "memory");
}

/* Scheduler dispatch helper: selects a DS_RUNNABLE domain under SchedLock, binds loaded_slot/gen,
 * and activates its TTBR0_EL1 (ASID = slot + 1) + clears TCR_EL1.EPD0. */
static int a64_try_dispatch_next(uint32_t cpu) {
  a64_spin_lock(&g_sched_lock);
  for (uint32_t s = 0U; s < ST_ND; s++) {
    if (g_doms[s].used && g_doms[s].d_state == DS_RUNNABLE && g_doms[s].ttbr0_pa != 0ULL) {
      g_doms[s].d_state = DS_RUNNING;
      g_percpu[cpu].loaded_slot = s;
      g_percpu[cpu].loaded_gen = g_doms[s].dom_gen;
      g_percpu[cpu].cur_dom_dying = 0U;
      uint64_t pt_pa = g_doms[s].ttbr0_pa;
      a64_spin_unlock(&g_sched_lock);
      a64_ttbr0_activate(pt_pa, (uint16_t)(s + 1U));
      return 1;
    }
  }
  a64_spin_unlock(&g_sched_lock);
  return 0;
}

static void a64_idle_el1(void) {
  /* EL1 idle/scheduler loop with IRQs unmasked so timer ticks / SGI kicks dispatch runnable domains. */
  __asm__ volatile("msr daifclr, #2" ::: "memory");
  uint32_t cpu = a64_cpu_id();
  for (;;) {
    if (!a64_try_dispatch_next(cpu)) {
      __asm__ volatile("wfi");
    }
  }
}

/* EL0 synchronous exception dispatcher: only EC==0x15 with imm16==0 enters a64_handle_svc;
 * all other EL0 sync faults (aborts, FP traps, non-zero SVC) terminate the faulting domain,
 * switch TTBR0_EL1 away, and eret to the IRQ-enabled EL1 idle scheduler loop (never hanging the CPU). */
void a64_handle_el0_sync(a64_trap_frame_t *tf, uint64_t esr) {
  uint32_t ec = (uint32_t)((esr >> 26) & 0x3fU);
  uint32_t imm = (uint32_t)(esr & 0xffffU);
  if (ec == 0x15U && imm == 0U) {
    a64_handle_svc(tf, esr);
    return;
  }
  uint32_t cpu = a64_cpu_id();
  uint32_t caller_slot = g_percpu[cpu].loaded_slot;
  uint64_t caller_gen = g_percpu[cpu].loaded_gen;
  a64_spin_lock(&g_sched_lock);
  (void)cut1_end_locked(caller_slot, caller_gen);
  g_percpu[cpu].cur_dom_dying = 1U;
  g_percpu[cpu].loaded_slot = ST_ND;
  g_percpu[cpu].loaded_gen = 0ULL;
  a64_spin_unlock(&g_sched_lock);
  /* Switch TTBR0_EL1 to the zeroed idle L0 table (ASID 0) and set TCR_EL1.EPD0=1 via RMW + ISB FIRST,
   * and ONLY THEN invalidate the retiring ASID so speculative walks can never repopulate stale entries. */
  uint64_t idle_pa = a64_kva_to_pa(g_idle_ttbr0_pg);
  uint64_t tcr = 0ULL;
  __asm__ volatile("msr ttbr0_el1, %1\n"
                   "mrs %0, tcr_el1\n"
                   "orr %0, %0, #(1 << 7)\n"
                   "msr tcr_el1, %0\n"
                   "isb\n" : "=&r"(tcr) : "r"(idle_pa) : "memory");
  if (caller_slot < ST_ND) {
    a64_tlbi_asid(caller_slot);
  }
  tf->elr_el1 = (uint64_t)(uintptr_t)a64_idle_el1;
  tf->spsr_el1 = 0x5ULL;
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  (void)esr;
  /* Capture ALL syscall arguments into locals BEFORE zeroing return registers. */
  uint64_t nr = tf->x[8];
  uint64_t a0 = tf->x[0];
  uint64_t a1 = tf->x[1];
  uint64_t a2 = tf->x[2];
  uint64_t a3 = tf->x[3];
  uint64_t a4 = tf->x[4];
  uint64_t a5 = tf->x[5];
  (void)a4;
  (void)a5;

  int64_t ret = AOS_ENOSYS;
  if (nr < SYS_COUNT) {
    uint32_t cpu = a64_cpu_id();
    uint32_t caller_slot = g_percpu[cpu].loaded_slot;
    switch (nr) {
      case SYS_IPC_SEND_MOVE:
        /* Reserved send_flags bits 2..63 must be zero */
        if ((a3 & ~3ULL) != 0ULL) {
          ret = AOS_EINVAL;
        } else {
          ret = AOS_OK;
        }
        break;
      case SYS_IPC_RECV:
      case SYS_IPC_WAIT:
        ret = AOS_OK;
        break;
      case SYS_DOMAIN_SPAWN:
      case SYS_DOMAIN_SPAWN_ELF:
        /* Disabled in CAPSTONE-A64-V1 release mode: all spawns must use SYS_DOMAIN_SPAWN_CERT (25) */
        ret = AOS_ENOSYS;
        break;
      case SYS_BLK_IO:
        ret = a64_virtio_sys_blk_io(caller_slot, a1, a2, a3);
        break;
      case SYS_CAP32_OP:
        /* Only SpaceEpoch subops (0..2) for files(3); desktop consent subops return AOS_ENOSYS */
        if (a1 <= 2ULL && caller_slot == A64_DOM_FILES) {
          ret = AOS_OK;
        } else {
          ret = AOS_ENOSYS;
        }
        break;
      case SYS_GPU_COMMIT:
      case SYS_INP_RECV:
        ret = AOS_ENOSYS;
        break;
      case SYS_FLOOR_OP:
        ret = sys_floor_advance();
        break;
      case SYS_DOMAIN_SPAWN_CERT:
        /* Fail-closed until Stage-1 verified snapshot loading binds g_kernel_snapshot_valid = 1. */
        if (!a64_dom_id_allowed(a0) || !__atomic_load_n(&g_kernel_snapshot_valid, __ATOMIC_ACQUIRE)) {
          ret = AOS_EPERM;
        } else {
          ret = a64_alloc_dom_gen();
        }
        break;
      case SYS_DOM_IDENT:
      case SYS_SVC_READY:
        ret = AOS_OK;
        break;
      default:
        ret = AOS_ENOSYS;
        break;
    }
  }

  /* Zero unused return registers X1..X4 after dispatch (X5..X18 zeroed in entry_a64.S). */
  tf->x[0] = (uint64_t)ret;
  tf->x[1] = 0ULL;
  tf->x[2] = 0ULL;
  tf->x[3] = 0ULL;
  tf->x[4] = 0ULL;
}

void a64_handle_irq(a64_trap_frame_t *tf) {
  (void)tf;
  uint32_t intid = a64_gicv3_ack();
  if (intid >= 1020U && intid <= 1023U) {
    return;
  }
  a64_gicv3_eoi(intid);
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  uint64_t mpidr = 0ULL;
  __asm__ volatile("mrs %0, mpidr_el1" : "=r"(mpidr));
  uint64_t cpu_id = mpidr & 0xffULL;
  if (cpu_id >= A64_MAX_CPUS) {
    for (;;) {
      __asm__ volatile("wfe");
    }
  }
  __asm__ volatile("msr tpidr_el1, %0\nisb\n" :: "r"(cpu_id) : "memory");
  a64_mmu_init_el1();
  if (a64_gicv3_init() != 0) {
    g_health_state = HEALTH_DEGRADED;
  }
  if (a64_virtio_probe_all() != 0) {
    g_health_state = HEALTH_DEGRADED;
  }
  a64_idle_el1();
}
