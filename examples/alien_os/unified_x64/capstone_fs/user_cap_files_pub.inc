/* AlienOS Capstone ring-3 AlienFS service: canonical placement, D1 block writer, dual-mirror AOSB
 * publication and compaction over the FSM ufs_pub_step. Included only by user_cap_files.c. */

static struct pub_ctx g_pub;

/* Latches the kernel-owned store fence and redundant guest guard; exits if fence is refused. */
void store_halt(void) {
  g_ufs.store_halted = 1;
  if (sys3(SYS_CAP32_OP, CAP32_OP_STORE_FENCE, 0, 0) != 0)
    (void)sys1(SYS_EXIT, 9);
}

static i64 pub_run(u64 mode, const struct pubop *op, u64 a0, u64 a1) {
  struct ufs_fx f;
  static const struct ufs_rg rg[] = {RO(g_blk_buf), RO(g_pub.blk), RO(g_pub.sizes),
                                     RO(HP->frame), RO(HP->pad),   RG(AFS_COMMIT_PL, 4096),
                                     RO(g_rpc),     RO(HP->cur)};
  i64 more;
  (void)ucf_pub_begin(SL(g_pub.m), SL(g_pub.uuid), SL(g_ufs), op, sizeof *op, (i64)mode, (i64)a0,
                      (i64)a1);
  do {
    i64 act = ufs_pub_step(S, sizeof(struct afs_heap), (i64)(uintptr_t)S, SL(g_pub), SL(g_blk_buf));
    more = ucf_pub_fx(act, SL(g_pub.m), SL(rg), SL(g_ufs), SL(f), op, sizeof *op, SL(g_pub.cids));
    fx_run(&f, g_pub.m);
  } while (more);
  return (i64)g_pub.m[37];
}

int write_mirror(u32 m, const u8 raw[100], u32 next, u32 *out_next) {
  u_memcpy(g_pub.sb_raw, raw, 100);
  int ok = (int)pub_run(1, 0, m, next);
  if (ok)
    *out_next = (u32)g_pub.m[38];
  return ok;
}

u16 publish_op(const struct pubop *op, u64 *blob_off) {
  u16 r = (u16)pub_run(2, op, 0, 0);
  if (op->kind == 1 && blob_off)
    *blob_off = g_pub.m[25];
  return r;
}

u16 maybe_compact(u32 add_blobs) { return (u16)pub_run(3, 0, add_blobs, 0); }
