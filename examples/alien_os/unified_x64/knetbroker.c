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
_Static_assert(sizeof(struct net_pool_slot) == 40, "net_pool_slot ABI mismatch with capstone_nb_leaves.aln");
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

static volatile u32 net_slot_lock;
static volatile u32 g_net_pending;
static volatile u32 g_nb_step_busy;
static struct net_pool_slot g_net_slots[G_DMA_NET_POOL_FRAMES];
static struct nb_tx g_nb_tx[MAX_NET_TX];
static u32 g_netbroker_in_flight;
static u32 g_grant_live_conns[4];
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
extern i64 knb_leaf_check_consent_bind(const u8 *args, i64 alen);
extern i64 knb_leaf_parse_user_req(const u8 *pg, i64 pglen, i64 op, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_parse_files_reply(const u8 *pg, i64 pglen, i64 rplen, u8 *out, i64 olen);
extern i64 knb_leaf_slot_ops(u8 *slots, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_leaf_desc_map_op(u8 *maps, i64 mlen, i64 op, i64 n);
extern i64 knb_leaf_check_net_idx_slot(const u8 *slots, i64 slen, const u8 *meta, i64 mlen);
extern i64 knb_leaf_build_ipc_env(u8 *pg, i64 pglen, const u8 *pl, i64 plen, u8 *hdr, i64 hlen);
extern i64 knb_leaf_build_egress_args(const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_build_dial_tx_args(const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_build_rx_args(const u8 *p, i64 plen, u8 *out, i64 olen);
extern i64 knb_leaf_arm_slot(u8 *slots, i64 slen, const u8 *m, i64 mlen);
extern i64 knb_leaf_step_a_check(const u8 *p, i64 plen);
extern i64 knb_leaf_irq_complete_used(u8 *slots, i64 slen, u8 *dmap, i64 dlen, i64 u, i64 is_rx);
_Static_assert(VQ_N == 8 && NET_SLOT_TX_INFLIGHT == 2u && NET_SLOT_TX_DONE == 3u &&
                   NET_SLOT_RX_INFLIGHT == 5u && NET_SLOT_RX_DONE == 6u,
               "NetBroker IRQ slot constants ABI mismatch with capstone_nb_leaves.aln");
_Static_assert(CAP_ERR_PERM == 9u && CAP_ERR_DST == 16u && CAP_ERR_SIZE == 17u && CAP_ERR_NET_RESET == 26u &&
                   NB_STAGE_ZONE == 1u && NB_STAGE_GRANT == 2u && NB_STAGE_CAP32 == 6u && NB_STAGE_TRANSPORT == 8u,
               "NetBroker Step A error/stage constants ABI mismatch with capstone_nb_leaves.aln");
static u32 nb_arm_slot_locked(u32 idx, u8 st, u16 tx_len, u16 tid, u64 drv_gen, u64 q_ep, u64 tgen) {
    u8 m[40];
    memset(m, 0, sizeof m);
    p32(m, 0, idx);
    m[4] = st;
    __builtin_memcpy(m + 6, &tx_len, 2);
    __builtin_memcpy(m + 8, &tid, 2);
    p64(m, 16, drv_gen);
    p64(m, 24, q_ep);
    p64(m, 32, tgen);
    return (u32)knb_leaf_arm_slot((u8 *)g_net_slots, sizeof g_net_slots, m, sizeof m);
}
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_leaf_count_free(const u8 *slots, i64 slen);
extern i64 knb_test_leaf_build_forged_rx(u8 *pg, i64 pglen, const u8 *meta, i64 mlen);
#endif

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
            if (abort_tx && abort_tx->active && abort_tx->tx_gen == abort_tx_gen) {
                abort_tx->active = 0;
                abort_tx->state = NB_IDLE;
                if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
            }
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

static void nb_tx_finalize_drained_locked(struct nb_tx *tx) {
    if (tx->active && tx->state == NB_DRAINING && tx->transport_inflight_refs == 0) {
        tx->active = 0;
        tx->state = NB_IDLE;
        if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
        if (tx->conn_charged && tx->grant_id < 4 && g_grant_live_conns[tx->grant_id] > 0) {
            g_grant_live_conns[tx->grant_id]--;
            tx->conn_charged = 0;
        }
        tx->reply_t_idx = -1;
    }
}

static void nb_wake_loop(void) {
    __atomic_store_n(&g_net_pending, 1u, __ATOMIC_RELEASE);
    kick_cpu(0);
}

static const struct cap_net_grant_row *find_net_grant(u32 dom_id, u32 dest_ip, u16 dest_port) {
    for (unsigned i = 0; i < CAP_NET_GRANTS_LEN; ++i) {
        int dom_ok = (CAP_NET_GRANTS[i].dom_id == dom_id);
#ifdef CAPSTONE_W1_TESTS
        if (g_test_extra_grant_dom && dom_id == g_test_extra_grant_dom) dom_ok = 1;
#endif
        if (dom_ok && CAP_NET_GRANTS[i].dest_ip == dest_ip && CAP_NET_GRANTS[i].dest_port == dest_port)
            return &CAP_NET_GRANTS[i];
    }
    return 0;
}

static u16 grant_max_conns(const struct cap_net_grant_row *gr) {
#ifdef CAPSTONE_W1_TESTS
    if (g_test_max_conns_override > 0) return g_test_max_conns_override;
#endif
    return gr->max_conns;
}

static void slot_retire_or_free_locked(u32 idx) {
    memset(nb_pa_ptr(nb_slot_pa(idx)), 0, PG);
    (void)knb_leaf_slot_ops((u8 *)g_net_slots, sizeof g_net_slots, 1, (i64)idx, 0);
}

void netbroker_boot_init(void) {
    (void)knb_leaf_slot_ops((u8 *)g_net_slots, sizeof g_net_slots, 0, 0, 0);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) memset(nb_pa_ptr(nb_slot_pa(i)), 0, PG);
    memset(g_nb_tx, 0, sizeof g_nb_tx);
    for (u16 i = 0; i < MAX_NET_TX; ++i) {
        g_nb_tx[i].id = i;
        g_nb_tx[i].reply_t_idx = -1;
        g_nb_tx[i].fetch_t_idx = -1;
    }
    g_netbroker_in_flight = 0;
    memset(g_grant_live_conns, 0, sizeof g_grant_live_conns);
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
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        u8 st = g_net_slots[i].state;
        if (st == NET_SLOT_TX_INFLIGHT || st == NET_SLOT_RX_INFLIGHT || st == NET_SLOT_TX_DONE ||
            st == NET_SLOT_RX_DONE) {
            u16 tid = g_net_slots[i].owner_tx_id;
            u64 tgen = g_net_slots[i].owner_tx_gen;
            slot_retire_or_free_locked(i);
            if (tid < MAX_NET_TX && g_nb_tx[tid].active && g_nb_tx[tid].tx_gen == tgen) {
                if (g_nb_tx[tid].transport_inflight_refs > 0) g_nb_tx[tid].transport_inflight_refs--;
                nb_tx_finalize_drained_locked(&g_nb_tx[tid]);
            }
        }
    }
}

void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced) {
    (void)dying_dom_gen;
    capstone_net_clear_owner(slot);
    spin_lock(&net_slot_lock);
    u64 rfr = spin_lock_irqsave(&frame_lock);
    g_nic_resetting++;
    spin_unlock_irqrestore(&frame_lock, rfr);
    spin_unlock(&net_slot_lock);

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
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (rr == 0) nb_drain_inflight_slots_locked();
    if (g_nic_resetting > 0) g_nic_resetting--;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_wake_loop();
}

/* ---- Generation-qualified single-owner transaction detach & release ---- */
static void nb_tx_detach_locked(struct nb_tx *tx, u64 expected_tx_gen, u64 *out_req_pa, u64 *out_stage_pa) {
    *out_req_pa = 0;
    *out_stage_pa = 0;
    if (!tx->active || tx->tx_gen != expected_tx_gen) return;
    tx->posting_closed = 1;
    /* 1. Invalidate any unposted TX_ARMED / RX_ARMED slots owned by (tx->id, expected_tx_gen). */
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        struct net_pool_slot *sl = &g_net_slots[i];
        if ((sl->state == NET_SLOT_TX_ARMED || sl->state == NET_SLOT_RX_ARMED) && sl->owner_tx_id == tx->id &&
            sl->owner_tx_gen == expected_tx_gen) {
            slot_retire_or_free_locked(i);
        }
    }
    /* 2. Detach req_pa and staging_pa to KERNEL_RECLAIM. */
    if (tx->req_pa) {
        u64 pa = tx->req_pa;
        tx->req_pa = 0;
        if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG) {
            frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
            *out_req_pa = pa;
        }
    }
    if (tx->staging_pa) {
        u64 pa = tx->staging_pa;
        tx->staging_pa = 0;
        if (pa >= G_POOL && pa < G_POOL + G_POOL_FRAMES * PG) {
            frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
            *out_stage_pa = pa;
        }
    }
    /* 3. Identity-checked free of any still-held internal kernel-reserve fetch ticket. */
    if (tx->fetch_t_idx >= (int)REPLY_TICKET_SHARED && tx->fetch_t_idx < (int)REPLY_TICKET_CAP) {
        int fi = tx->fetch_t_idx;
        struct reply_ticket *ft = &g_tickets[fi];
        if (ft->state != TICKET_FREE && ft->reply_tok == tx->fetch_tok && g_ticket_slot_ep[fi] == tx->fetch_slot_ep &&
            ft->req_dom_id == DOM_KERNEL && ft->req_tx_id == tx->id && ft->req_dom_gen == tx->tx_gen) {
            ft->state = TICKET_FREE;
            g_ticket_slot_ep[fi]++;
        }
        tx->fetch_t_idx = -1;
        tx->fetch_slot_ep = 0;
        tx->fetch_tok = 0;
    }
    /* 4. Check transport_inflight_refs: release or hold in NB_DRAINING. */
    if (tx->transport_inflight_refs == 0) {
        tx->active = 0;
        tx->state = NB_IDLE;
        if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
        if (tx->conn_charged && tx->grant_id < 4 && g_grant_live_conns[tx->grant_id] > 0) {
            g_grant_live_conns[tx->grant_id]--;
            tx->conn_charged = 0;
        }
        tx->reply_t_idx = -1;
    } else {
        tx->state = NB_DRAINING;
        tx->stage_deadline_ns = clock_ns() + 500000000ull;
    }
}

