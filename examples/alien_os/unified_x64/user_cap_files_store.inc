/* AlienOS Capstone ring-3 AlienFS service: state, block transport, hashing and Typed Alien-S store
 * leaf wrappers. Included only by user_cap_files.c. Table lookups, PolicyFloor maintenance, reply
 * checking, entry sorting, and Appendix A.2 checkpoint encoding run in MIR-verified Typed Alien-S
 * leaves of capstone_ufiles_store_s.aln (ufs_st_*). */

extern int64_t ufs_st_blk_reply_check(int64_t m, int64_t op, int64_t src_dom, int64_t sgen,
                                      int64_t pva, int64_t blk_gen);
extern int64_t ufs_st_obj_by_id(const uint8_t *core, int64_t core_len, int64_t sid, int64_t oid);
extern int64_t ufs_st_obj_by_label(const uint8_t *core, int64_t core_len, int64_t sid,
                                   const uint8_t *path, int64_t path_len);
extern int64_t ufs_st_obj_free_slot(const uint8_t *core, int64_t core_len);
extern int64_t ufs_st_space_obj_count(const uint8_t *core, int64_t core_len, int64_t sid);
extern int64_t ufs_st_floor_get(const uint8_t *core, int64_t core_len, int64_t sid, int64_t oid);
extern int64_t ufs_st_floor_tighten(uint8_t *core, int64_t core_len, int64_t sid,
                                    const uint8_t *meta, int64_t meta_len);
extern int64_t ufs_st_oid_in_snaps(const uint8_t *core, int64_t core_len, int64_t sid, int64_t oid);
extern int64_t ufs_st_floor_prune(uint8_t *core, int64_t core_len, int64_t sid);
extern int64_t ufs_st_snap_by_id(const uint8_t *core, int64_t core_len, int64_t snap_id);
extern int64_t ufs_st_snap_count(const uint8_t *core, int64_t core_len);
extern int64_t ufs_st_blob_find(const uint8_t *core, int64_t core_len, const uint8_t *cid,
                                int64_t cid_len);
extern int64_t ufs_st_blob_index(uint8_t *core, int64_t core_len, const uint8_t *cid,
                                 int64_t cid_len, int64_t boff, int64_t blen);
extern int64_t ufs_st_sort_rx(uint8_t *oids, int64_t oids_len, uint8_t *hashes, int64_t hashes_len,
                              int64_t n);
extern int64_t ufs_st_space_snap_bytes(const uint8_t *core, int64_t core_len, int64_t sid);
extern int64_t ufs_st_enc_space_ckpt(const uint8_t *core, int64_t core_len, int64_t sid,
                                     uint8_t *out, int64_t out_len);
extern int64_t ufs_st_enc_checkpoint(const uint8_t *core, int64_t core_len, uint8_t *out,
                                     int64_t out_len);

#define R3_BASE_LBA 1026u
#define R3_BLOCKS 1022u
#define R3_TOTAL_BYTES                                                                             \
  ((u64)R3_BLOCKS * 4096ull) /* Region 3: LBA [1026, 2048) in 4 KiB units = 4,186,112 B */
#define AFS_MAX_OBJS 200u    /* 16 + 120 + 64 live entries */
#define AFS_MAX_META 360u
#define AFS_SP3_META 168u
#define AFS_MAX_SNAPS 4u
#define AFS_SNAP_ENTS 64u
#define AFS_MAX_FLOORS 512u
#define AFS_MAX_BLOBS 512u
#define AFS_BLOB_COMPACT 480u /* > 456 reachable single-leaf CIDs, < 512 T1 blob index */
#define AFS_SP3_WRITE_MAX 4004u
#define AFS_READ_MAX 4020u
#define AFS_SP2_READ_MAX 1384u
#define AFS_CKPT_MAX 32768u
#define AFS_FRAME_MAX (32u + 16384u)
#define AFS_ID_MAX 4503599627370495ull /* 52-bit object / snapshot ID and policy epoch ceiling */
#define AFS_HEAP_BASE (U_HEAP + 16ull * 4096ull)

