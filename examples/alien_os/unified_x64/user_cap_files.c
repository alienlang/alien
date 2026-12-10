/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes.
 * Settles the device frontier with a verified recovery flush, then mounts Region 3 through blk_drv (40):
 *   - V1 mode (plaintext FloorPort): canonical dual-mirror AOSB row selection, bounded AOSLOG1 replay of the
 *     committed circular interval (SPACE_CREATE, BLOB, COMMIT, SNAP_OP and Checkpoint parts), Row-3 mirror repair
 *     and Row-2 same-generation trailing-torn repair, Deviation D1 two-phase write-verify and circular compaction.
 *   - V2.1 mode (TPM / Ring-0 KeystoreCap): receives the REGION3 KeystoreCap via OP_FS_ATTACH_KEYSTORE, checks for
 *     V1 plaintext downgrade, runs KS_OP_AOSK_RECONCILE / GENESIS or authenticated AOSKSB01 + encrypted AOSKBLK1
 *     manifest replay (canonical 1:BLOB / 4:CHECKPOINT + 0:PAD, and AOSKBLB2 for 3,964..4,004 B blobs), and commits
 *     every mutation through the 4-step non-circular CoW protocol (RESERVE / SEAL_BLOCK / STAGE_ROOT / COMMIT).
 * Both modes share the same signed AOSP1 / AOSBS1 policy and sealed-manifest verification, the unified Section 2.2
 * kernel information-flow authority (CAP32_OP_TICKET_PROV, SPACE_MUT_PLAN / END, reply-descriptor taint folding,
 * writer egress freeze, STORE_FENCE and staged recovery before SYS_SVC_READY), all OP_FS_* / picker / broker /
 * consent RPC handlers, and all 24/24 MIR-verified Typed Alien-S storage leaves in .text.alien_fs. */
#include "user_cap_rt.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_policy.h"
#include "capstone_fs_leaves.h"

static int g_v1_saw_aosk;
static int g_v21_mode;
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

static u8 g_req[4096];
static u8 g_rep[4096];

/* ---- Replay driver ---- */
static int replay_segment(u64 cur, u64 end, u64 *prev_seq, u64 *ckpt_pi, u64 *ckpt_pt, u64 *ckpt_id, size_t *ckpt_len,
                          int *ckpt_done) {
    while (cur < end) {
        if (cur + 32ull > end || !log_read_bytes(cur, G_FRAME, 28)) return 0;
        u32 plen = u_g32(G_FRAME, 24);
        if (plen > g_max_rec_payload || cur + 32ull + plen > end) return 0;
        if (!log_read_bytes(cur, G_FRAME, 32u + plen)) return 0;
        if (afs_frame_check(G_FRAME, 32 + plen, g_max_rec_payload) != (i64)(32 + plen)) return 0;
        u8 rt = G_FRAME[5];
        u16 fl = u_g16(G_FRAME, 6);
        u64 seq = u_g64(G_FRAME, 8), sid = u_g64(G_FRAME, 16);
        const u8 *pl = G_FRAME + 28;
        if (fl & 1u) return 0; /* encrypted records are not part of this plaintext profile */
        if (rt != 0) {
            if (g_ckpt_seq == 0 && *prev_seq == 0 && seq != 1) return 0;
            if (*prev_seq > 0 && seq != *prev_seq + 1) return 0;
            if (seq == 0 || (*ckpt_pi > 0 && rt != 4)) return 0;
            if (rt != 4 && rt != 1 && sid < 1) return 0;
            if (rt == 1) {
                i64 bl = afs_blob_check(pl, plen);
                u8 got[32];
                if (bl < 0) return 0;
                aosb1_leaf_cid(pl + 37, (size_t)bl, got);
                if (!u_memeq(got, pl, 32) || !blob_index(pl, cur + 65u, (u32)bl)) return 0;
            } else if (rt == 4) {
                if (*ckpt_done || g_ckpt_seq == 0 || seq > g_ckpt_seq || plen < 16u) return 0;
                u64 id = u_g64(pl, 0);
                u32 pi = u_g32(pl, 8), pt = u_g32(pl, 12);
                if (pt < 1 || pi >= pt || pi != *ckpt_pi || (*ckpt_pi > 0 && (id != *ckpt_id || pt != *ckpt_pt)))
                    return 0;
                if (((fl & 2u) != 0) != (pi + 1 == pt) || *ckpt_len + (plen - 16u) > AFS_CKPT_MAX) return 0;
                u_memcpy(G_CKPT + *ckpt_len, pl + 16, plen - 16u);
                *ckpt_len += plen - 16u;
                *ckpt_id = id;
                *ckpt_pt = pt;
                *ckpt_pi = pi + 1;
                if (pi + 1 == pt) {
                    if (seq != g_ckpt_seq || !apply_checkpoint(G_CKPT, *ckpt_len)) return 0;
                    *ckpt_done = 1;
                    *ckpt_pi = 0;
                }
            } else if (seq <= g_ckpt_seq) {
                return 0;
            } else if (rt == 5) {
                if (!apply_space_create(sid, pl, plen)) return 0;
            } else if (rt == 2) {
                if (!apply_commit(sid, pl, plen, cur)) return 0;
            } else if (rt == 6) {
                if (!apply_snap_op(sid, pl, plen)) return 0;
            } else {
                return 0;
            }
            *prev_seq = seq;
        }
        cur += 32ull + plen;
    }
    return 1;
}

