/* AlienOS Capstone ring-3 AlienFS service: RPC handlers. Included only by user_cap_files.c.
 * Every handler validates exact lengths and reserved fields first (CAP_ERR_ARG / CAP_ERR_SIZE),
 * then Space-level rights (CAP_ERR_RIGHTS), then lookup (CAP_ERR_ENOENT, also for objects outside
 * the caller's grant scope). Errors carry no payload, no metadata in arguments and no policy
 * descriptor. Read replies carry the effective policy descriptor of everything they disclose (for
 * list and the init diagnostic: the whole visible projection). */

extern i64 ufs_rpc_list_entry(u8 *, i64, i64, const u8 *, i64, i64, i64);
extern i64 ufs_rpc_next_obj(const u8 *, i64, i64, i64);
extern i64 ufs_rpc_path_req(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_rpc_pack_stat_rep(u8 *, i64, i64, const u8 *, i64, i64, i64, const u8 *, i64, i64);
extern i64 ufs_rpc_build_meta(u8 *, i64, i64, const u8 *, i64, i64, i64, i64, i64, i64, const u8 *,
                              i64, i64);
extern i64 ufs_rpc_parse_create(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_rpc_tighten_create(i64, i64, i64, i64, i64, i64, u8 *, i64);
extern i64 ufs_rpc_parse_write(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_rpc_tighten_write(i64, i64, i64, i64, i64, i64, i64, u8 *, i64);
extern i64 ufs_rpc_apply_write_meta(u8 *, i64, const u8 *, i64, i64, i64, i64, i64, i64, i64, u8 *,
                                    i64);
extern i64 ufs_rpc_parse_list_req(const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_rpc_pack_list_hdr(u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_rpc_snap_name_exists(const u8 *, i64, const u8 *, i64, i64);
extern i64 ufs_rpc_pack_snap_op(u8 *, i64, i64, i64, i64, i64, const u8 *, i64, const u8 *, i64,
                                i64);
extern i64 ufs_rpc_snap_fill(u8 *, i64, const u8 *, i64, i64, const u8 *, i64, i64, u8 *, i64, u8 *,
                             i64);
extern i64 ufs_rpc_snap_find_meta(const u8 *, i64, i64);
extern i64 ufs_rpc_check_broker_stale(const u8 *, i64, i64, const u8 *, i64);
extern i64 ufs_rpc_pack_broker_rep(u8 *, i64, i64, i64, i64, i64, i64, i64);
extern i64 ufs_rpc_check_consent_stale(const u8 *, i64, const u8 *, i64, i64);
extern i64 ufs_rpc_map_mint_err(i64);
extern i64 ufs_rpc_env_ok(const u8 *, i64, i64, i64, i64, i64);
extern i64 ufs_rpc_is_mutator(i64);

/* Legacy list / picker entry: effective class and policy epoch (ObjectMeta tightened by the
 * PolicyFloor). Returns 0 when the 52-bit policy epoch does not fit the registry's u32 entry field
 * (the caller refuses with CAP_ERR_LIMIT rather than narrowing it). */
static u16 list_entry(u64 sid, const struct afs_obj *o, u8 *dst, size_t dst_cap) {
  u64 cls, sinks, fgn, pep;
  eff_policy(sid, o->meta, &cls, &sinks, &fgn, &pep);
  return (u16)ufs_rpc_list_entry(dst, (i64)dst_cap, (i64)o->oid, o->meta, AFS_MAX_META, (i64)cls,
                                 (i64)pep);
}

/* Next object of Space sid in ascending obj_id order strictly above `after` (Space 3 through the
 * sorted index). */
static struct afs_obj *next_obj(u64 sid, u64 after) {
  if (after == ~0ull)
    return 0; /* nothing is strictly above the largest ID (no wrap to the first entry) */
  if (sid == 3) {
    i64 pos =
        afs_idx_lower((const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_sp3_nkeys, (i64)(after + 1));
    return pos >= 0 && pos < g_sp3_nkeys ? obj_by_id(3, g_sp3_keys[pos]) : 0;
  }
  i64 idx = ufs_rpc_next_obj((const u8 *)S->objs, sizeof S->objs, (i64)sid, (i64)after);
  return idx >= 0 ? &S->objs[idx] : 0;
}

static int path_req(const struct req *r, u64 *sid, const u8 **path, u16 *plen) {
  u64 out[2];
  if (!ufs_rpc_path_req(r->pl, r->plen, r->plen, (u8 *)out, sizeof out))
    return 0;
  *sid = out[0];
  *plen = (u16)out[1];
  *path = r->pl + 12;
  return 1;
}

static void h_stat_read(const struct req *r) {
  u64 sid;
  const u8 *path;
  u16 pl;
  if (!path_req(r, &sid, &path, &pl))
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (!grant_has(g, OPM_READ) || (g->sink_mask & 1u) == 0)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_label(sid, path, pl);
  if (!o || !obj_visible(r->src, g, sid, o->meta, OPM_READ))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  struct fold f;
  fold_init(&f, g);
  fold_add(&f, sid, o->meta);
  if (r->op == OP_FS_STAT) {
    u8 rep[56];
    i64 need_diag = ufs_rpc_pack_stat_rep(rep, sizeof rep, (i64)o->oid, o->meta, AFS_MAX_META,
                                          (i64)r->src, (i64)sid, path, pl, pl);
    u64 diag = need_diag == 1 ? count_visible(r->src, 3, OPM_READ, &f) : 0;
    return reply_ok(r, OUTCOME_CLEAN_NONE, 56u, rep, diag, fold_desc(&f, r->op));
  }
  u64 sz = u_g64(o->meta, OM_SIZE);
  if (sz > AFS_READ_MAX)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  if (!blob_read(o->meta + OM_CID, sz, g_rep + 4, AFS_READ_MAX))
    return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
  u_p16(g_rep, 0, (u16)sz);
  u_p16(g_rep, 2, 0u);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(4u + sz), g_rep, 0, fold_desc(&f, r->op));
}

/* Builds the canonical ObjectMeta of a new Space-3 text object. */
static u16 build_meta(u8 *m, u64 oid, const u8 cid[32], u64 cls, u64 sinks, u64 fgn, u64 owner,
                      u64 size, const u8 *path, u16 plen) {
  return (u16)ufs_rpc_build_meta(m, AFS_MAX_META, (i64)oid, cid, 32, (i64)cls, (i64)sinks, (i64)fgn,
                                 (i64)owner, (i64)size, path, plen, plen);
}

/* Create: explicit class and sinks are honoured (0 sinks stays 0) and tightened canonically by the
 * Space class floor and the writer's class / foreign high-water marks and sink ceiling before any
 * media issue. */
static void h_create(const struct req *r) {
  u64 hdr[5];
  i64 pe = ufs_rpc_parse_create(r->pl, r->plen, r->plen, (u8 *)hdr, sizeof hdr);
  if (pe == CAP_ERR_ARG || afs_label_ok(r->pl + 20, (i64)hdr[3]) != 1)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  if (pe == CAP_ERR_SIZE)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  u64 sid = hdr[0];
  u16 pl = (u16)hdr[3], dl = (u16)hdr[4];
  const u8 *path = r->pl + 20, *data = r->pl + 20 + pl;
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !grant_has(g, OPM_CREATE))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_space *sp = &S->sp[3];
  u64 pol[3];
  (void)ufs_rpc_tighten_create((i64)hdr[1], (i64)hdr[2], (i64)sp->min_cls, (i64)r->prov.dom_hwm,
                               (i64)r->prov.dom_sinks_ceil, (i64)r->prov.dom_fhwm, (u8 *)pol,
                               sizeof pol);
  u64 ecls = pol[0], esinks = pol[1], efgn = pol[2];
  if (!mutate_ok(r, g, r->src, ecls, 0, ecls, g->sink_mask, esinks, 0, efgn, OPM_CREATE, 2,
                 sp->next_oid))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (obj_by_label(3, path, pl))
    return reply_err(r, CAP_ERR_EXIST, OUTCOME_CLEAN_NONE);
  if (space_obj_count(3) >= sp->max_objs)
    return reply_err(r, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE);
  if (sp->next_oid >= AFS_ID_MAX)
    return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE); /* replay ceiling */
  static u8 data_copy[1024];
  u_memcpy(data_copy, data, dl);
  if (!begin_mutation(r, 1))
    return;
  struct afs_obj *o = obj_free_slot();
  if (!o)
    return refuse_clean(r, CAP_ERR_QUOTA);
  u8 cid[32];
  aosb1_leaf_cid(data_copy, dl, cid);
  o->used = 1;
  o->sid = 3;
  o->oid = sp->next_oid;
  o->meta_len = build_meta(o->meta, o->oid, cid, ecls, esinks, efgn, r->src, dl, path, pl);
  if (!floor_tighten(3, o->meta))
    return refuse_clean(r, CAP_ERR_QUOTA);
  sp->next_oid++;
  sp3_advance_root();
  struct pubop op = {dl ? 1 : 2, 2,   3,           data_copy,
                     dl,         cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
  u8 rep[48];
  u_p64(rep, 0, o->oid);
  u_p64(rep, 8, 1ull);
  u_memcpy(rep + 16, cid, 32);
  run_publication(r, &op, cid, dl, o->meta, 48u, rep);
}

/* Write: preserves identity, label, owner and type; applies the canonical tightening of the live
 * writer (class at least its high-water mark, sinks within its ceiling, foreign origin sticky) and
 * bumps the policy epoch above the live / floor maximum on any tightening or content CID change (no
 * stale CID-pinned authority survives). */
static void h_write(const struct req *r) {
  u64 hdr[3];
  i64 pe = ufs_rpc_parse_write(r->pl, r->plen, r->plen, (u8 *)hdr, sizeof hdr);
  if (pe != 0)
    return reply_err(r, (u16)pe, OUTCOME_CLEAN_NONE);
  u64 sid = hdr[0], oid = hdr[1];
  u16 dl = (u16)hdr[2];
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !grant_has(g, OPM_WRITE))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(3, oid);
  if (!o || !in_scope(r->src, g, 3, o->meta))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(3, o->meta, &cls, &sinks, &fgn, &pep);
  u64 pol[3];
  (void)ufs_rpc_tighten_write((i64)cls, (i64)sinks, (i64)fgn, (i64)S->sp[3].min_cls,
                              (i64)r->prov.dom_hwm, (i64)r->prov.dom_sinks_ceil,
                              (i64)r->prov.dom_fhwm, (u8 *)pol, sizeof pol);
  u64 ncls = pol[0], nsinks = pol[1], nfgn = pol[2];
  if (!mutate_ok(r, g, u_g64(o->meta, OM_OWNER), cls, o->meta[OM_SEALED], ncls, sinks, nsinks, fgn,
                 nfgn, OPM_WRITE, u_g16(o->meta, OM_TYPE), oid))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  u64 rev = u_g64(o->meta, OM_REV) + 1;
  if (rev > 4503599627370495ull || pep >= 4503599627370495ull)
    return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
  static u8 data_copy[AFS_SP3_WRITE_MAX];
  u_memcpy(data_copy, r->pl + 20, dl);
  if (!begin_mutation(r, 1))
    return;
  o = obj_by_id(3, oid);
  u8 cid[32], rep[40];
  aosb1_leaf_cid(data_copy, dl, cid);
  (void)ufs_rpc_apply_write_meta(o->meta, AFS_MAX_META, cid, 32, (i64)ncls, (i64)nsinks, (i64)nfgn,
                                 (i64)pep, (i64)dl, (i64)rev, rep, sizeof rep);
  if (!floor_tighten(3, o->meta))
    return refuse_clean(r, CAP_ERR_QUOTA);
  sp3_advance_root();
  struct pubop op = {dl ? 1 : 2, 2,   3,           data_copy,
                     dl,         cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
  run_publication(r, &op, cid, dl, o->meta, 40u, rep);
}

static void h_delete(const struct req *r) {
  if (r->plen != 16u)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 sid = u_g64(r->pl, 0), oid = u_g64(r->pl, 8);
  if (oid == 0)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !grant_has(g, OPM_DELETE))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(3, oid);
  if (!o || !in_scope(r->src, g, 3, o->meta))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(3, o->meta, &cls, &sinks, &fgn, &pep);
  if (!mutate_ok(r, g, u_g64(o->meta, OM_OWNER), cls, o->meta[OM_SEALED], cls, sinks, sinks, fgn,
                 fgn, OPM_DELETE, u_g16(o->meta, OM_TYPE), oid))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (!begin_mutation(r, 0))
    return;
  obj_by_id(3, oid)->used = 0;
  if (!oid_in_snaps(3, oid)) {
    struct afs_floor *f = floor_get(3, oid);
    if (f)
      f->used = 0;
  }
  sp3_advance_root();
  struct pubop op = {2, 2, 3, 0, 0, 0, g_commit_pl, enc_commit(0, 0, oid)};
  run_publication(r, &op, 0, 0, 0, 0, 0);
}

/* Legacy 8 B form returns the complete visible set or CAP_ERR_SIZE; the 24 B seek form pages by
 * obj_id. The policy descriptor folds the whole visible projection, not just the entries that fit.
 */
static void h_list(const struct req *r) {
  u64 lreq[3];
  if (!ufs_rpc_parse_list_req(r->pl, r->plen, r->plen, (u8 *)lreq, sizeof lreq))
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 sid = lreq[0], after = lreq[1], want = lreq[2];
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (!grant_has(g, OPM_READ | OPM_QUERY) || (g->sink_mask & 1u) == 0)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (want != 0 && want != g_sb_seq)
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  struct fold f;
  fold_init(&f, g);
  (void)count_visible(r->src, sid, OPM_READ | OPM_QUERY, &f);
  size_t hdr = r->plen == 24u ? 24u : 8u, p = hdr;
  u32 cnt = 0;
  u64 last = after, next = 0;
  for (struct afs_obj *o = next_obj(sid, after); o; o = next_obj(sid, o->oid)) {
    if (!obj_visible(r->src, g, sid, o->meta, OPM_READ | OPM_QUERY))
      continue;
    size_t esz = 68u + u_g16(o->meta, OM_LLEN);
    if (p + esz > 4024u) {
      if (r->plen == 8u)
        return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
      next = last;
      break;
    }
    u16 el = list_entry(sid, o, g_rep + p, 4024u - p);
    if (!el)
      return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
    p += el;
    last = o->oid;
    cnt++;
  }
  (void)ufs_rpc_pack_list_hdr(g_rep, sizeof g_rep, r->plen == 24u ? 1 : 0, (i64)g_sb_seq, (i64)next,
                              (i64)cnt);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)p, g_rep, 0, fold_desc(&f, r->op));
}

static void h_snap_create(const struct req *r) {
  u64 sid;
  const u8 *nm;
  u16 nl;
  if (!path_req(r, &sid, &nm, &nl) || afs_name_ok(nm, nl) != 1)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_SNAPSHOT, 0, 0))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (ufs_rpc_snap_name_exists((const u8 *)S->snaps, sizeof S->snaps, nm, nl, nl))
    return reply_err(r, CAP_ERR_EXIST, OUTCOME_CLEAN_NONE);
  if (snap_count() >= S->sp[3].max_snaps || space_obj_count(3) > AFS_SNAP_ENTS)
    return reply_err(r, CAP_ERR_QUOTA, OUTCOME_CLEAN_NONE);
  for (struct afs_obj *o = next_obj(3, 0); o; o = next_obj(3, o->oid))
    if (o->meta_len > AFS_SP3_META)
      return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
  static u8 name_copy[64];
  u_memcpy(name_copy, nm, nl);
  if (!begin_mutation(r, 0))
    return;
  u8 rep[8];
  i64 pl_len = ufs_rpc_snap_fill((u8 *)S, sizeof *S, (const u8 *)g_sp3_keys, sizeof g_sp3_keys,
                                 g_sp3_nkeys, name_copy, nl, nl, g_commit_pl, 256, rep, sizeof rep);
  if (pl_len < 0)
    return refuse_clean(r, (u32)(-pl_len));
  struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, (u32)pl_len};
  run_publication(r, &op, 0, 0, 0, 8u, rep);
}

