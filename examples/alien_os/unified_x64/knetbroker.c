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

#define NET_SLOT_FREE 0u
#define NET_SLOT_TX_ARMED 1u
#define NET_SLOT_TX_INFLIGHT 2u
#define NET_SLOT_TX_DONE 3u
#define NET_SLOT_RX_ARMED 4u
#define NET_SLOT_RX_INFLIGHT 5u
#define NET_SLOT_RX_DONE 6u
#define NET_SLOT_RETIRED 7u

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

#define NB_STAGE_NONE 0u
#define NB_STAGE_ZONE 1u
#define NB_STAGE_GRANT 2u
#define NB_STAGE_OWNER 3u
#define NB_STAGE_PROV 4u
#define NB_STAGE_EPOCH 5u
#define NB_STAGE_CAP32 6u
#define NB_STAGE_LIMIT 7u
#define NB_STAGE_TRANSPORT 8u

struct net_pool_slot {
    u8 state, res0;
    u16 tx_len, rx_len, owner_tx_id;
    u32 slot_gen, res1;
    u64 drv_gen, q_epoch, owner_tx_gen;
};

struct nb_tx {
    u16 id;
    u8 active, state, posting_closed, conn_charged, files_err_code, pending_prov_flags;
    u16 opcode, req_tag, payload_len, src_port;
    u32 req_dom_id, grant_id;
    u64 tx_gen, req_dom_gen, outer_expires_ns, stage_deadline_ns;
    int reply_t_idx;
    u64 reply_slot_ep, reply_tok;
    int fetch_t_idx;
    u64 fetch_slot_ep, fetch_tok, req_pa, staging_pa, ipc_op_id, cap32_handle;
    u32 dest_ip;
    u16 dest_port, data_len;
    u64 wire_op_id;
    u32 transport_inflight_refs, obj_conf_cls, obj_origin_foreign, obj_allowed_sinks, obj_meta_epoch;
    u16 obj_data_len, res0;
    u64 obj_space_epoch, grant_slot_ep, bound_space_id, bound_obj_id, bound_obj_ver;
    u8 bound_photo_cid[32], tx_payload_sha256[32], rx_copy_buf[1600];
};

struct nb_ctrs { u32 in_flight, grant_conns[4], mode; };

struct nb_state {
    struct net_pool_slot slots[G_DMA_NET_POOL_FRAMES];
    struct nb_tx tx[MAX_NET_TX];
    struct nb_ctrs ctrs;
    int tx_desc_slot[VQ_N], rx_desc_slot[VQ_N];
    u64 next_tx_gen, next_wire_op_id, live_net_ep, live_q_epoch, nic_owner_gen, nic_closed_gen;
    int nic_live, nic_resetting, nic_terminal_fault;
    u32 _pad;
};

_Static_assert(NET_SLOT_FREE == 0u && NET_SLOT_TX_ARMED == 1u && NET_SLOT_TX_INFLIGHT == 2u &&
                   NET_SLOT_TX_DONE == 3u && NET_SLOT_RX_ARMED == 4u && NET_SLOT_RX_INFLIGHT == 5u &&
                   NET_SLOT_RX_DONE == 6u && NET_SLOT_RETIRED == 7u && NET_OP_TX_IDX == 7u && NB_STAGE_NONE == 0u &&
                   VIRTIO_NET_HDR_SIZE == 12 && sizeof(struct net_pool_slot) == 40 && sizeof(struct nb_ctrs) == 24 &&
                   sizeof(struct nb_tx) == 1880 && sizeof(struct reply_ticket) == 208 &&
                   sizeof(struct cap_net_grant_row) == 52 && sizeof(struct nb_state) == 17752 &&
                   offsetof(struct nb_tx, active) == 2 && offsetof(struct nb_tx, state) == 3 &&
                   offsetof(struct nb_tx, tx_gen) == 24 && offsetof(struct nb_tx, stage_deadline_ns) == 48 &&
                   offsetof(struct nb_tx, reply_t_idx) == 56 && offsetof(struct nb_tx, fetch_t_idx) == 80 &&
                   offsetof(struct nb_tx, staging_pa) == 112 && offsetof(struct nb_tx, wire_op_id) == 144 &&
                   offsetof(struct nb_tx, transport_inflight_refs) == 152 &&
                   offsetof(struct nb_tx, tx_payload_sha256) == 248 &&
                   offsetof(struct nb_state, tx) == 2560 && offsetof(struct nb_state, ctrs) == 17600 &&
                   offsetof(struct nb_state, tx_desc_slot) == 17624 && offsetof(struct nb_state, rx_desc_slot) == 17656 &&
                   offsetof(struct nb_state, next_tx_gen) == 17688 && offsetof(struct nb_state, next_wire_op_id) == 17696 &&
                   offsetof(struct nb_state, live_net_ep) == 17704 && offsetof(struct nb_state, live_q_epoch) == 17712 &&
                   offsetof(struct nb_state, nic_owner_gen) == 17720 && offsetof(struct nb_state, nic_closed_gen) == 17728 &&
                   offsetof(struct nb_state, nic_live) == 17736 && offsetof(struct nb_state, nic_resetting) == 17740 &&
                   offsetof(struct nb_state, nic_terminal_fault) == 17744 &&
                   G_DMA_NET_POOL_FRAMES == 64 && VQ_N == 8 && VQ_USED == 256 && DOM_KERNEL == 1u &&
                   OP_FS_BROKER_FETCH == 261u && OP_NIC_TX_RX_CTRL == 1027u && IPC_FLAG_ONEWAY == 2u &&
                   CAP_IPC_MAGIC_LE == 3549769206890450753ull && CAP_ERR_ARG == 1u && CAP_ERR_PERM == 9u &&
                   CAP_ERR_DST == 16u && CAP_ERR_SIZE == 17u && CAP_ERR_LIMIT == 18u &&
                   CAP_ERR_DEV_FAULT == 24u && CAP_ERR_NET_RESET == 26u && CAP_ERR_NET_TIMEOUT == 27u &&
                   OP_NET_UDP_DIAL_SEND == 768u && OP_NET_CONSENT_UDP_SEND == 769u &&
                   NB_STAGE_ZONE == 1u && NB_STAGE_GRANT == 2u && NB_STAGE_CAP32 == 6u && NB_STAGE_TRANSPORT == 8u,
               "NetBroker struct/constant ABI mismatch with capstone_nb{,2,_test}_leaves.aln");

static volatile u32 net_slot_lock, g_net_pending, g_nb_step_busy;
static struct nb_state g_nb;
static u8 g_nb_sha_scratch[512];
#ifdef CAPSTONE_W1_TESTS
static u16 g_test_max_conns_override;
static u32 g_test_extra_grant_dom;
static volatile u64 g_net_idx_calls;
#endif

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *nb_caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
static inline u64 nb_slot_pa(u32 idx) { return G_DMA_NET_POOL + (u64)idx * PG; }
static inline u64 nb_ms_from_ns(u64 ns) { u64 m = ns / 1000000ull; return m ? m : 1ull; }
static inline u64 nb_exp_ms(u64 ns) { u64 m = (ns + 999999ull) / 1000000ull; return m ? m : 1ull; }
static inline u64 nb_lock_sf(void) { spin_lock(&net_slot_lock); return spin_lock_irqsave(&frame_lock); }
static inline void nb_unlock_sf(u64 rf) { spin_unlock_irqrestore(&frame_lock, rf); spin_unlock(&net_slot_lock); }

