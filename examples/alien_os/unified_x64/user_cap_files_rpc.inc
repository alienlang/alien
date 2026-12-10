/* AlienOS Capstone ring-3 AlienFS service: RPC handlers. Included only by user_cap_files.c.
 * Every handler validates exact lengths and reserved fields first (CAP_ERR_ARG / CAP_ERR_SIZE), then Space-level
 * rights (CAP_ERR_RIGHTS), then lookup (CAP_ERR_ENOENT, also for objects outside the caller's grant scope). Errors
 * carry no payload, no metadata in arguments and no policy descriptor. Read replies carry the effective policy
 * descriptor of everything they disclose (for list and the init diagnostic: the whole visible projection). */

/* Legacy list / picker entry: effective class and policy epoch (ObjectMeta tightened by the PolicyFloor). Returns 0
 * when the 52-bit policy epoch does not fit the registry's u32 entry field (the caller refuses with CAP_ERR_LIMIT
 * rather than narrowing it). */
static u16 list_entry(u64 sid, const struct afs_obj *o, u8 *dst) {
    u64 cls, sinks, fgn, pep;
    eff_policy(sid, o->meta, &cls, &sinks, &fgn, &pep);
    if (pep > 0xffffffffull) return 0;
    u16 ll = u_g16(o->meta, OM_LLEN);
    u_p64(dst, 0, o->oid);
    u_p64(dst, 8, u_g64(o->meta, OM_REV));
    u_p64(dst, 16, u_g64(o->meta, OM_SIZE));
    u_p32(dst, 24, (u32)cls);
    u_p32(dst, 28, (u32)pep);
    u_p16(dst, 32, ll);
    u_p16(dst, 34, 0u);
    u_memcpy(dst + 36, o->meta + OM_CID, 32);
    u_memcpy(dst + 68, o->meta + OM_LABEL, ll);
    return (u16)(68u + ll);
}

/* Next object of Space sid in ascending obj_id order strictly above `after` (Space 3 through the sorted index). */
static struct afs_obj *next_obj(u64 sid, u64 after) {
    if (after == ~0ull) return 0; /* nothing is strictly above the largest ID (no wrap to the first entry) */
    if (sid == 3) {
        i64 pos = afs_idx_lower((const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_sp3_nkeys, (i64)(after + 1));
        return pos >= 0 && pos < g_sp3_nkeys ? obj_by_id(3, g_sp3_keys[pos]) : 0;
    }
    struct afs_obj *best = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
        struct afs_obj *o = &S->objs[i];
        if (o->used && o->sid == sid && o->oid > after && (!best || o->oid < best->oid)) best = o;
    }
    return best;
}

static int path_req(const struct req *r, u64 *sid, const u8 **path, u16 *plen) {
    if (r->plen < 13u) return 0;
    *sid = u_g64(r->pl, 0);
    *plen = u_g16(r->pl, 8);
    *path = r->pl + 12;
    return u_g16(r->pl, 10) == 0 && 12u + *plen == r->plen && *plen >= 1 && *plen <= 63;
}

static void h_stat_read(const struct req *r) {
    u64 sid;
    const u8 *path;
    u16 pl;
    if (!path_req(r, &sid, &path, &pl)) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (!grant_has(g, OPM_READ) || (g->sink_mask & 1u) == 0) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_obj *o = obj_by_label(sid, path, pl);
    if (!o || !obj_visible(r->src, g, sid, o->meta, OPM_READ)) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    struct fold f;
    fold_init(&f, g);
    fold_add(&f, sid, o->meta);
    if (r->op == OP_FS_STAT) {
        u8 rep[56];
        u_p64(rep, 0, o->oid);
        u_p64(rep, 8, u_g64(o->meta, OM_SIZE));
        u_p64(rep, 16, u_g64(o->meta, OM_REV));
        u_memcpy(rep + 24, o->meta + OM_CID, 32);
        u64 diag = 0;
        if (r->src == DOM_INIT && sid == 3 && pl == 8 && u_memeq(path, "boot.log", 8))
            diag = count_visible(r->src, 3, OPM_READ, &f); /* the count's projection joins the delivery fold */
        return reply_ok(r, OUTCOME_CLEAN_NONE, 56u, rep, diag, fold_desc(&f, r->op));
    }
    u64 sz = u_g64(o->meta, OM_SIZE);
    if (sz > AFS_READ_MAX) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
    if (!blob_read(o->meta + OM_CID, sz, g_rep + 4, AFS_READ_MAX))
        return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
    u_p16(g_rep, 0, (u16)sz);
    u_p16(g_rep, 2, 0u);
    reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(4u + sz), g_rep, 0, fold_desc(&f, r->op));
}

