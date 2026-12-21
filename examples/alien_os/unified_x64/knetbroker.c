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
                   sizeof(struct cap_net_grant_row) == 52 && offsetof(struct cap_net_grant_row, max_conns) == 14 &&
                   sizeof(struct reply_ticket) == 208 &&
                   G_POOL == 16777216ull && G_POOL_FRAMES == 4096u && G_DMA_NET_POOL == 36982784ull &&
                   G_DMA_NET_POOL_FRAMES == 64 && G_VDEV_MMIO_SIZE == 512u && VQ_N == 8 && VQ_USED == 256 &&
                   VIRTIO_NET_HDR_SIZE == 12 && CAP_ERR_OK == 0u && CAP_ERR_ARG == 1u && CAP_ERR_STALE == 5u &&
                   CAP_ERR_PERM == 9u && CAP_ERR_SIZE == 17u && CAP_ERR_NET_RESET == 26u &&
                   OUTCOME_CLEAN_NONE == 0u && OUTCOME_COMMITTED == 1u && OUTCOME_SPENT_INDETERMINATE == 2u,
               "NetBroker struct/constant ABI mismatch with capstone_nb{,2,3,4,_test}_leaves.aln");

static volatile u32 net_slot_lock;
static u64 g_nb_ctl[2];
/* Contiguous leaf-owned NetBroker state: nb_state[17752]@0, ab[2432]@17752, bsp[2048]@20184. */
static u8 g_nb[22232] __attribute__((aligned(8)));
static u8 g_nb_sha_scratch[512];
#ifdef CAPSTONE_W1_TESTS
static u16 g_test_max_conns_override;
static u32 g_test_extra_grant_dom;
static volatile u64 g_net_idx_calls;
#endif

/* ---- Freestanding Typed Alien-S NetBroker Leaf Prototypes (capstone_nb{,2,3,4}_leaves.aln) ---- */
extern i64 knb_leaf_free_fetch_ticket(u8 *tx, i64 tlen, u8 *tickets, i64 tklen, u8 *eps, i64 elen);
extern i64 knb_leaf_sys_net_idx_commit(u8 *st, i64 slen, u8 *tickets, i64 tklen, i64 pack, i64 psep);
extern i64 knb_leaf_files_done_apply(u8 *st, i64 slen, u8 *tickets, i64 tklen, const u8 *pg, i64 pglen);
extern i64 knb3_on_irq(u8 *st, i64 slen, u8 *rxq, i64 rlen, u8 *txq, i64 tlen);
extern i64 knb3_admit_fsm(const u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *ab, i64 alen);
extern i64 knb3_admit_tx_commit(u8 *st, i64 slen, u8 *slot_pg, i64 plen, const u8 *ab, i64 alen);
extern i64 knb3_rx_take_copy(u8 *st, i64 slen, u8 *slot_pg, i64 plen, u8 *io, i64 iolen);
extern i64 knb3_bsp_fsm(u8 *st, i64 slen, const u8 *doms_p, i64 dlen, u8 *ctx, i64 clen);
extern i64 knb4_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 knb4_fsm_step(u8 *st, i64 slen, u8 *kcs_p, i64 klen, u8 *vm, i64 vmlen);
#ifdef CAPSTONE_W1_TESTS
extern i64 knb_test_ctx_prep(u8 *tc, i64 tclen, const u8 *doms_p, i64 dlen, i64 s0_s1, i64 q_p);
extern i64 knb_test_leaf_ctrl(u8 *st, i64 slen, i64 op, i64 a0, i64 a1);
extern i64 knb_test_leaf_run_step(u8 *tc, i64 tclen, u8 *st, i64 slen, u8 *tickets, i64 tklen);
extern i64 knb_test_aux_op(u8 *tc, i64 tclen, u8 *a, i64 alen, u8 *b, i64 blen);
#endif

