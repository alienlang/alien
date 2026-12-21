/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes.
 * Startup, heap allocation, V1/V2.1 mount/replay/repair, quota/index/policy/visibility evaluation,
 * publication/mutation admission, and main IPC dispatch loop run in MIR-verified freestanding Typed
 * Alien-S leaves (capstone_uapp_leaves.aln + capstone_fs_leaves.aln); C provides syscall/inc adapters. */
#include "user_cap_rt.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_policy.h"
#include "capstone_fs_leaves.h"

extern i64 uapp_leaf_files_rebuild_sp3_idx(const u8 *core, i64 clen, u8 *keys, i64 klen);
extern i64 uapp_leaf_files_sp3_quota(const u8 *core, i64 clen, const u8 *args, i64 alen);
extern i64 uapp_leaf_files_check_peer(const u8 *peer, i64 plen, const u8 *sb, i64 sblen);
extern i64 uapp_leaf_files_count_vis(const u8 *core, i64 clen, const u8 *g, i64 glen, u8 *io, i64 iolen);
extern i64 uapp_leaf_files_boot_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);
extern i64 uapp_leaf_files_pub_step(u8 *st, i64 sl, u8 *io, i64 il);

static int g_v1_saw_aosk, g_v21_mode;
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap);

/* clang-format off */
#include "user_cap_files_store.inc"
#include "user_cap_files_mount.inc"
#include "user_cap_files_pub.inc"
/* clang-format on */

#define OPM_READ 1u
#define OPM_WRITE 2u
#define OPM_CREATE 4u
#define OPM_DELETE 8u
#define OPM_SNAPSHOT 16u
#define OPM_QUERY 32u

static u8 g_req[4096], g_rep[4096];
static u8 *g_commit_pl;

_Static_assert(OM_OID == 0u && OM_CID == 8u && OM_TYPE == 40u && OM_CLS == 42u && OM_SEALED == 43u &&
                   OM_SINKS == 44u && OM_FOREIGN == 45u && OM_PEP == 46u && OM_OWNER == 54u && OM_SIZE == 62u &&
                   AFS_CKPT_MAX == 32768u && CAP_KEYSTORE == 14u && CAP32_SPACES_ALL == 270u &&
                   CAP32_OP_SPACE_MUT_BEGIN == 4u && CAP32_OP_SPACE_MUT_END == 5u &&
                   CAP32_OP_SPACE_MUT_RECOVER == 6u && CAP32_OP_SPACE_MUT_PLAN == 11u &&
                   CAP_ERR_OK == 0u && CAP_ERR_STATE == 7u && CAP_ERR_QUOTA == 13u && CAP_ERR_CORRUPT == 21u &&
                   CAP_ERR_DEV_FAULT == 24u && OUTCOME_CLEAN_NONE == 0u && OUTCOME_COMMITTED == 1u &&
                   OUTCOME_ISSUED_INDETERMINATE == 3u && AFS_HEAP_BASE == 0x40110000ull &&
                   sizeof(struct cap_fs_grant_row) == 16 && offsetof(struct cap_fs_grant_row, op_mask) == 9 &&
                   offsetof(struct cap_fs_grant_row, type_mask) == 10 &&
                   offsetof(struct cap_fs_grant_row, sink_mask) == 12 &&
                   offsetof(struct cap_fs_grant_row, max_cls) == 14 && offsetof(struct cap_fs_grant_row, flags) == 15 &&
                   sizeof(struct sb_scan) == 144 && offsetof(struct sb_scan, has_inv) == 0 &&
                   offsetof(struct sb_scan, conflict) == 4 && offsetof(struct sb_scan, torn_after) == 8 &&
                   offsetof(struct sb_scan, max_seq) == 32 && offsetof(struct sb_scan, raw) == 40,
               "AlienFS policy/ABI constants mismatch with capstone_uapp_leaves.aln");