/* Builds the canonical ObjectMeta of a new Space-3 text object. */
static u16 build_meta(u8 *m, u64 oid, const u8 cid[32], u64 cls, u64 sinks, u64 fgn, u64 owner, u64 size,
                      const u8 *path, u16 plen) {
    u_memset(m, 0, AFS_MAX_META);
    u_p64(m, OM_OID, oid);
    u_memcpy(m + OM_CID, cid, 32);
    u_p16(m, OM_TYPE, 2u);
    m[OM_CLS] = (u8)cls;
    m[OM_SINKS] = (u8)sinks;
    m[OM_FOREIGN] = (u8)fgn;
    u_p64(m, OM_PEP, 1ull);
    u_p64(m, OM_OWNER, owner);
    u_p64(m, OM_SIZE, size);
    u_p64(m, OM_CMS, 1000ull);
    u_p64(m, OM_UMS, 1000ull);
    u_p64(m, OM_REV, 1ull);
    u_p16(m, OM_LLEN, plen);
    u_memcpy(m + OM_LABEL, path, plen);
    return (u16)(100u + plen);
}

/* Create: explicit class and sinks are honoured (0 sinks stays 0) and tightened canonically by the Space class floor
 * and the writer's class / foreign high-water marks and sink ceiling before any media issue. */
static void h_create(const struct req *r) {
    if (r->plen < 21u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0);
    u32 cls = u_g32(r->pl, 8), sinks = u_g32(r->pl, 12);
    u16 pl = u_g16(r->pl, 16), dl = u_g16(r->pl, 18);
    const u8 *path = r->pl + 20, *data = r->pl + 20 + pl;
    if (20u + pl + dl != r->plen || afs_label_ok(path, pl) != 1 || cls > 3 || sinks > 63)
        return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    if (dl > 1024u) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !grant_has(g, OPM_CREATE)) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_space *sp = &S->sp[3];
    u64 ecls = cls ? cls : 1u;
    if (ecls < sp->min_cls) ecls = sp->min_cls;
    if (ecls < r->prov.dom_hwm) ecls = r->prov.dom_hwm;
    u64 esinks = sinks & r->prov.dom_sinks_ceil, efgn = r->prov.dom_fhwm >= 2 ? 1u : 0u;
    if (!mutate_ok(r, g, r->src, ecls, 0, ecls, g->sink_mask, esinks, 0, efgn, OPM_CREATE, 2, sp->next_oid))
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    if (obj_by_label(3, path, pl)) return reply_err(r, CAP_ERR_EXIST, OUTCOME_CLEAN_NONE);
    if (space_obj_count(3) >= sp->max_objs) return reply_err(r, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE);
    if (sp->next_oid >= AFS_ID_MAX) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE); /* replay ceiling */
    static u8 data_copy[1024];
    u_memcpy(data_copy, data, dl);
    if (!begin_mutation(r, 1)) return;
    struct afs_obj *o = obj_free_slot();
    if (!o) return refuse_clean(r, CAP_ERR_QUOTA);
    u8 cid[32];
    aosb1_leaf_cid(data_copy, dl, cid);
    o->used = 1;
    o->sid = 3;
    o->oid = sp->next_oid;
    o->meta_len = build_meta(o->meta, o->oid, cid, ecls, esinks, efgn, r->src, dl, path, pl);
    if (!floor_tighten(3, o->meta)) return refuse_clean(r, CAP_ERR_QUOTA);
    sp->next_oid++;
    sp3_advance_root();
    struct pubop op = {dl ? 1 : 2, 2, 3, data_copy, dl, cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
    u8 rep[48];
    u_p64(rep, 0, o->oid);
    u_p64(rep, 8, 1ull);
    u_memcpy(rep + 16, cid, 32);
    run_publication(r, &op, cid, dl, o->meta, 48u, rep);
}

