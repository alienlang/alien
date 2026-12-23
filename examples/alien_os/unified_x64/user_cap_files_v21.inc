/* AlienOS Capstone ring-3 AlienFS service: V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW backend.
 * Included only by user_cap_files.c. Reuses the unified struct afs_core state, canonical
 * Checkpoint/AOSLOG1 encoders, signed AOSP1/AOSBS1 policy checks, and all MIR-verified Typed
 * Alien-S storage leaves (afs_frame_seal, afs_frame_check, afs_blob_check, afs_pad_split,
 * afs_meta_check, cap_sha256, cap_aosb1_leaf, cap_crc32c) while sealing every Region-3 block
 * through the Ring-0 KeystoreCap 4-step CoW protocol. */

#define KS_BUF_VA (U_HEAP + 16384ull)
#define V21_MAX_LIVE_BLKS 24u
#define V21_MAX_CKPT_PARTS 9u

extern i64 ufs_v21_pub_step(u8 *, i64, u8 *, i64, i64, const u8 *, i64, const u8 *, i64, const u8 *,
                            i64, u8 *, i64, u8 *, i64);
extern i64 ufs_v21_init_genesis_spaces(u8 *, i64, const u8 *, i64, i64);
extern i64 ufs_v21_seed_op(u8 *, i64, i64, i64, u8 *, i64, i64);
extern i64 ufs_v21_check_blk_tag(const u8 *, i64, const u8 *, i64);
extern i64 ufs_v21_check_unsealed_hdr(const u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_classify_pt(const u8 *, i64, i64);
extern i64 ufs_v21_check_aoskblb2(const u8 *, i64, i64, i64, i64);
extern i64 ufs_v21_unpack_blob(const u8 *, i64, i64, i64, i64, const u8 *, i64, i64, u8 *, i64,
                               u8 *, i64);
extern i64 ufs_v21_prep_seal_hdr(u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_finish_seal_ref(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_v21_prep_blob_pt(u8 *, i64, const u8 *, i64, const u8 *, i64, i64, i64);
extern i64 ufs_v21_parse_mounted_sb(const u8 *, i64, i64, u8 *, i64, u8 *, i64, u8 *, i64, u8 *,
                                    i64);
extern i64 ufs_v21_check_attach_env(const u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_replay_aosl(const u8 *, i64, i64, i64, i64, i64, u8 *, i64, u8 *, i64, u8 *,
                               i64);
extern i64 ufs_v21_replay_index_blob(u8 *, i64, u8 *, i64, const u8 *, i64, const u8 *, i64, i64);
extern i64 ufs_v21_replay_finish(i64, const u8 *, i64, const u8 *, i64);
extern i64 ufs_v21_mount_precheck(const u8 *, i64, u8 *, i64, u8 *, i64);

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

_Static_assert(
    sizeof(struct v21_blk_ref) == 40 && offsetof(struct v21_blk_ref, bseq) == 4 &&
        offsetof(struct v21_blk_ref, wctr) == 8 && offsetof(struct v21_blk_ref, bgen) == 16 &&
        offsetof(struct v21_blk_ref, tag) == 24 && sizeof(struct v21_state) == 1344 &&
        offsetof(struct v21_state, ckpts) == 960 && offsetof(struct v21_state, cur_gen) == 1328 &&
        offsetof(struct v21_state, next_bseq) == 1336 &&
        offsetof(struct v21_state, ckpt_n) == 1340 && sizeof(struct v21_pub) == 1640 &&
        offsetof(struct v21_pub, ckpts) == 960 && offsetof(struct v21_pub, m) == 1320 &&
        offsetof(struct v21_pub, used_bseq) == 1448 && offsetof(struct v21_pub, used_lba) == 1480 &&
        offsetof(struct v21_pub, new_cids) == 1512 && offsetof(struct v21_pub, new_lens) == 1576 &&
        offsetof(struct v21_pub, blob_src) == 1584 && offsetof(struct v21_pub, sb_root) == 1608 &&
        KS_OP_AOSK_RESERVE == 6u && KS_OP_AOSK_SEAL_BLOCK == 7u && KS_OP_AOSK_STAGE_ROOT == 9u &&
        KS_OP_AOSK_COMMIT == 10u,
    "v21_state / v21_pub / KS_OP layout mismatch with capstone_ufiles_v21_s.aln");

static struct v21_state g_v21 = {.next_bseq = 1u};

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

static void v21_space_advance_root(u64 sid) {
  struct afs_space *sp = &S->sp[sid];
  u8 ents[32];
  entries_root(sid, 0, 0, 0, ents);
  u_memcpy(sp->prev_root, sp->root, 32);
  sp->gen++;
  space_root_cid(sid, sp->gen, sp->prev_root, ents, sp->root);
}

/* Pads a sealed AOSLOG1 frame at pt[0..fl) to 4032 B via afs_pad_split + afs_frame_seal(0:PAD) when
 * gap >= 32 B. */
static u32 v21_pad_sector_frame(u8 *pt, u32 fl) {
  if (fl < 32u || fl > 4032u)
    return 0u;
  u32 rem = 4032u - fl;
  if (rem < 32u)
    return fl;
  u8 sizes[16 * 4];
  i64 k = afs_pad_split((i64)rem, 4032, sizes, sizeof sizes);
  if (k < 1)
    return 0u;
  u32 pos = fl;
  for (i64 i = 0; i < k; ++i) {
    u32 sz = u_g32(sizes, (size_t)i * 4u);
    if (sz < 32u || pos + sz > 4032u)
      return 0u;
    u_memset(pt + pos + 28u, 0, sz - 32u);
    if (afs_frame_seal(pt + pos, (i64)sz, 0, 0, 0, 0) != (i64)sz)
      return 0u;
    pos += sz;
  }
  return pos == 4032u ? 4032u : 0u;
}

/* Validates a primary AOSLOG1 frame plus any trailing canonical 0:PAD frames via afs_frame_check.
 */
static u32 v21_check_sector_frames(const u8 *pt, u32 plen) {
  if (plen < 32u || plen > 4032u)
    return 0u;
  i64 fl = afs_frame_check(pt, (i64)plen, (i64)g_max_rec_payload);
  if (fl < 32 || (u32)fl > plen)
    return 0u;
  u32 pos = (u32)fl;
  while (pos < plen) {
    i64 pf = afs_frame_check(pt + pos, (i64)(plen - pos), (i64)g_max_rec_payload);
    if (pf < 32 || pos + (u32)pf > plen || pt[pos + 5u] != 0u)
      return 0u;
    pos += (u32)pf;
  }
  return (u32)fl;
}

/* Reads, verifies AOSK tag, unseals via KeystoreCap, and checks unsealed header for one ref. */
static i64 v21_read_unseal_blk(const struct v21_blk_ref *ref) {
  if (!blk_read_4k(ref->lba, g_blk_buf) || !ufs_v21_check_blk_tag(g_blk_buf, 4096, ref->tag, 16))
    return -1;
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u_memcpy(kb, g_blk_buf, 4096);
  u64 outc = 0;
  if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return -1;
  return ufs_v21_check_unsealed_hdr(kb, 32, (i64)ref->bgen, (i64)ref->bseq, (i64)ref->wctr, 0);
}

/* Unseals and authenticates one committed encrypted blob block, checking AOSK tag/membership,
 * AOSLOG1 framing, afs_blob_check and AOSB1 leaf CID before copying plaintext into out. */
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
  u8 got[32];
  if (want_len == 0) {
    aosb1_leaf_cid(out, 0, got);
    return u_memeq(got, cid, 32);
  }
  struct afs_blob *b = blob_find(cid);
  if (!b || b->len != want_len || want_len > cap)
    return 0;
  u32 idx = (u32)(b - S->blobs);
  if (idx >= V21_MAX_LIVE_BLKS || !g_v21.blobs[idx].used)
    return 0;
  i64 plen_r = v21_read_unseal_blk(&g_v21.blobs[idx]);
  if (plen_r < 0)
    return 0;
  u32 ob_plen = (u32)plen_r;
  const u8 *pt = (const u8 *)(uintptr_t)KS_BUF_VA + 32;
  i64 pkind = ufs_v21_classify_pt(pt, 4064, (i64)ob_plen);
  if (pkind == 1) {
    u32 fl = v21_check_sector_frames(pt, ob_plen);
    if (!ufs_v21_unpack_blob(pt, 4064, (i64)ob_plen, (i64)fl, (i64)want_len, cid, 32, 0, 0, 0, out,
                             cap) ||
        afs_blob_check(pt + 28, (i64)(fl - 32u)) != (i64)want_len)
      return 0;
  } else if (pkind == 2) {
    u32 raw_bl = u_g32(pt, 8);
    u32 crc = raw_bl <= ob_plen - 16u ? fs_crc32c(pt + 16, raw_bl) : 0u;
    if (!ufs_v21_unpack_blob(pt, 4064, (i64)ob_plen, 0, (i64)want_len, cid, 32, (i64)crc, G_FRAME,
                             AFS_FRAME_MAX, out, cap) ||
        afs_blob_check(G_FRAME, (i64)(37u + (u32)want_len)) != (i64)want_len)
      return 0;
  } else {
    return 0;
  }
  aosb1_leaf_cid(out, (size_t)want_len, got);
  return u_memeq(got, cid, 32);
}

/* Finishes sealing and writing one plaintext payload already staged in kb[24..24+plen). */
static int v21_seal_write_blk(u64 tx_tok, u64 next_gen, u32 plen, struct v21_blk_ref *ref) {
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 outc = 0;
  (void)ufs_v21_prep_seal_hdr(kb, 4096, (i64)tx_tok, (i64)ref->bseq, 0, (i64)plen);
  if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return 0;
  (void)ufs_v21_finish_seal_ref(kb, 64, (i64)next_gen, (u8 *)ref, sizeof *ref);
  return blk_write_4k(ref->lba, kb) == BLK_OK;
}

/* Seals and writes one new blob block (canonical 1:BLOB + 0:PAD for <= 3963 B, else AOSKBLB2 +
 * CRC32C). */
static int v21_write_blob_blk(u64 tx_tok, u64 next_gen, u64 *seq, const u8 cid[32], const u8 *data,
                              u32 blen, struct v21_blk_ref *ref) {
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u32 crc = blen > 3963u && blen <= AFS_SP3_WRITE_MAX ? fs_crc32c(data, blen) : 0u;
  i64 got = ufs_v21_prep_blob_pt(kb, 4096, cid, 32, data, (i64)blen, (i64)blen, (i64)crc);
  if (got <= 0)
    return 0;
  u32 plen = (u32)got;
  if (blen <= 3963u) {
    (*seq)++;
    if (afs_frame_seal(kb + 24, got, 1, 0, (i64)*seq, 0) != got ||
        (plen = v21_pad_sector_frame(kb + 24, (u32)got)) == 0u)
      return 0;
  }
  return v21_seal_write_blk(tx_tok, next_gen, plen, ref);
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
    i64 act =
        ufs_v21_pub_step((u8 *)&g_v21, sizeof g_v21, (u8 *)S, sizeof *S, (i64)(uintptr_t)S,
                         (const u8 *)g_cmp_cids, sizeof g_cmp_cids, (const u8 *)g_cmp_lens,
                         sizeof g_cmp_lens, G_CKPT, AFS_CKPT_MAX, kb, 4096, (u8 *)&p, sizeof p);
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
      p.m[15] = v21_write_blob_blk(p.m[7], g_v21.cur_gen + 1ull, &p.m[5], new_cids[k], new_data[k],
                                   new_lens[k], &p.blobs[p.m[12]]);
    } else if (act == 4) {
      u32 plen = 0u;
      p.m[15] =
          afs_frame_seal(kb + 24, (i64)p.m[13], 4, (u8)p.m[14], (i64)p.m[5], 0) == (i64)p.m[13] &&
          (plen = v21_pad_sector_frame(kb + 24, (u32)p.m[13])) != 0u &&
          v21_seal_write_blk(p.m[7], g_v21.cur_gen + 1ull, plen, &p.ckpts[p.m[12]]);
    } else if (act == 5) {
      fs_sha256(kb, 4096, p.sb_root);
      p.m[15] = blk_write_4k((u32)p.m[13], kb) == BLK_OK && blk_flush();
    }
  }
}

/* Initializes canonical Space 1..3 descriptors from the signed CAP_FS_SPACES table at genesis. */
static void v21_init_genesis_spaces(void) {
  u8 ec[32], z[32];
  empty_trie_cid(ec);
  u_memset(z, 0, 32);
  i64 mask = ufs_v21_init_genesis_spaces((u8 *)S->sp, sizeof S->sp, (const u8 *)CAP_FS_SPACES,
                                         sizeof CAP_FS_SPACES, CAP_FS_SPACES_LEN);
  for (u32 sid = 1u; sid <= 3u; ++sid)
    if ((mask & (1ll << sid)) != 0)
      space_root_cid(sid, 0ull, z, ec, S->sp[sid].root);
}

/* Idempotently seeds canonical Space 1 (etc/os-release, sealed) and Space 2 (sunset.ppm) in one
 * atomic CoW commit. */
static int v21_ensure_seed_objects(int recovering) {
  static u8 ppm_buf[1400];
  u8 os_buf[24], cids[2][32];
  const u8 *new_cids[2] = {0, 0}, *new_data[2] = {0, 0};
  u32 new_lens[2] = {0, 0}, n_new = 0;

  for (u32 sid = 1u; sid <= 2u; ++sid) {
    u8 *dst = sid == 1u ? os_buf : ppm_buf;
    i64 sz = ufs_v21_seed_op((u8 *)S, sizeof *S, (i64)sid, 0, dst, sid == 1u ? 24 : 1400, 0);
    if (sz <= 0)
      continue;
    aosb1_leaf_cid(dst, (size_t)sz, cids[n_new]);
    i64 slot = ufs_v21_seed_op((u8 *)S, sizeof *S, (i64)sid, 1, cids[n_new], 32, sz);
    if (slot < 0)
      return -CAP_ERR_LIMIT;
    if (!floor_tighten(sid, S->objs[slot].meta))
      return -CAP_ERR_QUOTA;
    v21_space_advance_root(sid);
    new_cids[n_new] = cids[n_new];
    new_data[n_new] = dst;
    new_lens[n_new] = (u32)sz;
    n_new++;
  }
  if (n_new == 0u)
    return 1;
  if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_BEGIN, CAP32_SPACES_ALL, 0) != 0)
    return -CAP_ERR_STATE;
  u16 rc = v21_publish_state(n_new, new_cids, new_data, new_lens);
  if (rc != CAP_ERR_OK) {
    if (!recovering)
      store_halt();
    return -(int)rc;
  }
  if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, CAP32_SPACES_ALL, g_sb_seq) != 0) {
    store_halt();
    return -CAP_ERR_DEV_FAULT;
  }
  return 1;
}