static void nb_tx_release(struct nb_tx *tx, u64 expected_tx_gen) {
    u64 req_pa = 0, stage_pa = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    nb_tx_detach_locked(tx, expected_tx_gen, &req_pa, &stage_pa);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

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

/* ---- Deferred kernel reply via exact FrameLock commit invariant (Section 4.1 Step 4) ---- */
static void k_ipc_reply_from_kernel(struct nb_tx *tx, u16 err_code, u64 outcome, u64 stage, const void *payload,
                                    u16 plen, int stamp_peer_prov) {
    if (!nb_merge_pending_prov_for_tx(tx)) return;
    u64 rpa = frame_alloc(KERNEL_TRANSIT);
    if (!rpa) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        int ti = tx->reply_t_idx;
        if (ti >= 0 && ti < (int)REPLY_TICKET_SHARED) {
            struct reply_ticket *t = &g_tickets[ti];
            if (t->state == TICKET_LIVE && tx->reply_slot_ep == g_ticket_slot_ep[ti] &&
                t->reply_tok == tx->reply_tok && t->dst_dom_id == DOM_KERNEL && t->dst_dom_gen == tx->tx_gen) {
                t->state = TICKET_EXPIRED_PENDING;
                t->err_code = CAP_ERR_NET_RESET;
                int ds = cap_find_live_slot_by_dom_id(tx->req_dom_id);
                if (ds >= 0 && doms[ds].dom_gen == tx->req_dom_gen) cap_wake_slot_under_framelock((unsigned)ds);
            }
        }
        spin_unlock_irqrestore(&frame_lock, rf);
        return;
    }
    u8 hdr[96];
    memset(hdr, 0, sizeof hdr);
    __builtin_memcpy(hdr + 0, &tx->opcode, 2);
    __builtin_memcpy(hdr + 2, &err_code, 2);
    __builtin_memcpy(hdr + 4, &tx->req_tag, 2);
    u16 is_rep = 1u;
    __builtin_memcpy(hdr + 6, &is_rep, 2);
    p32(hdr, 8, DOM_KERNEL);
    hdr[13] = stamp_peer_prov ? (u8)((1u & 7u) | ((1u & 7u) << 3)) : 0u;
    p64(hdr, 16, tx->tx_gen);
    p64(hdr, 24, outcome);
    p64(hdr, 32, stage);
    p64(hdr, 40, tx->ipc_op_id);
    p64(hdr, 48, tx->reply_tok);
    u16 safe_plen = (payload && plen <= 4096u - 72u) ? plen : 0u;
    (void)knb_leaf_build_ipc_env(nb_pa_ptr(rpa), PG, safe_plen ? (const u8 *)payload : hdr, (i64)safe_plen, hdr, sizeof hdr);

    int committed = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ti = tx->reply_t_idx;
    if (ti >= 0 && ti < (int)REPLY_TICKET_SHARED) {
        struct reply_ticket *t = &g_tickets[ti];
        u64 now = clock_ns();
        int ds = cap_find_live_slot_by_dom_id(tx->req_dom_id);
        if (t->state == TICKET_LIVE && tx->reply_slot_ep == g_ticket_slot_ep[ti] && t->reply_tok == tx->reply_tok &&
            now <= t->expires_ns && t->dst_dom_id == DOM_KERNEL && t->dst_dom_gen == tx->tx_gen &&
            t->req_dom_id == tx->req_dom_id && t->req_dom_gen == tx->req_dom_gen && ds >= 0 &&
            !doms[ds].ipc_closed && cap_dom_is_live_slot((unsigned)ds) && doms[ds].dom_gen == tx->req_dom_gen) {
            struct dom *dst = &doms[ds];
            u32 used_ring = (g32(dst->ring32, 4) - g32(dst->ring32, 0)) & 0xffffffffu;
            int mk = -1;
            for (unsigned k = 0; k < 16; ++k) {
                if (dst->move_slot_state[k] == MOVE_SLOT_FREE) {
                    mk = (int)k;
                    break;
                }
            }
            if (used_ring + dst->ring_reserved < 16u && mk >= 0) {
                t->state = TICKET_FREE;
                g_ticket_slot_ep[ti]++;
                hdr[64 + 14] = (u8)(mk + 1);
                if (ipc_ring_push32(dst->ring32, 528, hdr + 64, 32) == 0) {
                    frame_owner[(rpa - G_POOL) / PG] = (u8)(ds + 1);
                    __atomic_add_fetch(&dst->pages, 1, __ATOMIC_RELAXED);
                    dst->move_pa[mk] = rpa;
                    dst->move_slot_owner_gen[mk] = tx->req_dom_gen;
                    dst->move_slot_state[mk] = MOVE_SLOT_PUBLISHED;
                    cap_wake_slot_under_framelock((unsigned)ds);
                    committed = 1;
                }
            }
        }
    }
    if (!committed) frame_owner[(rpa - G_POOL) / PG] = KERNEL_RECLAIM;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (!committed) nb_free_reclaim_page(rpa);
}

/* ---- Kernel-originated one-way OP_NIC_TX_RX_CTRL to nic_drv (46) ---- */
static int k_ipc_send_oneway_to_nic(u32 slot_idx, u32 dir, u32 slot_gen) {
    u64 msg = (u64)OP_NIC_TX_RX_CTRL | ((u64)IPC_FLAG_ONEWAY << 16) | ((u64)(slot_idx & 63u) << 32) |
              ((u64)(dir & 1u) << 38) | ((u64)(slot_gen & 0x7fffffu) << 39);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ns = cap_find_live_slot_by_dom_id(DOM_NIC_DRV);
    if (ns < 0 || doms[ns].ipc_closed || !cap_dom_is_live_slot((unsigned)ns) || !g_nic_live ||
        doms[ns].dom_gen != g_nic_owner_gen) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return 0;
    }
    struct dom *nic = &doms[ns];
    u32 used_ring = (g32(nic->ring32, 4) - g32(nic->ring32, 0)) & 0xffffffffu;
    if (used_ring + nic->ring_reserved >= 16u) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return 0;
    }
    u8 desc[32];
    memset(desc, 0, sizeof desc);
    p64(desc, 0, msg);
    p32(desc, 8, DOM_KERNEL);
    desc[14] = 0;
    desc[15] = 0;
    p64(desc, 16, 1ull);
    p64(desc, 24, 0ull);
    int ok = (ipc_ring_push32(nic->ring32, 528, desc, 32) == 0);
    if (ok) cap_wake_slot_under_framelock((unsigned)ns);
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

/* ---- Kernel-originated 0x0105 OP_FS_BROKER_FETCH to files (3) using ReplyTicket[56..63] ---- */
static int k_ipc_send_fetch_to_files(struct nb_tx *tx) {
    u64 fpa = frame_alloc(KERNEL_TRANSIT);
    if (!fpa) return 0;
    u8 fpl[56], hdr[96];
    p64(fpl, 0, tx->bound_space_id);
    p64(fpl, 8, tx->bound_obj_id);
    p64(fpl, 16, tx->bound_obj_ver);
    memcpy(fpl + 24, tx->bound_photo_cid, 32);
    memset(hdr, 0, sizeof hdr);
    u16 fop = OP_FS_BROKER_FETCH, rtag = (u16)(tx->tx_gen & 0x3fffu);
    __builtin_memcpy(hdr + 0, &fop, 2);
    __builtin_memcpy(hdr + 4, &rtag, 2);
    p32(hdr, 8, DOM_KERNEL);
    p64(hdr, 16, tx->tx_gen);
    p64(hdr, 40, tx->tx_gen);
    (void)knb_leaf_build_ipc_env(nb_pa_ptr(fpa), PG, fpl, sizeof fpl, hdr, sizeof hdr);
    int ok = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int fs = cap_find_live_slot_by_dom_id(DOM_FILES);
    int kt = -1;
    for (unsigned i = REPLY_TICKET_SHARED; i < REPLY_TICKET_CAP; ++i) {
        if (g_tickets[i].state == TICKET_FREE) {
            kt = (int)i;
            break;
        }
    }
    /* Broker fetch joins the AlienFS store fence and leaves Files' reserved driver-completion ring and move slots. */
    if (fs >= 0 && kt >= 0 && !doms[fs].ipc_closed && cap_dom_is_live_slot((unsigned)fs) && capstone_afs_store_open()) {
        struct dom *files = &doms[fs];
        u32 used_ring = (g32(files->ring32, 4) - g32(files->ring32, 0)) & 0xffffffffu;
        int mk = -1;
        unsigned free_mv = 0;
        for (unsigned k = 0; k < 16; ++k) {
            if (files->move_slot_state[k] == MOVE_SLOT_FREE) {
                if (mk < 0) mk = (int)k;
                ++free_mv;
            }
        }
        if (used_ring + files->ring_reserved < 15u && mk >= 0 && free_mv >= 2u) {
            u64 now_ns = clock_ns();
            u64 exp_ns = now_ns + 500000000ull;
            u64 exp_ms = (exp_ns + 999999ull) / 1000000ull;
            if (exp_ms < 1) exp_ms = 1;
            u64 ftok = ++g_next_reply_tok;
            struct reply_ticket *ft = &g_tickets[kt];
            memset(ft, 0, sizeof *ft);
            ft->state = TICKET_LIVE;
            ft->opcode = OP_FS_BROKER_FETCH;
            ft->req_tag = rtag;
            ft->req_tx_id = tx->id;
            ft->req_dom_id = DOM_KERNEL;
            ft->dst_dom_id = DOM_FILES;
            ft->boot_id = g_boot_id;
            ft->req_dom_gen = tx->tx_gen;
            ft->dst_dom_gen = files->dom_gen;
            ft->reply_tok = ftok;
            ft->slot_ep = ++g_ticket_slot_ep[kt];
            ft->expires_ns = exp_ns;
            ft->lease_exp_ms = exp_ms;
            hdr[64 + 14] = (u8)(mk + 1);
            p64(hdr + 64, 24, ftok);
            if (ipc_ring_push32(files->ring32, 528, hdr + 64, 32) == 0) {
                frame_owner[(fpa - G_POOL) / PG] = (u8)(fs + 1);
                __atomic_add_fetch(&files->pages, 1, __ATOMIC_RELAXED);
                files->move_pa[mk] = fpa;
                files->move_slot_owner_gen[mk] = files->dom_gen;
                files->move_slot_state[mk] = MOVE_SLOT_PUBLISHED;
                tx->fetch_t_idx = kt;
                tx->fetch_slot_ep = ft->slot_ep;
                tx->fetch_tok = ftok;
                tx->state = NB_WAIT_FILES;
                tx->stage_deadline_ns = nb_clamp_stage_deadline(now_ns, tx->outer_expires_ns);
                cap_wake_slot_under_framelock((unsigned)fs);
                ok = 1;
            } else {
                ft->state = TICKET_FREE;
                g_ticket_slot_ep[kt]++;
            }
        }
    }
    if (!ok) frame_owner[(fpa - G_POOL) / PG] = KERNEL_RECLAIM;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (!ok) nb_free_reclaim_page(fpa);
    return ok;
}