/* Rebuilds the sorted Space-3 object index through the verified index leaves. */
static int rebuild_sp3_index(void) {
    g_sp3_nkeys = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
        if (!S->objs[i].used || S->objs[i].sid != 3) continue;
        i64 n = afs_idx_insert((u8 *)g_sp3_keys, sizeof g_sp3_keys, g_sp3_nkeys, (i64)S->objs[i].oid);
        if (n < 0) return 0;
        g_sp3_nkeys = n;
    }
    return 1;
}

/* Effective object policy: ObjectMeta tightened by the retained PolicyFloor (also for historical entries). */
static void eff_policy(u64 sid, const u8 *meta, u64 *cls, u64 *sinks, u64 *fgn, u64 *pep) {
    *cls = meta[OM_CLS];
    *sinks = meta[OM_SINKS];
    *fgn = meta[OM_FOREIGN];
    *pep = u_g64(meta, OM_PEP);
    struct afs_floor *f = floor_get(sid, u_g64(meta, OM_OID));
    if (f) {
        if (f->cls > *cls) *cls = f->cls;
        *sinks &= f->sinks;
        if (f->foreign) *fgn = 1;
        if (f->pep > *pep) *pep = f->pep;
    }
}

/* Exact serialized size of the canonical T1 Checkpoint (all three Spaces), or ~0 when it does not fit. */
static u64 ckpt_total_bytes(void) {
    size_t n = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    return n ? (u64)n : ~0ull;
}

/* T1 Space-3 budgets including the 32,768 B total checkpoint quota (exact serialized size). */
static int sp3_quota_ok(void) {
    const struct afs_space *sp = &S->sp[3];
    u64 q[12] = {space_obj_count(3),
                 sp->max_objs,
                 space_used_bytes(3),
                 sp->max_bytes,
                 space_snap_bytes(3),
                 sp->max_snap_bytes,
                 space_ordinary_bytes(3),
                 sp->max_ckpt,
                 snap_count(),
                 sp->max_snaps,
                 ckpt_total_bytes(),
                 AFS_CKPT_MAX};
    return afs_quota_check((const u8 *)q, sizeof q) == 0;
}

/* AOSBS1 sealed boot content: every manifest row names exactly one sealed Space object with the signed label, type
 * bit, class, size and CID, and Space 1 holds nothing else. */
static int verify_sealed_manifest(void) {
    u32 s1 = 0;
    for (u32 r = 0; r < CAP_FS_SEALED_LEN; ++r) {
        const struct cap_fs_sealed_row *b = &CAP_FS_SEALED[r];
        struct afs_obj *o = obj_by_label(b->space_id, (const u8 *)b->label, (u16)b->label_len);
        if (!o || !o->meta[OM_SEALED] || u_g16(o->meta, OM_TYPE) != b->type_bit || o->meta[OM_CLS] != b->conf_cls ||
            u_g64(o->meta, OM_SIZE) != b->size || !u_memeq(o->meta + OM_CID, b->cid, 32))
            return 0;
        s1 += b->space_id == 1 ? 1u : 0u;
    }
    return space_obj_count(1) == s1;
}

