/* AlienOS Capstone ring-3 AlienFS service: V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW backend.
 * Included only by user_cap_files.c. Reuses the unified struct afs_core state, canonical
 * Checkpoint/AOSLOG1 encoders, signed AOSP1/AOSBS1 policy checks, and all MIR-verified Typed
 * Alien-S storage leaves (afs_frame_seal, afs_frame_check, afs_blob_check, afs_pad_split,
 * afs_meta_check, cap_sha256, cap_aosb1_leaf, cap_crc32c) while sealing every Region-3 block
 * through the Ring-0 KeystoreCap 4-step CoW protocol. */

#define KS_BUF_VA (U_HEAP + 16384ull)
#define V21_MAX_LIVE_BLKS 24u
#define V21_MAX_CKPT_PARTS 9u
#define V21_CKPT_PART_MAX                                                                          \
  3952u /* 32 B frame hdr/crc + 16 B ckpt hdr + 3952 B = 4000 B -> 32 B canonical 0:PAD */

extern i64 ufs_v21_blk_is_blank(const u8 *, i64);
extern i64 ufs_v21_blk_has_plaintext_sig(const u8 *, i64);
extern i64 ufs_v21_pick_bseq(u8 *, i64, u32 *);
extern i64 ufs_v21_pick_lba(u8 *, i64, i64, i64);
extern i64 ufs_v21_build_sunset_ppm(u8 *, i64);
extern i64 ufs_v21_init_genesis_spaces(u8 *, i64, const u8 *, i64, i64);
extern i64 ufs_v21_build_seed_meta(u8 *, i64, i64, const u8 *, i64, i64, i64, i64, i64, i64, i64,
                                   const u8 *, i64, i64);