/* ---- Explicit Ring-3 -> OBJ_NETBROKER (8) branch of SYS_IPC_SEND_MOVE ---- */
/* A NetBroker transaction of (dom_id, gen) is in flight (frame_lock held): an AlienFS publication reservation for that
 * writer is refused so no NetBroker provenance merge can land inside the frozen BEGIN..END interval. */
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen) {
    for (unsigned i = 0; i < MAX_NET_TX; ++i)
        if (g_nb_tx[i].active && g_nb_tx[i].req_dom_id == dom_id && g_nb_tx[i].req_dom_gen == gen) return 1;
    return 0;
}

void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va) {
    u16 opcode = (u16)(msg & 0xffffu);
    u16 plen = (u16)((msg >> 32) & 0xffffu);
    u16 rtag = (u16)((msg >> 48) & 0x3fffu);

    /* Capture capability epoch under PermitLock. */
    u64 prf = spin_lock_irqsave(&permit_lock);
    i64 oid = (cap < CAP_SLOTS && cap_check(nb_caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                  ? (i64)g64(nb_caps_of(d), cap * 32)
                  : -1;
    u64 cap_obj_ep = (oid == OBJ_NETBROKER) ? g64(nb_caps_of(d), cap * 32 + 8) : 0;
    u64 cap_slot_ep = (oid == OBJ_NETBROKER) ? g32(nb_caps_of(d), cap * 32 + 20) : 0;
    u8 obj_kind = (u8)g32(objs, (u64)OBJ_NETBROKER * 16ull + 12ull);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (oid != OBJ_NETBROKER || obj_kind != OBJ_KIND_NETBROKER) {
        f[F_RAX] = (u64)AOS_EPERM;
        return;
    }

    /* Step 1: Under FrameLock IRQ-save, check admission, reserve NetBrokerTx + tx_gen. */
    int tx_idx = -1;
    u64 reserved_tx_gen = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (doms[d].ipc_closed || capstone_dma_quarantined()) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)(doms[d].ipc_closed ? AOS_ESTALE : AOS_EIO);
        return;
    }
    if (g_netbroker_in_flight >= MAX_NET_TX) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_EBUSY;
        return;
    }
    if (g_next_net_tx_gen >= NET_GEN52_MAX) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ENOMEM;
        return;
    }
    unsigned occ = 0;
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        if (g_tickets[i].state != TICKET_FREE && g_tickets[i].req_dom_id == doms[d].dom_id &&
            g_tickets[i].req_dom_gen == doms[d].dom_gen)
            ++occ;
    }
    if (occ >= REPLY_TICKET_QUOTA) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ENOMEM;
        return;
    }
    for (unsigned i = 0; i < MAX_NET_TX; ++i) {
        if (!g_nb_tx[i].active) {
            tx_idx = (int)i;
            break;
        }
    }
    if (tx_idx < 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ENOMEM;
        return;
    }
    struct nb_tx *tx = &g_nb_tx[tx_idx];
    memset(tx, 0, sizeof *tx);
    tx->id = (u16)tx_idx;
    reserved_tx_gen = ++g_next_net_tx_gen;
    tx->tx_gen = reserved_tx_gen;
    tx->active = 1;
    tx->state = NB_RESERVED;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    g_netbroker_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);

    /* Step 2: Tombstone & shootdown for moved request page (outside FrameLock). */
    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, tx, reserved_tx_gen);
    if (trc != 0) {
        if (trc != AOS_EIO) {
            rf = spin_lock_irqsave(&frame_lock);
            if (tx->active && tx->tx_gen == reserved_tx_gen) {
                tx->active = 0;
                tx->state = NB_IDLE;
                if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
            }
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        f[F_RAX] = (u64)trc;
        return;
    }

    /* Step 3: Under DomainProvLock -> FrameLock -> PermitLock IRQ-save: cap_egress_allowed + commit. */
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns();
    u64 now_ms = now_ns / 1000000ull;
    if (now_ms < 1) now_ms = 1;

    i64 live_oid = (cap < CAP_SLOTS && cap_check(nb_caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                       ? (i64)g64(nb_caps_of(d), cap * 32)
                       : -1;
    i64 live_obj_ep = obj_get_epoch(objs, OBJS_LEN, OBJ_NETBROKER);
    u64 live_slot_ep = cap < CAP_SLOTS ? g32(nb_caps_of(d), cap * 32 + 20) : 0;
    u8 live_kind = (u8)g32(objs, (u64)OBJ_NETBROKER * 16ull + 12ull);

    u64 eg_args[19];
    u64 eg_p[16] = {
        (live_oid == OBJ_NETBROKER && live_kind == OBJ_KIND_NETBROKER) ? 1ull : 0ull,
        g_boot_id, g_boot_id, doms[d].dom_id, doms[d].dom_id, doms[d].dom_gen, doms[d].dom_gen,
        cap_obj_ep, live_obj_ep > 0 ? (u64)live_obj_ep : 0ull,
        cap_slot_ep ? cap_slot_ep : 1ull, live_slot_ep ? live_slot_ep : 1ull,
        doms[d].dom_hwm, doms[d].dom_fhwm, doms[d].dom_sinks_ceil, now_ms, 0ull
    };
    int eg_built = knb_leaf_build_egress_args((const u8 *)eg_p, sizeof eg_p, (u8 *)eg_args, sizeof eg_args) == 0;

    i64 err = 0;
    if (doms[d].ipc_closed || !tx->active || tx->tx_gen != reserved_tx_gen) err = AOS_ESTALE;
    else if (capstone_dma_quarantined()) err = AOS_EIO;
    else if (capstone_afs_writer_reserved_locked(d)) err = AOS_EAGAIN; /* reserved AlienFS writer: egress frozen */
    else if (live_oid != OBJ_NETBROKER || live_kind != OBJ_KIND_NETBROKER || (u64)live_obj_ep != cap_obj_ep ||
             live_slot_ep != cap_slot_ep)
        err = AOS_EREVOKED;
    else if (!eg_built || cap_egress_allowed(eg_args, sizeof eg_args) != 1)
        err = AOS_EPERM;

    int alloc_ti = -1;
    if (err == 0) {
        unsigned occ2 = 0;
        for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
            if (g_tickets[i].state != TICKET_FREE && g_tickets[i].req_dom_id == doms[d].dom_id &&
                g_tickets[i].req_dom_gen == doms[d].dom_gen)
                ++occ2;
            else if (g_tickets[i].state == TICKET_FREE && alloc_ti < 0)
                alloc_ti = (int)i;
        }
        if (occ2 >= REPLY_TICKET_QUOTA || alloc_ti < 0) err = AOS_ENOMEM;
    }

    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        if (tx->active && tx->tx_gen == reserved_tx_gen) {
            tx->active = 0;
            tx->state = NB_IDLE;
            if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
        }
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        nb_free_reclaim_page(moved_pa);
        f[F_RAX] = (u64)err;
        return;
    }

    u64 out_tok = ++g_next_reply_tok;
    u64 ttl = cap_ticket_ttl_ns(DOM_KERNEL, opcode);
    u64 exp_ns = now_ns + ttl;
    u64 exp_ms = (exp_ns + 999999ull) / 1000000ull;
    if (exp_ms < 1) exp_ms = 1;

    struct reply_ticket *nt = &g_tickets[alloc_ti];
    memset(nt, 0, sizeof *nt);
    nt->state = TICKET_LIVE;
    nt->opcode = opcode;
    nt->req_tag = rtag;
    nt->req_dom_id = doms[d].dom_id;
    nt->dst_dom_id = DOM_KERNEL;
    nt->boot_id = g_boot_id;
    nt->req_dom_gen = doms[d].dom_gen;
    nt->dst_dom_gen = reserved_tx_gen;
    nt->reply_tok = out_tok;
    nt->slot_ep = ++g_ticket_slot_ep[alloc_ti];
    nt->expires_ns = exp_ns;
    nt->lease_exp_ms = exp_ms;

    tx->opcode = opcode;
    tx->req_tag = rtag;
    tx->payload_len = plen;
    tx->req_dom_id = doms[d].dom_id;
    tx->req_dom_gen = doms[d].dom_gen;
    tx->outer_expires_ns = exp_ns;
    tx->reply_t_idx = alloc_ti;
    tx->reply_slot_ep = nt->slot_ep;
    tx->reply_tok = out_tok;
    tx->req_pa = moved_pa;
    if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_NETBROKER;
    tx->state = NB_ADMITTED;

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
    u64 now = clock_ns();
    if (t->state != TICKET_LIVE || t->reply_tok != rtok || now > t->expires_ns || t->dst_dom_id != doms[d].dom_id ||
        t->dst_dom_gen != doms[d].dom_gen || t->req_dom_id != DOM_KERNEL) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_EREVOKED;
        return;
    }
    u16 tx_id = t->req_tx_id;
    if (tx_id >= MAX_NET_TX) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ESTALE;
        return;
    }
    struct nb_tx *tx = &g_nb_tx[tx_id];
    if (!tx->active || tx->state != NB_WAIT_FILES || tx->tx_gen != t->req_dom_gen || tx->fetch_t_idx != t_idx ||
        tx->fetch_slot_ep != t->slot_ep || tx->fetch_tok != rtok) {
        spin_unlock_irqrestore(&frame_lock, rf);
        f[F_RAX] = (u64)AOS_ESTALE;
        return;
    }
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
    u64 now_ns = clock_ns();
    u64 now_ms = now_ns / 1000000ull;
    if (now_ms < 1) now_ms = 1;

    u64 eg_args[19];
    u64 eg_p[16] = {
        (t->state == TICKET_LIVE) ? 1ull : 0ull, t->boot_id, g_boot_id,
        t->dst_dom_id, doms[d].dom_id, t->dst_dom_gen, doms[d].dom_gen,
        t->reply_tok, t->reply_tok, t->slot_ep, g_ticket_slot_ep[t_idx],
        doms[d].dom_hwm, doms[d].dom_fhwm, doms[d].dom_sinks_ceil, now_ms, t->lease_exp_ms
    };
    int eg_built = knb_leaf_build_egress_args((const u8 *)eg_p, sizeof eg_p, (u8 *)eg_args, sizeof eg_args) == 0;

    i64 err = 0;
    if (t->state != TICKET_LIVE || now_ns > t->expires_ns || t->reply_tok != rtok ||
        t->dst_dom_id != doms[d].dom_id || t->dst_dom_gen != doms[d].dom_gen)
        err = AOS_EREVOKED;
    else if (!tx->active || tx->state != NB_WAIT_FILES || tx->tx_gen != expected_tx_gen || tx->fetch_t_idx != t_idx ||
             tx->fetch_slot_ep != t->slot_ep || tx->fetch_tok != rtok)
        err = AOS_ESTALE;
    else if (!eg_built || cap_egress_allowed(eg_args, sizeof eg_args) != 1)
        err = AOS_EPERM;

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
        int env_ok = moved_pa && knb_leaf_parse_files_reply(nb_pa_ptr(moved_pa), PG, (i64)rep_plen, fout, sizeof fout) == 1;
        if (env_ok) {
            tx->obj_conf_cls = g32(fout, 0);
            tx->obj_origin_foreign = g32(fout, 4);
            tx->obj_allowed_sinks = g32(fout, 8);
            tx->obj_meta_epoch = g32(fout, 12);
            tx->obj_data_len = (u16)g32(fout, 16);
            tx->obj_space_epoch = g64(fout, 24);
            tx->pending_prov_flags |= PROV_PEND_OBJ;
            if (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED) {
                struct reply_ticket *ot = &g_tickets[tx->reply_t_idx];
                if (ot->state == TICKET_LIVE && ot->reply_tok == tx->reply_tok &&
                    g_ticket_slot_ep[tx->reply_t_idx] == tx->reply_slot_ep) {
                    ot->req_prov_pending |= PROV_PEND_OBJ;
                    ot->pending_obj_cls = (u8)tx->obj_conf_cls;
                    ot->pending_obj_foreign = (u8)tx->obj_origin_foreign;
                    ot->pending_obj_sinks = (u8)tx->obj_allowed_sinks;
                }
            }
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

    if (op == NET_OP_TX_IDX) {
        int d_idx = (int)knb_leaf_desc_map_op((u8 *)g_tx_desc_slot, sizeof g_tx_desc_slot, 1, VQ_N);
        if (d_idx < 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EBUSY;
        }
        /* For V1 store-bound consent frames, hold sched_lock across the Cut-1 halt check and NIC TX posting
         * (frame_lock -> sched_lock) so a concurrent Cut-1 cannot race past NET_SLOT_TX_ARMED. */
        int is_store_bound = (tx->opcode == OP_NET_CONSENT_UDP_SEND);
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
        i64 rc = vq_desc(TXQ, VQ_LEN, (i64)d_idx, (i64)nb_slot_pa(slot_idx),
                         (i64)(VIRTIO_NET_HDR_SIZE + sl->tx_len), 0);
        if (rc == 0) rc = vq_publish(TXQ, VQ_LEN, (i64)d_idx);
        if (rc != 0) {
            if (is_store_bound) spin_unlock_irqrestore(&sched_lock, srf);
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
        /* Record AOSN1 peer ingress provenance (ingress_cls=1, ingress_sinks=23) at first TX post (R14-03)! */
        tx->pending_prov_flags |= PROV_PEND_PEER;
        if (tx->reply_t_idx >= 0 && tx->reply_t_idx < (int)REPLY_TICKET_SHARED) {
            struct reply_ticket *ot = &g_tickets[tx->reply_t_idx];
            if (ot->state == TICKET_LIVE && ot->reply_tok == tx->reply_tok &&
                g_ticket_slot_ep[tx->reply_t_idx] == tx->reply_slot_ep) {
                ot->req_prov_pending |= PROV_PEND_PEER;
                ot->pending_peer_cls = 1u;
                ot->pending_peer_sinks = 23u;
            }
        }
        tx->transport_inflight_refs++;
        sl->state = NET_SLOT_TX_INFLIGHT;
        g_tx_desc_slot[d_idx] = (int)slot_idx;
        vdev_notify(VNET, VDEV_LEN, 1);
        if (is_store_bound) spin_unlock_irqrestore(&sched_lock, srf);
    } else {
        int d_idx = (int)knb_leaf_desc_map_op((u8 *)g_rx_desc_slot, sizeof g_rx_desc_slot, 1, VQ_N);
        if (d_idx < 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EBUSY;
        }
        i64 rc = vq_desc(RXQ, VQ_LEN, (i64)d_idx, (i64)nb_slot_pa(slot_idx), (i64)PG, 2);
        if (rc == 0) rc = vq_publish(RXQ, VQ_LEN, (i64)d_idx);
        if (rc != 0) {
            spin_unlock_irqrestore(&frame_lock, rf);
            return AOS_EIO;
        }
        tx->transport_inflight_refs++;
        sl->state = NET_SLOT_RX_INFLIGHT;
        g_rx_desc_slot[d_idx] = (int)slot_idx;
        vdev_notify(VNET, VDEV_LEN, 0);
    }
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
    int woke = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < MAX_NET_TX; ++i) {
        struct nb_tx *tx = &g_nb_tx[i];
        if (!tx->active) continue;
        if ((tx->state == NB_WAIT_FILES || tx->state == NB_WAIT_TX || tx->state == NB_WAIT_RX ||
             tx->state == NB_DRAINING) &&
            tx->stage_deadline_ns != 0 && now_ns >= tx->stage_deadline_ns) {
            woke = 1;
            break;
        }
    }
    for (unsigned i = REPLY_TICKET_SHARED; !woke && i < REPLY_TICKET_CAP; ++i) {
        if (g_tickets[i].state == TICKET_EXPIRED_PENDING) woke = 1;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

/* ---- Build Ethernet II + IPv4 + UDP + "AOSREQ1\0" || u64_le(wire_op_id) || payload via Typed Alien-S leaf ---- */
static i64 build_udp_tx_frame(u32 slot_idx, u32 dst_ip_be_val, u16 src_port, u16 dst_port, u64 wire_op_id,
                              const u8 *payload, u16 plen) {
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    static const u8 src_ip[4] = {10, 42, 0, 2};
    u8 *base = nb_pa_ptr(nb_slot_pa(slot_idx));
    memset(base, 0, PG);
    u8 meta[32];
    __builtin_memcpy(meta + 0, &dst_ip_be_val, 4);
    __builtin_memcpy(meta + 4, &src_port, 2);
    __builtin_memcpy(meta + 6, &dst_port, 2);
    __builtin_memcpy(meta + 8, &wire_op_id, 8);
    memcpy(meta + 16, CAP_PEER_MAC, 6);
    memcpy(meta + 22, guest_mac, 6);
    memcpy(meta + 28, src_ip, 4);
    return knb_leaf_build_udp_tx(base, PG, payload, (i64)plen, meta, sizeof meta);
}

static i64 nb_check_consent_bind(u64 mode, const struct nb_tx *tx, u64 now_ms, struct consent_bind **cb_out) {
    u64 h_slot = tx->cap32_handle & 0xffffffffull, h_gen = tx->cap32_handle >> 32;
    struct consent_bind *cb = (h_slot < 32) ? &g_consent_bind[h_slot] : 0;
    if (cb_out) *cb_out = cb;
    u64 fl = cb ? (u64)cap_rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull) : 0ull;
    u64 se = cb ? (u64)g32(g_cap32_tbl, h_slot * 32ull + 20ull) : 0ull;
    u64 oid = cb ? g64(g_cap32_tbl, h_slot * 32ull) : 64ull;
    u64 cep = cb ? g64(g_cap32_tbl, h_slot * 32ull + 8ull) : 0ull;
    i64 live_ep = (mode != 0 && oid < 64) ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1;
    u64 sp = cb ? cb->space_id : 4ull;
    u64 args[24] = {
        mode, h_slot, h_gen, cb ? cb->dst_dom_id : 0ull, tx->req_dom_id, cb ? cb->dst_dom_gen : 0ull,
        tx->req_dom_gen, cb ? (u64)cb->active : 0ull, sp, cb ? cb->presented_egress_epoch : 0ull,
        g_live_egress_epoch, sp < 4ull ? g_space_epoch[sp] : 1ull, sp < 4ull ? (u64)g_space_needs_reconcile[sp] : 1ull,
        mode != 0 ? (u64)capstone_afs_halt_serialized() : 0ull, cb ? cb->picker_space_epoch : 0ull,
        tx->obj_space_epoch, cb ? cb->obj_meta_epoch : 0ull, tx->obj_meta_epoch,
        fl, se, (u64)live_ep, cep, now_ms, cb ? cb->expiry_ms : 0ull
    };
    return knb_leaf_check_consent_bind((const u8 *)args, sizeof args);
}

/* ---- TX Admission Cut (Section 3.4 & 4.3 Steps A -> B -> C under NetSlotLock -> DomainProvLock -> FrameLock -> PermitLock) ---- */
static void nb_tx_admit_and_arm(struct nb_tx *tx, int is_consent, const u8 *payload, u16 plen) {
    u64 tx_gen = tx->tx_gen;
    u16 deny_err = CAP_ERR_OK;
    u64 deny_stage = NB_STAGE_NONE;
    int armed_slot = -1;
    u32 armed_gen = 0;

    /* Compute payload SHA-256 (and AOSB1 leaf CID for consent exports) outside spinlocks. */
    if (plen > 1384u) {
        k_ipc_reply_from_kernel(tx, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
        nb_tx_release(tx, tx_gen);
        return;
    }
    if (cap_sha256(payload, (i64)plen, tx->tx_payload_sha256, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0) {
        k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
        nb_tx_release(tx, tx_gen);
        return;
    }
    if (is_consent) {
        u8 got_cid[32];
        if (cap_aosb1_leaf(payload, (i64)plen, got_cid, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0 ||
            !cap_mem_eq(got_cid, tx->bound_photo_cid, 32)) {
            k_ipc_reply_from_kernel(tx, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, NB_STAGE_CAP32, 0, 0, 0);
            nb_tx_release(tx, tx_gen);
            return;
        }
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

    u64 now_ns = clock_ns();
    u64 now_ms = now_ns / 1000000ull;
    if (now_ms < 1) now_ms = 1;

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
    u64 sap[13] = {
        capstone_dma_quarantined() ? 1ull : 0ull, g_nic_live ? 1ull : 0ull, (u64)z_ok, gr ? 1ull : 0ull,
        16ull + plen, gr ? gr->max_req_bytes : 0ull, is_consent ? 1ull : 0ull, (u64)cb_rc,
        cb ? cb->dest_ip : 0ull, tx->dest_ip, cb ? cb->dest_port : 0ull, tx->dest_port,
        cb ? ((u64)cb->proto | ((u64)cb->sink << 16)) : 0ull
    };
    i64 sa_rc = knb_leaf_step_a_check((const u8 *)sap, sizeof sap);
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
            u64 dt_p[20] = {
                g_boot_id, tx->req_dom_id, tx->req_dom_gen, now_ms, doms[rs].untrusted,
                doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil,
                gr->cap_ops, gr->cap_flags, gr->cap_sinks, gr->cap_zones, gr->cap_schemes,
                gr->cap_tls, gr->dest_port, tx->dest_port, (u64)zone, zsink, 16ull + plen, gr->max_req_bytes
            };
            u64 dt_out[63];
            if (knb_leaf_build_dial_tx_args((const u8 *)dt_p, sizeof dt_p, (u8 *)dt_out, sizeof dt_out) != 0 ||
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
        conn_room = g_grant_live_conns[gr->grant_id] < mconns ? (mconns - g_grant_live_conns[gr->grant_id]) : 0u;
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
            u64 zsink = (zone == 1) ? 8ull : 16ull;
            u64 ex_args[86] = {
                /* 0..13  */ tx->cap32_handle, AOS_R_USE, tx->req_dom_id, tx->req_dom_gen, cb->dst_dom_id,
                cb->dst_dom_gen, cb->space_id, cb->obj_id, cb->obj_ver, cb->obj_meta_epoch, cb->sink, cb->dest_ip,
                cb->dest_port, cb->proto,
                /* 14..28 */ tx->bound_space_id, tx->bound_obj_id, tx->bound_obj_ver, tx->obj_meta_epoch, 16ull,
                tx->dest_ip, tx->dest_port, 17ull, g_live_egress_epoch, cb->presented_egress_epoch,
                g_space_epoch[cb->space_id], cb->picker_space_epoch, now_ms, cb->expiry_ms, 1ull,
                /* 29..42 */ 1ull, 1ull, g_boot_id, g_boot_id, g_live_net_ep, g_live_net_ep, gr->grant_id,
                gr->grant_id, 0ull, capstone_dma_quarantined() ? 1ull : 0ull, doms[rs].untrusted, doms[rs].dom_hwm,
                doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil,
                /* 43..58 */ 0ull, gr->cap_ops, gr->cap_flags, gr->cap_sinks, gr->cap_zones, gr->cap_schemes,
                gr->cap_tls, gr->dest_port, gr->dest_port, 1ull, 32ull, (u64)zone, 1ull, 1ull, 0ull, conn_room,
                /* 59..64 */ tx->req_dom_id, tx->req_dom_gen, tx->dest_port, tx->obj_conf_cls, tx->obj_origin_foreign,
                tx->obj_allowed_sinks,
                /* 65..85 */ 1ull, 0ull, 1ull, gr->grant_id, gr->grant_id, g_boot_id, g_boot_id, tx->req_dom_id,
                tx->req_dom_gen, g_live_net_ep, g_live_net_ep, g_live_q_epoch, g_live_q_epoch, g_nic_live ? 1ull : 0ull,
                1ull, 0ull, capstone_dma_quarantined() ? 1ull : 0ull, zsink, 0ull, 16ull + plen, gr->max_req_bytes};
            if (capstone_export_admit(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, ex_args, sizeof ex_args) != 1) {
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
                g_grant_live_conns[gr->grant_id]++;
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

    if (deny_err != CAP_ERR_OK) {
        k_ipc_reply_from_kernel(tx, deny_err, OUTCOME_CLEAN_NONE, deny_stage, 0, 0, 0);
        nb_tx_release(tx, tx_gen);
        return;
    }

    if (!k_ipc_send_oneway_to_nic((u32)armed_slot, 0u, armed_gen)) {
        k_ipc_reply_from_kernel(tx, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0, 0, 0);
        nb_tx_release(tx, tx_gen);
    }
}

/* ---- Generation-qualified RX_DONE finalizer + RX continuation (Section 3.4 step 5) ---- */
static void nb_process_rx_done_slot(u32 si) {
    u16 rx_bytes = 0;
    u16 owner_tid = 0;
    u64 owner_tgen = 0;
    int is_live = 0;
    u32 cap_req_dom = 0;
    u64 cap_req_gen = 0;
    u64 cap_tx_gen = 0;
    struct nb_tx *tx = 0;

    /* Copy received frame out of G_DMA_NET_POOL before scrubbing the slot under NetSlotLock -> FrameLock. */
    static u8 rx_tmp[1600];
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct net_pool_slot *sl = &g_net_slots[si];
    if (sl->state != NET_SLOT_RX_DONE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return;
    }
    rx_bytes = sl->rx_len;
    if (rx_bytes > sizeof rx_tmp) rx_bytes = sizeof rx_tmp;
    if (rx_bytes > 0) memcpy(rx_tmp, nb_pa_ptr(nb_slot_pa(si)), rx_bytes);
    owner_tid = sl->owner_tx_id;
    owner_tgen = sl->owner_tx_gen;
    slot_retire_or_free_locked(si);

    if (owner_tid < MAX_NET_TX) {
        tx = &g_nb_tx[owner_tid];
        if (tx->active && tx->tx_gen == owner_tgen) {
            if (tx->transport_inflight_refs > 0) tx->transport_inflight_refs--;
            if (tx->state == NB_DRAINING || tx->posting_closed) {
                /* Retirement-only path: complete NB_DRAINING refund+release if last ref. */
                nb_tx_finalize_drained_locked(tx);
                is_live = 0;
            } else if (tx->state == NB_WAIT_RX || tx->state == NB_TX_DONE) {
                tx->state = NB_DONE; /* keep tx->active = 1 owned by this RX continuation until nb_tx_release */
                cap_req_dom = tx->req_dom_id;
                cap_req_gen = tx->req_dom_gen;
                cap_tx_gen = tx->tx_gen;
                is_live = 1;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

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
    u64 now_ms = clock_ns() / 1000000ull;
    if (now_ms < 1) now_ms = 1;
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u8 rmeta[72];
    memset(rmeta, 0, sizeof rmeta);
    __builtin_memcpy(rmeta + 0, &tx->dest_ip, 4);
    __builtin_memcpy(rmeta + 4, &tx->src_port, 2);
    __builtin_memcpy(rmeta + 6, &tx->dest_port, 2);
    __builtin_memcpy(rmeta + 8, &tx->wire_op_id, 8);
    memcpy(rmeta + 16, CAP_PEER_MAC, 6);
    memcpy(rmeta + 22, guest_mac, 6);
    memcpy(rmeta + 32, tx->tx_payload_sha256, 32);
    int frame_ok = knb_leaf_verify_udp_rx(rx_tmp, sizeof rx_tmp, (i64)rx_bytes, rmeta, sizeof rmeta) == 1;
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

    if (!rx_ok) {
        k_ipc_reply_from_kernel(tx, CAP_ERR_NET_PROTO, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_NONE, 0, 0, 1);
        nb_tx_release(tx, cap_tx_gen);
        return;
    }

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
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (!g_nic_live || capstone_dma_quarantined() || g_nic_resetting) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return;
    }
    g_nic_resetting++;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    i64 rr = capstone_net_reset_sync(500);
    int still_live = 0;
    if (rr == 0) {
        rf = spin_lock_irqsave(&frame_lock);
        still_live = (g_nic_live && !capstone_dma_quarantined());
        spin_unlock_irqrestore(&frame_lock, rf);
    }
    int reinit_ok = (rr == 0 && still_live) ? (capstone_net_reinit_queues() != 0) : 0;

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (rr == 0 && still_live && reinit_ok) {
        nb_drain_inflight_slots_locked();
    } else if (rr != 0 || (still_live && !reinit_ok)) {
        capstone_blk_quarantine_latch_locked();
        g_nic_live = 0;
    }
    if (g_nic_resetting > 0) g_nic_resetting--;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    for (unsigned j = 0; j < MAX_NET_TX; ++j) {
        struct nb_tx *otx = &g_nb_tx[j];
        if (!__atomic_load_n(&otx->active, __ATOMIC_ACQUIRE)) continue;
        u8 ost = __atomic_load_n(&otx->state, __ATOMIC_ACQUIRE);
        if (ost == NB_WAIT_TX || ost == NB_WAIT_RX) {
            u64 ogen = otx->tx_gen;
            k_ipc_reply_from_kernel(otx, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0, 0, 1);
            nb_tx_release(otx, ogen);
        }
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
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        if (g_net_slots[i].state == NET_SLOT_TX_DONE) {
            u16 tid = g_net_slots[i].owner_tx_id;
            u64 tgen = g_net_slots[i].owner_tx_gen;
            slot_retire_or_free_locked(i);
            did_work = 1;
            if (tid < MAX_NET_TX && g_nb_tx[tid].active && g_nb_tx[tid].tx_gen == tgen) {
                struct nb_tx *tx = &g_nb_tx[tid];
                if (tx->transport_inflight_refs > 0) tx->transport_inflight_refs--;
                if (tx->state == NB_DRAINING) {
                    nb_tx_finalize_drained_locked(tx);
                } else if (tx->state == NB_WAIT_TX && !tx->posting_closed) {
                    tx->state = NB_TX_DONE;
                }
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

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
                k_ipc_reply_from_kernel(tx, (u16)perr, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
                continue;
            }
            tx->ipc_op_id = g64(uout, 0);
            tx->cap32_handle = g64(uout, 8);
            tx->dest_ip = g32(uout, 16);
            tx->dest_port = cap_rd_u16(uout, 20);
            tx->data_len = cap_rd_u16(uout, 22);
            if (tx->opcode == OP_NET_UDP_DIAL_SEND) {
                nb_tx_admit_and_arm(tx, 0, nb_pa_ptr(tx->req_pa) + 80, tx->data_len);
                continue;
            }
            if (tx->opcode == OP_NET_CONSENT_UDP_SEND) {
                u64 now_ms = clock_ns() / 1000000ull;
                if (now_ms < 1) now_ms = 1;
                struct consent_bind *cb = 0;
                u64 prf = spin_lock_irqsave(&permit_lock);
                i64 pre_rc = nb_check_consent_bind(0, tx, now_ms, &cb);
                if (pre_rc == 0) {
                    tx->bound_space_id = cb->space_id;
                    tx->bound_obj_id = cb->obj_id;
                    tx->bound_obj_ver = cb->obj_ver;
                    memcpy(tx->bound_photo_cid, cb->photo_cid, 32);
                }
                spin_unlock_irqrestore(&permit_lock, prf);
                if (pre_rc != 0) {
                    k_ipc_reply_from_kernel(tx, (u16)(pre_rc & 0xffffu), OUTCOME_CLEAN_NONE, (u64)(pre_rc >> 16), 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                    continue;
                }
                if (!k_ipc_send_fetch_to_files(tx)) {
                    k_ipc_reply_from_kernel(tx, CAP_ERR_NET_RESET, OUTCOME_CLEAN_NONE, NB_STAGE_TRANSPORT, 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                }
                continue;
            }
            k_ipc_reply_from_kernel(tx, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
            nb_tx_release(tx, tx_gen);
            continue;
        }

        if (st == NB_FILES_DONE) {
            did_work = 1;
            if (tx->files_err_code != CAP_ERR_OK || !tx->staging_pa || tx->obj_data_len == 0 ||
                tx->obj_data_len > 1384u) {
                u16 fe = tx->files_err_code != CAP_ERR_OK ? tx->files_err_code : CAP_ERR_SIZE;
                k_ipc_reply_from_kernel(tx, fe, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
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
            spin_lock(&net_slot_lock);
            rf = spin_lock_irqsave(&frame_lock);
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
            spin_unlock_irqrestore(&frame_lock, rf);
            spin_unlock(&net_slot_lock);

            if (rx_slot < 0 || !k_ipc_send_oneway_to_nic((u32)rx_slot, 1u, rx_gen)) {
                k_ipc_reply_from_kernel(tx, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_TRANSPORT, 0, 0,
                                        1);
                nb_tx_release(tx, tx_gen);
            }
            continue;
        }

        if (st == NB_WAIT_FILES) {
            int kt_expired = 0;
            int still_wait = 0;
            u8 kt_err = CAP_ERR_NET_TIMEOUT;
            rf = spin_lock_irqsave(&frame_lock);
            if (tx->active && tx->tx_gen == tx_gen && tx->state == NB_WAIT_FILES) {
                still_wait = 1;
                if (tx->fetch_t_idx >= (int)REPLY_TICKET_SHARED && tx->fetch_t_idx < (int)REPLY_TICKET_CAP &&
                    g_tickets[tx->fetch_t_idx].state == TICKET_EXPIRED_PENDING) {
                    kt_expired = 1;
                    kt_err = g_tickets[tx->fetch_t_idx].err_code == CAP_ERR_DEV_FAULT ? CAP_ERR_NET_RESET
                                                                                      : CAP_ERR_NET_TIMEOUT;
                }
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            if (still_wait && (kt_expired || (tx->stage_deadline_ns != 0 && now_ns >= tx->stage_deadline_ns))) {
                did_work = 1;
                k_ipc_reply_from_kernel(tx, kt_err, OUTCOME_ISSUED_INDETERMINATE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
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
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 v = g_netbroker_in_flight;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return v;
}

u32 nb_test_free_pool_slots(void) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 cnt = (u32)knb_test_leaf_count_free((const u8 *)g_net_slots, sizeof g_net_slots);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return cnt;
}
u64 nb_test_net_idx_calls(void) { return __atomic_load_n(&g_net_idx_calls, __ATOMIC_ACQUIRE); }

u32 nb_test_grant_live_conns(u32 gid) {
    if (gid >= 4u) return 0u;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 v = g_grant_live_conns[gid];
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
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
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prev = g_next_wire_op_id;
    g_next_wire_op_id = val;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return prev;
}

u32 nb_test_set_grant_conns(u32 gid, u32 val) {
    if (gid >= 4u) return 0u;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 prev = g_grant_live_conns[gid];
    g_grant_live_conns[gid] = val;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return prev;
}

void nb_test_saturate_pool(int busy) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        if (busy) {
            if (g_net_slots[i].state == NET_SLOT_FREE) {
                g_net_slots[i].state = NET_SLOT_TX_ARMED;
                g_net_slots[i].owner_tx_id = 0xfffeu;
                g_net_slots[i].owner_tx_gen = 0ull;
            }
        } else {
            if (g_net_slots[i].state == NET_SLOT_TX_ARMED && g_net_slots[i].owner_tx_id == 0xfffeu) {
                g_net_slots[i].state = NET_SLOT_FREE;
                g_net_slots[i].owner_tx_id = 0u;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
}

static struct nb_tx *nb_t_init_tx_locked(u16 id, u8 state, u64 *out_gen) {
    struct nb_tx *tx = &g_nb_tx[id];
    memset(tx, 0, sizeof *tx);
    tx->id = id;
    tx->active = 1;
    tx->state = state;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    tx->tx_gen = ++g_next_net_tx_gen;
    g_netbroker_in_flight++;
    if (out_gen) *out_gen = tx->tx_gen;
    return tx;
}

void nb_test_saturate_inflight(int hold) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u16 i = 0; i < MAX_NET_TX; ++i) {
        if (hold && !g_nb_tx[i].active) nb_t_init_tx_locked(i, NB_RESERVED, 0)->req_dom_id = 0xfffeu;
        else if (!hold && g_nb_tx[i].active && g_nb_tx[i].req_dom_id == 0xfffeu) {
            g_nb_tx[i].active = 0;
            g_nb_tx[i].state = NB_IDLE;
            if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
}

/* Test stale-generation nb_tx_release(tx, old_tx_gen) after slot reuse leaves replacement intact. */
int nb_test_stale_tx_release_check(void) {
    u64 old_gen = 0, new_gen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_nb_tx[0].active) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    struct nb_tx *tx = nb_t_init_tx_locked(0, NB_ADMITTED, &old_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_tx_release(tx, old_gen);
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (tx->active || g_netbroker_in_flight != 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -2;
    }
    (void)nb_t_init_tx_locked(0, NB_ADMITTED, &new_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_tx_release(tx, old_gen);
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    int ok = (tx->active && tx->tx_gen == new_gen && g_netbroker_in_flight == 1);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_tx_release(tx, new_gen);
    return ok && nb_test_in_flight() == 0 ? 1 : -3;
}

/* Test nb_tx_release vs NET_OP_TX_IDX/RX_IDX races: Winner 1 (teardown first -> EPERM), Winner 2 (in-flight -> NB_DRAINING). */
int nb_test_teardown_vs_idx_race(u64 nic_gen) {
    for (int dir = 0; dir < 2; ++dir) {
        u32 si = (u32)(60 + dir), sgen = 0;
        u64 tgen = 0;
        spin_lock(&net_slot_lock);
        u64 rf = spin_lock_irqsave(&frame_lock);
        (void)nb_t_init_tx_locked(1, dir == 0 ? NB_WAIT_TX : NB_WAIT_RX, &tgen);
        sgen = nb_arm_slot_locked(si, dir == 0 ? NET_SLOT_TX_ARMED : NET_SLOT_RX_ARMED, 0u, 1u,
                                  nic_gen, g_live_q_epoch, tgen);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        nb_tx_release(&g_nb_tx[1], tgen);
        if (netbroker_sys_net_idx(0, nic_gen, dir == 0 ? NET_OP_TX_IDX : NET_OP_RX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM)
            return -10 - dir;
    }
    u32 si = 62u;
    u64 tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = nb_t_init_tx_locked(1, NB_WAIT_TX, &tgen);
    tx->conn_charged = 1;
    tx->grant_id = 1;
    g_grant_live_conns[1]++;
    tx->transport_inflight_refs = 1;
    g_net_slots[si].state = NET_SLOT_TX_INFLIGHT;
    g_net_slots[si].owner_tx_id = 1;
    g_net_slots[si].owner_tx_gen = tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_tx_release(&g_nb_tx[1], tgen);
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    int draining_ok = (tx->active && tx->state == NB_DRAINING && tx->transport_inflight_refs == 1 && g_grant_live_conns[1] >= 1);
    g_net_slots[si].state = NET_SLOT_TX_DONE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (!draining_ok) return -20;
    nb_wake_loop();
    (void)netbroker_step();
    return (nb_test_in_flight() == 0 && nb_test_grant_live_conns(1) == 0) ? 1 : -21;
}

/* Test late draining RX completion after timeout + immediate tx slot reuse leaves replacement untouched. */
int nb_test_late_rx_reuse_check(void) {
    u32 si = 63u;
    u64 old_tgen = 0, new_tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    old_tgen = ++g_next_net_tx_gen;
    struct nb_tx *tx = nb_t_init_tx_locked(2, NB_ADMITTED, &new_tgen);
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    g_net_slots[si].rx_len = 64;
    g_net_slots[si].owner_tx_id = 2;
    g_net_slots[si].owner_tx_gen = old_tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_process_rx_done_slot(si);
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    int ok = (g_net_slots[si].state == NET_SLOT_FREE && tx->active && tx->tx_gen == new_tgen && tx->state == NB_ADMITTED);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_tx_release(tx, new_tgen);
    return ok && nb_test_in_flight() == 0 ? 1 : -1;
}

/* Test kernel-reserve ticket handoff reuse: A clears fetch_t_idx, B reuses slot, A's nb_tx_release spares B. */
int nb_test_kernel_ticket_handoff_check(void) {
    u64 a_gen = 0, b_gen = 0;
    int kt = (int)REPLY_TICKET_SHARED;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[kt].state != TICKET_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    struct nb_tx *txA = nb_t_init_tx_locked(3, NB_FILES_DONE, &a_gen);
    struct nb_tx *txB = nb_t_init_tx_locked(4, NB_WAIT_FILES, &b_gen);
    u64 tok_b = ++g_next_reply_tok;
    g_ticket_slot_ep[kt]++;
    g_tickets[kt].state = TICKET_LIVE;
    g_tickets[kt].req_dom_id = DOM_KERNEL;
    g_tickets[kt].req_dom_gen = b_gen;
    g_tickets[kt].req_tx_id = 4;
    g_tickets[kt].reply_tok = tok_b;
    g_tickets[kt].slot_ep = g_ticket_slot_ep[kt];
    g_tickets[kt].expires_ns = clock_ns() + 2000000000ull;
    txB->fetch_t_idx = kt;
    txB->fetch_slot_ep = g_ticket_slot_ep[kt];
    txB->fetch_tok = tok_b;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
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
/* Test deferred broker reply after expires_ns and after ticket slot reuse causes zero mutation. */
int nb_test_deferred_reply_expired_check(unsigned dst_s) {
    int ti = 50;
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[ti].state != TICKET_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return -1;
    }
    u64 tok1 = ++g_next_reply_tok;
    g_ticket_slot_ep[ti]++;
    u64 ep1 = g_ticket_slot_ep[ti];
    g_tickets[ti].state = TICKET_LIVE;
    g_tickets[ti].opcode = OP_NET_UDP_DIAL_SEND;
    g_tickets[ti].req_dom_id = doms[dst_s].dom_id;
    g_tickets[ti].req_dom_gen = doms[dst_s].dom_gen;
    g_tickets[ti].dst_dom_id = DOM_KERNEL;
    g_tickets[ti].reply_tok = tok1;
    g_tickets[ti].slot_ep = ep1;
    g_tickets[ti].expires_ns = clock_ns() - 1000ull; /* Already expired before VEC_TIMER ran! */
    spin_unlock_irqrestore(&frame_lock, rf);

    struct nb_tx fake_tx;
    memset(&fake_tx, 0, sizeof fake_tx);
    fake_tx.id = 5;
    fake_tx.active = 1;
    fake_tx.opcode = OP_NET_UDP_DIAL_SEND;
    fake_tx.req_dom_id = doms[dst_s].dom_id;
    fake_tx.req_dom_gen = doms[dst_s].dom_gen;
    fake_tx.reply_t_idx = ti;
    fake_tx.reply_slot_ep = ep1;
    fake_tx.reply_tok = tok1;

    u32 tail_before = g32(doms[dst_s].ring32, 4);
    k_ipc_reply_from_kernel(&fake_tx, CAP_ERR_OK, OUTCOME_COMMITTED, NB_STAGE_NONE, 0, 0, 0);
    u32 tail_after1 = g32(doms[dst_s].ring32, 4);
    if (tail_after1 != tail_before) return -2;

    /* Now reuse ticket slot ti for a brand-new owner (ep2 > ep1, tok2 != tok1) and try late reply with old (ep1, tok1). */
    rf = spin_lock_irqsave(&frame_lock);
    u64 tok2 = ++g_next_reply_tok;
    g_ticket_slot_ep[ti]++;
    g_tickets[ti].state = TICKET_LIVE;
    g_tickets[ti].reply_tok = tok2;
    g_tickets[ti].slot_ep = g_ticket_slot_ep[ti];
    g_tickets[ti].expires_ns = clock_ns() + 2000000000ull;
    spin_unlock_irqrestore(&frame_lock, rf);

    k_ipc_reply_from_kernel(&fake_tx, CAP_ERR_OK, OUTCOME_COMMITTED, NB_STAGE_NONE, 0, 0, 0);
    int ok = 0;
    rf = spin_lock_irqsave(&frame_lock);
    if (g32(doms[dst_s].ring32, 4) == tail_before && g_tickets[ti].state == TICKET_LIVE &&
        g_tickets[ti].reply_tok == tok2)
        ok = 1;
    g_tickets[ti].state = TICKET_FREE;
    g_ticket_slot_ep[ti]++;
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok ? 1 : -3;
}

/* Test R14-03(a): files fetch commit followed by outer ticket expiry before TX admission ->
 * synthetic TICKET_EXPIRED_PENDING merges fetched object provenance into DomainProvLock[dst_s]. */
/* Test R14-03(a): fetch commit + outer ticket expiry before TX merges provenance via TICKET_EXPIRED_PENDING. */
int nb_test_r14_fetch_expire_check(unsigned dst_s) {
    int ti = 51;
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 tok = ++g_next_reply_tok;
    g_ticket_slot_ep[ti]++;
    g_tickets[ti].state = TICKET_EXPIRED_PENDING;
    g_tickets[ti].err_code = CAP_ERR_DEV_TIMEOUT;
    g_tickets[ti].opcode = OP_NET_CONSENT_UDP_SEND;
    g_tickets[ti].req_dom_id = doms[dst_s].dom_id;
    g_tickets[ti].req_dom_gen = doms[dst_s].dom_gen;
    g_tickets[ti].reply_tok = tok;
    g_tickets[ti].slot_ep = g_ticket_slot_ep[ti];
    g_tickets[ti].req_prov_pending = PROV_PEND_OBJ;
    g_tickets[ti].pending_obj_cls = 2u;
    g_tickets[ti].pending_obj_foreign = 0u;
    g_tickets[ti].pending_obj_sinks = 15u;
    spin_unlock_irqrestore(&frame_lock, rf);
    return 1;
}

static void nb_t_set_slot_state(u32 si, u8 state) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = state;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
}

/* Test G_DMA_NET_POOL slot state machine: out-of-state, wrong-dir, stale 23-bit gen, spent, cancelled -> EPERM. */
int nb_test_slot_state_machine_check(u64 nic_gen) {
    u32 si = 58u;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u32 sgen = g_net_slots[si].slot_gen;
    g_net_slots[si].state = NET_SLOT_FREE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    u64 arg = ((u64)sgen << 8) | si;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, arg) != AOS_EPERM) return -1;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, arg) != AOS_EPERM) return -2;

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = nb_t_init_tx_locked(6, NB_WAIT_TX, 0);
    g_netbroker_in_flight--;
    (void)nb_arm_slot_locked(si, NET_SLOT_TX_ARMED, 0u, 6u, nic_gen, g_live_q_epoch, tx->tx_gen);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, arg) != AOS_EPERM) return -3;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)(sgen + 1u) << 8) | si) != AOS_EPERM) return -4;
    nb_t_set_slot_state(si, NET_SLOT_RX_ARMED);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, arg) != AOS_EPERM) return -5;
    nb_t_set_slot_state(si, NET_SLOT_TX_DONE);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, arg) != AOS_EPERM) return -6;
    nb_t_set_slot_state(si, NET_SLOT_RX_DONE);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, arg) != AOS_EPERM) return -7;
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_TX_ARMED;
    tx->posting_closed = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, arg) != AOS_EPERM) return -8;
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_FREE;
    tx->active = 0;
    tx->state = NB_IDLE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return 1;
}

/* Test 8-slot kernel-reserve concurrency under shared-pool saturation and clean timeout drain back to 8. */
int nb_test_kernel_reserve_drain_check(unsigned ap_s) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    u8 saved_used[REPLY_TICKET_SHARED];
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        saved_used[i] = g_tickets[i].state == TICKET_FREE ? 1u : 0u;
        if (saved_used[i]) {
            g_tickets[i].state = TICKET_LIVE;
            g_tickets[i].req_dom_id = 0xfffeu;
            g_tickets[i].expires_ns = clock_ns() + 60000000000ull;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    for (u16 i = 0; i < MAX_NET_TX; ++i) {
        u64 tgen = 0;
        struct nb_tx *tx = nb_t_init_tx_locked(i, NB_WAIT_FILES, &tgen);
        tx->req_dom_id = doms[ap_s].dom_id;
        tx->req_dom_gen = doms[ap_s].dom_gen;
        int kt = (int)(REPLY_TICKET_SHARED + i);
        u64 tok = ++g_next_reply_tok;
        g_ticket_slot_ep[kt]++;
        g_tickets[kt].state = TICKET_EXPIRED_PENDING;
        g_tickets[kt].err_code = CAP_ERR_DEV_TIMEOUT;
        g_tickets[kt].opcode = OP_FS_BROKER_FETCH;
        g_tickets[kt].req_dom_id = DOM_KERNEL;
        g_tickets[kt].req_dom_gen = tgen;
        g_tickets[kt].req_tx_id = i;
        g_tickets[kt].reply_tok = tok;
        g_tickets[kt].slot_ep = g_ticket_slot_ep[kt];
        tx->fetch_t_idx = kt;
        tx->fetch_slot_ep = g_ticket_slot_ep[kt];
        tx->fetch_tok = tok;
        tx->stage_deadline_ns = clock_ns() - 1000ull;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_wake_loop();
    (void)netbroker_step();
    u32 free_kt = 0;
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = REPLY_TICKET_SHARED; i < REPLY_TICKET_CAP; ++i)
        if (g_tickets[i].state == TICKET_FREE) ++free_kt;
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) if (saved_used[i]) g_tickets[i].state = TICKET_FREE;
    spin_unlock_irqrestore(&frame_lock, rf);
    return (free_kt == MAX_NET_TX && nb_test_in_flight() == 0) ? 1 : -1;
}

void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
    u32 dc = 0, ir = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u16 i = 0; i < MAX_NET_TX; ++i) {
        if (g_nb_tx[i].active && g_nb_tx[i].state == NB_DRAINING) {
            dc++;
            ir += g_nb_tx[i].transport_inflight_refs;
        }
    }
    u32 gc = g_grant_live_conns[1];
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (draining_cnt) *draining_cnt = dc;
    if (inflight_refs) *inflight_refs = ir;
    if (grant_conns) *grant_conns = gc;
}

