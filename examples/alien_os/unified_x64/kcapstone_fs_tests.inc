/* AlienOS Capstone ring-3 AlienFS live KVM tests (included by kcapstone.c ONLY under #ifdef
 * CAPSTONE_W1_TESTS so release unified.elf carries zero test symbols). Pure test step-machines,
 * envelope/payload packers, and Section 2.2 assertion tables live in freestanding MIR-verified
 * Typed Alien-S (capstone_kt_afs_{ops,v21,auth}_s.aln); this file holds only kernel
 * RPC/IPC/spinlock/atomic/SMP drivers and compile-time ABI locks for Modes 193..212. */

/* Freestanding MIR-verified Typed Alien-S test leaves (capstone_kt_afs_{ops,v21,auth}_s.aln). */
extern i64 kt_afs_pattern_fill(u8 *b, i64 bl, i64 n, i64 seed);
extern i64 kt_afs_pattern_eq(const u8 *b, i64 bl, i64 off, i64 n, i64 seed);
extern i64 kt_afs_pack_path(u8 *b, i64 bl, i64 sid, const u8 *p, i64 psl, i64 pl);
extern i64 kt_afs_pack_create(u8 *b, i64 bl, i64 sid, i64 cs, const u8 *p, i64 psl, i64 pl,
                              const u8 *d, i64 dsl, i64 dl);
extern i64 kt_afs_pack_write(u8 *b, i64 bl, i64 sid, i64 oid, const u8 *d, i64 dsl, i64 dl);
extern i64 kt_afs_pack_env(u8 *pg, i64 pgl, i64 op, i64 eft, i64 sid, i64 sgen, i64 a0, i64 a3,
                           const u8 *pl, i64 plsl, i64 pln);
extern i64 kt_afs_pack_consent_req(u8 *o, i64 ol, i64 rg, i64 evg, i64 eg, i64 pk, i64 em,
                                   const u8 *cid, i64 cl);
extern i64 kt_afs_pack_mint_req(u8 *o, i64 ol, i64 tid, i64 dg, i64 em, const u8 *cid, i64 cl);
extern i64 kt_afs_ops_fsm_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);
extern i64 kt_afs_v21_fsm_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, const u8 *r, i64 rl);
extern i64 kt_afs_v21_ks_branch_prep(i64 st, u8 *r, i64 rl, u8 *m, i64 ml, i64 g, u8 *c, i64 cl);
extern i64 kt_afs_v21_ks_branch_check(i64 st, const u8 *r, i64 rl, i64 rc);
extern i64 kt_afs_kstate_save(u8 *k, i64 kl, const u8 *r, i64 rl, const u8 *m, i64 ml, const u8 *sp,
                              i64 spl, const u8 *mo, i64 mol, i64 fc);
extern i64 kt_afs_kstate_restore(const u8 *k, i64 kl, u8 *r, i64 rl, u8 *m, i64 ml, u8 *sp, i64 spl,
                                 u8 *mo, i64 mol);
extern i64 kt_afs_tticket_init(u8 *tk, i64 tl, i64 pk, i64 rg, i64 fg, i64 sep, i64 sg, i64 ex);
extern i64 kt_afs_desc_gate_prep(i64 st, u8 *tk, i64 tl, u8 *tp, i64 tpl, const u8 *sp, i64 spl,
                                 const u8 *m, i64 ml, u8 *c, i64 cl, const u8 *gn, i64 gl);
extern i64 kt_afs_desc_gate_check(i64 st, i64 rc);
extern i64 kt_afs_resv_matrix_step(u8 *s, i64 sl, u8 *a, i64 al, u8 *p, i64 pl, u8 *tk, i64 tl,
                                   u8 *m, i64 ml, u8 *r, i64 rl, u8 *tb, i64 tbl);
extern i64 kt_afs_v21_plan_prep(i64 st, u8 *p, i64 pl, u8 *tk, i64 tl, const u8 *m, i64 ml, u8 *d,
                                i64 dl);
extern i64 kt_afs_v21_plan_check(i64 st, i64 rc);
extern i64 kt_afs_recv_pinned_prep(i64 st, u8 *tk, i64 tl, u8 *d, i64 dl, u8 *dm, i64 dml, i64 fg);
extern i64 kt_afs_recv_pinned_check(i64 r0, i64 r1, i64 r2, i64 r3, i64 fti);
extern i64 kt_afs_tickets_bp_fill(u8 *t, i64 tl, i64 fg, i64 ex, i64 nt, u8 *io, i64 il);
extern i64 kt_afs_tickets_bp_free(u8 *t, i64 tl, u8 *ep, i64 el, const u8 *ii, i64 il);
extern i64 kt_afs_recv_dep_prep(i64 st, u8 *d, i64 dl, u8 *dm, i64 dml, u8 *sv, i64 sl, i64 m,
                                i64 bg);
extern i64 kt_afs_recv_dep_check(i64 lv, i64 st, i64 pn, i64 e8, i64 e8p, i64 ok);
extern i64 kt_afs_l4_attach_prep(i64 st, u8 *tk, i64 tl, u8 *d, i64 dl, i64 ig, i64 fg, i64 ex);
extern i64 kt_afs_l4_attach_check(i64 grc, const u8 *fo, i64 fl, i64 fg, i64 syn);
extern i64 kt_afs_ipc_sinks_prep(i64 st, u8 *ad, i64 al, u8 *dd, i64 dl, u8 *r, i64 rl, u8 *sv,
                                 i64 sl, i64 ds);
extern i64 kt_afs_tdev_init(u8 *tk, i64 tl, i64 sol, i64 ids, i64 rg, i64 dg, i64 tok, i64 ep,
                            i64 ex);

/* Compile-time ABI locks for Typed Alien-S test leaf layouts and constants. */
_Static_assert(sizeof(struct afs_resv) == 184 && sizeof(struct afs_meta) == 96 &&
                   AFS_SP_LEN == 36 && sizeof(g_space_mut_owner_gen) == 32 &&
                   sizeof(struct reply_ticket) == 208 && sizeof(struct afs_mut_plan) == 176 &&
                   sizeof(struct dom) == 1256 && sizeof(struct cap_ipc_env) == 72 &&
                   sizeof(struct consent_ticket_req) == 120 &&
                   sizeof(struct cap32_mint_req) == 96 && sizeof(struct afs_fold) == 48 &&
                   DOM_INIT == 2u && DOM_FILES == 3u && DOM_ALIEN_PIC == 6u && DOM_DISPLAY == 14u &&
                   DOM_BLK_DRV == 40u && BLK_OP_READ == 0 && BLK_OP_WRITE == 1 &&
                   KS_OP_AOSK_STAGE_ROOT == 9u && KS_OP_AOSK_COMMIT == 10u &&
                   CAP32_OP_SPACE_MUT_RECOVER == 6u && CAP32_OP_SNAPSHOT_SPACE_EPOCH == 7u &&
                   CAP32_OP_STORE_FENCE == 8u && CAP32_SPACES_ALL == 0x10eu &&
                   REPLY_TICKET_SHARED == 56u && AOS_ENOMEM == -12 && MOVE_SLOT_FREE == 0u &&
                   MOVE_SLOT_RESERVED == 1u && CAP_ERR_DEV_TIMEOUT == 25u &&
                   offsetof(struct cap_ipc_env, flags) == 14 &&
                   offsetof(struct cap_ipc_env, src_dom_id) == 16 &&
                   offsetof(struct cap_ipc_env, src_dom_gen) == 24 &&
                   offsetof(struct cap_ipc_env, arg3) == 64 &&
                   offsetof(struct consent_ticket_req, photo_cid) == 88 &&
                   offsetof(struct cap32_mint_req, photo_cid) == 64,
               "kcapstone_fs_tests.inc ABI mismatch with capstone_kt_afs_*_s.aln");

static u8 g_afs_rep[4096];

/* Transport-level refusal (the kernel refused the send or the reply never came): 0x10000 + -AOS_*
 * code. */
#define AFS_SEND_ERR(rc) (0x10000u + (u32)(-(rc)))
#define KT_SL(x) ((u8 *)&(x)), (i64)sizeof(x)
#define KT_CSL(x) ((const u8 *)&(x)), (i64)sizeof(x)

static void afs_req(int ok, const char *tag, i64 v) {
  if (!ok)
    test_fail(tag, v);
}

static int afs_cut_cycle(unsigned init_s, u64 oid, const char *path, u32 len, u32 k, u32 mask,
                         u32 rk, u32 rmask, u32 seed, u32 old_seed, u32 *rcuts);
static void afs_wait_files_dead(void);
static u32 afs_cut_port_stat(void);
static int afs_wait_ready_or_dead(u64 timeout_ms);
static i64 afs_send_req_ex(unsigned s, u16 op, const u8 *pl, u16 plen, u64 op_id, u64 eft,
                           u64 *tok);
static void afs_wait_queued(u64 tok, const char *tag);
static i64 afs_recv_tok_ex(unsigned s, u64 tok, u32 *src, u64 *pva, const char *to_tag);

static u16 afs_strlen(const char *s) {
  u16 n = 0;
  while (s[n])
    ++n;
  return n;
}

