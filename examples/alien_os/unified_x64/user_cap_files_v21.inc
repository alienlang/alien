/* AlienOS Capstone ring-3 AlienFS service: V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW backend.
 * Included only by user_cap_files.c. Reuses the unified struct afs_core state, canonical Checkpoint/AOSLOG1
 * encoders, signed AOSP1/AOSBS1 policy checks, and all MIR-verified Typed Alien-S storage leaves
 * (afs_frame_seal, afs_frame_check, afs_blob_check, afs_pad_split, afs_meta_check, cap_sha256, cap_aosb1_leaf,
 * cap_crc32c) while sealing every Region-3 block through the Ring-0 KeystoreCap 4-step CoW protocol. */

#define KS_BUF_VA (U_HEAP + 16384ull)
#define V21_MAX_LIVE_BLKS 24u
#define V21_MAX_CKPT_PARTS 9u
#define V21_CKPT_PART_MAX 3952u /* 32 B frame hdr/crc + 16 B ckpt hdr + 3952 B = 4000 B -> 32 B canonical 0:PAD */

struct v21_blk_ref {
    u8 used;
    u8 lba;
    u16 res;
    u32 bseq;
    u32 wctr;
    u64 bgen;
    u8 tag[16];
};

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
        if (rc != AOS_EAGAIN) return rc;
        (void)sys0(SYS_YIELD);
    }
    return rc;
}

static void v21_abort_tx(u64 tx_tok, u64 next_gen) {
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u_p64(kb, 0, tx_tok);
    u_p64(kb, 8, next_gen);
    u64 outc = 0;
    (void)v21_ks_call(KS_OP_AOSK_ABORT, KS_BUF_VA, 16, &outc);
}

static int v21_blk_is_blank(const u8 blk[4096]) {
    int all0 = 1, allff = 1;
    for (u32 i = 0; i < 4096u; ++i) {
        if (blk[i] != 0x00u) all0 = 0;
        if (blk[i] != 0xffu) allff = 0;
    }
    return all0 || allff;
}

/* Scans all 8 x 512 B sub-sectors of a non-AOSKBLK1 block for V1 plaintext AOSB / AOSLOG1 signatures. */
static int v21_blk_has_plaintext_sig(const u8 blk[4096]) {
    if (u_memeq(blk, "AOSKBLK1", 8)) return 0;
    for (u32 off = 0; off < 4096u; off += 512u) {
        if (u_memeq(blk + off, "AOSB", 4) || u_memeq(blk + off, "AOSL", 4)) return 1;
    }
    return 0;
}

static void v21_space_advance_root(u64 sid) {
    struct afs_space *sp = &S->sp[sid];
    u8 ents[32];
    entries_root(sid, 0, 0, 0, ents);
    u_memcpy(sp->prev_root, sp->root, 32);
    sp->gen++;
    space_root_cid(sid, sp->gen, sp->prev_root, ents, sp->root);
}

/* Pads a sealed AOSLOG1 frame at pt[0..fl) to 4032 B via afs_pad_split + afs_frame_seal(0:PAD) when gap >= 32 B. */
static u32 v21_pad_sector_frame(u8 *pt, u32 fl) {
    if (fl < 32u || fl > 4032u) return 0u;
    u32 rem = 4032u - fl;
    if (rem < 32u) return fl;
    u8 sizes[16 * 4];
    i64 k = afs_pad_split((i64)rem, 4032, sizes, sizeof sizes);
    if (k < 1) return 0u;
    u32 pos = fl;
    for (i64 i = 0; i < k; ++i) {
        u32 sz = u_g32(sizes, (size_t)i * 4u);
        if (sz < 32u || pos + sz > 4032u) return 0u;
        u_memset(pt + pos + 28u, 0, sz - 32u);
        if (afs_frame_seal(pt + pos, (i64)sz, 0, 0, 0, 0) != (i64)sz) return 0u;
        pos += sz;
    }
    return pos == 4032u ? 4032u : 0u;
}

/* Validates a primary AOSLOG1 frame plus any trailing canonical 0:PAD frames via afs_frame_check. */
static u32 v21_check_sector_frames(const u8 *pt, u32 plen) {
    if (plen < 32u || plen > 4032u) return 0u;
    i64 fl = afs_frame_check(pt, (i64)plen, (i64)g_max_rec_payload);
    if (fl < 32 || (u32)fl > plen) return 0u;
    u32 pos = (u32)fl;
    while (pos < plen) {
        i64 pf = afs_frame_check(pt + pos, (i64)(plen - pos), (i64)g_max_rec_payload);
        if (pf < 32 || pos + (u32)pf > plen || pt[pos + 5u] != 0u) return 0u;
        pos += (u32)pf;
    }
    return (u32)fl;
}

/* Unseals and authenticates one committed encrypted blob block, checking AOSK tag/membership, AOSLOG1 framing,
 * afs_blob_check and AOSB1 leaf CID before copying plaintext into out. */