static inline u8 *nb_pa_ptr(u64 pa) { return (u8 *)(uintptr_t)pa; }
static inline u8 *nb_tx_p(u32 tid) { return g_nb + 2560 + (u64)(tid & 7u) * 1880u; }
static inline u64 nb_slot_pa(u32 idx) { return G_DMA_NET_POOL + (u64)idx * PG; }
static inline u64 nb_lock_sf(void) { spin_lock(&net_slot_lock); return spin_lock_irqsave(&frame_lock); }
static inline void nb_unlock_sf(u64 rf) { spin_unlock_irqrestore(&frame_lock, rf); spin_unlock(&net_slot_lock); }
static i64 nb_op(i64 op, i64 a0, i64 a1, i64 a2) {
    u64 c[5] = {(u64)op, (u64)a0, (u64)a1, (u64)a2, 0};
    return knb4_op(g_nb, 17752, 0, 0, (u8 *)c, sizeof c);
}
static i64 nb_gate(i64 op) {
    u64 c[2] = {(u64)op, 1};
    return knb4_op((u8 *)g_nb_ctl, sizeof g_nb_ctl, 0, 0, (u8 *)c, sizeof c);
}
static void nb_wake_loop(void) {
    (void)nb_gate(2);
    kick_cpu(0);
}
static void nb_scrub_slot_mask(u64 mask) {
    while (mask) {
        memset(nb_pa_ptr(nb_slot_pa((u32)__builtin_ctzll(mask))), 0, PG);
        mask &= mask - 1ull;
    }
}