/* Signed policy check before readiness: the canonical AOSP1 / AOSBS1 bytes hash to the compiled digests, which equal
 * the kernel's boot-verified digests; the generated views equal the canonical bytes; mounted Spaces match the signed
 * SpacePolicy rows (owner, class floor, byte / snapshot / object / checkpoint budgets, four-snapshot profile); the
 * sealed manifest holds; object counts and extents are deliverable by their whole-object path; Space-3 metadata fits
 * the snapshot entry bound; every Space's ordinary checkpoint bytes fit its certified quota; Space-3 budgets and the
 * total checkpoint quota hold. */
static int verify_policy_view(void) {
    static const u32 max_live[4] = {0, 16, 120, 64};
    static const u64 max_ext[4] = {0, AFS_READ_MAX, AFS_SP2_READ_MAX, AFS_SP3_WRITE_MAX};
    struct afs_policy_info *pi = (struct afs_policy_info *)(uintptr_t)(U_HEAP + 1536);
    u8 h[32];
    if (sys3(SYS_CAP32_OP, CAP32_OP_POLICY_INFO, U_HEAP + 1536, 0) != 0 || pi->version != 1 ||
        pi->grants != CAP_FS_GRANTS_LEN || !u_memeq(pi->aosp1, CAP_DIGEST_AOSP1, 32) ||
        !u_memeq(pi->aosbs1, CAP_DIGEST_AOSBS1, 32))
        return 0;
    fs_sha256(CAP_AOSP1_BYTES, sizeof CAP_AOSP1_BYTES, h);
    if (!u_memeq(h, CAP_DIGEST_AOSP1, 32)) return 0;
    fs_sha256(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, h);
    if (!u_memeq(h, CAP_DIGEST_AOSBS1, 32) || !cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok()) return 0;
    for (u32 r = 0; r < CAP_FS_SPACES_LEN; ++r) {
        const struct cap_fs_space_row *row = &CAP_FS_SPACES[r];
        if (row->space_id < 1 || row->space_id > 3) return 0;
        const struct afs_space *sp = &S->sp[row->space_id];
        if (!sp->present || sp->owner != row->owner_dom || sp->min_cls != row->min_cls ||
            sp->max_bytes != row->max_bytes || sp->max_snap_bytes != row->max_snap_bytes ||
            sp->max_objs != row->max_objs || sp->max_ckpt != row->max_ckpt_bytes || sp->max_snaps != AFS_MAX_SNAPS)
            return 0;
    }
    if (!verify_sealed_manifest()) return 0;
    for (u64 sid = 1; sid <= 3; ++sid) {
        if (space_obj_count(sid) > max_live[sid]) return 0;
        if (space_ordinary_bytes(sid) > S->sp[sid].max_ckpt) return 0; /* certified per-Space checkpoint quota */
        for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
            const struct afs_obj *o = &S->objs[i];
            if (!o->used || o->sid != sid) continue;
            if (u_g64(o->meta, OM_SIZE) > max_ext[sid] || (sid == 3 && o->meta_len > AFS_SP3_META)) return 0;
        }
    }
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        for (u32 k = 0; S->snaps[s].used && k < S->snaps[s].n; ++k)
            if (u_g64(S->snaps[s].metas[k], OM_SIZE) > AFS_SP3_WRITE_MAX || S->snaps[s].mlen[k] > AFS_SP3_META)
                return 0;
    return sp3_quota_ok();
}