_Static_assert(sizeof(struct afs_core) == 156936 && offsetof(struct afs_core, sp) == 0 &&
                   offsetof(struct afs_core, objs) == 864 && offsetof(struct afs_core, snaps) == 76064 &&
                   offsetof(struct afs_core, floors) == 120064 && sizeof(struct afs_floor) == 24 &&
                   offsetof(struct afs_floor, sid) == 1 && offsetof(struct afs_floor, cls) == 2 &&
                   offsetof(struct afs_floor, sinks) == 3 && offsetof(struct afs_floor, foreign) == 4 &&
                   offsetof(struct afs_floor, oid) == 8 && offsetof(struct afs_floor, pep) == 16 &&
                   sizeof(struct afs_space) == 216 && offsetof(struct afs_space, present) == 0 &&
                   offsetof(struct afs_space, min_cls) == 2 && offsetof(struct afs_space, max_snaps) == 14 &&
                   offsetof(struct afs_space, max_objs) == 20 && offsetof(struct afs_space, max_ckpt) == 24 &&
                   offsetof(struct afs_space, owner) == 32 && offsetof(struct afs_space, gen) == 40 &&
                   offsetof(struct afs_space, soq) == 48 && offsetof(struct afs_space, next_oid) == 56 &&
                   offsetof(struct afs_space, obj_epoch) == 64 && offsetof(struct afs_space, max_bytes) == 72 &&
                   offsetof(struct afs_space, max_snap_bytes) == 80 && offsetof(struct afs_space, prev_root) == 152 &&
                   offsetof(struct afs_space, root) == 184 && sizeof(struct afs_obj) == 376 &&
                   offsetof(struct afs_obj, used) == 0 && offsetof(struct afs_obj, sid) == 1 &&
                   offsetof(struct afs_obj, meta_len) == 2 && offsetof(struct afs_obj, oid) == 8 &&
                   offsetof(struct afs_obj, meta) == 16 && sizeof(struct afs_snap) == 11000 &&
                   offsetof(struct afs_snap, mlen) == 120 && offsetof(struct afs_snap, metas) == 248 &&
                   sizeof(struct cap_fs_space_row) == 40 && offsetof(struct cap_fs_space_row, space_id) == 0 &&
                   offsetof(struct cap_fs_space_row, owner_dom) == 4 &&
                   offsetof(struct cap_fs_space_row, min_cls) == 8 &&
                   offsetof(struct cap_fs_space_row, max_bytes) == 16 &&
                   offsetof(struct cap_fs_space_row, max_snap_bytes) == 24 &&
                   offsetof(struct cap_fs_space_row, max_objs) == 32 &&
                   offsetof(struct cap_fs_space_row, max_ckpt_bytes) == 36,
               "AlienFS core/space/obj/snap/row ABI mismatch with capstone_uapp_leaves.aln");

static int rebuild_sp3_index(void) {
    g_sp3_nkeys = uapp_leaf_files_rebuild_sp3_idx((const u8 *)S, sizeof *S, (u8 *)g_sp3_keys, sizeof g_sp3_keys);
    return g_sp3_nkeys >= 0;
}

static i64 eval_eff_policy(u64 sid, const u8 *meta, u32 caller, const struct cap_fs_grant_row *g, u64 req, u64 mode,
                           u64 io[13]) {
    io[0] = sid;
    io[1] = caller;
    io[2] = g ? g->op_mask : 0ull;
    io[3] = req;
    io[4] = g ? g->sink_mask : 0ull;
    io[5] = g ? g->type_mask : 0ull;
    io[6] = g ? g->max_cls : 0ull;
    io[7] = g ? g->flags : 0ull;
    io[8] = mode;
    return uapp_leaf_files_eval_obj((const u8 *)S, sizeof *S, meta, 88, (u8 *)io, 104);
}

static void eff_policy(u64 sid, const u8 *meta, u64 *cls, u64 *sinks, u64 *fgn, u64 *pep) {
    u64 io[13] = {0};
    if (eval_eff_policy(sid, meta, 0, 0, 0, 2, io) >= 0) {
        *cls = io[0];
        *sinks = io[1];
        *fgn = io[2];
        *pep = io[3];
    } else {
        *cls = 0;
        *sinks = 0;
        *fgn = 0;
        *pep = 0;
    }
}

static int sp3_quota_check(i64 s1_exp) {
    size_t ck = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    u64 args[6] = {ck ? (u64)ck : ~0ull, space_snap_bytes(3), space_ordinary_bytes(3),
                   s1_exp >= 0 ? space_ordinary_bytes(1) : 0ull,
                   s1_exp >= 0 ? space_ordinary_bytes(2) : 0ull, (u64)s1_exp};
    return uapp_leaf_files_sp3_quota((const u8 *)S, sizeof *S, (const u8 *)args, sizeof args) == 1;
}
static int sp3_quota_ok(void) { return sp3_quota_check(-1); }