/* Write: preserves identity, label, owner and type; applies the canonical tightening of the live writer (class at
 * least its high-water mark, sinks within its ceiling, foreign origin sticky) and bumps the policy epoch above the
 * live / floor maximum on any tightening or content CID change (no stale CID-pinned authority survives). */
static void h_write(const struct req *r) {
    if (r->plen < 20u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0), oid = u_g64(r->pl, 8);
    u16 dl = u_g16(r->pl, 16);
    if (u_g16(r->pl, 18) != 0 || 20u + dl != r->plen || oid == 0) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    if (dl > AFS_SP3_WRITE_MAX) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !grant_has(g, OPM_WRITE)) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_obj *o = obj_by_id(3, oid);
    if (!o || !in_scope(r->src, g, 3, o->meta)) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    u64 cls, sinks, fgn, pep;
    eff_policy(3, o->meta, &cls, &sinks, &fgn, &pep);
    u64 ncls = cls, nsinks = sinks & r->prov.dom_sinks_ceil, nfgn = (fgn || r->prov.dom_fhwm >= 2) ? 1u : 0u;
    if (ncls < r->prov.dom_hwm) ncls = r->prov.dom_hwm;
    if (ncls < S->sp[3].min_cls) ncls = S->sp[3].min_cls;
    if (!mutate_ok(r, g, u_g64(o->meta, OM_OWNER), cls, o->meta[OM_SEALED], ncls, sinks, nsinks, fgn, nfgn, OPM_WRITE,
                   u_g16(o->meta, OM_TYPE), oid))
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    u64 rev = u_g64(o->meta, OM_REV) + 1;
    if (rev > 4503599627370495ull || pep >= 4503599627370495ull) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
    static u8 data_copy[AFS_SP3_WRITE_MAX];
    u_memcpy(data_copy, r->pl + 20, dl);
    if (!begin_mutation(r, 1)) return;
    o = obj_by_id(3, oid);
    u8 cid[32];
    aosb1_leaf_cid(data_copy, dl, cid);
    int tightened = ncls != o->meta[OM_CLS] || nsinks != o->meta[OM_SINKS] || nfgn != o->meta[OM_FOREIGN];
    int cid_changed = !u_memeq(o->meta + OM_CID, cid, 32);
    u_memcpy(o->meta + OM_CID, cid, 32);
    o->meta[OM_CLS] = (u8)ncls;
    o->meta[OM_SINKS] = (u8)nsinks;
    o->meta[OM_FOREIGN] = (u8)nfgn;
    u_p64(o->meta, OM_PEP, (tightened || cid_changed) ? pep + 1 : pep);
    u_p64(o->meta, OM_SIZE, dl);
    u_p64(o->meta, OM_REV, rev);
    if (!floor_tighten(3, o->meta)) return refuse_clean(r, CAP_ERR_QUOTA);
    sp3_advance_root();
    struct pubop op = {dl ? 1 : 2, 2, 3, data_copy, dl, cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
    u8 rep[40];
    u_p64(rep, 0, rev);
    u_memcpy(rep + 8, cid, 32);
    run_publication(r, &op, cid, dl, o->meta, 40u, rep);
}

