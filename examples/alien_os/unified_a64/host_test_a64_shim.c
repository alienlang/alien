/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin C-ABI host callback &
 * kernel-pointer boundary shim for host_test_a64_kernel.aln (zero test logic or assertions). */
#include "unified_a64.h"
#include "capstone_a64_sigblk.h"

#include <string.h>

enum {
  MC_FLR_WR = 0, MC_FLR_FL, MC_FLR_WBF, MC_REL_RD, MC_FLR_RD,
  MC_FLR_TO, MC_FLR_FFAIL, MC_REL_TO, MC_SWAP, MC_PSCI_OFF, MC_WFE_HALT,
  MC_HK_SLOT, MC_HK_ADV, MC_HK_CUT1, MC_BR_SLOT, MC_BR_VA, MC_BR_PA, MC_BR_INF,
  MC_COUNT
};

static const uint8_t *g_blk_rep_sec = NULL;
static uint32_t g_blk_rep_err = 0U;
static uint16_t g_blk_last_op = 0x0400U;
static uint64_t g_blk_last_va = 0ULL;
static uint8_t *g_rel_disk = NULL;
static size_t g_rel_disk_sz = 0U;
static uint8_t g_floor_disk[16 * 512];
static uint8_t g_mmio[4][A64_VIRTIO_STRIDE];
static a64_boot_info_t g_boot_info;
static int64_t g_mc[MC_COUNT] = {[MC_HK_SLOT] = ST_ND, [MC_BR_SLOT] = ST_ND};
static a64_host_hook_fn_t g_floor_flush_hook = NULL;

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4;
  (void)a5;
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  if (out_x2 != NULL) {
    *out_x2 = 0ULL;
  }
  if (nr == SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = (uint16_t)(a1 & 0xffffU);
    g_blk_last_op = op;
    g_blk_last_va = 0ULL;
    if (op == 0x0400U && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) {
        return AOS_EINVAL;
      }
      g_blk_last_va = a2;
      if (g_blk_rep_sec != NULL && g_blk_rep_err == 0U) {
        memcpy((uint8_t *)(uintptr_t)a2, g_blk_rep_sec, 4096U);
      }
    }
    return 0LL;
  }
  if (nr == SYS_IPC_WAIT) {
    if (out_x1 != NULL) {
      *out_x1 = A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL);
    }
    if (out_x2 != NULL) {
      *out_x2 = g_blk_last_va;
    }
    uint64_t oc = (g_blk_rep_err == 0U) ? A64_OUTCOME_COMMITTED : A64_OUTCOME_CLEAN_NONE;
    return (int64_t)((1ULL << 62) | (uint64_t)g_blk_last_op |
                     ((uint64_t)g_blk_rep_err << 16) | ((oc & 0xfULL) << 32));
  }
  return 0LL;
}

int64_t hal_a64_gic_cpu_init(void) { return 0LL; }
int64_t hal_a64_gic_send_sgi0(int64_t m) { (void)m; return 0LL; }
int64_t hal_a64_gic_ack(void) { return 1023LL; }
int64_t hal_a64_gic_eoi(int64_t id) { (void)id; return 0LL; }
int64_t hal_a64_gic_mpidr_aff(void) { return 0LL; }
void a64_enter_el0(uint64_t e, uint64_t sp) { (void)e; (void)sp; }
void a64_idle_el1_trampoline(void) {}
void a64_el1_psci_system_off(void) { g_mc[MC_PSCI_OFF]++; }
void a64_el1_wfe_halt(void) { g_mc[MC_WFE_HALT]++; }

static void hook_blk_toctou_race(void) {
  uint32_t s = (uint32_t)g_mc[MC_BR_SLOT];
  if (s >= ST_ND) {
    return;
  }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  g_mc[MC_BR_INF] = g_doms[s].move_inflight_cnt;
  (void)a64_mmu_tombstone_page(g_doms[s].l3_pt, (uint64_t)g_mc[MC_BR_VA], g_doms[s].asid);
  if (g_mc[MC_BR_PA] != 0) {
    memset((void *)(uintptr_t)A64_PA_TO_KVA((uint64_t)g_mc[MC_BR_PA]), 0x77, A64_PG_SZ);
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
}

static void hook_cut1_during_advancing(void) {
  if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) == HEALTH_ADVANCING) {
    g_mc[MC_HK_ADV] = 1;
  }
  a64_spin_lock(&g_sched_lock);
  uint32_t s = (uint32_t)g_mc[MC_HK_SLOT];
  if (s < ST_ND) {
    g_mc[MC_HK_CUT1] = (uint32_t)cut1_end_locked(s, g_doms[s].dom_gen);
  }
  a64_spin_unlock(&g_sched_lock);
}