static void h_snap_delete(const struct req *r) {
  if (r->plen != 16u)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 sid = u_g64(r->pl, 0), snid = u_g64(r->pl, 8);
  if (snid == 0)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_SNAPSHOT, 0, 0) ||
      !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_DELETE, 0, 0))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (!snap_by_id(snid))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  if (!begin_mutation(r, 0))
    return;
  struct afs_space *sp = &S->sp[3];
  struct afs_snap *sn = snap_by_id(snid);
  u8 nl = sn->name_len;
  u32 pl_len = (u32)ufs_rpc_pack_snap_op(g_commit_pl, 256, 2, (i64)snid, (i64)(sp->soq + 1),
                                         (i64)sp->gen, sp->root, 32, sn->name, nl, nl);
  sn->used = 0;
  floor_prune(3);
  sp->soq++;
  struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, pl_len};
  run_publication(r, &op, 0, 0, 0, 0, 0);
}

static void h_snap_read(const struct req *r) {
  if (r->plen != 24u)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 sid = u_g64(r->pl, 0), snid = u_g64(r->pl, 8), oid = u_g64(r->pl, 16);
  if (snid == 0 || oid == 0)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !grant_has(g, OPM_READ | OPM_SNAPSHOT) || (g->sink_mask & 1u) == 0)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_snap *sn = snap_by_id(snid);
  i64 moff = sn ? ufs_rpc_snap_find_meta((const u8 *)sn, sizeof *sn, (i64)oid) : -1;
  const u8 *m = moff >= 0 ? ((const u8 *)sn + moff) : 0;
  if (!m || !obj_visible(r->src, g, 3, m, OPM_READ | OPM_SNAPSHOT))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 sz = u_g64(m, OM_SIZE);
  if (sz > AFS_READ_MAX)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  if (!blob_read(m + OM_CID, sz, g_rep + 4, AFS_READ_MAX))
    return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
  struct fold f;
  fold_init(&f, g);
  fold_add(&f, 3, m);
  u_p16(g_rep, 0, (u16)sz);
  u_p16(g_rep, 2, 0u);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(4u + sz), g_rep, 0, fold_desc(&f, r->op));
}

