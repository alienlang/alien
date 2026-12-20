/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin C-ABI host callback &
 * kernel-struct boundary shim for host_test_a64_kernel.aln (zero test logic or assertions). */
#include "unified_a64.h"
#include "capstone_a64_mlpk.h"
#include "capstone_a64_sigblk.h"

#include <string.h>

static const uint8_t *g_host_blk_reply_sec = NULL;
static uint32_t g_host_blk_reply_err = 0U;
static uint16_t g_host_blk_last_op = 0x0400U;
static uint64_t g_host_blk_last_va = 0ULL;

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4; (void)a5;
  if (out_x1 != NULL) { *out_x1 = 0ULL; }
  if (out_x2 != NULL) { *out_x2 = 0ULL; }
  if (nr == SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK) {
    uint16_t op = (uint16_t)(a1 & 0xffffU);
    g_host_blk_last_op = op;
    g_host_blk_last_va = 0ULL;
    if (op == 0x0400U && a2 != 0ULL) {
      if ((a3 & A64_IPC_F_MOVE_PAGE) == 0ULL) { return AOS_EINVAL; }
      g_host_blk_last_va = a2;
      if (g_host_blk_reply_sec != NULL && g_host_blk_reply_err == 0U) {
        memcpy((uint8_t *)(uintptr_t)a2, g_host_blk_reply_sec, 4096U);
      }
    }
    return 0LL;
  }
  if (nr == SYS_IPC_WAIT) {
    if (out_x1 != NULL) { *out_x1 = A64_IPC_SRC_PACK(A64_DOM_BLK, 1ULL); }
    if (out_x2 != NULL) { *out_x2 = g_host_blk_last_va; }
    uint64_t oc = (g_host_blk_reply_err == 0U) ? A64_OUTCOME_COMMITTED : A64_OUTCOME_CLEAN_NONE;
    return (int64_t)((1ULL << 62) | (uint64_t)g_host_blk_last_op |
                     ((uint64_t)g_host_blk_reply_err << 16) | ((oc & 0xfULL) << 32));
  }
  return 0LL;
}

int64_t hal_a64_gic_cpu_init(void) { return 0LL; }
int64_t hal_a64_gic_send_sgi0(int64_t target_mask) { (void)target_mask; return 0LL; }
int64_t hal_a64_gic_ack(void) { return 1023LL; }
int64_t hal_a64_gic_eoi(int64_t intid) { (void)intid; return 0LL; }
int64_t hal_a64_gic_mpidr_aff(void) { return 0LL; }
void a64_enter_el0(uint64_t entry_va, uint64_t sp_el0) { (void)entry_va; (void)sp_el0; }

static uint32_t g_host_psci_off_cnt = 0U;
static uint32_t g_host_wfe_halt_cnt = 0U;
void a64_idle_el1_trampoline(void) {}
void a64_el1_psci_system_off(void) { g_host_psci_off_cnt++; }
void a64_el1_wfe_halt(void) { g_host_wfe_halt_cnt++; }

static uint8_t *g_rel_disk = NULL;
static size_t   g_rel_disk_sz = 0U;
static uint8_t  g_floor_disk[16 * 512];
static uint32_t g_floor_write_cnt = 0U;
static uint32_t g_floor_flush_cnt = 0U;
static uint32_t g_floor_write_before_flush = 0U;
static uint32_t g_rel_read_cnt = 0U;
static uint32_t g_floor_read_cnt = 0U;
static int      g_floor_inject_timeout = 0;
static int      g_floor_inject_flush_fail = 0;
static int      g_rel_inject_timeout = 0;
static int      g_swap_disks = 0;
static a64_host_hook_fn_t g_host_floor_flush_hook = NULL;

static uint32_t g_hook_target_slot = ST_ND;
static uint32_t g_hook_saw_advancing = 0U;
static uint32_t g_hook_cut1_rc = 0U;
static uint32_t g_blk_race_slot = ST_ND;
static uint64_t g_blk_race_va = 0ULL;
static uint64_t g_blk_race_pa = 0ULL;
static uint32_t g_blk_race_saw_inflight = 0U;

