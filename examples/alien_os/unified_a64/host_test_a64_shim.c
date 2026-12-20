/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin C-ABI host callback &
 * kernel-pointer boundary shim for host_test_a64_kernel.aln (mock SVC/blk live in a64_mock_leaves.aln). */
#include "unified_a64.h"

#include <string.h>

extern int64_t aos_a64_mock_svc_hook(uint8_t *ctl, uint64_t clen, uint8_t *dst, uint64_t dlen,
                                     const uint8_t *bsec, uint64_t blen);
extern int64_t aos_a64_mock_blk_xfer(uint8_t *mc, uint64_t mlen, uint8_t *disk, uint64_t dlen,
                                     uint8_t *buf, uint64_t blen);

enum {
  MC_FLR_WR = 0, MC_FLR_FL, MC_FLR_WBF, MC_REL_RD, MC_FLR_RD,
  MC_FLR_TO, MC_FLR_FFAIL, MC_REL_TO, MC_SWAP, MC_PSCI_OFF, MC_WFE_HALT,
  MC_HK_SLOT, MC_HK_ADV, MC_HK_CUT1, MC_BR_SLOT, MC_BR_VA, MC_BR_PA, MC_BR_INF,
  MC_COUNT
};

typedef struct {
  uint32_t svc_calls;
  uint32_t blk_err;
  uint32_t ebusy_left;
  uint32_t bad_rep;
  uint64_t blk_sec;
  uint32_t last_op;
  uint32_t _pad;
  uint64_t last_va;
  uint64_t io[7];
} ht_svc_ctl_t;

static ht_svc_ctl_t g_sctl = { .last_op = 0x0400U };
static uint8_t g_floor_disk[16 * 512];
static uint8_t g_mmio[4][A64_VIRTIO_STRIDE];
static a64_boot_info_t g_boot_info;
/* g_mc[0..MC_COUNT-1] = counters/injectors, [MC_COUNT..+3] = xfer meta, [+4..+5] = rel_disk ptr/sz. */
static int64_t g_mc[MC_COUNT + 6] = {[MC_HK_SLOT] = ST_ND, [MC_BR_SLOT] = ST_ND};
static a64_host_hook_fn_t g_floor_flush_hook = NULL;

int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5,
                          uint64_t *out_x1, uint64_t *out_x2) {
  (void)a4;
  (void)a5;
  static uint8_t dummy[1] = {0U};
  g_sctl.io[0] = nr;
  g_sctl.io[1] = a0;
  g_sctl.io[2] = a1;
  g_sctl.io[3] = a2;
  g_sctl.io[4] = a3;
  uint8_t *dst = (nr == SYS_IPC_SEND_MOVE && a0 == (uint64_t)A64_DOM_BLK && a2 != 0ULL)
                   ? (uint8_t *)(uintptr_t)a2 : dummy;
  uint64_t dlen = (dst != dummy) ? A64_PG_SZ : 0ULL;
  const uint8_t *bsec = (g_sctl.blk_sec != 0ULL) ? (const uint8_t *)(uintptr_t)g_sctl.blk_sec : dummy;
  uint64_t blen = (g_sctl.blk_sec != 0ULL) ? A64_PG_SZ : 0ULL;
  int64_t rc = aos_a64_mock_svc_hook((uint8_t *)&g_sctl, sizeof(g_sctl), dst, dlen, bsec, blen);
  if (out_x1 != NULL) {
    *out_x1 = g_sctl.io[5];
  }
  if (out_x2 != NULL) {
    *out_x2 = g_sctl.io[6];
  }
  return rc;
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
  static uint8_t dummy[1] = {0U};
  uint32_t eff = slot_idx;
  if (g_mc[MC_SWAP] && (slot_idx == A64_VSLOT_RELEASE || slot_idx == A64_VSLOT_FLOOR)) {
    eff = (slot_idx == A64_VSLOT_RELEASE) ? A64_VSLOT_FLOOR : A64_VSLOT_RELEASE;
  }
  g_mc[MC_COUNT] = (int64_t)eff;
  g_mc[MC_COUNT + 1] = (int64_t)op;
  g_mc[MC_COUNT + 2] = (int64_t)sector;
  g_mc[MC_COUNT + 3] = (int64_t)len;
  uint8_t *rel_disk = (uint8_t *)(uintptr_t)g_mc[MC_COUNT + 4];
  uint64_t rel_sz = (uint64_t)g_mc[MC_COUNT + 5];
  uint8_t *disk = (eff == A64_VSLOT_FLOOR) ? g_floor_disk : (rel_disk != NULL ? rel_disk : dummy);
  uint64_t dlen = (eff == A64_VSLOT_FLOOR) ? sizeof(g_floor_disk) : (rel_disk != NULL ? rel_sz : 0ULL);
  int64_t rc = aos_a64_mock_blk_xfer((uint8_t *)g_mc, (uint64_t)(MC_COUNT + 4) * 8ULL, disk, dlen,
                                     buf != NULL ? buf : dummy, buf != NULL ? (uint64_t)len : 0ULL);
  if (rc == 1LL) {
    if (g_floor_flush_hook != NULL) {
      g_floor_flush_hook();
    }
    return 0;
  }
  return (int)rc;
}

void ht_install_virtio_cb(void) {
  a64_host_virtio_set_blk_cb(mock_blk_xfer);
}

void ht_set_hook(uint32_t which, int64_t val) {
  if (which == 18U) {
    a64_host_set_floor_pre_write_hook(val ? hook_cut1_during_advancing : NULL);
  } else if (which == 19U) {
    g_floor_flush_hook = val ? hook_cut1_during_advancing : NULL;
  } else if (which == 20U) {
    a64_host_virtio_set_sys_blk_hook(val ? hook_blk_toctou_race : NULL);
  }
}

