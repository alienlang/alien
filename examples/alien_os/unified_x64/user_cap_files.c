/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes.
 * Ring-3 syscall/byte/FSM-sys helpers live in Pure-Alien x64_el0_emit.aln (x64_uapp_rt.o) and
 * Batch-1 freestanding C-ABI (capstone_fs_cabi.aln); mount/replay/quota/index/policy/visibility/
 * reply/dispatch FSMs live in MIR-verified Typed Alien-S leaves. */
#include <stddef.h>
#include <stdint.h>

#include "capstone_ipc.h"
#include "unified_abi.h"
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wunused-const-variable"
#include "capstone_policy_tables.h"
#pragma GCC diagnostic pop
#include "capstone_fs_leaves.h"
#include "capstone_fs_policy.h"

typedef int64_t i64;
typedef uint64_t u64;
typedef uint32_t u32;
typedef uint16_t u16;
typedef uint8_t u8;

extern i64 sys6(i64, u64, u64, u64, u64, u64), cap_sys_send(u64, u64, u64, u64, u64 *),
    cap_sys_keystore(u64, u64, u64, u64, u64 *), cap_sys_recv(int, u64 *, u64 *, u64 *, u64 *),
    uapp3_op(u8 *, i64, u8 *, i64, u8 *, i64), uapp3_files_step(u8 *, i64, u8 *, i64, u8 *, i64),
    fs_unpack_sb(const void *, const void *, const void *, void *),
    fs_files_init_heap(void *, void *),
    fs_files_prep_pol(void *, u64, const void *, const void *, void *, u64, const void *, i64,
                      const void *, i64);
extern void u_memset(void *, u8, size_t), u_memcpy(void *, const void *, size_t),
    u_p16(u8 *, size_t, u16), u_p32(u8 *, size_t, u32), u_p64(u8 *, size_t, u64),
    uapp_files_sys(i64, u64 *, const u8 *);
extern int u_memeq(const void *, const void *, size_t);
extern u16 u_g16(const u8 *, size_t);
extern u32 u_g32(const u8 *, size_t);
extern u64 u_g64(const u8 *, size_t);

#define sys0(n) sys6((n), 0, 0, 0, 0, 0)
#define sys1(n, a) sys6((n), (a), 0, 0, 0, 0)
#define sys2(n, a, b) sys6((n), (a), (b), 0, 0, 0)
#define sys3(n, a, b, c) sys6((n), (a), (b), (c), 0, 0)

static int g_v1_saw_aosk, g_v21_mode;
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap);

/* clang-format off */
#include "user_cap_files_store.inc"
#include "user_cap_files_mount.inc"
#include "user_cap_files_pub.inc"
/* clang-format on */

enum {
  OPM_READ = 1u,
  OPM_WRITE = 2u,
  OPM_CREATE = 4u,
  OPM_DELETE = 8u,
  OPM_SNAPSHOT = 16u,
  OPM_QUERY = 32u
};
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