/* ---- Unified Ring-0 NetBroker FSM Trampoline (driven by knb4_fsm_step) ---- */
static i64 nb_run_fsm(u64 fid, u64 vm[70], const u8 *ext_buf) {
    static volatile u32 *const locks[5] = {&frame_lock, &permit_lock, &sched_lock, &prov_lock, &net_slot_lock};
    u8 *const tabs[12] = {g_nb, (u8 *)doms, (u8 *)g_tickets, (u8 *)g_ticket_slot_ep, frame_owner, (u8 *)g_consent_bind,
                          g_cap32_tbl, g_nb + 17752, g_nb + 20184, RXQ, TXQ, (u8 *)VNET};
    static const i64 tlens[12] = {17752, sizeof doms, sizeof g_tickets, sizeof g_ticket_slot_ep, sizeof frame_owner,
                                  sizeof g_consent_bind, CAP32_LEN, 2432, 2048, VQ_LEN, VQ_LEN, VDEV_LEN};
    u64 lrf[5] = {0};
    vm[0] = fid;
    for (;;) {
        i64 act = knb4_fsm_step(g_nb, sizeof g_nb, (u8 *)&kcs, sizeof kcs, (u8 *)vm, 70 * 8);
        if (act == 0) return (i64)vm[3];
        if (act == 99) continue;
        u64 a0 = vm[4], a1 = vm[5], a2 = vm[6], a3 = vm[7], a4 = vm[8], a5 = vm[9];
        if (act == 1) {
            if (a0 >= 3) spin_lock(locks[a0]);
            else lrf[a0] = spin_lock_irqsave(locks[a0]);
        } else if (act == 2) {
            if (a0 >= 3) spin_unlock(locks[a0]);
            else spin_unlock_irqrestore(locks[a0], lrf[a0]);
        } else if (act == 3) {
            u64 off = a2 & 0xffffull, ln = a2 >> 16;
            if (ln == 0) {
                if (a3 == 13) vm[2] = (u64)knb3_admit_fsm(g_nb, 17752, (const u8 *)doms, sizeof doms, tabs[7], 2432);
                else if (a3 == 20) vm[2] = (u64)knb3_bsp_fsm(g_nb, 17752, (const u8 *)doms, sizeof doms, tabs[8], 2048);
                else if (a3 == 12) vm[2] = (u64)knb3_admit_tx_commit(g_nb, 17752, nb_pa_ptr(a5), PG, tabs[7], 2432);
                else if (a3 == 30) (void)knb_leaf_files_done_apply(g_nb, 17752, tabs[2], tlens[2], a5 ? nb_pa_ptr(a5) : g_nb, a5 ? PG : 0);
                else if (a3 == 31) (void)knb_leaf_free_fetch_ticket(nb_tx_p((u32)a5), 1880, tabs[2], tlens[2], tabs[3], tlens[3]);
                else if (a3 == 32) {
                    int rti = (int)g32(nb_tx_p((u32)(a5 & 7u)), 56);
                    (void)knb_leaf_sys_net_idx_commit(g_nb, 17752, tabs[2], tlens[2], (i64)a5,
                                                      (i64)((rti >= 0 && rti < (int)REPLY_TICKET_SHARED) ? g_ticket_slot_ep[rti] : 0ull));
                } else vm[2] = (u64)knb3_rx_take_copy(g_nb, 17752, nb_pa_ptr(a5), PG, tabs[8], 1864);
            } else {
                u8 *pa = a0 < 12 ? tabs[a0] : (a5 ? nb_pa_ptr(a5) : (u8 *)vm + off);
                i64 la = a0 < 12 ? tlens[a0] : (a5 ? (i64)PG : 0);
                u8 *pb = a1 < 12 ? tabs[a1] : (a5 ? nb_pa_ptr(a5) : (u8 *)vm + off);
                i64 lb = a1 < 12 ? tlens[a1] : (a5 ? (i64)PG : 0);
                u64 wb[46];
                memcpy(wb, (u8 *)vm + off, ln);
                wb[ln / 8] = a3;
                vm[2] = (u64)knb4_op(pa, la, pb, lb, (u8 *)wb, (i64)ln + 8);
                memcpy((u8 *)vm + off, wb, ln);
            }
        } else if (act == 4) {
            vm[2] = clock_ns();
            vm[6] = capstone_dma_quarantined() ? 1ull : 0ull;
        } else if (act == 5) {
            if (a0 == 0) {
                int ds = cap_find_live_slot_by_dom_id((u32)a1);
                vm[2] = (u64)(i64)ds;
                vm[6] = (ds >= 0 && cap_dom_is_live_slot((unsigned)ds)) ? 1ull : 0ull;
                vm[7] = capstone_afs_store_open() ? 1ull : 0ull;
                vm[8] = ds >= 0 ? doms[ds].dom_gen : 0ull;
            } else if (a0 == 1) {
                cap_wake_slot_under_framelock((unsigned)a1);
            } else if (a0 == 2) {
                u64 c[4] = {a1, a2, (u64)(a2 < CAP_SLOTS && cap_check(caps_all + a1 * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, (i64)a2, AOS_R_SEND) == 1), 31};
                vm[2] = (u64)knb4_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)c, sizeof c);
                vm[6] = c[0]; vm[7] = c[1]; vm[8] = c[2];
            } else if (a0 == 3) {
                /* Hardware page-table lookup + tombstone + remote TLB shootdown. */
                i64 pa = upt_lookup(dom_pt((unsigned)a1), PG, (i64)a2, 1);
                if (pa < 0 || pa < (i64)G_POOL || pa >= (i64)(G_POOL + G_POOL_FRAMES * PG) ||
                    frame_owner[((u64)pa - G_POOL) / PG] != a1 + 1) {
                    vm[2] = (u64)(pa == -2 ? AOS_ERR_MOVED : AOS_EFAULT);
                } else if (upt_tomb(dom_pt((unsigned)a1), PG, (i64)a2) != pa) {
                    vm[2] = (u64)AOS_ERR_MOVED;
                } else {
                    invlpg(a2);
                    u32 m = ncpu > 1 ? __atomic_load_n(&doms[a1].loaded_cpu_mask, __ATOMIC_ACQUIRE) &
                                           ((1u << ncpu) - 1u) & ~(1u << cpu_id())
                                     : 0;
                    int to = (m != 0 && cap_tlb_shoot_sync(m, a2) < 0);
                    if (to) print("CAPSTONE_TLB_WAIT_TIMEOUT tlb_wait\n");
                    vm[2] = (u64)pa;
                    vm[6] = (u64)to;
                }
            } else if (a0 == 4) nb_scrub_slot_mask(a1);
            else if (a0 == 5) { memset(nb_pa_ptr(a1), 0, PG); frame_free(a1); }
            else if (a0 == 6) vm[2] = frame_alloc(KERNEL_TRANSIT);
            else if (a0 == 7) {
                if (a2 & PROV_PEND_OBJ) cap_merge_prov_locked((unsigned)a1, (u32)a3, (u32)(a3 >> 32) ? (u32)a3 : 0u, (u32)a4);
                if (a2 & PROV_PEND_PEER) cap_merge_prov_locked((unsigned)a1, 1u, 1u, 23u);
            } else if (a0 == 8) nb_wake_loop(); else if (a0 == 9) {
                u64 oid = a2 < 32 ? g64(g_cap32_tbl, a2 * 32ull) : 64ull;
                vm[2] = a1 == 0 ? (u64)capstone_afs_writer_reserved_locked((unsigned)a2)
                      : a1 == 1 ? (u64)capstone_afs_halted_schedlocked()
                                : (((u64)(oid < 64 ? obj_get_epoch(objs, OBJS_LEN, (i64)oid) : -1) << 1) |
                                   (capstone_afs_halt_serialized() ? 1ull : 0ull));
            } else if (a0 == 10) {
                if (a1 == 0) capstone_net_clear_owner((unsigned)a2);
                else if (a1 == 1) vm[2] = (u64)capstone_net_reset_sync(500);
                else if (a1 == 2) vm[2] = (u64)capstone_net_reinit_queues();
                else capstone_blk_quarantine_latch_locked();
            } else if (a0 == 11) {
#ifdef CAPSTONE_W1_TESTS
                afs_test_cut1_pause_wait();
#endif
            } else if (a0 == 16) memcpy(g_nb + 18736, ext_buf, a1);
        } else if (act == 6) {
            u8 *ab = tabs[7];
            if (a0 == 0) {
                vm[2] = (u64)cap_egress_allowed((u8 *)vm + a1, 152);
            } else if (a0 == 1) {
                u8 *tx = nb_tx_p((u32)a1), cid[32];
                vm[2] = cap_sha256(ext_buf, (i64)a3, tx + 248, 32, g_nb_sha_scratch, 512) != 0 ? (u64)(i64)-1
                      : (a2 && (cap_aosb1_leaf(ext_buf, (i64)a3, cid, 32, g_nb_sha_scratch, 512) != 0 ||
                                !cap_mem_eq(cid, tx + 216, 32))) ? (u64)(i64)-2 : 0ull;
            } else if (a0 == 2) {
                u8 *tx = nb_tx_p((u32)a1);
                unsigned rs = (unsigned)a2;
                u32 dip = g32(tx, 136);
                u64 xdom = 0, mc_ov = 0;
#ifdef CAPSTONE_W1_TESTS
                xdom = g_test_extra_grant_dom;
                mc_ov = g_test_max_conns_override;
#endif
                u64 gp[5] = {CAP_NET_GRANTS_LEN, (xdom << 32) | g32(tx, 16), ((u64)dip << 16) | cap_rd_u16(tx, 140), mc_ov, 4};
                i64 i = knb4_op((u8 *)CAP_NET_GRANTS, sizeof CAP_NET_GRANTS, ab, 2432, (u8 *)gp, sizeof gp);
                const struct cap_net_grant_row *gr = i >= 0 ? &CAP_NET_GRANTS[i] : 0;
                i64 zone = os_net_zone_v4((u8)(dip >> 24), (u8)(dip >> 16), (u8)(dip >> 8), (u8)dip);
                i64 z_ok = os_net_zone_ok(zone, gr ? gr->cap_zones : 2, doms[rs].untrusted, 0);
                p64(ab, 888, (u64)zone);
                p64(ab, 2392, ((gr ? 1ull : 0ull) << 1) | (z_ok == 1 ? 1ull : 0ull));
            } else if (a0 == 3) {
                unsigned rs = (unsigned)a1;
                p64(ab, 2392,
                    (os_net_prov_ok(doms[rs].dom_hwm, doms[rs].dom_fhwm, doms[rs].dom_sinks_ceil,
                                    g64(ab, 888) == 1ull ? 8 : 16) == 1 &&
                     os_net_dial_allowed_core(ab, 288) == 1 && os_net_tx_chunk_ok(ab + 288, 216) == 1)
                        ? 1ull
                        : 0ull);
            } else if (a0 == 4) {
                vm[2] = capstone_afs_halted_schedlocked() ? 1ull
                      : capstone_export_admit(g_cap32_tbl, CAP32_LEN, objs, OBJS_LEN, ab, 688) != 1 ? 2ull : 0ull;
            } else if (a0 == 5) {
                p64(tabs[8], 1928, (u64)os_net_rx_chunk_ok(tabs[8], 200));
            }
        } else if (act == 7) {
            u64 sv[70] = {[10] = a0 == 4 ? 0 : a1, [11] = a0 == 4 ? 0 : a2, [12] = a0 == 3 ? a4 : a3,
                          [13] = a4, [14] = a5, [15] = (a0 == 1 && a5) ? 1ull : 0ull};
            if (a0 == 1 && !a1 && a5 <= 56u) memcpy((u8 *)sv + 392, tabs[8] + 200, a5);
            vm[2] = (u64)nb_run_fsm(a0 == 0 ? 2 : a0 == 1 ? 1 : a0 == 3 ? 5 : 3, sv, a0 == 3 ? nb_pa_ptr(a3) : 0);
        }
    }
}

