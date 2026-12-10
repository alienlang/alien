/* AlienOS Capstone ring-3 AlienFS service: canonical placement, D1 block writer, dual-mirror AOSB publication and
 * compaction. Included only by user_cap_files.c. Every plan is sized by a dry run of the same emitter before issue. */

struct wr {
    int dry;
    int err; /* 1 = issued failure, 2 = refused before the first submission (clean) */
    u64 pos;
    u64 seq;
    u32 nblk;
    u32 nloc;
    u8 blk[4096];
};

static u64 g_new_loc[AFS_MAX_BLOBS];

static u64 ring_end(void) { return g_log_start + g_ring_cap; }

/* Bytes of the authoritative circular interval; head == tail is empty only for a store with no committed record. */
static u64 ring_used(void) {
    if (g_ring_tail == g_ring_head) return g_durable_seq ? g_ring_cap : 0;
    if (g_ring_tail > g_ring_head) return g_ring_tail - g_ring_head;
    return g_ring_cap - (g_ring_head - g_ring_tail);
}

static int wr_put(struct wr *w, const u8 *d, size_t n) {
    while (n > 0 && !w->err) {
        u32 off = (u32)(w->pos & 4095ull);
        size_t take = 4096u - off;
        if (take > n) take = n;
        if (!w->dry) u_memcpy(w->blk + off, d, take);
        w->pos += take;
        d += take;
        n -= take;
        if ((w->pos & 4095ull) == 0) {
            if (!w->dry) {
                int r = blk_twophase_write_verify((u32)((w->pos - 4096ull) / 4096ull), w->blk);
                if (r != BLK_OK) w->err = (r == BLK_REFUSED && w->nblk == 0) ? 2 : 1;
            }
            w->nblk++;
            if (w->pos == ring_end()) w->pos = g_log_start;
        }
    }
    return !w->err;
}

/* Emits canonical zero-payload 0:PAD frames whose sizes come from the verified planner leaf. */
static int wr_pad_sizes(struct wr *w, const u8 *sizes, i64 k) {
    for (i64 i = 0; i < k && !w->err; ++i) {
        u32 sz = u_g32(sizes, (size_t)i * 4u);
        if (sz < 32u || sz > AFS_FRAME_MAX) return 0;
        if (!w->dry) {
            u_memset(G_PAD + 28, 0, sz - 32u);
            if (afs_frame_seal(G_PAD, sz, 0, 0, 0, 0) != (i64)sz) return 0;
        }
        if (!wr_put(w, G_PAD, sz)) return 0;
    }
    return 1;
}

/* Places one sealed frame with the wrap look-ahead: a frame crossing log_end or leaving 1..31 B first pads the
 * whole remaining gap and restarts at log_start; a frame ending exactly at log_end wraps without a pad. */
static int wr_frame(struct wr *w, size_t rlen) {
    static u8 sizes[64 * 4];
    i64 g = afs_wrap_need((i64)w->pos, (i64)rlen, (i64)ring_end());
    if (g < 0) return 0;
    if (g > 0) {
        i64 k = afs_pad_split(g, g_max_rec_payload, sizes, sizeof sizes);
        if (k < 0 || !wr_pad_sizes(w, sizes, k)) return 0;
        if (w->pos != g_log_start) return 0;
    }
    return wr_put(w, G_FRAME, rlen);
}

/* Phase end: exact gap to the next 4 KiB boundary (no pad at 0, one extra block for a 1..31 B gap). */
static int wr_phase_end(struct wr *w) {
    static u8 sizes[64 * 4];
    if (w->pos == g_log_start && (w->pos & 4095ull) == 0) return 1;
    i64 k = afs_pad_plan((i64)w->pos, (i64)ring_end(), 4096, g_max_rec_payload, sizes, sizeof sizes);
    if (k < 0 || !wr_pad_sizes(w, sizes, k)) return 0;
    return (w->pos & 4095ull) == 0;
}

