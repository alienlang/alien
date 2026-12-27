/* AlienOS Capstone ring-3 AlienFS service: V2.1 TPM / AOSKBLK1 encrypted Region-3 CoW backend over
 * the FSMs ufs_v21_pub_step and ufs_v21_ops_step, plus the effect executor shared by every storage
 * FSM. Included only by user_cap_files.c. */

static struct v21_state g_v21 = {.next_bseq = 1u};
static u8 g_v21_seed[1424];

/* Bounded keystore call: the OutcomeCode, or -1 when the call was refused. */
static i64 v21_ks_call(u64 op, u64 len) {
  i64 rc = AOS_EAGAIN;
  u64 outc = 0;
  for (u32 tries = 0; tries < 256u && rc == AOS_EAGAIN; ++tries) {
    rc = cap_sys_keystore(g_v21.ks_cap, op, KS_BUF_VA, len, &outc);
    if (rc == AOS_EAGAIN)
      (void)sys0(SYS_YIELD);
  }
  return rc == 0 ? (i64)outc : -1;
}

/* 4-step non-circular CoW commit of candidate state S + any newly introduced blobs through
 * KeystoreCap. */
u16 v21_publish_state(u32 n_new, const u8 *const new_cids[2], const u8 *const new_data[2],
                      const u32 new_lens[2]) {
  struct ufs_fx f;
  struct v21_pub p;
  const struct ufs_rg rg[] = {RG(KS_BUF_VA, 4096), RG(g_pub.sizes, 64), RO(p.sb_root), RO(g_rpc),
                              RO(g_v21_seed)};
  i64 more, n_reach = pub_run(4, 0, 0, 0);
  size_t ckpt_len = n_reach < 0 ? 0 : enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
  if (!ckpt_len)
    return CAP_ERR_QUOTA;
  u_memset(&p, 0, sizeof p);
  (void)ucf_v21p_begin(SL(p.m), SL(g_ufs), (u32)n_reach, (i64)ckpt_len, n_new);
  for (u32 k = 0; k < n_new && k < 2u; ++k) {
    if (new_cids[k]) {
      u_memcpy(p.new_cids[k], new_cids[k], 32);
      p.new_lens[k] = new_lens[k];
    }
  }
  do {
    i64 act = ufs_v21_pub_step(SL(g_v21), S, sizeof(struct afs_heap), (i64)(uintptr_t)S, SL(g_pub),
                               P(KS_BUF_VA), 4096, SL(p));
    more = ucf_v21p_fx(act, SL(p.m), SL(rg), SL(g_ufs), SL(f), new_data, 16, new_lens, 8);
    fx_run(&f, p.m);
  } while (more);
  return (u16)p.m[13];
}

static int v21_ops_run(u64 mode, const u8 *cid, u64 a0, u64 a1, u8 *aux, i64 aux_len) {
  struct ufs_fx f;
  struct v21_ops_ctx o;
  const struct ufs_rg rg[] = {RO(g_blk_buf),       RG(G_FRAME, AFS_FRAME_MAX),
                              RG(KS_BUF_VA, 4096), RG(aux, (u64)aux_len),
                              RO(g_v21_seed),      RO(o.b32),
                              RO(f.lit),           RO(*S),
                              RO(CAP_FS_SPACES)};
  i64 more;
  u_memset(&o, 0, sizeof o);
  (void)ucf_ops_begin(SL(o.m), SL(g_ufs), (i64)mode, (i64)a0, (i64)a1);
  if (cid)
    u_memcpy(o.b32, cid, 32);
  do {
    i64 act = ufs_v21_ops_step(SL(g_v21), S, sizeof(struct afs_heap), P(KS_BUF_VA), 4096,
                               SL(g_blk_buf), SL(o), aux, aux_len);
    more = ucf_ops_fx(act, SL(o.m), SL(rg), SL(g_ufs), SL(f));
    fx_run(&f, o.m);
  } while (more);
  return (int)(i64)o.m[20];
}

static int blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
  if (g_ufs.v21_mode)
    return v21_ops_run(1, cid, want_len, cap, out, (i64)cap);
  return (int)st_run(10, want_len, cap, 0, 0, cid, 32, out, (i64)cap);
}

