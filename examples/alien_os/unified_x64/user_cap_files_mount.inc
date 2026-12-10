/* AlienOS Capstone ring-3 AlienFS service: canonical dual-mirror AOSB scan and bounded AOSLOG1 replay.
 * Included only by user_cap_files.c. Any Row-1/Row-4 scan, malformed frame, broken root chain, unsupported record
 * or policy mismatch fails the mount before a single Region-3 write. */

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

static int sb_geometry_ok(const u8 *p) {
    u64 seq = u_g64(p, 8), dseq = u_g64(p, 16), cseq = u_g64(p, 24), ls = u_g64(p, 32), rc = u_g64(p, 40);
    u64 rh = u_g64(p, 48), rt = u_g64(p, 56);
    u32 eb = u_g32(p, 64), ke = u_g32(p, 68), mrp = u_g32(p, 88), pu = u_g32(p, 92);
    u16 fl = u_g16(p, 6);
    u64 min_rc = 4ull * (32ull + mrp) + 4ull * eb;
    if (min_rc < 16ull * eb) min_rc = 16ull * eb;
    return eb == 4096u && pu == 512u && mrp == 16384u && fl <= 7u && seq >= 1 && ls >= 4ull * eb && (ls % eb) == 0 &&
           rc >= min_rc && (rc % eb) == 0 && ls + rc <= R3_TOTAL_BYTES && rh >= ls && rh < ls + rc && (rh % pu) == 0 &&
           rt >= ls && rt < ls + rc && (rt % pu) == 0 && cseq <= dseq && (dseq != 0 || rh == rt) && ke >= 1;
}

/* classify-sb-slot over one 512 B stride. */
static int classify_slot(const u8 *p) {
    int blank = 1;
    for (u32 i = 0; i < 512u; ++i)
        if (p[i] != 0xff) {
            blank = 0;
            break;
        }
    if (blank) return SB_BLANK;
    if (!u_memeq(p, "AOSB", 4) || u_g16(p, 4) != 1u || fs_crc32c(p, 96) != u_g32(p, 96)) return SB_TORN;
    for (u32 o = 8; o < 64; o += 8)
        if (p[o + 7] != 0 || p[o + 6] >= 16) return SB_INVALID;
    return sb_geometry_ok(p) ? SB_VALID : SB_INVALID;
}

static void scan_block(const u8 *blk, struct sb_scan *r) {
    u_memset(r, 0, sizeof *r);
    r->v_idx = -1;
    r->hi_nb = -1;
    for (u32 s = 0; s < 8u; ++s) {
        const u8 *p = blk + s * 512u;
        int k = classify_slot(p);
        if (k == SB_BLANK) continue;
        r->hi_nb = s;
        if (k == SB_INVALID) {
            r->has_inv = 1;
        } else if (k == SB_TORN) {
            r->any_torn = 1;
        } else {
            u64 sq = u_g64(p, 8);
            if (sq > r->max_seq) {
                r->max_seq = sq;
                r->v_idx = s;
                r->conflict = 0;
                u_memcpy(r->raw, p, 100);
            } else if (sq == r->max_seq) {
                r->v_idx = s;
                if (!u_memeq(p, r->raw, 100)) r->conflict = 1;
            }
        }
    }
    for (u32 s = 0; s < 8u; ++s)
        if ((i64)s > r->v_idx && classify_slot(blk + s * 512u) == SB_TORN) r->torn_after = 1;
}

/* os-fs-scan-superblocks row table: returns 2 (clean), 3 (repair; *repair_blk = deficient mirror) or 0 (refuse).
 * Row 2 with exactly one trailing-torn mirror sets *repair_blk to that mirror and *same_gen = 1: Section 1.2's
 * same-generation repair rewrites the selected N there before readiness, so one later cut cannot strand both mirrors
 * torn at N (Row 4). */
