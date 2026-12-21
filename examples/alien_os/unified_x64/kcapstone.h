/* AlienOS Capstone Wave-1 internal kernel declarations. */
#ifndef ALIENOS_KCAPSTONE_H
#define ALIENOS_KCAPSTONE_H

#include "capstone_ipc.h"
#include "kernel.h"

/* Frame owner tags inside G_POOL (distinct from domain slot_idx + 1 in 1..16 and PT_OWNER 0xfe). */
#define SNAP_OWNER 0xfa
#define KERNEL_NETBROKER 0xfb
#define KERNEL_RECLAIM 0xfc
#define KERNEL_TRANSIT 0xfd

/* Move slot states (per-domain 16-slot U_MOVE sidecar). */
#define MOVE_SLOT_FREE 0u
#define MOVE_SLOT_RESERVED 1u
#define MOVE_SLOT_PUBLISHED 2u
#define MOVE_SLOT_MAPPED 3u

/* Health state machine for FloorPort single-word CAS election. */
#define HEALTH_NOT_READY 0u
#define HEALTH_LIVE 1u
#define HEALTH_ADVANCING 2u
#define HEALTH_COMMITTED 3u
#define HEALTH_INVALIDATED 4u

/* ReplyTicket table constants. */
#define REPLY_TICKET_CAP 64u
#define REPLY_TICKET_SHARED 56u
#define REPLY_TICKET_QUOTA 8u
#define TICKET_FREE 0u
#define TICKET_LIVE 1u
#define TICKET_EXPIRED_PENDING 2u
#define TICKET_ORPHAN                                                                              \
  3u /* dead Files generation's issued device request still owned by the live driver frontier */
#define TICKET_QUEUED                                                                              \
  4u /* Files success reply enqueued to its caller: delivery is rechecked when it is received */

/* Kernel ObjectTable IDs for Capstone objects (disjoint from 0..8 and OBJ_DOM(0..15) = 16..31). */
#define OBJ_CONSENT 9u
#define OBJ_GPU 10u
#define OBJ_INP 11u
#define OBJ_FLOOR 13u
#define OBJ_KEYSTORE 14u
#define OBJ_SVC_EP_BASE 32u /* 32..37 for service endpoints if needed */

/* ReplyTicket pending provenance flags (R14-03 dependency-publication invariant). */
#define PROV_PEND_OBJ 1u
#define PROV_PEND_PEER 2u

struct reply_ticket {
  u8 state; /* TICKET_FREE, TICKET_LIVE, TICKET_EXPIRED_PENDING, TICKET_ORPHAN, TICKET_QUEUED */
  u8 err_code;
  u16 opcode;
  u16 req_tag;
  u16 req_tx_id;
  u32 req_dom_id;
  u32 dst_dom_id;
  u64 boot_id;
  u64 req_dom_gen;
  u64 dst_dom_gen;
  u64 reply_tok;
  u64 slot_ep;
  u64 expires_ns;
  u64 lease_exp_ms;
  u8 req_prov_pending;
  u8 pending_obj_cls;
  u8 pending_obj_foreign;
  u8 pending_obj_sinks;
  u8 pending_peer_cls;
  u8 pending_peer_sinks;
  u16 res_prov;
  /* AlienFS per-ticket binding (Files requests and Files device requests). */
  u8 afs_sid;       /* request Space ID (0 when malformed or absent) */
  u8 afs_committed; /* mutation success bound by a successful kernel SPACE_MUT_END */
  u8 afs_resv;      /* ticket bound to the active publication reservation */
  u8 afs_rflush;    /* Files recovery flush that settles the device frontier */
  u8 afs_attach;    /* V2.1 bootstrap OP_FS_ATTACH_KEYSTORE queued reply */
  u8 afs_hwm, afs_fhwm, afs_sinks, afs_req_digest_ok;
  u8 afs_wadm;       /* Files device write admitted inside a publication or recovery reservation */
  u8 afs_dev_issued; /* the request reached the device (kernel SYS_BLK_IO submission bound to this
                        token), once */
  u8 afs_dev_done;   /* kernel used-ring completion of that submission: 1 success, 2 failure */
  u8 afs_fold_apply; /* queued read reply: provenance fold applied when the caller receives it */
  u8 afs_fold_cls, afs_fold_fhwm, afs_fold_sinks, afs_fold_res;
  u16 afs_rep_len; /* immutable mutation success reply bound by SPACE_MUT_END */
  u32 afs_lba;     /* Files device request LBA */
  u64 afs_sep;     /* admission Space epoch */
  u64 afs_sgen;    /* admission committed store generation */
  u64 afs_resv_id; /* reservation (or staged recovery) a Files device write / flush was admitted in,
                      else 0 */
  u8 afs_req_digest[32]; /* sha256 of the Files mutation request payload at admission */
  u8 afs_rep[48];
};

