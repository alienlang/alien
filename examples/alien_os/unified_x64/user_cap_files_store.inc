/* AlienOS Capstone ring-3 AlienFS service: state, block transport, hashing, iterative radix-16
 * entries_root, and Appendix A.2 encoders. Included only by user_cap_files.c. Driven by MIR-
 * verified Typed Alien-S FSM ufs_st_step in capstone_ufiles_store_s.aln. */

extern i64 ufs_st_step(u8 *, i64, u8 *, i64, u8 *, i64, const u8 *, i64, u8 *, i64, const u8 *, i64,
                       u8 *, i64);

#define R3_BASE_LBA 1026u
#define R3_BLOCKS 1022u
#define R3_TOTAL_BYTES ((u64)R3_BLOCKS * 4096ull) /* Region 3: LBA [1026, 2048) = 4,186,112 B */
#define AFS_MAX_OBJS 200u                         /* 16 + 120 + 64 live entries */
#define AFS_MAX_META 360u
#define AFS_SP3_META 168u
#define AFS_MAX_SNAPS 4u
#define AFS_SNAP_ENTS 64u
#define AFS_MAX_FLOORS 512u
#define AFS_MAX_BLOBS 512u
#define AFS_BLOB_COMPACT 480u
#define AFS_SP3_WRITE_MAX 4004u
#define AFS_READ_MAX 4020u
#define AFS_SP2_READ_MAX 1384u
#define AFS_CKPT_MAX 32768u
#define AFS_FRAME_MAX (32u + 16384u)
#define AFS_ID_MAX 4503599627370495ull
#define AFS_HEAP_BASE (U_HEAP + 16ull * 4096ull)

#define OM_OID 0u
#define OM_CID 8u
#define OM_TYPE 40u
#define OM_CLS 42u
#define OM_SEALED 43u
#define OM_SINKS 44u
#define OM_FOREIGN 45u
#define OM_PEP 46u
#define OM_OWNER 54u
#define OM_SIZE 62u
#define OM_CMS 70u
#define OM_UMS 78u
#define OM_REV 86u
#define OM_LLEN 94u
#define OM_LABEL 96u

struct afs_obj {
  u8 used;
  u8 sid;
  u16 meta_len;
  u32 res;
  u64 oid;
  u8 meta[AFS_MAX_META];
};

struct afs_snap {
  u8 used;
  u8 name_len;
  u16 n;
  u32 res;
  u64 snap_id;
  u64 space_gen;
  u8 root[32];
  u8 name[64];
  u16 mlen[AFS_SNAP_ENTS];
  u8 metas[AFS_SNAP_ENTS][AFS_SP3_META];
};

struct afs_floor {
  u8 used;
  u8 sid;
  u8 cls;
  u8 sinks;
  u8 foreign;
  u8 sealed;
  u16 res;
  u64 oid;
  u64 pep;
};

struct afs_blob {
  u8 used;
  u8 res[3];
  u32 len;
  u64 off;
  u8 cid[32];
};

struct afs_space {
  u8 present;
  u8 name_len;
  u8 min_cls;
  u8 sync_en;
  u8 root_meta;
  u8 root_max_cls;
  u8 remint;
  u8 res0;
  u16 root_ops;
  u16 root_types;
  u16 root_sinks;
  u16 max_snaps;
  u32 chunk;
  u32 max_objs;
  u32 max_ckpt;
  u64 owner;
  u64 gen;
  u64 soq;
  u64 next_oid;
  u64 obj_epoch;
  u64 max_bytes;
  u64 max_snap_bytes;
  u8 name[64];
  u8 prev_root[32];
  u8 root[32];
};

struct afs_core {
  struct afs_space sp[4];
  struct afs_obj objs[AFS_MAX_OBJS];
  struct afs_snap snaps[AFS_MAX_SNAPS];
  struct afs_floor floors[AFS_MAX_FLOORS];
  struct afs_blob blobs[AFS_MAX_BLOBS];
  u32 blob_n;
  u32 res;
};

struct afs_heap {
  struct afs_core cur;
  struct afs_core bak;
  u8 ckpt[AFS_CKPT_MAX];
  u8 frame[AFS_FRAME_MAX];
  u8 pad[AFS_FRAME_MAX];
};

