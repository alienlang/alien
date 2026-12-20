/* AlienOS Capstone Wave-1 internal kernel declarations. */
#ifndef ALIENOS_KCAPSTONE_H
#define ALIENOS_KCAPSTONE_H

#include "kernel.h"
#include "capstone_ipc.h"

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
#define TICKET_ORPHAN 3u /* dead Files generation's issued device request still owned by the live driver frontier */
#define TICKET_QUEUED 4u /* Files success reply enqueued to its caller: delivery is rechecked when it is received */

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
    u8 afs_dev_issued; /* the request reached the device (kernel SYS_BLK_IO submission bound to this token), once */
    u8 afs_dev_done;   /* kernel used-ring completion of that submission: 1 success, 2 failure */
    u8 afs_fold_apply; /* queued read reply: provenance fold applied when the caller receives it */
    u8 afs_fold_cls, afs_fold_fhwm, afs_fold_sinks, afs_fold_res;
    u16 afs_rep_len;   /* immutable mutation success reply bound by SPACE_MUT_END */
    u32 afs_lba;       /* Files device request LBA */
    u64 afs_sep;       /* admission Space epoch */
    u64 afs_sgen;      /* admission committed store generation */
    u64 afs_resv_id;   /* reservation (or staged recovery) a Files device write / flush was admitted in, else 0 */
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

_Static_assert(sizeof(struct consent_ticket) == 160 && offsetof(struct consent_ticket, state) == 0 &&
                   offsetof(struct consent_ticket, cancelled) == 1 && offsetof(struct consent_ticket, dest_port) == 2 &&
                   offsetof(struct consent_ticket, proto) == 4 && offsetof(struct consent_ticket, ticket_id) == 8 &&
                   offsetof(struct consent_ticket, boot_id) == 16 && offsetof(struct consent_ticket, req_dom_id) == 24 &&
                   offsetof(struct consent_ticket, owner_dom_id) == 28 &&
                   offsetof(struct consent_ticket, req_dom_gen) == 32 &&
                   offsetof(struct consent_ticket, owner_dom_gen) == 40 &&
                   offsetof(struct consent_ticket, display_dom_gen) == 48 &&
                   offsetof(struct consent_ticket, space_id) == 56 && offsetof(struct consent_ticket, obj_id) == 64 &&
                   offsetof(struct consent_ticket, obj_ver) == 72 && offsetof(struct consent_ticket, expiry_ms) == 80 &&
                   offsetof(struct consent_ticket, confirm_ms) == 88 &&
                   offsetof(struct consent_ticket, presented_egress_epoch) == 96 &&
                   offsetof(struct consent_ticket, picker_space_epoch) == 104 &&
                   offsetof(struct consent_ticket, obj_meta_epoch) == 112 &&
                   offsetof(struct consent_ticket, sink) == 116 && offsetof(struct consent_ticket, dest_ip) == 120 &&
                   offsetof(struct consent_ticket, ev_m_gen) == 124 && offsetof(struct consent_ticket, photo_cid) == 128,
               "consent_ticket ABI mismatch with capstone_boot_leaves.aln / capstone_nb_leaves.aln");
_Static_assert(sizeof(struct consent_bind) == 112 && offsetof(struct consent_bind, active) == 0 &&
                   offsetof(struct consent_bind, dest_port) == 2 && offsetof(struct consent_bind, proto) == 4 &&
                   offsetof(struct consent_bind, dst_dom_id) == 8 &&
                   offsetof(struct consent_bind, obj_meta_epoch) == 12 &&
                   offsetof(struct consent_bind, dst_dom_gen) == 16 && offsetof(struct consent_bind, space_id) == 24 &&
                   offsetof(struct consent_bind, obj_id) == 32 && offsetof(struct consent_bind, obj_ver) == 40 &&
                   offsetof(struct consent_bind, expiry_ms) == 48 &&
                   offsetof(struct consent_bind, presented_egress_epoch) == 56 &&
                   offsetof(struct consent_bind, picker_space_epoch) == 64 && offsetof(struct consent_bind, sink) == 72 &&
                   offsetof(struct consent_bind, dest_ip) == 76 && offsetof(struct consent_bind, photo_cid) == 80,
               "consent_bind ABI mismatch with capstone_boot_leaves.aln / capstone_nb_leaves.aln");