static void h_delete(const struct req *r) {
    if (r->plen != 16u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0), oid = u_g64(r->pl, 8);
    if (oid == 0) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !grant_has(g, OPM_DELETE)) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_obj *o = obj_by_id(3, oid);
    if (!o || !in_scope(r->src, g, 3, o->meta)) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    u64 cls, sinks, fgn, pep;
    eff_policy(3, o->meta, &cls, &sinks, &fgn, &pep);
    if (!mutate_ok(r, g, u_g64(o->meta, OM_OWNER), cls, o->meta[OM_SEALED], cls, sinks, sinks, fgn, fgn, OPM_DELETE,
                   u_g16(o->meta, OM_TYPE), oid))
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    if (!begin_mutation(r, 0)) return;
    obj_by_id(3, oid)->used = 0;
    if (!oid_in_snaps(3, oid)) {
        struct afs_floor *f = floor_get(3, oid);
        if (f) f->used = 0;
    }
    sp3_advance_root();
    struct pubop op = {2, 2, 3, 0, 0, 0, g_commit_pl, enc_commit(0, 0, oid)};
    run_publication(r, &op, 0, 0, 0, 0, 0);
}

/* Legacy 8 B form returns the complete visible set or CAP_ERR_SIZE; the 24 B seek form pages by obj_id. The policy
 * descriptor folds the whole visible projection, not just the entries that fit. */
static void h_list(const struct req *r) {
    if (r->plen != 8u && r->plen != 24u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0);
    u64 after = r->plen == 24u ? u_g64(r->pl, 8) : 0, want = r->plen == 24u ? u_g64(r->pl, 16) : 0;
    if ((after == 0) != (want == 0)) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (!grant_has(g, OPM_READ | OPM_QUERY) || (g->sink_mask & 1u) == 0)
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    if (want != 0 && want != g_sb_seq) return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    struct fold f;
    fold_init(&f, g);
    (void)count_visible(r->src, sid, OPM_READ | OPM_QUERY, &f);
    size_t hdr = r->plen == 24u ? 24u : 8u, p = hdr;
    u32 cnt = 0;
    u64 last = after, next = 0;
    for (struct afs_obj *o = next_obj(sid, after); o; o = next_obj(sid, o->oid)) {
        if (!obj_visible(r->src, g, sid, o->meta, OPM_READ | OPM_QUERY)) continue;
        size_t esz = 68u + u_g16(o->meta, OM_LLEN);
        if (p + esz > 4024u) {
            if (r->plen == 8u) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
            next = last;
            break;
        }
        u16 el = list_entry(sid, o, g_rep + p);
        if (!el) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
        p += el;
        last = o->oid;
        cnt++;
    }
    if (r->plen == 8u) {
        u_p32(g_rep, 0, cnt);
        u_p32(g_rep, 4, 0u);
    } else {
        u_p64(g_rep, 0, g_sb_seq);
        u_p64(g_rep, 8, next);
        u_p32(g_rep, 16, cnt);
        u_p32(g_rep, 20, 0u);
    }
    reply_ok(r, OUTCOME_CLEAN_NONE, (u16)p, g_rep, 0, fold_desc(&f, r->op));
}