#define CONSENT_TICKET_CAP 16u
#define CTICKET_FREE 0u
#define CTICKET_ARMED 1u
#define CTICKET_PUBLISHED 2u
#define CTICKET_CANCELLED 3u

struct consent_ticket {
  u8 state;
  u8 cancelled;
  u16 dest_port;
  u16 proto;
  u16 res;
  u64 ticket_id;
  u64 boot_id;
  u32 req_dom_id;
  u32 owner_dom_id;
  u64 req_dom_gen;
  u64 owner_dom_gen;
  u64 display_dom_gen;
  u64 space_id;
  u64 obj_id;
  u64 obj_ver;
  u64 expiry_ms;
  u64 confirm_ms;
  u64 presented_egress_epoch;
  u64 picker_space_epoch;
  u32 obj_meta_epoch;
  u32 sink;
  u32 dest_ip;
  u32 ev_m_gen;
  u8 photo_cid[32];
};

struct consent_bind {
  u8 active;
  u8 res0;
  u16 dest_port;
  u16 proto;
  u16 res1;
  u32 dst_dom_id;
  u32 obj_meta_epoch;
  u64 dst_dom_gen;
  u64 space_id;
  u64 obj_id;
  u64 obj_ver;
  u64 expiry_ms;
  u64 presented_egress_epoch;
  u64 picker_space_epoch;
  u32 sink;
  u32 dest_ip;
  u8 photo_cid[32];
};

_Static_assert(
    sizeof(struct consent_ticket) == 160 && offsetof(struct consent_ticket, state) == 0 &&
        offsetof(struct consent_ticket, cancelled) == 1 &&
        offsetof(struct consent_ticket, dest_port) == 2 &&
        offsetof(struct consent_ticket, proto) == 4 &&
        offsetof(struct consent_ticket, ticket_id) == 8 &&
        offsetof(struct consent_ticket, boot_id) == 16 &&
        offsetof(struct consent_ticket, req_dom_id) == 24 &&
        offsetof(struct consent_ticket, owner_dom_id) == 28 &&
        offsetof(struct consent_ticket, req_dom_gen) == 32 &&
        offsetof(struct consent_ticket, owner_dom_gen) == 40 &&
        offsetof(struct consent_ticket, display_dom_gen) == 48 &&
        offsetof(struct consent_ticket, space_id) == 56 &&
        offsetof(struct consent_ticket, obj_id) == 64 &&
        offsetof(struct consent_ticket, obj_ver) == 72 &&
        offsetof(struct consent_ticket, expiry_ms) == 80 &&
        offsetof(struct consent_ticket, confirm_ms) == 88 &&
        offsetof(struct consent_ticket, presented_egress_epoch) == 96 &&
        offsetof(struct consent_ticket, picker_space_epoch) == 104 &&
        offsetof(struct consent_ticket, obj_meta_epoch) == 112 &&
        offsetof(struct consent_ticket, sink) == 116 &&
        offsetof(struct consent_ticket, dest_ip) == 120 &&
        offsetof(struct consent_ticket, ev_m_gen) == 124 &&
        offsetof(struct consent_ticket, photo_cid) == 128,
    "consent_ticket ABI mismatch with capstone_boot_leaves.aln / capstone_nb_leaves.aln");