static int v21_blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
    u8 got[32];
    if (want_len == 0) {
        aosb1_leaf_cid(out, 0, got);
        return u_memeq(got, cid, 32);
    }
    struct afs_blob *b = blob_find(cid);
    if (!b || b->len != want_len || want_len > cap) return 0;
    u32 idx = (u32)(b - S->blobs);
    if (idx >= V21_MAX_LIVE_BLKS || !g_v21_blob_blk[idx].used) return 0;
    const struct v21_blk_ref *ref = &g_v21_blob_blk[idx];
    if (!blk_read_4k(ref->lba, g_blk_buf) || !u_memeq(g_blk_buf, "AOSKBLK1", 8)) return 0;
    if (!u_memeq(g_blk_buf + 0x30, ref->tag, 16u)) return 0;
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u_memcpy(kb, g_blk_buf, 4096);
    u64 outc = 0;
    if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) return 0;
    u64 ob_fgen = u_g64(kb, 0), ob_bgen = u_g64(kb, 8);
    u32 ob_bseq = u_g32(kb, 16), ob_wctr = u_g32(kb, 20), ob_plen = u_g32(kb, 24);
    u16 ob_fl = u_g16(kb, 28);
    if (ob_fgen != ref->bgen || ob_bseq != ref->bseq || ob_bgen != ref->bgen || ob_wctr != ref->wctr || ob_fl != 0u ||
        ob_plen > 4032u)
        return 0;
    const u8 *pt = kb + 32;
    if (ob_plen >= 69u && u_memeq(pt, "AOSL", 4)) {
        u32 fl = v21_check_sector_frames(pt, ob_plen);
        if (fl < 69u || pt[5] != 1u || u_g16(pt, 6) != 0u || u_g64(pt, 16) != 0ull) return 0;
        i64 bl = afs_blob_check(pt + 28, (i64)(fl - 32u));
        if (bl != (i64)want_len || !u_memeq(pt + 28, cid, 32)) return 0;
        u_memcpy(out, pt + 28 + 37, (size_t)want_len);
    } else if (ob_plen >= 16u && u_memeq(pt, "AOSKBLB2", 8)) {
        u32 bl = u_g32(pt, 8), crc = u_g32(pt, 12);
        if (bl < 3964u || bl > AFS_SP3_WRITE_MAX || bl != want_len || 16u + bl != ob_plen ||
            fs_crc32c(pt + 16, bl) != crc)
            return 0;
        u_memcpy(G_FRAME, cid, 32);
        G_FRAME[32] = 0u;
        u_p32(G_FRAME, 33, bl);
        u_memcpy(G_FRAME + 37, pt + 16, bl);
        if (afs_blob_check(G_FRAME, (i64)(37u + bl)) != (i64)want_len) return 0;
        u_memcpy(out, pt + 16, (size_t)want_len);
    } else {
        return 0;
    }
    aosb1_leaf_cid(out, (size_t)want_len, got);
    return u_memeq(got, cid, 32);
}

static u32 v21_pick_bseq(u64 used_bseq[4], u32 *cursor) {
    u32 start = (*cursor >= 1u && *cursor <= 254u) ? *cursor : 1u;
    for (u32 step = 0; step < 254u; ++step) {
        u32 c = 1u + ((start - 1u + step) % 254u);
        if (((used_bseq[c >> 6] >> (c & 63u)) & 1ull) == 0ull) {
            used_bseq[c >> 6] |= 1ull << (c & 63u);
            *cursor = (c >= 254u) ? 1u : (c + 1u);
            return c;
        }
    }
    return 0u;
}

static u32 v21_pick_lba(u64 used_lba[4], u32 lo, u32 hi) {
    for (u32 lba = lo; lba < hi; ++lba) {
        if (((used_lba[lba >> 6] >> (lba & 63u)) & 1ull) == 0ull) {
            used_lba[lba >> 6] |= 1ull << (lba & 63u);
            return lba;
        }
    }
    return 0u;
}

/* Seals and writes one new blob block (canonical 1:BLOB + 0:PAD for <= 3963 B, else AOSKBLB2 + CRC32C). */
static int v21_write_blob_blk(u64 tx_tok, u64 next_gen, u64 *seq, const u8 cid[32], const u8 *data, u32 blen,
                              struct v21_blk_ref *ref) {
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u_memset(kb, 0, 4096);
    u8 *pt = kb + 24;
    u32 plen = 0u;
    if (blen <= 3963u) {
        u_memcpy(pt + 28, cid, 32);
        pt[28 + 32] = 0u;
        u_p32(pt, 28 + 33, blen);
        if (blen) u_memcpy(pt + 28 + 37, data, blen);
        u32 fl = 32u + 37u + blen;
        (*seq)++;
        if (afs_frame_seal(pt, (i64)fl, 1, 0, (i64)*seq, 0) != (i64)fl) return 0;
        plen = v21_pad_sector_frame(pt, fl);
        if (plen == 0u) return 0;
    } else if (blen <= AFS_SP3_WRITE_MAX) {
        u_memcpy(pt, "AOSKBLB2", 8);
        u_p32(pt, 8, blen);
        u_p32(pt, 12, fs_crc32c(data, blen));
        u_memcpy(pt + 16, data, blen);
        plen = 16u + blen;
    } else {
        return 0;
    }
    u_p64(kb, 0, tx_tok);
    u_p32(kb, 8, ref->bseq);
    u_p16(kb, 12, 0u);
    u_p16(kb, 14, 0u);
    u_p32(kb, 16, plen);
    u_p32(kb, 20, 0u);
    u64 outc = 0;
    if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) return 0;
    ref->wctr = u_g32(kb, 0x24);
    ref->bgen = next_gen;
    u_memcpy(ref->tag, kb + 0x30, 16u);
    return blk_write_4k(ref->lba, kb) == BLK_OK;
}

