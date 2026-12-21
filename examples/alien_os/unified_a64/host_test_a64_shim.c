/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin C-ABI host callback &
 * kernel-pointer boundary shim for host_test_a64_kernel.aln (mock SVC/blk/GIC live in
 * a64_mock_leaves.aln). */
#include "unified_a64.h"

#include <string.h>

extern int64_t aos_a64_mock_blk_xfer(uint8_t *mc, uint64_t mlen, uint8_t *disk, uint64_t dlen,
                                     uint8_t *buf, uint64_t blen);
extern int64_t aos_a64_cut1_end_locked(uint8_t *ks, uint64_t klen, uint8_t *doms, uint64_t dlen,
                                       int64_t slot, int64_t expected_gen);
extern uint8_t *a64_files_buf(int which);
extern uint8_t g_snaps[], g_dom_ram_pool[];

enum {
  MC_FLR_WR = 0,
  MC_FLR_FL,
  MC_FLR_WBF,
  MC_REL_RD,
  MC_FLR_RD,
  MC_FLR_TO,
  MC_FLR_FFAIL,
  MC_REL_TO,
  MC_SWAP,
  MC_PSCI_OFF,
  MC_WFE_HALT,
  MC_HK_SLOT,
  MC_HK_ADV,
  MC_HK_CUT1,
  MC_BR_SLOT,
  MC_BR_VA,
  MC_BR_PA,
  MC_BR_INF,
  MC_COUNT
};

static uint8_t g_floor_disk[16 * 512];
static a64_boot_info_t g_boot_info;
static int64_t g_mc[MC_COUNT + 6] = {[MC_HK_SLOT] = ST_ND, [MC_BR_SLOT] = ST_ND};
static a64_host_hook_fn_t g_floor_flush_hook = NULL;

void a64_el1_psci_system_off(void) { g_mc[MC_PSCI_OFF]++; }
void a64_el1_wfe_halt(void) { g_mc[MC_WFE_HALT]++; }

static void hook_blk_toctou_race(void) {
  uint32_t s = (uint32_t)g_mc[MC_BR_SLOT];
  if (s >= ST_ND) {
    return;
  }
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_FRAME_LOCK, KS_SCHED_LOCK);
  g_mc[MC_BR_INF] = g_doms[s].move_inflight_cnt;
  (void)a64_mmu_pte_op(g_doms[s].l3_pt, A64_MMU_OP_TOMBSTONE, (uint64_t)g_mc[MC_BR_VA],
                       g_doms[s].asid, 0ULL, 0LL);
  if (g_mc[MC_BR_PA] != 0) {
    memset((void *)(uintptr_t)A64_PA_TO_KVA((uint64_t)g_mc[MC_BR_PA]), 0x77, A64_PG_SZ);
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, KS_FRAME_LOCK);
}

/* Exercises the real production Cut-1 close leaf during HEALTH_ADVANCING. */
static void hook_cut1_during_advancing(void) {
  if (KS_OP(A64_KS_OP_LOAD_ACQ, KS_HEALTH_STATE, 0LL) == (int64_t)HEALTH_ADVANCING) {
    g_mc[MC_HK_ADV] = 1;
  }
  (void)KS_OP(A64_KS_OP_LOCK_PAIR, KS_SCHED_LOCK, -1LL);
  uint32_t s = (uint32_t)g_mc[MC_HK_SLOT];
  if (s < ST_ND) {
    g_mc[MC_HK_CUT1] =
        aos_a64_cut1_end_locked((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)g_doms,
                                sizeof(g_doms), (int64_t)s, (int64_t)g_doms[s].dom_gen);
  }
  (void)KS_OP(A64_KS_OP_UNLOCK_PAIR, KS_SCHED_LOCK, -1LL);
}

