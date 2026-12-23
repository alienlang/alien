/* AlienOS Capstone ring-3 AlienFS service: canonical placement, D1 block writer, dual-mirror AOSB
 * publication and compaction. Included only by user_cap_files.c. Driven by Typed Alien-S FSM
 * ufs_pub_step in capstone_ufiles_rpc_s.aln over one compact C effect loop. */

extern i64 ufs_pub_step(u8 *, i64, i64, u8 *, i64, u8 *, i64);

struct pubop {
  u8 kind; /* 0 = none, 1 = BLOB + COMMIT, 2 = COMMIT, 3 = SNAP_OP */
  u8 rtype;
  u64 sid;
  const u8 *blob;
  u32 blob_len;
  const u8 *blob_cid;
  const u8 *meta_pl;
  u32 meta_len;
};

struct pub_ctx {
  u64 m[42];
  u8 blk[4096];
  u8 sizes[256];
  u8 sb_raw[100];
  u8 uuid[16];
  u32 pad0;
  const u8 *cids[AFS_MAX_BLOBS];
  u32 lens[AFS_MAX_BLOBS];
  u64 locs[AFS_MAX_BLOBS];
};

_Static_assert(sizeof(struct pub_ctx) == 15048 && offsetof(struct pub_ctx, blk) == 336 &&
                   offsetof(struct pub_ctx, sizes) == 4432 &&
                   offsetof(struct pub_ctx, sb_raw) == 4688 &&
                   offsetof(struct pub_ctx, uuid) == 4788 &&
                   offsetof(struct pub_ctx, cids) == 4808 &&
                   offsetof(struct pub_ctx, lens) == 8904 &&
                   offsetof(struct pub_ctx, locs) == 10952,
               "pub_ctx layout mismatch with capstone_ufiles_rpc_s.aln");

static struct pub_ctx g_pub;
#define g_cmp_cids g_pub.cids
#define g_cmp_lens g_pub.lens

/* Latches the kernel-owned store fence and redundant guest guard; exits if fence is refused. */
void store_halt(void) {
  g_store_halted = 1;
  if (sys3(SYS_CAP32_OP, CAP32_OP_STORE_FENCE, 0, 0) != 0)
    (void)sys1(SYS_EXIT, 9);
}

static i64 pub_run(u64 mode, const struct pubop *op, u64 a0, u64 a1) {
  u64 *m = g_pub.m;
  u_memset(m, 0, sizeof g_pub.m);
  m[1] = mode;
  m[2] = g_sb_seq;
  m[3] = g_durable_seq;
  m[4] = g_ckpt_seq;
  m[5] = g_log_start;
  m[6] = g_ring_cap;
  m[7] = g_ring_head;
  m[8] = g_ring_tail;
  m[9] = g_sb_flags;
  m[10] = g_erase_blk;
  m[11] = g_key_epoch;
  m[12] = g_max_rec_payload;
  m[13] = g_prog_unit;
  m[14] = g_sb_next[0];
  m[15] = g_sb_next[1];
  m[16] = op ? (u64)op->kind | ((u64)op->rtype << 8) : a0;
  m[17] = op ? op->sid : a1;
  if (op) {
    m[18] = op->blob_len;
    m[19] = op->meta_len;
  }
  u_memcpy(g_pub.uuid, g_store_uuid, 16);
  for (;;) {
    i64 act = ufs_pub_step((u8 *)S, (i64)sizeof(struct afs_heap), (i64)(uintptr_t)S, (u8 *)&g_pub,
                           (i64)sizeof g_pub, g_blk_buf, 4096);
    if (act == 0) {
      if (m[39] & 1u) {
        g_sb_seq = m[2];
        g_durable_seq = m[3];
        g_ckpt_seq = m[4];
        g_ring_head = m[7];
        g_ring_tail = m[8];
        g_sb_next[0] = (u32)m[14];
        g_sb_next[1] = (u32)m[15];
      }
      if (m[39] & 2u)
        store_halt();
      return (i64)m[37];
    }
    if (act == 1)
      m[40] = (u64)(i64)blk_read_4k((u32)m[37], g_blk_buf);
    else if (act == 2)
      m[40] = (u64)(i64)blk_twophase_write_verify((u32)m[37], m[38] ? g_blk_buf : g_pub.blk);
    else if (act == 3)
      m[40] = (u64)afs_wrap_need((i64)m[37], (i64)m[38], (i64)m[39]);
    else if (act == 4)
      m[40] = (u64)afs_pad_split((i64)m[37], (i64)m[38], g_pub.sizes, sizeof g_pub.sizes);
    else if (act == 5)
      m[40] = (u64)afs_pad_plan((i64)m[37], (i64)m[38], 4096, (i64)m[39], g_pub.sizes,
                                sizeof g_pub.sizes);
    else if (act == 6)
      m[40] = (u64)afs_frame_seal(m[37] ? G_PAD : G_FRAME, (i64)m[38], (u8)(m[39] & 0xffu),
                                  (u8)((m[39] >> 8) & 0xffu), m[37] ? 0 : (i64)m[21],
                                  (i64)(m[39] >> 16));
    else if (act == 7)
      m[40] = (u64)(i64)blob_read(g_pub.cids[m[37]], m[38], G_FRAME + 65, 4096);
    else if (act == 8)
      m[40] = (u64)enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    else if (act == 9)
      m[40] = (u64)sys3(SYS_CAP32_OP, m[37], CAP32_SPACES_ALL, m[38]);
    else if (act == 10 && op) {
      if (m[37] == 0) {
        if (!op->blob_cid || (op->blob_len && !op->blob)) {
          m[40] = 0;
          continue;
        }
        u_memcpy(G_FRAME + 28, op->blob_cid, 32);
        if (op->blob_len)
          u_memcpy(G_FRAME + 65, op->blob, op->blob_len);
      } else {
        u_memcpy(G_FRAME + 28, op->meta_pl, op->meta_len);
      }
      m[40] = 1;
    }
  }
}

int write_mirror(u32 m, const u8 raw[100], u32 next, u32 *out_next) {
  u_memcpy(g_pub.sb_raw, raw, 100);
  int ok = (int)pub_run(1, 0, m, next);
  if (ok)
    *out_next = (u32)g_pub.m[38];
  return ok;
}

u16 publish_op(const struct pubop *op, u64 *blob_off) {
  u16 r = (u16)pub_run(2, op, 0, 0);
  if (op->kind == 1 && blob_off)
    *blob_off = g_pub.m[25];
  return r;
}

static int cmp_collect(u32 *n) {
  i64 got = pub_run(4, 0, 0, 0);
  if (got < 0)
    return 0;
  *n = (u32)got;
  return 1;
}

u16 maybe_compact(u32 add_blobs) { return (u16)pub_run(3, 0, add_blobs, 0); }
