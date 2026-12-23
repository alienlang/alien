/* AlienOS Capstone ring-3 AlienFS service: RPC handlers. Included only by user_cap_files.c.
 * Every handler validates exact lengths and reserved fields first (CAP_ERR_ARG / CAP_ERR_SIZE),
 * then Space-level rights (CAP_ERR_RIGHTS), then lookup (CAP_ERR_ENOENT, also for objects outside
 * the caller's grant scope). Errors carry no payload, no metadata in arguments and no policy
 * descriptor. Read replies carry the effective policy descriptor of everything they disclose (for
 * list and the init diagnostic: the whole visible projection). */

extern i64 ufs_rpc_decode_req(u8 *, i64, const u8 *, i64, i64, i64, i64, i64, i64, i64);
extern i64 ufs_rpc_parse_req(i64, i64, const u8 *, i64, i64, u8 *, i64);
extern i64 ufs_rpc_list_op(i64, u8 *, i64, const u8 *, i64, u8 *, i64, i64, i64, i64);
extern i64 ufs_rpc_pack_stat_rep(u8 *, i64, i64, const u8 *, i64, i64, i64, const u8 *, i64, i64);
extern i64 ufs_rpc_create_op(u8 *, i64, const u8 *, i64, i64, const u8 *, i64, const u8 *, i64,
                             const u8 *, i64, u8 *, i64);
extern i64 ufs_rpc_write_op(i64, u8 *, i64, const u8 *, i64, u8 *, i64, i64, i64, i64, u8 *, i64);
extern i64 ufs_rpc_core_op(u8 *, i64, i64, u8 *, i64, i64, i64);
extern i64 ufs_rpc_snap_fill(u8 *, i64, const u8 *, i64, i64, const u8 *, i64, i64, u8 *, i64, u8 *,
                             i64);
extern i64 ufs_rpc_broker_consent_op(i64, u8 *, i64, const u8 *, i64, i64, i64, i64, i64, i64, i64);

_Static_assert(
    offsetof(struct req, op) == 0 && offsetof(struct req, plen) == 2 &&
        offsetof(struct req, src) == 4 && offsetof(struct req, op_id) == 8 &&
        offsetof(struct req, rtok) == 16 && offsetof(struct req, pl) == 24 &&
        offsetof(struct req, prov) == 32 && offsetof(struct afs_ticket_prov, dom_hwm) == 16 &&
        offsetof(struct afs_ticket_prov, dom_fhwm) == 24 &&
        offsetof(struct afs_ticket_prov, dom_sinks_ceil) == 32 &&
        sizeof(struct cap32_mint_req) == 96 && offsetof(struct cap32_mint_req, space_id) == 24 &&
        offsetof(struct cap32_mint_req, obj_id) == 32,
    "req / afs_ticket_prov / cap32_mint_req ABI mismatch with capstone_ufiles_rpc_s.aln");

/* Next object of Space sid in ascending obj_id order strictly above `after`. */
static struct afs_obj *next_obj(u64 sid, u64 after) {
  if (after == ~0ull)
    return 0;
  if (sid == 3) {
    i64 pos =
        afs_idx_lower((const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_sp3_nkeys, (i64)(after + 1));
    return pos >= 0 && pos < g_sp3_nkeys ? obj_by_id(3, g_sp3_keys[pos]) : 0;
  }
  i64 idx = ufs_rpc_core_op((u8 *)S, sizeof *S, 0, 0, 0, (i64)sid, (i64)after);
  return idx >= 0 ? &S->objs[idx] : 0;
}

/* Shared blob-read + policy-folded reply helper for OP_FS_READ and OP_FS_SNAP_READ. */
static void h_reply_blob(const struct req *r, const struct cap_fs_grant_row *g, u64 sid,
                         const u8 *meta) {
  u64 sz = u_g64(meta, OM_SIZE);
  if (sz > AFS_READ_MAX)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  if (!blob_read(meta + OM_CID, sz, g_rep + 4, AFS_READ_MAX))
    return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
  struct fold f;
  fold_init(&f, g);
  fold_add(&f, sid, meta);
  u_p16(g_rep, 0, (u16)sz);
  u_p16(g_rep, 2, 0u);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)(4u + sz), g_rep, 0, fold_desc(&f, r->op));
}