static u32 afs_call(unsigned src_s, u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *outc,
                    u32 *rlen) {
  u64 pva = 0, oc = 0xffffu;
  u32 err = 0xffffu;
  memset(g_afs_rep, 0, sizeof g_afs_rep);
  i64 rep =
      w3_rpc_env(src_s, CAP_EP_FILES, DOM_FILES, op, 0, pl, plen, op_id, &pva, &err, &oc, 0, 15000);
  if (rep < 0)
    return AFS_SEND_ERR(rep);
  if (rlen)
    *rlen = (u32)(((u64)rep >> 32) & 0xffffu);
  if (outc)
    *outc = oc;
  if (pva) {
    (void)dom_copy_from_user(src_s, g_afs_rep, pva, sizeof g_afs_rep);
    (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
  }
  return err;
}

static u16 afs_path_req(u8 *b, u64 sid, const char *path) {
  u16 n = afs_strlen(path);
  return (u16)kt_afs_pack_path(b, (i64)(12u + n), (i64)sid, (const u8 *)path, (i64)n, (i64)n);
}

static u32 afs_create(unsigned s, const char *path, const u8 *data, u16 dl, u64 op_id, u64 *oid) {
  static u8 b[20 + 64 + 1024];
  u16 n = afs_strlen(path);
  u16 plen = (u16)kt_afs_pack_create(KT_SL(b), 3, (i64)(1ull | (31ull << 32)), (const u8 *)path,
                                     (i64)n, (i64)n, data, (i64)dl, (i64)dl);
  u64 oc = 0;
  u32 e = afs_call(s, OP_FS_CREATE, b, plen, op_id, &oc, 0);
  if (e == 0 && oid)
    *oid = g64(g_afs_rep + 72, 0);
  return (e == 0 && oc != OUTCOME_COMMITTED) ? 0xfffeu : e;
}

static u32 afs_write(unsigned s, u64 oid, const u8 *data, u16 dl, u64 op_id, u64 *rev) {
  static u8 b[20 + 4096];
  u16 plen = (u16)kt_afs_pack_write(KT_SL(b), 3, (i64)oid, data, (i64)dl, (i64)dl);
  u32 e = afs_call(s, OP_FS_WRITE, b, plen, op_id, 0, 0);
  if (e == 0 && rev)
    *rev = g64(g_afs_rep + 72, 0);
  return e;
}

static u32 afs_read(unsigned s, const char *path, u64 op_id, u32 *dlen) {
  u8 b[12 + 64];
  u32 e = afs_call(s, OP_FS_READ, b, afs_path_req(b, 3, path), op_id, 0, 0);
  if (dlen)
    *dlen = e == 0 ? cap_rd_u16(g_afs_rep + 72, 0) : 0;
  return e;
}

static void afs_check_ttls(void) {
  static const u16 muts[5] = {OP_FS_CREATE, OP_FS_WRITE, OP_FS_DELETE, OP_FS_SNAP_CREATE,
                              OP_FS_SNAP_DELETE};
  for (u32 i = 0; i < 5; ++i)
    afs_req(cap_ticket_ttl_ns(DOM_FILES, muts[i]) == 2000000000ull, "afs_ttl_mut", muts[i]);
  afs_req(cap_ticket_ttl_ns(DOM_FILES, OP_FS_READ) == 500000000ull &&
              cap_ticket_ttl_ns(DOM_FILES, OP_FS_SNAP_READ) == 500000000ull,
          "afs_ttl_read", 0);
}

static void afs_cut1_kill(unsigned s, int wait_mode) {
  u64 srf = spin_lock_irqsave(&sched_lock);
  cut1_end_locked(s, END_FAULT, -1);
  spin_unlock_irqrestore(&sched_lock, srf);
  if (wait_mode == 1)
    afs_wait_files_dead();
  else if (wait_mode == 2)
    while (capstone_reaper_step())
      ;
}

static u64 afs_space_bits(int both) {
  u64 m = 0;
  for (unsigned sid = 1; sid <= 3; ++sid) {
    int r = g_space_needs_reconcile[sid] != 0, o = (g_space_epoch[sid] & 1ull) != 0;
    if (both ? (r && o) : (r || o))
      m |= (1ull << (sid - 1));
  }
  return m;
}

static int afs_free_slot(const char *tag) {
  for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
    if (g_tickets[i].state == TICKET_FREE)
      return (int)i;
  if (tag)
    test_fail(tag, 0);
  return -1;
}

static i64 afs_dev_sub(u64 bg, u64 bop, u64 sec, u64 tok, int *rl_out) {
  u64 tk_o = 0, rv_o = 0;
  int rl = 0;
  u64 srf = spin_lock_irqsave(&sched_lock);
  i64 r = capstone_afs_dev_submit_locked(bg, bop, sec, tok, &tk_o, &rv_o, &rl);
  spin_unlock_irqrestore(&sched_lock, srf);
  if (rl_out)
    *rl_out = rl;
  return r;
}

static u64 afs_v21_spawn_mint(unsigned init_s, int *out_slot, const char *tsp, const char *tsl,
                              const char *tcp) {
  afs_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, tsp, -1);
  int fs = find_live_slot_by_dom_id(DOM_FILES);
  afs_req(fs >= 0, tsl, fs);
  u64 fcap = kkeystore_test_mint_files_cap(doms[(unsigned)fs].dom_gen);
  afs_req(fcap != 0ull, tcp, 0);
  if (out_slot)
    *out_slot = fs;
  return fcap;
}

static int afs_v21_spawn_attach_files(unsigned init_s, int is_respawn) {
  u64 fcap = afs_v21_spawn_mint(init_s, 0, is_respawn ? "v21_afs_respawn" : "v21_afs_files_spawn",
                                is_respawn ? "v21_afs_respawn_slot" : "v21_afs_files_slot",
                                is_respawn ? "v21_afs_respawn_cap" : "v21_afs_mint_cap");
  u8 att[8];
  p64(att, 0, fcap);
  u32 aerr = afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 99ull, 0, 0);
  afs_req(aerr == 0, is_respawn ? "v21_afs_respawn_attach" : "v21_afs_attach", (i64)aerr);
  int files_s = test_wait_svc_ready(DOM_FILES, 15000);
  afs_req(files_s >= 0, is_respawn ? "v21_afs_respawn_rdy" : "v21_afs_files_rdy", files_s);
  return files_s;
}

static void afs_v21_spawn_clients(unsigned init_s, unsigned *out_disp, unsigned *out_ap) {
  unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
  __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
  doms[disp_s].ready_ver = 1ull;
  *out_disp = disp_s;
  *out_ap = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
}

static void afs_v21_boot_svcs(unsigned *out_init, int *out_blk, int *out_files, unsigned *out_disp,
                              unsigned *out_ap) {
  unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
  afs_req(spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) >= 0, "v21_afs_blk_spawn", -1);
  test_start_smp_timer();
  int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 5000);
  afs_req(blk_s >= 0, "v21_afs_blk_rdy", blk_s);
  *out_init = init_s;
  *out_blk = blk_s;
  *out_files = afs_v21_spawn_attach_files(init_s, 0);
  afs_v21_spawn_clients(init_s, out_disp, out_ap);
}

static int afs_v21_respawn_files(unsigned init_s) { return afs_v21_spawn_attach_files(init_s, 1); }

static void afs_set_fault(u64 fk, u64 fv, int on) {
  u32 v = on ? (u32)fv : 0u;
  if (fk == 1 || fk == 7) {
    g_test_files_cut_flush = on ? (u32)(fv & 0xffffu) : 0u;
    g_test_files_cut_mask = (fk == 7 && on) ? (0x100u | (u32)(fv >> 16)) : 0u;
  } else if (fk == 2) {
    g_test_files_fail_flush = v;
  } else if (fk == 3) {
    g_test_v21_ks_cut_op = v;
  } else if (fk == 4) {
    g_test_v21_ks_fail_op = v;
  } else if (fk == 5) {
    g_test_afs_bump_writer = on;
  } else if (fk == 6) {
    g_test_afs_expire_after_end = on;
  }
}

/* Unified driver for Typed Alien-S V1 (is_v21=0) and V2.1 (is_v21=1) AlienFS RPC test
 * step-machines. */
static void afs_run_fsm_args(int is_v21, u64 suite, u64 arg0, u64 arg1, unsigned init_s,
                             unsigned disp_s, unsigned ap_s, int *files_sp, u64 out[3]) {
  static u8 st[256], act[128], pl[4096];
  u64 *a = (u64 *)act;
  unsigned roles[3] = {init_s, disp_s, ap_s};
  memset(st, 0, sizeof st);
  memset(act, 0, sizeof act);
  p64(st, 0, suite);
  p64(st, 16, arg0);
  p64(st, 24, arg1);
  for (;;) {
    i64 kind = is_v21 ? kt_afs_v21_fsm_step(KT_SL(st), KT_SL(act), KT_SL(pl), KT_CSL(g_afs_rep))
                      : kt_afs_ops_fsm_step(KT_SL(st), KT_SL(act), KT_SL(pl), KT_CSL(g_afs_rep));
    if (kind == 0) {
      if (out) {
        out[0] = a[1];
        out[1] = a[2];
        out[2] = a[3];
      }
      return;
    }
    if (kind == 1)
      test_fail((const char *)pl, (i64)a[2]);
    unsigned src_s = roles[a[1] < 3 ? a[1] : 0];
    if (kind == 2) {
      u64 g0 = g_afs_store_gen, fgen0 = (files_sp && *files_sp >= 0) ? doms[*files_sp].dom_gen : 0;
      u64 oc = 0;
      u32 rl = 0;
      afs_set_fault(a[5], a[6], 1);
      a[8] = afs_call(src_s, (u16)a[2], pl, (u16)a[3], a[4], &oc, &rl);
      afs_set_fault(a[5], a[6], 0);
      a[9] = oc;
      a[10] = rl;
      a[11] = g_afs_store_gen;
      a[12] = fgen0;
      a[13] = g0;
    } else if (kind == 3) {
      a[8] = (u64)w1_call_send(src_s, CAP_EP_FILES, a[2], 0, 0, 0);
    } else if (kind == 4) {
      if (a[2] == 0) {
        a[8] = doms[src_s].dom_hwm;
        a[9] = doms[src_s].dom_sinks_ceil;
        a[10] = g_afs_store_gen;
      } else {
        doms[src_s].dom_hwm = (u32)a[3];
        doms[src_s].dom_sinks_ceil = (u32)a[4];
      }
    } else if (kind == 5) {
      afs_wait_files_dead();
      if (a[1] == 0) {
        a[9] =
            (g_space_needs_reconcile[3] ? 1ull : 0ull) | ((g_space_epoch[3] & 1ull) ? 2ull : 0ull);
        a[10] = spawn_from_snapshot(DOM_FILES, (int)init_s) < 0
                    ? 1
                    : ((*files_sp = test_wait_svc_ready(DOM_FILES, 5000)) < 0 ? 2 : 0);
        a[12] =
            (g_space_needs_reconcile[3] ? 1ull : 0ull) | ((g_space_epoch[3] & 1ull) ? 2ull : 0ull);
        a[13] = (files_sp && *files_sp >= 0) ? doms[*files_sp].dom_gen : 0;
      } else {
        a[8] = g_afs_fence;
        if (g_afs_fence)
          *files_sp = afs_v21_respawn_files(init_s);
        a[11] = g_afs_fence;
      }
    } else if (kind == 6) {
      u32 rcuts = 0;
      a[8] = (u64)afs_cut_cycle(init_s, a[1], (const char *)pl, (u32)a[2], (u32)(a[3] & 0xffffu),
                                (u32)(a[4] & 0xffffu), (u32)(a[3] >> 16), (u32)(a[4] >> 16),
                                (u32)a[5], (u32)a[6], &rcuts);
      a[9] = rcuts;
    } else if (kind == 7) {
      u64 tok = 0;
      a[8] = (u64)afs_send_req_ex(src_s, (u16)a[2], pl, (u16)a[3], a[4], a[5], &tok);
      a[9] = tok;
    } else if (kind == 8) {
      afs_wait_queued(a[1], (const char *)pl);
    } else if (kind == 9) {
      u32 src = 0;
      u64 pva = 0;
      int mapped = 0;
      a[8] =
          (u64)afs_recv_tok_ex(src_s, a[2], &src, &pva, pl[0] ? (const char *)pl : "afs_recv_tok");
      if (pva) {
        if (a[3])
          mapped = (int)dom_copy_from_user(src_s, g_afs_rep, pva, 80);
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
      }
      a[9] = src;
      a[10] = pva;
      a[11] = (u64)mapped;
      a[12] = g_afs_store_gen;
      a[13] = doms[src_s].dom_sinks_ceil;
    } else if (kind == 10) {
      u64 sub = a[1];
      if (sub == 0) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i)
          if (g_tickets[i].state == TICKET_QUEUED && g_tickets[i].reply_tok == a[2])
            g_tickets[i].expires_ns = 1;
        spin_unlock_irqrestore(&frame_lock, rf);
      } else if (sub == 1) {
        u64 prf = spin_lock_irqsave(&permit_lock);
        g_space_epoch[a[2]] += a[3];
        spin_unlock_irqrestore(&permit_lock, prf);
      } else if (sub == 2) {
        a[8] = (u64)sys_cap32_op((unsigned)*files_sp, (u32)a[2], a[3], 0);
      } else if (sub == 3) {
        if (a[2] == 2)
          afs_wait_files_dead();
        int tgt = (a[2] == 0) ? *files_sp : find_live_slot_by_dom_id(DOM_BLK_DRV);
        afs_cut1_kill((unsigned)tgt, 0);
        a[8] = (u64)capstone_afs_store_open();
        if (a[3]) {
          if (a[2] == 0)
            afs_wait_files_dead();
          else
            while (capstone_reaper_step())
              ;
        }
      } else if (sub == 4) {
        u64 fg = (files_sp && *files_sp >= 0) ? doms[*files_sp].dom_gen : 0;
        a[8] = g_afs_fence;
        a[9] = (files_sp && *files_sp >= 0)
                   ? __atomic_load_n(&doms[*files_sp].svc_ready, __ATOMIC_SEQ_CST)
                   : 0;
        a[10] = afs_space_bits(1);
        a[11] = afs_space_bits(0);
        a[12] = (u64)capstone_afs_store_open();
        a[13] = (g_afs_fence_gen == fg ? 1ull : 0ull) | (g_afs_frontier_gen == fg ? 2ull : 0ull);
      } else if (sub == 5) {
        a[8] = spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0 ? 1
               : test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0      ? 2
                                                                 : 0;
      } else if (sub == 6) {
        g_test_files_fail_flush = (u32)a[2];
        int r =
            spawn_from_snapshot(DOM_FILES, (int)init_s) < 0 ? -99 : afs_wait_ready_or_dead(5000);
        g_test_files_fail_flush = 0;
        if (r == -1)
          afs_wait_files_dead();
        a[8] = (u64)(i64)r;
      } else if (sub == 7) {
        a[8] = (u64)afs_keystore_gate((unsigned)*files_sp, (u32)a[2]);
      } else if (sub == 8) {
        a[8] = afs_cut_port_stat();
      }
    }
  }
}

