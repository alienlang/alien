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

static void nb_reset_desc_maps_locked(void) {
    for (unsigned i = 0; i < VQ_N; ++i) {
        g_tx_desc_slot[i] = -1;
        g_rx_desc_slot[i] = -1;
    }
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

static u16 inet_csum_fold(u32 sum) {
    while (sum >> 16) sum = (sum & 0xffffu) + (sum >> 16);
    return (u16)(~sum & 0xffffu);
}

static u16 ipv4_hdr_csum(const u8 *hdr) {
    u32 sum = 0;
    for (unsigned i = 0; i < 20; i += 2) sum += ((u32)hdr[i] << 8) | hdr[i + 1];
    return inet_csum_fold(sum);
}

static u16 udp_v4_csum(const u8 src_ip[4], const u8 dst_ip[4], const u8 *udp, u32 ulen) {
    u32 sum = 0;
    sum += ((u32)src_ip[0] << 8) | src_ip[1];
    sum += ((u32)src_ip[2] << 8) | src_ip[3];
    sum += ((u32)dst_ip[0] << 8) | dst_ip[1];
    sum += ((u32)dst_ip[2] << 8) | dst_ip[3];
    sum += 17u + ulen;
    for (u32 i = 0; i + 1 < ulen; i += 2) sum += ((u32)udp[i] << 8) | udp[i + 1];
    if (ulen & 1u) sum += (u32)udp[ulen - 1] << 8;
    u16 c = inet_csum_fold(sum);
    return c == 0 ? 0xffffu : c;
}

static int udp_v4_csum_valid(const u8 src_ip[4], const u8 dst_ip[4], const u8 *udp, u32 ulen) {
    u16 rx_csum = (u16)(((u16)udp[6] << 8) | udp[7]);
    if (rx_csum == 0) return 1;
    u32 sum = 0;
    sum += ((u32)src_ip[0] << 8) | src_ip[1];
    sum += ((u32)src_ip[2] << 8) | src_ip[3];
    sum += ((u32)dst_ip[0] << 8) | dst_ip[1];
    sum += ((u32)dst_ip[2] << 8) | dst_ip[3];
    sum += 17u + ulen;
    for (u32 i = 0; i + 1 < ulen; i += 2) sum += ((u32)udp[i] << 8) | udp[i + 1];
    if (ulen & 1u) sum += (u32)udp[ulen - 1] << 8;
    return inet_csum_fold(sum) == 0;
}

static void slot_retire_or_free_locked(u32 idx) {
    struct net_pool_slot *sl = &g_net_slots[idx];
    memset(nb_pa_ptr(nb_slot_pa(idx)), 0, PG);
    sl->tx_len = 0;
    sl->rx_len = 0;
    sl->owner_tx_id = 0;
    sl->owner_tx_gen = 0;
    if (sl->slot_gen + 1u >= NET_SLOT_GEN_MAX) {
        sl->slot_gen = NET_SLOT_GEN_MAX;
        sl->state = NET_SLOT_RETIRED;
    } else {
        sl->slot_gen++;
        sl->state = NET_SLOT_FREE;
    }
}

void netbroker_boot_init(void) {
    memset(g_net_slots, 0, sizeof g_net_slots);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
        g_net_slots[i].state = NET_SLOT_FREE;
        g_net_slots[i].slot_gen = 1u;
        memset(nb_pa_ptr(nb_slot_pa(i)), 0, PG);
    }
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
    if (rr == 0) {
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
    u8 *pg = nb_pa_ptr(rpa);
    memset(pg, 0, PG);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = tx->opcode;
    env->err_code = err_code;
    env->flags = 0;
    env->src_dom_id = DOM_KERNEL;
    env->reserved2 = 0;
    env->src_dom_gen = tx->tx_gen;
    env->cap32_handle = 0;
    env->arg0 = outcome;
    env->arg1 = stage;
    env->arg2 = 0;
    env->arg3 = tx->ipc_op_id;
    if (plen > 0 && payload && plen <= 4096u - 72u) memcpy(pg + 72, payload, plen);

    u64 msg = cap_msg_rep_env(tx->opcode, err_code, plen, tx->req_tag);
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
                u8 desc[32];
                memset(desc, 0, sizeof desc);
                p64(desc, 0, msg);
                p32(desc, 8, DOM_KERNEL);
                desc[14] = (u8)(mk + 1);
                desc[15] = stamp_peer_prov ? (u8)((1u & 7u) | ((1u & 7u) << 3)) : 0u;
                p64(desc, 16, tx->tx_gen);
                p64(desc, 24, tx->reply_tok);
                if (ipc_ring_push32(dst->ring32, 528, desc, 32) == 0) {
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

    if (!committed) {
        memset(nb_pa_ptr(rpa), 0, PG);
        rf = spin_lock_irqsave(&frame_lock);
        frame_free_locked(rpa);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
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
    u8 *pg = nb_pa_ptr(fpa);
    memset(pg, 0, PG);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = OP_FS_BROKER_FETCH;
    env->src_dom_id = DOM_KERNEL;
    env->src_dom_gen = tx->tx_gen;
    env->arg3 = tx->tx_gen;
    p64(pg + 72, 0, tx->bound_space_id);
    p64(pg + 72, 8, tx->bound_obj_id);
    p64(pg + 72, 16, tx->bound_obj_ver);
    memcpy(pg + 72 + 24, tx->bound_photo_cid, 32);

    u64 msg = cap_msg_req_env(OP_FS_BROKER_FETCH, 56u, (u16)(tx->tx_gen & 0x3fffu));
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
            ft->req_tag = (u16)(tx->tx_gen & 0x3fffu);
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

            u8 desc[32];
            memset(desc, 0, sizeof desc);
            p64(desc, 0, msg);
            p32(desc, 8, DOM_KERNEL);
            desc[14] = (u8)(mk + 1);
            desc[15] = 0;
            p64(desc, 16, tx->tx_gen);
            p64(desc, 24, ftok);
            if (ipc_ring_push32(files->ring32, 528, desc, 32) == 0) {
                frame_owner[(fpa - G_POOL) / PG] = (u8)(fs + 1);
                __atomic_add_fetch(&files->pages, 1, __ATOMIC_RELAXED);
                files->move_pa[mk] = fpa;
                files->move_slot_owner_gen[mk] = files->dom_gen;
                files->move_slot_state[mk] = MOVE_SLOT_PUBLISHED;
                tx->fetch_t_idx = kt;
                tx->fetch_slot_ep = ft->slot_ep;
                tx->fetch_tok = ftok;
                tx->state = NB_WAIT_FILES;
                u64 dl = now_ns + 500000000ull;
                if (tx->outer_expires_ns > 50000000ull && dl > tx->outer_expires_ns - 50000000ull)
                    dl = tx->outer_expires_ns - 50000000ull;
                tx->stage_deadline_ns = dl;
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

    if (!ok) {
        memset(nb_pa_ptr(fpa), 0, PG);
        rf = spin_lock_irqsave(&frame_lock);
        frame_free_locked(fpa);
        spin_unlock_irqrestore(&frame_lock, rf);
    }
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
    if (va) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
            frame_owner[((u64)pa - G_POOL) / PG] != d + 1) {
            rf = spin_lock_irqsave(&frame_lock);
            if (tx->active && tx->tx_gen == reserved_tx_gen) {
                tx->active = 0;
                tx->state = NB_IDLE;
                if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
            return;
        }
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) {
            rf = spin_lock_irqsave(&frame_lock);
            if (tx->active && tx->tx_gen == reserved_tx_gen) {
                tx->active = 0;
                tx->state = NB_IDLE;
                if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
            }
            spin_unlock_irqrestore(&frame_lock, rf);
            f[F_RAX] = (u64)AOS_ERR_MOVED;
            return;
        }
        invlpg(va);
        if (ncpu > 1) {
            u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
            if (mask != 0) {
                i64 tw = cap_tlb_shoot_sync(mask, va);
                if (tw < 0) {
                    print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                    rf = spin_lock_irqsave(&frame_lock);
                    frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_RECLAIM;
                    __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
                    if (tx->active && tx->tx_gen == reserved_tx_gen) {
                        tx->active = 0;
                        tx->state = NB_IDLE;
                        if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
                    }
                    spin_unlock_irqrestore(&frame_lock, rf);
                    doms[d].quarantined = 1;
                    f[F_RAX] = (u64)AOS_EIO;
                    return;
                }
            }
        }
        rf = spin_lock_irqsave(&frame_lock);
        frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_TRANSIT;
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        moved_pa = (u64)pa;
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
    memset(eg_args, 0, sizeof eg_args);
    eg_args[0] = (live_oid == OBJ_NETBROKER && live_kind == OBJ_KIND_NETBROKER) ? 1 : 0;
    eg_args[1] = 1;
    eg_args[2] = g_boot_id;
    eg_args[3] = g_boot_id;
    eg_args[4] = doms[d].dom_id;
    eg_args[5] = doms[d].dom_id;
    eg_args[6] = doms[d].dom_gen;
    eg_args[7] = doms[d].dom_gen;
    eg_args[8] = cap_obj_ep;
    eg_args[9] = live_obj_ep > 0 ? (u64)live_obj_ep : 0;
    eg_args[10] = cap_slot_ep ? cap_slot_ep : 1;
    eg_args[11] = live_slot_ep ? live_slot_ep : 1;
    eg_args[12] = 4; /* SINK-IPC-LOCAL */
    eg_args[13] = doms[d].dom_hwm;
    eg_args[14] = doms[d].dom_fhwm;
    eg_args[15] = doms[d].dom_sinks_ceil;
    eg_args[16] = 4;
    eg_args[17] = now_ms;
    eg_args[18] = 0;

    i64 err = 0;
    if (doms[d].ipc_closed || !tx->active || tx->tx_gen != reserved_tx_gen) err = AOS_ESTALE;
    else if (capstone_dma_quarantined()) err = AOS_EIO;
    else if (capstone_afs_writer_reserved_locked(d)) err = AOS_EAGAIN; /* reserved AlienFS writer: egress frozen */
    else if (live_oid != OBJ_NETBROKER || live_kind != OBJ_KIND_NETBROKER || (u64)live_obj_ep != cap_obj_ep ||
             live_slot_ep != cap_slot_ep)
        err = AOS_EREVOKED;
    else if (cap_egress_allowed(eg_args, sizeof eg_args) != 1)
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
        if (moved_pa) {
            memset(nb_pa_ptr(moved_pa), 0, PG);
            rf = spin_lock_irqsave(&frame_lock);
            frame_free_locked(moved_pa);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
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
    if (va) {
        i64 pa = upt_lookup(dom_pt(d), PG, (i64)va, 1);
        if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
            frame_owner[((u64)pa - G_POOL) / PG] != d + 1) {
            f[F_RAX] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
            return;
        }
        if (upt_tomb(dom_pt(d), PG, (i64)va) != pa) {
            f[F_RAX] = (u64)AOS_ERR_MOVED;
            return;
        }
        invlpg(va);
        if (ncpu > 1) {
            u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
            if (mask != 0) {
                i64 tw = cap_tlb_shoot_sync(mask, va);
                if (tw < 0) {
                    print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                    rf = spin_lock_irqsave(&frame_lock);
                    frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_RECLAIM;
                    __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
                    spin_unlock_irqrestore(&frame_lock, rf);
                    doms[d].quarantined = 1;
                    f[F_RAX] = (u64)AOS_EIO;
                    return;
                }
            }
        }
        rf = spin_lock_irqsave(&frame_lock);
        frame_owner[((u64)pa - G_POOL) / PG] = KERNEL_TRANSIT;
        __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
        spin_unlock_irqrestore(&frame_lock, rf);
        moved_pa = (u64)pa;
    }

    /* Step 3: Under DomainProvLock -> FrameLock -> PermitLock: cap_egress_allowed + atomic commit into tx->staging_pa. */
    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns();
    u64 now_ms = now_ns / 1000000ull;
    if (now_ms < 1) now_ms = 1;

    u64 eg_args[19];
    memset(eg_args, 0, sizeof eg_args);
    eg_args[0] = (t->state == TICKET_LIVE) ? 1 : 0;
    eg_args[1] = 1;
    eg_args[2] = t->boot_id;
    eg_args[3] = g_boot_id;
    eg_args[4] = t->dst_dom_id;
    eg_args[5] = doms[d].dom_id;
    eg_args[6] = t->dst_dom_gen;
    eg_args[7] = doms[d].dom_gen;
    eg_args[8] = t->reply_tok;
    eg_args[9] = t->reply_tok;
    eg_args[10] = t->slot_ep;
    eg_args[11] = g_ticket_slot_ep[t_idx];
    eg_args[12] = 4;
    eg_args[13] = doms[d].dom_hwm;
    eg_args[14] = doms[d].dom_fhwm;
    eg_args[15] = doms[d].dom_sinks_ceil;
    eg_args[16] = 4;
    eg_args[17] = now_ms;
    eg_args[18] = t->lease_exp_ms;

    i64 err = 0;
    if (t->state != TICKET_LIVE || now_ns > t->expires_ns || t->reply_tok != rtok ||
        t->dst_dom_id != doms[d].dom_id || t->dst_dom_gen != doms[d].dom_gen)
        err = AOS_EREVOKED;
    else if (!tx->active || tx->state != NB_WAIT_FILES || tx->tx_gen != expected_tx_gen || tx->fetch_t_idx != t_idx ||
             tx->fetch_slot_ep != t->slot_ep || tx->fetch_tok != rtok)
        err = AOS_ESTALE;
    else if (cap_egress_allowed(eg_args, sizeof eg_args) != 1)
        err = AOS_EPERM;

    if (err != 0) {
        spin_unlock_irqrestore(&permit_lock, prf);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        if (moved_pa) {
            memset(nb_pa_ptr(moved_pa), 0, PG);
            rf = spin_lock_irqsave(&frame_lock);
            frame_free_locked(moved_pa);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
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
        int env_ok = 0;
        if (moved_pa && rep_plen >= 28u && rep_plen <= 4096u - 72u) {
            const u8 *pg = nb_pa_ptr(moved_pa);
            const struct cap_ipc_env *fenv = (const struct cap_ipc_env *)pg;
            const u8 *pl = pg + 72;
            u16 dlen = cap_rd_u16(pl, 16);
            if (fenv->magic == CAP_IPC_MAGIC_LE && fenv->version == 1 && fenv->opcode == OP_FS_BROKER_FETCH &&
                fenv->err_code == CAP_ERR_OK && 28u + (u32)dlen == (u32)rep_plen) {
                tx->obj_conf_cls = g32(pl, 0);
                tx->obj_origin_foreign = g32(pl, 4);
                tx->obj_allowed_sinks = g32(pl, 8);
                tx->obj_meta_epoch = g32(pl, 12);
                tx->obj_data_len = dlen;
                tx->obj_space_epoch = g64(pl, 20);
                tx->pending_prov_flags |= PROV_PEND_OBJ;
                /* Record onto outer caller ReplyTicket.req_prov_pending (R14-03) while holding FrameLock! */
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
                env_ok = 1;
            }
        }
        if (!env_ok) {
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
    if (capstone_dma_quarantined() || !netbroker_nic_is_live_locked(caller_dom_gen)) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    struct net_pool_slot *sl = &g_net_slots[slot_idx];
    u8 expect_state = (op == NET_OP_TX_IDX) ? NET_SLOT_TX_ARMED : NET_SLOT_RX_ARMED;
    if (sl->state != expect_state || sl->slot_gen != arg_gen || sl->drv_gen != caller_dom_gen ||
        sl->q_epoch != g_live_q_epoch) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    u16 tid = sl->owner_tx_id;
    if (tid >= MAX_NET_TX) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }
    struct nb_tx *tx = &g_nb_tx[tid];
    if (!tx->active || tx->tx_gen != sl->owner_tx_gen || tx->posting_closed) {
        spin_unlock_irqrestore(&frame_lock, rf);
        return AOS_EPERM;
    }

    if (op == NET_OP_TX_IDX) {
        int d_idx = -1;
        for (unsigned k = 0; k < VQ_N; ++k) {
            if (g_tx_desc_slot[k] < 0) {
                d_idx = (int)k;
                break;
            }
        }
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
        int d_idx = -1;
        for (unsigned k = 0; k < VQ_N; ++k) {
            if (g_rx_desc_slot[k] < 0) {
                d_idx = (int)k;
                break;
            }
        }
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
    for (unsigned iter = 0; iter < VQ_N * 2u; ++iter) {
        i64 u = vq_take(TXQ, VQ_LEN);
        if (u == -1) break;
        if (u < 0) {
            capstone_blk_quarantine_latch_locked();
            g_nic_live = 0;
            woke = 1;
            break;
        }
        u32 desc_id = (u32)(u & 0xffu);
        if (desc_id >= VQ_N || g_tx_desc_slot[desc_id] < 0) {
            capstone_blk_quarantine_latch_locked();
            g_nic_live = 0;
            woke = 1;
            break;
        }
        u32 si = (u32)g_tx_desc_slot[desc_id];
        g_tx_desc_slot[desc_id] = -1;
        if (si < G_DMA_NET_POOL_FRAMES && g_net_slots[si].state == NET_SLOT_TX_INFLIGHT) {
            g_net_slots[si].state = NET_SLOT_TX_DONE;
            woke = 1;
        }
    }
    for (unsigned iter = 0; iter < VQ_N * 2u; ++iter) {
        i64 u = vq_take(RXQ, VQ_LEN);
        if (u == -1) break;
        if (u < 0) {
            capstone_blk_quarantine_latch_locked();
            g_nic_live = 0;
            woke = 1;
            break;
        }
        u32 desc_id = (u32)(u & 0xffu);
        u32 used_len = (u32)((u64)u >> 8);
        if (desc_id >= VQ_N || g_rx_desc_slot[desc_id] < 0 || used_len > PG) {
            capstone_blk_quarantine_latch_locked();
            g_nic_live = 0;
            woke = 1;
            break;
        }
        u32 si = (u32)g_rx_desc_slot[desc_id];
        g_rx_desc_slot[desc_id] = -1;
        if (used_len > PG) {
            capstone_blk_quarantine_latch_locked();
            g_nic_live = 0;
            woke = 1;
            break;
        }
        if (si < G_DMA_NET_POOL_FRAMES && g_net_slots[si].state == NET_SLOT_RX_INFLIGHT) {
            g_net_slots[si].rx_len = (u16)(used_len & 0xffffu);
            g_net_slots[si].state = NET_SLOT_RX_DONE;
            woke = 1;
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

/* ---- Build Ethernet II + IPv4 + UDP + "AOSREQ1\0" || u64_le(wire_op_id) || payload into G_DMA_NET_POOL[slot] ---- */
static u16 build_udp_tx_frame(u32 slot_idx, u32 dst_ip_be_val, u16 src_port, u16 dst_port, u64 wire_op_id,
                              const u8 *payload, u16 plen) {
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    static const u8 src_ip[4] = {10, 42, 0, 2};
    u8 dst_ip[4] = {(u8)(dst_ip_be_val >> 24), (u8)((dst_ip_be_val >> 16) & 0xffu),
                    (u8)((dst_ip_be_val >> 8) & 0xffu), (u8)(dst_ip_be_val & 0xffu)};
    u8 *base = nb_pa_ptr(nb_slot_pa(slot_idx));
    memset(base, 0, PG);
    u8 *f = base + VIRTIO_NET_HDR_SIZE;
    memcpy(f, CAP_PEER_MAC, 6);
    memcpy(f + 6, guest_mac, 6);
    f[12] = 0x08;
    f[13] = 0x00;

    u16 udp_len = (u16)(8u + 16u + plen);
    u16 ip_len = (u16)(20u + udp_len);
    u8 *ip = f + 14;
    ip[0] = 0x45;
    ip[2] = (u8)(ip_len >> 8);
    ip[3] = (u8)(ip_len & 0xffu);
    ip[4] = (u8)((wire_op_id >> 8) & 0xffu);
    ip[5] = (u8)(wire_op_id & 0xffu);
    ip[6] = 0x40;
    ip[8] = 64;
    ip[9] = 17;
    memcpy(ip + 12, src_ip, 4);
    memcpy(ip + 16, dst_ip, 4);
    u16 ics = ipv4_hdr_csum(ip);
    ip[10] = (u8)(ics >> 8);
    ip[11] = (u8)(ics & 0xffu);

    u8 *udp = ip + 20;
    udp[0] = (u8)(src_port >> 8);
    udp[1] = (u8)(src_port & 0xffu);
    udp[2] = (u8)(dst_port >> 8);
    udp[3] = (u8)(dst_port & 0xffu);
    udp[4] = (u8)(udp_len >> 8);
    udp[5] = (u8)(udp_len & 0xffu);

    u8 *up = udp + 8;
    memcpy(up, "AOSREQ1\0", 8);
    p64(up, 8, wire_op_id);
    if (plen > 0) memcpy(up + 16, payload, plen);
    u16 ucs = udp_v4_csum(src_ip, dst_ip, udp, udp_len);
    udp[6] = (u8)(ucs >> 8);
    udp[7] = (u8)(ucs & 0xffu);
    return (u16)(14u + ip_len);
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

    if (capstone_dma_quarantined() || !g_nic_live) {
        deny_err = CAP_ERR_NET_RESET;
        deny_stage = NB_STAGE_TRANSPORT;
    } else if (os_net_zone_ok(zone, gr ? gr->cap_zones : 2, doms[rs].untrusted, 0) != 1) {
        deny_err = CAP_ERR_DST;
        deny_stage = NB_STAGE_ZONE;
    } else if (!gr) {
        deny_err = CAP_ERR_DST;
        deny_stage = NB_STAGE_GRANT;
    } else if (16u + (u32)plen > gr->max_req_bytes) {
        deny_err = CAP_ERR_SIZE;
        deny_stage = NB_STAGE_NONE;
    }

    struct consent_bind *cb = 0;
    u64 h_slot = 0, h_gen = 0;
    if (deny_err == CAP_ERR_OK && is_consent) {
        h_slot = tx->cap32_handle & 0xffffffffull;
        h_gen = tx->cap32_handle >> 32;
        if (h_slot >= 32 || h_gen == 0) {
            deny_err = CAP_ERR_ARG;
            deny_stage = NB_STAGE_CAP32;
        } else {
            cb = &g_consent_bind[h_slot];
            u16 fl = cap_rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull);
            u32 se = g32(g_cap32_tbl, h_slot * 32ull + 20ull);
            u64 oid = g64(g_cap32_tbl, h_slot * 32ull);
            u64 cep = g64(g_cap32_tbl, h_slot * 32ull + 8ull);
            i64 live_ep = oid < 64 ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1;

            if (cb->dst_dom_id != tx->req_dom_id) {
                deny_err = CAP_ERR_PERM;
                deny_stage = NB_STAGE_OWNER;
            } else if (cb->dst_dom_gen != tx->req_dom_gen) {
                deny_err = CAP_ERR_STALE;
                deny_stage = NB_STAGE_EPOCH;
            } else if (!cb->active) {
                deny_err = CAP_ERR_REVOKED;
                deny_stage = NB_STAGE_CAP32;
            } else if (cb->space_id >= 4ull || cb->presented_egress_epoch != g_live_egress_epoch ||
                       (g_space_epoch[cb->space_id] & 1ull) != 0 || g_space_needs_reconcile[cb->space_id] ||
                       capstone_afs_halt_serialized() || /* store halt, serialized with Cut 1 */
                       cb->picker_space_epoch != g_space_epoch[cb->space_id] ||
                       tx->obj_space_epoch != cb->picker_space_epoch ||
                       cb->obj_meta_epoch != tx->obj_meta_epoch) {
                deny_err = CAP_ERR_STALE;
                deny_stage = NB_STAGE_EPOCH;
            } else if ((fl & (CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT)) != (CAP32_FLAG_LIVE | CAP32_FLAG_ONESHOT) ||
                       (u64)se != h_gen || live_ep <= 0 || (u64)live_ep != cep || now_ms > cb->expiry_ms) {
                deny_err = CAP_ERR_REVOKED;
                deny_stage = NB_STAGE_CAP32;
            } else if (cb->dest_ip != tx->dest_ip || cb->dest_port != tx->dest_port || cb->proto != 17u ||
                       cb->sink != 16u) {
                deny_err = CAP_ERR_PERM;
                deny_stage = NB_STAGE_CAP32;
            }
        }
    }

    /* Check provenance, dial_allowed_core(conn_room=1), and tx_chunk_ok (read-only). */
    if (deny_err == CAP_ERR_OK) {
        u64 zsink = (zone == 1) ? 8ull : 16ull;
        if (os_net_prov_ok(doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil, (i64)zsink) != 1) {
            deny_err = CAP_ERR_PERM;
            deny_stage = NB_STAGE_PROV;
        } else {
            u64 d_args[36] = {
                1, 1, g_boot_id, g_boot_id, tx->req_dom_id, tx->req_dom_id, tx->req_dom_gen, tx->req_dom_gen,
                1, 1, 1, 1, now_ms, 0, 0, doms[rs].untrusted, doms[rs].dom_hwm, doms[rs].dom_fhwm,
                doms[rs].dom_sinks_ceil, 0, gr->cap_ops, gr->cap_flags, gr->cap_sinks, gr->cap_zones, gr->cap_schemes,
                gr->cap_tls, gr->dest_port, gr->dest_port, 1, 32, tx->dest_port, (u64)zone, 1, 1, 0, 1};
            u64 t_args[27] = {
                1, 0, 1, 1, 1, g_boot_id, g_boot_id, tx->req_dom_id, tx->req_dom_id, tx->req_dom_gen, tx->req_dom_gen,
                1, 1, 1, 1, 1, 1, now_ms, 0, 0, doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil, zsink,
                0, 16ull + plen, gr->max_req_bytes};
            if (os_net_dial_allowed_core(d_args, sizeof d_args) != 1 ||
                os_net_tx_chunk_ok(t_args, sizeof t_args) != 1) {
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
        int free_slot = -1;
        for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i) {
            if (g_net_slots[i].state == NET_SLOT_FREE && g_net_slots[i].slot_gen < NET_SLOT_GEN_MAX) {
                free_slot = (int)i;
                break;
            }
        }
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
            g_grant_live_conns[gr->grant_id]++;
            tx->conn_charged = 1;
            tx->grant_id = gr->grant_id;
            tx->grant_slot_ep = gr->grant_id;
            tx->wire_op_id = ++g_next_wire_op_id;
            tx->src_port = (u16)(40000u + (tx->wire_op_id & 0x3fffu));
            u16 flen = build_udp_tx_frame((u32)armed_slot, tx->dest_ip, tx->src_port, tx->dest_port, tx->wire_op_id,
                                          payload, plen);
            struct net_pool_slot *sl = &g_net_slots[armed_slot];
            sl->state = NET_SLOT_TX_ARMED;
            sl->tx_len = flen;
            sl->drv_gen = g_nic_owner_gen;
            sl->q_epoch = g_live_q_epoch;
            sl->owner_tx_id = tx->id;
            sl->owner_tx_gen = tx->tx_gen;
            armed_gen = sl->slot_gen;
            tx->state = NB_WAIT_TX;
            u64 dl = now_ns + 500000000ull;
            if (tx->outer_expires_ns > 50000000ull && dl > tx->outer_expires_ns - 50000000ull)
                dl = tx->outer_expires_ns - 50000000ull;
            tx->stage_deadline_ns = dl;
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

    /* Validate Ethernet II + IPv4 + UDP + 48-byte "AOSRCPT1" || u64_le(wire_op_id) || sha256(payload). */
    u64 now_ms = clock_ns() / 1000000ull;
    if (now_ms < 1) now_ms = 1;
    if (rx_bytes < VIRTIO_NET_HDR_SIZE + 14 + 20 + 8 + 48) {
        k_ipc_reply_from_kernel(tx, CAP_ERR_NET_PROTO, OUTCOME_SPENT_INDETERMINATE, NB_STAGE_NONE, 0, 0, 1);
        nb_tx_release(tx, cap_tx_gen);
        return;
    }
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    const u8 *f = rx_tmp + VIRTIO_NET_HDR_SIZE;
    u16 flen = (u16)(rx_bytes - VIRTIO_NET_HDR_SIZE);
    const u8 *ip = f + 14;
    const u8 *udp = ip + 20;
    const u8 *up = udp + 8;
    u16 ip_len = (u16)(((u16)ip[2] << 8) | ip[3]);
    u32 r_src_ip = ((u32)ip[12] << 24) | ((u32)ip[13] << 16) | ((u32)ip[14] << 8) | ip[15];
    u32 r_dst_ip = ((u32)ip[16] << 24) | ((u32)ip[17] << 16) | ((u32)ip[18] << 8) | ip[19];
    u16 r_sport = (u16)(((u16)udp[0] << 8) | udp[1]);
    u16 r_dport = (u16)(((u16)udp[2] << 8) | udp[3]);
    u16 r_ulen = (u16)(((u16)udp[4] << 8) | udp[5]);
    u64 r_op_id = g64(up, 8);
    u64 obs_chunk = (r_ulen >= 8u && 14u + ip_len <= flen && r_ulen == ip_len - 20u) ? (u64)(r_ulen - 8u) : 0ull;
    u64 slot_ep = tx->grant_slot_ep ? tx->grant_slot_ep : 1ull;

    u64 rx_args[25] = {
        1, 0, 1, slot_ep, slot_ep, g_boot_id, g_boot_id, cap_req_dom, cap_req_dom, cap_req_gen, cap_req_gen,
        g_live_net_ep, g_live_net_ep, g_live_q_epoch, g_live_q_epoch, g_nic_live ? 1ull : 0ull, 1, now_ms, 0,
        capstone_dma_quarantined() ? 1ull : 0ull, obs_in_cls, obs_in_sinks, 0, obs_chunk, 1400};
    int rx_ok = (os_net_rx_chunk_ok(rx_args, sizeof rx_args) == 1) && flen >= 14 + 20 + 8 + 48 &&
                cap_mem_eq(f, guest_mac, 6) && cap_mem_eq(f + 6, CAP_PEER_MAC, 6) && f[12] == 0x08 && f[13] == 0x00 &&
                ip[0] == 0x45 && ip[9] == 17 && ((ip[6] & 0x3fu) | ip[7]) == 0 && ip_len >= 20u + 8u + 48u &&
                14u + ip_len <= flen && ipv4_hdr_csum(ip) == 0 && r_src_ip == tx->dest_ip && r_dst_ip == 0x0a2a0002u &&
                r_sport == tx->dest_port && r_dport == tx->src_port && r_ulen == 8 + 48 && r_ulen == ip_len - 20u &&
                udp_v4_csum_valid(ip + 12, ip + 16, udp, r_ulen) && cap_mem_eq(up, (const u8 *)"AOSRCPT1", 8) &&
                r_op_id == tx->wire_op_id && cap_mem_eq(up + 16, tx->tx_payload_sha256, 32);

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
        g_live_q_epoch++;
        nb_reset_desc_maps_locked();
        for (u32 s = 0; s < G_DMA_NET_POOL_FRAMES; ++s) {
            u8 ss = g_net_slots[s].state;
            if (ss == NET_SLOT_RX_INFLIGHT || ss == NET_SLOT_TX_INFLIGHT || ss == NET_SLOT_RX_DONE ||
                ss == NET_SLOT_TX_DONE) {
                u16 otid = g_net_slots[s].owner_tx_id;
                u64 otgen = g_net_slots[s].owner_tx_gen;
                slot_retire_or_free_locked(s);
                if (otid < MAX_NET_TX && g_nb_tx[otid].active && g_nb_tx[otid].tx_gen == otgen) {
                    if (g_nb_tx[otid].transport_inflight_refs > 0) g_nb_tx[otid].transport_inflight_refs--;
                    nb_tx_finalize_drained_locked(&g_nb_tx[otid]);
                }
            }
        }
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
            if (!tx->req_pa) {
                k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
                continue;
            }
            const u8 *pg = nb_pa_ptr(tx->req_pa);
            const struct cap_ipc_env *env = (const struct cap_ipc_env *)pg;
            if (env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != tx->opcode) {
                k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
                continue;
            }
            tx->ipc_op_id = env->arg3;

            if (tx->opcode == OP_NET_RECV) {
                k_ipc_reply_from_kernel(tx, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                nb_tx_release(tx, tx_gen);
                continue;
            }
            if (tx->opcode == OP_NET_UDP_DIAL_SEND) {
                if (tx->payload_len < 8u) {
                    k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                    continue;
                }
                const u8 *pl = pg + 72;
                tx->dest_ip = g32(pl, 0);
                tx->dest_port = cap_rd_u16(pl, 4);
                tx->data_len = cap_rd_u16(pl, 6);
                if (8u + (u32)tx->data_len != tx->payload_len || tx->data_len == 0 || tx->data_len > 1384u) {
                    k_ipc_reply_from_kernel(tx, tx->data_len > 1384u ? CAP_ERR_SIZE : CAP_ERR_ARG, OUTCOME_CLEAN_NONE,
                                            NB_STAGE_NONE, 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                    continue;
                }
                nb_tx_admit_and_arm(tx, 0, pl + 8, tx->data_len);
                continue;
            }
            if (tx->opcode == OP_NET_CONSENT_UDP_SEND) {
                if (tx->payload_len != 16u) {
                    k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                    continue;
                }
                const u8 *pl = pg + 72;
                u64 h = g64(pl, 0);
                u32 dip = g32(pl, 8);
                u16 dport = cap_rd_u16(pl, 12);
                u16 res = cap_rd_u16(pl, 14);
                if (res != 0 || h != env->cap32_handle) {
                    k_ipc_reply_from_kernel(tx, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, NB_STAGE_NONE, 0, 0, 0);
                    nb_tx_release(tx, tx_gen);
                    continue;
                }
                tx->cap32_handle = h;
                tx->dest_ip = dip;
                tx->dest_port = dport;

                /* Anti-oracle ownership-first check BEFORE Cap32 generation/revocation check (NEG-5C)! */
                u64 h_slot = h & 0xffffffffull;
                u64 h_gen = h >> 32;
                u16 pre_err = CAP_ERR_OK;
                u64 pre_stage = NB_STAGE_NONE;
                u64 prf = spin_lock_irqsave(&permit_lock);
                if (h_slot >= 32 || h_gen == 0) {
                    pre_err = CAP_ERR_ARG;
                    pre_stage = NB_STAGE_CAP32;
                } else {
                    const struct consent_bind *cb = &g_consent_bind[h_slot];
                    if (cb->dst_dom_id != tx->req_dom_id) {
                        pre_err = CAP_ERR_PERM;
                        pre_stage = NB_STAGE_OWNER;
                    } else if (cb->dst_dom_gen != tx->req_dom_gen) {
                        pre_err = CAP_ERR_STALE;
                        pre_stage = NB_STAGE_EPOCH;
                    } else if (!cb->active) {
                        pre_err = CAP_ERR_REVOKED;
                        pre_stage = NB_STAGE_CAP32;
                    } else if (cb->space_id >= 4ull || cb->presented_egress_epoch != g_live_egress_epoch ||
                               (g_space_epoch[cb->space_id] & 1ull) != 0 || g_space_needs_reconcile[cb->space_id] ||
                               cb->picker_space_epoch != g_space_epoch[cb->space_id]) {
                        pre_err = CAP_ERR_STALE;
                        pre_stage = NB_STAGE_EPOCH;
                    } else {
                        u16 fl = cap_rd_u16(g_cap32_tbl, h_slot * 32ull + 26ull);
                        u32 se = g32(g_cap32_tbl, h_slot * 32ull + 20ull);
                        u64 now_ms = clock_ns() / 1000000ull;
                        if (now_ms < 1) now_ms = 1;
                        if ((fl & 3u) != 3u || (u64)se != h_gen || now_ms > cb->expiry_ms) {
                            pre_err = CAP_ERR_REVOKED;
                            pre_stage = NB_STAGE_CAP32;
                        } else {
                            tx->bound_space_id = cb->space_id;
                            tx->bound_obj_id = cb->obj_id;
                            tx->bound_obj_ver = cb->obj_ver;
                            memcpy(tx->bound_photo_cid, cb->photo_cid, 32);
                        }
                    }
                }
                spin_unlock_irqrestore(&permit_lock, prf);
                if (pre_err != CAP_ERR_OK) {
                    k_ipc_reply_from_kernel(tx, pre_err, OUTCOME_CLEAN_NONE, pre_stage, 0, 0, 0);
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
                for (u32 s = 0; s < G_DMA_NET_POOL_FRAMES; ++s) {
                    if (g_net_slots[s].state == NET_SLOT_FREE && g_net_slots[s].slot_gen < NET_SLOT_GEN_MAX) {
                        rx_slot = (int)s;
                        break;
                    }
                }
                if (rx_slot >= 0) {
                    struct net_pool_slot *sl = &g_net_slots[rx_slot];
                    sl->state = NET_SLOT_RX_ARMED;
                    sl->drv_gen = g_nic_owner_gen;
                    sl->q_epoch = g_live_q_epoch;
                    sl->owner_tx_id = tx->id;
                    sl->owner_tx_gen = tx->tx_gen;
                    rx_gen = sl->slot_gen;
                    tx->state = NB_WAIT_RX;
                    u64 dl = now_ns + 500000000ull;
                    if (tx->outer_expires_ns > 50000000ull && dl > tx->outer_expires_ns - 50000000ull)
                        dl = tx->outer_expires_ns - 50000000ull;
                    tx->stage_deadline_ns = dl;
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
    u32 cnt = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u32 i = 0; i < G_DMA_NET_POOL_FRAMES; ++i)
        if (g_net_slots[i].state == NET_SLOT_FREE) ++cnt;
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

void nb_test_saturate_inflight(int hold) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (hold) {
        for (u16 i = 0; i < MAX_NET_TX; ++i) {
            if (!g_nb_tx[i].active) {
                memset(&g_nb_tx[i], 0, sizeof g_nb_tx[i]);
                g_nb_tx[i].id = i;
                g_nb_tx[i].active = 1;
                g_nb_tx[i].state = NB_RESERVED;
                g_nb_tx[i].tx_gen = ++g_next_net_tx_gen;
                g_nb_tx[i].reply_t_idx = -1;
                g_nb_tx[i].fetch_t_idx = -1;
                g_nb_tx[i].req_dom_id = 0xfffeu;
                g_netbroker_in_flight++;
            }
        }
    } else {
        for (u16 i = 0; i < MAX_NET_TX; ++i) {
            if (g_nb_tx[i].active && g_nb_tx[i].req_dom_id == 0xfffeu) {
                g_nb_tx[i].active = 0;
                g_nb_tx[i].state = NB_IDLE;
                if (g_netbroker_in_flight > 0) g_netbroker_in_flight--;
            }
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
}

/* Test stale-generation nb_tx_release(tx, old_tx_gen) after slot reuse leaves replacement intact. */
int nb_test_stale_tx_release_check(void) {
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = &g_nb_tx[0];
    if (tx->active) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    memset(tx, 0, sizeof *tx);
    tx->id = 0;
    tx->active = 1;
    tx->state = NB_ADMITTED;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    u64 old_gen = ++g_next_net_tx_gen;
    tx->tx_gen = old_gen;
    g_netbroker_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    /* Release old_gen cleanly, then immediately reuse slot 0 with new_gen. */
    nb_tx_release(tx, old_gen);

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (tx->active || g_netbroker_in_flight != 0) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -2;
    }
    memset(tx, 0, sizeof *tx);
    tx->id = 0;
    tx->active = 1;
    tx->state = NB_ADMITTED;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    u64 new_gen = ++g_next_net_tx_gen;
    tx->tx_gen = new_gen;
    g_netbroker_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    /* Delayed stale-gen release MUST be a no-op! */
    nb_tx_release(tx, old_gen);

    int ok = 0;
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (tx->active && tx->tx_gen == new_gen && g_netbroker_in_flight == 1) ok = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    nb_tx_release(tx, new_gen);
    return ok && nb_test_in_flight() == 0 ? 1 : -3;
}

/* Test nb_tx_release vs NET_OP_TX_IDX / NET_OP_RX_IDX submission races (both winners). */
int nb_test_teardown_vs_idx_race(u64 nic_gen) {
    /* Winner 1: teardown wins before NET_OP_TX_IDX & NET_OP_RX_IDX -> slot invalidated -> AOS_EPERM! */
    for (int dir = 0; dir < 2; ++dir) {
        u32 si = (u32)(60 + dir);
        u32 sgen = 0;
        u64 tgen = 0;
        spin_lock(&net_slot_lock);
        u64 rf = spin_lock_irqsave(&frame_lock);
        struct nb_tx *tx = &g_nb_tx[1];
        memset(tx, 0, sizeof *tx);
        tx->id = 1;
        tx->active = 1;
        tx->state = dir == 0 ? NB_WAIT_TX : NB_WAIT_RX;
        tx->reply_t_idx = -1;
        tx->fetch_t_idx = -1;
        tgen = ++g_next_net_tx_gen;
        tx->tx_gen = tgen;
        g_netbroker_in_flight++;
        struct net_pool_slot *sl = &g_net_slots[si];
        sl->state = dir == 0 ? NET_SLOT_TX_ARMED : NET_SLOT_RX_ARMED;
        sl->drv_gen = nic_gen;
        sl->q_epoch = g_live_q_epoch;
        sl->owner_tx_id = 1;
        sl->owner_tx_gen = tgen;
        sgen = sl->slot_gen;
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);

        /* Teardown runs first. */
        nb_tx_release(&g_nb_tx[1], tgen);
        i64 rc = netbroker_sys_net_idx(0, nic_gen, dir == 0 ? NET_OP_TX_IDX : NET_OP_RX_IDX,
                                       ((u64)sgen << 8) | (u64)si);
        if (rc != AOS_EPERM) return -10 - dir;
    }

    /* Winner 2: submission already promoted slot to INFLIGHT -> nb_tx_release enters NB_DRAINING holding credit! */
    u32 si = 62u;
    u64 tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = &g_nb_tx[1];
    memset(tx, 0, sizeof *tx);
    tx->id = 1;
    tx->active = 1;
    tx->state = NB_WAIT_TX;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    tx->conn_charged = 1;
    tx->grant_id = 1;
    g_grant_live_conns[1]++;
    tx->transport_inflight_refs = 1;
    tgen = ++g_next_net_tx_gen;
    tx->tx_gen = tgen;
    g_netbroker_in_flight++;
    g_net_slots[si].state = NET_SLOT_TX_INFLIGHT;
    g_net_slots[si].owner_tx_id = 1;
    g_net_slots[si].owner_tx_gen = tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    nb_tx_release(&g_nb_tx[1], tgen);

    /* Must be NB_DRAINING with credit STILL held! */
    int draining_ok = 0;
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (tx->active && tx->state == NB_DRAINING && tx->transport_inflight_refs == 1 && g_grant_live_conns[1] >= 1)
        draining_ok = 1;
    /* Simulate confirmed device TX_DONE completion so netbroker_step retires it cleanly. */
    g_net_slots[si].state = NET_SLOT_TX_DONE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (!draining_ok) return -20;

    nb_wake_loop();
    (void)netbroker_step();
    if (nb_test_in_flight() != 0 || nb_test_grant_live_conns(1) != 0) return -21;
    return 1;
}

/* Test late draining RX completion after timeout + immediate tx slot reuse leaves replacement untouched. */
int nb_test_late_rx_reuse_check(void) {
    u32 si = 63u;
    u64 old_tgen = 0, new_tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = &g_nb_tx[2];
    memset(tx, 0, sizeof *tx);
    tx->id = 2;
    tx->active = 1;
    tx->state = NB_ADMITTED;
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    old_tgen = ++g_next_net_tx_gen;
    new_tgen = ++g_next_net_tx_gen;
    tx->tx_gen = new_tgen;
    g_netbroker_in_flight++;
    /* Slot 63 carries a late RX_DONE belonging to old_tgen (NOT new_tgen!). */
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    g_net_slots[si].rx_len = 64;
    g_net_slots[si].owner_tx_id = 2;
    g_net_slots[si].owner_tx_gen = old_tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    nb_process_rx_done_slot(si);

    int ok = 0;
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    if (g_net_slots[si].state == NET_SLOT_FREE && tx->active && tx->tx_gen == new_tgen && tx->state == NB_ADMITTED)
        ok = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    nb_tx_release(tx, new_tgen);
    return ok && nb_test_in_flight() == 0 ? 1 : -1;
}

/* Test internal kernel-reserve ticket handoff reuse: A finishes fetch (clears fetch_t_idx=-1) ->
 * B allocates that same kernel-reserve ticket slot -> A calls nb_tx_release -> B's ticket untouched! */
int nb_test_kernel_ticket_handoff_check(void) {
    u64 a_gen = 0, b_gen = 0;
    int kt = (int)REPLY_TICKET_SHARED; /* slot 56 */
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[kt].state != TICKET_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    struct nb_tx *txA = &g_nb_tx[3];
    struct nb_tx *txB = &g_nb_tx[4];
    memset(txA, 0, sizeof *txA);
    memset(txB, 0, sizeof *txB);
    txA->id = 3; txA->active = 1; txA->state = NB_FILES_DONE; txA->reply_t_idx = -1; txA->fetch_t_idx = -1;
    a_gen = ++g_next_net_tx_gen; txA->tx_gen = a_gen;
    txB->id = 4; txB->active = 1; txB->state = NB_WAIT_FILES; txB->reply_t_idx = -1;
    b_gen = ++g_next_net_tx_gen; txB->tx_gen = b_gen;
    g_netbroker_in_flight += 2;

    /* B allocates recycled kernel ticket kt. */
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

    /* A releases cleanly; MUST NOT touch B's ticket kt! */
    nb_tx_release(txA, a_gen);

    int ok = 0;
    rf = spin_lock_irqsave(&frame_lock);
    if (g_tickets[kt].state == TICKET_LIVE && g_tickets[kt].reply_tok == tok_b && g_tickets[kt].req_dom_gen == b_gen)
        ok = 1;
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

/* Test G_DMA_NET_POOL slot state machine: out-of-state, wrong-direction, stale 23-bit slot_gen,
 * spent (TX_DONE/RX_DONE), and cancelled slots -> AOS_EPERM. */
int nb_test_slot_state_machine_check(u64 nic_gen) {
    u32 si = 58u;
    u32 sgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    sgen = g_net_slots[si].slot_gen;
    g_net_slots[si].state = NET_SLOT_FREE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    /* 1. FREE slot -> both TX_IDX and RX_IDX must fail AOS_EPERM. */
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -1;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -2;

    /* 2. TX_ARMED slot: wrong direction (RX_IDX) and stale slot_gen (sgen+1) must fail AOS_EPERM. */
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = &g_nb_tx[6];
    memset(tx, 0, sizeof *tx);
    tx->id = 6; tx->active = 1; tx->state = NB_WAIT_TX; tx->tx_gen = ++g_next_net_tx_gen;
    tx->reply_t_idx = -1; tx->fetch_t_idx = -1;
    g_net_slots[si].state = NET_SLOT_TX_ARMED;
    g_net_slots[si].drv_gen = nic_gen;
    g_net_slots[si].q_epoch = g_live_q_epoch;
    g_net_slots[si].owner_tx_id = 6;
    g_net_slots[si].owner_tx_gen = tx->tx_gen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -3;
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)(sgen + 1u) << 8) | si) != AOS_EPERM) return -4;

    /* 3. RX_ARMED slot: wrong direction (TX_IDX) must fail AOS_EPERM. */
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_RX_ARMED;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -5;

    /* 4. Spent (TX_DONE / RX_DONE) and cancelled (posting_closed=1) -> AOS_EPERM. */
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_TX_DONE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -6;

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_RX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -7;

    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_TX_ARMED;
    tx->posting_closed = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    if (netbroker_sys_net_idx(0, nic_gen, NET_OP_TX_IDX, ((u64)sgen << 8) | si) != AOS_EPERM) return -8;

    /* Restore clean state. */
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    g_net_slots[si].state = NET_SLOT_FREE;
    tx->active = 0;
    tx->state = NB_IDLE;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);
    return 1;
}

/* Test 8-slot kernel-reserve concurrency while Ring-3 saturates shared slots [0..55] AND timing out
 * 8 internal OP_FS_BROKER_FETCH calls draining all 8 kernel tickets cleanly back to 8! */
int nb_test_kernel_reserve_drain_check(unsigned ap_s) {
    /* 1. Temporarily occupy all 56 shared Ring-3 ticket slots [0..55]. */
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

    /* 2. Allocate & time out 8 internal kernel-reserve tickets [56..63] via NB_WAIT_FILES -> netbroker_step drain! */
    u64 tgens[MAX_NET_TX];
    spin_lock(&net_slot_lock);
    rf = spin_lock_irqsave(&frame_lock);
    for (u16 i = 0; i < MAX_NET_TX; ++i) {
        struct nb_tx *tx = &g_nb_tx[i];
        memset(tx, 0, sizeof *tx);
        tx->id = i;
        tx->active = 1;
        tx->state = NB_WAIT_FILES;
        tx->req_dom_id = doms[ap_s].dom_id;
        tx->req_dom_gen = doms[ap_s].dom_gen;
        tx->reply_t_idx = -1;
        tgens[i] = ++g_next_net_tx_gen;
        tx->tx_gen = tgens[i];
        g_netbroker_in_flight++;

        int kt = (int)(REPLY_TICKET_SHARED + i);
        g_ticket_slot_ep[kt]++;
        u64 tok = ++g_next_reply_tok;
        g_tickets[kt].state = TICKET_EXPIRED_PENDING;
        g_tickets[kt].err_code = CAP_ERR_DEV_TIMEOUT;
        g_tickets[kt].opcode = OP_FS_BROKER_FETCH;
        g_tickets[kt].req_dom_id = DOM_KERNEL;
        g_tickets[kt].req_dom_gen = tgens[i];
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

    /* Count free kernel-reserve tickets [56..63] -> MUST be 8! */
    u32 free_kt = 0;
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = REPLY_TICKET_SHARED; i < REPLY_TICKET_CAP; ++i)
        if (g_tickets[i].state == TICKET_FREE) ++free_kt;
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        if (saved_used[i]) g_tickets[i].state = TICKET_FREE;
    }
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
    g_live_q_epoch++;
    nb_reset_desc_maps_locked();
    for (u32 s = 0; s < G_DMA_NET_POOL_FRAMES; ++s) {
        u8 ss = g_net_slots[s].state;
        if (ss == NET_SLOT_TX_INFLIGHT || ss == NET_SLOT_RX_INFLIGHT || ss == NET_SLOT_TX_DONE ||
            ss == NET_SLOT_RX_DONE) {
            u16 otid = g_net_slots[s].owner_tx_id;
            u64 otgen = g_net_slots[s].owner_tx_gen;
            slot_retire_or_free_locked(s);
            if (otid < MAX_NET_TX && g_nb_tx[otid].active && g_nb_tx[otid].tx_gen == otgen) {
                if (g_nb_tx[otid].transport_inflight_refs > 0) g_nb_tx[otid].transport_inflight_refs--;
                nb_tx_finalize_drained_locked(&g_nb_tx[otid]);
            }
        }
    }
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

/* Test delayed RX arrival after alien-pic respawn (g2 > g1): zero reply to g2, clean provenance on g2,
 * and baseline 64-slot G_DMA_NET_POOL free capacity! */
int nb_test_delayed_respawn_check(u64 old_gen, unsigned new_ap_s) {
    u32 si = 59u;
    u64 tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct nb_tx *tx = &g_nb_tx[7];
    memset(tx, 0, sizeof *tx);
    tx->id = 7;
    tx->active = 1;
    tx->state = NB_WAIT_RX;
    tx->opcode = OP_NET_UDP_DIAL_SEND;
    tx->req_dom_id = DOM_ALIEN_PIC;
    tx->req_dom_gen = old_gen; /* Stale incarnation g1! */
    tx->reply_t_idx = -1;
    tx->fetch_t_idx = -1;
    tx->transport_inflight_refs = 1;
    tgen = ++g_next_net_tx_gen;
    tx->tx_gen = tgen;
    g_netbroker_in_flight++;
    g_net_slots[si].state = NET_SLOT_RX_DONE;
    g_net_slots[si].rx_len = 64;
    g_net_slots[si].owner_tx_id = 7;
    g_net_slots[si].owner_tx_gen = tgen;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    u32 tail_before = g32(doms[new_ap_s].ring32, 4);
    nb_process_rx_done_slot(si);
    u32 tail_after = g32(doms[new_ap_s].ring32, 4);

    if (tail_after != tail_before) return -1;
    if (doms[new_ap_s].dom_hwm != 0 || doms[new_ap_s].dom_sinks_ceil != 63u) return -2;
    if (nb_test_free_pool_slots() != G_DMA_NET_POOL_FRAMES || nb_test_in_flight() != 0) return -3;
    return 1;
}

/* Inject a forged OP_FS_BROKER_FETCH reply from files_s for h_consent:
 * mode 0 = framing mismatch (rep_plen=28, obj_data_len=64 -> trailing page overread);
 * mode 1 = valid framing (rep_plen=44, obj_data_len=16) with substituted bytes (AOSB1 CID != bound_photo_cid);
 * modes 2..5 = valid framing with one corrupted envelope field (magic, version, opcode, err_code). */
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
    u64 otok = 0, ftok = 0, tgen = 0;
    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        if (g_tickets[i].state == TICKET_FREE) {
            oti = (int)i;
            break;
        }
    }
    if (oti < 0 || g_tickets[kt].state != TICKET_FREE || g_nb_tx[5].active) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -3;
    }
    u64 now_ns = clock_ns();
    u64 exp_ns = now_ns + 2000000000ull;
    u64 exp_ms = (exp_ns + 999999ull) / 1000000ull;
    tgen = ++g_next_net_tx_gen;
    otok = ++g_next_reply_tok;
    ftok = ++g_next_reply_tok;

    struct reply_ticket *ot = &g_tickets[oti];
    memset(ot, 0, sizeof *ot);
    ot->state = TICKET_LIVE;
    ot->opcode = OP_NET_CONSENT_UDP_SEND;
    ot->req_dom_id = doms[ap_s].dom_id;
    ot->dst_dom_id = DOM_KERNEL;
    ot->boot_id = g_boot_id;
    ot->req_dom_gen = doms[ap_s].dom_gen;
    ot->dst_dom_gen = tgen;
    ot->reply_tok = otok;
    ot->slot_ep = ++g_ticket_slot_ep[oti];
    ot->expires_ns = exp_ns;
    ot->lease_exp_ms = exp_ms;

    struct reply_ticket *ft = &g_tickets[kt];
    memset(ft, 0, sizeof *ft);
    ft->state = TICKET_LIVE;
    ft->opcode = OP_FS_BROKER_FETCH;
    ft->req_tx_id = 5;
    ft->req_dom_id = DOM_KERNEL;
    ft->dst_dom_id = doms[files_s].dom_id;
    ft->boot_id = g_boot_id;
    ft->req_dom_gen = tgen;
    ft->dst_dom_gen = doms[files_s].dom_gen;
    ft->reply_tok = ftok;
    ft->slot_ep = ++g_ticket_slot_ep[kt];
    ft->expires_ns = exp_ns;
    ft->lease_exp_ms = exp_ms;

    struct nb_tx *tx = &g_nb_tx[5];
    memset(tx, 0, sizeof *tx);
    tx->id = 5;
    tx->active = 1;
    tx->state = NB_WAIT_FILES;
    tx->opcode = OP_NET_CONSENT_UDP_SEND;
    tx->req_dom_id = doms[ap_s].dom_id;
    tx->req_dom_gen = doms[ap_s].dom_gen;
    tx->tx_gen = tgen;
    tx->outer_expires_ns = exp_ns;
    tx->stage_deadline_ns = exp_ns;
    tx->reply_t_idx = oti;
    tx->reply_slot_ep = ot->slot_ep;
    tx->reply_tok = otok;
    tx->fetch_t_idx = kt;
    tx->fetch_slot_ep = ft->slot_ep;
    tx->fetch_tok = ftok;
    tx->cap32_handle = h_consent;
    tx->dest_ip = cb_snap.dest_ip;
    tx->dest_port = cb_snap.dest_port;
    tx->bound_space_id = cb_snap.space_id;
    tx->bound_obj_id = cb_snap.obj_id;
    tx->bound_obj_ver = cb_snap.obj_ver;
    memcpy(tx->bound_photo_cid, cb_snap.photo_cid, 32);
    g_netbroker_in_flight++;
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&net_slot_lock);

    static u8 fpg[4096];
    memset(fpg, 0, sizeof fpg);
    struct cap_ipc_env *fenv = (struct cap_ipc_env *)fpg;
    fenv->magic = CAP_IPC_MAGIC_LE;
    fenv->version = 1;
    fenv->opcode = OP_FS_BROKER_FETCH;
    fenv->err_code = CAP_ERR_OK;
    fenv->src_dom_id = doms[files_s].dom_id;
    fenv->src_dom_gen = doms[files_s].dom_gen;
    if (mode == 2) fenv->magic ^= 1ull;
    if (mode == 3) fenv->version = 2;
    if (mode == 4) fenv->opcode = (u16)(OP_FS_BROKER_FETCH + 1u);
    if (mode == 5) fenv->err_code = CAP_ERR_ARG;
    u8 *pl = fpg + 72;
    p32(pl, 0, 1u);
    p32(pl, 4, 0u);
    p32(pl, 8, 31u);
    p32(pl, 12, cb_snap.obj_meta_epoch);
    u16 claimed_dlen = mode == 0 ? 64u : 16u;
    u16 rep_plen = mode == 0 ? 28u : (u16)(28u + 16u);
    pl[16] = (u8)(claimed_dlen & 0xffu);
    pl[17] = (u8)(claimed_dlen >> 8);
    p64(pl, 20, sp_ep);
    memcpy(pl + 28, "SUBSTITUTED_DATA", 16);
    if (!dom_copy_to_user(files_s, fva, fpg, sizeof fpg)) return -5;

    u64 fake_f[20];
    memset(fake_f, 0, sizeof fake_f);
    u64 rmsg = cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, rep_plen, 0u);
    netbroker_handle_reply_from_files(files_s, fake_f, rmsg, fva, ftok, kt);
    if (fake_f[F_RAX] != 0) return -6;
    nb_wake_loop();
    (void)netbroker_step();
    if (out_tok) *out_tok = otok;
    return 1;
}

/* Inject an otherwise-valid AOSRCPT1 receipt frame with forged dst IP (bad_mac=0) or forged dst MAC (bad_mac=1). */
int nb_test_rx_forged_dst_inject(unsigned ap_s, int bad_mac, u64 *out_tok) {
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    static const u8 bogus_mac[6] = {0xde, 0xad, 0xbe, 0xef, 0x00, 0x01};
    static const u8 peer_ip[4] = {10, 42, 0, 1};
    static const u8 good_ip[4] = {10, 42, 0, 2};
    static const u8 bogus_ip[4] = {10, 42, 0, 99};
    u32 si = 57u;
    int oti = -1;
    u64 otok = 0, tgen = 0;

    spin_lock(&net_slot_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        if (g_tickets[i].state == TICKET_FREE) {
            oti = (int)i;
            break;
        }
    }
    if (oti < 0 || g_nb_tx[5].active || g_net_slots[si].state != NET_SLOT_FREE) {
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&net_slot_lock);
        return -1;
    }
    u64 now_ns = clock_ns();
    u64 exp_ns = now_ns + 2000000000ull;
    tgen = ++g_next_net_tx_gen;
    otok = ++g_next_reply_tok;

    struct reply_ticket *ot = &g_tickets[oti];
    memset(ot, 0, sizeof *ot);
    ot->state = TICKET_LIVE;
    ot->opcode = OP_NET_UDP_DIAL_SEND;
    ot->req_dom_id = doms[ap_s].dom_id;
    ot->dst_dom_id = DOM_KERNEL;
    ot->boot_id = g_boot_id;
    ot->req_dom_gen = doms[ap_s].dom_gen;
    ot->dst_dom_gen = tgen;
    ot->reply_tok = otok;
    ot->slot_ep = ++g_ticket_slot_ep[oti];
    ot->expires_ns = exp_ns;
    ot->lease_exp_ms = (exp_ns + 999999ull) / 1000000ull;

    struct nb_tx *tx = &g_nb_tx[5];
    memset(tx, 0, sizeof *tx);
    tx->id = 5;
    tx->active = 1;
    tx->state = NB_WAIT_RX;
    tx->opcode = OP_NET_UDP_DIAL_SEND;
    tx->req_dom_id = doms[ap_s].dom_id;
    tx->req_dom_gen = doms[ap_s].dom_gen;
    tx->tx_gen = tgen;
    tx->outer_expires_ns = exp_ns;
    tx->reply_t_idx = oti;
    tx->reply_slot_ep = ot->slot_ep;
    tx->reply_tok = otok;
    tx->dest_ip = 0x0a2a0001u;
    tx->dest_port = 4242u;
    tx->src_port = 40123u;
    tx->wire_op_id = 0x112233445566ull;
    tx->grant_slot_ep = 1ull;
    tx->transport_inflight_refs = 1u;
    for (unsigned i = 0; i < 32u; ++i) tx->tx_payload_sha256[i] = (u8)(0xa0u + i);
    g_netbroker_in_flight++;

    u8 *base = nb_pa_ptr(nb_slot_pa(si));
    memset(base, 0, PG);
    u8 *f = base + VIRTIO_NET_HDR_SIZE;
    memcpy(f, bad_mac ? bogus_mac : guest_mac, 6);
    memcpy(f + 6, CAP_PEER_MAC, 6);
    f[12] = 0x08;
    f[13] = 0x00;
    u8 *ip = f + 14;
    ip[0] = 0x45;
    ip[3] = 20 + 8 + 48;
    ip[6] = 0x40;
    ip[8] = 64;
    ip[9] = 17;
    memcpy(ip + 12, peer_ip, 4);
    memcpy(ip + 16, bad_mac ? good_ip : bogus_ip, 4);
    u16 ics = ipv4_hdr_csum(ip);
    ip[10] = (u8)(ics >> 8);
    ip[11] = (u8)(ics & 0xffu);
    u8 *udp = ip + 20;
    udp[0] = (u8)(4242u >> 8);
    udp[1] = (u8)(4242u & 0xffu);
    udp[2] = (u8)(40123u >> 8);
    udp[3] = (u8)(40123u & 0xffu);
    udp[5] = 8 + 48;
    u8 *up = udp + 8;
    memcpy(up, "AOSRCPT1", 8);
    p64(up, 8, tx->wire_op_id);
    memcpy(up + 16, tx->tx_payload_sha256, 32);
    u16 ucs = udp_v4_csum(peer_ip, bad_mac ? good_ip : bogus_ip, udp, 8 + 48);
    udp[6] = (u8)(ucs >> 8);
    udp[7] = (u8)(ucs & 0xffu);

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