/* Handles OP_FS_STAT, OP_FS_READ, and OP_FS_SNAP_READ. */
static void h_read_ops(const struct req *r, const u64 h[6]) {
  u64 sid = h[0];
  u64 opm = r->op == OP_FS_SNAP_READ ? (OPM_READ | OPM_SNAPSHOT) : OPM_READ;
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if ((r->op == OP_FS_SNAP_READ && sid != 3) || !grant_has(g, opm) || (g->sink_mask & 1u) == 0)
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (r->op == OP_FS_SNAP_READ) {
    i64 moff = ufs_rpc_core_op((u8 *)S, sizeof *S, 4, 0, 0, (i64)h[1], (i64)h[2]);
    const u8 *m = moff >= 0 ? ((const u8 *)S + moff) : 0;
    if (!m || !obj_visible(r->src, g, 3, m, opm))
      return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    return h_reply_blob(r, g, 3, m);
  }
  const u8 *path = r->pl + 12;
  struct afs_obj *o = obj_by_label(sid, path, (u16)h[1]);
  if (!o || !obj_visible(r->src, g, sid, o->meta, OPM_READ))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  if (r->op == OP_FS_READ)
    return h_reply_blob(r, g, sid, o->meta);
  struct fold f;
  fold_init(&f, g);
  fold_add(&f, sid, o->meta);
  u8 rep[56];
  i64 need_diag = ufs_rpc_pack_stat_rep(rep, sizeof rep, (i64)o->oid, o->meta, AFS_MAX_META,
                                        (i64)r->src, (i64)sid, path, (i64)h[1], (i64)h[1]);
  u64 diag = need_diag == 1 ? count_visible(r->src, 3, OPM_READ, &f) : 0;
  reply_ok(r, OUTCOME_CLEAN_NONE, 56u, rep, diag, fold_desc(&f, r->op));
}

/* Shared Space-3 object publication tail for OP_FS_CREATE and OP_FS_WRITE. */
static void h_pub_obj(const struct req *r, const struct afs_obj *o, const u8 *data, u16 dl,
                      const u8 cid[32], const u8 *rep, u16 rlen) {
  sp3_advance_root();
  struct pubop op = {dl ? 1 : 2, 2,   3,           data,
                     dl,         cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
  run_publication(r, &op, cid, dl, o->meta, rlen, rep);
}

static void h_create(const struct req *r, const u64 hdr[6], i64 pe) {
  u16 pl = (u16)hdr[3], dl = (u16)hdr[4];
  const u8 *path = r->pl + 20, *data = r->pl + 20 + pl;
  if (pe == CAP_ERR_ARG || afs_label_ok(path, pl) != 1)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  if (pe == CAP_ERR_SIZE)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, hdr[0]);
  if (hdr[0] != 3 || !grant_has(g, OPM_CREATE))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  u64 pol_rep[6];
  (void)ufs_rpc_create_op((u8 *)S, sizeof *S, (const u8 *)r, sizeof *r, 0, (const u8 *)hdr, 48, 0,
                          0, 0, 0, (u8 *)pol_rep, sizeof pol_rep);
  if (!mutate_ok(r, g, r->src, pol_rep[0], 0, pol_rep[0], g->sink_mask, pol_rep[1], 0, pol_rep[2],
                 OPM_CREATE, 2, pol_rep[3]))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  i64 ce = ufs_rpc_create_op((u8 *)S, sizeof *S, (const u8 *)r, sizeof *r, 1, (const u8 *)hdr, 48,
                             path, pl, 0, 0, (u8 *)pol_rep, sizeof pol_rep);
  if (ce != 0)
    return reply_err(r, (u16)ce, OUTCOME_CLEAN_NONE);
  static u8 data_copy[1024];
  u_memcpy(data_copy, data, dl);
  if (!begin_mutation(r, 1))
    return;
  struct afs_obj *o = obj_free_slot();
  if (!o)
    return refuse_clean(r, CAP_ERR_QUOTA);
  u8 cid[32];
  aosb1_leaf_cid(data_copy, dl, cid);
  (void)ufs_rpc_create_op((u8 *)S, sizeof *S, (const u8 *)r, sizeof *r, 2 + (i64)(o - S->objs),
                          (const u8 *)hdr, 48, path, pl, cid, 32, (u8 *)pol_rep, sizeof pol_rep);
  if (!floor_tighten(3, o->meta))
    return refuse_clean(r, CAP_ERR_QUOTA);
  h_pub_obj(r, o, data_copy, dl, cid, (const u8 *)pol_rep, 48u);
}

