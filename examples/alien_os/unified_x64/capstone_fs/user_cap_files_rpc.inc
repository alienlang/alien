/* AlienOS Capstone ring-3 AlienFS service: RPC handlers over the FSM ufs_rpc_handle_step. Included
 * only by user_cap_files.c. */

static u8 g_req[4096], g_rep[4096];
static struct pubop g_op;
static const struct cap_fs_grant_row *g_grant; /* grant that the current request looked up */

/* Performs one RPC effect; everything that is not request-scoped goes to the shared executor. */
static u64 rpc_exec(struct ufs_fx *f, u64 *m) {
  struct req *r = &g_rpc.req;
  const void *prov = P(U_HEAP + 1024);
  switch (f->op) {
  case FX_PROV:
    return sys3(SYS_CAP32_OP, CAP32_OP_TICKET_PROV, f->a0, U_HEAP + 1024) == 0 &&
           ucf_rpc_prov(prov, sizeof r->prov, r, sizeof *r, (i64)f->a1);
  case FX_GRANT:
    g_grant = grant_for(r->src, f->a0);
    return (u64)ucf_rpc_grant(g_grant, sizeof *g_grant, SL(g_rpc.f));
  case FX_LABEL:
    return (u64)afs_label_ok(P(f->a0), (i64)f->a1);
  case FX_NAME:
    return (u64)afs_name_ok(P(f->a0), (i64)f->a1);
  case FX_INDEX:
    return (u64)afs_idx_lower((const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_ufs.sp3_nkeys,
                              (i64)f->a0);
  case FX_OBJ_CHECK:
    return (u64)(i64)obj_check(r->src, g_grant, f->a0, P(f->a1), f->a2, f->a3);
  case FX_EFF_POLICY:
    eff_policy(f->a0, P(f->a1), &m[14], &m[15], &m[16], &m[17]);
    return 0;
  case FX_FOLD:
    fold_add(&g_rpc.f, f->a0, P(f->a1));
    return 0;
  case FX_COUNT:
    return count_visible(r->src, f->a0, f->a1, &g_rpc.f);
  case FX_MUTATE:
    return (u64)(i64)mutate_ok(r, g_grant, m[10], m[11], m[12], m[13], m[14], m[15], m[16], m[17],
                               m[18], m[19], m[20]);
  case FX_BEGIN:
    return (u64)(i64)begin_mutation(r, (u32)f->a0);
  case FX_PUBLISH:
    if (f->a7) {
      sp3_advance_root();
      g_op.meta_len = enc_commit(P(f->a0), (u16)f->a1, f->a2);
    }
    run_publication(r, &g_op, P(f->a3), (u32)f->a4, P(f->a0), (u16)f->a5, P(f->a6));
    return 0;
  case FX_REFUSE:
    refuse_clean(r, (u32)f->a0);
    return 0;
  case FX_REPLY:
    if (f->a8)
      f->a8 = fold_desc(&g_rpc.f, r->op);
    return fx_exec(f, m);
  default:
    return fx_exec(f, m);
  }
}

void handle_request(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
  struct ufs_fx f;
  static const struct ufs_rg rg[] = {RO(HP->cur),    RO(g_req),     RO(g_rep),
                                     RO(g_rpc.data), RO(g_rpc.cid), RG(U_HEAP, 4096),
                                     RG(AFS_COMMIT_PL, 256)};
  i64 more;
  g_grant = 0;
  if (pva) {
    u_memcpy(g_req, P(pva), 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
  }
  (void)ucf_rpc_begin(SL(g_rpc.m), SL(g_ufs), msg, (i64)rdx, (i64)pva, (i64)sgen, (i64)rtok,
                      (i64)(uintptr_t)g_req);
  do {
    i64 act = ufs_rpc_handle_step(SL(*S), SL(g_rpc), SL(g_req), SL(g_rep), SL(g_sp3_keys),
                                  g_commit_pl, 256);
    more = ucf_rpc_fx(act, SL(g_rpc.m), SL(rg), SL(g_ufs), SL(f), SL(g_rpc.req), SL(*S), SL(g_op));
    u64 r = rpc_exec(&f, g_rpc.m);
    if (f.ret)
      g_rpc.m[f.ret] = r;
  } while (more);
}