/* ObjectMeta field offsets (canonical Appendix A.2 layout). */
#define OM_OID 0u
#define OM_CID 8u
#define OM_TYPE 40u
#define OM_CLS 42u
#define OM_SEALED 43u
#define OM_SINKS 44u
#define OM_FOREIGN 45u
#define OM_PEP 46u
#define OM_OWNER 54u
#define OM_SIZE 62u
#define OM_CMS 70u
#define OM_UMS 78u
#define OM_REV 86u
#define OM_LLEN 94u
#define OM_LABEL 96u

struct afs_obj {
  u8 used;
  u8 sid;
  u16 meta_len;
  u32 res;
  u64 oid;
  u8 meta[AFS_MAX_META];
};

struct afs_snap {
  u8 used;
  u8 name_len;
  u16 n;
  u32 res;
  u64 snap_id;
  u64 space_gen;
  u8 root[32];
  u8 name[64];
  u16 mlen[AFS_SNAP_ENTS];
  u8 metas[AFS_SNAP_ENTS][AFS_SP3_META];
};

struct afs_floor {
  u8 used;
  u8 sid;
  u8 cls;
  u8 sinks;
  u8 foreign;
  u8 sealed;
  u16 res;
  u64 oid;
  u64 pep;
};

struct afs_blob {
  u8 used;
  u8 res[3];
  u32 len;
  u64 off;
  u8 cid[32];
};

struct afs_space {
  u8 present;
  u8 name_len;
  u8 min_cls;
  u8 sync_en;
  u8 root_meta;
  u8 root_max_cls;
  u8 remint;
  u8 res0;
  u16 root_ops;
  u16 root_types;
  u16 root_sinks;
  u16 max_snaps;
  u32 chunk;
  u32 max_objs;
  u32 max_ckpt;
  u64 owner;
  u64 gen;
  u64 soq;
  u64 next_oid;
  u64 obj_epoch;
  u64 max_bytes;
  u64 max_snap_bytes;
  u8 name[64];
  u8 prev_root[32];
  u8 root[32];
};

/* Mutable store image; a byte copy (`B`) is taken before each mutation and restored on any clean
 * refusal. */
struct afs_core {
  struct afs_space sp[4];
  struct afs_obj objs[AFS_MAX_OBJS];
  struct afs_snap snaps[AFS_MAX_SNAPS];
  struct afs_floor floors[AFS_MAX_FLOORS];
  struct afs_blob blobs[AFS_MAX_BLOBS];
  u32 blob_n;
  u32 res;
};

struct afs_heap {
  struct afs_core cur;
  struct afs_core bak;
  u8 ckpt[AFS_CKPT_MAX];
  u8 frame[AFS_FRAME_MAX];
  u8 pad[AFS_FRAME_MAX];
};

struct afs_core *S, *B;
u8 *G_CKPT, *G_FRAME, *G_PAD;
u64 g_sb_seq, g_durable_seq, g_ckpt_seq, g_log_start, g_ring_cap, g_ring_head, g_ring_tail;
u32 g_sb_flags, g_erase_blk, g_key_epoch, g_max_rec_payload, g_prog_unit;
u8 g_store_uuid[16];
u32 g_sb_next[2];
int g_store_halted = 0; /* redundant guest guard; the kernel store fence is the authority */
u64 g_blk_gen;          /* blk_drv generation pinned at start (SYS_DOM_IDENT dependency) */
u64 g_sp3_keys[64];
i64 g_sp3_nkeys;
u8 g_blk_buf[4096], g_blk_rb[4096];
u32 g_cache_blk = 0xffffffffu;
static u8 g_cache_buf[4096];
static u8 g_sha_scratch[512];