static int mount_region3(u8 sb[100], int *repair_blk, int *same_gen) {
    int row = scan_superblocks(sb, repair_blk, same_gen);
    if (row == 0) return 0;
    g_sb_flags = u_g16(sb, 6);
    g_sb_seq = u_g64(sb, 8);
    g_durable_seq = u_g64(sb, 16);
    g_ckpt_seq = u_g64(sb, 24);
    g_log_start = u_g64(sb, 32);
    g_ring_cap = u_g64(sb, 40);
    g_ring_head = u_g64(sb, 48);
    g_ring_tail = u_g64(sb, 56);
    g_erase_blk = u_g32(sb, 64);
    g_key_epoch = u_g32(sb, 68);
    u_memcpy(g_store_uuid, sb + 72, 16);
    g_max_rec_payload = u_g32(sb, 88);
    g_prog_unit = u_g32(sb, 92);
    if ((g_sb_flags & 6u) != 0) return 0; /* encrypted-store or emergency-quarantine flag */
    for (u32 kb = 2; kb <= 3; ++kb) {
        if (!blk_read_4k(kb, g_blk_buf)) return 0;
        if (u_memeq(g_blk_buf, "AOSK", 4)) {
            g_v1_saw_aosk = 1;
            return 0;
        }
    }
    u_memset(S, 0, sizeof *S);
    g_cache_blk = 0xffffffffu;
    u64 prev = 0, pi = 0, pt = 0, id = 0;
    size_t clen = 0;
    int done = 0;
    if (!(g_durable_seq == 0 && g_ring_head == g_ring_tail)) {
        if (g_ring_head < g_ring_tail) {
            if (!replay_segment(g_ring_head, g_ring_tail, &prev, &pi, &pt, &id, &clen, &done)) return 0;
        } else {
            if (!replay_segment(g_ring_head, ring_end(), &prev, &pi, &pt, &id, &clen, &done)) return 0;
            if (!replay_segment(g_log_start, g_ring_tail, &prev, &pi, &pt, &id, &clen, &done)) return 0;
        }
    }
    if (prev != g_durable_seq || pi != 0 || (g_ckpt_seq > 0 && !done)) return 0;
    return verify_policy_view() && rebuild_sp3_index();
}

/* Row-3 repair after full validation: rewrite only the deficient mirror (blank block, slot 0 = selected AOSB). */
static int repair_mirror(int blk, const u8 sb[100]) {
    u_memset(g_blk_buf, 0xff, 4096);
    u_memcpy(g_blk_buf, sb, 100);
    if (blk_twophase_write_verify((u32)blk, g_blk_buf) != BLK_OK) return 0;
    g_sb_next[blk] = 1;
    return 1;
}

/* Row-2 same-generation repair: reverify the clean peer still selects exactly N with no trailing tear, then write N
 * into the next eligible slot of the dirty mirror (rolling over to a blank block at slot 0 when no slot remains). */
static int repair_same_gen(int dirty, const u8 sb[100]) {
    static struct sb_scan peer;
    if (!blk_read_4k((u32)(1 - dirty), g_blk_buf)) return 0;
    scan_block(g_blk_buf, &peer);
    if (peer.has_inv || peer.conflict || peer.torn_after || peer.max_seq != u_g64(sb, 8) || !u_memeq(peer.raw, sb, 100))
        return 0;
    u32 nx = 0;
    if (!write_mirror((u32)dirty, sb, g_sb_next[dirty], &nx)) return 0;
    g_sb_next[dirty] = nx;
    return 1;
}

/* clang-format off */
#include "user_cap_files_v21.inc"
/* clang-format on */

/* ---- Replies and rights ---- */
/* Sends one envelope reply (moved page) with the kernel policy descriptor `desc` in R8; returns the send result. */
static i64 send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl, u64 diag,
                          u64 desc) {
    u64 rep_va = U_HEAP + 12288ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, rep_va, 1) != 1) return AOS_ENOMEM;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)rep_va;
    u_memset((void *)(uintptr_t)rep_va, 0, 4096);
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = err;
    env->src_dom_id = (u32)id->dom_id;
    env->src_dom_gen = id->dom_gen;
    env->arg0 = outcome;
    env->arg1 = err == 0 ? diag : 0;
    env->arg3 = op_id;
    if (err == 0 && plen > 0 && pl) u_memcpy((u8 *)(uintptr_t)(rep_va + 72), pl, plen);
    u64 msg = cap_msg_rep_env(op, err, err == 0 ? plen : 0u, (u16)(op_id & 0x3fffu));
    i64 sr = cap_sys_send_desc(0, msg, rep_va, rtok, err == 0 ? desc : 0);
    (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
    return sr;
}

struct req {
    u16 op;
    u16 plen;
    u32 src;
    u64 op_id;
    u64 rtok;
    const u8 *pl;
    struct afs_ticket_prov prov; /* kernel-authenticated admission snapshot (mutators) */
};

static void reply_err(const struct req *r, u16 err, u64 outcome) {
    (void)send_env_reply(r->rtok, r->op, err, outcome, r->op_id, 0, 0, 0, 0);
}