void v21_wait_attach_keystore(void) { (void)v21_ops_run(2, 0, 0, 0, 0, 0); }

int v21_mount_region3(int recovering) {
  return v21_ops_run(3, 0, (u64)recovering, 0, g_v21_seed, sizeof g_v21_seed);
}

/* Moves one page to the block driver, or sends a page-less request; the ticket goes to *tok. */
static i64 blk_send(u64 msg, const void *src, u64 *tok) {
  u64 va = src ? U_HEAP + 8192ull : 0;
  *tok = 0;
  if (src) {
    if (sys2(SYS_MEM_ALLOC_PAGES, va, 1) != 1)
      return -2;
    u_memcpy(P(va), src, 4096);
  }
  i64 rc = cap_sys_send(CAP_EP_BLK_DRV, msg, va, 0, tok);
  if (src)
    (void)sys2(SYS_MEM_UNMAP, va, 1);
  return rc;
}

/* Receives into r[0..5) = {msg, sender, page, generation, ticket}. With dst, a request page is
 * copied there, any page is unmapped, and r[2] only says that one arrived. */
static void ipc_recv(u64 r[5], void *dst) {
  r[1] = r[2] = r[3] = r[4] = 0;
  r[0] = (u64)cap_sys_recv(1, &r[1], &r[2], &r[3], &r[4]);
  if (dst && r[2]) {
    if ((i64)r[0] >= 0 && (r[0] & IPC_MSG_IS_REPLY) == 0)
      u_memcpy(dst, P(r[2]), 4096);
    (void)sys2(SYS_MEM_UNMAP, r[2], 1);
    r[2] = 1;
  }
}

/* Generation-0 root of Space sid: zero parent, empty entry trie. */
static void space_genesis(u64 sid, u8 out[32]) {
  u8 z[64];
  u_memset(z, 0, 32);
  fs_sha256((const u8 *)"AOSE1\x03", 6, z + 32);
  space_root_cid(sid, 0, z, z + 32, out);
}

/* Commits the live entries of Space sid as its next generation. */
static void space_advance(u64 sid, struct afs_space *sp) {
  u8 ents[32];
  entries_root(sid, 0, 0, 0, ents);
  i64 gen = ucf_space_advance(sp, sizeof *sp);
  space_root_cid(sid, (u64)gen, sp->prev_root, ents, sp->root);
}