static _Noreturn void afs_v21_run_simple(u64 suite, const char *ok_msg) {
  unsigned init_s = 0, disp_s = 0, ap_s = 0;
  int blk_s = -1, files_s = -1;
  afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
  afs_run_fsm_args(1, suite, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  test_stop_smp_timer();
  print(ok_msg);
  poweroff(0);
}

static _Noreturn void afs_end_kv(const char *hdr, const char *k0, u64 v0, const char *k1, u64 v1,
                                 const char *k2, u64 v2, const char *tail) {
  test_stop_smp_timer();
  print(hdr);
  if (k0)
    kv(k0, v0);
  if (k1)
    kv(k1, v1);
  if (k2)
    kv(k2, v2);
  print(tail);
  poweroff(0);
}

static void afs_boot_v1(unsigned *init_s, unsigned *disp_s, int *files_s) {
  int blk_s = -1;
  w3_boot_core_svcs(init_s, &blk_s, 0, files_s, disp_s);
}

static _Noreturn void afs_test_ops(void) {
  if (afs_is_v21_tpm_mode())
    afs_v21_run_simple(0, "CAPSTONE_V21_AFS_OPS_OK create=1 write4004=1 b3963=1 b3964=1 list=1 "
                          "delete=1 snap=1 rights=1 taint=1\n");
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
  afs_check_ttls();
  u64 oid = 0, out[3] = {0};
  u8 b[64];
  afs_req(afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9001, 0, 0) ==
              CAP_ERR_ENOENT,
          "afs_boot_stat0", 0);
  u32 ce = afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20, 9002, &oid);
  afs_req(ce == 0 && oid == 1, "afs_boot_create", (i64)((oid << 20) | ce));
  afs_req(afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9003, 0, 0) == 0 &&
              g64(g_afs_rep, 48) == 1,
          "afs_boot_stat_diag", (i64)g64(g_afs_rep, 48));
  afs_run_fsm_args(0, 0, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_run_fsm_args(0, 1, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_run_fsm_args(0, 7, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_run_fsm_args(0, 2, 0, 0, init_s, disp_s, ap_s, &files_s, out);
  afs_end_kv("CAPSTONE_AFS_OPS_OK", "objs", out[0], "files", (u64)files_s, 0, 0,
             " write4004=1 delete=1 snapshots=1 rights=1 reply_ab=1 pages=2\n");
}

static void afs_wait_files_dead(void) {
  u64 t0 = rdtsc(), lim = 5000ull * tsc_khz;
  while (rdtsc() - t0 < lim) {
    while (capstone_reaper_step())
      ;
    u64 rf = spin_lock_irqsave(&sched_lock);
    i64 dying = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 4, 0);
    spin_unlock_irqrestore(&sched_lock, rf);
    if (find_live_slot_by_dom_id(DOM_FILES) < 0 &&
        __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) < 0 && !dying)
      return;
    __asm__ volatile("sti; hlt; cli" ::: "memory");
  }
  test_fail("afs_cut_not_dead", 0);
}

static _Noreturn void afs_test_cut(void) {
  if (afs_is_v21_tpm_mode())
    afs_v21_run_simple(2,
                       "CAPSTONE_V21_AFS_CRASH_OK pre_stage=1 post_stage_rb=1 commit_fault_l2=1\n");
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  u64 out[3] = {0};
  afs_run_fsm_args(0, 3, 0, 0, init_s, disp_s, 0, &files_s, out);
  afs_run_fsm_args(0, 8, 0, 0, init_s, disp_s, 0, &files_s, 0);
  afs_end_kv("CAPSTONE_AFS_CUT_OK", "cuts", 12, "present", out[0], "absent", out[1],
             " fence=1 recover=1 writable=1 failed_flush_halt=1\n");
}

static _Noreturn void afs_test_compact(void) {
  if (afs_is_v21_tpm_mode()) {
    unsigned init_s = 0, disp_s = 0, ap_s = 0;
    int blk_s = -1, files_s = -1;
    afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
    u64 out[3] = {0};
    afs_run_fsm_args(1, 3, 0, 0, init_s, disp_s, ap_s, &files_s, out);
    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_STRESS_OK bseq_wrap=140 snap_pin=1 quota_made=");
    num(out[0]);
    print(" quota_rollback=1\n");
    poweroff(0);
  }
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  u64 out[3] = {0};
  afs_run_fsm_args(0, 4, 0, 0, init_s, disp_s, 0, &files_s, out);
  afs_end_kv("CAPSTONE_AFS_COMPACT_OK", "writes", out[0], "compactions", out[1], "wrap_cuts",
             out[2], " snap_read=1\n");
}

static _Noreturn void afs_test_reboot(void) {
  if (afs_is_v21_tpm_mode())
    afs_v21_run_simple(1, "CAPSTONE_V21_AFS_REBOOT_OK list=5 read4004=1 b3963=1 b3964=1 snap=1 "
                          "taint=1 post_write=1\n");
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  u64 out[3] = {0};
  afs_run_fsm_args(0, 5, 0, 0, init_s, disp_s, 0, &files_s, out);
  afs_end_kv("CAPSTONE_AFS_REBOOT_OK", "checks", out[0], 0, 0, 0, 0, "\n");
}

/* ---- 512 B volatile/durable sector model cuts (VMM --afs-sector-model) ---- */

/* VMM sector-model status: violations (second write before a flush) | applied cuts << 16. */
static u32 afs_cut_port_stat(void) {
  u32 v;
  __asm__ volatile("inl %1, %0" : "=a"(v) : "d"((u16)0x5f0));
  return v;
}

/* Waits until a Files generation is ready (slot), has died (-1) or the deadline passed (-2). */
static int afs_wait_ready_or_dead(u64 timeout_ms) {
  u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
  while (rdtsc() - t0 < lim) {
    while (capstone_reaper_step()) {
    }
    int s = find_live_slot_by_dom_id(DOM_FILES);
    if (s < 0)
      return -1;
    if (__atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) == 1)
      return s;
    __asm__ volatile("sti; hlt; cli" ::: "memory");
  }
  return -2;
}

/* Respawns Files after a cut (optionally cutting the recovering generation at its rk-th flush with
 * only rmask durable) until a generation is ready; counts recovery-time cuts in *rcuts. */
static void afs_recover_after_cut(unsigned init_s, u32 rk, u32 rmask, u32 *rcuts, u32 tag) {
  for (u32 attempt = 0; attempt < 4u; ++attempt) {
    if (rk && attempt == 0) {
      g_test_files_cut_mask = 0x100u | rmask;
      g_test_files_cut_flush = rk;
    }
    afs_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, "afs_sec_respawn", tag);
    int r = afs_wait_ready_or_dead(8000);
    g_test_files_cut_flush = 0;
    g_test_files_cut_mask = 0;
    if (r >= 0) {
      afs_req(afs_space_bits(0) == 0 && !g_afs_fence, "afs_sec_reopen", tag);
      return;
    }
    afs_req(r != -2, "afs_sec_ready", tag);
    (*rcuts)++;
    afs_wait_files_dead();
  }
  test_fail("afs_sec_never_ready", tag);
}

static int afs_cut_cycle(unsigned init_s, u64 oid, const char *path, u32 len, u32 k, u32 mask,
                         u32 rk, u32 rmask, u32 seed, u32 old_seed, u32 *rcuts) {
  static u8 nd[600];
  u32 tag = (k << 16) | (mask << 8) | (rk << 4) | (seed & 15u);
  (void)kt_afs_pattern_fill(KT_SL(nd), (i64)len, (i64)seed);
  g_test_files_cut_mask = 0x100u | mask;
  g_test_files_cut_flush = k;
  u32 e = afs_write(init_s, oid, nd, (u16)len, 9800 + (seed & 0x3ffu), 0);
  g_test_files_cut_flush = 0;
  g_test_files_cut_mask = 0;
  afs_req(e != 0, "afs_sec_acked", tag);
  afs_wait_files_dead();
  afs_req(g_afs_fence != 0, "afs_sec_fence", tag);
  afs_recover_after_cut(init_s, rk, rmask, rcuts, tag);
  u32 dl = 0;
  afs_req(afs_read(init_s, path, 9790, &dl) == 0 && dl == len, "afs_sec_read", tag);
  if (kt_afs_pattern_eq(KT_CSL(g_afs_rep), 76, (i64)len, (i64)seed))
    return 1;
  if (kt_afs_pattern_eq(KT_CSL(g_afs_rep), 76, (i64)len, (i64)old_seed))
    return 0;
  test_fail("afs_sec_torn", tag);
}

static u64 afs_sector_setup(unsigned *init_s) {
  unsigned disp_s = 0;
  int files_s = -1;
  afs_boot_v1(init_s, &disp_s, &files_s);
  afs_req(afs_cut_port_stat() != 0xffffffffu, "afs_sec_no_model", 0);
  static u8 d0[64];
  (void)kt_afs_pattern_fill(KT_SL(d0), 64, 0);
  u64 oid = 0;
  afs_req(afs_create(*init_s, "sec.log", d0, 64, 9780, &oid) == 0, "afs_sec_create", 0);
  return oid;
}

static _Noreturn void afs_test_sector(void) {
  unsigned init_s = 0;
  u64 oid = afs_sector_setup(&init_s), out[3] = {0};
  afs_run_fsm_args(0, 13, oid, 0, init_s, 0, 0, 0, out);
  afs_end_kv("CAPSTONE_AFS_SECTOR_OK", "subsets", 256, "new", out[0], "old", out[1],
             " frontier=1\n");
}