static int mock_blk_xfer(uint32_t slot_idx, uint32_t op, uint64_t sector, uint8_t *buf, uint32_t len) {
  uint32_t eff = slot_idx;
  if (g_mc[MC_SWAP]) {
    if (slot_idx == A64_VSLOT_RELEASE) {
      eff = A64_VSLOT_FLOOR;
    } else if (slot_idx == A64_VSLOT_FLOOR) {
      eff = A64_VSLOT_RELEASE;
    }
  }
  if (eff == A64_VSLOT_FLOOR) {
    if (g_mc[MC_FLR_TO]) {
      return -3;
    }
    if (op == 4U) {
      if (g_mc[MC_FLR_FFAIL] != 0) {
        return (int)g_mc[MC_FLR_FFAIL];
      }
      if (g_mc[MC_FLR_WR] > g_mc[MC_FLR_FL]) {
        g_mc[MC_FLR_WBF]++;
      }
      g_mc[MC_FLR_FL]++;
      if (g_floor_flush_hook != NULL) {
        g_floor_flush_hook();
      }
      return 0;
    }
    uint64_t off = sector * 512ULL;
    if (off + len > sizeof(g_floor_disk)) {
      return -1;
    }
    if (op == 0U) {
      memcpy(buf, g_floor_disk + off, len);
      g_mc[MC_FLR_RD]++;
      return 0;
    }
    if (op == 1U) {
      memcpy(g_floor_disk + off, buf, len);
      g_mc[MC_FLR_WR]++;
      return 0;
    }
    return -1;
  }
  if (eff == A64_VSLOT_RELEASE) {
    if (g_mc[MC_REL_TO]) {
      return -3;
    }
    if (op == 4U) {
      return 0;
    }
    uint64_t off = sector * 512ULL;
    if (g_rel_disk == NULL || off + len > g_rel_disk_sz || op != 0U) {
      return -1;
    }
    memcpy(buf, g_rel_disk + off, len);
    g_mc[MC_REL_RD]++;
    return 0;
  }
  return -1;
}

void ht_install_virtio_mock(uint32_t nslots) { a64_host_virtio_install_mock(mock_blk_xfer, (const uint8_t *)g_mmio, nslots); }
void ht_install_boot_info(void) { a64_host_set_boot_info(&g_boot_info); }
void ht_set_rel_disk(uint8_t *ptr, uint64_t sz) { g_rel_disk = ptr; g_rel_disk_sz = (size_t)sz; }
void ht_set_blk_reply(const uint8_t *sec, uint32_t err) { g_blk_rep_sec = sec; g_blk_rep_err = err; }

void ht_set_mock_ctrl(uint32_t which, int64_t val) {
  if (which < MC_COUNT) {
    g_mc[which] = val;
    return;
  }
  if (which == 18U) {
    a64_host_set_floor_pre_write_hook(val ? hook_cut1_during_advancing : NULL);
  } else if (which == 19U) {
    g_floor_flush_hook = val ? hook_cut1_during_advancing : NULL;
  } else if (which == 20U) {
    a64_host_virtio_set_sys_blk_hook(val ? hook_blk_toctou_race : NULL);
  }
}

uint64_t ht_addr(uint32_t which) {
  const void *const tbl[19] = {
    g_doms, g_host_tlbi_asid_cnt, g_mc, g_floor_disk, g_mmio, &g_boot_info,
    a64_pq_scratch, CAP_A64_AOST1_ML_PK, CAP_A64_AOST1_PLAT_KEY_ID,
    &g_el1_fatal_fault, &g_kernel_snapshot_valid, &g_next_dom_gen,
    &g_health_state, &g_health_dirty, &g_stage1_dma_quarantined,
    &g_host_ipc_wait_blocked_cnt, &g_frame_lock, &g_sched_lock, &g_permit_lock
  };
  return (which < 19U) ? (uint64_t)(uintptr_t)tbl[which] : 0ULL;
}

