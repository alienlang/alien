/* AlienOS Capstone Ring-3 AlienFS Service (dom_id = 3), unified across V1 and V2.1 storage modes.
 * Ring-3 syscall/byte/FSM-sys helpers, files_fsm, and service wrappers live in Pure-Alien
 * x64_el0_emit.aln (x64_uapp_rt.o), x64_ufiles_emit.aln (x64_ufiles.o), and Batch-1 freestanding
 * C-ABI (capstone_fs_cabi.aln); mount/replay/quota/index/policy/visibility/reply/dispatch FSMs
 * live in MIR-verified Typed Alien-S leaves. */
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
        offsetof(struct afs_space, gen) == 40 && offsetof(struct afs_space, prev_root) == 152 &&
        sizeof(struct afs_obj) == 376 && sizeof(struct afs_snap) == 11000 &&
        sizeof(struct afs_heap) == 379472 && offsetof(struct afs_heap, bak) == 156936 &&
        offsetof(struct afs_heap, ckpt) == 313872 && offsetof(struct afs_heap, frame) == 346640 &&
        offsetof(struct afs_heap, pad) == 363056 && offsetof(struct afs_space, root) == 184 &&
        offsetof(struct pubop, blob) == 16 && sizeof(struct req) == 96 &&
        offsetof(struct req, src) == 4 && offsetof(struct req, prov) == 32 &&
        sizeof g_pend == 320 && PEND_CAP == 8u &&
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
    "Ring-3 / AlienFS ABI mismatch with x64_el0_emit.aln, x64_ufiles_emit.aln & uapp leaves");

extern i64 files_eval(const void *, i64, void *, i64),
    files_fsm(u64, const struct req *, struct pubop *, const u8 *, u32, const u8 *, u16, const u8 *,
              u32, u64 *),
    files_reply(u64, u16, u16, u64, u64, u16, const u8 *, u64, u64, u64);
extern int rebuild_sp3_index(void), sp3_quota_check(i64), verify_policy_view(void),
    obj_check(u32, const struct cap_fs_grant_row *, u64, const u8 *, u64, u64),
    mutate_ok(const struct req *, const struct cap_fs_grant_row *, u64, u64, u64, u64, u64, u64,
              u64, u64, u64, u64, u64);
extern void eff_policy(u64, const u8 *, u64 *, u64 *, u64 *, u64 *),
    fold_add(struct fold *, u64, const u8 *), sp3_advance_root(void);
extern u32 count_visible(u32, u64, u64, struct fold *), enc_commit(const u8 *, u16, u64);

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

/* clang-format off */
#include "user_cap_files_v21.inc"
#include "user_cap_files_rpc.inc"
/* clang-format on */

const void *const g_ufiles_env[73] = {&S,
                                      &B,
                                      &G_CKPT,
                                      &G_FRAME,
                                      &G_PAD,
                                      &g_commit_pl,
                                      &g_v1_saw_aosk,
                                      &g_v21_mode,
                                      &g_store_halted,
                                      &g_blk_gen,
                                      g_sp3_keys,
                                      &g_sp3_nkeys,
                                      g_blk_buf,
                                      g_pend,
                                      &g_pend_head,
                                      &g_pend_n,
                                      &g_sb_seq,
                                      &g_durable_seq,
                                      &g_ckpt_seq,
                                      &g_log_start,
                                      &g_ring_cap,
                                      &g_ring_head,
                                      &g_ring_tail,
                                      &g_sb_flags,
                                      &g_erase_blk,
                                      &g_key_epoch,
                                      &g_max_rec_payload,
                                      &g_prog_unit,
                                      &g_cache_blk,
                                      g_sb_next,
                                      g_store_uuid,
                                      (const void *)enc_checkpoint,
                                      (const void *)space_snap_bytes,
                                      (const void *)space_ordinary_bytes,
                                      (const void *)fs_sha256,
                                      (const void *)cap_fs_aosp1_view_ok,
                                      (const void *)cap_fs_aosbs1_view_ok,
                                      (const void *)cap_fs_grant,
                                      (const void *)entries_root,
                                      (const void *)space_root_cid,
                                      (const void *)blob_find,
                                      (const void *)blob_index,
                                      (const void *)maybe_compact,
                                      (const void *)v21_publish_state,
                                      (const void *)publish_op,
                                      (const void *)v21_wait_attach_keystore,
                                      (const void *)blk_flush_recovery,
                                      (const void *)v21_mount_region3,
                                      (const void *)blk_read_4k,
                                      (const void *)log_read_bytes,
                                      (const void *)scan_superblocks,
                                      (const void *)aosb1_leaf_cid,
                                      (const void *)apply_checkpoint,
                                      (const void *)apply_space_create,
                                      (const void *)apply_commit,
                                      (const void *)apply_snap_op,
                                      (const void *)scan_block,
                                      (const void *)blk_twophase_write_verify,
                                      (const void *)write_mirror,
                                      (const void *)store_halt,
                                      (const void *)handle_request,
                                      CAP_DIGEST_AOSP1,
                                      CAP_DIGEST_AOSBS1,
                                      CAP_FS_SPACES,
                                      CAP_FS_SEALED,
                                      CAP_AOSP1_BYTES,
                                      CAP_AOSBS1_BYTES,
                                      (const void *)(uintptr_t)CAP_FS_GRANTS_LEN,
                                      (const void *)(uintptr_t)CAP_FS_SPACES_LEN,
                                      (const void *)(uintptr_t)sizeof CAP_FS_SPACES,
                                      (const void *)(uintptr_t)sizeof CAP_FS_SEALED,
                                      (const void *)(uintptr_t)sizeof CAP_AOSP1_BYTES,
                                      (const void *)(uintptr_t)sizeof CAP_AOSBS1_BYTES};