static _Noreturn void afs_test_sector2(void) {
  unsigned init_s = 0;
  u64 oid = afs_sector_setup(&init_s), out[3] = {0};
  afs_run_fsm_args(0, 14, oid, 0, init_s, 0, 0, 0, out);
  afs_end_kv("CAPSTONE_AFS_SECTOR2_OK", "cycles", out[0], "recovery_cuts", out[1], 0, 0,
             " frontier=1\n");
}

/* ---- Kernel authority negatives (Section 2.2) ---- */

static u8 g_afs_tpage[4096]
    __attribute__((aligned(4096))); /* kernel-identity page standing in for a moved reply */

/* A synthetic live ticket from requester slot `rs` to the live Files generation. */
static void afs_tticket(struct reply_ticket *t, unsigned rs, int files_s, u16 op, u8 sid) {
  u64 packed = (u64)doms[rs].dom_id | ((u64)op << 16) | ((u64)sid << 32);
  (void)kt_afs_tticket_init((u8 *)t, sizeof *t, (i64)packed, (i64)doms[rs].dom_gen,
                            (i64)doms[files_s].dom_gen, (i64)g_space_epoch[sid <= 3 ? sid : 0],
                            (i64)g_afs_store_gen, (i64)(clock_ns() + 5000000000ull));
}

/* Policy-descriptor and success-delivery gate on synthetic Files tickets (steps in
 * capstone_kt_afs_auth_s.aln). */
static void afs_check_descriptor_gate(unsigned init_s, unsigned ap_s, unsigned disp_s,
                                      int files_s) {
  struct reply_ticket t;
  struct afs_fold fo;
  unsigned fsl = (unsigned)files_s, roles[3] = {init_s, ap_s, disp_s};
  int blk_s = find_live_slot_by_dom_id(DOM_BLK_DRV);
  u64 gens[5] = {doms[init_s].dom_gen, doms[ap_s].dom_gen, doms[disp_s].dom_gen,
                 doms[files_s].dom_gen, clock_ns() + 5000000000ull};
  u64 cfg[6];
  i64 r[20];
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 prf = spin_lock_irqsave(&permit_lock);
  for (i64 i = 0; i < 20; ++i) {
    (void)kt_afs_desc_gate_prep(i, KT_SL(t), KT_SL(g_afs_tpage), AFS_SP_SLICE, AFS_SP_LEN,
                                KT_CSL(g_afs_meta), KT_SL(cfg), KT_CSL(gens));
    if ((i64)cfg[5] >= 0)
      __atomic_store_n(&g_afs_fence, (u8)cfg[5], __ATOMIC_RELEASE);
    if (cfg[0] == 0) {
      unsigned rs = roles[cfg[1] < 3 ? cfg[1] : 0];
      r[i] = afs_reply_gate_locked(fsl, (int)rs, &doms[rs], &t, cfg[2], cfg[3],
                                   cfg[4] ? (u64)(uintptr_t)g_afs_tpage : 0, &fo);
    } else if (cfg[0] == 1) {
      r[i] = afs_kernel_reply_gate_locked(fsl, cfg[2]);
    } else {
      r[i] = afs_request_gate_locked(fsl, &doms[blk_s], (u16)cfg[2], 0, 0, 0, 0);
    }
  }
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  for (i64 i = 0; i < 20; ++i)
    if (!kt_afs_desc_gate_check(i, r[i]))
      test_fail("afs_auth_gate", (i64)((i << 8) | (u32)(-r[i])));
}

struct afs_kstate {
  u8 raw[368];
};

static void afs_kstate_save(struct afs_kstate *s) {
  u64 fc = (u64)g_afs_fence | ((u64)g_afs_frontier_poison << 8) | ((u64)g_afs_cut1_mask << 32);
  (void)kt_afs_kstate_save(KT_SL(s->raw), KT_CSL(g_afs_resv), KT_CSL(g_afs_meta), AFS_SP_SLICE,
                           AFS_SP_LEN, KT_CSL(g_space_mut_owner_gen), (i64)fc);
}

static void afs_kstate_restore(const struct afs_kstate *s, int files_s) {
  u64 fc = (u64)kt_afs_kstate_restore(KT_CSL(s->raw), KT_SL(g_afs_resv), KT_SL(g_afs_meta),
                                      AFS_SP_SLICE, AFS_SP_LEN, KT_SL(g_space_mut_owner_gen));
  __atomic_store_n(&g_afs_fence, (u8)(fc & 0xffu), __ATOMIC_RELEASE);
  g_afs_frontier_poison = (u8)((fc >> 8) & 0xffu);
  __atomic_store_n(&g_afs_cut1_mask, (u32)(fc >> 32), __ATOMIC_SEQ_CST);
  __atomic_store_n(&doms[files_s].svc_ready, 1, __ATOMIC_SEQ_CST);
}

static int afs_tdev(int files_s, u16 op, u32 lba) {
  int bs = find_live_slot_by_dom_id(DOM_BLK_DRV), i = afs_free_slot("afs_tdev");
  struct reply_ticket *t = &g_tickets[i];
  (void)kt_afs_tdev_init(KT_SL(*t), (i64)((u64)TICKET_LIVE | ((u64)op << 8)),
                         (i64)((u64)DOM_FILES | ((u64)DOM_BLK_DRV << 32)),
                         (i64)doms[files_s].dom_gen, (i64)doms[bs].dom_gen,
                         (i64)(++g_next_reply_tok), (i64)(++g_ticket_slot_ep[i]),
                         (i64)(clock_ns() + 5000000000ull));
  u64 msg = op == OP_BLK_FLUSH ? (u64)OP_BLK_FLUSH : cap_msg_blk_raw_req(op, lba);
  if (op == OP_BLK_WRITE_4K && g_afs_resv.active &&
      afs_request_gate_locked((unsigned)files_s, &doms[bs], op, msg, 1, 1, 1) != 0)
    test_fail("afs_tdev_gate", lba);
  afs_ticket_admit_locked(t, (unsigned)files_s, &doms[bs], 0, msg, op);
  return i;
}

static i64 afs_tdev_io(int ti, int done) {
  struct reply_ticket *t = &g_tickets[ti];
  u64 bop = t->opcode == OP_BLK_WRITE_4K  ? BLK_OP_WRITE
            : t->opcode == OP_BLK_READ_4K ? BLK_OP_READ
                                          : BLK_OP_FLUSH;
  u64 tok = 0, resv = 0;
  int resv_lost = 0;
  u64 srf = spin_lock_irqsave(&sched_lock);
  i64 r = capstone_afs_dev_submit_locked(t->dst_dom_gen, bop, (u64)t->afs_lba * 8ull, t->reply_tok,
                                         &tok, &resv, &resv_lost);
  spin_unlock_irqrestore(&sched_lock, srf);
  if (resv_lost)
    afs_resv_lost_locked(1);
  if (r == 0 && done >= 0)
    capstone_afs_dev_complete_locked(tok, resv, bop, t->dst_dom_gen, done, 1);
  return r;
}

static int afs_tslot(unsigned rs, int files_s, u16 op, u8 sid) {
  int i = afs_free_slot("afs_tslot");
  afs_tticket(&g_tickets[i], rs, files_s, op, sid);
  g_tickets[i].reply_tok = ++g_next_reply_tok;
  g_tickets[i].slot_ep = ++g_ticket_slot_ep[i];
  g_tickets[i].afs_hwm = (u8)doms[rs].dom_hwm;
  g_tickets[i].afs_fhwm = (u8)doms[rs].dom_fhwm;
  g_tickets[i].afs_sinks = (u8)doms[rs].dom_sinks_ceil;
  static const u8 body[4] = {'r', 'e', 'q', '1'};
  (void)cap_sha256(body, 4, g_tickets[i].afs_req_digest, 32, g_afs_sha_scratch,
                   sizeof g_afs_sha_scratch);
  return i;
}

static void afs_tslot_free(int i) {
  g_tickets[i].state = TICKET_FREE;
  g_ticket_slot_ep[i]++;
}

/* Locked Section 2.2 authority step-machine driver (suite 0=resv_matrix, 1=cut1_serial, 2=dev_gate,
 * 3=writer_freeze, 4=digest_plen_bypass; step logic in capstone_kt_afs_auth_s.aln). */