_Static_assert(sizeof(struct reply_ticket) == 208 && offsetof(struct reply_ticket, req_dom_id) == 8 &&
                   offsetof(struct reply_ticket, dst_dom_id) == 12 && offsetof(struct reply_ticket, boot_id) == 16 &&
                   offsetof(struct reply_ticket, req_dom_gen) == 24 && offsetof(struct reply_ticket, dst_dom_gen) == 32 &&
                   offsetof(struct reply_ticket, reply_tok) == 40 && offsetof(struct reply_ticket, slot_ep) == 48 &&
                   offsetof(struct reply_ticket, expires_ns) == 56 && offsetof(struct reply_ticket, lease_exp_ms) == 64 &&
                   offsetof(struct reply_ticket, req_prov_pending) == 72 &&
                   offsetof(struct reply_ticket, afs_dev_issued) == 90 && offsetof(struct reply_ticket, afs_dev_done) == 91,
               "reply_ticket ABI mismatch with capstone_kcap_leaves.aln");
_Static_assert(sizeof(struct dom_ident_out) == 136 && offsetof(struct dom_ident_out, deps) == 40 &&
                   sizeof(struct svc_ready_obs) == 104 && offsetof(struct svc_ready_obs, deps) == 8,
               "dom_ident_out/svc_ready_obs ABI mismatch with capstone_kcap_leaves.aln");
_Static_assert(CONSENT_TICKET_CAP == 16 && CAP_ERR_DEV_FAULT == 24u && CAP_ERR_DEV_TIMEOUT == 25u &&
                   OUTCOME_COMMITTED == 1u && OUTCOME_ISSUED_INDETERMINATE == 3u && FLOOR_STATUS_OK == 0u &&
                   CAP32_OP_TICKET_CREATE == 0u && CAP32_OP_MINT == 1u && CAP32_OP_REVOKE == 2u &&
                   CAP32_OP_SNAPSHOT_EGRESS == 3u && CAP32_OP_SPACE_MUT_BEGIN == 4u && CAP32_OP_SPACE_MUT_PLAN == 11u,
               "Consent/error/floor constants ABI mismatch with capstone_boot_leaves.aln / capstone_kcap2_leaves.aln");
_Static_assert(U_HEAP == 0x40100000ull && U_HEAP_END == 0x40180000ull &&
                   G_BOOT_INFO_FLAG_CAPSTONE == 1u && G_BOOT_INFO_FLAG_TPM == 4u,
               "Boot/heap constants ABI mismatch with capstone_boot_leaves.aln");