/* Seals G_FRAME[0..32+plen) with the next sequence number (payload already at G_FRAME + 28). */
static size_t seal_frame(struct wr *w, u8 rtype, u8 flags, u64 sid, u32 plen) {
    u64 seq = w->seq + 1;
    if (!w->dry && afs_frame_seal(G_FRAME, 32 + plen, rtype, flags, (i64)seq, (i64)sid) != (i64)(32 + plen)) return 0;
    w->seq = seq;
    return 32u + plen;
}

/* ---- Superblock publication: both mirrors, D1 each, clean mirror untouched until the target verifies ---- */
static void encode_aosb(u64 sb_seq, u64 dseq, u64 cseq, u64 head, u64 tail, u8 out[100]) {
    u_memcpy(out, "AOSB", 4);
    u_p16(out, 4, 1u);
    u_p16(out, 6, (u16)g_sb_flags);
    u_p64(out, 8, sb_seq);
    u_p64(out, 16, dseq);
    u_p64(out, 24, cseq);
    u_p64(out, 32, g_log_start);
    u_p64(out, 40, g_ring_cap);
    u_p64(out, 48, head);
    u_p64(out, 56, tail);
    u_p32(out, 64, g_erase_blk);
    u_p32(out, 68, g_key_epoch);
    u_memcpy(out + 72, g_store_uuid, 16);
    u_p32(out, 88, g_max_rec_payload);
    u_p32(out, 92, g_prog_unit);
    u_p32(out, 96, fs_crc32c(out, 96));
}

/* Writes raw into mirror m: append at the next slot while two or more slots remain, else roll over to a blank block. */
static int write_mirror(u32 m, const u8 raw[100], u32 next, u32 *out_next) {
    u32 slot = next;
    if (slot >= 7u) {
        u_memset(g_blk_buf, 0xff, 4096);
        slot = 0;
    } else if (!blk_read_4k(m, g_blk_buf)) {
        return 0;
    }
    u_memset(g_blk_buf + slot * 512u, 0xff, 512);
    u_memcpy(g_blk_buf + slot * 512u, raw, 100);
    if (blk_twophase_write_verify(m, g_blk_buf) != BLK_OK) return 0;
    *out_next = slot + 1u;
    return 1;
}

static int publish_sb(u64 dseq, u64 cseq, u64 head, u64 tail) {
    u8 raw[100];
    u32 nx[2];
    encode_aosb(g_sb_seq + 1, dseq, cseq, head, tail, raw);
    if (!write_mirror(0, raw, g_sb_next[0], &nx[0])) return 0;
    if (!write_mirror(1, raw, g_sb_next[1], &nx[1])) return 0;
    g_sb_seq++;
    g_durable_seq = dseq;
    g_ckpt_seq = cseq;
    g_ring_head = head;
    g_ring_tail = tail;
    g_sb_next[0] = nx[0];
    g_sb_next[1] = nx[1];
    return 1;
}

/* Latches the kernel-owned store fence (all three Spaces odd / needs-reconcile, Files readiness revoked) and the
 * redundant guest guard. If the kernel refuses the fence notification, this generation exits: its death latches the
 * same fence, so a failed notification can never leave the store open. */
static void store_halt(void) {
    g_store_halted = 1;
    if (sys3(SYS_CAP32_OP, CAP32_OP_STORE_FENCE, 0, 0) != 0) (void)sys1(SYS_EXIT, 9);
}

/* ---- Ordinary publication: blob phase (optional) then metadata phase ---- */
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

static int emit_op(struct wr *w, const struct pubop *op, u64 *blob_off) {
    if (op->kind == 1) {
        if (!w->dry) {
            u_memcpy(G_FRAME + 28, op->blob_cid, 32);
            G_FRAME[28 + 32] = 0;
            u_p32(G_FRAME, 28 + 33, op->blob_len);
            if (op->blob_len) u_memcpy(G_FRAME + 28 + 37, op->blob, op->blob_len);
        }
        size_t fl = seal_frame(w, 1, 0, op->sid, 37u + op->blob_len);
        if (!fl) return 0;
        i64 g = afs_wrap_need((i64)w->pos, (i64)fl, (i64)ring_end());
        if (g < 0) return 0;
        *blob_off = (g > 0 ? g_log_start : w->pos) + 65u;
        if (!wr_frame(w, fl) || !wr_phase_end(w)) return 0;
    }
    if (!w->dry) u_memcpy(G_FRAME + 28, op->meta_pl, op->meta_len);
    size_t fl = seal_frame(w, op->rtype, 0, op->sid, op->meta_len);
    if (!fl || !wr_frame(w, fl)) return 0;
    return wr_phase_end(w);
}