static int verify_policy_view(void) {
    struct afs_policy_info *pi = (struct afs_policy_info *)(uintptr_t)(U_HEAP + 1536);
    u8 digs[68], hashes[64];
    u_p32(digs, 0, CAP_FS_GRANTS_LEN);
    u_memcpy(digs + 4, CAP_DIGEST_AOSP1, 32);
    u_memcpy(digs + 36, CAP_DIGEST_AOSBS1, 32);
    fs_sha256(CAP_AOSP1_BYTES, sizeof CAP_AOSP1_BYTES, hashes);
    fs_sha256(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, hashes + 32);
    if (sys3(SYS_CAP32_OP, CAP32_OP_POLICY_INFO, U_HEAP + 1536, 0) != 0 ||
        uapp_leaf_files_check_policy_hdr((const u8 *)pi, sizeof *pi, digs, sizeof digs, hashes, sizeof hashes) != 1 ||
        !cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok() ||
        uapp_leaf_files_verify_core((const u8 *)S, sizeof *S, (const u8 *)CAP_FS_SPACES,
                                    sizeof CAP_FS_SPACES, CAP_FS_SPACES_LEN) != 1)
        return 0;
    u32 s1 = 0;
    for (u32 r = 0; r < CAP_FS_SEALED_LEN; ++r) {
        const struct cap_fs_sealed_row *b = &CAP_FS_SEALED[r];
        struct afs_obj *o = obj_by_label(b->space_id, (const u8 *)b->label, (u16)b->label_len);
        u64 row[6] = {(u64)b->type_bit | ((u64)b->conf_cls << 32), b->size, 0, 0, 0, 0};
        u_memcpy((u8 *)row + 16, b->cid, 32);
        if (!o || uapp_leaf_files_check_sealed(o->meta, 70, (const u8 *)row, sizeof row) != 1) return 0;
        s1 += b->space_id == 1 ? 1u : 0u;
    }
    return sp3_quota_check((i64)s1);
}

/* clang-format off */
#include "user_cap_files_v21.inc"
/* clang-format on */

static i64 send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl, u64 diag,
                          u64 desc) {
    u64 rep_va = U_HEAP + 12288ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, rep_va, 1) != 1) return AOS_ENOMEM;
    u64 msg = uapp_fill_ipc_env(rep_va, (const struct dom_ident_out *)(uintptr_t)U_HEAP, op, err, 1, 0, outcome,
                                err == 0 ? diag : 0, op_id, pl, plen);
    i64 sr = cap_sys_send_desc(0, msg, rep_va, rtok, err == 0 ? desc : 0);
    (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
    return sr;
}

struct req {
    u16 op, plen;
    u32 src;
    u64 op_id, rtok;
    const u8 *pl;
    struct afs_ticket_prov prov;
};
struct fold { u64 cls, fgn, sinks; };