/* Handles OP_FS_WRITE and OP_FS_DELETE on Space 3. */
static void h_write_delete(const struct req *r, const u64 hdr[6]) {
  int is_del = r->op == OP_FS_DELETE;
  u64 sid = hdr[0], oid = hdr[1];
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !grant_has(g, is_del ? OPM_DELETE : OPM_WRITE))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(3, oid);
  if (!o || !in_scope(r->src, g, 3, o->meta))
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep, pol[3];
  eff_policy(3, o->meta, &cls, &sinks, &fgn, &pep);
  if (is_del) {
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
    return run_publication(r, &op, 0, 0, 0, 0, 0);
  }
  (void)ufs_rpc_write_op(0, (u8 *)S, sizeof *S, (const u8 *)r, sizeof *r, (u8 *)pol, sizeof pol,
                         (i64)cls, (i64)sinks, (i64)fgn, 0, 0);
  if (!mutate_ok(r, g, u_g64(o->meta, OM_OWNER), cls, o->meta[OM_SEALED], pol[0], sinks, pol[1],
                 fgn, pol[2], OPM_WRITE, u_g16(o->meta, OM_TYPE), oid))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  u64 rev = u_g64(o->meta, OM_REV) + 1;
  if (rev > AFS_ID_MAX || pep >= AFS_ID_MAX)
    return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
  static u8 data_copy[AFS_SP3_WRITE_MAX];
  u16 dl = (u16)hdr[2];
  u_memcpy(data_copy, r->pl + 20, dl);
  if (!begin_mutation(r, 1))
    return;
  o = obj_by_id(3, oid);
  u8 cid[32], rep[40];
  aosb1_leaf_cid(data_copy, dl, cid);
  (void)ufs_rpc_write_op(1, o->meta, AFS_MAX_META, cid, 32, (u8 *)pol, sizeof pol, (i64)pep,
                         (i64)dl, (i64)rev, rep, sizeof rep);
  if (!floor_tighten(3, o->meta))
    return refuse_clean(r, CAP_ERR_QUOTA);
  h_pub_obj(r, o, data_copy, dl, cid, rep, 40u);
}

/* Shared legacy (8 B) and seek (24 B) pagination driver for OP_FS_LIST and OP_FS_PICKER_LIST. */
static void h_list_common(const struct req *r, const u64 lreq[6], int picker) {
  u64 sid = lreq[0], after = lreq[1], want = lreq[2], epoch = g_sb_seq;
  const struct cap_fs_grant_row *g = picker ? 0 : grant_for(r->src, sid);
  if (!picker && (!grant_has(g, OPM_READ | OPM_QUERY) || (g->sink_mask & 1u) == 0))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (picker) {
    i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
    if (sep < 0)
      return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
    epoch = (u64)sep;
  }
  if (want != 0 && want != epoch)
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  struct fold f;
  if (!picker) {
    fold_init(&f, g);
    (void)count_visible(r->src, sid, OPM_READ | OPM_QUERY, &f);
  }
  u64 st[4] = {r->plen == 24u ? 24u : (picker ? 16u : 8u), 0, after, 0};
  for (struct afs_obj *o = next_obj(sid, after); o; o = next_obj(sid, o->oid)) {
    if (!picker && !obj_visible(r->src, g, sid, o->meta, OPM_READ | OPM_QUERY))
      continue;
    u64 cls, sinks, fgn, pep;
    eff_policy(sid, o->meta, &cls, &sinks, &fgn, &pep);
    i64 rc = ufs_rpc_list_op(0, g_rep, sizeof g_rep, o->meta, AFS_MAX_META, (u8 *)st, sizeof st,
                             (i64)o->oid, (i64)(cls | ((u64)r->plen << 16)), (i64)pep);
    if (rc == 1)
      break;
    if (rc != 0)
      return reply_err(r, (u16)rc, OUTCOME_CLEAN_NONE);
  }
  i64 hmode = (picker ? 2 : 0) + (r->plen == 24u ? 1 : 0);
  i64 p = ufs_rpc_list_op(1, g_rep, sizeof g_rep, 0, 0, (u8 *)st, sizeof st, hmode, (i64)epoch, 0);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)p, g_rep, 0, picker ? 0 : fold_desc(&f, r->op));
}