static void hook_blk_toctou_race(void) {
  if (g_blk_race_slot >= ST_ND) { return; }
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_sched_lock);
  g_blk_race_saw_inflight = g_doms[g_blk_race_slot].move_inflight_cnt;
  (void)a64_mmu_tombstone_page(g_doms[g_blk_race_slot].l3_pt, g_blk_race_va, g_doms[g_blk_race_slot].asid);
  if (g_blk_race_pa != 0ULL) {
    memset((void *)(uintptr_t)A64_PA_TO_KVA(g_blk_race_pa), 0x77, A64_PG_SZ);
  }
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_frame_lock);
}

static void hook_cut1_during_advancing(void) {
  if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) == HEALTH_ADVANCING) {
    g_hook_saw_advancing = 1U;
  }
  a64_spin_lock(&g_sched_lock);
  if (g_hook_target_slot < ST_ND) {
    g_hook_cut1_rc = (uint32_t)cut1_end_locked(g_hook_target_slot, g_doms[g_hook_target_slot].dom_gen);
  }
  a64_spin_unlock(&g_sched_lock);
}

static int mock_blk_xfer(uint32_t slot_idx, uint32_t op, uint64_t sector,
                         uint8_t *buf, uint32_t len) {
  uint32_t eff_slot = slot_idx;
  if (g_swap_disks) {
    if (slot_idx == A64_VSLOT_RELEASE) { eff_slot = A64_VSLOT_FLOOR; }
    else if (slot_idx == A64_VSLOT_FLOOR) { eff_slot = A64_VSLOT_RELEASE; }
  }
  if (eff_slot == A64_VSLOT_FLOOR) {
    if (g_floor_inject_timeout) { return -3; }
    if (op == 4U) {
      if (g_floor_inject_flush_fail != 0) { return g_floor_inject_flush_fail; }
      if (g_floor_write_cnt > g_floor_flush_cnt) { g_floor_write_before_flush++; }
      g_floor_flush_cnt++;
      if (g_host_floor_flush_hook != NULL) { g_host_floor_flush_hook(); }
      return 0;
    }
    uint64_t off = sector * 512ULL;
    if (off + len > sizeof(g_floor_disk)) { return -1; }
    if (op == 0U) { memcpy(buf, g_floor_disk + off, len); g_floor_read_cnt++; }
    else if (op == 1U) { memcpy(g_floor_disk + off, buf, len); g_floor_write_cnt++; }
    else { return -1; }
    return 0;
  }
  if (eff_slot == A64_VSLOT_RELEASE) {
    if (g_rel_inject_timeout) { return -3; }
    if (op == 4U) { return 0; }
    uint64_t off = sector * 512ULL;
    if (g_rel_disk == NULL || off + len > g_rel_disk_sz) { return -1; }
    if (op == 0U) { memcpy(buf, g_rel_disk + off, len); g_rel_read_cnt++; return 0; }
    return -1;
  }
  return -1;
}

static void wr32_le(uint8_t *p, uint32_t off, uint32_t v) {
  p[off] = (uint8_t)(v & 0xffU); p[off + 1U] = (uint8_t)((v >> 8) & 0xffU);
  p[off + 2U] = (uint8_t)((v >> 16) & 0xffU); p[off + 3U] = (uint8_t)((v >> 24) & 0xffU);
}

void ht_setup_topology(uint32_t shifted) {
  static uint8_t mmio[4][A64_VIRTIO_STRIDE];
  memset(mmio, 0, sizeof(mmio));
  if (!shifted) {
    wr32_le(mmio[0], 0U, 0x74726976U); wr32_le(mmio[0], 4U, 2U); wr32_le(mmio[0], 8U, 2U);
    wr32_le(mmio[1], 0U, 0x74726976U); wr32_le(mmio[1], 4U, 2U); wr32_le(mmio[1], 8U, 1U);
    wr32_le(mmio[2], 0U, 0x74726976U); wr32_le(mmio[2], 4U, 2U); wr32_le(mmio[2], 8U, 2U);
    a64_host_virtio_install_mock(mock_blk_xfer, (const uint8_t *)mmio, 3U);
  } else {
    wr32_le(mmio[1], 0U, 0x74726976U); wr32_le(mmio[1], 4U, 2U); wr32_le(mmio[1], 8U, 1U);
    wr32_le(mmio[2], 0U, 0x74726976U); wr32_le(mmio[2], 4U, 2U); wr32_le(mmio[2], 8U, 2U);
    wr32_le(mmio[3], 0U, 0x74726976U); wr32_le(mmio[3], 4U, 2U); wr32_le(mmio[3], 8U, 2U);
    a64_host_virtio_install_mock(mock_blk_xfer, (const uint8_t *)mmio, 4U);
  }
}