struct pend_msg {
  i64 msg;
  u64 rdx, pva, sgen, rtok;
};
#define PEND_CAP 8u
#define BLK_OK 1
#define BLK_FAIL 0
#define BLK_REFUSED -1

struct st_ctx {
  u64 m[24];
  u64 rx_oid[AFS_MAX_OBJS + 1];
  u8 rx_hash[AFS_MAX_OBJS + 1][32];
  u8 rx_buf[17][8 + 16 * 32];
  u64 rx_stk[17][6];
  u8 tmp[400];
};

_Static_assert(sizeof(struct st_ctx) == 18288 && offsetof(struct st_ctx, rx_oid) == 192 &&
                   offsetof(struct st_ctx, rx_hash) == 1800 &&
                   offsetof(struct st_ctx, rx_buf) == 8232 &&
                   offsetof(struct st_ctx, rx_stk) == 17072 &&
                   offsetof(struct st_ctx, tmp) == 17888 && OP_BLK_READ_4K == 0x0400u &&
                   OP_BLK_WRITE_4K == 0x0401u && OP_BLK_FLUSH == 0x0402u &&
                   IPC_MSG_IS_REPLY == (1ull << 62),
               "st_ctx / OP_BLK layout mismatch with capstone_ufiles_store_s.aln");

struct afs_core *S, *B;
u8 *G_CKPT, *G_FRAME, *G_PAD;
u64 g_sb_seq, g_durable_seq, g_ckpt_seq, g_log_start, g_ring_cap, g_ring_head, g_ring_tail;
u32 g_sb_flags, g_erase_blk, g_key_epoch, g_max_rec_payload, g_prog_unit;
u8 g_store_uuid[16];
u32 g_sb_next[2];
int g_store_halted = 0;
u64 g_blk_gen;
u64 g_sp3_keys[64];
i64 g_sp3_nkeys;
u8 g_blk_buf[4096], g_blk_rb[4096];
u32 g_cache_blk = 0xffffffffu;
struct pend_msg g_pend[PEND_CAP];
u32 g_pend_head, g_pend_n;
static u8 g_cache_buf[4096], g_sha_scratch[512];
static struct st_ctx g_st;

extern i64 send_env_reply(u64, u16, u16, u64, u64, u16, const u8 *, u64, u64);
void store_halt(void);