/* Receives the reusable REGION3-scoped KeystoreCap minted by init (dom = 2) before mount and
 * SYS_SVC_READY. */
void v21_wait_attach_keystore(void) {
  for (;;) {
    u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
    i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
    if (msg < 0)
      continue;
    if (((u64)msg & IPC_MSG_IS_REPLY) != 0) {
      if (pva)
        (void)sys2(SYS_MEM_UNMAP, pva, 1);
      continue;
    }
    u16 op = (u16)(msg & 0xffffu), mflags = (u16)((msg >> 16) & 0xffffu),
        plen = (u16)((msg >> 32) & 0xffffu);
    u32 src_dom = (u32)(rdx >> 32);
    if (!pva) {
      (void)send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0, 0, 0);
      continue;
    }
    const u8 *pg = (const u8 *)(uintptr_t)pva;
    u64 op_id = ((const struct cap_ipc_env *)pg)->arg3;
    int perm_ok = src_dom == DOM_INIT && op == OP_FS_ATTACH_KEYSTORE;
    u64 ks_cap = perm_ok ? (u64)ufs_v21_check_attach_env(pg, 4096, (i64)op, (i64)mflags, (i64)plen,
                                                         (i64)sgen)
                         : 0ull;
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    if (!perm_ok || ks_cap == 0ull) {
      (void)send_env_reply(rtok, op, perm_ok ? CAP_ERR_ARG : CAP_ERR_PERM, OUTCOME_CLEAN_NONE,
                           op_id, 0, 0, 0, 0);
      continue;
    }
    g_v21.ks_cap = ks_cap;
    (void)send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 0, 0, 0, 0);
    break;
  }
}