void ht_set_rel_disk(uint8_t *ptr, uint64_t sz) { g_rel_disk = ptr; g_rel_disk_sz = (size_t)sz; }
uint64_t ht_floor_disk_ptr(void) { return (uint64_t)(uintptr_t)g_floor_disk; }
void ht_set_boot_info(const uint8_t *ksha) {
  static a64_boot_info_t bi;
  memset(&bi, 0, sizeof(bi));
  memcpy(bi.magic, "AOSBI1\0\0", 8U);
  bi.version = 1U;
  bi.flags = G_A64_BOOT_INFO_FLAG_CAPSTONE;
  memcpy(bi.kernel_sha256, ksha, 32U);
  a64_host_set_boot_info(&bi);
}
void ht_set_blk_reply(const uint8_t *sec, uint32_t err) {
  g_host_blk_reply_sec = sec; g_host_blk_reply_err = err;
}
void ht_set_mock_ctrl(uint32_t which, int64_t val) {
  switch (which) {
  case 0: g_floor_write_cnt = (uint32_t)val; break;
  case 1: g_floor_flush_cnt = (uint32_t)val; break;
  case 2: g_floor_write_before_flush = (uint32_t)val; break;
  case 3: g_rel_read_cnt = (uint32_t)val; break;
  case 4: g_floor_read_cnt = (uint32_t)val; break;
  case 5: g_floor_inject_timeout = (int)val; break;
  case 6: g_floor_inject_flush_fail = (int)val; break;
  case 7: g_rel_inject_timeout = (int)val; break;
  case 8: g_swap_disks = (int)val; break;
  case 9: g_host_psci_off_cnt = (uint32_t)val; break;
  case 10: g_host_wfe_halt_cnt = (uint32_t)val; break;
  case 11: g_hook_target_slot = (uint32_t)val; break;
  case 12: g_hook_saw_advancing = (uint32_t)val; break;
  case 13: g_hook_cut1_rc = (uint32_t)val; break;
  case 14: g_blk_race_slot = (uint32_t)val; break;
  case 15: g_blk_race_va = (uint64_t)val; break;
  case 16: g_blk_race_pa = (uint64_t)val; break;
  case 17: g_blk_race_saw_inflight = (uint32_t)val; break;
  case 18: a64_host_set_floor_pre_write_hook(val ? hook_cut1_during_advancing : NULL); break;
  case 19: g_host_floor_flush_hook = val ? hook_cut1_during_advancing : NULL; break;
  case 20: a64_host_virtio_set_sys_blk_hook(val ? hook_blk_toctou_race : NULL); break;
  default: break;
  }
}

int64_t ht_call_svc_gen_ex(uint32_t caller_slot, uint64_t loaded_gen, uint64_t nr,
                           uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3,
                           uint64_t *out_x12) {
  g_percpu[0].loaded_slot = caller_slot;
  g_percpu[0].loaded_gen = loaded_gen;
  a64_trap_frame_t tf;
  memset(&tf, 0, sizeof(tf));
  tf.x[8] = nr; tf.x[0] = a0; tf.x[1] = a1; tf.x[2] = a2; tf.x[3] = a3;
  a64_handle_el0_sync(&tf, (0x15ULL << 26));
  if (out_x12 != NULL) { out_x12[0] = tf.x[1]; out_x12[1] = tf.x[2]; }
  return (int64_t)tf.x[0];
}

int64_t ht_call_svc_ex(uint32_t caller_slot, uint64_t nr, uint64_t a0, uint64_t a1,
                       uint64_t a2, uint64_t a3, uint64_t *out_x12) {
  uint64_t lgen = (caller_slot < ST_ND) ? g_doms[caller_slot].dom_gen : 0ULL;
  if (caller_slot < ST_ND && g_doms[caller_slot].d_state == DS_RUNNABLE) {
    g_doms[caller_slot].d_state = DS_RUNNING;
    g_doms[caller_slot].loaded_cpu_mask |= 1ULL;
  }
  return ht_call_svc_gen_ex(caller_slot, lgen, nr, a0, a1, a2, a3, out_x12);
}