/* ---- Public Ring-0 NetBroker Entrypoints ---- */
void netbroker_boot_init(void) {
    u64 op32 = 32;
    (void)nb_op(0, 0, 0, 0);
    (void)knb4_op(g_nb, sizeof g_nb, (u8 *)CAP_PEER_MAC, 6, (u8 *)&op32, 8);
    nb_scrub_slot_mask(~0ull);
#ifdef CAPSTONE_W1_TESTS
    g_test_max_conns_override = 0;
    g_test_extra_grant_dom = 0;
#endif
    (void)nb_gate(3);
    (void)capstone_net_reinit_queues();
}
int netbroker_nic_is_live_locked(u64 caller_dom_gen) { return (int)nb_op(1, (i64)caller_dom_gen, 0, 0); }
void netbroker_nic_set_owner_locked(u64 new_dom_gen) { (void)nb_op(2, (i64)new_dom_gen, capstone_dma_quarantined() ? 1 : 0, 0); }
void netbroker_nic_close_locked(u64 dying_dom_gen) {
    (void)nb_op(3, (i64)dying_dom_gen, 0, 0);
    capstone_net_mask_pin(1);
    nb_wake_loop();
}
void netbroker_nic_cut2_post(unsigned slot, u64 dying_dom_gen, int quiesced) {
    (void)dying_dom_gen;
    u64 vm[70] = {[10] = 1, [11] = slot, [12] = (u64)quiesced};
    (void)nb_run_fsm(3, vm, 0);
}
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen) { return (int)nb_op(6, (i64)dom_id, (i64)gen, 0); }