static int scan_superblocks(u8 sb[100], int *repair_blk, int *same_gen) {
    static struct sb_scan b0, b1;
    *repair_blk = -1;
    *same_gen = 0;
    if (!blk_read_4k(0, g_blk_buf)) return 0;
    /* V2.1 Section 1.2 downgrade protection: V1 files refuses encrypted AOSKBLK1 Region 3 (CAP_ERR_CORRUPT). */
    if (u_memeq(g_blk_buf, "AOSKBLK1", 8)) {
        g_v1_saw_aosk = 1;
        return 0;
    }
    scan_block(g_blk_buf, &b0);
    if (!blk_read_4k(1, g_blk_buf)) return 0;
    if (u_memeq(g_blk_buf, "AOSKBLK1", 8)) {
        g_v1_saw_aosk = 1;
        return 0;
    }
    scan_block(g_blk_buf, &b1);
    g_sb_next[0] = (u32)(b0.hi_nb + 1);
    g_sb_next[1] = (u32)(b1.hi_nb + 1);
    u64 n = b0.max_seq >= b1.max_seq ? b0.max_seq : b1.max_seq;
    if (b0.has_inv || b1.has_inv || n == 0) return 0;
    int all_id;
    if (b0.max_seq == n && b1.max_seq == n)
        all_id = !b0.conflict && !b1.conflict && u_memeq(b0.raw, b1.raw, 100);
    else if (b0.max_seq == n)
        all_id = !b0.conflict;
    else
        all_id = !b1.conflict;
    if (b0.max_seq == n && b1.max_seq == n && all_id && !(b0.torn_after && b1.torn_after)) {
        u_memcpy(sb, b0.raw, 100);
        if (b0.torn_after != b1.torn_after) {
            *repair_blk = b0.torn_after ? 0 : 1;
            *same_gen = 1;
        }
        return 2;
    }
    if (b0.max_seq == n && b1.max_seq < n && all_id && !b0.torn_after) {
        u_memcpy(sb, b0.raw, 100);
        *repair_blk = 1;
        return 3;
    }
    if (b1.max_seq == n && b0.max_seq < n && all_id && !b1.torn_after) {
        u_memcpy(sb, b1.raw, 100);
        *repair_blk = 0;
        return 3;
    }
    return 0;
}

/* ---- Record application ---- */
static int apply_space_create(u64 sid, const u8 *pl, u32 plen) {
    if (sid < 1 || sid > 3 || plen < 53u || S->sp[sid].present) return 0;
    for (u64 k = sid + 1; k <= 3; ++k)
        if (S->sp[k].present) return 0;
    u16 nl = u_g16(pl, 51);
    if (51u + 2u + nl != plen || nl > 63u || pl[9] != 0 || pl[10] != 0 || pl[11] != 0) return 0;
    struct afs_space *sp = &S->sp[sid];
    u_memset(sp, 0, sizeof *sp);
    sp->present = 1;
    sp->owner = u_g64(pl, 0);
    sp->min_cls = pl[8];
    sp->root_ops = u_g16(pl, 12);
    sp->root_types = u_g16(pl, 14);
    sp->root_sinks = u_g16(pl, 16);
    sp->root_meta = pl[18];
    sp->root_max_cls = pl[19];
    sp->remint = pl[20];
    sp->max_bytes = u_g64(pl, 21);
    sp->max_snap_bytes = u_g64(pl, 29);
    sp->max_objs = u_g32(pl, 37);
    sp->max_snaps = u_g16(pl, 41);
    sp->max_ckpt = u_g32(pl, 43);
    sp->chunk = u_g32(pl, 47);
    sp->name_len = (u8)nl;
    u_memcpy(sp->name, pl + 53, nl);
    sp->gen = 0;
    sp->soq = 0;
    sp->next_oid = 1;
    sp->obj_epoch = 1;
    u8 ec[32], z[32];
    empty_trie_cid(ec);
    u_memset(z, 0, 32);
    space_root_cid(sid, 0, z, ec, sp->root);
    if (sp->owner < 1 || sp->min_cls > 3 || sp->chunk != 4096u || sp->max_snaps > 4u || sp->max_objs > 240u) return 0;
    return 1;
}