/* Replays all n_live encrypted AOSKBLK1 blocks from the authenticated AOSKSB01 manifest into
 * S->blobs and G_CKPT, verifying AOSK membership, AOSLOG1 framing, afs_blob_check, AOSB1 CIDs and
 * canonical apply_checkpoint. */
static int v21_replay_manifest_blocks(u32 n_live, const struct v21_blk_ref dir[V21_MAX_LIVE_BLKS],
                                      const u8 sb_sp[192]) {
  u64 ckpt_st[4] = {0, 0, 0, 0};
  u8 ckpt_seen[V21_MAX_CKPT_PARTS];
  u_memset(ckpt_seen, 0, sizeof ckpt_seen);

  for (u32 i = 0; i < n_live; ++i) {
    const struct v21_blk_ref *dr = &dir[i];
    i64 plen_r = v21_read_unseal_blk(dr);
    if (plen_r < 0)
      return 0;
    u32 ob_plen = (u32)plen_r;
    const u8 *pt = (const u8 *)(uintptr_t)KS_BUF_VA + 32;
    i64 pkind = ufs_v21_classify_pt(pt, 4064, (i64)ob_plen);
    if (pkind == 1) {
      u32 fl = v21_check_sector_frames(pt, ob_plen);
      i64 rr = ufs_v21_replay_aosl(pt, 4064, (i64)ob_plen, (i64)fl, (i64)g_durable_seq,
                                   (i64)g_sb_seq, (u8 *)ckpt_st, sizeof ckpt_st, ckpt_seen,
                                   sizeof ckpt_seen, G_CKPT, AFS_CKPT_MAX);
      if (rr >= 0) {
        const u8 *pl = pt + 28;
        i64 bl = afs_blob_check(pl, rr);
        u8 got[32];
        if (bl < 0)
          return 0;
        aosb1_leaf_cid(pl + 37, (size_t)bl, got);
        if (!u_memeq(got, pl, 32) ||
            !ufs_v21_replay_index_blob((u8 *)S, sizeof *S, (u8 *)&g_v21, sizeof g_v21, pl, 32,
                                       (const u8 *)dr, sizeof *dr, bl))
          return 0;
      } else if (rr == -2 && g_v21.ckpt_n < V21_MAX_CKPT_PARTS) {
        g_v21.ckpts[g_v21.ckpt_n++] = *dr;
      } else {
        return 0;
      }
    } else if (pkind == 2) {
      u32 raw_bl = u_g32(pt, 8);
      u32 crc = raw_bl <= ob_plen - 16u ? fs_crc32c(pt + 16, raw_bl) : 0u;
      i64 bl = ufs_v21_check_aoskblb2(pt, 4064, (i64)ob_plen, -1, (i64)crc);
      u8 got[32];
      if (!bl)
        return 0;
      aosb1_leaf_cid(pt + 16, (size_t)bl, got);
      if (!ufs_v21_replay_index_blob((u8 *)S, sizeof *S, (u8 *)&g_v21, sizeof g_v21, got, 32,
                                     (const u8 *)dr, sizeof *dr, bl))
        return 0;
    } else {
      return 0;
    }
  }
  i64 ckpt_total =
      ufs_v21_replay_finish(0, (const u8 *)ckpt_st, sizeof ckpt_st, ckpt_seen, sizeof ckpt_seen);
  if (ckpt_total <= 0)
    return 0;
  g_ckpt_seq = ckpt_st[3];
  return apply_checkpoint(G_CKPT, (size_t)ckpt_total) &&
         (int)ufs_v21_replay_finish(1, (const u8 *)S->sp, sizeof S->sp, sb_sp, 192);
}

