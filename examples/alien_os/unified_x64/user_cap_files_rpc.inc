/* AlienOS Capstone ring-3 AlienFS service: RPC handlers. Included only by user_cap_files.c.
 * Driven by MIR-verified Typed Alien-S FSM ufs_rpc_handle_step in capstone_ufiles_rpc_s.aln over
 * one compact C effect loop. */

extern i64 ufs_rpc_handle_step(u8 *, i64, u8 *, i64, const u8 *, i64, u8 *, i64, const u8 *, i64,
                               u8 *, i64);

struct rpc_ctx {
  u64 m[32];
  u64 h[6];
  u64 pol[4];
  u64 st[4];
  struct req req;
  struct fold f;
  u8 cid[32];
  u8 data[4008];
};

_Static_assert(offsetof(struct req, op) == 0 && offsetof(struct req, plen) == 2 &&
                   offsetof(struct req, src) == 4 && offsetof(struct req, op_id) == 8 &&
                   offsetof(struct req, rtok) == 16 && offsetof(struct req, pl) == 24 &&
                   offsetof(struct req, prov) == 32 &&
                   offsetof(struct afs_ticket_prov, dom_hwm) == 16 &&
                   offsetof(struct afs_ticket_prov, dom_fhwm) == 24 &&
                   offsetof(struct afs_ticket_prov, dom_sinks_ceil) == 32 &&
                   sizeof(struct cap32_mint_req) == 96 &&
                   offsetof(struct cap32_mint_req, space_id) == 24 &&
                   offsetof(struct cap32_mint_req, obj_id) == 32 &&
                   sizeof(struct rpc_ctx) == 4528 && offsetof(struct rpc_ctx, h) == 256 &&
                   offsetof(struct rpc_ctx, pol) == 304 && offsetof(struct rpc_ctx, st) == 336 &&
                   offsetof(struct rpc_ctx, req) == 368 && offsetof(struct rpc_ctx, f) == 464 &&
                   offsetof(struct rpc_ctx, cid) == 488 && offsetof(struct rpc_ctx, data) == 520,
               "req / rpc_ctx / cap32_mint_req ABI mismatch with capstone_ufiles_rpc_s.aln");

static struct rpc_ctx g_rpc;

