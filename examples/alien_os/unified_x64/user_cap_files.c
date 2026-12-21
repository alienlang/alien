/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes.
 * Startup, heap allocation, V1/V2.1 mount/replay/repair, quota/index/policy/visibility evaluation,
 * reply envelope framing, publication/mutation admission, and main IPC dispatch loop run in MIR-verified
 * freestanding Typed Alien-S (capstone_uapp_leaves.aln + capstone_fspol_leaves.aln + capstone_fs_leaves.aln). */
#include "user_cap_rt.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_policy.h"
#include "capstone_fs_leaves.h"

extern i64 uapp_leaf_files_eval(const u8 *core, i64 clen, const u8 *aux, i64 alen, u8 *io, i64 iolen);
extern i64 uapp_leaf_files_pub_step(u8 *st, i64 sl, u8 *io, i64 il, u8 *mem, i64 ml);

static int g_v1_saw_aosk, g_v21_mode;
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap);

/* clang-format off */
#include "user_cap_files_store.inc"
#include "user_cap_files_mount.inc"
#include "user_cap_files_pub.inc"
/* clang-format on */

enum { OPM_READ = 1u, OPM_WRITE = 2u, OPM_CREATE = 4u, OPM_DELETE = 8u, OPM_SNAPSHOT = 16u, OPM_QUERY = 32u };
static u8 g_req[4096], g_rep[4096], *g_commit_pl;

struct req {
    u16 op, plen;
    u32 src;
    u64 op_id, rtok;
    const u8 *pl;
    struct afs_ticket_prov prov;
};
struct fold {
    u64 cls, fgn, sinks;
};

_Static_assert(OM_OID == 0u && OM_CID == 8u && OM_TYPE == 40u && OM_CLS == 42u && OM_SEALED == 43u &&
                   OM_SINKS == 44u && OM_FOREIGN == 45u && OM_PEP == 46u && OM_OWNER == 54u && OM_SIZE == 62u &&
                   OM_LLEN == 94u && OM_LABEL == 96u && AFS_CKPT_MAX == 32768u && CAP_KEYSTORE == 14u &&
                   CAP32_SPACES_ALL == 270u && CAP32_OP_SPACE_MUT_BEGIN == 4u && CAP32_OP_SPACE_MUT_END == 5u &&
                   CAP32_OP_SPACE_MUT_RECOVER == 6u && CAP32_OP_SPACE_MUT_PLAN == 11u &&
                   AFS_HEAP_BASE == 0x40110000ull && sizeof(struct fold) == 24 && sizeof(struct pend_msg) == 40 &&
                   sizeof(struct sb_scan) == 144 && offsetof(struct sb_scan, max_seq) == 32 &&
                   offsetof(struct sb_scan, raw) == 40 && sizeof(struct afs_core) == 156936 &&
                   offsetof(struct afs_core, objs) == 864 && offsetof(struct afs_core, snaps) == 76064 &&
                   offsetof(struct afs_core, floors) == 120064 && sizeof(struct afs_floor) == 24 &&
                   sizeof(struct afs_space) == 216 && sizeof(struct afs_obj) == 376 &&
                   sizeof(struct afs_snap) == 11000 && sizeof(struct afs_heap) == 379472 &&
                   offsetof(struct afs_heap, bak) == 156936 && offsetof(struct afs_heap, ckpt) == 313872 &&
                   offsetof(struct afs_heap, frame) == 346640 && offsetof(struct afs_space, root) == 184,
               "AlienFS core/heap ABI mismatch with capstone_uapp_leaves.aln");