/* Mounts V2.1 encrypted Region 3: downgrade check, RECONCILE, GENESIS/gen-1 recovery or
 * AOSKSB01+block replay, idempotent seeding, signed AOSP1/AOSBS1 policy verification and Space-3
 * index rebuild. */
int v21_mount_region3(int recovering) {
  /* Use heap G_FRAME (16 KiB) for blocks 0..2 to keep cap_files.elf BSS compact. */
  u8 *blk0 = G_FRAME, *blk1 = G_FRAME + 4096, *blk2 = G_FRAME + 8192;
  if (!blk_read_4k(0u, blk0) || !blk_read_4k(1u, blk1) || !blk_read_4k(2u, blk2))
    return 0;
  i64 blanks =
      ufs_v21_mount_precheck(G_FRAME, 12288, (u8 *)S, sizeof *S, (u8 *)&g_v21, sizeof g_v21);
  if (blanks < 0)
    return 0;
  g_cache_blk = 0xffffffffu;
  g_max_rec_payload = 16384u;
  g_erase_blk = 4096u;
  g_prog_unit = 512u;
  g_key_epoch = 1u;

  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 outc = 0;
  u_memset(kb, 0, 56);
  if (v21_ks_call(KS_OP_AOSK_RECONCILE, KS_BUF_VA, 56, &outc) != 0 ||
      (outc != BOOT_OK && outc != BOOT_COMMITTED_REPAIR))
    return 0;
  u64 cur_gen = u_g64(kb, 0);
  u8 cur_root[32], gen1_empty[32];
  u_memcpy(cur_root, kb + 16, 32u);
  u8 genesis_done = kb[52];
  fs_sha256((const u8 *)"AOSK-GEN1-EMPTY-V1", 18u, gen1_empty);

  if (genesis_done == 0u || (cur_gen == 1ull && u_memeq(cur_root, gen1_empty, 32u))) {
    if (genesis_done == 0u) {
      if (blanks != 1)
        return 0;
      u_memset(kb, 0, 48);
      if (v21_ks_call(KS_OP_AOSK_GENESIS, KS_BUF_VA, 48, &outc) != 0 || outc != BOOT_OK ||
          u_g64(kb, 0) != 1ull)
        return 0;
    }
    g_v21.cur_gen = 1ull;
    g_sb_seq = 1ull;
    g_durable_seq = 0ull;
    g_ckpt_seq = 0ull;
    v21_init_genesis_spaces();
  } else {
    /* Post-genesis cold reboot or files respawn: verify SHA-256(sb_raw) == cur_root before unseal.
     */
    const u8 *sb_raw = (cur_gen & 1ull) ? blk0 : blk1;
    u8 sb_got_root[32];
    if (!u_memeq(sb_raw, "AOSKBLK1", 8))
      return 0;
    fs_sha256(sb_raw, 4096, sb_got_root);
    if (!u_memeq(sb_got_root, cur_root, 32u))
      return 0;
    u_memcpy(kb, sb_raw, 4096);
    u64 sb_hdr[5];
    u8 sb_sp[192];
    struct v21_blk_ref dir[V21_MAX_LIVE_BLKS];
    if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK ||
        !ufs_v21_parse_mounted_sb(kb, 4096, (i64)cur_gen, (u8 *)&g_v21, sizeof g_v21, (u8 *)sb_hdr,
                                  sizeof sb_hdr, sb_sp, sizeof sb_sp, (u8 *)dir, sizeof dir))
      return 0;
    g_sb_seq = sb_hdr[0];
    g_durable_seq = sb_hdr[1];
    if (!v21_replay_manifest_blocks((u32)sb_hdr[3], dir, sb_sp))
      return 0;
  }
  int sr = v21_ensure_seed_objects(recovering);
  return sr == 1 ? (verify_policy_view() && rebuild_sp3_index()) : sr;
}