void handle_request(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
  if (pva) {
    u_memcpy(g_req, (const void *)(uintptr_t)pva, 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
  }
  u64 *m = g_rpc.m;
  u_memset(m, 0, sizeof g_rpc.m);
  m[1] = (u64)msg;
  m[2] = rdx;
  m[3] = pva != 0;
  m[4] = sgen;
  m[5] = rtok;
  m[6] = (u64)g_store_halted;
  m[7] = g_sb_seq;
  m[8] = (u64)g_sp3_nkeys;
  m[9] = (u64)(uintptr_t)g_req;
  const struct cap_fs_grant_row *g = 0;
  for (;;) {
    i64 act =
        ufs_rpc_handle_step((u8 *)S, sizeof *S, (u8 *)&g_rpc, sizeof g_rpc, g_req, 4096, g_rep,
                            4096, (const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_commit_pl, 256);
    if (act == 0) {
      if (m[20] == 1u) {
        reply_err(&g_rpc.req, (u16)m[21], OUTCOME_CLEAN_NONE);
        if (m[22] && g_v21_mode)
          (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
      } else if (m[20] == 2u) {
        reply_ok(&g_rpc.req, m[21], (u16)m[22], g_rep, m[18],
                 m[19] ? fold_desc(&g_rpc.f, g_rpc.req.op) : 0);
      } else if (m[20] == 3u) {
        refuse_clean(&g_rpc.req, (u32)m[21]);
      }
      return;
    }
    if (act == 1) {
      struct afs_ticket_prov *tp = (struct afs_ticket_prov *)(uintptr_t)(U_HEAP + 1024);
      m[23] = sys3(SYS_CAP32_OP, CAP32_OP_TICKET_PROV, rtok, U_HEAP + 1024) == 0 &&
              tp->caller_id == g_rpc.req.src && tp->caller_gen == sgen;
      if (m[23])
        g_rpc.req.prov = *tp;
    } else if (act == 2) {
      g = grant_for(g_rpc.req.src, m[20]);
      fold_init(&g_rpc.f, g);
      m[23] = g ? ((u64)g->op_mask | ((u64)g->sink_mask << 32) | (1ull << 63)) : 0ull;
    } else if (act == 3) {
      if (m[20] == 0u)
        m[23] = (u64)afs_label_ok(g_rpc.req.pl + 20, (i64)m[21]);
      else if (m[20] == 1u)
        m[23] = (u64)afs_name_ok(g_rpc.req.pl + 12, (i64)m[21]);
      else
        m[23] =
            (u64)afs_idx_lower((const u8 *)g_sp3_keys, sizeof g_sp3_keys, g_sp3_nkeys, (i64)m[21]);
    } else if (act == 4) {
      m[23] = (u64)(i64)obj_check(g_rpc.req.src, g, m[21], (const u8 *)S + m[20], m[22] & 0xffffu,
                                  m[22] >> 16);
    } else if (act == 5) {
      if (m[20] == 0u)
        eff_policy(m[21], (const u8 *)S + m[22], &m[14], &m[15], &m[16], &m[17]);
      else if (m[20] == 1u)
        fold_add(&g_rpc.f, m[21], (const u8 *)S + m[22]);
      else
        m[23] = count_visible(g_rpc.req.src, m[21], m[22], &g_rpc.f);
    } else if (act == 6) {
      m[23] = (u64)(i64)mutate_ok(&g_rpc.req, g, m[10], m[11], m[12], m[13], m[14], m[15], m[16],
                                  m[17], m[18], m[19], m[20]);
    } else if (act == 7) {
      m[23] = (u64)(i64)blob_read((const u8 *)S + m[20], m[21], g_rep + m[22], (u32)m[19]);
    } else if (act == 8) {
      m[23] = (u64)(i64)begin_mutation(&g_rpc.req, (u32)m[20]);
    } else if (act == 9) {
      aosb1_leaf_cid(g_rpc.data, (size_t)m[20], g_rpc.cid);
    } else if (act == 10) {
      if (m[20] == 0u) {
        const struct afs_obj *o = &S->objs[m[21]];
        sp3_advance_root();
        struct pubop op = {
            m[22] ? 1 : 2, 2,         3,           g_rpc.data,
            (u32)m[22],    g_rpc.cid, g_commit_pl, enc_commit(o->meta, o->meta_len, 0)};
        run_publication(&g_rpc.req, &op, g_rpc.cid, (u32)m[22], o->meta, (u16)m[19], g_rep);
      } else if (m[20] == 1u) {
        sp3_advance_root();
        struct pubop op = {2, 2, 3, 0, 0, 0, g_commit_pl, enc_commit(0, 0, m[21])};
        run_publication(&g_rpc.req, &op, 0, 0, 0, 0, 0);
      } else {
        struct pubop op = {3, 6, 3, 0, 0, 0, g_commit_pl, (u32)m[21]};
        run_publication(&g_rpc.req, &op, 0, 0, 0, (u16)m[22], m[22] ? g_rep : 0);
      }
      return;
    } else if (act == 11) {
      if (m[20] == 0u) {
        m[23] = (u64)sys3(SYS_CAP32_OP, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2ull, 0ull);
      } else {
        u_memcpy((void *)(uintptr_t)(U_HEAP + 2048), g_rpc.req.pl, sizeof(struct cap32_mint_req));
        m[23] = (u64)sys3(SYS_CAP32_OP, CAP32_OP_MINT, U_HEAP + 2048, 0ull);
      }
    }
  }
}