static void h_snap_create(const struct req *r) {
    if (r->plen < 13u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0);
    u16 nl = u_g16(r->pl, 8);
    const u8 *nm = r->pl + 12;
    if (u_g16(r->pl, 10) != 0 || 12u + nl != r->plen || afs_name_ok(nm, nl) != 1)
        return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_SNAPSHOT, 0, 0))
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        if (S->snaps[s].used && S->snaps[s].name_len == nl && u_memeq(S->snaps[s].name, nm, nl))
            return reply_err(r, CAP_ERR_EXIST, OUTCOME_CLEAN_NONE);
    if (snap_count() >= S->sp[3].max_snaps || space_obj_count(3) > AFS_SNAP_ENTS)
        return reply_err(r, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE);
    for (struct afs_obj *o = next_obj(3, 0); o; o = next_obj(3, o->oid))
        if (o->meta_len > AFS_SP3_META) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
    static u8 name_copy[64];
    u_memcpy(name_copy, nm, nl);
    if (!begin_mutation(r, 0)) return;
    struct afs_space *sp = &S->sp[3];
    struct afs_snap *sn = 0;
    for (u32 s = 0; s < AFS_MAX_SNAPS && !sn; ++s)
        if (!S->snaps[s].used) sn = &S->snaps[s];
    if (!sn) return refuse_clean(r, CAP_ERR_QUOTA);
    u_memset(sn, 0, sizeof *sn);
    for (struct afs_obj *o = next_obj(3, 0); o; o = next_obj(3, o->oid)) {
        if (sn->n >= AFS_SNAP_ENTS || o->meta_len > AFS_SP3_META) return refuse_clean(r, CAP_ERR_LIMIT);
        u_memcpy(sn->metas[sn->n], o->meta, o->meta_len);
        sn->mlen[sn->n++] = o->meta_len;
    }
    sn->used = 1;
    sn->snap_id = sp->soq + 1;
    sn->space_gen = sp->gen;
    u_memcpy(sn->root, sp->root, 32);
    sn->name_len = (u8)nl;
    u_memcpy(sn->name, name_copy, nl);
    sp->soq++;
    u8 *o = g_commit_pl;
    o[0] = 1;
    u_p64(o, 1, sn->snap_id);
    u_p64(o, 9, sp->soq);
    u_p64(o, 17, sp->gen);
    u_memcpy(o + 25, sp->root, 32);
    u_p16(o, 57, nl);
    u_memcpy(o + 59, name_copy, nl);
    struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, 59u + nl};
    u8 rep[8];
    u_p64(rep, 0, sn->snap_id);
    run_publication(r, &op, 0, 0, 0, 8u, rep);
}

static void h_snap_delete(const struct req *r) {
    if (r->plen != 16u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0), snid = u_g64(r->pl, 8);
    if (snid == 0) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_SNAPSHOT, 0, 0) ||
        !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_DELETE, 0, 0))
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    if (!snap_by_id(snid)) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    if (!begin_mutation(r, 0)) return;
    struct afs_space *sp = &S->sp[3];
    struct afs_snap *sn = snap_by_id(snid);
    u8 nl = sn->name_len;
    u8 *o = g_commit_pl;
    o[0] = 2;
    u_p64(o, 1, snid);
    u_p64(o, 9, sp->soq + 1);
    u_p64(o, 17, sp->gen);
    u_memcpy(o + 25, sp->root, 32);
    u_p16(o, 57, nl);
    u_memcpy(o + 59, sn->name, nl);
    sn->used = 0;
    floor_prune(3);
    sp->soq++;
    struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, 59u + nl};
    run_publication(r, &op, 0, 0, 0, 0, 0);
}

static void h_snap_read(const struct req *r) {
    if (r->plen != 24u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0), snid = u_g64(r->pl, 8), oid = u_g64(r->pl, 16);
    if (snid == 0 || oid == 0) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    const struct cap_fs_grant_row *g = grant_for(r->src, sid);
    if (sid != 3 || !grant_has(g, OPM_READ | OPM_SNAPSHOT) || (g->sink_mask & 1u) == 0)
        return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_snap *sn = snap_by_id(snid);
    const u8 *m = 0;
    for (u32 k = 0; sn && k < sn->n && !m; ++k)
        if (u_g64(sn->metas[k], OM_OID) == oid) m = sn->metas[k];
    if (!m || !obj_visible(r->src, g, 3, m, OPM_READ | OPM_SNAPSHOT))
        return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    u64 sz = u_g64(m, OM_SIZE);
    if (sz > AFS_READ_MAX) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
    if (!blob_read(m + OM_CID, sz, g_rep + 4, AFS_READ_MAX)) return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
    struct fold f;
    fold_init(&f, g);
    fold_add(&f, 3, m);
    u_p16(g_rep, 0, (u16)sz);
    u_p16(g_rep, 2, 0u);
    reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(4u + sz), g_rep, 0, fold_desc(&f, r->op));
}

/* Kernel-only NetBroker fetch: deployed 28 B prefix (effective class, foreign, sinks, policy epoch, len, 0,
 * space_epoch); the store fence refuses it in the kernel before it is ever queued. */