/* Applies one PUT (inline or BLOB-backed) of a 2:COMMIT to the live Space; *p advances past the op. */
static int apply_put(u64 sid, const u8 *pl, u32 plen, size_t *p, u64 rec_off, u64 prev_noid) {
    i64 ml = afs_meta_check(pl, plen, (i64)*p);
    if (ml < 0 || ml > (i64)AFS_MAX_META || *p + (size_t)ml >= plen) return 0;
    if (sid == 3 && ml > (i64)AFS_SP3_META) return 0; /* snapshot entries stay bounded */
    const u8 *meta = pl + *p;
    if (sid == 3 && u_g16(meta, OM_LLEN) > 63u) return 0; /* the profile's 1..63 B Space-3 label limit */
    u64 oid = u_g64(meta, OM_OID), size = u_g64(meta, OM_SIZE);
    size_t q = *p + (size_t)ml;
    u8 hi = pl[q++];
    if (hi == 1u) {
        if (q + 2 > plen) return 0;
        u16 il = u_g16(pl, q);
        q += 2;
        if (il > 4096u || q + il > plen || il != size) return 0;
        u8 got[32];
        aosb1_leaf_cid(pl + q, il, got);
        if (!u_memeq(got, meta + OM_CID, 32) || !blob_index(meta + OM_CID, rec_off + 28u + q, il)) return 0;
        q += il;
    } else if (hi != 0u) {
        return 0;
    } else if (size > 0) {
        struct afs_blob *b = blob_find(meta + OM_CID);
        if (!b || b->len != size) return 0;
    } else {
        u8 got[32];
        aosb1_leaf_cid(meta, 0, got);
        if (!u_memeq(got, meta + OM_CID, 32)) return 0;
    }
    if (size > 4096u) return 0;
    struct afs_obj *o = obj_by_id(sid, oid);
    if (o && o->meta[OM_SEALED]) return 0;
    if (!o && oid < prev_noid) return 0; /* object IDs are never reused */
    if (!floor_admits(sid, meta) || !floor_tighten(sid, meta)) return 0;
    if (!o) o = obj_free_slot();
    if (!o) return 0;
    o->used = 1;
    o->sid = (u8)sid;
    o->oid = oid;
    o->meta_len = (u16)ml;
    u_memcpy(o->meta, meta, (size_t)ml);
    *p = q;
    return 1;
}

/* Labels stay unique per owner scope within Space sid. */
static int labels_unique(u64 sid) {
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        for (u32 j = i + 1; S->objs[i].used && S->objs[i].sid == sid && j < AFS_MAX_OBJS; ++j) {
            struct afs_obj *a = &S->objs[i], *b = &S->objs[j];
            u16 la = u_g16(a->meta, OM_LLEN);
            if (b->used && b->sid == sid && la && la == u_g16(b->meta, OM_LLEN) &&
                u_g64(a->meta, OM_OWNER) == u_g64(b->meta, OM_OWNER) &&
                u_memeq(a->meta + OM_LABEL, b->meta + OM_LABEL, la))
                return 0;
        }
    return 1;
}

/* Whole-object content of a meta is reachable: empty-leaf CID for size 0, else an indexed single-leaf blob of exactly
 * that length. */
static int content_reachable(const u8 *meta) {
    u64 size = u_g64(meta, OM_SIZE);
    if (size > 4096u) return 0;
    if (size == 0) {
        u8 got[32];
        aosb1_leaf_cid(meta, 0, got);
        return u_memeq(got, meta + OM_CID, 32);
    }
    struct afs_blob *b = blob_find(meta + OM_CID);
    return b && b->len == size;
}