/* Kernel-only NetBroker fetch: deployed 28 B prefix (effective class, foreign, sinks, policy epoch,
 * len, 0, space_epoch); the store fence refuses it in the kernel before it is ever queued. */
static void h_broker_fetch(const struct req *r) {
  if (r->src != DOM_KERNEL)
    return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
  if (r->plen != 56u)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 sid = u_g64(r->pl, 0), oid = u_g64(r->pl, 8), over = u_g64(r->pl, 16);
  if (sid != 2ull)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
  if (sep < 0)
    return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(2, oid);
  if (!o)
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  if (!ufs_rpc_check_broker_stale(o->meta, AFS_MAX_META, (i64)over, r->pl + 24, 32))
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  u64 sz = u_g64(o->meta, OM_SIZE);
  if (sz > AFS_SP2_READ_MAX)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  if (!blob_read(o->meta + OM_CID, sz, g_rep + 28, AFS_SP2_READ_MAX))
    return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
  i64 rlen = ufs_rpc_pack_broker_rep(g_rep, sizeof g_rep, (i64)cls, (i64)fgn, (i64)sinks, (i64)pep,
                                     (i64)sz, sep);
  if (!rlen)
    return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)rlen, g_rep, 0, 0);
}

/* Display-only metadata picker over Space 2; never carries content bytes. Legacy 8 B form: 16 B
 * prefix (space_epoch, count, 0) with the complete set or CAP_ERR_SIZE. 24 B seek form (space_id,
 * after_obj_id, expected_space_epoch; both continuation words zero for the first page, else
 * expected_space_epoch must equal the stable even epoch): 24 B prefix (space_epoch,
 * next_after_obj_id, count, 0) with ascending entries strictly above after_obj_id. */