/* Performs one storage effect and returns its result word. */
static u64 fx_exec(struct ufs_fx *f, u64 *m) {
  switch (f->op) {
  case FX_NOP:
    return f->a0;
  case FX_KS_ABORT:
    (void)v21_ks_call(KS_OP_AOSK_ABORT, 16);
    store_halt();
    return 0;
  case FX_HALT:
    store_halt();
    return 0;
  case FX_SYS:
    u_memcpy(P(f->a4), P(f->a5), f->a6);
    return (u64)sys3((i64)f->a0, f->a1, f->a2, f->a3);
  case FX_COPY:
    u_memcpy(P(f->a0), P(f->a1), f->a2);
    u_memcpy(P(f->a3), P(f->a4), f->a5);
    return f->a6;
  case FX_SHA:
    fs_sha256(P(f->a1), f->a2, P(f->a0));
    return 0;
  case FX_CID:
    aosb1_leaf_cid(P(f->a1), f->a2, P(f->a0));
    return 0;
  case FX_CRC:
    if (f->a0)
      u_memcpy(P(f->a0), P(f->a1), f->a2);
    return f->a3 ? (u32)cap_crc32c(P(f->a1), (i64)f->a2, (i64)f->a2) : 0;
  case FX_BLK_RD:
    return (u64)(i64)blk_read_4k((u32)f->a0, P(f->a1));
  case FX_BLK_WR:
    if (f->a3)
      fs_sha256(P(f->a1), 4096, P(f->a3));
    return (int)st_run(5, (u32)f->a0, 0, 0, 0, P(f->a1), 4096, 0, 0) == BLK_OK &&
           (!f->a2 || (int)st_run(6, 0, 0, 0, 0, 0, 0, 0, 0));
  case FX_BLK_2P:
    return (u64)(i64)blk_twophase_write_verify((u32)f->a0, P(f->a1));
  case FX_SEND:
    return (u64)blk_send(f->a0, P(f->a1), &m[10]);
  case FX_RECV:
    ipc_recv(m + f->a0, P(f->a1));
    return 0;
  case FX_PAGE:
    if (f->a0)
      u_memcpy(P(f->a0), P(f->a1), 4096);
    (void)sys2(SYS_MEM_UNMAP, f->a1, 1);
    return 0;
  case FX_ADVANCE:
    space_advance(f->a0, P(f->a1));
    return 0;
  case FX_REJECT:
    if (f->a5) {
      f->a4 = ((const struct cap_ipc_env *)P(f->a5))->arg3;
      (void)sys2(SYS_MEM_UNMAP, f->a5, 1);
    }
    (void)files_reply(f->a0, (u16)f->a1, (u16)f->a2, f->a3, f->a4, 0, 0, 0, 0, 0);
    return 0;
  case FX_SEAL:
    return (u64)afs_frame_seal(P(f->a0), (i64)f->a1, (i64)f->a2, (i64)f->a3, (i64)f->a4,
                               (i64)f->a5);
  case FX_FRAME_CHECK:
    return (u64)afs_frame_check(P(f->a0), (i64)f->a1, (i64)f->a2);
  case FX_PAD_SPLIT:
    return (u64)afs_pad_split((i64)f->a0, (i64)f->a1, P(f->a2), (i64)f->a3);
  case FX_PAD_PLAN:
    return (u64)afs_pad_plan((i64)f->a0, (i64)f->a1, (i64)f->a2, (i64)f->a3, P(f->a4), (i64)f->a5);
  case FX_WRAP:
    return (u64)afs_wrap_need((i64)f->a0, (i64)f->a1, (i64)f->a2);
  case FX_KS: {
    i64 r = v21_ks_call(f->a0, f->a1);
    return f->a2 ? r == BOOT_OK : (u64)r;
  }
  case FX_ENTRIES:
    entries_root(f->a0, 0, 0, 0, P(f->a1));
    return 0;
  case FX_SNAP_ENTRIES:
    (void)st_run(3, f->a0, 0, 0, 0, 0, 0, P(f->a1), 32);
    return 0;
  case FX_SPACE_ROOT:
    space_root_cid(f->a0, f->a1, P(f->a2), P(f->a3), P(f->a4));
    return 0;
  case FX_GENESIS:
    space_genesis(f->a0, P(f->a1));
    return 0;
  case FX_BLOB_CHECK:
    return (u64)afs_blob_check(P(f->a0), (i64)f->a1);
  case FX_CKPT_ENC:
    return enc_checkpoint(G_CKPT, AFS_CKPT_MAX);
  case FX_CKPT_APPLY:
    return (u64)(i64)apply_checkpoint(G_CKPT, f->a0);
  case FX_BLOB:
    return (u64)(i64)blob_read(P(f->a0), f->a1, P(f->a2), (u32)f->a3);
  case FX_V21_PUB: {
    const u8 *const nc[2] = {P(f->a1), P(f->a2)}, *const nd[2] = {P(f->a3), P(f->a4)};
    const u32 nl[2] = {(u32)f->a5, (u32)f->a6};
    u64 r = v21_publish_state((u32)f->a0, nc, nd, nl);
    u_memcpy(m + 2, &g_ufs, 24);
    return r;
  }
  case FX_POLICY:
    return verify_policy_view() && rebuild_sp3_index();
  case FX_REPLY:
    (void)files_reply(f->a0, (u16)f->a1, (u16)f->a2, f->a3, f->a4, (u16)f->a5, P(f->a6), f->a7,
                      f->a8, f->a9);
    if (f->a10)
      (void)sys1(SYS_EXIT, f->a10);
    return 0;
  default:
    store_halt();
    (void)sys1(SYS_EXIT, CAP_ERR_DEV_FAULT);
    return 0;
  }
}

/* Performs one effect and stores its result where the FSM expects it. */
static void fx_run(struct ufs_fx *f, u64 *m) {
  u64 r = fx_exec(f, m);
  if (f->ret)
    m[f->ret] = r;
}
