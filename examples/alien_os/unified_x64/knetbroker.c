/* AlienOS Capstone Wave-3 Event-Driven Ring-0 NetBroker & G_DMA_NET_POOL State (knetbroker.c).
 * Holds shared NetBroker buffers, policy table pointers, and ABI locks; nb_run_fsm, nb_test_script,
 * and shims emit from Pure-Alien x64_knb_emit.aln / x64_kcap_emit.aln around MIR-verified Typed
 * Alien-S leaves (capstone_nb{,2,3,4,5,_test}_leaves.aln). */
#include "capstone_policy_tables.h"
#include "kcapstone.h"

_Static_assert(
    sizeof(struct dom) == 1256 && offsetof(struct dom, pages) == 152 &&
        offsetof(struct dom, dom_id) == 368 && offsetof(struct dom, untrusted) == 376 &&
        offsetof(struct dom, ipc_closed) == 380 && offsetof(struct dom, ring_reserved) == 388 &&
        offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, dom_hwm) == 424 &&
        offsetof(struct dom, dom_fhwm) == 428 && offsetof(struct dom, dom_sinks_ceil) == 432 &&
        offsetof(struct dom, ring32) == 456 && offsetof(struct dom, move_pa) == 984 &&
        offsetof(struct dom, move_slot_state) == 1112 &&
        offsetof(struct dom, move_slot_owner_gen) == 1128 &&
        sizeof(struct cap_net_grant_row) == 52 && CAP_NET_GRANTS_LEN == 1u &&
        offsetof(struct cap_net_grant_row, max_conns) == 14 &&
        offsetof(struct cap_net_grant_row, cap_zones) == 16 && sizeof(struct reply_ticket) == 208 &&
        G_POOL == 16777216ull && G_POOL_FRAMES == 4096u && G_DMA_NET_POOL == 36982784ull &&
        G_DMA_NET_POOL_FRAMES == 64 && G_VDEV_MMIO_SIZE == 512u && VQ_N == 8 && VQ_USED == 256 &&
        VIRTIO_NET_HDR_SIZE == 12 && NET_OP_TX_IDX == 7 && CAP_ERR_OK == 0u && CAP_ERR_ARG == 1u &&
        CAP_ERR_STALE == 5u && CAP_ERR_PERM == 9u && CAP_ERR_SIZE == 17u &&
        CAP_ERR_NET_RESET == 26u && OUTCOME_CLEAN_NONE == 0u && OUTCOME_COMMITTED == 1u &&
        OUTCOME_SPENT_INDETERMINATE == 2u,
    "NetBroker struct/constant ABI mismatch with capstone_nb{,2,3,4,5,_test}_leaves.aln");

volatile u32 net_slot_lock;
u8 g_nb[22264] __attribute__((aligned(8)));
const void *const g_nb_net_grants = CAP_NET_GRANTS;
const void *const g_nb_peer_mac = CAP_PEER_MAC;

u32 nb_grant_cap_zones(i64 i) {
  return (i >= 0 && (u64)i < CAP_NET_GRANTS_LEN) ? CAP_NET_GRANTS[i].cap_zones : 2u;
}