/* A success reply the kernel refuses (stale admission view, not ready, fenced or frozen recipient) is discarded
 * before mapping; the ticket then retires with a clean CAP_ERR_STALE envelope carrying nothing. */
static void reply_ok(const struct req *r, u64 outcome, u16 plen, const u8 *pl, u64 diag, u64 desc) {
    i64 sr = send_env_reply(r->rtok, r->op, CAP_ERR_OK, outcome, r->op_id, plen, pl, diag, desc);
    if (sr == AOS_ESTALE || sr == AOS_EAGAIN || sr == AOS_EINVAL || sr == AOS_EPERM)
        reply_err(r, outcome == OUTCOME_COMMITTED ? CAP_ERR_DEV_FAULT : CAP_ERR_STALE,
                  outcome == OUTCOME_COMMITTED ? OUTCOME_ISSUED_INDETERMINATE : OUTCOME_CLEAN_NONE);
}

static const struct cap_fs_grant_row *grant_for(u32 dom, u64 sid) { return cap_fs_grant(dom, sid); }

static int grant_has(const struct cap_fs_grant_row *g, u32 ops) { return g && (g->op_mask & ops) == ops; }

static int obj_visible(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta, u64 req) {
    if (!g) return 0;
    u64 cls, sinks, fgn, pep;
    eff_policy(sid, meta, &cls, &sinks, &fgn, &pep);
    u64 a[13] = {
        caller,       u_g64(meta, OM_OWNER), cls,        meta[OM_SEALED], g->op_mask,         req, g->sink_mask, sinks,
        g->type_mask, u_g16(meta, OM_TYPE),  g->max_cls, g->flags,        u_g64(meta, OM_OID)};
    return afs_visible((const u8 *)a, sizeof a) == 1;
}

/* Policy fold accumulator for a read reply descriptor: max class / foreign and intersection of effective sinks. */
struct fold {
    u64 cls, fgn, sinks;
};

static void fold_init(struct fold *f, const struct cap_fs_grant_row *g) {
    f->cls = 0;
    f->fgn = 0;
    f->sinks = g ? g->sink_mask : 0;
}

static void fold_add(struct fold *f, u64 sid, const u8 *meta) {
    u64 cls, sinks, fgn, pep;
    eff_policy(sid, meta, &cls, &sinks, &fgn, &pep);
    if (cls > f->cls) f->cls = cls;
    if (fgn) f->fgn = 1;
    f->sinks &= sinks;
}

static u64 fold_desc(const struct fold *f, u16 op) { return afs_desc(op, (u32)f->cls, (u32)f->fgn, (u32)f->sinks); }

/* Root 14 with the kernel-authenticated writer provenance of the ticket (class / foreign high-water marks and sink
 * ceiling captured at admission and revalidated by the kernel at SPACE_MUT_BEGIN). */
static int mutate_ok(const struct req *r, const struct cap_fs_grant_row *g, u64 owner, u64 cls, u64 sealed, u64 new_cls,
                     u64 old_sinks, u64 new_sinks, u64 old_fgn, u64 new_fgn, u64 req, u64 oty, u64 oid) {
    if (!g) return 0;
    u64 a[22] = {r->src,       owner,     cls,
                 sealed,       g->op_mask, g->sink_mask,
                 g->flags,     g->max_cls, new_cls,
                 0,            old_sinks, new_sinks,
                 old_fgn,      new_fgn,   S->sp[3].min_cls,
                 r->prov.dom_hwm, r->prov.dom_fhwm, r->prov.dom_sinks_ceil,
                 req,          g->type_mask, oty,
                 oid};
    return afs_mutate_ok((const u8 *)a, sizeof a) == 1;
}

/* Scope test of a mutation target (type, class ceiling, owner scope of classes >= 2): outside it the object is
 * reported missing, never disclosed. */
static int in_scope(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta) {
    u64 cls, sinks, fgn, pep;
    eff_policy(sid, meta, &cls, &sinks, &fgn, &pep);
    u16 ty = u_g16(meta, OM_TYPE);
    return g && (g->type_mask & ty) == ty && cls <= g->max_cls && (cls < 2 || u_g64(meta, OM_OWNER) == caller);
}