static void h_picker_list(const struct req *r) {
  if (r->plen != 8u && r->plen != 24u)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  if (r->src != DOM_DISPLAY || u_g64(r->pl, 0) != 2ull)
    return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
  u64 lreq[3];
  if (!ufs_rpc_parse_list_req(r->pl, r->plen, r->plen, (u8 *)lreq, sizeof lreq))
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u64 after = lreq[1], want = lreq[2];
  i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
  if (sep < 0)
    return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
  if (want != 0 && want != (u64)sep)
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  size_t hdr = r->plen == 24u ? 24u : 16u, p = hdr;
  u32 cnt = 0;
  u64 last = after, next = 0;
  for (struct afs_obj *o = next_obj(2, after); o; o = next_obj(2, o->oid)) {
    if (p + 68u + u_g16(o->meta, OM_LLEN) > 4024u) {
      if (r->plen == 8u)
        return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
      next = last;
      break;
    }
    u16 el = list_entry(2, o, g_rep + p, 4024u - p);
    if (!el)
      return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
    p += el;
    last = o->oid;
    cnt++;
  }
  (void)ufs_rpc_pack_list_hdr(g_rep, sizeof g_rep, r->plen == 24u ? 3 : 2, sep, (i64)next,
                              (i64)cnt);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)p, g_rep, 0, 0);
}