static int apply_commit(u64 sid, const u8 *pl, u32 plen, u64 rec_off) {
    struct afs_space *sp = &S->sp[sid];
    if (sid < 1 || sid > 3 || !sp->present || plen < 102u) return 0;
    u64 sgen = u_g64(pl, 0), noid = u_g64(pl, 72), oep = u_g64(pl, 80), lsoq = u_g64(pl, 90);
    u8 mcls = pl[88], syne = pl[89];
    u32 ops = u_g32(pl, 98);
    if (sgen != sp->gen + 1 || !u_memeq(pl + 8, sp->root, 32) || lsoq != sp->soq || syne != 0 || mcls > 3) return 0;
    if (noid < sp->next_oid || oep < sp->obj_epoch || mcls < sp->min_cls || noid > 4503599627370495ull) return 0;
    u64 prev_noid = sp->next_oid;
    size_t p = 102;
    for (u32 i = 0; i < ops; ++i) {
        if (p >= plen) return 0;
        u8 tag = pl[p++];
        if (tag == 1u) {
            if (p + 8 > plen || u_g64(pl, p) >= noid) return 0;
            if (!apply_put(sid, pl, plen, &p, rec_off, prev_noid)) return 0;
        } else if (tag == 2u) {
            if (p + 8 > plen) return 0;
            u64 doid = u_g64(pl, p);
            p += 8;
            if (doid < 1 || doid >= noid) return 0;
            struct afs_obj *o = obj_by_id(sid, doid);
            if (o && o->meta[OM_SEALED]) return 0;
            if (o) o->used = 0;
            struct afs_floor *f = floor_get(sid, doid);
            if (f && !oid_in_snaps(sid, doid)) f->used = 0;
        } else {
            return 0;
        }
    }
    if (p + 8 != plen || u_g32(pl, p) != 0 || u_g32(pl, p + 4) != 0) return 0; /* no fences, no sync deltas */
    u8 ents[32], root[32];
    entries_root(sid, 0, 0, 0, ents);
    space_root_cid(sid, sgen, pl + 8, ents, root);
    if (!u_memeq(root, pl + 40, 32) || !labels_unique(sid)) return 0;
    u_memcpy(sp->prev_root, pl + 8, 32);
    u_memcpy(sp->root, pl + 40, 32);
    sp->gen = sgen;
    sp->next_oid = noid;
    sp->obj_epoch = oep;
    sp->min_cls = mcls;
    return 1;
}

static int apply_snap_op(u64 sid, const u8 *pl, u32 plen) {
    struct afs_space *sp = &S->sp[sid];
    if (sid != 3 || !sp->present || plen < 59u) return 0;
    u8 op = pl[0];
    u64 snid = u_g64(pl, 1), soq = u_g64(pl, 9), sgen = u_g64(pl, 17);
    u16 nl = u_g16(pl, 57);
    if (57u + 2u + nl != plen || nl > 63u || snid < 1 || soq != sp->soq + 1) return 0;
    if (sgen != sp->gen || !u_memeq(pl + 25, sp->root, 32)) return 0;
    if (op == 1u) {
        /* Same name grammar and uniqueness as the RPC and checkpoint paths, so replay never admits a state the
         * service would refuse to reopen after compaction. */
        if (snid != soq || snap_by_id(snid) || afs_name_ok(pl + 59, nl) != 1 || snap_by_name(pl + 59, nl)) return 0;
        struct afs_snap *sn = 0;
        for (u32 s = 0; s < AFS_MAX_SNAPS && !sn; ++s)
            if (!S->snaps[s].used) sn = &S->snaps[s];
        if (!sn) return 0;
        u_memset(sn, 0, sizeof *sn);
        u64 last = 0;
        for (;;) {
            struct afs_obj *best = 0;
            for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
                struct afs_obj *o = &S->objs[i];
                if (o->used && o->sid == sid && o->oid > last && (!best || o->oid < best->oid)) best = o;
            }
            if (!best) break;
            if (sn->n >= AFS_SNAP_ENTS || best->meta_len > AFS_SP3_META) return 0;
            u_memcpy(sn->metas[sn->n], best->meta, best->meta_len);
            sn->mlen[sn->n++] = best->meta_len;
            last = best->oid;
        }
        sn->used = 1;
        sn->snap_id = snid;
        sn->space_gen = sgen;
        u_memcpy(sn->root, sp->root, 32);
        sn->name_len = (u8)nl;
        u_memcpy(sn->name, pl + 59, nl);
    } else if (op == 2u) {
        struct afs_snap *sn = snap_by_id(snid);
        if (!sn || snid >= soq || (nl != 0 && (nl != sn->name_len || !u_memeq(pl + 59, sn->name, nl)))) return 0;
        sn->used = 0;
        floor_prune(sid);
    } else {
        return 0;
    }
    sp->soq = soq;
    return 1;
}