/* ---- Hashing through the verified leaves ---- */
void fs_sha256(const u8 *msg, size_t len, u8 out[32]) {
  (void)cap_sha256(msg, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

void aosb1_leaf_cid(const u8 *data, size_t len, u8 out[32]) {
  (void)cap_aosb1_leaf(data, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

static u32 fs_crc32c(const u8 *buf, size_t len) { return (u32)cap_crc32c(buf, (i64)len, (i64)len); }

static void empty_trie_cid(u8 out[32]) {
  static const u8 p[6] = {'A', 'O', 'S', 'E', '1', 3};
  fs_sha256(p, 6, out);
}

void space_root_cid(u64 sid, u64 sgen, const u8 prev[32], const u8 ents[32], u8 out[32]) {
  u8 b[118], fences[32];
  empty_trie_cid(fences);
  u_memcpy(b, "AOSR1", 5);
  b[5] = 2;
  u_p64(b, 6, sid);
  u_p64(b, 14, sgen);
  u_memcpy(b + 22, prev, 32);
  u_memcpy(b + 54, ents, 32);
  u_memcpy(b + 86, fences, 32);
  fs_sha256(b, 118, out);
}

static void meta_hash(const u8 *meta, u16 mlen, u8 out[32]) {
  static u8 buf[6 + AFS_MAX_META];
  u_memcpy(buf, "AOSM1", 5);
  buf[5] = 4;
  u_memcpy(buf + 6, meta, mlen);
  fs_sha256(buf, 6u + mlen, out);
}

/* ---- Block IPC to blk_drv (40) with a bounded demultiplexer for client requests ---- */
struct pend_msg {
  i64 msg;
  u64 rdx, pva, sgen, rtok;
};
#define PEND_CAP 8u
struct pend_msg g_pend[PEND_CAP];
u32 g_pend_head, g_pend_n;

extern i64 send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl,
                          u64 diag, u64 desc);
void store_halt(void);

#define BLK_OK 1
#define BLK_FAIL 0 /* submitted (or answered) without positive evidence: never proves non-issue */
#define BLK_REFUSED -1 /* the kernel refused the submission: nothing reached the driver */

/* Queues a client request that arrived during block I/O; on overflow replies CAP_ERR_STATE echoing
 * req.arg3. */
static void blk_pend_client(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
  if (g_pend_n < PEND_CAP) {
    struct pend_msg *p = &g_pend[(g_pend_head + g_pend_n) % PEND_CAP];
    p->msg = msg;
    p->rdx = rdx;
    p->pva = pva;
    p->sgen = sgen;
    p->rtok = rtok;
    g_pend_n++;
    return;
  }
  u64 op_id = pva ? ((const struct cap_ipc_env *)(uintptr_t)pva)->arg3 : 0;
  if (pva)
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
  (void)send_env_reply(rtok, (u16)(msg & 0xffffu), CAP_ERR_STATE, OUTCOME_CLEAN_NONE, op_id, 0, 0,
                       0, 0);
}

/* Bounded demultiplexer for one outstanding block request: queues client requests, retires
 * unmatched late completions once, recognizes the kernel synthetic timeout/death completion first
 * (never durability evidence), then validates the driver reply word (opcode, pinned sender
 * generation, committed outcome, raw flag, reserved bits) and page shape. Returns BLK_OK (and the
 * read page in *out_pva) or BLK_FAIL. */
static int blk_wait_reply(u64 tok, u16 op, u64 *out_pva) {
  if (out_pva)
    *out_pva = 0;
  for (;;) {
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (rep < 0)
      continue;
    u64 m = (u64)rep;
    u32 src_dom = (u32)(rdx >> 32);
    if ((m & IPC_MSG_IS_REPLY) == 0) {
      blk_pend_client(rep, rdx, pva, sgen, rtok);
      continue;
    }
    if (rtok != tok) {
      if (pva)
        (void)sys2(SYS_MEM_UNMAP, pva, 1);
      continue;
    }
    i64 chk =
        ufs_st_blk_reply_check((i64)m, (i64)op, (i64)src_dom, (i64)sgen, (i64)pva, (i64)g_blk_gen);
    if (chk == 1 && op == OP_BLK_READ_4K && out_pva) {
      *out_pva = pva;
      return BLK_OK;
    }
    if (pva)
      (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (chk < 0)
      store_halt();
    return chk == 1 ? BLK_OK : BLK_FAIL;
  }
}

int blk_read_4k(u32 rel_blk, u8 out[4096]) {
  if (rel_blk >= R3_BLOCKS)
    return 0;
  u64 tok = 0;
  if (cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, R3_BASE_LBA + rel_blk), 0, 0,
                   &tok) != 0)
    return 0;
  u64 pva = 0;
  if (blk_wait_reply(tok, OP_BLK_READ_4K, &pva) != BLK_OK || !pva)
    return 0;
  u_memcpy(out, (const void *)(uintptr_t)pva, 4096);
  (void)sys2(SYS_MEM_UNMAP, pva, 1);
  return 1;
}

static int blk_write_4k(u32 rel_blk, const u8 in[4096]) {
  if (rel_blk >= R3_BLOCKS)
    return BLK_FAIL;
  if (rel_blk == g_cache_blk)
    g_cache_blk = 0xffffffffu;
  u64 tx_va = U_HEAP + 8192ull;
  if (sys2(SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1)
    return BLK_REFUSED;
  u_memcpy((void *)(uintptr_t)tx_va, in, 4096);
  u64 tok = 0;
  i64 sr = cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_WRITE_4K, R3_BASE_LBA + rel_blk),
                        tx_va, 0, &tok);
  (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
  if (sr != 0)
    return BLK_REFUSED;
  return blk_wait_reply(tok, OP_BLK_WRITE_4K, 0);
}

static int blk_flush(void) {
  u64 tok = 0;
  if (cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0)
    return 0;
  return blk_wait_reply(tok, OP_BLK_FLUSH, 0) == BLK_OK;
}

/* Recovery flush before any media inspection: the kernel admits it only after the previous
 * generation's issued device work has drained (AOS_EAGAIN until then) and settles the frontier on
 * this exact verified completion. */
int blk_flush_recovery(void) {
  u64 t0 = (u64)sys0(SYS_CLOCK_NS);
  for (;;) {
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok);
    if (sr == 0)
      return blk_wait_reply(tok, OP_BLK_FLUSH, 0) == BLK_OK;
    if (sr != AOS_EAGAIN || (u64)sys0(SYS_CLOCK_NS) - t0 > 3000000000ull)
      return 0;
    (void)sys0(SYS_YIELD);
  }
}

/* Deviation D1 order: full 4 KiB 0x00 -> flush -> full 0xFF -> flush -> target image -> flush ->
 * exact readback. At most one submitted 4 KiB write sits on the device frontier before its own
 * completed flush. */
int blk_twophase_write_verify(u32 rel_blk, const u8 data[4096]) {
  u_memset(g_blk_rb, 0x00, 4096);
  int w = blk_write_4k(rel_blk, g_blk_rb);
  if (w != BLK_OK)
    return w; /* BLK_REFUSED: nothing of this block reached the driver */
  if (!blk_flush())
    return BLK_FAIL;
  u_memset(g_blk_rb, 0xff, 4096);
  if (blk_write_4k(rel_blk, g_blk_rb) != BLK_OK || !blk_flush())
    return BLK_FAIL;
  if (blk_write_4k(rel_blk, data) != BLK_OK || !blk_flush())
    return BLK_FAIL;
  if (!blk_read_4k(rel_blk, g_blk_rb))
    return BLK_FAIL;
  return u_memeq(data, g_blk_rb, 4096) ? BLK_OK : BLK_FAIL;
}

int log_read_bytes(u64 off, u8 *dst, size_t n) {
  size_t got = 0;
  if (off > R3_TOTAL_BYTES || n > R3_TOTAL_BYTES - off)
    return 0;
  while (got < n) {
    u32 blk = (u32)((off + got) / 4096ull);
    u32 boff = (u32)((off + got) & 4095ull);
    if (blk != g_cache_blk) {
      if (!blk_read_4k(blk, g_cache_buf)) {
        g_cache_blk = 0xffffffffu;
        return 0;
      }
      g_cache_blk = blk;
    }
    size_t take = 4096u - boff;
    if (take > n - got)
      take = n - got;
    u_memcpy(dst + got, g_cache_buf + boff, take);
    got += take;
  }
  return 1;
}

/* ---- Object, floor, snapshot and blob tables (delegated to ufs_st_* Typed Alien-S leaves) ---- */
static struct afs_obj *obj_by_id(u64 sid, u64 oid) {
  i64 i = ufs_st_obj_by_id((const u8 *)S, (i64)sizeof *S, (i64)sid, (i64)oid);
  return i >= 0 ? &S->objs[i] : 0;
}

static struct afs_obj *obj_by_label(u64 sid, const u8 *path, u16 plen) {
  i64 i = ufs_st_obj_by_label((const u8 *)S, (i64)sizeof *S, (i64)sid, path, (i64)plen);
  return i >= 0 ? &S->objs[i] : 0;
}

static struct afs_obj *obj_free_slot(void) {
  i64 i = ufs_st_obj_free_slot((const u8 *)S, (i64)sizeof *S);
  return i >= 0 ? &S->objs[i] : 0;
}

static u32 space_obj_count(u64 sid) {
  return (u32)ufs_st_space_obj_count((const u8 *)S, (i64)sizeof *S, (i64)sid);
}

static struct afs_floor *floor_get(u64 sid, u64 oid) {
  i64 i = ufs_st_floor_get((const u8 *)S, (i64)sizeof *S, (i64)sid, (i64)oid);
  return i >= 0 ? &S->floors[i] : 0;
}

static int floor_tighten(u64 sid, const u8 *meta) {
  return (int)ufs_st_floor_tighten((u8 *)S, (i64)sizeof *S, (i64)sid, meta, AFS_MAX_META);
}

static int oid_in_snaps(u64 sid, u64 oid) {
  return (int)ufs_st_oid_in_snaps((const u8 *)S, (i64)sizeof *S, (i64)sid, (i64)oid);
}

static void floor_prune(u64 sid) { (void)ufs_st_floor_prune((u8 *)S, (i64)sizeof *S, (i64)sid); }

static struct afs_snap *snap_by_id(u64 snap_id) {
  i64 i = ufs_st_snap_by_id((const u8 *)S, (i64)sizeof *S, (i64)snap_id);
  return i >= 0 ? &S->snaps[i] : 0;
}

static u32 snap_count(void) { return (u32)ufs_st_snap_count((const u8 *)S, (i64)sizeof *S); }

struct afs_blob *blob_find(const u8 cid[32]) {
  i64 i = ufs_st_blob_find((const u8 *)S, (i64)sizeof *S, cid, 32);
  return i >= 0 ? &S->blobs[i] : 0;
}

int blob_index(const u8 cid[32], u64 off, u32 len) {
  return (int)ufs_st_blob_index((u8 *)S, (i64)sizeof *S, cid, 32, (i64)off, (i64)len);
}

/* Reads a whole-object leaf chunk by CID from its indexed log location (or V2.1 encrypted AOSKBLK1
 * block) and re-verifies the CID before delivery. */
static int blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
  if (g_v21_mode)
    return v21_blob_read(cid, want_len, out, cap);
  u8 got[32];
  if (want_len == 0) {
    aosb1_leaf_cid(out, 0, got);
    return u_memeq(got, cid, 32);
  }
  struct afs_blob *b = blob_find(cid);
  if (!b || b->len != want_len || want_len > cap)
    return 0;
  if (!log_read_bytes(b->off, out, b->len))
    return 0;
  aosb1_leaf_cid(out, b->len, got);
  return u_memeq(got, cid, 32);
}