_Static_assert(sizeof(struct consent_bind) == 112 && offsetof(struct consent_bind, active) == 0 &&
                   offsetof(struct consent_bind, dest_port) == 2 &&
                   offsetof(struct consent_bind, proto) == 4 &&
                   offsetof(struct consent_bind, dst_dom_id) == 8 &&
                   offsetof(struct consent_bind, obj_meta_epoch) == 12 &&
                   offsetof(struct consent_bind, dst_dom_gen) == 16 &&
                   offsetof(struct consent_bind, space_id) == 24 &&
                   offsetof(struct consent_bind, obj_id) == 32 &&
                   offsetof(struct consent_bind, obj_ver) == 40 &&
                   offsetof(struct consent_bind, expiry_ms) == 48 &&
                   offsetof(struct consent_bind, presented_egress_epoch) == 56 &&
                   offsetof(struct consent_bind, picker_space_epoch) == 64 &&
                   offsetof(struct consent_bind, sink) == 72 &&
                   offsetof(struct consent_bind, dest_ip) == 76 &&
                   offsetof(struct consent_bind, photo_cid) == 80,
               "consent_bind ABI mismatch with capstone_boot_leaves.aln / capstone_nb_leaves.aln");
_Static_assert(sizeof(struct reply_ticket) == 208 &&
                   offsetof(struct reply_ticket, req_dom_id) == 8 &&
                   offsetof(struct reply_ticket, dst_dom_id) == 12 &&
                   offsetof(struct reply_ticket, boot_id) == 16 &&
                   offsetof(struct reply_ticket, req_dom_gen) == 24 &&
                   offsetof(struct reply_ticket, dst_dom_gen) == 32 &&
                   offsetof(struct reply_ticket, reply_tok) == 40 &&
                   offsetof(struct reply_ticket, slot_ep) == 48 &&
                   offsetof(struct reply_ticket, expires_ns) == 56 &&
                   offsetof(struct reply_ticket, lease_exp_ms) == 64 &&
                   offsetof(struct reply_ticket, req_prov_pending) == 72 &&
                   offsetof(struct reply_ticket, afs_dev_issued) == 90 &&
                   offsetof(struct reply_ticket, afs_dev_done) == 91,
               "reply_ticket ABI mismatch with capstone_kcap_leaves.aln");
_Static_assert(sizeof(struct dom_ident_out) == 136 && offsetof(struct dom_ident_out, deps) == 40 &&
                   sizeof(struct svc_ready_obs) == 104 && offsetof(struct svc_ready_obs, deps) == 8,
               "dom_ident_out/svc_ready_obs ABI mismatch with capstone_kcap_leaves.aln");
_Static_assert(CONSENT_TICKET_CAP == 16 && CAP_ERR_DEV_FAULT == 24u && CAP_ERR_DEV_TIMEOUT == 25u &&
                   OUTCOME_COMMITTED == 1u && OUTCOME_ISSUED_INDETERMINATE == 3u &&
                   FLOOR_STATUS_OK == 0u && CAP32_OP_TICKET_CREATE == 0u && CAP32_OP_MINT == 1u &&
                   CAP32_OP_REVOKE == 2u && CAP32_OP_SNAPSHOT_EGRESS == 3u &&
                   CAP32_OP_SPACE_MUT_BEGIN == 4u && CAP32_OP_SPACE_MUT_PLAN == 11u,
               "Consent/error/floor constants ABI mismatch with capstone_boot_leaves.aln / "
               "capstone_kcap2_leaves.aln");
_Static_assert(U_HEAP == 0x40100000ull && U_HEAP_END == 0x40180000ull &&
                   G_BOOT_INFO_FLAG_CAPSTONE == 1u && G_BOOT_INFO_FLAG_TPM == 4u,
               "Boot/heap constants ABI mismatch with capstone_boot_leaves.aln");

/* Freestanding Typed Alien-S Capstone Kernel leaves (capstone_kcap{,2,3,4,5,6,7}_leaves.aln +
 * capstone_boot_leaves.aln). */
extern i64 kcap_boot_s1_slot_all(const u8 *sec0, i64 slen, u8 *vbuf, i64 vlen, u8 *aosu1, i64 alen);
extern i64 kcap5_misc_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 kcap8_s1_boot_fsm(u8 *kcs, i64 klen, u8 *aosu1, i64 alen, u8 *ctx, i64 clen);
extern i64 kcap8_fsm_step(u8 *kcs, i64 klen, u8 *doms, i64 dlen, u8 *vm, i64 vmlen);