static void reply_err(const struct req *r, u16 err, u64 outcome) {
    (void)send_env_reply(r->rtok, r->op, err, outcome, r->op_id, 0, 0, 0, 0);
}
static void reply_ok(const struct req *r, u64 outcome, u16 plen, const u8 *pl, u64 diag, u64 desc) {
    i64 em = uapp_leaf_err_map(0, send_env_reply(r->rtok, r->op, CAP_ERR_OK, outcome, r->op_id, plen, pl, diag, desc),
                               (i64)outcome);
    if (em >= 0) reply_err(r, (u16)(em >> 32), (u64)(em & 0xffffffffu));
}
static const struct cap_fs_grant_row *grant_for(u32 dom, u64 sid) { return cap_fs_grant(dom, sid); }
static int grant_has(const struct cap_fs_grant_row *g, u32 ops) { return g && (g->op_mask & ops) == ops; }
static int obj_visible(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta, u64 req) {
    u64 io[13];
    return g && eval_eff_policy(sid, meta, caller, g, req, 0, io) == 1;
}
static void fold_init(struct fold *f, const struct cap_fs_grant_row *g) {
    f->cls = f->fgn = 0;
    f->sinks = g ? g->sink_mask : 0;
}
static void fold_add(struct fold *f, u64 sid, const u8 *meta) {
    u64 io[13] = {f->cls, f->fgn, f->sinks, sid, 0, 0, 0, 0, 3};
    (void)uapp_leaf_files_eval_obj((const u8 *)S, sizeof *S, meta, 88, (u8 *)io, 104);
    f->cls = io[0];
    f->fgn = io[1];
    f->sinks = io[2];
}
static u64 fold_desc(const struct fold *f, u16 op) { return afs_desc(op, (u32)f->cls, (u32)f->fgn, (u32)f->sinks); }
static int mutate_ok(const struct req *r, const struct cap_fs_grant_row *g, u64 owner, u64 cls, u64 sealed, u64 new_cls,
                     u64 old_sinks, u64 new_sinks, u64 old_fgn, u64 new_fgn, u64 req, u64 oty, u64 oid) {
    if (!g) return 0;
    u64 a[22] = {r->src, owner, cls, sealed, g->op_mask, g->sink_mask, g->flags, g->max_cls, new_cls, 0,
                 old_sinks, new_sinks, old_fgn, new_fgn, S->sp[3].min_cls,
                 r->prov.dom_hwm, r->prov.dom_fhwm, r->prov.dom_sinks_ceil, req, g->type_mask, oty, oid};
    return afs_mutate_ok((const u8 *)a, sizeof a) == 1;
}
static int in_scope(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta) {
    u64 out[13];
    return g && eval_eff_policy(sid, meta, caller, g, 0, 1, out) == 1;
}
static u32 count_visible(u32 caller, u64 sid, u64 req, struct fold *f) {
    const struct cap_fs_grant_row *g = grant_for(caller, sid);
    if (!g) return 0;
    u64 io[7] = {caller, sid, req, f ? 1ull : 0ull, f ? f->cls : 0ull, f ? f->fgn : 0ull, f ? f->sinks : 0ull};
    u32 n = (u32)uapp_leaf_files_count_vis((const u8 *)S, sizeof *S, (const u8 *)g, sizeof *g, (u8 *)io, sizeof io);
    if (f) {
        f->cls = io[4];
        f->fgn = io[5];
        f->sinks = io[6];
    }
    return n;
}
static u32 enc_commit(const u8 *put_meta, u16 put_len, u64 del_oid) {
    u8 del_b[8];
    u_p64(del_b, 0, del_oid);
    g_commit_pl[0] = put_meta ? 1u : 0u;
    i64 r = uapp_leaf_files_enc_commit_sp(g_commit_pl, 4096, (const u8 *)&S->sp[3], sizeof S->sp[3],
                                          put_meta ? put_meta : del_b, put_meta ? (i64)put_len : 8);
    return r < 0 ? 0u : (u32)r;
}
static void sp3_advance_root(void) {
    struct afs_space *sp = &S->sp[3];
    u8 ents[32];
    entries_root(3, 0, 0, 0, ents);
    u_memcpy(sp->prev_root, sp->root, 32);
    sp->gen++;
    space_root_cid(3, sp->gen, sp->prev_root, ents, sp->root);
}
static void refuse_clean(const struct req *r, u16 err) {
    u_memcpy(S, B, sizeof *S);
    reply_err(r, err, OUTCOME_CLEAN_NONE);
}