void fs_sha256(const u8 *msg, size_t len, u8 out[32]) {
  (void)cap_sha256(msg, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

void aosb1_leaf_cid(const u8 *data, size_t len, u8 out[32]) {
  (void)cap_aosb1_leaf(data, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

static u32 fs_crc32c(const u8 *buf, size_t len) { return (u32)cap_crc32c(buf, (i64)len, (i64)len); }

static void empty_trie_cid(u8 out[32]) {
  static const u8 p[6] = {'A', 'O', 'S', 'E', '1', 3};
  fs_sha256(p, 6, out);
}

static i64 st_run(u64 mode, u64 a0, u64 a1, u64 a2, u64 a3, const u8 *in, i64 ilen, u8 *out,
                  i64 olen) {
  u64 *m = g_st.m;
  u_memset(m, 0, sizeof g_st.m);
  m[1] = mode;
  m[2] = a0;
  m[3] = a1;
  m[4] = a2;
  m[5] = a3;
  m[6] = g_cache_blk;
  m[7] = g_pend_head;
  m[8] = g_pend_n;
  m[9] = g_blk_gen;
  for (;;) {
    i64 act = ufs_st_step((u8 *)S, sizeof *S, (u8 *)&g_st, sizeof g_st, g_blk_rb, 4096, g_cache_buf,
                          4096, (u8 *)g_pend, sizeof g_pend, in, ilen, out, olen);
    if (act == 0) {
      g_cache_blk = (u32)m[6];
      g_pend_n = (u32)m[8];
      return (i64)m[20];
    }
    if (act == 1) {
      fs_sha256(m[20] ? ((const u8 *)&g_st + m[21]) : (const u8 *)"AOSE1\x03",
                m[20] ? (size_t)m[22] : 6u, g_st.tmp + 368);
    } else if (act == 2) {
      aosb1_leaf_cid(out, (size_t)m[20], g_st.tmp + 368);
    } else if (act == 3) {
      u64 tok = 0;
      if (m[20] == 0u) {
        m[23] = (u64)cap_sys_send(
            CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, R3_BASE_LBA + m[21]), 0, 0, &tok);
      } else if (m[20] == 1u) {
        u64 tx_va = U_HEAP + 8192ull;
        if (sys2(SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) {
          m[23] = (u64)-2ll;
        } else {
          u_memcpy((void *)(uintptr_t)tx_va, m[22] ? g_blk_rb : in, 4096);
          m[23] = (u64)cap_sys_send(CAP_EP_BLK_DRV,
                                    cap_msg_blk_raw_req(OP_BLK_WRITE_4K, R3_BASE_LBA + m[21]),
                                    tx_va, 0, &tok);
          (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
        }
      } else {
        m[23] = (u64)cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok);
      }
      m[10] = tok;
    } else if (act == 4) {
      if (m[20] == 0u) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        m[11] = (u64)cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        m[12] = rdx;
        m[13] = pva;
        m[14] = sgen;
        m[15] = rtok;
      } else if (m[20] == 1u) {
        u_memcpy(m[21] == 0 ? out : (m[21] == 1 ? g_blk_rb : g_cache_buf),
                 (const void *)(uintptr_t)m[13], 4096);
        (void)sys2(SYS_MEM_UNMAP, m[13], 1);
      } else if (m[20] == 2u) {
        (void)sys2(SYS_MEM_UNMAP, m[13], 1);
      } else {
        u64 op_id = m[13] ? ((const struct cap_ipc_env *)(uintptr_t)m[13])->arg3 : 0;
        if (m[13])
          (void)sys2(SYS_MEM_UNMAP, m[13], 1);
        (void)send_env_reply(m[15], (u16)(m[11] & 0xffffu), CAP_ERR_STATE, OUTCOME_CLEAN_NONE,
                             op_id, 0, 0, 0, 0);
      }
    } else if (act == 5) {
      if (m[20] == 0u)
        m[23] = (u64)sys0(SYS_CLOCK_NS);
      else if (m[20] == 1u)
        (void)sys0(SYS_YIELD);
      else
        store_halt();
    }
  }
}

void space_root_cid(u64 sid, u64 sgen, const u8 prev[32], const u8 ents[32], u8 out[32]) {
  u_memcpy(g_st.tmp, prev, 32);
  u_memcpy(g_st.tmp + 32, ents, 32);
  (void)st_run(1, sid, sgen, 0, 0, 0, 0, out, 32);
}

int blk_read_4k(u32 rel_blk, u8 out[4096]) {
  return (int)st_run(4, rel_blk, 0, 0, 0, 0, 0, out, 4096);
}

static int blk_write_4k(u32 rel_blk, const u8 in[4096]) {
  return (int)st_run(5, rel_blk, 0, 0, 0, in, 4096, 0, 0);
}

static int blk_flush(void) { return (int)st_run(6, 0, 0, 0, 0, 0, 0, 0, 0); }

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

static int blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
  if (g_v21_mode)
    return v21_blob_read(cid, want_len, out, cap);
  return (int)st_run(10, want_len, cap, 0, 0, cid, 32, out, (i64)cap);
}

void entries_root(u64 sid, const u8 *cand, u16 cand_len, u64 del_oid, u8 out[32]) {
  (void)st_run(2, sid, cand_len, del_oid, cand != 0, cand, cand ? (i64)cand_len : 0, out, 32);
}

static void st_snap_entries_root(u32 sidx, u8 out[32]) {
  (void)st_run(3, sidx, 0, 0, 0, 0, 0, out, 32);
}

u64 space_snap_bytes(u64 sid) { return (u64)st_run(13, sid, 0, 0, 0, 0, 0, 0, 0); }

u64 space_ordinary_bytes(u64 sid) {
  return (u64)st_run(14, sid, 0, 0, 0, 0, 0, G_CKPT, AFS_CKPT_MAX);
}

size_t enc_checkpoint(u8 *o, size_t cap) {
  return (size_t)st_run(15, 0, 0, 0, 0, 0, 0, o, (i64)cap);
}