int nb_test_force_vnet_reset_drain(void) {
    if (capstone_net_reset_sync(500) != 0) return -1;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    nb_drain_inflight_slots_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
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
    u32 si = 59u;
    u64 tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = nb_t_init_tx_locked(7, NB_WAIT_RX, &tgen);
    tx->opcode = OP_NET_UDP_DIAL_SEND;
    tx->req_dom_id = DOM_ALIEN_PIC;
    tx->req_dom_gen = old_gen;
    tx->transport_inflight_refs = 1;
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    g_net_slots[si].rx_len = 64;
    g_net_slots[si].owner_tx_id = 7;
    g_net_slots[si].owner_tx_gen = tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    u32 tail_before = g32(doms[new_ap_s].ring32, 4);
    nb_process_rx_done_slot(si);
    if (g32(doms[new_ap_s].ring32, 4) != tail_before) return -1;
    if (doms[new_ap_s].dom_hwm != 0 || doms[new_ap_s].dom_sinks_ceil != 63u) return -2;
    return (nb_test_free_pool_slots() == G_DMA_NET_POOL_FRAMES && nb_test_in_flight() == 0) ? 1 : -3;
}

static u64 nb_t_init_ticket_locked(int idx, u16 op, u32 rdom, u64 rgen, u32 ddom, u64 dgen, u16 tx_id, u64 exp_ns) {
    struct reply_ticket *t = &g_tickets[idx];
    memset(t, 0, sizeof *t);
    u64 tok = ++g_next_reply_tok;
    t->state = TICKET_LIVE;
    t->opcode = op;
    t->req_tx_id = tx_id;
    t->req_dom_id = rdom;
    t->dst_dom_id = ddom;
    t->boot_id = g_boot_id;
    t->req_dom_gen = rgen;
    t->dst_dom_gen = dgen;
    t->reply_tok = tok;
    t->slot_ep = ++g_ticket_slot_ep[idx];
    t->expires_ns = exp_ns;
    t->lease_exp_ms = (exp_ns + 999999ull) / 1000000ull;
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

    int oti = -1, kt = (int)REPLY_TICKET_SHARED;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            oti = (int)i;
            break;
        }
    if (oti < 0 || g_tickets[kt].state != TICKET_FREE || g_nb_tx[5].active) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -3;
    }
    u64 exp_ns = clock_ns() + 2000000000ull, tgen = 0;
    struct nb_tx *tx = nb_t_init_tx_locked(5, NB_WAIT_FILES, &tgen);
    u64 otok = nb_t_init_ticket_locked(oti, OP_NET_CONSENT_UDP_SEND, doms[ap_s].dom_id, doms[ap_s].dom_gen,
                                       DOM_KERNEL, tgen, 0, exp_ns);
    u64 ftok = nb_t_init_ticket_locked(kt, OP_FS_BROKER_FETCH, DOM_KERNEL, tgen,
                                       doms[files_s].dom_id, doms[files_s].dom_gen, 5, exp_ns);
    tx->opcode = OP_NET_CONSENT_UDP_SEND;
    tx->req_dom_id = doms[ap_s].dom_id;
    tx->req_dom_gen = doms[ap_s].dom_gen;
    tx->outer_expires_ns = exp_ns;
    tx->stage_deadline_ns = exp_ns;
    tx->reply_t_idx = oti;
    tx->reply_slot_ep = g_tickets[oti].slot_ep;
    tx->reply_tok = otok;
    tx->fetch_t_idx = kt;
    tx->fetch_slot_ep = g_tickets[kt].slot_ep;
    tx->fetch_tok = ftok;
    tx->cap32_handle = h_consent;
    tx->dest_ip = cb_snap.dest_ip;
    tx->dest_port = cb_snap.dest_port;
    tx->bound_space_id = cb_snap.space_id;
    tx->bound_obj_id = cb_snap.obj_id;
    tx->bound_obj_ver = cb_snap.obj_ver;
    memcpy(tx->bound_photo_cid, cb_snap.photo_cid, 32);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    static u8 fpg[4096];
    memset(fpg, 0, sizeof fpg);
    struct cap_ipc_env *fenv = (struct cap_ipc_env *)fpg;
    fenv->magic = CAP_IPC_MAGIC_LE ^ (mode == 2 ? 1ull : 0ull);
    fenv->version = mode == 3 ? 2u : 1u;
    fenv->opcode = mode == 4 ? (u16)(OP_FS_BROKER_FETCH + 1u) : OP_FS_BROKER_FETCH;
    fenv->err_code = mode == 5 ? CAP_ERR_ARG : CAP_ERR_OK;
    fenv->src_dom_id = doms[files_s].dom_id;
    fenv->src_dom_gen = doms[files_s].dom_gen;
    u8 *pl = fpg + 72;
    p32(pl, 0, 1u);
    p32(pl, 4, 0u);
    p32(pl, 8, 31u);
    p32(pl, 12, cb_snap.obj_meta_epoch);
    u16 claimed_dlen = mode == 0 ? 64u : 16u, rep_plen = mode == 0 ? 28u : 44u;
    pl[16] = (u8)(claimed_dlen & 0xffu);
    pl[17] = (u8)(claimed_dlen >> 8);
    p64(pl, 20, sp_ep);
    memcpy(pl + 28, "SUBSTITUTED_DATA", 16);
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
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES}, bogus_mac[6] = {0xde, 0xad, 0xbe, 0xef, 0x00, 0x01};
    static const u8 peer_ip[4] = {10, 42, 0, 1}, good_ip[4] = {10, 42, 0, 2}, bogus_ip[4] = {10, 42, 0, 99};
    u32 si = 57u;
    int oti = -1;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            oti = (int)i;
            break;
        }
    if (oti < 0 || g_nb_tx[5].active || g_net_slots[si].state != NET_SLOT_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    u64 exp_ns = clock_ns() + 2000000000ull, tgen = 0;
    struct nb_tx *tx = nb_t_init_tx_locked(5, NB_WAIT_RX, &tgen);
    u64 otok = nb_t_init_ticket_locked(oti, OP_NET_UDP_DIAL_SEND, doms[ap_s].dom_id, doms[ap_s].dom_gen,
                                       DOM_KERNEL, tgen, 0, exp_ns);
    tx->opcode = OP_NET_UDP_DIAL_SEND;
    tx->req_dom_id = doms[ap_s].dom_id;
    tx->req_dom_gen = doms[ap_s].dom_gen;
    tx->outer_expires_ns = exp_ns;
    tx->reply_t_idx = oti;
    tx->reply_slot_ep = g_tickets[oti].slot_ep;
    tx->reply_tok = otok;
    tx->dest_ip = 0x0a2a0001u;
    tx->dest_port = 4242u;
    tx->src_port = 40123u;
    tx->wire_op_id = 0x112233445566ull;
    tx->grant_slot_ep = 1ull;
    tx->transport_inflight_refs = 1u;
    for (unsigned i = 0; i < 32u; ++i) tx->tx_payload_sha256[i] = (u8)(0xa0u + i);

    u8 fmeta[64];
    memcpy(fmeta + 0, bad_mac ? bogus_mac : guest_mac, 6);
    memcpy(fmeta + 6, CAP_PEER_MAC, 6);
    memcpy(fmeta + 12, peer_ip, 4);
    memcpy(fmeta + 16, bad_mac ? good_ip : bogus_ip, 4);
    u16 fsp = 4242u, fdp = 40123u;
    __builtin_memcpy(fmeta + 20, &fsp, 2);
    __builtin_memcpy(fmeta + 22, &fdp, 2);
    p64(fmeta, 24, tx->wire_op_id);
    memcpy(fmeta + 32, tx->tx_payload_sha256, 32);
    u8 *base = nb_pa_ptr(nb_slot_pa(si));
    memset(base, 0, PG);
    if (knb_test_leaf_build_forged_rx(base, PG, fmeta, sizeof fmeta) != 102) {
        g_tickets[oti].state = TICKET_FREE;
        memset(tx, 0, sizeof *tx);
        g_netbroker_in_flight--;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -2;
    }
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    g_net_slots[si].rx_len = (u16)(VIRTIO_NET_HDR_SIZE + 14 + 20 + 8 + 48);
    g_net_slots[si].owner_tx_id = 5;
    g_net_slots[si].owner_tx_gen = tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    nb_process_rx_done_slot(si);
    if (out_tok) *out_tok = otok;
    return 1;
}