static u32 afs_run_auth_fsm(u64 suite, unsigned init_s, unsigned ap_s, unsigned disp_s,
                            int files_s) {
  struct afs_kstate ks;
  struct afs_mut_plan p;
  unsigned fsl = (unsigned)files_s;
  static u8 st_b[256], act[128], tag_buf[64];
  u64 *s = (u64 *)st_b, *a = (u64 *)act, bg = afs_live_blk_gen(), pg_pa = 0;
  int slots[5] = {-1, -1, -1, -1, -1}, bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
  if (suite == 4) {
    pg_pa = frame_alloc(KERNEL_TRANSIT);
    if (!pg_pa)
      test_fail("afs_auth_plen_alloc", 0);
    p64(pa_ptr(pg_pa), 72, 3ull);
  }
  spin_lock(&prov_lock);
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 prf = spin_lock_irqsave(&permit_lock);
  afs_kstate_save(&ks);
  int ti = afs_tslot(suite == 3 ? ap_s : init_s, files_s, OP_FS_CREATE, 3);
  struct reply_ticket *t = &g_tickets[ti];
  memset(st_b, 0, sizeof st_b);
  memset(act, 0, sizeof act);
  s[2] = fsl;
  s[3] = doms[init_s].dom_hwm;
  s[4] = doms[init_s].dom_gen;
  s[5] = doms[disp_s].dom_gen;
  s[6] = doms[files_s].dom_gen;
  s[7] = clock_ns();
  s[8] = t->expires_ns;
  s[31] = suite;
  u32 n = 0;
  for (;;) {
    i64 op = kt_afs_resv_matrix_step(KT_SL(st_b), KT_SL(act), KT_SL(p), KT_SL(*t),
                                     KT_SL(g_afs_meta), KT_SL(g_afs_resv), KT_SL(tag_buf));
    if (op == 0) {
      n = (u32)a[1];
      break;
    }
    if (op == 1)
      test_fail((const char *)tag_buf, (i64)a[1]);
    i64 rc = 0;
    if (op == 2)
      rc = afs_plan_locked(fsl, (u32)a[1], &p);
    else if (op == 3)
      rc = afs_begin_locked(fsl, (u32)a[1], a[2]);
    else if (op == 4)
      rc = afs_end_locked(fsl, (u32)a[1], a[2]);
    else if (op == 5)
      rc = afs_recover_locked(fsl, (u32)a[1]);
    else if (op == 6)
      rc = afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3);
    else if (op == 7)
      afs_fence_latch_locked(a[1]);
    else if (op == 8)
      slots[a[1]] = afs_tdev(files_s, (u16)a[2], (u32)a[3]);
    else if (op == 9)
      rc = afs_tdev_io(slots[a[1]], (int)(i64)a[2]);
    else if (op == 10) {
      int si = slots[a[1]];
      capstone_afs_dev_complete_locked(g_tickets[si].reply_tok, g_afs_recover_id, BLK_OP_WRITE,
                                       g_tickets[si].dst_dom_gen, (int)a[2], (int)a[3]);
    } else if (op == 11) {
      struct afs_fold df;
      rc = afs_reply_gate_locked((unsigned)bs, files_s, &doms[files_s], &g_tickets[slots[a[1]]],
                                 cap_msg_blk_rep(OP_BLK_WRITE_4K, CAP_ERR_OK, 0, OUTCOME_COMMITTED),
                                 0, 0, &df);
    } else if (op == 12)
      nb_test_set_tx_owner_locked(0u, (u32)a[1], a[2], (int)a[3]);
    else if (op == 13) {
      if ((i64)a[1] >= 0)
        __atomic_store_n(&g_afs_fence, (u8)a[1], __ATOMIC_RELEASE);
      if (a[2] != 0)
        __atomic_or_fetch(&g_afs_cut1_mask, (u32)a[2], __ATOMIC_SEQ_CST);
    } else if (op == 14) {
      for (unsigned k = 0; k < 5; ++k)
        if (slots[k] >= 0) {
          afs_tslot_free(slots[k]);
          slots[k] = -1;
        }
      afs_kstate_restore(&ks, files_s);
      t->afs_resv = 0;
      t->afs_committed = 0;
    } else if (op == 15) {
      u64 sub = a[1];
      if (sub == 0) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        afs_cut1_halt(fsl, DOM_FILES);
        spin_unlock_irqrestore(&sched_lock, srf);
      } else if (sub == 1) {
        int cti = (i64)a[3] >= 0 ? slots[a[3]] : -1;
        afs_resv_install_locked(doms[files_s].dom_gen, (u32)a[2], cti,
                                cti >= 0 ? g_tickets[cti].reply_tok : 0, cti >= 0 ? 0 : -1);
      } else if (sub == 2) {
        int still = !capstone_afs_store_open() && g_afs_fence;
        spin_unlock_irqrestore(&permit_lock, prf);
        int ser = capstone_afs_halt_serialized();
        prf = spin_lock_irqsave(&permit_lock);
        rc = (i64)(still | (ser << 8));
      } else if (sub == 3) {
        int rl = 0;
        rc = afs_dev_sub(bg, a[2], a[3], a[4], &rl);
        a[10] = (u64)rl;
      } else if (sub == 4) {
        unsigned si = (unsigned)a[2];
        if (a[3] == 0 && slots[si] >= 0) {
          afs_tslot_free(slots[si]);
          slots[si] = -1;
        } else if (a[3] == 1) {
          g_tickets[slots[si]].afs_dev_issued = 0;
          g_tickets[slots[si]].state = TICKET_ORPHAN;
        } else if (a[3] == 2)
          slots[si] = afs_tslot(0, files_s, OP_FS_CREATE, 3);
        else if (a[3] == 3)
          g_tickets[slots[si]].expires_ns = 1;
        else if (a[3] == 4) {
          int rd = afs_free_slot(0);
          slots[si] = rd;
          (void)kt_afs_tdev_init(
              KT_SL(g_tickets[rd]),
              (i64)((u64)TICKET_ORPHAN | ((u64)OP_BLK_READ_4K << 8) | (1026ull << 24)),
              (i64)((u64)DOM_FILES | ((u64)DOM_BLK_DRV << 32)), (i64)doms[files_s].dom_gen, (i64)bg,
              (i64)(++g_next_reply_tok), 0, (i64)(clock_ns() + 5000000000ull));
        } else if (a[3] == 5) {
          int rl = 0;
          rc = afs_dev_sub(bg, BLK_OP_WRITE, a[4], g_tickets[slots[si]].reply_tok, &rl);
          a[10] = (u64)rl;
        }
      } else if (sub == 5) {
        int rd = slots[a[2]];
        u64 rtok = g_tickets[rd].reply_tok;
        u64 rep_m = cap_msg_blk_rep(OP_BLK_READ_4K, CAP_ERR_OK, 0, OUTCOME_COMMITTED);
        afs_kstate_restore(&ks, files_s);
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        i64 early = w1_call_send((unsigned)bs, 0, rep_m, 0, rtok, 0);
        rf = spin_lock_irqsave(&frame_lock);
        int kept = g_tickets[rd].state == TICKET_ORPHAN;
        capstone_afs_dev_complete_locked(rtok, 0, BLK_OP_READ, bg, 1, 1);
        spin_unlock_irqrestore(&frame_lock, rf);
        rc = w1_call_send((unsigned)bs, 0, rep_m, 0, rtok, 0);
        spin_lock(&prov_lock);
        rf = spin_lock_irqsave(&frame_lock);
        prf = spin_lock_irqsave(&permit_lock);
        a[10] = (early == AOS_EAGAIN && kept && g_tickets[rd].state == TICKET_FREE) ? 1 : 0;
        a[11] = (u64)early;
        slots[a[2]] = -1;
      } else if (sub == 6) {
        if (a[2] == 0) {
          a[10] = (u64)capstone_afs_writer_reserved_locked(ap_s);
          spin_unlock_irqrestore(&permit_lock, prf);
          spin_unlock_irqrestore(&frame_lock, rf);
          spin_unlock(&prov_lock);
          rc = w1_call_send(ap_s, CAP_EP_FILES + 1u, (u64)OP_UI_POLL_GESTURE, 0, 0, 0);
          spin_lock(&prov_lock);
          rf = spin_lock_irqsave(&frame_lock);
          prf = spin_lock_irqsave(&permit_lock);
        } else {
          rc = !capstone_afs_writer_reserved_locked(ap_s);
        }
      } else if (sub == 7) {
        (void)kt_afs_tdev_init(KT_SL(*t), (i64)((u64)TICKET_LIVE | ((u64)OP_FS_CREATE << 8)),
                               (i64)((u64)doms[init_s].dom_id | ((u64)DOM_FILES << 32)),
                               (i64)doms[init_s].dom_gen, (i64)doms[files_s].dom_gen,
                               (i64)(++g_next_reply_tok), (i64)(++g_ticket_slot_ep[ti]),
                               (i64)(clock_ns() + 5000000000ull));
        afs_ticket_admit_locked(t, init_s, &doms[files_s], pg_pa,
                                cap_msg_req_env(OP_FS_CREATE, 4025u, 1u), OP_FS_CREATE);
      }
    }
    a[8] = (u64)rc;
    a[9] = g_afs_fence;
  }
  for (unsigned k = 0; k < 5; ++k)
    if (slots[k] >= 0)
      afs_tslot_free(slots[k]);
  afs_tslot_free(ti);
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&prov_lock);
  if (pg_pa) {
    rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pg_pa);
    spin_unlock_irqrestore(&frame_lock, rf);
  }
  return n;
}

/* Receive-time driver-generation check and page-pinned client backpressure (prep/check in
 * capstone_kt_afs_auth_s.aln). */
static void afs_check_recv_dep(int files_s) {
  u8 desc[32], saved[16];
  int fti = -1;
  u64 msg = cap_msg_blk_rep(OP_BLK_FLUSH, CAP_ERR_OK, 0, OUTCOME_COMMITTED);
  struct dom *fd = &doms[files_s];
  spin_lock(&prov_lock);
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 srf = spin_lock_irqsave(&sched_lock);
  u64 bg = afs_live_blk_gen();
  (void)kt_afs_recv_dep_prep(0, desc, sizeof desc, (u8 *)fd, sizeof *fd, saved, sizeof saved,
                             (i64)msg, (i64)bg);
  u64 live = afs_recv_gate_prov_framelocked((unsigned)files_s, desc, &fti);
  (void)kt_afs_recv_dep_prep(1, desc, sizeof desc, (u8 *)fd, sizeof *fd, saved, sizeof saved,
                             (i64)msg, (i64)bg);
  u64 stale = afs_recv_gate_prov_framelocked((unsigned)files_s, desc, &fti);
  spin_unlock_irqrestore(&sched_lock, srf);
  u32 rr = fd->ring_reserved;
  (void)kt_afs_recv_dep_prep(2, desc, sizeof desc, (u8 *)fd, sizeof *fd, saved, sizeof saved, 0, 0);
  i64 pinned = afs_client_admit_locked(fd, 0, 0);
  fd->ring_reserved = rr + 1;
  i64 eighth = afs_client_admit_locked(fd, 1, 1);
  i64 eighth_pre = afs_client_admit_locked(fd, 1, 0);
  fd->ring_reserved = rr;
  (void)kt_afs_recv_dep_prep(3, desc, sizeof desc, (u8 *)fd, sizeof *fd, saved, sizeof saved, 0, 0);
  i64 free_ok = afs_client_admit_locked(fd, 0, 0);
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&prov_lock);
  if (!kt_afs_recv_dep_check((i64)live, (i64)stale, pinned, eighth, eighth_pre, free_ok))
    test_fail("afs_auth_recv_dep", (i64)(((-pinned) << 16) | ((-eighth) << 8) | (u64)(-free_ok)));
}

/* Receive-time classification by pinned ticket opcode, deadline and live provenance (steps in
 * capstone_kt_afs_auth_s.aln). */
static void afs_check_recv_pinned(unsigned init_s, int files_s) {
  u8 desc[32];
  int fti = -1;
  u64 r[4] = {0};
  spin_lock(&prov_lock);
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 srf = spin_lock_irqsave(&sched_lock);
  for (i64 step = 0; step < 4; ++step) {
    int ti = afs_tslot(init_s, files_s, step < 2 ? OP_FS_READ : OP_FS_CREATE, 3);
    u32 saved_hwm = doms[init_s].dom_hwm;
    (void)kt_afs_recv_pinned_prep(step, KT_SL(g_tickets[ti]), KT_SL(desc), KT_SL(doms[init_s]),
                                  (i64)doms[files_s].dom_gen);
    if (step == 2)
      __atomic_or_fetch(&g_afs_cut1_mask, 1u << 31, __ATOMIC_SEQ_CST);
    r[step] = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
    if (step == 2)
      __atomic_and_fetch(&g_afs_cut1_mask, ~(1u << 31), __ATOMIC_SEQ_CST);
    if (step == 3)
      doms[init_s].dom_hwm = saved_hwm;
  }
  spin_unlock_irqrestore(&sched_lock, srf);
  spin_unlock_irqrestore(&frame_lock, rf);
  spin_unlock(&prov_lock);
  if (!kt_afs_recv_pinned_check((i64)r[0], (i64)r[1], (i64)r[2], (i64)r[3], fti))
    test_fail("afs_auth_recv_pinned", (i64)(((r[0] >> 16) & 0xff) << 16 |
                                            ((r[1] >> 16) & 0xff) << 8 | ((r[3] >> 16) & 0xff)));
}