/* Counts entries of Space sid visible to the caller's grant and folds their effective policies into f. */
static u32 count_visible(u32 caller, u64 sid, u64 req, struct fold *f) {
    const struct cap_fs_grant_row *g = grant_for(caller, sid);
    u32 n = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (S->objs[i].used && S->objs[i].sid == sid && obj_visible(caller, g, sid, S->objs[i].meta, req)) {
            n++;
            if (f) fold_add(f, sid, S->objs[i].meta);
        }
    return n;
}

/* ---- Space-3 mutation transaction ---- */
static u8 *g_commit_pl;

/* Encodes the 2:COMMIT payload for Space 3 after the candidate is applied to S (op: PUT meta or DEL oid). */
static u32 enc_commit(const u8 *put_meta, u16 put_len, u64 del_oid) {
    struct afs_space *sp = &S->sp[3];
    u8 *o = g_commit_pl;
    size_t p = 0;
    u_p64(o, 0, sp->gen);
    u_memcpy(o + 8, sp->prev_root, 32);
    u_memcpy(o + 40, sp->root, 32);
    u_p64(o, 72, sp->next_oid);
    u_p64(o, 80, sp->obj_epoch);
    o[88] = sp->min_cls;
    o[89] = 0;
    u_p64(o, 90, sp->soq);
    u_p32(o, 98, 1u);
    p = 102;
    if (put_meta) {
        o[p++] = 1;
        u_memcpy(o + p, put_meta, put_len);
        p += put_len;
        o[p++] = 0; /* blob-backed (has_inline = 0) */
    } else {
        o[p++] = 2;
        u_p64(o, p, del_oid);
        p += 8;
    }
    u_p32(o, p, 0u);
    u_p32(o, p + 4, 0u);
    return (u32)(p + 8);
}

/* Advances Space-3 gen/root after the candidate entries are in S. */
static void sp3_advance_root(void) {
    struct afs_space *sp = &S->sp[3];
    u8 ents[32];
    entries_root(3, 0, 0, 0, ents);
    u_memcpy(sp->prev_root, sp->root, 32);
    sp->gen++;
    space_root_cid(3, sp->gen, sp->prev_root, ents, sp->root);
}

/* Restores the RAM image and reports a clean refusal (nothing issued; the reservation, if any, already ended). */
static void refuse_clean(const struct req *r, u16 err) {
    u_memcpy(S, B, sizeof *S);
    reply_err(r, err, OUTCOME_CLEAN_NONE);
}

/* Publication plan the kernel binds at SPACE_MUT_PLAN: the live ticket, the request digest, the base store generation
 * and Space-3 root (both must equal the kernel's committed values), the Space-3 root END installs, the published
 * object policy (`pmeta`, NULL for delete and snapshot operations) and the exact immutable success reply END binds to
 * the ticket. */
static i64 reserve_plan(const struct req *r, const u8 *pmeta, u16 rlen, const u8 *rep) {
    struct afs_mut_plan *p = (struct afs_mut_plan *)(uintptr_t)(U_HEAP + 3072);
    u_memset(p, 0, sizeof *p);
    if (rlen > sizeof p->rep) return AOS_EINVAL;
    p->rtok = r->rtok;
    p->base_store_gen = g_sb_seq;
    p->grant_ver = (u32)r->prov.grant_ver;
    p->opcode = r->op;
    if (pmeta) {
        p->new_cls = pmeta[OM_CLS];
        p->new_fgn = pmeta[OM_FOREIGN];
        p->new_sinks = pmeta[OM_SINKS];
    }
    p->rep_len = rlen;
    if (rlen) u_memcpy(p->rep, rep, rlen);
    fs_sha256(r->pl, r->plen, p->req_digest);
    u_memcpy(p->base_root, B->sp[3].root, 32);
    u_memcpy(p->new_root, S->sp[3].root, 32);
    return sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_PLAN, 3ull, U_HEAP + 3072);
}

/* Runs a prepared Space-3 publication: quota, the kernel publication plan bound to the live ticket (which revalidates
 * the grant, request digest, base generation, policy transition, writer provenance and deadline), issue, kernel END
 * binding the staged success reply, then that reply. Every PLAN / END result is checked; a failed END never yields
 * success. */
