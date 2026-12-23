/* AlienOS Capstone ring-3 AlienFS service: canonical dual-mirror AOSB scan and bounded AOSLOG1
 * replay. Included only by user_cap_files.c. Driven by MIR-verified Typed Alien-S FSM ufs_mt_step
 * in capstone_ufiles_mount_s.aln over one compact C effect loop. */

extern i64 ufs_mt_step(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64, u8 *, i64);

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

struct mt_ctx {
  u64 m[20];
  struct sb_scan b0;
  struct sb_scan b1;
  u8 b32[4][32];
  u8 er[AFS_MAX_SNAPS][32];
  u64 tmp[8];
};

_Static_assert(sizeof(struct mt_ctx) == 768 && offsetof(struct mt_ctx, b0) == 160 &&
                   offsetof(struct mt_ctx, b1) == 304 && offsetof(struct mt_ctx, b32) == 448 &&
                   offsetof(struct mt_ctx, er) == 576 && offsetof(struct mt_ctx, tmp) == 704,
               "mt_ctx layout mismatch with capstone_ufiles_mount_s.aln");

static int mt_run(u64 mode, u64 sid, u64 rec_off, const u8 *in, i64 ilen, u8 *out, i64 olen,
                  int *repair_blk, int *same_gen) {
  struct mt_ctx mc;
  u64 *m = mc.m;
  u_memset(&mc, 0, sizeof mc);
  m[1] = mode;
  m[2] = sid;
  m[3] = rec_off;
  for (;;) {
    i64 act =
        ufs_mt_step((u8 *)S, sizeof *S, (u8 *)&mc, sizeof mc, g_blk_buf, 4096, in, ilen, out, olen);
    if (act == 0) {
      if (m[18] & 1u)
        g_v1_saw_aosk = 1;
      if (m[18] & 2u) {
        g_sb_next[0] = (u32)m[12];
        g_sb_next[1] = (u32)m[13];
      }
      if (repair_blk)
        *repair_blk = (int)(i64)mc.tmp[0];
      if (same_gen)
        *same_gen = (int)(i64)mc.tmp[1];
      return (int)(i64)m[16];
    }
    if (act == 1) {
      m[19] = (u64)(i64)blk_read_4k((u32)m[16], g_blk_buf);
    } else if (act == 2) {
      aosb1_leaf_cid(in + m[16], (size_t)m[17], mc.b32[0]);
    } else if (act == 3) {
      if (m[16] == 0u)
        entries_root(m[17], 0, 0, 0, mc.b32[0]);
      else
        st_snap_entries_root((u32)m[17], mc.er[m[17]]);
    } else if (act == 4) {
      if (m[16] == 0u) {
        u8 ec[32], z[32];
        empty_trie_cid(ec);
        u_memset(z, 0, 32);
        space_root_cid(m[17], 0, z, ec, m[18] ? mc.b32[1] : S->sp[m[17]].root);
      } else {
        space_root_cid(m[17], m[18], m[19] ? S->sp[m[17]].prev_root : (in + 8), mc.b32[0],
                       mc.b32[1]);
      }
    }
  }
}

void scan_block(const u8 *blk, struct sb_scan *r) {
  (void)mt_run(1, 0, 0, blk, 4096, (u8 *)r, (i64)sizeof *r, 0, 0);
}

int scan_superblocks(u8 sb[100], int *repair_blk, int *same_gen) {
  return mt_run(2, 0, 0, 0, 0, sb, 100, repair_blk, same_gen);
}

int apply_space_create(u64 sid, const u8 *pl, u32 plen) {
  return mt_run(3, sid, 0, pl, (i64)plen, 0, 0, 0, 0);
}

int apply_commit(u64 sid, const u8 *pl, u32 plen, u64 rec_off) {
  return mt_run(4, sid, rec_off, pl, (i64)plen, 0, 0, 0, 0);
}

int apply_snap_op(u64 sid, const u8 *pl, u32 plen) {
  return mt_run(5, sid, 0, pl, (i64)plen, 0, 0, 0, 0);
}

int apply_checkpoint(const u8 *b, size_t n) { return mt_run(6, 0, 0, b, (i64)n, 0, 0, 0, 0); }