_Static_assert(
    OM_OID == 0u && OM_CID == 8u && OM_TYPE == 40u && OM_CLS == 42u && OM_SEALED == 43u &&
        OM_SINKS == 44u && OM_FOREIGN == 45u && OM_PEP == 46u && OM_OWNER == 54u &&
        OM_SIZE == 62u && OM_LLEN == 94u && OM_LABEL == 96u && AFS_CKPT_MAX == 32768u &&
        CAP_KEYSTORE == 14u && CAP32_SPACES_ALL == 270u && CAP32_OP_SPACE_MUT_BEGIN == 4u &&
        CAP32_OP_SPACE_MUT_END == 5u && CAP32_OP_SPACE_MUT_RECOVER == 6u &&
        CAP32_OP_SPACE_MUT_PLAN == 11u && AFS_HEAP_BASE == 0x40110000ull &&
        sizeof(struct fold) == 24 && sizeof(struct pend_msg) == 40 &&
        sizeof(struct sb_scan) == 144 && offsetof(struct sb_scan, max_seq) == 32 &&
        offsetof(struct sb_scan, raw) == 40 && sizeof(struct afs_core) == 156936 &&
        offsetof(struct afs_core, objs) == 864 && offsetof(struct afs_core, snaps) == 76064 &&
        offsetof(struct afs_core, floors) == 120064 && sizeof(struct afs_floor) == 24 &&
        sizeof(struct afs_space) == 216 && offsetof(struct afs_space, min_cls) == 2 &&
        sizeof(struct afs_obj) == 376 && sizeof(struct afs_snap) == 11000 &&
        sizeof(struct afs_heap) == 379472 && offsetof(struct afs_heap, bak) == 156936 &&
        offsetof(struct afs_heap, ckpt) == 313872 && offsetof(struct afs_heap, frame) == 346640 &&
        offsetof(struct afs_heap, pad) == 363056 && offsetof(struct afs_space, root) == 184 &&
        sizeof(struct req) == 96 && offsetof(struct req, src) == 4 &&
        offsetof(struct req, prov) == 32 && sizeof g_pend == 320 && PEND_CAP == 8u &&
        (sizeof(struct afs_heap) + 8192ull + 4095ull) / 4096ull == 95ull &&
        sizeof(struct cap_ipc_env) == 72 && sizeof(struct dom_ident_out) == 136 &&
        offsetof(struct dom_ident_out, dep_count) == 32 &&
        offsetof(struct dom_ident_out, deps) == 40 && sizeof(struct svc_ready_obs) == 104 &&
        offsetof(struct svc_ready_obs, deps) == 8 && U_LO == 0x40000000ull &&
        U_CTRL == 0x40080000ull && U_HEAP == 0x40100000ull && U_HEAP_END == 0x40180000ull &&
        U_MOVE == 0x40180000ull && U_MOVE_END == 0x40190000ull && U_DMA == 0x40190000ull &&
        U_DMA_END == 0x401a0000ull && U_SHARED == 0x401a0000ull && AOS_EPERM == -1 &&
        AOS_EAGAIN == -11 && AOS_ERR_MOVED == -116 && SYS_MEM_ALLOC_PAGES == 0 &&
        SYS_MEM_UNMAP == 1 && SYS_DMA_ALLOC_PINNED == 2 && SYS_CAP_INSPECT == 5 &&
        SYS_IRQ_REGISTER == 11 && SYS_IRQ_ACK == 12 && SYS_CLOCK_NS == 13 && SYS_YIELD == 14 &&
        SYS_CONSOLE_WRITE == 15 && SYS_IRQ_WAIT == 17 && SYS_BLK_IO == 19 && SYS_CAP32_OP == 20 &&
        SYS_GPU_COMMIT == 21 && SYS_INP_RECV == 22 && SYS_DOM_IDENT == 23 &&
        SYS_DOMAIN_SPAWN_CERT == 25 && SYS_SVC_READY == 26 && DOM_KERNEL == 1u && DOM_FILES == 3u &&
        DOM_ALIEN_PIC == 6u && DOM_PROBE == 9u && DOM_ALIEN_AI == 13u && DOM_DISPLAY == 14u &&
        DOM_BLK_DRV == 40u && DOM_NIC_DRV == 46u,
    "Ring-3 / AlienFS ABI mismatch with x64_el0_emit.aln & capstone_uapp{,2,3}_leaves.aln");

static i64 files_eval(const void *aux, i64 alen, void *io, i64 iolen) {
  return uapp3_op((u8 *)S, sizeof *S, (u8 *)aux, alen, (u8 *)io, iolen);
}
static int rebuild_sp3_index(void) {
  g_sp3_keys[3] = 7ull;
  g_sp3_nkeys = files_eval(S, 0, g_sp3_keys, sizeof g_sp3_keys);
  return g_sp3_nkeys >= 0;
}
static void eff_policy(u64 sid, const u8 *meta, u64 *cls, u64 *sinks, u64 *fgn, u64 *pep) {
  u64 io[6] = {sid, 0, 0, 2};
  (void)files_eval(meta, 88, io, 48);
  *cls = io[0];
  *sinks = io[1];
  *fgn = io[2];
  *pep = io[3];
}
static int sp3_quota_check(i64 s1) {
  size_t ck = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
  u64 args[8] = {ck ? (u64)ck : ~0ull,
                 space_snap_bytes(3),
                 space_ordinary_bytes(3),
                 s1 >= 0 ? space_ordinary_bytes(1) : 0,
                 s1 >= 0 ? space_ordinary_bytes(2) : 0,
                 (u64)s1,
                 0,
                 0};
  u64 io[4] = {0, 0, 0, 5};
  return files_eval(args, 48, io, sizeof io) == 1;
}
static int verify_policy_view(void) {
  u8 dh[132], sio[32 + sizeof CAP_FS_SPACES + sizeof CAP_FS_SEALED];
  fs_files_prep_pol(dh, CAP_FS_GRANTS_LEN, CAP_DIGEST_AOSP1, CAP_DIGEST_AOSBS1, sio,
                    CAP_FS_SPACES_LEN, CAP_FS_SPACES, (i64)sizeof CAP_FS_SPACES, CAP_FS_SEALED,
                    (i64)sizeof CAP_FS_SEALED);
  fs_sha256(CAP_AOSP1_BYTES, sizeof CAP_AOSP1_BYTES, dh + 68);
  fs_sha256(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, dh + 100);
  if (uapp3_op((u8 *)(uintptr_t)(U_HEAP + 1536), sizeof(struct afs_policy_info), dh, sizeof dh, 0,
               0) != 1 ||
      !cap_fs_aosp1_view_ok() || !cap_fs_aosbs1_view_ok())
    return 0;
  i64 s1 = files_eval(CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, sio, sizeof sio);
  return s1 >= 0 && sp3_quota_check(s1);
}