static int mock_blk_xfer(uint32_t slot_idx, uint32_t op, uint64_t sector, uint8_t *buf,
                         uint32_t len) {
  static uint8_t dummy[1] = {0U};
  uint32_t eff = slot_idx;
  if (g_mc[MC_SWAP] && (slot_idx == A64_VSLOT_RELEASE || slot_idx == A64_VSLOT_FLOOR)) {
    eff = (slot_idx == A64_VSLOT_RELEASE) ? A64_VSLOT_FLOOR : A64_VSLOT_RELEASE;
  }
  g_mc[MC_COUNT] = (int64_t)eff;
  g_mc[MC_COUNT + 1] = (int64_t)op;
  g_mc[MC_COUNT + 2] = (int64_t)sector;
  g_mc[MC_COUNT + 3] = (int64_t)len;
  uint8_t *rel = (uint8_t *)(uintptr_t)g_mc[MC_COUNT + 4];
  uint8_t *disk = (eff == A64_VSLOT_FLOOR) ? g_floor_disk : (rel != NULL ? rel : dummy);
  uint64_t dlen = (eff == A64_VSLOT_FLOOR) ? sizeof(g_floor_disk)
                                           : (rel != NULL ? (uint64_t)g_mc[MC_COUNT + 5] : 0ULL);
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

void ht_set_hook(uint32_t which, int64_t val) {
  if (which == 0U) {
    a64_host_virtio_set_blk_cb(mock_blk_xfer);
  } else if (which == 18U) {
    a64_host_set_floor_pre_write_hook(val ? hook_cut1_during_advancing : NULL);
  } else if (which == 19U) {
    g_floor_flush_hook = val ? hook_cut1_during_advancing : NULL;
  } else if (which == 20U) {
    a64_host_virtio_set_sys_blk_hook(val ? hook_blk_toctou_race : NULL);
  }
}

uint64_t ht_addr(uint32_t which) {
  const uint64_t tbl[19] = {(uint64_t)(uintptr_t)g_doms,
                            (uint64_t)(uintptr_t)g_host_tlbi_asid_cnt,
                            (uint64_t)(uintptr_t)g_mc,
                            (uint64_t)(uintptr_t)g_floor_disk,
                            (uint64_t)(uintptr_t)&g_boot_info,
                            (uint64_t)(uintptr_t)a64_pq_scratch,
                            (uint64_t)(uintptr_t)CAP_A64_AOST1_ML_PK,
                            (uint64_t)(uintptr_t)CAP_A64_AOST1_PLAT_KEY_ID,
                            (uint64_t)(uintptr_t)&g_el1_fatal_fault,
                            (uint64_t)(uintptr_t)&g_kstate,
                            (uint64_t)(uintptr_t)g_percpu,
                            (uint64_t)(uintptr_t)a64_files_buf(2),
                            (uint64_t)(uintptr_t)a64_idle_el1_trampoline,
                            (uint64_t)(uintptr_t)g_snaps,
                            (uint64_t)(uintptr_t)g_dom_ram_pool,
                            (uint64_t)(uintptr_t)g_host_mmio_slots,
                            (uint64_t)(uintptr_t)g_vio.sys_blk_bounce,
                            (uint64_t)(uintptr_t)g_vio.vslots,
                            (uint64_t)(uintptr_t)g_vio.kblk_rings};
  return (which < 19U) ? tbl[which] : 0ULL;
}

_Static_assert(A64_BOOT_INFO_GPA == 0x43fff000ULL && A64_RAM_PA_BASE == 0x40000000ULL &&
                   A64_DMA_PA_BASE == 0x44000000ULL && sizeof(a64_pq_scratch) == 65536U &&
                   sizeof(a64_dom_t) == 1304U && sizeof(a64_boot_info_t) == 56U &&
                   sizeof(a64_floor_state_t) == 24U && sizeof(a64_el1_fault_info_t) == 32U &&
                   sizeof(a64_trap_frame_t) == 272U &&
                   offsetof(a64_trap_frame_t, elr_el1) == 256U &&
                   offsetof(a64_trap_frame_t, spsr_el1) == 264U && sizeof(a64_percpu_t) == 24U &&
                   offsetof(a64_dom_t, entry_va) == 72U && offsetof(a64_dom_t, stack_va) == 80U &&
                   offsetof(a64_dom_t, l3_pt) == 88U &&
                   offsetof(a64_dom_t, move_slot_state) == 96U &&
                   offsetof(a64_dom_t, move_slot_pa) == 192U &&
                   offsetof(a64_dom_t, move_slot_va) == 256U &&
                   offsetof(a64_dom_t, ipc_rep_valid) == 520U && sizeof(g_mc) == 192U &&
                   A64_VIRTIO_STRIDE == 512U && ST_ND == 16U,
               "Host shim ABI constants and struct layouts must match host_test_a64_abi.aln");
