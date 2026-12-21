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

_Static_assert(sizeof(struct dom) == 1256 && offsetof(struct dom, pages) == 152 &&
                   offsetof(struct dom, dom_id) == 368 && offsetof(struct dom, untrusted) == 376 &&
                   offsetof(struct dom, ipc_closed) == 380 && offsetof(struct dom, ring_reserved) == 388 &&
                   offsetof(struct dom, dom_gen) == 400 && offsetof(struct dom, dom_hwm) == 424 &&
                   offsetof(struct dom, dom_fhwm) == 428 && offsetof(struct dom, dom_sinks_ceil) == 432 &&
                   offsetof(struct dom, ring32) == 456 && offsetof(struct dom, move_pa) == 984 &&
                   offsetof(struct dom, move_slot_state) == 1112 && offsetof(struct dom, move_slot_owner_gen) == 1128 &&
                   sizeof(struct cap_net_grant_row) == 52 && sizeof(struct reply_ticket) == 208 &&
                   G_POOL == 16777216ull && G_POOL_FRAMES == 4096u && G_DMA_NET_POOL_FRAMES == 64 &&
                   G_VDEV_MMIO_SIZE == 512u && VQ_N == 8 && VQ_USED == 256 && VIRTIO_NET_HDR_SIZE == 12,
               "NetBroker struct/constant ABI mismatch with capstone_nb{,2,3,_test}_leaves.aln");

static volatile u32 net_slot_lock;
static u64 g_nb_ctl[2];
static u8 g_nb[17752] __attribute__((aligned(8)));
static u8 g_nb_sha_scratch[512];
#ifdef CAPSTONE_W1_TESTS
static u16 g_test_max_conns_override;
static u32 g_test_extra_grant_dom;
static volatile u64 g_net_idx_calls;
#endif

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *nb_tx_p(u32 tid) {
    return g_nb + 2560 + (u64)(tid & 7u) * 1880u;
}
static inline u8 *nb_caps_of(unsigned d) { return caps_all + d * CAPS_DOM; }
static inline u64 nb_slot_pa(u32 idx) { return G_DMA_NET_POOL + (u64)idx * PG; }
static inline u64 nb_ms_from_ns(u64 ns) { u64 m = ns / 1000000ull; return m ? m : 1ull; }
static inline u64 nb_exp_ms(u64 ns) { u64 m = (ns + 999999ull) / 1000000ull; return m ? m : 1ull; }
static inline u16 nb_g16(const u8 *p, u64 o) {
    u16 v;
    __builtin_memcpy(&v, p + o, 2);
    return v;
}
static inline u64 nb_lock_sf(void) { spin_lock(&net_slot_lock); return spin_lock_irqsave(&frame_lock); }
static inline void nb_unlock_sf(u64 rf) { spin_unlock_irqrestore(&frame_lock, rf); spin_unlock(&net_slot_lock); }

