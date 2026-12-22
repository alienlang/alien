/* AlienOS Capstone ring-3 AlienFS service: canonical dual-mirror AOSB scan and bounded AOSLOG1
 * replay. Included only by user_cap_files.c. Superblock geometry/classification/scanning, record
 * application, snapshot consistency, and Checkpoint decoding/validation run in MIR-verified Typed
 * Alien-S leaves of capstone_ufiles_mount_s.aln (ufs_mt_*). */

extern int64_t ufs_mt_scan_block(const uint8_t *blk, int64_t blk_len, uint8_t *r, int64_t r_len);
extern int64_t ufs_mt_scan_sb_decide(const uint8_t *b0, int64_t b0_len, const uint8_t *b1,
                                     int64_t b1_len, uint8_t *sb, int64_t sb_len, uint8_t *out_meta,
                                     int64_t out_meta_len);
extern int64_t ufs_mt_apply_space_create(uint8_t *core, int64_t core_len, int64_t sid,
                                         const uint8_t *pl, int64_t pl_len);
extern int64_t ufs_mt_put_probe(const uint8_t *pl, int64_t pl_len, int64_t sid, int64_t pos,
                                uint8_t *out, int64_t out_len);
extern int64_t ufs_mt_put_apply(uint8_t *core, int64_t core_len, int64_t sid, const uint8_t *pl,
                                int64_t pl_len, int64_t pos, int64_t ml, int64_t next_q,
                                int64_t rec_off, int64_t prev_noid, int64_t hi, const uint8_t *cid,
                                int64_t cid_len);
extern int64_t ufs_mt_commit_hdr_ok(const uint8_t *core, int64_t core_len, int64_t sid,
                                    const uint8_t *pl, int64_t pl_len);
extern int64_t ufs_mt_commit_del(uint8_t *core, int64_t core_len, int64_t sid, const uint8_t *pl,
                                 int64_t pl_len, int64_t pos, int64_t noid);
extern int64_t ufs_mt_commit_finish(uint8_t *core, int64_t core_len, int64_t sid, const uint8_t *pl,
                                    int64_t pl_len, int64_t pos, const uint8_t *root,
                                    int64_t root_len);
extern int64_t ufs_mt_apply_snap_op(uint8_t *core, int64_t core_len, int64_t sid, const uint8_t *pl,
                                    int64_t pl_len);
extern int64_t ufs_mt_ckpt_space_valid(const uint8_t *core, int64_t core_len, int64_t sid,
                                       const uint8_t *empty_cid, int64_t empty_cid_len,
                                       const uint8_t *gen0_root, int64_t gen0_root_len,
                                       const uint8_t *er, int64_t er_len);
extern int64_t ufs_mt_ckpt_space_decode(uint8_t *core, int64_t core_len, int64_t sid,
                                        const uint8_t *b, int64_t b_len, int64_t off, int64_t end,
                                        uint8_t *out_q, int64_t out_q_len);
extern int64_t ufs_mt_ckpt_hdr_check(const uint8_t *b, int64_t b_len);
extern int64_t ufs_mt_ckpt_space_span(const uint8_t *b, int64_t b_len, int64_t p, uint8_t *out,
                                      int64_t out_len);

#define SB_BLANK 0
#define SB_INVALID 1
#define SB_VALID 2
#define SB_TORN 3

struct sb_scan {
  int has_inv;
  int conflict;
  int torn_after;
  int any_torn;
  i64 v_idx;
  i64 hi_nb;
  u64 max_seq;
  u8 raw[100];
};

void scan_block(const u8 *blk, struct sb_scan *r) {
  (void)ufs_mt_scan_block(blk, 4096, (u8 *)r, (i64)sizeof *r);
}

/* os-fs-scan-superblocks row table: returns 2 (clean), 3 (repair) or 0 (refuse). */
int scan_superblocks(u8 sb[100], int *repair_blk, int *same_gen) {
  static struct sb_scan b0, b1;
  i64 meta[2];
  *repair_blk = -1;
  *same_gen = 0;
  if (!blk_read_4k(0, g_blk_buf))
    return 0;
  if (u_memeq(g_blk_buf, "AOSKBLK1", 8)) {
    g_v1_saw_aosk = 1;
    return 0;
  }
  scan_block(g_blk_buf, &b0);
  if (!blk_read_4k(1, g_blk_buf))
    return 0;
  if (u_memeq(g_blk_buf, "AOSKBLK1", 8)) {
    g_v1_saw_aosk = 1;
    return 0;
  }
  scan_block(g_blk_buf, &b1);
  g_sb_next[0] = (u32)(b0.hi_nb + 1);
  g_sb_next[1] = (u32)(b1.hi_nb + 1);
  i64 res = ufs_mt_scan_sb_decide((const u8 *)&b0, (i64)sizeof b0, (const u8 *)&b1, (i64)sizeof b1,
                                  sb, 100, (u8 *)meta, (i64)sizeof meta);
  *repair_blk = (int)meta[0];
  *same_gen = (int)meta[1];
  return (int)res;
}