static void run_publication(const struct req *r, struct pubop *op, const u8 *blob_cid, u32 blob_len, const u8 *pmeta,
                            u16 rlen, const u8 *rep) {
    u64 boff = 0;
    if (!sp3_quota_ok()) return refuse_clean(r, CAP_ERR_QUOTA);
    i64 b = reserve_plan(r, pmeta, rlen, rep);
    if (b < 0)
        return refuse_clean(r, (b == AOS_ESTALE || b == AOS_EREVOKED) ? CAP_ERR_STALE
                               : b == AOS_EPERM                        ? CAP_ERR_RIGHTS
                                                                       : CAP_ERR_STATE);
    if (g_v21_mode) {
        const u8 *new_cids[2] = {0, 0};
        const u8 *new_data[2] = {0, 0};
        u32 new_lens[2] = {0, 0};
        u32 n_new = 0;
        if (blob_cid && blob_len > 0 && !blob_find(blob_cid)) {
            new_cids[0] = blob_cid;
            new_data[0] = op->blob;
            new_lens[0] = blob_len;
            n_new = 1u;
        }
        u16 e = v21_publish_state(n_new, new_cids, new_data, new_lens);
        if (e == CAP_ERR_QUOTA || e == CAP_ERR_STATE) {
            if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, 3ull, 0ull) < 0) {
                store_halt();
                u_memcpy(S, B, sizeof *S);
                reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE);
                (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
                return;
            }
            return refuse_clean(r, e);
        }
        if (e != CAP_ERR_OK) {
            store_halt();
            reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE);
            (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
            return;
        }
        if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, 3ull, g_sb_seq) < 0) {
            store_halt();
            reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE);
            (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
            return;
        }
        (void)rebuild_sp3_index();
        return reply_ok(r, OUTCOME_COMMITTED, rlen, rep, 0, 0);
    }
    u16 e = publish_op(op, &boff);
    if (e == CAP_ERR_QUOTA || e == CAP_ERR_STATE) {
        if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, 3ull, 0ull) < 0) {
            store_halt();
            u_memcpy(S, B, sizeof *S);
            return reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE);
        }
        return refuse_clean(r, e);
    }
    if (e != CAP_ERR_OK) return reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE);
    if (blob_cid && blob_len > 0 && !blob_index(blob_cid, boff, blob_len)) {
        store_halt(); /* durable but not indexable: uncertain authority */
        return reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE);
    }
    if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, 3ull, g_sb_seq) < 0) {
        store_halt(); /* durably committed, but no success without a verified kernel END (lost acknowledgment) */
        return reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE);
    }
    (void)rebuild_sp3_index();
    reply_ok(r, OUTCOME_COMMITTED, rlen, rep, 0, 0);
}

/* Common Space-3 mutation admission: halted store, compaction precheck, then the RAM backup for rollback. */
static int begin_mutation(const struct req *r, u32 add_blobs) {
    if (g_store_halted) {
        reply_err(r, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE);
        return 0;
    }
    if (!g_v21_mode) {
        u16 c = maybe_compact(add_blobs);
        if (c != CAP_ERR_OK) {
            reply_err(r, c, c == CAP_ERR_DEV_FAULT ? OUTCOME_ISSUED_INDETERMINATE : OUTCOME_CLEAN_NONE);
            return 0;
        }
    }
    u_memcpy(B, S, sizeof *S);
    return 1;
}

#include "user_cap_files_rpc.inc"

/* Allocates the working slabs in checked chunks of at most 32 pages; a short allocation is a failure and every page
 * mapped so far (including a partial chunk) is unmapped before declining readiness. */
static int alloc_heap(void) {
    u64 pages = (sizeof(struct afs_heap) + 8192ull + 4095ull) / 4096ull;
    if (pages + 16ull > 128ull) return 0;
    for (u64 done = 0; done < pages;) {
        u64 n = pages - done > 32ull ? 32ull : pages - done;
        i64 got = sys2(SYS_MEM_ALLOC_PAGES, AFS_HEAP_BASE + done * 4096ull, n);
        if (got != (i64)n) {
            u64 mapped = done + (got > 0 ? (u64)got : 0ull);
            for (u64 k = 0; k < mapped;) {
                u64 m = mapped - k > 32ull ? 32ull : mapped - k;
                (void)sys2(SYS_MEM_UNMAP, AFS_HEAP_BASE + k * 4096ull, m);
                k += m;
            }
            return 0;
        }
        done += n;
    }
    struct afs_heap *h = (struct afs_heap *)(uintptr_t)AFS_HEAP_BASE;
    S = &h->cur;
    B = &h->bak;
    G_CKPT = h->ckpt;
    G_FRAME = h->frame;
    G_PAD = h->pad;
    g_commit_pl = (u8 *)(uintptr_t)(AFS_HEAP_BASE + ((sizeof(struct afs_heap) + 4095ull) & ~4095ull));
    return 1;
}