/* Seals and writes one canonical 4:CHECKPOINT part block (+ canonical 0:PAD to 4032 B). */
static int v21_write_ckpt_blk(u64 tx_tok, u64 next_gen, u64 *seq, u64 ckpt_id, u32 pi, u32 pt_cnt, const u8 *slice,
                              u32 slen, struct v21_blk_ref *ref) {
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u_memset(kb, 0, 4096);
    u8 *pt = kb + 24;
    u_p64(pt, 28, ckpt_id);
    u_p32(pt, 36, pi);
    u_p32(pt, 40, pt_cnt);
    u_memcpy(pt + 44, slice, slen);
    u32 fl = 32u + 16u + slen;
    u8 fbits = (u8)(pi + 1u == pt_cnt ? 2u : 0u);
    (*seq)++;
    if (afs_frame_seal(pt, (i64)fl, 4, fbits, (i64)*seq, 0) != (i64)fl) return 0;
    u32 plen = v21_pad_sector_frame(pt, fl);
    if (plen == 0u) return 0;
    u_p64(kb, 0, tx_tok);
    u_p32(kb, 8, ref->bseq);
    u_p16(kb, 12, 0u);
    u_p16(kb, 14, 0u);
    u_p32(kb, 16, plen);
    u_p32(kb, 20, 0u);
    u64 outc = 0;
    if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) return 0;
    ref->wctr = u_g32(kb, 0x24);
    ref->bgen = next_gen;
    u_memcpy(ref->tag, kb + 0x30, 16u);
    return blk_write_4k(ref->lba, kb) == BLK_OK;
}

static void v21_encode_manifest_entry(u8 *sb, u32 idx, const struct v21_blk_ref *ref) {
    u32 off = 232u + idx * 40u;
    u_p32(sb, off + 0u, ref->bseq);
    u_p32(sb, off + 4u, ref->lba);
    u_p64(sb, off + 8u, ref->bgen);
    u_p32(sb, off + 16u, ref->wctr);
    u_p32(sb, off + 20u, 0u);
    u_memcpy(sb + off + 24u, ref->tag, 16u);
}

/* 4-step non-circular CoW commit of candidate state S + any newly introduced blobs through KeystoreCap.
 * Unreachable old blobs and old checkpoint blocks are omitted from the new AOSKSB01 manifest and reclaimed on COMMIT.
 * Returns CAP_ERR_OK, CAP_ERR_QUOTA/CAP_ERR_STATE (clean, nothing issued), or CAP_ERR_DEV_FAULT (halted). */