/* Freestanding Typed Alien-S Stage-1 Boot & Cap32 leaves (capstone_boot_leaves.aln). */
extern i64 kcap_leaf_cticket_req_ok(const u8 *req, i64 rlen, i64 confirm_ms);
extern i64 kcap_leaf_cticket_fill(u8 *tk, i64 tlen, const u8 *req, i64 rlen, const u8 *meta, i64 mlen);
extern i64 kcap_leaf_cap32_find_free(const u8 *tbl, i64 tlen, const u8 *binds, i64 blen, i64 now_ms);
extern i64 kcap_leaf_fill_consent_bind(u8 *cb, i64 clen, const u8 *tk, i64 tlen);
extern i64 kcap_leaf_fill_egress_snap(u8 *snap, i64 slen, i64 eg_ep, i64 ev_m);
extern i64 kcap_leaf_select_aosc(const u8 *buf, i64 blen, i64 v0, i64 v1);
extern i64 kcap_leaf_precheck_bundles(const u8 *buf, i64 blen, const u8 *p, i64 plen);
extern i64 kcap_leaf_check_boot_info(const u8 *bi, i64 blen, i64 req_tpm);
extern i64 kcap_leaf_calc_b1_us(const u8 *ns, i64 nlen, u8 *out, i64 olen);
extern i64 kcap_leaf_slot_prefetch_plan(const u8 *sec0, i64 slen, const u8 *caps, i64 clen, u8 *out, i64 olen);
extern i64 kcap_leaf_sig_classify(const u8 *sbuf, i64 slen, const u8 *keys, i64 klen, u8 *out, i64 olen);
extern i64 kcap_leaf_next_bundle_row(const u8 *aosu1, i64 alen, i64 ap, u8 *out, i64 olen);
extern i64 kcap_leaf_ct_mem_eq(const u8 *a, i64 alen, const u8 *b, i64 blen, i64 n);
extern i64 kcap_leaf_slot_read_step(i64 rel_off, i64 ln, i64 cur_sec, u8 *out, i64 olen);
extern i64 kcap_leaf_elf_budget_pages(const u8 *img, i64 ilen, i64 ph);
extern i64 kcap_leaf_boot_bundle_parse(const u8 *bbuf, i64 blen, i64 n, u8 *out, i64 olen);
extern i64 kcap_leaf_cap32_revoke_check(const u8 *tbl, i64 tlen, i64 arg, i64 caller_id);