/* ---- Freestanding Typed Alien-S NetBroker Leaf Prototypes (capstone_nb{,2}_leaves.aln) ---- */
extern i64 knb_leaf_build_udp_tx(u8 *pg, i64 pglen, const u8 *pl, i64 plen, const u8 *meta, i64 mlen);
extern i64 knb_leaf_parse_user_req(const u8 *pg, i64 pglen, i64 op, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_build_ipc_env(u8 *pg, i64 pglen, const u8 *pl, i64 plen, u8 *hdr, i64 hlen);
extern i64 knb_leaf_find_grant(const u8 *grants, i64 glen, i64 ngrants, i64 dom_extra, i64 ip_port);
extern i64 knb_leaf_timer_check(const u8 *txs, i64 tlen, const u8 *tickets, i64 tklen, i64 now_ns);
extern i64 knb_leaf_tx_detach(u8 *tx, i64 tlen, u8 *slots, i64 slen, u8 *ctrs, i64 clen);
extern i64 knb_leaf_free_fetch_ticket(u8 *tx, i64 tlen, u8 *tickets, i64 tklen, u8 *eps, i64 elen);
extern i64 knb_leaf_prep_reply_hdr(const u8 *tx, i64 tlen, u8 *hdr, i64 hlen, i64 eps, i64 outcome);
extern i64 knb_leaf_find_free_move(const u8 *mstates, i64 mlen, i64 need_min);
extern i64 knb_leaf_export_args_a(const u8 *tx, i64 tlen, const u8 *cb, i64 cblen, u8 *out, i64 olen);
extern i64 knb_leaf_export_args_b(const u8 *gr, i64 glen, const u8 *ctx, i64 clen, u8 *out, i64 olen);
extern i64 knb_leaf_build_fetch_env(u8 *fpg, i64 flen, const u8 *tx, i64 tlen, u8 *hdr, i64 hlen);
extern i64 knb_leaf_build_nic_ctrl_desc(u8 *desc, i64 dlen, i64 slot_idx, i64 dir, i64 slot_gen);
extern i64 knb_leaf_bind_tx_fields(u8 *tx, i64 tlen, const u8 *src, i64 slen, i64 mode);
extern i64 knb_leaf_check_consent_direct(const u8 *cb, i64 cblen, const u8 *c32, i64 clen, const u8 *p, i64 plen);
extern i64 knb_leaf_commit_admitted_tx(u8 *tx, i64 tlen, const u8 *m, i64 mlen);
extern i64 knb_leaf_state_op(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_leaf_send_step1(u8 *st, i64 slen, const u8 *tickets, i64 tklen, i64 dom_id, i64 dom_gen);
extern i64 knb_leaf_sys_net_idx_prep(const u8 *st, i64 slen, i64 arg, i64 cgen, i64 flags);
extern i64 knb_leaf_sys_net_idx_commit(u8 *st, i64 slen, u8 *tickets, i64 tklen, i64 pack, i64 psep);
extern i64 knb_leaf_step_b_check(const u8 *st, i64 slen, i64 gm, i64 quar);
extern i64 knb_leaf_step_c_commit(u8 *st, i64 slen, i64 tgs, i64 flen, i64 now_ns);
extern i64 knb_leaf_files_done_apply(u8 *st, i64 slen, u8 *tickets, i64 tklen, const u8 *pg, i64 pglen);
extern i64 knb2_ticket_op(u8 *tickets, i64 tklen, u8 *eps, i64 elen, u8 *m, i64 mlen);
extern i64 knb2_files_reply_check(const u8 *st, i64 slen, const u8 *tickets, i64 tklen, u8 *io, i64 iolen);
extern i64 knb2_send_step2_prep(const u8 *st, i64 slen, const u8 *p, i64 plen, u8 *eg_out, i64 elen);
extern i64 knb2_rx_verify_pack(const u8 *tx, i64 tlen, const u8 *rx, i64 rlen, u8 *io, i64 iolen);
extern i64 knb2_step_plan(u8 *st, i64 slen, const u8 *tickets, i64 tklen, i64 now_ns, i64 tid_quar);
extern i64 knb2_arm_rx_step(u8 *st, i64 slen, i64 tid, i64 tgen, i64 now_ns);
extern i64 knb2_admit_step_a(const u8 *st, i64 slen, const u8 *gr, i64 glen, u8 *io, i64 iolen);
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_leaf_scan_tickets(const u8 *tickets, i64 tklen, i64 lo_hi, i64 dom_id, i64 dom_gen);
extern i64 knb_leaf_init_ticket(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *m, i64 mlen);
extern i64 knb_test_leaf_build_forged_files_pg(u8 *fpg, i64 flen, const u8 *meta, i64 mlen, i64 mode);
extern i64 knb_test_leaf_rx_overflow_setup(u8 *rxq, i64 rlen, u8 *slots, i64 slen, u8 *dmap, i64 dlen);
extern i64 knb_test_leaf_sat_tickets(u8 *tickets, i64 tklen, u8 *saved, i64 slen, i64 now_ns);
extern i64 knb_test_leaf_fill_consent_tx(u8 *tx, i64 tlen, const u8 *cb_or_cid, i64 clen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_fill_forged_rx_tx(u8 *tx, i64 tlen, u8 *pg, i64 pglen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_set_slot(u8 *slots, i64 slen, i64 si, i64 st, i64 len_tid, i64 tgen);
extern i64 knb_test_leaf_fill_fake_reply_tx(u8 *tx, i64 tlen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_drain_txs(u8 *txs, i64 tlen, u8 *ctrs, i64 clen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_drain_tickets(u8 *tickets, i64 tklen, u8 *eps, i64 elen, u8 *p, i64 plen);
extern i64 knb_test_leaf_setup_r14(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_deferred_reuse(u8 *tickets, i64 tklen, u8 *eps, i64 elen, const u8 *p, i64 plen);
extern i64 knb_test_leaf_ctrl(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_test_leaf_run_step(u8 *tc, i64 tclen, u8 *st, i64 slen, u8 *tickets, i64 tklen);
#endif

static i64 nb_st(i64 op, i64 a0, i64 a1) { return knb_leaf_state_op((u8 *)&g_nb, sizeof g_nb, op, a0, a1); }
static void nb_wake_loop(void) { __atomic_store_n(&g_net_pending, 1u, __ATOMIC_RELEASE); kick_cpu(0); }

static void nb_scrub_slot_mask(u64 mask) {
    while (mask) {
        u32 idx = (u32)__builtin_ctzll(mask);
        memset(nb_pa_ptr(nb_slot_pa(idx)), 0, PG);
        mask &= (mask - 1ull);
    }
}

static void nb_free_reclaim_page(u64 pa) {
    if (!pa) return;
    memset(nb_pa_ptr(pa), 0, PG);
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pa);
    spin_unlock_irqrestore(&frame_lock, rf);
}

static i64 nb_tombstone_user_page(unsigned d, u64 va, u64 *out_pa, int abort_tid, u64 abort_tx_gen) {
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
            if (abort_tid >= 0) (void)nb_st(5, abort_tid, (i64)abort_tx_gen);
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
    (void)nb_st(0, 0, 0);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) memset(nb_pa_ptr(nb_slot_pa(i)), 0, PG);
#ifdef CAPSTONE_W1_TESTS
    g_test_max_conns_override = 0;
    g_test_extra_grant_dom = 0;
#endif
    g_net_pending = 0;
    (void)capstone_net_reinit_queues();
}

int netbroker_nic_is_live_locked(u64 caller_dom_gen) { return (int)nb_st(1, (i64)caller_dom_gen, 0); }
void netbroker_nic_set_owner_locked(u64 new_dom_gen) { (void)nb_st(2, (i64)new_dom_gen, capstone_dma_quarantined() ? 1 : 0); }
void netbroker_nic_close_locked(u64 dying_dom_gen) {
    (void)nb_st(3, (i64)dying_dom_gen, 0);
    capstone_net_mask_pin(1);
    nb_wake_loop();
}
static void nb_drain_inflight_slots_locked(void) { nb_scrub_slot_mask((u64)nb_st(4, 0, 0)); }

void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced) {
    (void)dying_dom_gen;
    capstone_net_clear_owner(slot);
    u64 rfr = nb_lock_sf();
    g_nb.nic_resetting++;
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

    u64 rf = nb_lock_sf();
    if (rr == 0) nb_drain_inflight_slots_locked();
    if (g_nb.nic_resetting > 0) g_nb.nic_resetting--;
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

static void nb_tx_release(struct nb_tx *tx, u64 expected_tx_gen) {
    u64 req_pa = 0, stage_pa = 0, rf = nb_lock_sf();
    if (tx->active && tx->tx_gen == expected_tx_gen) {
        nb_scrub_slot_mask((u64)knb_leaf_tx_detach((u8 *)tx, sizeof *tx, (u8 *)g_nb.slots, sizeof g_nb.slots,
                                                   (u8 *)&g_nb.ctrs, sizeof g_nb.ctrs));
        nb_detach_page_locked(&tx->req_pa, &req_pa);
        nb_detach_page_locked(&tx->staging_pa, &stage_pa);
        (void)knb_leaf_free_fetch_ticket((u8 *)tx, sizeof *tx, (u8 *)g_tickets, sizeof g_tickets,
                                         (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep);
        if (tx->state == NB_DRAINING) tx->stage_deadline_ns = clock_ns() + 500000000ull;
    }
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

/* ---- Incarnation-bound provenance merge & deferred kernel reply ---- */
static int nb_merge_pending_prov_for_tx(const struct nb_tx *tx) {
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u8 pflags = tx->pending_prov_flags;
    int ok = 1;
    if (pflags != 0) {
        int rs = cap_find_live_slot_by_dom_id(tx->req_dom_id);
        if (rs < 0 || doms[rs].dom_gen != tx->req_dom_gen) ok = 0;
        else {
            if (pflags & PROV_PEND_OBJ)
                cap_merge_prov_locked((unsigned)rs, tx->obj_conf_cls, tx->obj_origin_foreign ? tx->obj_conf_cls : 0u,
                                      tx->obj_allowed_sinks);
            if (pflags & PROV_PEND_PEER) cap_merge_prov_locked((unsigned)rs, 1u, 1u, 23u);
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    return ok;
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

static void k_ipc_reply_from_kernel(struct nb_tx *tx, u16 err_code, u64 outcome, u64 stage, const void *payload,
                                    u16 plen, int stamp_peer_prov) {
    if (!nb_merge_pending_prov_for_tx(tx)) return;
    u64 tm[12] = { 0, (u64)(i64)tx->reply_t_idx, tx->reply_slot_ep, tx->reply_tok, tx->req_dom_id, tx->req_dom_gen, 0 };
    u64 rpa = frame_alloc(KERNEL_TRANSIT);
    if (!rpa) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        if (knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                           (u8 *)tm, sizeof tm) == 1) {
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
    int ds = cap_find_live_slot_by_dom_id(tx->req_dom_id);
    if (ds >= 0 && !doms[ds].ipc_closed && cap_dom_is_live_slot((unsigned)ds) && doms[ds].dom_gen == tx->req_dom_gen) {
        u32 used_ring = (g32(doms[ds].ring32, 4) - g32(doms[ds].ring32, 0)) & 0xffffffffu;
        i64 mk = knb_leaf_find_free_move(doms[ds].move_slot_state, 16, 1);
        tm[0] = 1;
        tm[6] = clock_ns();
        if (used_ring + doms[ds].ring_reserved < 16u && mk >= 0 &&
            knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                           (u8 *)tm, sizeof tm) == 1)
            committed = nb_publish_move_page_locked((unsigned)ds, rpa, tx->req_dom_gen, mk, hdr + 64);
    }
    if (!committed) frame_owner[(rpa - G_POOL) / PG] = KERNEL_RECLAIM;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (!committed) nb_free_reclaim_page(rpa);
}

static void nb_reply_err_release(struct nb_tx *tx, u64 tx_gen, u16 err, u64 outcome, u64 stage, int peer) {
    k_ipc_reply_from_kernel(tx, err, outcome, stage, 0, 0, peer);
    nb_tx_release(tx, tx_gen);
}

/* ---- Kernel-originated IPC to nic_drv (46) and files (3) ---- */
static int k_ipc_send_oneway_to_nic(u32 slot_idx, u32 dir, u32 slot_gen) {
    u8 desc[32];
    (void)knb_leaf_build_nic_ctrl_desc(desc, sizeof desc, (i64)slot_idx, (i64)dir, (i64)slot_gen);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ns = cap_find_live_slot_by_dom_id(DOM_NIC_DRV), ok = 0;
    if (ns >= 0 && !doms[ns].ipc_closed && cap_dom_is_live_slot((unsigned)ns) && g_nb.nic_live &&
        doms[ns].dom_gen == g_nb.nic_owner_gen) {
        u32 used = (g32(doms[ns].ring32, 4) - g32(doms[ns].ring32, 0)) & 0xffffffffu;
        if (used + doms[ns].ring_reserved < 16u && ipc_ring_push32(doms[ns].ring32, 528, desc, 32) == 0) {
            cap_wake_slot_under_framelock((unsigned)ns);
            ok = 1;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

static int k_ipc_send_fetch_to_files(struct nb_tx *tx) {
    u64 fpa = frame_alloc(KERNEL_TRANSIT);
    if (!fpa) return 0;
    u8 hdr[160];
    (void)knb_leaf_build_fetch_env(nb_pa_ptr(fpa), PG, (const u8 *)tx, sizeof *tx, hdr, sizeof hdr);
    int ok = 0;
    u64 rf = nb_lock_sf();
    int fs = cap_find_live_slot_by_dom_id(DOM_FILES);
    if (fs >= 0 && !doms[fs].ipc_closed && cap_dom_is_live_slot((unsigned)fs) && capstone_afs_store_open()) {
        struct dom *files = &doms[fs];
        u32 used = (g32(files->ring32, 4) - g32(files->ring32, 0)) & 0xffffffffu;
        i64 mk = knb_leaf_find_free_move(files->move_slot_state, 16, 2);
        if (used + files->ring_reserved < 15u && mk >= 0) {
            u64 now_ns = clock_ns(), exp_ns = now_ns + 500000000ull, ftok = ++g_next_reply_tok;
            u64 tm[12] = { 2, tx->tx_gen & 0x3fffu, tx->id, g_boot_id, tx->tx_gen, files->dom_gen, ftok, exp_ns, nb_exp_ms(exp_ns) };
            i64 kt = knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep, (u8 *)tm, sizeof tm);
            if (kt >= 0) {
                p64(hdr + 64, 24, ftok);
                if (nb_publish_move_page_locked((unsigned)fs, fpa, files->dom_gen, mk, hdr + 64)) {
                    u64 dl = exp_ns;
                    if (tx->outer_expires_ns > 50000000ull && dl > tx->outer_expires_ns - 50000000ull) dl = tx->outer_expires_ns - 50000000ull;
                    tx->fetch_t_idx = (int)kt;
                    tx->fetch_slot_ep = tm[0];
                    tx->fetch_tok = ftok;
                    tx->state = NB_WAIT_FILES;
                    tx->stage_deadline_ns = dl;
                    ok = 1;
                } else {
                    g_tickets[kt].state = TICKET_FREE;
                    g_ticket_slot_ep[kt]++;
                }
            }
        }
    }
    if (!ok) frame_owner[(fpa - G_POOL) / PG] = KERNEL_RECLAIM;
    nb_unlock_sf(rf);
    if (!ok) nb_free_reclaim_page(fpa);
    return ok;
}

/* ---- Ring-3 -> OBJ_NETBROKER (8) & Files -> DOM_KERNEL Reply Handlers ---- */
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen) { return (int)nb_st(6, (i64)dom_id, (i64)gen); }

static int nb_check_send_cap_locked(unsigned d, u64 cap, u64 *obj_ep_out, u64 *slot_ep_out) {
    i64 oid = (cap < CAP_SLOTS && cap_check(nb_caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                  ? (i64)g64(nb_caps_of(d), cap * 32) : -1;
    int ok = (oid == OBJ_NETBROKER && (u8)g32(objs, (u64)OBJ_NETBROKER * 16ull + 12ull) == OBJ_KIND_NETBROKER);
    if (obj_ep_out) *obj_ep_out = ok ? g64(nb_caps_of(d), cap * 32 + 8) : 0ull;
    if (slot_ep_out) *slot_ep_out = cap < CAP_SLOTS ? g32(nb_caps_of(d), cap * 32 + 20) : 0ull;
    return ok;
}

void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va) {
    u16 opcode = (u16)(msg & 0xffffu), plen = (u16)((msg >> 32) & 0xffffu), rtag = (u16)((msg >> 48) & 0x3fffu);
    u64 cap_obj_ep = 0, cap_slot_ep = 0, prf = spin_lock_irqsave(&permit_lock);
    int cap_ok = nb_check_send_cap_locked(d, cap, &cap_obj_ep, &cap_slot_ep);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (!cap_ok) {
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }

    int tx_idx = -1;
    u64 reserved_tx_gen = 0, rf = spin_lock_irqsave(&frame_lock);
    i64 pre_err = doms[d].ipc_closed ? AOS_ESTALE : (capstone_dma_quarantined() ? AOS_EIO : 0);
    if (pre_err == 0) {
        i64 r = knb_leaf_send_step1((u8 *)&g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets,
                                    (i64)doms[d].dom_id, (i64)doms[d].dom_gen);
        if (r < 0) {
            pre_err = (r == -1) ? AOS_EBUSY : AOS_ENOMEM;
        } else {
            tx_idx = (int)r;
            reserved_tx_gen = g_nb.next_tx_gen;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (pre_err != 0) {
        f[F_RAX] = (u64)pre_err;
        return;
    }

    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, tx_idx, reserved_tx_gen);
    if (trc != 0) {
        if (trc != AOS_EIO) {
            rf = spin_lock_irqsave(&frame_lock);
            (void)nb_st(5, tx_idx, (i64)reserved_tx_gen);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        f[F_RAX] = (u64)trc;
        return;
    }

    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns(), live_slot_ep = 0, eg_args[19];
    int live_ok = nb_check_send_cap_locked(d, cap, NULL, &live_slot_ep);
    u64 p2[15] = {
        live_ok ? 1ull : 0ull, g_boot_id, doms[d].dom_id, doms[d].dom_gen, cap_obj_ep,
        (u64)obj_get_epoch(objs, OBJS_LEN, OBJ_NETBROKER), cap_slot_ep, live_slot_ep,
        doms[d].dom_hwm, doms[d].dom_fhwm, doms[d].dom_sinks_ceil, nb_ms_from_ns(now_ns),
        (doms[d].ipc_closed ? 1ull : 0ull) | (capstone_dma_quarantined() ? 2ull : 0ull) |
            (capstone_afs_writer_reserved_locked(d) ? 4ull : 0ull),
        (u64)tx_idx, reserved_tx_gen
    };
    i64 err = knb2_send_step2_prep((const u8 *)&g_nb, sizeof g_nb, (const u8 *)p2, sizeof p2, (u8 *)eg_args, sizeof eg_args);
    if (err == 0 && cap_egress_allowed(eg_args, sizeof eg_args) != 1) err = AOS_EPERM;

    u64 out_tok = 0, exp_ns = now_ns + cap_ticket_ttl_ns(DOM_KERNEL, opcode);
    u64 tm[12] = { 3, (u64)opcode | ((u64)rtag << 16), doms[d].dom_id, doms[d].dom_gen, reserved_tx_gen, g_boot_id, 0, exp_ns, nb_exp_ms(exp_ns) };
    i64 alloc_ti = -1;
    if (err == 0) {
        out_tok = g_next_reply_tok + 1;
        tm[6] = out_tok;
        alloc_ti = knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep, (u8 *)tm, sizeof tm);
        if (alloc_ti < 0)
            err = AOS_ENOMEM;
        else
            g_next_reply_tok = out_tok;
    }
    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        (void)nb_st(5, tx_idx, (i64)reserved_tx_gen);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_free_reclaim_page(moved_pa);
        f[F_RAX] = (u64)err;
        return;
    }
    u64 cm[7] = { (u64)opcode | ((u64)rtag << 16) | ((u64)plen << 32), (u64)(u32)alloc_ti | ((u64)doms[d].dom_id << 32),
                  doms[d].dom_gen, exp_ns, tm[0], out_tok, moved_pa };
    (void)knb_leaf_commit_admitted_tx((u8 *)&g_nb.tx[tx_idx], sizeof g_nb.tx[tx_idx], (const u8 *)cm, sizeof cm);
    if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_NETBROKER;
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    nb_wake_loop();
    f[F_RAX] = 0;
    f[F_RDX] = out_tok;
}

void netbroker_handle_reply_from_files(unsigned d, u64 *f, u64 msg, u64 va, u64 rtok, int t_idx) {
    u16 rep_err = (u16)((msg >> 16) & 0xffffu), rep_plen = (u16)((msg >> 32) & 0xffffu);
    u64 io[19] = { 0, (u64)t_idx, rtok, clock_ns(), doms[d].dom_id, doms[d].dom_gen, 0 };
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 tx_id = knb2_files_reply_check((const u8 *)&g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (u8 *)io, sizeof io);
    u64 expected_tx_gen = (tx_id >= 0) ? g_nb.tx[tx_id].tx_gen : 0ull;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (tx_id < 0) {
        f[F_RAX] = (u64)(tx_id == -1 ? AOS_EREVOKED : AOS_ESTALE);
        return;
    }

    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, -1, 0);
    if (trc != 0) {
        f[F_RAX] = (u64)trc;
        return;
    }

    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns();
    io[0] = 1;
    io[3] = now_ns;
    io[6] = expected_tx_gen;
    io[7] = g_boot_id;
    io[8] = g_ticket_slot_ep[t_idx];
    io[9] = doms[d].dom_hwm;
    io[10] = doms[d].dom_fhwm;
    io[11] = doms[d].dom_sinks_ceil;
    io[12] = nb_ms_from_ns(now_ns);
    i64 chk2 = knb2_files_reply_check((const u8 *)&g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (u8 *)io, sizeof io);
    i64 err = chk2 == -1 ? AOS_EREVOKED : chk2 == -2 ? AOS_ESTALE
            : (cap_egress_allowed(io, sizeof io) != 1) ? AOS_EPERM : 0;
    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_free_reclaim_page(moved_pa);
        f[F_RAX] = (u64)err;
        return;
    }
    g_tickets[t_idx].state = TICKET_FREE;
    g_ticket_slot_ep[t_idx]++;
    struct nb_tx *tx = &g_nb.tx[tx_id];
    tx->staging_pa = moved_pa;
    if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_NETBROKER;
    tx->fetch_slot_ep = (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED)
                            ? g_ticket_slot_ep[tx->reply_t_idx] : 0ull;
    g_nb.ctrs.mode = ((u32)rep_plen << 16) | (((u32)rep_err & 0xffu) << 8) | (u32)tx_id;
    (void)knb_leaf_files_done_apply((u8 *)&g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets,
                                    moved_pa ? nb_pa_ptr(moved_pa) : (const u8 *)&g_nb, moved_pa ? PG : 0);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    nb_wake_loop();
    f[F_RAX] = 0;
    f[F_RDX] = 0;
}

/* ---- SYS_BLK_IO NET_OP_TX_IDX (7) / NET_OP_RX_IDX (8) & Hard-IRQ Handlers ---- */
i64 netbroker_sys_net_idx(unsigned d, u64 caller_dom_gen, u64 op, u64 arg) {
    (void)d;
#ifdef CAPSTONE_W1_TESTS
    __atomic_add_fetch(&g_net_idx_calls, 1, __ATOMIC_RELAXED);
#endif
    int is_tx = (op == NET_OP_TX_IDX);
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 prep = knb_leaf_sys_net_idx_prep((const u8 *)&g_nb, sizeof g_nb, (i64)arg, (i64)caller_dom_gen,
                                         (capstone_dma_quarantined() ? 2 : 0) | (is_tx ? 1 : 0));
    if (prep < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return prep == -1 ? AOS_EINVAL : prep == -2 ? AOS_EPERM : prep == -3 ? AOS_EAGAIN : AOS_EBUSY;
    }
    u32 tid = (u32)(prep & 0xffu), is_sb = (u32)((prep >> 8) & 1u), d_idx = (u32)((prep >> 16) & 0xffu);
    u32 tx_len = (u32)((u64)prep >> 32), slot_idx = (u32)(arg & 0xffu);
    u64 srf = 0;
    if (is_sb) {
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
                     is_tx ? (i64)(VIRTIO_NET_HDR_SIZE + tx_len) : (i64)PG, is_tx ? 0 : 2);
    if (rc == 0) rc = vq_publish(q, VQ_LEN, (i64)d_idx);
    if (rc != 0) {
        if (is_sb) spin_unlock_irqrestore(&sched_lock, srf);
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EIO;
    }
    int rti = g_nb.tx[tid].reply_t_idx;
    u64 psep = (rti >= 0 && rti < (int)REPLY_TICKET_SHARED) ? g_ticket_slot_ep[rti] : 0ull;
    (void)knb_leaf_sys_net_idx_commit((u8 *)&g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets,
                                      ((i64)is_tx << 24) | ((i64)d_idx << 16) | ((i64)slot_idx << 8) | tid, (i64)psep);
    vdev_notify(VNET, VDEV_LEN, is_tx ? 1 : 0);
    if (is_sb) spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return 0;
}

void netbroker_on_irq(void) {
    int woke = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (!g_nb.nic_resetting) {
        for (int is_rx = 0; is_rx < 2; ++is_rx) {
            u8 *q = is_rx ? RXQ : TXQ;
            for (unsigned iter = 0; iter < VQ_N * 2u; ++iter) {
                i64 u = vq_take(q, VQ_LEN);
                if (u == -1) break;
                i64 rc = nb_st(9, u, is_rx);
                if (rc < 0) {
                    capstone_blk_quarantine_latch_locked();
                    g_nb.nic_live = 0;
                    woke = 1;
                    break;
                }
                if (rc > 0) woke = 1;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

void netbroker_timer_tick(u64 now_ns) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int woke = knb_leaf_timer_check((const u8 *)g_nb.tx, sizeof g_nb.tx, (const u8 *)g_tickets, sizeof g_tickets, (i64)now_ns) == 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

/* ---- TX Admission Cut (Steps A -> B -> C) & RX_DONE Finalizer ---- */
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
    u64 oid = cb ? g64(g_cap32_tbl, h_slot * 32ull) : 64ull, sp = cb ? cb->space_id : 4ull;
    i64 live_ep = (mode != 0 && oid < 64) ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1;
    u64 p[13] = {
        mode, h_slot, h_gen, tx->req_dom_id, tx->req_dom_gen, g_live_egress_epoch,
        sp < 4ull ? g_space_epoch[sp] : 1ull, sp < 4ull ? (u64)g_space_needs_reconcile[sp] : 1ull,
        mode != 0 ? (u64)capstone_afs_halt_serialized() : 0ull, tx->obj_space_epoch, tx->obj_meta_epoch,
        (u64)live_ep, now_ms
    };
    return knb_leaf_check_consent_direct(cb ? (const u8 *)cb : (const u8 *)p, cb ? (i64)sizeof *cb : 0,
                                         g_cap32_tbl, CAP32_LEN, (const u8 *)p, sizeof p);
}

static void nb_tx_admit_and_arm(struct nb_tx *tx, int is_consent, const u8 *payload, u16 plen) {
    u64 tx_gen = tx->tx_gen, deny_stage = NB_STAGE_NONE;
    u16 deny_err = CAP_ERR_OK;
    int armed_slot = -1;
    u32 armed_gen = 0;

    if (plen > 1384u) return nb_reply_err_release(tx, tx_gen, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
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
    int rs = cap_find_live_slot_by_dom_id(tx->req_dom_id);
    if (!tx->active || tx->tx_gen != tx_gen || rs < 0 || doms[rs].dom_gen != tx->req_dom_gen) {
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        spin_unlock(&net_slot_lock);
        nb_tx_release(tx, tx_gen);
        return;
    }
    if (is_consent && (tx->pending_prov_flags & PROV_PEND_OBJ))
        cap_merge_prov_locked((unsigned)rs, tx->obj_conf_cls, tx->obj_origin_foreign ? tx->obj_conf_cls : 0u, tx->obj_allowed_sinks);

    u64 now_ns = clock_ns(), now_ms = nb_ms_from_ns(now_ns);
    i64 zone = os_net_zone_v4((u8)(tx->dest_ip >> 24), (u8)((tx->dest_ip >> 16) & 0xffu),
                              (u8)((tx->dest_ip >> 8) & 0xffu), (u8)(tx->dest_ip & 0xffu));
    const struct cap_net_grant_row *gr = find_net_grant(tx->req_dom_id, tx->dest_ip, tx->dest_port);
    i64 z_ok = os_net_zone_ok(zone, gr ? gr->cap_zones : 2, doms[rs].untrusted, 0);
    struct consent_bind *cb = 0;
    i64 cb_rc = (is_consent && !capstone_dma_quarantined() && g_nb.nic_live && z_ok == 1 && gr &&
                 16u + (u32)plen <= gr->max_req_bytes) ? nb_check_consent_bind(1, tx, now_ms, &cb) : 0;
    u64 zsink = (zone == 1) ? 8ull : 16ull;
    u64 io[63] = {
        capstone_dma_quarantined() ? 1ull : 0ull, g_nb.nic_live ? 1ull : 0ull, (u64)z_ok, gr ? 1ull : 0ull,
        16ull + plen, gr ? gr->max_req_bytes : 0ull, is_consent ? 1ull : 0ull, (u64)cb_rc,
        g_boot_id, now_ms, doms[rs].untrusted, doms[rs].dom_hwm, doms[rs].dom_fhwm,
        doms[rs].dom_sinks_ceil, (u64)zone, zsink, 16ull + plen, tx->id, cb ? 1ull : 0ull
    };
    if (cb) memcpy((u8 *)io + 152, cb, sizeof *cb);
    i64 sa_rc = knb2_admit_step_a((const u8 *)&g_nb, sizeof g_nb, gr ? (const u8 *)gr : (const u8 *)io,
                                  gr ? (i64)sizeof *gr : 0, (u8 *)io, sizeof io);
    if (sa_rc != 0) {
        deny_err = (u16)(sa_rc & 0xffffu);
        deny_stage = (u64)(sa_rc >> 16);
    } else if (os_net_prov_ok(doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil, (i64)zsink) != 1 ||
               os_net_dial_allowed_core(io, 36 * sizeof(u64)) != 1 ||
               os_net_tx_chunk_ok(io + 36, 27 * sizeof(u64)) != 1) {
        deny_err = CAP_ERR_PERM;
        deny_stage = NB_STAGE_PROV;
    }

    u32 conn_room = 0;
    if (deny_err == CAP_ERR_OK) {
        i64 sb = knb_leaf_step_b_check((const u8 *)&g_nb, sizeof g_nb,
                                       ((i64)grant_max_conns(gr) << 16) | gr->grant_id, capstone_dma_quarantined() ? 1 : 0);
        if (sb < 0) {
            u64 neg = (u64)(-sb);
            deny_err = (u16)(neg & 0xffffu);
            deny_stage = neg >> 16;
        } else {
            armed_slot = (int)(sb & 0xff);
            conn_room = (u32)(sb >> 8);
        }
    }

    if (deny_err == CAP_ERR_OK) {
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
            u64 ex_args[86], ectx[15] = {
                g_boot_id, g_live_egress_epoch, g_space_epoch[cb->space_id], now_ms, g_nb.live_net_ep,
                capstone_dma_quarantined() ? 1ull : 0ull, doms[rs].untrusted, doms[rs].dom_hwm, doms[rs].dom_fhwm,
                doms[rs].dom_sinks_ceil, (u64)zone, conn_room, g_nb.live_q_epoch, g_nb.nic_live ? 1ull : 0ull, 16ull + plen
            };
            if (knb_leaf_export_args_a((const u8 *)tx, sizeof *tx, (const u8 *)cb, sizeof *cb, (u8 *)ex_args, sizeof ex_args) != 0 ||
                knb_leaf_export_args_b((const u8 *)gr, sizeof *gr, (const u8 *)ectx, sizeof ectx, (u8 *)ex_args, sizeof ex_args) != 0 ||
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
            u64 wire_op = g_nb.next_wire_op_id + 1;
            i64 flen = build_udp_tx_frame((u32)armed_slot, tx->dest_ip, (u16)(40000u + (wire_op & 0x3fffu)),
                                          tx->dest_port, wire_op, payload, plen);
            if (flen < 0 || flen > (i64)PG) {
                deny_err = CAP_ERR_SIZE;
                deny_stage = NB_STAGE_NONE;
            } else
                armed_gen = (u32)knb_leaf_step_c_commit((u8 *)&g_nb, sizeof g_nb,
                                                        ((i64)armed_slot << 16) | ((i64)gr->grant_id << 8) | tx->id,
                                                        flen, (i64)now_ns);
        }
        if (is_consent) spin_unlock_irqrestore(&sched_lock, srf);
    }

    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    spin_unlock(&net_slot_lock);

    if (deny_err != CAP_ERR_OK) return nb_reply_err_release(tx, tx_gen, deny_err, OUTCOME_CLEAN_NONE, deny_stage, 0);
    if (!k_ipc_send_oneway_to_nic((u32)armed_slot, 0u, armed_gen))
        nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0);
}

static void nb_process_rx_done_slot(u32 si) {
    static u8 rx_tmp[1600];
    u64 rf = nb_lock_sf();
    u16 pre_len = g_nb.slots[si].state == NET_SLOT_RX_DONE ? g_nb.slots[si].rx_len : 0u;
    if (pre_len > sizeof rx_tmp) pre_len = sizeof rx_tmp;
    if (pre_len > 0) memcpy(rx_tmp, nb_pa_ptr(nb_slot_pa(si)), pre_len);
    i64 taken = nb_st(8, si, 0);
    if (taken >= 0) memset(nb_pa_ptr(nb_slot_pa(si)), 0, PG);
    int is_live = (taken >= 0) && (((taken >> 16) & 1) != 0);
    struct nb_tx *tx = is_live ? &g_nb.tx[(taken >> 20) & 7] : 0;
    u32 cap_req_dom = is_live ? tx->req_dom_id : 0u;
    u64 cap_req_gen = is_live ? tx->req_dom_gen : 0ull, cap_tx_gen = is_live ? tx->tx_gen : 0ull;
    u16 rx_bytes = is_live ? (u16)(taken & 0xffff) : 0u;
    nb_unlock_sf(rf);
    if (!is_live) return;

    u32 obs_in_cls = 1u, obs_in_sinks = 23u;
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

    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u64 io[33] = { rx_bytes, 0, 0, tx->grant_slot_ep ? tx->grant_slot_ep : 1ull, g_boot_id, cap_req_dom, cap_req_gen,
                   g_nb.live_net_ep, g_nb.live_q_epoch, g_nb.nic_live ? 1ull : 0ull, nb_ms_from_ns(clock_ns()),
                   capstone_dma_quarantined() ? 1ull : 0ull, obs_in_cls, obs_in_sinks, 0, 1400ull };
    memcpy((u8 *)io + 8, CAP_PEER_MAC, 6);
    memcpy((u8 *)io + 14, guest_mac, 6);
    if (knb2_rx_verify_pack((const u8 *)tx, sizeof *tx, rx_tmp, sizeof rx_tmp, (u8 *)io, sizeof io) != 1 ||
        os_net_rx_chunk_ok(io, 200) != 1)
        return nb_reply_err_release(tx, cap_tx_gen, CAP_ERR_NET_PROTO, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_NONE, 1);
    k_ipc_reply_from_kernel(tx, CAP_ERR_OK, OUTCOME_COMMITTED, tx->wire_op_id, (const u8 *)io + 200, 52u, 1);
    nb_tx_release(tx, cap_tx_gen);
}

static void nb_gated_nic_reset_and_drain(void) {
    u64 rf = nb_lock_sf();
    if (!g_nb.nic_live || capstone_dma_quarantined() || g_nb.nic_resetting) {
        nb_unlock_sf(rf);
        return;
    }
    g_nb.nic_resetting++;
    nb_unlock_sf(rf);

    i64 rr = capstone_net_reset_sync(500);
    int still_live = 0;
    if (rr == 0) {
        rf = spin_lock_irqsave(&frame_lock);
        still_live = (g_nb.nic_live && !capstone_dma_quarantined());
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    int reinit_ok = (rr == 0 && still_live) ? (capstone_net_reinit_queues() != 0) : 0;

    rf = nb_lock_sf();
    if (rr == 0 && still_live && reinit_ok) nb_drain_inflight_slots_locked();
    else if (rr != 0 || (still_live && !reinit_ok)) {
        capstone_blk_quarantine_latch_locked();
        g_nb.nic_live = 0;
    }
    if (g_nb.nic_resetting > 0) g_nb.nic_resetting--;
    nb_unlock_sf(rf);
    for (unsigned j = 0; j < MAX_NET_TX; ++j) {
        struct nb_tx *otx = &g_nb.tx[j];
        if (!__atomic_load_n(&otx->active, __ATOMIC_ACQUIRE)) continue;
        u8 ost = __atomic_load_n(&otx->state, __ATOMIC_ACQUIRE);
        if (ost == NB_WAIT_TX || ost == NB_WAIT_RX)
            nb_reply_err_release(otx, otx->tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 1);
    }
}

/* ---- Deferred Event-Driven NetBroker Step (called from BSP reaper loop, ZERO locks held) ---- */
int netbroker_step(void) {
    if (!__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) return 0;
    if (__atomic_exchange_n(&g_nb_step_busy, 1u, __ATOMIC_ACQUIRE) != 0u) return 0;
    if (!__atomic_exchange_n(&g_net_pending, 0u, __ATOMIC_ACQ_REL)) {
        __atomic_store_n(&g_nb_step_busy, 0u, __ATOMIC_RELEASE);
        if (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) kick_cpu(0);
        return 0;
    }
    int did_work = 0;
    u64 rf = nb_lock_sf(), tx_mask = (u64)nb_st(4, 1, 0);
    nb_scrub_slot_mask(tx_mask);
    if (tx_mask != 0) did_work = 1;
    nb_unlock_sf(rf);

    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        if (__atomic_load_n(&g_nb.slots[i].state, __ATOMIC_ACQUIRE) == NET_SLOT_RX_DONE) {
            nb_process_rx_done_slot(i);
            did_work = 1;
        }
    }

    u64 now_ns = clock_ns();
    for (unsigned i = 0; i < MAX_NET_TX; ++i) {
        struct nb_tx *tx = &g_nb.tx[i];
        rf = spin_lock_irqsave(&frame_lock);
        u64 tx_gen = tx->tx_gen;
        i64 plan = knb2_step_plan((u8 *)&g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets,
                                  (i64)now_ns, ((i64)(capstone_dma_quarantined() ? 1 : 0) << 8) | i);
        spin_unlock_irqrestore(&frame_lock, rf);
        if (plan == 0) continue;
        did_work = 1;
        u32 act = (u32)(plan & 0xff), err = (u32)((plan >> 8) & 0xffff);
        if (act == 1) {
            u8 uout[32];
            memset(uout, 0, sizeof uout);
            i64 perr = tx->req_pa ? knb_leaf_parse_user_req(nb_pa_ptr(tx->req_pa), PG, tx->opcode, tx->payload_len, uout, sizeof uout) : CAP_ERR_ARG;
            if (perr != 0) {
                if (tx->req_pa) tx->ipc_op_id = g64(uout, 0);
                nb_reply_err_release(tx, tx_gen, (u16)perr, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
                continue;
            }
            (void)knb_leaf_bind_tx_fields((u8 *)tx, sizeof *tx, uout, sizeof uout, 0);
            if (tx->opcode == OP_NET_UDP_DIAL_SEND) nb_tx_admit_and_arm(tx, 0, nb_pa_ptr(tx->req_pa) + 80, tx->data_len);
            else if (tx->opcode == OP_NET_CONSENT_UDP_SEND) {
                struct consent_bind *cb = 0;
                u64 prf = spin_lock_irqsave(&permit_lock);
                i64 pre_rc = nb_check_consent_bind(0, tx, nb_ms_from_ns(clock_ns()), &cb);
                if (pre_rc == 0) (void)knb_leaf_bind_tx_fields((u8 *)tx, sizeof *tx, (const u8 *)cb, sizeof *cb, 1);
                spin_unlock_irqrestore(&permit_lock, prf);
                if (pre_rc != 0) nb_reply_err_release(tx, tx_gen, (u16)(pre_rc & 0xffffu), OUTCOME_CLEAN_NONE, (u64)(pre_rc >> 16), 0);
                else if (!k_ipc_send_fetch_to_files(tx)) nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_CLEAN_NONE, NB_STAGE_TRANSPORT, 0);
            } else nb_reply_err_release(tx, tx_gen, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
        } else if (act == 2) nb_tx_admit_and_arm(tx, 1, nb_pa_ptr(tx->staging_pa) + 72 + 28, tx->obj_data_len);
        else if (act == 3) nb_reply_err_release(tx, tx_gen, (u16)err, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0);
        else if (act == 4) {
            rf = nb_lock_sf();
            i64 r = !capstone_dma_quarantined() ? knb2_arm_rx_step((u8 *)&g_nb, sizeof g_nb, i, (i64)tx_gen, (i64)now_ns) : -1;
            nb_unlock_sf(rf);
            if (r < 0 || !k_ipc_send_oneway_to_nic((u32)(r & 0xff), 1u, (u32)(r >> 8)))
                nb_reply_err_release(tx, tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 1);
        } else if (act == 5) nb_reply_err_release(tx, tx_gen, (u16)err, OUTCOME_ISSUED_INDETERMINATE, NB_STAGE_NONE, 0);
        else if (act == 6) nb_gated_nic_reset_and_drain();
        else if (act == 7) {
            nb_reply_err_release(tx, tx_gen, (u16)err, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 1);
            if (((plan >> 24) & 1) && tx->active && tx->tx_gen == tx_gen && tx->state == NB_DRAINING)
                nb_gated_nic_reset_and_drain();
        }
    }

    __atomic_store_n(&g_nb_step_busy, 0u, __ATOMIC_RELEASE);
    if (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE)) kick_cpu(0);
    return did_work;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave-3 NetBroker Test-Only Hooks (backed by capstone_nb_test_leaves.aln; ZERO symbols in unified.elf) ---- */
typedef struct {
    u64 mode, pc;
    i64 last_rc, ret;
    u64 p0, p1, p2, now_ns, next_tok, boot_id, ring_tail;
    u64 a0, a1, a2, r0, r1, r2, r3, flags, out_tok;
    u8 aux[96];
} NbTestCtx;
_Static_assert(sizeof(NbTestCtx) == 256 && offsetof(NbTestCtx, last_rc) == 16 &&
                   offsetof(NbTestCtx, p0) == 32 && offsetof(NbTestCtx, now_ns) == 56 &&
                   offsetof(NbTestCtx, a0) == 88 && offsetof(NbTestCtx, flags) == 144 &&
                   offsetof(NbTestCtx, aux) == 160,
               "NbTestCtx ABI mismatch with capstone_nb_test_leaves.aln");

static i64 nb_tc(i64 op, i64 a0, i64 a1) {
    u64 rf = nb_lock_sf();
    i64 v = knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, op, a0, a1);
    nb_unlock_sf(rf);
    return v;
}

static u64 nb_t_init_tk(int idx, u16 op, u32 rdom, u64 rgen, u32 ddom, u64 dgen, u16 tx_id, u64 tok, u64 exp_ns, u64 exp_ms) {
    u64 m[9] = { (u64)(u32)idx | ((u64)op << 32), (u64)tx_id | ((u64)TICKET_LIVE << 16) | ((u64)rdom << 32),
                 (u64)ddom, g_boot_id, rgen, dgen, tok, exp_ns, exp_ms };
    return (u64)knb_leaf_init_ticket((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                     sizeof g_ticket_slot_ep, (const u8 *)m, sizeof m);
}

u32 nb_test_in_flight(void) { return (u32)nb_tc(0, 0, 0); }
u32 nb_test_free_pool_slots(void) { return (u32)nb_tc(1, 0, 0); }
u64 nb_test_net_idx_calls(void) { return __atomic_load_n(&g_net_idx_calls, __ATOMIC_ACQUIRE); }
u32 nb_test_grant_live_conns(u32 gid) { return (u32)nb_tc(2, (i64)gid, 0); }
u64 nb_test_set_wire_op_id(u64 val) { return (u64)nb_tc(3, (i64)val, 0); }
u32 nb_test_set_grant_conns(u32 gid, u32 val) { return (u32)nb_tc(4, (i64)gid, (i64)val); }
void nb_test_saturate_pool(int busy) { (void)nb_tc(5, busy ? 1 : 0, 0); }
void nb_test_saturate_inflight(int hold) { (void)nb_tc(6, hold ? 1 : 0, 0); }
void nb_test_set_tx_owner_locked(unsigned idx, u32 dom_id, u64 gen, int active) {
    if (idx < MAX_NET_TX) (void)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 7, ((i64)dom_id << 16) | ((active ? 1 : 0) << 8) | idx, (i64)gen);
}

void nb_test_nic_state(int *live, int *term, u64 *closed_gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (live) *live = g_nb.nic_live;
    if (term) *term = g_nb.nic_terminal_fault;
    if (closed_gen) *closed_gen = g_nb.nic_closed_gen;
    spin_unlock_irqrestore(&frame_lock, rf);
}

void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
    u64 rf = nb_lock_sf(), st = (u64)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 11, 0, 0);
    u32 gc = g_nb.ctrs.grant_conns[1];
    nb_unlock_sf(rf);
    if (draining_cnt) *draining_cnt = (u32)(st >> 32);
    if (inflight_refs) *inflight_refs = (u32)(st & 0xffffffffu);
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

static int nb_run_test_script(u64 mode, unsigned s0, unsigned s1, u64 p0, u64 p1, u64 p2,
                              const u8 *pl, const u8 *cid, u64 *out_tok) {
    NbTestCtx tc;
    memset(&tc, 0, sizeof tc);
    tc.mode = mode;
    tc.p0 = p0;
    tc.p1 = p1;
    tc.p2 = p2;
    tc.boot_id = g_boot_id;
    u8 saved_used[REPLY_TICKET_SHARED];
    int saved_live = 0, saved_rst = 0, saved_d0 = -1;
    u64 saved_owner = 0;
    u16 avail_before = 0;
    struct nb_tx saved_tx;
    struct net_pool_slot saved_sl;
    static u8 fpg[4096];
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};

    for (;;) {
        tc.now_ns = clock_ns();
        tc.next_tok = g_next_reply_tok;
        tc.ring_tail = (s0 < ST_ND) ? g32(doms[s0].ring32, 4) : 0ull;
        tc.flags = (capstone_dma_quarantined() ? 1ull : 0ull) |
                   (__atomic_load_n(&g_net_pending, __ATOMIC_ACQUIRE) ? 2ull : 0ull) |
                   ((s0 < ST_ND && doms[s0].dom_hwm != 0) ? 4ull : 0ull) |
                   ((s0 < ST_ND && doms[s0].dom_sinks_ceil == 63u) ? 8ull : 0ull);
        i64 act = knb_test_leaf_run_step((u8 *)&tc, sizeof tc, (u8 *)&g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets);
        if (act == 11) {
            u64 rf = nb_lock_sf();
            tc.now_ns = clock_ns();
            tc.next_tok = g_next_reply_tok;
            act = knb_test_leaf_run_step((u8 *)&tc, sizeof tc, (u8 *)&g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets);
            g_next_reply_tok = tc.next_tok;
            nb_unlock_sf(rf);
        }
        if (act == 0) {
            if (out_tok) *out_tok = tc.out_tok;
            return (int)tc.ret;
        }
        if (act == 1) nb_tx_release(&g_nb.tx[tc.a0], tc.a1);
        else if (act == 2) tc.last_rc = netbroker_sys_net_idx(0, tc.a0, tc.a1, tc.a2);
        else if (act == 3) {
            nb_wake_loop();
            (void)netbroker_step();
        } else if (act == 4) nb_process_rx_done_slot((u32)tc.a0);
        else if (act == 5) {
            struct nb_tx ftx;
            (void)knb_test_leaf_fill_fake_reply_tx((u8 *)&ftx, sizeof ftx, tc.aux, 32);
            k_ipc_reply_from_kernel(&ftx, CAP_ERR_OK, OUTCOME_COMMITTED, NB_STAGE_NONE, 0, 0, 0);
        } else if (act == 6) netbroker_on_irq();
        else if (act == 7) {
            if (tc.a1) __atomic_store_n(&g_net_pending, 0u, __ATOMIC_RELEASE);
            netbroker_timer_tick(tc.a0);
        } else if (act == 8) nb_gated_nic_reset_and_drain();
        else if (act == 9) nb_tx_admit_and_arm(&g_nb.tx[0], 1, pl, 16u);
        else if (act == 10) {
            u64 *ax = (u64 *)tc.aux;
            if (tc.a0 == 1) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                tc.last_rc = (i64)nb_t_init_tk((int)(ax[0] & 0xffffffffu), (u16)(ax[0] >> 32), (u32)ax[2], ax[4],
                                               (u32)ax[3], ax[5], (u16)ax[1], ax[6], ax[7], 0ull);
                spin_unlock_irqrestore(&frame_lock, rf);
            } else if (tc.a0 == 2 || tc.a0 == 3) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                if (tc.a0 == 2 && ax[0] == 0) ax[1] = ++g_next_reply_tok;
                if (tc.a0 == 3) ax[2] = ++g_next_reply_tok;
                tc.last_rc = (tc.a0 == 2)
                                 ? knb_test_leaf_deferred_reuse((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep, tc.aux, 24)
                                 : knb_test_leaf_setup_r14((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep, tc.aux, 32);
                spin_unlock_irqrestore(&frame_lock, rf);
            } else if (tc.a0 == 4) {
                u64 rf = spin_lock_irqsave(&frame_lock);
                tc.last_rc = knb_test_leaf_sat_tickets((u8 *)g_tickets, sizeof g_tickets, saved_used, sizeof saved_used, tc.a1 ? (i64)clock_ns() : 0);
                spin_unlock_irqrestore(&frame_lock, rf);
            } else if (tc.a0 == 5) {
                u64 rf = nb_lock_sf();
                u64 dp[14] = { doms[s0].dom_id, g_nb.next_tx_gen, doms[s0].dom_gen, clock_ns() - 1000ull,
                               g_next_reply_tok, ((u64)CAP_ERR_DEV_TIMEOUT << 32) | (u32)g_boot_id };
                (void)knb_test_leaf_setup_drain_txs((u8 *)g_nb.tx, sizeof g_nb.tx, (u8 *)&g_nb.ctrs, sizeof g_nb.ctrs, (const u8 *)dp, sizeof dp);
                (void)knb_test_leaf_setup_drain_tickets((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep, (u8 *)dp, sizeof dp);
                for (u16 i = 0; i < MAX_NET_TX; ++i) g_nb.tx[i].fetch_slot_ep = dp[6 + i];
                g_nb.next_tx_gen += MAX_NET_TX;
                g_next_reply_tok += MAX_NET_TX;
                nb_unlock_sf(rf);
            } else if (tc.a0 == 6) {
                u64 rf = nb_lock_sf();
                vq_reset(RXQ, VQ_LEN);
                (void)knb_test_leaf_rx_overflow_setup(RXQ, VQ_LEN, (u8 *)g_nb.slots, sizeof g_nb.slots, (u8 *)g_nb.rx_desc_slot, sizeof g_nb.rx_desc_slot);
                nb_unlock_sf(rf);
            } else if (tc.a0 == 7) {
                u64 h_slot = p0 & 0xffffffffull, sp_ep = 0;
                if (h_slot >= 32u) {
                    tc.last_rc = -1;
                    continue;
                }
                u64 prf = spin_lock_irqsave(&permit_lock);
                struct consent_bind cbs = g_consent_bind[h_slot];
                if (cbs.space_id < 4u) sp_ep = g_space_epoch[cbs.space_id];
                spin_unlock_irqrestore(&permit_lock, prf);
                if (!cbs.active) {
                    tc.last_rc = -2;
                    continue;
                }
                int kt = (int)REPLY_TICKET_SHARED;
                u64 rf = nb_lock_sf();
                i64 sc = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED, 0, 0);
                int oti = (sc & 0xffff) < (int)REPLY_TICKET_SHARED ? (int)(sc & 0xffff) : -1;
                if (oti < 0 || g_tickets[kt].state != TICKET_FREE || g_nb.tx[5].active) {
                    nb_unlock_sf(rf);
                    tc.last_rc = -3;
                    continue;
                }
                u64 exp_ns = clock_ns() + 2000000000ull, tgen = (u64)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 8, (NB_WAIT_FILES << 16) | 5, 0);
                u64 otok = ++g_next_reply_tok, ftok = ++g_next_reply_tok;
                (void)nb_t_init_tk(oti, OP_NET_CONSENT_UDP_SEND, doms[s0].dom_id, doms[s0].dom_gen, DOM_KERNEL, tgen, 0, otok, exp_ns, nb_exp_ms(exp_ns));
                (void)nb_t_init_tk(kt, OP_FS_BROKER_FETCH, DOM_KERNEL, tgen, doms[s1].dom_id, doms[s1].dom_gen, 5, ftok, exp_ns, nb_exp_ms(exp_ns));
                u64 cp[10] = { ((u64)doms[s0].dom_id << 32), ((u64)(u32)kt << 32) | (u32)oti, doms[s0].dom_gen, exp_ns,
                               g_tickets[oti].slot_ep, otok, g_tickets[kt].slot_ep, ftok, p0, 0ull };
                (void)knb_test_leaf_fill_consent_tx((u8 *)&g_nb.tx[5], sizeof g_nb.tx[5], (const u8 *)&cbs, sizeof cbs, (const u8 *)cp, sizeof cp);
                nb_unlock_sf(rf);
                u64 fmeta[3] = { (u64)doms[s1].dom_id | ((u64)cbs.obj_meta_epoch << 32), doms[s1].dom_gen, sp_ep };
                u16 rpl = (u16)knb_test_leaf_build_forged_files_pg(fpg, sizeof fpg, (const u8 *)fmeta, sizeof fmeta, (i64)p2);
                if (!dom_copy_to_user(s1, p1, fpg, sizeof fpg)) {
                    tc.last_rc = -5;
                    continue;
                }
                u64 fake_f[20];
                memset(fake_f, 0, sizeof fake_f);
                netbroker_handle_reply_from_files(s1, fake_f, cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, rpl, 0u), p1, ftok, kt);
                tc.out_tok = otok;
                tc.last_rc = (fake_f[F_RAX] == 0) ? 1 : -6;
            } else if (tc.a0 == 8) {
                u32 si = 57u;
                u64 rf = nb_lock_sf();
                i64 sc = knb_leaf_scan_tickets((const u8 *)g_tickets, sizeof g_tickets, REPLY_TICKET_SHARED, 0, 0);
                int oti = (sc & 0xffff) < (int)REPLY_TICKET_SHARED ? (int)(sc & 0xffff) : -1;
                if (oti < 0 || g_nb.tx[5].active || g_nb.slots[si].state != NET_SLOT_FREE) {
                    nb_unlock_sf(rf);
                    tc.last_rc = -1;
                    continue;
                }
                u64 exp_ns = clock_ns() + 2000000000ull, tgen = (u64)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 8, (NB_WAIT_RX << 16) | 5, 0);
                u64 otok = ++g_next_reply_tok;
                (void)nb_t_init_tk(oti, OP_NET_UDP_DIAL_SEND, doms[s0].dom_id, doms[s0].dom_gen, DOM_KERNEL, tgen, 0, otok, exp_ns, nb_exp_ms(exp_ns));
                u64 rp[8] = { (u64)doms[s0].dom_id | ((u64)(u32)oti << 32), p0 ? 1ull : 0ull, doms[s0].dom_gen, exp_ns, g_tickets[oti].slot_ep, otok };
                memcpy((u8 *)rp + 48, guest_mac, 6);
                memcpy((u8 *)rp + 54, CAP_PEER_MAC, 6);
                (void)knb_test_leaf_fill_forged_rx_tx((u8 *)&g_nb.tx[5], sizeof g_nb.tx[5], nb_pa_ptr(nb_slot_pa(si)), PG, (const u8 *)rp, sizeof rp);
                (void)knb_test_leaf_set_slot((u8 *)g_nb.slots, sizeof g_nb.slots, si, NET_SLOT_RX_DONE, ((VIRTIO_NET_HDR_SIZE + 90) << 16) | 5, (i64)tgen);
                nb_unlock_sf(rf);
                tc.out_tok = otok;
                tc.last_rc = 1;
            } else if (tc.a0 == 9) {
                if (tc.a1 == 0) {
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    saved_live = g_nb.nic_live;
                    saved_d0 = g_nb.tx_desc_slot[0];
                    saved_owner = g_nb.nic_owner_gen;
                    u64 dg = saved_owner ? saved_owner : 77ull;
                    saved_tx = g_nb.tx[0];
                    saved_sl = g_nb.slots[0];
                    (void)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 15, (i64)dg, (i64)g_nb.live_q_epoch);
                    avail_before = *(const volatile u16 *)(TXQ + VQ_AVAIL + 2);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    tc.last_rc = (i64)dg;
                } else if (tc.a1 == 1) {
                    if ((p0 & 0xffffffffull) >= 32u) {
                        tc.last_rc = -1;
                        continue;
                    }
                    u64 rf = nb_lock_sf();
                    saved_live = g_nb.nic_live;
                    saved_rst = g_nb.nic_resetting;
                    saved_owner = g_nb.nic_owner_gen;
                    saved_tx = g_nb.tx[0];
                    g_nb.nic_live = 1;
                    g_nb.nic_resetting = 0;
                    g_nb.nic_owner_gen = saved_owner ? saved_owner : 77ull;
                    (void)knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 8, (NB_IDLE << 16) | 0, 0);
                    u64 cp[10] = { ((u64)DOM_ALIEN_PIC << 32) | 1ull, 0ull, doms[s0].dom_gen, clock_ns() + 2000000000ull, 0, 0, 0, 0, p0, g_space_epoch[2] };
                    (void)knb_test_leaf_fill_consent_tx((u8 *)&g_nb.tx[0], sizeof g_nb.tx[0], cid, 32, (const u8 *)cp, sizeof cp);
                    nb_unlock_sf(rf);
                    tc.last_rc = 0;
                } else if (tc.a1 == 2) {
                    u64 rf = spin_lock_irqsave(&frame_lock);
                    int ok = (tc.r0 == (u64)AOS_ESTALE && g_nb.slots[0].state == NET_SLOT_TX_ARMED && g_nb.tx_desc_slot[0] < 0 &&
                              g_nb.tx[0].transport_inflight_refs == 0 && *(const volatile u16 *)(TXQ + VQ_AVAIL + 2) == avail_before);
                    g_nb.tx[0] = saved_tx;
                    g_nb.slots[0] = saved_sl;
                    g_nb.tx_desc_slot[0] = saved_d0;
                    g_nb.nic_live = saved_live;
                    g_nb.nic_owner_gen = saved_owner;
                    spin_unlock_irqrestore(&frame_lock, rf);
                    tc.last_rc = ok ? 1 : 0;
                } else {
                    u64 rf = nb_lock_sf(), prf = spin_lock_irqsave(&permit_lock), hs = p0 & 0xffffffffull;
                    int ub = ((cap_rd_u16(g_cap32_tbl, hs * 32ull + 26ull) & CAP32_FLAG_LIVE) != 0) && g_consent_bind[hs].active;
                    int armed = knb_test_leaf_ctrl((u8 *)&g_nb, sizeof g_nb, 10, 0, 0) == 1;
                    spin_unlock_irqrestore(&permit_lock, prf);
                    g_nb.tx[0] = saved_tx;
                    g_nb.nic_live = saved_live;
                    g_nb.nic_resetting = saved_rst;
                    g_nb.nic_owner_gen = saved_owner;
                    nb_unlock_sf(rf);
                    tc.last_rc = (ub && !armed) ? 1 : (ub ? -2 : -3);
                }
            }
        }
    }
}

int nb_test_stale_tx_release_check(void) { return nb_run_test_script(1, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_teardown_vs_idx_race(u64 ng) { return nb_run_test_script(2, ST_ND, 0, ng, 0, 0, 0, 0, 0); }
int nb_test_late_rx_reuse_check(void) { return nb_run_test_script(3, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_kernel_ticket_handoff_check(void) { return nb_run_test_script(4, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_deferred_reply_expired_check(unsigned ds) { return nb_run_test_script(5, ds, 0, doms[ds].dom_id, doms[ds].dom_gen, 0, 0, 0, 0); }
int nb_test_r14_fetch_expire_check(unsigned ds) { return nb_run_test_script(6, ds, 0, doms[ds].dom_id, doms[ds].dom_gen, 0, 0, 0, 0); }
int nb_test_slot_state_machine_check(u64 ng) { return nb_run_test_script(7, ST_ND, 0, ng, 0, 0, 0, 0, 0); }
int nb_test_kernel_reserve_drain_check(unsigned s) { return nb_run_test_script(8, s, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_delayed_respawn_check(u64 og, unsigned s) { return nb_run_test_script(9, s, 0, og, 0, 0, 0, 0, 0); }
int nb_test_forged_files_inject(unsigned s, unsigned fs, u64 hc, u64 fva, int m, u64 *ot) { return nb_run_test_script(10, s, fs, hc, fva, (u64)(i64)m, 0, 0, ot); }
int nb_test_rx_forged_dst_inject(unsigned s, int bm, u64 *ot) { return nb_run_test_script(11, s, 0, bm ? 1ull : 0ull, 0, 0, 0, 0, ot); }
int nb_test_rx_used_len_overflow_check(void) { return nb_run_test_script(12, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_draining_timer_wake_check(void) { return nb_run_test_script(13, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_gated_reset_closed_nic_check(void) { return nb_run_test_script(14, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_consent_tx_cut1_check(void) { return nb_run_test_script(15, ST_ND, 0, 0, 0, 0, 0, 0, 0); }
int nb_test_consent_stepc_cut1_race(unsigned s, u64 hc, const u8 pl[16], const u8 cid[32]) { return nb_run_test_script(16, s, 0, hc, 0, 0, pl, cid, 0); }
#endif