int ht_floor_read_dual(uint64_t *out4) {
  a64_floor_state_t flr;
  memset(&flr, 0, sizeof(flr));
  int rc = a64_floor_read_dual(&flr);
  if (out4 != NULL) {
    out4[0] = flr.valid; out4[1] = flr.active_mirror;
    out4[2] = flr.seq;   out4[3] = flr.floor_ver;
  }
  return rc;
}

uint64_t ht_dom_get(uint32_t slot, uint32_t field, uint32_t idx) {
  if (slot >= ST_ND) { return 0ULL; }
  switch (field) {
  case 0: return g_doms[slot].used;
  case 1: return g_doms[slot].d_state;
  case 2: return g_doms[slot].dom_id;
  case 3: return g_doms[slot].dom_gen;
  case 4: return g_doms[slot].snap_idx;
  case 5: return g_doms[slot].entry_va;
  case 6: return g_doms[slot].stack_va;
  case 7: return g_doms[slot].move_inflight_cnt;
  case 8: return (idx < 8U) ? g_doms[slot].move_slot_state[idx] : 0ULL;
  case 9: return (idx < 8U) ? g_doms[slot].move_slot_pa[idx] : 0ULL;
  case 10: return (idx < 8U) ? g_doms[slot].move_slot_va[idx] : 0ULL;
  case 11: return (idx < ST_ND) ? g_doms[slot].ipc_rep_valid[idx] : 0ULL;
  case 12: return (idx < 512U && g_doms[slot].l3_pt != NULL)
                    ? (g_doms[slot].l3_pt[idx] & 0x0000fffffffff000ULL) : 0ULL;
  case 13: return g_host_tlbi_asid_cnt[slot];
  default: return 0ULL;
  }
}

void ht_dom_set(uint32_t slot, uint32_t field, uint64_t val) {
  if (slot >= ST_ND) { return; }
  switch (field) {
  case 0: g_doms[slot].used = (uint32_t)val; break;
  case 1: g_doms[slot].d_state = (uint32_t)val; break;
  case 2: g_doms[slot].dom_id = (uint32_t)val; break;
  case 3: g_doms[slot].dom_gen = val; break;
  case 4: g_doms[slot].loaded_cpu_mask = val; break;
  case 5: g_doms[slot].ipc_closed = (uint32_t)val; break;
  case 6: memset(&g_doms[slot], 0, sizeof(g_doms[slot])); break;
  default: break;
  }
}

uint64_t ht_global_get(uint32_t which) {
  switch (which) {
  case 0: return g_kernel_snapshot_valid;
  case 1: return g_next_dom_gen;
  case 2: return g_health_state;
  case 3: return g_health_dirty;
  case 4: return g_stage1_dma_quarantined;
  case 5: return g_host_ipc_wait_blocked_cnt;
  case 6: return g_frame_lock.locked;
  case 7: return g_sched_lock.locked;
  case 8: return g_permit_lock.locked;
  case 9: return g_el1_fatal_fault.occurred;
  case 10: return g_el1_fatal_fault.cpu_id;
  case 11: return g_el1_fatal_fault.esr;
  case 12: return g_el1_fatal_fault.far;
  case 13: return g_el1_fatal_fault.elr;
  case 14: {
    uint32_t n = 0U;
    for (uint32_t s = 0U; s < ST_ND; s++) {
      if (g_doms[s].used != 0U || g_doms[s].d_state != DS_FREE) { n++; }
    }
    return n;
  }
  case 15: return a64_host_virtio_release_reset_count();
  case 16: return g_host_psci_off_cnt;
  case 17: return g_host_wfe_halt_cnt;
  case 18: return g_floor_write_cnt;
  case 19: return g_floor_flush_cnt;
  case 20: return g_floor_write_before_flush;
  case 21: return g_rel_read_cnt;
  case 22: return g_floor_read_cnt;
  case 23: return g_hook_saw_advancing;
  case 24: return g_hook_cut1_rc;
  case 25: return g_blk_race_saw_inflight;
  default: return 0ULL;
  }
}

