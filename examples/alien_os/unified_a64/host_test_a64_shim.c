/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Razor-thin kernel-pointer lookup table &
 * compile-time ABI locks for Pure-Alien host_test_a64_{kernel,abi}.aln (all host callbacks,
 * TOCTOU/Cut-1 hooks, mock SVC/blk/GIC, and buffers live in Pure Alien & a64_mock_leaves.aln).
 */
#include "unified_a64.h"

extern uint8_t g_snaps[], g_dom_ram_pool[], g_s1[];

/* g_mc[0..31]: shared host-test counter/hook/arena-pointer block operated on by Pure Alien. */
static int64_t g_mc[32] = {[11] = ST_ND, [14] = ST_ND};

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