/* ---- Freestanding Typed Alien-S NetBroker Leaf Prototypes (capstone_nb{,2,3}_leaves.aln) ---- */
extern i64 knb_leaf_find_grant(const u8 *grants, i64 glen, i64 ngrants, i64 dom_extra, i64 ip_port);
extern i64 knb_leaf_free_fetch_ticket(u8 *tx, i64 tlen, u8 *tickets, i64 tklen, u8 *eps, i64 elen);
extern i64 knb_leaf_bind_tx_fields(u8 *tx, i64 tlen, const u8 *src, i64 slen, i64 mode);
extern i64 knb_leaf_sys_net_idx_commit(u8 *st, i64 slen, u8 *tickets, i64 tklen, i64 pack, i64 psep);
extern i64 knb_leaf_files_done_apply(u8 *st, i64 slen, u8 *tickets, i64 tklen, const u8 *pg, i64 pglen);
extern i64 knb2_ticket_op(u8 *tickets, i64 tklen, u8 *eps, i64 elen, u8 *m, i64 mlen);
extern i64 knb2_files_reply_check(const u8 *st, i64 slen, const u8 *tickets, i64 tklen, u8 *io, i64 iolen);
extern i64 knb3_st_op(u8 *st, i64 slen, i64 op, i64 a0, i64 a1, i64 a2);
extern i64 knb3_tk_op(u8 *st, i64 slen, const u8 *tickets, i64 tklen, i64 a0, i64 op_a1);
extern i64 knb3_cb_clear(u8 *cb_tbl, i64 cblen, i64 h_slot);
extern i64 knb3_cb_check(const u8 *cb_tbl, i64 cblen, const u8 *c32, i64 c32len, const u8 *p, i64 plen);
extern i64 knb3_step_gate(u8 *ctl, i64 clen, i64 op);
extern i64 knb3_in_tk_commit(u8 *tickets, i64 tklen, u8 *eps, i64 elen, u8 *io, i64 iolen);
extern i64 knb3_pub_move(u8 *doms_p, i64 dlen, u8 *fo, i64 flen, u8 *io, i64 iolen);
extern i64 knb3_send_nic_locked(const u8 *st, i64 slen, u8 *doms_p, i64 dlen, i64 ns, i64 sdg);
extern i64 knb3_tx_release_a(u8 *st, i64 slen, u8 *fo, i64 flen, u8 *io, i64 iolen);
extern i64 knb3_fetch_done(u8 *st, i64 slen, const u8 *io, i64 iolen);
extern i64 knb3_on_irq(u8 *st, i64 slen, u8 *rxq, i64 rlen, u8 *txq, i64 tlen);
extern i64 knb3_net_idx_pub(u8 *q, i64 qlen, u8 *vnet, i64 vlen, i64 d_tx_len, i64 slot_pa);
extern i64 knb3_rx_take_copy(u8 *st, i64 slen, u8 *slot_pg, i64 plen, u8 *io, i64 iolen);
extern i64 knb3_admit_tx_commit(u8 *st, i64 slen, u8 *slot_pg, i64 plen, const u8 *ab, i64 alen);
extern i64 knb3_admit_fsm(const u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *ab, i64 alen);
extern i64 knb3_ipc_in_pre(u8 *st, i64 slen, const u8 *tickets, i64 tklen, u8 *io, i64 iolen);
extern i64 knb3_ipc_in_p2(const u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *io, i64 iolen);
extern i64 knb3_in_commit(u8 *st, i64 slen, u8 *fo, i64 flen, const u8 *io, i64 iolen);
extern i64 knb3_ipc_out_prep(const u8 *st, i64 slen, u8 *pg, i64 plen, u8 *io, i64 iolen);
extern i64 knb3_ipc_out_arm(const u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *io, i64 iolen);
extern i64 knb3_step_tx_act1(u8 *st, i64 slen, const u8 *req_pg, i64 plen, i64 tid);
extern i64 knb3_bsp_fsm(u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *ctx, i64 clen);
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_ctx_prep(u8 *tc, i64 tclen, const u8 *doms_p, i64 dlen, i64 s0_s1, i64 q_p);
extern i64 knb_test_leaf_ctrl(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_test_leaf_run_step(u8 *tc, i64 tclen, u8 *st, i64 slen, u8 *tickets, i64 tklen);
extern i64 knb_test_aux_tk(u8 *tc, i64 tclen, u8 *tickets, i64 tklen, u8 *eps, i64 elen);
extern i64 knb_test_aux_rxovf(u8 *rxq, i64 rlen, u8 *st, i64 slen);
extern i64 knb_test_aux_st(u8 *tc, i64 tclen, u8 *st, i64 slen, i64 ph);
extern i64 knb_test_aux_rx57(u8 *tc, i64 tclen, u8 *st, i64 slen, u8 *slot57, i64 s57len);
#endif

static i64 nb_op(i64 op, i64 a0, i64 a1, i64 a2) {
    return knb3_st_op(g_nb, sizeof g_nb, op, a0, a1, a2);
}
static i64 nb_gate(i64 op) {
    return knb3_step_gate((u8 *)g_nb_ctl, sizeof g_nb_ctl, op);
}
static void nb_wake_loop(void) {
    (void)nb_gate(2);
    kick_cpu(0);
}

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
    int timed_out = 0;
    if (ncpu > 1) {
        u32 mask = __atomic_load_n(&doms[d].loaded_cpu_mask, __ATOMIC_ACQUIRE) & ((1u << ncpu) - 1u) & ~(1u << cpu_id());
        if (mask != 0 && cap_tlb_shoot_sync(mask, va) < 0) {
            print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
            timed_out = 1;
        }
    }
    u64 rf = spin_lock_irqsave(&frame_lock);
    frame_owner[((u64)pa - G_POOL) / PG] = timed_out ? KERNEL_RECLAIM : KERNEL_TRANSIT;
    __atomic_sub_fetch(&doms[d].pages, 1, __ATOMIC_RELAXED);
    if (timed_out) {
        doms[d].quarantined = 1;
        if (abort_tid >= 0) (void)nb_op(5, abort_tid, (i64)abort_tx_gen, 0);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (timed_out) return AOS_EIO;
    *out_pa = (u64)pa;
    return 0;
}

void netbroker_boot_init(void) {
    (void)nb_op(0, 0, 0, 0);
    nb_scrub_slot_mask(~0ull);
#ifdef CAPSTONE_W1_TESTS
    g_test_max_conns_override = 0;
    g_test_extra_grant_dom = 0;
#endif
    (void)nb_gate(3);
    (void)capstone_net_reinit_queues();
}

int netbroker_nic_is_live_locked(u64 caller_dom_gen) {
    return (int)nb_op(1, (i64)caller_dom_gen, 0, 0);
}
void netbroker_nic_set_owner_locked(u64 new_dom_gen) {
    (void)nb_op(2, (i64)new_dom_gen, capstone_dma_quarantined() ? 1 : 0, 0);
}

void netbroker_nic_close_locked(u64 dying_dom_gen) {
    (void)nb_op(3, (i64)dying_dom_gen, 0, 0);
    capstone_net_mask_pin(1);
    nb_wake_loop();
}

/* ---- Single-owner TX release, kernel->dom IPC, and NIC reset ---- */
static void nb_tx_release(u32 tid, u64 expected_tx_gen) {
    u64 io[6] = {tid, expected_tx_gen, clock_ns(), 0, 0, 0};
    u64 rf = nb_lock_sf();
    if (knb3_tx_release_a(g_nb, sizeof g_nb, frame_owner, sizeof frame_owner, (u8 *)io, sizeof io) == 1) {
        nb_scrub_slot_mask(io[5]);
        (void)knb_leaf_free_fetch_ticket(nb_tx_p(tid), 1880, (u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                         sizeof g_ticket_slot_ep);
    }
    nb_unlock_sf(rf);
    nb_free_reclaim_page(io[3]);
    nb_free_reclaim_page(io[4]);
}

static int nb_merge_prov(u32 dom_id, u64 dom_gen, u8 flags, u32 cls, u32 fgn, u32 snk) {
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    int rs = cap_find_live_slot_by_dom_id(dom_id);
    if (rs >= 0 && doms[rs].dom_gen == dom_gen) {
        if (flags & PROV_PEND_OBJ) cap_merge_prov_locked((unsigned)rs, cls, fgn ? cls : 0u, snk);
        if (flags & PROV_PEND_PEER) cap_merge_prov_locked((unsigned)rs, 1u, 1u, 23u);
    } else {
        rs = -1;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    return rs;
}

static int nb_ipc_out(int is_fetch, u32 tid, u64 eps, u64 outcome, const void *payload, u16 plen) {
    u8 *tx = nb_tx_p(tid);
    if (!is_fetch && tx[7] != 0 &&
        nb_merge_prov(g32(tx, 16), g64(tx, 32), tx[7], g32(tx, 156), g32(tx, 160), g32(tx, 164)) < 0)
        return 0;

    u64 io[34] = {tid, eps, outcome, plen, payload ? 1ull : 0ull, is_fetch ? 1ull : 0ull};
    if (!is_fetch && payload && plen <= 56u) memcpy((u8 *)io + 200, payload, plen);
    u64 pa = frame_alloc(KERNEL_TRANSIT);
    if (is_fetch && !pa) return 0;
    (void)knb3_ipc_out_prep(g_nb, sizeof g_nb, pa ? nb_pa_ptr(pa) : (u8 *)io, pa ? PG : 0, (u8 *)io, sizeof io);
    int ok = 0;
    u64 rf = is_fetch ? nb_lock_sf() : spin_lock_irqsave(&frame_lock);
    int ds = cap_find_live_slot_by_dom_id(is_fetch ? DOM_FILES : (u32)io[32]);
    if (!pa) {
        if (knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                           (u8 *)(io + 12), 96) == 1 &&
            ds >= 0 && doms[ds].dom_gen == io[33])
            cap_wake_slot_under_framelock((unsigned)ds);
        spin_unlock_irqrestore(&frame_lock, rf);
        return 0;
    }
    if (ds >= 0 && cap_dom_is_live_slot((unsigned)ds) && (!is_fetch || capstone_afs_store_open())) {
        u64 now_ns = clock_ns(), ftok = is_fetch ? (g_next_reply_tok + 1) : 0ull;
        u64 arm[8] = {(u64)ds, pa, (u64)is_fetch, tid, now_ns, g_boot_id, ftok, nb_exp_ms(now_ns + 500000000ull)};
        memcpy(io, arm, sizeof arm);
        if (knb3_ipc_out_arm(g_nb, sizeof g_nb, (const u8 *)doms, sizeof doms, (u8 *)io, sizeof io) >= 0) {
            i64 tkr = knb2_ticket_op((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                                     (u8 *)(io + 12), 96);
            if (is_fetch ? (tkr >= 0) : (tkr == 1)) {
                if (is_fetch) g_next_reply_tok = ftok;
                ok = (int)knb3_pub_move((u8 *)doms, sizeof doms, frame_owner, sizeof frame_owner, (u8 *)io, 96);
                if (ok) {
                    cap_wake_slot_under_framelock((unsigned)ds);
                    if (is_fetch) {
                        u64 fd[5] = {tid, (u64)tkr, io[12], ftok, now_ns + 500000000ull};
                        (void)knb3_fetch_done(g_nb, sizeof g_nb, (const u8 *)fd, sizeof fd);
                    }
                } else if (is_fetch) {
                    g_tickets[tkr].state = TICKET_FREE;
                    g_ticket_slot_ep[tkr]++;
                }
            }
        }
    }
    if (!ok) frame_owner[(pa - G_POOL) / PG] = KERNEL_RECLAIM;
    if (is_fetch)
        nb_unlock_sf(rf);
    else
        spin_unlock_irqrestore(&frame_lock, rf);
    if (!ok) nb_free_reclaim_page(pa);
    return ok;
}

static void nb_reply_err_release(u32 tid, u64 tx_gen, u16 err, u64 outcome, u64 stage, int peer) {
    (void)nb_ipc_out(0, tid, ((u64)stage << 32) | ((u64)(peer ? 1u : 0u) << 16) | err, outcome, 0, 0);
    nb_tx_release(tid, tx_gen);
}

static int k_ipc_send_oneway_to_nic(u32 slot_idx, u32 dir, u32 slot_gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int ns = cap_find_live_slot_by_dom_id(DOM_NIC_DRV), ok = 0;
    if (ns >= 0 && cap_dom_is_live_slot((unsigned)ns)) {
        ok = (int)knb3_send_nic_locked(g_nb, sizeof g_nb, (u8 *)doms, sizeof doms, ns,
                                       (i64)(((u64)slot_gen << 32) | ((u64)dir << 16) | slot_idx));
        if (ok) cap_wake_slot_under_framelock((unsigned)ns);
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    return ok;
}

static void nb_nic_reset_run(int is_cut2, unsigned slot, int quiesced) {
    if (is_cut2) capstone_net_clear_owner(slot);
    u64 rf = nb_lock_sf();
    i64 go = nb_op(is_cut2 ? 11 : 10, capstone_dma_quarantined() ? 1 : 0, 0, 0);
    nb_unlock_sf(rf);
    if (!go) return;

    i64 rr = capstone_net_reset_sync(500);
    int still_live = 0, reinit_ok = 0;
    if (is_cut2) {
        if (rr != 0 || !quiesced) {
            rf = spin_lock_irqsave(&frame_lock);
            capstone_blk_quarantine_latch_locked();
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        u64 prf = spin_lock_irqsave(&permit_lock);
        g_live_egress_epoch++;
        spin_unlock_irqrestore(&permit_lock, prf);
    } else if (rr == 0) {
        rf = spin_lock_irqsave(&frame_lock);
        still_live = (g32(g_nb, 17736) && !capstone_dma_quarantined());
        spin_unlock_irqrestore(&frame_lock, rf);
        reinit_ok = still_live ? (capstone_net_reinit_queues() != 0) : 0;
    }

    rf = nb_lock_sf();
    i64 res = nb_op(is_cut2 ? 13 : 12, is_cut2 ? (rr == 0) : ((rr == 0) | (still_live << 1) | (reinit_ok << 2)), 0, 0);
    if (res < 0)
        capstone_blk_quarantine_latch_locked();
    else
        nb_scrub_slot_mask((u64)res);
    nb_unlock_sf(rf);
    if (is_cut2) return nb_wake_loop();
    for (i64 j = 0; (j = nb_op(14, j, 0, 0)) >= 0; ++j)
        nb_reply_err_release((u32)j, g64(nb_tx_p((u32)j), 24), CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, 8u, 1);
}

void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced) {
    (void)dying_dom_gen;
    nb_nic_reset_run(1, slot, quiesced);
}

/* ---- Ring-3 -> OBJ_NETBROKER (8) & Files -> DOM_KERNEL Reply Handlers ---- */
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen) {
    return (int)nb_op(6, (i64)dom_id, (i64)gen, 0);
}

static int nb_check_send_cap_locked(unsigned d, u64 cap, u64 *obj_ep_out, u64 *slot_ep_out) {
    i64 oid = (cap < CAP_SLOTS && cap_check(nb_caps_of(d), CAPS_DOM, objs, OBJS_LEN, (i64)cap, AOS_R_SEND) == 1)
                  ? (i64)g64(nb_caps_of(d), cap * 32)
                  : -1;
    int ok = (oid == OBJ_NETBROKER && (u8)g32(objs, (u64)OBJ_NETBROKER * 16ull + 12ull) == OBJ_KIND_NETBROKER);
    if (obj_ep_out) *obj_ep_out = ok ? g64(nb_caps_of(d), cap * 32 + 8) : 0ull;
    if (slot_ep_out) *slot_ep_out = cap < CAP_SLOTS ? g32(nb_caps_of(d), cap * 32 + 20) : 0ull;
    return ok;
}

static void nb_ipc_in(int is_files, unsigned d, u64 *f, u64 cap, u64 msg, u64 va, u64 rtok, int t_idx) {
    u64 cap_obj_ep = 0, cap_slot_ep = 0, out_tok = 0;
    if (!is_files) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        int cap_ok = nb_check_send_cap_locked(d, cap, &cap_obj_ep, &cap_slot_ep);
        spin_unlock_irqrestore(&permit_lock, prf);
        if (!cap_ok) {
            f[F_RAX] = (u64)AOS_EPERM;
            return;
        }
    }

    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 pre[19] = {(u64)is_files,
                   is_files ? (u64)t_idx : doms[d].dom_id,
                   is_files ? rtok : doms[d].dom_gen,
                   is_files ? clock_ns() : (doms[d].ipc_closed ? 1ull : 0ull),
                   is_files ? doms[d].dom_id : (capstone_dma_quarantined() ? 1ull : 0ull),
                   is_files ? doms[d].dom_gen : 0ull};
    i64 tx_idx = knb3_ipc_in_pre(g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (u8 *)pre, sizeof pre);
    u64 exp_tgen = pre[6];
    spin_unlock_irqrestore(&frame_lock, rf);
    if (tx_idx < 0) {
        f[F_RAX] = (u64)tx_idx;
        return;
    }

    u64 moved_pa = 0;
    i64 trc = nb_tombstone_user_page(d, va, &moved_pa, is_files ? -1 : (int)tx_idx, exp_tgen);
    if (trc != 0) {
        if (!is_files && trc != AOS_EIO) {
            rf = spin_lock_irqsave(&frame_lock);
            (void)nb_op(5, tx_idx, (i64)exp_tgen, 0);
            spin_unlock_irqrestore(&frame_lock, rf);
        }
        f[F_RAX] = (u64)trc;
        return;
    }

    spin_lock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    u64 now_ns = clock_ns(), live_slot_ep = 0;
    u64 exp_ns = is_files ? 0ull : (now_ns + cap_ticket_ttl_ns(DOM_KERNEL, (u16)(msg & 0xffffu)));
    out_tok = is_files ? 0ull : (g_next_reply_tok + 1);
    int live_ok = is_files ? 0 : nb_check_send_cap_locked(d, cap, NULL, &live_slot_ep);
    u64 p2[44] = {[0] = is_files ? 1ull : d,
                  [1] = is_files ? (u64)t_idx : (live_ok ? 1ull : 0ull),
                  [2] = is_files ? rtok : g_boot_id,
                  [3] = is_files ? now_ns : cap_obj_ep,
                  [4] = is_files ? 0ull : (u64)obj_get_epoch(objs, OBJS_LEN, OBJ_NETBROKER),
                  [5] = is_files ? 0ull : cap_slot_ep,
                  [6] = is_files ? exp_tgen : live_slot_ep,
                  [7] = is_files ? g_boot_id : nb_ms_from_ns(now_ns),
                  [8] = is_files ? g_ticket_slot_ep[t_idx]
                                 : ((capstone_dma_quarantined() ? 2ull : 0ull) |
                                    (capstone_afs_writer_reserved_locked(d) ? 4ull : 0ull)),
                  [9] = (u64)tx_idx,
                  [10] = exp_tgen,
                  [12] = nb_ms_from_ns(now_ns),
                  [34] = d,
                  [35] = g_boot_id,
                  [36] = (u64)tx_idx,
                  [37] = exp_tgen,
                  [38] = msg,
                  [39] = exp_ns,
                  [40] = nb_exp_ms(exp_ns),
                  [41] = moved_pa,
                  [42] = out_tok,
                  [43] = (u64)is_files};
    i64 err = knb3_ipc_in_p2(g_nb, sizeof g_nb, (const u8 *)doms, sizeof doms, (u8 *)p2, sizeof p2);
    if (is_files && err == 0) {
        i64 chk = knb2_files_reply_check(g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (u8 *)p2, 152);
        err = chk == -1 ? AOS_EREVOKED : chk == -2 ? AOS_ESTALE : 0;
    }
    if (err == 0 && cap_egress_allowed(p2, 152) != 1) err = AOS_EPERM;
    if (err == 0) {
        if (is_files) {
            p2[31] = (u64)(i64)(int)g32(nb_tx_p((u32)tx_idx), 56);
            p2[33] = (u64)t_idx;
        }
        if (knb3_in_tk_commit((u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep,
                              (u8 *)p2, sizeof p2) < 0) {
            err = AOS_ENOMEM;
        } else if (!is_files) {
            g_next_reply_tok = out_tok;
            (void)knb3_in_commit(g_nb, sizeof g_nb, frame_owner, sizeof frame_owner, (const u8 *)(p2 + 30), 72);
        } else {
            u64 fin[9] = {1, (u64)tx_idx, moved_pa, p2[32], (msg >> 32) & 0xffffu, (msg >> 16) & 0xffu};
            (void)knb3_in_commit(g_nb, sizeof g_nb, frame_owner, sizeof frame_owner, (const u8 *)fin, sizeof fin);
            (void)knb_leaf_files_done_apply(g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets,
                                            moved_pa ? nb_pa_ptr(moved_pa) : g_nb, moved_pa ? PG : 0);
        }
    }

    spin_unlock_irqrestore(&permit_lock, prf);
    if (err != 0) {
        if (!is_files) (void)nb_op(5, tx_idx, (i64)exp_tgen, 0);
        if (moved_pa) frame_owner[(moved_pa - G_POOL) / PG] = KERNEL_RECLAIM;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    if (err != 0)
        nb_free_reclaim_page(moved_pa);
    else
        nb_wake_loop();
    f[F_RAX] = (u64)err;
    if (err == 0) f[F_RDX] = out_tok;
}

void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va) {
    nb_ipc_in(0, d, f, cap, msg, va, 0, -1);
}
void netbroker_handle_reply_from_files(unsigned d, u64 *f, u64 msg, u64 va, u64 rtok, int t_idx) {
    nb_ipc_in(1, d, f, 0, msg, va, rtok, t_idx);
}

/* ---- SYS_BLK_IO NET_OP_TX_IDX (7) / NET_OP_RX_IDX (8) & Hard-IRQ Handlers ---- */
i64 netbroker_sys_net_idx(unsigned d, u64 caller_dom_gen, u64 op, u64 arg) {
    (void)d;
#ifdef CAPSTONE_W1_TESTS
    __atomic_add_fetch(&g_net_idx_calls, 1, __ATOMIC_RELAXED);
#endif
    int is_tx = (op == NET_OP_TX_IDX);
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 prep = nb_op(15, (i64)arg, (i64)caller_dom_gen, (capstone_dma_quarantined() ? 2 : 0) | (is_tx ? 1 : 0));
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
    i64 dtl = ((i64)is_tx << 24) | ((i64)d_idx << 16) | (is_tx ? (i64)(VIRTIO_NET_HDR_SIZE + tx_len) : (i64)PG);
    i64 rc = knb3_net_idx_pub(is_tx ? TXQ : RXQ, VQ_LEN, (u8 *)VNET, VDEV_LEN, dtl, (i64)nb_slot_pa(slot_idx));
    if (rc == 0) {
        int rti = (int)g32(nb_tx_p(tid), 56);
        u64 psep = (rti >= 0 && rti < (int)REPLY_TICKET_SHARED) ? g_ticket_slot_ep[rti] : 0ull;
        (void)knb_leaf_sys_net_idx_commit(g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets,
                                          ((i64)is_tx << 24) | ((i64)d_idx << 16) | ((i64)slot_idx << 8) | tid,
                                          (i64)psep);
    }
    if (is_sb) spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return rc == 0 ? 0 : AOS_EIO;
}

void netbroker_on_irq(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 rc = knb3_on_irq(g_nb, sizeof g_nb, RXQ, VQ_LEN, TXQ, VQ_LEN);
    if (rc < 0) capstone_blk_quarantine_latch_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc != 0) nb_wake_loop();
}

void netbroker_timer_tick(u64 now_ns) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int woke = knb3_tk_op(g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (i64)now_ns, -1) == 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}

/* ---- TX Admission Cut (driven by knb3_admit_fsm) & RX_DONE Finalizer ---- */
static i64 nb_check_consent_bind(u64 mode, const u8 *tx, u64 now_ms, struct consent_bind **cb_out) {
    u64 ch = g64(tx, 128), hs = ch & 0xffffffffull;
    struct consent_bind *cb = (hs < 32) ? &g_consent_bind[hs] : 0;
    if (cb_out) *cb_out = cb;
    u64 oid = cb ? g64(g_cap32_tbl, hs * 32ull) : 64ull, sp = cb ? cb->space_id : 4ull;
    u64 p[13] = {mode,
                 hs,
                 ch >> 32,
                 g32(tx, 16),
                 g64(tx, 32),
                 g_live_egress_epoch,
                 sp < 4ull ? g_space_epoch[sp] : 1ull,
                 sp < 4ull ? (u64)g_space_needs_reconcile[sp] : 1ull,
                 mode != 0 ? (u64)capstone_afs_halt_serialized() : 0ull,
                 g64(tx, 176),
                 g32(tx, 168),
                 (u64)((mode != 0 && oid < 64) ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1),
                 now_ms};
    return knb3_cb_check((const u8 *)g_consent_bind, sizeof g_consent_bind, g_cap32_tbl, CAP32_LEN, (const u8 *)p,
                         sizeof p);
}

static void nb_tx_admit_and_arm(u32 tid, int is_consent, const u8 *payload, u16 plen) {
    static u8 ab[2432] __attribute__((aligned(8)));
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u8 *tx = nb_tx_p(tid);
    u64 tx_gen = g64(tx, 24);
    if (plen > 1384u) return nb_reply_err_release(tid, tx_gen, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE, 0, 0);
    if (cap_sha256(payload, (i64)plen, tx + 248, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0)
        return nb_reply_err_release(tid, tx_gen, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0);
    if (is_consent) {
        u8 got_cid[32];
        if (cap_aosb1_leaf(payload, (i64)plen, got_cid, 32, g_nb_sha_scratch, sizeof g_nb_sha_scratch) != 0 ||
            !cap_mem_eq(got_cid, tx + 216, 32))
            return nb_reply_err_release(tid, tx_gen, CAP_ERR_STALE, OUTCOME_CLEAN_NONE, 6u, 0);
    }

    spin_lock(&net_slot_lock);
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    int rs = cap_find_live_slot_by_dom_id(g32(tx, 16));
    u64 now_ns = clock_ns(), now_ms = nb_ms_from_ns(now_ns);
    u64 sc_in[14] = {(u64)(i64)rs,
                     tid,
                     g_boot_id,
                     now_ms,
                     0,
                     16ull + plen,
                     g_live_egress_epoch,
                     0,
                     0,
                     capstone_dma_quarantined() ? 1ull : 0ull,
                     plen,
                     0,
                     0,
                     now_ns};
    u64 fsm_in[8] = {0, tx_gen, is_consent ? 1ull : 0ull, 0, 0, 0, 0, 0};
    memcpy(ab + 856, sc_in, sizeof sc_in);
    memcpy(ab + 2368, fsm_in, sizeof fsm_in);
    u64 *sc = (u64 *)(ab + 856), *fsm = (u64 *)(ab + 2368);
    memcpy(ab + 968, CAP_PEER_MAC, 6);
    memcpy(ab + 974, guest_mac, 6);
    memcpy(ab + 984, payload, plen);
    struct consent_bind *cb = 0;
    u32 armed_gen = 0;

    for (;;) {
        i64 act = knb3_admit_fsm(g_nb, sizeof g_nb, (const u8 *)doms, sizeof doms, ab, sizeof ab);
        if (act == 0) break;
        if (act == 1) {
            if (is_consent && (tx[7] & PROV_PEND_OBJ))
                cap_merge_prov_locked((unsigned)rs, g32(tx, 156), g32(tx, 160) ? g32(tx, 156) : 0u, g32(tx, 164));
            u32 dip = g32(tx, 136);
            u16 dp = nb_g16(tx, 140);
            u64 xdom = 0;
#ifdef CAPSTONE_W1_TESTS
            xdom = g_test_extra_grant_dom;
#endif
            i64 gidx = knb_leaf_find_grant((const u8 *)CAP_NET_GRANTS, sizeof CAP_NET_GRANTS, CAP_NET_GRANTS_LEN,
                                           (i64)((xdom << 32) | g32(tx, 16)), (i64)(((u64)dip << 16) | dp));
            const struct cap_net_grant_row *gr = gidx >= 0 ? &CAP_NET_GRANTS[gidx] : 0;
            i64 zone =
                os_net_zone_v4((u8)(dip >> 24), (u8)((dip >> 16) & 0xffu), (u8)((dip >> 8) & 0xffu), (u8)(dip & 0xffu));
            i64 z_ok = os_net_zone_ok(zone, gr ? gr->cap_zones : 2, doms[rs].untrusted, 0);
            sc[4] = (u64)zone;
            if (gr) {
                memcpy(ab + 688, gr, sizeof *gr);
                fsm[7] = gr->max_conns;
#ifdef CAPSTONE_W1_TESTS
                if (g_test_max_conns_override > 0) fsm[7] = g_test_max_conns_override;
#endif
            }
            fsm[3] = ((gr ? 1ull : 0ull) << 1) | (z_ok == 1 ? 1ull : 0ull);
        } else if (act == 2) {
            fsm[3] = (u64)nb_check_consent_bind(1, tx, now_ms, &cb);
            fsm[6] = cb ? 1ull : 0ull;
            if (cb) {
                memcpy(ab + 744, cb, sizeof *cb);
                sc[7] = cb->space_id < 4u ? g_space_epoch[cb->space_id] : 0ull;
            }
        } else if (act == 3) {
            fsm[3] = (os_net_prov_ok(doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil,
                                     sc[4] == 1ull ? 8 : 16) == 1 &&
                      os_net_dial_allowed_core(ab, 288) == 1 && os_net_tx_chunk_ok(ab + 288, 216) == 1)
                         ? 1ull
                         : 0ull;
        } else {
            u64 srf = 0;
            if (act == 4) {
#ifdef CAPSTONE_W1_TESTS
                afs_test_cut1_pause_wait();
#endif
                srf = spin_lock_irqsave(&sched_lock);
                if (capstone_afs_halted_schedlocked()) {
                    fsm[4] = CAP_ERR_STALE;
                    fsm[5] = 5u;
                } else if (capstone_export_admit(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, ab, 688) != 1) {
                    fsm[4] = CAP_ERR_PERM;
                    fsm[5] = 6u;
                } else {
                    (void)knb3_cb_clear((u8 *)g_consent_bind, sizeof g_consent_bind,
                                        (i64)(g64(tx, 128) & 0xffffffffull));
                }
            }
            if (fsm[4] == 0) {
                i64 ag = knb3_admit_tx_commit(g_nb, sizeof g_nb, nb_pa_ptr(nb_slot_pa((u32)sc[11])), PG, ab, sizeof ab);
                if (ag < 0)
                    fsm[4] = CAP_ERR_SIZE;
                else
                    armed_gen = (u32)ag;
            }
            if (act == 4) spin_unlock_irqrestore(&sched_lock, srf);
            break;
        }
    }

    u16 deny_err = (u16)fsm[4];
    u64 deny_stage = fsm[5];
    u32 armed_slot = (u32)sc[11];
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    spin_unlock(&net_slot_lock);

    if (deny_err == 0xffffu) return nb_tx_release(tid, tx_gen);
    if (deny_err != CAP_ERR_OK) return nb_reply_err_release(tid, tx_gen, deny_err, OUTCOME_CLEAN_NONE, deny_stage, 0);
    if (!k_ipc_send_oneway_to_nic(armed_slot, 0u, armed_gen))
        nb_reply_err_release(tid, tx_gen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, 8u, 0);
}

/* ---- Deferred Event-Driven NetBroker Step & RX_DONE Runner (driven by knb3_bsp_fsm) ---- */
static int nb_run_bsp(int single_rx, u32 rx_si) {
    static u8 ctx[2048] __attribute__((aligned(8)));
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    u64 now_ns = clock_ns();
    u64 hdr[15] = {[0] = 0,      [1] = single_rx ? rx_si : 0ull, [2] = g_boot_id,
                   [3] = now_ns, [4] = nb_ms_from_ns(now_ns),    [5] = capstone_dma_quarantined() ? 1ull : 0ull,
                   [6] = 0,      [14] = single_rx ? 1ull : 0ull};
    memcpy(ctx + 1864, hdr, sizeof hdr);
    memcpy(ctx + 1960, CAP_PEER_MAC, 6);
    memcpy(ctx + 1966, guest_mac, 6);

    for (;;) {
        i64 act = knb3_bsp_fsm(g_nb, sizeof g_nb, (const u8 *)doms, sizeof doms, ctx, sizeof ctx);
        if (act == 0) return (int)g64(ctx, 1912);
        if (act == 99) continue;
        u32 tid = (u32)(g64(ctx, 1936) & 7u);
        u64 tgen = g64(ctx, 1944);
        u8 *tx = nb_tx_p(tid);
        if (act == 1) {
            u64 rf = nb_lock_sf();
            p64(ctx, 1928,
                (u64)knb3_rx_take_copy(g_nb, sizeof g_nb, nb_pa_ptr(nb_slot_pa((u32)(g64(ctx, 0) & 63u))), PG, ctx,
                                       1864));
            nb_unlock_sf(rf);
        } else if (act == 2) {
            p64(ctx, 1920, (u64)(i64)nb_merge_prov((u32)g64(ctx, 24), g64(ctx, 32), PROV_PEND_PEER, 0, 0, 0));
            p64(ctx, 1896, nb_ms_from_ns(clock_ns()));
            p64(ctx, 1904, capstone_dma_quarantined() ? 1ull : 0ull);
        } else if (act == 3)
            p64(ctx, 1928, (u64)os_net_rx_chunk_ok(ctx, 200));
        else if (act == 4) {
            (void)nb_ipc_out(0, tid, (g64(tx, 144) << 32) | (1ull << 16) | CAP_ERR_OK, OUTCOME_COMMITTED, ctx + 200,
                             52u);
            nb_tx_release(tid, tgen);
        } else if (act == 5) {
            u64 pk = g64(ctx, 1952);
            nb_reply_err_release(tid, tgen, (u16)(pk & 0xffffu), (pk >> 16) & 0xffu, (pk >> 24) & 0xffu,
                                 (int)((pk >> 32) & 1u));
        } else if (act == 6)
            nb_tx_release(tid, tgen);
        else if (act == 7) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            p64(ctx, 1944, g64(tx, 24));
            p64(ctx, 1952,
                (u64)knb3_tk_op(g_nb, sizeof g_nb, (const u8 *)g_tickets, sizeof g_tickets, (i64)now_ns,
                                ((i64)(capstone_dma_quarantined() ? 1 : 0) << 8) | tid));
            spin_unlock_irqrestore(&frame_lock, rf);
        } else if (act == 8)
            p64(ctx, 1928, (u64)knb3_step_tx_act1(g_nb, sizeof g_nb, nb_pa_ptr(g64(tx, 104)), PG, tid));
        else if (act == 9 || act == 11)
            nb_tx_admit_and_arm(tid, act == 11, nb_pa_ptr(g64(tx, act == 11 ? 112 : 104)) + (act == 11 ? 100 : 80),
                                nb_g16(tx, act == 11 ? 172 : 142));
        else if (act == 10) {
            struct consent_bind *cb = 0;
            u64 prf = spin_lock_irqsave(&permit_lock);
            i64 pre_rc = nb_check_consent_bind(0, tx, nb_ms_from_ns(clock_ns()), &cb);
            if (pre_rc == 0) (void)knb_leaf_bind_tx_fields(tx, 1880, (const u8 *)cb, sizeof *cb, 1);
            spin_unlock_irqrestore(&permit_lock, prf);
            if (pre_rc != 0)
                nb_reply_err_release(tid, tgen, (u16)(pre_rc & 0xffffu), OUTCOME_CLEAN_NONE, (u64)(pre_rc >> 16), 0);
            else if (!nb_ipc_out(1, tid, 0, 0, 0, 0))
                nb_reply_err_release(tid, tgen, CAP_ERR_NET_RESET, OUTCOME_CLEAN_NONE, 8u, 0);
        } else if (act == 12) {
            u64 rf = nb_lock_sf();
            i64 r = !capstone_dma_quarantined() ? nb_op(16, tid, (i64)tgen, (i64)now_ns) : -1;
            nb_unlock_sf(rf);
            if (r < 0 || !k_ipc_send_oneway_to_nic((u32)(r & 0xff), 1u, (u32)(r >> 8)))
                nb_reply_err_release(tid, tgen, CAP_ERR_NET_RESET, OUTCOME_SPENT_INDETERMINATE, 8u, 1);
        } else if (act == 13)
            nb_nic_reset_run(0, 0, 0);
    }
}

int netbroker_step(void) {
    i64 g = nb_gate(0);
    if (g != 1) {
        if (g == 2) kick_cpu(0);
        return 0;
    }
    u64 rf = nb_lock_sf(), tx_mask = (u64)nb_op(4, 1, 0, 0);
    nb_scrub_slot_mask(tx_mask);
    nb_unlock_sf(rf);
    int did_work = (tx_mask != 0) | nb_run_bsp(0, 0);
    if (nb_gate(1)) kick_cpu(0);
    return did_work;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave-3 NetBroker Test-Only Hooks (backed by capstone_nb_test_leaves.aln; ZERO symbols in unified.elf) ---- */
static i64 nb_tc(i64 op, i64 a0, i64 a1) {
    u64 rf = nb_lock_sf();
    i64 v = knb_test_leaf_ctrl(g_nb, sizeof g_nb, op, a0, a1);
    nb_unlock_sf(rf);
    return v;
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
    if (idx < MAX_NET_TX)
        (void)knb_test_leaf_ctrl(g_nb, sizeof g_nb, 7, ((i64)dom_id << 16) | ((active ? 1 : 0) << 8) | idx, (i64)gen);
}

void nb_test_nic_state(int *live, int *term, u64 *closed_gen) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    if (live) *live = (int)g32(g_nb, 17736);
    if (term) *term = (int)g32(g_nb, 17744);
    if (closed_gen) *closed_gen = g64(g_nb, 17728);
    spin_unlock_irqrestore(&frame_lock, rf);
}

void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
    u64 rf = nb_lock_sf(), st = (u64)knb_test_leaf_ctrl(g_nb, sizeof g_nb, 11, 0, 0);
    u32 gc = g32(g_nb, 17608);
    nb_unlock_sf(rf);
    if (draining_cnt) *draining_cnt = (u32)(st >> 32);
    if (inflight_refs) *inflight_refs = (u32)(st & 0xffffffffu);
    if (grant_conns) *grant_conns = gc;
}

