/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin C-ABI host callback &
 * kernel-pointer boundary shim for host_test_a64_kernel.aln (mock SVC/blk/GIC live in
 * a64_mock_leaves.aln; mock buffers, Files state, and enum constants live in
 * host_test_a64_abi.aln).
 */
#include "unified_a64.h"

#include <string.h>

extern int64_t aos_a64_mock_blk_prep(uint8_t *mc, uint64_t mlen, int64_t slot_op, int64_t sec,
                                     int64_t blen);
extern int64_t aos_a64_mock_blk_xfer(uint8_t *mc, uint64_t mlen, uint8_t *disk, uint64_t dlen,
                                     uint8_t *buf, uint64_t blen);
extern int64_t aos_a64_cut1_end_locked(uint8_t *ks, uint64_t klen, uint8_t *doms, uint64_t dlen,
                                       int64_t slot, int64_t expected_gen);
extern uint8_t g_snaps[], g_dom_ram_pool[], g_s1[];

/* g_mc[0..17]=mock counters/hooks, [18..21]=xfer args, [22..23]=rel disk, [24..29]=Pure-Alien
 * arena pointers (floor_disk, boot_info, g_fs, io_sec, g_sctl, init), [30..31]=selected disk. */
static int64_t g_mc[32] = {[11] = ST_ND, [14] = ST_ND};

void a64_el1_psci_system_off(void) { g_mc[9]++; }
void a64_el1_wfe_halt(void) { g_mc[10]++; }

static void hook_blk_toctou_race(void) {
  uint32_t s = (uint32_t)g_mc[14];
  if (s >= ST_ND) {
    return;
  }
  (void)aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), 3LL, 16LL, 0LL);
  g_mc[17] = g_doms[s].move_inflight_cnt;
  (void)a64_mmu_pte_op(g_doms[s].l3_pt, 1ULL, (uint64_t)g_mc[15], g_doms[s].asid, 0ULL, 0LL);
  if (g_mc[16] != 0) {
    memset((void *)(uintptr_t)A64_PA_TO_KVA((uint64_t)g_mc[16]), 0x77, A64_PG_SZ);
  }
  (void)aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), 4LL, 0LL, 16LL);
}

/* Exercises the real production Cut-1 close leaf during HEALTH_ADVANCING. */
static void hook_cut1_during_advancing(void) {
  if (aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), 0LL, 32LL, 0LL) ==
      (int64_t)HEALTH_ADVANCING) {
    g_mc[12] = 1;
  }
  (void)aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), 3LL, 0LL, -1LL);
  uint32_t s = (uint32_t)g_mc[11];
  if (s < ST_ND) {
    g_mc[13] = aos_a64_cut1_end_locked((uint8_t *)&g_kstate, sizeof(g_kstate), (uint8_t *)g_doms,
                                       sizeof(g_doms), (int64_t)s, (int64_t)g_doms[s].dom_gen);
  }
  (void)aos_a64_kstate_op((uint8_t *)&g_kstate, sizeof(g_kstate), 4LL, 0LL, -1LL);
}

/* Host-test VirtIO block callback and Stage-1/floor event bridge (hook mask in g_kstate._reserved:
 * bit 0=floor pre-write, bit 1=floor post-flush, bit 2=SYS_BLK_IO TOCTOU race). */
int64_t a64_host_blk_xfer(uint32_t mode, uint32_t slot, uint32_t op, uint64_t sec, uint8_t *buf,
                          uint32_t len) {
  static uint8_t dummy[1] = {0U};
  (void)aos_a64_mock_blk_prep((uint8_t *)g_mc, sizeof(g_mc),
                              (int64_t)((uint64_t)slot | ((uint64_t)op << 32)), (int64_t)sec,
                              (int64_t)len);
  uint8_t *disk = (g_mc[30] != 0) ? (uint8_t *)(uintptr_t)g_mc[30] : dummy;
  int64_t rc = aos_a64_mock_blk_xfer((uint8_t *)g_mc, sizeof(g_mc), disk, (uint64_t)g_mc[31],
                                     buf != NULL ? buf : dummy, buf != NULL ? (uint64_t)len : 0ULL);
  if (rc == 1LL) {
    if ((g_kstate._reserved & 2ULL) != 0ULL) {
      hook_cut1_during_advancing();
    }
    rc = 0LL;
  }
  if (mode == 2U && (g_kstate._reserved & 4ULL) != 0ULL) {
    hook_blk_toctou_race();
  }
  return rc;
}

const a64_boot_info_t *a64_host_event(uint32_t ev) {
  if (ev == 1U && (g_kstate._reserved & 1ULL) != 0ULL) {
    hook_cut1_during_advancing();
  }
  return (const a64_boot_info_t *)(uintptr_t)g_mc[25];
}

uint64_t ht_addr(uint32_t which) {
  const uint64_t tbl[15] = {(uint64_t)(uintptr_t)g_doms,
                            (uint64_t)(uintptr_t)g_host_tlbi_asid_cnt,
                            (uint64_t)(uintptr_t)g_mc,
                            (uint64_t)(uintptr_t)a64_pq_scratch,
                            (uint64_t)(uintptr_t)CAP_A64_AOST1_ML_PK,
                            (uint64_t)(uintptr_t)CAP_A64_AOST1_PLAT_KEY_ID,
                            (uint64_t)(uintptr_t)&g_el1_fatal_fault,
                            (uint64_t)(uintptr_t)&g_kstate,
                            (uint64_t)(uintptr_t)g_percpu,
                            (uint64_t)(uintptr_t)a64_idle_el1_trampoline,
                            (uint64_t)(uintptr_t)g_snaps,
                            (uint64_t)(uintptr_t)g_dom_ram_pool,
                            (uint64_t)(uintptr_t)g_host_mmio_slots,
                            (uint64_t)(uintptr_t)g_vio.sys_blk_bounce,
                            (uint64_t)(uintptr_t)g_s1};
  return (which < 15U) ? tbl[which] : 0ULL;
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
                   offsetof(a64_dom_t, ipc_rep_valid) == 520U && sizeof(g_mc) == 256U &&
                   A64_VIRTIO_STRIDE == 512U && ST_ND == 16U,
               "Host shim ABI constants and struct layouts must match host_test_a64_abi.aln");
