/* AlienOS Capstone ring-3 AlienFS service: canonical dual-mirror AOSB scan and bounded AOSLOG1
 * replay over the FSM ufs_mt_step. Included only by user_cap_files.c. */

static struct mt_ctx g_mt;

static int mt_run(u64 mode, u64 sid, u64 rec_off, const u8 *in, i64 ilen, u8 *out, i64 olen) {
  struct ufs_fx f;
  const struct ufs_rg rg[] = {RO(g_blk_buf),   RG(in, (u64)ilen), RO(g_mt.b32[0]),
                              RO(g_mt.b32[1]), RO(g_mt.er),       RO(*S)};
  i64 more;
  (void)ucf_mt_begin(SL(g_mt), (i64)mode, (i64)sid, (i64)rec_off);
  do {
    i64 act = ufs_mt_step(SL(*S), SL(g_mt), SL(g_blk_buf), in, ilen, out, olen);
    more = ucf_mt_fx(act, SL(g_mt.m), SL(rg), SL(g_ufs), SL(f));
    fx_run(&f, g_mt.m);
  } while (more);
  return (int)(i64)g_mt.m[16];
}

void scan_block(const u8 *blk, struct sb_scan *r) {
  (void)mt_run(1, 0, 0, blk, 4096, (u8 *)r, (i64)sizeof *r);
}

int scan_superblocks(u8 sb[100], int *repair_blk, int *same_gen) {
  int r = mt_run(2, 0, 0, 0, 0, sb, 100);
  *repair_blk = (int)(i64)g_mt.tmp[0];
  *same_gen = (int)(i64)g_mt.tmp[1];
  return r;
}

int apply_space_create(u64 sid, const u8 *pl, u32 plen) {
  return mt_run(3, sid, 0, pl, (i64)plen, 0, 0);
}

int apply_commit(u64 sid, const u8 *pl, u32 plen, u64 rec_off) {
  return mt_run(4, sid, rec_off, pl, (i64)plen, 0, 0);
}

int apply_snap_op(u64 sid, const u8 *pl, u32 plen) {
  return mt_run(5, sid, 0, pl, (i64)plen, 0, 0);
}

int apply_checkpoint(const u8 *b, size_t n) { return mt_run(6, 0, 0, b, (i64)n, 0, 0); }