int nb_test_force_vnet_reset_drain(void) {
    if (capstone_net_reset_sync(500) != 0) return -1;
    u64 rf = nb_lock_sf();
    nb_scrub_slot_mask((u64)nb_op(4, 0, 0, 0));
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
    static u8 tc[8192] __attribute__((aligned(8)));
    static const u8 guest_mac[6] = {GUEST_MAC_BYTES};
    memset(tc, 0, sizeof tc);
    u64 init[10] = {[0] = mode, [4] = p0, [5] = p1, [6] = p2, [9] = g_boot_id};
    memcpy(tc, init, sizeof init);
    if (cid) memcpy(tc + 560, cid, 32);
    memcpy(tc + 592, guest_mac, 6);
    memcpy(tc + 598, CAP_PEER_MAC, 6);

    for (;;) {
        u64 now = clock_ns();
        p64(tc, 56, now);
        p64(tc, 6736, nb_exp_ms(now + 2000000000ull));
        p64(tc, 64, g_next_reply_tok);
        i64 qp = (capstone_dma_quarantined() ? 1 : 0) | (nb_gate(4) ? 2 : 0);
        (void)knb_test_ctx_prep(tc, sizeof tc, (const u8 *)doms, sizeof doms, (i64)((s1 << 8) | s0), qp);
        i64 act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets);
        if (act == 11) {
            u64 rf = nb_lock_sf();
            p64(tc, 56, clock_ns());
            p64(tc, 64, g_next_reply_tok);
            act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, sizeof g_nb, (u8 *)g_tickets, sizeof g_tickets);
            g_next_reply_tok = g64(tc, 64);
            nb_unlock_sf(rf);
        }
        if (act == 0) {
            if (out_tok) *out_tok = g64(tc, 152);
            return (int)g64(tc, 24);
        }
        u64 a0 = g64(tc, 88), a1 = g64(tc, 96), a2 = g64(tc, 104);
        if (act == 1)
            nb_tx_release((u32)a0, a1);
        else if (act == 2)
            p64(tc, 16, (u64)netbroker_sys_net_idx(0, a0, a1, a2));
        else if (act == 3) {
            nb_wake_loop();
            (void)netbroker_step();
        } else if (act == 4)
            (void)nb_run_bsp(1, (u32)a0);
        else if (act == 5)
            (void)nb_ipc_out(0, 5u, CAP_ERR_OK, OUTCOME_COMMITTED, 0, 0);
        else if (act == 6)
            netbroker_on_irq();
        else if (act == 7) {
            if (a1) (void)nb_gate(3);
            netbroker_timer_tick(a0);
        } else if (act == 8)
            nb_nic_reset_run(0, 0, 0);
        else if (act == 9)
            nb_tx_admit_and_arm(0u, 1, pl, 16u);
        else if (act == 10 || act == 16) {
            u64 rf = spin_lock_irqsave(&frame_lock);
            if (act == 10) {
                (void)knb_test_aux_tk(tc, sizeof tc, (u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep,
                                      sizeof g_ticket_slot_ep);
                g_next_reply_tok = g64(tc, 64);
            } else {
                p64(tc, a1 == 0 ? 360 : 368, *(const volatile u16 *)(TXQ + VQ_AVAIL + 2));
                (void)knb_test_aux_st(tc, sizeof tc, g_nb, sizeof g_nb, 0);
            }
            spin_unlock_irqrestore(&frame_lock, rf);
        } else if (act == 12) {
            u64 hs = p0 & 0xffffffffull, prf = spin_lock_irqsave(&permit_lock);
            memcpy(tc + 448, &g_consent_bind[hs], sizeof(struct consent_bind));
            p64(tc, 352,
                a0 == 7 ? (g_consent_bind[hs].space_id < 4u ? g_space_epoch[g_consent_bind[hs].space_id] : 0ull)
                        : g_space_epoch[2]);
            p64(tc, 408,
                ((cap_rd_u16(g_cap32_tbl, hs * 32ull + 26ull) & CAP32_FLAG_LIVE) != 0 && g_consent_bind[hs].active)
                    ? 1ull
                    : 0ull);
            spin_unlock_irqrestore(&permit_lock, prf);
        } else if (act == 13) {
            u64 fake_f[20] = {0};
            i64 r = -5;
            if (dom_copy_to_user(s1, p1, tc + 2560, 4096)) {
                netbroker_handle_reply_from_files(
                    s1, fake_f, cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, (u16)g64(tc, 416), 0u), p1,
                    g64(tc, 424), REPLY_TICKET_SHARED);
                r = (fake_f[F_RAX] == 0) ? 1 : -6;
            }
            p64(tc, 16, (u64)r);
        } else if (act == 14 || act == 15) {
            u64 rf = nb_lock_sf();
            if (act == 14)
                (void)knb_test_aux_rx57(tc, sizeof tc, g_nb, sizeof g_nb, nb_pa_ptr(nb_slot_pa(57)), PG);
            else
                (void)knb_test_aux_rxovf(RXQ, VQ_LEN, g_nb, sizeof g_nb);
            nb_unlock_sf(rf);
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