/* Canonical entries root of a snapshot's retained entry set (the same ordered ObjectMeta hash trie as a live root). */
static void snap_entries_root(const struct afs_snap *sn, u8 out[32]) {
    for (u32 k = 0; k < sn->n; ++k) {
        g_rx_oid[k] = u_g64(sn->metas[k], OM_OID);
        meta_hash(sn->metas[k], sn->mlen[k], g_rx_hash[k]);
    }
    radix16(0, sn->n, 0, out); /* entries are validated strictly ascending */
}

/* Snapshot root consistency against the decoded Space (the historical-root rule of docs/ALIEN-FS-HW-STORAGE-DESIGN.md).
 * A root names exactly one Space generation. A snapshot of the live generation must carry the live root and exactly
 * the live entry set; one of the previous generation must carry the live prev_root. An older root cannot be
 * recomputed from a Checkpoint (AOSR1 chains it to a prev_root the Checkpoint does not keep), so it is checked only
 * relationally here and by snaps_pairwise_consistent; Files never discloses it or derives authority from it. */
static int snap_root_consistent(u64 sid, const struct afs_space *sp, const struct afs_snap *sn) {
    if (sn->space_gen == sp->gen) {
        if (!u_memeq(sn->root, sp->root, 32) || sn->n != space_obj_count(sid)) return 0;
        for (u32 k = 0; k < sn->n; ++k) {
            const struct afs_obj *o = obj_by_id(sid, u_g64(sn->metas[k], OM_OID));
            if (!o || o->meta_len != sn->mlen[k] || !u_memeq(o->meta, sn->metas[k], sn->mlen[k])) return 0;
        }
        return 1;
    }
    if (sn->space_gen == 0) {
        if (sn->n != 0) return 0;
        u8 ec[32], z[32], g0[32];
        empty_trie_cid(ec);
        u_memset(z, 0, 32);
        space_root_cid(sid, 0, z, ec, g0);
        return u_memeq(sn->root, g0, 32) && !u_memeq(sn->root, sp->root, 32) &&
               (sp->gen == 1 ? u_memeq(sn->root, sp->prev_root, 32) : !u_memeq(sn->root, sp->prev_root, 32));
    }
    if (u_memeq(sn->root, sp->root, 32)) return 0;
    if (sn->space_gen + 1 == sp->gen) return u_memeq(sn->root, sp->prev_root, 32);
    return !u_memeq(sn->root, sp->prev_root, 32);
}

/* Pairwise snapshot consistency: equal roots exactly when equal generations, and snapshots of one generation retain
 * the same canonical entries root (a generation has one entry set). */
static int snaps_pairwise_consistent(void) {
    static u8 er[AFS_MAX_SNAPS][32];
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        if (S->snaps[s].used) snap_entries_root(&S->snaps[s], er[s]);
    for (u32 a = 0; a < AFS_MAX_SNAPS; ++a) {
        const struct afs_snap *x = &S->snaps[a];
        if (!x->used) continue;
        for (u32 b = a + 1; b < AFS_MAX_SNAPS; ++b) {
            const struct afs_snap *y = &S->snaps[b];
            if (!y->used) continue;
            int same_gen = x->space_gen == y->space_gen;
            if (same_gen != u_memeq(x->root, y->root, 32)) return 0;
            if (same_gen && !u_memeq(er[a], er[b], 32)) return 0;
        }
    }
    return 1;
}

/* Checkpoint semantic validation of one decoded Space: Space parameters, live entries (ID below next_oid, reachable
 * content, Space-3 metadata bound, PolicyFloor dominance, unique labels) and snapshots (name grammar and uniqueness,
 * ascending entries, reachable historical content, generation and root consistent with the Space). */