/* clang-format off */
#include "user_cap_files_v21.inc"
/* clang-format on */

static i64 files_fsm(u64 mode, const struct req *r, struct pubop *op, const u8 *bcid, u32 blen,
                     const u8 *pmeta, u16 rlen, const u8 *rep, u32 add_blobs, u64 *rio);
static i64 files_reply(u64 rt, u16 op, u16 err, u64 out, u64 oid, u16 pln, const u8 *pl, u64 dg,
                       u64 dc, u64 rty) {
  u64 rio[14] = {3, op, err, out, oid, pln, dg, dc, rt, rty};
  return files_fsm(3, 0, 0, 0, 0, 0, pln, pl, 0, rio);
}
static i64 send_env_reply(u64 rt, u16 op, u16 err, u64 out, u64 oid, u16 pln, const u8 *pl, u64 dg,
                          u64 dc) {
  return files_reply(rt, op, err, out, oid, pln, pl, dg, dc, 0);
}
#define reply_err(r, err, out)                                                                     \
  ((void)files_reply((r)->rtok, (r)->op, (err), (out), (r)->op_id, 0, 0, 0, 0, 0))
#define reply_ok(r, out, pln, pl, dg, dc)                                                          \
  ((void)files_reply((r)->rtok, (r)->op, CAP_ERR_OK, (out), (r)->op_id, (pln), (pl), (dg), (dc), 1))
#define grant_for(dom, sid) cap_fs_grant((dom), (sid))
#define grant_has(g, ops) ((g) && (((g)->op_mask & (ops)) == (ops)))
#define fold_desc(f, op) afs_desc((op), (u32)(f)->cls, (u32)(f)->fgn, (u32)(f)->sinks)
#define refuse_clean(r, err) ((void)files_fsm(2, (r), 0, 0, 0, 0, 0, 0, (err), 0))
#define obj_visible(c, g, s, m, q) obj_check((c), (g), (s), (m), (q), 0)
#define in_scope(c, g, s, m) obj_check((c), (g), (s), (m), 0, 1)
#define begin_mutation(r, ab) ((int)files_fsm(0, (r), 0, 0, 0, 0, 0, 0, (ab), 0))
#define run_publication(r, op, bc, bl, pm, rl, rep)                                                \
  ((void)files_fsm(1, (r), (op), (bc), (bl), (pm), (rl), (rep), 0, 0))