static i64 files_eval(const void *aux, i64 alen, void *io, i64 iolen) {
    return uapp_leaf_files_eval((const u8 *)S, sizeof *S, (const u8 *)aux, alen, (u8 *)io, iolen);
}
static int rebuild_sp3_index(void) {
    g_sp3_keys[3] = 7ull;
    g_sp3_nkeys = files_eval(S, 0, g_sp3_keys, sizeof g_sp3_keys);
    return g_sp3_nkeys >= 0;
}
static void eff_policy(u64 sid, const u8 *meta, u64 *cls, u64 *sinks, u64 *fgn, u64 *pep) {
    u64 io[6] = {sid, 0, 0, 2, 0, 0};
    if (files_eval(meta, 88, io, 48) < 0) u_memset(io, 0, 32);
    *cls = io[0];
    *sinks = io[1];
    *fgn = io[2];
    *pep = io[3];
}
static int sp3_quota_check(i64 s1_exp) {
    size_t ck = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    u64 args[6] = {ck ? (u64)ck : ~0ull, space_snap_bytes(3), space_ordinary_bytes(3),
                   s1_exp >= 0 ? space_ordinary_bytes(1) : 0ull, s1_exp >= 0 ? space_ordinary_bytes(2) : 0ull,
                   (u64)s1_exp};
    u64 io[4] = {0, 0, 0, 5};
    return files_eval(args, sizeof args, io, sizeof io) == 1;
}
static int verify_policy_view(void) {
    u8 digs[68], hio[96] = {0}, sio[32 + sizeof CAP_FS_SPACES + sizeof CAP_FS_SEALED] = {0};
    u_p32(digs, 0, CAP_FS_GRANTS_LEN);
    u_memcpy(digs + 4, CAP_DIGEST_AOSP1, 32);
    u_memcpy(digs + 36, CAP_DIGEST_AOSBS1, 32);
    fs_sha256(CAP_AOSP1_BYTES, sizeof CAP_AOSP1_BYTES, hio + 32);
    fs_sha256(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, hio + 64);
    u_p64(hio, 24, 10ull);
    if (sys3(SYS_CAP32_OP, CAP32_OP_POLICY_INFO, U_HEAP + 1536, 0) != 0 ||
        uapp_leaf_files_eval((const u8 *)(uintptr_t)(U_HEAP + 1536), sizeof(struct afs_policy_info),
                             digs, sizeof digs, hio, sizeof hio) != 1 ||
        !cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok())
        return 0;
    u_p64(sio, 0, CAP_FS_SPACES_LEN);
    u_p64(sio, 24, 11ull);
    u_memcpy(sio + 32, CAP_FS_SPACES, sizeof CAP_FS_SPACES);
    u_memcpy(sio + 32 + sizeof CAP_FS_SPACES, CAP_FS_SEALED, sizeof CAP_FS_SEALED);
    i64 s1 = files_eval(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, sio, sizeof sio);
    return s1 >= 0 && sp3_quota_check(s1);
}

/* clang-format off */
#include "user_cap_files_v21.inc"
/* clang-format on */

static i64 files_fsm(u64 mode, const struct req *r, struct pubop *op, const u8 *bcid, u32 blen,
                     const u8 *pmeta, u16 rlen, const u8 *rep, u32 add_blobs, u64 *rio);

static i64 files_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl, u64 diag,
                       u64 desc, u64 retry) {
    u64 rio[14] = {3, op, err, outcome, op_id, plen, diag, desc, rtok, retry};
    return files_fsm(3, 0, 0, 0, 0, 0, plen, pl, 0, rio);
}
static i64 send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl, u64 diag, u64 desc) {
    return files_reply(rtok, op, err, outcome, op_id, plen, pl, diag, desc, 0);
}
static void reply_err(const struct req *r, u16 err, u64 outcome) {
    (void)files_reply(r->rtok, r->op, err, outcome, r->op_id, 0, 0, 0, 0, 0);
}
static void reply_ok(const struct req *r, u64 outcome, u16 plen, const u8 *pl, u64 diag, u64 desc) {
    (void)files_reply(r->rtok, r->op, CAP_ERR_OK, outcome, r->op_id, plen, pl, diag, desc, 1);
}
static const struct cap_fs_grant_row *grant_for(u32 dom, u64 sid) { return cap_fs_grant(dom, sid); }
static int grant_has(const struct cap_fs_grant_row *g, u32 ops) { return g && (g->op_mask & ops) == ops; }
static u64 fold_desc(const struct fold *f, u16 op) { return afs_desc(op, (u32)f->cls, (u32)f->fgn, (u32)f->sinks); }
static void refuse_clean(const struct req *r, u16 err) { (void)files_fsm(2, r, 0, 0, 0, 0, 0, 0, err, 0); }