static int ckpt_space_valid(u64 sid, const struct afs_space *sp) {
    if (sp->owner < 1 || sp->owner > 4503599627370495ull || sp->min_cls > 3 || sp->chunk != 4096u ||
        sp->max_snaps > AFS_MAX_SNAPS || sp->max_objs > 240u || sp->next_oid < 1 || sp->obj_epoch < 1)
        return 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
        const struct afs_obj *o = &S->objs[i];
        if (!o->used || o->sid != sid) continue;
        if (o->oid >= sp->next_oid || !content_reachable(o->meta) || !floor_admits(sid, o->meta)) return 0;
        if (sid == 3 && (o->meta_len > AFS_SP3_META || u_g16(o->meta, OM_LLEN) > 63u)) return 0;
    }
    if (!labels_unique(sid)) return 0;
    for (u32 s = 0; sid == 3 && s < AFS_MAX_SNAPS; ++s) {
        const struct afs_snap *sn = &S->snaps[s];
        if (!sn->used) continue;
        if (afs_name_ok(sn->name, sn->name_len) != 1 || sn->snap_id > sp->soq || sn->space_gen > sp->gen) return 0;
        if (!snap_root_consistent(sid, sp, sn)) return 0;
        for (u32 q = s + 1; q < AFS_MAX_SNAPS; ++q)
            if (S->snaps[q].used && S->snaps[q].name_len == sn->name_len && u_memeq(S->snaps[q].name, sn->name, sn->name_len))
                return 0;
        u64 last = 0;
        for (u32 k = 0; k < sn->n; ++k) {
            u64 eo = u_g64(sn->metas[k], OM_OID);
            if (eo <= last || eo >= sp->next_oid || u_g64(sn->metas[k], OM_SIZE) > AFS_SP3_WRITE_MAX ||
                u_g16(sn->metas[k], OM_LLEN) > 63u || !content_reachable(sn->metas[k]))
                return 0;
            last = eo;
        }
    }
    return sid != 3 || snaps_pairwise_consistent();
}