static u16 v21_publish_state(u32 n_new, const u8 *const new_cids[2], const u8 *const new_data[2],
                             const u32 new_lens[2]) {
    u32 n_reach = 0;
    if (!cmp_collect(&n_reach)) return CAP_ERR_QUOTA;
    size_t ckpt_len = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    if (!ckpt_len) return CAP_ERR_QUOTA;
    u32 n_ckpt = (u32)((ckpt_len + V21_CKPT_PART_MAX - 1u) / V21_CKPT_PART_MAX);
    if (n_ckpt < 1u) n_ckpt = 1u;
    if (n_ckpt > V21_MAX_CKPT_PARTS || n_reach + n_ckpt > V21_MAX_LIVE_BLKS) return CAP_ERR_QUOTA;

    u64 used_bseq[4] = {0, 0, 0, 0};
    u64 used_lba[4] = {0x7ull, 0, 0, 0}; /* blocks 0, 1, 2 reserved */
    for (u32 i = 0; i < S->blob_n && i < V21_MAX_LIVE_BLKS; ++i) {
        if (!g_v21_blob_blk[i].used) continue;
        u32 bs = g_v21_blob_blk[i].bseq, lb = g_v21_blob_blk[i].lba;
        used_bseq[bs >> 6] |= 1ull << (bs & 63u);
        used_lba[lb >> 6] |= 1ull << (lb & 63u);
    }
    for (u32 i = 0; i < g_v21_ckpt_n && i < V21_MAX_CKPT_PARTS; ++i) {
        if (!g_v21_ckpt_blk[i].used) continue;
        u32 bs = g_v21_ckpt_blk[i].bseq, lb = g_v21_ckpt_blk[i].lba;
        used_bseq[bs >> 6] |= 1ull << (bs & 63u);
        used_lba[lb >> 6] |= 1ull << (lb & 63u);
    }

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
                if (new_cids[k] && new_lens[k] == g_cmp_lens[i] && u_memeq(new_cids[k], g_cmp_cids[i], 32)) {
                    found = (int)k;
                    break;
                }
            }
            if (found < 0) return CAP_ERR_STATE;
            u32 bs = v21_pick_bseq(used_bseq, &bseq_cur);
            u32 lb = v21_pick_lba(used_lba, 3u, 240u);
            if (bs == 0u || lb == 0u) return CAP_ERR_QUOTA;
            blob_is_new[i] = 1u;
            blob_src_idx[i] = (u8)found;
            plan_blobs[i].used = 1u;
            plan_blobs[i].bseq = bs;
            plan_blobs[i].lba = (u8)lb;
            need_new_cnt++;
        }
    }
    for (u32 pi = 0; pi < n_ckpt; ++pi) {
        u32 bs = v21_pick_bseq(used_bseq, &bseq_cur);
        u32 lb = v21_pick_lba(used_lba, 3u, 240u);
        if (bs == 0u || lb == 0u) return CAP_ERR_QUOTA;
        plan_ckpts[pi].used = 1u;
        plan_ckpts[pi].bseq = bs;
        plan_ckpts[pi].lba = (u8)lb;
    }
    u32 mirror_lba = v21_pick_lba(used_lba, 240u, 256u);
    if (mirror_lba < 240u) return CAP_ERR_QUOTA;

    u64 next_gen = g_aosk_cur_gen + 1ull;
    u32 sb_slot = (next_gen & 1ull) ? 0u : 1u;
    u32 blk_cnt = need_new_cnt + n_ckpt + 1u;
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u64 outc = 0;

    /* Step 1: KS_OP_AOSK_RESERVE(next_gen, blk_cnt). */
    u_memset(kb, 0, 24);
    u_p64(kb, 0, next_gen);
    u_p32(kb, 8, blk_cnt);
    u_p32(kb, 12, 0u);
    if (v21_ks_call(KS_OP_AOSK_RESERVE, KS_BUF_VA, 24, &outc) != 0 || outc != BOOT_OK) {
        store_halt();
        return CAP_ERR_DEV_FAULT;
    }
    u64 tx_tok = u_g64(kb, 0);
    u64 seq = g_durable_seq;

    /* Step 2a: Seal & write each new blob block. */
    for (u32 i = 0; i < n_reach; ++i) {
        if (!blob_is_new[i]) continue;
        u32 k = blob_src_idx[i];
        if (!v21_write_blob_blk(tx_tok, next_gen, &seq, new_cids[k], new_data[k], new_lens[k], &plan_blobs[i])) {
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
        if (!v21_write_ckpt_blk(tx_tok, next_gen, &seq, ckpt_id, pi, n_ckpt, G_CKPT + o, n, &plan_ckpts[pi])) {
            v21_abort_tx(tx_tok, next_gen);
            store_halt();
            return CAP_ERR_DEV_FAULT;
        }
    }
    u64 new_ckpt_seq = seq;

    /* Step 2c: Build & seal AOSKSB01 superblock -> blk_write_4k(sb_slot) + blk_flush(). */
    u_memset(kb, 0, 4096);
    u_p64(kb, 0, tx_tok);
    u_p32(kb, 8, 0u);
    u_p16(kb, 12, 1u); /* flags = 1 (superblock) */
    u_p16(kb, 14, 0u);
    u_p32(kb, 16, 1192u);
    u_p32(kb, 20, 0u);
    u8 *sb = kb + 24;
    u_memcpy(sb, "AOSKSB01", 8);
    u_p64(sb, 8, next_gen);
    u_p64(sb, 16, g_sb_seq + 1ull);
    u_p64(sb, 24, seq);
    u_p32(sb, 32, mirror_lba);
    u_p32(sb, 36, n_reach + n_ckpt);
    for (u32 s = 0; s < 4u; ++s) {
        u_p64(sb, 40u + s * 8u, S->sp[s].gen);
        u_p64(sb, 72u + s * 8u, S->sp[s].next_oid);
        u_memcpy(sb + 104u + s * 32u, S->sp[s].root, 32);
    }
    u32 m_idx = 0;
    for (u32 i = 0; i < n_reach; ++i) v21_encode_manifest_entry(sb, m_idx++, &plan_blobs[i]);
    for (u32 pi = 0; pi < n_ckpt; ++pi) v21_encode_manifest_entry(sb, m_idx++, &plan_ckpts[pi]);
    if (v21_ks_call(KS_OP_AOSK_SEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) {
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
    u_memset(kb, 0, 56);
    u_p64(kb, 0, tx_tok);
    u_p64(kb, 8, next_gen);
    u_memcpy(kb + 16, sb_root, 32);
    u_p32(kb, 48, mirror_lba);
    u_p32(kb, 52, 0u);
    if (v21_ks_call(KS_OP_AOSK_STAGE_ROOT, KS_BUF_VA, 56, &outc) != 0 || outc != BOOT_OK) {
        v21_abort_tx(tx_tok, next_gen);
        store_halt();
        return CAP_ERR_DEV_FAULT;
    }

    /* Step 4: KS_OP_AOSK_COMMIT(tx_tok, next_gen). */
    u_memset(kb, 0, 16);
    u_p64(kb, 0, tx_tok);
    u_p64(kb, 8, next_gen);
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
    u_memset(S->blobs, 0, sizeof S->blobs);
    u_memset(g_v21_blob_blk, 0, sizeof g_v21_blob_blk);
    for (u32 i = 0; i < n_reach; ++i) {
        S->blobs[i].used = 1u;
        S->blobs[i].len = g_cmp_lens[i];
        S->blobs[i].off = i;
        u_memcpy(S->blobs[i].cid, g_cmp_cids[i], 32);
        g_v21_blob_blk[i] = plan_blobs[i];
    }
    S->blob_n = n_reach;
    u_memset(g_v21_ckpt_blk, 0, sizeof g_v21_ckpt_blk);
    for (u32 pi = 0; pi < n_ckpt; ++pi) g_v21_ckpt_blk[pi] = plan_ckpts[pi];
    g_v21_ckpt_n = n_ckpt;
    return CAP_ERR_OK;
}

static void v21_build_sunset_ppm(u8 *out, u32 *out_len) {
    static const char hdr[] = "P6\n24 18\n255\n";
    u32 p = 13u;
    u_memcpy(out, hdr, 13u);
    for (u32 y = 0; y < 18u; ++y) {
        for (u32 x = 0; x < 24u; ++x) {
            out[p++] = (u8)(255u - y * 6u);
            out[p++] = (u8)(90u + x * 5u);
            out[p++] = (u8)(40u + y * 8u);
        }
    }
    *out_len = p; /* 1309 B */
}

/* Initializes canonical Space 1..3 descriptors from the signed CAP_FS_SPACES table at genesis. */
static void v21_init_genesis_spaces(void) {
    static const char *const names[4] = {"", "system", "user_photos", "alienpic_logs"};
    static const u8 nlens[4] = {0u, 6u, 11u, 13u};
    u8 ec[32], z[32];
    empty_trie_cid(ec);
    u_memset(z, 0, 32);
    for (u32 r = 0; r < CAP_FS_SPACES_LEN; ++r) {
        const struct cap_fs_space_row *row = &CAP_FS_SPACES[r];
        if (row->space_id < 1u || row->space_id > 3u) continue;
        struct afs_space *sp = &S->sp[row->space_id];
        u_memset(sp, 0, sizeof *sp);
        sp->present = 1u;
        sp->owner = row->owner_dom;
        sp->min_cls = (u8)row->min_cls;
        sp->root_ops = 63u;
        sp->root_types = 4095u;
        sp->root_sinks = 31u;
        sp->root_meta = 3u;
        sp->root_max_cls = 3u;
        sp->max_bytes = row->max_bytes;
        sp->max_snap_bytes = row->max_snap_bytes;
        sp->max_objs = row->max_objs;
        sp->max_snaps = AFS_MAX_SNAPS;
        sp->max_ckpt = row->max_ckpt_bytes;
        sp->chunk = 4096u;
        sp->next_oid = 1ull;
        sp->obj_epoch = 1ull;
        sp->name_len = nlens[row->space_id];
        u_memcpy(sp->name, names[row->space_id], sp->name_len);
        space_root_cid(row->space_id, 0ull, z, ec, sp->root);
    }
}

static u16 v21_build_seed_meta(u8 *m, u64 oid, const u8 cid[32], u16 type_bit, u8 cls, u8 sealed, u8 sinks, u64 owner,
                               u64 size, const char *label, u16 llen) {
    u_memset(m, 0, AFS_MAX_META);
    u_p64(m, OM_OID, oid);
    u_memcpy(m + OM_CID, cid, 32);
    u_p16(m, OM_TYPE, type_bit);
    m[OM_CLS] = cls;
    m[OM_SEALED] = sealed;
    m[OM_SINKS] = sinks;
    u_p64(m, OM_PEP, 1ull);
    u_p64(m, OM_OWNER, owner);
    u_p64(m, OM_SIZE, size);
    u_p64(m, OM_CMS, 1000ull);
    u_p64(m, OM_UMS, 1000ull);
    u_p64(m, OM_REV, 1ull);
    u_p16(m, OM_LLEN, llen);
    u_memcpy(m + OM_LABEL, label, llen);
    return (u16)(100u + llen);
}

/* Idempotently seeds canonical Space 1 (etc/os-release, sealed) and Space 2 (sunset.ppm) in one atomic CoW commit. */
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
        if (!o) return -CAP_ERR_LIMIT;
        aosb1_leaf_cid((const u8 *)os_rel, 20u, cid1);
        o->used = 1u;
        o->sid = 1u;
        o->oid = S->sp[1].next_oid;
        o->meta_len = v21_build_seed_meta(o->meta, o->oid, cid1, 256u, 0u, 1u, 3u, S->sp[1].owner, 20ull,
                                          "etc/os-release", 14u);
        if (!floor_tighten(1, o->meta)) return -CAP_ERR_QUOTA;
        S->sp[1].next_oid++;
        v21_space_advance_root(1);
        new_cids[n_new] = cid1;
        new_data[n_new] = (const u8 *)os_rel;
        new_lens[n_new] = 20u;
        n_new++;
    }
    if (!obj_by_label(2, (const u8 *)"sunset.ppm", 10u)) {
        struct afs_obj *o = obj_free_slot();
        if (!o) return -CAP_ERR_LIMIT;
        u32 ppm_len = 0;
        v21_build_sunset_ppm(ppm_buf, &ppm_len);
        aosb1_leaf_cid(ppm_buf, ppm_len, cid2);
        o->used = 1u;
        o->sid = 2u;
        o->oid = S->sp[2].next_oid;
        o->meta_len = v21_build_seed_meta(o->meta, o->oid, cid2, 32u, 1u, 0u, 31u, DOM_FILES, ppm_len,
                                          "sunset.ppm", 10u);
        if (!floor_tighten(2, o->meta)) return -CAP_ERR_QUOTA;
        S->sp[2].next_oid++;
        v21_space_advance_root(2);
        new_cids[n_new] = cid2;
        new_data[n_new] = ppm_buf;
        new_lens[n_new] = ppm_len;
        n_new++;
    }
    if (n_new == 0u) return 1;
    if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_BEGIN, CAP32_SPACES_ALL, 0) != 0) return -CAP_ERR_STATE;
    u16 rc = v21_publish_state(n_new, new_cids, new_data, new_lens);
    if (rc != CAP_ERR_OK) {
        if (!recovering) store_halt();
        return -(int)rc;
    }
    if (!recovering && sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, CAP32_SPACES_ALL, g_sb_seq) != 0) {
        store_halt();
        return -CAP_ERR_DEV_FAULT;
    }
    return 1;
}