struct kcap_state {
  volatile u64 health_state, health_dirty, svc_inval_epoch, next_dom_gen;
  u64 aosu1_svn, floor_svn, multi_caller, wave2_mode;
  volatile u64 last_pic_exit_status, init_done;
  volatile i64 init_exit_code;
  i64 init_slot;
  volatile i64 deferred_files_slot;
  volatile u64 deferred_files_requeue_gen;
  u64 b1_boot_ns, b1_stage1_done_ns;
  volatile u64 b1_spawn_done_ns, b1_seen_client, b1_logged;
  i64 b1_s1_us, b1_sp_us, b1_ff_us;
  u64 next_consent_tid, ev_m_gen;
  volatile u64 reaper_head, reaper_tail;
  u64 blk_inflight_r3_write, blk_inflight_r3_lba, blk_inflight_r3_phys, blk_inflight_r3_flush;
  u64 blk_probe_st[3];
  /* Extended shared Capstone/NetBroker state (offsets 264..336). */
  u64 boot_id;
  u64 next_reply_tok;
  u64 live_egress_epoch;
  u64 space_epoch[4];
  u8 space_needs_reconcile[4];
  int wave3_mode;
  int neg_probe_mode;
  u32 res_pad;
};
_Static_assert(
    sizeof(struct kcap_state) == 336 && offsetof(struct kcap_state, boot_id) == 264 &&
        offsetof(struct kcap_state, next_reply_tok) == 272 &&
        offsetof(struct kcap_state, live_egress_epoch) == 280 &&
        offsetof(struct kcap_state, space_epoch) == 288 &&
        offsetof(struct kcap_state, space_needs_reconcile) == 320 &&
        offsetof(struct kcap_state, wave3_mode) == 324 &&
        offsetof(struct kcap_state, neg_probe_mode) == 328,
    "kcap_state ABI mismatch with capstone_kcap4/5_leaves.aln / capstone_nb4_leaves.aln");

/* Shared Capstone state & helpers exported by kcapstone.c for knetbroker.c. */
extern volatile u32 lifecycle_lock, permit_lock, prov_lock, shoot_lock;
extern struct kcap_state kcs;
#define g_boot_id (kcs.boot_id)
#define g_next_reply_tok (kcs.next_reply_tok)
#define g_live_egress_epoch (kcs.live_egress_epoch)
#define g_space_epoch (kcs.space_epoch)
#define g_space_needs_reconcile (kcs.space_needs_reconcile)
#define g_wave3_mode (kcs.wave3_mode)
#define g_neg_probe_mode (kcs.neg_probe_mode)
extern u8 g_cap32_tbl[CAP32_LEN];
extern struct consent_bind g_consent_bind[32];
extern struct reply_ticket g_tickets[REPLY_TICKET_CAP];
extern u64 g_ticket_slot_ep[REPLY_TICKET_CAP];

int cap_dom_is_live_slot(unsigned s);
int cap_find_live_slot_by_dom_id(u32 dom_id);
void cap_wake_slot_under_framelock(unsigned s);
void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks);
int capstone_afs_store_open(void);
int capstone_afs_halt_serialized(void);
int capstone_afs_halted_schedlocked(void);
int capstone_afs_writer_reserved_locked(unsigned slot);
int cap_mem_eq(const u8 *a, const u8 *b, u64 n);
i64 cap_tlb_shoot_sync(u32 mask, u64 va);
int cap_tlb_shoot_dom(unsigned slot, u64 va);
static inline u16 cap_rd_u16(const u8 *p, u64 off) {
  return (u16)(p[off] | ((u16)p[off + 1] << 8));
}
int cap_health_begin_advance(void);
void cap_health_finish_advance(int ok);