static void nb_ipc_in_call(int is_files, unsigned d, u64 *f, u64 cap, u64 msg, u64 va, u64 rtok, int t_idx) {
    u64 vm[70] = {[10] = (u64)is_files, [11] = d, [12] = cap, [13] = msg, [14] = va, [15] = rtok, [16] = (u64)(i64)t_idx};
    i64 err = nb_run_fsm(0, vm, 0);
    f[F_RAX] = (u64)err;
    if (err == 0) f[F_RDX] = vm[23];
}
void netbroker_handle_send_from_user(unsigned d, u64 *f, u64 cap, u64 msg, u64 va) { nb_ipc_in_call(0, d, f, cap, msg, va, 0, -1); }
void netbroker_handle_reply_from_files(unsigned d, u64 *f, u64 msg, u64 va, u64 rtok, int t_idx) { nb_ipc_in_call(1, d, f, 0, msg, va, rtok, t_idx); }
i64 netbroker_sys_net_idx(unsigned d, u64 caller_dom_gen, u64 op, u64 arg) {
    (void)d;
#ifdef CAPSTONE_W1_TESTS
    __atomic_add_fetch(&g_net_idx_calls, 1, __ATOMIC_RELAXED);
#endif
    u64 vm[70] = {[10] = caller_dom_gen, [11] = op == NET_OP_TX_IDX ? 1ull : 0ull, [12] = arg};
    return nb_run_fsm(4, vm, 0);
}
void netbroker_on_irq(void) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    i64 rc = knb3_on_irq(g_nb, 17752, RXQ, VQ_LEN, TXQ, VQ_LEN);
    if (rc < 0) capstone_blk_quarantine_latch_locked();
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc != 0) nb_wake_loop();
}
void netbroker_timer_tick(u64 now_ns) {
    u64 rf = spin_lock_irqsave(&frame_lock), tc[3] = {now_ns, (u64)(i64)-1, 2};
    int woke = knb4_op(g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets, (u8 *)tc, sizeof tc) == 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (woke) nb_wake_loop();
}
int netbroker_step(void) {
    i64 g = nb_gate(0);
    if (g != 1) {
        if (g == 2) kick_cpu(0);
        return 0;
    }
    u64 vm[70] = {0};
    int did_work = (int)nb_run_fsm(6, vm, 0);
    if (nb_gate(1)) kick_cpu(0);
    return did_work;
}