static void afs_v21_check_blk_inflight_guard(unsigned blk_s) {
  u64 f_fl[22] = {[F_RDI] = CAP_BLK, [F_RSI] = BLK_OP_FLUSH};
  u64 f_wr[22] = {[F_RDI] = CAP_BLK, [F_RSI] = BLK_OP_WRITE, [F_RDX] = 8288ull, [F_R10] = U_DMA};
  u64 rf = spin_lock_irqsave(&frame_lock);
  int saved_fl = g_blk_inflight_r3_flush, saved_wr = g_blk_inflight_r3_write;
  g_blk_inflight_r3_flush = 1;
  spin_unlock_irqrestore(&frame_lock, rf);
  u32 inf0 = kkeystore_r3_inflight_count();
  i64 rc_fl = sys_blk_io_cap(blk_s, f_fl);
  int fl_after = g_blk_inflight_r3_flush;
  i64 rc_wr = sys_blk_io_cap(blk_s, f_wr);
  int wr_after = g_blk_inflight_r3_write;
  u32 inf1 = kkeystore_r3_inflight_count();
  rf = spin_lock_irqsave(&frame_lock);
  g_blk_inflight_r3_flush = saved_fl;
  g_blk_inflight_r3_write = saved_wr;
  spin_unlock_irqrestore(&frame_lock, rf);
  afs_req(
      rc_fl == AOS_EBUSY && fl_after == 1 && rc_wr == AOS_EBUSY && wr_after == saved_wr &&
          inf1 == inf0,
      "v21_blk_inflight_guard",
      (i64)(((-rc_fl) << 16) | ((-rc_wr) << 8) | ((u64)(fl_after & 1) << 1) | (u64)(wr_after & 1)));
}

/* Sends one Files request envelope from parked slot s without waiting; returns the send result and
 * the token. */
static i64 afs_send_req_ex(unsigned s, u16 op, const u8 *pl, u16 plen, u64 op_id, u64 eft,
                           u64 *tok) {
  static u8 pg[4096];
  u64 tx = U_HEAP + 104ull * PG;
  (void)kt_afs_pack_env(pg, sizeof pg, op, (i64)eft, doms[s].dom_id, (i64)doms[s].dom_gen, 0,
                        (i64)op_id, pl, plen, plen);
  (void)sys_mem_cap(s, SYS_MEM_UNMAP, tx, 1);
  if (sys_mem_cap(s, SYS_MEM_ALLOC_PAGES, tx, 1) != 1 || !dom_copy_to_user(s, tx, pg, sizeof pg))
    return -1;
  i64 r =
      w1_call_send(s, CAP_EP_FILES, cap_msg_req_env(op, plen, (u16)(op_id & 0x3fffu)), tx, 0, tok);
  (void)sys_mem_cap(s, SYS_MEM_UNMAP, tx, 1);
  return r;
}

/* Waits until Files' reply for `tok` is enqueued to its caller (ticket TICKET_QUEUED). */
static void afs_wait_queued(u64 tok, const char *tag) {
  u64 t0 = rdtsc(), lim = 15000ull * tsc_khz;
  while (rdtsc() - t0 < lim) {
    u64 rf = spin_lock_irqsave(&frame_lock);
    int q = 0;
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i)
      q |= g_tickets[i].state == TICKET_QUEUED && g_tickets[i].reply_tok == tok;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (q)
      return;
    while (capstone_reaper_step()) {
    }
    __asm__ volatile("sti; pause; cli" ::: "memory");
  }
  test_fail(tag, 0);
}

/* Receives the reply for `tok` on slot s (non-blocking poll); returns the reply word, sender and
 * page. */
static i64 afs_recv_tok_ex(unsigned s, u64 tok, u32 *src, u64 *pva, const char *to_tag) {
  u64 t0 = rdtsc(), lim = 15000ull * tsc_khz;
  while (rdtsc() - t0 < lim) {
    u64 rdx = 0, pv = 0, rt = 0;
    i64 rep = w1_call_recv(s, &rdx, &pv, &rt);
    if (rep == AOS_EAGAIN) {
      __asm__ volatile("sti; pause; cli" ::: "memory");
      continue;
    }
    if (rt != tok) {
      if (pv)
        (void)sys_mem_cap(s, SYS_MEM_UNMAP, pv, 1);
      continue;
    }
    *src = (u32)(rdx >> 32);
    *pva = pv;
    return rep;
  }
  test_fail(to_tag, 0);
}

/* Client admission backpressure: at most eight queued client pages per Files generation. */
static void afs_check_backpressure(unsigned init_s, int files_s) {
  u64 idx[8] = {0};
  u64 rf = spin_lock_irqsave(&frame_lock);
  g_next_reply_tok = (u64)kt_afs_tickets_bp_fill(KT_SL(g_tickets), (i64)doms[files_s].dom_gen,
                                                 (i64)(clock_ns() + 5000000000ull),
                                                 (i64)g_next_reply_tok, KT_SL(idx));
  spin_unlock_irqrestore(&frame_lock, rf);
  u8 b[64];
  u32 e = afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9900, 0, 0);
  rf = spin_lock_irqsave(&frame_lock);
  (void)kt_afs_tickets_bp_free(KT_SL(g_tickets), KT_SL(g_ticket_slot_ep), KT_CSL(idx));
  spin_unlock_irqrestore(&frame_lock, rf);
  if (e != AFS_SEND_ERR(AOS_ENOMEM))
    test_fail("afs_auth_backpressure", (i64)e);
}

/* Parks / unparks the live driver (one vCPU: the harness owns the CPU while it runs) so a request
 * stays unread. */
static void afs_park_blk(unsigned blk_s, int park) {
  u64 srf = spin_lock_irqsave(&sched_lock);
  if (park) {
    doms[blk_s].ipc_wait = 0;
    sched_set(st, ST_LEN, blk_s, DS_BLOCKED);
  } else if (g32(st, ST_DOM(blk_s) + D_STATE) == DS_BLOCKED) {
    sched_wake(st, ST_LEN, blk_s);
    for (unsigned c = 0; c < ncpu; ++c)
      kick_cpu(c);
  }
  spin_unlock_irqrestore(&sched_lock, srf);
}

static int afs_check_frontier(unsigned init_s, int files_s) {
  unsigned blk_s = (unsigned)find_live_slot_by_dom_id(DOM_BLK_DRV);
  afs_park_blk(blk_s, 1);
  u64 tok = 0;
  afs_req(w1_call_send((unsigned)files_s, CAP_EP_BLK_DRV,
                       cap_msg_blk_raw_req(OP_BLK_READ_4K, 1026u), 0, 0, &tok) == 0,
          "afs_fr_send", 0);
  afs_cut1_kill((unsigned)files_s, 0);
  afs_req(!capstone_afs_store_open(), "afs_fr_cut1_fence", 0);
  afs_wait_files_dead();
  afs_req(afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0) == 0 &&
              !g_afs_frontier_poison,
          "afs_fr_unread_orphan", 0);
  unsigned pf = w1_spawn_parked(DOM_FILES, (int)init_s);
  afs_req(w1_call_send(pf, CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) == 0, "afs_fr_rflush", 0);
  afs_req(w1_call_send(blk_s, 0, cap_msg_blk_rep(OP_BLK_FLUSH, CAP_ERR_OK, 0, OUTCOME_COMMITTED), 0,
                       tok, 0) == AOS_EPERM,
          "afs_fr_forge", 0);
  afs_req(g_afs_frontier_gen != doms[pf].dom_gen, "afs_fr_forged_settled", 0);
  afs_cut1_kill(pf, 1);
  afs_park_blk(blk_s, 0);
  afs_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, "afs_fr_respawn", 0);
  int fs = test_wait_svc_ready(DOM_FILES, 8000);
  afs_req(fs >= 0 && !g_afs_fence && g_afs_frontier_gen == doms[fs].dom_gen, "afs_fr_recover", fs);
  return fs;
}

static void afs_check_ipc_sinks_ceil(unsigned ap_s, unsigned disp_s) {
  u8 saved[256];
  u64 rf = spin_lock_irqsave(&frame_lock);
  (void)kt_afs_ipc_sinks_prep(0, KT_SL(doms[ap_s]), KT_SL(doms[disp_s]), KT_SL(g_afs_resv),
                              KT_SL(saved), (i64)disp_s);
  spin_unlock_irqrestore(&frame_lock, rf);
  i64 frozen_rc = w1_call_send(ap_s, CAP_EP_DISPLAY, (u64)OP_UI_POLL_GESTURE, 0, 0, 0);
  rf = spin_lock_irqsave(&frame_lock);
  (void)kt_afs_ipc_sinks_prep(1, KT_SL(doms[ap_s]), KT_SL(doms[disp_s]), KT_SL(g_afs_resv),
                              KT_SL(saved), (i64)disp_s);
  spin_unlock_irqrestore(&frame_lock, rf);
  afs_req(frozen_rc == AOS_EAGAIN, "h1_ipc_frozen_sinks", frozen_rc);
  afs_req(doms[disp_s].dom_sinks_ceil == 31u, "h1_ipc_frozen_mut",
          (i64)doms[disp_s].dom_sinks_ceil);
  u64 tok = 0, rdx = 0, pva = 0, rtok = 0, tx_va = U_HEAP + 106ull * PG;
  i64 ok_rc = w1_call_send(ap_s, CAP_EP_DISPLAY, (u64)OP_UI_POLL_GESTURE, 0, 0, &tok);
  afs_req(ok_rc == 0 && doms[disp_s].dom_sinks_ceil == 5u, "h1_ipc_narrow_sinks",
          (i64)(((-ok_rc) << 16) | doms[disp_s].dom_sinks_ceil));
  (void)w1_call_recv(disp_s, &rdx, &pva, &rtok);
  if (pva)
    (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
  rf = spin_lock_irqsave(&frame_lock);
  for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i)
    if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].reply_tok == tok)
      afs_tslot_free((int)i);
  spin_unlock_irqrestore(&frame_lock, rf);
  afs_req(sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) == 1, "l1_alloc", -1);
  i64 w0 = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (24ull << 32), 0, 0, 0);
  i64 d0 = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (16ull << 32), 0, 0, 0);
  i64 wb = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (4025ull << 32), tx_va, 0, 0);
  i64 db = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (4025ull << 32), tx_va, 0, 0);
  (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, tx_va, 1);
  (void)kt_afs_ipc_sinks_prep(2, KT_SL(doms[ap_s]), KT_SL(doms[disp_s]), KT_SL(g_afs_resv),
                              KT_SL(saved), (i64)disp_s);
  afs_req(w0 == AOS_EINVAL && d0 == AOS_EINVAL && wb == AOS_EINVAL && db == AOS_EINVAL,
          "l1_mut_admit", (i64)(((-w0) << 24) | ((-d0) << 16) | ((-wb) << 8) | (-db)));
}

/* Section 2.2 keystore-gate branches driven by capstone_kt_afs_v21_s.aln. */
static u32 afs_v21_ks_gate_branches(unsigned fs) {
  struct afs_kstate ks;
  u64 gen = doms[fs].dom_gen, cfg[3];
  u32 bad = 0;
  u64 rf = spin_lock_irqsave(&frame_lock);
  u64 prf = spin_lock_irqsave(&permit_lock);
  afs_kstate_save(&ks);
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  for (i64 step = 0; step < 12; ++step) {
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    (void)kt_afs_v21_ks_branch_prep(step, KT_SL(g_afs_resv), KT_SL(g_afs_meta), (i64)gen,
                                    KT_SL(cfg));
    if ((i64)cfg[1] >= 0)
      __atomic_store_n(&g_afs_fence, (u8)cfg[1], __ATOMIC_RELEASE);
    if (cfg[2])
      __atomic_or_fetch(&g_afs_cut1_mask, 1u << 31, __ATOMIC_SEQ_CST);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    bad |= (u32)kt_afs_v21_ks_branch_check(step, KT_CSL(g_afs_resv),
                                           afs_keystore_gate(fs, (u32)cfg[0]));
  }
  rf = spin_lock_irqsave(&frame_lock);
  prf = spin_lock_irqsave(&permit_lock);
  afs_kstate_restore(&ks, (int)fs);
  spin_unlock_irqrestore(&permit_lock, prf);
  spin_unlock_irqrestore(&frame_lock, rf);
  return bad;
}