#ifdef CAPSTONE_W1_TESTS
extern i64 kcap_test_all_op(u8 *a, i64 alen, u8 *b, i64 blen, u8 *c, i64 clen);
extern i64 kcap_test_v21_drv(u8 *kcs_p, i64 klen, u8 *doms_p, i64 dlen, u8 *fc, i64 flen);
extern i64 kcap_test_v21_loop2(u8 *kcs_p, i64 klen, u8 *doms_p, i64 dlen, u8 *fc, i64 flen);
u32 cap_test_set_health_state(u32 state);
extern volatile int g_lifecycle_lock_owner;
/* Wave-3 NetBroker test-only inspection & fault-injection entrypoints (defined in knetbroker.c
 * strictly under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols). */
i64 nb_test_ctrl(i64 op, i64 a0, i64 a1);
int nb_test_script(u64 mode, unsigned s0, unsigned s1, u64 p0, u64 p1, u64 p2, const u8 *pl,
                   const u8 *cid, u64 *ot);
void nb_test_nic_state(int *live, int *term, u64 *closed_gen);
void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns);
#define nb_test_in_flight() ((u32)nb_test_ctrl(0, 0, 0))
#define nb_test_free_pool_slots() ((u32)nb_test_ctrl(1, 0, 0))
#define nb_test_net_idx_calls() ((u64)nb_test_ctrl(23, 0, 0))
#define nb_test_grant_live_conns(gid) ((u32)nb_test_ctrl(2, (i64)(gid), 0))
#define nb_test_set_wire_op_id(val) ((u64)nb_test_ctrl(3, (i64)(val), 0))
#define nb_test_set_grant_conns(gid, val) ((u32)nb_test_ctrl(4, (i64)(gid), (i64)(val)))
#define nb_test_saturate_pool(busy) ((void)nb_test_ctrl(5, (busy) ? 1 : 0, 0))
#define nb_test_saturate_inflight(hold) ((void)nb_test_ctrl(6, (hold) ? 1 : 0, 0))
#define nb_test_set_grant_concurrency(mc, ed) ((void)nb_test_ctrl(22, (mc), (ed)))
#define nb_test_set_tx_owner_locked(i, d, g, a)                                                    \
  ((void)nb_test_ctrl(100, ((i64)(d) << 16) | (((a) ? 1 : 0) << 8) | (i), (i64)(g)))
#define nb_test_force_vnet_reset_drain() ((int)nb_test_ctrl(101, 0, 0))
#define nb_test_stale_tx_release_check() nb_test_script(1, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_teardown_vs_idx_race(ng) nb_test_script(2, ST_ND, 0, (ng), 0, 0, 0, 0, 0)
#define nb_test_late_rx_reuse_check() nb_test_script(3, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_kernel_ticket_handoff_check() nb_test_script(4, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_deferred_reply_expired_check(ds) nb_test_script(5, (ds), 0, 0, 0, 0, 0, 0, 0)
#define nb_test_r14_fetch_expire_check(ds) nb_test_script(6, (ds), 0, 0, 0, 0, 0, 0, 0)
#define nb_test_slot_state_machine_check(ng) nb_test_script(7, ST_ND, 0, (ng), 0, 0, 0, 0, 0)
#define nb_test_kernel_reserve_drain_check(s) nb_test_script(8, (s), 0, 0, 0, 0, 0, 0, 0)
#define nb_test_delayed_respawn_check(og, s) nb_test_script(9, (s), 0, (og), 0, 0, 0, 0, 0)
#define nb_test_forged_files_inject(s, fs, hc, fva, m, ot)                                         \
  nb_test_script(10, (s), (fs), (hc), (fva), (u64)(i64)(m), 0, 0, (ot))
#define nb_test_rx_forged_dst_inject(s, bm, ot)                                                    \
  nb_test_script(11, (s), 0, (bm) ? 1ull : 0ull, 0, 0, 0, 0, (ot))
#define nb_test_rx_used_len_overflow_check() nb_test_script(12, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_draining_timer_wake_check() nb_test_script(13, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_gated_reset_closed_nic_check() nb_test_script(14, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_consent_tx_cut1_check() nb_test_script(15, ST_ND, 0, 0, 0, 0, 0, 0, 0)
#define nb_test_consent_stepc_cut1_race(s, hc, pl, cid)                                            \
  nb_test_script(16, (s), 0, (hc), 0, 0, (pl), (cid), 0)
void afs_test_cut1_pause_wait(void);
#endif

#endif