extern uint8_t g_snaps[];
extern uint8_t g_dom_ram_pool[];
extern uint8_t g_kblk_rings[];

uint64_t ht_addr(uint32_t which) {
  const uint64_t tbl[40] = {
    (uint64_t)(uintptr_t)g_doms,
    (uint64_t)(uintptr_t)g_host_tlbi_asid_cnt,
    (uint64_t)(uintptr_t)g_mc,
    (uint64_t)(uintptr_t)g_floor_disk,
    (uint64_t)(uintptr_t)g_mmio,
    (uint64_t)(uintptr_t)&g_boot_info,
    (uint64_t)(uintptr_t)a64_pq_scratch,
    (uint64_t)(uintptr_t)CAP_A64_AOST1_ML_PK,
    (uint64_t)(uintptr_t)CAP_A64_AOST1_PLAT_KEY_ID,
    (uint64_t)(uintptr_t)&g_el1_fatal_fault,
    (uint64_t)(uintptr_t)&g_kernel_snapshot_valid,
    (uint64_t)(uintptr_t)&g_next_dom_gen,
    (uint64_t)(uintptr_t)&g_health_state,
    (uint64_t)(uintptr_t)&g_health_dirty,
    (uint64_t)(uintptr_t)&g_stage1_dma_quarantined,
    (uint64_t)(uintptr_t)&g_host_ipc_wait_blocked_cnt,
    (uint64_t)(uintptr_t)&g_frame_lock,
    (uint64_t)(uintptr_t)&g_sched_lock,
    (uint64_t)(uintptr_t)&g_permit_lock,
    (uint64_t)(uintptr_t)g_percpu,
    (uint64_t)(uintptr_t)&g_sctl,
    (uint64_t)(uintptr_t)&g_host_cpu_id,
    (uint64_t)(uintptr_t)a64_idle_el1_trampoline,
    (uint64_t)(uintptr_t)g_snaps,
    (uint64_t)(uintptr_t)g_dom_ram_pool,
    (uint64_t)(uintptr_t)&g_boot_flags,
    (uint64_t)(uintptr_t)&g_floor_advance_busy,
    (uint64_t)(uintptr_t)&g_floor_seq,
    (uint64_t)(uintptr_t)&g_floor_state,
    (uint64_t)(uintptr_t)&g_aosu1_svn,
    (uint64_t)(uintptr_t)&g_host_release_resets,
    (uint64_t)(uintptr_t)&g_host_inject_reset_fail,
    (uint64_t)(uintptr_t)g_host_mmio_slots,
    (uint64_t)(uintptr_t)&g_host_mmio_count,
    (uint64_t)(uintptr_t)&g_blk_cand_cnt,
    (uint64_t)(uintptr_t)&g_virtio_topology_ok,
    (uint64_t)(uintptr_t)&g_vio_blk_lock,
    (uint64_t)(uintptr_t)g_sys_blk_bounce,
    (uint64_t)(uintptr_t)g_vslots,
    (uint64_t)(uintptr_t)g_kblk_rings
  };
  return (which < 40U) ? tbl[which] : 0ULL;
}

_Static_assert(A64_BOOT_INFO_GPA == 0x43fff000ULL && A64_RAM_PA_BASE == 0x40000000ULL &&
                 A64_DMA_PA_BASE == 0x44000000ULL && sizeof(a64_pq_scratch) == 65536U &&
                 sizeof(a64_dom_t) == 1304U && sizeof(a64_boot_info_t) == 56U &&
                 offsetof(a64_boot_info_t, magic) == 0U && offsetof(a64_boot_info_t, version) == 8U &&
                 offsetof(a64_boot_info_t, flags) == 16U && offsetof(a64_boot_info_t, kernel_sha256) == 24U &&
                 sizeof(a64_floor_state_t) == 24U && sizeof(a64_el1_fault_info_t) == 32U &&
                 sizeof(a64_trap_frame_t) == 272U && offsetof(a64_trap_frame_t, x) == 0U &&
                 offsetof(a64_trap_frame_t, elr_el1) == 256U && offsetof(a64_trap_frame_t, spsr_el1) == 264U &&
                 sizeof(a64_percpu_t) == 24U && offsetof(a64_percpu_t, loaded_slot) == 0U &&
                 offsetof(a64_percpu_t, loaded_gen) == 8U &&
                 offsetof(a64_dom_t, entry_va) == 72U && offsetof(a64_dom_t, stack_va) == 80U &&
                 offsetof(a64_dom_t, l3_pt) == 88U && offsetof(a64_dom_t, move_slot_state) == 96U &&
                 offsetof(a64_dom_t, move_slot_pa) == 192U && offsetof(a64_dom_t, move_slot_va) == 256U &&
                 offsetof(a64_dom_t, ipc_rep_valid) == 520U &&
                 offsetof(a64_el1_fault_info_t, occurred) == 0U && offsetof(a64_el1_fault_info_t, cpu_id) == 4U &&
                 offsetof(a64_el1_fault_info_t, esr) == 8U && offsetof(a64_el1_fault_info_t, far) == 16U &&
                 offsetof(a64_el1_fault_info_t, elr) == 24U &&
                 sizeof(ht_svc_ctl_t) == 96U && offsetof(ht_svc_ctl_t, blk_err) == 4U &&
                 offsetof(ht_svc_ctl_t, blk_sec) == 16U && sizeof(g_mc) == 192U &&
                 A64_VIRTIO_STRIDE == 512U && ST_ND == 16U && DS_RUNNABLE == 1U && DS_RUNNING == 2U,
               "Host shim ABI constants and struct layouts must match host_test_a64_abi.aln and a64_mock_leaves.aln");