int64_t ht_call_svc_gen_ex(uint32_t caller_slot, uint64_t loaded_gen, uint64_t nr,
                           uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3, uint64_t *out_x12) {
  g_percpu[0].loaded_slot = caller_slot;
  g_percpu[0].loaded_gen = loaded_gen;
  a64_trap_frame_t tf = {.x = {[0] = a0, [1] = a1, [2] = a2, [3] = a3, [8] = nr}};
  a64_handle_el0_sync(&tf, (0x15ULL << 26));
  if (out_x12 != NULL) {
    out_x12[0] = tf.x[1];
    out_x12[1] = tf.x[2];
  }
  return (int64_t)tf.x[0];
}

int ht_cut1_end(uint32_t slot, uint64_t gen) {
  if (slot >= ST_ND) {
    return -1;
  }
  a64_spin_lock(&g_sched_lock);
  int rc = cut1_end_locked(slot, gen);
  a64_spin_unlock(&g_sched_lock);
  return rc;
}

int ht_el0_fault_redirect(uint32_t slot, uint64_t gen, uint64_t *out_spsr) {
  if (slot >= ST_ND) {
    return 0;
  }
  g_percpu[0].loaded_slot = slot;
  g_percpu[0].loaded_gen = gen;
  g_doms[slot].d_state = DS_RUNNING;
  g_doms[slot].loaded_cpu_mask = 1ULL;
  a64_trap_frame_t ftf = {0};
  a64_handle_el0_sync(&ftf, (0x24ULL << 26));
  if (out_spsr != NULL) {
    *out_spsr = ftf.spsr_el1;
  }
  return (ftf.elr_el1 == (uint64_t)(uintptr_t)a64_idle_el1_trampoline) ? 1 : 0;
}

void ht_fatal_fault_reentrant(uint64_t e0, uint64_t f0, uint64_t r0, uint64_t e2, uint64_t f2, uint64_t r2) {
  g_mc[MC_PSCI_OFF] = 0;
  g_mc[MC_WFE_HALT] = 0;
  g_host_cpu_id = 0U;
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  a64_el1_fatal_fault(e0, f0, r0);
  g_host_cpu_id = 2U;
  a64_el1_fatal_fault(e2, f2, r2);
  g_host_cpu_id = 0U;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  a64_spin_unlock(&g_frame_lock);
}

int ht_get_snapshot(uint32_t dom_id, uint64_t *out_pair) {
  const uint8_t *elf = NULL;
  uint64_t len = 0ULL;
  int rc = a64_host_get_snapshot(dom_id, &elf, &len);
  if (out_pair != NULL) {
    out_pair[0] = (uint64_t)(uintptr_t)elf;
    out_pair[1] = len;
  }
  return rc;
}

_Static_assert(A64_BOOT_INFO_GPA == 0x43fff000ULL && A64_RAM_PA_BASE == 0x40000000ULL &&
                 A64_DMA_PA_BASE == 0x44000000ULL && sizeof(a64_pq_scratch) == 65536U &&
                 sizeof(a64_dom_t) == 1304U && sizeof(a64_boot_info_t) == 56U &&
                 offsetof(a64_boot_info_t, magic) == 0U && offsetof(a64_boot_info_t, version) == 8U &&
                 offsetof(a64_boot_info_t, flags) == 16U && offsetof(a64_boot_info_t, kernel_sha256) == 24U &&
                 sizeof(a64_floor_state_t) == 24U && sizeof(a64_el1_fault_info_t) == 32U &&
                 offsetof(a64_dom_t, entry_va) == 72U && offsetof(a64_dom_t, stack_va) == 80U &&
                 offsetof(a64_dom_t, l3_pt) == 88U && offsetof(a64_dom_t, move_slot_state) == 96U &&
                 offsetof(a64_dom_t, move_slot_pa) == 192U && offsetof(a64_dom_t, move_slot_va) == 256U &&
                 offsetof(a64_dom_t, ipc_rep_valid) == 520U &&
                 offsetof(a64_el1_fault_info_t, occurred) == 0U && offsetof(a64_el1_fault_info_t, cpu_id) == 4U &&
                 offsetof(a64_el1_fault_info_t, esr) == 8U && offsetof(a64_el1_fault_info_t, far) == 16U &&
                 offsetof(a64_el1_fault_info_t, elr) == 24U &&
                 A64_VIRTIO_STRIDE == 512U && ST_ND == 16U && DS_RUNNABLE == 1U && DS_RUNNING == 2U,
               "Host shim ABI constants and struct layouts must match host_test_a64_abi.aln");