/* Handles OP_FS_SNAP_CREATE and OP_FS_SNAP_DELETE on Space 3. */
static void h_snap_mut(const struct req *r, const u64 h[6]) {
  int is_del = r->op == OP_FS_SNAP_DELETE;
  u64 sid = h[0];
  const u8 *nm = r->pl + 12;
  u16 nl = (u16)h[1];
  if (!is_del && afs_name_ok(nm, nl) != 1)
    return reply_err(r, CAP_ERR_ARG, OUTCOME_CLEAN_NONE);
  const struct cap_fs_grant_row *g = grant_for(r->src, sid);
  if (sid != 3 || !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_SNAPSHOT, 0, 0) ||
      (is_del && !mutate_ok(r, g, S->sp[3].owner, 0, 0, 0, 0, 0, 0, 0, OPM_DELETE, 0, 0)))
    return reply_err(r, CAP_ERR_RIGHTS, OUTCOME_CLEAN_NONE);
  if (is_del) {
    if (!snap_by_id(h[1]))
      return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
    if (!begin_mutation(r, 0))
      return;
    u32 pl_len = (u32)ufs_rpc_core_op((u8 *)S, sizeof *S, 3, g_commit_pl, 256, (i64)h[1], 0);
    floor_prune(3);
    struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, pl_len};
    return run_publication(r, &op, 0, 0, 0, 0, 0);
  }
  i64 qhit = snap_count() >= S->sp[3].max_snaps || space_obj_count(3) > AFS_SNAP_ENTS;
  i64 sc = ufs_rpc_core_op((u8 *)S, sizeof *S, 2, (u8 *)(uintptr_t)nm, nl, nl, qhit);
  if (sc != 0)
    return reply_err(r, (u16)sc, OUTCOME_CLEAN_NONE);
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