static _Noreturn void afs_v21_test_auth(void) {
  unsigned init_s = w1_spawn_parked(DOM_INIT, -1), disp_s = 0, ap_s = 0;
  afs_req(spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) >= 0, "v21_auth_blk_spawn", -1);
  test_start_smp_timer();
  int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 5000), fs_slot = -1;
  afs_req(blk_s >= 0, "v21_auth_blk_rdy", blk_s);
  u64 fcap = afs_v21_spawn_mint(init_s, &fs_slot, "v21_auth_files_spawn", "v21_auth_files_slot",
                                "v21_auth_mint_cap");
  afs_run_fsm_args(1, 4, fcap, 0, init_s, 0, 0, &fs_slot, 0);

  u8 att[8];
  p64(att, 0, fcap);
  afs_req(afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 9905, 0, 0) == 0, "v21_auth_attach_ok",
          0);
  afs_req(__atomic_load_n(&doms[(unsigned)fs_slot].svc_ready, __ATOMIC_SEQ_CST) != 0 ||
              afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 9907, 0, 0) ==
                  AFS_SEND_ERR(AOS_EAGAIN),
          "v21_l5_double_attach", 0);
  int files_s = test_wait_svc_ready(DOM_FILES, 15000);
  afs_req(files_s >= 0, "v21_auth_files_rdy", files_s);
  afs_v21_spawn_clients(init_s, &disp_s, &ap_s);
  afs_req(afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20u, 9906, 0) == 0,
          "v21_auth_boot", 0);
  afs_check_descriptor_gate(init_s, ap_s, disp_s, files_s);

  { /* Direct V2.1 SPACE_MUT_PLAN enforcement (steps in capstone_kt_afs_auth_s.aln). */
    u32 ap_hwm0 = doms[ap_s].dom_hwm, ap_sk0 = doms[ap_s].dom_sinks_ceil;
    struct afs_mut_plan p;
    i64 rcs[7] = {0};
    int bad = 0;
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock);
    int ti = afs_free_slot("v21_auth_plan_ti");
    afs_tticket(&g_tickets[ti], ap_s, files_s, OP_FS_CREATE, 3);
    g_tickets[ti].reply_tok = 0xfeedface0001ull;
    g_tickets[ti].afs_req_digest[0] = 0x42u;
    for (i64 step = 0; step < 7; ++step) {
      (void)kt_afs_v21_plan_prep(step, KT_SL(p), KT_SL(g_tickets[ti]), KT_CSL(g_afs_meta),
                                 KT_SL(doms[ap_s]));
      rcs[step] = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
      bad |= !kt_afs_v21_plan_check(step, rcs[step]);
    }
    g_tickets[ti].afs_committed = g_tickets[ti].afs_resv = 0u;
    afs_tslot_free(ti);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    doms[ap_s].dom_hwm = ap_hwm0;
    doms[ap_s].dom_sinks_ceil = ap_sk0;
    afs_req(!bad, "v21_auth_plan",
            (i64)(((-rcs[0]) << 24) | ((-rcs[1]) << 16) | ((-rcs[2]) << 12) | ((-rcs[3]) << 8) |
                  (-rcs[4])));
  }

  afs_check_ipc_sinks_ceil(ap_s, disp_s);

  { /* Opus L-4: OP_FS_ATTACH_KEYSTORE queue flag + receive-time fence rejection. */
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock), prf = spin_lock_irqsave(&permit_lock);
    u64 saved_rver = doms[files_s].ready_ver, saved_fgen = g_afs_fence_gen,
        saved_ks = g_afs_ks_attach_gen, exp_ns = clock_ns() + 5000000000ull;
    u32 saved_srdy = __atomic_load_n(&doms[files_s].svc_ready, __ATOMIC_SEQ_CST);
    doms[files_s].ready_ver = 0;
    __atomic_store_n(&doms[files_s].svc_ready, 0u, __ATOMIC_SEQ_CST);
    g_afs_ks_attach_gen = 0;
    int ti = afs_free_slot(0), l4_ok = 0;
    if (ti >= 0) {
      u8 desc[32];
      struct afs_fold fo = {0};
      u64 rep_msg = (u64)kt_afs_l4_attach_prep(0, KT_SL(g_tickets[ti]), KT_SL(desc),
                                               (i64)doms[init_s].dom_gen,
                                               (i64)doms[files_s].dom_gen, (i64)exp_ns);
      i64 grc = afs_reply_gate_locked((unsigned)files_s, (int)init_s, &doms[init_s], &g_tickets[ti],
                                      rep_msg, 0, 0, &fo);
      (void)kt_afs_l4_attach_prep(1, KT_SL(g_tickets[ti]), KT_SL(desc), (i64)doms[init_s].dom_gen,
                                  (i64)doms[files_s].dom_gen, (i64)exp_ns);
      g_afs_fence_gen = doms[files_s].dom_gen;
      u64 srf = spin_lock_irqsave(&sched_lock);
      int fti = -1;
      u64 syn = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
      spin_unlock_irqrestore(&sched_lock, srf);
      l4_ok = (int)kt_afs_l4_attach_check(grc, KT_CSL(fo), (i64)doms[files_s].dom_gen, (i64)syn);
      afs_tslot_free(ti);
    }
    g_afs_ks_attach_gen = saved_ks;
    g_afs_fence_gen = saved_fgen;
    doms[files_s].ready_ver = saved_rver;
    __atomic_store_n(&doms[files_s].svc_ready, saved_srdy, __ATOMIC_SEQ_CST);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    afs_req(l4_ok, "v21_auth_l4_attach_queue", 0);
  }

  (void)afs_run_auth_fsm(4, init_s, ap_s, disp_s, files_s);
  afs_v21_check_blk_inflight_guard((unsigned)blk_s);
  afs_run_fsm_args(0, 11, 1, 0, init_s, disp_s, ap_s, &files_s, 0);
  u32 ksb = afs_v21_ks_gate_branches((unsigned)files_s);
  afs_req(ksb == 0u, "v21_auth_ks_branches", (i64)ksb);
  afs_run_fsm_args(1, 5, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_end_kv("CAPSTONE_V21_AFS_AUTH_OK l5=4 gate=20 plan=4 fold=1 writedown=1 prov_race=1 "
             "store_fence=1\n",
             0, 0, 0, 0, 0, 0, "");
}

static _Noreturn void afs_test_auth(void) {
  if (afs_is_v21_tpm_mode())
    afs_v21_test_auth();
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
  afs_req(afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20, 9890, 0) == 0,
          "afs_auth_boot", 0);
  afs_check_descriptor_gate(init_s, ap_s, disp_s, files_s);
  u32 matrix = afs_run_auth_fsm(0, init_s, ap_s, disp_s, files_s);
  (void)afs_run_auth_fsm(4, init_s, ap_s, disp_s, files_s);
  (void)afs_run_auth_fsm(2, init_s, ap_s, disp_s, files_s);
  afs_check_recv_dep(files_s);
  afs_check_recv_pinned(init_s, files_s);
  (void)afs_run_auth_fsm(1, init_s, ap_s, disp_s, files_s);
  afs_check_backpressure(init_s, files_s);
  afs_run_fsm_args(0, 11, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_check_ipc_sinks_ceil(ap_s, disp_s);
  (void)afs_run_auth_fsm(3, init_s, ap_s, disp_s, files_s);
  afs_run_fsm_args(0, 9, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_run_fsm_args(0, 10, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  afs_run_fsm_args(0, 12, 0, 0, init_s, disp_s, ap_s, &files_s, 0);
  files_s = afs_check_frontier(init_s, files_s);
  u32 ea = afs_create(init_s, "after.log", (const u8 *)"ok", 2, 9920, 0);
  afs_req(ea == 0, "afs_auth_after", (i64)ea);
  afs_end_kv("CAPSTONE_AFS_AUTH_OK gate=20", "matrix", matrix, 0, 0, 0, 0,
             " devgate=1 recv_pinned=1 cut1_serial=1 backpressure=1 fold=1 writedown=1 prov_race=1 "
             "freeze=1 queued=1 lost_ack=1 egress=1 drv_fence=1 failed_recovery_flush=1 "
             "frontier=1\n");
}

static _Noreturn void afs_test_picker(void) {
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  u64 out[3] = {0};
  afs_run_fsm_args(0, 6, 0, 0, init_s, disp_s, 0, &files_s, out);
  afs_end_kv("CAPSTONE_AFS_PICKER_OK", "objs", out[0], "pages", out[1], 0, 0,
             " legacy_size=1 stale=1\n");
}

static _Noreturn void afs_test_pcut(u32 k, u32 mask) {
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  afs_run_fsm_args(0, 15, k, mask, init_s, disp_s, 0, &files_s, 0);
  afs_end_kv("CAPSTONE_AFS_PCUT1_OK", "k", k, "mask", mask, 0, 0, " blk_respawn=1\n");
}

static _Noreturn void afs_test_pcut_rec(void) {
  unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
  afs_req(spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) >= 0, "afs_pr_blk_spawn", 0);
  test_start_smp_timer();
  afs_req(test_wait_svc_ready(DOM_BLK_DRV, 3000) >= 0, "afs_pr_blk_cold_ready", 0);
  afs_req(afs_cut_port_stat() != 0xffffffffu, "afs_pr_no_model", 0);
  g_test_files_cut_mask = 0x100u | 0x0fu;
  g_test_files_cut_flush = 3;
  afs_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, "afs_pr_files_spawn", 0);
  int r = afs_wait_ready_or_dead(8000);
  g_test_files_cut_flush = g_test_files_cut_mask = 0;
  afs_req(r == -1, "afs_pr_not_in_repair", r);
  afs_wait_files_dead();
  afs_end_kv("CAPSTONE_AFS_PCUT2_OK repair_cut=1\n", 0, 0, 0, 0, 0, 0, "");
}

static _Noreturn void afs_test_pcut_verify(void) {
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  u64 out[3] = {0};
  afs_run_fsm_args(0, 16, 0, 0, init_s, disp_s, 0, &files_s, out);
  afs_end_kv("CAPSTONE_AFS_PCUT_OK content=", 0, 0, 0, 0, 0, 0, out[0] ? "new\n" : "old\n");
}

/* Waits until domain slot `s` is genuinely parked so its saved context can be armed safely. */
static void afs_wait_slot_idle(int s) {
  u64 t0 = rdtsc(), lim = 500ull * tsc_khz;
  while (1) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    u32 stv = __atomic_load_n((u32 *)(st + ST_DOM((unsigned)s) + D_STATE), __ATOMIC_ACQUIRE);
    int on_cpu = 0;
    for (unsigned c = 0; c < ncpu; ++c)
      if ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)s)
        on_cpu = 1;
    spin_unlock_irqrestore(&sched_lock, srf);
    if (stv != DS_RUNNING && stv != DS_RUNNABLE && !on_cpu)
      return;
    if (rdtsc() - t0 >= lim)
      test_fail("afs_cut1_smp_park_to", (i64)(((u64)stv << 8) | (u64)on_cpu));
    __asm__ volatile("sti; pause; cli" ::: "memory");
  }
}