/* ---- Entries root: radix-16 trie over u64_be(obj_id) of sha256("AOSM1\x04" || meta) ---- */
static u64 g_rx_oid[AFS_MAX_OBJS + 1];
static u8 g_rx_hash[AFS_MAX_OBJS + 1][32];
static u8 g_rx_buf[17][8 + 16 * 32];

static void radix16(u32 lo, u32 cnt, int depth, u8 out[32]) {
  if (cnt == 0u) {
    empty_trie_cid(out);
    return;
  }
  if (cnt == 1u || depth >= 16) {
    u_memcpy(out, g_rx_hash[lo], 32);
    return;
  }
  u8 *buf = g_rx_buf[depth];
  u_memcpy(buf, "AOSN1", 5);
  buf[5] = 6u;
  u16 bmap = 0;
  u32 nchild = 0, pos = lo, end = lo + cnt;
  for (u32 nib = 0; nib < 16u; ++nib) {
    u32 start = pos;
    while (pos < end && (u32)((g_rx_oid[pos] >> ((15 - depth) * 4)) & 0xfu) == nib)
      ++pos;
    if (pos > start) {
      bmap |= (u16)(1u << nib);
      radix16(start, pos - start, depth + 1, buf + 8 + nchild * 32);
      nchild++;
    }
  }
  u_p16(buf, 6, bmap);
  fs_sha256(buf, 8 + (size_t)nchild * 32, out);
}