static void h_broker_fetch(const struct req *r) {
    if (r->src != DOM_KERNEL) return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
    if (r->plen != 56u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u64 sid = u_g64(r->pl, 0), oid = u_g64(r->pl, 8), over = u_g64(r->pl, 16);
    if (sid != 2ull) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
    if (sep < 0) return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
    struct afs_obj *o = obj_by_id(2, oid);
    if (!o) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    if (u_g64(o->meta, OM_REV) != over || !u_memeq(o->meta + OM_CID, r->pl + 24, 32))
        return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    u64 sz = u_g64(o->meta, OM_SIZE);
    if (sz > AFS_SP2_READ_MAX) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
    if (!blob_read(o->meta + OM_CID, sz, g_rep + 28, AFS_SP2_READ_MAX))
        return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
    u64 cls, sinks, fgn, pep;
    eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
    if (pep > 0xffffffffull) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE); /* u32 obj_meta_epoch field */
    u_p32(g_rep, 0, (u32)cls);
    u_p32(g_rep, 4, (u32)fgn);
    u_p32(g_rep, 8, (u32)sinks);
    u_p32(g_rep, 12, (u32)pep);
    u_p16(g_rep, 16, (u16)sz);
    u_p16(g_rep, 18, 0u);
    u_p64(g_rep, 20, (u64)sep);
    reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(28u + sz), g_rep, 0, 0);
}

/* Display-only metadata picker over Space 2; never carries content bytes. Legacy 8 B form: 16 B prefix (space_epoch,
 * count, 0) with the complete set or CAP_ERR_SIZE. 24 B seek form (space_id, after_obj_id, expected_space_epoch; both
 * continuation words zero for the first page, else expected_space_epoch must equal the stable even epoch): 24 B prefix
 * (space_epoch, next_after_obj_id, count, 0) with ascending entries strictly above after_obj_id. */
static void h_picker_list(const struct req *r) {
    if (r->plen != 8u && r->plen != 24u) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    if (r->src != DOM_DISPLAY || u_g64(r->pl, 0) != 2ull) return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
    u64 after = r->plen == 24u ? u_g64(r->pl, 8) : 0, want = r->plen == 24u ? u_g64(r->pl, 16) : 0;
    if ((after == 0) != (want == 0)) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
    if (sep < 0) return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
    if (want != 0 && want != (u64)sep) return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    size_t hdr = r->plen == 24u ? 24u : 16u, p = hdr;
    u32 cnt = 0;
    u64 last = after, next = 0;
    for (struct afs_obj *o = next_obj(2, after); o; o = next_obj(2, o->oid)) {
        if (p + 68u + u_g16(o->meta, OM_LLEN) > 4024u) {
            if (r->plen == 8u) return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
            next = last;
            break;
        }
        u16 el = list_entry(2, o, g_rep + p);
        if (!el) return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
        p += el;
        last = o->oid;
        cnt++;
    }
    u_p64(g_rep, 0, (u64)sep);
    if (r->plen == 8u) {
        u_p32(g_rep, 8, cnt);
        u_p32(g_rep, 12, 0u);
    } else {
        u_p64(g_rep, 8, next);
        u_p32(g_rep, 16, cnt);
        u_p32(g_rep, 20, 0u);
    }
    reply_ok(r, OUTCOME_CLEAN_NONE, (u16)p, g_rep, 0, 0);
}

static void h_consent_notify(const struct req *r) {
    if (r->src != DOM_DISPLAY) return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
    if (r->plen != sizeof(struct cap32_mint_req)) return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    struct cap32_mint_req *mreq = (struct cap32_mint_req *)(uintptr_t)(U_HEAP + 2048);
    u_memcpy(mreq, r->pl, sizeof *mreq);
    if (mreq->space_id != 2ull) return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
    struct afs_obj *o = obj_by_id(2, mreq->obj_id);
    if (!o) return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    u64 cls, sinks, fgn, pep;
    eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
    if (u_g64(o->meta, OM_REV) != mreq->obj_ver || mreq->obj_meta_epoch != pep ||
        !u_memeq(o->meta + OM_CID, mreq->photo_cid, 32))
        return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    i64 h = sys3(SYS_CAP32_OP, CAP32_OP_MINT, U_HEAP + 2048, 0ull);
    if (h < 0) {
        u16 cerr = CAP_ERR_PERM;
        if (h == AOS_EAGAIN)
            cerr = CAP_ERR_STATE;
        else if (h == AOS_EREVOKED)
            cerr = CAP_ERR_REVOKED;
        else if (h == AOS_ESTALE)
            cerr = CAP_ERR_STALE;
        else if (h == AOS_ENOMEM)
            cerr = CAP_ERR_LIMIT;
        return reply_err(r, cerr, OUTCOME_CLEAN_NONE);
    }
    u8 hrep[8];
    u_p64(hrep, 0, (u64)h);
    reply_ok(r, OUTCOME_COMMITTED, 8u, hrep, 0, 0);
}