#define fold_init(f, g) (*(f) = (struct fold){0, 0, (g) ? (g)->sink_mask : 0})
static int obj_check(u32 caller, const struct cap_fs_grant_row *g, u64 sid, const u8 *meta, u64 req,
                     u64 mode) {
  if (!g)
    return 0;
  u64 io[6] = {sid, caller, req, mode};
  u_memcpy(io + 4, g, sizeof *g);
  return files_eval(meta, 88, io, 48) == 1;
}
static void fold_add(struct fold *f, u64 sid, const u8 *meta) {
  u64 io[6] = {f->cls, f->fgn, f->sinks, 3, sid, 0};
  (void)files_eval(meta, 88, io, 48);
  u_memcpy(f, io, sizeof *f);
}
static int mutate_ok(const struct req *r, const struct cap_fs_grant_row *g, u64 owner, u64 cls,
                     u64 sealed, u64 ncls, u64 osinks, u64 nsinks, u64 ofgn, u64 nfgn, u64 req,
                     u64 oty, u64 oid) {
  if (!g)
    return 0;
  u64 a[22] = {owner, cls,  sealed, ncls, osinks, nsinks,
               ofgn,  nfgn, req,    oty,  oid,    S->sp[3].min_cls};
  (void)uapp3_op((u8 *)r, sizeof *r, (u8 *)g, sizeof *g, (u8 *)a, sizeof a);
  return afs_mutate_ok((const u8 *)a, sizeof a) == 1;
}
static u32 count_visible(u32 caller, u64 sid, u64 req, struct fold *f) {
  const struct cap_fs_grant_row *g = grant_for(caller, sid);
  if (!g)
    return 0;
  u64 io[8] = {
      caller,           sid, req, 4ull | ((u64)(f != 0) << 32), f ? f->cls : 0, f ? f->fgn : 0,
      f ? f->sinks : 0, 0};
  u32 n = (u32)files_eval(g, sizeof *g, io, 56);
  if (f)
    u_memcpy(f, io + 4, sizeof *f);
  return n;
}
static u32 enc_commit(const u8 *pm, u16 pl, u64 del) {
  u_p64(g_commit_pl, 0, del);
  u_p64(g_commit_pl, 24, 9ull);
  return (u32)files_eval(pm ? pm : g_commit_pl, pm ? (i64)pl : 0, g_commit_pl, 4096);
}
static void sp3_advance_root(void) {
  struct afs_space *sp = &S->sp[3];
  u8 ents[32];
  entries_root(3, 0, 0, 0, ents);
  u_memcpy(sp->prev_root, sp->root, 32);
  space_root_cid(3, ++sp->gen, sp->prev_root, ents, sp->root);
}

#include "user_cap_files_rpc.inc"