/* ---- Record application ---- */
int apply_space_create(u64 sid, const u8 *pl, u32 plen) {
  if (!ufs_mt_apply_space_create((u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen))
    return 0;
  u8 ec[32], z[32];
  empty_trie_cid(ec);
  u_memset(z, 0, 32);
  space_root_cid(sid, 0, z, ec, S->sp[sid].root);
  return 1;
}

/* Applies one PUT (inline or BLOB-backed) of a 2:COMMIT to the live Space; *p advances past op. */
static int apply_put(u64 sid, const u8 *pl, u32 plen, size_t *p, u64 rec_off, u64 prev_noid) {
  i64 pr[4];
  i64 ioff = ufs_mt_put_probe(pl, (i64)plen, (i64)sid, (i64)*p, (u8 *)pr, (i64)sizeof pr);
  if (ioff < 0)
    return 0;
  u8 cid[32];
  if (pr[3] == 1)
    aosb1_leaf_cid(pl + ioff, (size_t)pr[0], cid);
  else if (u_g64(pl, *p + OM_SIZE) == 0)
    aosb1_leaf_cid(pl, 0, cid);
  else
    u_memset(cid, 0, 32);
  i64 nq = ufs_mt_put_apply((u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen, (i64)*p, pr[1], pr[2],
                            (i64)rec_off, (i64)prev_noid, pr[3], cid, 32);
  if (nq < 0)
    return 0;
  *p = (size_t)nq;
  return 1;
}

int apply_commit(u64 sid, const u8 *pl, u32 plen, u64 rec_off) {
  i64 ops = ufs_mt_commit_hdr_ok((const u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen);
  if (ops < 0)
    return 0;
  u64 sgen = u_g64(pl, 0), noid = u_g64(pl, 72), prev_noid = S->sp[sid].next_oid;
  size_t p = 102;
  for (i64 i = 0; i < ops; ++i) {
    if (p >= plen)
      return 0;
    u8 tag = pl[p++];
    if (tag == 1u) {
      if (p + 8 > plen || u_g64(pl, p) >= noid)
        return 0;
      if (!apply_put(sid, pl, plen, &p, rec_off, prev_noid))
        return 0;
    } else if (tag == 2u) {
      i64 np =
          ufs_mt_commit_del((u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen, (i64)p, (i64)noid);
      if (np < 0)
        return 0;
      p = (size_t)np;
    } else {
      return 0;
    }
  }
  u8 ents[32], root[32];
  entries_root(sid, 0, 0, 0, ents);
  space_root_cid(sid, sgen, pl + 8, ents, root);
  return (int)ufs_mt_commit_finish((u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen, (i64)p, root,
                                   32);
}

int apply_snap_op(u64 sid, const u8 *pl, u32 plen) {
  return (int)ufs_mt_apply_snap_op((u8 *)S, (i64)sizeof *S, (i64)sid, pl, (i64)plen);
}

/* Canonical entries root of a snapshot's retained entry set (strictly ascending ObjectMeta). */
static void snap_entries_root(const struct afs_snap *sn, u8 out[32]) {
  for (u32 k = 0; k < sn->n; ++k) {
    g_rx_oid[k] = u_g64(sn->metas[k], OM_OID);
    meta_hash(sn->metas[k], sn->mlen[k], g_rx_hash[k]);
  }
  radix16(0, sn->n, 0, out);
}

/* Decodes and validates one canonical Checkpoint Space body into S. */
static int ckpt_space_body(u64 sid, const u8 *b, size_t off, size_t end) {
  u64 qbuf[2];
  if (!ufs_mt_ckpt_space_decode((u8 *)S, (i64)sizeof *S, (i64)sid, b, (i64)end, (i64)off, (i64)end,
                                (u8 *)qbuf, (i64)sizeof qbuf))
    return 0;
  const struct afs_space *sp = &S->sp[sid];
  u8 ents[32], root[32], empty_cid[32], gen0[32];
  static u8 er[AFS_MAX_SNAPS][32];
  entries_root(sid, 0, 0, 0, ents);
  space_root_cid(sid, sp->gen, sp->prev_root, ents, root);
  if (!u_memeq(root, sp->root, 32))
    return 0;
  aosb1_leaf_cid(b, 0, empty_cid);
  u_memset(gen0, 0, 32);
  if (sid == 3) {
    u8 ec[32], z[32];
    empty_trie_cid(ec);
    u_memset(z, 0, 32);
    space_root_cid(sid, 0, z, ec, gen0);
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
      if (S->snaps[s].used)
        snap_entries_root(&S->snaps[s], er[s]);
  }
  return (int)ufs_mt_ckpt_space_valid((const u8 *)S, (i64)sizeof *S, (i64)sid, empty_cid, 32, gen0,
                                      32, (const u8 *)er, (i64)sizeof er);
}

int apply_checkpoint(const u8 *b, size_t n) {
  if (!ufs_mt_ckpt_hdr_check(b, (i64)n))
    return 0;
  u_memset(S->sp, 0, sizeof S->sp);
  u_memset(S->objs, 0, sizeof S->objs);
  u_memset(S->snaps, 0, sizeof S->snaps);
  u_memset(S->floors, 0, sizeof S->floors);
  size_t p = 16;
  for (u64 sid = 1; sid <= 3; ++sid) {
    u64 span[2];
    if (!ufs_mt_ckpt_space_span(b, (i64)n, (i64)p, (u8 *)span, (i64)sizeof span))
      return 0;
    if (!ckpt_space_body(sid, b, (size_t)span[0], (size_t)span[1]))
      return 0;
    p = (size_t)span[1];
  }
  return p == n;
}