static int obj_check(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta, u64 req, u64 mode) {
    if (!g) return 0;
    u64 io[6] = {sid, caller, req, mode, 0, 0};
    u_memcpy(io + 4, g, sizeof *g);
    return files_eval(meta, 88, io, 48) == 1;
}
static int obj_visible(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta, u64 req) {
    return obj_check(caller, g, sid, meta, req, 0);
}
static int in_scope(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta) {
    return obj_check(caller, g, sid, meta, 0, 1);
}
static void fold_init(struct fold *f, const struct cap_fs_grant_row *g) {
    f->cls = 0;
    f->fgn = 0;
    f->sinks = g ? g->sink_mask : 0;
}
static void fold_add(struct fold *f, u64 sid, const u8 *meta) {
    u64 io[6] = {f->cls, f->fgn, f->sinks, 3, sid, 0};
    (void)files_eval(meta, 88, io, 48);
    u_memcpy(f, io, sizeof *f);
}
static int mutate_ok(const struct req *r, const struct cap_fs_grant_row *g, u64 owner, u64 cls, u64 sealed, u64 new_cls,
                     u64 old_sinks, u64 new_sinks, u64 old_fgn, u64 new_fgn, u64 req, u64 oty, u64 oid) {
    if (!g) return 0;
    u64 a[22] = {r->src, owner, cls, sealed, g->op_mask, g->sink_mask, g->flags, g->max_cls, new_cls, 0,
                 old_sinks, new_sinks, old_fgn, new_fgn, S->sp[3].min_cls, r->prov.dom_hwm, r->prov.dom_fhwm,
                 r->prov.dom_sinks_ceil, req, g->type_mask, oty, oid};
    return afs_mutate_ok((const u8 *)a, sizeof a) == 1;
}
static u32 count_visible(u32 caller, u64 sid, u64 req, struct fold *f) {
    const struct cap_fs_grant_row *g = grant_for(caller, sid);
    if (!g) return 0;
    u64 io[7] = {caller, sid, req, 4ull | ((f ? 1ull : 0ull) << 32), f ? f->cls : 0ull, f ? f->fgn : 0ull,
                 f ? f->sinks : 0ull};
    u32 n = (u32)files_eval(g, sizeof *g, io, sizeof io);
    if (f) u_memcpy(f, io + 4, sizeof *f);
    return n;
}
static u32 enc_commit(const u8 *put_meta, u16 put_len, u64 del_oid) {
    u_p64(g_commit_pl, 0, del_oid);
    u_p64(g_commit_pl, 24, 9ull);
    i64 r = files_eval(put_meta ? put_meta : g_commit_pl, put_meta ? (i64)put_len : 0, g_commit_pl, 4096);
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
static int begin_mutation(const struct req *r, u32 add_blobs) {
    return (int)files_fsm(0, r, 0, 0, 0, 0, 0, 0, add_blobs, 0);
}
static void run_publication(const struct req *r, struct pubop *op, const u8 *bcid, u32 blen, const u8 *pmeta,
                            u16 rlen, const u8 *rep) {
    (void)files_fsm(1, r, op, bcid, blen, pmeta, rlen, rep, 0, 0);
}

#include "user_cap_files_rpc.inc"

/* Unified coroutine driver for boot/mount/service-loop (mode 4) and mutation/publication/refusal/reply (modes 0..3). */
static i64 files_fsm(u64 mode, const struct req *r, struct pubop *op, const u8 *bcid, u32 blen,
                     const u8 *pmeta, u16 rlen, const u8 *rep, u32 add_blobs, u64 *rio) {
    static u8 boot_st[512];
    u8 pub_st[144] = {0};
    u8 *st = mode == 4 ? boot_st : pub_st, *plan = (u8 *)(uintptr_t)(U_HEAP + 3072);
    i64 sl = mode == 4 ? (i64)sizeof boot_st : (i64)sizeof pub_st;
    u64 lio[14] = {mode, mode == 4 ? (sizeof(struct afs_heap) + 8192ull + 4095ull) / 4096ull
                       : mode == 2 ? add_blobs : (u64)g_v21_mode,
                   (u64)g_store_halted, add_blobs, (bcid && blen > 0) ? 1ull : 0ull,
                   pmeta ? (u64)((uintptr_t)pmeta - AFS_HEAP_BASE) : 0ull};
    u64 *io = rio ? rio : lio;
    u8 *const mtbl[4] = {plan, (u8 *)(uintptr_t)AFS_HEAP_BASE, (u8 *)(uintptr_t)U_HEAP, g_blk_buf};
    const i64 ltbl[4] = {(i64)sizeof(struct afs_mut_plan), (i64)sizeof(struct afs_heap), 16384, 4096};
    for (;;) {
        u64 sel = io[12] < 4ull ? io[12] : 0ull;
        i64 act = uapp_leaf_files_pub_step(st, sl, (u8 *)io, sizeof lio, mtbl[sel], ltbl[sel]);
        if (act == 0) return (i64)io[0];
        if (act == 9) continue;
        if (act == 1) io[6] = (u64)sys6((i64)io[0], io[1], io[2], io[3], io[4], io[5]);
        else if (act == 2) io[6] = (u64)cap_sys_recv(1, &io[7], &io[8], &io[9], &io[10]);
        else if (act == 6) {
            if (rep && io[3] > 0) u_memcpy((u8 *)(uintptr_t)(U_HEAP + 12360), rep, (size_t)io[3]);
            io[6] = (u64)cap_sys_send_desc(0, io[0], U_HEAP + 12288ull, io[1], io[2]);
        } else if (act == 5) {
            if (io[0] == 0) io[6] = (u64)sp3_quota_check(-1);
            else if (io[0] == 1) {
                fs_sha256(r->pl, r->plen, plan + 32);
                if (rep && rlen <= 48u) u_memcpy(plan + 128, rep, rlen);
                io[6] = r->rtok;
                io[7] = g_sb_seq;
                io[8] = (u64)(u32)r->prov.grant_ver | ((u64)r->op << 32) | ((u64)rlen << 48);
            } else if (io[0] == 2) {
                u64 boff = 0;
                const u8 *nc[2] = {bcid, 0}, *nd[2] = {op->blob, 0};
                u32 nl[2] = {blen, 0}, nn = (bcid && blen > 0 && !blob_find(bcid)) ? 1u : 0u;
                io[6] = g_v21_mode ? v21_publish_state(nn, nc, nd, nl) : publish_op(op, &boff);
                io[7] = boff;
                io[8] = g_sb_seq;
            } else if (io[0] == 4) io[6] = (u64)blob_index(bcid, io[1], blen);
            else if (io[0] == 5) {
                (void)rebuild_sp3_index();
                reply_ok(r, OUTCOME_COMMITTED, rlen, rep, 0, 0);
            } else if (io[0] == 6) io[6] = maybe_compact((u32)io[1]);
            else if (io[0] == 8) {
                if (io[1] & 1) store_halt();
                reply_err(r, (u16)io[2], io[3]);
            }
        } else if (act == 4) {
            if (io[0] == 0) {
                struct afs_heap *h = (struct afs_heap *)(uintptr_t)AFS_HEAP_BASE;
                g_v21_mode = (int)io[1];
                g_blk_gen = io[2];
                S = &h->cur;
                B = &h->bak;
                G_CKPT = h->ckpt;
                G_FRAME = h->frame;
                G_PAD = h->pad;
                g_commit_pl = (u8 *)(uintptr_t)(AFS_HEAP_BASE + ((sizeof(struct afs_heap) + 4095ull) & ~4095ull));
            } else if (io[0] == 1) v21_wait_attach_keystore();
            else if (io[0] == 2) io[6] = (u64)blk_flush_recovery();
            else if (io[0] == 3) io[6] = (u64)v21_mount_region3((int)io[1]);
            else if (io[0] == 4) {
                int rb = -1, sg = 0;
                io[6] = (u64)scan_superblocks(st + 224, &rb, &sg);
                io[7] = (u64)(i64)rb;
                io[8] = (u64)sg;
                io[9] = (u64)g_v1_saw_aosk;
            } else if (io[0] == 5) {
                const u8 *sb = st + 224;
                g_sb_seq = u_g64(sb, 8);
                g_durable_seq = u_g64(sb, 16);
                g_ckpt_seq = u_g64(sb, 24);
                g_log_start = u_g64(sb, 32);
                g_ring_cap = u_g64(sb, 40);
                g_ring_head = u_g64(sb, 48);
                g_ring_tail = u_g64(sb, 56);
                g_sb_flags = u_g16(sb, 6);
                g_erase_blk = u_g32(sb, 64);
                g_key_epoch = u_g32(sb, 68);
                g_max_rec_payload = u_g32(sb, 88);
                g_prog_unit = u_g32(sb, 92);
                u_memcpy(g_store_uuid, sb + 72, 16);
                g_cache_blk = 0xffffffffu;
            } else if (io[0] == 6) io[6] = (u64)blk_read_4k((u32)io[1], g_blk_buf);
            else if (io[0] == 7) io[6] = (u64)log_read_bytes(io[1], G_FRAME, (u32)io[2]);
            else if (io[0] == 8) {
                const u8 *pl = G_FRAME + 28;
                u64 sid = u_g64(G_FRAME, 16);
                if (io[1] == 0) io[6] = (u64)(afs_frame_check(G_FRAME, (i64)io[2], g_max_rec_payload) == (i64)io[2]);
                else if (io[1] == 1) {
                    i64 bl = afs_blob_check(pl, (i64)io[3]);
                    u8 got[32];
                    io[6] = (u64)(bl >= 0 && (aosb1_leaf_cid(pl + 37, (size_t)bl, got),
                                              u_memeq(got, pl, 32) && blob_index(pl, io[2] + 65u, (u32)bl)));
                } else if (io[1] == 41) io[6] = (u64)apply_checkpoint(G_CKPT, (size_t)u_g64(st, 192));
                else if (io[1] == 5) io[6] = (u64)apply_space_create(sid, pl, (u32)io[3]);
                else if (io[1] == 2) io[6] = (u64)apply_commit(sid, pl, (u32)io[3], io[2]);
                else io[6] = (u64)apply_snap_op(sid, pl, (u32)io[3]);
            } else if (io[0] == 9) io[6] = (u64)(verify_policy_view() && rebuild_sp3_index());
            else if (io[0] == 10) {
                int blk = (int)io[1];
                u32 nx = 1;
                if (io[2] == 1) scan_block(g_blk_buf, (struct sb_scan *)(st + 352));
                else {
                    io[6] = (u64)(io[2] == 0 ? blk_twophase_write_verify((u32)blk, g_blk_buf) == BLK_OK
                                             : write_mirror((u32)blk, st + 224, g_sb_next[blk], &nx));
                    if (io[6]) g_sb_next[blk] = nx;
                }
            } else if (io[0] == 11) store_halt();
            else if (io[0] == 12) {
                u_memcpy((u8 *)(uintptr_t)(U_HEAP + 616), S->sp[3].root, 32);
                io[7] = g_sb_seq;
            } else if (io[0] == 13) {
                io[11] = g_pend_n > 0 ? 1ull : 0ull;
                if (g_pend_n > 0) {
                    u_memcpy(io + 6, &g_pend[g_pend_head], sizeof(struct pend_msg));
                    g_pend_head = (g_pend_head + 1) % PEND_CAP;
                    g_pend_n--;
                }
            } else if (io[0] == 14) handle_request((i64)io[6], io[7], io[8], io[9], io[10]);
        }
    }
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    return files_fsm(4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}