static i64 files_fsm(u64 mode, const struct req *r, struct pubop *op, const u8 *bcid, u32 blen,
                     const u8 *pmeta, u16 rlen, const u8 *rep, u32 add_blobs, u64 *rio) {
  static u8 boot_st[640];
  static u64 *const sb64[7] = {&g_sb_seq,   &g_durable_seq, &g_ckpt_seq, &g_log_start,
                               &g_ring_cap, &g_ring_head,   &g_ring_tail};
  static u32 *const sb32[5] = {&g_sb_flags, &g_erase_blk, &g_key_epoch, &g_max_rec_payload,
                               &g_prog_unit};
  u8 pub_st[208] = {0}, *st = mode == 4 ? boot_st : pub_st,
     *plan = (u8 *)(uintptr_t)(U_HEAP + 3072);
  u64 lio[14] = {
      mode,
      mode == 2 ? add_blobs : (u64)g_v21_mode,
      (u64)g_store_halted,
      add_blobs,
      (bcid && blen > 0) ? 1ull : 0ull,
      pmeta ? (u64)((uintptr_t)pmeta - AFS_HEAP_BASE) : 0ull,
      r ? r->rtok : 0ull,
      r ? r->op_id : 0ull,
      r ? ((u64)(u32)r->prov.grant_ver | ((u64)r->op << 32) | ((u64)rlen << 48)) : 0ull,
  };
  u64 *io = rio ? rio : lio;
  u8 *const mtbl[4] = {plan, (u8 *)(uintptr_t)AFS_HEAP_BASE, (u8 *)(uintptr_t)U_HEAP, g_blk_buf};
  const i64 ltbl[4] = {(i64)sizeof(struct afs_mut_plan), (i64)sizeof(struct afs_heap), 16384, 4096};
  for (i64 act;;) {
    u64 sel = io[12] < 4ull ? io[12] : 0ull;
    io[13] = g_sb_seq;
    if ((act = uapp3_files_step(st, mode == 4 ? (i64)sizeof boot_st : (i64)sizeof pub_st, (u8 *)io,
                                sizeof lio, mtbl[sel], ltbl[sel])) == 0)
      return (i64)io[0];
    if (act == 9)
      continue;
    if (act == 1 || act == 2 || act == 6)
      uapp_files_sys(act, io, rep);
    else if (act == 5) {
      if (io[0] == 0)
        io[6] = (u64)sp3_quota_check(-1);
      else if (io[0] == 1) {
        fs_sha256(r->pl, r->plen, plan + 32);
        if (rep && rlen <= 48u)
          u_memcpy(plan + 128, rep, rlen);
      } else if (io[0] == 2) {
        u64 boff = 0;
        const u8 *nc[2] = {bcid, 0}, *nd[2] = {op->blob, 0};
        u32 nl[2] = {blen, 0};
        io[6] = g_v21_mode ? v21_publish_state((bcid && blen > 0 && !blob_find(bcid)) ? 1u : 0u, nc,
                                               nd, nl)
                           : publish_op(op, &boff);
        io[7] = boff;
        io[8] = g_sb_seq;
      } else
        io[6] = io[0] == 4   ? (u64)blob_index(bcid, io[1], blen)
                : io[0] == 5 ? (u64)rebuild_sp3_index()
                             : maybe_compact((u32)io[1]);
    } else if (act == 4) {
      if (io[0] == 0) {
        void *hp[6];
        fs_files_init_heap((void *)(uintptr_t)AFS_HEAP_BASE, hp);
        g_v21_mode = (int)io[1];
        g_blk_gen = io[2];
        S = hp[0];
        B = hp[1];
        G_CKPT = hp[2];
        G_FRAME = hp[3];
        G_PAD = hp[4];
        g_commit_pl = hp[5];
      } else if (io[0] == 1)
        v21_wait_attach_keystore();
      else if (io[0] == 2 || io[0] == 3 || io[0] == 6 || io[0] == 7)
        io[6] = (u64)(io[0] == 2   ? blk_flush_recovery()
                      : io[0] == 3 ? v21_mount_region3((int)io[1])
                      : io[0] == 6 ? blk_read_4k((u32)io[1], g_blk_buf)
                                   : log_read_bytes(io[1], G_FRAME, (u32)io[2]));
      else if (io[0] == 4) {
        int rb = -1, sg = 0;
        io[6] = (u64)scan_superblocks(st + 224, &rb, &sg);
        io[7] = (u64)(i64)rb;
        io[8] = (u64)sg;
        io[9] = (u64)g_v1_saw_aosk;
      } else if (io[0] == 5) {
        fs_unpack_sb(st, sb64, sb32, g_store_uuid);
        g_cache_blk = 0xffffffffu;
      } else if (io[0] == 8) {
        const u8 *pl = G_FRAME + 28;
        u64 sid = u_g64(G_FRAME, 16);
        if (io[1] == 0)
          io[6] = (u64)(afs_frame_check(G_FRAME, (i64)io[2], g_max_rec_payload) == (i64)io[2]);
        else if (io[1] == 1) {
          i64 bl = afs_blob_check(pl, (i64)io[3]);
          u8 got[32];
          if (bl >= 0) {
            aosb1_leaf_cid(pl + 37, (size_t)bl, got);
            io[6] = (u64)(u_memeq(got, pl, 32) && blob_index(pl, io[2] + 65u, (u32)bl));
          } else
            io[6] = 0;
        } else
          io[6] = (u64)(io[1] == 41  ? apply_checkpoint(G_CKPT, (size_t)io[5])
                        : io[1] == 5 ? apply_space_create(sid, pl, (u32)io[3])
                        : io[1] == 2 ? apply_commit(sid, pl, (u32)io[3], io[2])
                                     : apply_snap_op(sid, pl, (u32)io[3]));
      } else if (io[0] == 9)
        io[6] = (u64)(verify_policy_view() && rebuild_sp3_index());
      else if (io[0] == 10) {
        int blk = (int)io[1];
        u32 nx = 1;
        if (io[2] == 1)
          scan_block(g_blk_buf, (struct sb_scan *)(st + 352));
        else if ((io[6] =
                      (u64)(io[2] == 0 ? blk_twophase_write_verify((u32)blk, g_blk_buf) == BLK_OK
                                       : write_mirror((u32)blk, st + 224, g_sb_next[blk], &nx))))
          g_sb_next[blk] = nx;
      } else if (io[0] == 11)
        store_halt();
      else if (io[0] == 13) {
        u64 ph[2] = {(u64)g_pend_head, (u64)g_pend_n};
        io[11] = (u64)uapp3_op((u8 *)g_pend, sizeof g_pend, (u8 *)io, sizeof lio, (u8 *)ph, 16);
        g_pend_head = (int)ph[0];
        g_pend_n = (int)ph[1];
      } else
        handle_request((i64)io[6], io[7], io[8], io[9], io[10]);
    }
  }
}
i64 user_main(u64 a0, u64 a1, u64 a2) {
  (void)a0;
  (void)a1;
  (void)a2;
  return files_fsm(4, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}