/* Mount-time repair under a kernel reservation: a staged recovery when the store is fenced, else one atomic
 * maintenance BEGIN over all three Spaces whose END installs the unchanged store generation. A failed repair latches
 * the fence before anything else and leaves every Space closed. */
static int mount_repair(int recovering, int repair_blk, int same_gen, const u8 sb[100]) {
    if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_BEGIN, CAP32_SPACES_ALL, 0) != 0) return 0;
    int ok = same_gen ? repair_same_gen(repair_blk, sb) : repair_mirror(repair_blk, sb);
    if (!ok) {
        store_halt();
        return 0;
    }
    if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, CAP32_SPACES_ALL, g_sb_seq) != 0) {
        store_halt();
        return 0;
    }
    return 1;
}

i64 user_main(u64 a0, u64 a1, u64 a2) {
    (void)a0;
    (void)a1;
    (void)a2;
    g_v21_mode = (sys1(SYS_CAP_INSPECT, CAP_KEYSTORE) >= 0) ? 1 : 0;
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    if (sys1(SYS_DOM_IDENT, U_HEAP) != 0) return 2;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == DOM_BLK_DRV) g_blk_gen = id->deps[i].dep_dom_gen;
    if (g_blk_gen == 0) return 2;
    if (!alloc_heap()) return 6;

    if (g_v21_mode) {
        if (sys2(SYS_MEM_ALLOC_PAGES, KS_BUF_VA, 1) != 1) return 1;
        v21_wait_attach_keystore();
        if (!blk_flush_recovery()) return 8;
        i64 rr = sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_RECOVER, CAP32_SPACES_ALL, 0);
        if (rr < 0 && rr != AOS_EINVAL) return 5;
        int mr = v21_mount_region3(rr == 0);
        if (mr != 1) return (mr < 0) ? (i64)(-mr) : (i64)CAP_ERR_CORRUPT;
    } else {
        if (!blk_flush_recovery()) return 8; /* settle the device frontier before inspecting media */

        u8 sb[100];
        int repair_blk = -1, same_gen = 0;
        if (!mount_region3(sb, &repair_blk, &same_gen)) return g_v1_saw_aosk ? (i64)CAP_ERR_CORRUPT : 3;
        i64 rr = sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_RECOVER, CAP32_SPACES_ALL, 0);
        if (rr < 0 && rr != AOS_EINVAL) return 5;
        if (repair_blk >= 0 && !mount_repair(rr == 0, repair_blk, same_gen, sb)) return 7;
    }

    struct svc_ready_obs *obs = (struct svc_ready_obs *)(uintptr_t)(U_HEAP + 512);
    u_memset(obs, 0, sizeof *obs);
    obs->dep_count = id->dep_count;
    for (u32 i = 0; i < id->dep_count && i < 4; ++i) obs->deps[i] = id->deps[i];
    /* The mounted Space-3 root follows the observation block: the kernel retains it as the committed root every
     * client publication plan must be built on. */
    u_memcpy((u8 *)(uintptr_t)(U_HEAP + 512 + sizeof *obs), S->sp[3].root, 32);
    if (sys2(SYS_SVC_READY, U_HEAP + 512, g_sb_seq) <= 0)
        return 4; /* stays fenced: nothing reopened */

    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg;
        if (g_pend_n > 0) {
            struct pend_msg *p = &g_pend[g_pend_head];
            msg = p->msg;
            rdx = p->rdx;
            pva = p->pva;
            sgen = p->sgen;
            rtok = p->rtok;
            g_pend_head = (g_pend_head + 1) % PEND_CAP;
            g_pend_n--;
        } else {
            msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
            if (msg < 0) continue;
        }
        if (((u64)msg & IPC_MSG_IS_REPLY) != 0) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1); /* late block completion: retire once, never data */
            continue;
        }
        handle_request(msg, rdx, pva, sgen, rtok);
    }
}