extern i64 ufs_v21_check_blk_tag(const u8 *, i64, const u8 *, i64);
extern i64 ufs_v21_check_unsealed_hdr(const u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_classify_pt(const u8 *, i64, i64);
extern i64 ufs_v21_prep_seal_hdr(u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_finish_seal_ref(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_v21_prep_blob_pt(u8 *, i64, const u8 *, i64, const u8 *, i64, i64, i64);
extern i64 ufs_v21_prep_ckpt_pt(u8 *, i64, i64, i64, i64, const u8 *, i64, i64);
extern i64 ufs_v21_mark_used_refs(u8 *, i64, u8 *, i64, const u8 *, i64, i64, i64);
extern i64 ufs_v21_plan_ckpts_mirror(u8 *, i64, u8 *, i64, u32 *, u8 *, i64, i64);
extern i64 ufs_v21_encode_sb(u8 *, i64, i64, i64, i64, i64, i64, const u8 *, i64, const u8 *, i64,
                             i64, const u8 *, i64, i64);
extern i64 ufs_v21_parse_sb(const u8 *, i64, i64, u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ufs_v21_check_replayed_spaces(const u8 *, i64, const u8 *, i64);
extern i64 ufs_v21_check_attach_env(const u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_v21_check_ckpt_part(const u8 *, i64, i64, i64, i64, u8 *, i64, u8 *, i64, u8 *, i64);
extern i64 ufs_v21_check_aoskblb2(const u8 *, i64, i64, i64, i64);
extern i64 ufs_v21_prep_tx_msg(u8 *, i64, i64, i64, i64, const u8 *, i64, i64);
extern i64 ufs_v21_commit_blobs(u8 *, i64, i64, const u8 *, i64, const u8 *, i64, u8 *, i64,
                                const u8 *, i64, i64);
extern i64 ufs_v21_ckpt_total_len(const u8 *, i64, const u8 *, i64);

struct v21_blk_ref {
  u8 used;
  u8 lba;
  u16 res;
  u32 bseq;
  u32 wctr;
  u64 bgen;
  u8 tag[16];
};

_Static_assert(sizeof(struct v21_blk_ref) == 40 && offsetof(struct v21_blk_ref, bseq) == 4 &&
                   offsetof(struct v21_blk_ref, wctr) == 8 &&
                   offsetof(struct v21_blk_ref, bgen) == 16 &&
                   offsetof(struct v21_blk_ref, tag) == 24,
               "v21_blk_ref layout mismatch with capstone_ufiles_v21_s.aln");

static u64 g_files_ks_cap;
static u64 g_aosk_cur_gen;
static u32 g_aosk_next_bseq = 1u;
static struct v21_blk_ref g_v21_blob_blk[V21_MAX_LIVE_BLKS];
static struct v21_blk_ref g_v21_ckpt_blk[V21_MAX_CKPT_PARTS];
static u32 g_v21_ckpt_n;

static i64 v21_ks_call(u64 op, u64 va, u64 len, u64 *outc) {
  i64 rc = AOS_EAGAIN;
  for (u32 tries = 0; tries < 256u; ++tries) {
    rc = cap_sys_keystore(g_files_ks_cap, op, va, len, outc);
    if (rc != AOS_EAGAIN)
      return rc;
    (void)sys0(SYS_YIELD);
  }
  return rc;
}

static void v21_abort_tx(u64 tx_tok, u64 next_gen) {
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 outc = 0;
  (void)ufs_v21_prep_tx_msg(kb, 56, 2, (i64)tx_tok, (i64)next_gen, 0, 0, 0);
  (void)v21_ks_call(KS_OP_AOSK_ABORT, KS_BUF_VA, 16, &outc);
}

static int v21_blk_is_blank(const u8 blk[4096]) { return (int)ufs_v21_blk_is_blank(blk, 4096); }

/* Scans all 8 x 512 B sub-sectors of a non-AOSKBLK1 block for V1 plaintext AOSB / AOSLOG1
 * signatures. */
static int v21_blk_has_plaintext_sig(const u8 blk[4096]) {
  return (int)ufs_v21_blk_has_plaintext_sig(blk, 4096);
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
  if (idx >= V21_MAX_LIVE_BLKS || !g_v21_blob_blk[idx].used)
    return 0;
  const struct v21_blk_ref *ref = &g_v21_blob_blk[idx];
  if (!blk_read_4k(ref->lba, g_blk_buf) || !ufs_v21_check_blk_tag(g_blk_buf, 4096, ref->tag, 16))
    return 0;
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u_memcpy(kb, g_blk_buf, 4096);
  u64 outc = 0;
  if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return 0;
  i64 plen_r =
      ufs_v21_check_unsealed_hdr(kb, 32, (i64)ref->bgen, (i64)ref->bseq, (i64)ref->wctr, 0);
  if (plen_r < 0)
    return 0;
  u32 ob_plen = (u32)plen_r;
  const u8 *pt = kb + 32;
  i64 pkind = ufs_v21_classify_pt(pt, 4064, (i64)ob_plen);
  if (pkind == 1 && ob_plen >= 69u) {
    u32 fl = v21_check_sector_frames(pt, ob_plen);
    if (fl < 69u || pt[5] != 1u || u_g16(pt, 6) != 0u || u_g64(pt, 16) != 0ull)
      return 0;
    i64 bl = afs_blob_check(pt + 28, (i64)(fl - 32u));
    if (bl != (i64)want_len || !u_memeq(pt + 28, cid, 32))
      return 0;
    u_memcpy(out, pt + 28 + 37, (size_t)want_len);
  } else if (pkind == 2) {
    u32 raw_bl = u_g32(pt, 8);
    u32 crc = raw_bl <= ob_plen - 16u ? fs_crc32c(pt + 16, raw_bl) : 0u;
    i64 bl = ufs_v21_check_aoskblb2(pt, 4064, (i64)ob_plen, (i64)want_len, (i64)crc);
    if (!bl)
      return 0;
    u_memcpy(G_FRAME, cid, 32);
    G_FRAME[32] = 0u;
    u_p32(G_FRAME, 33, (u32)bl);
    u_memcpy(G_FRAME + 37, pt + 16, (size_t)bl);
    if (afs_blob_check(G_FRAME, (i64)(37u + (u32)bl)) != (i64)want_len)
      return 0;
    u_memcpy(out, pt + 16, (size_t)want_len);
  } else {
    return 0;
  }
  aosb1_leaf_cid(out, (size_t)want_len, got);
  return u_memeq(got, cid, 32);
}

static u32 v21_pick_bseq(u64 used_bseq[4], u32 *cursor) {
  return (u32)ufs_v21_pick_bseq((u8 *)used_bseq, 32, cursor);
}

static u32 v21_pick_lba(u64 used_lba[4], u32 lo, u32 hi) {
  return (u32)ufs_v21_pick_lba((u8 *)used_lba, 32, (i64)lo, (i64)hi);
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
    if (afs_frame_seal(kb + 24, got, 1, 0, (i64)*seq, 0) != got)
      return 0;
    plen = v21_pad_sector_frame(kb + 24, (u32)got);
    if (plen == 0u)
      return 0;
  }
  (void)ufs_v21_prep_seal_hdr(kb, 4096, (i64)tx_tok, (i64)ref->bseq, 0, (i64)plen);
  u64 outc = 0;
  if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return 0;
  (void)ufs_v21_finish_seal_ref(kb, 64, (i64)next_gen, (u8 *)ref, sizeof *ref);
  return blk_write_4k(ref->lba, kb) == BLK_OK;
}

/* Seals and writes one canonical 4:CHECKPOINT part block (+ canonical 0:PAD to 4032 B). */
static int v21_write_ckpt_blk(u64 tx_tok, u64 next_gen, u64 *seq, u64 ckpt_id, u32 pi, u32 pt_cnt,
                              const u8 *slice, u32 slen, struct v21_blk_ref *ref) {
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  i64 fl = ufs_v21_prep_ckpt_pt(kb, 4096, (i64)ckpt_id, (i64)pi, (i64)pt_cnt, slice, (i64)slen,
                                (i64)slen);
  if (fl <= 0)
    return 0;
  u8 fbits = (u8)(pi + 1u == pt_cnt ? 2u : 0u);
  (*seq)++;
  if (afs_frame_seal(kb + 24, fl, 4, fbits, (i64)*seq, 0) != fl)
    return 0;
  u32 plen = v21_pad_sector_frame(kb + 24, (u32)fl);
  if (plen == 0u)
    return 0;
  (void)ufs_v21_prep_seal_hdr(kb, 4096, (i64)tx_tok, (i64)ref->bseq, 0, (i64)plen);
  u64 outc = 0;
  if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return 0;
  (void)ufs_v21_finish_seal_ref(kb, 64, (i64)next_gen, (u8 *)ref, sizeof *ref);
  return blk_write_4k(ref->lba, kb) == BLK_OK;
}

/* 4-step non-circular CoW commit of candidate state S + any newly introduced blobs through
 * KeystoreCap. Unreachable old blobs and old checkpoint blocks are omitted from the new AOSKSB01
 * manifest and reclaimed on COMMIT. Returns CAP_ERR_OK, CAP_ERR_QUOTA/CAP_ERR_STATE (clean, nothing
 * issued), or CAP_ERR_DEV_FAULT (halted). */
u16 v21_publish_state(u32 n_new, const u8 *const new_cids[2], const u8 *const new_data[2],
                      const u32 new_lens[2]) {
  u32 n_reach = 0;
  if (!cmp_collect(&n_reach))
    return CAP_ERR_QUOTA;
  size_t ckpt_len = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
  if (!ckpt_len)
    return CAP_ERR_QUOTA;
  u32 n_ckpt = (u32)((ckpt_len + V21_CKPT_PART_MAX - 1u) / V21_CKPT_PART_MAX);
  if (n_ckpt < 1u)
    n_ckpt = 1u;
  if (n_ckpt > V21_MAX_CKPT_PARTS || n_reach + n_ckpt > V21_MAX_LIVE_BLKS)
    return CAP_ERR_QUOTA;

  u64 used_bseq[4] = {0, 0, 0, 0};
  u64 used_lba[4] = {0x7ull, 0, 0, 0}; /* blocks 0, 1, 2 reserved */
  (void)ufs_v21_mark_used_refs((u8 *)used_bseq, 32, (u8 *)used_lba, 32, (const u8 *)g_v21_blob_blk,
                               sizeof g_v21_blob_blk, (i64)S->blob_n, V21_MAX_LIVE_BLKS);
  (void)ufs_v21_mark_used_refs((u8 *)used_bseq, 32, (u8 *)used_lba, 32, (const u8 *)g_v21_ckpt_blk,
                               sizeof g_v21_ckpt_blk, (i64)g_v21_ckpt_n, V21_MAX_CKPT_PARTS);

  struct v21_blk_ref plan_blobs[V21_MAX_LIVE_BLKS];
  struct v21_blk_ref plan_ckpts[V21_MAX_CKPT_PARTS];
  u8 blob_is_new[V21_MAX_LIVE_BLKS];
  u8 blob_src_idx[V21_MAX_LIVE_BLKS];
  u_memset(plan_blobs, 0, sizeof plan_blobs);
  u_memset(plan_ckpts, 0, sizeof plan_ckpts);
  u32 bseq_cur = g_aosk_next_bseq;
  u32 need_new_cnt = 0;
  for (u32 i = 0; i < n_reach; ++i) {
    struct afs_blob *eb = blob_find(g_cmp_cids[i]);
    if (eb) {
      u32 eidx = (u32)(eb - S->blobs);
      if (eidx >= V21_MAX_LIVE_BLKS || !g_v21_blob_blk[eidx].used || eb->len != g_cmp_lens[i])
        return CAP_ERR_STATE;
      blob_is_new[i] = 0u;
      plan_blobs[i] = g_v21_blob_blk[eidx];
    } else {
      int found = -1;
      for (u32 k = 0; k < n_new; ++k) {
        if (new_cids[k] && new_lens[k] == g_cmp_lens[i] &&
            u_memeq(new_cids[k], g_cmp_cids[i], 32)) {
          found = (int)k;
          break;
        }
      }
      if (found < 0)
        return CAP_ERR_STATE;
      u32 bs = v21_pick_bseq(used_bseq, &bseq_cur);
      u32 lb = v21_pick_lba(used_lba, 3u, 240u);
      if (bs == 0u || lb == 0u)
        return CAP_ERR_QUOTA;
      blob_is_new[i] = 1u;
      blob_src_idx[i] = (u8)found;
      plan_blobs[i].used = 1u;
      plan_blobs[i].bseq = bs;
      plan_blobs[i].lba = (u8)lb;
      need_new_cnt++;
    }
  }
  u32 mirror_lba =
      (u32)ufs_v21_plan_ckpts_mirror((u8 *)used_bseq, 32, (u8 *)used_lba, 32, &bseq_cur,
                                     (u8 *)plan_ckpts, sizeof plan_ckpts, (i64)n_ckpt);
  if (mirror_lba < 240u)
    return CAP_ERR_QUOTA;

  u64 next_gen = g_aosk_cur_gen + 1ull;
  u32 sb_slot = (next_gen & 1ull) ? 0u : 1u;
  u32 blk_cnt = need_new_cnt + n_ckpt + 1u;
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 outc = 0;

  /* Step 1: KS_OP_AOSK_RESERVE(next_gen, blk_cnt). */
  (void)ufs_v21_prep_tx_msg(kb, 56, 0, (i64)next_gen, (i64)blk_cnt, 0, 0, 0);
  if (v21_ks_call(KS_OP_AOSK_RESERVE, KS_BUF_VA, 24, &outc) != 0 || outc != BOOT_OK) {
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }
  u64 tx_tok = u_g64(kb, 0);
  u64 seq = g_durable_seq;

  /* Step 2a: Seal & write each new blob block. */
  for (u32 i = 0; i < n_reach; ++i) {
    if (!blob_is_new[i])
      continue;
    u32 k = blob_src_idx[i];
    if (!v21_write_blob_blk(tx_tok, next_gen, &seq, new_cids[k], new_data[k], new_lens[k],
                            &plan_blobs[i])) {
      v21_abort_tx(tx_tok, next_gen);
      store_halt();
      return CAP_ERR_DEV_FAULT;
    }
  }

  /* Step 2b: Seal & write each canonical 4:CHECKPOINT part block. */
  u64 ckpt_id = g_sb_seq + 1ull;
  for (u32 pi = 0; pi < n_ckpt; ++pi) {
    size_t o = (size_t)pi * V21_CKPT_PART_MAX;
    u32 n = (u32)(ckpt_len - o < V21_CKPT_PART_MAX ? ckpt_len - o : V21_CKPT_PART_MAX);
    if (!v21_write_ckpt_blk(tx_tok, next_gen, &seq, ckpt_id, pi, n_ckpt, G_CKPT + o, n,
                            &plan_ckpts[pi])) {
      v21_abort_tx(tx_tok, next_gen);
      store_halt();
      return CAP_ERR_DEV_FAULT;
    }
  }
  u64 new_ckpt_seq = seq;

  /* Step 2c: Build & seal AOSKSB01 superblock -> blk_write_4k(sb_slot) + blk_flush(). */
  if (!ufs_v21_encode_sb(kb, 4096, (i64)tx_tok, (i64)next_gen, (i64)(g_sb_seq + 1ull), (i64)seq,
                         (i64)mirror_lba, (const u8 *)S->sp, sizeof S->sp, (const u8 *)plan_blobs,
                         sizeof plan_blobs, (i64)n_reach, (const u8 *)plan_ckpts, sizeof plan_ckpts,
                         (i64)n_ckpt) ||
      v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) {
    v21_abort_tx(tx_tok, next_gen);
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }
  u8 sb_root[32];
  fs_sha256(kb, 4096, sb_root);
  if (blk_write_4k(sb_slot, kb) != BLK_OK || !blk_flush()) {
    v21_abort_tx(tx_tok, next_gen);
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }

  /* Step 3: KS_OP_AOSK_STAGE_ROOT(tx_tok, next_gen, sb_root, mirror_lba). */
  (void)ufs_v21_prep_tx_msg(kb, 56, 1, (i64)tx_tok, (i64)next_gen, sb_root, 32, (i64)mirror_lba);
  if (v21_ks_call(KS_OP_AOSK_STAGE_ROOT, KS_BUF_VA, 56, &outc) != 0 || outc != BOOT_OK) {
    v21_abort_tx(tx_tok, next_gen);
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }

  /* Step 4: KS_OP_AOSK_COMMIT(tx_tok, next_gen). */
  (void)ufs_v21_prep_tx_msg(kb, 56, 2, (i64)tx_tok, (i64)next_gen, 0, 0, 0);
  if (v21_ks_call(KS_OP_AOSK_COMMIT, KS_BUF_VA, 16, &outc) != 0 || outc != BOOT_OK) {
    v21_abort_tx(tx_tok, next_gen);
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }

  /* Atomic in-memory commit ONLY AFTER TPM_H_FRESH advances. */
  g_aosk_cur_gen = next_gen;
  g_sb_seq++;
  g_durable_seq = seq;
  g_ckpt_seq = new_ckpt_seq;
  g_aosk_next_bseq = bseq_cur;
  if (!ufs_v21_commit_blobs((u8 *)S, sizeof *S, (i64)(uintptr_t)S, (const u8 *)g_cmp_cids,
                            sizeof g_cmp_cids, (const u8 *)g_cmp_lens, sizeof g_cmp_lens,
                            (u8 *)g_v21_blob_blk, sizeof g_v21_blob_blk, (const u8 *)plan_blobs,
                            sizeof plan_blobs, (i64)n_reach)) {
    store_halt();
    return CAP_ERR_DEV_FAULT;
  }
  u_memset(g_v21_ckpt_blk, 0, sizeof g_v21_ckpt_blk);
  u_memcpy(g_v21_ckpt_blk, plan_ckpts, sizeof(struct v21_blk_ref) * n_ckpt);
  g_v21_ckpt_n = n_ckpt;
  return CAP_ERR_OK;
}

static void v21_build_sunset_ppm(u8 *out, u32 *out_len) {
  *out_len = (u32)ufs_v21_build_sunset_ppm(out, 1400);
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

static u16 v21_build_seed_meta(u8 *m, u64 oid, const u8 cid[32], u16 type_bit, u8 cls, u8 sealed,
                               u8 sinks, u64 owner, u64 size, const char *label, u16 llen) {
  return (u16)ufs_v21_build_seed_meta(m, AFS_MAX_META, (i64)oid, cid, 32, (i64)type_bit, (i64)cls,
                                      (i64)sealed, (i64)sinks, (i64)owner, (i64)size,
                                      (const u8 *)label, llen, llen);
}

/* Idempotently seeds canonical Space 1 (etc/os-release, sealed) and Space 2 (sunset.ppm) in one
 * atomic CoW commit. */
static int v21_ensure_seed_objects(int recovering) {
  static const char os_rel[] = "AlienOS Capstone V2\n";
  static u8 ppm_buf[1400];
  u8 cid1[32], cid2[32];
  const u8 *new_cids[2] = {0, 0};
  const u8 *new_data[2] = {0, 0};
  u32 new_lens[2] = {0, 0};
  u32 n_new = 0;

  if (!obj_by_label(1, (const u8 *)"etc/os-release", 14u)) {
    struct afs_obj *o = obj_free_slot();
    if (!o)
      return -CAP_ERR_LIMIT;
    aosb1_leaf_cid((const u8 *)os_rel, 20u, cid1);
    o->used = 1u;
    o->sid = 1u;
    o->oid = S->sp[1].next_oid;
    o->meta_len = v21_build_seed_meta(o->meta, o->oid, cid1, 256u, 0u, 1u, 3u, S->sp[1].owner,
                                      20ull, "etc/os-release", 14u);
    if (!floor_tighten(1, o->meta))
      return -CAP_ERR_QUOTA;
    S->sp[1].next_oid++;
    v21_space_advance_root(1);
    new_cids[n_new] = cid1;
    new_data[n_new] = (const u8 *)os_rel;
    new_lens[n_new] = 20u;
    n_new++;
  }
  if (!obj_by_label(2, (const u8 *)"sunset.ppm", 10u)) {
    struct afs_obj *o = obj_free_slot();
    if (!o)
      return -CAP_ERR_LIMIT;
    u32 ppm_len = 0;
    v21_build_sunset_ppm(ppm_buf, &ppm_len);
    aosb1_leaf_cid(ppm_buf, ppm_len, cid2);
    o->used = 1u;
    o->sid = 2u;
    o->oid = S->sp[2].next_oid;
    o->meta_len = v21_build_seed_meta(o->meta, o->oid, cid2, 32u, 1u, 0u, 31u, DOM_FILES, ppm_len,
                                      "sunset.ppm", 10u);
    if (!floor_tighten(2, o->meta))
      return -CAP_ERR_QUOTA;
    S->sp[2].next_oid++;
    v21_space_advance_root(2);
    new_cids[n_new] = cid2;
    new_data[n_new] = ppm_buf;
    new_lens[n_new] = ppm_len;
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
    u16 op = (u16)(msg & 0xffffu);
    u16 mflags = (u16)((msg >> 16) & 0xffffu);
    u16 plen = (u16)((msg >> 32) & 0xffffu);
    u32 src_dom = (u32)(rdx >> 32);
    if (!pva) {
      (void)send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, 0, 0, 0, 0, 0);
      continue;
    }
    const u8 *pg = (const u8 *)(uintptr_t)pva;
    u64 op_id = ((const struct cap_ipc_env *)pg)->arg3;
    if (src_dom != DOM_INIT || op != OP_FS_ATTACH_KEYSTORE) {
      (void)sys2(SYS_MEM_UNMAP, pva, 1);
      (void)send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0, 0, 0);
      continue;
    }
    u64 ks_cap =
        (u64)ufs_v21_check_attach_env(pg, 4096, (i64)op, (i64)mflags, (i64)plen, (i64)sgen);
    if (ks_cap == 0ull) {
      (void)sys2(SYS_MEM_UNMAP, pva, 1);
      (void)send_env_reply(rtok, op, CAP_ERR_ARG, OUTCOME_CLEAN_NONE, op_id, 0, 0, 0, 0);
      continue;
    }
    g_files_ks_cap = ks_cap;
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    (void)send_env_reply(rtok, op, CAP_ERR_OK, OUTCOME_COMMITTED, op_id, 0, 0, 0, 0);
    break;
  }
}

/* Replays all n_live encrypted AOSKBLK1 blocks from the authenticated AOSKSB01 manifest into
 * S->blobs and G_CKPT, verifying AOSK membership, AOSLOG1 framing, afs_blob_check, AOSB1 CIDs and
 * canonical apply_checkpoint. */
static int v21_replay_manifest_blocks(u32 n_live, const struct v21_blk_ref dir[V21_MAX_LIVE_BLKS],
                                      const u8 sb_sp[192]) {
  u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
  u64 outc = 0;
  u64 ckpt_st[4] = {0, 0, 0, 0};
  u8 ckpt_seen[V21_MAX_CKPT_PARTS];
  u_memset(ckpt_seen, 0, sizeof ckpt_seen);

  for (u32 i = 0; i < n_live; ++i) {
    const struct v21_blk_ref *dr = &dir[i];
    if (!blk_read_4k(dr->lba, g_blk_buf) || !ufs_v21_check_blk_tag(g_blk_buf, 4096, dr->tag, 16))
      return 0;
    u_memcpy(kb, g_blk_buf, 4096);
    if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
      return 0;
    i64 plen_r = ufs_v21_check_unsealed_hdr(kb, 32, (i64)dr->bgen, (i64)dr->bseq, (i64)dr->wctr, 0);
    if (plen_r < 0)
      return 0;
    u32 ob_plen = (u32)plen_r;
    const u8 *pt = kb + 32;
    i64 pkind = ufs_v21_classify_pt(pt, 4064, (i64)ob_plen);
    if (pkind == 1) {
      u32 fl = v21_check_sector_frames(pt, ob_plen);
      if (fl < 32u)
        return 0;
      u8 rt = pt[5];
      u16 fl_bits = u_g16(pt, 6);
      u64 fseq = u_g64(pt, 8);
      u64 fsid = u_g64(pt, 16);
      u32 fplen = u_g32(pt, 24);
      const u8 *pl = pt + 28;
      if (rt == 1u) {
        if (fl_bits != 0u || fsid != 0ull || fseq == 0ull || fseq > g_durable_seq)
          return 0;
        i64 bl = afs_blob_check(pl, (i64)fplen);
        u8 got[32];
        if (bl < 0)
          return 0;
        aosb1_leaf_cid(pl + 37, (size_t)bl, got);
        if (!u_memeq(got, pl, 32) || blob_find(pl) != 0 || S->blob_n >= V21_MAX_LIVE_BLKS)
          return 0;
        u32 bidx = S->blob_n;
        if (!blob_index(pl, bidx, (u32)bl))
          return 0;
        g_v21_blob_blk[bidx] = *dr;
      } else if (rt == 4u) {
        if (g_v21_ckpt_n >= V21_MAX_CKPT_PARTS ||
            !ufs_v21_check_ckpt_part(pt, (i64)ob_plen, (i64)fplen, (i64)g_durable_seq,
                                     (i64)g_sb_seq, (u8 *)ckpt_st, sizeof ckpt_st, ckpt_seen,
                                     sizeof ckpt_seen, G_CKPT, AFS_CKPT_MAX))
          return 0;
        g_v21_ckpt_blk[g_v21_ckpt_n++] = *dr;
      } else {
        return 0;
      }
    } else if (pkind == 2) {
      u32 raw_bl = u_g32(pt, 8);
      u32 crc = raw_bl <= ob_plen - 16u ? fs_crc32c(pt + 16, raw_bl) : 0u;
      i64 bl = ufs_v21_check_aoskblb2(pt, 4064, (i64)ob_plen, -1, (i64)crc);
      if (!bl)
        return 0;
      u8 got[32];
      aosb1_leaf_cid(pt + 16, (size_t)bl, got);
      if (blob_find(got) != 0 || S->blob_n >= V21_MAX_LIVE_BLKS)
        return 0;
      u32 bidx = S->blob_n;
      if (!blob_index(got, bidx, (u32)bl))
        return 0;
      g_v21_blob_blk[bidx] = *dr;
    } else {
      return 0;
    }
  }
  i64 ckpt_total =
      ufs_v21_ckpt_total_len((const u8 *)ckpt_st, sizeof ckpt_st, ckpt_seen, sizeof ckpt_seen);
  if (ckpt_total <= 0)
    return 0;
  g_ckpt_seq = ckpt_st[3];
  if (!apply_checkpoint(G_CKPT, (size_t)ckpt_total))
    return 0;
  return (int)ufs_v21_check_replayed_spaces((const u8 *)S->sp, sizeof S->sp, sb_sp, 192);
}

/* Mounts V2.1 encrypted Region 3: downgrade check, RECONCILE, GENESIS/gen-1 recovery or
 * AOSKSB01+block replay, idempotent seeding, signed AOSP1/AOSBS1 policy verification and Space-3
 * index rebuild. */
int v21_mount_region3(int recovering) {
  /* Use heap G_FRAME (16 KiB) for blocks 0..2 to keep cap_files.elf BSS compact. */
  u8 *blk0 = G_FRAME, *blk1 = G_FRAME + 4096, *blk2 = G_FRAME + 8192;
  if (!blk_read_4k(0u, blk0) || !blk_read_4k(1u, blk1) || !blk_read_4k(2u, blk2))
    return 0;
  if (v21_blk_has_plaintext_sig(blk0) || v21_blk_has_plaintext_sig(blk1) ||
      v21_blk_has_plaintext_sig(blk2))
    return 0;

  u_memset(S, 0, sizeof *S);
  u_memset(g_v21_blob_blk, 0, sizeof g_v21_blob_blk);
  u_memset(g_v21_ckpt_blk, 0, sizeof g_v21_ckpt_blk);
  g_v21_ckpt_n = 0;
  g_cache_blk = 0xffffffffu;
  g_max_rec_payload = 16384u;
  g_erase_blk = 4096u;
  g_prog_unit = 512u;
  g_key_epoch = 1u;
  g_aosk_next_bseq = 1u;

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

  if (genesis_done == 0u) {
    if (!v21_blk_is_blank(blk0) || !v21_blk_is_blank(blk1))
      return 0;
    u_memset(kb, 0, 48);
    if (v21_ks_call(KS_OP_AOSK_GENESIS, KS_BUF_VA, 48, &outc) != 0 || outc != BOOT_OK ||
        u_g64(kb, 0) != 1ull)
      return 0;
    g_aosk_cur_gen = 1ull;
    g_sb_seq = 1ull;
    g_durable_seq = 0ull;
    g_ckpt_seq = 0ull;
    v21_init_genesis_spaces();
    int sr = v21_ensure_seed_objects(recovering);
    return sr == 1 ? (verify_policy_view() && rebuild_sp3_index()) : sr;
  }

  if (cur_gen == 1ull && u_memeq(cur_root, gen1_empty, 32u)) {
    g_aosk_cur_gen = 1ull;
    g_sb_seq = 1ull;
    g_durable_seq = 0ull;
    g_ckpt_seq = 0ull;
    v21_init_genesis_spaces();
    int sr = v21_ensure_seed_objects(recovering);
    return sr == 1 ? (verify_policy_view() && rebuild_sp3_index()) : sr;
  }

  /* Post-genesis cold reboot or files respawn: verify SHA-256(sb_raw) == cur_root before unseal. */
  u32 sb_slot = (cur_gen & 1ull) ? 0u : 1u;
  const u8 *sb_raw = (sb_slot == 0u) ? blk0 : blk1;
  if (!u_memeq(sb_raw, "AOSKBLK1", 8))
    return 0;
  u8 sb_got_root[32];
  fs_sha256(sb_raw, 4096, sb_got_root);
  if (!u_memeq(sb_got_root, cur_root, 32u))
    return 0;
  u_memcpy(kb, sb_raw, 4096);
  if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK)
    return 0;
  if (ufs_v21_check_unsealed_hdr(kb, 32, (i64)cur_gen, 0, -1, 1) != 1192)
    return 0;
  u64 sb_hdr[5];
  u8 sb_sp[192];
  struct v21_blk_ref dir[V21_MAX_LIVE_BLKS];
  if (!ufs_v21_parse_sb(kb + 32, 4064, (i64)cur_gen, (u8 *)sb_hdr, sizeof sb_hdr, sb_sp,
                        sizeof sb_sp, (u8 *)dir, sizeof dir))
    return 0;
  g_aosk_cur_gen = cur_gen;
  g_sb_seq = sb_hdr[0];
  g_durable_seq = sb_hdr[1];
  u32 n_live = (u32)sb_hdr[3];
  g_aosk_next_bseq = (u32)sb_hdr[4];

  if (!v21_replay_manifest_blocks(n_live, dir, sb_sp))
    return 0;
  int sr = v21_ensure_seed_objects(recovering);
  return sr == 1 ? (verify_policy_view() && rebuild_sp3_index()) : sr;
}