/* Returns CAP_ERR_OK, CAP_ERR_QUOTA (clean, nothing issued), CAP_ERR_STATE (the kernel refused the first submission:
 * clean) or CAP_ERR_DEV_FAULT (issued; store halted). */
static u16 publish_op(const struct pubop *op, u64 *blob_off) {
    static struct wr w;
    u_memset(&w, 0, sizeof w);
    w.dry = 1;
    w.pos = g_ring_tail;
    w.seq = g_durable_seq;
    if (!emit_op(&w, op, blob_off)) return CAP_ERR_QUOTA;
    if (ring_used() + (u64)w.nblk * 4096ull + 4096ull > g_ring_cap) return CAP_ERR_QUOTA;
    u_memset(&w, 0, sizeof w);
    w.pos = g_ring_tail;
    w.seq = g_durable_seq;
    int ok = emit_op(&w, op, blob_off);
    if (!ok && w.err == 2) return CAP_ERR_STATE;
    if (!ok || !publish_sb(w.seq, g_ckpt_seq, g_ring_head, w.pos)) {
        store_halt();
        return CAP_ERR_DEV_FAULT;
    }
    return CAP_ERR_OK;
}

/* ---- Compaction: reachable blobs, then the canonical Checkpoint, into a run disjoint from the live interval ---- */
static const u8 *g_cmp_cids[AFS_MAX_BLOBS];
static u32 g_cmp_lens[AFS_MAX_BLOBS];

static int cmp_add(u32 *n, const u8 *cid, u64 size) {
    if (size == 0) return 1;
    for (u32 i = 0; i < *n; ++i)
        if (u_memeq(g_cmp_cids[i], cid, 32)) return 1;
    if (*n >= AFS_MAX_BLOBS || size > 4096u) return 0;
    g_cmp_cids[*n] = cid;
    g_cmp_lens[*n] = (u32)size;
    (*n)++;
    return 1;
}

static int cmp_collect(u32 *n) {
    *n = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (S->objs[i].used && !cmp_add(n, S->objs[i].meta + OM_CID, u_g64(S->objs[i].meta, OM_SIZE))) return 0;
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        for (u32 k = 0; S->snaps[s].used && k < S->snaps[s].n; ++k)
            if (!cmp_add(n, S->snaps[s].metas[k] + OM_CID, u_g64(S->snaps[s].metas[k], OM_SIZE))) return 0;
    return 1;
}

static int emit_compaction(struct wr *w, u32 nb, size_t ckpt_len, u64 *ckpt_seq) {
    for (u32 i = 0; i < nb; ++i) {
        u32 bl = g_cmp_lens[i];
        if (!w->dry) {
            u_memcpy(G_FRAME + 28, g_cmp_cids[i], 32);
            G_FRAME[28 + 32] = 0;
            u_p32(G_FRAME, 28 + 33, bl);
            if (!blob_read(g_cmp_cids[i], bl, G_FRAME + 28 + 37, 4096)) return 0;
        }
        size_t fl = seal_frame(w, 1, 0, 0, 37u + bl); /* compacted blobs are Space-neutral (canonical sid 0) */
        if (!fl) return 0;
        i64 g = afs_wrap_need((i64)w->pos, (i64)fl, (i64)ring_end());
        if (g < 0) return 0;
        g_new_loc[i] = (g > 0 ? g_log_start : w->pos) + 65u;
        if (!wr_frame(w, fl)) return 0;
    }
    if (nb > 0 && !wr_phase_end(w)) return 0;
    u32 max_sl = g_max_rec_payload - 16u;
    u32 pt = (u32)((ckpt_len + max_sl - 1) / max_sl);
    if (pt < 1) pt = 1;
    u64 ckpt_id = g_sb_seq + 1;
    for (u32 pi = 0; pi < pt; ++pi) {
        size_t o = (size_t)pi * max_sl;
        size_t n = ckpt_len - o < max_sl ? ckpt_len - o : max_sl;
        if (!w->dry) {
            u_p64(G_FRAME, 28, ckpt_id);
            u_p32(G_FRAME, 36, pi);
            u_p32(G_FRAME, 40, pt);
            u_memcpy(G_FRAME + 44, G_CKPT + o, n);
        }
        size_t fl = seal_frame(w, 4, (u8)(pi + 1 == pt ? 2 : 0), 0, (u32)(16 + n));
        if (!fl || !wr_frame(w, fl)) return 0;
    }
    *ckpt_seq = w->seq;
    return wr_phase_end(w);
}