/* Inject a VirtIO-Net RX used-ring completion with used_len = 0x10066 (> PG) and verify netbroker_on_irq
 * latches DMA quarantine instead of truncating used_len to 16-bit 0x66 (102 B). */
int nb_test_rx_used_len_overflow_check(void) {
    u32 si = 56u;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    vq_reset(RXQ, VQ_LEN);
    g_rx_desc_slot[0] = (int)si;
    g_net_slots[si].state = NET_SLOT_RX_INFLIGHT;
    g_net_slots[si].rx_len = 0;
    /* Publish used[0] = {id=0, len=0x10066} into RXQ used ring and bump used.idx = 1. */
    p32(RXQ, VQ_USED + 4, 0u);
    p32(RXQ, VQ_USED + 8, 0x10066u);
    RXQ[VQ_USED + 2] = 1u;
    RXQ[VQ_USED + 3] = 0u;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    netbroker_on_irq();

    int ok = capstone_dma_quarantined() && !g_nic_live && g_net_slots[si].state != NET_SLOT_RX_DONE;
    return ok ? 1 : -1;
}

/* Timer tick on an expired NB_DRAINING stage deadline MUST wake the deferred loop (an unexpired one MUST NOT), so a
 * silently dropped in-flight descriptor is retired without other NIC traffic. Retries a spurious unrelated wake. */
