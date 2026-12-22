/* examples/alien_os/unified_a64/host_test_a64_shim.c -- Host-test counter block & compile-time ABI
 * locks for Pure-Alien host_test_a64_{kernel,abi}.aln (ht_addr lives in a64_kcore_spec.aln; all
 * host callbacks, TOCTOU/Cut-1 hooks, mock SVC/blk/GIC, and buffers live in Pure Alien &
 * a64_mock_leaves.aln). */
#include "unified_a64.h"

/* g_mc[0..31]: shared host-test counter/hook/arena-pointer block operated on by Pure Alien. */
int64_t g_mc[32] = {[11] = ST_ND, [14] = ST_ND};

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
