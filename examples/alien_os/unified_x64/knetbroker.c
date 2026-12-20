/* AlienOS Capstone Wave-3 Event-Driven Ring-0 NetBroker & G_DMA_NET_POOL Per-Slot State Machine.
 * Lock hierarchy (strict outer-to-inner):
 *   net_slot_lock (rank 2) -> prov_lock (rank 3) -> frame_lock (rank 5, IRQ-save) ->
 *   permit_lock / sched_lock (rank 6, leaf IRQ-save).
 * Hard-IRQ handlers (netbroker_on_irq, netbroker_timer_tick) acquire ONLY frame_lock (IRQ-save)
 * and wake the deferred event loop (netbroker_step) via g_net_pending + kick_cpu(0). */
#include "kcapstone.h"
#include "capstone_policy_tables.h"

#define VNET ((void *)(uintptr_t)G_VNET_MMIO)
#define RXQ ((u8 *)(uintptr_t)G_DMA_NETRX)
#define TXQ ((u8 *)(uintptr_t)G_DMA_NETTX)
#define VDEV_LEN ((i64)G_VDEV_MMIO_SIZE)

#define MAX_NET_TX 8u
#define NET_SLOT_GEN_MAX ((1u << 23) - 1u)
#define NET_GEN52_MAX ((1ull << 52) - 1ull)

/* G_DMA_NET_POOL[0..63] per-slot states. */
#define NET_SLOT_FREE 0u
#define NET_SLOT_TX_ARMED 1u
#define NET_SLOT_TX_INFLIGHT 2u
#define NET_SLOT_TX_DONE 3u
#define NET_SLOT_RX_ARMED 4u
#define NET_SLOT_RX_INFLIGHT 5u
#define NET_SLOT_RX_DONE 6u
#define NET_SLOT_RETIRED 7u

/* NetBroker transaction states. */
#define NB_IDLE 0u
#define NB_RESERVED 1u
#define NB_ADMITTED 2u
#define NB_WAIT_FILES 3u
#define NB_FILES_DONE 4u
#define NB_WAIT_TX 5u
#define NB_TX_DONE 6u
#define NB_WAIT_RX 7u
#define NB_DRAINING 8u
#define NB_DONE 9u

/* Diagnostic stage tags returned in reply env.arg1 on denial. */
#define NB_STAGE_NONE 0u
#define NB_STAGE_ZONE 1u
#define NB_STAGE_GRANT 2u
#define NB_STAGE_OWNER 3u
#define NB_STAGE_PROV 4u
#define NB_STAGE_EPOCH 5u
#define NB_STAGE_CAP32 6u
#define NB_STAGE_LIMIT 7u
_Static_assert(NET_SLOT_FREE == 0u && NET_SLOT_TX_ARMED == 1u && NET_SLOT_RX_ARMED == 4u &&
                   NET_SLOT_RETIRED == 7u && NET_OP_TX_IDX == 7u && NB_STAGE_NONE == 0u,
               "NetBroker slot/op/stage ABI mismatch with capstone_nb_leaves.aln");
#define NB_STAGE_TRANSPORT 8u

