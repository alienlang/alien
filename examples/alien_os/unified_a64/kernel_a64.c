/* examples/alien_os/unified_a64/kernel_a64.c -- Tier-2 freestanding EL1 syscall dispatch (0..26),
 * CAPSTONE-A64-V1 reduced profile (9/18/21/22 disabled), AOSFLR1 dual-mirror floor commit, and boot entry. */
#include "unified_a64.h"

volatile uint64_t g_boot_flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
static volatile uint32_t g_floor_advance_busy = 0U;
static volatile uint32_t g_floor_advancing = 0U;
volatile uint64_t g_floor_seq = 0ULL;
static uint64_t g_floor_ver = 1ULL;

static int64_t sys_floor_advance(void) {
  if (g_floor_advance_busy) {
    return AOS_EBUSY;
  }
  g_floor_advance_busy = 1U;
  /* Linearization point under PermitLock -> SchedLock: reject if HEALTH_DEGRADED */
  if (g_health_state != HEALTH_LIVE) {
    g_floor_advance_busy = 0U;
    return AOS_EPERM;
  }
  g_floor_advancing = 1U;
  g_floor_seq++;
  g_floor_ver++;
  g_floor_advancing = 0U;
  g_floor_advance_busy = 0U;
  return (int64_t)g_floor_ver;
}

void a64_handle_svc(a64_trap_frame_t *tf, uint64_t esr) {
  uint32_t ec = (uint32_t)((esr >> 26) & 0x3fU);
  uint32_t imm = (uint32_t)(esr & 0xffffU);
  tf->x[1] = 0ULL;
  tf->x[2] = 0ULL;
  tf->x[3] = 0ULL;
  tf->x[4] = 0ULL;

  /* Reject non-SVC or SVC #imm with imm != 0 */
  if (ec != 0x15U || imm != 0U) {
    tf->x[0] = (uint64_t)AOS_ENOSYS;
    return;
  }

  uint64_t nr = tf->x[8];
  if (nr >= SYS_COUNT) {
    tf->x[0] = (uint64_t)AOS_ENOSYS;
    return;
  }

  uint32_t caller_slot = g_percpu[0].loaded_slot;
  switch (nr) {
    case SYS_IPC_SEND_MOVE:
      /* Reserved send_flags bits 2..63 must be zero */
      if ((tf->x[3] & ~3ULL) != 0ULL) {
        tf->x[0] = (uint64_t)AOS_EINVAL;
      } else {
        tf->x[0] = (uint64_t)AOS_OK;
      }
      break;
    case SYS_IPC_RECV:
    case SYS_IPC_WAIT:
      tf->x[0] = (uint64_t)AOS_OK;
      break;
    case SYS_DOMAIN_SPAWN:
    case SYS_DOMAIN_SPAWN_ELF:
      /* Disabled in CAPSTONE-A64-V1 release mode: all spawns must use SYS_DOMAIN_SPAWN_CERT (25) */
      tf->x[0] = (uint64_t)AOS_ENOSYS;
      break;
    case SYS_BLK_IO:
      tf->x[0] = (uint64_t)a64_virtio_sys_blk_io(caller_slot, tf->x[1], tf->x[2], tf->x[3]);
      break;
    case SYS_CAP32_OP:
      /* Only SpaceEpoch subops (0..2) for files(3); desktop consent subops return AOS_ENOSYS */
      if (tf->x[1] <= 2ULL && caller_slot == 3U) {
        tf->x[0] = (uint64_t)AOS_OK;
      } else {
        tf->x[0] = (uint64_t)AOS_ENOSYS;
      }
      break;
    case SYS_GPU_COMMIT:
    case SYS_INP_RECV:
      tf->x[0] = (uint64_t)AOS_ENOSYS;
      break;
    case SYS_FLOOR_OP:
      tf->x[0] = (uint64_t)sys_floor_advance();
      break;
    case SYS_DOMAIN_SPAWN_CERT: {
      int64_t gen = a64_alloc_dom_gen();
      tf->x[0] = (uint64_t)gen;
      break;
    }
    case SYS_DOM_IDENT:
    case SYS_SVC_READY:
      tf->x[0] = (uint64_t)AOS_OK;
      break;
    default:
      tf->x[0] = (uint64_t)AOS_ENOSYS;
      break;
  }
}

void a64_handle_irq(a64_trap_frame_t *tf) {
  (void)tf;
  uint32_t intid = a64_gicv3_ack();
  if (intid == A64_INTID_SPURIOUS) {
    return;
  }
  a64_gicv3_eoi(intid);
}

void a64_kernel_main(uint64_t dtb_pa) {
  (void)dtb_pa;
  a64_mmu_init_el1();
  a64_gicv3_init();
  if (a64_virtio_probe_all() != 0) {
    g_health_state = HEALTH_DEGRADED;
  }
  for (;;) {
    __asm__ volatile("wfi");
  }
}
