/* AlienOS Capstone ring-3 AlienFS service: state, hashing, and the store FSM ufs_st_step (block
 * transport, iterative radix-16 entries_root, Appendix A.2 encoders). Included only by
 * user_cap_files.c. */

struct afs_core *S, *B;
u8 *G_CKPT, *G_FRAME, *G_PAD, *g_commit_pl;
u64 g_sp3_keys[64];
u8 g_blk_buf[4096];
struct pend_msg g_pend[PEND_CAP];
static u8 g_blk_rb[4096], g_cache_buf[4096], g_sha_scratch[512];
static struct st_ctx g_st;

void fs_sha256(const u8 *msg, size_t len, u8 out[32]) {
  (void)cap_sha256(msg, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

void aosb1_leaf_cid(const u8 *data, size_t len, u8 out[32]) {
  (void)cap_aosb1_leaf(data, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

static i64 st_run(u64 mode, u64 a0, u64 a1, u64 a2, u64 a3, const u8 *in, i64 ilen, u8 *out,
                  i64 olen) {
  struct ufs_fx f;
  const struct ufs_rg rg[] = {RO(g_st),          RG(g_st.tmp + 368, 32), RG(out, (u64)olen),
                              RG(in, (u64)ilen), RO(g_blk_rb),           RO(g_cache_buf),
                              RO(f.lit)};
  i64 more;
  (void)ucf_st_begin(SL(g_st.m), SL(g_ufs), (i64)mode, (i64)a0, (i64)a1, (i64)a2, (i64)a3);
  do {
    i64 act = ufs_st_step(SL(*S), SL(g_st), SL(g_blk_rb), SL(g_cache_buf), SL(g_pend), in, ilen,
                          out, olen);
    more = ucf_st_fx(act, SL(g_st.m), SL(rg), SL(g_ufs), SL(f));
    fx_run(&f, g_st.m);
  } while (more);
  return (i64)g_st.m[20];
}

void space_root_cid(u64 sid, u64 sgen, const u8 prev[32], const u8 ents[32], u8 out[32]) {
  u_memcpy(g_st.tmp, prev, 32);
  u_memcpy(g_st.tmp + 32, ents, 32);
  (void)st_run(1, sid, sgen, 0, 0, 0, 0, out, 32);
}

int blk_read_4k(u32 rel_blk, u8 out[4096]) {
  return (int)st_run(4, rel_blk, 0, 0, 0, 0, 0, out, 4096);
}

int blk_flush_recovery(void) { return (int)st_run(7, 0, 0, 0, 0, 0, 0, 0, 0); }

int blk_twophase_write_verify(u32 rel_blk, const u8 data[4096]) {
  return (int)st_run(8, rel_blk, 0, 0, 0, data, 4096, 0, 0);
}

int log_read_bytes(u64 off, u8 *dst, size_t n) {
  return (int)st_run(9, off, n, 0, 0, 0, 0, dst, (i64)n);
}

struct afs_blob *blob_find(const u8 cid[32]) {
  i64 i = st_run(11, 0, 0, 0, 0, cid, 32, 0, 0);
  return i >= 0 ? &S->blobs[i] : 0;
}

int blob_index(const u8 cid[32], u64 off, u32 len) {
  return (int)st_run(12, off, len, 0, 0, cid, 32, 0, 0);
}

void entries_root(u64 sid, const u8 *cand, u16 cand_len, u64 del_oid, u8 out[32]) {
  (void)st_run(2, sid, cand_len, del_oid, cand != 0, cand, cand ? (i64)cand_len : 0, out, 32);
}

u64 space_snap_bytes(u64 sid) { return (u64)st_run(13, sid, 0, 0, 0, 0, 0, 0, 0); }

u64 space_ordinary_bytes(u64 sid) {
  return (u64)st_run(14, sid, 0, 0, 0, 0, 0, G_CKPT, AFS_CKPT_MAX);
}

size_t enc_checkpoint(u8 *o, size_t cap) {
  return (size_t)st_run(15, 0, 0, 0, 0, 0, 0, o, (i64)cap);
}