static void h_broker_fetch(const struct req *r, const u64 h[6]) {
  i64 sep = sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
  if (sep < 0)
    return reply_err(r, CAP_ERR_STATE, OUTCOME_CLEAN_NONE);
  struct afs_obj *o = obj_by_id(2, h[1]);
  if (!o)
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  if (!ufs_rpc_broker_consent_op(0, o->meta, AFS_MAX_META, r->pl + 24, 32, (i64)h[2], 0, 0, 0, 0,
                                 0))
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  u64 sz = u_g64(o->meta, OM_SIZE);
  if (sz > AFS_SP2_READ_MAX)
    return reply_err(r, CAP_ERR_SIZE, OUTCOME_CLEAN_NONE);
  if (!blob_read(o->meta + OM_CID, sz, g_rep + 28, AFS_SP2_READ_MAX))
    return reply_err(r, CAP_ERR_CORRUPT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
  i64 rlen = ufs_rpc_broker_consent_op(1, g_rep, sizeof g_rep, 0, 0, (i64)cls, (i64)fgn, (i64)sinks,
                                       (i64)pep, (i64)sz, sep);
  if (!rlen)
    return reply_err(r, CAP_ERR_LIMIT, OUTCOME_CLEAN_NONE);
  reply_ok(r, OUTCOME_CLEAN_NONE, (u16)rlen, g_rep, 0, 0);
}

static void h_consent_notify(const struct req *r, const u64 h[6]) {
  struct cap32_mint_req *mreq = (struct cap32_mint_req *)(uintptr_t)(U_HEAP + 2048);
  u_memcpy(mreq, r->pl, sizeof *mreq);
  struct afs_obj *o = obj_by_id(2, h[0]);
  if (!o)
    return reply_err(r, CAP_ERR_ENOENT, OUTCOME_CLEAN_NONE);
  u64 cls, sinks, fgn, pep;
  eff_policy(2, o->meta, &cls, &sinks, &fgn, &pep);
  if (!ufs_rpc_broker_consent_op(2, o->meta, AFS_MAX_META, (const u8 *)mreq, sizeof *mreq, (i64)pep,
                                 0, 0, 0, 0, 0))
    return reply_err(r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
  i64 mh = sys3(SYS_CAP32_OP, CAP32_OP_MINT, U_HEAP + 2048, 0ull);
  if (mh < 0)
    return reply_err(r, (u16)ufs_rpc_broker_consent_op(3, 0, 0, 0, 0, mh, 0, 0, 0, 0, 0),
                     OUTCOME_CLEAN_NONE);
  u8 hrep[8];
  u_p64(hrep, 0, (u64)mh);
  reply_ok(r, OUTCOME_COMMITTED, 8u, hrep, 0, 0);
}

void handle_request(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
  struct req r;
  if (pva) {
    u_memcpy(g_req, (const void *)(uintptr_t)pva, 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
  }
  i64 dc =
      ufs_rpc_decode_req((u8 *)&r, sizeof r, pva ? g_req : 0, pva ? 4096 : 0, (i64)(uintptr_t)g_req,
                         msg, (i64)rdx, (i64)sgen, (i64)rtok, g_store_halted);
  if (dc < 0) {
    reply_err(&r, (u16)(-dc), OUTCOME_CLEAN_NONE);
    if (dc == -(i64)CAP_ERR_DEV_FAULT && g_v21_mode)
      (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
    return;
  }
  if (dc == 1) {
    struct afs_ticket_prov *tp = (struct afs_ticket_prov *)(uintptr_t)(U_HEAP + 1024);
    if (sys3(SYS_CAP32_OP, CAP32_OP_TICKET_PROV, rtok, U_HEAP + 1024) != 0 ||
        tp->caller_id != r.src || tp->caller_gen != sgen)
      return reply_err(&r, CAP_ERR_STALE, OUTCOME_CLEAN_NONE);
    r.prov = *tp;
  }
  u64 h[6] = {0};
  i64 pe = ufs_rpc_parse_req(r.op, r.src, r.pl, r.plen, r.plen, (u8 *)h, sizeof h);
  if (r.op == OP_FS_CREATE)
    return h_create(&r, h, pe);
  if (pe != 0)
    return reply_err(&r, (u16)pe, OUTCOME_CLEAN_NONE);
  if (r.op == OP_FS_STAT || r.op == OP_FS_READ || r.op == OP_FS_SNAP_READ)
    return h_read_ops(&r, h);
  if (r.op == OP_FS_WRITE || r.op == OP_FS_DELETE)
    return h_write_delete(&r, h);
  if (r.op == OP_FS_LIST || r.op == OP_FS_PICKER_LIST)
    return h_list_common(&r, h, r.op == OP_FS_PICKER_LIST);
  if (r.op == OP_FS_SNAP_CREATE || r.op == OP_FS_SNAP_DELETE)
    return h_snap_mut(&r, h);
  if (r.op == OP_FS_BROKER_FETCH)
    return h_broker_fetch(&r, h);
  if (r.op == OP_UI_CONSENT_TICKET_NOTIFY)
    return h_consent_notify(&r, h);
  reply_err(&r, CAP_ERR_NOSYS, OUTCOME_CLEAN_NONE);
}