/* Freestanding Typed Alien-S Capstone IPC, Reaper & Service leaves (capstone_kcap_leaves.aln + capstone_kcap2_leaves.aln). */
extern i64 kcap_leaf_ticket_ttl_ns(i64 dst_dom_id, i64 opcode);
extern i64 kcap_leaf_ipc_send_precheck(i64 msg, i64 va, i64 cap, i64 rtok);
extern i64 kcap_leaf_ipc_commit_desc(u8 *doms, i64 dlen, u8 *owners, i64 olen, u8 *desc, i64 dslen);
extern i64 kcap_leaf_ticket_take_expired(u8 *tickets, i64 tlen, u8 *slot_ep, i64 slen, u8 *meta, i64 mlen);
extern i64 kcap_leaf_ipc_fill_recv_regs(u8 *f, i64 flen, const u8 *out, i64 olen, i64 move_va, i64 is_syn);
extern i64 kcap_leaf_reaper_q_op(u8 *q, i64 qlen, u8 *meta, i64 mlen, i64 op);
extern i64 kcap_leaf_timer_scan_tickets(u8 *tickets, i64 tlen, u8 *slot_ep, i64 slen, u8 *out, i64 olen);
extern i64 kcap_leaf_reaper_revoke_consent(u8 *ctickets, i64 clen, u8 *cbinds, i64 blen, i64 dying_id, i64 dying_gen);
extern i64 kcap_leaf_reaper_detach_own_moves(u8 *doms, i64 dlen, u8 *owners, i64 olen, u8 *out, i64 outlen);
extern i64 kcap_leaf_slot_on_cpu_mask(const u8 *st, i64 slen, const u8 *percpu, i64 plen, i64 slot, i64 dying_cr3);
extern i64 kcap_leaf_dep_bfs_apply(u8 *doms, i64 dlen, const u8 *svct, i64 slen, i64 dying_id);
extern i64 kcap_leaf_transitive_ready(const u8 *doms, i64 dlen, const u8 *svct, i64 slen, i64 dom_id, i64 live_mask);
extern i64 kcap_leaf_dom_init_spawn(u8 *doms, i64 dlen, const u8 *hdr, i64 hlen, const u8 *meta, i64 mlen);
extern i64 kcap_leaf_spawn_abort_caps(u8 *caps, i64 clen, i64 slot, i64 parent, i64 ep_slot);
extern i64 kcap_leaf_cap32_mint_pre(const u8 *doms, i64 dlen, const u8 *st, i64 slen, u8 *out, i64 olen);
extern i64 kcap_leaf_blk_cap_check(i64 op, i64 dom_id, i64 arg, i64 tpm_mode);
extern i64 kcap_leaf_blk_probe_patch(u8 *page, i64 plen, i64 tpm_mode);
extern i64 kcap_leaf_mem_cap_check(const u8 *mstates, i64 mlen, i64 nr, i64 va, i64 n);
extern i64 kcap_leaf_dom_elf_seg_plan(const u8 *hdr, i64 hlen, i64 idx, u8 *out, i64 olen);
extern i64 kcap_leaf_floor_inp_check(i64 kind, i64 dom_id, i64 oid, i64 arg);
extern i64 kcap_leaf_pool_trans(u8 *owners, i64 olen, i64 pa, i64 dn);
extern i64 kcap_leaf_inp_expired_mask(const u8 *doms, i64 dlen, i64 now_ns);
extern i64 kcap_leaf_spawn_mint_plan(const u8 *doms, i64 dlen, const u8 *st, i64 slen, u8 *out, i64 olen);
extern i64 kcap_leaf_blk_dma_owned(const u8 *owners, i64 olen, i64 pa, i64 d);
extern i64 kcap_leaf_snap_find(const u8 *snaps, i64 slen, i64 op, i64 arg);
extern i64 kcap_leaf_prov_merge(u8 *doms, i64 dlen, i64 slot, i64 hf, i64 sinks);
extern i64 kcap_leaf_cut1_begin(u8 *doms, i64 dlen, u8 *st, i64 slen, i64 d, i64 wc);
extern i64 kcap2_fmt_log(u8 *out, i64 olen);
extern i64 kcap2_stage1_sig_prep(const u8 *sig_buf, i64 slen, const u8 *keys_stmt, i64 klen, u8 *out, i64 olen);
extern i64 kcap2_stage1_bundle_match(const u8 *binfo, i64 blen, const u8 *hd, i64 hlen, const u8 *aid, i64 alen);
extern i64 kcap2_spawn_plan_all(const u8 *svct, i64 slen, const u8 *c5, i64 c5len, u8 *out, i64 olen);
extern i64 kcap2_snap_copy_page(const u8 *src, i64 slen, u8 *dst, i64 dlen, const u8 *plan, i64 plen);
extern i64 kcap2_cut1_classify(const u8 *doms, i64 dlen, const u8 *svct, i64 slen, u8 *meta, i64 mlen);
extern i64 kcap2_timer_apply_expired(u8 *tickets, i64 tlen, const u8 *doms, i64 dlen, const u8 *scan, i64 slen);
extern i64 kcap2_reaper_step1_tickets(u8 *doms, i64 dlen, const u8 *tickets, i64 tlen, u8 *out, i64 olen);
extern i64 kcap2_reaper_expire_callee_mask(u8 *tickets, i64 tlen, const u8 *doms, i64 dlen, const u8 *meta, i64 mlen);
extern i64 kcap2_ticket_pending_prov(const u8 *t, i64 tlen, u8 *out, i64 olen);
extern i64 kcap2_ipc_step1_reserve(u8 *doms, i64 dlen, u8 *tickets, i64 tlen, u8 *meta, i64 mlen);
extern i64 kcap2_ipc_recv_slot_op(u8 *doms, i64 dlen, u8 *owners, i64 olen, i64 op_d_k, i64 pa);
extern i64 kcap2_dom_ident_all(u8 *out, i64 olen, const u8 *doms, i64 dlen, const u8 *svct, i64 slen);
extern i64 kcap2_cap32_create_pre(u8 *ctk, i64 clen, const u8 *req, i64 rlen, const u8 *meta, i64 mlen);
extern i64 kcap2_inp_recv_state(u8 *doms, i64 dlen, i64 d, i64 op, i64 now_ns);
extern i64 kcap2_svc_ready_all(const u8 *doms, i64 dlen, const u8 *svct, i64 slen, const u8 *om, i64 olen);
extern i64 kcap2_stage1_reset_tables(u8 *c32, i64 clen, u8 *binds, i64 blen, u8 *ctk, i64 klen);
extern i64 kcap2_sys_misc_op(const u8 *caps, i64 clen, u8 *f, i64 flen, i64 op_a, i64 b);
extern i64 kcap2_ipc_step3_prep(const u8 *doms, i64 dlen, const u8 *tickets, i64 tlen, u8 *eg, i64 elen);
extern i64 kcap2_ipc_step3_ticket(const u8 *doms, i64 dlen, u8 *tickets, i64 tlen, const u8 *meta, i64 mlen);
extern i64 kcap2_stage1_ba_policy(const u8 *a, i64 alen, const u8 *d, i64 dlen, u8 *out, i64 olen);
extern i64 kcap2_blk_probe_op(u8 *bst, i64 blen, const u8 *doms, i64 dlen, i64 op_a0, i64 a1);
extern i64 kcap2_reaper_retire_pack(u8 *doms, i64 dlen, u8 *owners, i64 olen, u8 *out, i64 outlen);
extern i64 kcap2_cap32_op_pre(const u8 *doms, i64 dlen, i64 d, i64 op, i64 arg);
extern i64 kcap2_cap32_mint_step(const u8 *ctk, i64 clen, const u8 *req, i64 rlen, u8 *out, i64 olen);
extern i64 kcap2_slot_state_op(u8 *doms, i64 dlen, u8 *st, i64 slen, i64 slot_op);
extern i64 kcap2_stage1_slot_copy(const u8 *sec0, i64 slen, u8 *vbuf, i64 vlen, u8 *aosu1, i64 alen);
extern i64 kcap2_ipc_abort_resv(u8 *doms, i64 dlen, u8 *owners, i64 olen, const u8 *meta, i64 mlen);
extern i64 kcap2_snap_op(u8 *sn, i64 slen, const u8 *out, i64 olen, i64 op_i, i64 a0);
extern i64 kcap2_sys_check_op(const u8 *doms, i64 dlen, const u8 *st, i64 slen, i64 op_d, i64 arg);
extern i64 kcap2_stage1_payload_plan(u8 *out, i64 olen);
extern i64 kcap2_reaper_phase_flags(u8 *doms, i64 dlen, i64 slot, i64 bi_flags_q);
extern i64 kcap2_gpu_commit_prep(u8 *out, i64 olen, i64 xy, i64 wh);
extern i64 kcap2_ipc_recv_move_op(u8 *doms, i64 dlen, u8 *tickets, i64 tlen, u8 *out, i64 olen);
extern i64 kcap2_stage1_sig_op(const u8 *sig, i64 slen, u8 *ent5x, i64 elen, const u8 *sc_io, i64 sclen);