/* Returns CAP_ERR_OK, CAP_ERR_QUOTA (no run fits; nothing issued) or CAP_ERR_DEV_FAULT (issued; halted). */
static u16 compact_store(void) {
    static struct wr w;
    u32 nb = 0;
    u64 cseq = 0;
    if (!cmp_collect(&nb)) return CAP_ERR_QUOTA;
    size_t ckpt_len = enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
    if (!ckpt_len) return CAP_ERR_QUOTA;
    u64 start = (g_ring_tail + 4095ull) & ~4095ull;
    if (start >= ring_end()) start = g_log_start;
    u64 skip = (start >= g_ring_tail) ? start - g_ring_tail : ring_end() - g_ring_tail;
    u_memset(&w, 0, sizeof w);
    w.dry = 1;
    w.pos = start;
    w.seq = g_durable_seq;
    if (!emit_compaction(&w, nb, ckpt_len, &cseq)) return CAP_ERR_QUOTA;
    if (ring_used() + skip + (u64)w.nblk * 4096ull + 4096ull > g_ring_cap) return CAP_ERR_QUOTA;
    u_memset(&w, 0, sizeof w);
    w.pos = start;
    w.seq = g_durable_seq;
    int ok = emit_compaction(&w, nb, ckpt_len, &cseq);
    if (!ok && w.err == 2) return CAP_ERR_STATE;
    if (!ok || !publish_sb(w.seq, cseq, start, w.pos)) {
        store_halt();
        return CAP_ERR_DEV_FAULT;
    }
    static struct afs_blob nbl[AFS_MAX_BLOBS];
    for (u32 i = 0; i < nb; ++i) {
        nbl[i].used = 1;
        nbl[i].len = g_cmp_lens[i];
        nbl[i].off = g_new_loc[i];
        u_memcpy(nbl[i].cid, g_cmp_cids[i], 32);
    }
    u_memset(S->blobs, 0, sizeof S->blobs);
    u_memcpy(S->blobs, nbl, sizeof(struct afs_blob) * nb);
    S->blob_n = nb;
    return CAP_ERR_OK;
}

/* Compacts first when the append would not fit the ring with reserve, the blob index nears its T1 bound or the live
 * tail is not block aligned. Compaction reserves all three Spaces in one atomic kernel BEGIN and publishes committed
 * state only; the caller rebuilds and revalidates its parent afterwards. */
static u16 maybe_compact(u32 add_blobs) {
    u64 reserve = 192ull * 4096ull; /* >= every reachable blob (<= 614 KB) plus the Checkpoint phase */
    int need = (g_ring_tail & 4095ull) != 0 || S->blob_n + add_blobs > AFS_BLOB_COMPACT ||
               ring_used() + reserve > g_ring_cap;
    if (!need) return CAP_ERR_OK;
    if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_BEGIN, CAP32_SPACES_ALL, 0ull) != 0) return CAP_ERR_STATE;
    u16 e = compact_store();
    if (e == CAP_ERR_DEV_FAULT) return e; /* store halted: the fence revoked the reservation */
    if (sys3(SYS_CAP32_OP, CAP32_OP_SPACE_MUT_END, CAP32_SPACES_ALL, e == CAP_ERR_OK ? g_sb_seq : 0ull) != 0) {
        store_halt();
        return CAP_ERR_DEV_FAULT;
    }
    return e;
}