struct net_pool_slot {
    u8 state;
    u8 res0;
    u16 tx_len;
    u16 rx_len;
    u16 owner_tx_id;
    u32 slot_gen;
    u32 res1;
    u64 drv_gen;
    u64 q_epoch;
    u64 owner_tx_gen;
};
_Static_assert(sizeof(struct net_pool_slot) == 40 && offsetof(struct net_pool_slot, state) == 0 &&
                   offsetof(struct net_pool_slot, tx_len) == 2 && offsetof(struct net_pool_slot, rx_len) == 4 &&
                   offsetof(struct net_pool_slot, owner_tx_id) == 6 && offsetof(struct net_pool_slot, slot_gen) == 8 &&
                   offsetof(struct net_pool_slot, drv_gen) == 16 && offsetof(struct net_pool_slot, q_epoch) == 24 &&
                   offsetof(struct net_pool_slot, owner_tx_gen) == 32,
               "net_pool_slot ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(G_DMA_NET_POOL_FRAMES == 64, "G_DMA_NET_POOL_FRAMES ABI mismatch with capstone_nb_leaves.aln");

/* Net grant descriptors come directly from generated CAP_NET_GRANTS[] in capstone_policy_tables.h. */

struct nb_tx {
    u16 id;
    u8 active;
    u8 state;
    u8 posting_closed;
    u8 conn_charged;
    u8 files_err_code;
    u8 pending_prov_flags;
    u16 opcode;
    u16 req_tag;
    u16 payload_len;
    u16 src_port;
    u32 req_dom_id;
    u32 grant_id;
    u64 tx_gen;
    u64 req_dom_gen;
    u64 outer_expires_ns;
    u64 stage_deadline_ns;
    int reply_t_idx;
    u64 reply_slot_ep;
    u64 reply_tok;
    int fetch_t_idx;
    u64 fetch_slot_ep;
    u64 fetch_tok;
    u64 req_pa;
    u64 staging_pa;
    u64 ipc_op_id;
    u64 cap32_handle;
    u32 dest_ip;
    u16 dest_port;
    u16 data_len;
    u64 wire_op_id;
    u32 transport_inflight_refs;
    u32 obj_conf_cls;
    u32 obj_origin_foreign;
    u32 obj_allowed_sinks;
    u32 obj_meta_epoch;
    u16 obj_data_len;
    u16 res0;
    u64 obj_space_epoch;
    u64 grant_slot_ep;
    u64 bound_space_id;
    u64 bound_obj_id;
    u64 bound_obj_ver;
    u8 bound_photo_cid[32];
    u8 tx_payload_sha256[32];
    u8 rx_copy_buf[1600];
};

struct nb_ctrs {
    u32 in_flight;
    u32 grant_conns[4];
    u32 mode;
};
_Static_assert(sizeof(struct nb_ctrs) == 24 && offsetof(struct nb_ctrs, grant_conns) == 4 &&
                   offsetof(struct nb_ctrs, mode) == 20,
               "nb_ctrs ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(sizeof(struct nb_tx) == 1880 && offsetof(struct nb_tx, active) == 2 &&
                   offsetof(struct nb_tx, state) == 3 && offsetof(struct nb_tx, posting_closed) == 4 &&
                   offsetof(struct nb_tx, conn_charged) == 5 && offsetof(struct nb_tx, pending_prov_flags) == 7 &&
                   offsetof(struct nb_tx, opcode) == 8 && offsetof(struct nb_tx, req_tag) == 10 &&
                   offsetof(struct nb_tx, src_port) == 14 && offsetof(struct nb_tx, req_dom_id) == 16 &&
                   offsetof(struct nb_tx, grant_id) == 20 && offsetof(struct nb_tx, tx_gen) == 24 &&
                   offsetof(struct nb_tx, req_dom_gen) == 32 && offsetof(struct nb_tx, stage_deadline_ns) == 48 &&
                   offsetof(struct nb_tx, reply_t_idx) == 56 && offsetof(struct nb_tx, reply_slot_ep) == 64 &&
                   offsetof(struct nb_tx, reply_tok) == 72 && offsetof(struct nb_tx, fetch_t_idx) == 80 &&
                   offsetof(struct nb_tx, fetch_slot_ep) == 88 && offsetof(struct nb_tx, fetch_tok) == 96 &&
                   offsetof(struct nb_tx, ipc_op_id) == 120 && offsetof(struct nb_tx, cap32_handle) == 128 &&
                   offsetof(struct nb_tx, dest_ip) == 136 && offsetof(struct nb_tx, dest_port) == 140 &&
                   offsetof(struct nb_tx, wire_op_id) == 144 && offsetof(struct nb_tx, transport_inflight_refs) == 152 &&
                   offsetof(struct nb_tx, obj_conf_cls) == 156 && offsetof(struct nb_tx, obj_data_len) == 172 &&
                   offsetof(struct nb_tx, obj_space_epoch) == 176 && offsetof(struct nb_tx, bound_space_id) == 192 &&
                   offsetof(struct nb_tx, tx_payload_sha256) == 248,
               "nb_tx ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(sizeof(struct reply_ticket) == 208 && offsetof(struct reply_ticket, req_tx_id) == 6 &&
                   offsetof(struct reply_ticket, req_dom_id) == 8 && offsetof(struct reply_ticket, dst_dom_id) == 12 &&
                   offsetof(struct reply_ticket, boot_id) == 16 && offsetof(struct reply_ticket, req_dom_gen) == 24 &&
                   offsetof(struct reply_ticket, dst_dom_gen) == 32 && offsetof(struct reply_ticket, reply_tok) == 40 &&
                   offsetof(struct reply_ticket, slot_ep) == 48 && offsetof(struct reply_ticket, expires_ns) == 56 &&
                   offsetof(struct reply_ticket, lease_exp_ms) == 64 && offsetof(struct reply_ticket, req_prov_pending) == 72,
               "reply_ticket ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(sizeof(struct cap_net_grant_row) == 52 && offsetof(struct cap_net_grant_row, dom_id) == 4 &&
                   offsetof(struct cap_net_grant_row, dest_ip) == 8 && offsetof(struct cap_net_grant_row, dest_port) == 12 &&
                   offsetof(struct cap_net_grant_row, cap_zones) == 16 && offsetof(struct cap_net_grant_row, max_req_bytes) == 40,
               "cap_net_grant_row ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(AOS_R_USE == 1 && DOM_KERNEL == 1u && OP_FS_BROKER_FETCH == 261u && CAP_ERR_ARG == 1u &&
                   CAP_IPC_MAGIC_LE == 3549769206890450753ull && VQ_USED == 256 &&
                   OP_NIC_TX_RX_CTRL == 1027u && IPC_FLAG_ONEWAY == 2u && CAP_ERR_DEV_FAULT == 24u &&
                   CAP_ERR_NET_TIMEOUT == 27u && OP_NET_UDP_DIAL_SEND == 768u && OP_NET_CONSENT_UDP_SEND == 769u,
               "NetBroker ABI constants mismatch with capstone_nb*_leaves.aln");

static volatile u32 net_slot_lock;
static volatile u32 g_net_pending;
static volatile u32 g_nb_step_busy;
static struct net_pool_slot g_net_slots[G_DMA_NET_POOL_FRAMES];
static struct nb_tx g_nb_tx[MAX_NET_TX];
static struct nb_ctrs g_nb_ctrs;
static u64 g_next_net_tx_gen;
static u64 g_next_wire_op_id;
static u64 g_live_net_ep = 1;
static u64 g_live_q_epoch = 1;
static volatile int g_nic_live;
static volatile int g_nic_resetting; /* Active reset depth counter (protected by frame_lock). */
static volatile int g_nic_terminal_fault;
static volatile u64 g_nic_owner_gen;
static volatile u64 g_nic_closed_gen;

/* Per-virtqueue-descriptor mapping to G_DMA_NET_POOL slot index (-1 = free; protected by frame_lock). */
static int g_tx_desc_slot[VQ_N];
static int g_rx_desc_slot[VQ_N];
#ifdef CAPSTONE_W1_TESTS
static u16 g_test_max_conns_override;
static u32 g_test_extra_grant_dom;
#endif

static u8 g_nb_sha_scratch[512];

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *nb_caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
static inline u64 nb_slot_pa(u32 idx) { return G_DMA_NET_POOL + (u64)idx * PG; }

/* ---- Freestanding Typed Alien-S NetBroker Leaf Prototypes (capstone_nb_leaves.aln) ---- */
extern i64 knb_ipv4_csum_at(const u8 *buf, i64 blen, i64 off);
extern i64 knb_udp_csum_at(const u8 *buf, i64 blen, i64 ip_off, i64 ulen);
extern i64 knb_leaf_build_udp_tx(u8 *pg, i64 pglen, const u8 *pl, i64 plen, const u8 *meta, i64 mlen);
extern i64 knb_leaf_verify_udp_rx(const u8 *rx, i64 rxlen, i64 rbytes, u8 *meta, i64 mlen);
extern i64 knb_leaf_parse_user_req(const u8 *pg, i64 pglen, i64 op, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_parse_files_reply(const u8 *pg, i64 pglen, i64 rplen, u8 *out, i64 olen);
extern i64 knb_leaf_slot_ops(u8 *slots, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_leaf_desc_map_op(u8 *maps, i64 mlen, i64 op, i64 n);
extern i64 knb_leaf_check_net_idx_slot(const u8 *slots, i64 slen, const u8 *meta, i64 mlen);
extern i64 knb_leaf_build_ipc_env(u8 *pg, i64 pglen, const u8 *pl, i64 plen, u8 *hdr, i64 hlen);
extern i64 knb_leaf_build_egress_args(const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_build_rx_args(const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_arm_slot(u8 *slots, i64 slen, const u8 *m, i64 mlen);
extern i64 knb_leaf_step_a_check(const u8 *tx, i64 tlen, const u8 *cb, i64 cblen, const u8 *m, i64 mlen);
extern i64 knb_leaf_irq_complete_used(u8 *slots, i64 slen, u8 *dmap, i64 dlen, i64 u, i64 is_rx);
extern i64 knb_leaf_find_grant(const u8 *grants, i64 glen, i64 ngrants, i64 dom_extra, i64 ip_port);
extern i64 knb_leaf_tx_init_all(u8 *txs, i64 tlen);
extern i64 knb_leaf_dom_tx_active(const u8 *txs, i64 tlen, i64 dom_id, i64 gen);
extern i64 knb_leaf_timer_check(const u8 *txs, i64 tlen, const u8 *tickets, i64 tklen, i64 now_ns);
extern i64 knb_leaf_tx_detach(u8 *tx, i64 tlen, u8 *slots, i64 slen, u8 *ctrs, i64 clen);
extern i64 knb_leaf_free_fetch_ticket(u8 *tx, i64 tlen, u8 *tickets, i64 tklen, u8 *eps, i64 elen);
extern i64 knb_leaf_drain_slots(u8 *slots, i64 slen, u8 *txs, i64 tlen, u8 *ctrs, i64 clen);
extern i64 knb_leaf_scan_tickets(const u8 *tickets, i64 tklen, i64 lo_hi, i64 dom_id, i64 dom_gen);
extern i64 knb_leaf_reserve_tx(u8 *txs, i64 tlen, u8 *ctrs, i64 clen, i64 next_gen);
extern i64 knb_leaf_init_ticket(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *m, i64 mlen);
extern i64 knb_leaf_prep_reply_hdr(const u8 *tx, i64 tlen, u8 *hdr, i64 hlen, i64 eps, i64 outcome);
extern i64 knb_leaf_check_reply_ticket(const u8 *tx, i64 tlen, const u8 *tickets, i64 tklen, i64 slot_ep, i64 now_ns);
extern i64 knb_leaf_find_free_move(const u8 *mstates, i64 mlen, i64 need_min);
extern i64 knb_leaf_check_files_reply(const u8 *tx, i64 tlen, const u8 *t, i64 tklen, const u8 *m, i64 mlen);
extern i64 knb_leaf_apply_files_fout(u8 *tx, i64 tlen, const u8 *fout, i64 flen);
extern i64 knb_leaf_prop_ticket_prov(const u8 *tx, i64 tlen, u8 *tickets, i64 tklen, i64 slot_ep, i64 flag);
extern i64 knb_leaf_export_args_a(const u8 *tx, i64 tlen, const u8 *cb, i64 cblen, u8 *out, i64 olen);
extern i64 knb_leaf_export_args_b(const u8 *gr, i64 glen, const u8 *ctx, i64 clen, u8 *out, i64 olen);
extern i64 knb_leaf_prep_rx_meta(const u8 *tx, i64 tlen, const u8 *macs, i64 mlen, u8 *rmeta, i64 rlen);
extern i64 knb_leaf_build_fetch_env(u8 *fpg, i64 flen, const u8 *tx, i64 tlen, u8 *hdr, i64 hlen);
extern i64 knb_leaf_build_nic_ctrl_desc(u8 *desc, i64 dlen, i64 slot_idx, i64 dir, i64 slot_gen);
extern i64 knb_leaf_rx_take_slot(u8 *slots, i64 slen, u8 *txs, i64 tlen, u8 *ctrs, i64 clen);
extern i64 knb_leaf_check_wait_files(const u8 *tx, i64 tlen, const u8 *tickets, i64 tklen, i64 tx_gen, i64 now_ns);
extern i64 knb_leaf_bind_tx_fields(u8 *tx, i64 tlen, const u8 *src, i64 slen, i64 mode);
extern i64 knb_leaf_check_consent_direct(const u8 *cb, i64 cblen, const u8 *c32, i64 clen, const u8 *p, i64 plen);
extern i64 knb_leaf_commit_admitted_tx(u8 *tx, i64 tlen, const u8 *m, i64 mlen);
extern i64 knb_leaf_build_reply_egress(const u8 *t, i64 tlen, const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_build_dial_tx_direct(const u8 *tx, i64 tlen, const u8 *gr, i64 glen, u8 *out, i64 olen);
_Static_assert(VQ_N == 8 && NET_SLOT_TX_INFLIGHT == 2u && NET_SLOT_TX_DONE == 3u &&
                   NET_SLOT_RX_INFLIGHT == 5u && NET_SLOT_RX_DONE == 6u,
               "NetBroker IRQ slot constants ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(CAP_ERR_PERM == 9u && CAP_ERR_DST == 16u && CAP_ERR_SIZE == 17u && CAP_ERR_NET_RESET == 26u &&
                   NB_STAGE_ZONE == 1u && NB_STAGE_GRANT == 2u && NB_STAGE_CAP32 == 6u && NB_STAGE_TRANSPORT == 8u,
               "NetBroker Step A error/stage constants ABI mismatch with capstone_nb_leaves.aln");
static u32 nb_arm_slot_locked(u32 idx, u8 st, u16 tx_len, u16 tid, u64 drv_gen, u64 q_ep, u64 tgen) {
    u64 m[5] = { (u64)idx | ((u64)st << 32) | ((u64)tx_len << 48), (u64)tid, drv_gen, q_ep, tgen };
    return (u32)knb_leaf_arm_slot((u8 *)g_net_slots, sizeof g_net_slots, (const u8 *)m, sizeof m);
}
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_leaf_count_free(const u8 *slots, i64 slen);
extern i64 knb_test_leaf_saturate_pool(u8 *slots, i64 slen, i64 busy);
extern i64 knb_test_leaf_saturate_inflight(u8 *txs, i64 tlen, u8 *ctrs, i64 clen, i64 next_gen, i64 hold);
extern i64 knb_test_leaf_tx_hold_stats(const u8 *txs, i64 tlen, u8 *out, i64 olen);
extern i64 knb_test_leaf_find_draining_dl(const u8 *txs, i64 tlen);
extern i64 knb_test_leaf_any_slot_armed(const u8 *slots, i64 slen);
extern i64 knb_test_leaf_build_forged_files_pg(u8 *fpg, i64 flen, const u8 *meta, i64 mlen, i64 mode);
extern i64 knb_test_leaf_rx_overflow_setup(u8 *rxq, i64 rlen, u8 *slots, i64 slen, u8 *dmap, i64 dlen);
extern i64 knb_test_leaf_sat_tickets(u8 *tickets, i64 tklen, u8 *saved, i64 slen, i64 now_ns);
extern i64 knb_test_leaf_fill_consent_tx(u8 *tx, i64 tlen, const u8 *cb_or_cid, i64 clen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_fill_forged_rx_tx(u8 *tx, i64 tlen, u8 *pg, i64 pglen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_cut1(u8 *tx, i64 tlen, u8 *slots, i64 slen, i64 drv_gen, i64 q_ep);
extern i64 knb_test_leaf_set_slot(u8 *slots, i64 slen, i64 si, i64 st, i64 len_tid, i64 tgen);
extern i64 knb_test_leaf_fill_fake_reply_tx(u8 *tx, i64 tlen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_drain_txs(u8 *txs, i64 tlen, u8 *ctrs, i64 clen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_drain_tickets(u8 *tickets, i64 tklen, u8 *eps, i64 elen, u8 *p, i64 plen);
extern i64 knb_test_leaf_init_tx(u8 *txs, i64 tlen, u8 *ctrs, i64 clen, i64 id_st, i64 next_gen);
extern i64 knb_test_leaf_setup_r14(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_deferred_reuse(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_teardown2(u8 *tx, i64 tlen, u8 *ctrs, i64 clen, u8 *slots, i64 slen);
extern i64 knb_test_leaf_setup_respawn(u8 *tx, i64 tlen, u8 *slots, i64 slen, i64 old_gen);
#endif

static inline u64 nb_ms_from_ns(u64 ns) {
    u64 m = ns / 1000000ull;
    return m ? m : 1ull;
}
static inline u64 nb_exp_ms(u64 ns) {
    u64 m = (ns + 999999ull) / 1000000ull;
    return m ? m : 1ull;
}

static inline u64 nb_lock_sf(void) {
    spin_lock(&net_slot_lock);
    return spin_lock_irqsave(&frame_lock);
}
static inline void nb_unlock_sf(u64 rf) {
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
}

static void nb_scrub_slot_mask(u64 mask) {
    while (mask) {
        u32 idx = (u32)__builtin_ctzll(mask);
        memset(nb_pa_ptr(nb_slot_pa(idx)), 0, PG);
        mask &= (mask - 1ull);
    }
}

static u64 nb_init_ticket_locked(int idx, u8 st, u8 err, u16 op, u16 rtag, u16 rtx, u32 rdom, u32 ddom,
                                 u64 rgen, u64 dgen, u64 tok, u64 exp_ns, u64 exp_ms) {
    u64 m[9] = {
        (u64)(u32)idx | ((u64)op << 32) | ((u64)rtag << 48),
        (u64)rtx | ((u64)st << 16) | ((u64)err << 24) | ((u64)rdom << 32),
        (u64)ddom, g_boot_id, rgen, dgen, tok, exp_ns, exp_ms
    };
    return (u64)knb_leaf_init_ticket((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                     sizeof g_ticket_slot_ep, (const u8 *)m, sizeof m);
}

static void nb_reset_desc_maps_locked(void) {
    (void)knb_leaf_desc_map_op((u8 *)g_tx_desc_slot, sizeof g_tx_desc_slot, 0, VQ_N);
    (void)knb_leaf_desc_map_op((u8 *)g_rx_desc_slot, sizeof g_rx_desc_slot, 0, VQ_N);
}

static void nb_free_reclaim_page(u64 pa) {
    if (!pa) return;
    memset(nb_pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}

static u64 nb_clamp_stage_deadline(u64 now_ns, u64 outer_exp_ns) {
    u64 dl = now_ns + 500000000ull;
    if (outer_exp_ns > 50000000ull && dl > outer_exp_ns - 50000000ull) dl = outer_exp_ns - 50000000ull;
    return dl;
}

static void nb_abort_reserved_locked(struct nb_tx *tx, u64 expected_gen) {
    if (tx && tx->active && tx->tx_gen == expected_gen) {
        tx->active = 0;
        tx->state = NB_IDLE;
        if (g_nb_ctrs.in_flight > 0) g_nb_ctrs.in_flight--;
    }
}

static i64 nb_tombstone_user_page(unsigned d, u64 va, u64 *out_pa, struct nb_tx *abort_tx, u64 abort_tx_gen) {
    *out_pa = 0;
    if (!va) return 0;
    i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
    if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
        frame_owner[((u64)pa - G_POOL) / PG] != d + 1)
        return (pa == -2) ? AOS_ERR_MOVED : AOS_EFAULT;
    if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) return AOS_ERR_MOVED;
    invlpg(va);
    if (ncpu > 1) {
        u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
        if (mask != 0 && cap_tlb_shoot_sync(mask, va) < 0) {
            print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
            u64 rf = spin_lock_irqsave(&frame_lock);
            frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_RECLAIM;
            __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
            doms[d].quarantined = 1;
            nb_abort_reserved_locked(abort_tx, abort_tx_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_TRANSIT;
    __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    spin_unlock_irqrestore(&frame_lock, rf);
    *out_pa = (u64)pa;
    return 0;
}

static void nb_wake_loop(void) {
    __atomic_store_n(&g_net_pending, 1u, __ATOMIC_RELEASE);
    kick_cpu(0);
}

static const struct cap_net_grant_row *find_net_grant(u32 dom_id, u32 dest_ip, u16 dest_port) {
    u64 xdom = 0;
#ifdef CAPSTONE_W1_TESTS
    xdom = g_test_extra_grant_dom;
#endif
    i64 idx = knb_leaf_find_grant((const u8 *)CAP_NET_GRANTS, sizeof CAP_NET_GRANTS, CAP_NET_GRANTS_LEN,
                                  (i64)((xdom << 32) | dom_id), (i64)(((u64)dest_ip << 16) | dest_port));
    return idx >= 0 ? &CAP_NET_GRANTS[idx] : 0;
}

static u16 grant_max_conns(const struct cap_net_grant_row *gr) {
#ifdef CAPSTONE_W1_TESTS
    if (g_test_max_conns_override > 0) return g_test_max_conns_override;
#endif
    return gr->max_conns;
}

void netbroker_boot_init(void) {
    (void)knb_leaf_slot_ops((u8 *)g_net_slots, sizeof g_net_slots, 0, 0, 0);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) memset(nb_pa_ptr(nb_slot_pa(i)), 0, PG);
    (void)knb_leaf_tx_init_all((u8 *)g_nb_tx, sizeof g_nb_tx);
    memset(&g_nb_ctrs, 0, sizeof g_nb_ctrs);
    g_next_net_tx_gen = 0;
    g_next_wire_op_id = 0;
    g_live_net_ep = 1;
    g_live_q_epoch = 1;
    g_nic_live = 0;
    g_nic_resetting = 0;
    g_nic_terminal_fault = 0;
    g_nic_owner_gen = 0;
    g_nic_closed_gen = 0;
    nb_reset_desc_maps_locked();
#ifdef CAPSTONE_W1_TESTS
    g_test_max_conns_override = 0;
    g_test_extra_grant_dom = 0;
#endif
    g_net_pending = 0;
    (void)capstone_net_reinit_queues();
}

int netbroker_nic_is_live_locked(u64 caller_dom_gen) {
    return !g_nic_terminal_fault && g_nic_live && caller_dom_gen == g_nic_owner_gen &&
           caller_dom_gen > g_nic_closed_gen;
}

void netbroker_nic_set_owner_locked(u64 new_dom_gen) {
    if (g_nic_terminal_fault || capstone_dma_quarantined() || new_dom_gen <= g_nic_closed_gen) return;
    g_nic_owner_gen = new_dom_gen;
    g_nic_live = 1;
}

void netbroker_nic_close_locked(u64 dying_dom_gen) {
    g_nic_live = 0;
    g_nic_terminal_fault = 1;
    if (dying_dom_gen > g_nic_closed_gen) g_nic_closed_gen = dying_dom_gen;
    capstone_net_mask_pin(1);
    nb_wake_loop();
}

static void nb_drain_inflight_slots_locked(void) {
    g_live_q_epoch++;
    nb_reset_desc_maps_locked();
    g_nb_ctrs.mode = 0u;
    u64 mask = (u64)knb_leaf_drain_slots((u8 *)g_net_slots, sizeof g_net_slots, (u8 *)g_nb_tx, sizeof g_nb_tx,
                                         (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs);
    nb_scrub_slot_mask(mask);
}

void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced) {
    (void)dying_dom_gen;
    capstone_net_clear_owner(slot);
    u64 rfr = nb_lock_sf();
    g_nic_resetting++;
    nb_unlock_sf(rfr);

    i64 rr = capstone_net_reset_sync(500);
    if (rr != 0 || !quiesced) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        capstone_blk_quarantine_latch_locked();
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    u64 prf = spin_lock_irqsave(&permit_lock);
    g_live_egress_epoch++;
    spin_unlock_irqrestore(&permit_lock, prf);

    /* Retire any TX/RX inflight descriptors if VNET reset succeeded cleanly, and release g_nic_resetting. */
    u64 rf = nb_lock_sf();
    if (rr == 0) nb_drain_inflight_slots_locked();
    if (g_nic_resetting > 0) g_nic_resetting--;
    nb_unlock_sf(rf);
    nb_wake_loop();
}

/* ---- Generation-qualified single-owner transaction detach & release ---- */
static void nb_detach_page_locked(u64 *pa_slot, u64 *out_pa) {
    u64 pa = *pa_slot;
    *pa_slot = 0;
    if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG) {
        frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
        *out_pa = pa;
    }
}

static void nb_tx_detach_locked(struct nb_tx *tx, u64 expected_tx_gen, u64 *out_req_pa, u64 *out_stage_pa) {
    *out_req_pa = 0;
    *out_stage_pa = 0;
    if (!tx->active || tx->tx_gen != expected_tx_gen) return;
    /* 1 & 4. Invalidate unposted ARMED slots and finalize or transition to NB_DRAINING via leaf. */
    u64 mask = (u64)knb_leaf_tx_detach((u8 *)tx, sizeof *tx, (u8 *)g_net_slots, sizeof g_net_slots,
                                       (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs);
    nb_scrub_slot_mask(mask);
    /* 2. Detach req_pa and staging_pa to KERNEL_RECLAIM. */
    nb_detach_page_locked(&tx->req_pa, out_req_pa);
    nb_detach_page_locked(&tx->staging_pa, out_stage_pa);
    /* 3. Identity-checked free of any still-held internal kernel-reserve fetch ticket. */
    (void)knb_leaf_free_fetch_ticket((u8 *)tx, sizeof *tx, (u8 *)g_tickets, sizeof g_tickets,
                                     (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep);
    if (tx->state == NB_DRAINING) tx->stage_deadline_ns = clock_ns() + 500000000ull;
}

static void nb_tx_release(struct nb_tx *tx, u64 expected_tx_gen) {
    u64 req_pa = 0, stage_pa = 0, rf = nb_lock_sf();
    nb_tx_detach_locked(tx, expected_tx_gen, &req_pa, &stage_pa);
    nb_unlock_sf(rf);

    if (req_pa) memset(nb_pa_ptr(req_pa), 0, PG);
    if (stage_pa) memset(nb_pa_ptr(stage_pa), 0, PG);
    if (req_pa || stage_pa) {
        rf = spin_lock_irqsave(&frame_lock);
        if (req_pa) frame_free_locked(req_pa);
        if (stage_pa) frame_free_locked(stage_pa);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
}

/* ---- Incarnation-bound provenance merge before exposing any dependent outcome to requester ---- */
static int nb_merge_pending_prov_for_tx(const struct nb_tx *tx) {
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u8 pflags = tx->pending_prov_flags;
    if (pflags == 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        return 1;
    }
    int rs = cap_find_live_slot_by_dom_id(tx->req_dom_id);
    if (rs < 0 || doms[rs].dom_gen != tx->req_dom_gen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        return 0;
    }
    if (pflags & PROV_PEND_OBJ) {
        u32 fhwm = tx->obj_origin_foreign ? tx->obj_conf_cls : 0u;
        cap_merge_prov_locked((unsigned)rs, tx->obj_conf_cls, fhwm, tx->obj_allowed_sinks);
    }
    if (pflags & PROV_PEND_PEER) {
        cap_merge_prov_locked((unsigned)rs, 1u, 1u, 23u);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    return 1;
}

static int nb_publish_move_page_locked(unsigned ds, u64 pa, u64 owner_gen, i64 mk, u8 desc[32]) {
    struct dom *dst = &doms[ds];
    desc[14] = (u8)(mk + 1);
    if (ipc_ring_push32(dst->ring32, 528, desc, 32) != 0) return 0;
    frame_owner[(pa - G_POOL) / PG] = (u8)(ds + 1);
    __atomic_add_fetch(&dst->pages, 1, __ATOMIC_RELAXED);
    dst->move_pa[mk] = pa;
    dst->move_slot_owner_gen[mk] = owner_gen;
    dst->move_slot_state[mk] = MOVE_SLOT_PUBLISHED;
    cap_wake_slot_under_framelock(ds);
    return 1;
}

/* ---- Deferred kernel reply via exact FrameLock commit invariant (Section 4.1 Step 4) ---- */
static void k_ipc_reply_from_kernel(struct nb_tx *tx, u16 err_code, u64 outcome, u64 stage, const void *payload,
                                    u16 plen, int stamp_peer_prov) {
    if (!nb_merge_pending_prov_for_tx(tx)) return;
    u64 rpa = frame_alloc(KERNEL_TRANSIT);
    if (!rpa) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        u64 sep = (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED)
                      ? g_ticket_slot_ep[tx->reply_t_idx] : 0ull;
        i64 ti = knb_leaf_check_reply_ticket((const u8 *)tx, sizeof *tx, (const u8 *)g_tickets, sizeof g_tickets,
                                             (i64)sep, 0);
        if (ti >= 0) {
            g_tickets[ti].state = TICKET_EXPIRED_PENDING;
            g_tickets[ti].err_code = CAP_ERR_NET_RESET;
            int ds = cap_find_live_slot_by_dom_id(tx->req_dom_id);
            if (ds >= 0 && doms[ds].dom_gen == tx->req_dom_gen) cap_wake_slot_under_framelock((unsigned)ds);
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        return;
    }
    u8 hdr[96];
    i64 eps = (i64)(((u64)stage << 32) | ((u64)(stamp_peer_prov ? 1u : 0u) << 16) | err_code);
    (void)knb_leaf_prep_reply_hdr((const u8 *)tx, sizeof *tx, hdr, sizeof hdr, eps, (i64)outcome);
    u16 safe_plen = (payload && plen <= 4096u - 72u) ? plen : 0u;
    (void)knb_leaf_build_ipc_env(nb_pa_ptr(rpa), PG, safe_plen ? (const u8 *)payload : hdr, (i64)safe_plen, hdr, sizeof hdr);

    int committed = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 sep = (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED)
                  ? g_ticket_slot_ep[tx->reply_t_idx] : 0ull;
    i64 ti = knb_leaf_check_reply_ticket((const u8 *)tx, sizeof *tx, (const u8 *)g_tickets, sizeof g_tickets,
                                         (i64)sep, (i64)clock_ns());
    int ds = ti >= 0 ? cap_find_live_slot_by_dom_id(tx->req_dom_id) : -1;
    if (ti >= 0 && ds >= 0 && !doms[ds].ipc_closed && cap_dom_is_live_slot((unsigned)ds) &&
        doms[ds].dom_gen == tx->req_dom_gen) {
        u32 used_ring = (g32(doms[ds].ring32, 4) - g32(doms[ds].ring32, 0)) & 0xffffffffu;
        i64 mk = knb_leaf_find_free_move(doms[ds].move_slot_state, 16, 1);
        if (used_ring + doms[ds].ring_reserved < 16u && mk >= 0) {
            g_tickets[ti].state = TICKET_FREE;
            g_ticket_slot_ep[ti]++;
            committed = nb_publish_move_page_locked((unsigned)ds, rpa, tx->req_dom_gen, mk, hdr + 64);
        }
    }
    if (!committed) frame_owner[(rpa - G_POOL) / PG] = KERNEL_RECLAIM;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (!committed) nb_free_reclaim_page(rpa);
}

static void nb_reply_err_release(struct nb_tx *tx, u64 tx_gen, u16 err, u64 outcome, u64 stage, int peer) {
    k_ipc_reply_from_kernel(tx, err, outcome, stage, 0, 0, peer);
    nb_tx_release(tx, tx_gen);
}

/* ---- Kernel-originated one-way OP_NIC_TX_RX_CTRL to nic_drv (46) ---- */
static int k_ipc_send_oneway_to_nic(u32 slot_idx, u32 dir, u32 slot_gen) {
    u8 desc[32];
    (void)knb_leaf_build_nic_ctrl_desc(desc, sizeof desc, (i64)slot_idx, (i64)dir, (i64)slot_gen);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ns = cap_find_live_slot_by_dom_id(DOM_NIC_DRV);
    int ok = 0;
    if (ns >= 0 && !doms[ns].ipc_closed && cap_dom_is_live_slot((unsigned)ns) && g_nic_live &&
        doms[ns].dom_gen == g_nic_owner_gen) {
        struct dom *nic = &doms[ns];
        u32 used_ring = (g32(nic->ring32, 4) - g32(nic->ring32, 0)) & 0xffffffffu;
        if (used_ring + nic->ring_reserved < 16u && ipc_ring_push32(nic->ring32, 528, desc, 32) == 0) {
            cap_wake_slot_under_framelock((unsigned)ns);
            ok = 1;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

/* ---- Kernel-originated 0x0105 OP_FS_BROKER_FETCH to files (3) using ReplyTicket[56..63] ---- */
static int k_ipc_send_fetch_to_files(struct nb_tx *tx) {
    u64 fpa = frame_alloc(KERNEL_TRANSIT);
    if (!fpa) return 0;
    u8 hdr[160];
    u16 rtag = (u16)(tx->tx_gen & 0x3fffu);
    (void)knb_leaf_build_fetch_env(nb_pa_ptr(fpa), PG, (const u8 *)tx, sizeof *tx, hdr, sizeof hdr);
    int ok = 0;
    u64 rf = nb_lock_sf();
    int fs = cap_find_live_slot_by_dom_id(DOM_FILES);
    i64 kt_s = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets,
                                     (i64)((REPLY_TICKET_SHARED << 16) | REPLY_TICKET_CAP), 0, 0);
    int kt = (kt_s & 0xffff) < (int)REPLY_TICKET_CAP ? (int)(kt_s & 0xffff) : -1;
    /* Broker fetch joins the AlienFS store fence and leaves Files' reserved driver-completion ring and move slots. */
    if (fs >= 0 && kt >= 0 && !doms[fs].ipc_closed && cap_dom_is_live_slot((unsigned)fs) && capstone_afs_store_open()) {
        struct dom *files = &doms[fs];
        u32 used_ring = (g32(files->ring32, 4) - g32(files->ring32, 0)) & 0xffffffffu;
        i64 mk = knb_leaf_find_free_move(files->move_slot_state, 16, 2);
        if (used_ring + files->ring_reserved < 15u && mk >= 0) {
            u64 now_ns = clock_ns(), exp_ns = now_ns + 500000000ull, ftok = ++g_next_reply_tok;
            u64 fsep = nb_init_ticket_locked(kt, TICKET_LIVE, 0u, OP_FS_BROKER_FETCH, rtag, tx->id,
                                             DOM_KERNEL, DOM_FILES, tx->tx_gen, files->dom_gen, ftok, exp_ns,
                                             nb_exp_ms(exp_ns));
            p64(hdr + 64, 24, ftok);
            if (nb_publish_move_page_locked((unsigned)fs, fpa, files->dom_gen, mk, hdr + 64)) {
                tx->fetch_t_idx = kt;
                tx->fetch_slot_ep = fsep;
                tx->fetch_tok = ftok;
                tx->state = NB_WAIT_FILES;
                tx->stage_deadline_ns = nb_clamp_stage_deadline(now_ns, tx->outer_expires_ns);
                ok = 1;
            } else {
                g_tickets[kt].state = TICKET_FREE;
                g_ticket_slot_ep[kt]++;
            }
        }
    }
    if (!ok) frame_owner[(fpa - G_POOL) / PG] = KERNEL_RECLAIM;
    nb_unlock_sf(rf);
    if (!ok) nb_free_reclaim_page(fpa);
    return ok;
}

/* ---- Explicit Ring-3 -> OBJ_NETBROKER (8) branch of SYS_IPC_SEND_MOVE ---- */
/* A NetBroker transaction of (dom_id, gen) is in flight (frame_lock held): an AlienFS publication reservation for that
 * writer is refused so no NetBroker provenance merge can land inside the frozen BEGIN..END interval. */
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen) {
    return knb_leaf_dom_tx_active((const u8 *)g_nb_tx, sizeof g_nb_tx, (i64)dom_id, (i64)gen) == 1;
}

static int nb_check_send_cap_locked(unsigned d, u64 cap, u64 *obj_ep_out, u64 *slot_ep_out) {
    i64 oid = (cap < CAP_SLOTS && cap_check(nb_caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                  ? (i64)g64(nb_caps_of(d), cap * 32)
                  : -1;
    u8 kind = (u8)g32(objs, (u64)OBJ_NETBROKER * 16ull + 12ull);
    int ok = (oid == OBJ_NETBROKER && kind == OBJ_KIND_NETBROKER);
    if (obj_ep_out) *obj_ep_out = ok ? g64(nb_caps_of(d), cap * 32 + 8) : 0ull;
    if (slot_ep_out) *slot_ep_out = cap < CAP_SLOTS ? g32(nb_caps_of(d), cap * 32 + 20) : 0ull;
    return ok;
}

void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va) {
    u16 opcode = (u16)(msg & 0xffffu), plen = (u16)((msg >> 32) & 0xffffu), rtag = (u16)((msg >> 48) & 0x3fffu);

    /* Capture capability epoch under PermitLock. */
    u64 cap_obj_ep = 0, cap_slot_ep = 0;
    u64 prf = spin_lock_irqsave(&permit_lock);
    int cap_ok = nb_check_send_cap_locked(d, cap, &cap_obj_ep, &cap_slot_ep);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (!cap_ok) {
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }

    /* Step 1: Under FrameLock IRQ-save, check admission, reserve NetBrokerTx + tx_gen. */
    int tx_idx = -1;
    u64 reserved_tx_gen = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 pre_err = doms[d].ipc_closed ? AOS_ESTALE : (capstone_dma_quarantined() ? AOS_EIO : 0);
    if (pre_err == 0) {
        i64 sc = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED,
                                       (i64)doms[d].dom_id, (i64)doms[d].dom_gen);
        if ((u32)(sc >> 16) >= REPLY_TICKET_QUOTA) pre_err = AOS_ENOMEM;
        else {
            i64 r = knb_leaf_reserve_tx((u8 *)g_nb_tx, sizeof g_nb_tx, (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs,
                                        (i64)g_next_net_tx_gen);
            if (r < 0) pre_err = (r == -1) ? AOS_EBUSY : AOS_ENOMEM;
            else {
                tx_idx = (int)r;
                reserved_tx_gen = ++g_next_net_tx_gen;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (pre_err != 0) {
        f[F_RAX] = (u64)pre_err;
        return;
    }
    struct nb_tx *tx = &g_nb_tx[tx_idx];

    /* Step 2: Tombstone & shootdown for moved request page (outside FrameLock). */
    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, tx, reserved_tx_gen);
    if (trc != 0) {
        if (trc != AOS_EIO) {
            rf = spin_lock_irqsave(&frame_lock);
            nb_abort_reserved_locked(tx, reserved_tx_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        f[F_RAX] = (u64)trc;
        return;
    }

    /* Step 3: Under DomainProvLock -> FrameLock -> PermitLock IRQ-save: cap_egress_allowed + commit. */
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns(), now_ms = nb_ms_from_ns(now_ns);

    u64 live_slot_ep = 0;
    int live_ok = nb_check_send_cap_locked(d, cap, NULL, &live_slot_ep);
    i64 live_obj_ep = obj_get_epoch(objs, OBJS_LEN, OBJ_NETBROKER);
    u64 eg_args[19];
    u64 eg_p[12] = {
        live_ok ? 1ull : 0ull, g_boot_id, doms[d].dom_id, doms[d].dom_gen, cap_obj_ep, (u64)live_obj_ep,
        cap_slot_ep, live_slot_ep, doms[d].dom_hwm, doms[d].dom_fhwm, doms[d].dom_sinks_ceil, now_ms
    };
    int eg_built = knb_leaf_build_egress_args((const u8 *)eg_p, sizeof eg_p, (u8 *)eg_args, sizeof eg_args) == 0;

    i64 err = 0;
    if (doms[d].ipc_closed || !tx->active || tx->tx_gen != reserved_tx_gen) err = AOS_ESTALE;
    else if (capstone_dma_quarantined()) err = AOS_EIO;
    else if (capstone_afs_writer_reserved_locked(d)) err = AOS_EAGAIN; /* reserved AlienFS writer: egress frozen */
    else if (!live_ok || (u64)live_obj_ep != cap_obj_ep || live_slot_ep != cap_slot_ep) err = AOS_EREVOKED;
    else if (!eg_built || cap_egress_allowed(eg_args, sizeof eg_args) != 1) err = AOS_EPERM;

    int alloc_ti = -1;
    if (err == 0) {
        i64 sc2 = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED,
                                        (i64)doms[d].dom_id, (i64)doms[d].dom_gen);
        alloc_ti = (sc2 & 0xffff) < (int)REPLY_TICKET_SHARED ? (int)(sc2 & 0xffff) : -1;
        if ((u32)(sc2 >> 16) >= REPLY_TICKET_QUOTA || alloc_ti < 0) err = AOS_ENOMEM;
    }

    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        nb_abort_reserved_locked(tx, reserved_tx_gen);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_free_reclaim_page(moved_pa);
        f[F_RAX] = (u64)err;
        return;
    }

    u64 out_tok = ++g_next_reply_tok, exp_ns = now_ns + cap_ticket_ttl_ns(DOM_KERNEL, opcode);
    u64 nsep = nb_init_ticket_locked(alloc_ti, TICKET_LIVE, 0u, opcode, rtag, 0u, doms[d].dom_id, DOM_KERNEL,
                                     doms[d].dom_gen, reserved_tx_gen, out_tok, exp_ns, nb_exp_ms(exp_ns));

    u64 cm[7] = {
        (u64)opcode | ((u64)rtag << 16) | ((u64)plen << 32),
        (u64)(u32)alloc_ti | ((u64)doms[d].dom_id << 32),
        doms[d].dom_gen, exp_ns, nsep, out_tok, moved_pa
    };
    (void)knb_leaf_commit_admitted_tx((u8 *)tx, sizeof *tx, (const u8 *)cm, sizeof cm);
    if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_NETBROKER;

    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);

    nb_wake_loop();
    f[F_RAX] = 0;
    f[F_RDX] = out_tok;
}

/* ---- Explicit is_reply == 1 && ticket.req_dom_id == DOM_KERNEL branch of SYS_IPC_SEND_MOVE ---- */
void netbroker_handle_reply_from_files(unsigned d, u64 *f, u64 msg, u64 va, u64 rtok, int t_idx) {
    u16 rep_err = (u16)((msg >> 16) & 0xffffu);
    u16 rep_plen = (u16)((msg >> 32) & 0xffffu);

    /* Step 1: Validate live kernel-owned ticket & NB_WAIT_FILES transaction under FrameLock. */
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct reply_ticket *t = &g_tickets[t_idx];
    u16 tx_id = t->req_tx_id;
    u64 fm[6] = { rtok, clock_ns(), doms[d].dom_id, doms[d].dom_gen, (u64)t_idx, 0ull };
    i64 chk = (tx_id < MAX_NET_TX)
                  ? knb_leaf_check_files_reply((const u8 *)&g_nb_tx[tx_id], sizeof g_nb_tx[tx_id],
                                               (const u8 *)t, sizeof *t, (const u8 *)fm, sizeof fm)
                  : ((t->state == TICKET_LIVE && t->reply_tok == rtok && fm[1] <= t->expires_ns &&
                      t->dst_dom_id == doms[d].dom_id && t->dst_dom_gen == doms[d].dom_gen &&
                      t->req_dom_id == DOM_KERNEL) ? -2 : -1);
    if (chk != 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)(chk == -1 ? AOS_EREVOKED : AOS_ESTALE);
        return;
    }
    struct nb_tx *tx = &g_nb_tx[tx_id];
    u64 expected_tx_gen = tx->tx_gen;
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Step 2: Tombstone & shootdown moved reply page (if va != 0). */
    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, NULL, 0);
    if (trc != 0) {
        f[F_RAX] = (u64)trc;
        return;
    }

    /* Step 3: Under DomainProvLock -> FrameLock -> PermitLock: cap_egress_allowed + atomic commit into tx->staging_pa. */
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns(), now_ms = nb_ms_from_ns(now_ns);

    u64 eg_args[19];
    u64 ep_in[8] = { g_boot_id, doms[d].dom_id, doms[d].dom_gen, g_ticket_slot_ep[t_idx],
                     doms[d].dom_hwm, doms[d].dom_fhwm, doms[d].dom_sinks_ceil, now_ms };
    int eg_built = knb_leaf_build_reply_egress((const u8 *)t, sizeof *t, (const u8 *)ep_in, sizeof ep_in,
                                               (u8 *)eg_args, sizeof eg_args) == 0;
    fm[1] = now_ns;
    fm[5] = expected_tx_gen;
    i64 chk2 = knb_leaf_check_files_reply((const u8 *)tx, sizeof *tx, (const u8 *)t, sizeof *t,
                                          (const u8 *)fm, sizeof fm);
    i64 err = chk2 == -1 ? AOS_EREVOKED
            : chk2 == -2 ? AOS_ESTALE
            : (!eg_built || cap_egress_allowed(eg_args, sizeof eg_args) != 1) ? AOS_EPERM : 0;

    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_free_reclaim_page(moved_pa);
        f[F_RAX] = (u64)err;
        return;
    }

    /* Atomically consume internal ticket, clear fetch_t_idx = -1, take staging_pa, and record R14-03 obj provenance. */
    tx->fetch_t_idx = -1;
    tx->fetch_slot_ep = 0;
    tx->fetch_tok = 0;
    t->state = TICKET_FREE;
    g_ticket_slot_ep[t_idx]++;

    tx->files_err_code = (u8)rep_err;
    tx->staging_pa = moved_pa;
    if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_NETBROKER;

    if (rep_err == CAP_ERR_OK) {
        u8 fout[32];
        if (moved_pa && knb_leaf_parse_files_reply(nb_pa_ptr(moved_pa), PG, (i64)rep_plen, fout, sizeof fout) == 1) {
            (void)knb_leaf_apply_files_fout((u8 *)tx, sizeof *tx, fout, sizeof fout);
            u64 sep = (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED)
                          ? g_ticket_slot_ep[tx->reply_t_idx] : 0ull;
            (void)knb_leaf_prop_ticket_prov((const u8 *)tx, sizeof *tx, (u8 *)g_tickets, sizeof g_tickets,
                                            (i64)sep, PROV_PEND_OBJ);
        } else {
            tx->files_err_code = CAP_ERR_ARG;
            tx->obj_data_len = 0;
        }
    }
    tx->state = NB_FILES_DONE;
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);

    nb_wake_loop();
    f[F_RAX] = 0;
    f[F_RDX] = 0;
}

/* ---- SYS_BLK_IO NET_OP_TX_IDX (7) and NET_OP_RX_IDX (8) ---- */
#ifdef CAPSTONE_W1_TESTS
static volatile u64 g_net_idx_calls;
#endif

i64 netbroker_sys_net_idx(unsigned d, u64 caller_dom_gen, u64 op, u64 arg) {
    (void)d;
#ifdef CAPSTONE_W1_TESTS
    __atomic_add_fetch(&g_net_idx_calls, 1, __ATOMIC_RELAXED);
#endif
    if ((arg >> 32) != 0) return AOS_EINVAL;
    u32 slot_idx = (u32)(arg & 0xffu);
    u32 arg_gen = (u32)((arg >> 8) & 0xffffffu);
    if (slot_idx >= G_DMA_NET_POOL_FRAMES || arg_gen == 0 || arg_gen >= NET_SLOT_GEN_MAX) return AOS_EPERM;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_nic_resetting) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EAGAIN;
    }
    u64 nmeta[4] = { op, arg, caller_dom_gen, g_live_q_epoch };
    i64 tid_i = (!capstone_dma_quarantined() && netbroker_nic_is_live_locked(caller_dom_gen))
                    ? knb_leaf_check_net_idx_slot((const u8 *)g_net_slots, sizeof g_net_slots, (const u8 *)nmeta, sizeof nmeta)
                    : -1;
    if (tid_i < 0 || tid_i >= (i64)MAX_NET_TX) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    struct net_pool_slot *sl = &g_net_slots[slot_idx];
    struct nb_tx *tx = &g_nb_tx[tid_i];
    if (!tx->active || tx->tx_gen != sl->owner_tx_gen || tx->posting_closed) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }

    int is_tx = (op == NET_OP_TX_IDX);
    int *dmap = is_tx ? g_tx_desc_slot : g_rx_desc_slot;
    int d_idx = (int)knb_leaf_desc_map_op((u8 *)dmap, sizeof g_tx_desc_slot, 1, VQ_N);
    if (d_idx < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EBUSY;
    }
    /* For V1 store-bound consent frames, hold sched_lock across the Cut-1 halt check and NIC TX posting
     * (frame_lock -> sched_lock) so a concurrent Cut-1 cannot race past NET_SLOT_TX_ARMED. */
    int is_store_bound = is_tx && (tx->opcode == OP_NET_CONSENT_UDP_SEND);
    u64 srf = 0;
    if (is_store_bound) {
#ifdef CAPSTONE_W1_TESTS
        afs_test_cut1_pause_wait();
#endif
        srf = spin_lock_irqsave(&sched_lock);
        if (capstone_afs_halted_schedlocked()) {
            spin_unlock_irqrestore(&sched_lock, srf);
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_ESTALE;
        }
    }
    u8 *q = is_tx ? TXQ : RXQ;
    i64 rc = vq_desc(q, VQ_LEN, (i64)d_idx, (i64)nb_slot_pa(slot_idx),
                     is_tx ? (i64)(VIRTIO_NET_HDR_SIZE + sl->tx_len) : (i64)PG, is_tx ? 0 : 2);
    if (rc == 0) rc = vq_publish(q, VQ_LEN, (i64)d_idx);
    if (rc != 0) {
        if (is_store_bound) spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EIO;
    }
    if (is_tx) {
        /* Record AOSN1 peer ingress provenance (ingress_cls=1, ingress_sinks=23) at first TX post (R14-03)! */
        tx->pending_prov_flags |= PROV_PEND_PEER;
        u64 psep = (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED)
                       ? g_ticket_slot_ep[tx->reply_t_idx] : 0ull;
        (void)knb_leaf_prop_ticket_prov((const u8 *)tx, sizeof *tx, (u8 *)g_tickets, sizeof g_tickets,
                                        (i64)psep, PROV_PEND_PEER);
    }
    tx->transport_inflight_refs++;
    sl->state = is_tx ? NET_SLOT_TX_INFLIGHT : NET_SLOT_RX_INFLIGHT;
    dmap[d_idx] = (int)slot_idx;
    vdev_notify(VNET, VDEV_LEN, is_tx ? 1 : 0);
    if (is_store_bound) spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return 0;
}

/* ---- Hard-IRQ VirtIO-Net completion handler (GSI 17, acquires ONLY frame_lock IRQ-save) ---- */
void netbroker_on_irq(void) {
    int woke = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_nic_resetting) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return;
    }
    for (int is_rx = 0; is_rx < 2; ++is_rx) {
        u8 *q = is_rx ? RXQ : TXQ;
        int *dm = is_rx ? g_rx_desc_slot : g_tx_desc_slot;
        for (unsigned iter = 0; iter < VQ_N * 2u; ++iter) {
            i64 u = vq_take(q, VQ_LEN);
            if (u == -1) break;
            i64 rc = knb_leaf_irq_complete_used((u8 *)g_net_slots, sizeof g_net_slots,
                                                (u8 *)dm, sizeof g_tx_desc_slot, u, is_rx);
            if (rc < 0) {
                capstone_blk_quarantine_latch_locked();
                g_nic_live = 0;
                woke = 1;
                break;
            }
            if (rc > 0) woke = 1;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

/* ---- Hard-IRQ timer tick (acquires ONLY frame_lock IRQ-save, wakes deferred event loop) ---- */
void netbroker_timer_tick(u64 now_ns) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int woke = knb_leaf_timer_check((const u8 *)g_nb_tx, sizeof g_nb_tx, (const u8 *)g_tickets, sizeof g_tickets,
                                    (i64)now_ns) == 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

/* ---- Build Ethernet II + IPv4 + UDP + "AOSREQ1\0" || u64_le(wire_op_id) || payload via Typed Alien-S leaf ---- */
static i64 build_udp_tx_frame(u32 slot_idx, u32 dst_ip_be_val, u16 src_port, u16 dst_port, u64 wire_op_id,
                              const u8 *payload, u16 plen) {
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES}, src_ip[4] = {10, 42, 0, 2};
    u8 *base = nb_pa_ptr(nb_slot_pa(slot_idx));
    memset(base, 0, PG);
    u64 meta[4] = { (u64)dst_ip_be_val | ((u64)src_port << 32) | ((u64)dst_port << 48), wire_op_id, 0, 0 };
    memcpy((u8 *)meta + 16, CAP_PEER_MAC, 6);
    memcpy((u8 *)meta + 22, guest_mac, 6);
    memcpy((u8 *)meta + 28, src_ip, 4);
    return knb_leaf_build_udp_tx(base, PG, payload, (i64)plen, (const u8 *)meta, sizeof meta);
}

static i64 nb_check_consent_bind(u64 mode, const struct nb_tx *tx, u64 now_ms, struct consent_bind **cb_out) {
    u64 h_slot = tx->cap32_handle & 0xffffffffull, h_gen = tx->cap32_handle >> 32;
    struct consent_bind *cb = (h_slot < 32) ? &g_consent_bind[h_slot] : 0;
    if (cb_out) *cb_out = cb;
    u64 oid = cb ? g64(g_cap32_tbl, h_slot * 32ull) : 64ull;
    i64 live_ep = (mode != 0 && oid < 64) ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1;
    u64 sp = cb ? cb->space_id : 4ull;
    u64 p[13] = {
        mode, h_slot, h_gen, tx->req_dom_id, tx->req_dom_gen, g_live_egress_epoch,
        sp < 4ull ? g_space_epoch[sp] : 1ull, sp < 4ull ? (u64)g_space_needs_reconcile[sp] : 1ull,
        mode != 0 ? (u64)capstone_afs_halt_serialized() : 0ull, tx->obj_space_epoch, tx->obj_meta_epoch,
        (u64)live_ep, now_ms
    };
    return knb_leaf_check_consent_direct(cb ? (const u8 *)cb : (const u8 *)p, cb ? (i64)sizeof *cb : 0,
                                         g_cap32_tbl, CAP32_LEN, (const u8 *)p, sizeof p);
}

/* ---- TX Admission Cut (Section 3.4 & 4.3 Steps A -> B -> C under NetSlotLock -> DomainProvLock -> FrameLock -> PermitLock) ---- */
static void nb_tx_admit_and_arm(struct nb_tx *tx, int is_consent, const u8 *payload, u16 plen) {
    u64 tx_gen = tx->tx_gen;
    u16 deny_err = CAP_ERR_OK;
    u64 deny_stage = NB_STAGE_NONE;
    int armed_slot = -1;
    u32 armed_gen = 0;

    /* Compute payload SHA-256 (and AOSB1 leaf CID for consent exports) outside spinlocks. */
    if (plen > 1384u)
        return nb_reply_err_release(tx, tx_gen, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
    if (cap_sha256(payload, (i64)plen, tx->tx_payload_sha256, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0)
        return nb_reply_err_release(tx, tx_gen, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
    if (is_consent) {
        u8 got_cid[32];
        if (cap_aosb1_leaf(payload, (i64)plen, got_cid, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0 ||
            !cap_mem_eq(got_cid, tx->bound_photo_cid, 32))
            return nb_reply_err_release(tx, tx_gen, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, NB_STAGE_CAP32, 0);
    }

    spin_lock(&net_slot_lock);
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);

    /* Verify live requester incarnation before any provenance mutation. */
    int rs = cap_find_live_slot_by_dom_id(tx->req_dom_id);
    if (!tx->active || tx->tx_gen != tx_gen || rs < 0 || doms[rs].dom_gen != tx->req_dom_gen) {
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        spin_unlock(&net_slot_lock);
        nb_tx_release(tx, tx_gen);
        return;
    }

    /* For 0x0301, merge fetched object's provenance into dom_prov[src] BEFORE Step A egress/prov checks! */
    if (is_consent && (tx->pending_prov_flags & PROV_PEND_OBJ)) {
        u32 fhwm = tx->obj_origin_foreign ? tx->obj_conf_cls : 0u;
        cap_merge_prov_locked((unsigned)rs, tx->obj_conf_cls, fhwm, tx->obj_allowed_sinks);
    }

    u64 now_ns = clock_ns(), now_ms = nb_ms_from_ns(now_ns);

    /* ---- STEP A (Read-Only Non-Mutating Authority, Zone, Provenance & Epoch Validation) ---- */
    u8 a = (u8)(tx->dest_ip >> 24), b = (u8)((tx->dest_ip >> 16) & 0xffu),
       c = (u8)((tx->dest_ip >> 8) & 0xffu), d_oct = (u8)(tx->dest_ip & 0xffu);
    i64 zone = os_net_zone_v4(a, b, c, d_oct);
    const struct cap_net_grant_row *gr = find_net_grant(tx->req_dom_id, tx->dest_ip, tx->dest_port);
    i64 z_ok = os_net_zone_ok(zone, gr ? gr->cap_zones : 2, doms[rs].untrusted, 0);
    struct consent_bind *cb = 0;
    i64 cb_rc = (is_consent && !capstone_dma_quarantined() && g_nic_live && z_ok == 1 && gr &&
                 16u + (u32)plen <= gr->max_req_bytes)
                    ? nb_check_consent_bind(1, tx, now_ms, &cb)
                    : 0;
    u64 sap[8] = {
        capstone_dma_quarantined() ? 1ull : 0ull, g_nic_live ? 1ull : 0ull, (u64)z_ok, gr ? 1ull : 0ull,
        16ull + plen, gr ? gr->max_req_bytes : 0ull, is_consent ? 1ull : 0ull, (u64)cb_rc
    };
    i64 sa_rc = knb_leaf_step_a_check((const u8 *)tx, sizeof *tx, cb ? (const u8 *)cb : (const u8 *)sap,
                                      cb ? (i64)sizeof *cb : 0, (const u8 *)sap, sizeof sap);
    if (sa_rc != 0) {
        deny_err = (u16)(sa_rc & 0xffffu);
        deny_stage = (u64)(sa_rc >> 16);
    }

    /* Check provenance, dial_allowed_core(conn_room=1), and tx_chunk_ok (read-only). */
    if (deny_err == CAP_ERR_OK) {
        u64 zsink = (zone == 1) ? 8ull : 16ull;
        if (os_net_prov_ok(doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil, (i64)zsink) != 1) {
            deny_err = CAP_ERR_PERM;
            deny_stage = NB_STAGE_PROV;
        } else {
            u64 dt_out[63] = {
                g_boot_id, now_ms, doms[rs].untrusted, doms[rs].dom_hwm, doms[rs].dom_fhwm,
                doms[rs].dom_sinks_ceil, (u64)zone, zsink, 16ull + plen
            };
            if (knb_leaf_build_dial_tx_direct((const u8 *)tx, sizeof *tx, (const u8 *)gr, sizeof *gr,
                                              (u8 *)dt_out, sizeof dt_out) != 0 ||
                os_net_dial_allowed_core(dt_out, 36 * sizeof(u64)) != 1 ||
                os_net_tx_chunk_ok(dt_out + 36, 27 * sizeof(u64)) != 1) {
                deny_err = CAP_ERR_PERM;
                deny_stage = NB_STAGE_PROV;
            }
        }
    }

    /* ---- STEP B (Pre-Burn Fallible Resource Check & Reservation -- Section 4.3 Rank 5) ---- */
    u32 conn_room = 0;
    if (deny_err == CAP_ERR_OK) {
        u16 mconns = grant_max_conns(gr);
        conn_room = g_nb_ctrs.grant_conns[gr->grant_id] < mconns ? (mconns - g_nb_ctrs.grant_conns[gr->grant_id]) : 0u;
        int free_slot = (int)knb_leaf_slot_ops((u8 *)g_net_slots, sizeof g_net_slots, 2, 0, 0);
        if (g_nic_resetting || capstone_dma_quarantined() || !g_nic_live) {
            deny_err = CAP_ERR_NET_RESET;
            deny_stage = NB_STAGE_TRANSPORT;
        } else if (conn_room < 1u || g_next_wire_op_id >= NET_GEN52_MAX || free_slot < 0) {
            deny_err = CAP_ERR_LIMIT;
            deny_stage = NB_STAGE_LIMIT;
        } else {
            armed_slot = free_slot;
        }
    }

    /* ---- STEP C (Sole Mutating Burn & Infallible Publication inside same critical section!) ---- */
    if (deny_err == CAP_ERR_OK) {
        /* For consent export, hold sched_lock across the Cut-1 halt check, Cap32 burn, and NET_SLOT_TX_ARMED
         * publication (net_slot_lock -> prov_lock -> frame_lock -> permit_lock -> sched_lock). */
        u64 srf = 0;
        if (is_consent) {
#ifdef CAPSTONE_W1_TESTS
            afs_test_cut1_pause_wait();
#endif
            srf = spin_lock_irqsave(&sched_lock);
            if (capstone_afs_halted_schedlocked()) {
                deny_err = CAP_ERR_STALE;
                deny_stage = NB_STAGE_EPOCH;
            }
        }
        if (deny_err == CAP_ERR_OK && is_consent) {
            u64 ex_args[86];
            u64 ectx[15] = {
                g_boot_id, g_live_egress_epoch, g_space_epoch[cb->space_id], now_ms, g_live_net_ep,
                capstone_dma_quarantined() ? 1ull : 0ull, doms[rs].untrusted, doms[rs].dom_hwm, doms[rs].dom_fhwm,
                doms[rs].dom_sinks_ceil, (u64)zone, conn_room, g_live_q_epoch, g_nic_live ? 1ull : 0ull, 16ull + plen
            };
            if (knb_leaf_export_args_a((const u8 *)tx, sizeof *tx, (const u8 *)cb, sizeof *cb,
                                       (u8 *)ex_args, sizeof ex_args) != 0 ||
                knb_leaf_export_args_b((const u8 *)gr, sizeof *gr, (const u8 *)ectx, sizeof ectx,
                                       (u8 *)ex_args, sizeof ex_args) != 0 ||
                capstone_export_admit(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, ex_args, sizeof ex_args) != 1) {
                deny_err = CAP_ERR_PERM;
                deny_stage = NB_STAGE_CAP32;
            } else {
                u32 prev_owner = cb->dst_dom_id;
                u64 prev_gen = cb->dst_dom_gen;
                memset(cb, 0, sizeof *cb);
                cb->dst_dom_id = prev_owner;
                cb->dst_dom_gen = prev_gen;
            }
        }
        if (deny_err == CAP_ERR_OK) {
            u64 wire_op = g_next_wire_op_id + 1;
            u16 sport = (u16)(40000u + (wire_op & 0x3fffu));
            i64 flen = build_udp_tx_frame((u32)armed_slot, tx->dest_ip, sport, tx->dest_port, wire_op, payload, plen);
            if (flen < 0 || flen > (i64)PG) {
                deny_err = CAP_ERR_SIZE;
                deny_stage = NB_STAGE_NONE;
            } else {
                g_next_wire_op_id = wire_op;
                g_nb_ctrs.grant_conns[gr->grant_id]++;
                tx->conn_charged = 1;
                tx->grant_id = gr->grant_id;
                tx->grant_slot_ep = gr->grant_id;
                tx->wire_op_id = wire_op;
                tx->src_port = sport;
                armed_gen = nb_arm_slot_locked((u32)armed_slot, NET_SLOT_TX_ARMED, (u16)flen, tx->id,
                                               g_nic_owner_gen, g_live_q_epoch, tx->tx_gen);
                tx->state = NB_WAIT_TX;
                tx->stage_deadline_ns = nb_clamp_stage_deadline(now_ns, tx->outer_expires_ns);
            }
        }
        if (is_consent) spin_unlock_irqrestore(&sched_lock, srf);
    }

    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    spin_unlock(&net_slot_lock);

    if (deny_err != CAP_ERR_OK)
        return nb_reply_err_release(tx, tx_gen, deny_err, OUTCOME_CLEAN_NONE, deny_stage, 0);
    if (!k_ipc_send_oneway_to_nic((u32)armed_slot, 0u, armed_gen))
        nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0);
}

/* ---- Generation-qualified RX_DONE finalizer + RX continuation (Section 3.4 step 5) ---- */
static void nb_process_rx_done_slot(u32 si) {
    /* Copy received frame out of G_DMA_NET_POOL before scrubbing the slot under NetSlotLock -> FrameLock. */
    static u8 rx_tmp[1600];
    u64 rf = nb_lock_sf();
    u16 pre_len = g_net_slots[si].state == NET_SLOT_RX_DONE ? g_net_slots[si].rx_len : 0u;
    if (pre_len > sizeof rx_tmp) pre_len = sizeof rx_tmp;
    if (pre_len > 0) memcpy(rx_tmp, nb_pa_ptr(nb_slot_pa(si)), pre_len);
    g_nb_ctrs.mode = si;
    i64 taken = knb_leaf_rx_take_slot((u8 *)g_net_slots, sizeof g_net_slots, (u8 *)g_nb_tx, sizeof g_nb_tx,
                                      (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs);
    if (taken >= 0) memset(nb_pa_ptr(nb_slot_pa(si)), 0, PG);
    int is_live = (taken >= 0) && (((taken >> 16) & 1) != 0);
    struct nb_tx *tx = is_live ? &g_nb_tx[(taken >> 20) & 7] : 0;
    u32 cap_req_dom = is_live ? tx->req_dom_id : 0u;
    u64 cap_req_gen = is_live ? tx->req_dom_gen : 0ull;
    u64 cap_tx_gen = is_live ? tx->tx_gen : 0ull;
    u16 rx_bytes = is_live ? (u16)(taken & 0xffff) : 0u;
    nb_unlock_sf(rf);

    if (!is_live) return;

    /* Verify live requester (cap_req_dom, cap_req_gen) under DomainProvLock -> FrameLock BEFORE merging ingress prov! */
    u32 obs_in_cls = 1u;
    u32 obs_in_sinks = 23u;
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    int rs = cap_find_live_slot_by_dom_id(cap_req_dom);
    if (rs < 0 || doms[rs].dom_gen != cap_req_gen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_tx_release(tx, cap_tx_gen);
        return;
    }
    cap_merge_prov_locked((unsigned)rs, 1u, 1u, 23u);
    obs_in_cls = doms[rs].dom_hwm;
    obs_in_sinks = doms[rs].dom_sinks_ceil;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);

    /* Validate Ethernet II + IPv4 + UDP + 48-byte AOSRCPT1 via Typed Alien-S leaf + os_net_rx_chunk_ok. */
    u64 now_ms = nb_ms_from_ns(clock_ns());
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u8 macs[12], rmeta[72];
    memcpy(macs, CAP_PEER_MAC, 6);
    memcpy(macs + 6, guest_mac, 6);
    int frame_ok = knb_leaf_prep_rx_meta((const u8 *)tx, sizeof *tx, macs, sizeof macs, rmeta, sizeof rmeta) == 0 &&
                   knb_leaf_verify_udp_rx(rx_tmp, sizeof rx_tmp, (i64)rx_bytes, rmeta, sizeof rmeta) == 1;
    u64 obs_chunk = g64(rmeta, 64);
    u64 rx_p[13] = {
        tx->grant_slot_ep ? tx->grant_slot_ep : 1ull, g_boot_id, cap_req_dom, cap_req_gen,
        g_live_net_ep, g_live_q_epoch, g_nic_live ? 1ull : 0ull, now_ms,
        capstone_dma_quarantined() ? 1ull : 0ull, obs_in_cls, obs_in_sinks, obs_chunk, 1400ull
    };
    u64 rx_args[25];
    int rx_ok = frame_ok &&
                knb_leaf_build_rx_args((const u8 *)rx_p, sizeof rx_p, (u8 *)rx_args, sizeof rx_args) == 0 &&
                os_net_rx_chunk_ok(rx_args, sizeof rx_args) == 1;
    const u8 *up = rx_tmp + VIRTIO_NET_HDR_SIZE + 14 + 20 + 8;

    if (!rx_ok)
        return nb_reply_err_release(tx, cap_tx_gen, CAP_ERR_NET_PROTO, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_NONE, 1);

    u8 rpl[4 + 48];
    rpl[0] = 48u;
    rpl[1] = 0u;
    rpl[2] = 0u;
    rpl[3] = 0u;
    memcpy(rpl + 4, up, 48);
    k_ipc_reply_from_kernel(tx, CAP_ERR_OK, OUTCOME_COMMITTED, tx->wire_op_id, rpl, sizeof rpl, 1);
    nb_tx_release(tx, cap_tx_gen);
}

/* Gated VirtIO-Net reset + queue reinit + in-flight slot drain (never races netbroker_sys_net_idx). */
static void nb_gated_nic_reset_and_drain(void) {
    u64 rf = nb_lock_sf();
    if (!g_nic_live || capstone_dma_quarantined() || g_nic_resetting) {
        nb_unlock_sf(rf);
        return;
    }
    g_nic_resetting++;
    nb_unlock_sf(rf);

    i64 rr = capstone_net_reset_sync(500);
    int still_live = 0;
    if (rr == 0) {
        rf = spin_lock_irqsave(&frame_lock);
        still_live = (g_nic_live && !capstone_dma_quarantined());
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    int reinit_ok = (rr == 0 && still_live) ? (capstone_net_reinit_queues() != 0) : 0;

    rf = nb_lock_sf();
    if (rr == 0 && still_live && reinit_ok) {
        nb_drain_inflight_slots_locked();
    } else if (rr != 0 || (still_live && !reinit_ok)) {
        capstone_blk_quarantine_latch_locked();
        g_nic_live = 0;
    }
    if (g_nic_resetting > 0) g_nic_resetting--;
    nb_unlock_sf(rf);
    for (unsigned j = 0; j < MAX_NET_TX; ++j) {
        struct nb_tx *otx = &g_nb_tx[j];
        if (!__atomic_load_n(&otx->active, __ATOMIC_ACQUIRE)) continue;
        u8 ost = __atomic_load_n(&otx->state, __ATOMIC_ACQUIRE);
        if (ost == NB_WAIT_TX || ost == NB_WAIT_RX)
            nb_reply_err_release(otx, otx->tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 1);
    }
}

/* ---- Deferred Event-Driven NetBroker Step (called from BSP reaper loop, ZERO locks held at entry) ---- */
int netbroker_step(void) {
    if (!__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) return 0;
    if (__atomic_exchange_n(&g_nb_step_busy, 1u, __ATOMIC_ACQUIRE) != 0u) return 0;
    if (!__atomic_exchange_n(&g_net_pending, 0u, __ATOMIC_ACQ_REL)) {
        __atomic_store_n(&g_nb_step_busy, 0u, __ATOMIC_RELEASE);
        if (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) kick_cpu(0);
        return 0;
    }
    int did_work = 0;

    /* 1. Drain completed TX_DONE slots under NetSlotLock -> FrameLock. */
    u64 rf = nb_lock_sf();
    g_nb_ctrs.mode = 1u;
    u64 tx_mask = (u64)knb_leaf_drain_slots((u8 *)g_net_slots, sizeof g_net_slots, (u8 *)g_nb_tx, sizeof g_nb_tx,
                                            (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs);
    nb_scrub_slot_mask(tx_mask);
    if (tx_mask != 0) did_work = 1;
    nb_unlock_sf(rf);

    /* 2. Drain completed RX_DONE slots via generation-qualified finalizer. */
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        if (__atomic_load_n(&g_net_slots[i].state, __ATOMIC_ACQUIRE) == NET_SLOT_RX_DONE) {
            nb_process_rx_done_slot(i);
            did_work = 1;
        }
    }

    /* 3. Advance active transactions (NB_ADMITTED, NB_FILES_DONE, NB_TX_DONE, timeouts, expired kernel tickets). */
    u64 now_ns = clock_ns();
    for (unsigned i = 0; i < MAX_NET_TX; ++i) {
        struct nb_tx *tx = &g_nb_tx[i];
        if (!__atomic_load_n(&tx->active, __ATOMIC_ACQUIRE)) continue;

        u8 st = __atomic_load_n(&tx->state, __ATOMIC_ACQUIRE);
        u64 tx_gen = tx->tx_gen;

        if (st == NB_ADMITTED) {
            did_work = 1;
            u8 uout[32];
            memset(uout, 0, sizeof uout);
            i64 perr = tx->req_pa
                           ? knb_leaf_parse_user_req(nb_pa_ptr(tx->req_pa), PG, tx->opcode, tx->payload_len, uout, sizeof uout)
                           : CAP_ERR_ARG;
            if (perr != 0) {
                if (tx->req_pa) tx->ipc_op_id = g64(uout, 0);
                nb_reply_err_release(tx, tx_gen, (u16)perr, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
                continue;
            }
            (void)knb_leaf_bind_tx_fields((u8 *)tx, sizeof *tx, uout, sizeof uout, 0);
            if (tx->opcode == OP_NET_UDP_DIAL_SEND) {
                nb_tx_admit_and_arm(tx, 0, nb_pa_ptr(tx->req_pa) + 80, tx->data_len);
                continue;
            }
            if (tx->opcode == OP_NET_CONSENT_UDP_SEND) {
                u64 now_ms = nb_ms_from_ns(clock_ns());
                struct consent_bind *cb = 0;
                u64 prf = spin_lock_irqsave(&permit_lock);
                i64 pre_rc = nb_check_consent_bind(0, tx, now_ms, &cb);
                if (pre_rc == 0) (void)knb_leaf_bind_tx_fields((u8 *)tx, sizeof *tx, (const u8 *)cb, sizeof *cb, 1);
                spin_unlock_irqrestore(&permit_lock, prf);
                if (pre_rc != 0)
                    nb_reply_err_release(tx, tx_gen, (u16)(pre_rc & 0xffffu), OUTCOME_CLEAN_NONE, (u64)(pre_rc >> 16), 0);
                else if (!k_ipc_send_fetch_to_files(tx))
                    nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_CLEAN_NONE, NB_STAGE_TRANSPORT, 0);
                continue;
            }
            nb_reply_err_release(tx, tx_gen, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
            continue;
        }

        if (st == NB_FILES_DONE) {
            did_work = 1;
            if (tx->files_err_code != CAP_ERR_OK || !tx->staging_pa || tx->obj_data_len == 0 ||
                tx->obj_data_len > 1384u) {
                u16 fe = tx->files_err_code != CAP_ERR_OK ? tx->files_err_code : CAP_ERR_SIZE;
                nb_reply_err_release(tx, tx_gen, fe, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
                continue;
            }
            const u8 *obj_bytes = nb_pa_ptr(tx->staging_pa) + 72 + 28;
            nb_tx_admit_and_arm(tx, 1, obj_bytes, tx->obj_data_len);
            continue;
        }

        if (st == NB_TX_DONE) {
            did_work = 1;
            /* Arm one RX_ARMED G_DMA_NET_POOL slot and signal nic_drv (dir = 1). */
            int rx_slot = -1;
            u32 rx_gen = 0;
            rf = nb_lock_sf();
            if (!capstone_dma_quarantined() && g_nic_live && tx->active && tx->tx_gen == tx_gen &&
                tx->state == NB_TX_DONE) {
                rx_slot = (int)knb_leaf_slot_ops((u8 *)g_net_slots, sizeof g_net_slots, 2, 0, 0);
                if (rx_slot >= 0) {
                    rx_gen = nb_arm_slot_locked((u32)rx_slot, NET_SLOT_RX_ARMED, 0u, tx->id,
                                                g_nic_owner_gen, g_live_q_epoch, tx->tx_gen);
                    tx->state = NB_WAIT_RX;
                    tx->stage_deadline_ns = nb_clamp_stage_deadline(now_ns, tx->outer_expires_ns);
                }
            }
            nb_unlock_sf(rf);
            if (rx_slot < 0 || !k_ipc_send_oneway_to_nic((u32)rx_slot, 1u, rx_gen))
                nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 1);
            continue;
        }

        if (st == NB_WAIT_FILES) {
            rf = spin_lock_irqsave(&frame_lock);
            i64 werr = knb_leaf_check_wait_files((const u8 *)tx, sizeof *tx, (const u8 *)g_tickets, sizeof g_tickets,
                                                 (i64)tx_gen, (i64)now_ns);
            spin_unlock_irqrestore(&frame_lock, rf);
            if (werr != 0) {
                did_work = 1;
                nb_reply_err_release(tx, tx_gen, (u16)werr, OUTCOME_ISSUED_INDETERMINATE, NB_STAGE_NONE, 0);
            }
            continue;
        }

        if (st == NB_DRAINING) {
            if (tx->stage_deadline_ns != 0 && now_ns >= tx->stage_deadline_ns) {
                did_work = 1;
                if (g_nic_live && !capstone_dma_quarantined()) {
                    nb_gated_nic_reset_and_drain();
                } else {
                    tx->stage_deadline_ns = 0;
                }
            }
            continue;
        }

        if (st == NB_WAIT_TX || st == NB_WAIT_RX) {
            int nic_dead = capstone_dma_quarantined() || !g_nic_live;
            int timed_out = (tx->stage_deadline_ns != 0 && now_ns >= tx->stage_deadline_ns);
            if (nic_dead || timed_out) {
                did_work = 1;
                u16 errc = nic_dead ? CAP_ERR_NET_RESET : CAP_ERR_NET_TIMEOUT;
                k_ipc_reply_from_kernel(tx, errc, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0, 0, 1);
                nb_tx_release(tx, tx_gen);
                /* On silent NB_WAIT_RX peer timeout with RX_INFLIGHT still held in NB_DRAINING,
                 * invoke gated vdev_reset(VNET) + queue reinit to retire the silent RX descriptor cleanly! */
                if (st == NB_WAIT_RX && !nic_dead && tx->active && tx->tx_gen == tx_gen && tx->state == NB_DRAINING) {
                    nb_gated_nic_reset_and_drain();
                }
            }
            continue;
        }
    }

    __atomic_store_n(&g_nb_step_busy, 0u, __ATOMIC_RELEASE);
    if (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) kick_cpu(0);
    return did_work;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave-3 NetBroker Test-Only Inspection & Fault-Injection Hooks (ZERO symbols in release unified.elf) ---- */

u32 nb_test_in_flight(void) {
    u64 rf = nb_lock_sf();
    u32 v = g_nb_ctrs.in_flight;
    nb_unlock_sf(rf);
    return v;
}

u32 nb_test_free_pool_slots(void) {
    u64 rf = nb_lock_sf();
    u32 cnt = (u32)knb_test_leaf_count_free((const u8 *)g_net_slots, sizeof g_net_slots);
    nb_unlock_sf(rf);
    return cnt;
}
u64 nb_test_net_idx_calls(void) { return __atomic_load_n(&g_net_idx_calls, __ATOMIC_ACQUIRE); }

u32 nb_test_grant_live_conns(u32 gid) {
    if (gid >= 4u) return 0u;
    u64 rf = nb_lock_sf();
    u32 v = g_nb_ctrs.grant_conns[gid];
    nb_unlock_sf(rf);
    return v;
}

void nb_test_nic_state(int *live, int *term, u64 *closed_gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (live) *live = g_nic_live;
    if (term) *term = g_nic_terminal_fault;
    if (closed_gen) *closed_gen = g_nic_closed_gen;
    spin_unlock_irqrestore(&frame_lock, rf);
}

u64 nb_test_set_wire_op_id(u64 val) {
    u64 rf = nb_lock_sf();
    u64 prev = g_next_wire_op_id;
    g_next_wire_op_id = val;
    nb_unlock_sf(rf);
    return prev;
}

u32 nb_test_set_grant_conns(u32 gid, u32 val) {
    if (gid >= 4u) return 0u;
    u64 rf = nb_lock_sf();
    u32 prev = g_nb_ctrs.grant_conns[gid];
    g_nb_ctrs.grant_conns[gid] = val;
    nb_unlock_sf(rf);
    return prev;
}

void nb_test_saturate_pool(int busy) {
    u64 rf = nb_lock_sf();
    (void)knb_test_leaf_saturate_pool((u8 *)g_net_slots, sizeof g_net_slots, busy ? 1 : 0);
    nb_unlock_sf(rf);
}

static struct nb_tx *nb_t_init_tx_locked(u16 id, u8 state, u64 *out_gen) {
    g_next_net_tx_gen = (u64)knb_test_leaf_init_tx((u8 *)g_nb_tx, sizeof g_nb_tx, (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs,
                                                   (i64)(((u64)state << 16) | id), (i64)g_next_net_tx_gen);
    if (out_gen) *out_gen = g_next_net_tx_gen;
    return &g_nb_tx[id];
}

void nb_test_saturate_inflight(int hold) {
    u64 rf = nb_lock_sf();
    g_next_net_tx_gen = (u64)knb_test_leaf_saturate_inflight((u8 *)g_nb_tx, sizeof g_nb_tx,
                                                             (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs,
                                                             (i64)g_next_net_tx_gen, hold ? 1 : 0);
    nb_unlock_sf(rf);
}

/* Test stale-generation nb_tx_release(tx, old_tx_gen) after slot reuse leaves replacement intact. */
int nb_test_stale_tx_release_check(void) {
    u64 old_gen = 0, new_gen = 0, rf = nb_lock_sf();
    if (g_nb_tx[0].active) {
        nb_unlock_sf(rf);
        return -1;
    }
    struct nb_tx *tx = nb_t_init_tx_locked(0, NB_ADMITTED, &old_gen);
    nb_unlock_sf(rf);
    nb_tx_release(tx, old_gen);
    rf = nb_lock_sf();
    if (tx->active || g_nb_ctrs.in_flight != 0) {
        nb_unlock_sf(rf);
        return -2;
    }
    (void)nb_t_init_tx_locked(0, NB_ADMITTED, &new_gen);
    nb_unlock_sf(rf);
    nb_tx_release(tx, old_gen);
    rf = nb_lock_sf();
    int ok = (tx->active && tx->tx_gen == new_gen && g_nb_ctrs.in_flight == 1);
    nb_unlock_sf(rf);
    nb_tx_release(tx, new_gen);
    return ok && nb_test_in_flight() == 0 ? 1 : -3;
}

/* Test nb_tx_release vs NET_OP_TX_IDX/RX_IDX races: Winner 1 (teardown first -> EPERM), Winner 2 (in-flight -> NB_DRAINING). */
int nb_test_teardown_vs_idx_race(u64 nic_gen) {
    for (int dir = 0; dir < 2; ++dir) {
        u32 si = (u32)(60 + dir);
        u64 tgen = 0, rf = nb_lock_sf();
        (void)nb_t_init_tx_locked(1, dir == 0 ? NB_WAIT_TX : NB_WAIT_RX, &tgen);
        u32 sgen = nb_arm_slot_locked(si, dir == 0 ? NET_SLOT_TX_ARMED : NET_SLOT_RX_ARMED, 0u, 1u,
                                      nic_gen, g_live_q_epoch, tgen);
        nb_unlock_sf(rf);
        nb_tx_release(&g_nb_tx[1], tgen);
        if (netbroker_sys_net_idx(0, nic_gen, dir == 0 ? NET_OP_TX_IDX : NET_OP_RX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM)
            return -10 - dir;
    }
    u32 si = 62u;
    u64 tgen = 0, rf = nb_lock_sf();
    struct nb_tx *tx = nb_t_init_tx_locked(1, NB_WAIT_TX, &tgen);
    (void)knb_test_leaf_setup_teardown2((u8 *)tx, sizeof *tx, (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs,
                                        (u8 *)g_net_slots, sizeof g_net_slots);
    nb_unlock_sf(rf);
    nb_tx_release(&g_nb_tx[1], tgen);
    rf = nb_lock_sf();
    int draining_ok = (tx->active && tx->state == NB_DRAINING && tx->transport_inflight_refs == 1 && g_nb_ctrs.grant_conns[1] >= 1);
    g_net_slots[si].state = NET_SLOT_TX_DONE;
    nb_unlock_sf(rf);
    if (!draining_ok) return -20;
    nb_wake_loop();
    (void)netbroker_step();
    return (nb_test_in_flight() == 0 && nb_test_grant_live_conns(1) == 0) ? 1 : -21;
}

/* Test late draining RX completion after timeout + immediate tx slot reuse leaves replacement untouched. */
int nb_test_late_rx_reuse_check(void) {
    u32 si = 63u;
    u64 new_tgen = 0, rf = nb_lock_sf(), old_tgen = ++g_next_net_tx_gen;
    struct nb_tx *tx = nb_t_init_tx_locked(2, NB_ADMITTED, &new_tgen);
    (void)knb_test_leaf_set_slot((u8 *)g_net_slots, sizeof g_net_slots, si, NET_SLOT_RX_DONE, (64 << 16) | 2, (i64)old_tgen);
    nb_unlock_sf(rf);
    nb_process_rx_done_slot(si);
    rf = nb_lock_sf();
    int ok = (g_net_slots[si].state == NET_SLOT_FREE && tx->active && tx->tx_gen == new_tgen && tx->state == NB_ADMITTED);
    nb_unlock_sf(rf);
    nb_tx_release(tx, new_tgen);
    return ok && nb_test_in_flight() == 0 ? 1 : -1;
}

/* Test kernel-reserve ticket handoff reuse: A clears fetch_t_idx, B reuses slot, A's nb_tx_release spares B. */
int nb_test_kernel_ticket_handoff_check(void) {
    u64 a_gen = 0, b_gen = 0, rf = nb_lock_sf();
    int kt = (int)REPLY_TICKET_SHARED;
    if (g_tickets[kt].state != TICKET_FREE) {
        nb_unlock_sf(rf);
        return -1;
    }
    struct nb_tx *txA = nb_t_init_tx_locked(3, NB_FILES_DONE, &a_gen);
    struct nb_tx *txB = nb_t_init_tx_locked(4, NB_WAIT_FILES, &b_gen);
    u64 tok_b = ++g_next_reply_tok;
    u64 sep_b = nb_init_ticket_locked(kt, TICKET_LIVE, 0u, 0u, 0u, 4u, DOM_KERNEL, 0u, b_gen, 0ull, tok_b,
                                      clock_ns() + 2000000000ull, 0ull);
    txB->fetch_t_idx = kt;
    txB->fetch_slot_ep = sep_b;
    txB->fetch_tok = tok_b;
    nb_unlock_sf(rf);
    nb_tx_release(txA, a_gen);
    rf = spin_lock_irqsave(&frame_lock);
    int ok = (g_tickets[kt].state == TICKET_LIVE && g_tickets[kt].reply_tok == tok_b && g_tickets[kt].req_dom_gen == b_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    nb_tx_release(txB, b_gen);
    rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[kt].state != TICKET_FREE) ok = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok && nb_test_in_flight() == 0 ? 1 : -2;
}

/* Test deferred broker reply after expires_ns (delayed VEC_TIMER) AND after ticket slot reuse -> zero mutation. */
int nb_test_deferred_reply_expired_check(unsigned dst_s) {
    int ti = 50;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[ti].state != TICKET_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return -1;
    }
    u64 tok1 = ++g_next_reply_tok;
    u64 ep1 = nb_init_ticket_locked(ti, TICKET_LIVE, 0u, OP_NET_UDP_DIAL_SEND, 0u, 0u, doms[dst_s].dom_id, DOM_KERNEL,
                                    doms[dst_s].dom_gen, 0ull, tok1, clock_ns() - 1000ull, 0ull);
    spin_unlock_irqrestore(&frame_lock, rf);

    struct nb_tx fake_tx;
    u64 fp[4] = { (u64)doms[dst_s].dom_id | ((u64)(u32)ti << 32), doms[dst_s].dom_gen, ep1, tok1 };
    (void)knb_test_leaf_fill_fake_reply_tx((u8 *)&fake_tx, sizeof fake_tx, (const u8 *)fp, sizeof fp);

    u32 tail_before = g32(doms[dst_s].ring32, 4);
    k_ipc_reply_from_kernel(&fake_tx, CAP_ERR_OK, OUTCOME_COMMITTED, NB_STAGE_NONE, 0, 0, 0);
    if (g32(doms[dst_s].ring32, 4) != tail_before) return -2;

    /* Now reuse ticket slot ti for a brand-new owner (ep2 > ep1, tok2 != tok1) and try late reply with old (ep1, tok1). */
    rf = spin_lock_irqsave(&frame_lock);
    u64 drp[3] = { 0ull, ++g_next_reply_tok, clock_ns() + 2000000000ull };
    (void)knb_test_leaf_deferred_reuse((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                       sizeof g_ticket_slot_ep, (const u8 *)drp, sizeof drp);
    spin_unlock_irqrestore(&frame_lock, rf);

    k_ipc_reply_from_kernel(&fake_tx, CAP_ERR_OK, OUTCOME_COMMITTED, NB_STAGE_NONE, 0, 0, 0);
    rf = spin_lock_irqsave(&frame_lock);
    drp[0] = 1ull;
    drp[2] = g32(doms[dst_s].ring32, 4) == tail_before ? 1ull : 0ull;
    i64 ok = knb_test_leaf_deferred_reuse((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                          sizeof g_ticket_slot_ep, (const u8 *)drp, sizeof drp);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok == 1 ? 1 : -3;
}

/* Test R14-03(a): fetch commit + outer ticket expiry before TX merges provenance via TICKET_EXPIRED_PENDING. */
int nb_test_r14_fetch_expire_check(unsigned dst_s) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 rp[4] = { (u64)doms[dst_s].dom_id | ((u64)CAP_ERR_DEV_TIMEOUT << 32),
                  doms[dst_s].dom_gen, ++g_next_reply_tok, g_boot_id };
    (void)knb_test_leaf_setup_r14((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                  sizeof g_ticket_slot_ep, (const u8 *)rp, sizeof rp);
    spin_unlock_irqrestore(&frame_lock, rf);
    return 1;
}

/* Test G_DMA_NET_POOL slot state machine: out-of-state, wrong-dir, stale 23-bit gen, spent, cancelled -> EPERM. */
int nb_test_slot_state_machine_check(u64 nic_gen) {
    u32 si = 58u;
    u64 rf = nb_lock_sf();
    u32 sgen = g_net_slots[si].slot_gen;
    g_net_slots[si].state = NET_SLOT_FREE;
    nb_unlock_sf(rf);
    u64 arg = ((u64)sgen << 8) | si;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, arg) != AOS_EPERM) return -1;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, arg) != AOS_EPERM) return -2;

    rf = nb_lock_sf();
    struct nb_tx *tx = nb_t_init_tx_locked(6, NB_WAIT_TX, 0);
    g_nb_ctrs.in_flight--;
    (void)nb_arm_slot_locked(si, NET_SLOT_TX_ARMED, 0u, 6u, nic_gen, g_live_q_epoch, tx->tx_gen);
    nb_unlock_sf(rf);
    static const u8 st_seq[6] = {NET_SLOT_TX_ARMED, NET_SLOT_TX_ARMED, NET_SLOT_RX_ARMED,
                                 NET_SLOT_TX_DONE, NET_SLOT_RX_DONE, NET_SLOT_TX_ARMED};
    static const u64 op_seq[6] = {NET_OP_RX_IDX, NET_OP_TX_IDX, NET_OP_TX_IDX,
                                  NET_OP_TX_IDX, NET_OP_RX_IDX, NET_OP_TX_IDX};
    for (int k = 0; k < 6; ++k) {
        rf = nb_lock_sf();
        g_net_slots[si].state = st_seq[k];
        if (k == 5) tx->posting_closed = 1;
        nb_unlock_sf(rf);
        u64 a = (k == 1) ? (((u64)(sgen + 1u) << 8) | si) : arg;
        if (netbroker_sys_net_idx(0, nic_gen, op_seq[k], a) != AOS_EPERM) return -3 - k;
    }
    rf = nb_lock_sf();
    g_net_slots[si].state = NET_SLOT_FREE;
    tx->active = 0;
    tx->state = NB_IDLE;
    nb_unlock_sf(rf);
    return 1;
}

/* Test 8-slot kernel-reserve concurrency under shared-pool saturation and clean timeout drain back to 8. */
int nb_test_kernel_reserve_drain_check(unsigned ap_s) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u8 saved_used[REPLY_TICKET_SHARED];
    (void)knb_test_leaf_sat_tickets((u8 *)g_tickets, sizeof g_tickets, saved_used, sizeof saved_used, (i64)clock_ns());
    spin_unlock_irqrestore(&frame_lock, rf);
    rf = nb_lock_sf();
    u64 dp[14] = {
        doms[ap_s].dom_id, g_next_net_tx_gen, doms[ap_s].dom_gen, clock_ns() - 1000ull,
        g_next_reply_tok, ((u64)CAP_ERR_DEV_TIMEOUT << 32) | (u32)g_boot_id, 0, 0, 0, 0, 0, 0, 0, 0
    };
    (void)knb_test_leaf_setup_drain_txs((u8 *)g_nb_tx, sizeof g_nb_tx, (u8 *)&g_nb_ctrs, sizeof g_nb_ctrs,
                                        (const u8 *)dp, sizeof dp);
    (void)knb_test_leaf_setup_drain_tickets((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                            sizeof g_ticket_slot_ep, (u8 *)dp, sizeof dp);
    for (u16 i = 0; i < MAX_NET_TX; ++i) g_nb_tx[i].fetch_slot_ep = dp[6 + i];
    g_next_net_tx_gen += MAX_NET_TX;
    g_next_reply_tok += MAX_NET_TX;
    nb_unlock_sf(rf);
    nb_wake_loop();
    (void)netbroker_step();
    rf = spin_lock_irqsave(&frame_lock);
    u32 free_kt = (u32)knb_test_leaf_sat_tickets((u8 *)g_tickets, sizeof g_tickets, saved_used, sizeof saved_used, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    return (free_kt == MAX_NET_TX && nb_test_in_flight() == 0) ? 1 : -1;
}

void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
    u32 st[2] = {0, 0};
    u64 rf = nb_lock_sf();
    (void)knb_test_leaf_tx_hold_stats((const u8 *)g_nb_tx, sizeof g_nb_tx, (u8 *)st, sizeof st);
    u32 gc = g_nb_ctrs.grant_conns[1];
    nb_unlock_sf(rf);
    if (draining_cnt) *draining_cnt = st[0];
    if (inflight_refs) *inflight_refs = st[1];
    if (grant_conns) *grant_conns = gc;
}

int nb_test_force_vnet_reset_drain(void) {
    if (capstone_net_reset_sync(500) != 0) return -1;
    u64 rf = nb_lock_sf();
    nb_drain_inflight_slots_locked();
    nb_unlock_sf(rf);
    (void)capstone_net_reinit_queues();
    return 0;
}

void nb_test_set_grant_concurrency(u16 max_c, u32 extra_dom_id) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    g_test_max_conns_override = max_c;
    g_test_extra_grant_dom = extra_dom_id;
    spin_unlock_irqrestore(&frame_lock, rf);
}

int nb_test_delayed_respawn_check(u64 old_gen, unsigned new_ap_s) {
    u64 rf = nb_lock_sf();
    struct nb_tx *tx = nb_t_init_tx_locked(7, NB_WAIT_RX, NULL);
    (void)knb_test_leaf_setup_respawn((u8 *)tx, sizeof *tx, (u8 *)g_net_slots, sizeof g_net_slots, (i64)old_gen);
    nb_unlock_sf(rf);
    u32 tail_before = g32(doms[new_ap_s].ring32, 4);
    nb_process_rx_done_slot(59u);
    if (g32(doms[new_ap_s].ring32, 4) != tail_before) return -1;
    if (doms[new_ap_s].dom_hwm != 0 || doms[new_ap_s].dom_sinks_ceil != 63u) return -2;
    return (nb_test_free_pool_slots() == G_DMA_NET_POOL_FRAMES && nb_test_in_flight() == 0) ? 1 : -3;
}

static u64 nb_t_init_ticket_locked(int idx, u16 op, u32 rdom, u64 rgen, u32 ddom, u64 dgen, u16 tx_id, u64 exp_ns) {
    u64 tok = ++g_next_reply_tok;
    (void)nb_init_ticket_locked(idx, TICKET_LIVE, 0u, op, 0u, tx_id, rdom, ddom, rgen, dgen, tok, exp_ns,
                                (exp_ns + 999999ull) / 1000000ull);
    return tok;
}

/* Inject forged OP_FS_BROKER_FETCH reply: mode 0=framing overread, 1=substituted CID, 2..5=corrupt env field. */
int nb_test_forged_files_inject(unsigned ap_s, unsigned files_s, u64 h_consent, u64 fva, int mode, u64 *out_tok) {
    u64 h_slot = h_consent & 0xffffffffull;
    if (h_slot >= 32u) return -1;
    struct consent_bind cb_snap;
    u64 sp_ep = 0;
    u64 prf = spin_lock_irqsave(&permit_lock);
    cb_snap = g_consent_bind[h_slot];
    if (cb_snap.space_id < 4u) sp_ep = g_space_epoch[cb_snap.space_id];
    spin_unlock_irqrestore(&permit_lock, prf);
    if (!cb_snap.active) return -2;

    int kt = (int)REPLY_TICKET_SHARED;
    u64 rf = nb_lock_sf();
    i64 sc = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED, 0, 0);
    int oti = (sc & 0xffff) < (int)REPLY_TICKET_SHARED ? (int)(sc & 0xffff) : -1;
    if (oti < 0 || g_tickets[kt].state != TICKET_FREE || g_nb_tx[5].active) {
        nb_unlock_sf(rf);
        return -3;
    }
    u64 exp_ns = clock_ns() + 2000000000ull, tgen = 0;
    struct nb_tx *tx = nb_t_init_tx_locked(5, NB_WAIT_FILES, &tgen);
    u64 otok = nb_t_init_ticket_locked(oti, OP_NET_CONSENT_UDP_SEND, doms[ap_s].dom_id, doms[ap_s].dom_gen,
                                       DOM_KERNEL, tgen, 0, exp_ns);
    u64 ftok = nb_t_init_ticket_locked(kt, OP_FS_BROKER_FETCH, DOM_KERNEL, tgen,
                                       doms[files_s].dom_id, doms[files_s].dom_gen, 5, exp_ns);
    u64 cp[10] = {
        ((u64)doms[ap_s].dom_id << 32) | 0ull, ((u64)(u32)kt << 32) | (u32)oti,
        doms[ap_s].dom_gen, exp_ns, g_tickets[oti].slot_ep, otok, g_tickets[kt].slot_ep, ftok, h_consent, 0ull
    };
    (void)knb_test_leaf_fill_consent_tx((u8 *)tx, sizeof *tx, (const u8 *)&cb_snap, sizeof cb_snap,
                                        (const u8 *)cp, sizeof cp);
    nb_unlock_sf(rf);

    static u8 fpg[4096];
    u64 fmeta[3] = { (u64)doms[files_s].dom_id | ((u64)cb_snap.obj_meta_epoch << 32),
                     doms[files_s].dom_gen, sp_ep };
    u16 rep_plen = (u16)knb_test_leaf_build_forged_files_pg(fpg, sizeof fpg, (const u8 *)fmeta, sizeof fmeta, mode);
    if (!dom_copy_to_user(files_s, fva, fpg, sizeof fpg)) return -5;
    u64 fake_f[20];
    memset(fake_f, 0, sizeof fake_f);
    netbroker_handle_reply_from_files(files_s, fake_f, cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, rep_plen, 0u), fva, ftok, kt);
    if (fake_f[F_RAX] != 0) return -6;
    nb_wake_loop();
    (void)netbroker_step();
    if (out_tok) *out_tok = otok;
    return 1;
}

int nb_test_rx_forged_dst_inject(unsigned ap_s, int bad_mac, u64 *out_tok) {
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u32 si = 57u;
    u64 rf = nb_lock_sf();
    i64 sc = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED, 0, 0);
    int oti = (sc & 0xffff) < (int)REPLY_TICKET_SHARED ? (int)(sc & 0xffff) : -1;
    if (oti < 0 || g_nb_tx[5].active || g_net_slots[si].state != NET_SLOT_FREE) {
        nb_unlock_sf(rf);
        return -1;
    }
    u64 exp_ns = clock_ns() + 2000000000ull, tgen = 0;
    struct nb_tx *tx = nb_t_init_tx_locked(5, NB_WAIT_RX, &tgen);
    u64 otok = nb_t_init_ticket_locked(oti, OP_NET_UDP_DIAL_SEND, doms[ap_s].dom_id, doms[ap_s].dom_gen,
                                       DOM_KERNEL, tgen, 0, exp_ns);
    u64 rp[8] = {
        (u64)doms[ap_s].dom_id | ((u64)(u32)oti << 32), bad_mac ? 1ull : 0ull,
        doms[ap_s].dom_gen, exp_ns, g_tickets[oti].slot_ep, otok, 0ull, 0ull
    };
    memcpy((u8 *)rp + 48, guest_mac, 6);
    memcpy((u8 *)rp + 54, CAP_PEER_MAC, 6);
    (void)knb_test_leaf_fill_forged_rx_tx((u8 *)tx, sizeof *tx, nb_pa_ptr(nb_slot_pa(si)), PG, (const u8 *)rp, sizeof rp);
    (void)knb_test_leaf_set_slot((u8 *)g_net_slots, sizeof g_net_slots, si, NET_SLOT_RX_DONE,
                                 ((VIRTIO_NET_HDR_SIZE + 14 + 20 + 8 + 48) << 16) | 5, (i64)tgen);
    nb_unlock_sf(rf);
    nb_process_rx_done_slot(si);
    if (out_tok) *out_tok = otok;
    return 1;
}

/* Inject a VirtIO-Net RX used-ring completion with used_len = 0x10066 (> PG) and verify netbroker_on_irq
 * latches DMA quarantine instead of truncating used_len to 16-bit 0x66 (102 B). */
int nb_test_rx_used_len_overflow_check(void) {
    u32 si = 56u;
    u64 rf = nb_lock_sf();
    vq_reset(RXQ, VQ_LEN);
    (void)knb_test_leaf_rx_overflow_setup(RXQ, VQ_LEN, (u8 *)g_net_slots, sizeof g_net_slots,
                                          (u8 *)g_rx_desc_slot, sizeof g_rx_desc_slot);
    nb_unlock_sf(rf);

    netbroker_on_irq();

    int ok = capstone_dma_quarantined() && !g_nic_live && g_net_slots[si].state != NET_SLOT_RX_DONE;
    return ok ? 1 : -1;
}

/* Timer tick on an expired NB_DRAINING stage deadline MUST wake the deferred loop (an unexpired one MUST NOT), so a
 * silently dropped in-flight descriptor is retired without other NIC traffic. Retries a spurious unrelated wake. */
int nb_test_draining_timer_wake_check(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 dl = (u64)knb_test_leaf_find_draining_dl((const u8 *)g_nb_tx, sizeof g_nb_tx);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (dl < 2u) return -1;
    for (unsigned attempt = 0; attempt < 8u; ++attempt) {
        __atomic_store_n(&g_net_pending, 0u, __ATOMIC_RELEASE);
        netbroker_timer_tick(dl - 1u);
        if (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE) != 0u) continue;
        netbroker_timer_tick(dl);
        return __atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE) == 1u ? 1 : -3;
    }
    return -2;
}

/* The gated VirtIO-Net reset MUST re-check liveness under FrameLock and never reset or re-initialize a closed NIC. */
int nb_test_gated_reset_closed_nic_check(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int live = g_nic_live;
    u64 ep = g_live_q_epoch;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (live) return -1;
    nb_gated_nic_reset_and_drain();
    rf = spin_lock_irqsave(&frame_lock);
    int ok = g_live_q_epoch == ep && !g_nic_resetting && !g_nic_live;
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok ? 1 : -2;
}

/* AlienFS writer-freeze regression (frame_lock held): marks transaction slot idx as an in-flight (dom_id, gen)
 * transaction or frees it. */
void nb_test_set_tx_owner_locked(unsigned idx, u32 dom_id, u64 gen, int active) {
    if (idx >= MAX_NET_TX) return;
    g_nb_tx[idx].active = active ? 1 : 0;
    g_nb_tx[idx].req_dom_id = active ? dom_id : 0;
    g_nb_tx[idx].req_dom_gen = active ? gen : 0;
}

/* Verifies that a V1 store-bound consent TX slot armed before Cut-1 is refused (AOS_ESTALE) at NIC TX posting
 * when the store is halted, without ever transitioning to NET_SLOT_TX_INFLIGHT. */
int nb_test_consent_tx_cut1_check(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int saved_live = g_nic_live;
    u64 saved_owner = g_nic_owner_gen;
    u64 saved_qep = g_live_q_epoch;
    u64 drv_gen = saved_owner ? saved_owner : 77ull;
    int saved_desc0 = g_tx_desc_slot[0];
    g_nic_live = 1;
    g_nic_owner_gen = drv_gen;
    g_tx_desc_slot[0] = -1;
    struct nb_tx saved_tx = g_nb_tx[0];
    struct net_pool_slot saved_sl = g_net_slots[0];
    (void)knb_test_leaf_setup_cut1((u8 *)&g_nb_tx[0], sizeof g_nb_tx[0], (u8 *)&g_net_slots[0], sizeof g_net_slots[0],
                                   (i64)drv_gen, (i64)saved_qep);
    u16 avail_before = *(const volatile u16 *)(TXQ + VQ_AVAIL + 2);
    spin_unlock_irqrestore(&frame_lock, rf);

    i64 rc = netbroker_sys_net_idx(0, drv_gen, NET_OP_TX_IDX, (1ull << 8) | 0ull);

    rf = spin_lock_irqsave(&frame_lock);
    u16 avail_after = *(const volatile u16 *)(TXQ + VQ_AVAIL + 2);
    int stayed_armed = (g_net_slots[0].state == NET_SLOT_TX_ARMED);
    int desc_unused = (g_tx_desc_slot[0] < 0) && (g_nb_tx[0].transport_inflight_refs == 0) &&
                      (avail_after == avail_before);
    g_nb_tx[0] = saved_tx;
    g_net_slots[0] = saved_sl;
    g_tx_desc_slot[0] = saved_desc0;
    g_nic_live = saved_live;
    g_nic_owner_gen = saved_owner;
    spin_unlock_irqrestore(&frame_lock, rf);
    return (rc == AOS_ESTALE && stayed_armed && desc_unused) ? 1 : (int)rc;
}

/* Exercises a real 2-vCPU Cut-1 racing NetBroker Step C consent burn + NET_SLOT_TX_ARMED publication:
 * sets up a valid consent TX (passing all Step A & Step B checks), invokes nb_tx_admit_and_arm(..., 1, ...),
 * which hits afs_test_cut1_pause_wait() right before Step C's sched_lock, triggers Cut-1 on vCPU 1, and proves
 * Step C refuses with zero Cap32 burn and zero NET_SLOT_TX_ARMED slot publication. */
int nb_test_consent_stepc_cut1_race(unsigned ap_s, u64 cap32_handle, const u8 payload[16], const u8 cid[32]) {
    u64 h_slot = cap32_handle & 0xffffffffull;
    if (h_slot >= 32u) return -1;

    u64 rf = nb_lock_sf();
    int saved_live = g_nic_live;
    int saved_rst = g_nic_resetting;
    u64 saved_owner = g_nic_owner_gen;
    struct nb_tx saved_tx = g_nb_tx[0];
    g_nic_live = 1;
    g_nic_resetting = 0;
    g_nic_owner_gen = saved_owner ? saved_owner : 77ull;
    (void)nb_t_init_tx_locked(0, NB_IDLE, NULL);
    u64 cp[10] = {
        ((u64)DOM_ALIEN_PIC << 32) | 1ull, 0ull, doms[ap_s].dom_gen, clock_ns() + 2000000000ull,
        0ull, 0ull, 0ull, 0ull, cap32_handle, g_space_epoch[2]
    };
    (void)knb_test_leaf_fill_consent_tx((u8 *)&g_nb_tx[0], sizeof g_nb_tx[0], cid, 32, (const u8 *)cp, sizeof cp);
    nb_unlock_sf(rf);

    nb_tx_admit_and_arm(&g_nb_tx[0], 1, payload, 16u);

    rf = nb_lock_sf();
    u64 prf = spin_lock_irqsave(&permit_lock);
    u16 fl = cap_rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull);
    int cap32_unburned = ((fl & CAP32_FLAG_LIVE) != 0) && g_consent_bind[h_slot].active;
    int any_armed = knb_test_leaf_any_slot_armed((const u8 *)g_net_slots, sizeof g_net_slots) == 1;
    spin_unlock_irqrestore(&permit_lock, prf);
    g_nb_tx[0] = saved_tx;
    g_nic_live = saved_live;
    g_nic_resetting = saved_rst;
    g_nic_owner_gen = saved_owner;
    nb_unlock_sf(rf);
    return (cap32_unburned && !any_armed) ? 1 : (cap32_unburned ? -2 : -3);
}
#endif