/* Computes the entries root of Space sid with candidate `cand` (replacing or adding cand's obj_id)
 * and without `del_oid` (0 = none). Entries are sorted ascending by obj_id before hashing. */
void entries_root(u64 sid, const u8 *cand, u16 cand_len, u64 del_oid, u8 out[32]) {
  u32 n = 0;
  u64 cand_oid = cand ? u_g64(cand, OM_OID) : 0;
  for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
    struct afs_obj *o = &S->objs[i];
    if (!o->used || o->sid != sid || o->oid == del_oid || (cand && o->oid == cand_oid))
      continue;
    g_rx_oid[n] = o->oid;
    meta_hash(o->meta, o->meta_len, g_rx_hash[n]);
    n++;
  }
  if (cand) {
    g_rx_oid[n] = cand_oid;
    meta_hash(cand, cand_len, g_rx_hash[n]);
    n++;
  }
  (void)ufs_st_sort_rx((u8 *)g_rx_oid, (i64)sizeof g_rx_oid, (u8 *)g_rx_hash, (i64)sizeof g_rx_hash,
                       (i64)n);
  radix16(0, n, 0, out);
}

/* ---- Canonical encoders (Appendix A.2, delegated to ufs_st_* Typed Alien-S leaves) ---- */
u64 space_snap_bytes(u64 sid) {
  return (u64)ufs_st_space_snap_bytes((const u8 *)S, (i64)sizeof *S, (i64)sid);
}

/* os-fs-space-ordinary-bytes for the current Space state (no security fences, no AEAD overhead). */
u64 space_ordinary_bytes(u64 sid) {
  i64 n = ufs_st_enc_space_ckpt((const u8 *)S, (i64)sizeof *S, (i64)sid, G_CKPT, AFS_CKPT_MAX);
  return n > 0 ? (u64)n : ~0ull;
}

size_t enc_checkpoint(u8 *o, size_t cap) {
  i64 n = ufs_st_enc_checkpoint((const u8 *)S, (i64)sizeof *S, o, (i64)cap);
  return n > 0 ? (size_t)n : 0;
}