#ifdef CAPSTONE_W1_TESTS
/* ---- Wave-3 NetBroker Test-Only Hooks (backed by capstone_nb_test_leaves.aln; ZERO symbols in unified.elf) ---- */
static i64 nb_tc(i64 op, i64 a0, i64 a1) {
    u64 rf = nb_lock_sf();
    i64 v = knb_test_leaf_ctrl(g_nb, 17752, op, a0, a1);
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
        (void)knb_test_leaf_ctrl(g_nb, 17752, 7, ((i64)dom_id << 16) | ((active ? 1 : 0) << 8) | idx, (i64)gen);
}
void nb_test_nic_state(int *live, int *term, u64 *closed_gen) {
    u64 lt = (u64)nb_tc(19, 0, 0), cg = (u64)nb_tc(20, 0, 0);
    if (live) *live = (int)(u32)lt;
    if (term) *term = (int)(u32)(lt >> 32);
    if (closed_gen) *closed_gen = cg;
}
void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns) {
    u64 st = (u64)nb_tc(11, 0, 0), gc = (u64)nb_tc(21, 0, 0);
    if (draining_cnt) *draining_cnt = (u32)(st >> 32);
    if (inflight_refs) *inflight_refs = (u32)st;
    if (grant_conns) *grant_conns = (u32)gc;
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
    memset(tc, 0, sizeof tc);
    u64 init[10] = {[0] = mode, [4] = p0, [5] = p1, [6] = p2, [9] = g_boot_id};
    memcpy(tc, init, sizeof init);
    if (cid) memcpy(tc + 560, cid, 32);
    memcpy(tc + 598, CAP_PEER_MAC, 6);
    for (;;) {
        p64(tc, 56, clock_ns());
        p64(tc, 64, g_next_reply_tok);
        (void)knb_test_ctx_prep(tc, sizeof tc, (const u8 *)doms, sizeof doms, (i64)((s1 << 8) | s0),
                                (capstone_dma_quarantined() ? 1 : 0) | (nb_gate(4) ? 2 : 0));
        i64 act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets);
        if (act == 11) {
            u64 rf = nb_lock_sf();
            p64(tc, 56, clock_ns());
            p64(tc, 64, g_next_reply_tok);
            act = knb_test_leaf_run_step(tc, sizeof tc, g_nb, 17752, (u8 *)g_tickets, sizeof g_tickets);
            g_next_reply_tok = g64(tc, 64);
            nb_unlock_sf(rf);
        }
        if (act == 0) {
            if (out_tok) *out_tok = g64(tc, 152);
            return (int)g64(tc, 24);
        }
        u64 a0 = g64(tc, 88), a1 = g64(tc, 96), a2 = g64(tc, 104);
        if (act == 1 || act == 4 || act == 5 || act == 8 || act == 9) {
            u64 sv[70] = {[10] = act == 4 ? 1 : act == 1 ? a0 : 0,
                          [11] = act == 1 ? a1 : act == 4 ? a0 : act == 5 ? 5u : act == 9 ? 1 : 0,
                          [12] = act == 9 ? 16u : 0,
                          [13] = act == 5 ? OUTCOME_COMMITTED : 0};
            (void)nb_run_fsm(act == 1 ? 2 : act == 4 ? 6 : act == 5 ? 1 : act == 8 ? 3 : 5, sv, pl);
        } else if (act == 2) p64(tc, 16, (u64)netbroker_sys_net_idx(0, a0, a1, a2));
        else if (act == 3) { nb_wake_loop(); (void)netbroker_step(); }
        else if (act == 6) netbroker_on_irq();
        else if (act == 7) { if (a1) (void)nb_gate(3); netbroker_timer_tick(a0); }
        else if (act == 13) {
            u64 fake_f[20] = {0};
            i64 r = -5;
            if (dom_copy_to_user(s1, p1, tc + 2560, 4096)) {
                netbroker_handle_reply_from_files(s1, fake_f, cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_OK, (u16)g64(tc, 416), 0u), p1, g64(tc, 424), REPLY_TICKET_SHARED);
                r = (fake_f[F_RAX] == 0) ? 1 : -6;
            }
            p64(tc, 16, (u64)r);
        } else {
            p64(tc, 8184, (u64)act);
            u64 rf = (act == 14 || act == 15) ? nb_lock_sf() : spin_lock_irqsave(act == 12 ? &permit_lock : &frame_lock);
            i64 r = act == 10 ? knb_test_aux_op(tc, sizeof tc, (u8 *)g_tickets, sizeof g_tickets, (u8 *)g_ticket_slot_ep, sizeof g_ticket_slot_ep)
                  : act == 12 ? knb_test_aux_op(tc, sizeof tc, (u8 *)g_consent_bind, sizeof g_consent_bind, g_cap32_tbl, CAP32_LEN)
                  : act == 14 ? knb_test_aux_op(tc, sizeof tc, g_nb, 17752, nb_pa_ptr(nb_slot_pa(57)), PG)
                  : act == 15 ? knb_test_aux_op(tc, sizeof tc, RXQ, VQ_LEN, g_nb, 17752)
                              : knb_test_aux_op(tc, sizeof tc, g_nb, 17752, TXQ, VQ_LEN);
            if (act == 10) g_next_reply_tok = g64(tc, 64);
            if (act == 12) p64(tc, 352, (r >= 0 && r < 4) ? g_space_epoch[r] : 0ull);
            if (act == 14 || act == 15) nb_unlock_sf(rf);
            else spin_unlock_irqrestore(act == 12 ? &permit_lock : &frame_lock, rf);
        }
    }
}