/* Receives the reusable REGION3-scoped KeystoreCap minted by init (dom = 2) before mount and SYS_SVC_READY. */
static void v21_wait_attach_keystore(void) {
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 msg = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (msg < 0) continue;
        if (((u64)msg & IPC_MSG_IS_REPLY) != 0) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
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
        const struct cap_ipc_env *env = (const struct cap_ipc_env *)pg;
        const u8 *pl = pg + 72;
        u64 op_id = env->arg3;
        if (src_dom != DOM_INIT || op != OP_FS_ATTACH_KEYSTORE) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            (void)send_env_reply(rtok, op, CAP_ERR_PERM, OUTCOME_CLEAN_NONE, op_id, 0, 0, 0, 0);
            continue;
        }
        int ok = (mflags == 0u && plen == 8u && env->magic == CAP_IPC_MAGIC_LE && env->version == 1u &&
                  env->opcode == op && env->err_code == 0u && env->flags == 0u && env->reserved2 == 0u &&
                  env->cap32_handle == 0ull && env->arg0 == 0ull && env->arg1 == 0ull && env->arg2 == 0ull &&
                  env->src_dom_id == DOM_INIT && env->src_dom_gen == sgen);
        for (u32 i = 80u; ok && i < 4096u; ++i)
            if (pg[i] != 0u) ok = 0;
        u64 ks_cap = ok ? u_g64(pl, 0) : 0ull;
        if (!ok || ks_cap == 0ull) {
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

/* Replays all n_live encrypted AOSKBLK1 blocks from the authenticated AOSKSB01 manifest into S->blobs and G_CKPT,
 * verifying AOSK membership, AOSLOG1 framing, afs_blob_check, AOSB1 CIDs and canonical apply_checkpoint. */
static int v21_replay_manifest_blocks(u32 n_live, const u32 dir_bseq[V21_MAX_LIVE_BLKS],
                                      const u32 dir_lba[V21_MAX_LIVE_BLKS], const u64 dir_bgen[V21_MAX_LIVE_BLKS],
                                      const u32 dir_wctr[V21_MAX_LIVE_BLKS], const u8 dir_tag[V21_MAX_LIVE_BLKS][16],
                                      const u64 sb_sp_gen[4], const u64 sb_sp_next[4], const u8 sb_sp_root[4][32]) {
    u8 *kb = (u8 *)(uintptr_t)KS_BUF_VA;
    u64 outc = 0;
    u64 ckpt_id = 0;
    u32 ckpt_pt = 0, ckpt_last_len = 0;
    u8 ckpt_seen[V21_MAX_CKPT_PARTS];
    u_memset(ckpt_seen, 0, sizeof ckpt_seen);

    for (u32 i = 0; i < n_live; ++i) {
        if (!blk_read_4k(dir_lba[i], g_blk_buf) || !u_memeq(g_blk_buf, "AOSKBLK1", 8)) return 0;
        if (!u_memeq(g_blk_buf + 0x30, dir_tag[i], 16u)) return 0;
        u_memcpy(kb, g_blk_buf, 4096);
        if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) return 0;
        u64 ob_fgen = u_g64(kb, 0), ob_bgen = u_g64(kb, 8);
        u32 ob_bseq = u_g32(kb, 16), ob_wctr = u_g32(kb, 20), ob_plen = u_g32(kb, 24);
        u16 ob_fl = u_g16(kb, 28);
        if (ob_fgen != dir_bgen[i] || ob_bseq != dir_bseq[i] || ob_bgen != dir_bgen[i] || ob_wctr != dir_wctr[i] ||
            ob_fl != 0u || ob_plen > 4032u)
            return 0;
        const u8 *pt = kb + 32;
        if (ob_plen >= 32u && u_memeq(pt, "AOSL", 4)) {
            u32 fl = v21_check_sector_frames(pt, ob_plen);
            if (fl < 32u) return 0;
            u8 rt = pt[5];
            u16 fl_bits = u_g16(pt, 6);
            u64 fseq = u_g64(pt, 8);
            u64 fsid = u_g64(pt, 16);
            u32 fplen = u_g32(pt, 24);
            const u8 *pl = pt + 28;
            if (rt == 1u) {
                if (fl_bits != 0u || fsid != 0ull || fseq == 0ull || fseq > g_durable_seq) return 0;
                i64 bl = afs_blob_check(pl, (i64)fplen);
                u8 got[32];
                if (bl < 0) return 0;
                aosb1_leaf_cid(pl + 37, (size_t)bl, got);
                if (!u_memeq(got, pl, 32) || blob_find(pl) != 0 || S->blob_n >= V21_MAX_LIVE_BLKS) return 0;
                u32 bidx = S->blob_n;
                if (!blob_index(pl, bidx, (u32)bl)) return 0;
                g_v21_blob_blk[bidx].used = 1u;
                g_v21_blob_blk[bidx].lba = (u8)dir_lba[i];
                g_v21_blob_blk[bidx].bseq = dir_bseq[i];
                g_v21_blob_blk[bidx].wctr = dir_wctr[i];
                g_v21_blob_blk[bidx].bgen = dir_bgen[i];
                u_memcpy(g_v21_blob_blk[bidx].tag, dir_tag[i], 16u);
            } else if (rt == 4u) {
                if (fplen < 16u || g_v21_ckpt_n >= V21_MAX_CKPT_PARTS || fsid != 0ull || (fl_bits & ~2u) != 0u ||
                    fseq == 0ull || fseq > g_durable_seq)
                    return 0;
                u64 id = u_g64(pl, 0);
                u32 pi = u_g32(pl, 8), pt_cnt = u_g32(pl, 12);
                u32 slen = fplen - 16u;
                if (pt_cnt < 1u || pt_cnt > V21_MAX_CKPT_PARTS || pi >= pt_cnt || ckpt_seen[pi] || id != g_sb_seq)
                    return 0;
                if (((fl_bits & 2u) != 0u) != (pi + 1u == pt_cnt)) return 0;
                if (ckpt_pt == 0u) {
                    ckpt_id = id;
                    ckpt_pt = pt_cnt;
                } else if (id != ckpt_id || pt_cnt != ckpt_pt) {
                    return 0;
                }
                if (pi + 1u < pt_cnt && slen != V21_CKPT_PART_MAX) return 0;
                if (slen == 0u || slen > V21_CKPT_PART_MAX ||
                    (size_t)pi * V21_CKPT_PART_MAX + slen > AFS_CKPT_MAX)
                    return 0;
                u_memcpy(G_CKPT + (size_t)pi * V21_CKPT_PART_MAX, pl + 16, slen);
                ckpt_seen[pi] = 1u;
                if (pi + 1u == pt_cnt) {
                    ckpt_last_len = slen;
                    g_ckpt_seq = fseq;
                }
                struct v21_blk_ref *cr = &g_v21_ckpt_blk[g_v21_ckpt_n++];
                cr->used = 1u;
                cr->lba = (u8)dir_lba[i];
                cr->bseq = dir_bseq[i];
                cr->wctr = dir_wctr[i];
                cr->bgen = dir_bgen[i];
                u_memcpy(cr->tag, dir_tag[i], 16u);
            } else {
                return 0;
            }
        } else if (ob_plen >= 16u && u_memeq(pt, "AOSKBLB2", 8)) {
            u32 bl = u_g32(pt, 8), crc = u_g32(pt, 12);
            if (bl < 3964u || bl > AFS_SP3_WRITE_MAX || 16u + bl != ob_plen || fs_crc32c(pt + 16, bl) != crc) return 0;
            u8 got[32];
            aosb1_leaf_cid(pt + 16, bl, got);
            if (blob_find(got) != 0 || S->blob_n >= V21_MAX_LIVE_BLKS) return 0;
            u32 bidx = S->blob_n;
            if (!blob_index(got, bidx, bl)) return 0;
            g_v21_blob_blk[bidx].used = 1u;
            g_v21_blob_blk[bidx].lba = (u8)dir_lba[i];
            g_v21_blob_blk[bidx].bseq = dir_bseq[i];
            g_v21_blob_blk[bidx].wctr = dir_wctr[i];
            g_v21_blob_blk[bidx].bgen = dir_bgen[i];
            u_memcpy(g_v21_blob_blk[bidx].tag, dir_tag[i], 16u);
        } else {
            return 0;
        }
    }
    if (ckpt_pt == 0u || ckpt_last_len == 0u) return 0;
    for (u32 pi = 0; pi < ckpt_pt; ++pi)
        if (!ckpt_seen[pi]) return 0;
    size_t ckpt_total = (size_t)(ckpt_pt - 1u) * V21_CKPT_PART_MAX + ckpt_last_len;
    if (!apply_checkpoint(G_CKPT, ckpt_total)) return 0;
    for (u32 sid = 1u; sid <= 3u; ++sid) {
        if (S->sp[sid].gen != sb_sp_gen[sid] || S->sp[sid].next_oid != sb_sp_next[sid] ||
            !u_memeq(S->sp[sid].root, sb_sp_root[sid], 32))
            return 0;
    }
    return 1;
}