/* Shared Capstone state & helpers exported by kcapstone.c for knetbroker.c. */
extern volatile u32 lifecycle_lock, permit_lock, prov_lock, shoot_lock;
extern u64 g_boot_id, g_next_reply_tok, g_live_egress_epoch;
extern u64 g_space_epoch[4];
extern u8 g_space_needs_reconcile[4];
extern u8 g_cap32_tbl[CAP32_LEN];
extern struct consent_bind g_consent_bind[32];
extern struct reply_ticket g_tickets[REPLY_TICKET_CAP];
extern u64 g_ticket_slot_ep[REPLY_TICKET_CAP];
extern int g_wave3_mode, g_neg_probe_mode;

int cap_dom_is_live_slot(unsigned s);
int cap_find_live_slot_by_dom_id(u32 dom_id);
void cap_wake_slot_under_framelock(unsigned s);
void cap_merge_prov_locked(unsigned slot, u32 hwm, u32 fhwm, u32 sinks);
void cap_merge_ticket_pending_prov_locked(unsigned slot, const struct reply_ticket *t);
u64 cap_ticket_ttl_ns(u32 dst_dom_id, u16 opcode);
int capstone_afs_store_open(void);
int capstone_afs_halt_serialized(void);
int capstone_afs_halted_schedlocked(void);
int capstone_afs_writer_reserved_locked(unsigned slot);
int netbroker_dom_tx_active_locked(u32 dom_id, u64 gen);
int cap_mem_eq(const u8 *a, const u8 *b, u64 n);
i64 cap_tlb_shoot_sync(u32 mask, u64 va);
u16 cap_rd_u16(const u8 *p, u64 off);
int cap_health_begin_advance(void);
void cap_health_finish_advance(int ok);

