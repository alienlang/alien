/* AlienOS Capstone ring-3 AlienFS service: V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW backend.
 * Included only by user_cap_files.c. Driven by MIR-verified Typed Alien-S FSMs ufs_v21_pub_step
 * and ufs_v21_ops_step in capstone_ufiles_v21_s.aln over compact C effect loops. */

#define KS_BUF_VA (U_HEAP + 16384ull)
#define V21_MAX_LIVE_BLKS 24u
#define V21_MAX_CKPT_PARTS 9u

extern i64 ufs_v21_pub_step(u8 *, i64, u8 *, i64, i64, const u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ufs_v21_ops_step(u8 *, i64, u8 *, i64, u8 *, i64, const u8 *, i64, u8 *, i64, u8 *, i64);

struct v21_blk_ref {
  u8 used, lba;
  u16 res;
  u32 bseq, wctr;
  u64 bgen;
  u8 tag[16];
};

struct v21_state {
  struct v21_blk_ref blobs[V21_MAX_LIVE_BLKS];
  struct v21_blk_ref ckpts[V21_MAX_CKPT_PARTS];
  u64 ks_cap, cur_gen;
  u32 next_bseq, ckpt_n;
};

struct v21_pub {
  struct v21_blk_ref blobs[V21_MAX_LIVE_BLKS];
  struct v21_blk_ref ckpts[V21_MAX_CKPT_PARTS];
  u64 m[16];
  u64 used_bseq[4];
  u64 used_lba[4];
  u8 new_cids[2][32];
  u32 new_lens[2];
  u8 blob_src[V21_MAX_LIVE_BLKS];
  u8 sb_root[32];
};

struct v21_ops_ctx {
  u64 m[24];
  struct v21_blk_ref dir[V21_MAX_LIVE_BLKS];
  u8 sb_sp[192];
  u8 b32[96];
  u8 ckpt_seen[16];
  u64 ckpt_st[4];
  u64 sb_hdr[5];
};

_Static_assert(
    sizeof(struct v21_blk_ref) == 40 && offsetof(struct v21_blk_ref, bseq) == 4 &&
        offsetof(struct v21_blk_ref, wctr) == 8 && offsetof(struct v21_blk_ref, bgen) == 16 &&
        offsetof(struct v21_blk_ref, tag) == 24 && sizeof(struct v21_state) == 1344 &&
        offsetof(struct v21_state, ckpts) == 960 && offsetof(struct v21_state, ks_cap) == 1320 &&
        offsetof(struct v21_state, cur_gen) == 1328 &&
        offsetof(struct v21_state, next_bseq) == 1336 &&
        offsetof(struct v21_state, ckpt_n) == 1340 && sizeof(struct v21_pub) == 1640 &&
        offsetof(struct v21_pub, ckpts) == 960 && offsetof(struct v21_pub, m) == 1320 &&
        offsetof(struct v21_pub, used_bseq) == 1448 && offsetof(struct v21_pub, used_lba) == 1480 &&
        offsetof(struct v21_pub, new_cids) == 1512 && offsetof(struct v21_pub, new_lens) == 1576 &&
        offsetof(struct v21_pub, blob_src) == 1584 && offsetof(struct v21_pub, sb_root) == 1608 &&
        sizeof(struct v21_ops_ctx) == 1528 && offsetof(struct v21_ops_ctx, dir) == 192 &&
        offsetof(struct v21_ops_ctx, sb_sp) == 1152 && offsetof(struct v21_ops_ctx, b32) == 1344 &&
        offsetof(struct v21_ops_ctx, ckpt_seen) == 1440 &&
        offsetof(struct v21_ops_ctx, ckpt_st) == 1456 &&
        offsetof(struct v21_ops_ctx, sb_hdr) == 1488 && KS_OP_AOSK_RECONCILE == 5u &&
        KS_OP_AOSK_RESERVE == 6u && KS_OP_AOSK_SEAL_BLOCK == 7u && KS_OP_AOSK_UNSEAL_BLOCK == 8u &&
        KS_OP_AOSK_STAGE_ROOT == 9u && KS_OP_AOSK_COMMIT == 10u && KS_OP_AOSK_GENESIS == 12u &&
        OP_FS_ATTACH_KEYSTORE == 0x0107u && BOOT_OK == 0u && BOOT_COMMITTED_REPAIR == 3u,
    "v21_state / v21_pub / v21_ops_ctx / KS_OP layout mismatch with capstone_ufiles_v21_s.aln");

static struct v21_state g_v21 = {.next_bseq = 1u};
static u8 g_v21_seed[1424];

static i64 v21_ks_call(u64 op, u64 va, u64 len, u64 *outc) {
  i64 rc = AOS_EAGAIN;
  for (u32 tries = 0; tries < 256u; ++tries) {
    rc = cap_sys_keystore(g_v21.ks_cap, op, va, len, outc);
    if (rc != AOS_EAGAIN)
      return rc;
    (void)sys0(SYS_YIELD);
  }
  return rc;
}

/* 4-step non-circular CoW commit of candidate state S + any newly introduced blobs through
 * KeystoreCap, driven by Typed Alien-S FSM ufs_v21_pub_step. */
u16 v21_publish_state(u32 n_new, const u8 *const new_cids[2], const u8 *const new_data[2],
                      const u32 new_lens[2]) {
  u32 n_reach = 0;
  size_t ckpt_len = 0;
  if (!cmp_collect(&n_reach) || !(ckpt_len = enc_checkpoint(G_CKPT, AFS_CKPT_MAX)))
    return CAP_ERR_QUOTA;
  struct v21_pub p;
  u_memset(&p, 0, sizeof p);
  p.m[1] = n_reach;
  p.m[2] = ckpt_len;
  p.m[3] = n_new;
  p.m[4] = g_sb_seq;
  p.m[5] = g_durable_seq;
  for (u32 k = 0; k < n_new && k < 2u; ++k) {
    if (new_cids[k]) {
      u_memcpy(p.new_cids[k], new_cids[k], 32);
      p.new_lens[k] = new_lens[k];
    }
  }
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  for (;;) {
    i64 act = ufs_v21_pub_step((u8 *)&g_v21, sizeof g_v21, (u8 *)S, (i64)sizeof(struct afs_heap),
                               (i64)(uintptr_t)S, (const u8 *)&g_pub, (i64)sizeof g_pub, kb, 4096,
                               (u8 *)&p, sizeof p);
    if (act == 0) {
      g_sb_seq = p.m[4];
      g_durable_seq = p.m[5];
      g_ckpt_seq = p.m[6];
      return CAP_ERR_OK;
    }
    if (act == 1)
      return (u16)p.m[13];
    if (act == 6) {
      u64 outc = 0;
      if (p.m[13])
        (void)v21_ks_call(KS_OP_AOSK_ABORT, KS_BUF_VA, 16, &outc);
      store_halt();
      return CAP_ERR_DEV_FAULT;
    }
    if (act == 2) {
      u64 outc = 0;
      p.m[15] = v21_ks_call(p.m[13], KS_BUF_VA, p.m[14], &outc) == 0 && outc == BOOT_OK;
    } else if (act == 3) {
      u64 k = p.m[13];
      u32 blen = new_lens[k];
      if (blen)
        u_memcpy(kb + p.m[14], new_data[k], blen);
      p.m[15] = blen > 3963u ? fs_crc32c(new_data[k], blen) : 0u;
    } else if (act == 4) {
      u32 off = (u32)(p.m[13] & 0xffffu), fl = (u32)(p.m[13] >> 16);
      u8 rt = (u8)(p.m[14] & 0xffu), fb = (u8)((p.m[14] >> 8) & 0xffu);
      p.m[15] = (u64)afs_frame_seal(kb + off, (i64)fl, rt, fb, rt ? (i64)p.m[5] : 0, 0);
    } else if (act == 5) {
      fs_sha256(kb, 4096, p.sb_root);
      p.m[15] = blk_write_4k((u32)p.m[13], kb) == BLK_OK && blk_flush();
    } else if (act == 7) {
      p.m[15] = (u64)afs_pad_split((i64)p.m[13], 4032, g_pub.sizes, 64);
    } else if (act == 8) {
      p.m[15] = blk_write_4k((u32)p.m[13], kb) == BLK_OK;
    }
  }
}

static int v21_ops_run(u64 mode, const u8 *cid, u64 a0, u64 a1, u8 *aux, i64 aux_len) {
  struct v21_ops_ctx o;
  u_memset(&o, 0, sizeof o);
  o.m[1] = mode;
  o.m[2] = g_sb_seq;
  o.m[3] = g_durable_seq;
  o.m[4] = g_ckpt_seq;
  o.m[5] = a0;
  o.m[6] = a1;
  if (cid)
    u_memcpy(o.b32, cid, 32);
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 *m = o.m;
  for (;;) {
    i64 act = ufs_v21_ops_step((u8 *)&g_v21, sizeof g_v21, (u8 *)S, (i64)sizeof(struct afs_heap),
                               kb, 4096, g_blk_buf, 4096, (u8 *)&o, sizeof o, aux, aux_len);
    if (act == 0) {
      if (m[22] & 1u) {
        g_sb_seq = m[2];
        g_durable_seq = m[3];
        g_ckpt_seq = m[4];
      }
      if (m[22] & 2u)
        store_halt();
      return (int)(i64)m[20];
    }
    if (act == 1) {
      m[23] = (u64)(i64)blk_read_4k((u32)m[20], m[21] ? (G_FRAME + m[22]) : g_blk_buf);
    } else if (act == 2) {
      if (m[20] == KS_OP_AOSK_RECONCILE) {
        g_cache_blk = 0xffffffffu;
        g_max_rec_payload = 16384u;
        g_erase_blk = 4096u;
        g_prog_unit = 512u;
        g_key_epoch = 1u;
      }
      u64 outc = 0;
      i64 rc = v21_ks_call(m[20], KS_BUF_VA, m[21], &outc);
      m[23] = rc == 0 ? outc : (u64)-1ll;
    } else if (act == 3) {
      m[23] = (u64)afs_frame_check(kb + 32 + m[20], (i64)m[21], (i64)g_max_rec_payload);
    } else if (act == 4) {
      m[23] = (u64)afs_blob_check(m[20] ? G_FRAME : (kb + 60), (i64)m[21]);
    } else if (act == 5) {
      m[23] = fs_crc32c(kb + 48, (size_t)m[20]);
    } else if (act == 6) {
      const u8 *src = m[20] == 0 ? aux : (m[20] == 1 ? (kb + 32 + m[21]) : (g_v21_seed + m[21]));
      aosb1_leaf_cid(src, (size_t)m[22], o.b32 + 32);
    } else if (act == 7) {
      fs_sha256(m[20] ? (G_FRAME + m[21]) : (const u8 *)"AOSK-GEN1-EMPTY-V1", m[20] ? 4096u : 18u,
                o.b32 + 32);
    } else if (act == 8) {
      if (m[20] == 2u) {
        u_memcpy(g_blk_buf, CAP_FS_SPACES, sizeof CAP_FS_SPACES);
        m[23] = CAP_FS_SPACES_LEN;
      } else if (m[20] == 0u) {
        u8 ec[32], z[32];
        empty_trie_cid(ec);
        u_memset(z, 0, 32);
        space_root_cid(m[21], 0ull, z, ec, S->sp[m[21]].root);
      } else {
        struct afs_space *sp = &S->sp[m[21]];
        u8 ents[32];
        entries_root(m[21], 0, 0, 0, ents);
        u_memcpy(sp->prev_root, sp->root, 32);
        sp->gen++;
        space_root_cid(m[21], sp->gen, sp->prev_root, ents, sp->root);
      }
    } else if (act == 9) {
      m[23] = (u64)(i64)apply_checkpoint(G_CKPT, (size_t)m[20]);
    } else if (act == 10) {
      const u8 *nc[2] = {o.b32, o.b32 + 64};
      const u8 *nd[2] = {g_v21_seed + m[10], g_v21_seed + m[11]};
      u32 nl[2] = {(u32)m[12], (u32)m[13]};
      g_sb_seq = m[2];
      g_durable_seq = m[3];
      g_ckpt_seq = m[4];
      m[23] = v21_publish_state((u32)m[20], nc, nd, nl);
      m[2] = g_sb_seq;
      m[3] = g_durable_seq;
      m[4] = g_ckpt_seq;
    } else if (act == 11) {
      m[23] = (u64)(verify_policy_view() && rebuild_sp3_index());
    } else if (act == 12) {
      u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
      i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
      if (pva) {
        if (msg >= 0 && ((u64)msg & IPC_MSG_IS_REPLY) == 0)
          u_memcpy(g_blk_buf, (const void *)(uintptr_t)pva, 4096);
        (void)sys2(SYS_MEM_UNMAP, pva, 1);
      }
      m[4] = (u64)msg;
      m[5] = rdx;
      m[6] = pva != 0;
      m[7] = sgen;
      m[8] = rtok;
    } else if (act == 13) {
      (void)send_env_reply(m[8], (u16)m[20], (u16)m[21], m[22], m[9], 0, 0, 0, 0);
    } else if (act == 14) {
      m[23] = (u64)sys3(SYS_CAP32_OP, m[20], CAP32_SPACES_ALL, m[21]);
    }
  }
}

static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
  return v21_ops_run(1, cid, want_len, cap, out, (i64)cap);
}

void v21_wait_attach_keystore(void) { (void)v21_ops_run(2, 0, 0, 0, 0, 0); }

int v21_mount_region3(int recovering) {
  return v21_ops_run(3, 0, (u64)recovering, 0, g_v21_seed, sizeof g_v21_seed);
}