int ht_cap_permit(uint32_t slot, uint64_t cap_h, uint32_t obj, uint32_t perm) {
  if (slot >= ST_ND) { return 0; }
  return a64_cap_permit(&g_doms[slot], cap_h, obj, perm);
}
int64_t ht_mmu_classify(uint32_t slot, uint64_t va) {
  if (slot >= ST_ND || g_doms[slot].l3_pt == NULL) { return -1; }
  return a64_mmu_classify_page(g_doms[slot].l3_pt, va);
}
int ht_cut1_end(uint32_t slot, uint64_t gen) {
  if (slot >= ST_ND) { return -1; }
  a64_spin_lock(&g_sched_lock);
  int rc = cut1_end_locked(slot, gen);
  a64_spin_unlock(&g_sched_lock);
  return rc;
}
int ht_el0_fault_redirect(uint32_t slot, uint64_t gen, uint64_t *out_spsr) {
  if (slot >= ST_ND) { return 0; }
  g_percpu[0].loaded_slot = slot;
  g_percpu[0].loaded_gen = gen;
  g_doms[slot].d_state = DS_RUNNING;
  g_doms[slot].loaded_cpu_mask = 1ULL;
  a64_trap_frame_t ftf;
  memset(&ftf, 0, sizeof(ftf));
  a64_handle_el0_sync(&ftf, (0x24ULL << 26));
  if (out_spsr != NULL) { *out_spsr = ftf.spsr_el1; }
  return (ftf.elr_el1 == (uint64_t)(uintptr_t)a64_idle_el1_trampoline) ? 1 : 0;
}
void ht_fatal_fault_reentrant(uint64_t esr0, uint64_t far0, uint64_t elr0,
                              uint64_t esr2, uint64_t far2, uint64_t elr2) {
  g_host_psci_off_cnt = 0U;
  g_host_wfe_halt_cnt = 0U;
  g_host_cpu_id = 0U;
  a64_spin_lock(&g_frame_lock);
  a64_spin_lock(&g_permit_lock);
  a64_spin_lock(&g_sched_lock);
  a64_el1_fatal_fault(esr0, far0, elr0);
  g_host_cpu_id = 2U;
  a64_el1_fatal_fault(esr2, far2, elr2);
  g_host_cpu_id = 0U;
  a64_spin_unlock(&g_sched_lock);
  a64_spin_unlock(&g_permit_lock);
  a64_spin_unlock(&g_frame_lock);
}
int ht_get_snapshot(uint32_t dom_id, uint64_t *out_pair) {
  const uint8_t *elf = NULL;
  uint64_t len = 0ULL;
  int rc = a64_host_get_snapshot(dom_id, &elf, &len);
  if (out_pair != NULL) { out_pair[0] = (uint64_t)(uintptr_t)elf; out_pair[1] = len; }
  return rc;
}
uint64_t ht_pq_scratch_ptr(void) { return (uint64_t)(uintptr_t)a64_pq_scratch; }
uint64_t ht_pq_scratch_sz(void) { return (uint64_t)sizeof(a64_pq_scratch); }
uint64_t ht_ml_pk_ptr(void) { return (uint64_t)(uintptr_t)CAP_A64_AOST1_ML_PK; }
uint64_t ht_plat_key_id_ptr(void) { return (uint64_t)(uintptr_t)CAP_A64_AOST1_PLAT_KEY_ID; }
uint64_t ht_sigblk_next_ordinal(const uint8_t *sb, uint32_t idx, uint64_t prev) {
  return a64_sigblk_next_ordinal(sb, idx, prev);
}
uint64_t ht_pa_to_kva(uint64_t pa) { return A64_PA_TO_KVA(pa); }
_Static_assert(A64_BOOT_INFO_GPA == 0x43fff000ULL && (A64_BOOT_INFO_GPA & (A64_PG_SZ - 1ULL)) == 0ULL &&
                 A64_BOOT_INFO_GPA >= A64_RAM_PA_BASE + 0x01000000ULL &&
                 A64_BOOT_INFO_GPA + A64_PG_SZ <= A64_DMA_PA_BASE,
               "C3: A64_BOOT_INFO_GPA must sit page-aligned between kernel RAM and DMA");
uint64_t ht_boot_info_gpa(void) { return A64_BOOT_INFO_GPA; }
uint64_t ht_ram_pa_base(void) { return A64_RAM_PA_BASE; }
uint64_t ht_dma_pa_base(void) { return A64_DMA_PA_BASE; }