#ifdef CAPSTONE_W1_TESTS
extern i64 kcap_test_leaf_reg_tag_id(const u8 *tag, i64 tlen);
extern i64 kcap_test_leaf_route_mode(i64 mode);
extern i64 kcap_test_leaf_cal_pf_ns(i64 pf_cyc, i64 off_cyc, i64 boot_tsc, i64 tsc_khz);
extern i64 kcap_test_leaf_ctx_pf_setup(u8 *st, i64 slen, i64 slot);
extern i64 kcap_test_leaf_sys_hook(u8 *st, i64 slen, const u8 *f, i64 flen, i64 dom_id, i64 kind);
extern i64 kcap_test_leaf_v21_loop_step(const u8 *doms, i64 dlen, const u8 *st, i64 slen, u8 *vt, i64 vlen);
extern i64 kcap_test_leaf_v21_setup(u8 *doms, i64 dlen, u8 *buf, i64 blen, i64 op_a0, i64 a1);
extern i64 kcap_test_leaf_v21_fmt(u8 *out, i64 olen);
extern i64 kcap_test_leaf_v21_post_fsm(u8 *doms, i64 dlen, const u8 *st, i64 slen, u8 *ctx, i64 clen);
u32 cap_test_set_health_state(u32 state);
extern volatile int g_lifecycle_lock_owner;
/* Wave-3 NetBroker test-only inspection & fault-injection helpers (defined in knetbroker.c
 * strictly under #ifdef CAPSTONE_W1_TESTS so release unified.elf has ZERO test symbols). */
u32 nb_test_in_flight(void);
u32 nb_test_free_pool_slots(void);
u64 nb_test_net_idx_calls(void);
u32 nb_test_grant_live_conns(u32 gid);
void nb_test_nic_state(int *live, int *term, u64 *closed_gen);
u64 nb_test_set_wire_op_id(u64 val);
u32 nb_test_set_grant_conns(u32 gid, u32 val);
void nb_test_saturate_pool(int busy);
void nb_test_saturate_inflight(int hold);
int nb_test_stale_tx_release_check(void);
int nb_test_teardown_vs_idx_race(u64 nic_gen);
int nb_test_late_rx_reuse_check(void);
int nb_test_kernel_ticket_handoff_check(void);
int nb_test_deferred_reply_expired_check(unsigned dst_s);
int nb_test_r14_fetch_expire_check(unsigned dst_s);
int nb_test_slot_state_machine_check(u64 nic_gen);
int nb_test_kernel_reserve_drain_check(unsigned ap_s);
void nb_test_tx_hold_state(u32 *draining_cnt, u32 *inflight_refs, u32 *grant_conns);
int nb_test_force_vnet_reset_drain(void);
int nb_test_delayed_respawn_check(u64 old_gen, unsigned new_ap_s);
void nb_test_set_grant_concurrency(u16 max_c, u32 extra_dom_id);
int nb_test_forged_files_inject(unsigned ap_s, unsigned files_s, u64 h_consent, u64 fva, int mode, u64 *out_tok);
int nb_test_rx_forged_dst_inject(unsigned ap_s, int bad_mac, u64 *out_tok);
int nb_test_rx_used_len_overflow_check(void);
int nb_test_draining_timer_wake_check(void);
int nb_test_gated_reset_closed_nic_check(void);
/* Marks NetBroker transaction slot idx as an in-flight (dom_id, gen) transaction or releases it (frame_lock held). */
void nb_test_set_tx_owner_locked(unsigned idx, u32 dom_id, u64 gen, int active);
int nb_test_consent_tx_cut1_check(void);
int nb_test_consent_stepc_cut1_race(unsigned ap_s, u64 cap32_handle, const u8 payload[16], const u8 cid[32]);
void afs_test_cut1_pause_wait(void);
#endif

#endif