int nb_test_draining_timer_wake_check(void) {
    u64 dl = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < MAX_NET_TX && dl == 0; ++i)
        if (g_nb_tx[i].active && g_nb_tx[i].state == NB_DRAINING) dl = g_nb_tx[i].stage_deadline_ns;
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
    memset(&g_nb_tx[0], 0, sizeof g_nb_tx[0]);
    g_nb_tx[0].id = 0;
    g_nb_tx[0].active = 1;
    g_nb_tx[0].tx_gen = 9001ull;
    g_nb_tx[0].opcode = OP_NET_CONSENT_UDP_SEND;
    g_nb_tx[0].reply_t_idx = -1;
    memset(&g_net_slots[0], 0, sizeof g_net_slots[0]);
    g_net_slots[0].state = NET_SLOT_TX_ARMED;
    g_net_slots[0].slot_gen = 1u;
    g_net_slots[0].drv_gen = drv_gen;
    g_net_slots[0].q_epoch = saved_qep;
    g_net_slots[0].owner_tx_id = 0;
    g_net_slots[0].owner_tx_gen = 9001ull;
    g_net_slots[0].tx_len = 64u;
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

    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int saved_live = g_nic_live;
    int saved_rst = g_nic_resetting;
    u64 saved_owner = g_nic_owner_gen;
    struct nb_tx saved_tx = g_nb_tx[0];
    g_nic_live = 1;
    g_nic_resetting = 0;
    g_nic_owner_gen = saved_owner ? saved_owner : 77ull;
    memset(&g_nb_tx[0], 0, sizeof g_nb_tx[0]);
    g_nb_tx[0].id = 0;
    g_nb_tx[0].active = 1;
    g_nb_tx[0].tx_gen = ++g_next_net_tx_gen;
    g_nb_tx[0].opcode = OP_NET_CONSENT_UDP_SEND;
    g_nb_tx[0].req_dom_id = DOM_ALIEN_PIC;
    g_nb_tx[0].req_dom_gen = doms[ap_s].dom_gen;
    g_nb_tx[0].reply_t_idx = -1;
    g_nb_tx[0].fetch_t_idx = -1;
    g_nb_tx[0].cap32_handle = cap32_handle;
    g_nb_tx[0].bound_space_id = 2;
    g_nb_tx[0].bound_obj_id = 1;
    g_nb_tx[0].bound_obj_ver = 1;
    g_nb_tx[0].obj_meta_epoch = 1;
    g_nb_tx[0].obj_space_epoch = g_space_epoch[2];
    g_nb_tx[0].dest_ip = 0x0a2a0001u;
    g_nb_tx[0].dest_port = 4242u;
    g_nb_tx[0].obj_conf_cls = 0;
    g_nb_tx[0].obj_origin_foreign = 0;
    g_nb_tx[0].obj_allowed_sinks = 63u;
    g_nb_tx[0].pending_prov_flags = 0;
    g_nb_tx[0].outer_expires_ns = clock_ns() + 2000000000ull;
    memcpy(g_nb_tx[0].bound_photo_cid, cid, 32);
    g_netbroker_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    nb_tx_admit_and_arm(&g_nb_tx[0], 1, payload, 16u);

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u16 fl = cap_rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull);
    int cap32_unburned = ((fl & CAP32_FLAG_LIVE) != 0) && g_consent_bind[h_slot].active;
    int any_armed = 0;
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i)
        if (g_net_slots[i].state == NET_SLOT_TX_ARMED || g_net_slots[i].state == NET_SLOT_TX_INFLIGHT) any_armed = 1;
    spin_unlock_irqrestore(&permit_lock, prf);
    g_nb_tx[0] = saved_tx;
    g_nic_live = saved_live;
    g_nic_resetting = saved_rst;
    g_nic_owner_gen = saved_owner;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return (cap32_unburned && !any_armed) ? 1 : (cap32_unburned ? -2 : -3);
}
#endif