static void afs_arm_cut1_handshake(int files_s) {
  afs_wait_slot_idle(files_s);
  __atomic_store_n(&g_test_afs_cut1_entered, 0, __ATOMIC_RELEASE);
  __atomic_store_n(&g_test_afs_cut1_slot, files_s, __ATOMIC_RELEASE);
  __atomic_store_n(&g_test_afs_cut1_pause, 1, __ATOMIC_RELEASE);
}

static void afs_end_cut1_handshake(int *ent, int *clr) {
  *ent = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
  *clr = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
  __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
}

static int afs_cut1_respawn(unsigned init_s, const char *t_sp, const char *t_rdy) {
  afs_wait_files_dead();
  afs_req(spawn_from_snapshot(DOM_FILES, (int)init_s) >= 0, t_sp, 0);
  int fs = test_wait_svc_ready(DOM_FILES, 8000);
  afs_req(fs >= 0, t_rdy, fs);
  return fs;
}

static u64 afs_cut1_stage_req(unsigned disp_s, u64 disp_va, unsigned ap_s, const u8 *cid,
                              const char *tag) {
  struct consent_ticket_req req;
  u64 exp_ms = (clock_ns() / 1000000ull) + 3000ull;
  (void)kt_afs_pack_consent_req(KT_SL(req), (i64)doms[ap_s].dom_gen, g_ev_m_gen,
                                (i64)g_live_egress_epoch, (i64)g_space_epoch[2], (i64)exp_ms, cid,
                                32);
  afs_req(dom_copy_to_user(disp_s, disp_va, &req, sizeof req), tag, 0);
  return exp_ms;
}

static i64 afs_cut1_arm_ticket(unsigned disp_s, u64 disp_va, int files_s, u64 f_va, unsigned ap_s,
                               const u8 *cid, const char *tcp, const char *tarm, const char *tmc) {
  u64 exp_ms = afs_cut1_stage_req(disp_s, disp_va, ap_s, cid, tcp);
  i64 tid = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, disp_va, 0);
  afs_req(tid > 0, tarm, tid);
  struct cap32_mint_req mreq;
  (void)kt_afs_pack_mint_req(KT_SL(mreq), tid, (i64)doms[ap_s].dom_gen, (i64)exp_ms, cid, 32);
  afs_req(dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq), tmc, 0);
  return tid;
}

static u64 afs_cut1_send_list(unsigned init_s, u64 op_id, const char *t_sd, const char *t_wt) {
  u8 pl[24] = {3};
  u64 tok = 0;
  i64 sr = afs_send_req_ex(init_s, OP_FS_LIST, pl, 24, op_id, 0, &tok);
  afs_req(sr == 0, t_sd, sr);
  u64 wt0 = rdtsc();
  while (g32(doms[init_s].ring32, 4) == g32(doms[init_s].ring32, 0) &&
         rdtsc() - wt0 < 5000ull * tsc_khz) {
    while (capstone_reaper_step())
      ;
    __asm__ volatile("sti; pause; cli" ::: "memory");
  }
  afs_req(g32(doms[init_s].ring32, 4) != g32(doms[init_s].ring32, 0), t_wt, 0);
  return tok;
}

static unsigned afs_cut1_armed_cnt(u64 tid) {
  unsigned n = 0;
  for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i)
    if (g_consent_tickets[i].state == CTICKET_ARMED &&
        (!tid || g_consent_tickets[i].ticket_id == tid))
      n++;
  return n;
}

static _Noreturn void afs_test_cut1_smp(void) {
  afs_req(ncpu >= 2, "afs_cut1_smp_ncpu", (i64)ncpu);
  unsigned init_s = 0, disp_s = 0;
  int files_s = -1, ent = 0, clr = 0;
  afs_boot_v1(&init_s, &disp_s, &files_s);
  unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
  u64 disp_va = U_HEAP + 96ull * PG, f_va = U_HEAP + 1024ull;
  afs_req(sys_mem_cap(disp_s, SYS_MEM_ALLOC_PAGES, disp_va, 1) == 1, "afs_cut1_smp_alloc", 0);
  static const u8 test_payload[16] = "AFS_CUT1_STEPC!";
  u8 test_cid[32], cid_scratch[512];
  afs_req(cap_aosb1_leaf(test_payload, 16, test_cid, 32, cid_scratch, sizeof cid_scratch) == 0,
          "afs_cut1_smp_cid", 0);

  (void)afs_cut1_stage_req(disp_s, disp_va, ap_s, test_cid, "afs_cut1_smp_copy1");
  unsigned armed0 = afs_cut1_armed_cnt(0);
  afs_arm_cut1_handshake(files_s);
  i64 rc_create = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, disp_va, 0);
  afs_end_cut1_handshake(&ent, &clr);
  afs_req(rc_create == AOS_EAGAIN && ent == 1 && clr && afs_cut1_armed_cnt(0) == armed0,
          "afs_cut1_smp_create", (i64)(((-rc_create) << 8) | ((u64)ent << 4) | (u64)clr));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn1", "afs_cut1_smp_ready1");

  i64 tid = afs_cut1_arm_ticket(disp_s, disp_va, files_s, f_va, ap_s, test_cid,
                                "afs_cut1_smp_copy2", "afs_cut1_smp_arm", "afs_cut1_smp_mcopy");
  afs_arm_cut1_handshake(files_s);
  i64 rc_mint = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
  afs_end_cut1_handshake(&ent, &clr);
  unsigned sa = afs_cut1_armed_cnt((u64)tid);
  afs_req(rc_mint == AOS_EAGAIN && ent == 1 && clr && sa, "afs_cut1_smp_mint",
          (i64)(((-rc_mint) << 8) | ((u64)ent << 4) | ((u64)clr << 1) | sa));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn2", "afs_cut1_smp_ready2");

  (void)afs_cut1_arm_ticket(disp_s, disp_va, files_s, f_va, ap_s, test_cid, "afs_cut1_smp_copy3",
                            "afs_cut1_smp_arm3", "afs_cut1_smp_mcopy3");
  i64 h_cap32 = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
  afs_req(h_cap32 > 0, "afs_cut1_smp_mint3", h_cap32);
  afs_arm_cut1_handshake(files_s);
  int sc_rc = nb_test_consent_stepc_cut1_race(ap_s, (u64)h_cap32, test_payload, test_cid);
  afs_end_cut1_handshake(&ent, &clr);
  (void)sys_cap32_op(init_s, CAP32_OP_REVOKE, (u64)h_cap32, 0);
  afs_req(sc_rc == 1 && ent == 1 && clr, "afs_cut1_smp_stepc",
          (i64)(((u64)(sc_rc & 0xff) << 8) | ((u64)ent << 4) | (u64)clr));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn3", "afs_cut1_smp_ready3");

  u64 send_tok0 = afs_cut1_send_list(init_s, 9954ull, "afs_cut1_smp_rsend0", "afs_cut1_smp_rwait0");
  afs_wait_slot_idle(files_s);
  g_test_recv_held_bits = 0;
  g_test_recv_seq_gate = 0;
  g_test_recv_seq_map = 1;
  g_test_recv_seq_fold = 2;
  __atomic_store_n(&g_test_recv_ser_slot, files_s, __ATOMIC_RELEASE);
  u64 rdx0 = 0, pva0 = 0, rtok0 = 0;
  i64 rep0 = w1_call_recv(init_s, &rdx0, &pva0, &rtok0);
  if (pva0)
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, pva0, 1);
  int rser = (__atomic_load_n(&g_test_recv_ser_slot, __ATOMIC_ACQUIRE) < 0);
  int seq_ok = (g_test_recv_seq_gate == g_test_recv_seq_map &&
                g_test_recv_seq_gate == g_test_recv_seq_fold &&
                __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_ACQUIRE) > g_test_recv_seq_fold);
  afs_req(((rep0 >> 16) & 0xffffu) == 0 && pva0 && rtok0 == send_tok0 && rser &&
              g_test_recv_held_bits == 0x1fu && seq_ok,
          "afs_cut1_smp_recv_ser",
          (i64)(((u64)g_test_recv_held_bits << 8) | ((u64)seq_ok << 1) | (pva0 ? 1u : 0u)));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn4a", "afs_cut1_smp_ready4a");

  u64 send_tok = afs_cut1_send_list(init_s, 9955ull, "afs_cut1_smp_rsend", "afs_cut1_smp_rwait");
  afs_arm_cut1_handshake(files_s);
  u64 rdx = 0, pva = 0, rtok = 0;
  i64 rep = w1_call_recv(init_s, &rdx, &pva, &rtok);
  afs_end_cut1_handshake(&ent, &clr);
  u32 rerr = (u32)((rep >> 16) & 0xffffu);
  afs_req(ent == 1 && clr && !pva && rtok == send_tok && (u32)(rdx >> 32) == DOM_KERNEL &&
              rerr == CAP_ERR_STALE && ((rep >> 33) & 0xfu) == OUTCOME_CLEAN_NONE &&
              doms[init_s].move_slots == 0,
          "afs_cut1_smp_recv",
          (i64)(((u64)rerr << 16) | ((u64)ent << 8) | ((u64)clr << 4) | (pva ? 1u : 0u)));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn4", "afs_cut1_smp_ready4");

  afs_req(capstone_afs_store_open(), "afs_cut1_smp_tx_open", 0);
  afs_arm_cut1_handshake(files_s);
  int tx_rc = nb_test_consent_tx_cut1_check();
  afs_end_cut1_handshake(&ent, &clr);
  afs_req(tx_rc == 1 && ent == 1 && clr, "afs_cut1_smp_tx_post",
          (i64)(((u64)(tx_rc & 0xff) << 8) | ((u64)ent << 4) | (u64)clr));
  files_s = afs_cut1_respawn(init_s, "afs_cut1_smp_respawn5", "afs_cut1_smp_ready5");

  test_stop_smp_timer();
  print("CAPSTONE_AFS_CUT1_SMP_OK create=1 mint=1 step_c=1 recv=1 tx_post=1");
  kv("ncpu", ncpu);
  print("\n");
  poweroff(0);
}

_Noreturn void capstone_run_afs_test(u64 mode) {
  if (mode == 193)
    afs_test_ops();
  if (mode == 194)
    afs_test_cut();
  if (mode == 195)
    afs_test_compact();
  if (mode == 196)
    afs_test_reboot();
  if (mode == 197)
    afs_test_sector();
  if (mode == 198)
    afs_test_sector2();
  if (mode == 199)
    afs_test_auth();
  if (mode == 200)
    afs_test_picker();
  if (mode == 208)
    afs_test_pcut(7, 0xffu);
  if (mode == 209)
    afs_test_pcut(10, 0x0fu);
  if (mode == 210)
    afs_test_pcut_rec();
  if (mode == 211)
    afs_test_pcut_verify();
  if (mode == 212)
    afs_test_cut1_smp();
  test_fail("unknown_afs_mode", (i64)mode);
}