static void h_consent_notify(const struct req *r) {
  if (r->src != DOM_DISPLAY)
    return reply_err(r, CAP_ERR_PERM, OUTCOME_CLEAN_NONE);
  if (r->plen != sizeof(struct cap32_mint_req))
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  struct cap32_mint_req *mreq = (struct cap32_mint_req *)(uintptr_t)(U_HEAP + 2048);
  u_memcpy(mreq, r->pl, sizeof *mreq);
  if (mreq->space_id != 2ull)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(2, mreq->obj_id);
  if (!o)
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
  if (!ufs_rpc_check_consent_stale(o->meta, AFS_MAX_META, (const u8 *)mreq, sizeof *mreq, (i64)pep))
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  i64 h = sys3(SYS_CAP32_OP, CAP32_OP_MINT, U_HEAP + 2048, 0ull);
  if (h < 0)
    return reply_err(r, (u16)ufs_rpc_map_mint_err(h), OUTCOME_CLEAN_NONE);
  u8 hrep[8];
  u_p64(hrep, 0, (u64)h);
  reply_ok(r, OUTCOME_COMMITTED, 8u, hrep, 0, 0);
}

/* Envelope validation: sender stamp, opcode, version, zero reserved fields and zero page tail
 * beyond the payload. */
static int env_ok(const u8 *pg, u16 op, u16 plen, u32 src, u64 sgen) {
  return (int)ufs_rpc_env_ok(pg, 4096, (i64)op, (i64)plen, (i64)src, (i64)sgen);
}