/* Mounts V2.1 encrypted Region 3: downgrade check, RECONCILE, GENESIS/gen-1 recovery or AOSKSB01+block replay,
 * idempotent seeding, signed AOSP1/AOSBS1 policy verification and Space-3 index rebuild. */
static int v21_mount_region3(int recovering) {
    /* Use heap G_FRAME (16 KiB) for blocks 0..2 to keep cap_files.elf BSS compact. */
    u8 *blk0 = G_FRAME, *blk1 = G_FRAME + 4096, *blk2 = G_FRAME + 8192;
    if (!blk_read_4k(0u, blk0) || !blk_read_4k(1u, blk1) || !blk_read_4k(2u, blk2)) return 0;
    if (v21_blk_has_plaintext_sig(blk0) || v21_blk_has_plaintext_sig(blk1) || v21_blk_has_plaintext_sig(blk2))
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
        if (!v21_blk_is_blank(blk0) || !v21_blk_is_blank(blk1)) return 0;
        u_memset(kb, 0, 48);
        if (v21_ks_call(KS_OP_AOSK_GENESIS, KS_BUF_VA, 48, &outc) != 0 || outc != BOOT_OK || u_g64(kb, 0) != 1ull)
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
    if (!u_memeq(sb_raw, "AOSKBLK1", 8)) return 0;
    u8 sb_got_root[32];
    fs_sha256(sb_raw, 4096, sb_got_root);
    if (!u_memeq(sb_got_root, cur_root, 32u)) return 0;
    u_memcpy(kb, sb_raw, 4096);
    if (v21_ks_call(KS_OP_AOSK_UNSEAL_BLOCK, KS_BUF_VA, 4096, &outc) != 0 || outc != BOOT_OK) return 0;
    u64 fgen = u_g64(kb, 0);
    u64 ob_bgen = u_g64(kb, 8);
    u32 bseq = u_g32(kb, 16), plen = u_g32(kb, 24);
    u16 ob_fl = u_g16(kb, 28);
    const u8 *sb = kb + 32;
    if (fgen != cur_gen || ob_bgen != cur_gen || bseq != 0u || ob_fl != 1u || plen != 1192u ||
        !u_memeq(sb, "AOSKSB01", 8) || u_g64(sb, 8) != cur_gen)
        return 0;
    g_aosk_cur_gen = cur_gen;
    g_sb_seq = u_g64(sb, 16);
    g_durable_seq = u_g64(sb, 24);
    u32 mlba = u_g32(sb, 32);
    u32 n_live = u_g32(sb, 36);
    if (mlba < 3u || mlba >= 256u || n_live > V21_MAX_LIVE_BLKS) return 0;
    u64 sb_sp_gen[4], sb_sp_next[4];
    u8 sb_sp_root[4][32];
    for (u32 s = 0; s < 4u; ++s) {
        sb_sp_gen[s] = u_g64(sb, 40u + s * 8u);
        sb_sp_next[s] = u_g64(sb, 72u + s * 8u);
        u_memcpy(sb_sp_root[s], sb + 104u + s * 32u, 32);
    }
    u32 dir_bseq[V21_MAX_LIVE_BLKS], dir_lba[V21_MAX_LIVE_BLKS], dir_wctr[V21_MAX_LIVE_BLKS];
    u64 dir_bgen[V21_MAX_LIVE_BLKS];
    u8 dir_tag[V21_MAX_LIVE_BLKS][16];
    u64 seen_bseq[4] = {0, 0, 0, 0};
    u64 seen_lba[4] = {0x7ull, 0, 0, 0};
    seen_lba[mlba >> 6] |= 1ull << (mlba & 63u);
    u32 max_bseq = 0u;
    for (u32 i = 0; i < n_live; ++i) {
        u32 off = 232u + i * 40u;
        dir_bseq[i] = u_g32(sb, off + 0u);
        dir_lba[i] = u_g32(sb, off + 4u);
        dir_bgen[i] = u_g64(sb, off + 8u);
        dir_wctr[i] = u_g32(sb, off + 16u);
        u32 rsv = u_g32(sb, off + 20u);
        u_memcpy(dir_tag[i], sb + off + 24u, 16u);
        if (rsv != 0u || dir_bseq[i] < 1u || dir_bseq[i] >= 255u || dir_lba[i] < 3u || dir_lba[i] >= 240u ||
            dir_bgen[i] < 1ull || dir_bgen[i] > cur_gen)
            return 0;
        u64 bbit = 1ull << (dir_bseq[i] & 63u);
        u64 lbit = 1ull << (dir_lba[i] & 63u);
        if ((seen_bseq[dir_bseq[i] >> 6] & bbit) != 0ull || (seen_lba[dir_lba[i] >> 6] & lbit) != 0ull) return 0;
        seen_bseq[dir_bseq[i] >> 6] |= bbit;
        seen_lba[dir_lba[i] >> 6] |= lbit;
        if (dir_bseq[i] > max_bseq) max_bseq = dir_bseq[i];
    }
    g_aosk_next_bseq = (max_bseq >= 254u) ? 1u : (max_bseq + 1u);

    if (!v21_replay_manifest_blocks(n_live, dir_bseq, dir_lba, dir_bgen, dir_wctr, dir_tag, sb_sp_gen, sb_sp_next,
                                    sb_sp_root))
        return 0;
    int sr = v21_ensure_seed_objects(recovering);
    return sr == 1 ? (verify_policy_view() && rebuild_sp3_index()) : sr;
}