/* Executes MIR-verified mutation admission / publication state machine (uapp_leaf_files_pub_step). */
static int files_pub_fsm(u64 mode, const struct req *r, struct pubop *op, const u8 *bcid, u32 blen,
                         const u8 *pmeta, u16 rlen, const u8 *rep, u32 add_blobs) {
    u8 st[64] = {0};
    u64 io[10] = {mode, (u64)g_v21_mode, (u64)g_store_halted, add_blobs, (bcid && blen > 0) ? 1ull : 0ull, 0, 0, 0, 0, 0};
    for (;;) {
        i64 act = uapp_leaf_files_pub_step(st, sizeof st, (u8 *)io, sizeof io);
        if (act == 0) return (int)io[0];
        if (act == 1) {
            io[6] = (u64)sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
            continue;
        }
        if (act != 5) return 0;
        switch (io[0]) {
        case 0:
            io[6] = (u64)sp3_quota_ok();
            break;
        case 1: {
            u64 m[16] = {r->rtok, g_sb_seq,
                         (u64)(u32)r->prov.grant_ver | ((u64)r->op << 32) |
                             (pmeta ? (((u64)pmeta[OM_CLS] << 48) | ((u64)pmeta[OM_FOREIGN] << 56)) : 0ull),
                         (pmeta ? (u64)pmeta[OM_SINKS] : 0ull) | ((u64)rlen << 16)};
            u_memcpy((u8 *)m + 32, B->sp[3].root, 32);
            u_memcpy((u8 *)m + 64, S->sp[3].root, 32);
            fs_sha256(r->pl, r->plen, (u8 *)m + 96);
            io[6] = uapp_leaf_files_pack_mut_plan((u8 *)(uintptr_t)(U_HEAP + 3072), sizeof(struct afs_mut_plan),
                                                  (const u8 *)m, sizeof m, rep ? rep : (const u8 *)m, (i64)rlen) == 0
                        ? (u64)sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_PLAN, 3ull, U_HEAP + 3072)
                        : (u64)AOS_EINVAL;
            break;
        }
        case 2: {
            u64 boff = 0;
            if (g_v21_mode) {
                const u8 *nc[2] = {0, 0}, *nd[2] = {0, 0};
                u32 nl[2] = {0, 0}, nn = 0;
                if (bcid && blen > 0 && !blob_find(bcid)) {
                    nc[0] = bcid;
                    nd[0] = op->blob;
                    nl[0] = blen;
                    nn = 1u;
                }
                io[6] = v21_publish_state(nn, nc, nd, nl);
            } else {
                io[6] = publish_op(op, &boff);
            }
            io[7] = boff;
            break;
        }
        case 3:
            io[6] = g_sb_seq;
            break;
        case 4:
            io[6] = (u64)blob_index(bcid, io[1], blen);
            break;
        case 5:
            (void)rebuild_sp3_index();
            reply_ok(r, OUTCOME_COMMITTED, rlen, rep, 0, 0);
            break;
        case 6:
            io[6] = maybe_compact((u32)io[1]);
            break;
        case 7:
            u_memcpy(B, S, sizeof *S);
            break;
        case 8:
            if (io[1] & 1) store_halt();
            if (io[1] & 2) u_memcpy(S, B, sizeof *S);
            reply_err(r, (u16)io[2], io[3]);
            break;
        }
    }
}
static int begin_mutation(const struct req *r, u32 add_blobs) {
    return files_pub_fsm(0, r, 0, 0, 0, 0, 0, 0, add_blobs);
}
static void run_publication(const struct req *r, struct pubop *op, const u8 *bcid, u32 blen, const u8 *pmeta,
                            u16 rlen, const u8 *rep) {
    (void)files_pub_fsm(1, r, op, bcid, blen, pmeta, rlen, rep, 0);
}

#include "user_cap_files_rpc.inc"