/* Envelope validation: sender stamp, opcode, version, zero reserved fields and zero page tail beyond the payload. */
static int env_ok(const u8 *pg, u16 op, u16 plen, u32 src, u64 sgen) {
    const struct cap_ipc_env *env = (const struct cap_ipc_env *)pg;
    if (env->magic != CAP_IPC_MAGIC_LE || env->version != 1 || env->opcode != op || env->err_code != 0 ||
        env->flags != 0 || env->reserved2 != 0 || env->cap32_handle != 0 || env->arg0 != 0 || env->arg1 != 0 ||
        env->arg2 != 0 || env->src_dom_id != src || (src != DOM_KERNEL && env->src_dom_gen != sgen) || plen > 4024u)
        return 0;
    for (u32 i = 72u + plen; i < 4096u; ++i)
        if (pg[i] != 0) return 0;
    return 1;
}

static int is_mutator(u16 op) {
    return op == OP_FS_CREATE || op == OP_FS_WRITE || op == OP_FS_DELETE || op == OP_FS_SNAP_CREATE ||
           op == OP_FS_SNAP_DELETE;
}

static void handle_request(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
    struct req r;
    u_memset(&r, 0, sizeof r);
    r.op = (u16)(msg & 0xffffu);
    r.plen = (u16)((msg >> 32) & 0xffffu);
    r.src = (u32)(rdx >> 32);
    r.rtok = rtok;
    r.pl = g_req + 72;
    if (!pva) return reply_err(&r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    u_memcpy(g_req, (const void *)(uintptr_t)pva, 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    r.op_id = ((const struct cap_ipc_env *)g_req)->arg3;
    if (!env_ok(g_req, r.op, r.plen, r.src, sgen)) return reply_err(&r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
    /* Redundant guest guard: the kernel store fence already refuses admission and success delivery. */
    if (g_store_halted) {
        reply_err(&r, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE);
        if (g_v21_mode) (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
        return;
    }
    if (is_mutator(r.op)) {
        struct afs_ticket_prov *tp = (struct afs_ticket_prov *)(uintptr_t)(U_HEAP + 1024);
        if (sys3(SYS_CAP32_OP, CAP32_OP_TICKET_PROV, rtok, U_HEAP + 1024) != 0 || tp->caller_id != r.src ||
            tp->caller_gen != sgen)
            return reply_err(&r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
        r.prov = *tp;
    }
    switch (r.op) {
    case OP_FS_STAT:
    case OP_FS_READ: return h_stat_read(&r);
    case OP_FS_CREATE: return h_create(&r);
    case OP_FS_WRITE: return h_write(&r);
    case OP_FS_LIST: return h_list(&r);
    case OP_FS_DELETE: return h_delete(&r);
    case OP_FS_SNAP_CREATE: return h_snap_create(&r);
    case OP_FS_SNAP_DELETE: return h_snap_delete(&r);
    case OP_FS_SNAP_READ: return h_snap_read(&r);
    case OP_FS_BROKER_FETCH: return h_broker_fetch(&r);
    case OP_FS_PICKER_LIST: return h_picker_list(&r);
    case OP_UI_CONSENT_TICKET_NOTIFY: return h_consent_notify(&r);
    default: return reply_err(&r, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE);
    }
}