/* Decodes a reassembled canonical Checkpoint into the store image (three plaintext Spaces, no fences or peers). */
static int ckpt_space_body(u64 sid, const u8 *b, size_t off, size_t end) {
    struct afs_space *sp = &S->sp[sid];
    size_t p = off;
    if (p + 10 > end) return 0;
    u16 nl = u_g16(b, p + 8);
    size_t hl = 179u + nl;
    if (u_g64(b, p) != sid || nl > 63u || p + hl > end) return 0;
    const u8 *h = b + p + 10 + nl;
    u_memset(sp, 0, sizeof *sp);
    sp->present = 1;
    sp->name_len = (u8)nl;
    u_memcpy(sp->name, b + p + 10, nl);
    sp->owner = u_g64(h, 0);
    sp->min_cls = h[8];
    sp->chunk = u_g32(h, 9);
    sp->gen = u_g64(h, 13);
    sp->soq = u_g64(h, 21);
    sp->next_oid = u_g64(h, 29);
    sp->obj_epoch = u_g64(h, 37);
    if (u_g32(h, 45) != 0 || h[49] || h[50] || h[51] || h[52] || h[53]) return 0;
    sp->root_ops = u_g16(h, 54);
    sp->root_types = u_g16(h, 56);
    sp->root_sinks = u_g16(h, 58);
    sp->root_meta = h[60];
    sp->root_max_cls = h[61];
    sp->remint = h[62];
    u_memcpy(sp->prev_root, h + 63, 32);
    u_memcpy(sp->root, h + 95, 32);
    sp->max_bytes = u_g64(h, 127);
    u64 used = u_g64(h, 135);
    sp->max_snap_bytes = u_g64(h, 143);
    u64 sbytes = u_g64(h, 151);
    sp->max_objs = u_g32(h, 159);
    sp->max_snaps = u_g16(h, 163);
    sp->max_ckpt = u_g32(h, 165);
    p += hl;
    if (p + 4 > end) return 0;
    u32 n = u_g32(b, p);
    p += 4;
    u64 last = 0;
    for (u32 i = 0; i < n; ++i) {
        i64 ml = afs_meta_check(b, (i64)end, (i64)p);
        if (ml < 0 || ml > (i64)AFS_MAX_META || (sid == 3 && ml > (i64)AFS_SP3_META)) return 0;
        u64 oid = u_g64(b, p);
        struct afs_obj *o = obj_free_slot();
        if (!o || oid <= last) return 0;
        o->used = 1;
        o->sid = (u8)sid;
        o->oid = oid;
        o->meta_len = (u16)ml;
        u_memcpy(o->meta, b + p, (size_t)ml);
        p += (size_t)ml;
        last = oid;
    }
    if (p + 4 > end) return 0;
    n = u_g32(b, p);
    p += 4;
    last = 0;
    for (u32 i = 0; i < n; ++i) {
        struct afs_floor *f = 0;
        for (u32 k = 0; k < AFS_MAX_FLOORS && !f; ++k)
            if (!S->floors[k].used) f = &S->floors[k];
        if (!f || p + 20 > end || u_g64(b, p) <= last || b[p + 8] > 3 || b[p + 9] > 63 || b[p + 10] > 1 ||
            b[p + 11] > 1)
            return 0;
        f->used = 1;
        f->sid = (u8)sid;
        f->oid = last = u_g64(b, p);
        f->cls = b[p + 8];
        f->sinks = b[p + 9];
        f->foreign = b[p + 10];
        f->sealed = b[p + 11];
        f->pep = u_g64(b, p + 12);
        p += 20;
    }
    if (p + 4 > end) return 0;
    n = u_g32(b, p);
    p += 4;
    last = 0;
    if (n > 0 && sid != 3) return 0;
    for (u32 i = 0; i < n; ++i) {
        struct afs_snap *sn = &S->snaps[i < AFS_MAX_SNAPS ? i : 0];
        if (i >= AFS_MAX_SNAPS || p + 10 > end) return 0;
        u_memset(sn, 0, sizeof *sn);
        sn->snap_id = u_g64(b, p);
        u16 snl = u_g16(b, p + 8);
        if (sn->snap_id <= last || snl > 63u || p + 54u + snl > end) return 0;
        sn->name_len = (u8)snl;
        u_memcpy(sn->name, b + p + 10, snl);
        p += 10u + snl;
        sn->space_gen = u_g64(b, p);
        u_memcpy(sn->root, b + p + 8, 32);
        u32 en = u_g32(b, p + 40);
        p += 44;
        if (en > AFS_SNAP_ENTS) return 0;
        for (u32 k = 0; k < en; ++k) {
            i64 ml = afs_meta_check(b, (i64)end, (i64)p);
            if (ml < 0 || ml > (i64)AFS_SP3_META) return 0;
            u_memcpy(sn->metas[k], b + p, (size_t)ml);
            sn->mlen[k] = (u16)ml;
            p += (size_t)ml;
        }
        sn->n = (u16)en;
        sn->used = 1;
        last = sn->snap_id;
    }
    if (p + 8 != end || u_g32(b, p) != 0 || u_g32(b, p + 4) != 0) return 0;
    u8 ents[32], root[32];
    entries_root(sid, 0, 0, 0, ents);
    space_root_cid(sid, sp->gen, sp->prev_root, ents, root);
    return u_memeq(root, sp->root, 32) && used == space_used_bytes(sid) && sbytes == space_snap_bytes(sid) &&
           sp->soq >= last && ckpt_space_valid(sid, sp);
}

static int apply_checkpoint(const u8 *b, size_t n) {
    if (n < 16 || u_g64(b, 0) != 4ull || u_g32(b, 8) != 0 || u_g32(b, 12) != 3u) return 0;
    u_memset(S->sp, 0, sizeof S->sp);
    u_memset(S->objs, 0, sizeof S->objs);
    u_memset(S->snaps, 0, sizeof S->snaps);
    u_memset(S->floors, 0, sizeof S->floors);
    size_t p = 16;
    for (u64 sid = 1; sid <= 3; ++sid) {
        if (p + 10 > n) return 0;
        size_t hl = 179u + u_g16(b, p + 8);
        if (p + hl + 4 > n) return 0;
        u32 bl = u_g32(b, p + hl);
        size_t b0 = p + hl + 4;
        if (bl > n - b0 || bl < hl || !u_memeq(b + p, b + b0, hl)) return 0; /* body holds its header copy */
        if (!ckpt_space_body(sid, b, b0, b0 + bl)) return 0;
        p = b0 + bl;
    }
    return p == n;
}