/* Executes MIR-verified Files boot/mount/replay/repair/service-loop state machine (uapp_leaf_files_boot_step). */
i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0; (void)a1; (void)a2;
    static u8 st[448];
    static struct sb_scan peer;
    u64 io[14] = {(sizeof(struct afs_heap) + 8192ull + 4095ull) / 4096ull, 0};
    for (;;) {
        u8 *mem = st;
        i64 mlen = 0;
        if (io[12] == 1) {
            mem = (u8 *)(uintptr_t)U_HEAP;
            mlen = 136;
        } else if (io[12] == 2) {
            mem = g_blk_buf;
            mlen = 4096;
        } else if (io[12] == 3) {
            mem = G_FRAME;
            mlen = 4096;
        }
        i64 act = uapp_leaf_files_boot_step(st, sizeof st, (u8 *)io, sizeof io, mem, mlen);
        if (act == 0) return (i64)io[0];
        if (act == 1) {
            io[6] = (u64)sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
            continue;
        }
        if (act == 2) {
            io[6] = (u64)cap_sys_recv(1, &io[7], &io[8], &io[9], &io[10]);
            continue;
        }
        if (act != 4) continue;
        switch (io[0]) {
        case 0: {
            struct afs_heap *h = (struct afs_heap *)(uintptr_t)AFS_HEAP_BASE;
            g_v21_mode = (int)io[1];
            g_blk_gen = io[2];
            S = &h->cur;
            B = &h->bak;
            G_CKPT = h->ckpt;
            G_FRAME = h->frame;
            G_PAD = h->pad;
            g_commit_pl = (u8 *)(uintptr_t)(AFS_HEAP_BASE + ((sizeof(struct afs_heap) + 4095ull) & ~4095ull));
            break;
        }
        case 1:
            v21_wait_attach_keystore();
            break;
        case 2:
            io[6] = (u64)blk_flush_recovery();
            break;
        case 3:
            io[6] = (u64)v21_mount_region3((int)io[1]);
            break;
        case 4: {
            int rb = -1, sg = 0;
            io[6] = (u64)scan_superblocks(st + 224, &rb, &sg);
            io[7] = (u64)(i64)rb;
            io[8] = (u64)sg;
            io[9] = (u64)g_v1_saw_aosk;
            break;
        }
        case 5: {
            u8 *o = st + 328;
            io[6] = (u64)(uapp_leaf_files_parse_sb(st + 224, 100, o, 96) == 1);
            if (io[6]) {
                g_sb_seq = u_g64(o, 0);
                g_durable_seq = u_g64(o, 8);
                g_ckpt_seq = u_g64(o, 16);
                g_log_start = u_g64(o, 24);
                g_ring_cap = u_g64(o, 32);
                g_ring_head = u_g64(o, 40);
                g_ring_tail = u_g64(o, 48);
                g_sb_flags = (u16)u_g32(o, 56);
                g_erase_blk = u_g32(o, 60);
                g_key_epoch = u_g32(o, 64);
                g_max_rec_payload = u_g32(o, 68);
                g_prog_unit = u_g32(o, 72);
                u_memcpy(g_store_uuid, o + 76, 16);
                u_memset(S, 0, sizeof *S);
                g_cache_blk = 0xffffffffu;
            }
            break;
        }
        case 6:
            io[6] = (u64)blk_read_4k((u32)io[1], g_blk_buf);
            break;
        case 7:
            io[6] = (u64)log_read_bytes(io[1], G_FRAME, (u32)io[2]);
            break;
        case 8: {
            u64 cur = io[1];
            u32 flen = (u32)io[2], plen = flen - 32u;
            i64 k = (log_read_bytes(cur, G_FRAME, flen) &&
                     afs_frame_check(G_FRAME, (i64)flen, g_max_rec_payload) == (i64)flen)
                        ? uapp_leaf_files_replay_check(G_FRAME, (i64)flen, st + 160, 64, G_CKPT, AFS_CKPT_MAX)
                        : -1;
            const u8 *pl = G_FRAME + 28;
            u64 sid = u_g64(G_FRAME, 16);
            int ok = (k >= 0);
            if (k == 1) {
                i64 bl = afs_blob_check(pl, plen);
                u8 got[32];
                ok = bl >= 0 && (aosb1_leaf_cid(pl + 37, (size_t)bl, got),
                                 u_memeq(got, pl, 32) && blob_index(pl, cur + 65u, (u32)bl));
            } else if (k == 41) ok = apply_checkpoint(G_CKPT, (size_t)u_g64(st, 192));
            else if (k == 5) ok = apply_space_create(sid, pl, plen);
            else if (k == 2) ok = apply_commit(sid, pl, plen, cur);
            else if (k == 6) ok = apply_snap_op(sid, pl, plen);
            io[6] = (u64)(ok ? k : -1);
            break;
        }
        case 9:
            io[6] = (u64)(verify_policy_view() && rebuild_sp3_index());
            break;
        case 10: {
            int blk = (int)io[1];
            if (!io[2]) {
                io[6] = (blk_twophase_write_verify((u32)blk, g_blk_buf) == BLK_OK);
                if (io[6]) g_sb_next[blk] = 1;
            } else {
                u32 nx = 0;
                io[6] = blk_read_4k((u32)(1 - blk), g_blk_buf) &&
                        (scan_block(g_blk_buf, &peer),
                         uapp_leaf_files_check_peer((const u8 *)&peer, sizeof peer, st + 224, 100) == 1 &&
                         write_mirror((u32)blk, st + 224, g_sb_next[blk], &nx));
                if (io[6]) g_sb_next[blk] = nx;
            }
            break;
        }
        case 11:
            store_halt();
            break;
        case 12:
            (void)uapp_leaf_fill_svc_obs((u8 *)(uintptr_t)(U_HEAP + 512), sizeof(struct svc_ready_obs) + 32u,
                                         (const u8 *)(uintptr_t)U_HEAP, sizeof(struct dom_ident_out), S->sp[3].root, 32);
            io[7] = g_sb_seq;
            break;
        case 13:
            if (g_pend_n > 0) {
                struct pend_msg *p = &g_pend[g_pend_head];
                io[6] = (u64)p->msg;
                io[7] = p->rdx;
                io[8] = p->pva;
                io[9] = p->sgen;
                io[10] = p->rtok;
                io[11] = 1;
                g_pend_head = (g_pend_head + 1) % PEND_CAP;
                g_pend_n--;
            } else {
                io[11] = 0;
            }
            break;
        case 14:
            handle_request((i64)io[6], io[7], io[8], io[9], io[10]);
            break;
        }
    }
}