static int is_mutator(u16 op) { return (int)ufs_rpc_is_mutator((i64)op); }

void handle_request(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
  struct req r;
  u_memset(&r, 0, sizeof r);
  r.op = (u16)(msg & 0xffffu);
  r.plen = (u16)((msg >> 32) & 0xffffu);
  r.src = (u32)(rdx >> 32);
  r.rtok = rtok;
  r.pl = g_req + 72;
  if (!pva)
    return reply_err(&r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  u_memcpy(g_req, (const void *)(uintptr_t)pva, 4096);
  (void)sys2(SYS_MEM_UNMAP, pva, 1);
  r.op_id = ((const struct cap_ipc_env *)g_req)->arg3;
  if (!env_ok(g_req, r.op, r.plen, r.src, sgen))
    return reply_err(&r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  /* Redundant guest guard: the kernel store fence already refuses admission and success delivery.
   */
  if (g_store_halted) {
    reply_err(&r, CAP_ERR_DEV_FAULT, OUTCOME_CLEAN_NONE);
    if (g_v21_mode)
      (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
    return;
  }
  if (is_mutator(r.op)) {
    struct afs_ticket_prov *tp = (struct afs_ticket_prov *)(uintptr_t)(U_HEAP + 1024);
    if (sys3(SYS_CAP32_OP, CAP32_OP_TICKET_PROV, rtok, U_HEAP + 1024) != 0 ||
        tp->caller_id != r.src || tp->caller_gen != sgen)
      return reply_err(&r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    r.prov = *tp;
  }
  switch (r.op) {
  case OP_FS_STAT:
  case OP_FS_READ:
    return h_stat_read(&r);
  case OP_FS_CREATE:
    return h_create(&r);
  case OP_FS_WRITE:
    return h_write(&r);
  case OP_FS_LIST:
    return h_list(&r);
  case OP_FS_DELETE:
    return h_delete(&r);
  case OP_FS_SNAP_CREATE:
    return h_snap_create(&r);
  case OP_FS_SNAP_DELETE:
    return h_snap_delete(&r);
  case OP_FS_SNAP_READ:
    return h_snap_read(&r);
  case OP_FS_BROKER_FETCH:
    return h_broker_fetch(&r);
  case OP_FS_PICKER_LIST:
    return h_picker_list(&r);
  case OP_UI_CONSENT_TICKET_NOTIFY:
    return h_consent_notify(&r);
  default:
    return reply_err(&r, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE);
  }
}