static int nb_ts(u64 m, unsigned s0, u64 p0) { return nb_run_test_script(m, s0, 0, p0, 0, 0, 0, 0, 0); }
int nb_test_stale_tx_release_check(void) { return nb_ts(1, ST_ND, 0); }
int nb_test_teardown_vs_idx_race(u64 ng) { return nb_ts(2, ST_ND, ng); }
int nb_test_late_rx_reuse_check(void) { return nb_ts(3, ST_ND, 0); }
int nb_test_kernel_ticket_handoff_check(void) { return nb_ts(4, ST_ND, 0); }
int nb_test_deferred_reply_expired_check(unsigned ds) { return nb_ts(5, ds, 0); }
int nb_test_r14_fetch_expire_check(unsigned ds) { return nb_ts(6, ds, 0); }
int nb_test_slot_state_machine_check(u64 ng) { return nb_ts(7, ST_ND, ng); }
int nb_test_kernel_reserve_drain_check(unsigned s) { return nb_ts(8, s, 0); }
int nb_test_delayed_respawn_check(u64 og, unsigned s) { return nb_ts(9, s, og); }
int nb_test_forged_files_inject(unsigned s, unsigned fs, u64 hc, u64 fva, int m, u64 *ot) {
    return nb_run_test_script(10, s, fs, hc, fva, (u64)(i64)m, 0, 0, ot);
}
int nb_test_rx_forged_dst_inject(unsigned s, int bm, u64 *ot) {
    return nb_run_test_script(11, s, 0, bm ? 1ull : 0ull, 0, 0, 0, 0, ot);
}
int nb_test_rx_used_len_overflow_check(void) { return nb_ts(12, ST_ND, 0); }
int nb_test_draining_timer_wake_check(void) { return nb_ts(13, ST_ND, 0); }
int nb_test_gated_reset_closed_nic_check(void) { return nb_ts(14, ST_ND, 0); }
int nb_test_consent_tx_cut1_check(void) { return nb_ts(15, ST_ND, 0); }
int nb_test_consent_stepc_cut1_race(unsigned s, u64 hc, const u8 pl[16], const u8 cid[32]) {
    return nb_run_test_script(16, s, 0, hc, 0, 0, pl, cid, 0);
}
#endif
